class_name PhotoMode
extends Node
## Photo mode (single player pause menu): free camera limited to a sphere around the kart,
## screen filters (comic, black and white, sepia, vignette), depth of field, hidden HUD and
## screenshots that are saved to user://photos and added to the Steam screenshot library.
## Keys: WASD/arrows move, Q/E down/up, Shift fast, right mouse look, wheel FOV,
## F filter, T depth of field, Z/X focus, H hide HUD, Enter/Space/F12 photo, Esc back.
## Gamepad: left stick move, right stick look, LT/RT down/up, X filter, Y HUD, A photo, B back.

signal closed

const MAX_DISTANCE := 30.0
const MIN_HEIGHT := 0.4
const MOVE_SPEED := 9.0
const FILTERS: Array[String] = ["PHOTO_FILTER_NONE", "PHOTO_FILTER_COMIC", "PHOTO_FILTER_BW", "PHOTO_FILTER_SEPIA", "PHOTO_FILTER_VIGNETTE"]
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform int mode = 0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen_tex, uv).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	if (mode == 1) {
		vec2 px = SCREEN_PIXEL_SIZE * 1.5;
		float tl = dot(texture(screen_tex, uv + vec2(-px.x, -px.y)).rgb, vec3(0.333));
		float tr = dot(texture(screen_tex, uv + vec2(px.x, -px.y)).rgb, vec3(0.333));
		float bl = dot(texture(screen_tex, uv + vec2(-px.x, px.y)).rgb, vec3(0.333));
		float br = dot(texture(screen_tex, uv + vec2(px.x, px.y)).rgb, vec3(0.333));
		float edge = length(vec2(tl + 2.0 * dot(texture(screen_tex, uv + vec2(-px.x, 0.0)).rgb, vec3(0.333)) + bl - tr - 2.0 * dot(texture(screen_tex, uv + vec2(px.x, 0.0)).rgb, vec3(0.333)) - br,
			tl + 2.0 * dot(texture(screen_tex, uv + vec2(0.0, -px.y)).rgb, vec3(0.333)) + tr - bl - 2.0 * dot(texture(screen_tex, uv + vec2(0.0, px.y)).rgb, vec3(0.333)) - br));
		vec3 g = vec3(l);
		c = mix(g, c, 1.5);
		c = floor(c * 5.0 + 0.5) / 5.0;
		c = mix(c, vec3(0.05, 0.03, 0.08), smoothstep(0.35, 0.6, edge));
	} else if (mode == 2) {
		c = vec3(l);
	} else if (mode == 3) {
		c = vec3(l * 1.1, l * 0.88, l * 0.62);
	} else if (mode == 4) {
		float d = distance(uv, vec2(0.5)) * 1.45;
		c *= 1.0 - smoothstep(0.35, 1.0, d) * 0.85;
	}
	COLOR = vec4(c, 1.0);
}
"""

var kart: Node3D
var _chase_cam: Camera3D
var _cam: Camera3D
var _filter_layer: CanvasLayer
var _ui_layer: CanvasLayer
var _filter_mat: ShaderMaterial
var _hint: Label
var _status: Label
var _toast: Label
var _hidden_nodes: Array[CanvasItem] = []
var _filter := 0
var _dof := false
var _focus := 12.0
var _hud_hidden := false
var _look := false
var _yaw := 0.0
var _pitch := 0.0
var _busy := false


func setup(chase_cam: Camera3D, target: Node3D) -> void:
	_chase_cam = chase_cam
	kart = target


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cam = Camera3D.new()
	_cam.name = "PhotoCamera"
	_cam.far = 600.0
	_cam.global_transform = _chase_cam.global_transform
	_cam.fov = _chase_cam.fov
	_cam.attributes = CameraAttributesPractical.new()
	add_child(_cam)
	_cam.make_current()
	var e := _cam.global_transform.basis.get_euler()
	_pitch = e.x
	_yaw = e.y
	_filter_layer = CanvasLayer.new()
	_filter_layer.layer = 20
	add_child(_filter_layer)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_filter_mat = ShaderMaterial.new()
	_filter_mat.shader = sh
	rect.material = _filter_mat
	rect.visible = true
	_filter_layer.add_child(rect)
	_build_ui()
	_hide_game_ui()
	_apply_filter()


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 30
	add_child(_ui_layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -120
	box.offset_bottom = -12
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(box)
	_status = _label(box, 24)
	_hint = _label(box, 18)
	_hint.text = tr("PHOTO_HINT")
	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 24
	_toast.add_theme_font_size_override("font_size", 30)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.modulate.a = 0.0
	_ui_layer.add_child(_toast)


func _label(parent: Control, size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Hides the race HUD, subtitles and comic overlay while photo mode is open.
func _hide_game_ui() -> void:
	var scene := get_parent()
	for n in scene.get_children():
		if n is CanvasLayer and (n is RaceHud or n is Subtitles or n is ComicVfx or n.name == &"Minimap"):
			_hidden_nodes.append(n)
			n.visible = false


func _restore_game_ui() -> void:
	for n in _hidden_nodes:
		if is_instance_valid(n):
			n.visible = true
	_hidden_nodes.clear()


func _apply_filter() -> void:
	_filter_mat.set_shader_parameter("mode", _filter)
	var attr := _cam.attributes as CameraAttributesPractical
	attr.dof_blur_far_enabled = _dof
	attr.dof_blur_near_enabled = _dof
	attr.dof_blur_far_distance = _focus
	attr.dof_blur_far_transition = 25.0
	attr.dof_blur_near_distance = maxf(_focus - 2.0, 0.5)
	attr.dof_blur_near_transition = 3.0
	attr.dof_blur_amount = 0.15
	_status.text = "%s: %s   |   %s: %s (%.0f m)   |   FOV %.0f" % [
		tr("PHOTO_FILTER"), tr(FILTERS[_filter]), tr("PHOTO_DOF"),
		tr("PHOTO_ON") if _dof else tr("PHOTO_OFF"), _focus, _cam.fov]
	_ui_layer.visible = not _hud_hidden


func _process(delta: float) -> void:
	if _busy:
		return
	var move := Vector3.ZERO
	move.x = _axis(KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT, JOY_AXIS_LEFT_X)
	move.z = _axis(KEY_W, KEY_S, KEY_UP, KEY_DOWN, JOY_AXIS_LEFT_Y)
	move.y = (1.0 if Input.is_physical_key_pressed(KEY_E) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_Q) else 0.0)
	move.y += Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	var look_pad := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if look_pad.length() > 0.2:
		_yaw -= look_pad.x * 2.0 * delta
		_pitch = clampf(_pitch - look_pad.y * 1.5 * delta, -1.5, 1.5)
	var speed := MOVE_SPEED * (3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	var t := _cam.global_transform
	t.basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	t.origin += t.basis * Vector3(move.x, 0.0, move.z) * speed * delta + Vector3.UP * move.y * speed * delta
	t.origin = _clamp_position(t.origin)
	_cam.global_transform = t


func _axis(neg: Key, pos: Key, neg2: Key, pos2: Key, joy: JoyAxis) -> float:
	var v := 0.0
	if Input.is_physical_key_pressed(pos) or Input.is_physical_key_pressed(pos2):
		v += 1.0
	if Input.is_physical_key_pressed(neg) or Input.is_physical_key_pressed(neg2):
		v -= 1.0
	var j := Input.get_joy_axis(0, joy)
	if absf(j) > 0.2:
		v += j
	return clampf(v, -1.0, 1.0)


## Keeps the camera inside a sphere around the kart and above the ground.
func _clamp_position(p: Vector3) -> Vector3:
	var center := kart.global_position if is_instance_valid(kart) else Vector3.ZERO
	var off := p - center
	if off.length() > MAX_DISTANCE:
		p = center + off.normalized() * MAX_DISTANCE
	p.y = maxf(p.y, center.y + MIN_HEIGHT - 2.0)
	return p


func _input(event: InputEvent) -> void:
	if _busy:
		get_viewport().set_input_as_handled()
		return
	var handled := true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_look = mb.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _look else Input.MOUSE_MODE_VISIBLE
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam.fov = clampf(_cam.fov - 3.0, 20.0, 110.0)
			_apply_filter()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam.fov = clampf(_cam.fov + 3.0, 20.0, 110.0)
			_apply_filter()
		else:
			handled = false
	elif event is InputEventMouseMotion and _look:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.003
		_pitch = clampf(_pitch - mm.relative.y * 0.003, -1.5, 1.5)
	elif event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		_close()
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_F: _next_filter()
			KEY_T: _toggle_dof()
			KEY_Z: _focus = maxf(_focus - 2.0, 1.0); _apply_filter()
			KEY_X: _focus = minf(_focus + 2.0, 200.0); _apply_filter()
			KEY_H: _toggle_hud()
			KEY_ENTER, KEY_SPACE, KEY_F12: _take_photo()
			_: handled = false
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_X: _next_filter()
			JOY_BUTTON_Y: _toggle_hud()
			JOY_BUTTON_LEFT_SHOULDER: _toggle_dof()
			JOY_BUTTON_A: _take_photo()
			_: handled = false
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _next_filter() -> void:
	_filter = (_filter + 1) % FILTERS.size()
	_apply_filter()


func _toggle_dof() -> void:
	_dof = not _dof
	_apply_filter()


func _toggle_hud() -> void:
	_hud_hidden = not _hud_hidden
	_ui_layer.visible = not _hud_hidden


func _take_photo() -> void:
	_busy = true
	var was_visible := _ui_layer.visible
	_ui_layer.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ""
	if img != null:
		DirAccess.make_dir_recursive_absolute("user://photos")
		path = "user://photos/photo_%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
		img.save_png(path)
		_send_to_steam(ProjectSettings.globalize_path(path), img.get_size())
	_ui_layer.visible = was_visible
	_busy = false
	_show_toast(tr("PHOTO_SAVED") if path != "" else tr("PHOTO_FAILED"))


## Adds the photo to the Steam screenshot library (no-op without Steam).
func _send_to_steam(abs_path: String, size: Vector2i) -> void:
	if not SteamService.is_available():
		return
	var api := SteamService.api()
	if api.has_method("addScreenshotToLibrary"):
		api.addScreenshotToLibrary(abs_path, "", size.x, size.y)
	elif api.has_method("triggerScreenshot"):
		api.triggerScreenshot()


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _close() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_restore_game_ui()
	if is_instance_valid(_chase_cam):
		_chase_cam.make_current()
	closed.emit()
	queue_free()
