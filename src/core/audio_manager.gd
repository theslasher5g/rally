extends Node
## Creates the audio bus structure at startup (Master / Music / SFX / Engine / UI / Voice),
## resolves sounds by manifest name (real file or generated placeholder) and owns the global
## audio directors: RaceSfx (event sounds), MusicDirector (stems) and VoiceDirector (driver lines).

const BUSES: Array[String] = ["Music", "SFX", "Engine", "UI", "Voice"]

## Kart ids controlled by a local player (their events play in 2D / get voice lines).
var local_kart_ids: Array[int] = [0]
var music: MusicDirector
var voice: VoiceDirector
var race_sfx: RaceSfx

var _sfx_cache: Dictionary = {}


func _ready() -> void:
	ensure_buses()
	# Settings loaded before the buses existed; re-apply saved volumes now.
	Settings.apply_all()
	race_sfx = RaceSfx.new()
	race_sfx.name = "RaceSfx"
	add_child(race_sfx)
	music = MusicDirector.new()
	music.name = "MusicDirector"
	add_child(music)
	voice = VoiceDirector.new()
	voice.name = "VoiceDirector"
	add_child(voice)
	EventBus.sfx_requested.connect(_on_sfx_requested)


func is_local(kart_id: int) -> bool:
	return kart_id in local_kart_ids


## Returns the real sfx_NAME.ogg when delivered, otherwise a generated placeholder (cached).
## Loading goes through the manifest name, so dropping the real file in assets/audio/ is enough.
func get_sfx(sfx_name: StringName) -> AudioStream:
	if _sfx_cache.has(sfx_name):
		return _sfx_cache[sfx_name]
	var path := AssetLoader.sfx_path(String(sfx_name))
	var stream: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if stream is AudioStreamOggVorbis and String(sfx_name).ends_with("_loop"):
		(stream as AudioStreamOggVorbis).loop = true   # no import settings shipped: loops must be set here
	if stream == null:
		stream = PlaceholderAudio.make_sfx(sfx_name)
	_sfx_cache[sfx_name] = stream
	return stream


## Plays a named sfx once. Pass a Vector3 for a positional (3D, Doppler-capable) sound.
func play_sfx(sfx_name: StringName, bus := "SFX", position: Variant = null, pitch := 1.0, volume_db := 0.0) -> Node:
	var player := play_oneshot(get_sfx(sfx_name), bus, position)
	if player != null:
		player.pitch_scale = pitch
		player.volume_db = volume_db
		if player is AudioStreamPlayer3D:
			player.max_distance = 80.0
			player.unit_size = 9.0
	return player


func _on_sfx_requested(sfx_id: StringName, world_position: Vector3) -> void:
	play_sfx(sfx_id, "SFX", world_position)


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
