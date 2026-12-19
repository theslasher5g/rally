class_name GraphicsFx
extends RefCounted
## Visual upgrade shared by all tracks: volumetric sky clouds, filmic tonemapping, bloom, SSAO,
## SSIL, sun shafts (volumetric fog), soft sun shadows and a screen finishing pass (vignette,
## aberration, grain). Called after the track specific environment was applied, so it only fills
## in what the track left at its default and never overrides Astra's farm grading.

const SKY_SHADER := preload("res://src/shaders/sky_clouds.gdshader")
const POST_SHADER := preload("res://src/shaders/post_fx.gdshader")

## Per time of day: cloud cover/tint, sun shaft density, stars, grading strength.
const LOOK := {
	&"day": {"cover": 0.58, "shade": Color(0.50, 0.58, 0.76), "sun": Color(1.0, 0.93, 0.80), "sun_str": 1.0,
		"stars": 0.0, "shafts": 0.010, "glow": 0.75, "vignette": 0.34, "ground": Color(0.50, 0.58, 0.55)},
	&"dusk": {"cover": 0.62, "shade": Color(0.42, 0.34, 0.55), "sun": Color(1.0, 0.58, 0.32), "sun_str": 1.25,
		"stars": 0.25, "shafts": 0.016, "glow": 0.95, "vignette": 0.42, "ground": Color(0.35, 0.28, 0.36)},
	&"night": {"cover": 0.4, "shade": Color(0.09, 0.12, 0.26), "sun": Color(0.55, 0.68, 1.0), "sun_str": 0.22,
		"stars": 1.0, "shafts": 0.004, "glow": 1.0, "vignette": 0.5, "ground": Color(0.06, 0.08, 0.16)},
	&"fog": {"cover": 1.0, "shade": Color(0.58, 0.59, 0.62), "sun": Color(0.9, 0.9, 0.92), "sun_str": 0.35,
		"stars": 0.0, "shafts": 0.0, "glow": 0.5, "vignette": 0.3, "ground": Color(0.66, 0.66, 0.68)},
}


## `keep_sky`: leave the sky alone (farm panorama by Astra). Returns nothing, mutates env and sun.
static func apply(env: Environment, sun: DirectionalLight3D, tod: StringName, keep_sky: bool = false) -> void:
	var look: Dictionary = LOOK.get(tod, LOOK[&"day"])
	if not keep_sky:
		_apply_sky(env, tod, look)
	# Tone mapping and grading, unless the track already has its own (farm).
	if env.tonemap_mode == Environment.TONE_MAPPER_LINEAR:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.95
		env.tonemap_white = 5.0
	if not env.adjustment_enabled:
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.1
		env.adjustment_saturation = 1.12
	if not env.glow_enabled:
		env.glow_enabled = true
		env.glow_intensity = float(look["glow"])
		env.glow_bloom = 0.05
		env.glow_hdr_threshold = 1.0
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	if not env.ssao_enabled:
		env.ssao_enabled = true
		env.ssao_radius = 1.6
		env.ssao_intensity = 2.2
		env.ssao_power = 1.5
	# Screen-space reflections: Astras Renders haben deutlich mehr Spiegelung auf den Flächen.
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.2
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.9
	# Luftperspektive: ferne Kulissen (Berge) werden zum Horizont hin blasser und gedämpfter.
	if not env.fog_enabled:
		env.fog_enabled = true
		env.fog_light_color = (look["shade"] as Color).lerp(Color(0.75, 0.8, 0.88), 0.5)
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_sky_affect = 0.0
		env.fog_aerial_perspective = 0.35
		env.fog_depth_begin = 90.0
		env.fog_depth_end = 520.0
		env.fog_depth_curve = 1.6
	# Sun shafts through haze.
	var shafts := float(look["shafts"])
	if shafts > 0.0:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = shafts
		env.volumetric_fog_albedo = (look["sun"] as Color).lerp(Color.WHITE, 0.4)
		env.volumetric_fog_anisotropy = 0.72
		env.volumetric_fog_length = 140.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_ambient_inject = 0.4
		env.volumetric_fog_sky_affect = 0.0
		sun.light_volumetric_fog_energy = 1.6
	# Softer, more stable sun shadows.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.light_angular_distance = 0.6
	if sun.shadow_blur < 1.2:
		sun.shadow_blur = 1.2


static func _apply_sky(env: Environment, tod: StringName, look: Dictionary) -> void:
	var top := Color(0.25, 0.5, 0.95)
	var hor := Color(0.75, 0.88, 1.0)
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		var old: ProceduralSkyMaterial = env.sky.sky_material
		top = old.sky_top_color
		hor = old.sky_horizon_color
	var mat := ShaderMaterial.new()
	mat.shader = SKY_SHADER
	mat.set_shader_parameter("top_color", top)
	mat.set_shader_parameter("horizon_color", hor)
	mat.set_shader_parameter("ground_color", look["ground"])
	mat.set_shader_parameter("sun_color", look["sun"])
	mat.set_shader_parameter("sun_strength", look["sun_str"])
	mat.set_shader_parameter("cloud_shade_color", look["shade"])
	mat.set_shader_parameter("cloud_cover", look["cover"])
	mat.set_shader_parameter("star_amount", look["stars"])
	var sky := Sky.new()
	sky.sky_material = mat
	sky.process_mode = Sky.PROCESS_MODE_QUALITY      # radiance rendered once, clouds stay cheap
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.fog_sky_affect = 0.0 if tod != &"fog" else 1.0


## Screen finishing layer (below the HUD). Add to the scene tree of the race.
static func make_post_layer(tod: StringName) -> CanvasLayer:
	var look: Dictionary = LOOK.get(tod, LOOK[&"day"])
	var layer := CanvasLayer.new()
	layer.name = "PostFx"
	layer.layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = POST_SHADER
	mat.set_shader_parameter("vignette", look["vignette"])
	rect.material = mat
	layer.add_child(rect)
	return layer
