extends GutTest

func test_german_and_english_strings() -> void:
	TranslationServer.set_locale("en")
	assert_eq(TranslationServer.translate("MENU_PLAY"), "Play")
	TranslationServer.set_locale("de")
	assert_eq(TranslationServer.translate("MENU_PLAY"), "Spielen")
	TranslationServer.set_locale("en")


func test_every_key_has_both_languages() -> void:
	var f := FileAccess.open(Localization.STRINGS_PATH, FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 2 or row[0].begins_with("#") or row[0].is_empty():
			continue
		assert_eq(row.size(), 3, "bad row %s" % row[0])
		assert_ne(row[1], "", "%s missing en" % row[0])
		assert_ne(row[2], "", "%s missing de" % row[0])
