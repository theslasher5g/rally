class_name MudBomb
extends ItemProjectile
## Thrown forward (or backward). Explodes on the first kart or wall, spinning out everything in
## its blast and covering them in mud.

const SPEED := 46.0
const BLAST_RADIUS := 3.4

var direction := Vector3.FORWARD
var inherit_speed := 0.0


func _init() -> void:
	item_id = &"mud_bomb"
	color = Color(0.45, 0.28, 0.12)
	lifetime = 4.0
	hit_radius = 1.2


func _step(delta: float) -> void:
	var speed := SPEED + inherit_speed
	if blocked_ahead(direction, speed * delta + 0.6):
		_explode()
		return
	global_position += direction * speed * delta
	snap_to_ground(0.7)


func _explode() -> void:
	if _dead:
		return
	for k in karts:
		var kart := k as KartBody
		if kart == null or not is_instance_valid(kart):
			continue
		if kart.global_position.distance_to(global_position) <= BLAST_RADIUS:
			if kart.apply_hit(item_id):
				kart.dirt = minf(1.0, kart.dirt + 0.8)
				EventBus.comic_popup_requested.emit(&"splat", kart.global_position + Vector3.UP * 1.5)
	super._explode()


func _on_reflected(_origin: KartBody) -> void:
	direction = -direction
