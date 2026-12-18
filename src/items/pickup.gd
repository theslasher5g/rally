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

const BOX_SIZE := 1.3   # longest edge of the item box model (m)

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
		var path := AssetLoader.item_model_path("box")
		if AssetLoader.has_asset(path):
			var model := AssetLoader.instantiate_model(path, Vector3.ONE * 1.1)
			holder.add_child(model)
			_fit_model(model, BOX_SIZE)
			return holder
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


## Scales the model so its longest edge is `size` and centres it on the holder origin.
func _fit_model(model: Node3D, size: float) -> void:
	var aabb := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b := model.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	if first or aabb.get_longest_axis_size() < 0.001:
		return
	var k := size / aabb.get_longest_axis_size()
	model.scale = Vector3.ONE * k
	model.position = -(aabb.position + aabb.size * 0.5) * k
