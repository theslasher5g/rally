extends Node
## Autoload: per-track time trial leaderboards and the season points board on Steam.
## Offline (or without Steam) the screens fall back to the local best time from GhostStore.
## Boards: "TT_<track_id>" (ascending, time in ms) and "SEASON_<number>" (descending points).

signal entries_ready(board_name: String, entries: Array)

var _handles: Dictionary = {}     # board name -> handle
var _board_of: Dictionary = {}    # handle -> board name
var _pending: Dictionary = {}     # board name -> Array[Callable] run once the handle is known


func _ready() -> void:
	SteamService.leaderboard_found.connect(_on_found)
	SteamService.leaderboard_entries.connect(_on_entries)
	EventBus.player_race_result.connect(_on_race_result)
	EventBus.steam_status_changed.connect(func(available: bool) -> void:
		if available:
			upload_all_best())


static func track_board(track_id: String) -> String:
	return "TT_%s" % track_id


static func season_board(number: int) -> String:
	return "SEASON_%d" % number


static func time_to_score(seconds: float) -> int:
	return int(round(seconds * 1000.0))


static func score_to_text(score: int) -> String:
	var minutes := score / 60000
	var secs := (score % 60000) / 1000.0
	return "%d:%06.3f" % [minutes, secs]


func is_online() -> bool:
	return SteamService.is_available()


## Uploads a time trial result (Steam keeps only the best per player).
func submit_time(track_id: String, seconds: float) -> void:
	if seconds > 0.0:
		_with_handle(track_board(track_id), true, true, func(h: int) -> void:
			SteamService.leaderboard_upload(h, time_to_score(seconds), true))


func submit_season_points(number: int, points: int) -> void:
	_with_handle(season_board(number), false, false, func(h: int) -> void:
		SteamService.leaderboard_upload(h, points, false))


## Pushes every locally saved best time (e.g. records set before Steam was available).
func upload_all_best() -> void:
	for track_id: String in SaveManager.data.get("best_times", {}):
		submit_time(track_id, float(SaveManager.data["best_times"][track_id]))


## Requests entries; the result comes via `entries_ready`. Entry: {rank, name, score, is_me}.
func request(board_name: String, friends_only: bool) -> void:
	var as_time := board_name.begins_with("TT_")
	_with_handle(board_name, as_time, as_time, func(h: int) -> void:
		SteamService.leaderboard_download(h, friends_only))


## The local player's own best, for offline display: {rank 1, name, score, is_me}.
func local_entry(track_id: String) -> Dictionary:
	var best := GhostStore.best_time(track_id)
	if best < 0.0:
		return {}
	return {"rank": 1, "name": SteamService.get_persona_name(), "score": time_to_score(best), "is_me": true}


func _with_handle(board_name: String, ascending: bool, as_time: bool, then: Callable) -> void:
	if not SteamService.is_available():
		return
	if _handles.has(board_name):
		then.call(_handles[board_name])
		return
	var waiting: Array = _pending.get(board_name, [])
	waiting.append(then)
	_pending[board_name] = waiting
	if waiting.size() == 1:
		SteamService.leaderboard_find(board_name, ascending, as_time)


func _on_found(handle: int, board_name: String) -> void:
	_handles[board_name] = handle
	_board_of[handle] = board_name
	for cb: Callable in _pending.get(board_name, []):
		cb.call(handle)
	_pending.erase(board_name)


func _on_entries(handle: int, raw: Array) -> void:
	var board: String = _board_of.get(handle, "")
	if board == "":
		return
	var me := SteamService.get_steam_id()
	var out: Array = []
	for e: Variant in raw:
		if e is Dictionary:
			var sid := int(e.get("steam_id", 0))
			out.append({"rank": int(e.get("global_rank", 0)), "name": SteamService.persona_name_of(sid),
					"score": int(e.get("score", 0)), "is_me": sid == me})
	entries_ready.emit(board, out)


func _on_race_result(info: Dictionary) -> void:
	if int(info.get("mode", -1)) == GameMode.Kind.TIME_TRIAL:
		submit_time(String(info.get("track_id", "")), float(info.get("time", -1.0)))
