class_name NetRace
extends Node
## In-race netcode, added to the race scene when a session is online.
##
## Host: runs the full simulation (RaceManager, bots, items). Karts of remote humans are fed from
## received input packets. Sends a snapshot of every kart at 30 Hz and forwards race events.
##
## Client: runs only its own karts' physics (prediction). RaceManager is not stepped; its state
## (positions, laps, items, countdown) is mirrored from snapshots so HUD and audio keep working.
## Every other kart is a frozen puppet that follows interpolated snapshots (100 ms behind).
## The own kart is reconciled against the host state at the acknowledged input tick.

const SNAPSHOT_EVERY := 2          # physics ticks between snapshots (60 / 2 = 30 Hz)
const PICKUP_EVERY := 4             # 15 Hz
const BATTLE_EVERY := 6             # 10 Hz
const INPUT_REDUNDANCY := 4        # commands per packet, covers lost packets
const FORWARDED_EVENTS: Array[StringName] = [&"item_received", &"item_used", &"kart_hit", &"kart_respawned",
		&"item_effect_started"]

var race: RaceManager
var battle: BattleMode                   # set before setup() in battle modes
var karts: Dictionary = {}               # kart_id -> KartBody
var local_ids: Array[int] = []           # karts controlled on this machine
var remote_owner: Dictionary = {}        # host only: kart_id -> peer id
var is_host := false
var tick := 0

var _interp := NetInterp.new()
## Debug network overlay: prediction corrections of the local karts since the race started.
var debug_stats := {"ignored": 0, "smoothed": 0, "snapped": 0, "last_error": 0.0}
var _recon: Dictionary = {}              # kart_id -> NetReconcile
var _history: Dictionary = {}            # kart_id -> Array[InputCmd]
var _last_cmd: Dictionary = {}           # host: kart_id -> last applied input tick
var _puppets: Dictionary = {}            # client: kart_id -> true
var _last_tick_shown := -1
var _finished_seen: Dictionary = {}
var _proj_nodes: Dictionary = {}         # client: projectile id -> visual-only ItemProjectile


func setup(race_manager: RaceManager, kart_map: Dictionary, local: Array[int], owners: Dictionary, host: bool) -> void:
	race = race_manager
	karts = kart_map
	local_ids = local
	remote_owner = owners
	is_host = host
	process_physics_priority = 100        # after karts and RaceManager have stepped this tick
	for id in local_ids:
		_recon[id] = NetReconcile.new()
		_history[id] = [] as Array[NetCodec.InputCmd]
	var net := NetSession
	if is_host:
		net.input_received.connect(_on_input_received)
		net.respawn_requested.connect(_on_respawn_requested)
		for ev in FORWARDED_EVENTS:
			_forward(ev)
		for id in remote_owner:
			karts[id].use_local_input = false
	else:
		race.set_physics_process(false)
		net.snapshot_received.connect(_on_snapshot)
		net.projectiles_received.connect(_on_projectiles)
		net.pickups_received.connect(_on_pickups)
		net.battle_received.connect(_on_battle)
		for pk in race.pickups:
			pk.net_driven = true
		net.event_received.connect(_on_event)
		for id in karts:
			if not local_ids.has(id):
				_make_puppet(karts[id])


func _forward(ev: StringName) -> void:
	var sig: Signal = EventBus.get(ev)
	sig.connect(func(kart_id: int, arg: Variant = &"") -> void:
		NetSession.net_event.rpc(ev, kart_id, StringName(str(arg))))


# --- Per physics tick ---

func _physics_process(_delta: float) -> void:
	tick += 1
	if is_host:
		_host_step()
	else:
		_client_step()


func _host_step() -> void:
	# Edge-triggered buttons of remote karts were consumed this tick.
	for id in remote_owner:
		var inp: KartInput = karts[id].input
		inp.use_item = false
		inp.trick = false
	if tick % SNAPSHOT_EVERY == 0:
		NetSession.send_unreliable(0, &"net_snapshot", NetCodec.encode_snapshot(_build_snapshot()))
		NetSession.send_unreliable(0, &"net_projectiles", NetCodec.encode_projectiles(_build_projectiles()))
	if tick % PICKUP_EVERY == 0 and not race.pickups.is_empty():
		NetSession.send_unreliable(0, &"net_pickups", NetCodec.encode_pickups(race.pickups))
	if battle != null and tick % BATTLE_EVERY == 0:
		NetSession.send_unreliable(0, &"net_battle", battle.net_encode())


