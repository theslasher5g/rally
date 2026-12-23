class_name DriverGags
extends Node
## Cosmetic driver gags (oil drip, smoke ears, tail whirl, speech bubbles, falling pebbles, ...).
## Listens to local gameplay events and re-emits EventBus.driver_gag_requested for the visual and
## audio layers. LOCAL ONLY: never sends network messages and never touches physics, items or
## race position, so it cannot affect netcode.

const SPEECH_COOLDOWN := 8.0
const OPA_LINES: Array[String] = [
	"OPA_LINE_1", "OPA_LINE_2", "OPA_LINE_3",
]

var _gags: Dictionary = {}          # kart_id -> Array[StringName]
var _last_speech: Dictionary = {}   # kart_id -> seconds
var _leader_since: Dictionary = {}  # kart_id -> seconds as leader
var _next_honk: Dictionary = {}     # kart_id -> time of the next horn
var _time := 0.0


func _ready() -> void:
	EventBus.kart_hit.connect(func(id, _s): _fire(id, &"on_hit"))
	EventBus.kart_boosted.connect(func(id, _l): _fire(id, &"on_boost"))
	EventBus.item_effect_started.connect(_on_effect)
	EventBus.kart_drift_level_changed.connect(func(id, l): if l > 0: _fire(id, &"on_drift"))
	EventBus.kart_stuck.connect(func(id, st): if st: _fire(id, &"on_stuck"))
	EventBus.position_changed.connect(_on_position)
	EventBus.race_finished.connect(func(id, place): if place == 1: _fire(id, &"on_win"))


func set_driver(kart_id: int, driver: DriverData) -> void:
	_gags[kart_id] = driver.gags if driver != null else []


func _process(delta: float) -> void:
	_time += delta
	for id in _gags.keys():
		if _has(id, &"horn_honk"):
			_next_honk[id] = _next_honk.get(id, _time + 8.0)
			if _time >= _next_honk[id]:
				_next_honk[id] = _time + randf_range(10.0, 20.0)
				EventBus.driver_gag_requested.emit(id, &"horn_honk")
	for id in _leader_since.keys():
		if _time - _leader_since[id] > 6.0 and _has(id, &"sleep_when_leading"):
			_leader_since.erase(id)
			EventBus.driver_gag_requested.emit(id, &"sleep_when_leading")


func _has(kart_id: int, gag: StringName) -> bool:
	return (_gags.get(kart_id, []) as Array).has(gag)


func _fire(kart_id: int, trigger: StringName) -> void:
	for g in _gags.get(kart_id, []):
		if GAG_TRIGGERS.get(g, &"") == trigger:
			EventBus.driver_gag_requested.emit(kart_id, g)


func _on_effect(kart_id: int, effect: StringName) -> void:
	if effect == &"water" or effect == &"splash":
		_fire(kart_id, &"on_water")


func _on_position(kart_id: int, place: int) -> void:
	if place == 1:
		_leader_since[kart_id] = _time
	else:
		_leader_since.erase(kart_id)
	if _has(kart_id, &"speech_overtake") and place > 0 and _time - _last_speech.get(kart_id, -100.0) > SPEECH_COOLDOWN:
		_last_speech[kart_id] = _time
		EventBus.driver_gag_requested.emit(kart_id, &"speech_overtake")


## gag id -> trigger. Gags with their own logic (sleep, speech) are not listed.
const GAG_TRIGGERS := {
	&"oil_drip": &"on_hit", &"smoke_ears": &"on_water", &"arrow_eyes": &"on_boost",
	&"tail_whirl": &"on_drift", &"pebbles_drop": &"on_hit", &"pebbles_collect": &"on_hit_end",
	&"horn_honk": &"on_overtake",
	&"snowball": &"on_overtake", &"compass": &"on_stuck", &"pizza": &"on_drift",
	&"selfie": &"on_win", &"fish": &"on_water", &"scratch": &"on_boost",
	&"nut_throw": &"on_boost", &"mud_bath_pose": &"on_win", &"squirrel_rope": &"on_stuck",
}
