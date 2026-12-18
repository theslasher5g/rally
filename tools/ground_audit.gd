extends SceneTree
## Raycasts down along each track's centerline to find holes / floating road. Usage: -- <id>...
func _init() -> void:
	await create_timer(0.3).timeout
	var gs = root.get_node("GameSession")
	for id in OS.get_cmdline_user_args():
		var td := load("res://data/tracks/%s.tres" % id) as TrackData
		gs.start_single(GameMode.Kind.SINGLE_RACE, td, false)
		change_scene_to_file("res://scenes/race_test.tscn")
		var w := 0
		while (current_scene == null or current_scene.get("race") == null or current_scene.race.path == null or current_scene.race.path.count == 0) and w < 600:
			await process_frame; w += 1
		for i in 10: await physics_frame
		var rs = current_scene
		var path = rs.race.path
		var space: PhysicsDirectSpaceState3D = rs.get_world_3d().direct_space_state
		var holes: PackedStringArray = []
		var n: int = path.count
		for i in n:
			var p: Vector3 = path.point(i)
			var nxt: Vector3 = path.point((i + 1) % n)
			var r: Vector3 = path.right(i)
			for k in 4:
				var base := p.lerp(nxt, k / 4.0)
				for lat in [-0.7, 0.0, 0.7]:
					var o: Vector3 = base + r * lat * path.half_width + Vector3.UP * 3.0
					var q := PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 40.0)
					var h := space.intersect_ray(q)
					if h.is_empty():
						holes.append("seg%d.%d lat%.1f NOHIT at %s" % [i, k, lat, str(o.snapped(Vector3.ONE))])
					elif absf(h.position.y - base.y) > 2.0:
						holes.append("seg%d.%d lat%.1f y_off=%.1f at %s" % [i, k, lat, h.position.y - base.y, str(o.snapped(Vector3.ONE))])
		print("[GROUND] %s segs=%d hw=%.1f problems=%d" % [id, n, path.half_width, holes.size()])
		for j in mini(holes.size(), 25): print("[GROUND]   ", holes[j])
		rs.queue_free()
		await process_frame
	quit()
