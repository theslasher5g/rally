class_name RaceAudio
extends Node
## Add to a race scene after the karts exist: attaches KartAudio (engine, surface, drift) to every
## kart, starts the track music and cleans up when the scene is left.

@export var track_id: StringName = &"farm"
@export var laps := 3

const ROULETTE_TICK := 0.075
const RAIN_DB := -9.0
const THUNDER_GAP := Vector2(9.0, 20.0)

var race: RaceManager
var _rain: AudioStreamPlayer
var _rain_level := 0.0
var _roulette_time := 0.0
var _thunder_time := 8.0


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
	_rain = AudioStreamPlayer.new()
	_rain.stream = AudioManager.get_sfx(&"rain_loop")
	_rain.bus = "SFX"
	_rain.volume_db = -80.0
	add_child(_rain)
	_add_crowd()


## Spectators at the start line; swells when a kart passes because it is a 3D sound.
func _add_crowd() -> void:
	if race == null or race.path == null or race.path.points.is_empty():
		return
	var crowd := AudioStreamPlayer3D.new()
	crowd.stream = AudioManager.get_sfx(&"crowd_loop")
	crowd.bus = "SFX"
	crowd.volume_db = -8.0
	crowd.max_distance = 90.0
	crowd.unit_size = 12.0
	add_child(crowd)
	crowd.global_position = race.path.points[0] + Vector3.UP * 3.0
	crowd.play()


func _process(delta: float) -> void:
	_update_roulette(delta)
	_update_weather(delta)


## Ticking while the item roulette of a local kart spins.
func _update_roulette(delta: float) -> void:
	_roulette_time -= delta
	if race == null or _roulette_time > 0.0:
		return
	for id in AudioManager.local_kart_ids:
		var r := race.racer_for(id)
		if r != null and r.items.rolling:
			_roulette_time = ROULETTE_TICK
			AudioManager.play_sfx(&"item_roulette", "SFX", null, 1.0, -9.0)
			return


## Rain bed and distant thunder follow the weather of the track (weather cycle or rainy twist).
func _update_weather(delta: float) -> void:
	var rain := 0.0
	var storm := false
	var scene := get_parent()
	var cycle := scene.get_node_or_null("WeatherTwist") as WeatherTwist
	if cycle != null:
		rain = Weather.rain_intensity(cycle.current)
		storm = cycle.current == Weather.Kind.STORM
	else:
		var fx := scene.get_node_or_null("TrackTwist/WeatherFx") as WeatherFx
		if fx != null:
			rain = fx.rain_strength()
			storm = rain > 0.6
	_rain_level = lerpf(_rain_level, rain, AudioMath.smooth_factor(1.2, delta))
	if _rain_level > 0.02:
		if not _rain.playing:
			_rain.play()
		_rain.volume_db = AudioMath.to_db(_rain_level) + RAIN_DB
	elif _rain.playing:
		_rain.stop()
	if not storm:
		return
	_thunder_time -= delta
	if _thunder_time <= 0.0:
		_thunder_time = randf_range(THUNDER_GAP.x, THUNDER_GAP.y)
		AudioManager.play_sfx(&"thunder", "SFX", null, randf_range(0.85, 1.05), -7.0)


func _exit_tree() -> void:
	if AudioManager != null and AudioManager.music != null:
		AudioManager.music.stop(MusicDirector.FADE_OUT)
