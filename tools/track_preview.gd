extends Node3D
## Dev tool: renders screenshots of a RallyTrack (`--track=<id> --out=<dir>`), a few chase-cam
## style shots along the road plus an aerial view. Run with a rendering driver, see tools/README.

var _track_id := "canyon"
var _out := "/tmp/shots"
var _up := 5.0
var _fracs: Array[float] = [0.0, 0.12, 0.25, 0.37, 0.5, 0.62, 0.75, 0.88]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--track="):
			_track_id = a.get_slice("=", 1)
		elif a.begins_with("--up="):
			_up = float(a.get_slice("=", 1))
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--fracs="):
			_fracs.clear()
			for s in a.get_slice("=", 1).split(","):
				_fracs.append(float(s))
	DirAccess.make_dir_recursive_absolute(_out)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var def := TrackDefs.resolve(StringName(_track_id))
	TrackDefs.apply_environment(def, env, sun)
	GraphicsFx.apply(env, sun, def["tod"])
	add_child(GraphicsFx.make_post_layer(def["tod"]))
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var track := RallyTrack.new(StringName(_track_id))
	add_child(track)
	if OS.get_cmdline_user_args().has('--nowater'):
		pass
	var cam := Camera3D.new()
	cam.far = 1500.0
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	var n := track.centerline.size()
	var bad := 0
	for bi in n:
		var bp := track.edge_point(bi, 7.5)
		if track.ground_y(bp.x, bp.z) > bp.y:
			bad += 1
			if bad < 10:
				print('[dbg] seg %d frac %.2f road %.2f ground %.2f' % [bi, float(bi) / n, bp.y, track.ground_y(bp.x, bp.z)])
	print('[dbg] bad ', bad, ' of ', n)
	var gmin := 1e9
	var gmax := -1e9
	var gsum := 0.0
	var gc := 0
	var rb := track.terrain_bounds()
	for gx in range(0, 100):
		for gz in range(0, 100):
			var gy := track.ground_y(rb.position.x + rb.size.x * gx / 99.0, rb.position.y + rb.size.y * gz / 99.0)
			gmin = minf(gmin, gy)
			gmax = maxf(gmax, gy)
			gsum += gy
			gc += 1
	var ry0 := 1e9
	for cp in track.centerline:
		ry0 = minf(ry0, cp.y)
	print('[dbg] terrain min %.1f max %.1f mean %.1f water %.1f roadmin %.1f' % [gmin, gmax, gsum / gc, track.water_y, ry0])
	for lat in [0.0, 10.0, 20.0, 40.0, 80.0, 160.0, -40.0, -160.0]:
		var q := track.edge_point(10, lat)
		print('[dbg] lat %.0f road %.1f ground %.1f' % [lat, track.centerline[10].y, track.ground_y(q.x, q.z)])
	if track.has_node('Water'):
		print('[dbg] water node y ', track.get_node('Water').global_position.y, ' mesh ', (track.get_node('Water') as MeshInstance3D).mesh.get_aabb())
	var k := 0
	for f in _fracs:
		var i := int(f * n) % n
		var p := track.centerline[i]
		var t := (track.centerline[(i + 1) % n] - track.centerline[i]).normalized()
		var from := p - t * 11.0 + Vector3.UP * float(_up)
		cam.global_position = from
		cam.look_at(p + t * 12.0 + Vector3.UP * (1.0 + 0.0), Vector3.UP)
		await _shot("%s_%02d" % [_track_id, k])
		k += 1
	var c := Vector3.ZERO
	for p in track.centerline:
		c += p
	c /= float(n)
	cam.global_position = c + Vector3(0, 520, 380)
	cam.look_at(c, Vector3.UP)
	await _shot("%s_aerial" % _track_id)
	cam.global_position = c + Vector3(-420, 140, 520)
	cam.look_at(c + Vector3(0, 0, 0), Vector3.UP)
	await _shot("%s_side" % _track_id)
	get_tree().quit()


func _shot(name_: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name_])
	print("[shot] %s/%s.png" % [_out, name_])
