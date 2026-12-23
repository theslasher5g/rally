class_name RewardPanel
extends CanvasLayer
## Post-race overlay: coins and XP count up, the level bar fills, then level-up and new unlocks
## pop in. The first confirm skips the counting, the second one closes the panel.

signal closed

const COUNT_SECONDS := 1.1
const TICK_GAP_MS := 60

var _summary: Dictionary
var _coins_label: Label
var _xp_label: Label
var _bar: ProgressBar
var _level_label: Label
var _late: Array[Control] = []       # shown after counting
var _count_tween: Tween
var _counting := true
var _closed := false
var _last_tick := 0


func _init(summary: Dictionary = {}) -> void:
	_summary = summary
	layer = 20


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = ComicTheme.build()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(ComicTheme.INK, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PanelDark"
	panel.custom_minimum_size.x = 860
	center.add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 26)
	panel.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	pad.add_child(col)
	var title := _label(tr("REWARD_TITLE"), 68, ComicTheme.PAPER)
	title.theme_type_variation = &"TitleLabel"
	col.add_child(title)
	_coins_label = _reward_row(col, "coin", tr("REWARD_COINS"), ComicTheme.YELLOW)
	_xp_label = _reward_row(col, "xp_star", tr("REWARD_XP"), ComicTheme.TEAL)

	_level_label = _label("", 30, ComicTheme.ICE)
	col.add_child(_level_label)
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(720, 34)
	col.add_child(_bar)
	if int(_summary.get("level_after", 1)) > int(_summary.get("level_before", 1)):
		var up := _label(tr("REWARD_LEVEL_UP") % int(_summary["level_after"]), 56, ComicTheme.YELLOW)
		up.theme_type_variation = &"TitleLabel"
		_add_late(col, up)
	for u: String in _summary.get("unlocks", []):
		_add_late(col, _label("%s: %s" % [tr("REWARD_UNLOCKED"), _unlock_name(u)], 32, ComicTheme.TEAL))
	var footer := HintFooter.new()
	footer.show_back = false
	footer.confirm_key = "LB_CONTINUE"
	footer.confirm_pressed.connect(_advance)
	root.add_child(footer)

	panel.resized.connect(func() -> void: panel.pivot_offset = panel.size * 0.5)
	panel.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show_progress(0.0)
	_count_tween = create_tween()
	_count_tween.tween_interval(0.35)
	_count_tween.tween_method(_show_progress, 0.0, 1.0, COUNT_SECONDS)
	_count_tween.tween_callback(_finish_count)


## Icon, big number and unit in one centred line. Returns the number label.
func _reward_row(col: Control, icon_name: String, unit: String, color: Color) -> Label:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	var path := AssetLoader.ui_path(icon_name)
	if AssetLoader.has_asset(path):
		var icon := TextureRect.new()
		icon.texture = load(path)
		icon.custom_minimum_size = Vector2(72, 72)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
	var number := _label("+0", 58, color)
	number.theme_type_variation = &"TitleLabel"
	number.custom_minimum_size.x = 190
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	var unit_l := _label(unit, 34, ComicTheme.PAPER)
	unit_l.custom_minimum_size.x = 160
	unit_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(unit_l)
	return number


func _add_late(col: Control, c: Control) -> void:
	c.modulate.a = 0.0
	col.add_child(c)
	_late.append(c)


## `t` 0..1: counted share of the rewards; the bar runs through every level gained.
func _show_progress(t: float) -> void:
	var xp := int(_summary.get("xp", 0))
	var total := int(_summary.get("total_xp", 0))
	var now := total - xp + roundi(xp * t)
	_coins_label.text = "+%d" % roundi(int(_summary.get("coins", 0)) * t)
	_xp_label.text = "+%d" % roundi(xp * t)
	_bar.value = Progression.level_progress(now)
	_level_label.text = "%s %d" % [tr("SELECT_LEVEL"), Progression.level_for_xp(now)]
	var ms := Time.get_ticks_msec()
	if t > 0.0 and t < 1.0 and ms - _last_tick > TICK_GAP_MS:
		_last_tick = ms
		AudioManager.play_sfx(&"ui_coin_count", "UI", null, 0.9 + 0.35 * t, -6.0)


func _finish_count() -> void:
	if not _counting:
		return
	_counting = false
	_show_progress(1.0)
	if not _late.is_empty():
		var leveled := int(_summary.get("level_after", 1)) > int(_summary.get("level_before", 1))
		AudioManager.play_sfx(&"ui_levelup" if leveled else &"ui_unlock", "UI")
	for i in _late.size():
		var tw := create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_property(_late[i], "modulate:a", 1.0, 0.2)


func _advance() -> void:
	if _closed:
		return
	if _counting:
		_count_tween.kill()
		_finish_count()
		return
	_closed = true
	AudioManager.play_sfx(&"ui_select", "UI")
	closed.emit()
	queue_free()


## Only a fresh confirm counts: throttle, steering or a held key must not close the panel.
func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_advance()


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## "category:id" -> localized name (falls back to the id).
func _unlock_name(entry: String) -> String:
	var id := entry.get_slice(":", 1)
	for e in UnlockCatalog.entries():
		if e["id"] == id:
			return tr(e["key"])
	return id
