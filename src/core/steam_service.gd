extends Node
## Thin wrapper around GodotSteam. Everything else in the game talks to Steam only through this
## class, so the game runs without Steam (editor, tests, non-Steam builds, CI).
## GodotSteam is accessed dynamically via Engine.get_singleton to avoid a hard compile dependency.

## Steam test app id "Spacewar". Replace with the real App ID before release.
const APP_ID := 480

var _steam: Object = null
var _available := false


func _ready() -> void:
	_init_steam()


func _process(_delta: float) -> void:
	if _available:
		_steam.run_callbacks()


func is_available() -> bool:
	return _available


## The raw GodotSteam singleton (null offline). Only the network layer should use this.
func api() -> Object:
	return _steam


func get_persona_name() -> String:
	return _steam.getPersonaName() if _available else "Player"


func get_steam_id() -> int:
	return _steam.getSteamID() if _available else 0


# --- Achievements & stats ---
# API names and stat names are defined in data/achievements.json (see docs/STEAM_ACHIEVEMENTS.md).

func unlock_achievement(achievement_id: String) -> void:
	if not _available:
		return
	_steam.setAchievement(achievement_id)
	_steam.storeStats()


func has_achievement(achievement_id: String) -> bool:
	if not _available:
		return false
	var r: Variant = _steam.getAchievement(achievement_id)
	return r is Dictionary and bool(r.get("achieved", false))


## Writes a stat. Pass `store := false` when setting many stats, then call store_stats() once.
func set_stat_int(stat_name: String, value: int, store := true) -> void:
	if not _available:
		return
	_steam.setStatInt(stat_name, value)
	if store:
		_steam.storeStats()


func get_stat_int(stat_name: String) -> int:
	if not _available:
		return 0
	return int(_steam.getStatInt(stat_name))


func store_stats() -> void:
	if _available:
		_steam.storeStats()


## Shows the "x / y" progress popup of an achievement in the Steam overlay.
func indicate_progress(achievement_id: String, current: int, maximum: int) -> void:
	if _available:
		_steam.indicateAchievementProgress(achievement_id, current, maximum)


# --- Leaderboards ---
# GodotSteam 4.x signals: leaderboard_find_result(handle, found), leaderboard_score_uploaded(...),
# leaderboard_scores_downloaded(message, handle, entries). Handles are resolved by name via find.
# Verify the exact signal argument lists against the installed GodotSteam version at M6.

const LB_SORT_ASCENDING := 1
const LB_SORT_DESCENDING := 2
const LB_DISPLAY_NUMERIC := 1
const LB_DISPLAY_TIME_MS := 3
const LB_REQUEST_GLOBAL := 0
const LB_REQUEST_FRIENDS := 2


## Finds (or creates) a leaderboard; the result comes via `leaderboard_found(handle, name)`.
signal leaderboard_found(handle: int, board_name: String)
signal leaderboard_entries(handle: int, entries: Array)

var _lb_connected := false


func leaderboard_find(board_name: String, ascending: bool, as_time: bool) -> void:
	if not _available:
		return
	_connect_leaderboard_signals()
	_steam.findOrCreateLeaderboard(board_name,
			LB_SORT_ASCENDING if ascending else LB_SORT_DESCENDING,
			LB_DISPLAY_TIME_MS if as_time else LB_DISPLAY_NUMERIC)


func leaderboard_upload(handle: int, score: int, keep_best: bool) -> void:
	if _available and handle != 0:
		_steam.uploadLeaderboardScore(score, keep_best, PackedInt32Array(), handle)


## friends_only: entries of the friends list instead of the global top. Result: `leaderboard_entries`.
func leaderboard_download(handle: int, friends_only: bool, count: int = 20) -> void:
	if _available and handle != 0:
		_steam.downloadLeaderboardEntries(1, count,
				LB_REQUEST_FRIENDS if friends_only else LB_REQUEST_GLOBAL, handle)


func persona_name_of(steam_id: int) -> String:
	return String(_steam.getFriendPersonaName(steam_id)) if _available else ""


func _connect_leaderboard_signals() -> void:
	if _lb_connected:
		return
	_lb_connected = true
	_steam.leaderboard_find_result.connect(func(handle: int = 0, found: int = 0) -> void:
		if found == 1 and handle != 0:
			leaderboard_found.emit(handle, String(_steam.getLeaderboardName(handle))))
	_steam.leaderboard_scores_downloaded.connect(func(_message: String = "", handle: int = 0, result: Array = []) -> void:
		leaderboard_entries.emit(handle, result))


# --- Cloud ---

func cloud_write(file_name: String, bytes: PackedByteArray) -> bool:
	return _available and _steam.fileWrite(file_name, bytes)


## Unix time of the cloud copy (0 if missing or offline).
func cloud_timestamp(file_name: String) -> int:
	if not _available or not _steam.fileExists(file_name):
		return 0
	return int(_steam.getFileTimestamp(file_name))


func cloud_read(file_name: String) -> PackedByteArray:
	if not _available or not _steam.fileExists(file_name):
		return PackedByteArray()
	var size: int = _steam.getFileSize(file_name)
	var result: Variant = _steam.fileRead(file_name, size)
	if result is Dictionary:
		return result.get("buf", PackedByteArray())
	return PackedByteArray()


func _init_steam() -> void:
	if not Engine.has_singleton("Steam"):
		print("[Steam] GodotSteam not installed - running offline.")
		return
	_steam = Engine.get_singleton("Steam")
	# The first argument was `retrieve_stats: bool` in older GodotSteam builds, now it is the app id.
	var old_style := false
	for m: Dictionary in _steam.get_method_list():
		if m["name"] == "steamInitEx" and not (m["args"] as Array).is_empty():
			old_style = int(m["args"][0]["type"]) == TYPE_BOOL
	var result: Variant = _steam.steamInitEx(false, APP_ID) if old_style else _steam.steamInitEx(APP_ID, false)
	var status: int = result.get("status", 1) if result is Dictionary else 1
	_available = status == 0
	if _available:
		print("[Steam] Initialized as %s" % get_persona_name())
	else:
		push_warning("[Steam] Init failed (status %d) - running offline." % status)
		_steam = null
	EventBus.steam_status_changed.emit(_available)
