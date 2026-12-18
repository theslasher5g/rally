extends Node
## Autoload: turns gameplay events (EventBus) into stat counters and unlocks achievements.
## Stats live in SaveManager.data (works offline); Steam is only mirrored through SteamService.
## Only the local player's kart counts. Time trial and battle results do not count as races.

const FLUSH_INTERVAL := 30.0   # seconds between throttled saves of mid-race counters

var _defs: Array[Dictionary] = []
var _kart_id := -1
var _in_race := false
var _race_worst_place := 1
var _race_hits := 0
var _race_respawns := 0
var _last_surface: StringName = &""
var _play_accum := 0.0
var _dirty := false
var _flush_timer := 0.0
var _toast_layer: CanvasLayer
var _toast_queue: Array[String] = []
var _toast_busy := false


func _ready() -> void:
	_defs = AchievementRules.load_defs()
	var eb := EventBus
	eb.local_kart_registered.connect(func(id: int) -> void: _kart_id = id)
	eb.race_started.connect(_on_race_started)
	eb.lap_completed.connect(func(id: int, _l: int, _t: float) -> void: _count_if_local(id, "laps"))
	eb.position_changed.connect(_on_position_changed)
	eb.kart_boosted.connect(func(id: int, _lvl: int) -> void: _count_if_local(id, "boosts"))
	eb.kart_drift_level_changed.connect(func(id: int, lvl: int) -> void:
		if lvl >= 3:
			_count_if_local(id, "drifts_max"))
	eb.kart_trick_performed.connect(func(id: int) -> void: _count_if_local(id, "tricks"))
	eb.start_boost_result.connect(func(id: int, kind: StringName) -> void:
		if kind == &"perfect":
			_count_if_local(id, "perfect_starts"))
	eb.item_used.connect(_on_item_used)
	eb.kart_hit.connect(func(id: int, _src: StringName) -> void:
		if _is_local(id):
			_race_hits += 1
			_count("hits_taken"))
	eb.kart_respawned.connect(func(id: int) -> void:
		if _is_local(id):
			_race_respawns += 1)
	eb.kart_stuck.connect(func(id: int, stuck: bool) -> void:
		if stuck:
			_count_if_local(id, "stuck_events"))
	eb.kart_wrong_way.connect(func(id: int, active: bool) -> void:
		if active:
			_count_if_local(id, "wrong_way"))
	eb.kart_surface_changed.connect(_on_surface_changed)
	eb.player_race_result.connect(_on_player_race_result)
	eb.cup_completed.connect(_on_cup_completed)
	eb.steam_status_changed.connect(func(available: bool) -> void:
		if available:
			sync_steam())


func _process(delta: float) -> void:
	if _in_race:
		_play_accum += delta
		if _play_accum >= 1.0:
			var whole := int(_play_accum)
			_play_accum -= whole
			_count("play_seconds", whole)
	if _dirty:
		_flush_timer += delta
		if _flush_timer >= FLUSH_INTERVAL:
			flush()


## Evaluates all definitions, unlocks new ones, mirrors stats to Steam and saves.
func flush() -> void:
	_dirty = false
	_flush_timer = 0.0
	var data := SaveManager.data
	_update_meta_stats(data)
	for api in AchievementRules.newly_reached(data, _defs):
		_unlock(api)
	SaveManager.save_game()
	_push_stats(data)


## Pushes local stats/achievements to Steam and merges Steam's values back (max wins).
func sync_steam() -> void:
	if not SteamService.is_available():
		return
	var data := SaveManager.data
	for d in _defs:
		var api := String(d["api"])
		var local_has: bool = (data["achievements"] as Array).has(api)
		var steam_has := SteamService.has_achievement(api)
		if steam_has and not local_has:
			data["achievements"].append(api)
		elif local_has and not steam_has:
			SteamService.unlock_achievement(api)
	for stat in AchievementRules.stat_names(_defs):
		if (data.get("stat_sets", {}) as Dictionary).has(stat):
			continue
		AchievementRules.set_max(data, stat, SteamService.get_stat_int(stat))
	_push_stats(data)


func definitions() -> Array[Dictionary]:
	return _defs


func progress_of(def: Dictionary) -> int:
	return mini(AchievementRules.stat_value(SaveManager.data, String(def["stat"])), int(def["target"]))


# --- event handlers ---

func _on_race_started() -> void:
	_in_race = true
	_race_worst_place = 1
	_race_hits = 0
	_race_respawns = 0


func _on_position_changed(id: int, place: int) -> void:
	if _is_local(id):
		_race_worst_place = maxi(_race_worst_place, place)


func _on_item_used(id: int, item_id: StringName) -> void:
	if not _is_local(id):
		return
	_count("items_used")
	if AchievementRules.add_to_set(SaveManager.data, "item_types_used", String(item_id)):
		_dirty = true


