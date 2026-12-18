extends GutTest

const SURFACES := ["asphalt", "grass", "mud", "sand", "ice", "snow", "water", "gravel", "black_sand",
	"cobblestone", "leaves", "clay", "dust", "rock", "wood", "packed_snow", "rails", "curb"]
const ITEMS := ["mud_bomb", "tire_stack", "nitro", "jump_ramp", "shield", "air_horn", "homing_rocket", "water_cannon", "workshop_boost", "mud_armor", "disco_ball", "radio_call", "leader_hunter", "rock_cannon", "tow_rope", "mud_comet", "shrink_ray", "monster_wheels", "chaos_dice"]
const VEHICLES := ["kart_default", "kart_quad", "kart_buggy", "kart_bike", "kart_truck", "kart_coupe"]
const TRACKS := ["farm", "volcano", "glacier", "canyon", "jungle", "coast", "quarry", "village", "harbor",
	"nordic", "savanna", "city", "city_night", "quarry_floodlight", "village_fog", "cave", "funfair", "frozen_lake"]
const CUPS := ["cup_mud", "cup_ice", "cup_sun", "cup_night", "cup_remix"]


func test_surface_resources_load() -> void:
	for s in SURFACES:
		var res := load("res://data/surfaces/%s.tres" % s) as SurfaceType
		assert_not_null(res, s)
		assert_eq(res.id, StringName(s))


func test_mud_is_slower_and_less_grippy_than_asphalt() -> void:
	var mud := load("res://data/surfaces/mud.tres") as SurfaceType
	var asphalt := load("res://data/surfaces/asphalt.tres") as SurfaceType
	assert_lt(mud.grip, asphalt.grip)
	assert_lt(mud.speed_multiplier, asphalt.speed_multiplier)


func test_water_washes_dirt_off() -> void:
	assert_lt((load("res://data/surfaces/water.tres") as SurfaceType).dirt_rate, 0.0)


func test_all_items_have_eight_weights() -> void:
	for i in ITEMS:
		var it := load("res://data/items/%s.tres" % i) as ItemData
		assert_not_null(it, i)
		assert_eq(it.position_weights.size(), 8, i)


func test_item_roll_is_deterministic_and_position_based() -> void:
	var items: Array[ItemData] = []
	for i in ITEMS:
		items.append(load("res://data/items/%s.tres" % i))
	var a := RandomNumberGenerator.new()
	a.seed = 42
	var b := RandomNumberGenerator.new()
	b.seed = 42
	assert_eq(ItemData.roll(items, 3, a).id, ItemData.roll(items, 3, b).id)
	# Leader hunter must never be handed to the first place.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for n in 200:
		assert_ne(ItemData.roll(items, 0, rng).id, &"leader_hunter")


func test_cup_points_table() -> void:
	var cup := load("res://data/cups/cup_mud.tres") as CupData
	assert_not_null(cup)
	assert_eq(cup.points_for_place(0), 15)
	assert_eq(cup.points_for_place(7), 1)
	assert_eq(cup.points_for_place(8), 0)
	assert_eq(cup.tracks.size(), 4)


func test_kart_stats_combine_averages() -> void:
	var a := KartStats.new()
	a.top_speed = 30.0
	var b := KartStats.new()
	b.top_speed = 50.0
	assert_almost_eq(KartStats.combine([a, b]).top_speed, 40.0, 0.001)


func test_item_rarity_tiers_sum_to_table_per_position() -> void:
	var legendary := 0
	for pos in 8:
		var total := 0.0
		var tiers := {}
		for i in ITEMS:
			var it := load("res://data/items/%s.tres" % i) as ItemData
			total += it.weight_for_position(pos)
			tiers[it.rarity] = float(tiers.get(it.rarity, 0.0)) + it.weight_for_position(pos)
		assert_almost_eq(total, 100.0, 0.01, "position %d sums to 100" % pos)
		for tier in ItemData.TIER_PERCENT:
			assert_almost_eq(float(tiers[tier]), ItemData.tier_percent(tier, pos), 0.01)
	for i in ITEMS:
		if (load("res://data/items/%s.tres" % i) as ItemData).rarity == ItemData.Rarity.LEGENDARY:
			legendary += 1
	assert_eq(legendary, 1, "exactly one legendary item")


func test_rarer_items_more_likely_at_the_back() -> void:
	for tier in [ItemData.Rarity.EPIC, ItemData.Rarity.LEGENDARY]:
		assert_gt(ItemData.tier_percent(tier, 7), ItemData.tier_percent(tier, 0))
	assert_gt(ItemData.tier_percent(ItemData.Rarity.COMMON, 0), ItemData.tier_percent(ItemData.Rarity.COMMON, 7))
	var chaos := load("res://data/items/chaos_dice.tres") as ItemData
	assert_eq(chaos.weight_for_position(0), 0.0)
	assert_gt(chaos.weight_for_position(7), 0.0)


func test_comeback_and_defense_odds() -> void:
	var comet := load("res://data/items/mud_comet.tres") as ItemData
	var horn := load("res://data/items/air_horn.tres") as ItemData
	for pos in 3:
		assert_eq(comet.weight_for_position(pos), 0.0, "no comet in the top 3")
	assert_gt(comet.weight_for_position(7), comet.weight_for_position(3))
	assert_gt(horn.weight_for_position(0), horn.weight_for_position(7), "leader gets the horn more often")
	assert_eq(ItemPool.ACTIVE_IDS.size(), ITEMS.size())


func test_team_only_items_skipped_in_solo_roll() -> void:
	var items: Array[ItemData] = []
	for i in ITEMS:
		items.append(load("res://data/items/%s.tres" % i))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for n in 300:
		assert_ne(ItemData.roll(items, 4, rng).id, &"radio_call")


func test_vehicles_have_stats_and_drivers_do_not() -> void:
	for v in VEHICLES:
		var k := load("res://data/karts/%s.tres" % v) as KartStats
		assert_not_null(k, v)
		assert_gt(k.top_speed, 10.0, v)
	var bike := load("res://data/karts/kart_bike.tres") as KartStats
	assert_eq(bike.wheel_count, 2)
	assert_gt(bike.lean_max_deg, 0.0)
	assert_lt(bike.mass, 1.0)
	var truck := load("res://data/karts/kart_truck.tres") as KartStats
	assert_gt(truck.mass, bike.mass)
	assert_true(DriverBonus.is_valid(DriverData.new()), "default driver has no passive")


func test_tracks_and_cups_follow_the_canon() -> void:
	for t in TRACKS:
		var td := load("res://data/tracks/%s.tres" % t) as TrackData
		assert_not_null(td, t)
		assert_ne(td.twist_id, &"", t)
		for s in td.surfaces:
			assert_true(SURFACES.has(s), "%s: unknown surface %s" % [t, s])
	for c in CUPS:
		var cup := load("res://data/cups/%s.tres" % c) as CupData
		assert_eq(cup.tracks.size(), 4, c)
	assert_eq((load("res://data/tracks/city_night.tres") as TrackData).variant_of, &"city")
