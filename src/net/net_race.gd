class_name NetRace
extends Node
## In-race netcode, added to the race scene when a session is online. See docs/NETCODE.md.
##
## Host: runs the full simulation (RaceManager, bots, items). Every remote human's kart is fed from a
## `NetInputBuffer`, one client tick per host tick. Sends a snapshot of every kart at 30 Hz and
## forwards race events reliably. The countdown starts once everybody has loaded the track.
##
## Client: drives only its own karts (prediction) and runs ahead of the host by the round trip, so an
## input arrives at the host just in time. The race clock, moving obstacles and all other karts are
## carried forward to that same moment, so what the player sees and bumps into is what the host will
## compute. RaceManager is not stepped; places, laps, items and coins are mirrored from snapshots.
## The own kart is reconciled against the host state at the acknowledged input tick.

const TICK := 1.0 / 60.0
const SNAPSHOT_EVERY := 2          # physics ticks between snapshots (60 / 2 = 30 Hz)
const PICKUP_EVERY := 4             # 15 Hz
const BATTLE_EVERY := 6             # 10 Hz
const INPUT_REDUNDANCY := 4        # commands per packet, covers lost packets
const LOAD_TIMEOUT := 40.0          # seconds the host waits for slow machines before the countdown
const SETTLE_SECONDS := 0.7         # after everybody loaded: clocks and buffers settle
const OFFSET_DECAY := 10.0          # per second: how fast a wrong guess about a rival is blended out
const OFFSET_MAX := 10.0            # metres, larger errors are respawns
const TELEPORT_DISTANCE := 8.0
const PICKUP_GUESS_TICKS := 40      # a box we just drove through stays hidden until the host answers
const PROJECTILE_IDLE_SENDS := 8    # empty packets after the last projectile vanished
const POPUP_RANGE := 2.6

## Runs before RaceManager and the karts in every physics tick.
class PreStep:
	extends Node
	var action: Callable

	func _init() -> void:
		process_physics_priority = -100

	func _physics_process(delta: float) -> void:
		action.call(delta)


var race: RaceManager
var battle: BattleMode                   # set before setup() in battle modes
var props: Array = []                    # breakable track props, same order everywhere; set before setup()
var karts: Dictionary = {}               # kart_id -> KartBody
var local_ids: Array[int] = []           # karts controlled on this machine
var remote_owner: Dictionary = {}        # host only: kart_id -> peer id
var is_host := false
var tick := 0
## Debug network overlay: prediction corrections of the local karts since the race started.
var debug_stats := {"ignored": 0, "smoothed": 0, "snapped": 0, "last_error": 0.0, "lead_ms": 0.0}

# Host
var _buffers: Dictionary = {}            # kart_id -> NetInputBuffer
var _absent: Dictionary = {}             # kart_id -> peer id of a human who lost the connection
var _wait_time := 0.0
var _settle := 0.0
var _idle_sends := 0
# Client
var _interp := NetInterp.new()
var _queue: Array[NetCodec.Snapshot] = []
var _recon: Dictionary = {}              # kart_id -> NetReconcile
var _history: Dictionary = {}            # kart_id -> Array[InputCmd]
var _puppets: Dictionary = {}            # kart_id -> true
var _off_pos: Dictionary = {}            # kart_id -> Vector3, shown minus predicted position
var _off_rot: Dictionary = {}            # kart_id -> Quaternion
var _have_offset := false
var _tick_offset := 0                    # host tick = own tick + this
var _lead := 0.0                         # seconds we drive ahead of the newest snapshot
var _clock := 0.0                        # predicted race time, negative during the countdown
var _went := false
var _go_tick := 0
var _last_tick_shown := -1
var _synced := false                     # first snapshot applied (no lap / place events before that)
var _finished_seen: Dictionary = {}
var _finish_wait: Dictionary = {}        # kart_id -> snapshots that said "finished" without the event
var _hidden_pickups: Dictionary = {}     # index -> tick until which our guess hides it
var _proj_nodes: Dictionary = {}         # projectile id -> visual-only ItemProjectile
var _proj_last: Dictionary = {}          # projectile id -> [tick, position]
var _tight := false
var _wait_layer: CanvasLayer


