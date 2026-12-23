class_name OptionSpinner
extends Button
## Controller friendly choice widget: "< value >". Left/Right (or A on a 2-state toggle) cycles.
## Emits `changed(index)` when the selection changes.

signal changed(index: int)

## Holding left/right repeats after a short pause (long track and part lists).
const REPEAT_DELAY := 0.42
const REPEAT_RATE := 0.09

var choices: Array[String] = []
var _arrows_missing := false
var _arrows: Dictionary = {}      # -1 / 1 -> TextureRect
var _repeat_dir := 0
var _repeat_time := 0.0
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
	a.pivot_offset = Vector2(24, 24)
	add_child(a)
	_arrows[-1 if left else 1] = a


func step(delta: int) -> void:
	if choices.is_empty():
		return
	index = posmod(index + delta, choices.size())
	_kick_arrow(signi(delta))
	AudioManager.play_sfx(&"ui_move", "UI", null, 1.18)
	changed.emit(index)


func _kick_arrow(dir: int) -> void:
	var a: TextureRect = _arrows.get(dir)
	if a == null or not is_inside_tree():
		return
	a.scale = Vector2(1.4, 1.4)
	create_tween().tween_property(a, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Mouse: click on the left quarter = previous, anywhere else = next. Keyboard/pad accept = next.
func _on_pressed() -> void:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_local_mouse_position().x < size.x * 0.25:
		step(-1)
	else:
		step(1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		# The wheel is left alone: it scrolls the page and must not change values on the way.
		if event.button_index == MOUSE_BUTTON_RIGHT:
			step(-1)
			accept_event()
			return
	for dir: int in [-1, 1]:
		if event.is_action_pressed(_action_of(dir), true):
			accept_event()
			# An analog stick sends many events per push and keys send echoes: step once, then `_process` repeats.
			if _repeat_dir != dir:
				_repeat_dir = dir
				_repeat_time = REPEAT_DELAY
				step(dir)
			return


static func _action_of(dir: int) -> StringName:
	return &"ui_left" if dir < 0 else &"ui_right"


func _process(delta: float) -> void:
	if _repeat_dir == 0:
		return
	if not has_focus() or not Input.is_action_pressed(_action_of(_repeat_dir)):
		_repeat_dir = 0
		return
	_repeat_time -= delta
	if _repeat_time <= 0.0:
		_repeat_time = REPEAT_RATE
		step(_repeat_dir)


func _refresh() -> void:
	if choices.is_empty():
		text = ""
		return
	var t := choices[index].to_upper()
	text = "<   %s   >" % t if _arrows_missing else t
