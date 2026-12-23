class_name HomingRocket
extends ItemProjectile
## Follows the road while the target is far away and homes in on it for the last metres, so it no longer
## dies in the first wall between the two karts.

const HOME_IN_DISTANCE := 28.0
const ROAD_LOOK := 12.0            # metres ahead on the centreline to steer for

var speed := 52.0
var turn_rate := 3.2   # rad/s

var direction := Vector3.FORWARD
var target: KartBody = null
var _seg := -1


func _init() -> void:
	item_id = &"homing_rocket"
	color = Color(0.95, 0.25, 0.2)
	lifetime = 9.0
	hit_radius = 1.5


func _step(delta: float) -> void:
	if target != null and is_instance_valid(target):
		var want := _aim_point() - global_position
		want.y = 0.0
		if want.length() > 0.1:
			want = want.normalized()
			var angle := direction.signed_angle_to(want, Vector3.UP)
			var step := clampf(angle, -turn_rate * delta, turn_rate * delta)
			direction = direction.rotated(Vector3.UP, step).normalized()
	if blocked_ahead(direction, speed * delta + 0.8):
		_explode()
		return
	global_position += direction * speed * delta
	snap_to_ground(0.8)
	look_at(global_position + direction, Vector3.UP)


## The target itself when it is close, otherwise a point on the road ahead.
func _aim_point() -> Vector3:
	var goal := target.global_position
	if path == null or global_position.distance_to(goal) < HOME_IN_DISTANCE:
		return goal
	_seg = path.nearest_index(global_position, _seg)
	return path.point(_seg + 1 + int(ceil(ROAD_LOOK / path.seg_length)))


func _on_kart_hit(kart: KartBody) -> void:
	kart.apply_hit(item_id, 1.6)
	_explode()


func _on_reflected(origin: KartBody) -> void:
	direction = -direction
	target = origin
