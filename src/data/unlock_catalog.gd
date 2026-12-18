class_name UnlockCatalog
extends RefCounted
## Read-only list of everything that can be unlocked, built from the data resources.
## Entry: {category, id, key, cost, level, cup}. Rule per entry:
##   cost == 0 and level == 0 -> available from the start
##   cost == 0 and level  > 0 -> free reward when the player reaches `level`
##   cost  > 0 and level == 0 -> can be bought with coins any time
##   cost  > 0 and level  > 0 -> can be bought with coins once `level` is reached
##   cup  != ""              -> trophy reward: cups open with a podium (top 3) in cup `cup`,
##                            vehicles with the gold trophy (1st place) in cup `cup`
## Drivers are all free; coins only buy cosmetics and parts.

const SOURCES := {
	"drivers": "res://data/drivers",
	"karts": "res://data/karts",
	"tracks": "res://data/tracks",
	"cups": "res://data/cups",
	"parts": "res://data/parts",
}


static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for source: String in SOURCES:
		for res: Resource in _load_dir(SOURCES[source]):
			var category := source
			if res is PartData:
				category = PartData.category_for_slot((res as PartData).slot)
			var cup := ""
			if res is CupData:
				cup = String((res as CupData).requires_cup)
			elif res is KartStats:
				cup = String((res as KartStats).unlock_cup)
			out.append(make_entry(category, String(res.get("id")), String(res.get("display_key")),
					int(res.get("unlock_cost")), int(res.get("unlock_level")), cup))
	return out


static func make_entry(category: String, id: String, key: String, cost: int, level: int, cup := "") -> Dictionary:
	return {"category": category, "id": id, "key": key, "cost": cost, "level": level, "cup": cup}


## True for entries the player owns from the beginning.
static func is_default(e: Dictionary) -> bool:
	return int(e["cost"]) == 0 and int(e["level"]) == 0 and String(e.get("cup", "")) == ""


## True for entries that are given for free at their level.
static func is_level_reward(e: Dictionary) -> bool:
	return int(e["cost"]) == 0 and int(e["level"]) > 0 and String(e.get("cup", "")) == ""


## True for entries that are won with a cup trophy.
static func is_trophy_reward(e: Dictionary) -> bool:
	return String(e.get("cup", "")) != ""


## True when the player may buy (or is given) the entry at this level.
static func is_reachable(e: Dictionary, player_level: int) -> bool:
	return player_level >= int(e["level"])


static func _load_dir(dir_path: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var files := DirAccess.get_files_at(dir_path)
	files.sort()
	for file in files:
		var f := file.trim_suffix(".remap")
		if f.ends_with(".tres"):
			var res := load("%s/%s" % [dir_path, f])
			if res != null:
				out.append(res)
	return out
