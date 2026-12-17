extends GutTest


func test_layout_counts() -> void:
	for n in [1, 2, 3, 4]:
		assert_eq(SplitScreen.layout_rects(n, Vector2(1920, 1080)).size(), maxi(n, 1))


func test_two_players_are_stacked() -> void:
	var r := SplitScreen.layout_rects(2, Vector2(1920, 1080), 4.0)
	assert_eq(r[0].size.x, 1920.0)
	assert_almost_eq(r[0].size.y, 538.0, 0.01)
	assert_almost_eq(r[1].position.y, 542.0, 0.01)


func test_rects_do_not_overlap_and_fit() -> void:
	var area := Vector2(1920, 1080)
	for n in [2, 3, 4]:
		var rects := SplitScreen.layout_rects(n, area, 4.0)
		for i in rects.size():
			assert_true(Rect2(Vector2.ZERO, area).encloses(rects[i]), "rect %d of %d fits" % [i, n])
			for j in range(i + 1, rects.size()):
				assert_false(rects[i].intersects(rects[j]), "rects %d/%d of %d overlap" % [i, j, n])


func test_spare_rect_only_for_three() -> void:
	assert_eq(SplitScreen.spare_rect(2, Vector2(1920, 1080)).size, Vector2.ZERO)
	assert_ne(SplitScreen.spare_rect(3, Vector2(1920, 1080)).size, Vector2.ZERO)
	assert_eq(SplitScreen.spare_rect(4, Vector2(1920, 1080)).size, Vector2.ZERO)


func test_hud_canvas_keeps_width_and_aspect() -> void:
	assert_eq(SplitScreen.hud_canvas_for(Vector2(1920, 538)).x, 1920.0)
	assert_almost_eq(SplitScreen.hud_canvas_for(Vector2(958, 538)).y, 1078.0, 2.0)


func test_assign_devices_enough_pads() -> void:
	assert_eq(LocalInput.assign_devices(2, [0, 1]), [0, 1] as Array[int])


func test_assign_devices_keyboard_plus_pads() -> void:
	assert_eq(LocalInput.assign_devices(3, [4]), [LocalInput.KEYBOARD, 4, LocalInput.KEYBOARD] as Array[int])
	assert_eq(LocalInput.assign_devices(2, []), [LocalInput.KEYBOARD, LocalInput.KEYBOARD] as Array[int])


func test_keyboard_device_ignores_gamepad_events() -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	assert_eq(LocalInput.event_strength(ev, LocalInput.KEYBOARD), 0.0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	assert_eq(LocalInput.event_strength(key, 0), 0.0)
