class_name BotDriver
extends RefCounted
## AI driver. Follows a racing line (inside of the next corner), brakes for corners, drifts,
## burns nitro on straights, uses items with a reaction delay and makes human mistakes.
## It only fills `kart.input`, exactly like a player would, so it is network-friendly.

enum Difficulty { EASY, NORMAL, HARD }

## Per difficulty: speed_scale (fraction of top speed), lookahead (segments), line (racing line
## strength 0..1), mistakes (per second), drift (uses drift), nitro (burns the tank),
## item_delay (min, max seconds before using a held item).
const PROFILES := {
	Difficulty.EASY: {"lateral": 12.0, "speed_scale": 0.78, "lookahead": 4, "line": 0.15, "mistakes": 0.16,
		"drift": false, "nitro": false, "item_delay": Vector2(3.0, 6.0)},
	Difficulty.NORMAL: {"lateral": 16.0, "speed_scale": 0.90, "lookahead": 5, "line": 0.45, "mistakes": 0.07,
		"drift": true, "nitro": true, "item_delay": Vector2(1.5, 4.0)},
	Difficulty.HARD: {"lateral": 20.0, "speed_scale": 0.99, "lookahead": 6, "line": 0.75, "mistakes": 0.025,
		"drift": true, "nitro": true, "item_delay": Vector2(0.4, 1.8)},
}

var difficulty: Difficulty = Difficulty.NORMAL
var rng := RandomNumberGenerator.new()

var _mistake_time := 0.0
var _mistake_steer := 0.0
var _mistake_brake := false
var _item_timer := -1.0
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
			return rng.randf_range(-0.2, 1.3)
		Difficulty.NORMAL:
			return rng.randf_range(0.05, 1.0)
	return rng.randf_range(0.05, 0.5)


func profile() -> Dictionary:
	return PROFILES[difficulty]


## `seg` = the kart's nearest segment. `ctx`: {"ahead": float distance to the kart in front (or INF),
## "behind": float distance to the kart behind (or INF), "item": StringName held item or &""}.
func update(delta: float, kart: KartBody, path: TrackPath, seg: int, ctx: Dictionary) -> void:
	var p := profile()
	var speed := kart.forward_speed
	var look := int(p["lookahead"]) + int(clampf(speed * 0.12, 0.0, 6.0))
	var offset: float = path.racing_line_offset(seg + look, p["line"]) + _lane_bias * path.half_width
	var target := path.point(seg + look) + path.right(seg + look) * offset
	var local := kart.global_transform.affine_inverse() * target
	var steer := clampf(local.x / maxf(absf(local.z), 2.0) * 2.4, -1.0, 1.0)

	# Cornering speed from the sharpest turn coming up: v = sqrt(a_lat * radius), where the
	# turning `curve` is measured over ~3 segments of arc.
	var curve := path.max_curvature_ahead(seg, 5 + int(speed * 0.2))
	var corner := clampf(absf(curve) / 0.7, 0.0, 1.0)
	var radius := 18.0 / maxf(absf(curve), 0.05)
	var target_speed := minf(kart.stats.top_speed * float(p["speed_scale"]),
		maxf(10.0, sqrt(float(p["lateral"]) * radius)))

	# Human mistakes: briefly oversteer or brake too late.
	_mistake_time = maxf(0.0, _mistake_time - delta)
	if _mistake_time <= 0.0 and rng.randf() < float(p["mistakes"]) * delta:
		_mistake_time = rng.randf_range(0.4, 0.9)
		_mistake_steer = rng.randf_range(-0.6, 0.6)
		_mistake_brake = rng.randf() < 0.4
	if _mistake_time > 0.0:
		steer = clampf(steer + _mistake_steer, -1.0, 1.0)
		if _mistake_brake:
			target_speed *= 1.25

	var inp := kart.input
	inp.steer = steer
	inp.throttle = 1.0 if speed < target_speed else 0.25
	inp.brake = 0.7 if speed > target_speed * 1.18 and not _mistake_brake else 0.0
	inp.handbrake = false
	inp.look_back = false

	# Drifting through long corners.
	if p["drift"]:
		inp.drift = absf(curve) > 0.38 and speed > 16.0 and absf(steer) > 0.3
	else:
		inp.drift = false
	# Nitro on straights, or when the tank is full.
	inp.nitro = p["nitro"] and kart.nitro.charge > 0.35 and (corner < 0.2 or kart.nitro.is_full())

	_recover_if_stuck(delta, kart, inp)
	_update_items(delta, kart, inp, ctx, curve)


## Backs out of walls: if the kart does not move while the throttle is down, reverse for a moment.
func _recover_if_stuck(delta: float, kart: KartBody, inp: KartInput) -> void:
	if _reverse_time > 0.0:
		_reverse_time -= delta
		inp.throttle = 0.0
		inp.brake = 1.0
		inp.steer = -inp.steer
		inp.drift = false
		inp.nitro = false
		return
	if absf(kart.forward_speed) < 1.5 and kart.stun_time <= 0.0 and kart.stall_time <= 0.0:
		_stuck_time += delta
		if _stuck_time > 1.0:
			_stuck_time = 0.0
			_reverse_time = 1.0
	else:
		_stuck_time = 0.0


func _update_items(delta: float, kart: KartBody, inp: KartInput, ctx: Dictionary, curve: float) -> void:
	inp.use_item = false
	var item: StringName = ctx.get("item", &"")
	if item == &"":
		_item_timer = -1.0
		return
	if _item_timer < 0.0:
		var d: Vector2 = profile()["item_delay"]
		_item_timer = rng.randf_range(d.x, d.y)
	_item_timer -= delta
	if _item_timer > 0.0:
		return
	var ahead: float = ctx.get("ahead", INF)
	var behind: float = ctx.get("behind", INF)
	var use := false
	match item:
		&"nitro":
			use = absf(curve) < 0.3
		&"shield":
			use = behind < 45.0 or _item_timer < -4.0
		&"homing_rocket":
			use = ahead < 90.0
		&"mud_bomb":
			if ahead < 40.0:
				use = true
			elif behind < 25.0:
				use = true
				inp.look_back = true    # throw backwards
		&"oil_slick", &"tire_stack":
			use = behind < 30.0
		&"leader_hunter", &"rock_cannon", &"water_cannon":
			use = ahead < 45.0
		&"tow_rope":
			use = ahead < 80.0 and ahead > 12.0
		&"nitro_triple", &"workshop_boost":
			use = absf(curve) < 0.3
		&"jump_ramp", &"slipstream_capsule", &"magnet", &"compass", &"fog_light", &"spare_tire", &"mud_armor", &"radio_call":
			use = _item_timer < -1.0
		&"rear_reflector":
			use = behind < 40.0
		&"chaos_dice":
			use = ahead < 120.0 or _item_timer < -3.0
	# Do not hold an item forever.
	if _item_timer < -8.0:
		use = true
	inp.use_item = use
