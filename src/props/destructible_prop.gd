class_name DestructibleProp
extends RigidBody3D
## Loose farm prop (hay bale, barrel, crate, fence) that is pushed around by karts and breaks
## into its pre-fractured `_broken` variant when a kart hits it fast enough. Physics layer 5.

enum Kind { HAY_BALE, BARREL, CRATE, FENCE }

const LAYER_DESTRUCTIBLE := 16        # layer 5
const LAYER_KART := 2
const MAX_DEBRIS := 80
const DEBRIS_LIFETIME := 6.0

## Per kind: file stem, mass, minimum kart speed (m/s) to break it, speed kept by the kart,
## popup word, anchored (frozen until hit) and fallback box size for missing models.
const PROFILES := {
	Kind.HAY_BALE: {"stem": "hay_bale", "mass": 120.0, "break_speed": 14.0, "keep": 0.85,
			"word": &"splat", "anchored": false, "size": Vector3(1.5, 1.3, 1.5)},
	Kind.BARREL: {"stem": "barrel", "mass": 45.0, "break_speed": 9.0, "keep": 0.93,
			"word": &"bam", "anchored": false, "size": Vector3(0.9, 0.9, 0.9)},
	Kind.CRATE: {"stem": "crate", "mass": 30.0, "break_speed": 8.0, "keep": 0.95,
			"word": &"wham", "anchored": false, "size": Vector3(1.0, 1.0, 1.0)},
	Kind.FENCE: {"stem": "fence", "mass": 60.0, "break_speed": 7.0, "keep": 0.97,
			"word": &"wham", "anchored": true, "size": Vector3(3.0, 1.3, 0.25)},
}

static var _debris_alive := 0

signal broken(kind: int, position: Vector3)

var kind: Kind = Kind.CRATE
var is_broken := false
var _visual: Node3D
var _local_box := AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)


static func make(prop_kind: Kind, xform: Transform3D) -> DestructibleProp:
	var p := DestructibleProp.new()
	p.kind = prop_kind
	p.transform = xform
	p.name = "%s" % String(PROFILES[prop_kind]["stem"]).capitalize().replace(" ", "")
	return p


static func model_path(prop_kind: Kind, broken_variant: bool) -> String:
	var stem: String = PROFILES[prop_kind]["stem"]
	return "res://assets/tracks/farm/prop_farm_%s%s.glb" % [stem, "_broken" if broken_variant else ""]


## Speed (m/s) at which this kind breaks.
static func break_speed_for(prop_kind: Kind) -> float:
	return PROFILES[prop_kind]["break_speed"]


func _ready() -> void:
	var prof: Dictionary = PROFILES[kind]
	collision_layer = LAYER_DESTRUCTIBLE
	collision_mask = 1 | LAYER_KART | LAYER_DESTRUCTIBLE
	mass = prof["mass"]
	_visual = _load_model(false, prof["size"])
	add_child(_visual)
	_local_box = _model_aabb(_visual)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = _local_box.size
	cs.shape = box
	cs.position = _local_box.get_center()
	add_child(cs)
	if prof["anchored"]:
		freeze = true
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	# A slightly larger sensor reports karts even while the body is frozen.
	var sensor := Area3D.new()
	sensor.name = "Sensor"
	sensor.collision_layer = 0
	sensor.collision_mask = LAYER_KART
	var scs := CollisionShape3D.new()
	var sbox := BoxShape3D.new()
	sbox.size = _local_box.size + Vector3.ONE * 0.3
	scs.shape = sbox
	scs.position = _local_box.get_center()
	sensor.add_child(scs)
	add_child(sensor)
	sensor.body_entered.connect(_on_sensor_body_entered)


func _load_model(broken_variant: bool, size: Vector3) -> Node3D:
	var path := model_path(kind, broken_variant)
	var node := AssetLoader.instantiate_model(path, size)
	return node


func _model_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var box := _relative_transform(root, m) * m.get_aabb()
		result = box if first else result.merge(box)
		first = false
	if first:
		return AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)
	return result


## Transform of `node` relative to `root` (works before both are inside the tree).
func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _on_sensor_body_entered(body: Node3D) -> void:
	var kart := body as KartBody
	if kart == null or is_broken:
		return
	var speed := kart.linear_velocity.length()
	if speed < break_speed_for(kind):
		return
	smash(kart.linear_velocity, kart)


## Breaks the prop. `impulse_velocity` is the velocity of whatever hit it.
func smash(impulse_velocity: Vector3, kart: KartBody = null) -> void:
	if is_broken:
		return
	is_broken = true
	var prof: Dictionary = PROFILES[kind]
	var origin := global_transform
	var pieces := _load_model(true, prof["size"])
	get_parent().add_child(pieces)
	pieces.global_transform = origin
	_spawn_debris(pieces, impulse_velocity)
	pieces.queue_free()
	if kart != null:
		var keep: float = prof["keep"]
		kart.linear_velocity *= keep
	EventBus.comic_popup_requested.emit(prof["word"], origin.origin + Vector3.UP * 0.8)
	EventBus.sfx_requested.emit(&"prop_break", origin.origin)
	broken.emit(kind, origin.origin)
	queue_free()


func _spawn_debris(pieces: Node3D, hit_velocity: Vector3) -> void:
	var parent := get_parent()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(global_position.x * 73.0 + global_position.z * 31.0)
	var meshes := pieces.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		if _debris_alive >= MAX_DEBRIS:
			return
		var src := mi as MeshInstance3D
		var body := RigidBody3D.new()
		body.collision_layer = 0
		body.collision_mask = 1
		body.mass = 2.0
		var mesh_copy := MeshInstance3D.new()
		mesh_copy.mesh = src.mesh
		body.add_child(mesh_copy)
		var cs := CollisionShape3D.new()
		var aabb := src.get_aabb()
		var shape := BoxShape3D.new()
		shape.size = aabb.size.max(Vector3.ONE * 0.08)
		cs.shape = shape
		cs.position = aabb.get_center()
		body.add_child(cs)
		parent.add_child(body)
		body.global_transform = src.global_transform
		var spread := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.5, 1.5), rng.randf_range(-1, 1))
		body.linear_velocity = hit_velocity * 0.45 + spread * 3.0
		body.angular_velocity = Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		_debris_alive += 1
		var tw := body.create_tween()
		tw.tween_interval(DEBRIS_LIFETIME)
		tw.tween_property(body, "scale", Vector3.ONE * 0.05, 0.6)
		tw.tween_callback(_free_debris.bind(body))


static func _free_debris(body: Node) -> void:
	_debris_alive = maxi(0, _debris_alive - 1)
	if is_instance_valid(body):
		body.queue_free()
