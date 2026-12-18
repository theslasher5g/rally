class_name ToggleSwitch
extends Button
## On/off switch drawn with the kit textures (ui_toggle_on / ui_toggle_off). Same interface as
## OptionSpinner for 2-state choices: `changed(index)` with 0 = off, 1 = on. Left/right sets, accept flips.

signal changed(index: int)

var on := false:
	set(v):
		on = v
		queue_redraw()
var _tex_on: Texture2D
var _tex_off: Texture2D


func setup(current_on: bool) -> ToggleSwitch:
	on = current_on
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(150, 76)
	var p_on := AssetLoader.ui_path("toggle_on")
	var p_off := AssetLoader.ui_path("toggle_off")
	if AssetLoader.has_asset(p_on) and AssetLoader.has_asset(p_off):
		_tex_on = load(p_on)
		_tex_off = load(p_off)
	flat = true
	# Focus = yellow ring around the switch (no fill), everything else transparent.
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = ComicTheme.YELLOW
	ring.set_border_width_all(5)
	ring.set_corner_radius_all(40)
	var none := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, none)
	add_theme_stylebox_override("focus", ring)
	pressed.connect(func() -> void: _apply(not on))
	mouse_entered.connect(grab_focus)
	MenuScreen.pop_on_focus(self)
	return self


func _apply(v: bool) -> void:
	if v == on:
		return
	on = v
	changed.emit(1 if on else 0)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		_apply(false)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		_apply(true)
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2(6, 4), size - Vector2(12, 8))
	if _tex_on != null:
		draw_texture_rect(_tex_on if on else _tex_off, r, false)
		return
	draw_rect(r, ComicTheme.TEAL if on else ComicTheme.MUD, true)
	var knob := Rect2(r.position.x + (r.size.x - r.size.y if on else 0.0), r.position.y, r.size.y, r.size.y)
	draw_rect(knob, ComicTheme.PAPER, true)
