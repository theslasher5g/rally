class_name VoiceDirector
extends Node
## Driver voice lines. Gameplay events map to voice events (hit, overtake, win, ...); each kart
## has a voice set (DriverData.voice_set). Clips are looked up as audio/voice_SET_EVENT_N.ogg
## (N = 1..MAX_VARIANTS); missing files fall back to generated blips. Cooldowns avoid chatter.

const MAX_VARIANTS := 3
const KART_COOLDOWN := 3.0
const GLOBAL_COOLDOWN := 0.6
const CHANCE := {
	&"hit": 1.0, &"overtake": 0.6, &"overtaken": 0.3, &"win": 1.0, &"lose": 1.0,
	&"boost": 0.25, &"item": 0.2, &"final_lap": 1.0,
}

## Stand-in set while a driver's own voice files are not delivered yet (matching gender / character).
const FALLBACK_SETS := {
	&"bella": [&"sue", 0.95], &"yuki": [&"mia", 1.1], &"zara": [&"sue", 0.86], &"penny": [&"sue", 1.14],
	&"kodiak": [&"kiesel", 0.82], &"gino": [&"default", 0.9], &"pingu": [&"robot", 1.25], &"nova": [&"default", 1.12],
}

var _sets: Dictionary = {}          # kart_id -> voice set
var _places: Dictionary = {}        # kart_id -> last place
var _kart_last: Dictionary = {}     # kart_id -> time of last line (seconds)
var _global_last := -100.0
var _rng := RandomNumberGenerator.new()
var _cache: Dictionary = {}
var _names: Dictionary = {}         # kart_id -> driver display key (subtitle speaker)
var _last_pitch := 1.0              # pitch scale of the last get_clip call (stand-in voices)
var _last_variant := 1              # variant picked by the last get_clip call


func _ready() -> void:
	_rng.randomize()
	EventBus.race_countdown_started.connect(func(_s: int) -> void: _places.clear())
	EventBus.kart_hit.connect(func(id, _s): say(id, &"hit"))
	EventBus.position_changed.connect(_on_position_changed)
	EventBus.race_finished.connect(_on_finished)
	EventBus.kart_boosted.connect(_on_boosted)
	EventBus.item_received.connect(func(id, _i): say(id, &"item"))
	EventBus.lap_completed.connect(_on_lap)
	EventBus.voice_line_requested.connect(_on_requested)


func set_driver(kart_id: int, voice_set: StringName, display_key := "") -> void:
	_sets[kart_id] = voice_set
	_names[kart_id] = display_key


func voice_set_for(kart_id: int) -> StringName:
	return _sets.get(kart_id, &"default")


## Path of a voice clip in the asset manifest.
static func voice_path(voice_set: StringName, event_id: StringName, variant: int) -> String:
	return "%s/audio/voice_%s_%s_%d.ogg" % [AssetLoader.ROOT, voice_set, event_id, variant]


## Picks a clip: a real file for a random available variant, else a placeholder blip.
func get_clip(voice_set: StringName, event_id: StringName) -> AudioStream:
	_last_pitch = 1.0
	var real: Array[AudioStream] = []
	var variants: Array[int] = []
	for v in range(1, MAX_VARIANTS + 1):
		var path := voice_path(voice_set, event_id, v)
		if ResourceLoader.exists(path):
			real.append(load(path))
			variants.append(v)
	if real.is_empty() and FALLBACK_SETS.has(voice_set):
		var fb: Array = FALLBACK_SETS[voice_set]
		var clip := get_clip(fb[0], event_id)
		_last_pitch = float(fb[1])      # own pitch so stand-in voices do not sound like their donor
		return clip
	if not real.is_empty():
		var idx := _rng.randi() % real.size()
		_last_variant = variants[idx]
		return real[idx]
	var variant := _rng.randi_range(1, MAX_VARIANTS)
	_last_variant = variant
	var key := "%s/%s/%d" % [voice_set, event_id, variant]
	if not _cache.has(key):
		_cache[key] = PlaceholderAudio.make_voice(voice_set, event_id, variant)
	return _cache[key]


## Whether a line may play now (cooldowns + chance). Pure bookkeeping, no audio.
func can_say(kart_id: int, event_id: StringName, now: float) -> bool:
	if now - _global_last < GLOBAL_COOLDOWN:
		return false
	if now - float(_kart_last.get(kart_id, -100.0)) < KART_COOLDOWN and event_id != &"win" and event_id != &"lose":
		return false
	return _rng.randf() <= float(CHANCE.get(event_id, 0.5))


func say(kart_id: int, event_id: StringName) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	# Only local drivers talk in 2D; hit lines of other karts are positional.
	var local := AudioManager.is_local(kart_id)
	if not local and event_id != &"hit":
		return
	if not can_say(kart_id, event_id, now):
		return
	_global_last = now
	_kart_last[kart_id] = now
	var clip := get_clip(voice_set_for(kart_id), event_id)
	if local:
		# Caption matches the clip variant: SUB_<event>_<n> (see strings.csv).
		EventBus.subtitle_requested.emit(str(_names.get(kart_id, "")), "SUB_%s_%d" % [event_id, _last_variant])
	var pitch := _last_pitch
	var kart := RaceSfx.find_kart(kart_id, get_tree())
	if local or kart == null:
		var p2 := AudioManager.play_oneshot(clip, "Voice")
		if p2 != null:
			p2.pitch_scale = pitch
	else:
		var p := AudioManager.play_oneshot(clip, "Voice", kart.global_position)
		if p is AudioStreamPlayer3D:
			p.max_distance = 50.0
		if p != null:
			p.pitch_scale = pitch


func _on_boosted(kart_id: int, level: int) -> void:
	if level >= 2:
		say(kart_id, &"boost")


func _on_position_changed(kart_id: int, place: int) -> void:
	var old: int = _places.get(kart_id, place)
	_places[kart_id] = place
	if not AudioManager.is_local(kart_id) or old == place:
		return
	say(kart_id, &"overtake" if place < old else &"overtaken")


func _on_lap(kart_id: int, lap: int, _t: float) -> void:
	if AudioManager.music != null and AudioMath.is_final_lap_start(lap, AudioManager.music.laps):
		say(kart_id, &"final_lap")


func _on_finished(kart_id: int, place: int) -> void:
	say(kart_id, &"win" if place <= 3 else &"lose")


func _on_requested(driver_id: StringName, event_id: StringName) -> void:
	# Generic request by driver id (e.g. cutscenes): plays in 2D without cooldown.
	var clip := get_clip(driver_id, event_id)
	EventBus.subtitle_requested.emit("", "SUB_%s_%d" % [event_id, _last_variant])
	AudioManager.play_oneshot(clip, "Voice")
