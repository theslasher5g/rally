class_name FarmTrack
extends Node3D
## "Matschige Farm" (M6 redesign): a ~1.9 km loop built from a Catmull-Rom spline (see `TrackSpline`).
## Layout: long start straight with a ford, wide sweeper, a tight snail-shaped hairpin complex,
## esses through a corn belt and a fast left-hand loop around the farmyard. Gravel lane with ruts
## and a grass hump, three mud passages, a meadow shortcut behind a hay-bale gate, fences / hedges,
## patchwork fields, tree avenue and groves, farmyard (barn, silos, windmill...), pond, hills and a
## start gantry. Everything is seeded (identical on host and clients). The weather twist is a
## separate component (`WeatherTwist`) that this track only feeds with wet materials and puddles.

const HALF_WIDTH := 8.0
const ROAD_Y := 0.02
const SCALE := 1.25
const SEGMENT_SPACING := 10.0
const WALL_HEIGHT := 1.4
const FENCE_SPACING := 3.0
const SHORTCUT_FRAC := 0.5158          # where the meadow shortcut starts (fraction of the lap)
const SHORTCUT_SEGMENTS := 12          # length of the bend that the shortcut cuts off
const SHORTCUT_WIDTH := 7.0
const FORD_FRAC := 0.075
const FORD_LENGTH := 12.0
const TEX_DIR := "res://assets/tracks/farm/"
const WORLD_CENTER := Vector3(70.0, 0.0, -150.0)
## Control points (x, z) before SCALE.
const CONTROL: Array[Vector2] = [
	Vector2(0, 0), Vector2(100, 0), Vector2(190, -8), Vector2(262, -48), Vector2(288, -120),
	Vector2(268, -195), Vector2(215, -245), Vector2(145, -252), Vector2(95, -218), Vector2(105, -160),
	Vector2(170, -135), Vector2(205, -92), Vector2(165, -55), Vector2(100, -62), Vector2(55, -105),
	Vector2(8, -98), Vector2(-42, -128), Vector2(-102, -150), Vector2(-162, -120), Vector2(-178, -60),
	Vector2(-132, -15), Vector2(-65, 8),
]
## Mud passages as fractions of the lap, everything else is gravel.
const MUD_RANGES: Array[Vector2] = [Vector2(0.21, 0.27), Vector2(0.70, 0.76), Vector2(0.90, 0.95)]
## Patchwork fields: stripe colours A/B and whether tall corn grows on them.
const FIELD_TYPES: Array[Dictionary] = [
	{"a": Color(0.78, 0.66, 0.18), "b": Color(0.66, 0.54, 0.12), "corn": true},
	{"a": Color(0.88, 0.74, 0.30), "b": Color(0.76, 0.62, 0.20), "corn": false},
	{"a": Color(0.42, 0.27, 0.15), "b": Color(0.33, 0.20, 0.11), "corn": false},
	{"a": Color(0.38, 0.66, 0.22), "b": Color(0.28, 0.52, 0.16), "corn": false},
	{"a": Color(0.78, 0.66, 0.18), "b": Color(0.66, 0.54, 0.12), "corn": true},
	{"a": Color(0.60, 0.42, 0.76), "b": Color(0.48, 0.32, 0.64), "corn": false},
	{"a": Color(0.98, 0.82, 0.16), "b": Color(0.86, 0.66, 0.10), "corn": false},
]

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
var _placed: Array[Vector3] = []    # reserved circles (x, radius, z) so scenery never overlaps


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


## Segment where the shortcut starts: a fixed place in the snail-shaped hairpin complex.
static func find_shortcut_start(poly: PackedVector3Array) -> int:
	return roundi(SHORTCUT_FRAC * float(poly.size()))


func build() -> void:
	for c in get_children():
		c.queue_free()
	materials.clear()
	puddles.clear()
	props.clear()
	_placed.clear()
	centerline = make_centerline()
	shortcut_from = find_shortcut_start(centerline)
	shortcut_to = shortcut_from + SHORTCUT_SEGMENTS
	var turn := TrackSpline.turning(centerline, shortcut_from, SHORTCUT_SEGMENTS)
	shortcut_side = -1.0 if turn > 0.0 else 1.0       # inside of the bend
	_load_fence_mesh()
	_reserve_shortcut()
	_build_ground()
	_build_road()
	_build_road_details()
	_build_shortcut()
	_build_fences()
	_build_ford()
	_build_puddles()
	_build_start_area()
	_build_farmyard()
	_build_pond()
	_build_fields()
	_build_trees()
	_build_hills()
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


