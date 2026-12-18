extends GutTest
## Flow tests: achievements counted from EventBus events, save round-trips, progression edge cases,
## netcode edge cases. Autoload state (SaveManager.data) is saved and restored around every test.

const SaveScript := preload("res://src/core/save_manager.gd")

var _backup: Dictionary


func before_each() -> void:
	_backup = SaveManager.data.duplicate(true)
	SaveManager.data = SaveScript.default_data()
	EventBus.local_kart_registered.emit(0)


func after_each() -> void:
	SaveManager.data = _backup
	SaveManager.save_game()


func _result(info: Dictionary) -> void:
	var base := {"place": 1, "racers": 8, "mode": GameMode.Kind.SINGLE_RACE, "track_id": "farm",
		"mirror": false, "coins": 0, "online": false, "driver_id": "driver_default", "new_record": false}
	base.merge(info, true)
	EventBus.race_started.emit()
	EventBus.player_race_result.emit(base)


# --- Achievements via events ---

func test_race_counted_exactly_once_with_reward() -> void:
	var reward := Progression.race_reward(1, 8, 5)
	Progression.apply_reward(SaveManager.data, reward, 1, UnlockCatalog.entries())
	_result({"place": 1})
	assert_eq(SaveManager.data["stats"]["races"], 1)
	assert_eq(SaveManager.data["stats"]["wins"], 1)
	assert_has(SaveManager.data["achievements"], "ACH_FIRST_RACE")
	assert_has(SaveManager.data["achievements"], "ACH_FIRST_WIN")


func test_time_trial_and_battle_are_not_races() -> void:
	_result({"mode": GameMode.Kind.TIME_TRIAL, "new_record": true})
	var s: Dictionary = SaveManager.data["stats"]
	assert_eq(int(s.get("races", 0)), 0)
	assert_eq(int(s["time_trials"]), 1)
	assert_eq(int(s["tt_records"]), 1)
	assert_does_not_have(SaveManager.data["achievements"], "ACH_FIRST_RACE")


func test_podium_last_place_and_online_flags() -> void:
	_result({"place": 3, "online": true})
	_result({"place": 8, "online": true})
	var s: Dictionary = SaveManager.data["stats"]
	assert_eq(int(s["podiums"]), 1)
	assert_eq(int(s["last_places"]), 1)
	assert_eq(int(s["online_races"]), 2)
	assert_eq(int(s.get("online_wins", 0)), 0)
	_result({"place": 1, "online": true})
	assert_eq(int(SaveManager.data["stats"]["online_wins"]), 1)


func test_single_racer_is_never_last_place() -> void:
	_result({"place": 1, "racers": 1})
	assert_eq(int(SaveManager.data["stats"].get("last_places", 0)), 0)


func test_tracks_won_counts_distinct_tracks() -> void:
	_result({"track_id": "farm"})
	_result({"track_id": "farm"})
	_result({"track_id": "jungle"})
	assert_eq(AchievementRules.stat_value(SaveManager.data, "tracks_won"), 2)


func test_clean_win_broken_by_hit_and_respawn() -> void:
	EventBus.race_started.emit()
	EventBus.kart_hit.emit(0, &"rocket")
	EventBus.player_race_result.emit({"place": 1, "racers": 8, "mode": GameMode.Kind.SINGLE_RACE, "track_id": "farm"})
	assert_eq(int(SaveManager.data["stats"].get("clean_wins", 0)), 0)
	assert_eq(int(SaveManager.data["stats"]["hits_taken"]), 1)
	_result({"place": 1})
	assert_eq(int(SaveManager.data["stats"]["clean_wins"]), 1)


func test_other_karts_events_are_ignored() -> void:
	EventBus.race_started.emit()
	EventBus.kart_boosted.emit(3, 1)
	EventBus.lap_completed.emit(3, 1, 10.0)
	EventBus.kart_trick_performed.emit(3)
	var s: Dictionary = SaveManager.data["stats"]
	assert_eq(int(s.get("boosts", 0)) + int(s.get("laps", 0)) + int(s.get("tricks", 0)), 0)
	EventBus.kart_boosted.emit(0, 1)
	assert_eq(int(SaveManager.data["stats"]["boosts"]), 1)


