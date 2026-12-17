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
	pressed.connect(func() -> void: step(1))
	mouse_entered.connect(grab_focus)
	return self


func step(delta: int) -> void:
	if choices.is_empty():
		return
	index = posmod(index + delta, choices.size())
	changed.emit(index)


func _gui_input(event: InputEvent) -> void:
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
