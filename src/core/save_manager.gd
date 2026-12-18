extends Node
## Versioned local save data (progression, unlocks, stats) with optional Steam Cloud sync.
## File: user://save.json. Steam Cloud syncs the same file when Steam is available.

const SAVE_VERSION := 2
const SAVE_PATH := "user://save.json"
const CLOUD_FILE_NAME := "save.json"

var data: Dictionary = {}


func _ready() -> void:
	load_game()


## Tracks that are free from the start (cost 0, no level gate) come from the data resources.
static func _default_tracks() -> Array:
	var out: Array = ["farm"]
	for e in UnlockCatalog.entries():
		if e["category"] == "tracks" and UnlockCatalog.is_default(e) and not out.has(e["id"]):
			out.append(e["id"])
	return out


## Ids of a category that are owned from the start (drivers, vehicles and the first cup).
static func _default_ids(category: String, first: Array) -> Array:
	var out: Array = first.duplicate()
	for e in UnlockCatalog.entries():
		if e["category"] == category and UnlockCatalog.is_default(e) and not out.has(e["id"]):
			out.append(e["id"])
	return out


static func default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"coins": 0,
		"xp": 0,
		"level": 1,
		"unlocked": {
			"drivers": _default_ids("drivers", ["driver_default"]),
			"karts": _default_ids("karts", ["kart_default"]),
			"tires": ["tires_default"],
			"tracks": _default_tracks(),
			"cups": _default_ids("cups", ["cup_mud"]),
			"spoilers": ["spoiler_default"],
			"paints": ["paint_default"],
			"stickers": [],
			"horns": ["horn_default"],
			"poses": ["pose_default"],
			"modes": [],
		},
		"selected": {"driver": "driver_default", "kart": "kart_default"},
		# Equipped kart parts and cosmetics (ids from data/parts). "" = nothing equipped.
		"equipped": {
			"tires": "tires_default",
			"spoiler": "spoiler_default",
			"paint": "paint_default",
			"sticker": "",
			"horn": "horn_default",
			"pose": "pose_default",
		},
		# Best Grand Prix trophy per cup id: 1 = gold, 2 = silver, 3 = bronze.
		"trophies": {},
		"stats": {"races": 0, "wins": 0, "distance_m": 0.0},
		"best_times": {},
		"ghosts": {},
		# Steam API names of unlocked achievements (see data/achievements.json).
		"achievements": [],
		# Distinct-member stats for achievements (e.g. "tracks_won": ["farm", "jungle"]).
		"stat_sets": {},
		# Unix time of the last save, used to pick the newer of local file and Steam Cloud copy.
		"saved_at": 0,
	}


func load_game() -> void:
	data = default_data()
	var raw := _read_local()
	if SteamService.is_available():
		var cloud := _parse(SteamService.cloud_read(CLOUD_FILE_NAME))
		if raw.is_empty() or _newer(cloud, raw):
			raw = cloud
	if raw.is_empty():
		return
	data = migrate(raw)


func save_game() -> bool:
	data["saved_at"] = int(Time.get_unix_time_from_system())
	var text := JSON.stringify(data, "\t")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	f.close()
	if SteamService.is_available():
		SteamService.cloud_write(CLOUD_FILE_NAME, text.to_utf8_buffer())
	return true


## Upgrades old save dictionaries to SAVE_VERSION. Missing keys are filled from defaults.
static func migrate(raw: Dictionary) -> Dictionary:
	var out := default_data()
	var version: int = int(raw.get("version", 0))
	# v1 -> v2: new unlock categories and "equipped" come from the defaults via _merge.
	var defaults := default_data()["unlocked"] as Dictionary
	_merge(out, raw)
	# Defaults must always stay unlocked, even if an older file stored a shorter list.
	for category: String in defaults:
		var list: Array = out["unlocked"].get(category, [])
		for id: Variant in defaults[category]:
			if not list.has(id):
				list.append(id)
		out["unlocked"][category] = list
	out["level"] = Progression.level_for_xp(int(out["xp"]))
	out["version"] = SAVE_VERSION
	if version > SAVE_VERSION:
		push_warning("Save file is from a newer game version (%d)." % version)
	return out


## True if save `a` was written after save `b`.
static func _newer(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and int(a.get("saved_at", 0)) > int(b.get("saved_at", 0))


## Copies `source` over `target`. A value whose type does not match the default (damaged or
## hand-edited file) is ignored, so the rest of the game can rely on the structure.
static func _merge(target: Dictionary, source: Dictionary) -> void:
	for key: Variant in source:
		if target.has(key):
			var have: Variant = target[key]
			var got: Variant = source[key]
			if have is Dictionary:
				if got is Dictionary:
					_merge(have, got)
			elif have is Array:
				if got is Array:
					target[key] = got
			elif have is String:
				if got is String:
					target[key] = got
			elif (have is int or have is float) and (got is int or got is float):
				target[key] = got
		else:
			target[key] = source[key]


func add_coins(amount: int) -> void:
	data["coins"] = maxi(0, int(data["coins"]) + amount)


## Equips a part/cosmetic id in a slot ("tires", "spoiler", "paint", "sticker", "horn", "pose").
func equip(slot: String, id: String) -> void:
	data["equipped"][slot] = id


func equipped(slot: String) -> String:
	return str(data["equipped"].get(slot, ""))


func unlock(category: String, id: String) -> bool:
	var list: Array = data["unlocked"][category]
	if list.has(id):
		return false
	list.append(id)
	return true


func is_unlocked(category: String, id: String) -> bool:
	return data["unlocked"].get(category, []).has(id)


func _read_local() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	return _parse(FileAccess.get_file_as_bytes(SAVE_PATH))


static func _parse(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	return parsed if parsed is Dictionary else {}
