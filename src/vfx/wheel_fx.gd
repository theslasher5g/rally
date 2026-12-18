class_name WheelFx
extends Node3D
## Particle effects attached to one point near the ground (rear wheel or exhaust):
## surface spray (mud / sand / snow / water), drift sparks and boost flame.

enum Kind { SPRAY, SPARKS, FLAME, CLODS }

var kind: Kind = Kind.SPRAY
## CLODS only: 0 = thrown backwards (rear wheels), -1 / +1 = thrown out to the left / right (front wheels).
var side := 0.0
var particles: GPUParticles3D

var _process_mat: ParticleProcessMaterial
var _draw_mat: StandardMaterial3D
var _surface_id: StringName = &""


static func create(p_kind: Kind) -> WheelFx:
	var fx := WheelFx.new()
	fx.kind = p_kind
	fx.name = ["SprayFx", "SparkFx", "FlameFx", "ClodFx"][p_kind]
	return fx


func _ready() -> void:
	particles = GPUParticles3D.new()
	particles.emitting = false
	particles.local_coords = false
	particles.one_shot = false
	particles.fixed_fps = 0
	particles.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 8, 12))
	_process_mat = ParticleProcessMaterial.new()
	_draw_mat = StandardMaterial3D.new()
	_draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_draw_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_draw_mat.vertex_color_use_as_albedo = true
	var draw: Mesh
	if kind == Kind.CLODS:
		# Lit 3D lumps (mud clods / water drops) that arc through the air and tumble.
		_draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_draw_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		_draw_mat.roughness = 0.55
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 14
		ball.rings = 7
		ball.material = _draw_mat
		draw = ball
		_configure()
	else:
		_draw_mat.albedo_texture = _particle_texture()
		_configure()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.5, 0.5)
		quad.material = _draw_mat
		draw = quad
	particles.draw_pass_1 = draw
	particles.process_material = _process_mat
	add_child(particles)


## Adjusts the spray look to a surface (water = light fast droplets, snow/sand = softer clouds).
func apply_surface(surface_id: StringName) -> void:
	if (kind != Kind.SPRAY and kind != Kind.CLODS) or particles == null or surface_id == _surface_id:
		return
	_surface_id = surface_id
	if kind == Kind.CLODS:
		_apply_clod_surface(surface_id)
		return
	match surface_id:
		&"water":
			_process_mat.initial_velocity_min = 4.0
			_process_mat.initial_velocity_max = 9.0
			_process_mat.gravity = Vector3(0, -16.0, 0)
			_process_mat.scale_min = 0.3
			_process_mat.scale_max = 0.8
		&"sand", &"snow":
			_process_mat.initial_velocity_min = 2.0
			_process_mat.initial_velocity_max = 5.0
			_process_mat.gravity = Vector3(0, -5.0, 0)
			_process_mat.scale_min = 0.8
			_process_mat.scale_max = 2.0
		_:
			_process_mat.initial_velocity_min = 3.0
			_process_mat.initial_velocity_max = 7.0
			_process_mat.gravity = Vector3(0, -12.0, 0)
			_process_mat.scale_min = 0.5
			_process_mat.scale_max = 1.4


func _apply_clod_surface(surface_id: StringName) -> void:
	if surface_id == &"water":
		particles.amount = 80
		particles.lifetime = 0.9
		_process_mat.initial_velocity_min = 5.0
		_process_mat.initial_velocity_max = 12.0
		_process_mat.gravity = Vector3(0, -15.0, 0)
		_process_mat.scale_min = 0.06
		_process_mat.scale_max = 0.17
		_process_mat.spread = 38.0
	else:
		particles.amount = 44
		particles.lifetime = 1.1
		_process_mat.initial_velocity_min = 4.5
		_process_mat.initial_velocity_max = 11.0
		_process_mat.gravity = Vector3(0, -22.0, 0)
		_process_mat.scale_min = 0.12
		_process_mat.scale_max = 0.38
		_process_mat.spread = 34.0


## Switches emission on/off and sets tint and intensity (0..1).
func set_state(active: bool, color: Color, intensity: float) -> void:
	if particles == null:
		return
	particles.emitting = active
	if active:
		_process_mat.color = color
		particles.amount_ratio = clampf(intensity, 0.1, 1.0)


func _particle_texture() -> Texture2D:
	var sheet_name: String = ["mud_splash", "drift_spark", "boost_flame"][kind]
	var path := AssetLoader.vfx_sheet_path(sheet_name)
	if AssetLoader.has_asset(path):
		var meta := _read_sheet_meta(sheet_name)
		_draw_mat.particles_anim_h_frames = int(meta.get("frames_x", 1))
		_draw_mat.particles_anim_v_frames = int(meta.get("frames_y", 1))
		_draw_mat.particles_anim_loop = bool(meta.get("loop", false))
		# One pass through the sheet over each particle's lifetime.
		_process_mat.anim_speed_min = 1.0
		_process_mat.anim_speed_max = 1.0
	return AssetLoader.load_texture_or(path, func() -> Texture2D: return PlaceholderTextures.soft_circle())


func _read_sheet_meta(sheet_name: String) -> Dictionary:
	var json_path := "%s/vfx/vfx_%s_sheet.json" % [AssetLoader.ROOT, sheet_name]
	if not FileAccess.file_exists(json_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	return parsed if parsed is Dictionary else {}


func _configure() -> void:
	match kind:
		Kind.SPRAY:
			particles.amount = 72
			particles.lifetime = 0.9
			_process_mat.direction = Vector3(0, 0.9, 0.8)   # up and backwards (+Z is back)
			_process_mat.spread = 32.0
			_process_mat.initial_velocity_min = 3.0
			_process_mat.initial_velocity_max = 7.0
			_process_mat.gravity = Vector3(0, -12.0, 0)
			_process_mat.scale_min = 0.5
			_process_mat.scale_max = 1.4
		Kind.CLODS:
			particles.amount = 44
			particles.lifetime = 1.1
			particles.explosiveness = 0.0
			_process_mat.direction = Vector3(side, 1.0, 0.9 if side == 0.0 else 0.15)
			_process_mat.spread = 34.0
			_process_mat.initial_velocity_min = 4.5
			_process_mat.initial_velocity_max = 11.0
			_process_mat.gravity = Vector3(0, -22.0, 0)
			_process_mat.scale_min = 0.12
			_process_mat.scale_max = 0.38
			_process_mat.angular_velocity_min = -540.0
			_process_mat.angular_velocity_max = 540.0
			_draw_mat.vertex_color_use_as_albedo = true
		Kind.SPARKS:
			particles.amount = 40
			particles.lifetime = 0.4
			_draw_mat.albedo_color = Color(1.8, 1.8, 1.8)    # HDR: sparks glow in the bloom
			_process_mat.direction = Vector3(0, 0.6, 1.0)
			_process_mat.spread = 40.0
			_process_mat.initial_velocity_min = 4.0
			_process_mat.initial_velocity_max = 8.0
			_process_mat.gravity = Vector3(0, -9.0, 0)
			_process_mat.scale_min = 0.2
			_process_mat.scale_max = 0.5
			_draw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		Kind.FLAME:
			particles.amount = 32
			particles.lifetime = 0.3
			_process_mat.direction = Vector3(0, 0.1, 1.0)
			_process_mat.spread = 12.0
			_process_mat.initial_velocity_min = 6.0
			_process_mat.initial_velocity_max = 10.0
			_process_mat.gravity = Vector3.ZERO
			_process_mat.scale_min = 0.3
			_process_mat.scale_max = 0.6
			_draw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# Fade out over lifetime.
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	_process_mat.scale_curve = curve_tex
