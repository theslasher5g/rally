class_name CornerZones
extends Node3D
## Racing line like in Mario Kart: in every corner the outside edge (where you end up when you take
## the bend too wide) and the inside apex (cutting it too tight) are covered with a slow surface
## (sand, gravel, mud, snow ...). The middle of the road stays fast, so the ideal line is the only
## way to keep full speed and tight bends have to be drifted. Built purely from the TrackPath, so
## it is identical on host and clients and works on every track (GLB, generated or farm).
## Physics come from the `surface_id` meta of the collision body, like the Road_ meshes.

## Track id -> corner surface. Unlisted tracks use DEFAULT_SURFACE.
const TRACK_SURFACE := {
	&"canyon": &"sand", &"savanna": &"sand", &"coast": &"sand", &"funfair": &"sand",
	&"glacier": &"snow", &"nordic": &"snow", &"frozen_lake": &"snow", &"ski_resort": &"snow",
	&"quarry": &"dust", &"quarry_floodlight": &"dust", &"cave": &"dust", &"city": &"dust",
	&"city_night": &"dust", &"harbor": &"dust", &"volcano": &"black_sand",
	&"jungle": &"mud", &"farm": &"mud", &"village": &"mud", &"village_fog": &"mud",
}
const DEFAULT_SURFACE := &"sand"
const MIN_TURN := 0.14              # rad over three segments: below this the road counts as straight
const GAP := 2                      # corner runs closer than this many segments are merged
const MIN_RUN := 3
const TAPER := 2                    # segments over which a strip fades in / out
const LIFT := 0.06
const START_CLEAR := 14             # no strips around the start / grid (closed tracks)

var path: TrackPath


static func build(parent: Node, track_id: StringName, track_path: TrackPath) -> CornerZones:
	if track_path == null or track_path.count < 24:
		return null
	var cz := CornerZones.new()
	cz.name = "CornerZones"
	cz.path = track_path
	parent.add_child(cz)
	cz._populate(TRACK_SURFACE.get(track_id, DEFAULT_SURFACE))
	return cz


## Runs of corner segments as [from, to] (to may exceed count on a closed loop).
func corner_runs() -> Array:
	var runs: Array = []
	var n := path.count
	var start := 0
	var end := n
	if not path.open:
		start = START_CLEAR
		end = n - START_CLEAR
	var i := start
	while i < end:
		if absf(path.curvature(i)) < MIN_TURN:
			i += 1
			continue
		var j := i
		var last := i
		while j < end and j - last <= GAP:
			if absf(path.curvature(j)) >= MIN_TURN and signf(path.curvature(j)) == signf(path.curvature(i)):
				last = j
			j += 1
		if last - i + 1 >= MIN_RUN:
			runs.append([i, last])
		i = last + 1
	return runs


func _populate(surface: StringName) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for run in corner_runs():
		var a: int = run[0]
		var b: int = run[1]
		var peak := 0.0
		for k in range(a, b + 1):
			peak = maxf(peak, absf(path.curvature(k)))
		var turn := signf(path.curvature(a))        # + = left
		var outer := turn                           # right vector is positive: left turn -> outside is right
		var sharp := clampf((peak - MIN_TURN) / 0.5, 0.0, 1.0)
		var outer_in := lerpf(0.66, 0.40, sharp)    # inner edge of the outside strip (share of half width)
		_strip(st, a - TAPER, b + TAPER, a, b, outer, outer_in, 1.0)
		if sharp > 0.35:
			# Sharp bends also punish cutting the apex.
			var mid_a := a + (b - a) / 4
			var mid_b := b - (b - a) / 4
			_strip(st, mid_a - 1, mid_b + 1, mid_a, mid_b, -outer, 0.78, 1.0)
		any = true
	if not any:
		return
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "CornerStrips"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TrackDefs.surface_color(surface).darkened(0.12)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta(&"surface_id", surface)
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


## One ribbon on side `sign` (+1 right, -1 left) from segment `from` to `to`, between `inner` and `outer`
## (shares of the half width). The ends taper in width; `core_a`..`core_b` is full width.
func _strip(st: SurfaceTool, from: int, to: int, core_a: int, core_b: int, side: float, inner: float, outer: float) -> void:
	var hw := path.half_width
	var prev_in := Vector3.ZERO
	var prev_out := Vector3.ZERO
	var have := false
	for k in range(from, to + 1):
		var w := 1.0
		if k < core_a:
			w = clampf(float(k - from + 1) / float(maxi(1, core_a - from + 1)), 0.0, 1.0)
		elif k > core_b:
			w = clampf(float(to - k + 1) / float(maxi(1, to - core_b + 1)), 0.0, 1.0)
		var r := path.right(k)
		var c := path.point(k) + Vector3.UP * LIFT
		var lat_out := side * hw * outer
		var lat_in := side * hw * lerpf(outer, inner, w)
		var p_in := c + r * lat_in
		var p_out := c + r * lat_out
		if have:
			st.add_vertex(prev_in)
			st.add_vertex(prev_out)
			st.add_vertex(p_out)
			st.add_vertex(prev_in)
			st.add_vertex(p_out)
			st.add_vertex(p_in)
		prev_in = p_in
		prev_out = p_out
		have = true
