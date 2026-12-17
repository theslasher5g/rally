class_name FarmTrack
extends Node3D
## "Matschige Farm": the first real track, built from a Catmull-Rom spline (see `TrackSpline`).
## Gravel road, grass fields and two mud passages (mud, grass, gravel), fences along the road,
## a barn and silo, physical hay bales / barrels / crates and a hay-bale shortcut across the
## sharpest bend. The weather twist is a separate component (`WeatherTwist`) that this track only
## feeds with wet materials and puddles.

const HALF_WIDTH := 8.0
const ROAD_Y := 0.02
const SCALE := 1.25
const SEGMENT_SPACING := 10.0
const WALL_HEIGHT := 1.4
const FENCE_SPACING := 3.0
const SHORTCUT_SEGMENTS := 9           # length of the bend that the shortcut cuts off
const SHORTCUT_WIDTH := 6.5
const TEX_DIR := "res://assets/tracks/farm/"
## Control points (x, z) before SCALE. The loop is about 1.2 km long.
const CONTROL: Array[Vector2] = [
	Vector2(0, 0), Vector2(70, -4), Vector2(140, -25), Vector2(195, -80), Vector2(190, -150),
	Vector2(135, -195), Vector2(70, -175), Vector2(30, -125), Vector2(-30, -105), Vector2(-95, -125),
	Vector2(-155, -95), Vector2(-165, -30), Vector2(-115, 15), Vector2(-55, 20),
]
## Mud passages as fractions of the lap, everything else is gravel.
const MUD_RANGES: Array[Vector2] = [Vector2(0.27, 0.35), Vector2(0.68, 0.75)]

var centerline := PackedVector3Array()
var half_width := HALF_WIDTH
var materials: Array[StandardMaterial3D] = []
var puddles: Array[Dictionary] = []
var shortcut_from := 0
var shortcut_to := 0
var shortcut_side := -1.0           # -1 = left of the driving direction
var props: Array[DestructibleProp] = []

var _fence_mesh: Mesh
var _tex_cache: Dictionary = {}


func _ready() -> void:
	build()


## World transform on the start line (segment 0, facing along the track).
func start_transform(lane_offset := 0.0) -> Transform3D:
	var t := tangent_at(0)
	var right := t.cross(Vector3.UP).normalized()
	return Transform3D(Basis.looking_at(t, Vector3.UP), centerline[0] + right * lane_offset + Vector3.UP)


func tangent_at(index: int) -> Vector3:
	var n := centerline.size()
	return (centerline[(index + 1) % n] - centerline[posmod(index, n)]).normalized()


func segment_count() -> int:
	return centerline.size()


## Surface of a road segment.
func surface_for_segment(index: int) -> StringName:
	var f := float(posmod(index, centerline.size())) / float(centerline.size())
	for r in MUD_RANGES:
		if f >= r.x and f < r.y:
			return &"mud"
	return &"gravel"


## Control points in world space.
static func control_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for c in CONTROL:
		pts.append(Vector3(c.x, 0.0, c.y) * SCALE)
	return pts


static func make_centerline() -> PackedVector3Array:
	return TrackSpline.build_centerline(control_points(), SEGMENT_SPACING)


## Segment where the shortcut starts: the tightest stretch of road (most turning in a window).
static func find_shortcut_start(poly: PackedVector3Array) -> int:
	var best := 0
	var best_turn := 0.0
	for i in poly.size():
		var t := absf(TrackSpline.turning(poly, i, SHORTCUT_SEGMENTS))
		if t > best_turn:
			best_turn = t
			best = i
	return best


func build() -> void:
	for c in get_children():
		c.queue_free()
	materials.clear()
	puddles.clear()
	props.clear()
	centerline = make_centerline()
	shortcut_from = find_shortcut_start(centerline)
	shortcut_to = shortcut_from + SHORTCUT_SEGMENTS
	var turn := TrackSpline.turning(centerline, shortcut_from, SHORTCUT_SEGMENTS)
	shortcut_side = -1.0 if turn > 0.0 else 1.0       # inside of the bend
	_load_fence_mesh()
	_build_ground()
	_build_road()
	_build_shortcut()
	_build_fences()
	_build_puddles()
	_build_scenery()
	_build_props()
	add_child(TrackProps.build(&"farm", centerline, half_width, 0xFA2A, false, _in_shortcut_gap))


# --- Geometry ------------------------------------------------------------------------------

func _edge(index: int, side: float) -> Vector3:
	var n := centerline.size()
	var i := posmod(index, n)
	var t := tangent_at(i)
	var avg := (t + tangent_at(i - 1)).normalized()
	var right := avg.cross(Vector3.UP).normalized()
	return centerline[i] + right * half_width * side + Vector3.UP * ROAD_Y


