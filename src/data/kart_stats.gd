class_name KartStats
extends Resource
## Data for one kart build (body + tires + spoiler are combined from several of these).

@export var id: StringName = &"kart_default"
@export var display_key: String = "KART_DEFAULT"
@export_range(10.0, 80.0) var top_speed: float = 38.0          # m/s
@export_range(1.0, 60.0) var acceleration: float = 18.0        # m/s^2
@export_range(0.5, 4.0) var mass: float = 1.0                  # relative
@export_range(0.2, 3.0) var handling: float = 1.0              # steering responsiveness
@export_range(0.2, 2.0) var grip: float = 1.0
@export_range(0.0, 2.0) var drift_boost: float = 1.0           # mini-turbo strength
@export var unlock_cost: int = 0
@export var unlock_level: int = 0                       # 0 = not level-gated; see UnlockCatalog
@export var model_id: String = "default"                       # asset id in /assets/karts/

## Acceleration in m/s^2, slightly reduced by mass (heavier = slower to accelerate).
func accel_value() -> float:
	return acceleration / lerpf(1.0, mass, 0.25)


## Combines the stats of body, tires and spoiler into one effective set.
static func combine(parts: Array[KartStats]) -> KartStats:
	var out := KartStats.new()
	if parts.is_empty():
		return out
	out.top_speed = 0.0
	out.acceleration = 0.0
	out.mass = 0.0
	out.handling = 0.0
	out.grip = 0.0
	out.drift_boost = 0.0
	for p in parts:
		out.top_speed += p.top_speed
		out.acceleration += p.acceleration
		out.mass += p.mass
		out.handling += p.handling
		out.grip += p.grip
		out.drift_boost += p.drift_boost
	var n := float(parts.size())
	out.top_speed /= n
	out.acceleration /= n
	out.mass /= n
	out.handling /= n
	out.grip /= n
	out.drift_boost /= n
	out.id = parts[0].id
	return out