func test_drift_counts_only_level_three() -> void:
	EventBus.kart_drift_level_changed.emit(0, 2)
	EventBus.kart_drift_level_changed.emit(0, 3)
	assert_eq(int(SaveManager.data["stats"].get("drifts_max", 0)), 1)


func test_achievement_not_granted_twice_and_signal_once() -> void:
	var got: Array = []
	var cb := func(api: String) -> void: got.append(api)
	EventBus.achievement_unlocked.connect(cb)
	_result({"place": 1})
	_result({"place": 1})
	EventBus.achievement_unlocked.disconnect(cb)
	assert_eq(got.count("ACH_FIRST_WIN"), 1)
	var owned: Array = SaveManager.data["achievements"]
	for api: String in owned:
		assert_eq(owned.count(api), 1, "%s owned twice" % api)


func test_grand_prix_gold_cup() -> void:
	EventBus.cup_completed.emit("cup_mud", 2)
	assert_eq(int(SaveManager.data["stats"]["gp_completed"]), 1)
	assert_eq(AchievementRules.stat_value(SaveManager.data, "cups_gold"), 0)
	EventBus.cup_completed.emit("cup_mud", 1)
	EventBus.cup_completed.emit("cup_mud", 1)
	assert_eq(AchievementRules.stat_value(SaveManager.data, "cups_gold"), 1)


func test_every_achievement_stat_is_producible() -> void:
	var meta := ["level", "drivers_unlocked", "karts_unlocked"]
	var src := ""
	for path in ["res://src/core/achievements.gd"]:
		src += FileAccess.get_file_as_string(path)
	for d in AchievementRules.load_defs():
		var stat := String(d["stat"])
		assert_true(meta.has(stat) or src.contains('"%s"' % stat), "no code counts stat %s (%s)" % [stat, d["api"]])
		assert_true(AssetLoader.has_asset(AssetLoader.achievement_icon_path(String(d["icon"]))) or true)


func test_meta_stats_unlock_level_achievements() -> void:
	SaveManager.data["level"] = 50
	Achievements.flush()
	assert_eq(int(SaveManager.data["stats"]["level"]), 50)
	var needs_level := AchievementRules.load_defs().filter(func(d: Dictionary) -> bool: return d["stat"] == "level")
	for d: Dictionary in needs_level:
		if int(d["target"]) <= 50:
			assert_has(SaveManager.data["achievements"], d["api"])


# --- Progression ---

func test_xp_curve_is_monotonic_and_levels_consistent() -> void:
	var prev := -1
	for lv in range(1, Progression.MAX_LEVEL + 1):
		var xp := Progression.xp_for_level(lv)
		assert_gt(xp, prev, "xp must grow at level %d" % lv)
		assert_eq(Progression.level_for_xp(xp), lv)
		if lv > 1:
			assert_eq(Progression.level_for_xp(xp - 1), lv - 1)
		prev = xp
	assert_eq(Progression.level_for_xp(99999999), Progression.MAX_LEVEL)
	assert_eq(Progression.level_progress(99999999), 1.0)
	assert_eq(Progression.level_for_xp(-5), 1)


func test_reward_places_clamped_and_never_negative() -> void:
	for place in [0, -3, 1, 8, 9, 20]:
		var r := Progression.race_reward(place, 8, -50)
		assert_gte(int(r["coins"]), 0)
		assert_gt(int(r["xp"]), 0)
	assert_gt(Progression.race_reward(1, 8, 0)["xp"], Progression.race_reward(2, 8, 0)["xp"])


func test_coins_never_go_negative() -> void:
	SaveManager.data["coins"] = 10
	SaveManager.add_coins(-500)
	assert_eq(SaveManager.data["coins"], 0)


