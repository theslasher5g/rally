class_name RaceSfx
extends Node
## Turns gameplay EventBus signals into one-shot sounds. Local karts get 2D sounds for personal
## feedback (item, lap, boost), everything else is positional so other karts are heard in 3D.

const BOOST_SFX := {1: &"mini_turbo", 2: &"boost", 3: &"boost"}
const ITEM_USE_SFX := {&"water_cannon": &"wash"}
## Track twist id -> event sound played when the twist level changes (lap change, collapse, tide ...).
const TWIST_SFX := {
	&"cave_collapse": &"twist_cave_collapse", &"rides_lightshow": &"twist_funfair_lights",
	&"sandstorm_dunes": &"twist_sandstorm", &"tides": &"twist_tide", &"flash_flood": &"twist_flash_flood",
	&"aurora_moose_drifts": &"twist_aurora", &"ash_fog_rockfall": &"twist_rockfall",
	&"cranes_ferries": &"twist_crane", &"roadworks_tram": &"twist_tram", &"blasting_traffic": &"twist_blast",
	&"avalanche_lifts": &"twist_rockfall", &"peat_bog_storm": &"thunder", &"season_cycle_herds": &"thunder",
	&"thin_ice": &"twist_cave_collapse",
}
const POSITION_MIN_GAP_MS := 900
const COIN_VOLUME_DB := -19.0       # coins come in rows: keep the ping quiet
const COIN_MIN_GAP_MS := 140

var _last_coin_ms := 0
var _last_place: Dictionary = {}        # kart_id -> place (several local karts in split screen)
var _last_position_ms := 0


func _ready() -> void:
	EventBus.race_countdown_started.connect(func(_s: int) -> void: _last_place.clear())
	EventBus.race_countdown_tick.connect(_on_tick)
	EventBus.race_started.connect(func(): AudioManager.play_sfx(&"countdown_go", "SFX"))
	EventBus.lap_completed.connect(_on_lap)
	EventBus.race_finished.connect(_on_finished)
	EventBus.kart_boosted.connect(_on_boosted)
	EventBus.start_boost_result.connect(func(id: int, kind: StringName) -> void:
		if kind == &"perfect":
			_play_for(id, &"start_boost")
		elif kind == &"stall":
			_play_for(id, &"start_fail"))
	EventBus.kart_drift_level_changed.connect(_on_drift_level)
	EventBus.kart_landed.connect(_on_landed)
	EventBus.kart_hit.connect(_on_hit)
	EventBus.item_received.connect(_on_item_received)
	EventBus.item_used.connect(_on_item_used)
	EventBus.coin_collected.connect(_on_coin)
	EventBus.kart_respawned.connect(func(id): _play_for(id, &"splash", true))
	EventBus.position_changed.connect(_on_position)
	EventBus.kart_wrong_way.connect(func(id: int, active: bool) -> void:
		if active:
			_play_for(id, &"wrong_way", true))
	EventBus.achievement_unlocked.connect(func(_n): AudioManager.play_sfx(&"ui_unlock", "UI"))
	EventBus.challenge_completed.connect(func(_k): AudioManager.play_sfx(&"ui_unlock", "UI", null, 1.1, -3.0))
	EventBus.season_tier_reached.connect(func(_t): AudioManager.play_sfx(&"ui_levelup", "UI"))
	EventBus.cup_completed.connect(func(_c, _r): AudioManager.play_sfx(&"ui_trophy", "UI"))


## True when a real or generated sound of that name can be played (real file delivered).
static func has_sfx(sfx_name: StringName) -> bool:
	return ResourceLoader.exists(AssetLoader.sfx_path(String(sfx_name)))


## Plays `first` when its file exists, otherwise `fallback`.
func _play_for_or(kart_id: int, first: StringName, fallback: StringName, local_only := false) -> void:
	_play_for(kart_id, first if has_sfx(first) else fallback, local_only)


## Twist level changes of the track (called by the race scene): one event sound per change.
func on_twist_level(twist_id: StringName) -> void:
	var sfx: StringName = TWIST_SFX.get(twist_id, &"")
	if sfx != &"":
		AudioManager.play_sfx(sfx, "SFX")
		if twist_id == &"cranes_ferries" and has_sfx(&"twist_ferry_horn"):
			get_tree().create_timer(1.1).timeout.connect(func() -> void:
				AudioManager.play_sfx(&"twist_ferry_horn", "SFX"))


func _on_position(kart_id: int, place: int) -> void:
	if not AudioManager.is_local(kart_id):
		return
	var prev: int = _last_place.get(kart_id, 0)
	_last_place[kart_id] = place
	var now := Time.get_ticks_msec()
	if prev == 0 or prev == place or now - _last_position_ms < POSITION_MIN_GAP_MS:
		return
	_last_position_ms = now
	AudioManager.play_sfx(&"position_up" if place < prev else &"position_down", "UI", null, 1.0, -4.0)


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
		AudioManager.play_sfx(&"crowd_cheer" if place <= 3 else &"crowd_aww", "SFX", null, 1.0, -6.0)
		if AudioManager.music != null:
			AudioManager.music.play_jingle(&"win" if place == 1 else (&"podium" if place <= 3 else &"lose"))


func _on_boosted(kart_id: int, level: int) -> void:
	_play_for(kart_id, BOOST_SFX.get(level, &"boost"))


func _on_drift_level(kart_id: int, level: int) -> void:
	# Each drift level pings higher, so the charge can be heard without looking at the sparks.
	if level > 0 and AudioManager.is_local(kart_id):
		AudioManager.play_sfx(&"mini_turbo", "SFX", null, 0.9 + 0.17 * level, -4.0)


func _on_landed(kart_id: int, impact: float) -> void:
	var kart := find_kart(kart_id, get_tree())
	if kart == null:
		return
	var db := linear_to_db(clampf(impact / 12.0, 0.2, 1.0))
	AudioManager.play_sfx(&"land", "SFX", kart.global_position, randf_range(0.93, 1.07), db)


func _on_hit(kart_id: int, source: StringName) -> void:
	_play_for_or(kart_id, StringName("item_%s_hit" % source), &"hit")
	if AudioManager.is_local(kart_id):
		AudioManager.play_sfx(&"spin_out", "SFX", null, 1.0, -5.0)


func _on_item_received(kart_id: int, _item_id: StringName) -> void:
	_play_for(kart_id, &"item_pickup", true)


func _on_item_used(kart_id: int, item_id: StringName) -> void:
	_play_for_or(kart_id, StringName("item_%s_use" % item_id), ITEM_USE_SFX.get(item_id, &"item_use"))
