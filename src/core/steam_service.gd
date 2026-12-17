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
	var result: Variant = _steam.steamInitEx(false, APP_ID)
	var status: int = result.get("status", 1) if result is Dictionary else 1
	_available = status == 0
	if _available:
		print("[Steam] Initialized as %s" % get_persona_name())
	else:
		push_warning("[Steam] Init failed (status %d) - running offline." % status)
		_steam = null
	EventBus.steam_status_changed.emit(_available)