func _flat_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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
	box.size = Vector3(1500, 1.0, 1300)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = WORLD_CENTER + Vector3(0, -0.55, 0)
	body.add_child(cs)
	var plane := PlaneMesh.new()
	plane.size = Vector2(1500, 1300)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = WORLD_CENTER + Vector3(0, -0.05, 0)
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


## Visual-only strips on the lane (no collision): dirt verges, wheel ruts, grass hump.
func _build_road_details() -> void:
	_ribbon(-1.38, -1.0, 0.006, Color(0.42, 0.35, 0.20, 0.9), false)
	_ribbon(1.0, 1.38, 0.006, Color(0.42, 0.35, 0.20, 0.9), false)
	_ribbon(-0.42, -0.2, 0.012, Color(0.26, 0.18, 0.11, 0.6), true)
	_ribbon(0.2, 0.42, 0.012, Color(0.26, 0.18, 0.11, 0.6), true)
	_ribbon(-0.07, 0.07, 0.016, Color(0.36, 0.55, 0.22, 1.0), true)


## A flat strip between two lateral positions (fractions of the half width) along the whole lap.
func _ribbon(l0: float, l1: float, dy: float, color: Color, skip_mud: bool) -> void:
	var n := centerline.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := Vector3.UP * dy
	for i in n:
		if skip_mud and surface_for_segment(i) == &"mud":
			continue
		var a := _edge(i, l0) + lift
		var b := _edge(i, l1) + lift
		var c := _edge(i + 1, l0) + lift
		var d := _edge(i + 1, l1) + lift
		for v: Vector3 in [a, c, b, b, c, d]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Ribbon"
	mi.mesh = st.commit()
	mi.material_override = _flat_material(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## A mown meadow lane through the inside of the hairpin complex. Karts cut across the chord.
func _build_shortcut() -> void:
	var a := _edge(shortcut_from, shortcut_side * 0.55) + Vector3.UP * 0.01
	var b := _edge(shortcut_to, shortcut_side * 0.55) + Vector3.UP * 0.01
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized() * SHORTCUT_WIDTH * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dist := a.distance_to(b)
	_quad_uv(st, a - side, a + side, b - side, b + side, 0.0, dist / 6.0)
	_static_body(st.commit(), _surface_material(&"grass"), &"grass", "Shortcut")
	# Two wheel ruts on the meadow lane.
	for s: float in [-0.22, 0.22]:
		var off := side * s * 2.0
		var rut := SurfaceTool.new()
		rut.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w := side.normalized() * 0.4
		var lift := Vector3.UP * 0.02
		for v: Vector3 in [a + off - w, b + off - w, a + off + w, a + off + w, b + off - w, b + off + w]:
			rut.set_normal(Vector3.UP)
			rut.add_vertex(v + lift)
		var mi := MeshInstance3D.new()
		mi.mesh = rut.commit()
		mi.material_override = _flat_material(Color(0.30, 0.22, 0.12, 0.6))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _reserve_shortcut() -> void:
	var a := centerline[shortcut_from % centerline.size()]
	var b := centerline[(shortcut_from + SHORTCUT_SEGMENTS) % centerline.size()]
	var mid := (a + b) * 0.5
	_reserve(mid.x, mid.z, a.distance_to(b) * 0.5 + 22.0)


# --- Fences and hedges ---------------------------------------------------------------------

func _load_fence_mesh() -> void:
	var path := DestructibleProp.model_path(DestructibleProp.Kind.FENCE, false)
	var node := AssetLoader.instantiate_model(path, Vector3(3.0, 1.3, 0.25))
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		_fence_mesh = (mi as MeshInstance3D).mesh
		break
	node.queue_free()


func _fence_visible(i: int) -> bool:
	var n := centerline.size()
	if i < 14 or i >= n - 8:
		return true
	return (i / 12) % 3 != 2


## Invisible collision wall on both road edges (the inside of the shortcut bend stays open), wooden
## fences on most stretches and bushy hedges on the others.
func _build_fences() -> void:
	var n := centerline.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var transforms: Array[Transform3D] = []
	var hedges: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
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
			if _fence_visible(i):
				var count := maxi(1, roundi(seg_len / FENCE_SPACING))
				for k in count:
					var p := a.lerp(b, (float(k) + 0.5) / float(count))
					var basis := Basis.looking_at((b - a).normalized(), Vector3.UP)
					basis = basis.rotated(Vector3.UP, PI * 0.5)   # fence model is 3 m wide along X
					transforms.append(Transform3D(basis, p - Vector3.UP * ROAD_Y))
			else:
				var hcount := maxi(1, roundi(seg_len / 2.2))
				for k in hcount:
					var p := a.lerp(b, (float(k) + 0.5) / float(hcount))
					var outward := (_edge(i, side * 1.0) - centerline[i]).normalized() * 0.8
					var sc := rng.randf_range(0.9, 1.5)
					var hb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.1), sc))
					hedges.append(Transform3D(hb, p + outward - Vector3.UP * (ROAD_Y - 0.55 * sc)))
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
	if not hedges.is_empty():
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 1.6
		sphere.radial_segments = 10
		sphere.rings = 5
		_colored_multimesh("Hedges", sphere, hedges, rng, [Color(0.22, 0.48, 0.16), Color(0.30, 0.58, 0.20), Color(0.18, 0.40, 0.14)])


