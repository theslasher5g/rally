extends GutTest

func _make_scene() -> PackedScene:
	var n := Node3D.new()
	var s := PackedScene.new()
	s.pack(n)
	n.free()
	return s


func test_acquire_release_reuses_instances() -> void:
	var pool: Node = autofree(load("res://src/core/pool.gd").new())
	pool.register(&"test", _make_scene(), 2)
	assert_eq(pool.free_count(&"test"), 2)
	var parent: Node = autofree(Node.new())
	var a: Node = pool.acquire(&"test", parent)
	assert_eq(pool.live_count(&"test"), 1)
	pool.release(a)
	assert_eq(pool.free_count(&"test"), 2)
	var b: Node = pool.acquire(&"test", parent)
	assert_same(a, b)
	pool.release(b)
	a.free()
