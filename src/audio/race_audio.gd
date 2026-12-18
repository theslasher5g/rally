class_name RaceAudio
extends Node
## Add to a race scene after the karts exist: attaches KartAudio (engine, surface, drift) to every
## kart, starts the track music and cleans up when the scene is left.

@export var track_id: StringName = &"farm"
@export var laps := 3


func _ready() -> void:
	for n in get_tree().get_nodes_in_group(&"karts"):
		var kart := n as KartBody
		if kart == null or kart.get_node_or_null("KartAudio") != null:
			continue
		var ka := KartAudio.new()
		ka.name = "KartAudio"
		ka.kart = kart
		kart.add_child(ka)
		var vs: StringName = kart.driver.voice_set if kart.driver != null else &"default"
		AudioManager.voice.set_driver(kart.kart_id, vs, kart.driver.display_key if kart.driver != null else "")
	AudioManager.music.start_track(track_id, laps)


func _exit_tree() -> void:
	if AudioManager != null and AudioManager.music != null:
		AudioManager.music.stop()
