class_name OilSlick
extends ItemProjectile
## Dropped behind the kart. The first kart to drive over it loses grip and spins.

const SLIP_SECONDS := 2.0


func _init() -> void:
	item_id = &"oil_slick"
	color = Color(0.08, 0.08, 0.12)
	lifetime = 25.0
	hit_radius = 1.9
	owner_grace = 1.0


func _ready() -> void:
	super._ready()
	snap_to_ground(0.05)


func _step(_delta: float) -> void:
	pass


func _on_kart_hit(kart: KartBody) -> void:
	if kart.shield_time > 0.0:
		kart.shield_time = 0.0
		EventBus.comic_popup_requested.emit(&"pow", kart.global_position + Vector3.UP * 1.5)
		_explode()
		return
	kart.slip_time = SLIP_SECONDS
	kart.drift.cancel()
	kart.angular_velocity += Vector3.UP * (4.0 if randf() < 0.5 else -4.0)
	EventBus.kart_hit.emit(kart.kart_id, item_id)
	EventBus.comic_popup_requested.emit(&"whoosh", kart.global_position + Vector3.UP * 1.5)
	_explode()


func _placeholder_visual() -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.7
	mesh.bottom_radius = 1.7
	mesh.height = 0.04
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.1
	mat.metallic = 0.4
	mi.material_override = mat
	return mi
