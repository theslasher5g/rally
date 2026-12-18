class_name PostRaceMenu
extends CanvasLayer
## Overlay after a race: Grand Prix standings, record notice and the next steps
## (next race, replay, restart, back to menu). Emits `chosen` with the action id.

signal chosen(action: StringName)

var _lines: PackedStringArray
var _actions: Array = []        # [label_key, action]
## When set, ui_cancel (ESC / B) emits this action (used by the pause menu).
var cancel_action: StringName = &""


func _init(lines: PackedStringArray, actions: Array) -> void:
	_lines = lines
	_actions = actions
	layer = 25


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.theme = ComicTheme.build()
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	center.add_child(col)
	for line in _lines:
		var l := Label.new()
		l.text = line
		l.add_theme_font_size_override("font_size", 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	var first: Button = null
	for a in _actions:
		var b := Button.new()
		b.text = tr(a[0])
		b.custom_minimum_size = Vector2(520, 70)
		b.pressed.connect(func() -> void: chosen.emit(a[1]))
		col.add_child(b)
		if first == null:
			first = b
	if first != null:
		(func() -> void:
			if is_instance_valid(first) and first.is_inside_tree():
				first.grab_focus()).call_deferred()


func _input(event: InputEvent) -> void:
	if cancel_action != &"" and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		chosen.emit(cancel_action)
