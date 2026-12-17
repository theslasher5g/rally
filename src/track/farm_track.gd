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
const WALL_HEIGHT := 3.5
const FENCE_SPACING := 3.0
const SHORTCUT_FRAC := 0.5158          # where the meadow shortcut starts (fraction of the lap)
const SHORTCUT_SEGMENTS := 12          # length of the bend that the shortcut cuts off
const SHORTCUT_WIDTH := 7.0
const FORD_FRAC := 0.075
const FORD_LENGTH := 12.0
const TEX_DIR := "res://assets/tracks/farm/"
const WORLD_CENTER := Vector3(70.0, 0.0, -150.0)
## Road height at every control point (metres, before HEIGHT_SCALE): flat start, big hill, valley, ridge.
const HEIGHTS: Array[float] = [0, 0, 1.5, 5, 10, 12, 6, 1, 0, 2.5, 6, 9, 6, 2, 0, 1, 4, 8, 6, 2.5, 0.5, 0]
const HEIGHT_SCALE := 1.5
const MAX_BANK := 0.2                   # banked corners: cross slope in radians (about 11 degrees)
## Terrain grid (visual + collision): bounds in world metres and cell size.
const TERRAIN_MIN := Vector2(-470.0, -520.0)
const TERRAIN_MAX := Vector2(610.0, 270.0)
const TERRAIN_CELL := 5.0
const BARN_SEG := 7                     # first segment of the drive-through barn
const BARN_SEGMENTS := 4
## Control points (x, z) before SCALE.
const CONTROL: Array[Vector2] = [
	Vector2(0, 0), Vector2(100, 0), Vector2(190, -8), Vector2(262, -48), Vector2(288, -120),
	Vector2(268, -195), Vector2(215, -245), Vector2(145, -252), Vector2(95, -218), Vector2(105, -160),
	Vector2(170, -135), Vector2(205, -92), Vector2(165, -55), Vector2(100, -62), Vector2(55, -105),
	Vector2(8, -98), Vector2(-42, -128), Vector2(-102, -150), Vector2(-162, -120), Vector2(-178, -60),
	Vector2(-132, -15), Vector2(-65, 8),
]
## Mud passages as fractions of the lap, everything else is gravel.
const MUD_RANGES: Array[Vector2] = [Vector2(0.32, 0.37), Vector2(0.70, 0.76), Vector2(0.90, 0.95)]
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
var _bank := PackedFloat32Array()      # cross slope per segment (raised outer edge in corners)
var _hgrid := PackedFloat32Array()     # terrain heights, row-major (z rows)
var _gw := 0
var _gd := 0
var jump_segment := 0
var pond_y := 0.0
var ford_y := 0.0
var _dgrid := PackedFloat32Array()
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
		pts.append(Vector3(c.x * SCALE, HEIGHTS[pts.size()] * HEIGHT_SCALE, c.y * SCALE))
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
	jump_segment = _find_jump_segment()
	_compute_banking()
	_load_fence_mesh()
	_reserve_shortcut()
	_build_terrain()
	_build_road()
	_build_road_details()
	_build_shortcut()
	_build_fences()
	_build_barn_tunnel()
	_build_jump()
	_build_ford()
	_build_puddles()
	_build_start_area()
	_build_farmyard()
	_build_pond()
	_build_fields()
	_build_trees()
	_build_props()
	add_child(TrackProps.build(&"farm", centerline, half_width, 0xFA2A, false, _in_shortcut_gap))


# --- Geometry ------------------------------------------------------------------------------

func _edge(index: int, side: float) -> Vector3:
	var n := centerline.size()
	var i := posmod(index, n)
	var t := tangent_at(i)
	var avg := (t + tangent_at(i - 1)).normalized()
	var right := avg.cross(Vector3.UP).normalized()
	return centerline[i] + right * half_width * side + Vector3.UP * (ROAD_Y + _bank_at(i) * half_width * side)


func _bank_at(i: int) -> float:
	return _bank[posmod(i, _bank.size())] if not _bank.is_empty() else 0.0


## Point on the road surface: `lat` metres to the right of the centerline of segment `i`.
func _road_pos(i: int, lat: float) -> Vector3:
	var n := centerline.size()
	var k := posmod(i, n)
	var avg := (tangent_at(k) + tangent_at(k - 1)).normalized()
	var right := avg.cross(Vector3.UP).normalized()
	return centerline[k] + right * lat + Vector3.UP * (ROAD_Y + _bank_at(k) * lat)


