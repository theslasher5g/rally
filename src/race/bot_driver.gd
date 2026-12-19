class_name BotDriver
extends RefCounted
## AI driver. Follows a racing line (inside of the next corner), brakes for corners, drifts,
## burns nitro on straights, uses items with a reaction delay and makes human mistakes.
## It only fills `kart.input`, exactly like a player would, so it is network-friendly.

enum Difficulty { EASY, NORMAL, HARD }

## Per difficulty: speed_scale (fraction of top speed), lateral (cornering grip in m/s^2),
## brake (braking decel used to plan ahead), look_m (steering lookahead in meters at standstill),
## line (racing line strength 0..1), mistakes (per second), drift, nitro, avoid (obstacle/kart
## avoidance strength 0..1), rubber (max speed change from rubberbanding),
## item_delay (min, max seconds before using a held item), aim (min cosine of the angle to a target
## for firing), range (multiplier on item ranges), react (chance to react to an incoming projectile),
## hold (seconds an item may be held while waiting for a good moment).
const PROFILES := {
	Difficulty.EASY: {"lateral": 13.0, "brake": 16.0, "look_m": 9.0, "speed_scale": 0.80, "line": 0.25,
		"mistakes": 0.10, "drift": false, "nitro": false, "avoid": 0.5, "rubber": 0.10,
		"item_delay": Vector2(2.5, 5.0), "aim": 0.93, "range": 0.7, "react": 0.5, "hold": 7.0},
	Difficulty.NORMAL: {"lateral": 18.0, "brake": 22.0, "look_m": 8.0, "speed_scale": 0.93, "line": 0.6,
		"mistakes": 0.04, "drift": true, "nitro": true, "avoid": 0.8, "rubber": 0.08,
		"item_delay": Vector2(1.0, 3.0), "aim": 0.97, "range": 1.0, "react": 0.8, "hold": 5.0},
	Difficulty.HARD: {"lateral": 23.0, "brake": 28.0, "look_m": 7.0, "speed_scale": 1.0, "line": 0.85,
		"mistakes": 0.012, "drift": true, "nitro": true, "avoid": 1.0, "rubber": 0.05,
		"item_delay": Vector2(0.3, 1.5), "aim": 0.992, "range": 1.25, "react": 1.0, "hold": 3.5},
}

var difficulty: Difficulty = Difficulty.NORMAL
var rng := RandomNumberGenerator.new()

## Multiplier on the rubberbanding strength (online: bots keep the field close around humans).
var rubber_scale := 1.0

var _mistake_time := 0.0
var _mistake_steer := 0.0
var _mistake_brake := false
var _item_timer := -1.0
var _item_armed := false       # reaction delay rolled for the current item
var _stuck_time := 0.0
var _reverse_time := 0.0
var _lane_bias := 0.0    # personal lateral offset so bots do not all drive the same line


func _init(level := Difficulty.NORMAL, seed_value := 1) -> void:
	difficulty = level
	rng.seed = seed_value
	_lane_bias = rng.randf_range(-0.12, 0.12)


## Seconds before GO at which this bot presses the throttle (negative = misses the start).
func start_reaction() -> float:
	match difficulty:
		Difficulty.EASY:
			return rng.randf_range(-0.2, 2.4)   # some bots miss the window, some rev too early
		Difficulty.NORMAL:
			return rng.randf_range(0.8, 2.2)
	return rng.randf_range(1.5, 2.05)


func profile() -> Dictionary:
	return PROFILES[difficulty]


