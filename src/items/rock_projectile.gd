class_name RockProjectile
extends ItemProjectile
## Rockfall Cannon: a rock bounces along the track ahead, slows down and then blocks the lane
## until it expires. Hits spin out any kart that touches it.

const START_SPEED := 36.0
const ROLL_TIME := 1.8

var direction := Vector3.FORWARD


func _init() -> void:
	item_id = &"rock_cannon"
	color = Color(0.45, 0.42, 0.38)
	lifetime = 9.0
	hit_radius = 1.2
	owner_grace = 0.5


func _step(delta: float) -> void:
	var t := clampf(_age / ROLL_TIME, 0.0, 1.0)
	var speed := START_SPEED * (1.0 - t)
	if speed > 0.5:
		if blocked_ahead(direction, speed * delta + 0.7):
			direction = direction.bounce(Vector3.UP.cross(direction).normalized()).normalized()
		global_position += direction * speed * delta
	if not snap_to_ground(0.6):
		return
	# Hop while rolling.
	global_position.y += absf(sin(_age * 7.0)) * 0.9 * (1.0 - t)


func _on_kart_hit(kart: KartBody) -> void:
	if kart.apply_hit(item_id, 1.2):
		EventBus.comic_popup_requested.emit(&"wham", kart.global_position + Vector3.UP * 1.5)
	_explode()


func _on_reflected(_origin: KartBody) -> void:
	direction = -direction
	_age = 0.0
