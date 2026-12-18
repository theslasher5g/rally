class_name RallyTrack
extends Node3D
## Track of the M5 tracks, built from a `TrackDefs` def (layout, surfaces) and a `TrackDressData`
## entry (relief, terrain, scenery). Road with hills, kickers and banked corners, a textured
## terrain that wraps around it (valleys, ridges, lakes), walls, curbs, lines, an optional
## shortcut lane and the whole dressing from `TrackDress`. Every client builds the identical
## world from the track id (nothing here uses global randomness).

const HALF_WIDTH := 8.0
const ROAD_Y := 0.02
const SEGMENT_SPACING := 10.0
const WALL_HEIGHT := 1.6
const SHORTCUT_SEGMENTS := 9
const SHORTCUT_WIDTH := 6.5
const LAMP_EVERY := 6                  # segments between two lamps
const TERRAIN_CELL := 8.0
const TERRAIN_MARGIN := 240.0
const ROAD_UV := 8.0                   # metres per texture tile on the road
const TEX_DIR := "res://assets/tracks/"

var track_id: StringName = &"volcano"
var def: Dictionary = {}
var dress: Dictionary = {}
var centerline := PackedVector3Array()
var banks := PackedFloat32Array()      # cross slope per segment (+ = right edge higher)
var half_width := HALF_WIDTH
var shortcut_from := 0
var shortcut_to := 0
var shortcut_side := -1.0
var shortcut_gate: StaticBody3D
var floor_level := -2.0
var water_y := -INF                    # surface of the lake / sea, -INF without water
var feature_mask := PackedByteArray()  # segments with a kicker or tunnel (no shortcut / banking there)
var _gate_mesh: MeshInstance3D
var _lane := PackedVector3Array()      # shortcut lane points (empty without shortcut)
var _arc := PackedFloat32Array()       # arc length at every segment
var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
# Terrain height field (also used to put scenery on the ground).
var _gx0 := 0.0
var _gz0 := 0.0
var _gnx := 0
var _gnz := 0
var _gh := PackedFloat32Array()        # height per grid vertex
var _gd := PackedFloat32Array()        # distance from the nearest road edge per grid vertex
var _poly := PackedVector2Array()      # centerline in x/z for inside/outside tests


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
	return edge_point(i, lateral)


func dir_at(frac: float) -> Vector3:
	return tangent_at(posmod(roundi(frac * float(centerline.size())), centerline.size()))


## Extra height of the banked road at a lateral offset (add to the height of the centre line).
func bank_y(frac: float, lateral: float) -> float:
	var i := posmod(roundi(frac * float(centerline.size())), centerline.size())
	return banks[i] * clampf(lateral, -half_width, half_width)


func surface_for_segment(index: int) -> StringName:
	var f := float(posmod(index, centerline.size())) / float(centerline.size())
	for r: Array in def["ranges"]:
		if f >= float(r[0]) and f < float(r[1]):
			return r[2]
	return def["road"]


## Opens or closes the shortcut (no-op on tracks without a gate).
func set_shortcut_open(open: bool) -> void:
	if shortcut_gate == null:
		return
	for c in shortcut_gate.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", open)
	shortcut_gate.visible = not open