## Cross slope per segment: the outside of a corner is raised. Flat on the start straight, in
## the barn and around the jump.
func _compute_banking() -> void:
	var n := centerline.size()
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		var rate := TrackSpline.turning(centerline, i - 1, 2) * 0.5      # rad per segment, + = left
		raw[i] = clampf(rate * 0.55, -MAX_BANK, MAX_BANK)
	for _pass in 3:
		var sm := PackedFloat32Array()
		sm.resize(n)
		for i in n:
			sm[i] = (raw[posmod(i - 2, n)] + raw[posmod(i - 1, n)] * 2.0 + raw[i] * 3.0
					+ raw[(i + 1) % n] * 2.0 + raw[(i + 2) % n]) / 9.0
		raw = sm
	var ford_seg := int(FORD_FRAC * float(n))
	for i in n:
		var flat := i < 20 or i >= n - 10 or absi(i - jump_segment) < 5 or absi(i - ford_seg) < 4
		if flat:
			raw[i] = 0.0
		elif i < 24:
			raw[i] *= float(i - 19) / 5.0
	_bank = raw


func _find_jump_segment() -> int:
	# Straightest stretch right behind the ford, so karts never overshoot a corner in the air.
	return int(0.105 * float(centerline.size()))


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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


# --- Terrain -----------------------------------------------------------------------------------

## Flat zones: x, z, flat radius, height (-999 = natural height at the centre).
const PLATEAUS: Array[Array] = [[-130.0, -85.0, 58.0, 7.0], [205.0, -262.0, 16.0, -999.0], [396.0, -85.0, 16.0, -999.0]]
const POND_CENTER := Vector2(245.0, -235.0)
const POND_RADIUS := 24.0


## Rolling meadows plus a mountain ridge around the whole map (pure maths, same on every peer).
static func _natural(x: float, z: float) -> float:
	var dx := (x - WORLD_CENTER.x) / 1.1
	var dz := (z - WORLD_CENTER.z) / 0.95
	var r := sqrt(dx * dx + dz * dz)
	var ang := atan2(dz, dx)
	var rolling := 3.2 * sin(x / 62.0 + 1.0) * cos(z / 83.0) + 2.0 * sin((x + z) / 41.0) + 1.4 * sin(x / 23.0 + z / 31.0)
	var ridge := 34.0 * smoothstep(250.0, 340.0, r) * (1.0 - smoothstep(400.0, 470.0, r)) * (0.65 + 0.35 * sin(ang * 5.0 + 0.7))
	return rolling * (1.0 - smoothstep(380.0, 470.0, r)) + ridge - 10.0 * smoothstep(430.0, 480.0, r)


