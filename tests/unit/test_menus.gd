extends GutTest
## Smoke and logic tests for the comic menus (headless, no rendering needed).

const SCENES: Array[String] = [
	"res://scenes/menu/main_menu.tscn",
	"res://scenes/menu/options_menu.tscn",
	"res://scenes/menu/select_menu.tscn",
	"res://scenes/menu/achievements_menu.tscn",
	"res://scenes/menu/garage_menu.tscn",
]


func _spawn(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	add_child_autofree(screen)
	await wait_frames(2)
	return screen


func _all_buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for n in node.find_children("*", "Button", true, false):
		out.append(n)
	return out


func test_scenes_load_and_grab_focus() -> void:
	for path in SCENES:
		var screen := await _spawn(path)
		assert_not_null(screen.get_viewport().gui_get_focus_owner(), "%s has no initial focus" % path)


func test_all_buttons_are_focusable() -> void:
	for path in SCENES:
		var screen := await _spawn(path)
		for b in _all_buttons(screen):
			assert_ne(b.focus_mode, Control.FOCUS_NONE, "%s: button '%s' not focusable" % [path, b.text])


func test_main_menu_has_play_options_quit() -> void:
	var screen := await _spawn(SCENES[0])
	var texts: Array[String] = []
	for b in _all_buttons(screen):
		texts.append(b.text)
	assert_eq(texts.size(), 8)  # Play, Online, Challenges, Leaderboards, Achievements, Options, Quit + Debug-Cheat


func test_spinner_cycles_and_wraps() -> void:
	var s := OptionSpinner.new().setup(["a", "b", "c"], 2)
	add_child_autofree(s)
	watch_signals(s)
	s.step(1)
	assert_eq(s.index, 0)
	s.step(-1)
	assert_eq(s.index, 2)
	assert_signal_emit_count(s, "changed", 2)


func test_options_slider_writes_settings() -> void:
	var screen := await _spawn(SCENES[1])
	# Switch to audio tab via the second tab button, then move the first slider.
	var tab_buttons := _all_buttons(screen).slice(0, 4)
	tab_buttons[1].pressed.emit()
	await wait_frames(2)
	var sliders := screen.find_children("*", "HSlider", true, false)
	assert_eq(sliders.size(), 6)
	(sliders[1] as HSlider).value = 0.35
	assert_almost_eq(float(Settings.get_value("audio", "volume_music")), 0.35, 0.001)


func test_options_binding_text_for_every_action() -> void:
	for action in Settings.REMAPPABLE_ACTIONS:
		assert_true(OptionsMenuScript.ACTION_KEYS.has(action), "no label key for %s" % action)


func test_localization_keys_exist_for_menus() -> void:
	var keys := ["MENU_BACK", "OPT_TAB_GRAPHICS", "OPT_PRESS_INPUT", "SELECT_START", "STAT_DRIFT",
		"ACTION_LOOK_BACK", "DRIVER_BELLA", "DRIVER_KODIAK"]
	for lang in ["en", "de"]:
		TranslationServer.set_locale(lang)
		for k in keys:
			assert_ne(tr(k), k, "missing %s in %s" % [k, lang])
	TranslationServer.set_locale("en")


func test_select_data_and_stat_ratios() -> void:
	var drivers := SelectMenu_load("res://data/drivers")
	assert_gte(drivers.size(), 3)
	var karts := SelectMenu_load("res://data/karts")
	assert_gte(karts.size(), 1)
	var ratios: Dictionary = SelectMenuScript.kart_ratios(karts[0])
	for v: float in ratios.values():
		assert_between(v, 0.0, 1.0)
	assert_gte(karts.size(), 6, "default + 5 vehicles")
	for k: KartStats in karts:
		for v: float in SelectMenuScript.kart_ratios(k).values():
			assert_between(v, 0.0, 1.0, String(k.id))


func test_select_driver_levels_and_trophy_vehicle_locked() -> void:
	SaveManager.data = SaveManager.default_data()
	var screen := await _spawn(SCENES[2])
	for d: DriverData in screen._drivers:
		assert_eq(SaveManager.is_unlocked("drivers", String(d.id)), d.unlock_level == 0, String(d.id))
	var yuki := SelectMenuScript._index_of_id(screen._drivers, "yuki_frost")
	assert_gte(yuki, 0)
	screen._driver_index = yuki
	screen._refresh()
	assert_true(screen._go_button.disabled)
	assert_eq(screen._status.text, tr("GARAGE_NEED_LEVEL") % 3)
	screen._driver_index = SelectMenuScript._index_of_id(screen._drivers, "driver_default")
	assert_true(SaveManager.is_unlocked("karts", "kart_buggy"))
	assert_true(SaveManager.is_unlocked("karts", "kart_bike"))
	assert_false(SaveManager.is_unlocked("karts", "kart_quad"))
	# Select a trophy vehicle: starting is blocked and coins do not help.
	var idx := -1
	for i in screen._karts.size():
		if String(screen._karts[i].id) == "kart_quad":
			idx = i
	screen._kart_index = idx
	SaveManager.add_coins(100000)
	screen._refresh()
	assert_true(screen.is_selection_locked())
	assert_true(screen._go_button.disabled)
	SaveManager.data = SaveManager.default_data()


func SelectMenu_load(path: String) -> Array:
	return SelectMenuScript.load_resources(path)


const SelectMenuScript := preload("res://src/ui/menu/select_menu.gd")
const OptionsMenuScript := preload("res://src/ui/menu/options_menu.gd")