## `seg` = the kart's nearest segment. `ctx`: {"ahead": float distance to the kart in front (or INF),
## "behind": float distance to the kart behind (or INF), "item": StringName held item or &"",
## "karts": Array of all KartBody (optional), "hazards": Array of Node3D item hazards (optional)}.
func update(delta: float, kart: KartBody, path: TrackPath, seg: int, ctx: Dictionary) -> void:
	var p := profile()
	var speed := kart.forward_speed
	if ctx.get("goal") is Vector3:
		_drive_to_goal(kart, ctx["goal"] as Vector3, p)
		_update_items(delta, kart, kart.input, ctx, 0.0)
		return
	var seg_len := maxf(path.points[0].distance_to(path.point(1)), 1.0)
	var look_m: float = float(p["look_m"]) + clampf(speed, 0.0, 60.0) * 0.45
	var look := maxi(2, int(look_m / seg_len))
	var line_off := path.racing_line_offset(seg + look, p["line"]) + _lane_bias * path.half_width
	# Stay on the tarmac: never aim farther out than ~70% of the half width.
	var max_off := path.half_width * 0.7
	var off := clampf(line_off, -max_off, max_off)
	# Steer away from karts and placed hazards in front (positive = move right).
	var avoid := _avoidance(kart, path, seg, ctx, float(p["avoid"]))
	off = clampf(off + avoid, -max_off, max_off)
	var target := path.point(seg + look) + path.right(seg + look) * off
	var local := kart.global_transform.affine_inverse() * target
	var steer := clampf(local.x / maxf(absf(local.z), 2.0) * 2.4, -1.0, 1.0)
	# Cross-track correction: if far off the wanted line, pull back harder.
	var lat_now := path.lateral_offset(kart.global_position, seg)
	if absf(lat_now) > max_off + 1.0:
		var back := path.point(seg + 2) - kart.global_position
		var bl := kart.global_transform.affine_inverse() * (kart.global_position + back)
		steer = clampf(steer * 0.5 + clampf(bl.x / maxf(absf(bl.z), 2.0) * 2.4, -1.0, 1.0) * 0.5, -1.0, 1.0)

	# Cornering speed with braking-distance planning: for every point ahead the allowed speed is
	# v_corner + sqrt-bounded by the braking we can still do before reaching it.
	var curve := path.max_curvature_ahead(seg, 5 + int(speed * 0.2))
	var corner := clampf(absf(curve) / 0.7, 0.0, 1.0)
	var top := kart.stats.top_speed * float(p["speed_scale"]) * _rubber(kart, ctx, float(p["rubber"]))
	var lat: float = p["lateral"]
	var brake_a: float = p["brake"]
	var target_speed := top
	var plan := 6 + int(speed * 0.5)
	for k in range(0, plan):
		var c := absf(path.curvature(seg + k))
		if c < 0.08:
			continue
		var radius := 13.5 / c
		var v_corner := maxf(9.0, sqrt(lat * radius))
		var dist := float(k) * seg_len
		var allowed := sqrt(v_corner * v_corner + 2.0 * brake_a * dist)
		target_speed = minf(target_speed, allowed)
	# Kickers (steep rise within a segment): a kart in the air cannot steer, so take them centred and slower.
	for k in range(0, plan + 4):
		if path.point(seg + k + 1).y - path.point(seg + k).y > 1.2:
			target_speed = minf(target_speed, 17.0 + 4.0 * float(p["speed_scale"]))
			if k <= look + 2:
				off = 0.0
				target = path.point(seg + look) + path.right(seg + look) * off
				local = kart.global_transform.affine_inverse() * target
				steer = clampf(local.x / maxf(absf(local.z), 2.0) * 2.4, -1.0, 1.0)
			break
	# Slow ground (mud, sand, off-road): do not brake for it, keep momentum and steer to the centre.
	if kart.surface != null and kart.surface.speed_multiplier < 0.85:
		target_speed = maxf(target_speed, top * 0.9)
		steer = clampf(steer + clampf(-lat_now / path.half_width, -1.0, 1.0) * 0.5, -1.0, 1.0)

	# Human mistakes: briefly oversteer or brake too late.
	_mistake_time = maxf(0.0, _mistake_time - delta)
	if _mistake_time <= 0.0 and rng.randf() < float(p["mistakes"]) * delta:
		_mistake_time = rng.randf_range(0.4, 0.9)
		_mistake_steer = rng.randf_range(-0.5, 0.5)
		_mistake_brake = rng.randf() < 0.4
	if _mistake_time > 0.0:
		steer = clampf(steer + _mistake_steer, -1.0, 1.0)
		if _mistake_brake:
			target_speed *= 1.2

	var inp := kart.input
	inp.steer = steer
	var over := speed - target_speed
	inp.throttle = 1.0 if over < 0.0 else (0.0 if over > 2.0 else 0.3)
	inp.brake = clampf((over - 2.0) / 8.0, 0.0, 1.0) * (0.0 if _mistake_brake and _mistake_time > 0.0 else 1.0)
	inp.handbrake = false
	inp.look_back = false

	# Drifting through long corners.
	if p["drift"]:
		inp.drift = absf(curve) > 0.38 and speed > 16.0 and absf(steer) > 0.3 and inp.brake < 0.3
	else:
		inp.drift = false
	# Nitro on straights, or when the tank is full.
	inp.nitro = p["nitro"] and kart.nitro.charge > 0.35 and (corner < 0.2 or kart.nitro.is_full()) and inp.brake < 0.1

	_recover_if_stuck(delta, kart, path, seg, inp)
	_update_items(delta, kart, inp, ctx, curve)


