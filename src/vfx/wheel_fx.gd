class_name WheelFx
extends Node3D
## Particle effects attached to one point near the ground (rear wheel or exhaust):
## surface spray (mud / water / sand / snow / dust / leaves / tyre smoke), drift sparks, boost flame
## and lit 3D clods.

enum Kind { SPRAY, SPARKS, FLAME, CLODS }

## Spray looks: flipbook sheet, start speed, gravity, size and whether it billows (grows, drifts).
const PROFILES := {
	&"mud": {"sheet": "mud_splash", "v": Vector2(3.5, 8.0), "g": -12.0, "s": Vector2(1.4, 3.2), "puff": false},
	&"water": {"sheet": "water_splash", "v": Vector2(4.0, 9.0), "g": -14.0, "s": Vector2(1.8, 4.0), "puff": false},
	&"sand": {"sheet": "sand_puff", "v": Vector2(2.0, 5.0), "g": -2.5, "s": Vector2(1.6, 3.4), "puff": true},
	&"snow": {"sheet": "snow_puff", "v": Vector2(2.0, 5.5), "g": -3.5, "s": Vector2(1.6, 3.4), "puff": true},
	&"dust": {"sheet": "dust_puff", "v": Vector2(1.5, 4.0), "g": -0.5, "s": Vector2(1.6, 3.6), "puff": true},
	&"leaves": {"sheet": "leaf_swirl", "v": Vector2(2.5, 6.0), "g": -5.0, "s": Vector2(1.6, 3.0), "puff": false},
	&"smoke": {"sheet": "smoke_puff", "v": Vector2(0.6, 2.2), "g": 1.2, "s": Vector2(1.4, 3.2), "puff": true},
}
## Surface id -> profile. Everything unlisted throws dust.
const SURFACE_PROFILE := {
	&"mud": &"mud", &"clay": &"mud", &"water": &"water", &"sand": &"sand", &"black_sand": &"sand",
	&"snow": &"snow", &"packed_snow": &"snow", &"ice": &"snow", &"leaves": &"leaves", &"smoke": &"smoke",
}
## Colour the delivered sheet was painted for; the surface colour is applied relative to it, otherwise
## brown mud on a brown sheet would end up almost black.
const SHEET_BASE := {
	&"mud": Color(0.35, 0.22, 0.12), &"sand": Color(0.85, 0.7, 0.45), &"dust": Color(0.7, 0.6, 0.45),
}

var kind: Kind = Kind.SPRAY
## CLODS only: 0 = thrown backwards (rear wheels), -1 / +1 = thrown out to the left / right (front wheels).
var side := 0.0
## Share of the full particle count (bots and low graphics settings use fewer).
var density := 1.0
var particles: GPUParticles3D

var _process_mat: ParticleProcessMaterial
var _draw_mat: StandardMaterial3D
var _surface_id: StringName = &""
static var _meta_cache: Dictionary = {}


static func create(p_kind: Kind, p_density := 1.0) -> WheelFx:
	var fx := WheelFx.new()
	fx.kind = p_kind
	fx.density = p_density
	fx.name = ["SprayFx", "SparkFx", "FlameFx", "ClodFx"][p_kind]
	return fx


## Pure rule: which spray look belongs to a surface.
static func profile_for(surface_id: StringName) -> StringName:
	return SURFACE_PROFILE.get(surface_id, &"dust")


## Pure rule: particle colour for a surface, relative to the colours painted into the sheet.
## Particles are unshaded, so they are dimmed on dark tracks (`dark` = Headlights.level).
static func tint_for(surface_id: StringName, surface_color: Color, dark := 0.0) -> Color:
	var profile := profile_for(surface_id)
	var c := Color.WHITE
	if SHEET_BASE.has(profile):
		var base: Color = SHEET_BASE[profile]
		c = Color(clampf(surface_color.r / base.r, 0.25, 1.6), clampf(surface_color.g / base.g, 0.25, 1.6),
				clampf(surface_color.b / base.b, 0.25, 1.6))
	var dim := lerpf(1.0, 0.4, clampf(dark, 0.0, 1.0))
	return Color(c.r * dim, c.g * dim, c.b * dim)


func _ready() -> void:
	particles = GPUParticles3D.new()
	particles.emitting = false
	particles.local_coords = false
	particles.one_shot = false
	particles.fixed_fps = 0
	particles.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 9, 24))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		_draw_mat.roughness = 0.35      # wet: catches the sun
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 0.8
		ball.radial_segments = 8
		ball.rings = 4
		ball.material = _draw_mat
		draw = ball
	else:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.5, 0.5)
		quad.material = _draw_mat
		draw = quad
	_configure()
	particles.amount = maxi(4, roundi(particles.amount * density))
	particles.draw_pass_1 = draw
	particles.process_material = _process_mat
	add_child(particles)


## Switches the look to a surface (or to "smoke" for spinning / sliding tyres on hard ground).
func apply_surface(surface_id: StringName) -> void:
	if (kind != Kind.SPRAY and kind != Kind.CLODS) or particles == null or surface_id == _surface_id:
		return
	var old := profile_for(_surface_id) if _surface_id != &"" else &""
	_surface_id = surface_id
	if kind == Kind.CLODS:
		_apply_clod_surface(surface_id)
	elif profile_for(surface_id) != old:
		_apply_profile(PROFILES[profile_for(surface_id)])


