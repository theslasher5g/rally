class_name PreviewStage
extends SubViewportContainer
## Small turntable 3D preview used by the selection screen. Shows one model at a time
## (kart or driver). Missing models fall back to AssetLoader placeholders.

const KART_PLACEHOLDER := Vector3(1.2, 0.6, 2.0)
const DRIVER_PLACEHOLDER := Vector3(0.6, 1.2, 0.6)

var _viewport: SubViewport
var _pivot: Node3D
var _current: Node3D
var _cache: Dictionary = {}
var spin_speed := 0.6
var _dragging := false
var _custom: Node3D
var _custom_key := ""


func _ready() -> void:
	stretch = true
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.size = Vector2i(900, 800)
	add_child(_viewport)

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0.0, 1.8, 6.6)
	_viewport.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0.0, 0.7, 0.0))

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45.0, 35.0, 0.0)
	sun.light_energy = 1.4
	_viewport.add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.85, 0.75)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)

	# Turntable disc under the model.
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.8
	cyl.bottom_radius = 1.8
	cyl.height = 0.08
	disc.mesh = cyl
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = ComicTheme.MUD_LIGHT
	disc_mat.roughness = 1.0
	disc.material_override = disc_mat
	disc.position.y = -0.04
	_viewport.add_child(disc)

	_pivot = Node3D.new()
	_viewport.add_child(_pivot)


func _process(delta: float) -> void:
	if _pivot == null:
		return
	# Right stick turns the model by hand; mouse drag does the same. Auto spin pauses meanwhile.
	var stick := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(stick) > 0.25:
		_pivot.rotate_y(stick * 3.0 * delta)
	elif not _dragging:
		_pivot.rotate_y(spin_speed * delta)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging and _pivot:
		_pivot.rotate_y((event as InputEventMouseMotion).relative.x * 0.012)


## Kart with the given (not yet equipped) garage parts, for the garage preview. Keeps the current
## rotation. `equipped`: slot -> part id. Rebuilds only when the model or parts changed.
func show_kart_custom(model_id: String, equipped: Dictionary) -> void:
	var key := "%s|%s" % [model_id, str(equipped)]
	if key == _custom_key and _current == _custom and _custom != null:
		return
	_custom_key = key
	if _current:
		_current.visible = false
	if _custom:
		_custom.queue_free()
	var path := AssetLoader.kart_model_path(model_id)
	var model := AssetLoader.instantiate_model(path, KART_PLACEHOLDER)
	_pivot.add_child(model)
	_fit(model, 3.4)
	var mat: ShaderMaterial
	if AssetLoader.has_asset(path):
		mat = CelMaterial.make_kart(
			AssetLoader.load_texture(AssetLoader.kart_texture_path(model_id, "albedo")),
			AssetLoader.load_texture(AssetLoader.kart_texture_path(model_id, "normal"), Vector2i(8, 8), Color(0.5, 0.5, 1.0)),
			AssetLoader.load_texture(AssetLoader.kart_texture_path(model_id, "orm"), Vector2i(8, 8), Color(1.0, 0.8, 0.0)),
			PlaceholderTextures.noise_mask())
	else:
		mat = CelMaterial.make_solid(Color(0.9, 0.25, 0.12))
		mat.set_shader_parameter("dirt_mask", PlaceholderTextures.noise_mask())
	CelMaterial.apply_to_meshes(model, mat)
	KartCosmetics.apply(model, equipped, mat)
	_custom = model
	_current = model


func show_kart(model_id: String) -> void:
	var path := AssetLoader.kart_model_path(model_id)
	_show(path, KART_PLACEHOLDER, 3.4)


func show_driver(char_id: String) -> void:
	var path := AssetLoader.character_model_path(char_id)
	_show(path, DRIVER_PLACEHOLDER, 2.4)
	CelMaterial.add_outline(_current, 0.02)


func current_model() -> Node3D:
	return _current


func _show(path: String, placeholder: Vector3, target_size: float) -> void:
	if _current:
		_current.visible = false
	if not _cache.has(path):
		var model := AssetLoader.instantiate_model(path, placeholder)
		# Animate a parent so the pop-in never overwrites the fitted model scale.
		var holder := Node3D.new()
		_pivot.add_child(holder)
		holder.add_child(model)
		_fit(model, target_size)
		_cache[path] = holder
	_current = _cache[path]
	_current.visible = true
	_pivot.rotation = Vector3(0, 2.18, 0) if placeholder == KART_PLACEHOLDER else Vector3.ZERO
	# Pop-in
	_current.scale = Vector3.ONE * 0.85
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_current, "scale", Vector3.ONE, 0.25)


## Scales the model so its largest dimension equals `target_size` and centers it on the origin (feet on y=0).
func _fit(model: Node3D, target_size: float) -> void:
	var box := _merged_aabb(model)
	if box.size == Vector3.ZERO:
		return
	var s := target_size / maxf(box.size.x, maxf(box.size.y, box.size.z))
	model.scale = Vector3.ONE * s
	var center := box.get_center()
	model.position = Vector3(-center.x * s, -box.position.y * s, -center.z * s)


static func _merged_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var local := root.global_transform.affine_inverse() * mi.global_transform
		var b := local * mi.get_aabb()
		if first:
			result = b
			first = false
		else:
			result = result.merge(b)
	return result
