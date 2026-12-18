class_name OptionSpinner
extends Button
## Controller friendly choice widget: "< value >". Left/Right (or A on a 2-state toggle) cycles.
## Emits `changed(index)` when the selection changes.

signal changed(index: int)

var choices: Array[String] = []
var index := 0:
	set(v):
		index = clampi(v, 0, maxi(choices.size() - 1, 0))
		_refresh()


func setup(labels: Array[String], current: int) -> OptionSpinner:
	choices = labels
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(380, 62)
	index = current
	# Fires on press so the click position (left/right half) is still readable.
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	pressed.connect(_on_pressed)
	mouse_entered.connect(grab_focus)
	MenuScreen.pop_on_focus(self)
	return self


func step(delta: int) -> void:
	if choices.is_empty():
		return
	index = posmod(index + delta, choices.size())
	changed.emit(index)


## Mouse: click on the left quarter = previous, anywhere else = next. Keyboard/pad accept = next.
func _on_pressed() -> void:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_local_mouse_position().x < size.x * 0.25:
		step(-1)
	else:
		step(1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			step(-1)
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step(1)
			accept_event()
			return
	if event.is_action_pressed("ui_left"):
		step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		step(1)
		accept_event()


func _refresh() -> void:
	if choices.is_empty():
		text = ""
		return
	text = "<   %s   >" % choices[index]
