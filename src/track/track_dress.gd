class_name TrackDress
extends Node3D
## Everything that makes a RallyTrack look alive, driven by the track's `TrackDressData` entry:
## scattered scenery (MultiMesh of the delivered GLBs), curated landmarks, animated props, tunnels,
## spectator stands, flags, ambient particles, a mountain / skyline backdrop, start gate and
## night lamps. Visual only (apart from the tunnel walls); deterministic from the track id.

const TEX_DIR := "res://assets/tracks/"

var _t: RallyTrack
var _rng: RandomNumberGenerator
var _data: Dictionary
var _soft: Texture2D
var _crowd_shader: Shader
var _flag_shader: Shader


func _init(track: RallyTrack, rng: RandomNumberGenerator) -> void:
	_t = track
	_rng = rng


func build() -> void:
	_data = _t.dress
	add_child(TrackProps.build(_t.track_id, _t.centerline, _t.half_width, hash(String(_t.track_id)) ^ 0x5CA77E4,
			false, _t._in_shortcut_gap, Callable(_t, "ground_y")))
	for e: Dictionary in _data.get("scatter", []):
		_scatter(e)
	for e: Dictionary in _data.get("landmarks", []):
		_landmark(e)
	for e: Dictionary in _data.get("tunnels", []):
		_tunnel(e)
	for e: Dictionary in _data.get("stands", []):
		_stand(e)
	for e: Dictionary in _data.get("flags", []):
		_flag_line(e)
	for e: Dictionary in _data.get("ambient", []):
		_ambient(e)
	if _data.has("backdrop"):
		_backdrop(_data["backdrop"])
	_start_area()
	if TrackDefs.TOD[_t.def["tod"]]["lamps"] or _t.def["lamps"]:
		_lamps()
	_sun_shafts()
	if _t.def.get("towers", false) and _t.def["tod"] == &"night":
		_floodlights()


# --- Helpers -------------------------------------------------------------------------------

func _lap_right(i: int) -> Vector3:
	return _t._right(i)


func _ground_at(p: Vector3) -> float:
	return _t.ground_y(p.x, p.z)


func _soft_texture() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_soft = gt
	return _soft


func _std(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _add_multimesh(file: String, xforms: Array[Transform3D], shadows := true) -> void:
	var parts: Array = TrackProps._meshes_of(TEX_DIR + file)
	if parts.is_empty() or xforms.is_empty():
		return
	for part: Dictionary in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part["mesh"]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i] * (part["xf"] as Transform3D))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Scatter_%s" % file.get_file().get_basename()
		mmi.multimesh = mm
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


# --- Scattered scenery -----------------------------------------------------------------------

## entry: f (glb), n, d0 / d1 (distance from the road edge), s [min, max], mode "edge" (along the
## road, default) or "field" (anywhere), area "all" / "in" / "out" (inside or outside the loop),
## falloff (>1 packs it closer to the road), water (allowed in water), shadow, tilt, snap.
func _scatter(e: Dictionary) -> void:
	var n: int = e.get("n", 40)
	var d0: float = e.get("d0", 12.0)
	var d1: float = e.get("d1", 80.0)
	var sr: Array = e.get("s", [1.0, 1.0])
	var area: String = e.get("area", "all")
	var field: bool = e.get("mode", "edge") == "field"
	var falloff: float = e.get("falloff", 1.0)
	var in_water: bool = e.get("water", false)
	var bounds := _t.terrain_bounds()
	var cl := _t.centerline
	var xforms: Array[Transform3D] = []
	var tries := n * 12
	for k in tries:
		if xforms.size() >= n:
			break
		var x: float
		var z: float
		if field:
			x = _rng.randf_range(bounds.position.x + 60.0, bounds.end.x - 60.0)
			z = _rng.randf_range(bounds.position.y + 60.0, bounds.end.y - 60.0)
		else:
			var i := _rng.randi() % cl.size()
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var lat := _t.half_width + d0 + (d1 - d0) * pow(_rng.randf(), falloff)
			var p := cl[i] + _lap_right(i) * side * lat
			x = p.x
			z = p.z
		var d := _t.road_distance(x, z)
		if d < d0 or d > d1:
			continue
		if area != "all" and _t.inside_loop(x, z) != (area == "in"):
			continue
		var y := _t.ground_y(x, z)
		if not in_water and y < _t.water_y + 0.5:
			continue
		var sc := _rng.randf_range(float(sr[0]), float(sr[1]))
		var yaw := _rng.randf() * TAU
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * _rng.randf_range(0.92, 1.12), sc))
		xforms.append(Transform3D(basis, Vector3(x, y - 0.15 * sc, z)))
	_add_multimesh(e["f"], xforms, e.get("shadow", true))


# --- Landmarks -------------------------------------------------------------------------------