func setup(race_manager: RaceManager, kart_map: Dictionary, local: Array[int], owners: Dictionary, host: bool) -> void:
	race = race_manager
	karts = kart_map
	local_ids = local
	remote_owner = owners
	is_host = host
	process_physics_priority = 100        # after karts and RaceManager have stepped this tick
	var pre := PreStep.new()
	pre.name = "PreStep"
	pre.action = _pre_step
	add_child(pre)
	for id in karts:
		karts[id].input_locked = true     # nobody moves before the common countdown
	_build_wait_label()
	var net := NetSession
	if is_host:
		net.input_received.connect(_on_input_received)
		net.respawn_requested.connect(_on_respawn_requested)
		net.racer_left.connect(_on_racer_left)
		net.racer_loaded.connect(_on_racer_loaded)
		_forward_events()
		for id in remote_owner:
			karts[id].use_local_input = false
			_buffers[id] = NetInputBuffer.new()
		return
	for id in local_ids:
		_recon[id] = NetReconcile.new()
		_history[id] = [] as Array[NetCodec.InputCmd]
	race.net_client = true
	race.set_physics_process(false)
	net.snapshot_received.connect(_on_snapshot)
	net.projectiles_received.connect(_on_projectiles)
	net.pickups_received.connect(_on_pickups)
	net.battle_received.connect(_on_battle)
	net.event_received.connect(_on_event)
	for pk in race.pickups:
		pk.net_driven = true
	for id in karts:
		if not local_ids.has(id):
			_make_puppet(karts[id])
	net.report_loaded()


# --- Per physics tick ---

func _pre_step(delta: float) -> void:
	tick += 1
	if is_host:
		_host_pre_step(delta)
	else:
		_client_pre_step(delta)


func _physics_process(delta: float) -> void:
	if is_host:
		_host_step()
	else:
		_client_step(delta)
	_wait_layer.visible = race.state == RaceManager.State.WAITING
	var tight := race.state == RaceManager.State.RACING
	if tight != _tight:
		# Notice a dead connection fast while driving, but be patient with machines that are loading.
		_tight = tight
		NetSession.set_tight_timeouts(tight)


# --- Host ---

func _host_pre_step(delta: float) -> void:
	if race.state == RaceManager.State.WAITING:
		_wait_time += delta
		_settle = _settle + delta if NetSession.everyone_loaded() else 0.0
		if _settle >= SETTLE_SECONDS or _wait_time >= LOAD_TIMEOUT:
			race.start_countdown()
	for id in remote_owner:
		var buffer: NetInputBuffer = _buffers[id]
		var inp: KartInput = karts[id].input
		for cmd in buffer.step():
			NetCodec.apply_cmd(cmd, inp)
		if buffer.should_coast():
			inp.clear()


func _host_step() -> void:
	# Edge-triggered buttons of remote karts were consumed this tick.
	for id in remote_owner:
		var inp: KartInput = karts[id].input
		inp.use_item = false
		inp.trick = false
	if tick % SNAPSHOT_EVERY == 0:
		NetSession.send_unreliable(0, &"net_snapshot", NetCodec.encode_snapshot(_build_snapshot()))
		var projectiles := _build_projectiles()
		_idle_sends = _idle_sends + 1 if projectiles.is_empty() else 0
		if _idle_sends <= PROJECTILE_IDLE_SENDS:
			NetSession.send_unreliable(0, &"net_projectiles", NetCodec.encode_projectiles(projectiles))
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
		ks.ack_tick = _buffers[k.kart_id].play if _buffers.has(k.kart_id) else 0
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
		ks.rocket = r.rocket_time > 0.0
		ks.tow_id = k.tow_target.kart_id if k.tow_target != null else NetCodec.NO_KART
		s.karts.append(ks)
	return s


func _on_input_received(peer_id: int, data: PackedByteArray) -> void:
	var packet := NetCodec.decode_inputs(data)
	var id: int = packet["kart_id"]
	if remote_owner.get(id, -1) != peer_id or not _buffers.has(id):
		return                              # not this peer's kart: ignore
	var buffer: NetInputBuffer = _buffers[id]
	for cmd: NetCodec.InputCmd in packet["cmds"]:
		buffer.push(cmd)


