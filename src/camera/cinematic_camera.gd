class_name CinematicCamera
extends Camera3D
## Scripted camera shots: track intro flyover, orbit (finish, podium) and fixed TV cameras.
## Call a `play_*` method; `finished` fires when the shot ends or is skipped.

signal finished

enum Shot { NONE, FLYOVER, ORBIT, LOOK_AT }

var _shot := Shot.NONE
var _t := 0.0
var _duration := 1.0
var _points := PackedVector3Array()
var _target: Node3D
var _radius := 9.0
var _height := 3.0
var _spin := 0.8
var _center := Vector3.ZERO


func _ready() -> void:
	top_level = true
	far = 800.0


## Flies along the track centerline (about one lap in `duration` seconds), looking ahead.
func play_flyover(points: PackedVector3Array, duration: float, altitude := 22.0) -> void:
	_points = points
	_height = altitude
	_duration = duration
	_t = 0.0
	_shot = Shot.FLYOVER
	make_current()


## Circles around a node (or a fixed point when `target` is null).
func play_orbit(target: Node3D, duration: float, radius := 9.0, height := 3.0, spin := 0.8, center := Vector3.ZERO) -> void:
	_target = target
	_center = center
	_radius = radius
	_height = height
	_spin = spin
	_duration = duration
	_t = 0.0
	_shot = Shot.ORBIT
	make_current()


## Fixed camera at `pos` that keeps looking at `target` (trackside TV camera).
func play_look_at(pos: Vector3, target: Node3D, duration: float) -> void:
	global_position = pos
	_target = target
	_duration = duration
	_t = 0.0
	_shot = Shot.LOOK_AT
	make_current()


func skip() -> void:
	if _shot != Shot.NONE:
		_shot = Shot.NONE
		finished.emit()


func _process(delta: float) -> void:
	if _shot == Shot.NONE:
		return
	# Real time, so shots keep their length during slow motion.
	_t += delta / maxf(Engine.time_scale, 0.05)
	match _shot:
		Shot.FLYOVER:
			_step_flyover()
		Shot.ORBIT:
			var c := _target.global_position if _target != null and is_instance_valid(_target) else _center
			var a := _t * _spin
			global_position = c + Vector3(cos(a) * _radius, _height, sin(a) * _radius)
			look_at(c + Vector3.UP * 1.0, Vector3.UP)
		Shot.LOOK_AT:
			if _target != null and is_instance_valid(_target):
				look_at(_target.global_position + Vector3.UP * 0.8, Vector3.UP)
	if _t >= _duration:
		_shot = Shot.NONE
		finished.emit()


func _step_flyover() -> void:
	var n := _points.size()
	if n < 4:
		return
	var f := clampf(_t / _duration, 0.0, 1.0) * float(n)
	var i := int(f) % n
	var p := _points[i].lerp(_points[(i + 1) % n], f - floorf(f))
	var ahead := _points[(i + 8) % n]
	global_position = p + Vector3.UP * (_height + 6.0 * sin(_t * 1.3))
	look_at(ahead + Vector3.UP * 1.0, Vector3.UP)
