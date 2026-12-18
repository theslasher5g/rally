extends GutTest


func test_prop_name_strips_index() -> void:
	assert_eq(GlbTrack.prop_name_of("Spawn_prop_farm_rail_post_042"), "prop_farm_rail_post")
	assert_eq(GlbTrack.prop_name_of("Spawn_prop_farm_hay_bale@3"), "prop_farm_hay_bale")


func test_surface_for_names() -> void:
	assert_eq(GlbTrack.surface_for("Road_mud_002"), &"gravel")
	assert_eq(GlbTrack.surface_for("Water_000"), &"water")
	assert_eq(GlbTrack.surface_for("Ground_grass_001"), &"grass")


func test_mud_patches_are_partial_and_deterministic() -> void:
	var a := MudPatchMap.build(Rect2(0, 0, 300, 300), 7331)
	var b := MudPatchMap.build(Rect2(0, 0, 300, 300), 7331)
	var muddy := 0
	var total := 0
	for x in range(0, 300, 6):
		for z in range(0, 300, 6):
			var w := a.weight_at(x, z)
			assert_eq(w, b.weight_at(x, z))
			total += 1
			if w > 0.5:
				muddy += 1
	var share := float(muddy) / float(total)
	assert_between(share, 0.15, 0.65, "mud covers only part of the road")
	assert_eq(a.weight_at(-5.0, 10.0), 0.0)
