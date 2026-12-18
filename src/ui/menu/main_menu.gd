extends MenuScreen
## Comic main menu (mockup_main): logo, dark button panel with icons, 3D kart showcase. Fully controller navigable.

var _play_button: Button


func _ready() -> void:
	bg_name = "main"
	super()


## Absolute 1920x1080 layout from the mockup: logo top centre-left, button panel bottom left,
## 3D kart on the right. Everything is parented to the stage because root is a MarginContainer.
func _build(root: Control) -> void:
	var stage := root.get_parent()
	var logo := TextureRect.new()
	logo.texture = AssetLoader.load_texture(AssetLoader.ui_path("logo"), Vector2i(1024, 512), ComicTheme.MUD)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(logo, 330, 10, 1070, 400)
	stage.add_child(logo)
	_wobble(logo)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PanelDark"
	_place(panel, 315, 410, 1070, 975)
	stage.add_child(panel)
	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 6)
	panel.add_child(buttons)

	_play_button = make_button("MENU_PLAY", func() -> void: go(SELECT_MENU), 460, "icon_play")
	buttons.add_child(_play_button)
	buttons.add_child(make_button("MENU_ONLINE", func() -> void: go(LOBBY_MENU), 460, "icon_online"))
	# Challenges and leaderboards share one row (as in the mockup).
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 10)
	var challenges := make_button("MENU_CHALLENGES", func() -> void: go(CHALLENGES_MENU), 200, "icon_challenges")
	var waiting := Challenges.claimable_count()
	if waiting > 0:
		challenges.text = "%s (%d)" % [tr("MENU_CHALLENGES").to_upper(), waiting]
	var boards := make_button("MENU_LEADERBOARDS", func() -> void: go(LEADERBOARD_MENU), 200, "icon_leaderboard")
	for b in [challenges, boards]:
		b.add_theme_font_size_override("font_size", 32)
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(b)
	buttons.add_child(pair)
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
	_place(version, 1500, 1040, 1890, 1075)
	stage.add_child(version)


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
	b.custom_minimum_size = Vector2(300, 80)
	b.add_theme_font_size_override("font_size", 28)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -320.0
	b.offset_right = -20.0
	b.offset_top = 20.0
	b.offset_bottom = 100.0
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
		l.offset_top = 108.0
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
	_place(preview, 1090, 230, 1860, 900)
	stage.add_child(preview)
	preview.show_kart.call_deferred(stats.model_id)


func _first_focus() -> Control:
	return _play_button


func _on_back() -> void:
	# Main menu has nowhere to go back to.
	pass


func _wobble(node: Control) -> void:
	node.resized.connect(func() -> void: node.pivot_offset = node.size / 2.0)
	var tw := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "rotation_degrees", 1.2, 1.6)
	tw.tween_property(node, "rotation_degrees", -1.2, 1.6)