## entry: f, at (lap fraction) + lat (signed metres from the centre line) or center [dx, dz] (offset
## from the middle of the loop), s (scale), yaw (degrees on top of "faces the road"), y (offset),
## mover {...} (TrackMover config), box [w, h, d] (adds a solid collider), face (false = no turn).
func _landmark(e: Dictionary) -> void:
	var node := AssetLoader.instantiate_model(TEX_DIR + e["f"])
	var pos: Vector3
	var toward: Vector3
	if e.has("center"):
		var c := _loop_center()
		var off: Array = e["center"]
		pos = c + Vector3(float(off[0]), 0.0, float(off[1]))
		toward = _t.centerline[0] - pos
	else:
		var i := posmod(roundi(float(e["at"]) * float(_t.centerline.size())), _t.centerline.size())
		var lat: float = e["lat"]
		pos = _t.centerline[i] + _lap_right(i) * lat
		toward = _t.centerline[i] - pos
		if e.get("on_road", false):
			pos = _t.centerline[i]
	toward.y = 0.0
	var s: float = e.get("s", 1.0)
	var holder := Node3D.new()
	holder.name = String(e["f"]).get_file().get_basename()
	holder.add_child(node)
	node.scale = Vector3.ONE * s
	var y := _ground_at(pos) if not e.get("on_road", false) else pos.y
	holder.position = Vector3(pos.x, y + float(e.get("y", 0.0)), pos.z)
	if e.get("face", true) and toward.length_squared() > 0.01:
		holder.rotation.y = atan2(-toward.x, -toward.z) + PI   # +Z of the model looks at the road
	holder.rotation.y += deg_to_rad(float(e.get("yaw", 0.0)))
	add_child(holder)
	if e.has("mover"):
		var mv := TrackMover.new()
		mv.setup(e["mover"])
		mv.position = holder.position
		mv.rotation = holder.rotation
		remove_child(holder)
		mv.add_child(holder)
		holder.position = Vector3.ZERO
		holder.rotation = Vector3.ZERO
		add_child(mv)
	if e.has("box"):
		var b: Array = e["box"]
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.set_meta(&"surface_id", &"gravel")
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(float(b[0]), float(b[1]), float(b[2])) * s
		cs.shape = shape
		cs.position.y = shape.size.y * 0.5
		body.add_child(cs)
		body.position = holder.position
		body.rotation = holder.rotation
		add_child(body)


func _loop_center() -> Vector3:
	var c := Vector3.ZERO
	for p in _t.centerline:
		c += p
	c /= float(_t.centerline.size())
	c.y = 0.0
	c.y = _t.ground_y(c.x, c.z)
	return c


# --- Tunnels ---------------------------------------------------------------------------------

## entry: at, len (segments), color (rock / wall colour), accent (portal colour), height, lamp (colour).
func _tunnel(e: Dictionary) -> void:
	var n := _t.centerline.size()
	var i0 := roundi(float(e["at"]) * float(n))
	var len_seg: int = e["len"]
	var h: float = e.get("height", 8.0)
	var hw := _t.half_width
	var col: Color = e.get("color", Color(0.4, 0.38, 0.36))
	var accent: Color = e.get("accent", col.lightened(0.15))
	var wall_lat := hw * 1.08
	var ceil_st := SurfaceTool.new()
	ceil_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_st := SurfaceTool.new()
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in len_seg:
		var i := i0 + k
		var c0 := _t.centerline[posmod(i, n)]
		var c1 := _t.centerline[posmod(i + 1, n)]
		var r0 := _lap_right(i)
		var r1 := _lap_right(i + 1)
		var top0 := c0.y + h
		var top1 := c1.y + h
		var l0 := Vector3(c0.x, top0, c0.z) - r0 * wall_lat * 1.0
		var rr0 := Vector3(c0.x, top0, c0.z) + r0 * wall_lat
		var l1 := Vector3(c1.x, top1, c1.z) - r1 * wall_lat
		var rr1 := Vector3(c1.x, top1, c1.z) + r1 * wall_lat
		for v: Vector3 in [l0, l1, rr0, rr0, l1, rr1]:
			ceil_st.set_normal(Vector3.DOWN)
			ceil_st.add_vertex(v)
		for side: float in [-1.0, 1.0]:
			var a := c0 + r0 * wall_lat * side
			var b := c1 + r1 * wall_lat * side
			a.y = c0.y
			b.y = c1.y
			var inward := -r0 * side
			for v: Vector3 in [a, a + Vector3.UP * h, b, b, a + Vector3.UP * h, b + Vector3.UP * h]:
				wall_st.set_normal(inward)
				wall_st.add_vertex(v)
	var mat := _std(col.darkened(0.25), 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var holder := Node3D.new()
	holder.name = "Tunnel_%d" % i0
	add_child(holder)
	_t._static_body(ceil_st.commit(), mat, &"rock", "Ceiling", holder)
	_t._static_body(wall_st.commit(), mat, &"rock", "InnerWalls", holder)
	# Outer rock mass: half-ellipse cross-section, flat ends, so it reads as a hill with a hole.
	var mid := _t.centerline[posmod(i0 + len_seg / 2, n)]
	var tdir := _t.centerline[posmod(i0 + len_seg, n)] - _t.centerline[posmod(i0, n)]
	tdir.y = 0.0
	tdir = tdir.normalized()
	var length := float(len_seg) * RallyTrack.SEGMENT_SPACING
	holder.add_child(_rock_mass(mid, tdir, length, hw * 2.6, h + float(e.get("mound", 7.0)), col, e.get("tex", true)))
	# Portal frames at both ends.
	for end in 2:
		var idx := i0 if end == 0 else i0 + len_seg
		var c := _t.centerline[posmod(idx, n)]
		var d := _t.tangent_at(idx)
		d.y = 0.0
		d = d.normalized()
		var rr := _lap_right(idx)
		var frame := Node3D.new()
		frame.position = c
		frame.basis = Basis.looking_at(d, Vector3.UP)
		var pm := _std(accent, 0.8)
		for side: float in [-1.0, 1.0]:
			var pillar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.4, h + 1.6, 2.0)
			pillar.mesh = bm
			pillar.material_override = pm
			pillar.position = Vector3(side * (wall_lat + 1.2), (h + 1.6) * 0.5 - 0.3, 0.0)
			frame.add_child(pillar)
		var lintel := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(wall_lat * 2.0 + 4.8, 2.0, 2.4)
		lintel.mesh = lm
		lintel.material_override = pm
		lintel.position = Vector3(0, h + 0.7, 0)
		frame.add_child(lintel)
		# Hazard / colour stripes on the lintel.
		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(wall_lat * 2.0 + 4.9, 0.5, 2.5)
		stripe.mesh = sm
		stripe.material_override = _std(Color(0.95, 0.8, 0.1), 0.7)
		stripe.position = Vector3(0, h - 0.25, 0)
		frame.add_child(stripe)
		holder.add_child(frame)
		var _unused := rr
	# Lamps inside.
	var lamp_col: Color = e.get("lamp", Color(1.0, 0.82, 0.55))
	for k in range(0, len_seg, 2):
		var c := _t.centerline[posmod(i0 + k, n)]
		var lamp := OmniLight3D.new()
		lamp.position = c + Vector3.UP * (h - 1.0)
		lamp.light_color = lamp_col
		lamp.light_energy = 2.2
		lamp.omni_range = 22.0
		holder.add_child(lamp)
		add_child(LightShafts.lamp_cone(lamp.position, 6.0, 3.2, Color(1.0, 0.85, 0.55)))
		var bulb := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.35
		sp.height = 0.7
		bulb.mesh = sp
		var bm2 := StandardMaterial3D.new()
		bm2.albedo_color = lamp_col
		bm2.emission_enabled = true
		bm2.emission = lamp_col
		bm2.emission_energy_multiplier = 3.0
		bulb.material_override = bm2
		bulb.position = lamp.position + Vector3.DOWN * 0.3
		holder.add_child(bulb)


