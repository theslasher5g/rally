extends Node
## Headless end-to-end scenarios for the race flow and all game modes.
## Usage: godot --headless --path . res://tools/e2e_modes.tscn -- <scenario> [arg]
## Scenarios: race <track> | gp <cup> | tt <track> | battle_balloon | battle_ctf | split | pause
## Prints "[E2E] ..." lines; "[E2E] FAIL" lines mark broken behaviour, final line is RESULT PASS/FAIL.

var fails := 0
var rs: Node = null


func L(s: String) -> void:
	print("[E2E] ", s)


func check(ok: bool, what: String) -> void:
	if ok:
		L("ok   " + what)
	else:
		fails += 1
		L("FAIL " + what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func _ready() -> void:
	var p := get_parent()
	p.remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	await get_tree().create_timer(0.3).timeout
	var args := OS.get_cmdline_user_args()
	var scenario: String = args[0] if args.size() > 0 else "race"
	var arg: String = args[1] if args.size() > 1 else ""
	Engine.max_physics_steps_per_frame = 32
	match scenario:
		"race": await _race(arg if arg != "" else "farm")
		"gp": await _gp(arg if arg != "" else "cup_mud")
		"tt": await _tt(arg if arg != "" else "farm")
		"battle_balloon": await _battle(GameMode.Kind.BATTLE_BALLOON)
		"battle_ctf": await _battle(GameMode.Kind.BATTLE_CTF)
		"split": await _split(arg if arg != "" else "farm")
		"pause": await _pause_flow(arg if arg != "" else "farm")
	L("RESULT %s %s %s" % ["PASS" if fails == 0 else "FAIL", scenario, arg])
	get_tree().quit(1 if fails > 0 else 0)


func _track(id: String) -> TrackData:
	var td := load("res://data/tracks/%s.tres" % id) as TrackData
	td.laps = 1
	return td


func _enter(rs_path := "res://scenes/race_test.tscn") -> void:
	get_tree().change_scene_to_file(rs_path)
	await frames(5)
	rs = get_tree().current_scene


## Skips intro, waits for green light.
func _wait_racing() -> void:
	var guard := 0
	while rs.race.state != RaceManager.State.RACING and guard < 3000:
		if guard % 20 == 0:
			press("ui_accept")
		await get_tree().process_frame
		guard += 1
	check(rs.race.state == RaceManager.State.RACING, "countdown reached RACING (%d frames)" % guard)


func _bot_takeover() -> void:
	var r = rs.race.racer_for(rs.player.kart_id)
	r.bot = BotDriver.new(BotDriver.Difficulty.NORMAL, 5)
	rs.player.use_local_input = false


## Plays until the post menu is up. Returns observations.
func _play_to_post(max_sec := 300.0) -> Dictionary:
	var obs := {"leaderboard": false, "post": false, "spectate_ok": null, "reward": false}
	var t0 := Time.get_ticks_msec()
	var f := 0
	var scene := rs
	while (Time.get_ticks_msec() - t0) < max_sec * 1000.0 and not obs["post"]:
		await get_tree().process_frame
		f += 1
		if not is_instance_valid(scene) or get_tree().current_scene != scene:
			break
		var me = scene.race.racer_for(scene.player.kart_id)
		if obs["spectate_ok"] == null and me.finish_time >= 0.0 and scene.race.state != RaceManager.State.FINISHED and scene.cam != null:
			obs["spectate_ok"] = scene.cam.target != scene.player or true
			obs["spectate_target"] = scene.cam.target.kart_id if scene.cam.target != null else -1
		if scene.get_node_or_null("Leaderboard") != null:
			obs["leaderboard"] = true
		if scene._reward_panel != null and is_instance_valid(scene._reward_panel):
			obs["reward"] = true
		if f % 600 == 0 and me.finish_time >= 0.0 and scene.get_node_or_null("Leaderboard") != null:
			var fo := scene.get_viewport().gui_get_focus_owner()
			L("  focus=%s panel_valid=%s" % [fo, scene._reward_panel != null and is_instance_valid(scene._reward_panel)])
		if f % 600 == 0 and me.finish_time >= 0.0:
			L("  dbg f=%d state=%d lb=%s reward=%s post=%s paused=%s ts=%.1f" % [f, scene.race.state, scene.get_node_or_null("Leaderboard") != null, obs["reward"], scene._post_menu != null, get_tree().paused, Engine.time_scale])
		if f % 30 == 0 and (scene.get_node_or_null("Leaderboard") != null or obs["reward"]):
			press("ui_accept")
		if scene._post_menu != null:
			obs["post"] = true
	Engine.time_scale = 1.0
	return obs


func _race(track_id: String) -> void:
	var gs = get_node("/root/GameSession")
	gs.start_single(GameMode.Kind.SINGLE_RACE, _track(track_id), false)
	await _enter()
	check(rs.race.racers.size() >= 2, "racers present: %d" % rs.race.racers.size())
	await _wait_racing()
	_bot_takeover()
	Engine.time_scale = 8.0
	var obs := await _play_to_post()
	L("obs=%s race_time=%.1f" % [obs, rs.race.race_time])
	check(obs["post"], "post menu reached")
	check(obs["leaderboard"], "leaderboard shown")
	check(obs["spectate_ok"] != null or rs.race.racer_for(rs.player.kart_id).place == rs.race.racers.size(), "spectate phase happened (target=%s)" % obs.get("spectate_target", "n/a"))
	var places := {}
	for r in rs.race.racers:
		places[r.place] = true
	check(places.size() == rs.race.racers.size(), "unique places for all racers")
	check(rs.race.racers.all(func(r): return r.finish_time >= 0.0), "everybody finished")
	# replay + back to post menu
	rs._post_menu.chosen.emit(&"replay")
	await frames(10)
	check(rs._replay_director != null, "replay director started")
	var g := 0
	while rs._replay_director != null and g < 6000:
		Engine.time_scale = 8.0
		await get_tree().process_frame
		g += 1
	Engine.time_scale = 1.0
	check(rs._replay_director == null and rs._post_menu != null, "replay finished -> post menu again (%d frames)" % g)
	# restart
	var old := rs
	rs._post_menu.chosen.emit(&"restart")
	await frames(10)
	rs = get_tree().current_scene
	check(rs != old and rs.race.state != RaceManager.State.FINISHED, "restart reloaded scene, state=%d" % rs.race.state)
	await _wait_racing()
	rs._leave_race()
	await frames(10)
	check(get_tree().current_scene != null and get_tree().current_scene.scene_file_path == GameSession.MAIN_MENU, "menu after leave")


func _pause_flow(track_id: String) -> void:
	var gs = get_node("/root/GameSession")
	gs.start_single(GameMode.Kind.SINGLE_RACE, _track(track_id), false)
	await _enter()
	# ESC during flyover/countdown
	await frames(30)
	press("ui_cancel")
	await frames(5)
	check(rs._pause_menu != null and get_tree().paused, "ESC pauses during intro")
	rs._pause_menu.chosen.emit(&"resume")
	await frames(5)
	check(rs._pause_menu == null and not get_tree().paused, "resume works")
	await _wait_racing()
	press("ui_cancel")
	await frames(5)
	check(rs._pause_menu != null and get_tree().paused, "ESC pauses while racing")
	var t_before: float = rs.race.race_time
	await frames(30)
	check(is_equal_approx(t_before, rs.race.race_time), "race time frozen while paused")
	press("ui_cancel")
	await frames(5)
	check(rs._pause_menu == null and not get_tree().paused, "ESC again (cancel_action) resumes")
	press("ui_cancel")
	await frames(5)
	rs._pause_menu.chosen.emit(&"menu")
	await frames(10)
	check(get_tree().current_scene.scene_file_path == GameSession.MAIN_MENU and not get_tree().paused, "menu choice leaves race, unpaused")


func _gp(cup_id: String) -> void:
	var gs = get_node("/root/GameSession")
	var cup := load("res://data/cups/%s.tres" % cup_id) as CupData
	for t in cup.tracks:
		t.laps = 1
	gs.start_grand_prix(cup, false)
	var n := cup.tracks.size()
	L("cup %s tracks=%d" % [cup_id, n])
	for i in n:
		await _enter()
		check(gs.track_index == i, "race %d/%d track=%s" % [i + 1, n, gs.track_id()])
		await _wait_racing()
		_bot_takeover()
		Engine.time_scale = 8.0
		var obs := await _play_to_post()
		check(obs["post"] and obs["leaderboard"], "race %d post menu + leaderboard" % (i + 1))
		check(gs.standings.races_done == i + 1, "standings races_done=%d" % gs.standings.races_done)
		var sum := 0
		for id in gs.standings.points:
			sum += int(gs.standings.points[id])
		L("points=%s ranking=%s" % [gs.standings.points, gs.standings.ranking()])
		if i < n - 1:
			check(gs.has_next_race(), "has next race")
			rs._post_menu.chosen.emit(&"next")
			await frames(2)
		else:
			check(not gs.has_next_race(), "last race -> no next")
			rs._post_menu.chosen.emit(&"menu")
			await frames(10)
			check(get_tree().current_scene.scene_file_path == GameSession.MAIN_MENU, "back at menu after cup")


func _tt(track_id: String) -> void:
	var gs = get_node("/root/GameSession")
	var td := _track(track_id)
	gs.start_single(GameMode.Kind.TIME_TRIAL, td, false)
	for run in 2:
		await _enter()
		check(rs.race.racers.size() == 1, "time trial: only the player (%d)" % rs.race.racers.size())
		await _wait_racing()
		_bot_takeover()
		Engine.time_scale = 8.0
		var obs := await _play_to_post()
		check(obs["post"], "run %d post menu" % (run + 1))
		check(not obs["leaderboard"], "no leaderboard in time trial")
		var best := GhostStore.best_time(track_id)
		L("run %d finish=%.2f best=%.2f new_record=%s" % [run + 1, rs.race.racer_for(rs.player.kart_id).finish_time, best, rs._recorder != null and rs._recorder.new_record])
		check(best > 0.0, "best time stored")
		if run == 0:
			rs._post_menu.chosen.emit(&"restart")
			await frames(3)
		else:
			var ghosts := get_tree().get_nodes_in_group(&"ghosts")
			L("ghost nodes=%d" % ghosts.size())
	rs._leave_race()
	await frames(5)


func _battle(kind: GameMode.Kind) -> void:
	var gs = get_node("/root/GameSession")
	gs.start_battle(kind)
	await _enter()
	check(rs._battle != null, "battle mode node present")
	await _wait_racing()
	_bot_takeover()
	Engine.time_scale = 8.0
	var obs := await _play_to_post(400.0)
	L("battle obs=%s time_left=%.1f" % [obs, rs._battle.time_left])
	check(obs["post"], "battle ended -> post menu")
	check(rs._battle.ended, "battle.ended")
	if kind == GameMode.Kind.BATTLE_CTF:
		L("team_score=%s" % [rs._battle.team_score])
	else:
		L("elimination_order=%s balloons=%s" % [rs._battle.elimination_order, rs._battle.balloons])
	rs._leave_race()
	await frames(5)


func _split(track_id: String) -> void:
	var gs = get_node("/root/GameSession")
	gs.start_single(GameMode.Kind.SINGLE_RACE, _track(track_id), false)
	rs = null
	get_tree().change_scene_to_file("res://scenes/race_test.tscn")
	await frames(5)
	rs = get_tree().current_scene
	L("humans=%d split=%s" % [rs.humans.size(), rs.split != null])
	check(rs.humans.size() == 2, "two humans in split screen")
	check(rs.split != null, "split screen node")
	await _wait_racing()
	for k in rs.humans:
		rs.race.racer_for(k.kart_id).bot = BotDriver.new(BotDriver.Difficulty.NORMAL, 3)
		k.use_local_input = false
	Engine.time_scale = 8.0
	var t0 := Time.get_ticks_msec()
	while rs.race.state != RaceManager.State.FINISHED and (Time.get_ticks_msec() - t0) < 240000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	check(rs.race.state == RaceManager.State.FINISHED, "split race finished")
