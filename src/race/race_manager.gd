class_name RaceManager
extends Node
## Runs one race: countdown, start boost, laps/checkpoints, positions, respawns, wrong-way
## detection, bots, item boxes and item use, coins and slipstream. Everything is stepped from
## `_physics_process` in a fixed order so the same inputs give the same race (netcode, M4).

enum State { WAITING, COUNTDOWN, RACING, FINISHED }

const COUNTDOWN_SECONDS := 3.0
const GATE_COUNT := 8
const OFF_TRACK_DISTANCE := 45.0
const FALL_DEPTH := 6.0   # respawn once the kart is this far below the track surface
const STUCK_SECONDS := 4.0
const FLIPPED_SECONDS := 2.0
const WRONG_WAY_WARN := 1.0
const WRONG_WAY_RESPAWN := 7.0
const FINISH_GRACE := 45.0      # seconds after the first finisher until the race is closed

## Per-kart race state.
class Racer extends RefCounted:
	var kart: KartBody
	var progress: RaceProgress
	var items := KartItems.new()
	var bot: BotDriver = null
	var autopilot := false          # a human who finished is driven by a bot
	var seg := 0
	var place := 1
	var wrong_way_time := 0.0
	var wrong_way := false
	var stuck_time := 0.0
	var flipped_time := 0.0
	var finish_time := -1.0
	var team := -1                  # team index in team modes, -1 = solo
	var tow_target: Racer = null    # Tow Rope: kart being followed
	var tow_time := 0.0
	var rocket_time := 0.0          # Rally Rocket: seconds of AI-flown, invulnerable rocket flight left
	var rocket_bot: BotDriver = null
	var nitro_queue := 0            # Triple Nitro: boosts still to fire
	var nitro_gap := 0.0
	var press_left := INF           # seconds before GO when the throttle was first pressed
	var prev_held := false          # throttle state of the last countdown frame (edge detection)
	var lap_times: Array[float] = []
	var lane: ShortcutLane = null   # shortcut lane the kart is on (null: main road)
	var lane_y := 0.0               # height of that lane below the kart
	var eliminated := false         # battle mode: out of the match, frozen and skipped

const TOW_SECONDS := 4.0
const ROCKET_SECONDS := 4.5
const TRIPLE_NITRO_GAP := 1.5
const CHAOS_SECONDS := 10.0

var state: State = State.WAITING
var path: TrackPath
var laps := 3
var race_time := 0.0
var countdown_left := 0.0
var racers: Array[Racer] = []
## Team modes roll team-only items (Radio Call). Set by the mode before the race starts.
var team_mode := false
var projectiles: Array[ItemProjectile] = []   # live thrown items (host), replicated to clients
var _next_proj_id := 1
var pickups: Array[Pickup] = []
## Set by the track loader (GlbTrack): fall limit, respawn markers, grid and item box markers.
var kill_y := -10.0
var respawn_points: Array[Dictionary] = []      # {seg: int, pos: Vector3}, sorted by seg
var grid_points: Array[Transform3D] = []
var item_box_points: Array[Vector3] = []
var rng := RandomNumberGenerator.new()
## Shortcut stretch (segment indices on the centerline, -1 = none). Inside it the wrong-way check is off
## (the lane runs across the bend, not along the path) and the lane itself is slow and rough.
var shortcut_from := -1
var shortcut_to := -1
var shortcut_lanes: Array[ShortcutLane] = []   # set by the track loader; replaces the two values above
const SHORTCUT_SPEED_CAP := 0.5        # share of top speed on the lane (only a boost lifts the cap)
const SHORTCUT_SCRUB := 1.6            # extra deceleration (m/s^2 per m/s over the cap, smoothed) on the lane

## Battle modes: Callable(kart: KartBody) -> Variant (Vector3 goal or null). Bots drive straight to the goal.
var bot_goal: Callable = Callable()
var _karts: Array = []            # Array[KartBody] shared with projectiles
var _last_tick := -1
var _first_finish_time := -1.0
var _finished_count := 0


func _init() -> void:
	rng.seed = 12345


func setup(track_path: TrackPath, lap_count := 3, seed_value := 12345) -> void:
	path = track_path
	laps = lap_count
	rng.seed = seed_value


