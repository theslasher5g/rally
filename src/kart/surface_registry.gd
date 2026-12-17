class_name SurfaceRegistry
extends RefCounted
## Looks up SurfaceType resources by id. Colliders are tagged with metadata "surface_id".

const SURFACE_DIR := "res://data/surfaces"
const DEFAULT_ID := &"asphalt"

static var _cache: Dictionary = {}


static func get_surface(id: StringName) -> SurfaceType:
	_ensure_loaded()
	if _cache.has(id):
		return _cache[id]
	return _cache.get(DEFAULT_ID, SurfaceType.new())


static func all_ids() -> Array:
	_ensure_loaded()
	return _cache.keys()


## Reads the surface of a collider (metadata "surface_id" on the body or its parent).
static func from_collider(collider: Object) -> SurfaceType:
	var node := collider as Node
	while node != null:
		if node.has_meta(&"surface_id"):
			return get_surface(node.get_meta(&"surface_id"))
		node = node.get_parent()
	return get_surface(DEFAULT_ID)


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
