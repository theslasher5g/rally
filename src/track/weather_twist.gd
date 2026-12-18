class_name WeatherTwist
extends Node
## Reusable track twist: the weather changes every lap (see `Weather`). Rain makes the ground
## muddier through `SurfaceRegistry.set_wetness` (grip, speed, drift and dirt all follow), darkens
## the sky, shows rain, wets registered materials and fills puddles. Any track can use it:
## create it, call `setup`, then register its materials and puddles.

signal weather_changed(kind: int, lap: int)

const RAIN_BOX := Vector3(50.0, 1.0, 50.0)
const RAIN_HEIGHT := 22.0
const PUDDLE_MIN_WETNESS := 0.35        # puddles get a collider (water surface) above this value

var weather_seed := 4242
var current: Weather.Kind = Weather.Kind.SUNNY
var wetness := 0.0
var lap := 1
## Debug: when true the lap schedule is ignored (see `force_weather`).
var forced := false

var _race: RaceManager
var _laps := 3
var _schedule: Array[Weather.Kind] = []
var _env: Environment
var _sun: DirectionalLight3D
var _follow: Node3D
var _sky_material: ProceduralSkyMaterial
var _pano_material: PanoramaSkyMaterial
var _rain: GPUParticles3D
var _hint: Label
var _hint_time := 0.0
var _wet_materials: Array[Dictionary] = []     # {mat, color, roughness}
var _wet_shaders: Array[ShaderMaterial] = []   # ground shaders with a `wetness` uniform
var _puddles: Array[Dictionary] = []           # {body, mesh, base_alpha}
var _sun_energy := 1.0
var _sun_color := Color.WHITE
var _sky_top := Color.WHITE
var _sky_horizon := Color.WHITE
var _flash := 0.0
var _flash_timer := 0.0
var _rng := RandomNumberGenerator.new()


func setup(race: RaceManager, laps: int, env: Environment, sun: DirectionalLight3D, follow: Node3D,
		seed_value := 4242) -> void:
	_race = race
	_laps = laps
	_env = env
	_sun = sun
	_follow = follow
	weather_seed = seed_value
	_rng.seed = seed_value
	_schedule = Weather.schedule(seed_value, laps)
	current = _schedule[0]
	_sun_energy = sun.light_energy if sun != null else 1.0
	_sun_color = sun.light_color if sun != null else Color.WHITE
	if env != null and env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		_sky_material = env.sky.sky_material
		_sky_top = _sky_material.sky_top_color
		_sky_horizon = _sky_material.sky_horizon_color
	elif env != null and env.sky != null and env.sky.sky_material is PanoramaSkyMaterial:
		_pano_material = env.sky.sky_material
	_build_rain()
	_build_hint()
	SurfaceRegistry.set_wetness(0.0)
	_apply_visuals()


func _exit_tree() -> void:
	# The wetness is global state: never leak it into the next scene (menu, other track).
	SurfaceRegistry.set_wetness(0.0)


## Schedule shown for tests and HUD (weather of each lap).
func schedule() -> Array[Weather.Kind]:
	return _schedule


## Registers a material that darkens and gets glossy when wet.
func register_wet_material(mat: StandardMaterial3D) -> void:
	_wet_materials.append({"mat": mat, "color": mat.albedo_color, "roughness": mat.roughness})


## Registers a ground shader material that has a `wetness` uniform (darker, glossy, puddles).
func register_wet_shader(sm: ShaderMaterial) -> void:
	_wet_shaders.append(sm)


## Registers a puddle: a visual mesh and a thin collider body (surface "water" metadata).
func register_puddle(body: StaticBody3D, mesh: MeshInstance3D) -> void:
	_puddles.append({"body": body, "mesh": mesh})
	body.collision_layer = 0
	mesh.visible = false


func _physics_process(delta: float) -> void:
	if _race == null:
		return
	var new_lap := _leader_lap()
	if not forced and (new_lap != lap or _schedule.is_empty()):
		lap = new_lap
		_set_weather(_schedule[clampi(lap - 1, 0, _schedule.size() - 1)])
	wetness = Weather.step_wetness(wetness, current, delta)
	SurfaceRegistry.set_wetness(wetness)
	_update_flash(delta)
	_apply_visuals()
	if _hint_time > 0.0:
		_hint_time -= delta
		_hint.modulate.a = clampf(_hint_time, 0.0, 1.0)
		_hint.visible = _hint_time > 0.0
	if _rain != null and _follow != null and is_instance_valid(_follow):
		_rain.global_position = _follow.global_position + Vector3.UP * RAIN_HEIGHT


