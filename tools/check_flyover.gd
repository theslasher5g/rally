extends SceneTree
func _init() -> void:
	await create_timer(0.3).timeout
	var gs = root.get_node("GameSession")
	for id in OS.get_cmdline_user_args():
		var td := load("res://data/tracks/%s.tres" % id) as TrackData
		gs.start_single(GameMode.Kind.SINGLE_RACE, td, false)
		change_scene_to_file("res://scenes/race_test.tscn")
		await process_frame
		await process_frame
		var rs = current_scene
		var pts: PackedVector3Array = rs.track.centerline
		var cam := CinematicCamera.new()
		root.add_child(cam)
		var n := pts.size()
		var maxs := 0.0; var at := 0.0; var prev := Vector3.ZERO; var tot := 0.0
		var dur := 9.0
		cam.play_flyover(pts, dur)
		# emulate: step manually
		for i in 901:
			cam._t = i * 0.01
			cam._step_flyover()
			if i > 0:
				var d: float = cam.global_position.distance_to(prev)
				if d > maxs: maxs = d; at = i * 0.01
			prev = cam.global_position
		var segmax := 0.0
		for i in n: segmax = maxf(segmax, pts[i].distance_to(pts[(i+1)%n]))
		print("[FLY] %s points=%d max_step_per_10ms=%.2f at t=%.2f  max_point_gap=%.1f  (typical=%.1f)" % [id, n, maxs, at, segmax, 0.0])
		cam.queue_free(); rs.queue_free()
		await process_frame
	quit()