func terrain_y(x: float, z: float) -> float:
	if _hgrid.is_empty():
		return 0.0
	var fx := clampf((x - TERRAIN_MIN.x) / TERRAIN_CELL, 0.0, float(_gw - 1) - 0.001)
	var fz := clampf((z - TERRAIN_MIN.y) / TERRAIN_CELL, 0.0, float(_gd - 1) - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var h00 := _hgrid[iz * _gw + ix]
	var h10 := _hgrid[iz * _gw + ix + 1]
	var h01 := _hgrid[(iz + 1) * _gw + ix]
	var h11 := _hgrid[(iz + 1) * _gw + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _terrain_normal(x: float, z: float) -> Vector3:
	var e := TERRAIN_CELL
	return Vector3(terrain_y(x - e, z) - terrain_y(x + e, z), 2.0 * e, terrain_y(x, z - e) - terrain_y(x, z + e)).normalized()


## Rasterises one road segment into the distance / height grids (nearest road point wins).
func _raster_segment(a: Vector3, b: Vector3, bank_a: float, bank_b: float, hw: float, reach: float,
		dist: PackedFloat32Array, road_y: PackedFloat32Array, center_y: PackedFloat32Array) -> void:
	var ax := a.x
	var az := a.z
	var abx := b.x - a.x
	var abz := b.z - a.z
	var len2 := maxf(abx * abx + abz * abz, 0.0001)
	var inv := 1.0 / sqrt(len2)
	var rx := -abz * inv
	var rz := abx * inv
	var cell := TERRAIN_CELL
	var x0 := maxi(0, int((minf(a.x, b.x) - reach - TERRAIN_MIN.x) / cell))
	var x1 := mini(_gw - 1, int((maxf(a.x, b.x) + reach - TERRAIN_MIN.x) / cell) + 1)
	var z0 := maxi(0, int((minf(a.z, b.z) - reach - TERRAIN_MIN.y) / cell))
	var z1 := mini(_gd - 1, int((maxf(a.z, b.z) + reach - TERRAIN_MIN.y) / cell) + 1)
	for gz in range(z0, z1 + 1):
		var pz := TERRAIN_MIN.y + float(gz) * cell
		for gx in range(x0, x1 + 1):
			var px := TERRAIN_MIN.x + float(gx) * cell
			var t := clampf(((px - ax) * abx + (pz - az) * abz) / len2, 0.0, 1.0)
			var cx := ax + abx * t
			var cz := az + abz * t
			var dx := px - cx
			var dz := pz - cz
			var d := sqrt(dx * dx + dz * dz) - hw
			var idx := gz * _gw + gx
			if d < dist[idx]:
				dist[idx] = d
				var lat := clampf(dx * rx + dz * rz, -(hw + 3.0), hw + 3.0)
				var cy := lerpf(a.y, b.y, t)
				center_y[idx] = cy
				road_y[idx] = cy + ROAD_Y + lerpf(bank_a, bank_b, t) * lat


## Gaussian-weighted average of the road heights around (x, z): the land rises and falls with the
## road, so the lane sits on the hills instead of on a dyke. Fades out far from the road.
func _smooth_road_height(x: float, z: float) -> float:
	var sum_w := 0.0
	var sum_h := 0.0
	var inv := 1.0 / (2.0 * 55.0 * 55.0)
	for c in centerline:
		var dx := x - c.x
		var dz := z - c.z
		var d2 := dx * dx + dz * dz
		if d2 > 40000.0:
			continue
		var w := exp(-d2 * inv)
		sum_w += w
		sum_h += w * c.y
	if sum_w < 0.0001:
		return 0.0
	return sum_h / sum_w * smoothstep(0.2, 6.0, sum_w)


func _coarse_road_height(x: float, z: float, grid: PackedFloat32Array, cw: int) -> float:
	var fx := (x - TERRAIN_MIN.x) / 20.0
	var fz := (z - TERRAIN_MIN.y) / 20.0
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	return lerpf(lerpf(grid[iz * cw + ix], grid[iz * cw + ix + 1], tx),
			lerpf(grid[(iz + 1) * cw + ix], grid[(iz + 1) * cw + ix + 1], tx), tz)


func _build_terrain() -> void:
	var cell := TERRAIN_CELL
	_gw = int((TERRAIN_MAX.x - TERRAIN_MIN.x) / cell) + 1
	_gd = int((TERRAIN_MAX.y - TERRAIN_MIN.y) / cell) + 1
	var total := _gw * _gd
	var dist := PackedFloat32Array()
	dist.resize(total)
	dist.fill(1.0e9)
	var road_y := PackedFloat32Array()
	road_y.resize(total)
	var center_y := PackedFloat32Array()
	center_y.resize(total)
	var n := centerline.size()
	var reach := 32.0
	for i in n:
		_raster_segment(centerline[i], centerline[(i + 1) % n], _bank[i], _bank[(i + 1) % n], half_width, reach, dist, road_y, center_y)
	var sa := _edge(shortcut_from, shortcut_side * 0.55)
	var sb := _edge(shortcut_to, shortcut_side * 0.55)
	_raster_segment(sa, sb, 0.0, 0.0, SHORTCUT_WIDTH * 0.5 + 1.0, reach, dist, road_y, center_y)
	# Pass 1: meadows, road-following hills and the flat yard zones.
	var cw := int((TERRAIN_MAX.x - TERRAIN_MIN.x) / 20.0) + 2
	var cd := int((TERRAIN_MAX.y - TERRAIN_MIN.y) / 20.0) + 2
	var coarse := PackedFloat32Array()
	coarse.resize(cw * cd)
	for cz in cd:
		for cx in cw:
			coarse[cz * cw + cx] = _smooth_road_height(TERRAIN_MIN.x + float(cx) * 20.0, TERRAIN_MIN.y + float(cz) * 20.0)
	_hgrid.resize(total)
	for gz in _gd:
		for gx in _gw:
			var idx := gz * _gw + gx
			var x := TERRAIN_MIN.x + float(gx) * cell
			var z := TERRAIN_MIN.y + float(gz) * cell
			var h := _natural(x, z) + _coarse_road_height(x, z, coarse, cw)
			for pl in PLATEAUS:
				var ddx: float = x - float(pl[0])
				var ddz: float = z - float(pl[1])
				var dd := sqrt(ddx * ddx + ddz * ddz)
				var ph: float = pl[3]
				if ph < -900.0:
					ph = _natural(float(pl[0]), float(pl[1]))
				h = lerpf(ph, h, smoothstep(float(pl[2]), float(pl[2]) + 40.0, dd))
			_hgrid[idx] = h
	# Pond basin, ford channel and the road itself (exact height under the lane).
	pond_y = terrain_y(POND_CENTER.x, POND_CENTER.y) - 0.5
	var ford_seg := int(FORD_FRAC * float(n))
	var ford_c := centerline[ford_seg]
	var ford_t := tangent_at(ford_seg)
	ford_t.y = 0.0
	ford_t = ford_t.normalized()
	var ford_r := ford_t.cross(Vector3.UP).normalized()
	ford_y = ford_c.y
	for gz in _gd:
		for gx in _gw:
			var idx := gz * _gw + gx
			var x := TERRAIN_MIN.x + float(gx) * cell
			var z := TERRAIN_MIN.y + float(gz) * cell
			var h := _hgrid[idx]
			var px := x - POND_CENTER.x
			var pz := z - POND_CENTER.y
			var pd := sqrt(px * px + pz * pz)
			h = lerpf(pond_y - 1.3, h, smoothstep(POND_RADIUS, POND_RADIUS + 20.0, pd))
			var fx := x - ford_c.x
			var fz := z - ford_c.z
			var u := absf(fx * ford_t.x + fz * ford_t.z)
			var v := absf(fx * ford_r.x + fz * ford_r.z)
			if v < half_width + 70.0:
				var chan := (1.0 - smoothstep(3.5, 9.0, u)) * smoothstep(half_width, half_width + 6.0, v)
				h = lerpf(h, ford_y - 0.8, chan)
			if dist[idx] < 1.0e8:
				h = lerpf(road_y[idx] - 0.12, h, smoothstep(2.5, 26.0, dist[idx]))
			_hgrid[idx] = h
	_dgrid = dist
	_build_terrain_mesh()


func _build_terrain_mesh() -> void:
	var cell := TERRAIN_CELL
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(_gw * _gd)
	norms.resize(_gw * _gd)
	cols.resize(_gw * _gd)
	for gz in _gd:
		for gx in _gw:
			var idx := gz * _gw + gx
			var x := TERRAIN_MIN.x + float(gx) * cell
			var z := TERRAIN_MIN.y + float(gz) * cell
			var h := _hgrid[idx]
			verts[idx] = Vector3(x, h, z)
			var hl := _hgrid[gz * _gw + maxi(gx - 1, 0)]
			var hr := _hgrid[gz * _gw + mini(gx + 1, _gw - 1)]
			var hd := _hgrid[maxi(gz - 1, 0) * _gw + gx]
			var hu := _hgrid[mini(gz + 1, _gd - 1) * _gw + gx]
			var nrm := Vector3(hl - hr, 2.0 * cell, hd - hu).normalized()
			norms[idx] = nrm
			var tint := Color(0.80, 0.95, 0.70).lerp(Color(0.78, 0.88, 0.56), clampf(h / 30.0, 0.0, 1.0))
			var wob := 0.94 + 0.06 * sin(x * 0.11) * cos(z * 0.13)
			tint = Color(tint.r * wob, tint.g * wob, tint.b * wob)
			var steep := smoothstep(0.78, 0.55, nrm.y)
			tint = tint.lerp(Color(0.62, 0.55, 0.42), steep)
			if _dgrid[idx] < 6.0:
				tint = tint.lerp(Color(0.70, 0.58, 0.40), 1.0 - smoothstep(0.0, 6.0, _dgrid[idx]))
			cols[idx] = tint
	var indices := PackedInt32Array()
	for gz in _gd - 1:
		for gx in _gw - 1:
			var i00 := gz * _gw + gx
			var i10 := i00 + 1
			var i01 := i00 + _gw
			var i11 := i01 + 1
			indices.append_array([i00, i01, i10, i10, i01, i11])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := _surface_material(&"grass")
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.08
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var body := StaticBody3D.new()
	body.name = "Terrain"
	body.collision_layer = 1
	body.set_meta(&"surface_id", &"grass")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	# Flat skirt far beyond the terrain so the map never ends in the void.
	var outer := StaticBody3D.new()
	outer.name = "OuterGround"
	outer.collision_layer = 1
	outer.set_meta(&"surface_id", &"grass")
	var ocs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 1.0, 4000)
	ocs.shape = box
	ocs.position = WORLD_CENTER + Vector3(0, -10.5, 0)
	outer.add_child(ocs)
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	var omi := MeshInstance3D.new()
	omi.mesh = plane
	omi.position = WORLD_CENTER + Vector3(0, -10.0, 0)
	var omat := _surface_material(&"grass")
	omat.uv1_triplanar = true
	omat.uv1_world_triplanar = true
	omat.uv1_scale = Vector3.ONE * 0.08
	omat.cull_mode = BaseMaterial3D.CULL_BACK
	omi.material_override = omat
	outer.add_child(omi)
	add_child(outer)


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
		var tri := k / 3 * 3
		var nrm := ((verts[tri + 1] as Vector3) - (verts[tri] as Vector3)).cross((verts[tri + 2] as Vector3) - (verts[tri] as Vector3)).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		st.set_normal(nrm)
		st.set_uv(uvs[k])
		st.add_vertex(verts[k])


## Visual-only strips on the lane (no collision): dirt verges, wheel ruts, grass hump.
func _build_road_details() -> void:
	_ribbon(-1.38, -1.0, 0.006, Color(0.42, 0.35, 0.20, 0.9), false)
	_ribbon(1.0, 1.38, 0.006, Color(0.42, 0.35, 0.20, 0.9), false)
	_ribbon(-0.42, -0.2, 0.012, Color(0.26, 0.18, 0.11, 0.6), true)
	_ribbon(0.2, 0.42, 0.012, Color(0.26, 0.18, 0.11, 0.6), true)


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
			if i >= BARN_SEG - 1 and i <= BARN_SEG + BARN_SEGMENTS:
				continue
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
		_colored_multimesh("Hedges", sphere, hedges, rng, [Color(0.16, 0.38, 0.11), Color(0.22, 0.46, 0.14), Color(0.13, 0.32, 0.10)])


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

## A shallow stream across the start straight: slows the karts but washes them clean. The
## terrain carries a channel for the stream (see `_build_terrain`).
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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.55, 0.80, 0.72)
	mat.roughness = 0.05
	mat.metallic_specular = 1.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var plane := PlaneMesh.new()
	plane.size = Vector2(half_width * 2.0, FORD_LENGTH)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position.y = 0.045
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	_reserve(centerline[seg].x, centerline[seg].z, 38.0)
	# The stream itself, left and right of the road, lying in the terrain channel.
	var th := Vector3(t.x, 0.0, t.z).normalized()
	var right := th.cross(Vector3.UP).normalized()
	for side: float in [-1.0, 1.0]:
		var bank := MeshInstance3D.new()
		var bm := PlaneMesh.new()
		bm.size = Vector2(66.0, 10.0)
		bank.mesh = bm
		bank.material_override = mat
		bank.transform = Transform3D(Basis.looking_at(th, Vector3.UP), Vector3.ZERO)
		bank.position = centerline[seg] + right * side * (half_width + 33.0)
		bank.position.y = ford_y - 0.18
		add_child(bank)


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
		var pos := _road_pos(seg, lateral) + Vector3.UP * 0.02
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


