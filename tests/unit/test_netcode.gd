extends GutTest


func _state(id: int, pos: Vector3) -> NetCodec.KartState:
	var k := NetCodec.KartState.new()
	k.kart_id = id
	k.position = pos
	k.velocity = Vector3(0, 0, -10)
	k.ack_tick = 7
	k.stun = 1.3
	k.item_idx = 2
	k.drift_active = true
	k.drift_dir = -1.0
	k.drift_level = 2
	k.finished = true
	return k


func test_input_roundtrip() -> void:
	var inp := KartInput.new()
	inp.throttle = 1.0
	inp.steer = -0.5
	inp.drift = true
	inp.use_item = true
	var cmds: Array[NetCodec.InputCmd] = [NetCodec.InputCmd.from_input(41, inp), NetCodec.InputCmd.from_input(42, inp)]
	var back := NetCodec.decode_inputs(NetCodec.encode_inputs(3, cmds))
	assert_eq(back["kart_id"], 3)
	assert_eq(back["cmds"].size(), 2)
	assert_eq(back["cmds"][1].tick, 42)
	assert_almost_eq(back["cmds"][0].steer, -0.5, 0.01)
	assert_true(back["cmds"][0].flags & NetCodec.FLAG_USE_ITEM != 0)


func test_apply_cmd_keeps_edge_flags() -> void:
	var inp := KartInput.new()
	inp.use_item = true
	var c := NetCodec.InputCmd.new()
	NetCodec.apply_cmd(c, inp)
	assert_true(inp.use_item, "a newer command without the flag must not swallow the press")


func test_snapshot_roundtrip() -> void:
	var s := NetCodec.Snapshot.new()
	s.host_tick = 99
	s.race_time = 12.5
	s.state = 2
	s.karts = [_state(4, Vector3(1, 2, 3))]
	var back := NetCodec.decode_snapshot(NetCodec.encode_snapshot(s))
	assert_eq(back.host_tick, 99)
	assert_eq(back.karts.size(), 1)
	var k := back.karts[0]
	assert_eq(k.kart_id, 4)
	assert_eq(k.ack_tick, 7)
	assert_eq(k.position, Vector3(1, 2, 3))
	assert_almost_eq(k.stun, 1.3, 0.05)
	assert_eq(k.item_idx, 2)
	assert_true(k.drift_active and k.finished)
	assert_eq(k.drift_dir, -1.0)
	assert_eq(k.drift_level, 2)


func _snap(tick: int, x: float) -> NetCodec.Snapshot:
	var s := NetCodec.Snapshot.new()
	s.host_tick = tick
	s.karts = [_state(1, Vector3(x, 0, 0))]
	return s


func test_interpolation_between_snapshots() -> void:
	var buf := NetInterp.new()
	buf.delay = 0.1
	buf.push(_snap(1, 0.0), 1.0)
	buf.push(_snap(2, 10.0), 1.1)
	buf.push(_snap(3, 20.0), 1.2)
	var out := buf.sample(1.25)      # render time 1.15 -> halfway between snapshot 2 and 3
	assert_almost_eq(out[1].position.x, 15.0, 0.01)


func test_extrapolation_is_capped() -> void:
	var buf := NetInterp.new()
	buf.push(_snap(1, 0.0), 1.0)
	var out := buf.sample(5.0)
	assert_almost_eq(out[1].position.z, -10.0 * NetInterp.MAX_EXTRAPOLATION, 0.001)


func test_interp_ignores_old_packets() -> void:
	var buf := NetInterp.new()
	buf.push(_snap(5, 0.0), 1.0)
	buf.push(_snap(4, 9.0), 1.1)
	assert_eq(buf.size(), 1)


func test_reconcile_decisions() -> void:
	assert_eq(NetReconcile.decide(0.01), NetReconcile.Action.NONE)
	assert_eq(NetReconcile.decide(0.5), NetReconcile.Action.SMOOTH)
	assert_eq(NetReconcile.decide(10.0), NetReconcile.Action.SNAP)


func test_reconcile_corrects_once() -> void:
	var rec := NetReconcile.new()
	rec.record(7, Vector3.ZERO, Vector3.ZERO)
	var auth := _state(1, Vector3(1, 0, 0))
	auth.velocity = Vector3.ZERO
	var res := rec.evaluate(auth)
	assert_eq(res["action"], NetReconcile.Action.SMOOTH)
	rec.shift_history(res["dpos"], res["dvel"])
	var again := rec.evaluate(auth)
	assert_lt(again["dpos"].length(), res["dpos"].length(), "the applied part is not corrected twice")


