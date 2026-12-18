extends GutTest
## Pure rule tests for ChallengeRules (not run in cloud sessions, see project instructions).

const SaveScript := preload("res://src/core/save_manager.gd")
const T0 := 20801 * 86400 + 3600   # Monday 2026-12-14 01:00 UTC

var cfg := ChallengeRules.load_config()
var seasons := ChallengeRules.load_seasons()


func _data() -> Dictionary:
	var d := SaveScript.default_data()
	ChallengeRules.refresh(d, cfg, T0)
	ChallengeRules.refresh_season(d, seasons, T0)
	return d


func test_config_is_valid() -> void:
	var ids := {}
	for c: Dictionary in cfg["challenges"]:
		assert_false(ids.has(c["id"]), "duplicate %s" % c["id"])
		ids[c["id"]] = true
		assert_gt(int(c["target"]), 0)
		assert_true(c["kind"] in ["daily", "weekly"])
		assert_ne(ChallengeRules.text(c, "de"), "")
	assert_gte((seasons["tiers"] as Array).size(), 3)
	assert_gte((seasons["themes"] as Array).size(), 2)


func test_pick_is_deterministic_and_distinct() -> void:
	var pool := ["a", "b", "c", "d", "e", "f"]
	assert_eq(ChallengeRules.pick(pool, 3, 77), ChallengeRules.pick(pool, 3, 77))
	var p := ChallengeRules.pick(pool, 3, 78)
	assert_eq(p.size(), 3)
	assert_eq(p.size(), ChallengeRules.pick(p, 3, 1).size())


func test_week_starts_on_monday() -> void:
	var monday := 20801
	assert_eq(ChallengeRules.week_of(monday), ChallengeRules.week_of(monday + 6))
	assert_ne(ChallengeRules.week_of(monday), ChallengeRules.week_of(monday - 1))
	assert_eq(ChallengeRules.seconds_to_next_week(T0), 7 * 86400 - 3600)


func test_refresh_rolls_over_and_drops_progress() -> void:
	var d := _data()
	assert_eq((d["challenges"]["daily"] as Array).size(), 3)
	d["challenges"]["progress"]["d:x"] = 5
	d["challenges"]["progress"]["w:y"] = 5
	assert_false(ChallengeRules.refresh(d, cfg, T0 + 60))
	assert_true(ChallengeRules.refresh(d, cfg, T0 + 86400))
	assert_false(d["challenges"]["progress"].has("d:x"))
	assert_true(d["challenges"]["progress"].has("w:y"))
	ChallengeRules.refresh(d, cfg, T0 + 7 * 86400)
	assert_false(d["challenges"]["progress"].has("w:y"))


func test_progress_complete_and_claim_once() -> void:
	var d := _data()
	var def: Dictionary = ChallengeRules.active(d, cfg, "daily")[0]
	var done := ChallengeRules.add_stat(d, cfg, def["stat"], int(def["target"]))
	assert_has(done, ChallengeRules.key_of(def))
	assert_true(ChallengeRules.is_complete(d, def))
	var r := ChallengeRules.claim(d, cfg, def, T0)
	assert_gt(int(r["coins"]), 0)
	assert_eq(ChallengeRules.claim(d, cfg, def, T0), {})


func test_streak_counts_consecutive_days() -> void:
	var d := _data()
	var def: Dictionary = ChallengeRules.active(d, cfg, "daily")[0]
	ChallengeRules.add_stat(d, cfg, def["stat"], int(def["target"]))
	assert_eq(int(ChallengeRules.claim(d, cfg, def, T0)["streak"]), 1)
	ChallengeRules.refresh(d, cfg, T0 + 86400)
	def = ChallengeRules.active(d, cfg, "daily")[0]
	ChallengeRules.add_stat(d, cfg, def["stat"], int(def["target"]))
	assert_eq(int(ChallengeRules.claim(d, cfg, def, T0 + 86400)["streak"]), 2)
	ChallengeRules.refresh(d, cfg, T0 + 4 * 86400)
	assert_eq(int(d["challenges"]["streak"]), 0)


func test_season_points_and_tiers() -> void:
	var d := _data()
	var first: Dictionary = seasons["tiers"][0]
	assert_eq(ChallengeRules.claimable_tier(d, seasons), -1)
	ChallengeRules.add_points(d, int(first["points"]))
	assert_eq(ChallengeRules.claimable_tier(d, seasons), 0)
	assert_eq(int(ChallengeRules.claim_tier(d, seasons, 0)["coins"]), int(first["coins"]))
	assert_eq(ChallengeRules.claim_tier(d, seasons, 0), {})
	assert_eq(ChallengeRules.claim_tier(d, seasons, 3), {})


func test_season_tier_unlock_is_granted() -> void:
	var d := _data()
	ChallengeRules.add_points(d, 100000)
	var res := ChallengeRules.claim_tier(d, seasons, 1)
	assert_eq(res["unlock"], "stickers:sticker_flame")
	assert_has(d["unlocked"]["stickers"], "sticker_flame")


func test_season_resets_in_new_season() -> void:
	var d := _data()
	ChallengeRules.add_points(d, 50)
	assert_false(ChallengeRules.refresh_season(d, seasons, T0 + 86400))
	assert_true(ChallengeRules.refresh_season(d, seasons, T0 + 28 * 86400))
	assert_eq(int(d["season"]["points"]), 0)


func test_featured_track_doubles_points() -> void:
	var track := String(ChallengeRules.theme_of(0, seasons)["track"])
	var base := ChallengeRules.race_points({"place": 1, "track_id": "none"}, seasons, 0)
	assert_eq(ChallengeRules.race_points({"place": 1, "track_id": track}, seasons, 0), base * 2)
	assert_eq(ChallengeRules.race_points({"place": 1, "track_id": "none", "time_trial": true}, seasons, 0), 0)
