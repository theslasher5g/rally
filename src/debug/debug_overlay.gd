extends CanvasLayer
## Debug overlay (F3): FPS, frame time, draw calls, memory, Steam status, network simulation.
## F4 toggles a free camera. Hidden by default; active in debug builds only.

var net_sim := NetSim.new()

var _label: Label
var _free_cam: FreeCam
var _previous_camera: Camera3D


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(12, 12)
	_label.add_theme_color_override(&"font_color", Color.YELLOW)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 4)
	add_child(_label)
	visible = false
	set_process(false)
	if not DebugTools.is_enabled():
		set_process_input(false)
		return
	var tools := DebugTools.new()
	tools.name = "DebugTools"
	get_tree().root.add_child.call_deferred(tools)   # own tree position: independent of the overlay visibility


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug"):
		visible = not visible
		set_process(visible)
	elif event.is_action_pressed(&"toggle_freecam"):
		toggle_free_cam()


func _process(_delta: float) -> void:
	var lines: PackedStringArray = []
	lines.append("FPS: %d (%.2f ms)" % [Engine.get_frames_per_second(), 1000.0 / maxf(1.0, Engine.get_frames_per_second())])
	lines.append("Draw calls: %d  Objects: %d" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	lines.append("Static mem: %.1f MB" % (OS.get_static_memory_usage() / 1048576.0))
	lines.append("Steam: %s" % ("online" if SteamService.is_available() else "offline"))
	lines.append("NetSim: %s (%d ms, +-%d ms, %.0f%% loss)" % [
		"ON" if net_sim.enabled else "off", net_sim.latency_ms, net_sim.jitter_ms, net_sim.loss_percent])
	lines.append("Missing assets (fallbacks): %d" % AssetLoader.get_missing_assets().size())
	_label.text = "\n".join(lines)


func toggle_free_cam() -> void:
	if _free_cam and is_instance_valid(_free_cam):
		_free_cam.queue_free()
		_free_cam = null
		if _previous_camera and is_instance_valid(_previous_camera):
			_previous_camera.make_current()
		return
	_previous_camera = get_viewport().get_camera_3d()
	_free_cam = FreeCam.new()
	get_tree().root.add_child(_free_cam)
	if _previous_camera:
		_free_cam.global_transform = _previous_camera.global_transform
	_free_cam.make_current()
