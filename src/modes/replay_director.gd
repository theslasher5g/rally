class_name ReplayDirector
extends Node3D
## Plays a ReplayRecorder back by moving the (frozen) karts, and cuts between automatic TV
## cameras: chase, trackside, helicopter and low front shots. Shots favour karts that are close
## to another kart (overtakes, hits). Any accept/cancel input ends the replay.

signal finished

const SHOT_SECONDS := 4.0

var recorder: ReplayRecorder
var track_points := PackedVector3Array()
var player_kart_id := 0

var _cam: CinematicCamera
var _chase: Camera3D
var _t := 0.0
var _shot_index := 0
var _shot_left := 0.0
var _focus: KartBody
var _running := false
var _saved_freeze: Array[bool] = []


## `previous_camera` becomes current again when the replay ends.
func start(previous_camera: Camera3D) -> void:
	_chase = previous_camera
	_cam = CinematicCamera.new()
	_cam.name = "ReplayCamera"
	add_child(_cam)
	for k in recorder.karts:
		_saved_freeze.append(k.freeze)
		k.freeze = true
		k.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # posed every frame here
		k.visible = true
	_t = 0.0
	_shot_left = 0.0
	_running = true
	var hint := Label.new()
	hint.text = tr("REPLAY_HINT")
	var layer := CanvasLayer.new()
	layer.layer = 30
	hint.position = Vector2(40, 30)
	hint.add_theme_font_size_override("font_size", 30)
	layer.add_child(hint)
	add_child(layer)


func _unhandled_input(event: InputEvent) -> void:
	if _running and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_stop()


func _process(delta: float) -> void:
	if not _running:
		return
	_t += delta
	var f := _t * ReplayRecorder.RATE
	var i := int(f)
	if i + 1 >= recorder.frames.size():
		_stop()
		return
	_apply(i, f - float(i))
	_shot_left -= delta
	if _shot_left <= 0.0:
		_cut(i)


func _apply(i: int, t: float) -> void:
	var a := recorder.frames[i]
	var b := recorder.frames[i + 1]
	for n in recorder.karts.size():
		var o := n * 7
		var pa := Vector3(a[o], a[o + 1], a[o + 2])
		var pb := Vector3(b[o], b[o + 1], b[o + 2])
		var qa := Quaternion(a[o + 3], a[o + 4], a[o + 5], a[o + 6])
		var qb := Quaternion(b[o + 3], b[o + 4], b[o + 5], b[o + 6])
		recorder.karts[n].global_transform = Transform3D(Basis(qa.slerp(qb, t)), pa.lerp(pb, t))


## Picks the next shot. Even shots follow the player kart, odd ones the kart in the closest pair.
func _cut(frame: int) -> void:
	_shot_left = SHOT_SECONDS
	_focus = _player() if _shot_index % 2 == 0 else _closest_pair_kart()
	var pos := _focus.global_position
	match _shot_index % 4:
		0:   # slow close orbit
			_cam.play_orbit(_focus, SHOT_SECONDS, 8.0, 3.0, 0.15)
		1:   # trackside: fixed camera ahead of the kart, off to the side
			var at := _nearest_track_index(pos, 6)
			var side := (track_points[(at + 1) % track_points.size()] - track_points[at]).cross(Vector3.UP).normalized()
			_cam.play_look_at(track_points[at] + side * 11.0 + Vector3.UP * 2.0, _focus, SHOT_SECONDS)
		2:   # helicopter
			_cam.play_orbit(_focus, SHOT_SECONDS, 22.0, 18.0, 0.35)
		_:   # low front shot
			_cam.play_orbit(_focus, SHOT_SECONDS, 6.0, 1.2, 0.5)
	_shot_index += 1


func _player() -> KartBody:
	for k in recorder.karts:
		if k.kart_id == player_kart_id:
			return k
	return recorder.karts[0]


func _closest_pair_kart() -> KartBody:
	var best := INF
	var out := _player()
	for a in recorder.karts:
		for b in recorder.karts:
			if a == b:
				continue
			var d := a.global_position.distance_to(b.global_position)
			if d < best:
				best = d
				out = a
	return out


func _nearest_track_index(pos: Vector3, lookahead: int) -> int:
	var best := 0
	var bd := INF
	for i in track_points.size():
		var d := pos.distance_squared_to(track_points[i])
		if d < bd:
			bd = d
			best = i
	return (best + lookahead) % track_points.size()


func _stop() -> void:
	if not _running:
		return
	_running = false
	for n in recorder.karts.size():
		recorder.karts[n].freeze = _saved_freeze[n]
		recorder.karts[n].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		recorder.karts[n].reset_physics_interpolation()
	if _chase != null and is_instance_valid(_chase):
		_chase.make_current()
	_cam.queue_free()
	finished.emit()
	queue_free()
