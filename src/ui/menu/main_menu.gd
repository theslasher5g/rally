extends MenuScreen
## Comic main menu: logo, Play, Options, Quit. Fully controller navigable.

var _play_button: Button


func _build(root: Control) -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	root.add_child(box)

	var logo := TextureRect.new()
	logo.texture = AssetLoader.load_texture(AssetLoader.ui_path("logo"), Vector2i(1024, 512), ComicTheme.MUD)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 340)
	box.add_child(logo)
	_wobble(logo)

	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(buttons)

	_play_button = make_button("MENU_PLAY", func() -> void: go(SELECT_MENU))
	buttons.add_child(_play_button)
	buttons.add_child(make_button("MENU_ONLINE", func() -> void: go(LOBBY_MENU)))
	# Challenges and leaderboards share one row so the menu still fits on screen.
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 16)
	var challenges := make_button("MENU_CHALLENGES", func() -> void: go(CHALLENGES_MENU), 222)
	var waiting := Challenges.claimable_count()
	if waiting > 0:
		challenges.text = "%s (%d)" % [tr("MENU_CHALLENGES"), waiting]
	var boards := make_button("MENU_LEADERBOARDS", func() -> void: go(LEADERBOARD_MENU), 222)
	for b in [challenges, boards]:
		b.add_theme_font_size_override("font_size", 28)
		b.clip_text = true
		pair.add_child(b)
	buttons.add_child(pair)
	buttons.add_child(make_button("MENU_ACHIEVEMENTS", func() -> void: go(ACHIEVEMENTS_MENU)))
	buttons.add_child(make_button("MENU_OPTIONS", func() -> void: go(OPTIONS_MENU)))
	buttons.add_child(make_button("MENU_QUIT", func() -> void: get_tree().quit()))

	_add_kart_showcase(root)
	_add_cheat_button(root)

	var version := make_label("MENU_VERSION", "HintLabel")
	var ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	version.text = "%s %s" % [tr("MENU_VERSION"), ver if ver != "" else "dev"]
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(version)


var _cheat_button: Button


## Debug button (top right): unlocks everything and sets coins to at least 1,000,000.
func _add_cheat_button(root: Control) -> void:
	var b := make_button("MENU_CHEAT", _cheat_unlock_all, 300)
	_cheat_button = b
	b.custom_minimum_size = Vector2(300, 56)
	b.add_theme_font_size_override("font_size", 24)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -320.0
	b.offset_right = -20.0
	b.offset_top = 20.0
	b.offset_bottom = 76.0
	# Not into `root`: a MarginContainer forces every child to full rect (that blew the button up).
	root.get_parent().add_child(b)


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
		l.offset_top = 84.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_cheat_button.get_parent().add_child(l)
		get_tree().create_timer(2.0).timeout.connect(l.queue_free)


## Turntable with the currently selected kart in the lower left corner (lives behind the buttons).
func _add_kart_showcase(root: Control) -> void:
	var karts: Array = SelectMenu.load_resources(SelectMenu.KART_DIR)
	if karts.is_empty():
		return
	var kart_id := str(SaveManager.data["selected"].get("kart", ""))
	var stats: KartStats = karts[maxi(SelectMenu._index_of_id(karts, kart_id), 0)]
	var stage := PreviewStage.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	stage.offset_left = 20.0
	stage.offset_top = -560.0
	stage.offset_right = 640.0
	stage.offset_bottom = -40.0
	var screen := root.get_parent()
	screen.add_child(stage)
	screen.move_child(stage, 1)    # between backdrop and buttons
	stage.show_kart.call_deferred(stats.model_id)


func _first_focus() -> Control:
	return _play_button


func _on_back() -> void:
	# Main menu has nowhere to go back to.
	pass


func _wobble(node: Control) -> void:
	node.pivot_offset = Vector2(node.size.x / 2.0, 190)
	var tw := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "rotation_degrees", 1.2, 1.6)
	tw.tween_property(node, "rotation_degrees", -1.2, 1.6)
