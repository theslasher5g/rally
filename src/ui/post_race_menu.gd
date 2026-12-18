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
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PanelDark"
	center.add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	pad.add_child(col)
	# Comic pop-in so the result panel bursts onto the screen.
	panel.pivot_offset = Vector2(400, 300)
	panel.scale = Vector2(0.7, 0.7)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.35)
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	var record_path := AssetLoader.ui_path("new_record")
	for i in _lines.size():
		var line := _lines[i]
		if line == tr("TT_NEW_RECORD") and AssetLoader.has_asset(record_path):
			var rec := TextureRect.new()
			rec.texture = load(record_path)
			rec.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rec.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rec.custom_minimum_size = Vector2(0, 150)
			col.add_child(rec)
		var l := Label.new()
		l.text = line.to_upper() if i == 0 else line
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if i == 0:
			l.theme_type_variation = &"TitleLabel"
		else:
			l.add_theme_font_size_override("font_size", 30)
		col.add_child(l)
	var first: Button = null
	for a in _actions:
		var b := Button.new()
		b.text = tr(a[0]).to_upper()
		b.custom_minimum_size = Vector2(560, 80)
		b.pressed.connect(func() -> void: chosen.emit(a[1]))
		MenuScreen.pop_on_focus(b)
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