## Rubberbanding by rank gap: trailing bots get up to +rubber speed, a runaway leader eases off.
func _rubber(kart: KartBody, ctx: Dictionary, amount: float) -> float:
	amount *= rubber_scale
	var ahead: float = ctx.get("ahead", INF)
	var behind: float = ctx.get("behind", INF)
	if ahead != INF and ahead > 40.0:
		return 1.0 + amount * clampf((ahead - 40.0) / 120.0, 0.0, 1.0)
	if ahead == INF and behind != INF and behind > 70.0:
		return 1.0 - amount * 0.7 * clampf((behind - 70.0) / 150.0, 0.0, 1.0)
	return 1.0


## Lateral offset (meters, + = right) that dodges karts and stationary hazards just ahead.
func _avoidance(kart: KartBody, path: TrackPath, seg: int, ctx: Dictionary, strength: float) -> float:
	var push := 0.0
	var inv := kart.global_transform.affine_inverse()
	var reach := 14.0 + maxf(kart.forward_speed, 0.0) * 0.8
	var things: Array = []
	for k in ctx.get("karts", []):
		if k != kart:
			things.append([k.global_position, 2.2])
	for h in ctx.get("hazards", []):
		if is_instance_valid(h):
			things.append([h.global_position, 3.2])
	for t in things:
		var l: Vector3 = inv * t[0]
		if l.z > 0.0 or -l.z > reach or absf(l.x) > float(t[1]) + 1.5:
			continue    # behind us, too far or not in our way
		var w := 1.0 - (-l.z) / reach
		# Swerve to the free side; if dead ahead pick the side with more road.
		var side := -signf(l.x) if absf(l.x) > 0.3 else (-1.0 if path.lateral_offset(kart.global_position, seg) > 0.0 else 1.0)
		push += side * float(t[1]) * w
	return clampf(push, -path.half_width, path.half_width) * strength


## Crash recovery: if the kart barely moves with the throttle down (or points the wrong way),
## reverse while steering back toward the track, then drive on.
func _recover_if_stuck(delta: float, kart: KartBody, path: TrackPath, seg: int, inp: KartInput) -> void:
	var fwd := -kart.global_transform.basis.z
	var along := path.tangent(seg)
	var wrong_way := fwd.dot(along) < -0.3 and kart.forward_speed < 6.0
	if _reverse_time > 0.0:
		_reverse_time -= delta
		inp.throttle = 0.0
		inp.brake = 1.0                       # brake input reverses at standstill
		inp.steer = -inp.steer                # back out toward the line
		inp.drift = false
		inp.nitro = false
		return
	if (absf(kart.forward_speed) < 1.5 or wrong_way) and kart.stun_time <= 0.0 and kart.stall_time <= 0.0:
		_stuck_time += delta
		if _stuck_time > (0.6 if not wrong_way else 0.4):
			_stuck_time = 0.0
			_reverse_time = 0.9
	else:
		_stuck_time = 0.0


func _update_items(delta: float, kart: KartBody, inp: KartInput, ctx: Dictionary, curve: float) -> void:
	inp.use_item = false
	var item: StringName = ctx.get("item", &"")
	if item == &"":
		_item_timer = -1.0
		_item_armed = false
		return
	var p := profile()
	if not _item_armed:
		var d: Vector2 = p["item_delay"]
		_item_timer = rng.randf_range(d.x, d.y)
		_item_armed = true
	_item_timer -= delta
	if _item_timer > 0.0:
		return
	var rng_m: float = p["range"]
	var aim: float = p["aim"]
	var held := -_item_timer          # seconds waited since the item became usable
	var fwd := -kart.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var front := _nearest_in_cone(kart, ctx, fwd, aim, 90.0 * rng_m)    # kart in front, in line
	var back := _nearest_in_cone(kart, ctx, -fwd, 0.9, 32.0 * rng_m)    # kart chasing us
	var threat := _incoming_threat(kart, ctx)                          # {"time": s, "behind": bool}
	var straight := absf(curve) < 0.15 and kart.forward_speed > 12.0
	var boosting := kart.boost_time > 0.0
	var react := rng.randf() < float(p["react"]) * delta * 30.0
	var use := false
	match item:
		&"nitro", &"workshop_boost", &"triple_nitro":
			# Boost on straights; also to pass a kart right in front or to dig out of mud.
			use = straight and not boosting and (held > 0.3 or front.dist < 35.0)
			if not use and kart.surface != null and kart.surface.speed_multiplier < 0.85 and held > 1.0:
				use = true
		&"homing_rocket":
			use = front.dist < 85.0 * rng_m or (front.dist < 120.0 and held > 1.0)
		&"leader_hunter", &"mud_comet":
			use = int(ctx.get("position", 1)) > 1 and held > 0.5
		&"air_horn":
			# Leader defense: blow the horn when a shot is about to land (comet included).
			use = float(threat["time"]) < 1.0 and react
		&"shrink_ray":
			use = front.dist < 70.0 * rng_m or held > 2.5
		&"disco_ball":
			use = front.dist < 40.0 * rng_m or back.dist < 30.0 * rng_m
		&"monster_wheels":
			use = (kart.surface != null and kart.surface.speed_multiplier < 0.95) or held > 2.0
		&"rock_cannon", &"water_cannon":
			use = front.dist < 40.0 * rng_m and absf(front.lateral) < 3.0
		&"mud_bomb":
			if front.dist < 42.0 * rng_m and absf(front.lateral) < 3.5:
				use = true
			elif back.dist < 22.0 * rng_m and held > 0.3:
				use = true
				inp.look_back = true    # throw backwards at a chaser
		&"rally_rocket":
			use = true
		&"mud_wave":
			use = front.dist < 26.0 * rng_m
		&"tire_stack":
			# Traps go behind us, only when someone is chasing.
			use = back.dist < 28.0 * rng_m
		&"shield", &"mud_armor":
			use = float(threat["time"]) < 0.9 and react
		&"tow_rope":
			use = front.dist < 80.0 * rng_m and front.dist > 12.0
		&"jump_ramp":
			use = back.dist < 25.0 * rng_m or held > 1.5
		&"chaos_dice":
			use = int(ctx.get("position", 1)) > 2 or held > 3.0
		&"radio_call":
			use = held > 1.0
	# Fallback: do not hold an item forever (Easy waits longer, Hard rarely needs this).
	if held > float(p["hold"]):
		use = true
	inp.use_item = use


