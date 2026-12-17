class_name RallyTrack
extends Node3D
## Generic graybox track for the M5 tracks, built from a `TrackDefs` def (see there). Road
## stretches per surface, ground, collision walls, MultiMesh scenery, lamps at night and an
## optional shortcut with a gate that a twist can open and close. No textures needed: colours
## come from the surface table until the real assets arrive (see docs/ASSET_REQUESTS.md).

const HALF_WIDTH := 8.0
const ROAD_Y := 0.02
const SEGMENT_SPACING := 10.0
const WALL_HEIGHT := 1.6
const SHORTCUT_SEGMENTS := 9
const SHORTCUT_WIDTH := 6.5
const GROUND_SIZE := 1500.0
const LAMP_EVERY := 6                  # segments between two lamps
const SCENERY_EVERY := 2               # segments between two scenery spots (per side)

var track_id: StringName = &"volcano"
var def: Dictionary = {}
var centerline := PackedVector3Array()
var half_width := HALF_WIDTH
var shortcut_from := 0
var shortcut_to := 0
var shortcut_side := -1.0
var shortcut_gate: StaticBody3D
var _gate_mesh: MeshInstance3D


func _init(id: StringName = &"volcano") -> void:
	track_id = id


## Road half width of a track id without building it (the race path needs it before `_ready`).
func half_width_for(id: StringName) -> float:
	return TrackDefs.resolve(id).get("half_width", HALF_WIDTH)


func _ready() -> void:
	build()


func start_transform(lane_offset := 0.0) -> Transform3D:
	var t := tangent_at(0)
	var right := t.cross(Vector3.UP).normalized()
	return Transform3D(Basis.looking_at(t, Vector3.UP), centerline[0] + right * lane_offset + Vector3.UP)


func tangent_at(index: int) -> Vector3:
	var n := centerline.size()
	return (centerline[(index + 1) % n] - centerline[posmod(index, n)]).normalized()


func segment_count() -> int:
	return centerline.size()


## Road point at a lap fraction (0..1) and a lateral offset in metres (+ = right of travel).
func point_at(frac: float, lateral := 0.0) -> Vector3:
	var i := posmod(roundi(frac * float(centerline.size())), centerline.size())
	var right := tangent_at(i).cross(Vector3.UP).normalized()
	return centerline[i] + right * lateral


func dir_at(frac: float) -> Vector3:
	return tangent_at(posmod(roundi(frac * float(centerline.size())), centerline.size()))


func surface_for_segment(index: int) -> StringName:
	var f := float(posmod(index, centerline.size())) / float(centerline.size())
	for r: Array in def["ranges"]:
		if f >= float(r[0]) and f < float(r[1]):
			return r[2]
	return def["road"]


## Opens or closes the shortcut (no-op on tracks without one).
func set_shortcut_open(open: bool) -> void:
	if shortcut_gate == null:
		return
	for c in shortcut_gate.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", open)
	shortcut_gate.visible = not open


func build() -> void:
	for c in get_children():
		c.queue_free()
	shortcut_gate = null
	def = TrackDefs.resolve(track_id)
	half_width = def.get("half_width", HALF_WIDTH)
	centerline = TrackSpline.build_centerline(TrackDefs.control_points(def), SEGMENT_SPACING)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(track_id))
	_build_ground()
	_build_road()
	if def["shortcut"] != &"":
		_build_shortcut()
	_build_walls()
	_build_scenery(rng)
	add_child(TrackProps.build(track_id, centerline, half_width, hash(String(track_id)) ^ 0x5CA77E4, true, _in_shortcut_gap))
	if TrackDefs.TOD[def["tod"]]["lamps"] or def["lamps"]:
		_build_lamps()
	if def.get("towers", false) and def["tod"] == &"night":
		_build_floodlights()


# --- Geometry ------------------------------------------------------------------------------

func _edge(index: int, side: float) -> Vector3:
	var n := centerline.size()
	var i := posmod(index, n)
	var avg := (tangent_at(i) + tangent_at(i - 1)).normalized()
	var right := avg.cross(Vector3.UP).normalized()
	return centerline[i] + right * half_width * side + Vector3.UP * ROAD_Y


