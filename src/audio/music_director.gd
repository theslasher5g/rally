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

const SINGLE_LEVEL := 0.8
const JINGLE_DUCK := 0.2
const INTRO_DUCK := 0.0
const FADE_OUT := 0.6
const FADE_IN_RATE := 3.0
## Tracks whose own music is not delivered yet borrow a matching theme instead of test tones.
const STAND_IN := {&"highlands": &"village", &"frozen_lake": &"glacier", &"ski_resort": &"glacier"}

var _single := false
var _duck := 1.0
var _overlay: AudioStreamPlayer   # running jingle or intro fanfare
var _players: Dictionary = {}     # layer -> AudioStreamPlayer
var _levels: Dictionary = {}      # layer -> current linear volume


func _ready() -> void:
	EventBus.race_started.connect(_on_race_started)
	EventBus.lap_completed.connect(_on_lap)
	EventBus.race_finished.connect(_on_finished)


## Loads and starts all stems of the track in sync (menu/countdown state: base only).
func start_track(track: StringName, lap_count: int) -> void:
	stop(FADE_OUT)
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


## Menu / results / podium loops: a single complete file `music_<name>_base.ogg`, no stems.
## Does nothing when that loop already plays, so changing menu screens keeps the music running.
func play_single(loop_name: StringName) -> void:
	if _single and track_id == loop_name and is_playing():
		return
	var path := AssetLoader.music_path(String(loop_name), "base")
	if not ResourceLoader.exists(path):
		return
	stop(FADE_OUT)
	track_id = loop_name
	_single = true
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	_set_loop(p.stream)
	p.bus = "Music"
	p.volume_db = SILENT_DB
	add_child(p)
	_players[&"base"] = p
	_levels[&"base"] = 0.0
	p.play()


## One-shot jingle (`music_jingle_<name>.ogg`, e.g. win, podium, lose, cup) on the Music bus.
## The running music is ducked while it plays.
func play_jingle(jingle: StringName) -> void:
	var path := AssetLoader.music_path("jingle", String(jingle))
	if not ResourceLoader.exists(path):
		return
	_play_overlay(path, JINGLE_DUCK)


## Optional 2 bar fanfare `music_<track>_intro.ogg` for the track flyover; false when missing.
func play_intro(track: StringName) -> bool:
	var path := AssetLoader.music_path(String(track), "intro")
	if not ResourceLoader.exists(path):
		return false
	_play_overlay(path, INTRO_DUCK)
	return true


## Fades the fanfare out early (flyover skipped); the track music comes up instead.
func stop_intro() -> void:
	_end_overlay(0.35)


## Plays a complete piece over the running music, which is ducked to `duck` until it ends.
func _play_overlay(path: String, duck: float) -> void:
	_end_overlay(0.2)
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.bus = "Music"
	add_child(p)
	_overlay = p
	_duck = duck
	p.finished.connect(func() -> void:
		if _overlay == p:
			_end_overlay(0.0))
	p.play()


func _end_overlay(fade: float) -> void:
	_duck = 1.0
	if _overlay != null and is_instance_valid(_overlay):
		_fade_and_free(_overlay, fade)
	_overlay = null


func _fade_and_free(p: AudioStreamPlayer, seconds: float) -> void:
	if seconds <= 0.0 or not is_inside_tree():
		p.queue_free()
		return
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", SILENT_DB, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(p.queue_free)


## Stops the current music; `fade` > 0 lets it ring out while the next piece already starts.
func stop(fade := 0.0) -> void:
	_single = false
	for p: AudioStreamPlayer in _players.values():
		_fade_and_free(p, fade)
	_players.clear()
	_levels.clear()
	track_id = &""


func is_playing() -> bool:
	return not _players.is_empty()


## The audio files ship without import settings, so Ogg streams would play once and stop.
static func _set_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true


static func _load_stem(track: StringName, layer: StringName) -> AudioStream:
	if not ResourceLoader.exists(AssetLoader.music_path(String(track), "base")):
		track = STAND_IN.get(track, track)
	var path := AssetLoader.music_path(String(track), String(layer))
	if ResourceLoader.exists(path):
		var real: AudioStream = load(path)
		if real != null:
			_set_loop(real)
			return real
	return PlaceholderAudio.make_music(track, layer)


func _process(delta: float) -> void:
	if _players.is_empty():
		return
	if _single:
		var ps: AudioStreamPlayer = _players[&"base"]
		_levels[&"base"] = lerpf(_levels[&"base"], SINGLE_LEVEL * _duck, AudioMath.smooth_factor(FADE_IN_RATE, delta))
		ps.volume_db = AudioMath.to_db(_levels[&"base"])
		return
	var targets := AudioMath.music_targets(racing, final_lap, finished)
	var k := AudioMath.smooth_factor(FADE_RATE, delta)
	for layer in LAYERS:
		_levels[layer] = lerpf(_levels[layer], targets[layer] * _duck, k)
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
