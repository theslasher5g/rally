class_name OptionSpinner
extends Button
## Controller friendly choice widget: "< value >". Left/Right (or A on a 2-state toggle) cycles.
## Emits `changed(index)` when the selection changes.

signal changed(index: int)

var choices: Array[String] = []
var _arrows_missing := false
var index := 0:
	set(v):
		index = clampi(v, 0, maxi(choices.size() - 1, 0))
		_refresh()


func setup(labels: Array[String], current: int) -> OptionSpinner:
	choices = labels
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(380, 72)
	_add_arrow("arrow_left", true)
	_add_arrow("arrow_right", false)
	index = current
	# Fires on press so the click position (left/right half) is still readable.
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	pressed.connect(_on_pressed)
	mouse_entered.connect(grab_focus)
	MenuScreen.pop_on_focus(self)
	return self


## Kit arrow at the left/right edge (also marks the click zones); skipped without the texture.
func _add_arrow(element: String, left: bool) -> void:
	var path := AssetLoader.ui_path(element)
	if not AssetLoader.has_asset(path):
		_arrows_missing = true
		return
	var a := TextureRect.new()
	a.texture = load(path)
	a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	a.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.anchor_top = 0.5
	a.anchor_bottom = 0.5
	a.anchor_left = 0.0 if left else 1.0
	a.anchor_right = a.anchor_left
	a.offset_left = 14.0 if left else -62.0
	a.offset_right = 62.0 if left else -14.0
	a.offset_top = -24.0
	a.offset_bottom = 24.0
	add_child(a)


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
	var t := choices[index].to_upper()
	text = "<   %s   >" % t if _arrows_missing else t