func _build_snapshot() -> NetCodec.Snapshot:
	var s := NetCodec.Snapshot.new()
	s.host_tick = tick
	s.race_time = race.race_time
	s.state = race.state
	s.countdown = race.countdown_left
	var items := ItemPool.active_items()
	for r in race.racers:
		var k := r.kart
		var ks := NetCodec.KartState.new()
		ks.kart_id = k.kart_id
		ks.ack_tick = _last_cmd.get(k.kart_id, 0)
		ks.position = k.global_position
		ks.rotation = k.global_transform.basis.get_rotation_quaternion()
		ks.velocity = k.linear_velocity
		ks.boost = k.boost_time
		ks.shield = k.shield_time
		ks.stun = k.stun_time
		ks.slip = k.slip_time
		ks.dirt = k.dirt
		ks.drift_active = k.drift.active
		ks.drift_dir = k.drift.direction
		ks.drift_level = k.drift.level
		ks.nitro_burning = k.nitro.burning
		ks.finished = r.finish_time >= 0.0
		ks.autopilot = r.autopilot
		ks.wrong_way = r.wrong_way
		ks.grounded = k.grounded_wheels
		ks.place = r.place
		ks.lap = r.progress.current_lap()
		var idx := items.find(r.items.held) if r.items.held != null else -1
		ks.item_idx = idx if idx >= 0 else NetCodec.NO_ITEM
		ks.coins = k.coins
		ks.fx = k.fx.flags()
		s.karts.append(ks)
	return s


func _on_input_received(peer_id: int, data: PackedByteArray) -> void:
	var packet := NetCodec.decode_inputs(data)
	var id: int = packet["kart_id"]
	if remote_owner.get(id, -1) != peer_id or not karts.has(id):
		return                              # not this peer's kart: ignore
	var kart: KartBody = karts[id]
	var last: int = _last_cmd.get(id, 0)
	for cmd: NetCodec.InputCmd in packet["cmds"]:
		if cmd.tick > last:
			NetCodec.apply_cmd(cmd, kart.input)
			last = cmd.tick
	_last_cmd[id] = last


func _on_respawn_requested(peer_id: int, kart_id: int) -> void:
	if remote_owner.get(kart_id, -1) != peer_id:
		return
	var r := race.racer_for(kart_id)
	if r != null and race.state == RaceManager.State.RACING:
		race.respawn(r)


func _client_step() -> void:
	for id in local_ids:
		if _puppets.has(id):
			continue
		var kart: KartBody = karts[id]
		var hist: Array = _history[id]
		hist.append(NetCodec.InputCmd.from_input(tick, kart.input))
		while hist.size() > INPUT_REDUNDANCY:
			hist.pop_front()
		NetSession.send_unreliable(1, &"net_inputs", NetCodec.encode_inputs(id, hist))
		_recon[id].record(tick, kart.global_position, kart.linear_velocity)
	_update_puppets()


## Client: request a respawn of an own kart (the host owns the checkpoint data).
func request_respawn(kart_id: int) -> void:
	NetSession.net_respawn.rpc_id(1, kart_id)


# --- Client: snapshots ---

func _on_snapshot(data: PackedByteArray) -> void:
	var snap := NetCodec.decode_snapshot(data)
	_interp.push(snap, Time.get_ticks_msec() / 1000.0)
	_apply_race_state(snap)
	var items := ItemPool.active_items()
	for ks in snap.karts:
		if not karts.has(ks.kart_id):
			continue
		var kart: KartBody = karts[ks.kart_id]
		var r := race.racer_for(ks.kart_id)
		if r != null:
			_mirror_racer(r, ks, items)
		kart.coins = ks.coins
		if local_ids.has(ks.kart_id) and not _puppets.has(ks.kart_id):
			_apply_local_status(kart, ks)
			_reconcile(kart, ks)
			if ks.finished and ks.autopilot:
				_make_puppet(kart)


func _apply_race_state(snap: NetCodec.Snapshot) -> void:
	race.race_time = snap.race_time
	race.countdown_left = snap.countdown
	var old := race.state
	race.state = snap.state as RaceManager.State
	if race.state == RaceManager.State.COUNTDOWN:
		var t := int(ceil(maxf(snap.countdown, 0.0)))
		if t != _last_tick_shown and t > 0:
			_last_tick_shown = t
			EventBus.race_countdown_tick.emit(t)
	if old == RaceManager.State.COUNTDOWN and race.state != RaceManager.State.COUNTDOWN:
		for id in local_ids:
			karts[id].input_locked = false
		EventBus.race_started.emit()


func _mirror_racer(r: RaceManager.Racer, ks: NetCodec.KartState, items: Array[ItemData]) -> void:
	r.place = ks.place
	r.progress.laps_done = maxi(0, ks.lap - 1)
	r.wrong_way = ks.wrong_way
	r.autopilot = ks.autopilot
	if ks.finished and not _finished_seen.has(ks.kart_id):
		_finished_seen[ks.kart_id] = true
		r.finish_time = race.race_time
		r.progress.finished = true
		r.progress.laps_done = r.progress.total_laps
		EventBus.race_finished.emit(ks.kart_id, ks.place)
	if not r.items.rolling:
		if ks.item_idx != NetCodec.NO_ITEM and ks.item_idx < items.size():
			r.items.held = items[ks.item_idx]
			r.items.display = r.items.held
		elif r.items.held != null:
			r.items.clear()


## Host-driven status effects on our predicted kart (hits, shield). Boost only ever grows.
func _apply_local_status(kart: KartBody, ks: NetCodec.KartState) -> void:
	if ks.stun > kart.stun_time + 0.05:
		kart.stun_time = ks.stun
	if ks.slip > kart.slip_time + 0.05:
		kart.slip_time = ks.slip
	kart.shield_time = ks.shield
	kart.boost_time = maxf(kart.boost_time, ks.boost)
	kart.fx.mirror_flags(ks.fx)