## Height of the terrain / water-free ground at a world position (bilinear on the height field).
func ground_y(x: float, z: float) -> float:
	if _gnx == 0:
		return 0.0
	var fx := clampf((x - _gx0) / TERRAIN_CELL, 0.0, float(_gnx - 1) - 0.001)
	var fz := clampf((z - _gz0) / TERRAIN_CELL, 0.0, float(_gnz - 1) - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var h00 := _gh[iz * _gnx + ix]
	var h10 := _gh[iz * _gnx + ix + 1]
	var h01 := _gh[(iz + 1) * _gnx + ix]
	var h11 := _gh[(iz + 1) * _gnx + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


## Distance of a world position from the nearest road edge (0 on the road).
func road_distance(x: float, z: float) -> float:
	if _gnx == 0:
		return 0.0
	var ix := clampi(roundi((x - _gx0) / TERRAIN_CELL), 0, _gnx - 1)
	var iz := clampi(roundi((z - _gz0) / TERRAIN_CELL), 0, _gnz - 1)
	return _gd[iz * _gnx + ix]


func inside_loop(x: float, z: float) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(x, z), _poly)


func terrain_bounds() -> Rect2:
	return Rect2(_gx0, _gz0, float(_gnx - 1) * TERRAIN_CELL, float(_gnz - 1) * TERRAIN_CELL)


func build() -> void:
	for c in get_children():
		c.queue_free()
	shortcut_gate = null
	_tex_cache.clear()
	_mat_cache.clear()
	def = TrackDefs.resolve(track_id)
	dress = TrackDressData.get_dress(TrackDefs.base_id(track_id))
	half_width = def.get("half_width", HALF_WIDTH)
	var flat := TrackSpline.build_centerline(TrackDefs.control_points(def), SEGMENT_SPACING)
	var n := flat.size()
	var ys := TrackRelief.heights(dress.get("relief", {}), n)
	centerline = flat
	for i in n:
		centerline[i].y = ys[i]
	_poly.clear()
	for p in centerline:
		_poly.append(Vector2(p.x, p.z))
	_arc.resize(n)
	var acc := 0.0
	for i in n:
		_arc[i] = acc
		acc += centerline[i].distance_to(centerline[(i + 1) % n])
	_mark_features(n)
	var rel: Dictionary = dress.get("relief", {})
	banks = TrackRelief.banks(centerline, float(rel.get("bank", 1.1)), float(rel.get("max_bank", 0.2)), feature_mask)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(track_id))
	if def["shortcut"] != &"":
		_plan_shortcut()
	_build_terrain()
	_build_road()
	_build_patches()
	_build_markings()
	if def["shortcut"] != &"":
		_build_shortcut()
	_build_walls()
	var dr := TrackDress.new(self, rng)
	dr.name = "Dress"
	add_child(dr)
	dr.build()


# --- Geometry ------------------------------------------------------------------------------

## Point on the banked road surface: centre line, lateral offset in metres (+ = right).
func edge_point(index: int, lateral: float) -> Vector3:
	var n := centerline.size()
	var i := posmod(index, n)
	return centerline[i] + _right(i) * lateral + Vector3.UP * (ROAD_Y + lateral * banks[i])


func _edge(index: int, side: float) -> Vector3:
	return edge_point(index, half_width * side)


func _right(i: int) -> Vector3:
	var n := centerline.size()
	var avg := (tangent_at(posmod(i, n)) + tangent_at(posmod(i - 1, n))).normalized()
	return avg.cross(Vector3.UP).normalized()


func _row_normal(i: int) -> Vector3:
	var r := (_right(i) + Vector3.UP * banks[posmod(i, centerline.size())]).normalized()
	return r.cross(tangent_at(i)).normalized()


## Segments that carry a kicker or a tunnel: they get no banking and no shortcut.
func _mark_features(n: int) -> void:
	feature_mask.resize(n)
	feature_mask.fill(0)
	var rel: Dictionary = dress.get("relief", {})
	for j: Array in rel.get("jumps", []):
		var i0 := roundi(float(j[0]) * float(n))
		for k in range(-3, TrackRelief.KICK.size() + 4):
			feature_mask[posmod(i0 + k, n)] = 1
	for t: Dictionary in dress.get("tunnels", []):
		var i0 := roundi(float(t["at"]) * float(n))
		for k in range(-3, int(t["len"]) + 4):
			feature_mask[posmod(i0 + k, n)] = 1


