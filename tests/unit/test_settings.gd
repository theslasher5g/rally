extends GutTest

const SettingsScript := preload("res://src/core/settings.gd")

func test_defaults_contain_all_sections() -> void:
	var d := SettingsScript.defaults()
	for section in ["graphics", "audio", "gameplay", "bindings"]:
		assert_true(d.has(section), "missing section %s" % section)


func test_every_bus_has_a_volume_default() -> void:
	var d := SettingsScript.defaults()
	for bus_name: String in Settings.BUS_KEYS:
		assert_true(d["audio"].has(Settings.BUS_KEYS[bus_name]))


func test_remappable_actions_exist_in_input_map() -> void:
	for action in Settings.REMAPPABLE_ACTIONS:
		assert_true(InputMap.has_action(action), "missing action %s" % action)


func test_set_value_emits_signal() -> void:
	watch_signals(EventBus)
	Settings.set_value("gameplay", "camera_shake", 0.5)
	assert_signal_emitted(EventBus, "settings_changed")
	assert_eq(Settings.get_value("gameplay", "camera_shake"), 0.5)
	Settings.set_value("gameplay", "camera_shake", 1.0)


func test_presets_overwrite_graphics_values() -> void:
	Settings.apply_preset("low")
	assert_eq(Settings.get_value("graphics", "msaa"), 0)
	Settings.apply_preset("high")
	assert_eq(Settings.get_value("graphics", "msaa"), 2)
