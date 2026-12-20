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


func test_ski_buildings_use_landmark_spacing() -> void:
	for tag in ["chalet", "mountain_lodge", "tavern", "apres_ski", "ski_school", "ski_hire"]:
		assert_eq(GlbTrack.dress_class("prop_ski_resort_" + tag), "landmark")


func test_dressing_checks_whole_footprint_against_road() -> void:
	var road := StaticBody3D.new()
	road.name = "Col_Road_snow_000"
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(16, 0.2, 60)
	collision.shape = slab
	road.add_child(collision)
	add_child_autofree(road)
	await get_tree().physics_frame
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	query.shape = box
	var space := road.get_world_3d().direct_space_state
	# Pivot is off the snow at x=12, but the west wall crosses its edge at x=8.
	var house := AABB(Vector3(6, 0, -4), Vector3(12, 8, 8))
	assert_true(GlbTrack._overlaps_road(space, query, box, house, 1.0))
	house.position.x = 14
	assert_false(GlbTrack._overlaps_road(space, query, box, house, 1.0))