func _in_shortcut_gap(i: int, side: float) -> bool:
	if side != shortcut_side:
		return false
	var n := centerline.size()
	var rel := posmod(i - shortcut_from + 1, n)
	return rel <= SHORTCUT_SEGMENTS + 1


## One MultiMesh of a plain mesh whose instances get random colours from `palette`.
func _colored_multimesh(node_name: String, mesh: PrimitiveMesh, xforms: Array[Transform3D],
		rng: RandomNumberGenerator, palette: Array) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for k in xforms.size():
		mm.set_instance_transform(k, xforms[k])
		mm.set_instance_color(k, palette[rng.randi() % palette.size()] as Color)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# --- Ford and puddles ----------------------------------------------------------------------

## A shallow stream across the start straight: slows the karts but washes them clean.
func _build_ford() -> void:
	var n := centerline.size()
	var seg := int(FORD_FRAC * float(n))
	var t := tangent_at(seg)
	var body := StaticBody3D.new()
	body.name = "Ford"
	body.collision_layer = 1
	body.set_meta(&"surface_id", &"water")
	body.transform = Transform3D(Basis.looking_at(t, Vector3.UP), centerline[seg] + Vector3.UP * (ROAD_Y + 0.03))
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half_width * 2.0, 0.08, FORD_LENGTH)
	cs.shape = box
	body.add_child(cs)
	var plane := PlaneMesh.new()
	plane.size = Vector2(half_width * 2.0, FORD_LENGTH)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position.y = 0.045
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.55, 0.80, 0.72)
	mat.roughness = 0.05
	mat.metallic_specular = 1.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	_reserve(centerline[seg].x, centerline[seg].z, 38.0)
	# Stream banks beside the road: a blue ribbon of water on both sides outside the fence.
	for side: float in [-1.0, 1.0]:
		var bank := MeshInstance3D.new()
		var bm := PlaneMesh.new()
		bm.size = Vector2(26.0, FORD_LENGTH * 0.8)
		bank.mesh = bm
		bank.material_override = mat
		bank.transform = Transform3D(Basis.looking_at(t, Vector3.UP), Vector3.ZERO)
		var right := t.cross(Vector3.UP).normalized()
		bank.position = centerline[seg] + right * side * (half_width + 14.0) + Vector3.UP * 0.01
		add_child(bank)


## Puddles sit on the road; they are only solid (water surface) and visible when it is wet.
func _build_puddles() -> void:
	var n := centerline.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var spots := [0.14, 0.18, 0.31, 0.45, 0.58, 0.64, 0.83, 0.97]
	for f: float in spots:
		var seg := int(f * n)
		if surface_for_segment(seg) == &"mud":
			continue
		if absf(f - FORD_FRAC) < 0.03:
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


# --- Placement helpers ---------------------------------------------------------------------

func _reserve(x: float, z: float, r: float) -> void:
	_placed.append(Vector3(x, r, z))


## True if a circle of radius `r` at (x, z) keeps clear of the road and of everything reserved.
func _spot_free(x: float, z: float, r: float) -> bool:
	var p := Vector2(x, z)
	var need := r + half_width + 6.0
	for c in centerline:
		if Vector2(c.x, c.z).distance_squared_to(p) < need * need:
			return false
	for q in _placed:
		var rr := q.y + r
		if Vector2(q.x, q.z).distance_squared_to(p) < rr * rr:
			return false
	return true