# --- Drive-through barn and jump ---------------------------------------------------------------

func _solid_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, collide := false, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _flat_material(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.set_meta(&"surface_id", &"wood")
		body.position = pos
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		parent.add_child(body)


## The road leads straight through a big red barn (walls with white bracing, gabled roof, lamps).
func _build_barn_tunnel() -> void:
	var a := centerline[BARN_SEG]
	var b := centerline[BARN_SEG + BARN_SEGMENTS]
	var t := b - a
	t.y = 0.0
	t = t.normalized()
	var mid := (a + b) * 0.5
	var length := Vector2(a.x - b.x, a.z - b.z).length()
	_reserve(mid.x, mid.z, length * 0.5 + 14.0)
	var root := Node3D.new()
	root.name = "BarnTunnel"
	root.transform = Transform3D(Basis.looking_at(t, Vector3.UP), mid)
	add_child(root)
	var wall_x := 11.4
	var red := Color(0.70, 0.13, 0.10)
	var white := Color(0.95, 0.93, 0.88)
	var roof := Color(0.30, 0.22, 0.18)
	var wood := Color(0.42, 0.28, 0.16)
	for side: float in [-1.0, 1.0]:
		_solid_box(root, Vector3(0.7, 9.0, length), Vector3(side * wall_x, 4.5, 0.0), red, true)
		# Diagonal white bracing on the inside and outside of each wall panel.
		var panels := 5
		for k in panels:
			var z := (float(k) + 0.5) / float(panels) * length - length * 0.5
			var pl := length / float(panels)
			var ang := atan2(7.0, pl - 1.0)
			var dlen := sqrt(7.0 * 7.0 + (pl - 1.0) * (pl - 1.0))
			for face: float in [-1.0, 1.0]:
				for dirn: float in [-1.0, 1.0]:
					_solid_box(root, Vector3(0.14, 0.32, dlen), Vector3(side * (wall_x + face * 0.42), 4.5, z), white, false, Vector3(dirn * ang, 0.0, 0.0))
			_solid_box(root, Vector3(0.18, 9.0, 0.35), Vector3(side * (wall_x - 0.4), 4.5, z - pl * 0.5), white)
			_solid_box(root, Vector3(0.18, 9.0, 0.35), Vector3(side * (wall_x + 0.4), 4.5, z - pl * 0.5), white)
		# Roof slab (gable) with overhang.
		var slope := atan2(4.0, wall_x)
		_solid_box(root, Vector3(wall_x / cos(slope) + 1.2, 0.5, length + 3.0), Vector3(side * wall_x * 0.5, 11.0 + 0.0, 0.0),
				roof, false, Vector3(0.0, 0.0, -side * slope))
	# Cross beams and lamps inside.
	for k in 5:
		var z := (float(k) + 0.5) / 5.0 * length - length * 0.5
		_solid_box(root, Vector3(wall_x * 2.0, 0.45, 0.45), Vector3(0.0, 8.4, z), wood)
	for z: float in [-length * 0.25, length * 0.25]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.0, 7.0, z)
		lamp.light_color = Color(1.0, 0.82, 0.55)
		lamp.light_energy = 2.2
		lamp.omni_range = 26.0
		root.add_child(lamp)
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.4
		sm.height = 0.8
		bulb.mesh = sm
		var em := StandardMaterial3D.new()
		em.albedo_color = Color(1.0, 0.9, 0.6)
		em.emission_enabled = true
		em.emission = Color(1.0, 0.85, 0.5)
		em.emission_energy_multiplier = 3.0
		bulb.material_override = em
		bulb.position = lamp.position + Vector3(0, 0.6, 0)
		root.add_child(bulb)
	# Gable end walls above the openings, lintels and a sign.
	for end: float in [-1.0, 1.0]:
		var zf := end * (length * 0.5)
		_solid_box(root, Vector3(wall_x * 2.0 + 0.7, 1.3, 0.8), Vector3(0.0, 8.4, zf), white)
		var prism := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(wall_x * 2.0 + 0.7, 4.2, 0.7)
		pm.left_to_right = 0.5
		prism.mesh = pm
		prism.material_override = _flat_material(red)
		prism.position = Vector3(0.0, 9.05 + 2.1, zf)
		root.add_child(prism)
		var label := Label3D.new()
		label.text = "MATSCH-SCHEUNE"
		label.font_size = 64
		label.pixel_size = 0.02
		label.outline_size = 16
		label.modulate = Color(0.98, 0.92, 0.8)
		label.outline_modulate = Color(0.3, 0.05, 0.03)
		label.position = Vector3(0.0, 11.2, zf + end * 0.45)
		if end < 0.0:
			label.rotation.y = PI
		root.add_child(label)
	# Hay bales stacked against the walls inside.
	var bales: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		for k in 8:
			var z := (float(k) + 0.5) / 8.0 * (length - 4.0) - (length - 4.0) * 0.5
			var wp := root.transform * Vector3(side * 9.9, 0.0, z)
			bales.append(Transform3D(Basis(Vector3.UP, float(k)), Vector3(wp.x, mid.y + (k % 2) * 1.45, wp.z)))
	_scatter_glb("prop_farm_hay_bale.glb", bales, 1.5)