func _on_respawn_requested(peer_id: int, kart_id: int) -> void:
	if remote_owner.get(kart_id, -1) != peer_id:
		return
	var r := race.racer_for(kart_id)
	if r != null and race.state == RaceManager.State.RACING and r.finish_time < 0.0 and not r.eliminated:
		race.respawn(r)


## A player lost the connection: a bot takes over the kart until they are back.
func _on_racer_left(peer_id: int) -> void:
	for id: int in remote_owner.keys():
		if remote_owner[id] != peer_id:
			continue
		remote_owner.erase(id)
		_buffers.erase(id)
		_absent[id] = peer_id
		var kart: KartBody = karts[id]
		kart.input.clear()
		var r := race.racer_for(id)
		if r != null and r.bot == null:
			r.bot = BotDriver.new(BotDriver.Difficulty.NORMAL, 1000 + id)
			r.bot.rubber_scale = NetSession.ONLINE_RUBBER


## A returning player finished loading: hand the kart back. `old_id` is the peer id before the drop.
func _on_racer_loaded(peer_id: int, old_id: int) -> void:
	for id: int in _absent.keys():
		if _absent[id] != old_id:
			continue
		_absent.erase(id)
		remote_owner[id] = peer_id
		_buffers[id] = NetInputBuffer.new()
		var kart: KartBody = karts[id]
		kart.input.clear()
		var r := race.racer_for(id)
		if r != null and r.finish_time < 0.0:
			r.bot = null
		elif r != null:
			r.autopilot = true


func _forward_events() -> void:
	EventBus.item_received.connect(_fwd_named.bind(&"item_received"))
	EventBus.item_used.connect(_fwd_named.bind(&"item_used"))
	EventBus.kart_hit.connect(_fwd_named.bind(&"kart_hit"))
	EventBus.item_effect_started.connect(_fwd_named.bind(&"item_effect_started"))
	EventBus.kart_respawned.connect(_fwd_kart.bind(&"kart_respawned"))
	EventBus.kart_trick_performed.connect(_fwd_kart.bind(&"kart_trick_performed"))
	EventBus.kart_hit_by.connect(func(victim: int, attacker: int, source: StringName) -> void:
		_send_event(&"kart_hit_by", [victim, attacker, source]))
	EventBus.kart_boosted.connect(func(kart_id: int, level: int) -> void:
		if level >= 3:                      # items; smaller boosts are predicted on the clients
			_send_event(&"kart_boosted", [kart_id, level]))
	EventBus.race_finished.connect(func(kart_id: int, place: int) -> void:
		var r := race.racer_for(kart_id)
		_send_event(&"race_finished", [kart_id, place, r.finish_time if r != null else race.race_time]))
	EventBus.comic_popup_requested.connect(_fwd_popup)
	for i in props.size():
		props[i].broken.connect(_fwd_prop.bind(i))


func _send_event(kind: StringName, args: Array) -> void:
	NetSession.send_event(kind, args)


func _fwd_named(kart_id: int, arg: StringName, kind: StringName) -> void:
	_send_event(kind, [kart_id, arg])


func _fwd_kart(kart_id: int, kind: StringName) -> void:
	_send_event(kind, [kart_id])


func _fwd_prop(_kind: int, _position: Vector3, index: int) -> void:
	_send_event(&"prop_broken", [index])


## Lettering is only shown right at the viewer's own kart, so it goes to that player alone.
func _fwd_popup(word: StringName, position: Vector3) -> void:
	if battle != null:
		return                              # battle clients create theirs from the battle packet
	for id: int in remote_owner:
		if karts[id].global_position.distance_to(position) < POPUP_RANGE:
			NetSession.send_event(&"popup", [id, word], remote_owner[id])


# --- Client ---

func _client_pre_step(delta: float) -> void:
	if race.state == RaceManager.State.COUNTDOWN or race.state == RaceManager.State.RACING:
		_clock += delta
	for snap in _queue:
		_apply_snapshot(snap)
	_queue.clear()
	if race.state != RaceManager.State.WAITING:
		race.countdown_left = maxf(-_clock, 0.0)
		race.race_time = maxf(_clock, 0.0)
	if race.state == RaceManager.State.COUNTDOWN:
		var t := int(ceil(race.countdown_left))
		if t != _last_tick_shown and t > 0:
			_last_tick_shown = t
			EventBus.race_countdown_tick.emit(t)
	elif race.state == RaceManager.State.RACING:
		for id in local_ids:
			if not _puppets.has(id):
				race.step_predicted(race.racer_for(id), delta)
		_guess_pickups()


