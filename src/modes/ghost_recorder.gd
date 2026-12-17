class_name GhostRecorder
extends Node
## Records the position of one kart while the race runs (time trial). Saves it when the kart
## finishes with a new best time.

const INTERVAL := 0.05

var race: RaceManager
var kart: KartBody
var track_id := "farm"
var samples := PackedFloat32Array()
var new_record := false

var _next_t := 0.0


func _ready() -> void:
	EventBus.race_finished.connect(_on_finished)


func _physics_process(_delta: float) -> void:
	if race == null or kart == null or race.state != RaceManager.State.RACING:
		return
	while race.race_time >= _next_t:
		var p := kart.global_position
		samples.append_array(PackedFloat32Array([p.x, p.y, p.z, kart.global_rotation.y]))
		_next_t += INTERVAL


func _on_finished(kart_id: int, _place: int) -> void:
	if kart == null or kart_id != kart.kart_id:
		return
	var r := race.racer_for(kart_id)
	if r != null and r.finish_time > 0.0:
		new_record = GhostStore.save_if_better(track_id, r.finish_time, samples)
