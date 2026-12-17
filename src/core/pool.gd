extends Node
## Generic object pool for particles, projectiles and decals.
## Pooled scenes may implement `on_pool_acquire()` / `on_pool_release()`.

var _scenes: Dictionary = {}   # StringName -> PackedScene
var _free: Dictionary = {}     # StringName -> Array[Node]
var _live: Dictionary = {}     # StringName -> int


## Registers a scene under a key and optionally pre-warms `prewarm` instances.
func register(key: StringName, scene: PackedScene, prewarm := 0) -> void:
	_scenes[key] = scene
	if not _free.has(key):
		_free[key] = []
		_live[key] = 0
	for i in prewarm:
		var node := scene.instantiate()
		node.set_meta(&"pool_key", key)
		_free[key].append(node)


func acquire(key: StringName, parent: Node) -> Node:
	if not _scenes.has(key):
		push_error("Pool: unknown key '%s'" % key)
		return null
	var node: Node
	var free_list: Array = _free[key]
	if free_list.is_empty():
		node = _scenes[key].instantiate()
		node.set_meta(&"pool_key", key)
	else:
		node = free_list.pop_back()
	if node.get_parent():
		node.get_parent().remove_child(node)
	parent.add_child(node)
	_live[key] += 1
	if node.has_method("on_pool_acquire"):
		node.on_pool_acquire()
	return node


func release(node: Node) -> void:
	if not node.has_meta(&"pool_key"):
		node.queue_free()
		return
	var key: StringName = node.get_meta(&"pool_key")
	if node.has_method("on_pool_release"):
		node.on_pool_release()
	if node.get_parent():
		node.get_parent().remove_child(node)
	_free[key].append(node)
	_live[key] = maxi(0, _live[key] - 1)


func free_count(key: StringName) -> int:
	return _free[key].size() if _free.has(key) else 0


func live_count(key: StringName) -> int:
	return _live.get(key, 0)
