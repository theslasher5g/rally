extends Node3D
## Driving test scene (M1): graybox track + one kart + chase camera + debug HUD.
## T / Back button = reset to start. F3 = debug overlay, F4 = free camera, Esc = back to boot.

var track: GrayboxTrack
var kart: KartBody
var cam: ChaseCamera
var hud: Label

# CI render check: `godot -- --autodrive --screenshots` drives automatically and saves PNGs.
var _autodrive := false
var _screenshots := false
var _frame := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_autodrive = args.has("--autodrive")
	_screenshots = args.has("--screenshots")
	_build_environment()
	track = GrayboxTrack.new()
	track.name = "GrayboxTrack"
	add_child(track)

	kart = KartBody.new()
	kart.name = "Kart"
	kart.stats = load("res://data/karts/kart_default.tres")
	kart.transform = track.start_transform()
	add_child(kart)
	var visual := KartVisual.new()
	visual.name = "Visual"
	visual.kart = kart
	kart.add_child(visual)

	cam = ChaseCamera.new()
	cam.name = "ChaseCamera"
	cam.target = kart
	add_child(cam)

	var layer := CanvasLayer.new()
	hud = Label.new()
	hud.position = Vector2(24, 900)
	hud.add_theme_font_size_override(&"font_size", 28)
	hud.add_theme_color_override(&"font_outline_color", Color.BLACK)
	hud.add_theme_constant_override(&"outline_size", 6)
	layer.add_child(hud)
	add_child(layer)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"reset_kart"):
		kart.reset_to_spawn()
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> void:
	var drift_txt := "-"
	if kart.drift.active:
		drift_txt = "Level %d (%.1fs)" % [kart.drift.level, kart.drift.charge]
	_frame += 1
	if _autodrive:
		_run_autodrive()
	if _screenshots and _frame in [120, 300, 480]:
		_save_screenshot(_frame)
	if _screenshots and _frame >= 500:
		get_tree().quit()
	hud.text = "%3d km/h   Surface: %s   Drift: %s   Boost: %s   Airtime: %.1fs\nWASD/Stick = drive, Shift/RB = drift, Space/X = handbrake, R/Y = look back, T = reset" % [
		int(absf(kart.forward_speed) * 3.6), kart.surface.id, drift_txt,
		"%.1fs" % kart.boost_time if kart.is_boosting() else "-", kart.airtime]


func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.5, 0.95)
	sky_mat.sky_horizon_color = Color(0.75, 0.88, 1.0)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## Scripted inputs so a headless/CI run exercises acceleration, drifting and boosting.
func _run_autodrive() -> void:
	kart.use_local_input = false
	kart.input.throttle = 1.0
	var t := _frame % 400
	kart.input.steer = 0.0
	kart.input.drift = false
	if t > 150 and t < 260:
		kart.input.steer = 0.7
		kart.input.drift = true


func _save_screenshot(n: int) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "user://shot_%d.png" % n
	img.save_png(path)
	print("[screenshot] %s %s" % [ProjectSettings.globalize_path(path), img.get_size()])