func _apply_profile(p: Dictionary) -> void:
	_use_sheet(p["sheet"])
	var v: Vector2 = p["v"]
	var s: Vector2 = p["s"]
	_process_mat.initial_velocity_min = v.x
	_process_mat.initial_velocity_max = v.y
	_process_mat.gravity = Vector3(0, p["g"], 0)
	_process_mat.scale_min = s.x
	_process_mat.scale_max = s.y
	var puff: bool = p["puff"]
	_process_mat.damping_min = 1.0 if puff else 0.0
	_process_mat.damping_max = 2.5 if puff else 0.0
	_process_mat.angle_min = -35.0 if puff else -12.0
	_process_mat.angle_max = 35.0 if puff else 12.0
	# Clouds melt into the ground instead of cutting it with a hard line.
	_draw_mat.proximity_fade_enabled = puff
	_draw_mat.proximity_fade_distance = 0.5


func _apply_clod_surface(surface_id: StringName) -> void:
	# `amount` and `lifetime` stay untouched: changing them would restart the whole system.
	if surface_id == &"water":
		_process_mat.initial_velocity_min = 5.0
		_process_mat.initial_velocity_max = 12.0
		_process_mat.gravity = Vector3(0, -15.0, 0)
		_process_mat.scale_min = 0.06
		_process_mat.scale_max = 0.17
		_process_mat.spread = 38.0
		_draw_mat.roughness = 0.08
	else:
		_process_mat.initial_velocity_min = 4.5
		_process_mat.initial_velocity_max = 11.0
		_process_mat.gravity = Vector3(0, -22.0, 0)
		_process_mat.scale_min = 0.10
		_process_mat.scale_max = 0.36
		_process_mat.spread = 34.0
		_draw_mat.roughness = 0.35


## Switches emission on/off and sets tint and intensity (0..1).
func set_state(active: bool, color: Color, intensity: float) -> void:
	if particles == null:
		return
	if particles.emitting != active:
		particles.emitting = active
	if active:
		_process_mat.color = color
		particles.amount_ratio = clampf(intensity, 0.1, 1.0)


func _use_sheet(sheet_name: String) -> void:
	var path := AssetLoader.vfx_sheet_path(sheet_name)
	var meta := _read_sheet_meta(sheet_name) if AssetLoader.has_asset(path) else {}
	_draw_mat.particles_anim_h_frames = int(meta.get("frames_x", 1))
	_draw_mat.particles_anim_v_frames = int(meta.get("frames_y", 1))
	_draw_mat.particles_anim_loop = bool(meta.get("loop", false))
	# One pass through the sheet over each particle's lifetime.
	_process_mat.anim_speed_min = 1.0
	_process_mat.anim_speed_max = 1.0
	_draw_mat.albedo_texture = AssetLoader.load_texture_or(path,
			func() -> Texture2D: return PlaceholderTextures.soft_circle())


static func _read_sheet_meta(sheet_name: String) -> Dictionary:
	if _meta_cache.has(sheet_name):
		return _meta_cache[sheet_name]
	var json_path := "%s/vfx/vfx_%s_sheet.json" % [AssetLoader.ROOT, sheet_name]
	var parsed: Variant = null
	if FileAccess.file_exists(json_path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	var meta: Dictionary = parsed if parsed is Dictionary else {}
	_meta_cache[sheet_name] = meta
	return meta


func _configure() -> void:
	match kind:
		Kind.SPRAY:
			particles.amount = 72
			particles.lifetime = 0.9
			_process_mat.direction = Vector3(0, 0.9, 0.8)   # up and backwards (+Z is back)
			_process_mat.spread = 32.0
			_apply_profile(PROFILES[&"dust"])
			_surface_id = &"dust"
		Kind.CLODS:
			particles.amount = 64
			particles.lifetime = 1.0
			particles.explosiveness = 0.0
			_process_mat.direction = Vector3(side, 1.0, 0.9 if side == 0.0 else 0.15)
			_process_mat.angular_velocity_min = -540.0
			_process_mat.angular_velocity_max = 540.0
			_apply_clod_surface(&"mud")
			_surface_id = &"mud"
		Kind.SPARKS:
			_use_sheet("drift_spark")
			particles.amount = 40
			particles.lifetime = 0.4
			_draw_mat.albedo_color = Color(2.2, 2.2, 2.2)    # HDR: sparks glow in the bloom
			_process_mat.direction = Vector3(0, 0.6, 1.0)
			_process_mat.spread = 40.0
			_process_mat.initial_velocity_min = 4.0
			_process_mat.initial_velocity_max = 8.0
			_process_mat.gravity = Vector3(0, -9.0, 0)
			_process_mat.scale_min = 0.5
			_process_mat.scale_max = 1.3
			_draw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		Kind.FLAME:
			_use_sheet("boost_flame")
			particles.amount = 48
			particles.lifetime = 0.28
			_draw_mat.albedo_color = Color(2.0, 2.0, 2.0)
			_process_mat.direction = Vector3(0, 0.1, 1.0)
			_process_mat.spread = 12.0
			_process_mat.initial_velocity_min = 6.0
			_process_mat.initial_velocity_max = 10.0
			_process_mat.gravity = Vector3.ZERO
			# The sheet shows the flame hanging down: turn it so the tongues lick upwards.
			_process_mat.angle_min = 160.0
			_process_mat.angle_max = 200.0
			_process_mat.scale_min = 0.8
			_process_mat.scale_max = 1.6
			_draw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var curve := Curve.new()
	if kind == Kind.SPRAY:
		# Billows out quickly; the alpha ramp below does the fading.
		curve.add_point(Vector2(0.0, 0.45))
		curve.add_point(Vector2(0.4, 0.85))
		curve.add_point(Vector2(1.0, 1.0))
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		ramp.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
		var ramp_tex := GradientTexture1D.new()
		ramp_tex.gradient = ramp
		_process_mat.color_ramp = ramp_tex
	else:
		curve.add_point(Vector2(0.0, 1.0))
		curve.add_point(Vector2(1.0, 0.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	_process_mat.scale_curve = curve_tex
