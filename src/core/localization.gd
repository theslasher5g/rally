extends Node
## Loads string tables from res://data/localization/strings.csv (key,en,de,...) at runtime
## and registers them with the TranslationServer. Use tr("KEY") everywhere.

const STRINGS_PATH := "res://data/localization/strings.csv"
const SUPPORTED: PackedStringArray = ["en", "de"]

var _loaded: PackedStringArray = []


func _ready() -> void:
	load_table(STRINGS_PATH)
	set_language(Settings.get_value("gameplay", "language"))
	EventBus.settings_changed.connect(_on_settings_changed)


## Parses a CSV table. First row is the header: key,<locale>,<locale>...
## Returns the number of keys loaded.
func load_table(path: String) -> int:
	if not FileAccess.file_exists(path):
		push_warning("Localization table missing: %s" % path)
		return 0
	var file := FileAccess.open(path, FileAccess.READ)
	var header := file.get_csv_line()
	if header.size() < 2:
		return 0
	var translations: Array[Translation] = []
	for i in range(1, header.size()):
		var t := Translation.new()
		t.locale = header[i]
		translations.append(t)
	var count := 0
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 2 or row[0].is_empty() or row[0].begins_with("#"):
			continue
		for i in range(1, mini(row.size(), header.size())):
			translations[i - 1].add_message(row[0], row[i])
		count += 1
	for t in translations:
		TranslationServer.add_translation(t)
		if not _loaded.has(t.locale):
			_loaded.append(t.locale)
	return count


func set_language(locale: String) -> void:
	if not SUPPORTED.has(locale):
		locale = "en"
	TranslationServer.set_locale(locale)
	EventBus.locale_changed.emit(locale)


func _on_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"gameplay" and key == &"language":
		set_language(Settings.get_value("gameplay", "language"))
