class_name TwistGate
extends Node3D
## Barrier of a twist-dependent shortcut (mesh `Deco_switch_*` of the track file). Open: sunk into the
## ground. Closed: raised across the lane. Karts are never stopped dead: they break through, but lose
## their speed and their boost, so a closed shortcut costs more time than it saves.

const EASE_SPEED := 1.5
const ENTRY_KEEP := 0.4
const MIN_SPEED := 8.0
const DRAG := 2.0
const SENSOR_SIZE := Vector3(11.0, 2.4, 1.6)

var is_open := true

var _mesh: Node3D
var _rest_y := 0.0
var _raise := 2.2
var _amount := 0.0          # 0 = sunk, 1 = raised
var _sensor: Area3D
var _inside: Dictionary = {}


func setup(mesh: Node3D, xf: Transform3D, raise_m: float) -> void:
	name = "ShortcutGate"
	transform = xf
	_mesh = mesh
	_rest_y = mesh.position.y
	_raise = raise_m
	_sensor = Area3D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = TrackTwist.KART_LAYER
	_sensor.position = Vector3.UP * raise_m
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SENSOR_SIZE
	cs.shape = box
	_sensor.add_child(cs)
	add_child(_sensor)


func set_open(value: bool) -> void:
	is_open = value


func _physics_process(delta: float) -> void:
	var want := 0.0 if is_open else 1.0
	if not is_equal_approx(_amount, want):
		_amount = move_toward(_amount, want, delta * EASE_SPEED)
		_mesh.position.y = _rest_y + _raise * _amount
	if _amount < 0.9:
		_inside.clear()
		return
	var now := {}
	for b in _sensor.get_overlapping_bodies():
		var kart := b as KartBody
		if kart == null:
			continue
		var id := kart.get_instance_id()
		now[id] = true
		var speed := kart.linear_velocity.length()
		kart.boost_time = 0.0
		if not _inside.has(id):
			EventBus.sfx_requested.emit(&"prop_break", global_position)
			if speed > MIN_SPEED:
				kart.linear_velocity *= maxf(ENTRY_KEEP, MIN_SPEED / speed)
		elif speed > MIN_SPEED:
			kart.linear_velocity *= maxf(1.0 - DRAG * delta, MIN_SPEED / speed)
	_inside = now