func _client_step(delta: float) -> void:
	if race.state == RaceManager.State.COUNTDOWN:
		for id in local_ids:
			race.track_start_press(race.racer_for(id))
		if _clock >= 0.0:
			_local_go()
	for id in local_ids:
		var kart: KartBody = karts[id]
		var hist: Array[NetCodec.InputCmd] = _history[id]
		hist.append(NetCodec.InputCmd.from_input(tick, kart.input, kart.mirror_steer))
		while hist.size() > INPUT_REDUNDANCY:
			hist.pop_front()
		# Puppets keep sending too: the acknowledged ticks drive our clock.
		NetSession.send_unreliable(1, &"net_inputs", NetCodec.encode_inputs(id, hist))
		if not _puppets.has(id):
			_recon[id].record(tick, kart.global_position, kart.linear_velocity,
					kart.global_transform.basis.get_rotation_quaternion())
	_update_puppets(delta)


## GO on the predicted clock: our first inputs reach the host exactly when it says GO.
func _local_go() -> void:
	_went = true
	_go_tick = tick
	race.state = RaceManager.State.RACING
	for id in karts:
		karts[id].input_locked = false
	for id in local_ids:
		if not _puppets.has(id):
			race.launch(race.racer_for(id))
	EventBus.race_started.emit()


## Client: request a respawn of an own kart (the host owns the checkpoint data).
func request_respawn(kart_id: int) -> void:
	NetSession.request_respawn(kart_id)


func _host_now() -> float:
	if _have_offset:
		return float(tick + _tick_offset)
	return float(_interp.latest().host_tick) if _interp.latest() != null else 0.0


func _on_snapshot(data: PackedByteArray) -> void:
	_queue.append(NetCodec.decode_snapshot(data))     # applied in the next physics tick


func _apply_snapshot(snap: NetCodec.Snapshot) -> void:
	if _interp.latest() != null and snap.host_tick <= _interp.latest().host_tick:
		return
	var before := _interp.predict(_host_now())
	for ks in snap.karts:
		if local_ids.has(ks.kart_id) and ks.ack_tick > 0:
			_have_offset = true
			_tick_offset = snap.host_tick - ks.ack_tick
			_lead = float(maxi(0, tick - ks.ack_tick)) * TICK
			debug_stats["lead_ms"] = _lead * 1000.0
			break
	_interp.push(snap, Time.get_ticks_msec() / 1000.0)
	var after := _interp.predict(_host_now())
	for id in _puppets:
		if before.has(id) and after.has(id):
			var a: NetCodec.KartState = before[id]
			var b: NetCodec.KartState = after[id]
			_set_offset(id, (_off_pos.get(id, Vector3.ZERO) as Vector3) + a.position - b.position,
					(_off_rot.get(id, Quaternion.IDENTITY) as Quaternion) * a.rotation * b.rotation.inverse())
	_apply_race_state(snap)
	var items := ItemPool.active_items()
	for ks in snap.karts:
		if not karts.has(ks.kart_id):
			continue
		var kart: KartBody = karts[ks.kart_id]
		var r := race.racer_for(ks.kart_id)
		if r == null:
			continue
		_mirror_racer(r, ks, items, snap.race_time)
		kart.tow_target = karts.get(ks.tow_id)
		if not local_ids.has(ks.kart_id):
			continue
		# The host drives our kart for a while (Rally Rocket) or for good (finished, out of the battle).
		var driven := ks.rocket or (ks.finished and ks.autopilot) or r.eliminated
		if driven and not _puppets.has(ks.kart_id):
			_make_puppet(kart)
			var target: NetCodec.KartState = after[ks.kart_id]
			_set_offset(ks.kart_id, kart.global_position - target.position,
					kart.global_transform.basis.get_rotation_quaternion() * target.rotation.inverse())
		elif not driven and _puppets.has(ks.kart_id):
			_release_puppet(kart, after[ks.kart_id])
		elif not driven:
			_reconcile(kart, ks)
			_apply_local_status(kart, ks)
	_synced = true