func _material(color: Color, roughness := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _static_body(mesh: Mesh, material: Material, surface_id: StringName, node_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.set_meta(&"surface_id", surface_id)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 1
	body.set_meta(&"surface_id", def["base"])
	var box := BoxShape3D.new()
	box.size = Vector3(GROUND_SIZE, 1.0, GROUND_SIZE)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -0.55, 0)
	body.add_child(cs)
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(0, -0.05, 0)
	var mat := _material(TrackDefs.surface_color(def["base"]))
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)


func _build_road() -> void:
	var n := centerline.size()
	var start := 0
	var current := surface_for_segment(0)
	for i in range(1, n + 1):
		var s := surface_for_segment(i % n)
		if s != current or i == n:
			_build_stretch(start, i, current)
			start = i
			current = s


func _build_stretch(from_seg: int, to_seg: int, surface_id: StringName) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(from_seg, to_seg):
		_quad(st, _edge(i, -1.0), _edge(i, 1.0), _edge(i + 1, -1.0), _edge(i + 1, 1.0))
	_static_body(st.commit(), _material(TrackDefs.surface_color(surface_id)), surface_id,
			"Road_%s_%d" % [surface_id, from_seg])


## a-b is one edge, c-d the opposite one; triangles (a,c,b) and (b,c,d).
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, c, b, b, c, d]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)


## Inside of the sharpest bend: a lane that cuts the corner, closed by a gate when needed.
func _build_shortcut() -> void:
	var best := 0
	var best_turn := 0.0
	for i in centerline.size():
		var t := absf(TrackSpline.turning(centerline, i, SHORTCUT_SEGMENTS))
		if t > best_turn:
			best_turn = t
			best = i
	shortcut_from = best
	shortcut_to = best + SHORTCUT_SEGMENTS
	shortcut_side = -1.0 if TrackSpline.turning(centerline, best, SHORTCUT_SEGMENTS) > 0.0 else 1.0
	var a := _edge(shortcut_from, shortcut_side * 0.55) + Vector3.UP * 0.01
	var b := _edge(shortcut_to, shortcut_side * 0.55) + Vector3.UP * 0.01
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized() * SHORTCUT_WIDTH * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, a - side, a + side, b - side, b + side)
	var sid: StringName = def["shortcut"]
	_static_body(st.commit(), _material(TrackDefs.surface_color(sid)), sid, "Shortcut")
	# Gate in the middle of the lane (off the road): water / tide that blocks the shortcut.
	var mid := a.lerp(b, 0.5)
	var gate := StaticBody3D.new()
	gate.name = "ShortcutGate"
	gate.collision_layer = 1
	gate.set_meta(&"surface_id", &"water")
	var box := BoxMesh.new()
	box.size = Vector3(SHORTCUT_WIDTH + 2.0, 1.4, 1.5)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _material(Color(0.2, 0.5, 0.8, 1.0))
	gate.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	gate.add_child(cs)
	gate.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), mid + Vector3.UP * 0.7)
	add_child(gate)
	shortcut_gate = gate
	_gate_mesh = mi


func _in_shortcut_gap(i: int, side: float) -> bool:
	if def["shortcut"] == &"" or side != shortcut_side:
		return false
	return posmod(i - shortcut_from + 1, centerline.size()) <= SHORTCUT_SEGMENTS + 1


## One continuous wall (visible and solid) on both road edges; the shortcut bend stays open.
func _build_walls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := centerline.size()
	for side: float in [-1.0, 1.0]:
		for i in n:
			if _in_shortcut_gap(i, side):
				continue
			var a := _edge(i, side * 1.08)
			var b := _edge(i + 1, side * 1.08)
			var normal := (b - a).cross(Vector3.UP).normalized() * -side
			var up := Vector3.UP * WALL_HEIGHT
			for v: Vector3 in [a, a + up, b, b, a + up, b + up]:
				st.set_normal(normal)
				st.add_vertex(v)
	_static_body(st.commit(), _material(def["wall"], 0.8), &"gravel", "Walls")


# --- Scenery -------------------------------------------------------------------------------

