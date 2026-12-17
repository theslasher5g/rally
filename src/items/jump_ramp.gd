class_name JumpRamp
extends ItemProjectile
## Folding ramp dropped ahead of the kart. Any kart (also the owner and opponents) that drives
## over it is launched; it stays on the track until it expires.

const LAUNCH_SPEED := 8.5
const KART_COOLDOWN := 1.5

var _cooldowns: Dictionary = {}     # kart_id -> seconds until it can be launched again


func _init() -> void:
	item_id = &"jump_ramp"
	color = Color(0.95, 0.75, 0.2)
	lifetime = 30.0
	hit_radius = 1.8
	owner_grace = 0.0
	reflectable = false


func _ready() -> void:
	super._ready()
	snap_to_ground(0.15)


func _step(delta: float) -> void:
	for id in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)


func _on_kart_hit(kart: KartBody) -> void:
	if _cooldowns.has(kart.kart_id):
		return
	_cooldowns[kart.kart_id] = KART_COOLDOWN
	var v := kart.linear_velocity
	v.y = maxf(v.y, LAUNCH_SPEED)
	kart.linear_velocity = v
	kart.grant_boost(0.6)
	EventBus.comic_popup_requested.emit(&"whoosh", kart.global_position + Vector3.UP * 1.5)


func _placeholder_visual() -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.0, 0.2, 3.4)
	mi.mesh = mesh
	mi.rotation_degrees.x = 12.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	var holder := Node3D.new()
	holder.add_child(mi)
	return holder
