class_name SurfaceRegistry
extends RefCounted
## Looks up SurfaceType resources by id. Colliders are tagged with metadata "surface_id".

const SURFACE_DIR := "res://data/surfaces"
const DEFAULT_ID := &"asphalt"

static var _cache: Dictionary = {}
## Global ground wetness 0..1 set by a weather twist. Wet ground turns towards mud.
static var _wetness := 0.0
static var _wet_cache: Dictionary = {}


static func get_surface(id: StringName) -> SurfaceType:
	_ensure_loaded()
	if _cache.has(id):
		return _cache[id]
	return _cache.get(DEFAULT_ID, SurfaceType.new())


static func all_ids() -> Array:
	_ensure_loaded()
	return _cache.keys()


## Sets the global wetness (quantized to 5 % steps so the blended surfaces can be cached).
static func set_wetness(value: float) -> void:
	var q := roundf(clampf(value, 0.0, 1.0) * 20.0) / 20.0
	if q != _wetness:
		_wetness = q
		_wet_cache.clear()


static func wetness() -> float:
	return _wetness


## Surface with the current wetness applied (the dry surface itself when it is dry).
static func get_wet_surface(id: StringName) -> SurfaceType:
	var dry := get_surface(id)
	if _wetness <= 0.0:
		return dry
	if _wet_cache.has(id):
		return _wet_cache[id]
	var w := Weather.mud_weight(dry.id, _wetness)
	var wet := dry if w <= 0.0 else Weather.blend_surface(dry, get_surface(&"mud"), w)
	_wet_cache[id] = wet
	return wet


## Reads the surface of a collider (metadata "surface_id" on the body or its parent).
static func from_collider(collider: Object) -> SurfaceType:
	var node := collider as Node
	while node != null:
		if node.has_meta(&"surface_id"):
			return get_wet_surface(node.get_meta(&"surface_id"))
		node = node.get_parent()
	return get_wet_surface(DEFAULT_ID)


## Surface under a wheel. Bodies with the meta "patch_map" (a MudPatchMap) are only muddy in
## irregular patches: the surface blends from the base surface towards mud by the patch weight.
static func from_hit(collider: Object, pos: Vector3) -> SurfaceType:
	var node := collider as Node
	while node != null:
		if node.has_meta(&"patch_map"):
			var base := get_wet_surface(node.get_meta(&"surface_id"))
			var w: float = (node.get_meta(&"patch_map") as MudPatchMap).weight_at(pos.x, pos.z)
			if w <= 0.02:
				return base
			var patch_id: StringName = node.get_meta(&"patch_surface", &"mud")
			var s := Weather.blend_surface(base, get_surface(patch_id), w)
			if w >= 0.5:
				s.id = patch_id
			return s
		if node.has_meta(&"surface_id"):
			return get_wet_surface(node.get_meta(&"surface_id"))
		node = node.get_parent()
	return get_wet_surface(DEFAULT_ID)


static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	for file in DirAccess.get_files_at(SURFACE_DIR):
		var res_file := file.trim_suffix(".remap")
		if res_file.ends_with(".tres"):
			var res := load("%s/%s" % [SURFACE_DIR, res_file]) as SurfaceType
			if res:
				_cache[res.id] = res
	if _cache.is_empty():
		_cache[DEFAULT_ID] = SurfaceType.new()
