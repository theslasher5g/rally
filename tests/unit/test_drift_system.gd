extends GutTest

var d: DriftSystem


func before_each() -> void:
	d = DriftSystem.new()


func _hold(seconds: float, steer := 1.0, speed := 20.0) -> void:
	var t := 0.0
	while t < seconds:
		d.update(1.0 / 60.0, true, steer, speed, true)
		t += 1.0 / 60.0


func test_does_not_start_when_slow_or_not_steering() -> void:
	d.update(0.016, true, 1.0, 2.0, true)
	assert_false(d.active)
	d.update(0.016, true, 0.0, 20.0, true)
	assert_false(d.active)


func test_does_not_start_in_air() -> void:
	d.update(0.016, true, 1.0, 20.0, false)
	assert_false(d.active)


func test_starts_and_remembers_direction() -> void:
	d.update(0.016, true, -1.0, 20.0, true)
	assert_true(d.active)
	assert_eq(d.direction, -1.0)


func test_levels_progress_with_time() -> void:
	# Aligned steering charges at 1.4 charge-seconds per second.
	_hold(0.4)
	assert_eq(d.level, 0)
	_hold(0.4)
	assert_eq(d.level, 1)
	_hold(0.8)
	assert_eq(d.level, 2)
	_hold(0.8)
	assert_eq(d.level, 3)


func test_release_grants_boost_of_current_level() -> void:
	_hold(1.4)
	var earned := d.update(0.016, false, 0.0, 20.0, true)
	assert_eq(earned, 2)
	assert_false(d.active)


func test_release_at_level_zero_gives_nothing() -> void:
	_hold(0.2)
	assert_eq(d.update(0.016, false, 0.0, 20.0, true), 0)


func test_slowing_down_ends_drift() -> void:
	_hold(1.0)
	d.update(0.016, true, 1.0, 1.0, true)
	assert_false(d.active)


func test_steering_against_direction_charges_slower() -> void:
	var a := DriftSystem.new()
	var b := DriftSystem.new()
	a.update(0.016, true, 1.0, 20.0, true)
	b.update(0.016, true, 1.0, 20.0, true)
	for i in 120:
		a.update(1.0 / 60.0, true, 1.0, 20.0, true)
		b.update(1.0 / 60.0, true, -1.0, 20.0, true)
	assert_gt(a.charge, b.charge)


func test_boost_times_increase_with_level() -> void:
	assert_lt(DriftSystem.boost_time_for_level(1), DriftSystem.boost_time_for_level(2))
	assert_lt(DriftSystem.boost_time_for_level(2), DriftSystem.boost_time_for_level(3))


func test_press_hops_and_later_steering_drifts_without_second_hop() -> void:
	d.update(0.016, true, 0.0, 20.0, true)
	assert_true(d.hopped)
	assert_false(d.active)
	d.update(0.016, true, 1.0, 20.0, true)
	assert_true(d.active)
	assert_false(d.hopped)
