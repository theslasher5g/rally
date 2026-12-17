class_name GrayboxTrack
extends Node3D
## Procedural graybox race track for testing driving feel (M1). Builds a closed road ribbon
## from a parametric centerline, assigns a surface to each stretch, adds side walls, a jump ramp
## and a large grass field. Colliders carry metadata "surface_id" read by KartBody.

const SEGMENTS := 96
const ROAD_HALF_WIDTH := 8.0
const WALL_HEIGHT := 2.0
const ROAD_Y := 0.02
## Surface per segment range [from, to) – everything else is asphalt.
const SURFACE_RANGES: Array = [
	[12, 22, &"mud"],
	[30, 38, &"sand"],
	[52, 60, &"ice"],
	[68, 74, &"water"],
]
const RAMP_SEGMENT := 44
const RAMP_LENGTH := 14.0
const RAMP_HEIGHT := 2.2

var centerline: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	build()


## World transform for placing a kart on the start line (segment 0, facing along the track).
func start_transform(lane_offset := 0.0) -> Transform3D:
	var p := centerline[0]
	var t := tangent_at(0)
	var right := t.cross(Vector3.UP).normalized()
	var pos := p + right * lane_offset + Vector3.UP * 1.0
	return Transform3D(Basis.looking_at(t, Vector3.UP), pos)


func tangent_at(index: int) -> Vector3:
	var a := centerline[index % SEGMENTS]
	var b := centerline[(index + 1) % SEGMENTS]
	return (b - a).normalized()


func surface_for_segment(index: int) -> StringName:
	for r in SURFACE_RANGES:
		if index >= r[0] and index < r[1]:
			return r[2]
	return &"asphalt"


func build() -> void:
	for c in get_children():
		c.queue_free()
	centerline = _make_centerline()
	_build_ground()
	_build_road()
	_build_walls()
	_build_ramp()


func _make_centerline() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in SEGMENTS:
		var t := TAU * float(i) / float(SEGMENTS)
		# Driving direction: counter-clockwise seen from above, start at +X heading towards -Z.
		var x := 110.0 * cos(t) * (1.0 + 0.12 * cos(3.0 * t))
		var z := -70.0 * sin(t) * (1.0 + 0.2 * sin(2.0 * t))
		pts.append(Vector3(x, 0.0, z))
	return pts


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	return m


func _body_with_mesh(mesh: ArrayMesh, color: Color, surface_id: StringName, node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.set_meta(&"surface_id", surface_id)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(color)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true   # winding of the generated triangles is not guaranteed
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 1
	body.set_meta(&"surface_id", &"grass")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1.0, 400)
	cs.shape = box
	cs.position.y = -0.5 - 0.05
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = box.size
	mi.mesh = plane
	mi.position.y = cs.position.y
	mi.material_override = _material(_surface_color(&"grass"))
	body.add_child(mi)
	add_child(body)


func _build_road() -> void:
	# One mesh per contiguous stretch of the same surface.
	var start := 0
	var current := surface_for_segment(0)
	for i in range(1, SEGMENTS + 1):
		var s := surface_for_segment(i % SEGMENTS)
		if s != current or i == SEGMENTS:
			_build_stretch(start, i, current)
			start = i
			current = s


func _build_stretch(from_seg: int, to_seg: int, surface_id: StringName) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(from_seg, to_seg):
		var a := _edge(i, -1.0)
		var b := _edge(i, 1.0)
		var c := _edge(i + 1, -1.0)
		var d := _edge(i + 1, 1.0)
		_quad(st, a, b, c, d, Vector3.UP)
	_body_with_mesh(st.commit(), _surface_color(surface_id), surface_id, "Road_%s_%d" % [surface_id, from_seg])


func _build_walls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for i in SEGMENTS:
			var base_a := _edge(i, side * 1.06)
			var base_b := _edge(i + 1, side * 1.06)
			var top_a := base_a + Vector3.UP * WALL_HEIGHT
			var top_b := base_b + Vector3.UP * WALL_HEIGHT
			var n := (base_b - base_a).cross(Vector3.UP).normalized() * -side
			_quad(st, base_a, top_a, base_b, top_b, n)
	_body_with_mesh(st.commit(), Color(0.55, 0.55, 0.6), &"asphalt", "Walls")


func _build_ramp() -> void:
	var t := tangent_at(RAMP_SEGMENT)
	var right := t.cross(Vector3.UP).normalized()
	var origin := centerline[RAMP_SEGMENT]
	var w := ROAD_HALF_WIDTH * 0.6
	var near_l := origin - right * w + Vector3.UP * ROAD_Y
	var near_r := origin + right * w + Vector3.UP * ROAD_Y
	var far_l := near_l + t * RAMP_LENGTH + Vector3.UP * RAMP_HEIGHT
	var far_r := near_r + t * RAMP_LENGTH + Vector3.UP * RAMP_HEIGHT
	var floor_l := near_l + t * RAMP_LENGTH
	var floor_r := near_r + t * RAMP_LENGTH
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slope_n := (far_l - near_l).cross(near_r - near_l).normalized()
	if slope_n.y < 0.0:
		slope_n = -slope_n
	_quad(st, near_l, near_r, far_l, far_r, slope_n)                      # slope
	_quad(st, far_l, far_r, floor_l, floor_r, t)                           # back face
	_tri(st, near_l, far_l, floor_l, -right)                               # left side
	_tri(st, near_r, floor_r, far_r, right)                                # right side
	_body_with_mesh(st.commit(), Color(0.9, 0.6, 0.15), &"asphalt", "Ramp")


func _edge(index: int, side: float) -> Vector3:
	var i := index % SEGMENTS
	var p := centerline[i]
	var t := tangent_at(i)
	# Smooth the normal across the segment boundary to avoid kinks at corners.
	var t_prev := tangent_at((i - 1 + SEGMENTS) % SEGMENTS)
	var avg := (t + t_prev).normalized()
	var right := avg.cross(Vector3.UP).normalized()
	return p + right * ROAD_HALF_WIDTH * side + Vector3.UP * ROAD_Y


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	# a-b is one edge, c-d the opposite edge; triangles (a,c,b) and (b,c,d).
	for v in [a, c, b, b, c, d]:
		st.set_normal(normal)
		st.add_vertex(v)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	for v in [a, b, c]:
		st.set_normal(normal)
		st.add_vertex(v)


func _surface_color(id: StringName) -> Color:
	var s := SurfaceRegistry.get_surface(id)
	match id:
		&"asphalt": return Color(0.28, 0.28, 0.3)
		&"grass": return Color(0.25, 0.5, 0.2)
		&"water": return Color(0.2, 0.45, 0.8)
		_: return s.dirt_color