## A wooden kicker on the descent after the big hill: the road falls away behind it.
func _build_jump() -> void:
	var i := jump_segment
	var t := tangent_at(i)
	t.y = 0.0
	t = t.normalized()
	var right := t.cross(Vector3.UP).normalized()
	var o := centerline[i] + Vector3.UP * (ROAD_Y + 0.01)
	var w := half_width * 0.9
	var ramp_len := 13.0
	var rise := 2.6
	var nl := o - right * w
	var nr := o + right * w
	var fl := nl + t * ramp_len + Vector3.UP * rise
	var fr := nr + t * ramp_len + Vector3.UP * rise
	var bl := nl + t * ramp_len
	var br := nr + t * ramp_len
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := [[nl, fl, nr], [nr, fl, fr], [nl, bl, fl], [nr, fr, br], [bl, br, fr], [bl, fr, fl]]
	for tri: Array in tris:
		var nrm := ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
		var tc := ((tri[0] as Vector3) + (tri[1] as Vector3) + (tri[2] as Vector3)) / 3.0
		var body_c := o + t * ramp_len * 0.5 + Vector3.UP * rise * 0.3
		if nrm.dot(tc - body_c) < 0.0:
			nrm = -nrm
		for v: Vector3 in tri:
			st.set_normal(nrm)
			st.add_vertex(v)
	var mat := _flat_material(Color(0.66, 0.44, 0.22))
	_static_body(st.commit(), mat, &"wood", "JumpRamp")
	# Yellow chevron stripes on the ramp surface.
	for s: float in [-0.45, 0.0, 0.45]:
		var strip := SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lift := Vector3.UP * 0.04
		var p0 := o + right * w * s - right * 0.35 + lift
		var p1 := o + right * w * s + right * 0.35 + lift
		var q0 := p0 + t * (ramp_len - 0.2) + Vector3.UP * (rise - 0.05)
		var q1 := p1 + t * (ramp_len - 0.2) + Vector3.UP * (rise - 0.05)
		for v: Vector3 in [p0, q0, p1, p1, q0, q1]:
			strip.set_normal(Vector3.UP)
			strip.add_vertex(v)
		var mi := MeshInstance3D.new()
		mi.mesh = strip.commit()
		mi.material_override = _flat_material(Color(0.98, 0.80, 0.12))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_reserve(o.x + t.x * 6.0, o.z + t.z * 6.0, 14.0)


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
	body.position = Vector3(x, terrain_y(x, z), z)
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