## Elongated rock mound: half-ellipse cross-section (width `w`, height `hh`), flat end caps.
func _rock_mass(center: Vector3, dir: Vector3, length: float, w: float, hh: float, col: Color, textured: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var right := dir.cross(Vector3.UP).normalized()
	var steps := 14
	var rows := 4
	var base := center + Vector3.DOWN * 1.2
	for r in rows:
		var z0 := -length * 0.5 + length * float(r) / float(rows)
		var z1 := -length * 0.5 + length * float(r + 1) / float(rows)
		for k in steps:
			var a0 := PI * float(k) / float(steps)
			var a1 := PI * float(k + 1) / float(steps)
			var p00 := base + right * cos(a0) * w + Vector3.UP * sin(a0) * hh + dir * z0
			var p10 := base + right * cos(a1) * w + Vector3.UP * sin(a1) * hh + dir * z0
			var p01 := base + right * cos(a0) * w + Vector3.UP * sin(a0) * hh + dir * z1
			var p11 := base + right * cos(a1) * w + Vector3.UP * sin(a1) * hh + dir * z1
			var shade := 0.85 + 0.3 * _rng.randf()
			var cc := col * shade
			cc.a = 1.0
			for v: Array in [[p00, 0.0, float(r)], [p01, 0.0, float(r + 1)], [p10, 1.0, float(r)],
					[p10, 1.0, float(r)], [p01, 0.0, float(r + 1)], [p11, 1.0, float(r + 1)]]:
				st.set_color(cc)
				st.set_uv(Vector2(float(k + v[1]) * 0.25, v[2] * 0.5))
				st.add_vertex(v[0])
	# End caps (full filled half-ellipse fans).
	for end in 2:
		var zc := -length * 0.5 if end == 0 else length * 0.5
		var cc2 := col * 0.8
		cc2.a = 1.0
		for k in steps:
			var a0 := PI * float(k) / float(steps)
			var a1 := PI * float(k + 1) / float(steps)
			var c0 := base + dir * zc
			var p0 := base + right * cos(a0) * w + Vector3.UP * sin(a0) * hh + dir * zc
			var p1 := base + right * cos(a1) * w + Vector3.UP * sin(a1) * hh + dir * zc
			for v: Vector3 in [c0, p0, p1]:
				st.set_color(cc2)
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "RockMass"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if textured:
		m.albedo_texture = _t._tex("%s/%s_ground_secondary.png" % [String(TrackDefs.base_id(_t.track_id)), String(TrackDefs.base_id(_t.track_id))])
	mi.material_override = m
	return mi


# --- Spectator stands and flags ----------------------------------------------------------------

## entry: at (lap fraction), side (+1 right / -1 left / 0 both), len (metres), rows, lat (gap to the
## road edge), color (stand colour), crowd (people per row metre), roof (bool).
func _stand(e: Dictionary) -> void:
	var sides: Array = [1.0, -1.0] if float(e.get("side", 1.0)) == 0.0 else [float(e.get("side", 1.0))]
	for side: float in sides:
		_one_stand(e, side)


func _one_stand(e: Dictionary, side: float) -> void:
	var n := _t.centerline.size()
	var i := posmod(roundi(float(e["at"]) * float(n)), n)
	var length: float = e.get("len", 36.0)
	var rows: int = e.get("rows", 4)
	var gap: float = e.get("lat", 4.0)
	var col: Color = e.get("color", Color(0.55, 0.55, 0.6))
	var dir := _t.tangent_at(i)
	dir.y = 0.0
	dir = dir.normalized()
	var outward := dir.cross(Vector3.UP).normalized() * side
	var origin := _t.centerline[i] + outward * (_t.half_width * 1.08 + gap)
	var gy := _t.centerline[i].y - 0.3
	var basis := Basis(dir * side, Vector3.UP, outward)  # x = along the road, z = away from it
	var holder := Node3D.new()
	holder.name = "Stand_%d_%d" % [i, int(side)]
	holder.transform = Transform3D(basis, Vector3(origin.x, gy, origin.z))
	add_child(holder)
	var step_mat := _std(col, 0.85)
	var bodies := PackedVector3Array()
	var step_d := 1.6
	var step_h := 0.95
	for r in rows:
		var bm := BoxMesh.new()
		bm.size = Vector3(length, step_h * float(r + 1) + 1.0, step_d)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = step_mat
		mi.position = Vector3(0, (step_h * float(r + 1) - 1.0) * 0.5 , step_d * (float(r) + 0.5))
		holder.add_child(mi)
		# Colour band along the front of every row.
		var band := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(length + 0.1, 0.35, 0.1)
		band.mesh = bb
		band.material_override = _std(e.get("band", Color(0.9, 0.2, 0.15)), 0.7)
		band.position = Vector3(0, step_h * float(r + 1) - 0.4, step_d * float(r) - 0.02)
		holder.add_child(band)
		var per_m: float = e.get("crowd", 0.9)
		var cnt := int(length * per_m)
		for c in cnt:
			var px := -length * 0.5 + (float(c) + _rng.randf() * 0.7) / per_m
			bodies.append(Vector3(px, step_h * float(r + 1), step_d * (float(r) + 0.5) + _rng.randf_range(-0.2, 0.2)))
	_crowd(holder, bodies, e.get("crowd_colors", []))
	# Back wall with big banner and a canopy.
	var back := MeshInstance3D.new()
	var bw := BoxMesh.new()
	bw.size = Vector3(length, step_h * float(rows) + 1.8, 0.4)
	back.mesh = bw
	back.material_override = _std(col.darkened(0.25), 0.9)
	back.position = Vector3(0, (step_h * float(rows) + 1.8) * 0.5 - 1.0, step_d * float(rows) + 0.2)
	holder.add_child(back)
	if e.get("roof", true):
		var roof := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(length + 1.0, 0.3, step_d * float(rows) + 1.2)
		roof.mesh = rm
		roof.material_override = _std(e.get("band", Color(0.9, 0.2, 0.15)), 0.7)
		roof.position = Vector3(0, step_h * float(rows) + 3.6, step_d * float(rows) * 0.5)
		holder.add_child(roof)
		for px in [-length * 0.5 + 0.4, length * 0.5 - 0.4]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.3, step_h * float(rows) + 3.6, 0.3)
			post.mesh = pm
			post.material_override = step_mat
			post.position = Vector3(px, (step_h * float(rows) + 3.6) * 0.5, 0.0)
			holder.add_child(post)
	# Flags along the front of the stand.
	var flag_n := int(length / 7.0)
	for f in flag_n + 1:
		var px := -length * 0.5 + float(f) * length / float(maxi(flag_n, 1))
		_flag(holder, Vector3(px, 0.0, -0.8), 6.5, e.get("flag_a", Color(0.95, 0.25, 0.2)), e.get("flag_b", Color(1, 1, 1)))


