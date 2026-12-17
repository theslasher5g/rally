class_name ItemProjectile
extends Node3D
## Base class for thrown/placed item objects (mud bomb, oil slick, homing rocket).
## Hits are plain distance checks against the race's karts, which is deterministic and cheap.

var item_id: StringName = &""
var owner_id := -1
var karts: Array = []           # Array[KartBody], shared with RaceManager
var lifetime := 6.0
var hit_radius := 1.6
var owner_grace := 0.6          # seconds during which the owner cannot be hit
var color := Color.WHITE

var _age := 0.0
var _dead := false


func _ready() -> void:
	add_child(_build_visual())


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_age += delta
	if _age >= lifetime:
		_expire()
		return
	_step(delta)
	if _dead:
		return
	for k in karts:
		var kart := k as KartBody
		if kart == null or not is_instance_valid(kart):
			continue
		if kart.kart_id == owner_id and _age < owner_grace:
			continue
		if kart.global_position.distance_to(global_position) <= hit_radius + 0.8:
			_on_kart_hit(kart)
			if _dead:
				return


## Subclasses move themselves here.
func _step(_delta: float) -> void:
	pass


func _on_kart_hit(_kart: KartBody) -> void:
	_explode()


func _expire() -> void:
	_dead = true
	queue_free()


func _explode() -> void:
	if _dead:
		return
	_dead = true
	spawn_burst(get_parent(), global_position, color)
	queue_free()


## Snaps the object to the ground below it. Returns false if there is no ground.
func snap_to_ground(height := 0.5) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 3.0
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	global_position = hit["position"] + Vector3.UP * height
	return true


## True if a wall blocks the way within `distance` along `dir`.
func blocked_ahead(dir: Vector3, distance: float) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + dir * distance, 1)
	return not space.intersect_ray(q).is_empty()


func _build_visual() -> Node3D:
	var path := AssetLoader.item_model_path(String(item_id))
	if AssetLoader.has_asset(path):
		return AssetLoader.instantiate_model(path)
	return _placeholder_visual()


func _placeholder_visual() -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.45
	mesh.height = 0.9
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.4
	mi.material_override = mat
	return mi


## Short comic-style flash used for impacts until real impact VFX assets exist.
static func spawn_burst(parent: Node, pos: Vector3, tint: Color) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.3
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 3.2, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.chain().tween_callback(mi.queue_free)