func _material(color: Color, roughness := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _tex(file: String) -> Texture2D:
	if not _tex_cache.has(file):
		_tex_cache[file] = AssetLoader.load_texture(TEX_DIR + file, Vector2i(64, 64), Color(0.5, 0.5, 0.5))
	return _tex_cache[file]


## All cached surface materials (the weather twist darkens and glosses them when wet).
func wet_materials() -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	for m in _mat_cache.values():
		if m is StandardMaterial3D:
			out.append(m)
	return out


## Textured material of a surface: albedo + normal map of the track's ground texture set.
func surface_material(surface_id: StringName, uv_scale := Vector3.ONE, triplanar := false) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [surface_id, uv_scale, triplanar]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var spec: Array = TrackDressData.surface_texture(TrackDefs.base_id(track_id), surface_id)
	var base := String(TrackDefs.base_id(track_id))
	var file: String = spec[0]
	var m := StandardMaterial3D.new()
	m.roughness = 0.65  # weniger matt, näher an Astras Render
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tex_path := "%s/%s_%s.png" % [base, base, file] if file.begins_with("road_") else "%s/%s_ground_%s.png" % [base, base, file]
	m.albedo_texture = _tex(tex_path)
	m.albedo_color = spec[1]
	if not file.begins_with("road_") and ResourceLoader.exists(TEX_DIR + tex_path.replace(".png", "_normal.png")):
		m.normal_enabled = true
		m.normal_texture = _tex(tex_path.replace(".png", "_normal.png"))
		m.normal_scale = 0.7
	elif file.begins_with("road_") and ResourceLoader.exists(TEX_DIR + tex_path.replace(".png", "_normal.png")):
		m.normal_enabled = true
		m.normal_texture = _tex(tex_path.replace(".png", "_normal.png"))
	m.uv1_scale = uv_scale
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	_mat_cache[key] = m
	return m


func _static_body(mesh: Mesh, material: Material, surface_id: StringName, node_name: String, parent: Node = null) -> StaticBody3D:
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
	(parent if parent != null else self).add_child(body)
	return body


# --- Terrain -------------------------------------------------------------------------------

func _smooth_height(x: float, z: float, pts: PackedVector3Array, sigma: float) -> float:
	var wsum := 0.0
	var ysum := 0.0
	var inv := 1.0 / (2.0 * sigma * sigma)
	for p in pts:
		var dx := p.x - x
		var dz := p.z - z
		var w := exp(-(dx * dx + dz * dz) * inv)
		wsum += w
		ysum += w * p.y
	return ysum / maxf(wsum, 0.0001)


func _build_terrain() -> void:
	var cfg: Dictionary = dress.get("terrain", {})
	var n := centerline.size()
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for p in centerline:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.z))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.z))
	var margin: float = cfg.get("margin", TERRAIN_MARGIN)
	_gx0 = floorf((mn.x - margin) / TERRAIN_CELL) * TERRAIN_CELL
	_gz0 = floorf((mn.y - margin) / TERRAIN_CELL) * TERRAIN_CELL
	_gnx = int(ceilf((mx.x + margin - _gx0) / TERRAIN_CELL)) + 1
	_gnz = int(ceilf((mx.y + margin - _gz0) / TERRAIN_CELL)) + 1
	var count := _gnx * _gnz
	_gd = PackedFloat32Array()
	_gd.resize(count)
	_gd.fill(1.0e6)
	var gry := PackedFloat32Array()        # road level at the nearest road point
	gry.resize(count)
	var reach: float = cfg.get("reach", 130.0)
	# Splat every road (and shortcut lane) segment into the grid: nearest distance and level.
	for i in n:
		var a := centerline[i]
		var b := centerline[(i + 1) % n]
		var bank := banks[i]
		_splat(a, b, half_width, bank, reach, gry)
	for k in range(_lane.size() - 1):
		_splat(_lane[k], _lane[k + 1], SHORTCUT_WIDTH * 0.5, 0.0, reach, gry)
	# Low-passed road height (the terrain follows the broad hills of the road).
	var sample_pts := PackedVector3Array()
	for i in range(0, n, 3):
		sample_pts.append(centerline[i])
	var coarse := 4
	var cnx := (_gnx - 1) / coarse + 2
	var cnz := (_gnz - 1) / coarse + 2
	var coarse_h := PackedFloat32Array()
	coarse_h.resize(cnx * cnz)
	var sigma: float = cfg.get("sigma", 75.0)
	for cz in cnz:
		for cx in cnx:
			coarse_h[cz * cnx + cx] = _smooth_height(_gx0 + float(cx * coarse) * TERRAIN_CELL,
					_gz0 + float(cz * coarse) * TERRAIN_CELL, sample_pts, sigma)
	var noise := FastNoiseLite.new()
	noise.seed = hash(String(track_id)) & 0xFFFFFF
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise.frequency = float(cfg.get("freq", 0.008))
	var noise2 := FastNoiseLite.new()
	noise2.seed = noise.seed + 77
	noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise2.frequency = 0.012
	var amp: float = cfg.get("amp", 8.0)
	var follow: float = cfg.get("follow", 0.7)
	var off: float = cfg.get("off", 0.0)
	var span: float = cfg.get("span", 38.0)
	var shoulder: float = cfg.get("shoulder", 3.5)
	var ridge_from: float = cfg.get("ridge_from", 30.0)
	var ridge_slope: float = cfg.get("ridge", 0.0)
	var ridge_max: float = cfg.get("ridge_max", 40.0)
	var terrace: float = cfg.get("terrace", 0.0)
	var floor_y: float = cfg.get("floor", -2.0)
	var low_y := 1.0e6
	for p in centerline:
		low_y = minf(low_y, p.y)
	floor_y = minf(floor_y, low_y - 10.0)
	var bowl: float = cfg.get("bowl", 34.0)
	floor_level = floor_y
	var water: Dictionary = dress.get("water", {})
	if not water.is_empty():
		water_y = low_y - 1.2 + float(water.get("lift", 0.0))
		floor_y = water_y - 3.0
	var tint_a: Color = cfg.get("tint", Color.WHITE)
	var tint_b: Color = cfg.get("tint2", tint_a)
	var rock: Color = cfg.get("rock", Color(0.5, 0.5, 0.5))
	var rock_from: float = cfg.get("rock_slope", 0.8)
	_gh.resize(count)
	var colors := PackedColorArray()
	colors.resize(count)
	for iz in _gnz:
		for ix in _gnx:
			var idx := iz * _gnx + ix
			var x := _gx0 + float(ix) * TERRAIN_CELL
			var z := _gz0 + float(iz) * TERRAIN_CELL
			var dd := _gd[idx]
			var road_level := gry[idx] - 0.8
			var h := road_level
			var nz := noise.get_noise_2d(x, z)
			if dd > 0.0:
				var fx := float(ix) / float(coarse)
				var fz := float(iz) / float(coarse)
				var cx0 := int(fx)
				var cz0 := int(fz)
				var sy := lerpf(lerpf(coarse_h[cz0 * cnx + cx0], coarse_h[cz0 * cnx + cx0 + 1], fx - float(cx0)),
						lerpf(coarse_h[(cz0 + 1) * cnx + cx0], coarse_h[(cz0 + 1) * cnx + cx0 + 1], fx - float(cx0)), fz - float(cz0))
				var rise := smoothstep(0.0, span, dd - shoulder)
				var t := sy * follow + off + amp * nz * rise
				if ridge_slope > 0.0:
					var r := clampf((dd - ridge_from) * ridge_slope, 0.0, ridge_max)
					t += r * (0.75 + 0.5 * noise2.get_noise_2d(x, z))
				if terrace > 0.0:
					var q := t / terrace
					var f0 := floorf(q)
					t = (f0 + smoothstep(0.55, 0.95, q - f0)) * terrace
				# Border of the height field: a ring of hills (bowl) or a fade to the outer floor.
				var edge := minf(minf(float(ix), float(_gnx - 1 - ix)), minf(float(iz), float(_gnz - 1 - iz))) * TERRAIN_CELL
				if bowl > 0.0:
					t += bowl * (1.0 - smoothstep(0.0, 110.0, edge)) * (0.7 + 0.6 * noise2.get_noise_2d(x * 0.4, z * 0.4))
				else:
					t = lerpf(floor_y, t, smoothstep(0.0, 50.0, edge))
				h = lerpf(road_level, t, rise)
			_gh[idx] = h
			var c := tint_a.lerp(tint_b, clampf(0.5 + 0.9 * noise2.get_noise_2d(x * 1.7, z * 1.7), 0.0, 1.0))
			colors[idx] = c
	# One smoothing pass on the far terrain (keeps the road shoulders exact, removes spikes).
	var smooth := _gh.duplicate()
	for iz in range(1, _gnz - 1):
		for ix in range(1, _gnx - 1):
			var idx := iz * _gnx + ix
			if _gd[idx] < span * 0.5:
				continue
			smooth[idx] = _gh[idx] * 0.5 + 0.125 * (_gh[idx - 1] + _gh[idx + 1] + _gh[idx - _gnx] + _gh[idx + _gnx])
	_gh = smooth
	# Normals from the height field; steep slopes turn to rock.
	var normals := PackedVector3Array()
	normals.resize(count)
	for iz in _gnz:
		for ix in _gnx:
			var hl := _gh[iz * _gnx + maxi(ix - 1, 0)]
			var hr := _gh[iz * _gnx + mini(ix + 1, _gnx - 1)]
			var hd := _gh[maxi(iz - 1, 0) * _gnx + ix]
			var hu := _gh[mini(iz + 1, _gnz - 1) * _gnx + ix]
			var nrm := Vector3(hl - hr, 2.0 * TERRAIN_CELL, hd - hu).normalized()
			var idx := iz * _gnx + ix
			normals[idx] = nrm
			var steep := smoothstep(rock_from, rock_from + 0.2, 1.0 - nrm.y)
			colors[idx] = colors[idx].lerp(rock, steep * float(cfg.get("rock_amount", 0.85)))
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(count)
	uvs.resize(count)
	for iz in _gnz:
		for ix in _gnx:
			var idx := iz * _gnx + ix
			var x := _gx0 + float(ix) * TERRAIN_CELL
			var z := _gz0 + float(iz) * TERRAIN_CELL
			verts[idx] = Vector3(x, _gh[idx], z)
			uvs[idx] = Vector2(x, z) / 18.0
	var indices := PackedInt32Array()
	indices.resize((_gnx - 1) * (_gnz - 1) * 6)
	var w := 0
	for iz in _gnz - 1:
		for ix in _gnx - 1:
			var a := iz * _gnx + ix
			var b := a + 1
			var c := a + _gnx
			var d := c + 1
			indices[w] = a
			indices[w + 1] = b
			indices[w + 2] = c
			indices[w + 3] = b
			indices[w + 4] = d
			indices[w + 5] = c
			w += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var base_surface: StringName = cfg.get("surface", def["base"])
	var mat := surface_material(base_surface, Vector3.ONE * float(cfg.get("uv", 0.085)), true)
	mat = mat.duplicate()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var body := _static_body(mesh, mat, def["base"], "Terrain")
	(body.get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Outer floor so the horizon is never empty, and water in the low areas.
	var big := 5000.0
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(big, big)
	var fm := MeshInstance3D.new()
	fm.name = "OuterFloor"
	fm.mesh = floor_mesh
	fm.position = Vector3((mn.x + mx.x) * 0.5, floor_y - 0.3, (mn.y + mx.y) * 0.5)
	var fmat := mat.duplicate() as StandardMaterial3D
	fmat.vertex_color_use_as_albedo = false
	fmat.albedo_color = (cfg.get("tint", Color.WHITE) as Color).lerp(rock, 0.25)
	fm.material_override = fmat
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fm)
	if not water.is_empty():
		var wm := MeshInstance3D.new()
		wm.name = "Water"
		var pm := PlaneMesh.new()
		pm.size = Vector2((mx.x - mn.x) + 2.0 * margin + 400.0, (mx.y - mn.y) + 2.0 * margin + 400.0)
		pm.subdivide_width = 16
		pm.subdivide_depth = 16
		wm.mesh = pm
		wm.position = Vector3((mn.x + mx.x) * 0.5, water_y, (mn.y + mx.y) * 0.5)
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = water.get("color", Color(0.15, 0.45, 0.7, 0.85))
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		wmat.roughness = 0.12
		wmat.metallic = 0.1
		wmat.metallic_specular = 0.9
		wm.material_override = wmat
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wm)