## Combined bounds of all meshes below `node` (in the node's own space).
static func _merged_aabb(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != node:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var bb := xf * mi.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


## Model scaled to `height` metres with its bottom on y = 0 (robust against any export scale).
func _model(file: String, height: float, fallback_size: Vector3) -> Node3D:
	var node := AssetLoader.instantiate_model(TEX_DIR + file, fallback_size)
	var bb := _merged_aabb(node)
	var root := Node3D.new()
	root.add_child(node)
	if bb.size.y > 0.01:
		var s := height / bb.size.y
		node.scale = Vector3.ONE * s
		node.position.y = -bb.position.y * s
	return root


## Static set piece with a box collider (footprint x/z, full height).
func _landmark(file: String, x: float, z: float, yaw_deg: float, height: float, footprint: Vector2,
		collide := true) -> void:
	var body := StaticBody3D.new()
	body.name = file.get_basename().capitalize().replace(" ", "")
	body.collision_layer = 1
	body.set_meta(&"surface_id", &"gravel")
	body.position = Vector3(x, 0.0, z)
	body.rotation_degrees.y = yaw_deg
	body.add_child(_model(file, height, Vector3(footprint.x, height, footprint.y)))
	if collide:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(footprint.x, height, footprint.y)
		cs.shape = box
		cs.position.y = height * 0.5
		body.add_child(cs)
	add_child(body)


## MultiMesh of a GLB, every instance normalised to `height` metres (times its own scale).
func _scatter_glb(file: String, xforms: Array[Transform3D], height: float) -> void:
	if xforms.is_empty():
		return
	var parts: Array = TrackProps._meshes_of(TEX_DIR + file)
	if parts.is_empty():
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.6
		cone.height = 6.0
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.5, 0.2)
		cone.material = mat
		parts = [{"mesh": cone, "xf": Transform3D(Basis.IDENTITY, Vector3(0, 3, 0))}]
	var bb := AABB()
	var first := true
	for part: Dictionary in parts:
		var b := (part["xf"] as Transform3D) * (part["mesh"] as Mesh).get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	var base := height / maxf(bb.size.y, 0.01)
	var norm := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * base), Vector3(0, -bb.position.y * base, 0))
	for part: Dictionary in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part["mesh"]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i] * norm * (part["xf"] as Transform3D))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Scatter_%s" % file.get_basename()
		mmi.multimesh = mm
		add_child(mmi)


func _xf(pos: Vector3, yaw: float, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos)


# --- Start area ----------------------------------------------------------------------------

func _checker_material(cols: int, rows: int) -> StandardMaterial3D:
	var img := Image.create(cols * 4, rows * 4, true, Image.FORMAT_RGBA8)
	for y in rows * 4:
		for x in cols * 4:
			img.set_pixel(x, y, Color.WHITE if ((x / 4 + y / 4) % 2 == 0) else Color(0.08, 0.08, 0.1))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Checkered finish line, a gantry with a banner and hay-bale grandstands on both sides.
