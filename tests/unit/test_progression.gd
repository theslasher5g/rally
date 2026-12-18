extends GutTest

const PART_IDS := [
	"tires_default", "tires_offroad", "tires_slick", "tires_drift", "tires_spiked",
	"spoiler_default", "spoiler_wing", "spoiler_glider", "spoiler_turbo", "spoiler_rocket",
]


func _catalog() -> Array[Dictionary]:
	return UnlockCatalog.entries()


func test_xp_curve_is_monotonic_and_level_roundtrips() -> void:
	var prev := -1
	for lvl in range(1, Progression.MAX_LEVEL + 1):
		var xp := Progression.xp_for_level(lvl)
		assert_gt(xp, prev, "level %d" % lvl)
		assert_eq(Progression.level_for_xp(xp), lvl)
		prev = xp
	assert_eq(Progression.level_for_xp(0), 1)
	assert_eq(Progression.level_for_xp(999999999), Progression.MAX_LEVEL)


func test_level_progress_bounds() -> void:
	assert_eq(Progression.level_progress(0), 0.0)
	var mid := (Progression.xp_for_level(2) + Progression.xp_for_level(3)) / 2
	assert_between(Progression.level_progress(mid), 0.1, 0.9)


func test_better_place_gives_more_coins_and_xp() -> void:
	var first := Progression.race_reward(1, 8, 10)
	var last := Progression.race_reward(8, 8, 10)
	assert_gt(first["coins"], last["coins"])
	assert_gt(first["xp"], last["xp"])
	assert_gt(last["xp"], 0, "participation always gives XP")
	assert_eq(Progression.race_reward(1, 8, 25)["coins"], Progression.PLACE_COINS[0] + 25)


func test_apply_reward_updates_save_and_levels_up() -> void:
	var data := SaveManager.default_data()
	var reward := {"coins": 100, "xp": Progression.xp_for_level(3)}
	var summary := Progression.apply_reward(data, reward, 1, _catalog())
	assert_eq(data["coins"], 100)
	assert_eq(data["level"], 3)
	assert_eq(summary["level_before"], 1)
	assert_eq(summary["level_after"], 3)
	assert_eq(data["stats"]["races"], 0, "race counters belong to Achievements, not Progression")
	assert_eq(data["stats"]["wins"], 0)
	assert_true(data["unlocked"]["stickers"].has("sticker_checker"), "level 2 reward")


func test_level_rewards_are_granted_once() -> void:
	var data := SaveManager.default_data()
	data["level"] = Progression.MAX_LEVEL
	var first := Progression.grant_level_rewards(data, _catalog())
	var second := Progression.grant_level_rewards(data, _catalog())
	assert_gt(first.size(), 0)
	assert_eq(second.size(), 0)
	assert_true(data["unlocked"]["modes"].has("mode_mirror"))


func test_purchase_rules() -> void:
	var data := SaveManager.default_data()
	var buyable := UnlockCatalog.make_entry("tires", "tires_offroad", "K", 250, 0)
	assert_eq(Progression.purchase_block(data, buyable), "coins")
	data["coins"] = 250
	assert_eq(Progression.purchase_block(data, buyable), "")
	var gated := UnlockCatalog.make_entry("tires", "x", "K", 100, 5)
	assert_eq(Progression.purchase_block(data, gated), "level")
	data["unlocked"]["tires"].append("tires_offroad")
	assert_eq(Progression.purchase_block(data, buyable), "", "owned entries are never blocked")


func test_catalog_has_all_categories_and_unique_ids() -> void:
	var seen := {}
	var cats := {}
	for e in _catalog():
		var key := "%s:%s" % [e["category"], e["id"]]
		assert_false(seen.has(key), "duplicate %s" % key)
		seen[key] = true
		cats[e["category"]] = true
		assert_ne(tr(e["key"]), "", key)
	for c in ["drivers", "karts", "tracks", "cups", "tires", "spoilers", "paints", "stickers", "horns", "poses", "modes"]:
		assert_true(cats.has(c), "category %s" % c)


