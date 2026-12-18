extends MenuScreen
## Achievement list: icon, name, description and progress for every achievement.
## Hidden achievements stay "???" until reached. Dark brown rows, light text, yellow focus.

const ICON_SIZE := 88

var _first_row: Button


func _ready() -> void:
	back_scene = MAIN_MENU
	super()


func _build(root: Control) -> void:
	var defs := Achievements.definitions()
	var done := 0
	for d in defs:
		if Achievements.progress_of(d) >= int(d["target"]):
			done += 1
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	root.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := make_label("ACH_TITLE", "TitleLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var count := Label.new()
	count.text = "%d / %d" % [done, defs.size()]
	count.add_theme_color_override("font_color", ComicTheme.YELLOW)
	head.add_child(count)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	var locale := TranslationServer.get_locale()
	for d in defs:
		var row := _make_row(d, locale)
		if _first_row == null:
			_first_row = row
		list.add_child(row)
	col.add_child(make_button("MENU_BACK", _on_back, 460))


func _first_focus() -> Control:
	return _first_row


func _make_row(d: Dictionary, locale: String) -> Button:
	var target := int(d["target"])
	var progress := Achievements.progress_of(d)
	var reached := progress >= target
	var hidden := bool(d.get("hidden", false)) and not reached

	var row := Button.new()
	row.focus_mode = Control.FOCUS_ALL
	row.custom_minimum_size = Vector2(0, ICON_SIZE + 28)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.mouse_entered.connect(row.grab_focus)
	var normal := ComicTheme.make_box(ComicTheme.MUD.darkened(0.35) if not reached else ComicTheme.MUD, ComicTheme.INK, 4, 12, 4)
	row.add_theme_stylebox_override("normal", normal)
	row.add_theme_stylebox_override("hover", normal)
	row.add_theme_stylebox_override("pressed", normal)
	row.add_theme_stylebox_override("focus", ComicTheme.make_box(ComicTheme.YELLOW, ComicTheme.INK, 6, 12, 8))

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	row.add_child(margin)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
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
	name_l.add_theme_font_size_override("font_size", 32)
	var desc_l := Label.new()
	desc_l.text = tr("ACH_HIDDEN_DESC") if hidden else AchievementRules.text(d, "desc", locale)
	desc_l.add_theme_font_size_override("font_size", 24)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(name_l)
	text.add_child(desc_l)

	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.custom_minimum_size.x = 260
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(side)
	var count_l := Label.new()
	count_l.text = tr("ACH_DONE") if reached else ("" if hidden else "%d / %d" % [progress, target])
	count_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_l.add_theme_font_size_override("font_size", 28)
	side.add_child(count_l)
	if not hidden and not reached:
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = float(target)
		bar.value = float(progress)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(240, 18)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(bar)

	# Light text on dark rows; dark text while the yellow focus box is shown.
	var labels: Array[Label] = [name_l, desc_l, count_l]
	var set_colors := func(focused: bool) -> void:
		for l in labels:
			l.add_theme_color_override("font_color",
					ComicTheme.INK if focused else (ComicTheme.PAPER if reached else ComicTheme.DISABLED.lightened(0.25)))
	set_colors.call(false)
	row.focus_entered.connect(func() -> void: set_colors.call(true))
	row.focus_exited.connect(func() -> void: set_colors.call(false))
	return row
