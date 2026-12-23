class_name WeatherFx
extends Node3D
## Weather effects around the camera target for the M5 twists: rain, snow flurries, drifting dust
## and a heat shimmer that wobbles the picture. Each strength is 0..1 (`set_strengths`), the node
## follows `follow` and only costs something while a strength is above zero.

const BOX := Vector3(46.0, 1.0, 46.0)
const HEIGHT := 18.0

var follow: Node3D

var _rain: GPUParticles3D
var _snow: GPUParticles3D
var _dust: GPUParticles3D
var _heat_layer: CanvasLayer
var _heat_rect: ColorRect
var _heat_mat: ShaderMaterial


func _ready() -> void:
	_rain = _make_particles("Rain", 1400, 1.0, Vector3(0.12, -1.0, 0.0), 24.0, 30.0, Vector3(0, -10, 0),
			Vector2(0.03, 0.9), Color(0.75, 0.85, 1.0, 0.55), true)
	_snow = _make_particles("Snow", 1100, 4.0, Vector3(0.25, -1.0, 0.1), 1.2, 2.4, Vector3(0.4, -0.3, 0.2),
			Vector2(0.11, 0.11), Color(1, 1, 1, 0.85), false)
	_dust = _make_particles("Dust", 260, 3.5, Vector3(1.0, 0.05, 0.3), 5.0, 9.0, Vector3(0, 0.3, 0),
			Vector2(2.6, 2.6), Color(0.82, 0.68, 0.45, 0.16), false)
	(_dust.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(BOX.x * 0.5, 3.0, BOX.z * 0.5)
	_dust.position.y = -HEIGHT + 3.0
	_build_heat()


func _process(_delta: float) -> void:
	if follow != null and is_instance_valid(follow):
		global_position = follow.global_position + Vector3.UP * HEIGHT
		global_rotation = Vector3.ZERO


## Sets all strengths (0..1). Zero turns the matching effect off completely.
func set_strengths(rain: float, snow: float, dust: float, heat: float) -> void:
	_set_fx(_rain, rain, 0.05)
	_set_fx(_snow, snow, 0.05)
	_set_fx(_dust, dust, 0.1)
	if _heat_layer != null:
		_heat_rect.visible = heat > 0.02
		_heat_mat.set_shader_parameter(&"strength", heat)


## Current rain amount 0..1 (rain sound).
func rain_strength() -> float:
	return _rain.amount_ratio if _rain != null and _rain.emitting else 0.0


func _set_fx(p: GPUParticles3D, strength: float, min_ratio: float) -> void:
	if p == null:
		return
	p.emitting = strength > 0.02
	p.amount_ratio = clampf(strength, min_ratio, 1.0)


func _make_particles(node_name: String, amount: int, life: float, dir: Vector3, vmin: float, vmax: float,
		gravity: Vector3, size: Vector2, color: Color, stretched: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = life
	p.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 40, 60))
	p.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = BOX * 0.5
	pm.direction = dir
	pm.spread = 2.0 if stretched else 25.0
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = gravity
	if not stretched:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.8
		pm.turbulence_noise_scale = 2.0
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _build_heat() -> void:
	_heat_layer = CanvasLayer.new()
	_heat_layer.layer = 3
	_heat_rect = ColorRect.new()
	_heat_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_heat_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heat_rect.visible = false
	_heat_mat = ShaderMaterial.new()
	_heat_mat.shader = load("res://src/track/shaders/heat_shimmer.gdshader") as Shader
	_heat_rect.material = _heat_mat
	_heat_layer.add_child(_heat_rect)
	add_child(_heat_layer)
