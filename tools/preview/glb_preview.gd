extends Node
## Dev helper (not part of the game): shows the GLB farm with the race environment, camera on the
## road before the ford. Usage: godot --path . res://tools/preview/glb_preview.tscn -- --out=/tmp/w/ford.png

var track: GlbTrack
var cam: Camera3D
var frames := 0
var out := "/tmp/w/ford.png"
var back := 30.0
var up := 3.2


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		if a.begins_with("--back="):
			back = float(a.get_slice("=", 1))
		if a.begins_with("--up="):
			up = float(a.get_slice("=", 1))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load(AssetLoader.skybox_path("farm"))
	sky.sky_material = pano
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	GlbTrack.apply_environment(env, sun)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	track = GlbTrack.new()
	add_child(track)
	cam = Camera3D.new()
	cam.far = 900.0
	cam.near = 0.3
	cam.fov = 65.0
	add_child(cam)
	cam.make_current()


func _process(_d: float) -> void:
	frames += 1
	if frames == 2:
		var wc := track._water_boxes[0].get_center()
		var best := 0
		var bd := INF
		for i in track.centerline.size():
			var d := track.centerline[i].distance_squared_to(wc)
			if d < bd:
				bd = d
				best = i
		var n := track.centerline.size()
		var p := track.centerline[best]
		var t := track.tangent_at(best)
		var i2 := (best - int(back / 8.0) + n) % n
		var p2 := track.centerline[i2]
		cam.global_position = p2 + Vector3.UP * up
		cam.look_at(p + t * 12.0 + Vector3.UP * 1.0)
	if frames == 20:
		get_viewport().get_texture().get_image().save_png(out)
		print("[shot] ", out)
		get_tree().quit()
