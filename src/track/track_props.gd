class_name TrackProps
extends RefCounted
## Seeded roadside dressing built from the delivered track GLBs (see docs/ASSET_REQUESTS.md):
##  - detail props `prop_<track>_detail_<name>_a/_b.glb` (+ `prop_common_detail_*`) are scattered as
##    pairs next to the road with MultiMeshes (cheap, no collision),
##  - landmark props `prop_<track>_<name>.glb` are placed as set pieces further out (optional).
## The seed makes every client build the identical layout (needed for online races).

const TRACK_DIR := "res://assets/tracks"
const DETAIL_INFIX := "_detail_"
const MAX_CLUSTERS := 400
## Landmarks that span or sit on the road and must not be scattered at random.
const LANDMARK_SKIP: Array[String] = ["bridge", "stream", "gate", "puddle", "arch", "skybox", "broken"]

static var _mesh_cache: Dictionary = {}     # file path -> Array[{"mesh": Mesh, "xf": Transform3D}]


## Builds the dressing node for a track. `is_blocked(seg, side) -> bool` (optional) keeps the
## shortcut clear. Returns an empty node if no assets exist.
static func build(track_id: StringName, centerline: PackedVector3Array, half_width: float,
		seed_value: int, landmarks := false, is_blocked := Callable(), ground_y := Callable()) -> Node3D:
	var root := Node3D.new()
	root.name = "TrackProps"
	var base := String(TrackDefs.base_id(track_id))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_scatter_details(root, base, centerline, half_width, rng, is_blocked, ground_y)
	if landmarks:
		_place_landmarks(root, base, centerline, half_width, rng, is_blocked, ground_y)
	return root


## File names in a directory with the `.import` / `.remap` export suffix removed.
static func list_glb(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		var fname := f.trim_suffix(".import").trim_suffix(".remap")
		if fname.ends_with(".glb") and not out.has(fname):
			out.append(fname)
	out.sort()
	return out


## Groups `..._a.glb` / `..._b.glb` into families: stem -> Array of full paths.
static func detail_families(base: String) -> Dictionary:
	var fam := {}
	for dir_id in [base, "common"]:
		var dir := "%s/%s" % [TRACK_DIR, dir_id]
		for f in list_glb(dir):
			if not f.contains(DETAIL_INFIX):
				continue
			var stem := f.trim_suffix(".glb")
			if stem.ends_with("_a") or stem.ends_with("_b"):
				stem = stem.substr(0, stem.length() - 2)
			if not fam.has(stem):
				fam[stem] = []
			fam[stem].append("%s/%s" % [dir, f])
	return fam


static func _scatter_details(root: Node3D, base: String, cl: PackedVector3Array, half_width: float,
		rng: RandomNumberGenerator, is_blocked: Callable, ground_y := Callable()) -> void:
	var fam := detail_families(base)
	if fam.is_empty() or cl.size() < 4:
		return
	var stems: Array = fam.keys()
	stems.sort()
	var xforms: Dictionary = {}                   # file path -> Array[Transform3D]
	var n := cl.size()
	var clusters := mini(n / 2, MAX_CLUSTERS)
	for c in clusters:
		# gleichmäßig über die ganze Strecke verteilt (statt reinem Zufall), damit die Dichte konstant bleibt
		var seg := int((float(c) + rng.randf()) / float(clusters) * n) % n
		var side := 1.0 if c % 2 == 0 else -1.0
		if is_blocked.is_valid() and is_blocked.call(seg, side):
			continue
		var tdir := _tangent(cl, seg)
		var right := tdir.cross(Vector3.UP).normalized()
		var stem: String = stems[rng.randi() % stems.size()]
		var origin := cl[seg] + right * side * (half_width + rng.randf_range(0.8, 5.0))
		origin.y = cl[seg].y
		for file: String in fam[stem]:
			var pos := origin + tdir * rng.randf_range(-1.2, 1.2) + right * side * rng.randf_range(0.0, 0.8)
			if ground_y.is_valid():
				pos.y = float(ground_y.call(pos.x, pos.z))
			var s := rng.randf_range(0.9, 1.25)
			pos.y -= 0.08 * s  # leicht einsinken, damit nichts schwebt
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
			if not xforms.has(file):
				xforms[file] = []
			xforms[file].append(Transform3D(basis, pos))
	for file: String in xforms:
		_add_multimesh(root, file, xforms[file])


static func _place_landmarks(root: Node3D, base: String, cl: PackedVector3Array, half_width: float,
		rng: RandomNumberGenerator, is_blocked: Callable, ground_y := Callable()) -> void:
	var prefix := "prop_%s_" % base
	var files: Array[String] = []
	for f in list_glb("%s/%s" % [TRACK_DIR, base]):
		if not f.begins_with(prefix) or f.contains(DETAIL_INFIX):
			continue
		var skip := false
		for bad in LANDMARK_SKIP:
			if f.contains(bad):
				skip = true
		if not skip:
			files.append("%s/%s/%s" % [TRACK_DIR, base, f])
	if files.is_empty() or cl.size() < 8:
		return
	var n := cl.size()
	var total := mini(files.size() * 3, 36)
	for k in total:
		var seg := int((float(k) + rng.randf()) / float(total) * n) % n
		var side := 1.0 if k % 2 == 0 else -1.0
		if is_blocked.is_valid() and is_blocked.call(seg, side):
			continue
		var right := _tangent(cl, seg).cross(Vector3.UP).normalized()
		var pos := cl[seg] + right * side * (half_width + 10.0 + rng.randf() * 14.0)
		pos.y = float(ground_y.call(pos.x, pos.z)) if ground_y.is_valid() else cl[seg].y
		var node := AssetLoader.instantiate_model(files[k % files.size()])
		node.position = pos
		node.rotation.y = rng.randf() * TAU
		root.add_child(node)


static func _add_multimesh(root: Node3D, file: String, xforms: Array) -> void:
	for part: Dictionary in _meshes_of(file):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part["mesh"]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, (xforms[i] as Transform3D) * (part["xf"] as Transform3D))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Detail_%s" % file.get_file().get_basename()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)


## Meshes of a GLB with their transform relative to the scene root (cached).
static func _meshes_of(file: String) -> Array:
	if _mesh_cache.has(file):
		return _mesh_cache[file]
	var parts: Array = []
	if ResourceLoader.exists(file):
		var scene := load(file) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			for node in inst.find_children("*", "MeshInstance3D", true, false):
				var mi := node as MeshInstance3D
				var xf := Transform3D.IDENTITY
				var cur: Node = mi
				while cur != null and cur != inst:
					xf = (cur as Node3D).transform * xf
					cur = cur.get_parent()
				parts.append({"mesh": mi.mesh, "xf": xf})
			inst.free()
	_mesh_cache[file] = parts
	return parts


static func _tangent(cl: PackedVector3Array, i: int) -> Vector3:
	var n := cl.size()
	var d := cl[posmod(i + 1, n)] - cl[posmod(i - 1, n)]
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.FORWARD