func _build_start_area() -> void:
	var n := centerline.size()
	var line := MeshInstance3D.new()
	line.name = "FinishLine"
	var lp := PlaneMesh.new()
	lp.size = Vector2(half_width * 2.0, 2.4)
	line.mesh = lp
	var lm := _checker_material(16, 2)
	line.material_override = lm
	var t0 := tangent_at(0)
	line.transform = Transform3D(Basis.looking_at(t0, Vector3.UP), centerline[0] + Vector3.UP * (ROAD_Y + 0.025))
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)

	var gantry := Node3D.new()
	gantry.name = "StartGantry"
	var t := tangent_at(2)
	gantry.transform = Transform3D(Basis.looking_at(t, Vector3.UP), centerline[2])
	var span := half_width + 1.8
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.2, 0.15)
	red.roughness = 0.7
	for s: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.9, 8.0, 0.9)
		post.mesh = pm
		post.material_override = red
		post.position = Vector3(s * span, 4.0, 0.0)
		gantry.add_child(post)
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(span * 2.0 + 0.9, 1.6, 0.9)
	beam.mesh = bm
	var bmat := _checker_material(24, 2)
	bmat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	beam.material_override = bmat
	beam.position = Vector3(0.0, 7.4, 0.0)
	gantry.add_child(beam)
	var banner := MeshInstance3D.new()
	var bnm := BoxMesh.new()
	bnm.size = Vector3(span * 1.3, 1.9, 0.2)
	banner.mesh = bnm
	var bnmat := StandardMaterial3D.new()
	bnmat.albedo_color = Color(0.98, 0.78, 0.12)
	bnmat.roughness = 0.6
	banner.material_override = bnmat
	banner.position = Vector3(0.0, 9.3, 0.0)
	gantry.add_child(banner)
	for face: float in [0.0, PI]:
		var label := Label3D.new()
		label.text = "MUD RUSH"
		label.font_size = 96
		label.pixel_size = 0.016
		label.outline_size = 22
		label.modulate = Color(0.75, 0.12, 0.08)
		label.outline_modulate = Color(1, 1, 1)
		label.position = Vector3(0.0, 9.3, 0.0)
		label.rotation.y = face
		label.translate_object_local(Vector3(0, 0, 0.12))
		gantry.add_child(label)
	add_child(gantry)

	# Hay-bale grandstands: two stacked rows along both sides of the start straight.
	var bales: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		for seg in range(n - 5, n + 7):
			var i := seg % n
			var td := tangent_at(i)
			var right := td.cross(Vector3.UP).normalized()
			var yaw := td.signed_angle_to(Vector3.FORWARD, Vector3.UP)
			for row in 2:
				var lat := half_width + 3.6 + float(row) * 2.4
				for sub in 4:
					for level in (row + 1):
						var pos := centerline[i] + right * side * lat + td * float(sub) * 2.5
						pos.y = float(level) * 1.45
						bales.append(_xf(pos, yaw + float(level + sub), 1.0))
	_scatter_glb("prop_farm_hay_bale.glb", bales, 1.5)


# --- Farmyard, windmills ---------------------------------------------------------------------

func _build_farmyard() -> void:
	# Main farmyard inside the western loop.
	_landmark("prop_farm_barn.glb", -172.0, -98.0, 80.0, 9.0, Vector2(16, 22))
	_reserve(-172.0, -98.0, 16.0)
	_landmark("prop_farm_silo.glb", -150.0, -135.0, 0.0, 14.0, Vector2(5, 5))
	_landmark("prop_farm_silo.glb", -150.0, -118.0, 0.0, 13.0, Vector2(5, 5))
	_reserve(-150.0, -126.0, 14.0)
	_landmark("prop_farm_chicken_coop.glb", -150.0, -70.0, -20.0, 3.2, Vector2(3.5, 3.0))
	_landmark("prop_farm_tractor.glb", -118.0, -72.0, 35.0, 2.6, Vector2(2.4, 4.0))
	_landmark("prop_farm_hay_wagon.glb", -128.0, -98.0, -15.0, 2.6, Vector2(2.8, 5.0))
	_landmark("prop_farm_windmill.glb", -140.0, -48.0, 0.0, 17.0, Vector2(6, 6))
	_reserve(-130.0, -80.0, 50.0)
	_landmark("prop_farm_trough.glb", -135.0, -128.0, 10.0, 1.0, Vector2(3, 1), false)
	_landmark("prop_farm_haystack_pile.glb", -105.0, -118.0, 0.0, 3.0, Vector2(4, 4), false)
	_landmark("prop_farm_haystack_pile.glb", -98.0, -104.0, 40.0, 3.4, Vector2(4, 4), false)
	# Windmill on the hill in the snail.
	_landmark("prop_farm_windmill.glb", 205.0, -262.0, 25.0, 19.0, Vector2(6, 6))
	_reserve(205.0, -262.0, 14.0)
	# Tractor and hay wagon parked outside the sweeper, scarecrows and mailboxes by the lane.
	_landmark("prop_farm_tractor.glb", 395.0, -90.0, -35.0, 2.6, Vector2(2.4, 4.0))
	_landmark("prop_farm_hay_wagon.glb", 398.0, -80.0, 10.0, 2.6, Vector2(2.8, 5.0))
	_reserve(396.0, -85.0, 12.0)
	var mailboxes: Array[Transform3D] = []
	var n := centerline.size()
	for frac: float in [0.03, 0.16, 0.34, 0.62, 0.78, 0.92]:
		var i := int(frac * float(n))
		var right := tangent_at(i).cross(Vector3.UP).normalized()
		var pos := centerline[i] + right * (half_width + 2.6)
		pos.y = 0.0
		mailboxes.append(_xf(pos, tangent_at(i).signed_angle_to(Vector3.FORWARD, Vector3.UP) + PI * 0.5))
	_scatter_glb("prop_farm_mailbox.glb", mailboxes, 1.4)


