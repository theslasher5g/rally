extends SceneTree
## Cloud screenshots of the graphics features. Usage: godot --path . -s tools/feature_shots.gd -- <track_id> <outdir>
## Takes: normal, boost (speed blur + FOV), hit popup (+ slowmo), rain (farm only), photo mode.
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _shot(out: String, name: String, wait := 20) -> void:
	await _frames(wait)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var out: String = args[1] if args.size() > 1 else "/tmp/fx"
	DirAccess.make_dir_recursive_absolute(out)
	await create_timer(0.3).timeout
	var gs = root.get_node("GameSession")
	var td := load("res://data/tracks/%s.tres" % id) as TrackData
	gs.start_single(GameMode.Kind.SINGLE_RACE, td, false)
	change_scene_to_file("res://scenes/race_test.tscn")
	await _frames(5)
	var rs = current_scene
	var ev := InputEventAction.new(); ev.action = "ui_accept"; ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(10)
	var g := 0
	while rs.race.state != RaceManager.State.RACING and g < 1500:
		await process_frame; g += 1
	var path: TrackPath = rs.race.path
	var kart: KartBody = rs.player
	for r in rs.race.racers:
		if r.kart != kart:
			r.kart.global_position = Vector3(0, -500, 0)
			r.kart.freeze = true
	var s := int(float(path.span()) * 0.08)
	var xf := Transform3D(Basis.looking_at(path.tangent(s), Vector3.UP), path.point(s) + Vector3.UP * 1.0)
	kart.teleport_to(xf)
	await _shot(out, "%s_normal" % id)
	# Boost: speed lines / blur / FOV.
	kart.input_locked = false
	kart.grant_boost(60.0)
	for i in 30:
		kart.linear_velocity = kart.global_transform.basis.z.normalized() * -40.0 if false else path.tangent(s) * 40.0
		await process_frame
	await _shot(out, "%s_boost" % id, 2)
	# Hit popup.
	var bus = root.get_node("EventBus")
	bus.comic_popup_requested.emit(&"BAM", kart.global_position + Vector3.UP * 2.0)
	await _shot(out, "%s_hit" % id, 4)
	if rs.weather != null:
		rs.weather.force_weather(Weather.Kind.RAIN)
		await _frames(120)
		await _shot(out, "%s_rain" % id)
	var pm := PhotoMode.new()
	pm.setup(rs.cam.camera, kart)
	rs.add_child(pm)
	await _frames(10)
	pm._next_filter()
	await _shot(out, "%s_photo" % id)
	print("[FX] done ", id)
	quit()
