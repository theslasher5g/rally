extends SceneTree
## Traces the first kart that falls below the road. Usage: -- <track_id>
func _init() -> void:
	await create_timer(0.3).timeout
	var gs = root.get_node("GameSession")
	var td := load("res://data/tracks/%s.tres" % OS.get_cmdline_user_args()[0]) as TrackData
	gs.start_single(GameMode.Kind.SINGLE_RACE, td, false)
	change_scene_to_file("res://scenes/race_test.tscn")
	for i in 5: await process_frame
	var rs = current_scene
	var ev := InputEventAction.new(); ev.action = "ui_accept"; ev.pressed = true
	Input.parse_input_event(ev)
	var g := 0
	while rs.race.state != RaceManager.State.RACING and g < 1500: await process_frame; g += 1
	var racer = rs.race.racer_for(rs.player.kart_id)
	racer.bot = BotDriver.new(BotDriver.Difficulty.NORMAL, 5); rs.player.use_local_input = false
	Engine.time_scale = 6.0; Engine.max_physics_steps_per_frame = 24
	var mode: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "fall"
	var hist := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 200000:
		await physics_frame
		for r in rs.race.racers:
			var k: KartBody = r.kart
			var h: Array = hist.get(k.kart_id, [])
			var cl: Vector3 = rs.race.path.point(r.seg)
			h.append("steer=%.2f thr=%.1f brk=%.1f t=%.2f seg=%d pos=%s road_y=%.1f spd=%.1f gw=%d" % [k.input.steer, k.input.throttle, k.input.brake, rs.race.race_time, r.seg, str(k.global_position.snapped(Vector3(0.1,0.1,0.1))), cl.y, k.forward_speed, k.grounded_wheels])
			if h.size() > 40: h.pop_front()
			hist[k.kart_id] = h
			if (k.global_position.y < cl.y - 4.0 or (r.stuck_time > 0.8 and mode == "stuck")) and rs.race.race_time > 3.0:
				print("[FALL] kart %d seg %d" % [k.kart_id, r.seg])
				for j in range(0, h.size(), 3): print("[FALL]  ", h[j])
				print("[FALL] centerline: ", [rs.race.path.point(r.seg-1), rs.race.path.point(r.seg), rs.race.path.point(r.seg+1), rs.race.path.point(r.seg+2)], " hw=", rs.race.path.half_width)
				quit(); return
	quit()
