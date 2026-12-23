extends Node
## Creates the audio bus structure at startup (Master / Music / SFX / Engine / UI / Voice),
## resolves sounds by manifest name (real file or generated placeholder) and owns the global
## audio directors: RaceSfx (event sounds), MusicDirector (stems) and VoiceDirector (driver lines).

const BUSES: Array[String] = ["Music", "SFX", "Engine", "UI", "Voice"]
## One-shot limits: a pile-up of eight karts must not stack the same sample or flood the mixer.
const MAX_ONESHOTS := 40
const SAME_SFX_GAP_MS := 45
## Music while the game is paused sounds like it plays in the next room.
const PAUSE_CUTOFF_HZ := 900.0
const OPEN_CUTOFF_HZ := 20500.0
## Continuous sounds whose file name does not end in "_loop".
const LOOPED_SFX: Array[StringName] = [&"engine_idle", &"engine_rev", &"wall_scrape"]

## Kart ids controlled by a local player (their events play in 2D / get voice lines).
var local_kart_ids: Array[int] = [0]
var music: MusicDirector
var voice: VoiceDirector
var race_sfx: RaceSfx

var _sfx_cache: Dictionary = {}
var _last_played: Dictionary = {}      # "name|bus" -> msec of the last start
var _oneshots := 0
var _music_filter: AudioEffectLowPassFilter


func _ready() -> void:
	# Menu sounds and music keep running in the pause menu (engine loops live in the race scene and stop).
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	_setup_mix()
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


func _process(delta: float) -> void:
	if _music_filter == null:
		return
	var goal := PAUSE_CUTOFF_HZ if get_tree().paused else OPEN_CUTOFF_HZ
	_music_filter.cutoff_hz = lerpf(_music_filter.cutoff_hz, goal, AudioMath.smooth_factor(7.0, delta))


## Final mix: voices push music and engines back a little, the filter muffles music while paused
## and a limiter keeps crowded moments from clipping.
func _setup_mix() -> void:
	var music_bus := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(music_bus) > 0:
		return
	_music_filter = AudioEffectLowPassFilter.new()
	_music_filter.cutoff_hz = OPEN_CUTOFF_HZ
	AudioServer.add_bus_effect(music_bus, _music_filter)
	AudioServer.add_bus_effect(music_bus, _voice_ducker(-26.0, 4.0))
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Engine"), _voice_ducker(-24.0, 2.5))
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.8
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), limiter)


static func _voice_ducker(threshold_db: float, ratio: float) -> AudioEffectCompressor:
	var c := AudioEffectCompressor.new()
	c.sidechain = &"Voice"
	c.threshold = threshold_db
	c.ratio = ratio
	c.attack_us = 15000.0
	c.release_ms = 350.0
	return c


## Kart ids driven on this machine (race scene; differs from [0] online and in split screen).
func set_local_karts(ids: Array[int]) -> void:
	local_kart_ids = ids.duplicate()


func is_local(kart_id: int) -> bool:
	return kart_id in local_kart_ids


## Returns the real sfx_NAME.ogg when delivered, otherwise a generated placeholder (cached).
## Loading goes through the manifest name, so dropping the real file in assets/audio/ is enough.
func get_sfx(sfx_name: StringName) -> AudioStream:
	if _sfx_cache.has(sfx_name):
		return _sfx_cache[sfx_name]
	var path := AssetLoader.sfx_path(String(sfx_name))
	var stream: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if stream is AudioStreamOggVorbis and (String(sfx_name).ends_with("_loop") or sfx_name in LOOPED_SFX):
		(stream as AudioStreamOggVorbis).loop = true   # no import settings shipped: loops must be set here
	if stream == null:
		stream = PlaceholderAudio.make_sfx(sfx_name)
	_sfx_cache[sfx_name] = stream
	return stream


## Plays a named sfx once. Pass a Vector3 for a positional (3D, Doppler-capable) sound.
func play_sfx(sfx_name: StringName, bus := "SFX", position: Variant = null, pitch := 1.0, volume_db := 0.0) -> Node:
	var key := "%s|%s" % [sfx_name, bus]
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(key, -1000)) < SAME_SFX_GAP_MS:
		return null
	_last_played[key] = now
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
	if stream == null or (_oneshots >= MAX_ONESHOTS and bus == "SFX"):
		return null
	_oneshots += 1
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
	player.tree_exited.connect(func() -> void: _oneshots -= 1)
	return player
