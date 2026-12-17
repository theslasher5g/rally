extends Node
## Dev helper (not part of the game): builds the farm track alone and saves screenshots from chosen lap fractions.

var track: FarmTrack
var cam: Camera3D
var shots: Array = []
var idx := 0
var wait := 0


func _ready() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.5, 0.95)
	sm.sky_horizon_color = Color(0.75, 0.88, 1.0)
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	add_child(sun)
	track = FarmTrack.new()
	add_child(track)
	cam = Camera3D.new()
	cam.far = 900.0
	cam.near = 0.4
	cam.fov = 70.0
	add_child(cam)
	cam.make_current()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--hide="):
			for pre in a.get_slice("=", 1).split(","):
				for c in track.get_children():
					if String(c.name).begins_with(pre):
						c.visible = false
		if a.begins_with("--shots="):
			for f in a.get_slice("=", 1).split(","):
				shots.append(f)
	

func _process(_delta: float) -> void:
	if idx >= shots.size():
		get_tree().quit()
		return
	wait += 1
	if wait < 6:
		return
	var spec: String = shots[idx]
	var n := track.centerline.size()
	if spec.begins_with("top"):
		cam.global_position = Vector3(70, 700, -150)
		cam.look_at(Vector3(70, 0, -150.01), Vector3.FORWARD)
		cam.fov = 60.0
	elif spec.begins_with("field"):
		var fld: MeshInstance3D = track.get_node("Field" + spec.substr(5))
		var c := fld.get_aabb().get_center()
		cam.global_position = c + Vector3(12, 5, 12)
		cam.look_at(c)
	elif spec.begins_with("side"):
		var f2 := float(spec.substr(4))
		var i2 := int(f2 * float(n)) % n
		var p2 := track.centerline[i2]
		var r2 := track.tangent_at(i2).cross(Vector3.UP).normalized()
		cam.global_position = p2 + r2 * 38.0 + Vector3.UP * 3.0
		cam.look_at(p2 + Vector3.UP * 1.0)
		cam.fov = 75.0
	elif spec.begins_with("obl"):
		var f3 := float(spec.substr(3))
		var i3 := int(f3 * float(n)) % n
		var p3 := track.centerline[i3]
		var r3 := track.tangent_at(i3).cross(Vector3.UP).normalized()
		cam.global_position = p3 + r3 * 90.0 + Vector3.UP * 35.0
		cam.look_at(p3)
		cam.fov = 65.0
	elif spec.begins_with("at"):
		var q := spec.substr(2).split("_")
		var tp := Vector3(float(q[0]), float(q[1]), float(q[2]))
		cam.global_position = tp + Vector3(30, 18, 30)
		cam.look_at(tp)
	else:
		var f := float(spec)
		var i := int(f * float(n)) % n
		var back := 1.0 if not spec.contains("a") else 1.0
		var p := track.centerline[i]
		var t := track.tangent_at(i)
		cam.global_position = p - t * 14.0 + Vector3.UP * 5.0
		cam.look_at(p + t * 30.0 + Vector3.UP * 1.0)
		cam.fov = 75.0
	if wait < 14:
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png("/tmp/w/shot_%d.png" % idx)
	print("[shot] ", idx, " ", spec, " ", cam.global_position)
	idx += 1
	wait = 0
	return
