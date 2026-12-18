class_name RaceSfx
extends Node
## Turns gameplay EventBus signals into one-shot sounds. Local karts get 2D sounds for personal
## feedback (item, lap, boost), everything else is positional so other karts are heard in 3D.

const BOOST_SFX := {1: &"mini_turbo", 2: &"boost", 3: &"boost"}
const ITEM_USE_SFX := {&"water_cannon": &"wash"}
const COIN_VOLUME_DB := -19.0       # coins come in rows: keep the ping quiet
const COIN_MIN_GAP_MS := 140

var _last_coin_ms := 0


func _ready() -> void:
	EventBus.race_countdown_tick.connect(_on_tick)
	EventBus.race_started.connect(func(): AudioManager.play_sfx(&"countdown_go", "SFX"))
	EventBus.lap_completed.connect(_on_lap)
	EventBus.race_finished.connect(_on_finished)
	EventBus.kart_boosted.connect(_on_boosted)
	EventBus.kart_drift_level_changed.connect(_on_drift_level)
	EventBus.kart_landed.connect(_on_landed)
	EventBus.kart_hit.connect(_on_hit)
	EventBus.item_received.connect(_on_item_received)
	EventBus.item_used.connect(_on_item_used)
	EventBus.coin_collected.connect(_on_coin)
	EventBus.kart_respawned.connect(func(id): _play_for(id, &"splash"))


## Finds the kart node for an id (karts register in the "karts" group).
static func find_kart(kart_id: int, tree: SceneTree) -> KartBody:
	for n in tree.get_nodes_in_group(&"karts"):
		var k := n as KartBody
		if k != null and k.kart_id == kart_id:
			return k
	return null


func _play_for(kart_id: int, sfx_name: StringName, local_only := false) -> void:
	var local := AudioManager.is_local(kart_id)
	if local_only and not local:
		return
	var kart := find_kart(kart_id, get_tree())
	if local or kart == null:
		AudioManager.play_sfx(sfx_name, "SFX")
	else:
		AudioManager.play_sfx(sfx_name, "SFX", kart.global_position)


## Only the player hears their own coins (no pings from bots), quietly, slightly varied, rate limited.
func _on_coin(kart_id: int, _total: int) -> void:
	if not AudioManager.is_local(kart_id):
		return
	var now := Time.get_ticks_msec()
	if now - _last_coin_ms < COIN_MIN_GAP_MS:
		return
	_last_coin_ms = now
	AudioManager.play_sfx(&"coin", "SFX", null, randf_range(0.95, 1.1), COIN_VOLUME_DB)


func _on_tick(_seconds_left: int) -> void:
	AudioManager.play_sfx(&"countdown_beep", "SFX")


func _on_lap(kart_id: int, lap: int, _time: float) -> void:
	if not AudioManager.is_local(kart_id):
		return
	var laps := AudioManager.music.laps if AudioManager.music != null else 0
	_play_for(kart_id, &"final_lap" if AudioMath.is_final_lap_start(lap, laps) else &"lap", true)


func _on_finished(kart_id: int, place: int) -> void:
	if AudioManager.is_local(kart_id):
		_play_for(kart_id, &"win" if place <= 3 else &"lap", true)


func _on_boosted(kart_id: int, level: int) -> void:
	_play_for(kart_id, BOOST_SFX.get(level, &"boost"))


func _on_drift_level(kart_id: int, level: int) -> void:
	if level > 0:
		_play_for(kart_id, &"mini_turbo", true)


func _on_landed(kart_id: int, impact: float) -> void:
	var kart := find_kart(kart_id, get_tree())
	if kart == null:
		return
	var db := linear_to_db(clampf(impact / 12.0, 0.2, 1.0))
	AudioManager.play_sfx(&"land", "SFX", kart.global_position, 1.0, db)


func _on_hit(kart_id: int, _source: StringName) -> void:
	_play_for(kart_id, &"hit")


func _on_item_received(kart_id: int, _item_id: StringName) -> void:
	_play_for(kart_id, &"item_pickup", true)


func _on_item_used(kart_id: int, item_id: StringName) -> void:
	_play_for(kart_id, ITEM_USE_SFX.get(item_id, &"item_use"))