# --- Fields ----------------------------------------------------------------------------------

func _stripe_material(a: Color, b: Color, w: float, d: float) -> StandardMaterial3D:
	var img := Image.create(16, 16, true, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var c := a if x < 8 else b
			img.set_pixel(x, y, c.darkened(0.05 * float((x * 7 + y * 13) % 5) / 4.0))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 1.0
	m.uv1_scale = Vector3(w / 4.0, d / 4.0, 1.0)
	return m


## Patchwork of striped fields beside the road and in the big open areas, plus corn walls.
func _build_fields() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xFA2B
	var n := centerline.size()
	var made := 0
	var tries := 0
	var corn: Array[Transform3D] = []
	var scarecrows: Array[Transform3D] = []
	while made < 16 and tries < 500:
		tries += 1
		var w := rng.randf_range(46.0, 96.0)
		var d := rng.randf_range(40.0, 80.0)
		var r := 0.5 * sqrt(w * w + d * d)
		var c: Vector3
		if tries % 3 != 0:
			var i := rng.randi() % n
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var right := tangent_at(i).cross(Vector3.UP).normalized()
			c = centerline[i] + right * side * (r + half_width + 7.0 + rng.randf() * 8.0)
		else:
			c = Vector3(rng.randf_range(-300.0, 420.0), 0.0, rng.randf_range(-400.0, 120.0))
		if not _spot_free(c.x, c.z, r):
			continue
		_reserve(c.x, c.z, r)
		var yaw := rng.randf() * PI
		var ftype: Dictionary = FIELD_TYPES[made % FIELD_TYPES.size()]
		var plane := PlaneMesh.new()
		plane.size = Vector2(w, d)
		var mi := MeshInstance3D.new()
		mi.name = "Field%d" % made
		mi.mesh = plane
		mi.material_override = _stripe_material(ftype["a"], ftype["b"], w, d)
		mi.position = Vector3(c.x, 0.0, c.z)
		mi.rotation.y = yaw
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var basis := Basis(Vector3.UP, yaw)
		if bool(ftype["corn"]):
			var u := -w * 0.5 + 3.0
			while u < w * 0.5 - 3.0:
				var v := -d * 0.5 + 3.0
				while v < d * 0.5 - 3.0:
					var local := Vector3(u + rng.randf_range(-0.5, 0.5), 1.3, v + rng.randf_range(-0.5, 0.5))
					var sc := rng.randf_range(0.85, 1.3)
					corn.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, sc, 1.0)), c + basis * local))
					v += 3.2
				u += 3.2
		elif rng.randf() < 0.6:
			scarecrows.append(_xf(c, rng.randf() * TAU))
		made += 1
	_scatter_glb("prop_farm_scarecrow.glb", scarecrows, 3.0)
	if not corn.is_empty():
		var stalk := CylinderMesh.new()
		stalk.top_radius = 0.1
		stalk.bottom_radius = 0.42
		stalk.height = 2.6
		stalk.radial_segments = 7
		stalk.rings = 1
		_colored_multimesh("Corn", stalk, corn, rng, [Color(0.86, 0.74, 0.20), Color(0.72, 0.68, 0.18), Color(0.55, 0.62, 0.18)])


# --- Trees -------------------------------------------------------------------------------------

func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xFA2C
	var n := centerline.size()
	var oaks: Array[Transform3D] = []
	var birches: Array[Transform3D] = []
	# Tree avenue on the fast approach to the finish line.
	var from_seg := int(0.80 * float(n))
	var to_seg := int(0.97 * float(n))
	var k := 0
	for i in range(from_seg, to_seg):
		var right := tangent_at(i).cross(Vector3.UP).normalized()
		for side: float in [-1.0, 1.0]:
			var pos := centerline[i] + right * side * (half_width + 4.5 + rng.randf_range(-0.6, 0.6))
			pos.y = 0.0
			var xf := _xf(pos, rng.randf() * TAU, rng.randf_range(0.9, 1.15))
			if (k + int(side)) % 2 == 0:
				oaks.append(xf)
			else:
				birches.append(xf)
		k += 1
	# Groves wherever there is room.
	var groves := 0
	var tries := 0
	while groves < 26 and tries < 400:
		tries += 1
		var c := Vector3(rng.randf_range(-300.0, 420.0), 0.0, rng.randf_range(-400.0, 120.0))
		if not _spot_free(c.x, c.z, 16.0):
			continue
		_reserve(c.x, c.z, 16.0)
		for _k in rng.randi_range(5, 9):
			var a := rng.randf() * TAU
			var dist := rng.randf_range(0.0, 13.0)
			var pos := c + Vector3(cos(a) * dist, 0.0, sin(a) * dist)
			var xf := _xf(pos, rng.randf() * TAU, rng.randf_range(0.8, 1.35))
			if rng.randf() < 0.65:
				oaks.append(xf)
			else:
				birches.append(xf)
		groves += 1
	_scatter_glb("prop_farm_tree_oak.glb", oaks, 9.0)
	_scatter_glb("prop_farm_tree_birch.glb", birches, 8.0)


