extends GutTest

const SURFACES := ["asphalt", "grass", "mud", "sand", "ice", "snow", "water"]
const ITEMS := ["mud_bomb", "nitro", "oil_slick", "homing_rocket", "leader_hunter",
	"shield", "magnet", "mini_tornado", "tow_rope", "water_cannon"]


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
	assert_eq(cup.tracks.size(), 1)


func test_kart_stats_combine_averages() -> void:
	var a := KartStats.new()
	a.top_speed = 30.0
	var b := KartStats.new()
	b.top_speed = 50.0
	assert_almost_eq(KartStats.combine([a, b]).top_speed, 40.0, 0.001)