func _apply_race_state(snap: NetCodec.Snapshot) -> void:
	match snap.state:
		RaceManager.State.COUNTDOWN:
			_sync_clock(-snap.countdown + _lead)
			if race.state == RaceManager.State.WAITING:
				race.state = RaceManager.State.COUNTDOWN
				EventBus.race_countdown_started.emit(int(ceil(snap.countdown)))
		RaceManager.State.RACING:
			_sync_clock(snap.race_time + _lead)
			if not _went:                       # joined a running race again
				_local_go()
		RaceManager.State.FINISHED:
			if not _went:
				_local_go()
			_clock = snap.race_time
			race.state = RaceManager.State.FINISHED


## Pulls the predicted race clock to `target`: gently, so moving obstacles do not jerk.
func _sync_clock(target: float) -> void:
	var diff := target - _clock
	_clock = target if absf(diff) > 0.25 else _clock + diff * 0.1


func _mirror_racer(r: RaceManager.Racer, ks: NetCodec.KartState, items: Array[ItemData], time: float) -> void:
	var id := ks.kart_id
	if ks.place != r.place:
		r.place = ks.place
		if _synced:
			EventBus.position_changed.emit(id, ks.place)
	if ks.wrong_way != r.wrong_way:
		r.wrong_way = ks.wrong_way
		EventBus.kart_wrong_way.emit(id, ks.wrong_way)
	r.autopilot = ks.autopilot
	if not r.progress.finished and ks.lap - 1 > r.progress.laps_done:
		_complete_lap(r, ks.lap - 1, time)
	if ks.finished and not _finished_seen.has(id):
		# Normally the reliable event carries the exact time; this covers a finish before we (re)joined.
		_finish_wait[id] = int(_finish_wait.get(id, 0)) + 1
		if not _synced or int(_finish_wait[id]) > 60:
			_finish_racer(r, ks.place, time)
	var kart := r.kart
	if ks.coins != kart.coins:
		var gained := ks.coins > kart.coins
		kart.coins = ks.coins
		if gained and _synced:
			EventBus.coin_collected.emit(id, ks.coins)
	if not r.items.rolling:
		if ks.item_idx != NetCodec.NO_ITEM and ks.item_idx < items.size():
			r.items.held = items[ks.item_idx]
			r.items.display = r.items.held
		elif r.items.held != null:
			r.items.clear()


func _complete_lap(r: RaceManager.Racer, laps_done: int, time: float) -> void:
	r.progress.laps_done = laps_done
	var lap_time := time - r.progress.lap_start_time
	r.progress.lap_start_time = time
	if not _synced:
		return
	r.lap_times.append(lap_time)
	r.progress.best_lap = minf(r.progress.best_lap, lap_time)
	EventBus.lap_completed.emit(r.kart.kart_id, laps_done, lap_time)


func _finish_racer(r: RaceManager.Racer, place: int, time: float) -> void:
	var id := r.kart.kart_id
	if _finished_seen.has(id):
		return
	_finished_seen[id] = true
	var total := r.progress.total_laps
	if battle == null and r.progress.laps_done == total - 1:
		_complete_lap(r, total, time)
	r.progress.laps_done = total
	r.progress.finished = true
	r.finish_time = time
	r.place = place
	EventBus.race_finished.emit(id, place)


## Host-driven status effects on our predicted kart. The host timers are `_lead` seconds old when we
## compare them with our own present.
func _apply_local_status(kart: KartBody, ks: NetCodec.KartState) -> void:
	var stun := ks.stun - _lead
	if ks.stun <= 0.0:
		kart.stun_time = 0.0
	elif stun > kart.stun_time + 0.1:
		kart.start_spin(stun)
	if ks.slip - _lead > kart.slip_time + 0.1:
		kart.slip_time = ks.slip - _lead
	kart.shield_time = maxf(ks.shield - _lead, 0.05) if ks.shield > 0.0 else 0.0
	if ks.stun <= 0.0:
		kart.boost_time = maxf(kart.boost_time, ks.boost - _lead)
	if absf(ks.dirt - kart.dirt) > 0.15:
		kart.dirt = ks.dirt                 # an item washed or splashed us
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
	var dvel: Vector3 = res["dvel"]
	var drot: Quaternion = res["drot"]
	if res["action"] == NetReconcile.Action.SNAP:
		debug_stats["snapped"] += 1
		debug_stats["last_error"] = dpos.length()
	else:
		debug_stats["smoothed"] += 1
		debug_stats["last_error"] = dpos.length() / NetReconcile.SMOOTH_FACTOR
	var velocity := kart.linear_velocity + dvel
	var xf := Transform3D(Basis(drot) * kart.global_transform.basis, kart.global_position + dpos)
	xf.basis = xf.basis.orthonormalized()
	if dpos.length() > TELEPORT_DISTANCE:
		# Respawn: the inputs since then moved a kart that was somewhere else, start from the host state.
		xf = Transform3D(Basis(ks.rotation), ks.position)
		velocity = ks.velocity
		kart.teleport_to(xf)
		rec.clear()
	else:
		kart.global_transform = xf
		rec.shift_history(dpos, dvel, drot)
	kart.linear_velocity = velocity


