class_name BattleArena
extends Node3D
## Graybox battle arena: a round, walled disc with a central pillar and a few crates. It exposes
## a ring `centerline` so RaceManager (items, respawns, bots, pickups) works unchanged; laps are
## set so high that nobody ever finishes - BattleMode ends the match.

const SEGMENTS := 64
const RING_RADIUS := 75.0
const HALF_WIDTH := 50.0
const FLOOR_RADIUS := 130.0
const WALL_HEIGHT := 3.0
const BASE_X := 100.0          # capture-the-flag bases at (+-BASE_X, 0, 0)

var centerline: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	for i in SEGMENTS:
		var t := TAU * float(i) / float(SEGMENTS)
		centerline.append(Vector3(RING_RADIUS * cos(t), 0.0, -RING_RADIUS * sin(t)))
	_build_floor()
	_build_walls()
	_build_pillar(Vector3.ZERO, 12.0)
	for p in [Vector3(35, 0, 30), Vector3(-35, 0, -30), Vector3(-30, 0, 38), Vector3(32, 0, -36)]:
		_build_crate(p)


static func base_position(team: int) -> Vector3:
	return Vector3(BASE_X if team == 0 else -BASE_X, 0.0, 0.0)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _static_body(node_name: String, surface := &"asphalt") -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = node_name
	b.collision_layer = 1
	b.set_meta(&"surface_id", surface)
	add_child(b)
	return b


func _build_floor() -> void:
	var body := _static_body("Floor", &"dirt")
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = FLOOR_RADIUS
	shape.height = 1.0
	cs.shape = shape
	cs.position.y = -0.5
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = FLOOR_RADIUS
	mesh.bottom_radius = FLOOR_RADIUS
	mesh.height = 1.0
	mi.mesh = mesh
	mi.position.y = -0.5
	mi.material_override = _mat(Color(0.52, 0.4, 0.28))
	body.add_child(mi)


func _build_walls() -> void:
	var body := _static_body("Walls")
	var seg_len := TAU * FLOOR_RADIUS / 48.0 + 0.5
	for i in 48:
		var a := TAU * float(i) / 48.0
		var pos := Vector3(cos(a) * FLOOR_RADIUS, WALL_HEIGHT * 0.5, sin(a) * FLOOR_RADIUS)
		var xf := Transform3D(Basis(Vector3.UP, -a), pos)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.5, WALL_HEIGHT, seg_len)
		cs.shape = box
		cs.transform = xf
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		mi.mesh = bm
		mi.transform = xf
		mi.material_override = _mat(Color(0.8, 0.25, 0.2) if i % 2 == 0 else Color(0.95, 0.95, 0.9))
		body.add_child(mi)


func _build_pillar(at: Vector3, radius: float) -> void:
	var body := _static_body("Pillar")
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 8.0
	cs.shape = shape
	cs.position = at + Vector3.UP * 4.0
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 8.0
	mi.mesh = mesh
	mi.position = cs.position
	mi.material_override = _mat(Color(0.35, 0.35, 0.42))
	body.add_child(mi)


func _build_crate(at: Vector3) -> void:
	var body := _static_body("Crate")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 3, 6)
	cs.shape = box
	cs.position = at + Vector3.UP * 1.5
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mi.mesh = bm
	mi.position = cs.position
	mi.material_override = _mat(Color(0.7, 0.5, 0.25))
	body.add_child(mi)