## Writes distance / road level of one road segment (a -> b, 3D) into the height-field arrays.
func _splat(a: Vector3, b: Vector3, hw: float, bank: float, reach: float, gry: PackedFloat32Array) -> void:
	var lo_x := minf(a.x, b.x) - reach - hw
	var hi_x := maxf(a.x, b.x) + reach + hw
	var lo_z := minf(a.z, b.z) - reach - hw
	var hi_z := maxf(a.z, b.z) + reach + hw
	var ix0 := maxi(0, int(floorf((lo_x - _gx0) / TERRAIN_CELL)))
	var ix1 := mini(_gnx - 1, int(ceilf((hi_x - _gx0) / TERRAIN_CELL)))
	var iz0 := maxi(0, int(floorf((lo_z - _gz0) / TERRAIN_CELL)))
	var iz1 := mini(_gnz - 1, int(ceilf((hi_z - _gz0) / TERRAIN_CELL)))
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var len2 := maxf(ab.length_squared(), 0.0001)
	var dir := ab.normalized()
	var right := Vector2(-dir.y, dir.x)      # Vector3.cross(UP) of (dx, 0, dz) is (-dz, 0, dx)
	for iz in range(iz0, iz1 + 1):
		for ix in range(ix0, ix1 + 1):
			var px := _gx0 + float(ix) * TERRAIN_CELL - a.x
			var pz := _gz0 + float(iz) * TERRAIN_CELL - a.z
			var t := clampf((px * ab.x + pz * ab.y) / len2, 0.0, 1.0)
			var qx := px - ab.x * t
			var qz := pz - ab.y * t
			var d := sqrt(qx * qx + qz * qz)
			var dd := maxf(d - hw, 0.0)
			var idx := iz * _gnx + ix
			if dd < _gd[idx]:
				_gd[idx] = dd
				var lat := clampf(qx * right.x + qz * right.y, -hw, hw)
				gry[idx] = lerpf(a.y, b.y, t) + ROAD_Y + lat * bank


