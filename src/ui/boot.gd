extends Control
## M0 boot scene: runs a self-check of all autoloads and data resources and prints a report.
## In headless mode (CI) it quits with exit code 1 on failure.

const DATA_DIRS: Array[String] = [
	"res://data/surfaces", "res://data/karts", "res://data/drivers",
	"res://data/items", "res://data/tracks", "res://data/cups",
]

var _label: RichTextLabel


func _ready() -> void:
	_label = RichTextLabel.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.bbcode_enabled = true
	_label.scroll_following = true
	add_child(_label)
	var ok := _run_checks()
	_log("")
	_log("[b]%s[/b]" % ("M0 BOOT CHECK PASSED" if ok else "M0 BOOT CHECK FAILED"))
	_log("Press ENTER to open the driving test. F3 = debug overlay, F4 = free camera.")
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if ok else 1)


func _run_checks() -> bool:
	var ok := true
	_log("[b]%s[/b] - M0 setup" % tr("GAME_TITLE"))
	_log("Locale: %s | Steam: %s" % [TranslationServer.get_locale(),
		"online" if SteamService.is_available() else "offline (expected in editor)"])

	for bus in ["Master", "Music", "SFX", "Engine", "UI", "Voice"]:
		var present := AudioServer.get_bus_index(bus) != -1
		ok = ok and present
		_log("Audio bus %s: %s" % [bus, "ok" if present else "MISSING"])

	for dir_path in DATA_DIRS:
		var count := 0
		for file in DirAccess.get_files_at(dir_path):
			var res_file := file.trim_suffix(".remap")
			if res_file.ends_with(".tres"):
				var res := load("%s/%s" % [dir_path, res_file])
				if res == null:
					ok = false
					_log("[color=red]Failed to load %s/%s[/color]" % [dir_path, res_file])
				else:
					count += 1
		_log("%s: %d resources" % [dir_path, count])
		ok = ok and count > 0

	# Exercise the fallback loader: a missing kart model must yield a placeholder.
	var kart := AssetLoader.instantiate_model(AssetLoader.kart_model_path("default"), Vector3(1.2, 0.6, 2.0))
	ok = ok and kart != null
	if kart:
		kart.free()
	_log("Asset fallbacks in use: %d" % AssetLoader.get_missing_assets().size())
	return ok


func _log(text: String) -> void:
	print(text.replace("[b]", "").replace("[/b]", ""))
	_label.append_text(text + "\n")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept") and DisplayServer.get_name() != "headless":
		get_tree().change_scene_to_file("res://scenes/drive_test.tscn")
