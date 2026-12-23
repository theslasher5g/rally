class_name PostRaceMenu
extends CanvasLayer
## Overlay after a race and pause menu: a title, a few result lines and the next steps
## (next race, replay, restart, options, back to menu). Emits `chosen` with the action id.

signal chosen(action: StringName)

var _lines: PackedStringArray
var _actions: Array = []        # [label_key, action]
## When set, ui_cancel (ESC / B) and the pause button emit this action (used by the pause menu).
var cancel_action: StringName = &""
var _done := false
var _last_focus: Control


func _init(lines: PackedStringArray, actions: Array) -> void:
	_lines = lines
	_actions = actions
	layer = 25


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = ComicTheme.build()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(ComicTheme.INK, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PanelDark"
	center.add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	pad.add_child(col)
	# Comic pop-in so the panel bursts onto the screen.
	panel.resized.connect(func() -> void: panel.pivot_offset = panel.size * 0.5)
	panel.scale = Vector2(0.8, 0.8)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.26)
	tw.tween_property(panel, "modulate:a", 1.0, 0.16)
	_add_lines(col)
	var first: Button = null
	for a: Array in _actions:
		var b := Button.new()
		b.text = tr(a[0]).to_upper()
		b.custom_minimum_size = Vector2(600, 78)
		b.pressed.connect(_choose.bind(a[1], &"ui_select"))
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(_on_focus.bind(b))
		MenuScreen.pop_on_focus(b)
		col.add_child(b)
		if first == null:
			first = b
	if first != null:
		(func() -> void:
			if is_instance_valid(first) and first.is_inside_tree():
				first.grab_focus()).call_deferred()


func _add_lines(col: VBoxContainer) -> void:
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
			l.add_theme_font_size_override("font_size", 72)
			col.add_child(l)
			var rule := ColorRect.new()
			rule.color = ComicTheme.TEAL
			rule.custom_minimum_size.y = 3
			col.add_child(rule)
			continue
		l.add_theme_font_size_override("font_size", 32)
		l.add_theme_color_override("font_color", ComicTheme.YELLOW if i == 1 else ComicTheme.ICE)
		col.add_child(l)


func _on_focus(b: Control) -> void:
	if _last_focus != null and _last_focus != b:
		AudioManager.play_sfx(&"ui_move", "UI")
	_last_focus = b


func _choose(action: StringName, sound: StringName) -> void:
	if _done:
		return
	_done = true
	AudioManager.play_sfx(sound, "UI")
	chosen.emit(action)


func _input(event: InputEvent) -> void:
	if event.is_echo() or cancel_action == &"":
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_choose(cancel_action, &"ui_back")