func _reconcile(kart: KartBody, ks: NetCodec.KartState) -> void:
	var rec: NetReconcile = _recon[kart.kart_id]
	var res := rec.evaluate(ks)
	if res.is_empty():
		return
	if res["action"] == NetReconcile.Action.NONE:
		debug_stats["ignored"] += 1
		return
	var dpos: Vector3 = res["dpos"]
	if res["action"] == NetReconcile.Action.SNAP:
		debug_stats["snapped"] += 1
		debug_stats["last_error"] = dpos.length()
	else:
		debug_stats["smoothed"] += 1
		debug_stats["last_error"] = dpos.length() / NetReconcile.SMOOTH_FACTOR
	var dvel: Vector3 = res["dvel"]
	var xf := kart.global_transform
	xf.origin += dpos
	if res["action"] == NetReconcile.Action.SNAP:
		xf.basis = Basis(ks.rotation)
		kart.teleport_to(xf)
		kart.linear_velocity = ks.velocity
	else:
		kart.global_transform = xf
		kart.linear_velocity += dvel
	rec.shift_history(dpos, dvel)


func _on_pickups(data: PackedByteArray) -> void:
	NetCodec.apply_pickups(data, race.pickups)


func _on_battle(data: PackedByteArray) -> void:
	if battle != null:
		battle.net_apply(data)


func _on_event(kind: StringName, kart_id: int, arg: StringName) -> void:
	match kind:
		&"item_received":
			var r := race.racer_for(kart_id)
			if r != null:
				for it in ItemPool.active_items():
					if it.id == arg:
						r.items.clear()
						r.items.receive(it)
			EventBus.item_received.emit(kart_id, arg)
		&"item_used":
			EventBus.item_used.emit(kart_id, arg)
		&"kart_hit":
			EventBus.kart_hit.emit(kart_id, arg)
		&"kart_respawned":
			EventBus.kart_respawned.emit(kart_id)
		&"item_effect_started":
			EventBus.item_effect_started.emit(kart_id, arg)


# --- Puppets ---

func _make_puppet(kart: KartBody) -> void:
	_puppets[kart.kart_id] = true
	kart.use_local_input = false
	kart.local_input = null
	kart.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	kart.freeze = true
	kart.wheel_contact = [true, true, true, true]


func _process(delta: float) -> void:
	if is_host:
		return
	# The item roulette is presentation only and runs locally.
	for r in race.racers:
		r.items.update(delta)


func _update_puppets() -> void:
	var states := _interp.sample(Time.get_ticks_msec() / 1000.0)
	for id in _puppets:
		if not states.has(id):
			continue
		var ks: NetCodec.KartState = states[id]
		var kart: KartBody = karts[id]
		kart.global_transform = Transform3D(Basis(ks.rotation), ks.position)
		var fwd := -kart.global_transform.basis.z
		kart.linear_velocity = ks.velocity
		kart.forward_speed = ks.velocity.dot(fwd)
		kart.lateral_speed = ks.velocity.dot(kart.global_transform.basis.x)
		kart.grounded_wheels = ks.grounded
		kart.boost_time = ks.boost
		kart.shield_time = ks.shield
		kart.fx.mirror_flags(ks.fx)
		kart.stun_time = ks.stun
		kart.slip_time = ks.slip
		kart.dirt = ks.dirt
		kart.drift.active = ks.drift_active
		kart.drift.direction = ks.drift_dir
		kart.drift.level = ks.drift_level
		kart.nitro.burning = ks.nitro_burning


# --- Thrown items (visual only on clients) ---

func _build_projectiles() -> Array[NetCodec.ProjectileState]:
	var out: Array[NetCodec.ProjectileState] = []
	for p in race.projectiles:
		if not is_instance_valid(p) or not p.is_inside_tree():
			continue
		var t := ItemPool.PROJECTILE_IDS.find(p.item_id)
		if t < 0:
			continue
		var ps := NetCodec.ProjectileState.new()
		ps.id = p.net_id
		ps.type = t
		ps.position = p.global_position
		ps.yaw = p.global_rotation.y
		out.append(ps)
	return out


func _on_projectiles(data: PackedByteArray) -> void:
	var seen := {}
	for ps in NetCodec.decode_projectiles(data):
		seen[ps.id] = true
		var node: ItemProjectile = _proj_nodes.get(ps.id)
		if node == null or not is_instance_valid(node):
			if ps.type >= ItemPool.PROJECTILE_IDS.size():
				continue
			node = ItemPool.create_projectile(ItemPool.PROJECTILE_IDS[ps.type])
			if node == null:
				continue
			node.visual_only = true
			race.add_child(node)
			node.global_position = ps.position
			_proj_nodes[ps.id] = node
		node.net_target = ps.position
		node.net_yaw = ps.yaw
	for id in _proj_nodes.keys():
		if not seen.has(id):
			var n: Node = _proj_nodes[id]
			if is_instance_valid(n):
				n.queue_free()
			_proj_nodes.erase(id)
