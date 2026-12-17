class_name HomingRocket
extends ItemProjectile
## Flies along its heading and curves towards the target kart (usually the one ahead).

var speed := 52.0
var turn_rate := 3.2   # rad/s

var direction := Vector3.FORWARD
var target: KartBody = null


func _init() -> void:
	item_id = &"homing_rocket"
	color = Color(0.95, 0.25, 0.2)
	lifetime = 9.0
	hit_radius = 1.5


func _step(delta: float) -> void:
	if target != null and is_instance_valid(target):
		var want := (target.global_position - global_position)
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


func _on_kart_hit(kart: KartBody) -> void:
	if kart.apply_hit(item_id, 1.6):
		EventBus.comic_popup_requested.emit(&"boom", kart.global_position + Vector3.UP * 1.5)
	_explode()


func _on_reflected(origin: KartBody) -> void:
	direction = -direction
	target = origin
