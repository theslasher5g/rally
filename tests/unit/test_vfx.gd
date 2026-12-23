extends GutTest
## Tire tracks ring buffer, comic popups, speedlines rule, generated fallback textures.


func test_tire_tracks_use_fixed_ring_buffer() -> void:
	var t := TireTracks.new()
	add_child_autofree(t)
	for i in 400:
		t.update_wheel(0, Vector3(0, 0, -float(i) * TireTracks.SPACING), Vector3.UP, Vector3(0, 0, -1),
			&"tire_track_mud", true, Color.BROWN)
	assert_eq(t.active_count(), TireTracks.MAX_DECALS)
	t.clear()
	assert_eq(t.active_count(), 0)


func test_no_tracks_without_decal_or_contact() -> void:
	var t := TireTracks.new()
	add_child_autofree(t)
	t.update_wheel(0, Vector3.ZERO, Vector3.UP, Vector3.FORWARD, &"", true, Color.BROWN)
	t.update_wheel(1, Vector3.ZERO, Vector3.UP, Vector3.FORWARD, &"tire_track_mud", false, Color.BROWN)
	assert_eq(t.active_count(), 0)


func test_speedlines_rule() -> void:
	assert_eq(ComicVfx.speedlines_target(true, 0.0), 1.0)
	assert_eq(ComicVfx.speedlines_target(false, 5.0), 0.0)
	assert_gt(ComicVfx.speedlines_target(false, 40.0), 0.0)
	assert_lt(ComicVfx.speedlines_target(false, 40.0), 1.0)


func test_popups_are_capped_and_rate_limited() -> void:
	var c := ComicVfx.new()
	c.kart = KartBody.new()
	add_child_autofree(c.kart)
	add_child_autofree(c)
	c.show_popup(&"bam", Vector3.ZERO)
	c.show_popup(&"bam", Vector3.ZERO)   # same word within cooldown: ignored
	assert_eq(c.active_popups(), 1)
	for w in [&"whoosh", &"splash", &"splat", &"boom", &"pow", &"wham", &"zoom"]:
		c.show_popup(w, Vector3.ZERO)
	assert_lte(c.active_popups(), ComicVfx.MAX_POPUPS)


func test_event_bus_popup_request_creates_popup() -> void:
	var c := ComicVfx.new()
	c.kart = KartBody.new()
	add_child_autofree(c.kart)
	add_child_autofree(c)
	EventBus.comic_popup_requested.emit(&"splash", Vector3.ZERO)
	assert_eq(c.active_popups(), 1)


func test_fallback_textures_are_generated() -> void:
	assert_eq(PlaceholderTextures.soft_circle(16).get_width(), 16)
	assert_eq(PlaceholderTextures.noise_mask(16).get_height(), 16)
	assert_eq(PlaceholderTextures.tire_track(8, 16).get_height(), 16)
	assert_eq(PlaceholderTextures.splat(16).get_width(), 16)
	assert_eq(PlaceholderTextures.starburst(16).get_width(), 16)


func test_cel_materials_have_outline_pass() -> void:
	var m := CelMaterial.make_solid(Color.RED)
	assert_not_null(m.next_pass)
	assert_true(m.next_pass is ShaderMaterial)


func test_water_ripples_use_fixed_ring_buffer() -> void:
	var r := WaterRipples.new()
	add_child_autofree(r)
	for i in 200:
		r.update_wheel(0, Vector3(0, 0, -float(i) * WaterRipples.SPACING), Vector3.UP, true, true, 10.0)
	assert_eq(r.active_count(), WaterRipples.MAX_RINGS)
	r.update_wheel(1, Vector3.ZERO, Vector3.UP, false, true, 10.0)
	r.clear()
	assert_eq(r.active_count(), 0)


func test_spray_profile_and_tint_per_surface() -> void:
	assert_eq(WheelFx.profile_for(&"mud"), &"mud")
	assert_eq(WheelFx.profile_for(&"packed_snow"), &"snow")
	assert_eq(WheelFx.profile_for(&"gravel"), &"dust")
	# The mud sheet is already brown: its own colour must not darken it again.
	assert_almost_eq(WheelFx.tint_for(&"mud", Color(0.35, 0.22, 0.12)).r, 1.0, 0.01)
	assert_lt(WheelFx.tint_for(&"snow", Color.WHITE, 1.0).r, 0.5)


func test_tire_track_capacity_is_configurable() -> void:
	var t := TireTracks.new()
	t.capacity = 10
	add_child_autofree(t)
	for i in 40:
		t.update_wheel(0, Vector3(0, 0, -float(i) * TireTracks.SPACING), Vector3.UP, Vector3(0, 0, -1),
			&"tire_track_mud", true, Color.BROWN)
	assert_eq(t.active_count(), 10)
