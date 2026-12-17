class_name MusicDirector
extends Node
## Dynamic race music. All stems of a track (base / drums / lead) start on the same frame and
## loop at the same length, so fading their volumes never breaks the beat. Drums come in during
## the race, lead and full drums on the final lap; the last stem fades after the finish.

const LAYERS: Array[StringName] = [&"base", &"drums", &"lead"]
const FADE_RATE := 1.6
const SILENT_DB := -60.0

var track_id: StringName = &""
var laps := 0
var racing := false
var final_lap := false
var finished := false

var _players: Dictionary = {}     # layer -> AudioStreamPlayer
var _levels: Dictionary = {}      # layer -> current linear volume


func _ready() -> void:
	EventBus.race_started.connect(_on_race_started)
	EventBus.lap_completed.connect(_on_lap)
	EventBus.race_finished.connect(_on_finished)


## Loads and starts all stems of the track in sync (menu/countdown state: base only).
func start_track(track: StringName, lap_count: int) -> void:
	stop()
	track_id = track
	laps = lap_count
	racing = false
	final_lap = false
	finished = false
	for layer in LAYERS:
		var p := AudioStreamPlayer.new()
		p.stream = _load_stem(track, layer)
		p.bus = "Music"
		p.volume_db = SILENT_DB
		add_child(p)
		_players[layer] = p
		_levels[layer] = 0.0
	# Start after all players exist so every stem begins on the same frame.
	for layer in LAYERS:
		_players[layer].play()


func stop() -> void:
	for p in _players.values():
		p.queue_free()
	_players.clear()
	_levels.clear()
	track_id = &""


func is_playing() -> bool:
	return not _players.is_empty()


static func _load_stem(track: StringName, layer: StringName) -> AudioStream:
	var path := AssetLoader.music_path(String(track), String(layer))
	if ResourceLoader.exists(path):
		var real: AudioStream = load(path)
		if real != null:
			return real
	return PlaceholderAudio.make_music(track, layer)


func _process(delta: float) -> void:
	if _players.is_empty():
		return
	var targets := AudioMath.music_targets(racing, final_lap, finished)
	var k := AudioMath.smooth_factor(FADE_RATE, delta)
	for layer in LAYERS:
		_levels[layer] = lerpf(_levels[layer], targets[layer], k)
		_players[layer].volume_db = AudioMath.to_db(_levels[layer]) if _levels[layer] > 0.002 else SILENT_DB
	# Keep stems phase-locked even if one drifts (e.g. after a hitch).
	var base: AudioStreamPlayer = _players[&"base"]
	var pos := base.get_playback_position()
	for layer in LAYERS:
		if layer == &"base":
			continue
		var other: AudioStreamPlayer = _players[layer]
		if absf(other.get_playback_position() - pos) > 0.15 and other.stream.get_length() > 0.0:
			var diff := absf(other.get_playback_position() - pos)
			if diff < other.stream.get_length() - 0.15:
				other.seek(pos)


func _on_race_started() -> void:
	racing = true


func _on_lap(kart_id: int, lap: int, _time: float) -> void:
	if AudioManager.is_local(kart_id) and AudioMath.is_final_lap_start(lap, laps):
		final_lap = true


func _on_finished(kart_id: int, _place: int) -> void:
	if AudioManager.is_local(kart_id):
		finished = true
