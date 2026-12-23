class_name ToggleSwitch
extends Button
## On/off switch with a sliding cream knob. Same interface as
## OptionSpinner for 2-state choices: `changed(index)` with 0 = off, 1 = on. Left/right sets, accept flips.

signal changed(index: int)

var on := false:
	set(v):
		on = v
		if not is_inside_tree():
			_knob = 1.0 if v else 0.0
		queue_redraw()
var _knob := 0.0:          # 0 = left, 1 = right (animated)
	set(v):
		_knob = v
		queue_redraw()


func setup(current_on: bool) -> ToggleSwitch:
	on = current_on
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(150, 76)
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
	create_tween().tween_property(self, "_knob", 1.0 if on else 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	AudioManager.play_sfx(&"ui_move", "UI", null, 1.25 if on else 0.95)
	changed.emit(1 if on else 0)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		_apply(false)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		_apply(true)
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2(8, 8), size - Vector2(16, 16))
	var radius := r.size.y * 0.5
	var left := r.position + Vector2(radius, radius)
	var right := r.end - Vector2(radius, radius)
	var fill := ComicTheme.MUD_LIGHT.lerp(ComicTheme.TEAL, _knob)
	draw_line(left, right, fill, r.size.y)
	draw_circle(left, radius, fill, true, -1.0, true)
	draw_circle(right, radius, fill, true, -1.0, true)
	draw_circle(left.lerp(right, _knob), radius - 4.0, ComicTheme.INK if on else ComicTheme.PAPER, true, -1.0, true)
