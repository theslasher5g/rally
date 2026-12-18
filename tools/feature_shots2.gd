extends SceneTree
## Cloud screenshots of the graphics features. Usage: godot --path . -s tools/feature_shots.gd -- <track_id> <outdir>
## (variant) Takes: normal, boost (speed blur + FOV), hit popup (+ slowmo), rain (farm only), photo mode.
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
	var td := load("res://data/tracks/%s.tres" % id) as Resource
	gs.start_single(1, td, false)
	change_scene_to_file("res://scenes/race_test.tscn")
	await _frames(5)
	var rs = current_scene
	var e = rs._env
	e.ssil_enabled = false; e.ssr_enabled = false; e.ssao_enabled = false; e.volumetric_fog_enabled = false  # llvmpipe is too slow for these
	var ev := InputEventAction.new(); ev.action = "ui_accept"; ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(10)
	var g := 0
	while rs.race.state != 2 and g < 1500:
		await process_frame; g += 1
	var path = rs.race.path
	var kart = rs.player
	for r in rs.race.racers:
		if r.kart != kart:
			r.kart.global_position = Vector3(0, -500, 0)
			r.kart.freeze = true
	var s := int(float(path.span()) * 0.08)
	var xf := Transform3D(Basis.looking_at(path.tangent(s), Vector3.UP), path.point(s) + Vector3.UP * 1.0)
	kart.teleport_to(xf)
	kart.input_locked = false
	# Drift sparks (level 2) with forward speed.
	for i in 25:
		kart.drift.active = true; kart.drift.level = 2; kart.drift.direction = 1.0; kart.drift.charge = 2.0
		kart.linear_velocity = path.tangent(s) * 25.0
		await process_frame
	await _shot(out, "%s_drift" % id, 1)
	kart.drift.active = false; kart.drift.level = 0
	# Water: teleport into the first water box.
	var boxes = rs.track.get("_water_boxes")
	if boxes != null and boxes.size() > 0:
		var b: AABB = boxes[0]
		var c := b.get_center()
		kart.teleport_to(Transform3D(Basis.looking_at(Vector3.FORWARD, Vector3.UP), Vector3(c.x, b.end.y + 0.5, c.z)))
		for i in 25:
			kart.linear_velocity = Vector3(0, 0, -15)
			await process_frame
		await _shot(out, "%s_water" % id, 1)
	print("[FX2] done ", id)
	quit()