# --- Client: pickups ---

## Hides a box or coin the moment our own kart drives through it, the host confirms it later.
func _guess_pickups() -> void:
	for id in local_ids:
		var r := race.racer_for(id)
		if r == null or _puppets.has(id):
			continue
		var pos := r.kart.global_position
		for i in race.pickups.size():
			var p := race.pickups[i]
			if not p.active or absf(pos.y - p.global_position.y) > 3.0:
				continue
			if p.kind == Pickup.Kind.ITEM_BOX and not r.items.can_receive():
				continue
			var d := pos - p.global_position
			d.y = 0.0
			if d.length_squared() <= p.radius * p.radius:
				p.active = false
				_hidden_pickups[i] = tick + PICKUP_GUESS_TICKS


func _on_pickups(data: PackedByteArray) -> void:
	NetCodec.apply_pickups(data, race.pickups)
	for i: int in _hidden_pickups.keys():
		if tick > int(_hidden_pickups[i]):
			_hidden_pickups.erase(i)
		elif i < race.pickups.size():
			race.pickups[i].active = false


func _on_battle(data: PackedByteArray) -> void:
	if battle != null:
		battle.net_apply(data)


func _on_event(kind: StringName, args: Array) -> void:
	if args.is_empty():
		return
	var kart_id := int(args[0])
	var arg := StringName(str(args[1])) if args.size() > 1 else &""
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
		&"kart_hit_by":
			if args.size() > 2:
				EventBus.kart_hit_by.emit(kart_id, int(args[1]), StringName(str(args[2])))
		&"kart_boosted":
			# The start boost of an own kart was already played on our predicted GO.
			if args.size() > 1 and not (local_ids.has(kart_id) and tick - _go_tick < 90):
				EventBus.kart_boosted.emit(kart_id, int(args[1]))
		&"kart_respawned":
			EventBus.kart_respawned.emit(kart_id)
		&"kart_trick_performed":
			if not local_ids.has(kart_id):
				EventBus.kart_trick_performed.emit(kart_id)
		&"item_effect_started":
			EventBus.item_effect_started.emit(kart_id, arg)
		&"race_finished":
			var fr := race.racer_for(kart_id)
			if fr != null and args.size() > 2:
				_finish_racer(fr, int(args[1]), float(args[2]))
		&"popup":
			if karts.has(kart_id):
				EventBus.comic_popup_requested.emit(arg, karts[kart_id].global_position + Vector3.UP * 1.5)
		&"prop_broken":
			if kart_id >= 0 and kart_id < props.size() and is_instance_valid(props[kart_id]):
				props[kart_id].smash(Vector3.ZERO)     # no effect if it already broke here


# --- Puppets ---

func _make_puppet(kart: KartBody) -> void:
	_puppets[kart.kart_id] = true
	kart.net_puppet = true
	kart.input.clear()
	kart.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	kart.freeze = true


## Our kart is ours again. It already sits on the predicted timeline, so driving just continues.
func _release_puppet(kart: KartBody, state: NetCodec.KartState) -> void:
	_puppets.erase(kart.kart_id)
	_off_pos.erase(kart.kart_id)
	_off_rot.erase(kart.kart_id)
	kart.net_puppet = false
	kart.freeze = false
	kart.linear_velocity = state.velocity
	kart.angular_velocity = Vector3.ZERO
	kart.drift.cancel()
	_recon[kart.kart_id].clear()