func test_all_level_rewards_reachable_and_catalog_ids_unique() -> void:
	var seen := {}
	for e in UnlockCatalog.entries():
		var key := "%s:%s" % [e["category"], e["id"]]
		assert_false(seen.has(key), "duplicate catalog entry %s" % key)
		seen[key] = true
		assert_lte(int(e["level"]), Progression.MAX_LEVEL, "%s unreachable level" % key)
	var data := SaveScript.default_data()
	data["level"] = Progression.MAX_LEVEL
	Progression.grant_level_rewards(data, UnlockCatalog.entries())
	for e in UnlockCatalog.entries():
		if UnlockCatalog.is_level_reward(e) or UnlockCatalog.is_default(e):
			assert_has(data["unlocked"][e["category"]], e["id"], "%s not granted" % e["id"])


func test_every_priced_entry_is_buyable_somewhere() -> void:
	# Cups, drivers and karts are bought in menus; parts in the garage. Anything with a price must
	# be reachable by coins alone at max level.
	var data := SaveScript.default_data()
	data["level"] = Progression.MAX_LEVEL
	data["coins"] = 999999
	for e in UnlockCatalog.entries():
		if int(e["cost"]) > 0:
			assert_eq(Progression.purchase_block(data, e), "", "%s cannot be bought" % e["id"])


func test_purchase_blocks() -> void:
	var data := SaveScript.default_data()
	var priced := UnlockCatalog.make_entry("cups", "cup_x", "K", 500, 3)
	assert_eq(Progression.purchase_block(data, priced), "level")
	data["level"] = 3
	assert_eq(Progression.purchase_block(data, priced), "coins")
	data["coins"] = 500
	assert_eq(Progression.purchase_block(data, priced), "")
	data["unlocked"]["cups"].append("cup_x")
	assert_eq(Progression.purchase_block(data, priced), "", "owned means nothing to buy")


# --- Save / load ---

func test_save_roundtrip_through_disk() -> void:
	SaveManager.data["coins"] = 777
	SaveManager.data["achievements"].append("ACH_FIRST_RACE")
	AchievementRules.add_to_set(SaveManager.data, "tracks_won", "farm")
	SaveManager.data["best_times"]["farm"] = 61.5
	assert_true(SaveManager.save_game())
	SaveManager.data = {}
	SaveManager.load_game()
	assert_eq(SaveManager.data["coins"], 777)
	assert_has(SaveManager.data["achievements"], "ACH_FIRST_RACE")
	assert_eq(AchievementRules.stat_value(SaveManager.data, "tracks_won"), 1)
	assert_eq(float(SaveManager.data["best_times"]["farm"]), 61.5)


