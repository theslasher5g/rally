extends MenuScreen
## The main menu keeps the controller list beside the player's rotating kart.
## Entry used last, so "back" returns to where the player came from.
static var _last_entry := ""

var _play_button: Button
var _entries: Dictionary = {}      # text key -> Button


func _ready() -> void:
	bg_name = "main"
	super()


func _build(root: Control) -> void:
	var stage := root.get_parent()
	var title := Label.new()
	title.text = "MUD RUSH"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 135)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(title, 106, 8, 890, 185)
	stage.add_child(title)
	var flag := CheckerStrip.new()
	_place(flag, 653, 78, 829, 122)
	stage.add_child(flag)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PanelDark"
	_place(panel, 94, 246, 733, 905)
	stage.add_child(panel)
	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	panel.add_child(buttons)

	_play_button = make_button("MENU_PLAY", func() -> void: go(SELECT_MENU), 460, "icon_play")
	buttons.add_child(_play_button)
	buttons.add_child(make_button("MENU_ONLINE", func() -> void: go(LOBBY_MENU), 460, "icon_online"))
	var challenges := make_button("MENU_CHALLENGES", func() -> void: go(CHALLENGES_MENU), 200, "icon_challenges")
	var waiting := Challenges.claimable_count()
	if waiting > 0:
		challenges.text = "%s (%d)" % [tr("MENU_CHALLENGES").to_upper(), waiting]
	var boards := make_button("MENU_LEADERBOARDS", func() -> void: go(LEADERBOARD_MENU), 200, "icon_leaderboard")
	buttons.add_child(challenges)
	buttons.add_child(boards)
	buttons.add_child(make_button("MENU_ACHIEVEMENTS", func() -> void: go(ACHIEVEMENTS_MENU), 460, "icon_achievements"))
	buttons.add_child(make_button("MENU_OPTIONS", func() -> void: go(OPTIONS_MENU), 460, "icon_options"))
	buttons.add_child(make_button("MENU_QUIT", func() -> void: get_tree().quit(), 460, "icon_quit"))

	_add_kart_showcase(stage)
	_add_cheat_button(stage)

	var version := make_label("MENU_VERSION", "HintLabel")
	var ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	version.text = "%s %s" % [tr("MENU_VERSION"), ver if ver != "" else "dev"]
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(version, 1440, 982, 1810, 1050)
	stage.add_child(version)
	_slide_in(buttons)


func make_button(text_key: String, on_press: Callable, min_width := 460, icon_name := "") -> Button:
	var b := super(text_key, on_press, min_width, icon_name)
	_entries[text_key] = b
	b.pressed.connect(func() -> void: _last_entry = text_key)
	return b


## The entries roll in one after the other.
func _slide_in(list: Control) -> void:
	var i := 0
	for b: Control in list.get_children():
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_interval(0.06 + 0.035 * i)
		tw.tween_property(b, "modulate:a", 1.0, 0.16)
		i += 1


## Positions a control by 1920x1080 design pixels with proportional anchors.
static func _place(c: Control, x0: float, y0: float, x1: float, y1: float) -> void:
	c.anchor_left = x0 / 1920.0
	c.anchor_right = x1 / 1920.0
	c.anchor_top = y0 / 1080.0
	c.anchor_bottom = y1 / 1080.0
	c.offset_left = 0.0
	c.offset_right = 0.0
	c.offset_top = 0.0
	c.offset_bottom = 0.0


var _cheat_button: Button


## Debug button (top right): unlocks everything and sets coins to at least 1,000,000.
func _add_cheat_button(stage: Control) -> void:
	var b := make_button("MENU_CHEAT", _cheat_unlock_all, 300)
	_cheat_button = b
	b.custom_minimum_size = Vector2(300, 54)
	b.add_theme_font_size_override("font_size", 23)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -424.0
	b.offset_right = -96.0
	b.offset_top = 67.0
	b.offset_bottom = 125.0
	stage.add_child(b)


func _cheat_unlock_all() -> void:
	for e in UnlockCatalog.entries():
		SaveManager.unlock(String(e["category"]), String(e["id"]))
	SaveManager.data["coins"] = maxi(int(SaveManager.data["coins"]), 1000000)
	SaveManager.save_game()
	# Feedback as a small temporary label; never change a button's text (it blew the button up to full screen).
	if _cheat_button != null and is_instance_valid(_cheat_button):
		var l := Label.new()
		l.text = tr("MENU_CHEAT_DONE")
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 22)
		l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		l.offset_left = -420.0
		l.offset_right = -20.0
		l.offset_top = 134.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_cheat_button.get_parent().add_child(l)
		get_tree().create_timer(2.0).timeout.connect(l.queue_free)


## Turntable with the currently selected kart on the right (in front of the background art).
func _add_kart_showcase(stage: Control) -> void:
	var karts: Array = SelectMenu.load_resources(SelectMenu.KART_DIR)
	if karts.is_empty():
		return
	var kart_id := str(SaveManager.data["selected"].get("kart", ""))
	var stats: KartStats = karts[maxi(SelectMenu._index_of_id(karts, kart_id), 0)]
	var preview := PreviewStage.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(preview, 932, 191, 1732, 879)
	stage.add_child(preview)
	preview.show_kart.call_deferred(stats.model_id)
	var caption := Label.new()
	caption.text = "%s    /    %s" % [tr("SELECT_KART").to_upper(), tr(stats.display_key).to_upper()]
	caption.theme_type_variation = &"TitleLabel"
	caption.add_theme_color_override("font_color", ComicTheme.TEAL)
	caption.add_theme_font_size_override("font_size", 38)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(caption, 108, 979, 1170, 1055)
	stage.add_child(caption)


func _first_focus() -> Control:
	return _entries.get(_last_entry, _play_button)


func _on_back() -> void:
	# Main menu has nowhere to go back to.
	pass