## Cheering crowd: bodies and heads as two MultiMeshes that hop in the vertex shader.
func _crowd(parent: Node3D, spots: PackedVector3Array, palette: Array) -> void:
	if spots.is_empty():
		return
	if _crowd_shader == null:
		_crowd_shader = Shader.new()
		_crowd_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform float speed = 7.0;
uniform float lift = 0.32;
void vertex() {
	float ph = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 2.3 + MODEL_MATRIX[3].y;
	float hop = max(0.0, sin(TIME * speed + ph));
	VERTEX.y += hop * lift;
	VERTEX.x += sin(TIME * 3.0 + ph) * 0.04 * VERTEX.y;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
"""
	var cols: Array = palette if not palette.is_empty() else [Color(0.9, 0.25, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.8, 0.2),
			Color(0.25, 0.75, 0.4), Color(0.95, 0.95, 0.95), Color(0.85, 0.4, 0.8), Color(0.95, 0.55, 0.15)]
	var skins: Array[Color] = [Color(0.95, 0.76, 0.62), Color(0.78, 0.56, 0.4), Color(0.58, 0.4, 0.28), Color(1.0, 0.84, 0.7)]
	var body := CapsuleMesh.new()
	body.radius = 0.26
	body.height = 1.15
	body.radial_segments = 6
	body.rings = 2
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.4
	head.radial_segments = 6
	head.rings = 3
	for part in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = body if part == 0 else head
		mm.instance_count = spots.size()
		for k in spots.size():
			var yaw := _rng.randf_range(-0.4, 0.4) + PI
			var lift := 0.0 if part == 0 else 1.35
			var s := _rng.randf_range(0.9, 1.1)
			var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), spots[k] + Vector3.UP * (0.58 * s + lift * s))
			mm.set_instance_transform(k, xf)
			mm.set_instance_color(k, cols[(k * 7 + int(spots[k].x * 3.0)) % cols.size()] if part == 0 else skins[(k * 5) % skins.size()])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var sm := ShaderMaterial.new()
		sm.shader = _crowd_shader
		sm.set_shader_parameter("speed", _rng.randf_range(6.0, 8.5))
		mmi.material_override = sm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)


func _flag(parent: Node3D, pos: Vector3, height: float, ca: Color, cb: Color) -> void:
	if _flag_shader == null:
		_flag_shader = Shader.new()
		_flag_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 col_a : source_color = vec4(1.0, 0.2, 0.2, 1.0);
uniform vec4 col_b : source_color = vec4(1.0);
void vertex() {
	float w = UV.x;
	VERTEX.z += sin(TIME * 5.0 + VERTEX.x * 3.0 + MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 0.5) * 0.22 * w;
	VERTEX.y += sin(TIME * 4.0 + VERTEX.x * 2.0 + MODEL_MATRIX[3].z) * 0.06 * w;
}
void fragment() {
	float stripe = step(0.5, fract(UV.y * 2.0));
	ALBEDO = mix(col_a.rgb, col_b.rgb, stripe);
	ROUGHNESS = 0.8;
}
"""
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.07
	cm.height = height
	pole.mesh = cm
	pole.material_override = _std(Color(0.85, 0.85, 0.88), 0.5)
	pole.position = pos + Vector3.UP * height * 0.5
	parent.add_child(pole)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.8, 1.1)
	pm.orientation = PlaneMesh.FACE_Z
	pm.subdivide_width = 8
	fl.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = _flag_shader
	sm.set_shader_parameter("col_a", ca)
	sm.set_shader_parameter("col_b", cb)
	fl.material_override = sm
	fl.position = pos + Vector3(0.95, height - 0.65, 0.0)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fl)