func test_reconcile_without_sample_is_empty() -> void:
	assert_true(NetReconcile.new().evaluate(_state(1, Vector3.ZERO)).is_empty())


func test_build_config_assigns_slots() -> void:
	var roster := {1: {"name": "A", "locals": 2, "ready": true}, 5: {"name": "B", "locals": 1, "ready": true}}
	var cfg := NetSession.build_config(roster, 1, 3, "farm")
	assert_eq(cfg["humans"].size(), 3)
	assert_eq(cfg["humans"][0]["slot"], 5)
	assert_eq(cfg["humans"][0]["kart_id"], 0)
	assert_eq(cfg["humans"][2]["peer"], 5)
	var slots := {}
	for h in cfg["humans"]:
		slots[h["slot"]] = true
	assert_eq(slots.size(), 3, "unique slots")


func test_build_config_carries_mode() -> void:
	var roster := {1: {"name": "A", "locals": 1, "ready": true}}
	var cfg := NetSession.build_config(roster, 1, 999, "arena", false, false, GameMode.Kind.BATTLE_CTF)
	assert_eq(cfg["mode"], int(GameMode.Kind.BATTLE_CTF))


func test_bot_level_auto_and_manual() -> void:
	var roster := {1: {"name": "A", "locals": 1, "ready": true}}
	assert_eq(NetSession.build_config(roster, 1, 3, "farm")["bots"], int(BotDriver.Difficulty.EASY))
	assert_eq(NetSession.build_config(roster, 1, 3, "farm", false, false, GameMode.Kind.SINGLE_RACE, BotDriver.Difficulty.HARD)["bots"], int(BotDriver.Difficulty.HARD))
	assert_eq(NetSession.auto_bot_level(3), int(BotDriver.Difficulty.NORMAL))
	assert_eq(NetSession.auto_bot_level(6), int(BotDriver.Difficulty.HARD))


func test_quick_deadline_extends_and_caps() -> void:
	assert_eq(NetSession.quick_deadline(5.0, 20.0, 2), 25.0)
	assert_eq(NetSession.quick_deadline(5.0, 33.0, 3), NetSession.QUICK_MAX_WAIT_S)
	assert_eq(NetSession.quick_deadline(10.0, 25.0, NetSession.MAX_HUMANS), 15.0)


func test_pickup_bits_roundtrip() -> void:
	var list: Array[Pickup] = []
	for i in 11:
		list.append(Pickup.make(Pickup.Kind.ITEM_BOX, Vector3.ZERO))
	list[0].collect()
	list[9].collect()
	var bytes := NetCodec.encode_pickups(list)
	assert_eq(bytes.size(), 2)
	var copy: Array[Pickup] = []
	for i in 11:
		copy.append(Pickup.make(Pickup.Kind.ITEM_BOX, Vector3.ZERO))
	NetCodec.apply_pickups(bytes, copy)
	assert_false(copy[0].active)
	assert_true(copy[1].active)
	assert_false(copy[9].active)
	for p in list + copy:
		p.free()


func _cmd(tick: int) -> NetCodec.InputCmd:
	var c := NetCodec.InputCmd.new()
	c.tick = tick
	return c


func test_input_buffer_consumes_one_tick_per_step() -> void:
	var buf := NetInputBuffer.new()
	for t in range(1, 6):
		buf.push(_cmd(t))
	assert_eq(buf.step()[0].tick, 3, "starts TARGET ticks behind the newest command")
	assert_eq(buf.step()[0].tick, 4)
	assert_eq(buf.play, 4)
	assert_eq(buf.step()[0].tick, 5)
	assert_true(buf.step().is_empty(), "dry buffer holds the clock")
	assert_eq(buf.play, 5)


func test_input_buffer_skips_lost_and_drops_old_ticks() -> void:
	var buf := NetInputBuffer.new()
	buf.push(_cmd(1))
	buf.push(_cmd(3))
	buf.step()
	buf.step()
	assert_eq(buf.play, 2, "the lost tick still counts")
	buf.push(_cmd(1))
	assert_eq(buf.step()[0].tick, 3)


func test_input_buffer_jumps_when_far_behind() -> void:
	var buf := NetInputBuffer.new()
	buf.push(_cmd(1))
	buf.step()
	for t in range(2, 40):
		buf.push(_cmd(t))
	buf.step()
	assert_eq(buf.depth(), NetInputBuffer.TARGET)


func test_predict_moves_with_velocity() -> void:
	var buf := NetInterp.new()
	var s := _snap(60, 0.0)
	buf.push(s, 1.0)
	var out := buf.predict(66.0)        # 0.1 s ahead at 10 m/s
	assert_almost_eq(out[1].position.z, -1.0, 0.01)
