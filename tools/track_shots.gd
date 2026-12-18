extends SceneTree
## Cloud screenshots of a whole track as in the game (shaders, light, fog): driver view at N points along the
## centreline plus a top-down overview. Usage: godot --path . -s tools/track_shots.gd -- <track_id> [points=12] [outdir=/tmp/shots]
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var count: int = int(args[1]) if args.size() > 1 else 12
	var out: String = args[2] if args.size() > 2 else "/tmp/shots"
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
	while rs.race.state != RaceManager.State.RACING and g < 1200:
		await process_frame; g += 1
	var path: TrackPath = rs.race.path
	var kart: KartBody = rs.player
	for r in rs.race.racers:
		if r.kart != kart:
			r.kart.global_position = Vector3(0, -500, 0)
			r.kart.freeze = true
	kart.input_locked = true
	# Overview: top-down camera over the whole track.
	var aabb := AABB(path.points[0], Vector3.ZERO)
	for p in path.points: aabb = aabb.expand(p)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.far = 6000.0
	var c := aabb.get_center()
	var size := maxf(aabb.size.x, aabb.size.z)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size * 1.15
	cam.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(c.x, aabb.end.y + 1500.0, c.z))
	cam.current = true
	await _frames(15)
	root.get_texture().get_image().save_png("%s/%s_uebersicht.png" % [out, id])
	cam.current = false
	cam.free()
	for k in count:
		var s := int(float(path.span()) * (float(k) / float(count)) * 0.98)
		var xf := Transform3D(Basis.looking_at(path.tangent(s), Vector3.UP), path.point(s) + Vector3.UP * 1.0)
		kart.teleport_to(xf)
		await _frames(45)
		root.get_texture().get_image().save_png("%s/%s_fahrersicht_%02d.png" % [out, id, k])
	print("[SHOTS] done ", id)
	quit()