## entry: from / to (lap fractions), every (metres), colors [a, b], height. Flag poles on both sides.
func _flag_line(e: Dictionary) -> void:
	var n := _t.centerline.size()
	var i0 := roundi(float(e["from"]) * float(n))
	var i1 := roundi(float(e["to"]) * float(n))
	var every: int = maxi(1, int(float(e.get("every", 20.0)) / RallyTrack.SEGMENT_SPACING))
	var ca: Color = e.get("a", Color(0.95, 0.25, 0.2))
	var cb: Color = e.get("b", Color(1, 1, 1))
	var lat: float = e.get("lat", 3.0)
	for i in range(i0, i1, every):
		for side: float in [-1.0, 1.0]:
			if _t._in_shortcut_gap(posmod(i, n), side):
				continue
			var p := _t.centerline[posmod(i, n)] + _lap_right(i) * side * (_t.half_width * 1.08 + lat)
			var holder := Node3D.new()
			holder.position = Vector3(p.x, _t.ground_y(p.x, p.z) - 0.1, p.z)
			var fd := _t.tangent_at(i)
			fd.y = 0.0
			fd = fd.normalized()
			holder.basis = Basis(fd, Vector3.UP, fd.cross(Vector3.UP).normalized())
			add_child(holder)
			_flag(holder, Vector3.ZERO, float(e.get("height", 5.0)), ca, cb)


# --- Start area --------------------------------------------------------------------------------

func _start_area() -> void:
	var n := _t.centerline.size()
	var hw := _t.half_width
	# Checkered start / finish line.
	var line := MeshInstance3D.new()
	line.name = "StartLine"
	var pm := PlaneMesh.new()
	pm.size = Vector2(hw * 2.0, 2.4)
	line.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _checker_texture()
	mat.uv1_scale = Vector3(hw * 2.0 / 1.2, 2.0, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = 0.8
	line.material_override = mat
	var d := _t.tangent_at(0)
	d.y = 0.0
	d = d.normalized()
	line.transform = Transform3D(Basis.looking_at(d, Vector3.UP).rotated(Vector3.UP, 0.0), _t.centerline[0] + Vector3.UP * 0.05)
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	# Gate over the road.
	var gate := AssetLoader.instantiate_model(TEX_DIR + "common/prop_common_start_gate.glb")
	var holder := Node3D.new()
	holder.name = "StartGate"
	holder.add_child(gate)
	var sc := (hw * 2.16 + 1.4) / 13.9
	gate.scale = Vector3.ONE * sc
	holder.transform = Transform3D(Basis.looking_at(d, Vector3.UP), _t.centerline[1] - Vector3.UP * 0.1)
	add_child(holder)


func _checker_texture() -> Texture2D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color.WHITE)
	img.set_pixel(1, 1, Color.WHITE)
	img.set_pixel(1, 0, Color(0.08, 0.08, 0.08))
	img.set_pixel(0, 1, Color(0.08, 0.08, 0.08))
	return ImageTexture.create_from_image(img)


# --- Ambient particles --------------------------------------------------------------------------

## entry: kind (dust, embers, steam, snow, leaves, fireflies, smoke, pollen, spray), at [lap fractions]
## or n (random spots along the road), lat (distance from the centre line, alternating sides), ext (box).
func _ambient(e: Dictionary) -> void:
	var spots: Array = e.get("at", [])
	if spots.is_empty():
		for k in int(e.get("n", 6)):
			spots.append((float(k) + _rng.randf() * 0.5) / float(e.get("n", 6)))
	var lat: float = e.get("lat", 22.0)
	var k := 0
	for f: float in spots:
		var i := posmod(roundi(f * float(_t.centerline.size())), _t.centerline.size())
		var side := 1.0 if k % 2 == 0 else -1.0
		var p := _t.centerline[i] + _lap_right(i) * side * (lat if not e.get("on_road", false) else 0.0)
		var y := _t.ground_y(p.x, p.z) if not e.get("on_road", false) else p.y
		var em := _emitter(e["kind"], e.get("ext", Vector3(30, 8, 30)), float(e.get("amount_scale", 1.0)))
		em.position = Vector3(p.x, y + float(e.get("y", 0.0)), p.z)
		add_child(em)
		k += 1