# --- Pond, hills -------------------------------------------------------------------------------

func _build_pond() -> void:
	var c := Vector3(245.0, 0.0, -235.0)
	var r := 24.0
	_reserve(c.x, c.z, r + 6.0)
	var shore := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = r + 3.0
	sm.bottom_radius = r + 3.0
	sm.height = 0.02
	sm.radial_segments = 32
	shore.mesh = sm
	shore.material_override = _flat_material(Color(0.45, 0.38, 0.22))
	shore.position = c + Vector3.UP * 0.01
	add_child(shore)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = r
	wm.bottom_radius = r
	wm.height = 0.02
	wm.radial_segments = 32
	water.mesh = wm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.52, 0.78, 0.85)
	mat.roughness = 0.05
	mat.metallic_specular = 1.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.material_override = mat
	water.position = c + Vector3.UP * 0.04
	add_child(water)
	# Reeds around the shore.
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var reeds: Array[Transform3D] = []
	for k in 46:
		var a := rng.randf() * TAU
		var dist := r + rng.randf_range(0.5, 3.5)
		reeds.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, rng.randf_range(0.8, 1.4), 1.0)),
				c + Vector3(cos(a) * dist, 0.9, sin(a) * dist)))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.04
	stem.bottom_radius = 0.07
	stem.height = 1.8
	stem.radial_segments = 5
	stem.rings = 1
	_colored_multimesh("Reeds", stem, reeds, rng, [Color(0.30, 0.45, 0.16), Color(0.42, 0.34, 0.14)])
	# Pond landmarks: rocks.
	var rocks: Array[Transform3D] = []
	for k in 8:
		var a := rng.randf() * TAU
		rocks.append(_xf(c + Vector3(cos(a) * (r + 4.0), 0.0, sin(a) * (r + 4.0)), rng.randf() * TAU, rng.randf_range(0.8, 1.6)))
	_scatter_glb("prop_farm_rock_small.glb", rocks, 1.2)


## Rolling hills on the horizon (visual only).
func _build_hills() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 10
	var mats: Array[StandardMaterial3D] = []
	for col in [Color(0.36, 0.60, 0.24), Color(0.30, 0.52, 0.22), Color(0.46, 0.64, 0.26)]:
		mats.append(_flat_material(col))
	for k in 22:
		var a := TAU * float(k) / 22.0 + rng.randf_range(-0.1, 0.1)
		var ring := 470.0 + rng.randf_range(-20.0, 40.0)
		var rad := rng.randf_range(70.0, 120.0)
		var mi := MeshInstance3D.new()
		mi.name = "Hill%d" % k
		mi.mesh = sphere
		mi.material_override = mats[k % mats.size()]
		mi.position = WORLD_CENTER + Vector3(cos(a) * ring * 1.1, -rad * 0.45, sin(a) * ring * 0.95)
		mi.scale = Vector3(rad * 1.3, rad * 0.75, rad)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# --- Destructible props ------------------------------------------------------------------------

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
	# Clusters at the road edges, away from the racing line, shortcut, ford and start grid.
	var kinds := [DestructibleProp.Kind.BARREL, DestructibleProp.Kind.CRATE, DestructibleProp.Kind.HAY_BALE]
	var ford_seg := int(FORD_FRAC * float(n))
	var cluster_count := 22
	for c in cluster_count:
		var seg := int((float(c) + 0.5) / float(cluster_count) * float(n))
		if absi(seg - shortcut_from) < SHORTCUT_SEGMENTS + 3 or absi(seg - ford_seg) < 4 or seg < 6 or seg > n - 10:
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