func test_default_entries_are_unlocked_in_new_save() -> void:
	var data := SaveManager.default_data()
	for e in _catalog():
		if UnlockCatalog.is_default(e):
			assert_true(data["unlocked"].get(e["category"], []).has(e["id"]), "%s:%s" % [e["category"], e["id"]])


func test_no_pay_to_win_every_part_is_balanced() -> void:
	for id in PART_IDS:
		var p := load("res://data/parts/%s.tres" % id) as PartData
		assert_not_null(p, id)
		assert_almost_eq(p.balance(), 0.0, 0.001, "%s has no trade-off" % id)


func test_kart_build_applies_modifiers() -> void:
	var body := load("res://data/karts/kart_default.tres") as KartStats
	var wing := load("res://data/parts/spoiler_wing.tres") as PartData
	var built := KartBuild.build(body, null, wing)
	assert_gt(built.top_speed, body.top_speed)
	assert_lt(built.handling, body.handling)
	assert_eq(body.top_speed, 38.0, "body resource must not be modified")


func test_kart_build_from_default_save_matches_default_kart() -> void:
	var built := KartBuild.from_save(SaveManager.default_data())
	var body := load("res://data/karts/kart_default.tres") as KartStats
	assert_almost_eq(built.top_speed, body.top_speed, 0.001)
	assert_almost_eq(built.grip, body.grip, 0.001)


func test_kart_build_unknown_ids_fall_back() -> void:
	var data := SaveManager.default_data()
	data["selected"]["kart"] = "does_not_exist"
	data["equipped"]["tires"] = "nope"
	assert_not_null(KartBuild.from_save(data))


func test_migrate_v1_save_keeps_progress_and_adds_new_fields() -> void:
	var v1 := {
		"version": 1, "coins": 321, "xp": Progression.xp_for_level(4),
		"unlocked": {"drivers": ["driver_default", "driver_bella"], "karts": ["kart_default"], "tires": ["tires_default"], "tracks": [], "cups": []},
	}
	var m := SaveManager.migrate(v1)
	assert_eq(m["version"], 2)
	assert_eq(m["coins"], 321)
	assert_eq(m["level"], 4)
	assert_true(m["unlocked"]["drivers"].has("driver_bella"))
	assert_true(m["unlocked"]["tracks"].has("farm"), "defaults are re-added")
	assert_eq(m["equipped"]["tires"], "tires_default")
	assert_true(m["unlocked"].has("paints"))


# --- Cup trophies ---

func test_trophy_tier() -> void:
	assert_eq(Progression.trophy_tier(1), 1)
	assert_eq(Progression.trophy_tier(3), 3)
	assert_eq(Progression.trophy_tier(4), 0)


func test_gold_unlocks_vehicle_and_next_cup() -> void:
	var data := SaveManager.default_data()
	var catalog := UnlockCatalog.entries()
	assert_false(data["unlocked"]["cups"].has("cup_ice"))
	var got := Progression.grant_cup_rewards(data, "cup_mud", 1, catalog)
	assert_has(got, "karts:kart_quad")
	assert_has(got, "cups:cup_ice")
	assert_eq(int(data["trophies"]["cup_mud"]), 1)


func test_podium_without_gold_opens_cup_but_not_vehicle() -> void:
	var data := SaveManager.default_data()
	var got := Progression.grant_cup_rewards(data, "cup_mud", 3, UnlockCatalog.entries())
	assert_has(got, "cups:cup_ice")
	assert_does_not_have(got, "karts:kart_quad")
	assert_eq(Progression.grant_cup_rewards(data, "cup_mud", 5, UnlockCatalog.entries()).size(), 0)
	Progression.grant_cup_rewards(data, "cup_mud", 1, UnlockCatalog.entries())
	assert_eq(int(data["trophies"]["cup_mud"]), 1, "best tier is kept")


func test_trophy_entries_cannot_be_bought() -> void:
	var data := SaveManager.default_data()
	data["coins"] = 999999
	data["level"] = Progression.MAX_LEVEL
	var e := UnlockCatalog.make_entry("karts", "kart_x", "K", 0, 0, "cup_mud")
	assert_eq(Progression.purchase_block(data, e), "cup")
	assert_false(UnlockCatalog.is_default(e))