func _tex(file: String, color: Color) -> Texture2D:
	if not _tex_cache.has(file):
		_tex_cache[file] = AssetLoader.load_texture(TEX_DIR + file, Vector2i(64, 64), color)
	return _tex_cache[file]


func _surface_material(surface_id: StringName) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	match surface_id:
		&"mud":
			m.albedo_texture = _tex("farm_ground_wet.png", Color(0.35, 0.22, 0.12))
		&"grass":
			m.albedo_texture = _tex("farm_ground_main.png", Color(0.3, 0.5, 0.2))
		_:
			m.albedo_texture = _tex("farm_ground_secondary.png", Color(0.55, 0.47, 0.36))
	materials.append(m)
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
	body.set_meta(&"surface_id", &"grass")
	var box := BoxShape3D.new()
	box.size = Vector3(900, 1.0, 700)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -0.55, -120)
	body.add_child(cs)
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 700)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(0, -0.05, -120)
	var mat := _surface_material(&"grass")
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.08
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
		var v0 := float(i) * SEGMENT_SPACING / 6.0
		var v1 := float(i + 1) * SEGMENT_SPACING / 6.0
		_quad_uv(st, _edge(i, -1.0), _edge(i, 1.0), _edge(i + 1, -1.0), _edge(i + 1, 1.0), v0, v1)
	var mesh := st.commit()
	_static_body(mesh, _surface_material(surface_id), surface_id, "Road_%s_%d" % [surface_id, from_seg])


func _quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, v0: float, v1: float) -> void:
	# a-b is one edge, c-d the opposite one; triangles (a,c,b) and (b,c,d).
	var uvs := [Vector2(0, v0), Vector2(0, v1), Vector2(2, v0), Vector2(2, v0), Vector2(0, v1), Vector2(2, v1)]
	var verts := [a, c, b, b, c, d]
	for k in 6:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[k])
		st.add_vertex(verts[k])


## A mud lane through the inside of the sharpest bend. Karts cut across the grass-free chord.
func _build_shortcut() -> void:
	var a := _edge(shortcut_from, shortcut_side * 0.55) + Vector3.UP * 0.01
	var b := _edge(shortcut_to, shortcut_side * 0.55) + Vector3.UP * 0.01
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized() * SHORTCUT_WIDTH * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var len := a.distance_to(b)
	_quad_uv(st, a - side, a + side, b - side, b + side, 0.0, len / 6.0)
	_static_body(st.commit(), _surface_material(&"mud"), &"mud", "Shortcut")


# --- Fences --------------------------------------------------------------------------------

func _load_fence_mesh() -> void:
	var path := DestructibleProp.model_path(DestructibleProp.Kind.FENCE, false)
	var node := AssetLoader.instantiate_model(path, Vector3(3.0, 1.3, 0.25))
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		_fence_mesh = (mi as MeshInstance3D).mesh
		break
	node.queue_free()