## Transform standing on the terrain (`pos.y` is an extra height above the ground).
func _xf(pos: Vector3, yaw: float, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(pos.x, pos.y + terrain_y(pos.x, pos.z), pos.z))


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
	for frac: float in [0.16, 0.34, 0.62, 0.78, 0.92]:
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
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## True if the terrain around `c` (within `radius`) is gentle enough for a field.
func _flat_enough(c: Vector3, radius: float) -> bool:
	var lo := terrain_y(c.x, c.z)
	var hi := lo
	for k in 8:
		var a := TAU * float(k) / 8.0
		var h := terrain_y(c.x + cos(a) * radius, c.z + sin(a) * radius)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo < 4.0


## Field mesh draped over the terrain (a grid of 5 m cells, rotated by `yaw`).
func _draped_field(c: Vector3, w: float, d: float, yaw: float, mat: Material) -> MeshInstance3D:
	var nx := maxi(2, ceili(w / 5.0))
	var nz := maxi(2, ceili(d / 5.0))
	var basis := Basis(Vector3.UP, yaw)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	for iz in nz + 1:
		for ix in nx + 1:
			var u := (float(ix) / float(nx) - 0.5) * w
			var v := (float(iz) / float(nz) - 0.5) * d
			var wp := c + basis * Vector3(u, 0.0, v)
			verts.append(Vector3(wp.x, terrain_y(wp.x, wp.z) + 0.22, wp.z))
			norms.append(Vector3.UP)
			uvs.append(Vector2((u + w * 0.5) / 4.0, (v + d * 0.5) / 4.0))
	var idx := PackedInt32Array()
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			idx.append_array([a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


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
		if not _spot_free(c.x, c.z, r) or not _flat_enough(c, r * 0.7):
			continue
		_reserve(c.x, c.z, r)
		var yaw := rng.randf() * PI
		var ftype: Dictionary = FIELD_TYPES[made % FIELD_TYPES.size()]
		var mi := _draped_field(c, w, d, yaw, _stripe_material(ftype["a"], ftype["b"], w, d))
		mi.name = "Field%d" % made
		add_child(mi)
		var basis := Basis(Vector3.UP, yaw)
		if bool(ftype["corn"]):
			var u := -w * 0.5 + 3.0
			while u < w * 0.5 - 3.0:
				var v := -d * 0.5 + 3.0
				while v < d * 0.5 - 3.0:
					var local := Vector3(u + rng.randf_range(-0.5, 0.5), 0.0, v + rng.randf_range(-0.5, 0.5))
					var sc := rng.randf_range(0.85, 1.3)
					var wp := c + basis * local
					wp.y = terrain_y(wp.x, wp.z) + 1.3 * sc
					corn.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, sc, 1.0)), wp))
					v += 1.1
				u += 2.2
		elif rng.randf() < 0.6:
			scarecrows.append(_xf(c, rng.randf() * TAU))
		made += 1
	_scatter_glb("prop_farm_scarecrow.glb", scarecrows, 3.0)
	if not corn.is_empty():
		var stalk := CylinderMesh.new()
		stalk.top_radius = 0.07
		stalk.bottom_radius = 0.16
		stalk.height = 2.6
		stalk.radial_segments = 5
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


