extends GutTest
## Weather schedule, wetness stepping, surface blending and the farm spline.


func test_schedule_is_deterministic_and_starts_dry() -> void:
	var a := Weather.schedule(7, 5)
	assert_eq(a, Weather.schedule(7, 5))
	assert_eq(a[0], Weather.Kind.SUNNY)


func test_schedule_has_rain_for_multi_lap_races() -> void:
	for s in 20:
		var sched := Weather.schedule(s, 3)
		assert_true(Weather.Kind.RAIN in sched or Weather.Kind.STORM in sched, "seed %d" % s)


func test_wetness_moves_towards_target() -> void:
	var w := Weather.step_wetness(0.0, Weather.Kind.RAIN, 10.0)
	assert_gt(w, 0.0)
	assert_lte(w, Weather.target_wetness(Weather.Kind.RAIN))
	var dry := Weather.step_wetness(1.0, Weather.Kind.SUNNY, 10.0)
	assert_lt(dry, 1.0)


func test_wet_gravel_is_slipperier_and_slower() -> void:
	var gravel := SurfaceRegistry.get_surface(&"gravel")
	var mud := SurfaceRegistry.get_surface(&"mud")
	var wet := Weather.blend_surface(gravel, mud, Weather.mud_weight(&"gravel", 1.0))
	assert_lt(wet.grip, gravel.grip)
	assert_lt(wet.speed_multiplier, gravel.speed_multiplier)
	assert_gt(wet.drag, gravel.drag)


func test_registry_wetness_applies_and_resets() -> void:
	SurfaceRegistry.set_wetness(1.0)
	assert_lt(SurfaceRegistry.get_wet_surface(&"gravel").grip, SurfaceRegistry.get_surface(&"gravel").grip)
	assert_eq(SurfaceRegistry.get_wet_surface(&"mud").grip, SurfaceRegistry.get_surface(&"mud").grip)
	SurfaceRegistry.set_wetness(0.0)
	assert_eq(SurfaceRegistry.get_wet_surface(&"gravel"), SurfaceRegistry.get_surface(&"gravel"))


func test_farm_centerline_is_a_sensible_lap() -> void:
	var c := FarmTrack.make_centerline()
	var length := TrackSpline.polyline_length(c)
	assert_between(length, 1500.0, 2100.0)
	assert_gte(c.size(), 90)