## Debug: pins the weather to `kind` until the end of the race.
func force_weather(kind: Weather.Kind) -> void:
	forced = true
	_set_weather(kind)


func _leader_lap() -> int:
	var best := 1
	for r in _race.racers:
		best = maxi(best, r.progress.current_lap())
	return mini(best, _laps)


func _set_weather(kind: Weather.Kind) -> void:
	if kind == current and _hint_time > 0.0:
		return
	var changed := kind != current
	current = kind
	if changed or lap > 1:
		_show_hint(kind)
	weather_changed.emit(kind, lap)


func _show_hint(kind: Weather.Kind) -> void:
	var key := "WEATHER_SUNNY"
	match kind:
		Weather.Kind.CLOUDY:
			key = "WEATHER_CLOUDY"
		Weather.Kind.RAIN:
			key = "WEATHER_RAIN"
		Weather.Kind.STORM:
			key = "WEATHER_STORM"
	_hint.text = tr(key)
	_hint_time = 4.0


func _update_flash(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 4.0)
	if current != Weather.Kind.STORM:
		return
	_flash_timer -= delta
	if _flash_timer <= 0.0:
		_flash = 1.0
		_flash_timer = _rng.randf_range(5.0, 12.0)


## Mixes sky, light, fog, rain, wet materials and puddles with the current wetness.
func _apply_visuals() -> void:
	var gloom := clampf(wetness, 0.0, 1.0)
	if _sun != null:
		_sun.light_energy = lerpf(_sun_energy, _sun_energy * 0.35, gloom) + _flash * 1.5
		_sun.light_color = _sun_color.lerp(Color(0.7, 0.78, 0.9), gloom)
	if _sky_material != null:
		var grey_top := Color(0.28, 0.32, 0.4)
		var grey_hor := Color(0.55, 0.6, 0.66)
		_sky_material.sky_top_color = _sky_top.lerp(grey_top, gloom)
		_sky_material.sky_horizon_color = _sky_horizon.lerp(grey_hor, gloom)
	if _pano_material != null:
		_pano_material.energy_multiplier = lerpf(1.0, 0.4, gloom)
	if _env != null:
		_env.fog_enabled = gloom > 0.05
		_env.fog_light_color = Color(0.6, 0.64, 0.7)
		_env.fog_density = 0.002 + 0.006 * gloom
	for m in _wet_materials:
		var mat: StandardMaterial3D = m["mat"]
		mat.albedo_color = (m["color"] as Color).darkened(0.35 * wetness)
		mat.roughness = lerpf(m["roughness"], 0.25, wetness)
	for sm in _wet_shaders:
		sm.set_shader_parameter(&"wetness", wetness)
	var puddles_on := wetness >= PUDDLE_MIN_WETNESS
	for p in _puddles:
		var mesh: MeshInstance3D = p["mesh"]
		var body: StaticBody3D = p["body"]
		mesh.visible = wetness > 0.15
		var grow := clampf((wetness - 0.15) / 0.85, 0.0, 1.0)
		mesh.scale = Vector3(grow, 1.0, grow)
		body.collision_layer = 1 if puddles_on else 0
	if _rain != null:
		var intensity := Weather.rain_intensity(current)
		_rain.emitting = intensity > 0.0
		_rain.amount_ratio = clampf(intensity, 0.05, 1.0)


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 1400
	_rain.lifetime = 1.0
	_rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 40, 60))
	_rain.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = RAIN_BOX * 0.5
	pm.direction = Vector3(0.12, -1.0, 0.0)
	pm.spread = 2.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 30.0
	pm.gravity = Vector3(0, -10, 0)
	_rain.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.9)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.85, 1.0, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = mat
	_rain.draw_pass_1 = quad
	add_child(_rain)


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.position = Vector2(-300, 120)
	_hint.size = Vector2(600, 60)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override(&"font_size", 44)
	_hint.add_theme_color_override(&"font_color", Color(0.75, 0.9, 1.0))
	_hint.add_theme_color_override(&"font_outline_color", Color(0.05, 0.15, 0.35))
	_hint.add_theme_constant_override(&"outline_size", 14)
	_hint.visible = false
	layer.add_child(_hint)
	add_child(layer)
