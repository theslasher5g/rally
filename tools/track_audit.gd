extends SceneTree
## Cloud audit: loads a track, uses every item, lets bots drive the race, reports falls/respawns/stuck/finish.
## Usage: godot --path . -s tools/track_audit.gd -- <track_id> [items=1] [laps=1]
func L(s: String) -> void:
	print("[AUDIT] ", s)
func frames(n: int) -> void:
	for i in n:
		await process_frame
func shot(n: String) -> void:
	var im := root.get_texture().get_image()
	if im != null: im.save_png("/tmp/shots/%s.png" % n)
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var do_items: bool = args.size() < 2 or args[1] == "1"
	var laps: int = int(args[2]) if args.size() > 2 else 1
	await create_timer(0.3).timeout
	var gs = root.get_node("GameSession")
	var td := load("res://data/tracks/%s.tres" % id) as TrackData
	if td == null:
		L("%s LOAD_FAIL" % id); quit(); return
	gs.start_single(GameMode.Kind.SINGLE_RACE, td, false)
	gs.laps = laps
	change_scene_to_file("res://scenes/race_test.tscn")
	await frames(5)
	var rs = current_scene
	var fly: Node = rs.get_node_or_null("IntroCamera")
	if fly != null:
		var ev := InputEventAction.new(); ev.action = "ui_accept"; ev.pressed = true
		Input.parse_input_event(ev)
		await frames(10)
	var g := 0
	while rs.race.state != RaceManager.State.RACING and g < 1200:
		await process_frame; g += 1
	L("%s state=%d wait=%d racers=%d segs=%d" % [id, rs.race.state, g, rs.race.racers.size(), rs.race.path.count])
	await frames(30)
	shot("%s_start" % id)
	var kart: KartBody = rs.player
	var racer = rs.race.racer_for(kart.kart_id)
	var items := ItemPool.active_items() if do_items else []
	var item_i := 0
	var used_ok := 0
	# bot drive
	racer.bot = BotDriver.new(BotDriver.Difficulty.NORMAL, 5)
	kart.use_local_input = false
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 32
	var resp := {}
	var minY := {}
	var last_pos := {}
	var f := 0
	var t0 := Time.get_ticks_msec()
	var shots := 0
	var done := false
	var count_resp := 0
	root.get_node("EventBus").kart_respawned.connect(func(kid): resp[kid] = resp.get(kid, 0) + 1)
	while (Time.get_ticks_msec() - t0) < 330000 and not done:
		await process_frame; f += 1
		for r in rs.race.racers:
			var y: float = r.kart.global_position.y
			minY[r.kart.kart_id] = minf(minY.get(r.kart.kart_id, 1e9), y)
		if do_items and item_i < items.size() and rs.race.state == RaceManager.State.RACING and rs.race.race_time > 2.0 + item_i * 3.5:
			var it = items[item_i]; item_i += 1
			racer.items.clear()
			racer.items.held = it; racer.items.display = it
			rs.race._use_item(racer, racer.items.take())
			used_ok += 1
			if it.id in [&"nitro", &"mud_bomb", &"water_cannon", &"homing_rocket", &"oil_slick"]: shot("%s_item_%s" % [id, it.id])
		if f % 400 == 0 and shots < 3:
			shots += 1; shot("%s_mid%d" % [id, shots])
		var fin := 0
		for r in rs.race.racers:
			if r.finish_time >= 0.0: fin += 1
		if fin == rs.race.racers.size() or rs.race.race_time > 400.0: done = true
	var fin_n := 0
	for r in rs.race.racers:
		if r.finish_time >= 0.0: fin_n += 1
	var total_resp := 0
	for k in resp: total_resp += resp[k]
	var lo := 1e9
	for k in minY: lo = minf(lo, minY[k])
	L("items used %d/%d" % [used_ok, items.size()])
	L("RESULT %s finished=%d/%d race_time=%.1f respawns=%d minY=%.1f %s" % [id, fin_n, rs.race.racers.size(), rs.race.race_time, total_resp, lo, str(resp)])
	shot("%s_end" % id)
	quit()