## Registers a kart. `bot_level` < 0 means human controlled.
func add_racer(kart: KartBody, bot_level := -1) -> Racer:
	var r := Racer.new()
	r.kart = kart
	r.progress = RaceProgress.new(path.span(), GATE_COUNT, laps, path.open)
	if bot_level >= 0:
		r.bot = BotDriver.new(bot_level as BotDriver.Difficulty, 1000 + kart.kart_id)
		kart.use_local_input = false
	racers.append(r)
	_karts.append(kart)
	r.seg = path.nearest_index(kart.global_position)
	r.progress.update(path.segment_position(kart.global_position, r.seg), 0.0)
	return r


func add_pickup(p: Pickup) -> void:
	pickups.append(p)
	add_child(p)


## Lays out item boxes and coins along the track.
const ITEM_ROWS := 16           # item box rows spread over the whole track (Mario Kart style)
const ITEM_ROW_MIN_GAP := 10.0  # skip generated rows closer than this to a hand-placed box


func populate_pickups() -> void:
	var placed: Array[Vector3] = []
	for p in item_box_points:
		add_pickup(Pickup.make(Pickup.Kind.ITEM_BOX, p + Vector3.UP * 0.1))
		placed.append(p)
	var span := path.span()
	var step := maxi(1, span / ITEM_ROWS)
	var lane_w := minf(4.5, path.half_width * 0.55)
	for row in ITEM_ROWS:
		var s := 8 + row * step
		if item_box_points.is_empty() and s >= 42 and s <= 47:
			s += 6      # keep boxes off the jump ramp
		var center := _road_point(s, 0.0)
		var near := false
		for p in placed:
			if p.distance_to(center) < ITEM_ROW_MIN_GAP:
				near = true
				break
		if near:
			continue
		for lane in [-lane_w, 0.0, lane_w]:
			add_pickup(Pickup.make(Pickup.Kind.ITEM_BOX, _road_point(s, lane)))
	_populate_coins()


func _populate_coins() -> void:
	for group in 8:
		var s0 := 4 + group * (path.span() / 8)
		for k in 5:
			var s := s0 + k * 2
			if s >= 40 and s <= 50:
				continue
			add_pickup(Pickup.make(Pickup.Kind.COIN, _road_point(s, sin(float(k) * 0.9) * 3.0)))


func _road_point(seg: int, lateral: float) -> Vector3:
	return path.point(seg) + path.right(seg) * lateral + Vector3.UP * 0.1


## Start grid: two karts per row, `slot` 0 = pole position. Returns a transform behind the line.
func grid_transform(slot: int) -> Transform3D:
	if slot < grid_points.size():
		var g := grid_points[slot]
		return Transform3D(g.basis, g.origin + Vector3.UP * 1.0)
	var row := slot / 2
	var idx := -1 - row
	var lane := -2.6 if slot % 2 == 0 else 2.6
	var pos := path.point(idx) + path.right(idx) * lane + Vector3.UP * 1.0
	return Transform3D(Basis.looking_at(path.tangent(idx), Vector3.UP), pos)


func start_countdown(seconds := COUNTDOWN_SECONDS) -> void:
	countdown_left = seconds
	race_time = 0.0
	_last_tick = -1
	state = State.COUNTDOWN
	for r in racers:
		r.kart.input_locked = true
		r.press_left = r.bot.start_reaction() if r.bot != null else INF
	EventBus.race_countdown_started.emit(int(ceil(seconds)))


func standings() -> Array[KartBody]:
	var out: Array[KartBody] = []
	for r in _sorted():
		out.append(r.kart)
	return out


func racer_for(kart_id: int) -> Racer:
	for r in racers:
		if r.kart.kart_id == kart_id:
			return r
	return null


func _physics_process(delta: float) -> void:
	match state:
		State.COUNTDOWN:
			_step_countdown(delta)
		State.RACING:
			race_time += delta
			_step_race(delta)
		State.FINISHED:
			_step_race(delta)


func _step_countdown(delta: float) -> void:
	countdown_left -= delta
	var tick := int(ceil(maxf(countdown_left, 0.0)))
	if tick != _last_tick and tick > 0:
		_last_tick = tick
		EventBus.race_countdown_tick.emit(tick)
	for r in racers:
		if r.bot != null:
			continue
		# Time left on the countdown when the gas was pressed; released before GO = no start boost.
		var held := r.kart.input.throttle > 0.1
		if held and not r.prev_held:
			r.press_left = countdown_left
		elif r.prev_held and not held:
			r.press_left = INF
		r.prev_held = held
	if countdown_left <= 0.0:
		_go()