# --- Road ----------------------------------------------------------------------------------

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


## Einzelne Hindernisfelder (Sand o. ä.) auf der Fahrlinie: nie breiter als ein Teil der Strasse,
## abwechselnd links/mitte/rechts, damit man ihnen ausweichen kann statt hindurchzufahren.
func _build_patches() -> void:
	var n := centerline.size()
	var idx := 0
	for p: Array in def.get("patches", []):
		var count: int = p[3]
		for k in count:
			var f := lerpf(float(p[0]), float(p[1]), (float(k) + 0.5) / float(count))
			var side: float = [-0.42, 0.0, 0.42][(idx + k) % 3]
			var half: float = 0.30 if absf(side) < 0.01 else 0.34
			_build_patch(roundi(f * float(n)), 2, side * half_width, half * half_width, p[2], idx + k)
		idx += count


func _build_patch(seg: int, len_segs: int, lat: float, half: float, surface_id: StringName, num: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := Vector3.UP * 0.04
	for i in range(seg, seg + len_segs):
		var l0 := edge_point(i, lat - half) + lift
		var r0 := edge_point(i, lat + half) + lift
		var l1 := edge_point(i + 1, lat - half) + lift
		var r1 := edge_point(i + 1, lat + half) + lift
		var n0 := _row_normal(i)
		var n1 := _row_normal(i + 1)
		var v0 := float(i - seg) * SEGMENT_SPACING / ROAD_UV
		var v1 := float(i - seg + 1) * SEGMENT_SPACING / ROAD_UV
		var u1 := half * 2.0 / ROAD_UV
		for q: Array in [[l0, Vector2(0, v0), n0], [l1, Vector2(0, v1), n1], [r0, Vector2(u1, v0), n0],
				[r0, Vector2(u1, v0), n0], [l1, Vector2(0, v1), n1], [r1, Vector2(u1, v1), n1]]:
			st.set_normal(q[2])
			st.set_uv(q[1])
			st.add_vertex(q[0])
	st.generate_tangents()
	_static_body(st.commit(), surface_material(surface_id), surface_id, "Patch_%s_%d" % [surface_id, num])


func _build_stretch(from_seg: int, to_seg: int, surface_id: StringName) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u1 := half_width * 2.0 / ROAD_UV
	for i in range(from_seg, to_seg):
		var l0 := _edge(i, -1.0)
		var r0 := _edge(i, 1.0)
		var l1 := _edge(i + 1, -1.0)
		var r1 := _edge(i + 1, 1.0)
		var v0 := _arc[i % centerline.size()] / ROAD_UV
		var v1 := v0 + centerline[i % centerline.size()].distance_to(centerline[(i + 1) % centerline.size()]) / ROAD_UV
		var n0 := _row_normal(i)
		var n1 := _row_normal(i + 1)
		var quad := [[l0, Vector2(0, v0), n0], [l1, Vector2(0, v1), n1], [r0, Vector2(u1, v0), n0],
				[r0, Vector2(u1, v0), n0], [l1, Vector2(0, v1), n1], [r1, Vector2(u1, v1), n1]]
		for q: Array in quad:
			st.set_normal(q[2])
			st.set_uv(q[1])
			st.add_vertex(q[0])
	st.generate_tangents()
	_static_body(st.commit(), surface_material(surface_id), surface_id, "Road_%s_%d" % [surface_id, from_seg])


## Edge lines, dashed centre line (paved roads) and red/white curbs in the sharp corners.
func _build_markings() -> void:
	var n := centerline.size()
	var paved: bool = [&"asphalt", &"cobblestone"].has(def["road"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var lift := Vector3.UP * 0.03
	for i in n:
		var surf := surface_for_segment(i)
		var turn := absf(TrackSpline.turning(centerline, i - 1, 3))
		var curb := turn > 0.22 and not feature_mask[i]
		if paved and surf == &"asphalt":
			for side: float in [-1.0, 1.0]:
				_strip(st, i, side * (half_width - 0.9), side * (half_width - 0.5), 0.0, 1.0, Color(0.95, 0.95, 0.9), lift)
			_strip(st, i, -0.12, 0.12, 0.1, 0.55, Color(0.95, 0.8, 0.2), lift)
			any = true
		if curb:
			for side: float in [-1.0, 1.0]:
				for k in 3:
					var col := Color(0.9, 0.12, 0.1) if (i * 3 + k) % 2 == 0 else Color(0.97, 0.97, 0.95)
					_strip(st, i, side * (half_width - 1.1), side * half_width, float(k) / 3.0, float(k + 1) / 3.0, col, lift * 1.5)
			any = true
	if not any:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Markings"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Flat strip on the banked road between two lateral offsets over a part (t0..t1) of segment i.
func _strip(st: SurfaceTool, i: int, lat0: float, lat1: float, t0: float, t1: float, color: Color, lift: Vector3) -> void:
	var a0 := edge_point(i, lat0).lerp(edge_point(i + 1, lat0), t0) + lift
	var a1 := edge_point(i, lat1).lerp(edge_point(i + 1, lat1), t0) + lift
	var b0 := edge_point(i, lat0).lerp(edge_point(i + 1, lat0), t1) + lift
	var b1 := edge_point(i, lat1).lerp(edge_point(i + 1, lat1), t1) + lift
	for v: Vector3 in [a0, b0, a1, a1, b0, b1]:
		st.set_color(color)
		st.set_normal(Vector3.UP)
		st.add_vertex(v)


## a-b is one edge, c-d the opposite one; triangles (a,c,b) and (b,c,d).
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, c, b, b, c, d]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)


# --- Shortcut --------------------------------------------------------------------------------

## Inside of the sharpest bend that has no kicker or tunnel: a lane that cuts the corner.
func _plan_shortcut() -> void:
	var best := -1
	var best_turn := 0.0
	var n := centerline.size()
	for i in n:
		var free := true
		for k in range(-2, SHORTCUT_SEGMENTS + 3):
			if feature_mask[posmod(i + k, n)] != 0:
				free = false
				break
		if not free:
			continue
		var t := absf(TrackSpline.turning(centerline, i, SHORTCUT_SEGMENTS))
		if t > best_turn:
			best_turn = t
			best = i
	if best < 0:
		def["shortcut"] = &""
		return
	shortcut_from = best
	shortcut_to = best + SHORTCUT_SEGMENTS
	shortcut_side = -1.0 if TrackSpline.turning(centerline, best, SHORTCUT_SEGMENTS) > 0.0 else 1.0
	var a := _edge(shortcut_from, shortcut_side * 0.55) + Vector3.UP * 0.01
	var b := _edge(shortcut_to, shortcut_side * 0.55) + Vector3.UP * 0.01
	a.y = centerline[shortcut_from].y + ROAD_Y + 0.01
	b.y = centerline[shortcut_to % centerline.size()].y + ROAD_Y + 0.01
	_lane = PackedVector3Array()
	for k in range(SHORTCUT_SEGMENTS + 1):
		_lane.append(a.lerp(b, float(k) / float(SHORTCUT_SEGMENTS)))


func _build_shortcut() -> void:
	var a := _lane[0]
	var b := _lane[_lane.size() - 1]
	var dir := (b - a).normalized()
	var side := Vector3(dir.z * -1.0, 0.0, dir.x).normalized() * SHORTCUT_WIDTH * 0.5
	var sid: StringName = def["shortcut"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var len_m := a.distance_to(b)
	for k in range(_lane.size() - 1):
		var p0 := _lane[k]
		var p1 := _lane[k + 1]
		var v0 := len_m * float(k) / float(_lane.size() - 1) / ROAD_UV
		var v1 := len_m * float(k + 1) / float(_lane.size() - 1) / ROAD_UV
		var quad := [[p0 - side, Vector2(0, v0)], [p1 - side, Vector2(0, v1)], [p0 + side, Vector2(1.0, v0)],
				[p0 + side, Vector2(1.0, v0)], [p1 - side, Vector2(0, v1)], [p1 + side, Vector2(1.0, v1)]]
		for q: Array in quad:
			st.set_normal(Vector3.UP)
			st.set_uv(q[1])
			st.add_vertex(q[0])
	st.generate_tangents()
	_static_body(st.commit(), surface_material(sid), sid, "Shortcut")
	if not def.get("gate", true) and sid != &"":
		return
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
			var a := edge_point(i, half_width * side * 1.08)
			var b := edge_point(i + 1, half_width * side * 1.08)
			var normal := (b - a).cross(Vector3.UP).normalized() * -side
			var up := Vector3.UP * WALL_HEIGHT
			var l := a.distance_to(b) / 4.0
			var wc: Color = (def["wall"] as Color).lightened(0.25 if i % 2 == 0 else 0.1)
			var mid_up := Vector3.UP * WALL_HEIGHT * 0.72
			var cap := Color(0.96, 0.96, 0.94) if i % 2 == 0 else Color(0.9, 0.2, 0.15)
			var rows := [[Vector3.ZERO, mid_up, wc], [mid_up, up, cap]]
			for rw: Array in rows:
				var q0: Vector3 = rw[0]
				var q1: Vector3 = rw[1]
				for v: Vector3 in [a + q0, a + q1, b + q0, b + q0, a + q1, b + q1]:
					st.set_normal(normal)
					st.set_color(rw[2])
					st.add_vertex(v)
	var mat := _material(Color.WHITE, 0.8)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_static_body(st.commit(), mat, &"gravel", "Walls")
