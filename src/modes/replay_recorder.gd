class_name ReplayRecorder
extends Node
## Records all karts at 30 Hz while the race runs (position + rotation quaternion, 7 floats per
## kart). ReplayDirector plays the data back with TV cameras.

const RATE := 30.0

var race: RaceManager
var karts: Array[KartBody] = []
var frames: Array[PackedFloat32Array] = []

var _next_t := 0.0


func _physics_process(_delta: float) -> void:
	if race == null or race.state != RaceManager.State.RACING:
		return
	while race.race_time >= _next_t:
		var f := PackedFloat32Array()
		for k in karts:
			var q := k.global_transform.basis.get_rotation_quaternion()
			var p := k.global_position
			f.append_array(PackedFloat32Array([p.x, p.y, p.z, q.x, q.y, q.z, q.w]))
		frames.append(f)
		_next_t += 1.0 / RATE