func _go() -> void:
	state = State.RACING
	for r in racers:
		r.kart.input_locked = false
		var result := StartBoost.evaluate(r.press_left)
		match result["kind"]:
			&"perfect":
				r.kart.grant_boost(result["seconds"])
				# Launch kick so the rocket start is felt right away, not only after the engine catches up.
				r.kart.apply_central_impulse(-r.kart.global_transform.basis.z * r.kart.mass * 4.0)
				EventBus.kart_boosted.emit(r.kart.kart_id, 3)
			&"stall":
				r.kart.stall_time = result["seconds"]
		EventBus.start_boost_result.emit(r.kart.kart_id, result["kind"])
	EventBus.race_started.emit()


func _step_race(delta: float) -> void:
	var order := _sorted()
	for r in racers:
		if not r.eliminated:
			_update_racer(r, delta, order)
			_update_tow(r, delta)
	_update_pickups()
	_update_places()
	_check_race_end()


func _update_racer(r: Racer, delta: float, order: Array[Racer]) -> void:
	var kart := r.kart
	r.seg = path.nearest_index(kart.global_position, r.seg, 12)
	var seg_pos := path.segment_position(kart.global_position, r.seg)
	var lane_pos := _update_lane(r)
	if lane_pos >= 0.0:
		seg_pos = lane_pos
		r.seg = int(lane_pos)
	var lap := r.progress.update(seg_pos, race_time)
	if lap > 0:
		var t := race_time - _sum(r.lap_times)
		r.lap_times.append(t)
		EventBus.lap_completed.emit(kart.kart_id, lap, t)
		if r.progress.finished and r.finish_time < 0.0:
			_finish(r)

	r.items.update(delta)
	_update_wrong_way(r, delta)
	_update_shortcut_penalty(r, delta)
	_update_respawn(r, delta)
	_update_slipstream(r, delta)

	# Bots (and humans who finished) are driven by AI.
	_update_rocket_and_nitro(r, delta)
	var drv: BotDriver = r.bot if r.bot != null else (r.rocket_bot if r.rocket_time > 0.0 else null)
	if drv != null and state != State.WAITING:
		var idx := order.find(r)
		var ahead := INF
		var behind := INF
		if idx > 0:
			ahead = kart.global_position.distance_to(order[idx - 1].kart.global_position)
			if order[idx - 1].progress.progress() < r.progress.progress():
				ahead = INF
		if idx >= 0 and idx < order.size() - 1:
			behind = kart.global_position.distance_to(order[idx + 1].kart.global_position)
		var item_id: StringName = r.items.held.id if r.items.held != null else &""
		if state == State.COUNTDOWN or kart.input_locked:
			kart.input.clear()
		else:
			var goal: Variant = bot_goal.call(kart) if bot_goal.is_valid() else null
			drv.update(delta, kart, path, r.seg, {"goal": goal, "ahead": ahead, "behind": behind, "item": item_id,
				"karts": _karts, "hazards": get_tree().get_nodes_in_group(&"bot_hazards"),
				"projectiles": get_tree().get_nodes_in_group(&"projectiles"), "position": idx + 1})

	# Item use.
	if kart.input.use_item and r.items.has_item() and not kart.input_locked and kart.stun_time <= 0.0:
		_use_item(r, r.items.take())
	if r.bot != null or r.rocket_time > 0.0:
		kart.input.use_item = false


func _finish(r: Racer) -> void:
	_finished_count += 1
	r.finish_time = race_time
	r.place = _finished_count
	if _first_finish_time < 0.0:
		_first_finish_time = race_time
	EventBus.race_finished.emit(r.kart.kart_id, r.place)
	if r.bot == null:
		# A finished human keeps rolling under AI control, like in Mario Kart.
		r.bot = BotDriver.new(BotDriver.Difficulty.NORMAL, 77)
		r.autopilot = true
		r.kart.use_local_input = false


## Ends a match (battle modes): everybody still running finishes in `order` (kart ids, best first).
func finish_in_order(order: Array[int]) -> void:
	for id in order:
		var r := racer_for(id)
		if r != null and r.finish_time < 0.0:
			_finish(r)
	for r in _sorted():
		if r.finish_time < 0.0:
			_finish(r)
	state = State.FINISHED


