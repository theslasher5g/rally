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
## Cup whose gold trophy (1st place in the Grand Prix) unlocks this vehicle. Empty = free from the start.
@export var unlock_cup: StringName = &""
@export var sort_order: int = 0                         # order in the selection menu
@export var model_id: String = "default"                       # asset id in /assets/karts/
@export_group("Vehicle type")
## Vehicle family: kart, quad, buggy, bike, truck, coupe (see docs/GAME_DESIGN.md).
@export var vehicle_class: StringName = &"kart"
## 2 = motorbike (lean model), 4 = everything else.
@export_range(2, 4) var wheel_count: int = 4
## Maximum visual and physical lean angle in degrees (bikes only, 0 = no lean).
@export_range(0.0, 50.0) var lean_max_deg: float = 0.0
## Ground clearance in metres (affects water depth, rocks and mud; not applied by KartPhysics yet).
@export_range(0.1, 1.5) var ground_clearance: float = 0.5
## 0..1 off-road ability, 0.5 = neutral: scales the penalty of slow ground (KartPhysics.off_road_factor).
@export_range(0.0, 1.0) var off_road_resistance: float = 0.5
## Multiplier on knock-back when hit by items or other vehicles (not applied yet).
@export_range(0.2, 3.0) var knockback_multiplier: float = 1.0
## Per surface id grip multiplier of this vehicle (e.g. snowmobile: ice 1.5, asphalt 0.8). Missing = 1.0.
@export var surface_grip: Dictionary = {}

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
