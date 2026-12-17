extends GutTest

const SaveScript := preload("res://src/core/save_manager.gd")
## Pure rule tests for AchievementRules (not run in cloud sessions, see project instructions).

func _data() -> Dictionary:
	return SaveScript.default_data()


func test_definitions_are_valid_and_unique() -> void:
	var defs := AchievementRules.load_defs()
	assert_gte(defs.size(), 30)
	var seen := {}
	for d in defs:
		assert_false(seen.has(d["api"]), "duplicate %s" % d["api"])
		seen[d["api"]] = true
		assert_gt(int(d["target"]), 0)
		for lang in ["en", "de"]:
			assert_ne(AchievementRules.text(d, "name", lang), "")
			assert_ne(AchievementRules.text(d, "desc", lang), "")


func test_counter_reaches_target() -> void:
	var data := _data()
	var defs := AchievementRules.load_defs()
	assert_does_not_have(AchievementRules.newly_reached(data, defs), "ACH_FIRST_WIN")
	AchievementRules.add(data, "wins")
	assert_has(AchievementRules.newly_reached(data, defs), "ACH_FIRST_WIN")


func test_owned_not_reported_again() -> void:
	var data := _data()
	AchievementRules.add(data, "wins")
	data["achievements"].append("ACH_FIRST_WIN")
	assert_does_not_have(AchievementRules.newly_reached(data, AchievementRules.load_defs()), "ACH_FIRST_WIN")


func test_set_stats_count_distinct_members() -> void:
	var data := _data()
	assert_true(AchievementRules.add_to_set(data, "tracks_won", "farm"))
	assert_false(AchievementRules.add_to_set(data, "tracks_won", "farm"))
	AchievementRules.add_to_set(data, "tracks_won", "jungle")
	assert_eq(AchievementRules.stat_value(data, "tracks_won"), 2)


func test_set_max_never_lowers() -> void:
	var data := _data()
	AchievementRules.set_max(data, "level", 12)
	AchievementRules.set_max(data, "level", 5)
	assert_eq(AchievementRules.stat_value(data, "level"), 12)