## Finds the shortcut lane the kart is on. Returns its race position there, -1 on the main road.
func _update_lane(r: Racer) -> float:
	var pos := r.kart.global_position
	var before := r.lane
	r.lane = null
	if shortcut_lanes.is_empty() or path.distance_to_line(pos, r.seg) < path.half_width * 0.9:
		return -1.0
	for l in shortcut_lanes:
		if l != before and not l.covers(r.seg, 3):
			continue
		var at := l.locate(pos)
		if at.z < ShortcutLane.REACH and pos.y > at.y - ShortcutLane.DROP:
			r.lane = l
			r.lane_y = at.y
			return l.segment_at(at.x)
	return -1.0


func _in_shortcut_zone(seg: int, margin := 0) -> bool:
	if not shortcut_lanes.is_empty():
		for l in shortcut_lanes:
			if l.covers(seg, margin):
				return true
		return false
	if shortcut_from < 0 or shortcut_to < 0:
		return false
	var n := path.count
	var span := posmod(shortcut_to - shortcut_from, n) + 2 * margin
	return posmod(seg - (shortcut_from - margin), n) <= span


## The lane cuts the bend but is narrow, rough and slow: off the main road inside the zone the kart
## is held to a share of its top speed, so the risk (no walls, loose surface) is paid for in time.
func _update_shortcut_penalty(r: Racer, delta: float) -> void:
	if r.lane == null and (not shortcut_lanes.is_empty() or not _in_shortcut_zone(r.seg)):
		return
	var kart := r.kart
	if kart.is_boosting():
		return          # shortcuts are only worth it with a boost
	if kart.grounded_wheels == 0 or r.lane == null and path.distance_to_line(kart.global_position, r.seg) < path.half_width * 0.9:
		return
	var cap := kart.stats.top_speed * SHORTCUT_SPEED_CAP
	var v := kart.linear_velocity
	var flat := Vector3(v.x, 0.0, v.z)
	var sp := flat.length()
	if sp > cap:
		var cut := minf(sp - cap, (sp - cap) * SHORTCUT_SCRUB * delta + 6.0 * delta)
		flat = flat.normalized() * (sp - cut)
		kart.linear_velocity = Vector3(flat.x, v.y, flat.z)


func _update_wrong_way(r: Racer, delta: float) -> void:
	var kart := r.kart
	var fwd := -kart.global_transform.basis.z
	var going_back := kart.forward_speed > 3.0 and fwd.dot(path.tangent(r.seg)) < -0.2 and not _in_shortcut_zone(r.seg, 4)
	if going_back:
		r.wrong_way_time += delta
	else:
		r.wrong_way_time = maxf(0.0, r.wrong_way_time - delta * 2.0)
	var now := r.wrong_way_time > WRONG_WAY_WARN
	if now != r.wrong_way:
		r.wrong_way = now
		EventBus.kart_wrong_way.emit(kart.kart_id, now)
	if r.wrong_way_time > WRONG_WAY_RESPAWN:
		respawn(r)


func _update_respawn(r: Racer, delta: float) -> void:
	if state != State.RACING:
		return
	var kart := r.kart
	var up := kart.global_transform.basis.y
	r.flipped_time = r.flipped_time + delta if up.y < 0.15 else 0.0
	if absf(kart.forward_speed) < 1.0 and race_time > 4.0 and kart.stall_time <= 0.0 and not kart.input_locked:
		r.stuck_time += delta
	else:
		r.stuck_time = 0.0
	var road_y := r.lane_y if r.lane != null else path.point(r.seg).y
	var off_track := r.lane == null and path.distance_to_line(kart.global_position, r.seg) > OFF_TRACK_DISTANCE
	if off_track or kart.global_position.y < kill_y or kart.global_position.y < road_y - FALL_DEPTH or r.flipped_time > FLIPPED_SECONDS or r.stuck_time > STUCK_SECONDS:
		if OS.get_cmdline_user_args().has("--debug-respawn"):
			print("[respawn] k%d t=%.1f seg=%d off=%s flip=%s stuck=%s speed=%.1f pos=%s thr=%.1f surf=%s gw=%d stun=%.1f slip=%.1f contacts=%s" % [kart.kart_id, race_time, r.seg, off_track, r.flipped_time > FLIPPED_SECONDS, r.stuck_time > STUCK_SECONDS, kart.forward_speed, kart.global_position.snapped(Vector3.ONE), kart.input.throttle, kart.surface.id, kart.grounded_wheels, kart.stun_time, kart.slip_time, kart.get_colliding_bodies().map(func(b): return str(b.name)) ])
		respawn(r)