## Invisible collision wall plus a row of fence segments (one MultiMesh) on both road edges.
## The inside of the shortcut bend stays open.
func _build_fences() -> void:
	var n := centerline.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var transforms: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		for i in n:
			if _in_shortcut_gap(i, side):
				continue
			var a := _edge(i, side * 1.08)
			var b := _edge(i + 1, side * 1.08)
			var normal := (b - a).cross(Vector3.UP).normalized() * -side
			var verts := [a, a + Vector3.UP * WALL_HEIGHT, b, b, a + Vector3.UP * WALL_HEIGHT, b + Vector3.UP * WALL_HEIGHT]
			for v in verts:
				st.set_normal(normal)
				st.add_vertex(v)
			var seg_len := a.distance_to(b)
			var count := maxi(1, roundi(seg_len / FENCE_SPACING))
			for k in count:
				var p := a.lerp(b, (float(k) + 0.5) / float(count))
				var basis := Basis.looking_at((b - a).normalized(), Vector3.UP)
				basis = basis.rotated(Vector3.UP, PI * 0.5)   # fence model is 3 m wide along X
				transforms.append(Transform3D(basis, p - Vector3.UP * ROAD_Y))
	var body := StaticBody3D.new()
	body.name = "Fences"
	body.collision_layer = 1
	body.set_meta(&"surface_id", &"gravel")
	var cs := CollisionShape3D.new()
	var shape := st.commit().create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	if _fence_mesh != null and not transforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _fence_mesh
		mm.instance_count = transforms.size()
		for k in transforms.size():
			mm.set_instance_transform(k, transforms[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "FenceRow"
		mmi.multimesh = mm
		add_child(mmi)


func _in_shortcut_gap(i: int, side: float) -> bool:
	if side != shortcut_side:
		return false
	var n := centerline.size()
	var rel := posmod(i - shortcut_from + 1, n)
	return rel <= SHORTCUT_SEGMENTS + 1


# --- Puddles -------------------------------------------------------------------------------

## Puddles sit on the road; they are only solid (water surface) and visible when it is wet.
func _build_puddles() -> void:
	var n := centerline.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var spots := [0.08, 0.18, 0.31, 0.45, 0.58, 0.72, 0.83, 0.93]
	for f: float in spots:
		var seg := int(f * n)
		if surface_for_segment(seg) == &"mud":
			continue
		var lateral := rng.randf_range(-4.5, 4.5)
		var right := tangent_at(seg).cross(Vector3.UP).normalized()
		var pos := centerline[seg] + right * lateral + Vector3.UP * (ROAD_Y + 0.02)
		var radius := rng.randf_range(2.2, 3.4)
		var body := StaticBody3D.new()
		body.name = "Puddle%d" % puddles.size()
		body.set_meta(&"surface_id", &"water")
		body.position = pos
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = radius
		cyl.height = 0.08
		cs.shape = cyl
		body.add_child(cs)
		var mesh := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.02
		cm.radial_segments = 20
		mesh.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.26, 0.2, 0.8)
		mat.roughness = 0.05
		mat.metallic_specular = 1.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = mat
		body.add_child(mesh)
		add_child(body)
		puddles.append({"body": body, "mesh": mesh})


# --- Scenery and props ---------------------------------------------------------------------

func _build_scenery() -> void:
	# Placeholder boxes until prop_farm_barn / prop_farm_silo (see docs/ASSET_REQUESTS.md) arrive.
	_add_building("prop_farm_barn", Vector3(-40, 0, -60) * SCALE, 20.0, Vector3(16, 9, 22))
	_add_building("prop_farm_silo", Vector3(-20, 0, -45) * SCALE, 0.0, Vector3(5, 14, 5))
	_add_building("prop_farm_tractor", Vector3(95, 0, -90) * SCALE, -35.0, Vector3(2.4, 2.6, 4.0))


func _add_building(model: String, pos: Vector3, yaw_deg: float, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = model.capitalize().replace(" ", "")
	body.collision_layer = 1
	body.set_meta(&"surface_id", &"gravel")
	body.position = pos
	body.rotation_degrees.y = yaw_deg
	var node := AssetLoader.instantiate_model("%s%s.glb" % [TEX_DIR, model], size)
	body.add_child(node)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position.y = size.y * 0.5
	body.add_child(cs)
	add_child(body)


func _add_prop(kind: DestructibleProp.Kind, pos: Vector3, yaw: float) -> void:
	var p := DestructibleProp.make(kind, Transform3D(Basis(Vector3.UP, yaw), pos))
	add_child(p)
	props.append(p)


## Road-side clusters plus the hay-bale gate that blocks the shortcut entrance.
func _build_props() -> void:
	var n := centerline.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	# Shortcut gate: three hay bales and a fence in the entrance, break them with speed.
	var gate_center := (_edge(shortcut_from, shortcut_side * 0.55) + _edge(shortcut_from + 1, shortcut_side * 0.55)) * 0.5
	var gate_dir := tangent_at(shortcut_from)
	var gate_right := gate_dir.cross(Vector3.UP).normalized()
	for k in [-1.8, 0.0, 1.8]:
		_add_prop(DestructibleProp.Kind.HAY_BALE, gate_center + gate_right * k + Vector3.UP * 0.7, rng.randf() * TAU)
	_add_prop(DestructibleProp.Kind.FENCE, gate_center + gate_dir * 2.5 + Vector3.UP * 0.05, atan2(-gate_dir.x, -gate_dir.z) + PI * 0.5)
	# Clusters at the road edges, away from the racing line.
	var kinds := [DestructibleProp.Kind.BARREL, DestructibleProp.Kind.CRATE, DestructibleProp.Kind.HAY_BALE]
	for c in 14:
		var seg := int((float(c) + 0.5) / 14.0 * n)
		if absi(seg - shortcut_from) < SHORTCUT_SEGMENTS + 3:
			continue
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var right := tangent_at(seg).cross(Vector3.UP).normalized()
		var base := centerline[seg] + right * side * (half_width - 1.6)
		var kind: DestructibleProp.Kind = kinds[c % kinds.size()]
		var amount := 3 if kind != DestructibleProp.Kind.HAY_BALE else 2
		for k in amount:
			var off := tangent_at(seg) * (float(k) * 1.4) + right * rng.randf_range(-0.4, 0.4)
			_add_prop(kind, base + off + Vector3.UP * 0.6, rng.randf() * TAU)
	# A stack of crates on top of each other near the start for fun.
	var start_right := tangent_at(0).cross(Vector3.UP).normalized()
	for level in 3:
		_add_prop(DestructibleProp.Kind.CRATE, centerline[3] + start_right * (half_width - 1.4) + Vector3.UP * (0.55 + level * 1.0), 0.0)
