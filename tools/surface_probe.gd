extends SceneTree
## Per surface: frames, mean speed, spray/clod emitting ratio, max dirt. Usage: -- <track_id> [seconds_of_race=70]
func _init() -> void:
	await create_timer(0.3).timeout
	var args := OS.get_cmdline_user_args()
	var gs = root.get_node("GameSession")
	gs.start_single(GameMode.Kind.SINGLE_RACE, load("res://data/tracks/%s.tres" % args[0]) as TrackData, false)
	change_scene_to_file("res://scenes/race_test.tscn")
	var w := 0
	while (current_scene == null or current_scene.get("race") == null) and w < 600: await process_frame; w += 1
	var rs = current_scene
	Input.parse_input_event(_accept())
	w = 0
	while rs.race.state != RaceManager.State.RACING and w < 1500: await process_frame; w += 1
	var racer = rs.race.racer_for(rs.player.kart_id)
	racer.bot = BotDriver.new(BotDriver.Difficulty.NORMAL, 5); rs.player.use_local_input = false
	Engine.time_scale = 5.0; Engine.max_physics_steps_per_frame = 20
	var limit: float = float(args[1]) if args.size() > 1 else 70.0
	var st := {}
	while rs.race.race_time < limit:
		await physics_frame
		for r in rs.race.racers:
			var k: KartBody = r.kart
			var id := String(k.surface.id)
			var d: Dictionary = st.get(id, {"n": 0, "v": 0.0, "spray": 0, "fast": 0, "dirt": 0.0})
			d["n"] += 1; d["v"] += absf(k.forward_speed); d["dirt"] = maxf(d["dirt"], k.dirt)
			if absf(k.forward_speed) > 6.0:
				d["fast"] += 1
				var fx = k.find_child("KartFx", true, false)
				var on := false
				if fx != null:
					for s in fx._sprays + fx._clods:
						if s.particles.emitting: on = true
				if on: d["spray"] += 1
			st[id] = d
	for id in st:
		var d: Dictionary = st[id]
		print("[SURF] %s %s frames=%d mean_speed=%.1f spray_ratio_when_fast=%.2f max_dirt=%.2f" % [args[0], id, d["n"], d["v"] / maxf(d["n"], 1), float(d["spray"]) / maxf(d["fast"], 1), d["dirt"]])
	quit()
func _accept() -> InputEventAction:
	var e := InputEventAction.new(); e.action = "ui_accept"; e.pressed = true; return e