## Puts the kart back on the track at its last checkpoint.
func respawn(r: Racer) -> void:
	var s := r.progress.last_checkpoint_segment
	var pos := path.point(s)
	if not respawn_points.is_empty():
		# Marker placed before the danger: the last one at least ~25 m behind where the kart went wrong
		# (but never before the last checkpoint, which keeps shortcuts from being used as free lifts).
		# Off a shortcut: back to its entrance, so a failed shortcut never gains ground.
		var from := maxi(r.lane.from_seg if r.lane != null else maxi(r.seg - 3, 0), s)
		var best := -1
		for i in respawn_points.size():
			if int(respawn_points[i]["seg"]) <= from:
				best = i
		if best >= 0 and int(respawn_points[best]["seg"]) >= s:
			s = int(respawn_points[best]["seg"])
			pos = respawn_points[best]["pos"]
	var xf := Transform3D(Basis.looking_at(path.tangent(s), Vector3.UP), pos + Vector3.UP * 1.0)
	r.kart.teleport_to(xf)
	r.seg = path.wrap_index(s)
	r.lane = null
	r.wrong_way_time = 0.0
	r.stuck_time = 0.0
	r.flipped_time = 0.0
	EventBus.kart_respawned.emit(r.kart.kart_id)


func _update_slipstream(r: Racer, delta: float) -> void:
	var kart := r.kart
	var fwd := -kart.global_transform.basis.z
	var drafting := false
	for o in racers:
		if o == r:
			continue
		var of := -o.kart.global_transform.basis.z
		if Slipstream.in_draft(kart.global_position, fwd, o.kart.global_position, of, o.kart.forward_speed,
				Slipstream.MAX_ANGLE_DEG * (2.0 if kart.fx.draft > 0.0 else 1.0)):
			drafting = true
			break
	kart.drafting = drafting
	var boost := kart.slipstream.update(delta * (3.0 if kart.fx.draft > 0.0 else 1.0), drafting and state == State.RACING)
	if boost > 0.0:
		kart.grant_boost(boost)
		EventBus.kart_boosted.emit(kart.kart_id, 1)


func _update_pickups() -> void:
	for p in pickups:
		if not p.active:
			continue
		for r in racers:
			var d := r.kart.global_position - p.global_position
			d.y = 0.0
			var reach := 25.0 if (r.kart.fx.magnet > 0.0 and not r.progress.finished) else p.radius
			if d.length() > reach or absf(r.kart.global_position.y - p.global_position.y) > 3.0:
				continue
			if p.kind == Pickup.Kind.COIN:
				r.kart.coins += 1
				EventBus.coin_collected.emit(r.kart.kart_id, r.kart.coins)
				p.collect()
				break
			elif r.items.can_receive() and r.progress.finished == false:
				var item := ItemPool.roll(r.place - 1, rng, team_mode)
				if item != null and r.items.receive(item):
					EventBus.item_received.emit(r.kart.kart_id, item.id)
					p.collect()
					break