# --- Pond -------------------------------------------------------------------------------

func _build_pond() -> void:
	var c := Vector3(POND_CENTER.x, pond_y, POND_CENTER.y)
	var r := POND_RADIUS
	_reserve(c.x, c.z, r + 6.0)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = r + 2.0
	wm.bottom_radius = r + 2.0
	wm.height = 0.02
	wm.radial_segments = 32
	water.mesh = wm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.52, 0.78, 0.85)
	mat.roughness = 0.05
	mat.metallic_specular = 1.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.material_override = mat
	water.position = c
	add_child(water)
	# Reeds and rocks around the shore.
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var reeds: Array[Transform3D] = []
	for k in 46:
		var a := rng.randf() * TAU
		var dist := r + rng.randf_range(0.0, 3.5)
		var sc := rng.randf_range(0.8, 1.4)
		var px := c.x + cos(a) * dist
		var pz := c.z + sin(a) * dist
		reeds.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, sc, 1.0)), Vector3(px, maxf(terrain_y(px, pz), c.y) + 0.9 * sc, pz)))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.04
	stem.bottom_radius = 0.07
	stem.height = 1.8
	stem.radial_segments = 5
	stem.rings = 1
	_colored_multimesh("Reeds", stem, reeds, rng, [Color(0.30, 0.45, 0.16), Color(0.42, 0.34, 0.14)])
	var rocks: Array[Transform3D] = []
	for k in 8:
		var a := rng.randf() * TAU
		rocks.append(_xf(Vector3(c.x + cos(a) * (r + 4.0), 0.0, c.z + sin(a) * (r + 4.0)), rng.randf() * TAU, rng.randf_range(0.8, 1.6)))
	_scatter_glb("prop_farm_rock_small.glb", rocks, 1.2)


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
		if absi(seg - shortcut_from) < SHORTCUT_SEGMENTS + 3 or absi(seg - ford_seg) < 4 or seg < 16 or seg > n - 10:
			continue
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var right := tangent_at(seg).cross(Vector3.UP).normalized()
		var base := _road_pos(seg, side * (half_width - 1.6))
		var kind: DestructibleProp.Kind = kinds[c % kinds.size()]
		var amount := 3 if kind != DestructibleProp.Kind.HAY_BALE else 2
		for k in amount:
			var off := tangent_at(seg) * (float(k) * 1.4) + right * rng.randf_range(-0.4, 0.4)
			_add_prop(kind, base + off + Vector3.UP * 0.6, rng.randf() * TAU)
	# A stack of crates on top of each other near the start for fun.
	var start_right := tangent_at(0).cross(Vector3.UP).normalized()
	for level in 3:
		_add_prop(DestructibleProp.Kind.CRATE, centerline[3] + start_right * (half_width - 1.4) + Vector3.UP * (0.55 + level * 1.0), 0.0)
