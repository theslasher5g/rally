class_name Pickup
extends Node3D
## Item box or coin on the track. Collection is a distance check done by RaceManager (cheap and
## deterministic); this node only holds state and the placeholder visual.

enum Kind { ITEM_BOX, COIN }

var kind: Kind = Kind.ITEM_BOX
var radius := 2.2
var respawn_time := 4.0
var active := true
## Online client: `active` comes from host packets, no local respawn timer.
var net_driven := false

var _timer := 0.0
var _visual: Node3D


static func make(pickup_kind: Kind, pos: Vector3) -> Pickup:
	var p := Pickup.new()
	p.kind = pickup_kind
	p.position = pos
	if pickup_kind == Kind.COIN:
		p.radius = 1.8
		p.respawn_time = 12.0
	return p


func _ready() -> void:
	_visual = _build_visual()
	add_child(_visual)


func _process(delta: float) -> void:
	if _visual == null:
		return
	_visual.rotate_y(delta * (2.2 if kind == Kind.ITEM_BOX else 4.0))
	_visual.position.y = 1.2 + sin(Time.get_ticks_msec() * 0.003 + position.x) * 0.15
	_visual.visible = active


func _physics_process(delta: float) -> void:
	if net_driven:
		return
	if not active:
		_timer -= delta
		if _timer <= 0.0:
			active = true


func collect() -> void:
	active = false
	_timer = respawn_time


func _build_visual() -> Node3D:
	var holder := Node3D.new()
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	if kind == Kind.ITEM_BOX:
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 1.1
		mi.mesh = box
		mat.albedo_color = Color(1.0, 0.8, 0.15)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.55, 0.0)
		mat.emission_energy_multiplier = 0.8
	else:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.4
		cyl.bottom_radius = 0.4
		cyl.height = 0.08
		mi.mesh = cyl
		mi.rotation.x = PI * 0.5
		mat.albedo_color = Color(1.0, 0.85, 0.1)
		mat.metallic = 0.6
		mat.roughness = 0.35
	mi.material_override = mat
	holder.add_child(mi)
	CelMaterial.add_outline(holder, 0.03)
	return holder