func _on_surface_changed(id: int, surface: StringName) -> void:
	if _is_local(id):
		if surface == &"mud" and _last_surface != &"mud":
			_count("mud_entries")
		_last_surface = surface


## info: {place, racers, mode (GameMode.Kind), track_id, mirror, coins, online, driver_id, new_record}
func _on_player_race_result(info: Dictionary) -> void:
	_in_race = false
	var data := SaveManager.data
	var place := int(info.get("place", 0))
	var mode := int(info.get("mode", GameMode.Kind.SINGLE_RACE))
	var won := place == 1
	if mode == GameMode.Kind.TIME_TRIAL:
		_add(data, "time_trials")
		if info.get("new_record", false):
			_add(data, "tt_records")
	elif GameMode.is_battle(mode as GameMode.Kind):
		_add(data, "battles")
		if won:
			_add(data, "battle_wins")
	else:
		var racers := int(info.get("racers", 8))
		_add(data, "races")
		_add(data, "coins_collected", int(info.get("coins", 0)))
		if place <= 3:
			_add(data, "podiums")
		if place == racers and racers > 1:
			_add(data, "last_places")
		if bool(info.get("online", false)):
			_add(data, "online_races")
		AchievementRules.add_to_set(data, "tracks_raced", str(info.get("track_id", "")))
		if won:
			_add(data, "wins")
			AchievementRules.add_to_set(data, "tracks_won", str(info.get("track_id", "")))
			AchievementRules.add_to_set(data, "drivers_won", str(info.get("driver_id", "")))
			if _race_worst_place >= maxi(racers - 2, 2):
				_add(data, "comebacks")
			if _race_hits == 0 and _race_respawns == 0:
				_add(data, "clean_wins")
			if bool(info.get("mirror", false)):
				_add(data, "mirror_wins")
			if bool(info.get("online", false)):
				_add(data, "online_wins")
	flush()


func _on_cup_completed(cup_id: String, rank: int) -> void:
	var data := SaveManager.data
	_add(data, "gp_completed")
	if rank == 1:
		AchievementRules.add_to_set(data, "cups_gold", cup_id)
	flush()


# --- helpers ---

func _is_local(id: int) -> bool:
	return _kart_id >= 0 and id == _kart_id


func _count_if_local(id: int, stat: String) -> void:
	if _is_local(id):
		_count(stat)


func _count(stat: String, amount: int = 1) -> void:
	AchievementRules.add(SaveManager.data, stat, amount)
	_dirty = true
	if stat != "play_seconds":
		EventBus.stat_added.emit(stat, amount)


## Race-result counters: same as _count but the caller flushes once at the end.
func _add(data: Dictionary, stat: String, amount: int = 1) -> void:
	AchievementRules.add(data, stat, amount)
	EventBus.stat_added.emit(stat, amount)


func _update_meta_stats(data: Dictionary) -> void:
	AchievementRules.set_max(data, "level", int(data.get("level", 1)))
	var unlocked: Dictionary = data.get("unlocked", {})
	AchievementRules.set_max(data, "drivers_unlocked", (unlocked.get("drivers", []) as Array).size())
	AchievementRules.set_max(data, "karts_unlocked", (unlocked.get("karts", []) as Array).size())


func _unlock(api: String) -> void:
	SaveManager.data["achievements"].append(api)
	SteamService.unlock_achievement(api)
	EventBus.achievement_unlocked.emit(api)
	_toast_queue.append(api)
	if not _toast_busy:
		_show_next_toast()


func _push_stats(data: Dictionary) -> void:
	if not SteamService.is_available():
		return
	for stat in AchievementRules.stat_names(_defs):
		SteamService.set_stat_int(stat, AchievementRules.stat_value(data, stat), false)
	SteamService.store_stats()


func _find_def(api: String) -> Dictionary:
	for d in _defs:
		if d["api"] == api:
			return d
	return {}


## Minimal on-screen notice for offline play (Steam shows its own overlay popup when online).
func _show_next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var def := _find_def(_toast_queue.pop_front())
	if _toast_layer == null:
		_toast_layer = CanvasLayer.new()
		_toast_layer.layer = 90
		add_child(_toast_layer)
	var locale := TranslationServer.get_locale()
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	var icon_path := AssetLoader.achievement_icon_path(String(def.get("icon", "")))
	if AssetLoader.has_asset(icon_path):
		var icon := TextureRect.new()
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(96, 96)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(icon)
	var label := Label.new()
	label.text = "%s\n%s" % [AchievementRules.text(def, "name", locale), AchievementRules.text(def, "desc", locale)]
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	box.add_child(label)
	box.modulate.a = 0.0
	_toast_layer.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 40)
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.3)
	tw.tween_interval(3.5)
	tw.tween_property(box, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void:
		box.queue_free()
		_show_next_toast())
