extends SceneTree
var log_lines: PackedStringArray = []
func L(s: String) -> void:
	print("[E2E] ", s)
func shot(n: String) -> void:
	var im := root.get_texture().get_image()
	if im != null: im.save_png("/tmp/shots/e2e_%s.png" % n)
func frames(n: int) -> void:
	for i in n:
		await process_frame
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var track_id: String = args[0] if args.size() > 0 else "farm"
	await create_timer(0.3).timeout
	var gs = root.get_node("GameSession")
	var td := load("res://data/tracks/%s.tres" % track_id) as TrackData
	gs.start_single(GameMode.Kind.SINGLE_RACE, td, false)
	gs.laps = 1
	change_scene_to_file("res://scenes/race_test.tscn")
	await frames(5)
	var rs = current_scene
	L("scene=%s player=%s" % [rs.name, rs.player])
	# --- flyover smoothness
	var fly: Node = rs.get_node_or_null("IntroCamera")
	L("flyover present=%s" % (fly != null))
	if fly != null:
		var prev: Vector3 = fly.global_position
		var prev_b: Basis = fly.global_basis
		var minstep := 1e9; var maxstep := 0.0; var maxrot := 0.0; var worst_dt := 0.0
		var t0 := Time.get_ticks_msec()
		var samples := 0
		while is_instance_valid(fly) and fly.is_inside_tree() and samples < 300 and (Time.get_ticks_msec() - t0) < 7000:
			await process_frame
			if not is_instance_valid(fly): break
			var dt := fly.get_process_delta_time()
			var d: float = fly.global_position.distance_to(prev) / maxf(dt, 0.0001)
			maxstep = maxf(maxstep, d); if samples > 2: minstep = minf(minstep, d)
			maxrot = maxf(maxrot, fly.global_basis.get_rotation_quaternion().angle_to(prev_b.get_rotation_quaternion()) / maxf(dt, 0.0001))
			prev = fly.global_position; prev_b = fly.global_basis
			samples += 1
			if samples == 60: shot("flyover")
		L("flyover frames=%d speed min=%.1f max=%.1f m/s max_rot_rate=%.2f" % [samples, minstep, maxstep, maxrot])
		# skip
		var ev := InputEventAction.new(); ev.action = "ui_accept"; ev.pressed = true
		Input.parse_input_event(ev)
		await frames(10)
		L("after skip: flyover alive=%s state=%d" % [is_instance_valid(fly) and fly.is_inside_tree(), rs.race.state])
	# --- wait countdown -> racing
	var guard := 0
	while rs.race.state != RaceManager.State.RACING and guard < 900:
		await process_frame; guard += 1
	L("state=%d after %d frames" % [rs.race.state, guard])
	shot("race_start")
	# --- items: spawn box 15 m ahead and drive straight
	var kart: KartBody = rs.player
	var racer = rs.race.racer_for(kart.kart_id)
	rs.race.add_pickup(Pickup.make(Pickup.Kind.ITEM_BOX, kart.global_position + Vector3.UP * 0.5))
	Input.action_press("accelerate")
	var got := false; var t := 0
	while t < 600 and not got:
		await process_frame; t += 1
		if t % 100 == 0: L("  t=%d speed=%.1f dist_to_box=%.1f pickups=%d accel_pressed=%s throttle=%.2f local=%s" % [t, kart.forward_speed, kart.global_position.distance_to(rs.race.pickups[rs.race.pickups.size()-1].global_position), rs.race.pickups.size(), Input.is_action_pressed("accelerate"), kart.input.throttle, kart.use_local_input])
		if racer.items.rolling or racer.items.held != null: got = true
	L("item collected=%s after %d frames rolling=%s" % [got, t, racer.items.rolling])
	t = 0
	while t < 300 and racer.items.held == null:
		await process_frame; t += 1
	L("item held=%s" % (racer.items.held.id if racer.items.held != null else "NONE"))
	shot("item_held")
	var before: int = rs._stats["items_used"]
	var hid: String = racer.items.held.id if racer.items.held != null else ""
	# E key via a real key event mapped to use_item
	var ue := InputEventAction.new(); ue.action = "use_item"; ue.pressed = true
	Input.parse_input_event(ue)
	Input.action_press("use_item")
	await frames(6)
	Input.action_release("use_item")
	L("use_item: held after=%s items_used %d->%d (used %s)" % [racer.items.held.id if racer.items.held != null else "none", before, rs._stats["items_used"], hid])
	Input.action_release("accelerate")
	# --- ESC pause
	var esc := InputEventAction.new(); esc.action = "ui_cancel"; esc.pressed = true
	Input.parse_input_event(esc)
	await frames(10)
	L("ESC: paused=%s menu=%s" % [paused, rs._pause_menu != null])
	shot("pause")
	if rs._pause_menu != null:
		rs._pause_menu.chosen.emit(&"resume")
		await frames(10)
		L("resume: paused=%s menu=%s" % [paused, rs._pause_menu != null])
	# --- hand over to bot, finish race at speed
	racer.bot = BotDriver.new(BotDriver.Difficulty.NORMAL, 5)
	kart.use_local_input = false
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 32
	var seen_podium := false; var seen_post := false
	var f := 0
	var tstart := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - tstart) < 240000 and not seen_post:
		await process_frame; f += 1
		if not seen_podium and rs.get_node_or_null("Leaderboard") != null:
			seen_podium = true; L("podium appeared at race_time=%.1f" % rs.race.race_time)
			await create_timer(0.5).timeout
			shot("podium")
		if rs.get_node_or_null("Leaderboard") != null and f % 30 == 0:
			var lb := InputEventAction.new(); lb.action = "ui_accept"; lb.pressed = true
			Input.parse_input_event(lb)
		if rs._reward_panel != null and is_instance_valid(rs._reward_panel) and f % 30 == 0:
			var a := InputEventAction.new(); a.action = "ui_accept"; a.pressed = true
			Input.parse_input_event(a)
			L("reward panel visible, pressing accept")
		if rs._post_menu != null:
			seen_post = true
	L("finish: player_finished=%s podium=%s post_menu=%s frames=%d" % [racer.finish_time >= 0.0, seen_podium, seen_post, f])
	await frames(30)
	shot("post_menu")
	if rs._post_menu != null:
		rs._post_menu.chosen.emit(&"menu")
		await frames(30)
		L("after menu choice scene=%s" % current_scene.name)
	quit()