func _emitter(kind: String, ext: Vector3, amount_scale: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Fx_%s" % kind
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = ext * 0.5
	p.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _soft_texture()
	m.billboard_keep_scale = true
	m.particles_anim_h_frames = 1
	m.particles_anim_v_frames = 1
	quad.material = m
	p.mesh = quad
	p.direction = Vector3.UP
	p.spread = 30.0
	p.gravity = Vector3.ZERO
	p.lifetime = 4.0
	p.amount = 24
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.0
	var ramp := Gradient.new()
	match kind:
		"dust":
			p.amount = 26
			p.lifetime = 7.0
			p.direction = Vector3(1, 0.08, 0.35)
			p.spread = 18.0
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 9.0
			p.scale_amount_min = 5.0
			p.scale_amount_max = 11.0
			ramp.colors = PackedColorArray([Color(0.85, 0.7, 0.5, 0.0), Color(0.85, 0.7, 0.5, 0.35), Color(0.85, 0.7, 0.5, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		"embers":
			p.amount = 40
			p.lifetime = 4.5
			p.spread = 40.0
			p.gravity = Vector3(0.6, 1.5, 0.2)
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 6.0
			p.scale_amount_min = 0.25
			p.scale_amount_max = 0.55
			ramp.colors = PackedColorArray([Color(1.0, 0.75, 0.2, 0.0), Color(1.0, 0.55, 0.1, 1.0), Color(1.0, 0.2, 0.05, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
		"steam":
			p.amount = 18
			p.lifetime = 5.0
			p.spread = 12.0
			p.gravity = Vector3(0.3, 0.8, 0.0)
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 5.0
			p.scale_amount_min = 3.0
			p.scale_amount_max = 6.5
			ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		"smoke":
			p.amount = 20
			p.lifetime = 7.0
			p.spread = 10.0
			p.gravity = Vector3(1.0, 1.2, 0.3)
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 7.0
			p.scale_amount_min = 4.0
			p.scale_amount_max = 11.0
			ramp.colors = PackedColorArray([Color(0.3, 0.28, 0.28, 0.0), Color(0.35, 0.32, 0.32, 0.6), Color(0.5, 0.48, 0.48, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
		"snow":
			p.amount = 140
			p.lifetime = 9.0
			p.direction = Vector3.DOWN
			p.spread = 20.0
			p.gravity = Vector3(1.2, -1.2, 0.4)
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.5
			p.scale_amount_min = 0.14
			p.scale_amount_max = 0.3
			ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		"leaves":
			p.amount = 50
			p.lifetime = 8.0
			p.direction = Vector3.DOWN
			p.spread = 35.0
			p.gravity = Vector3(1.5, -1.0, 0.6)
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 2.0
			p.scale_amount_min = 0.25
			p.scale_amount_max = 0.5
			p.color_initial_ramp = _leaf_colors()
			ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.1, 1.0])
		"fireflies":
			p.amount = 40
			p.lifetime = 5.0
			p.spread = 180.0
			p.initial_velocity_min = 0.3
			p.initial_velocity_max = 1.2
			p.scale_amount_min = 0.22
			p.scale_amount_max = 0.4
			ramp.colors = PackedColorArray([Color(0.8, 1.0, 0.3, 0.0), Color(0.85, 1.0, 0.35, 1.0), Color(0.8, 1.0, 0.3, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		"pollen":
			p.amount = 50
			p.lifetime = 8.0
			p.spread = 180.0
			p.gravity = Vector3(0.8, 0.1, 0.3)
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 1.0
			p.scale_amount_min = 0.12
			p.scale_amount_max = 0.25
			ramp.colors = PackedColorArray([Color(1, 0.92, 0.6, 0.0), Color(1, 0.92, 0.6, 0.8), Color(1, 0.92, 0.6, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		"spray":
			p.amount = 30
			p.lifetime = 2.5
			p.spread = 25.0
			p.gravity = Vector3(0, -6.0, 0)
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 8.0
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.4
			ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		_:
			ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	p.amount = maxi(4, int(float(p.amount) * amount_scale))
	p.color_ramp = ramp
	p.preprocess = p.lifetime
	return p


func _leaf_colors() -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.9, 0.45, 0.1), Color(0.8, 0.2, 0.1), Color(0.95, 0.7, 0.15)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	return g


# --- Backdrop ----------------------------------------------------------------------------------

## kind "mountains" | "mesas" | "skyline" | "dunes"; n, color, peak, h [min, max], w [min, max], night.
func _backdrop(cfg: Dictionary) -> void:
	var b := _t.terrain_bounds()
	var center := Vector3(b.get_center().x, 0.0, b.get_center().y)
	var rx := b.size.x * 0.5 + float(cfg.get("gap", 90.0))
	var rz := b.size.y * 0.5 + float(cfg.get("gap", 90.0))
	var n: int = cfg.get("n", 26)
	var kind: String = cfg.get("kind", "mountains")
	var hr: Array = cfg.get("h", [60.0, 130.0])
	var wr: Array = cfg.get("w", [110.0, 220.0])
	var col: Color = (cfg.get("color", Color(0.4, 0.5, 0.6)) as Color) * 0.62
	col.a = 1.0
	var peak: Color = (cfg.get("peak", Color.WHITE) as Color) * 0.7
	peak.a = 1.0
	var base_y := _t.floor_level - 1.0
	var holder := Node3D.new()
	holder.name = "Backdrop"
	add_child(holder)
	for k in n:
		var a := TAU * (float(k) + _rng.randf_range(-0.3, 0.3)) / float(n)
		var h := _rng.randf_range(float(hr[0]), float(hr[1]))
		var w := _rng.randf_range(float(wr[0]), float(wr[1]))
		var pos := center + Vector3(cos(a) * rx, 0.0, sin(a) * rz) * _rng.randf_range(1.0, 1.15)
		var mi := MeshInstance3D.new()
		match kind:
			"mesas":
				mi.mesh = _mesa_mesh(col, peak, h)
			"skyline":
				mi.mesh = _building_mesh()
			_:
				mi.mesh = _mountain_mesh(col, peak, kind == "dunes")
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.vertex_color_is_srgb = true
		sm.roughness = 1.0
		if kind == "skyline":
			mi.material_override = _skyline_material(bool(cfg.get("night", false)))
		else:
			mi.material_override = sm
		mi.position = Vector3(pos.x, base_y, pos.z)
		mi.rotation.y = _rng.randf() * TAU
		if kind == "skyline":
			mi.scale = Vector3(w * 0.25, h * 0.6, w * 0.25)
			mi.position.y += h * 0.3
		else:
			mi.scale = Vector3(w, h, w * _rng.randf_range(0.8, 1.2))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
	if cfg.has("cone"):
		_cone(cfg["cone"], center, base_y)


func _mountain_mesh(col: Color, peak: Color, dunes: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 12
	var rings := 5
	var pts: Array = []
	for r in rings + 1:
		var f := float(r) / float(rings)
		var row: Array = []
		for k in seg:
			var a := TAU * float(k) / float(seg)
			var rad := (1.0 - f) * _rng.randf_range(0.75, 1.1) if not dunes else (1.0 - f * f) * _rng.randf_range(0.8, 1.1)
			var hy := pow(f, 0.8 if not dunes else 1.6) * _rng.randf_range(0.85, 1.1) if r < rings else 1.0
			row.append(Vector3(cos(a) * rad, hy, sin(a) * rad))
		pts.append(row)
	for r in rings:
		for k in seg:
			var k2 := (k + 1) % seg
			var a: Vector3 = pts[r][k]
			var b: Vector3 = pts[r][k2]
			var c: Vector3 = pts[r + 1][k]
			var d: Vector3 = pts[r + 1][k2]
			for v: Vector3 in [a, c, b, b, c, d]:
				st.set_color(col.lerp(peak, smoothstep(0.55, 0.9, v.y)))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _mesa_mesh(col: Color, peak: Color, h: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 10
	var bands := 6
	for band in bands:
		var f0 := float(band) / float(bands)
		var f1 := float(band + 1) / float(bands)
		var r0 := lerpf(1.0, 0.62, f0)
		var r1 := lerpf(1.0, 0.62, f1)
		var c := col.lerp(peak, 0.55 * float(band % 2)).lerp(col, 0.2)
		for k in seg:
			var a0 := TAU * float(k) / float(seg)
			var a1 := TAU * float(k + 1) / float(seg)
			var p00 := Vector3(cos(a0) * r0, f0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, f0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, f1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, f1, sin(a1) * r1)
			for v: Vector3 in [p00, p01, p10, p10, p01, p11]:
				st.set_color(c)
				st.add_vertex(v)
	for k in seg:
		var a0 := TAU * float(k) / float(seg)
		var a1 := TAU * float(k + 1) / float(seg)
		for v: Vector3 in [Vector3(0, 1, 0), Vector3(cos(a0) * 0.62, 1, sin(a0) * 0.62), Vector3(cos(a1) * 0.62, 1, sin(a1) * 0.62)]:
			st.set_color(col.lightened(0.15))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _building_mesh() -> Mesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 1)
	return bm


func _skyline_material(night: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform float night = 0.0;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float u = wp.x + wp.z;
	vec2 cell = vec2(floor(u / 3.0), floor(wp.y / 4.0));
	float win = step(0.45, fract(u / 3.0)) * step(0.4, fract(wp.y / 4.0));
	float lit = step(0.55, hash(cell));
	vec3 wall = vec3(0.34, 0.38, 0.46) * (0.8 + 0.4 * hash(floor(wp.xz / 40.0)));
	ALBEDO = mix(wall, vec3(0.5, 0.65, 0.8), win * (1.0 - night) * 0.6);
	EMISSION = vec3(1.0, 0.85, 0.5) * win * lit * night * 1.6;
	ROUGHNESS = 0.8;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("night", 1.0 if night else 0.0)
	return m


## Big stylised cone in the middle of the loop (the volcano): crater glow, lava light and smoke.
func _cone(cfg: Dictionary, center: Vector3, base_y: float) -> void:
	var off: Array = cfg.get("off", [0.0, 0.0])
	var pos := Vector3(center.x + float(off[0]), base_y, center.z + float(off[1]))
	var r: float = cfg.get("r", 140.0)
	var h: float = cfg.get("h", 120.0)
	var mi := MeshInstance3D.new()
	mi.name = "Cone"
	mi.mesh = _mountain_mesh(cfg.get("color", Color(0.22, 0.18, 0.18)), cfg.get("peak", Color(0.35, 0.28, 0.26)), false)
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.vertex_color_is_srgb = true
	sm.roughness = 1.0
	mi.material_override = sm
	mi.position = pos
	mi.scale = Vector3(r, h, r)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if cfg.get("crater", true):
		var glow := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r * 0.09
		cm.bottom_radius = r * 0.09
		cm.height = 1.0
		glow.mesh = cm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(1.0, 0.45, 0.1)
		gm.emission_enabled = true
		gm.emission = Color(1.0, 0.4, 0.08)
		gm.emission_energy_multiplier = 3.0
		glow.material_override = gm
		glow.position = pos + Vector3(0, h * 0.97, 0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)
		var light := OmniLight3D.new()
		light.position = glow.position + Vector3(0, 12, 0)
		light.light_color = Color(1.0, 0.5, 0.2)
		light.light_energy = 3.0
		light.omni_range = 260.0
		add_child(light)
		var smoke := _emitter("smoke", Vector3(r * 0.14, 4, r * 0.14), 1.4)
		smoke.position = glow.position + Vector3(0, 4, 0)
		smoke.scale = Vector3.ONE * 5.0
		smoke.initial_velocity_min = 5.0
		smoke.initial_velocity_max = 9.0
		add_child(smoke)


# --- Lamps (night tracks) -----------------------------------------------------------------------

func _lamps() -> void:
	var n := _t.centerline.size()
	for i in range(0, n, RallyTrack.LAMP_EVERY):
		var side := 1.0 if (i / RallyTrack.LAMP_EVERY) % 2 == 0 else -1.0
		var pos := _t.edge_point(i, _t.half_width * side * 1.25)
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = 0.18
		cm.height = 6.0
		post.mesh = cm
		post.position = pos + Vector3.UP * 3.0
		post.material_override = _std(Color(0.2, 0.2, 0.22))
		add_child(post)
		var lamp := OmniLight3D.new()
		lamp.position = pos + Vector3.UP * 6.2
		lamp.light_color = Color(1.0, 0.85, 0.6)
		lamp.light_energy = 4.0
		lamp.omni_range = 34.0
		add_child(lamp)
		var bulb := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.35
		sp.height = 0.7
		bulb.mesh = sp
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(1.0, 0.9, 0.6)
		bm.emission_enabled = true
		bm.emission = Color(1.0, 0.85, 0.55)
		bm.emission_energy_multiplier = 3.0
		bulb.material_override = bm
		bulb.position = lamp.position
		add_child(bulb)


func _floodlights() -> void:
	var n := _t.centerline.size()
	for k in 6:
		var i := int(float(k) / 6.0 * float(n))
		var pos := _t.centerline[i] + _lap_right(i) * (_t.half_width + 14.0)
		pos.y = _t.ground_y(pos.x, pos.z)
		var tower := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.0, 16.0, 1.0)
		tower.mesh = bm
		tower.material_override = _std(Color(0.25, 0.26, 0.3))
		tower.position = pos + Vector3.UP * 8.0
		add_child(tower)
		var head := pos + Vector3.UP * 16.0
		var warm := Color(1.0, 0.97, 0.85)
		var lamp := OmniLight3D.new()
		lamp.position = head
		lamp.light_color = warm
		lamp.light_energy = 2.0
		lamp.omni_range = 40.0
		add_child(lamp)
		# Spot aimed at the road centre instead of an omni glow hanging beside the track.
		var target := _t.centerline[i]
		target.y = _t.ground_y(target.x, target.z)
		var sp := SpotLight3D.new()
		sp.position = head
		add_child(sp)
		sp.look_at(target, Vector3.UP)
		sp.light_color = warm
		sp.light_energy = 14.0
		sp.spot_range = 70.0
		sp.spot_angle = 42.0
		sp.spot_attenuation = 0.7
		var bulb := MeshInstance3D.new()
		var bs := BoxMesh.new()
		bs.size = Vector3(2.4, 0.5, 1.2)
		bulb.mesh = bs
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = warm
		bmat.emission_enabled = true
		bmat.emission = warm
		bmat.emission_energy_multiplier = 3.0
		bulb.material_override = bmat
		bulb.position = head
		add_child(bulb)


# --- Light shafts (sun rays through the canopy / fog) ------------------------------------------

## Wooded or hazy tracks: how many slanted sun rays to hang beside the road.
const SHAFT_COUNT := {&"jungle": 16, &"village": 12, &"nordic": 10, &"glacier": 8, &"volcano": 6}


func _sun_shafts() -> void:
	var base := TrackDefs.base_id(_t.track_id)
	var tod: StringName = _t.def["tod"]
	if not SHAFT_COUNT.has(base) or tod == &"night":
		return
	var n: int = SHAFT_COUNT[base]
	if tod == &"fog":
		n += 6
	var color := Color(1.0, 0.93, 0.72) if tod != &"dusk" else Color(1.0, 0.7, 0.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(_t.track_id)) ^ 0x5AF75
	var count := _t.centerline.size()
	for k in n:
		var i := int((float(k) + rng.randf_range(0.1, 0.9)) / float(n) * float(count)) % count
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := _t.edge_point(i, _t.half_width * side * rng.randf_range(0.4, 1.6))
		p.y = _t.ground_y(p.x, p.z)
		var ray_len := rng.randf_range(22.0, 34.0)
		var dir := Vector3(rng.randf_range(0.25, 0.4), -1.0, rng.randf_range(-0.2, 0.2)).normalized()
		var top := p - dir * ray_len
		add_child(LightShafts.sun_ray(top, dir, ray_len, rng.randf_range(2.0, 4.5), color, 0.35))
