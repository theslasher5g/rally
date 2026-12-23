class_name WeatherTwist
extends Node
## Reusable track twist: the weather changes every lap (see `Weather`). Rain makes the ground
## muddier through `SurfaceRegistry.set_wetness` (grip, speed, drift and dirt all follow), darkens
## the sky, shows rain, wets registered materials and fills puddles. Any track can use it:
## create it, call `setup`, then register its materials and puddles.

signal weather_changed(kind: int, lap: int)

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
var _fx: WeatherFx
var _base_fog := 0.0
var _base_fog_color := Color.WHITE
var _rain_visual := 0.0
var _hint: Label
var _hint_time := 0.0
var _wet_materials: Array[Dictionary] = []     # {mat, color, roughness}
var _wet_shaders: Array[ShaderMaterial] = []   # ground shaders with a `wetness` uniform
var _puddles: Array[Dictionary] = []           # {body, mesh, base_alpha}
var _sun_energy := 1.0
var _sun_color := Color.WHITE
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
	if env != null:
		_base_fog = env.fog_density if env.fog_enabled else 0.0
		_base_fog_color = env.fog_light_color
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
	if _env != null:
		GraphicsFx.set_sky_mood(_env, Color(0.36, 0.42, 0.5), 0.8 * gloom, _flash * 0.8)
		var fog := _base_fog + 0.0065 * gloom
		_env.fog_enabled = fog > 0.0
		_env.fog_light_color = _base_fog_color.lerp(Color(0.5, 0.54, 0.6), clampf(gloom * 2.0, 0.0, 1.0))
		_env.fog_density = fog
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
	if _fx != null:
		_rain_visual = move_toward(_rain_visual, Weather.rain_intensity(current), 0.4 * get_physics_process_delta_time())
		_fx.set_strengths(_rain_visual, 0.0, 0.0, 0.0)


func _build_rain() -> void:
	_fx = WeatherFx.new()
	_fx.name = "WeatherFx"
	_fx.follow = _follow
	add_child(_fx)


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
