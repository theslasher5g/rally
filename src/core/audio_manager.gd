extends Node
## Creates the audio bus structure at startup (Master / Music / SFX / Engine / UI / Voice)
## and provides simple helpers. Engine, music-layer and voice logic come in later milestones.

const BUSES: Array[String] = ["Music", "SFX", "Engine", "UI", "Voice"]


func _ready() -> void:
	ensure_buses()
	# Settings loaded before the buses existed; re-apply saved volumes now.
	Settings.apply_all()


func ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


## Plays a one-shot sound on the given bus. Returns the player, or null if the sound is missing.
func play_oneshot(stream: AudioStream, bus := "SFX", position: Variant = null) -> Node:
	if stream == null:
		return null
	var player: Node
	if position is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.bus = bus
		p3.finished.connect(p3.queue_free)
		add_child(p3)
		p3.global_position = position
		p3.play()
		player = p3
	else:
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.bus = bus
		p.finished.connect(p.queue_free)
		add_child(p)
		p.play()
		player = p
	return player
