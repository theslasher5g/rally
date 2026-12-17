extends GutTest
## Driver passives stay tiny, default to off and never make a "best driver".

const DRIVERS := ["default", "bella", "kodiak", "bolt_9000", "schnitzel_sue", "opa_hubert",
	"captain_kiesel", "mia_matschbaum"]


func _load(name: String) -> DriverData:
	var path := "res://data/drivers/driver_%s.tres" % name
	return load(path) as DriverData


func test_every_driver_respects_the_bonus_limit() -> void:
	for n in DRIVERS:
		var d := _load(n)
		assert_not_null(d, n)
		assert_true(DriverBonus.is_valid(d), n)
		assert_lte(absf(d.passive_percent), DriverBonus.MAX_PERCENT, n)
		assert_lte(absf(DriverBonus.effective_percent(d, true)), DriverBonus.MAX_PERCENT, n)


func test_bonus_is_off_by_default_and_when_switch_is_off() -> void:
	assert_false(GameSession.driver_bonuses)
	for n in DRIVERS:
		assert_eq(DriverBonus.effective_percent(_load(n), false), 0.0, n)


func test_over_limit_values_are_clamped() -> void:
	var d := DriverData.new()
	d.passive_stat = &"grip"
	d.passive_percent = 50.0
	assert_false(DriverBonus.is_valid(d))
	assert_eq(DriverBonus.effective_percent(d, true), DriverBonus.MAX_PERCENT)
	d.passive_percent = -50.0
	assert_eq(DriverBonus.effective_percent(d, true), -DriverBonus.MAX_PERCENT)


func test_sue_gets_grip_only_on_mud() -> void:
	var sue := _load("schnitzel_sue")
	assert_almost_eq(DriverBonus.multiplier(sue, true, &"grip", &"mud"), 1.02, 0.0001)
	assert_eq(DriverBonus.multiplier(sue, true, &"grip", &"asphalt"), 1.0)
	assert_eq(DriverBonus.multiplier(sue, true, &"top_speed", &"mud"), 1.0)
	assert_eq(DriverBonus.multiplier(sue, false, &"grip", &"mud"), 1.0)


func test_no_best_driver() -> void:
	# No driver may exceed the cap on any stat, and at most one stat each (checked by the schema).
	var best := 0.0
	for n in DRIVERS:
		best = maxf(best, absf(DriverBonus.effective_percent(_load(n), true)))
	assert_lte(best, DriverBonus.MAX_PERCENT)
