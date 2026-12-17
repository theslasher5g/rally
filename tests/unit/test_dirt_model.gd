extends GutTest
## Pure dirt accumulation rules.


func test_mud_adds_dirt_when_driving() -> void:
	var d := DirtModel.step(0.0, 1.0, 20.0, 1.0)
	assert_almost_eq(d, DirtModel.GAIN_PER_SECOND, 0.001)


func test_standing_still_adds_no_dirt() -> void:
	assert_eq(DirtModel.step(0.2, 1.0, 0.0, 1.0), 0.2)


func test_dirt_is_clamped_to_one() -> void:
	assert_eq(DirtModel.step(0.99, 1.0, 20.0, 10.0), 1.0)


func test_water_washes_dirt_off_even_when_slow() -> void:
	var d := DirtModel.step(0.5, -1.0, 1.0, 1.0)
	assert_lt(d, 0.5)
	assert_eq(DirtModel.step(0.0, -1.0, 20.0, 5.0), 0.0)


func test_neutral_surface_keeps_dirt() -> void:
	assert_eq(DirtModel.step(0.4, 0.0, 20.0, 3.0), 0.4)


func test_mask_keys_per_surface() -> void:
	assert_eq(DirtModel.mask_key_for_surface(&"mud"), "mud")
	assert_eq(DirtModel.mask_key_for_surface(&"sand"), "sand")
	assert_eq(DirtModel.mask_key_for_surface(&"snow"), "snow")
	assert_eq(DirtModel.mask_key_for_surface(&"ice"), "snow")
