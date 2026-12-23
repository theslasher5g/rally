class_name DirtModel
extends RefCounted
## Pure dirt accumulation rules for karts. Dirt (0..1) grows on dirty surfaces while driving,
## washes off in water, and slightly lowers top speed (see KartPhysics.top_speed).

const GAIN_PER_SECOND := 0.12     # at dirt_rate 1.0 and full speed
const WASH_PER_SECOND := 0.30     # at dirt_rate -1.0
const MIN_WASH_SPEED_FACTOR := 0.3
const FULL_SPEED := 20.0          # m/s at which gain is at its maximum


## Returns the new dirt value after `delta` seconds on a surface with `dirt_rate`.
static func step(dirt: float, dirt_rate: float, speed: float, delta: float) -> float:
	var speed_factor := clampf(absf(speed) / FULL_SPEED, 0.0, 1.0)
	if dirt_rate > 0.0:
		return minf(1.0, dirt + dirt_rate * GAIN_PER_SECOND * speed_factor * delta)
	if dirt_rate < 0.0:
		# Water washes even when slowly rolling.
		return maxf(0.0, dirt + dirt_rate * WASH_PER_SECOND * maxf(speed_factor, MIN_WASH_SPEED_FACTOR) * delta)
	return dirt


## Which dirt mask texture (surface key in /assets/dirt/) belongs to a surface id.
static func mask_key_for_surface(surface_id: StringName) -> String:
	match surface_id:
		&"sand", &"black_sand":
			return "sand"
		&"snow", &"ice", &"packed_snow":
			return "snow"
		&"dust":
			return "dust"
		_:
			return "mud"
