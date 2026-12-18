extends MenuScreen
## Achievement list: icon, name, description and progress for every achievement.
## Hidden achievements stay "???" until reached. Two-column tile grid (mockup_achievements): dark tiles,
## light text, teal progress bars, yellow focus tile.

const ICON_SIZE := 84

var _first_row: Button


func _ready() -> void:
	back_scene = MAIN_MENU
	title_key = "ACH_TITLE"
	bg_name = "achievements"
	super()


func _build(root: Control) -> void:
	var defs := Achievements.definitions()
	var done := 0
	for d in defs:
		if Achievements.progress_of(d) >= int(d["target"]):
			done += 1
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	root.add_child(col)
	var count := Label.new()
	count.text = "%d / %d" % [done, defs.size()]
	count.add_theme_color_override("font_color", ComicTheme.YELLOW)
	count.add_theme_font_size_override("font_size", 32)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(count)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	var locale := TranslationServer.get_locale()
	for d in defs:
		var row := _make_row(d, locale)
		if _first_row == null:
			_first_row = row
		grid.add_child(row)


func _first_focus() -> Control:
	return _first_row


func _make_row(d: Dictionary, locale: String) -> Button:
	var target := int(d["target"])
	var progress := Achievements.progress_of(d)
	var reached := progress >= target
	var hidden := bool(d.get("hidden", false)) and not reached

	var row := Button.new()
	row.theme_type_variation = &"RowButton"
	row.focus_mode = Control.FOCUS_ALL
	row.custom_minimum_size = Vector2(0, ICON_SIZE + 40)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.mouse_entered.connect(row.grab_focus)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 16)
	row.add_child(margin)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(h)

	var icon := TextureRect.new()
	icon.texture = AssetLoader.load_texture(
			AssetLoader.achievement_icon_path(String(d.get("icon", "")), reached),
			Vector2i(ICON_SIZE, ICON_SIZE), ComicTheme.MUD_LIGHT)
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(text)
	var name_l := Label.new()
	name_l.text = "???" if hidden else AchievementRules.text(d, "name", locale)
	name_l.add_theme_font_size_override("font_size", 30)
	name_l.clip_text = true
	var desc_l := Label.new()
	desc_l.text = tr("ACH_HIDDEN_DESC") if hidden else AchievementRules.text(d, "desc", locale)
	desc_l.add_theme_font_size_override("font_size", 20)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(name_l)
	text.add_child(desc_l)

	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.custom_minimum_size.x = 150
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(side)
	var count_l := Label.new()
	count_l.text = tr("ACH_DONE") if reached else ("" if hidden else "%d / %d" % [progress, target])
	count_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_l.add_theme_font_size_override("font_size", 24)
	side.add_child(count_l)
	if not hidden and not reached:
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = float(target)
		bar.value = float(progress)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(140, 18)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(bar)

	# Light text on dark rows; dark text while the yellow focus box is shown.
	var labels: Array[Label] = [name_l, desc_l, count_l]
	var set_colors := func(focused: bool) -> void:
		for l in labels:
			l.add_theme_constant_override("outline_size", 0 if focused else 4)
			l.add_theme_color_override("font_color",
					ComicTheme.INK if focused else (ComicTheme.PAPER if reached else ComicTheme.DISABLED.lightened(0.25)))
	set_colors.call(false)
	row.focus_entered.connect(func() -> void: set_colors.call(true))
	row.focus_exited.connect(func() -> void: set_colors.call(false))
	return row