func _use_item(r: Racer, item: ItemData) -> void:
	if item == null:
		return
	var kart := r.kart
	var fwd := -kart.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	match item.id:
		&"nitro":
			kart.grant_boost(2.2)
			EventBus.kart_boosted.emit(kart.kart_id, 3)
		&"shield":
			kart.shield_time = 8.0
		&"mud_bomb":
			var bomb := MudBomb.new()
			var dir := -fwd if kart.input.look_back else fwd
			bomb.direction = dir
			bomb.inherit_speed = maxf(0.0, kart.forward_speed * 0.3) if dir == fwd else 0.0
			_spawn(bomb, r, kart.global_position + dir * 2.6 + Vector3.UP * 0.7)
		&"homing_rocket":
			var rocket := HomingRocket.new()
			rocket.direction = fwd
			var order := _sorted()
			var idx := order.find(r)
			if idx > 0:
				rocket.target = order[idx - 1].kart
			_spawn(rocket, r, kart.global_position + fwd * 2.6 + Vector3.UP * 0.8)
		&"tire_stack":
			var stack := TireStack.new()
			stack.direction = -fwd
			_spawn(stack, r, kart.global_position - fwd * 2.8 + Vector3.UP * 0.5)
		&"mud_comet":
			var comet := MudComet.new()
			comet.direction = fwd
			var lead2 := _sorted()[0]
			if lead2 != r:
				comet.target = lead2.kart
			_spawn(comet, r, kart.global_position + fwd * 2.6 + Vector3.UP * 2.0)
		&"air_horn":
			_air_horn(r)
		&"shrink_ray":
			var order3 := _sorted()
			var i3 := order3.find(r)
			var victim: Racer = null
			if i3 > 0:
				victim = order3[i3 - 1]
			elif order3.size() > 1:
				victim = order3[1]
			if victim != null:
				victim.kart.fx.mini = 7.0
				EventBus.item_effect_started.emit(victim.kart.kart_id, &"shrunk")
		&"disco_ball":
			for o in racers:
				if o != r and o.kart.global_position.distance_to(kart.global_position) < 45.0:
					o.kart.fx.invert = 4.0
					EventBus.item_effect_started.emit(o.kart.kart_id, &"inverted")
			kart.grant_boost(0.6)
			EventBus.item_effect_started.emit(kart.kart_id, &"disco_ball")
		&"monster_wheels":
			kart.fx.giant = 7.0
			EventBus.item_effect_started.emit(kart.kart_id, &"giant_wheels")
		&"leader_hunter":
			var flare := FlareShell.new()
			flare.direction = fwd
			var lead := _sorted()[0]
			if lead != r:
				flare.target = lead.kart
			_spawn(flare, r, kart.global_position + fwd * 2.6 + Vector3.UP * 0.8)
		&"rock_cannon":
			for angle in [-0.22, 0.0, 0.22]:
				var rock := RockProjectile.new()
				rock.direction = fwd.rotated(Vector3.UP, angle)
				_spawn(rock, r, kart.global_position + fwd * 3.0 + Vector3.UP * 0.8)
		&"jump_ramp":
			_spawn(JumpRamp.new(), r, kart.global_position + fwd * 7.0)
		&"water_cannon":
			_water_cannon(r, fwd)
		&"mud_armor":
			kart.fx.armor = 20.0
			kart.fx.armor_hits = 1 + int(round(kart.dirt * 3.0))   # 1 (clean) .. 4 (caked in mud)
		&"workshop_boost":
			var cleaned := kart.dirt
			kart.dirt = 0.0
			kart.grant_boost(0.8 + 2.4 * cleaned)       # boost scales with the dirt removed
			EventBus.kart_boosted.emit(kart.kart_id, 3)
		&"tow_rope":
			var order2 := _sorted()
			var i2 := order2.find(r)
			if i2 > 0 and order2[i2 - 1].kart.global_position.distance_to(kart.global_position) < 160.0:
				r.tow_target = order2[i2 - 1]
				r.tow_time = TOW_SECONDS
				kart.tow_target = r.tow_target.kart
				EventBus.item_effect_started.emit(kart.kart_id, &"tow_rope")
		&"radio_call":
			_radio_call(r)
		&"mud_wave":
			_mud_wave(r, fwd)
		&"triple_nitro":
			kart.grant_boost(1.4)
			EventBus.kart_boosted.emit(kart.kart_id, 3)
			r.nitro_queue = 2
			r.nitro_gap = TRIPLE_NITRO_GAP
		&"rally_rocket":
			r.rocket_time = ROCKET_SECONDS
			r.rocket_bot = BotDriver.new(BotDriver.Difficulty.HARD, 500 + kart.kart_id)
			kart.shield_time = 0.0
			kart.grant_boost(ROCKET_SECONDS)
			EventBus.kart_boosted.emit(kart.kart_id, 3)
			EventBus.item_effect_started.emit(kart.kart_id, &"rally_rocket")
		&"chaos_dice":
			_chaos_dice(r)
	EventBus.item_used.emit(kart.kart_id, item.id)


func _spawn(proj: ItemProjectile, r: Racer, pos: Vector3) -> void:
	proj.owner_id = r.kart.kart_id
	proj.karts = _karts
	proj.net_id = _next_proj_id
	_next_proj_id += 1
	projectiles.append(proj)
	proj.tree_exited.connect(func() -> void: projectiles.erase(proj))
	add_child(proj)
	proj.global_position = pos