## Decorative MultiMesh props on both sides (no collision), deterministic from the track id.
func _build_scenery(rng: RandomNumberGenerator) -> void:
	var kind: StringName = def["scenery"]
	var mesh: Mesh
	var size := Vector3.ONE
	var colors: Array[Color] = []
	match kind:
		&"trees":
			var c := CylinderMesh.new()
			c.top_radius = 0.1
			c.bottom_radius = 2.2
			c.height = 9.0
			mesh = c
			colors = [Color(0.15, 0.40, 0.18), Color(0.12, 0.30, 0.15), Color(0.25, 0.45, 0.2)]
			if def["base"] == &"snow":
				colors = [Color(0.85, 0.92, 0.95), Color(0.25, 0.4, 0.35)]
		&"rocks":
			var s := SphereMesh.new()
			s.radius = 3.0
			s.height = 4.5
			mesh = s
			colors = [Color(0.4, 0.38, 0.36), Color(0.5, 0.35, 0.28), Color(0.3, 0.3, 0.32)]
			size = Vector3(1.5, 1.2, 1.2)
		&"cacti":
			var c := CylinderMesh.new()
			c.top_radius = 0.8
			c.bottom_radius = 1.2
			c.height = 7.0
			mesh = c
			colors = [Color(0.45, 0.5, 0.25), Color(0.5, 0.4, 0.2)]
		&"containers":
			var b := BoxMesh.new()
			b.size = Vector3(6.0, 2.6, 2.4)
			mesh = b
			colors = [Color(0.8, 0.25, 0.2), Color(0.2, 0.4, 0.75), Color(0.85, 0.65, 0.15)]
		_:
			var b := BoxMesh.new()
			b.size = Vector3(10.0, 12.0, 10.0)
			mesh = b
			colors = [Color(0.85, 0.75, 0.6), Color(0.75, 0.5, 0.4), Color(0.9, 0.88, 0.8), Color(0.6, 0.65, 0.7)]
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var n := centerline.size()
	for i in range(0, n, SCENERY_EVERY):
		for side: float in [-1.0, 1.0]:
			if _in_shortcut_gap(i, side) and kind != &"cacti":
				continue
			var dist := half_width + 8.0 + rng.randf() * 22.0
			var pos := _edge(i, 0.0) + _edge_right(i) * side * dist
			pos.y = 0.0
			var sc := size * (0.7 + rng.randf() * 0.9)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(sc)
			if kind == &"trees" or kind == &"cacti":
				pos.y = float(mesh.get_aabb().size.y) * 0.5 * sc.y
			elif kind == &"rocks":
				pos.y = 0.5
			elif kind == &"buildings":
				pos.y = 6.0 * sc.y
			else:
				pos.y = 1.3
			xf.append(Transform3D(basis, pos))
			cols.append(colors[rng.randi() % colors.size()])
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k])
		mm.set_instance_color(k, cols[k])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Scenery"
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)


func _edge_right(i: int) -> Vector3:
	var n := centerline.size()
	var avg := (tangent_at(posmod(i, n)) + tangent_at(posmod(i - 1, n))).normalized()
	return avg.cross(Vector3.UP).normalized()


## Street lamps along the road for night tracks: emissive post plus a short-range light.
func _build_lamps() -> void:
	var n := centerline.size()
	var count := 0
	for i in range(0, n, LAMP_EVERY):
		var side := 1.0 if (i / LAMP_EVERY) % 2 == 0 else -1.0
		var pos := _edge(i, side * 1.25)
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = 0.18
		cm.height = 6.0
		post.mesh = cm
		post.position = pos + Vector3.UP * 3.0
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.2, 0.2, 0.22)
		post.material_override = pm
		add_child(post)
		var lamp := OmniLight3D.new()
		lamp.position = pos + Vector3.UP * 6.2
		lamp.light_color = Color(1.0, 0.85, 0.6)
		lamp.light_energy = 2.2
		lamp.omni_range = 26.0
		add_child(lamp)
		count += 1


## Floodlight towers (quarry at night): a few tall emissive towers with wide lights.
func _build_floodlights() -> void:
	var n := centerline.size()
	for k in 6:
		var i := int(float(k) / 6.0 * float(n))
		var pos := _edge(i, 0.0) + _edge_right(i) * (half_width + 14.0)
		pos.y = 0.0
		var tower := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.0, 16.0, 1.0)
		tower.mesh = bm
		tower.position = pos + Vector3.UP * 8.0
		add_child(tower)
		var lamp := OmniLight3D.new()
		lamp.position = pos + Vector3.UP * 16.0
		lamp.light_color = Color(1.0, 0.97, 0.85)
		lamp.light_energy = 6.0
		lamp.omni_range = 70.0
		add_child(lamp)
