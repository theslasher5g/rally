extends GutTest
## Pure race rules: checkpoints/laps, ranking, nitro tank, start boost, slipstream, tricks, items.


func _circle(n := 96, r := 100.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in n:
		var t := TAU * float(i) / float(n)
		pts.append(Vector3(r * cos(t), 0.0, -r * sin(t)))
	return pts


func test_laps_count_only_with_all_checkpoints() -> void:
	var p := RaceProgress.new(96, 8, 3)
	var laps := 0
	for s in range(0, 97):
		laps += 1 if p.update(float(s), float(s)) > 0 else 0
	assert_eq(p.laps_done, 1, "one lap after a full loop")
	assert_eq(laps, 1)


func test_shortcut_does_not_count() -> void:
	var p := RaceProgress.new(96, 8, 3)
	# Teleport past most of the track: skips gates 1..4, so no lap at the line.
	for s in [1.0, 5.0, 50.0, 60.0, 70.0, 80.0, 90.0, 95.0, 96.5, 2.0]:
		p.update(s, 0.0)
	assert_eq(p.laps_done, 0)


func test_finish_after_all_laps() -> void:
	var p := RaceProgress.new(96, 8, 2)
	for s in range(0, 193):
		p.update(fposmod(float(s), 96.0), float(s))
	assert_true(p.finished)
	assert_eq(p.laps_done, 2)


func test_progress_orders_karts() -> void:
	var a := RaceProgress.new(96, 8, 3)
	var b := RaceProgress.new(96, 8, 3)
	for s in range(0, 30):
		a.update(float(s), 0.0)
	for s in range(0, 20):
		b.update(float(s), 0.0)
	assert_gt(a.progress(), b.progress())
	var grid := RaceProgress.new(96, 8, 3)
	grid.update(94.0, 0.0)
	assert_lt(grid.progress(), 0.0, "grid slot behind the line is negative")


func test_track_path_nearest_and_wrong_way_tangent() -> void:
	var path := TrackPath.new(_circle())
	assert_eq(path.nearest_index(Vector3(100, 0, 0)), 0)
	var i := path.nearest_index(Vector3(0, 0, -100))
	assert_eq(i, 24)
	assert_gt(path.tangent(0).dot(Vector3(0, 0, -1)), 0.9)
	assert_gt(path.curvature(10), 0.0, "counter-clockwise loop turns left")


func test_racing_line_cuts_inside() -> void:
	var path := TrackPath.new(_circle())
	assert_lt(path.racing_line_offset(10), 0.0, "left turn -> offset to the left")


func test_nitro_tank_charges_and_burns() -> void:
	var t := NitroTank.new()
	assert_false(t.update(0.1, true), "empty tank cannot burn")
	t.add(NitroTank.release_gain(3))
	assert_almost_eq(t.charge, 0.4, 0.001)
	assert_true(t.update(0.5, true))
	assert_lt(t.charge, 0.4)
	for i in 100:
		t.update(0.1, true)
	assert_eq(t.charge, 0.0)
	t.add(5.0)
	assert_true(t.is_full())
	assert_gt(NitroTank.release_gain(3), NitroTank.release_gain(1))


func test_start_boost_windows() -> void:
	assert_eq(StartBoost.evaluate(1.8)["kind"], &"perfect")
	assert_eq(StartBoost.evaluate(0.8)["kind"], &"none")
	assert_eq(StartBoost.evaluate(2.6)["kind"], &"stall")
	assert_eq(StartBoost.evaluate(INF)["kind"], &"none")


func test_slipstream_cone_and_charge() -> void:
	var fwd := Vector3(0, 0, -1)
	assert_true(Slipstream.in_draft(Vector3.ZERO, fwd, Vector3(0, 0, -10), fwd, 30.0))
	assert_false(Slipstream.in_draft(Vector3.ZERO, fwd, Vector3(10, 0, -10), fwd, 30.0), "off to the side")
	assert_false(Slipstream.in_draft(Vector3.ZERO, fwd, Vector3(0, 0, -60), fwd, 30.0), "too far")
	assert_false(Slipstream.in_draft(Vector3.ZERO, fwd, Vector3(0, 0, -10), fwd, 5.0), "leader too slow")
	var s := Slipstream.new()
	var got := 0.0
	for i in 20:
		got = maxf(got, s.update(0.1, true))
	assert_gt(got, 0.0)


func test_trick_boost_needs_trick_and_airtime() -> void:
	var t := TrickSystem.new()
	assert_false(t.update(0.016, 0.1, true), "too early in the jump")
	assert_true(t.update(0.016, 0.5, true))
	assert_gt(t.land(0.8), 0.0)
	assert_eq(t.land(0.8), 0.0, "only once per jump")
	var t2 := TrickSystem.new()
	assert_eq(t2.land(1.0), 0.0, "no trick no boost")


func test_item_pool_and_roulette() -> void:
	assert_eq(ItemPool.active_items().size(), ItemPool.ACTIVE_IDS.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var a := ItemPool.roll(0, rng)
	rng.seed = 7
	assert_eq(ItemPool.roll(0, rng), a, "seeded roll is deterministic")
	var k := KartItems.new()
	assert_true(k.receive(a))
	assert_false(k.receive(a), "busy while rolling")
	for i in 40:
		k.update(0.05)
	assert_true(k.has_item())
	assert_eq(k.take(), a)
	assert_true(k.can_receive())


func test_bot_profiles_scale_with_difficulty() -> void:
	var e := BotDriver.PROFILES[BotDriver.Difficulty.EASY]
	var h := BotDriver.PROFILES[BotDriver.Difficulty.HARD]
	assert_lt(e["speed_scale"], h["speed_scale"])
	assert_gt(e["mistakes"], h["mistakes"])
	assert_false(e["drift"])
	assert_true(h["drift"])


func test_blocked_items_are_never_rolled() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var blocked: Array[StringName] = [&"mud_comet", &"rally_rocket"]
	for i in 200:
		assert_false(ItemPool.roll(7, rng, false, blocked).id in blocked)


func test_reward_scales_with_difficulty_and_solo_run_is_no_win() -> void:
	assert_gt(Progression.race_reward(1, 8, 0, 2)["xp"], Progression.race_reward(1, 8, 0, 0)["xp"])
	assert_lt(Progression.race_reward(1, 1, 0)["coins"], Progression.race_reward(1, 8, 0)["coins"])