## Air Horn: the sound wave shoots down every projectile within 24 m (comet, rockets, rocks,
## bombs, tyres), rattles (slows) karts within 16 m and gives a short speed kick. Common defense for the leader.
func _air_horn(r: Racer) -> void:
	for n in get_tree().get_nodes_in_group(&"projectiles"):
		var pr := n as ItemProjectile
		if pr != null and pr.global_position.distance_to(r.kart.global_position) < 24.0:
			pr.shoot_down()
	for o in racers:
		if o != r and o.kart.global_position.distance_to(r.kart.global_position) < 16.0:
			o.kart.linear_velocity *= 0.78      # the blast rattles everybody close by
			EventBus.comic_popup_requested.emit(&"pow", o.kart.global_position + Vector3.UP * 1.5)
	r.kart.grant_boost(0.4)
	EventBus.item_effect_started.emit(r.kart.kart_id, &"air_horn")


## Mud Wave: a wall of mud rolls over every kart within 28 m in front (wide cone): slowed and dirty.
func _mud_wave(r: Racer, fwd: Vector3) -> void:
	for o in racers:
		if o == r:
			continue
		var to := o.kart.global_position - r.kart.global_position
		if to.length() < 28.0 and to.normalized().dot(fwd) > 0.5 and not o.kart.try_absorb_hit():
			o.kart.dirt = minf(1.0, o.kart.dirt + 0.6)
			o.kart.linear_velocity *= 0.7
			EventBus.comic_popup_requested.emit(&"splash", o.kart.global_position + Vector3.UP * 1.5)
			EventBus.kart_hit.emit(o.kart.kart_id, &"mud_wave")
			EventBus.kart_hit_by.emit(o.kart.kart_id, r.kart.kart_id, &"mud_wave")
	EventBus.item_effect_started.emit(r.kart.kart_id, &"mud_wave")


## Rally Rocket (comeback item) and Triple Nitro follow-up boosts.
func _update_rocket_and_nitro(r: Racer, delta: float) -> void:
	if r.rocket_time > 0.0:
		r.rocket_time -= delta
		r.kart.shield_time = maxf(r.kart.shield_time, 0.4)    # untouchable while flying
		r.kart.grant_boost(0.3)
		if r.rocket_time <= 0.0:
			r.rocket_bot = null
			r.kart.shield_time = 0.0
	if r.nitro_queue > 0:
		r.nitro_gap -= delta
		if r.nitro_gap <= 0.0:
			r.nitro_queue -= 1
			r.nitro_gap = TRIPLE_NITRO_GAP
			r.kart.grant_boost(1.4)
			EventBus.kart_boosted.emit(r.kart.kart_id, 3)


## Water Cannon: hoses the kart directly ahead (within 40 m): slows it, washes its dirt off and
## weakens Mud Armor.
func _water_cannon(r: Racer, fwd: Vector3) -> void:
	var best: KartBody = null
	var best_d := 40.0
	for o in racers:
		if o == r:
			continue
		var to := o.kart.global_position - r.kart.global_position
		var d := to.length()
		if d < best_d and d > 0.1 and to.normalized().dot(fwd) > 0.85:
			best = o.kart
			best_d = d
	if best == null:
		return
	best.dirt = maxf(0.0, best.dirt - 0.7)
	best.linear_velocity *= 0.8
	if best.fx.armor > 0.0:
		best.fx.armor_hits = maxi(0, best.fx.armor_hits - 1)
	EventBus.kart_hit.emit(best.kart_id, &"water_cannon")
	EventBus.kart_hit_by.emit(best.kart_id, r.kart.kart_id, &"water_cannon")


## Tow Rope: pulls the kart towards the one that was ahead when the item was used.
func _update_tow(r: Racer, delta: float) -> void:
	if r.tow_target == null:
		return
	r.tow_time -= delta
	var kart := r.kart
	var to := r.tow_target.kart.global_position - kart.global_position
	to.y = 0.0
	if r.tow_time <= 0.0 or to.length() < 4.0 or r.tow_target.finish_time >= 0.0:
		r.tow_target = null
		kart.tow_target = null
		return
	kart.apply_central_force(to.normalized() * kart.mass * 28.0)
	kart.grant_boost(0.1)


## Radio Call (team modes): the teammate ahead gets a short boost, everybody sees the ping.
func _radio_call(r: Racer) -> void:
	for o in racers:
		if o != r and r.team >= 0 and o.team == r.team:
			o.kart.grant_boost(2.0)
			EventBus.item_effect_started.emit(o.kart.kart_id, &"radio_ping")
	EventBus.item_effect_started.emit(r.kart.kart_id, &"radio_ping")