## Nearest other kart inside a cone around `dir` (cosine >= min_dot) closer than max_dist.
## Returns {"dist": float (INF if none), "lateral": float (meters off the aim line)}.
func _nearest_in_cone(kart: KartBody, ctx: Dictionary, dir: Vector3, min_dot: float, max_dist: float) -> Dictionary:
	var best := {"dist": INF, "lateral": 0.0}
	var right := dir.cross(Vector3.UP)
	for k in ctx.get("karts", []):
		var o := k as KartBody
		if o == null or o == kart or not is_instance_valid(o):
			continue
		var rel := o.global_position - kart.global_position
		rel.y = 0.0
		var dist := rel.length()
		if dist < 1.0 or dist > max_dist or dist >= float(best["dist"]):
			continue
		if rel.dot(dir) / dist < min_dot:
			continue
		best = {"dist": dist, "lateral": rel.dot(right)}
	return best


## Most dangerous projectile (from another kart) flying at us: {"time": seconds to impact (INF if none),
## "behind": true if it comes from behind us}.
func _incoming_threat(kart: KartBody, ctx: Dictionary) -> Dictionary:
	var best := {"time": INF, "behind": false}
	var fwd := -kart.global_transform.basis.z
	for n in ctx.get("projectiles", []):
		var pr := n as ItemProjectile
		if pr == null or not is_instance_valid(pr) or pr.owner_id == kart.kart_id:
			continue
		if not pr.item_id in [&"homing_rocket", &"leader_hunter", &"rock_cannon", &"mud_bomb", &"mud_comet"]:
			continue
		var rel := kart.global_position - pr.global_position
		rel.y = 0.0
		var dist := rel.length()
		if dist < 0.5 or dist > 45.0:
			continue
		var pdir := -pr.global_transform.basis.z
		pdir.y = 0.0
		if pdir.normalized().dot(rel / dist) < 0.85:
			continue    # not flying at us
		var t := dist / (74.0 if pr.item_id == &"mud_comet" else (52.0 if pr.item_id == &"homing_rocket" else 40.0))
		if t < float(best["time"]):
			best = {"time": t, "behind": rel.dot(fwd) > 0.0}
	return best


## Battle arenas have no racing line: steer straight at `goal`, back up when stuck.
func _drive_to_goal(kart: KartBody, goal: Vector3, p: Dictionary) -> void:
	var local := kart.global_transform.affine_inverse() * goal
	var inp := kart.input
	var dist := Vector2(local.x, local.z).length()
	if local.z < -2.0 and dist < 25.0:
		# Goal is behind us: reverse-turn to face it instead of looping around.
		inp.steer = clampf(-local.x, -1.0, 1.0)
		inp.throttle = 0.0
		inp.brake = 0.6
	else:
		inp.steer = clampf(local.x / maxf(absf(local.z), 2.0) * 2.4, -1.0, 1.0)
		var top := kart.stats.top_speed * float(p["speed_scale"])
		var want := minf(top, maxf(10.0, dist * 1.2))
		inp.throttle = 1.0 if kart.forward_speed < want else 0.2
		inp.brake = 0.0
	inp.handbrake = false
	inp.look_back = false
	inp.drift = false
	inp.nitro = p["nitro"] and kart.nitro.charge > 0.35 and absf(inp.steer) < 0.3