func _set_offset(id: int, pos: Vector3, rot: Quaternion) -> void:
	if pos.length() > OFFSET_MAX:
		pos = Vector3.ZERO
		rot = Quaternion.IDENTITY
	rot = rot.normalized()
	_off_pos[id] = pos
	_off_rot[id] = rot if rot.w >= 0.0 else -rot


func _process(delta: float) -> void:
	if is_host:
		return
	# The item roulette is presentation only and runs locally.
	for r in race.racers:
		r.items.update(delta)


func _update_puppets(delta: float) -> void:
	var states := _interp.predict(_host_now())
	var keep := exp(-OFFSET_DECAY * delta)
	for id in _puppets:
		if not states.has(id):
			continue
		var ks: NetCodec.KartState = states[id]
		var kart: KartBody = karts[id]
		var off_pos: Vector3 = (_off_pos.get(id, Vector3.ZERO) as Vector3) * keep
		var off_rot: Quaternion = Quaternion.IDENTITY.slerp(_off_rot.get(id, Quaternion.IDENTITY), keep)
		_off_pos[id] = off_pos
		_off_rot[id] = off_rot
		var jumped := kart.global_position.distance_to(ks.position + off_pos) > TELEPORT_DISTANCE
		kart.global_transform = Transform3D(Basis((off_rot * ks.rotation).normalized()), ks.position + off_pos)
		if jumped:
			kart.reset_physics_interpolation()     # respawn: do not streak across the track
		var fwd := -kart.global_transform.basis.z
		kart.linear_velocity = ks.velocity
		kart.forward_speed = ks.velocity.dot(fwd)
		kart.lateral_speed = ks.velocity.dot(kart.global_transform.basis.x)
		kart.grounded_wheels = ks.grounded
		for w in kart.wheel_contact.size():
			kart.wheel_contact[w] = w < ks.grounded
		kart.boost_time = ks.boost
		kart.shield_time = ks.shield
		kart.fx.mirror_flags(ks.fx)
		kart.stun_time = ks.stun
		kart.slip_time = ks.slip
		kart.dirt = ks.dirt
		kart.drift.active = ks.drift_active
		kart.drift.direction = ks.drift_dir if ks.drift_active else 0.0
		if kart.drift.level != ks.drift_level:
			kart.drift.level = ks.drift_level
			EventBus.kart_drift_level_changed.emit(id, ks.drift_level)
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
		var node: ItemProjectile = null
		if _proj_nodes.has(ps.id) and is_instance_valid(_proj_nodes[ps.id]):
			node = _proj_nodes[ps.id]
		var velocity := Vector3.ZERO
		if _proj_last.has(ps.id):
			var last: Array = _proj_last[ps.id]
			var seconds := float(tick - int(last[0])) * TICK
			if seconds <= 0.0:
				continue                        # two packets in one tick: the next one brings the speed
			velocity = (ps.position - (last[1] as Vector3)) / seconds
			if node != null and velocity.length() > 0.5:
				velocity = node.net_velocity.lerp(velocity, 0.5) if node.net_velocity != Vector3.ZERO else velocity
			velocity = velocity.limit_length(120.0)
		_proj_last[ps.id] = [tick, ps.position]
		if node == null:
			if ps.type >= ItemPool.PROJECTILE_IDS.size():
				continue
			node = ItemPool.create_projectile(ItemPool.PROJECTILE_IDS[ps.type])
			if node == null:
				continue
			node.visual_only = true
			race.add_child(node)
			node.global_position = ps.position
			_proj_nodes[ps.id] = node
		# Same moment as the karts around it: ahead of the packet by our lead.
		node.net_velocity = velocity
		node.net_target = ps.position + velocity * minf(_lead, 0.25)
		node.net_yaw = ps.yaw
	for id in _proj_nodes.keys():
		if not seen.has(id):
			if is_instance_valid(_proj_nodes[id]):
				(_proj_nodes[id] as ItemProjectile).net_vanish()
			_proj_nodes.erase(id)
			_proj_last.erase(id)


func _build_wait_label() -> void:
	_wait_layer = CanvasLayer.new()
	_wait_layer.layer = 15
	add_child(_wait_layer)
	var label := Label.new()
	label.text = tr("NET_WAIT_PLAYERS")
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.add_theme_font_size_override("font_size", 44)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 12)
	_wait_layer.add_child(label)
