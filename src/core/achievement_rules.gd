class_name AchievementRules
extends RefCounted
## Pure achievement logic (no autoloads): loading the definition list and checking which
## achievements a stat state reaches. Definitions live in res://data/achievements.json.
## An achievement is reached when stat value >= target. A stat is either an integer counter
## (data["stats"][name]) or the size of a set (data["stat_sets"][name], e.g. distinct tracks won).

const DEFS_PATH := "res://data/achievements.json"


## Loads the definition list. Entry: {api, stat, target, hidden, icon, name{en,de}, desc{en,de}}.
static func load_defs(path: String = DEFS_PATH) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		push_warning("Achievement definitions missing: %s" % path)
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and parsed.get("achievements") is Array:
		for e: Variant in parsed["achievements"]:
			if e is Dictionary:
				out.append(e)
	return out


## Current value of a stat: set size if a set with that name exists, else the counter.
static func stat_value(data: Dictionary, stat: String) -> int:
	var sets: Dictionary = data.get("stat_sets", {})
	if sets.has(stat):
		return (sets[stat] as Array).size()
	return int(data.get("stats", {}).get(stat, 0))


## Adds `amount` to an integer counter.
static func add(data: Dictionary, stat: String, amount: int = 1) -> void:
	var stats: Dictionary = data["stats"]
	stats[stat] = int(stats.get(stat, 0)) + amount


## Raises a counter to `value` if it is higher than the stored one (levels, unlock counts).
static func set_max(data: Dictionary, stat: String, value: int) -> void:
	var stats: Dictionary = data["stats"]
	stats[stat] = maxi(int(stats.get(stat, 0)), value)


## Adds `member` to a set stat. Returns true if it was new.
static func add_to_set(data: Dictionary, stat: String, member: String) -> bool:
	if not data.has("stat_sets"):
		data["stat_sets"] = {}
	var sets: Dictionary = data["stat_sets"]
	var list: Array = sets.get(stat, [])
	if list.has(member):
		return false
	list.append(member)
	sets[stat] = list
	return true


## API names of achievements that are reached by `data` but not yet in data["achievements"].
static func newly_reached(data: Dictionary, defs: Array[Dictionary]) -> Array[String]:
	var owned: Array = data.get("achievements", [])
	var out: Array[String] = []
	for d in defs:
		var api := String(d["api"])
		if not owned.has(api) and stat_value(data, String(d["stat"])) >= int(d["target"]):
			out.append(api)
	return out


## Localized text of a definition field ("name" or "desc"), falls back to English.
static func text(def: Dictionary, field: String, locale: String) -> String:
	var t: Dictionary = def.get(field, {})
	var lang := locale.substr(0, 2)
	return String(t.get(lang, t.get("en", "")))


## All distinct stat names used by the definitions (the Steam stats to create).
static func stat_names(defs: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for d in defs:
		var s := String(d["stat"])
		if not out.has(s):
			out.append(s)
	return out