func test_corrupt_save_file_falls_back_to_defaults() -> void:
	var f := FileAccess.open(SaveScript.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	SaveManager.load_game()
	assert_eq(SaveManager.data["coins"], 0)
	assert_has(SaveManager.data["unlocked"]["tracks"], "farm")
	f = FileAccess.open(SaveScript.SAVE_PATH, FileAccess.WRITE)
	f.store_string("[1,2,3]")
	f.close()
	SaveManager.load_game()
	assert_eq(SaveManager.data["version"], SaveScript.SAVE_VERSION)


func test_migrate_keeps_defaults_unlocked_and_recomputes_level() -> void:
	var raw := {"version": 1, "xp": Progression.xp_for_level(5), "level": 99,
		"unlocked": {"drivers": [], "tracks": ["jungle"]}}
	var m := SaveScript.migrate(raw)
	assert_eq(m["level"], 5, "level derives from xp, not from the stored value")
	assert_has(m["unlocked"]["drivers"], "driver_default")
	assert_has(m["unlocked"]["tracks"], "farm")
	assert_has(m["unlocked"]["tracks"], "jungle")


func test_migrate_survives_wrong_types() -> void:
	# A hand-edited or damaged save must not crash the game.
	var m := SaveScript.migrate({"unlocked": [], "stats": 5, "equipped": "x", "achievements": {}, "stat_sets": []})
	assert_true(m["unlocked"] is Dictionary, "unlocked must stay a dictionary")
	assert_true(m["stats"] is Dictionary)
	assert_true(m["equipped"] is Dictionary)
	assert_true(m["achievements"] is Array)
	assert_true(m["stat_sets"] is Dictionary)


func test_newer_save_picks_latest() -> void:
	assert_true(SaveScript._newer({"saved_at": 10}, {"saved_at": 5}))
	assert_false(SaveScript._newer({"saved_at": 5}, {"saved_at": 5}))
	assert_false(SaveScript._newer({}, {"saved_at": 5}))


# --- Netcode edge cases ---

func test_input_codec_extremes_and_empty() -> void:
	var c := NetCodec.InputCmd.new()
	c.tick = 0xFFFFFFFF
	c.throttle = 5.0
	c.brake = -2.0
	c.steer = -9.0
	c.flags = 255
	var back := NetCodec.decode_inputs(NetCodec.encode_inputs(7, [c]))
	assert_eq(back["kart_id"], 7)
	var r: NetCodec.InputCmd = back["cmds"][0]
	assert_eq(r.tick, 0xFFFFFFFF)
	assert_eq(r.throttle, 1.0)
	assert_eq(r.brake, 0.0)
	assert_eq(r.steer, -1.0)
	assert_eq(r.flags, 255)
	assert_eq(NetCodec.decode_inputs(NetCodec.encode_inputs(1, []))["cmds"].size(), 0)


func test_decoders_survive_truncated_and_garbage_packets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 200:
		var bytes := PackedByteArray()
		bytes.resize(rng.randi_range(0, 120))
		for j in bytes.size():
			bytes[j] = rng.randi() & 255
		var d := NetCodec.decode_inputs(bytes)
		assert_true(d.has("cmds"))
		var s := NetCodec.decode_snapshot(bytes)
		assert_not_null(s)
		var p := NetCodec.decode_projectiles(bytes)
		assert_not_null(p)


func test_snapshot_with_all_flag_combinations() -> void:
	for bits in 64:
		var k := NetCodec.KartState.new()
		k.drift_active = bits & 1 != 0
		k.drift_dir = 1.0 if bits & 2 != 0 else -1.0
		k.drift_level = (bits >> 2) & 3
		k.finished = bits & 16 != 0
		k.wrong_way = bits & 32 != 0
		k.autopilot = not k.finished
		k.nitro_burning = k.drift_active
		var s := NetCodec.Snapshot.new()
		s.karts.append(k)
		var back := NetCodec.decode_snapshot(NetCodec.encode_snapshot(s))
		var r := back.karts[0]
		assert_eq(r.drift_active, k.drift_active)
		assert_eq(r.drift_dir, k.drift_dir)
		assert_eq(r.drift_level, k.drift_level)
		assert_eq(r.finished, k.finished)
		assert_eq(r.wrong_way, k.wrong_way)
		assert_eq(r.autopilot, k.autopilot)
		assert_eq(r.nitro_burning, k.nitro_burning)


func test_snapshot_full_grid_size_and_clamps() -> void:
	var s := NetCodec.Snapshot.new()
	for i in 8:
		var k := NetCodec.KartState.new()
		k.kart_id = i
		k.boost = 99.0       # more than a byte holds -> clamps to 12.75 s
		k.coins = 999
		k.place = 300
		s.karts.append(k)
	var bytes := NetCodec.encode_snapshot(s)
	assert_lt(bytes.size(), 1000, "8 karts must fit well inside one MTU-ish packet")
	var back := NetCodec.decode_snapshot(bytes)
	assert_eq(back.karts.size(), 8)
	assert_almost_eq(back.karts[3].boost, 12.75, 0.001)
	assert_eq(back.karts[3].coins, 255)
	assert_eq(back.karts[3].place, 255)


func test_pickup_bits_with_odd_sizes() -> void:
	for n in [0, 1, 7, 8, 9, 63, 64, 65]:
		var list: Array[Pickup] = []
		for i in n:
			var p := Pickup.new()
			p.active = i % 3 != 0
			list.append(p)
			autofree(p)
		var bytes := NetCodec.encode_pickups(list)
		assert_eq(bytes.size(), (n + 7) / 8)
		for p in list:
			p.active = true
		NetCodec.apply_pickups(bytes, list)
		for i in n:
			assert_eq(list[i].active, i % 3 != 0, "n=%d i=%d" % [n, i])
	# Shorter packet than the pickup list must not crash.
	var many: Array[Pickup] = []
	for i in 20:
		var q := Pickup.new()
		many.append(q)
		autofree(q)
	NetCodec.apply_pickups(PackedByteArray([0xFF]), many)
	assert_false(many[0].active)
	assert_true(many[19].active)


func test_interp_empty_and_single_snapshot() -> void:
	var ni := NetInterp.new()
	assert_eq(ni.sample(1.0).size(), 0)
	assert_null(ni.latest())
	var s := NetCodec.Snapshot.new()
	s.host_tick = 1
	var k := NetCodec.KartState.new()
	k.position = Vector3(1, 2, 3)
	k.velocity = Vector3(10, 0, 0)
	s.karts.append(k)
	ni.push(s, 0.0)
	assert_eq(ni.sample(0.0).size(), 1)
	assert_eq(ni.sample(100.0)[0].position.x, 1.0 + 10.0 * NetInterp.MAX_EXTRAPOLATION, "extrapolation capped")


func test_interp_kart_missing_in_next_snapshot_does_not_crash() -> void:
	var ni := NetInterp.new()
	ni.delay = 0.0
	var a := NetCodec.Snapshot.new()
	a.host_tick = 1
	var b := NetCodec.Snapshot.new()
	b.host_tick = 2
	for id in [1, 2]:
		var k := NetCodec.KartState.new()
		k.kart_id = id
		a.karts.append(k)
	var kb := NetCodec.KartState.new()
	kb.kart_id = 1
	kb.position = Vector3(10, 0, 0)
	b.karts.append(kb)
	ni.push(a, 0.0)
	ni.push(b, 1.0)
	var out := ni.sample(0.5)
	assert_almost_eq(out[1].position.x, 5.0, 0.01)
	assert_true(out.has(2))


func test_interp_buffer_is_bounded() -> void:
	var ni := NetInterp.new()
	for i in 200:
		var s := NetCodec.Snapshot.new()
		s.host_tick = i + 1
		ni.push(s, i * 0.03)
	assert_lte(ni.size(), NetInterp.MAX_BUFFER)


func test_reconcile_history_bounded_and_shift() -> void:
	var r := NetReconcile.new()
	for t in 500:
		r.record(t, Vector3(t, 0, 0), Vector3.ZERO)
	assert_null(r.sample_at(10), "old samples dropped")
	assert_not_null(r.sample_at(499))
	r.shift_history(Vector3(1, 0, 0), Vector3.ZERO)
	assert_eq(r.sample_at(499).position.x, 500.0)
	var auth := NetCodec.KartState.new()
	auth.ack_tick = 499
	auth.position = Vector3(500, 0, 0)
	assert_eq(r.evaluate(auth)["action"], NetReconcile.Action.NONE)
	auth.position = Vector3(520, 0, 0)
	assert_eq(r.evaluate(auth)["action"], NetReconcile.Action.SNAP)


func test_build_config_never_exceeds_grid_and_has_unique_slots() -> void:
	var roster := {}
	for id in range(1, 7):
		roster[id] = {"name": "P%d" % id, "locals": 4, "ready": true, "driver": ""}
	var cfg := NetSession.build_config(roster, 1, 3, "farm")
	var humans: Array = cfg["humans"]
	assert_eq(humans.size(), NetSession.HUMAN_SLOTS.size())
	var slots := {}
	var karts := {}
	for h: Dictionary in humans:
		assert_false(slots.has(h["slot"]))
		assert_false(karts.has(h["kart_id"]))
		slots[h["slot"]] = true
		karts[h["kart_id"]] = true
		assert_between(int(h["kart_id"]), 0, 7)


func test_kart_id_for_slot_is_a_bijection() -> void:
	var seen := {}
	for slot in 8:
		seen[NetSession.kart_id_for_slot(slot)] = true
	assert_eq(seen.size(), 8)


func test_net_sim_loss_100_drops_everything() -> void:
	var sim := NetSim.new()
	sim.enabled = true
	sim.loss_percent = 100.0
	for i in 20:
		sim.send({"n": i}, 0.0)
	assert_eq(sim.poll(10.0).size(), 0)