## Chaos Dice (the one legendary): one of five big field effects, chosen with the race's seeded RNG.
## Always announced: "chaos_show" (shock ring) plus one outcome effect that the HUD shows as a banner.
## Every outcome visibly changes something: karts shrink/grow, steering swaps, mud, comets, boost.
func _chaos_dice(r: Racer) -> void:
	var ahead: Array[Racer] = []
	var others: Array[Racer] = []
	for o in racers:
		if o == r:
			continue
		others.append(o)
		if o.place < r.place:
			ahead.append(o)
	EventBus.item_effect_started.emit(r.kart.kart_id, &"chaos_show")
	match rng.randi_range(0, 4):
		0:   # Shrink + steering swap for everybody ahead (the leader: everybody else)
			var victims := ahead if not ahead.is_empty() else others
			for o in victims:
				o.kart.fx.mini = CHAOS_SECONDS
				o.kart.fx.invert = CHAOS_SECONDS * 0.5
				EventBus.item_effect_started.emit(o.kart.kart_id, &"shrunk")
				EventBus.item_effect_started.emit(o.kart.kart_id, &"inverted")
			r.kart.grant_boost(0.8)
			EventBus.item_effect_started.emit(r.kart.kart_id, &"chaos_mini")
		1:   # Giant wheels + big boost for you
			r.kart.fx.giant = CHAOS_SECONDS
			r.kart.grant_boost(2.5)
			EventBus.kart_boosted.emit(r.kart.kart_id, 3)
			EventBus.item_effect_started.emit(r.kart.kart_id, &"chaos_giant")
		2:   # Mud storm: everybody else is caked in mud and slowed
			for o in others:
				o.kart.dirt = 1.0
				o.kart.linear_velocity *= 0.7
				EventBus.comic_popup_requested.emit(&"splash", o.kart.global_position + Vector3.UP * 1.5)
			EventBus.item_effect_started.emit(r.kart.kart_id, &"chaos_storm")
		3:   # Comet rain: a Mud Comet on each of the two karts ahead (or the leaders)
			var order := _sorted()
			var n_comets := 0
			for o in order:
				if o == r or n_comets >= 2:
					continue
				var comet := MudComet.new()
				comet.target = o.kart
				comet.direction = -o.kart.global_transform.basis.z
				_spawn(comet, r, o.kart.global_position - comet.direction * 40.0 + Vector3.UP * 6.0)
				n_comets += 1
			EventBus.item_effect_started.emit(r.kart.kart_id, &"chaos_comets")
		4:   # Jackpot: huge boost, giant wheels, everybody else inverted for a moment
			r.kart.grant_boost(3.5)
			r.kart.fx.giant = CHAOS_SECONDS * 0.5
			EventBus.kart_boosted.emit(r.kart.kart_id, 3)
			for o in others:
				o.kart.fx.invert = 3.0
				EventBus.item_effect_started.emit(o.kart.kart_id, &"inverted")
			EventBus.item_effect_started.emit(r.kart.kart_id, &"chaos_jackpot")


## Ranking: finished karts by finish time, everybody else by progress.
func _sorted() -> Array[Racer]:
	var out: Array[Racer] = racers.duplicate()
	out.sort_custom(func(a: Racer, b: Racer) -> bool:
		var af := a.finish_time >= 0.0
		var bf := b.finish_time >= 0.0
		if af != bf:
			return af
		if af:
			return a.finish_time < b.finish_time
		return a.progress.progress() > b.progress.progress())
	return out


func _update_places() -> void:
	var order := _sorted()
	for i in order.size():
		var r := order[i]
		if r.place != i + 1 or (state == State.RACING and race_time < 0.1):
			r.place = i + 1
			EventBus.position_changed.emit(r.kart.kart_id, r.place)


func _check_race_end() -> void:
	if state != State.RACING:
		return
	var all_done := _finished_count >= racers.size()
	var timeout := _first_finish_time >= 0.0 and race_time - _first_finish_time > FINISH_GRACE
	if timeout:
		for r in _sorted():
			if r.finish_time < 0.0:
				_finish(r)
		all_done = true
	if all_done:
		state = State.FINISHED


static func _sum(arr: Array[float]) -> float:
	var t := 0.0
	for v in arr:
		t += v
	return t
