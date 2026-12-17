class_name TireStack
extends ItemProjectile
## Stack of tyres that rolls backwards down the track and bumps the first kart it meets.

const SPEED := 24.0

var direction := Vector3.BACK     # set by RaceManager to the reverse driving direction


func _init() -> void:
	item_id = &"tire_stack"
	color = Color(0.12, 0.12, 0.12)
	lifetime = 10.0
	hit_radius = 1.3
	owner_grace = 0.8


func _step(delta: float) -> void:
	if blocked_ahead(direction, SPEED * delta + 0.8):
		_explode()
		return
	global_position += direction * SPEED * delta
	snap_to_ground(0.6)
	rotate_object_local(Vector3.RIGHT, -SPEED * delta / 0.6)


func _on_kart_hit(kart: KartBody) -> void:
	if kart.apply_hit(item_id, 1.0):
		EventBus.comic_popup_requested.emit(&"wham", kart.global_position + Vector3.UP * 1.5)
	_explode()


func _on_reflected(_origin: KartBody) -> void:
	direction = -direction


func _placeholder_visual() -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.6
	mesh.bottom_radius = 0.6
	mesh.height = 1.2
	mi.mesh = mesh
	mi.rotation_degrees.z = 90.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	var holder := Node3D.new()
	holder.add_child(mi)
	return holder
