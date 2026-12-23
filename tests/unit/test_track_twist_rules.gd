extends GutTest


func _slots() -> Dictionary:
	# Sorted by lap position like GlbTrack.twist_slots: the marker order on the lap is not the tag order.
	return {"spots": [
		{"frac": 0.2, "group": 0, "marker": false, "tag": -1},
		{"frac": 0.35, "group": 1, "marker": true, "tag": 0},
		{"frac": 0.6, "group": 2, "marker": true, "tag": 1},
		{"frac": 0.9, "group": 0, "marker": true, "tag": 2},
	], "cross": []}


func test_highlands_objects_stand_at_their_own_markers() -> void:
	var herd := 0
	for p in TwistRules.placements(&"peat_bog_storm", 7, 7.5, _slots()):
		assert_ne(p["frac"], 0.6, "the crosswind marker carries no object")
		if p["type"] == &"crosser":
			herd += 1
			assert_eq(p["frac"], 0.9)
	assert_eq(herd, 1)


func test_nothing_stands_on_a_crossing() -> void:
	var slots := _slots()
	slots["cross"] = [{"frac": 0.35}, {"frac": 0.6}, {"frac": 0.9}]
	for p in TwistRules.placements(&"blasting_traffic", 7, 7.5, slots):
		if p["type"] == &"blocker":
			assert_eq(p["frac"], 0.2)


func test_shortcut_lane_position() -> void:
	var lane := ShortcutLane.new(10, 30, PackedVector3Array([Vector3.ZERO, Vector3(50, 2, 0), Vector3(100, 2, 0)]))
	var at := lane.locate(Vector3(50, 5, 3))
	assert_almost_eq(at.x, 0.5, 0.001)
	assert_almost_eq(at.y, 2.0, 0.001)
	assert_almost_eq(at.z, 3.0, 0.001)
	assert_almost_eq(lane.segment_at(at.x), 20.0, 0.01)


func test_kart_far_from_the_centreline_stays_on_its_lane() -> void:
	# U-shaped road, the lane joins the two arms' ends 60 m away from the bend.
	var pts := PackedVector3Array()
	for i in 13:
		pts.append(Vector3(0, 0, -10.0 * i))
	for i in range(1, 13):
		pts.append(Vector3(10.0 * i, 0, -120))
	for i in range(1, 13):
		pts.append(Vector3(120, 0, -120 + 10.0 * i))
	var race := RaceManager.new()
	add_child_autofree(race)
	race.setup(TrackPath.new(pts, 7.5, true), 1)
	race.shortcut_lanes = [ShortcutLane.new(2, 34, PackedVector3Array([pts[2], pts[34]]))]
	var kart := KartBody.new()
	add_child_autofree(kart)
	var r := race.add_racer(kart)
	r.seg = 2
	kart.global_position = Vector3(60, 0.5, -20)
	assert_almost_eq(race._update_lane(r), 18.0, 0.1)
	assert_not_null(r.lane)
