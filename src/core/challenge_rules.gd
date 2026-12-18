class_name ChallengeRules
extends RefCounted
## Pure rules for daily/weekly challenges and seasons (no autoloads, unit-testable).
## State lives in save data["challenges"] and data["season"]. Days are UTC days since 1970-01-01;
## weeks start on Monday. The same day gives every player the same challenges (seeded pick).

const CHALLENGES_PATH := "res://data/challenges.json"
const SEASONS_PATH := "res://data/seasons.json"
const SECONDS_PER_DAY := 86400


# --- loading ---

static func load_config(path: String = CHALLENGES_PATH) -> Dictionary:
	return _load_json(path)


static func load_seasons(path: String = SEASONS_PATH) -> Dictionary:
	return _load_json(path)


static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Missing config: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


# --- time keys ---

static func day_of(unix_time: int) -> int:
	return int(floor(float(unix_time) / SECONDS_PER_DAY))


## 1970-01-01 was a Thursday, so +3 makes Monday the first day of a week.
static func week_of(day: int) -> int:
	return int(floor(float(day + 3) / 7.0))


## Seconds until the next UTC midnight.
static func seconds_to_next_day(unix_time: int) -> int:
	return SECONDS_PER_DAY - posmod(unix_time, SECONDS_PER_DAY)


## Seconds until the next Monday 00:00 UTC.
static func seconds_to_next_week(unix_time: int) -> int:
	var day := day_of(unix_time)
	var days_left := (week_of(day) + 1) * 7 - 3 - day
	return days_left * SECONDS_PER_DAY - posmod(unix_time, SECONDS_PER_DAY)


# --- seeded pick ---

## Deterministic distinct pick of `count` ids from `pool` for a seed (Fisher-Yates with an LCG).
static func pick(pool: Array, count: int, seed_value: int) -> Array:
	var items := pool.duplicate()
	var state := posmod(seed_value * 2654435761 + 12345, 2147483647)
	for i in range(items.size() - 1, 0, -1):
		state = posmod(state * 1103515245 + 12345, 2147483647)
		var j := state % (i + 1)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp
	return items.slice(0, mini(count, items.size()))


# --- challenge state ---

static func default_state() -> Dictionary:
	return {"day": -1, "week": -1, "daily": [], "weekly": [], "progress": {}, "claimed": [],
			"streak": 0, "last_claim_day": -100}


## Makes sure the state holds today's/this week's challenges. Rolls over expired ones.
## Returns true if anything changed.
static func refresh(data: Dictionary, cfg: Dictionary, unix_time: int) -> bool:
	if not data.has("challenges") or not (data["challenges"] is Dictionary):
		data["challenges"] = default_state()
	var st: Dictionary = data["challenges"]
	var day := day_of(unix_time)
	var week := week_of(day)
	var changed := false
	var all: Array = cfg.get("challenges", [])
	if int(st.get("day", -1)) != day:
		st["daily"] = pick(_ids(all, "daily"), int(cfg.get("daily_count", 3)), day)
		_drop_keys(st, "d")
		st["day"] = day
		changed = true
		# Streak breaks when yesterday had no claimed daily challenge.
		if int(st.get("last_claim_day", -100)) < day - 1:
			st["streak"] = 0
	if int(st.get("week", -1)) != week:
		st["weekly"] = pick(_ids(all, "weekly"), int(cfg.get("weekly_count", 3)), week + 100000)
		_drop_keys(st, "w")
		st["week"] = week
		changed = true
	return changed


static func _ids(all: Array, kind: String) -> Array:
	var out: Array = []
	for c: Dictionary in all:
		if c.get("kind", "") == kind:
			out.append(c["id"])
	return out


## Removes progress/claim entries of a rolled-over scope ("d" daily, "w" weekly).
static func _drop_keys(st: Dictionary, prefix: String) -> void:
	var progress: Dictionary = st["progress"]
	for k in progress.keys():
		if String(k).begins_with(prefix + ":"):
			progress.erase(k)
	var claimed: Array = st["claimed"]
	for i in range(claimed.size() - 1, -1, -1):
		if String(claimed[i]).begins_with(prefix + ":"):
			claimed.remove_at(i)


static func find(cfg: Dictionary, id: String) -> Dictionary:
	for c: Dictionary in cfg.get("challenges", []):
		if c["id"] == id:
			return c
	return {}


## Progress key of a challenge in the save ("d:d_races").
static func key_of(def: Dictionary) -> String:
	return "%s:%s" % [String(def["kind"]).substr(0, 1), def["id"]]


## Active challenge definitions of a scope ("daily" or "weekly").
static func active(data: Dictionary, cfg: Dictionary, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in data["challenges"].get(kind, []):
		var d := find(cfg, id)
		if not d.is_empty():
			out.append(d)
	return out


static func progress_of(data: Dictionary, def: Dictionary) -> int:
	return mini(int(data["challenges"]["progress"].get(key_of(def), 0)), int(def["target"]))


static func is_complete(data: Dictionary, def: Dictionary) -> bool:
	return progress_of(data, def) >= int(def["target"])


static func is_claimed(data: Dictionary, def: Dictionary) -> bool:
	return (data["challenges"]["claimed"] as Array).has(key_of(def))


## Adds `amount` of a counted stat to every active challenge using it. Returns the keys
## of challenges that just became complete.
static func add_stat(data: Dictionary, cfg: Dictionary, stat: String, amount: int) -> Array[String]:
	var done: Array[String] = []
	var progress: Dictionary = data["challenges"]["progress"]
	for kind in ["daily", "weekly"]:
		for d in active(data, cfg, kind):
			if d["stat"] != stat:
				continue
			var before := progress_of(data, d)
			progress[key_of(d)] = before + amount
			if before < int(d["target"]) and is_complete(data, d):
				done.append(key_of(d))
	return done


## Marks a finished challenge as claimed. Returns {coins, xp, points}, or {} if not claimable.
## The first claimed daily of a day extends the streak and adds a streak bonus.
static func claim(data: Dictionary, cfg: Dictionary, def: Dictionary, unix_time: int) -> Dictionary:
	if def.is_empty() or not is_complete(data, def) or is_claimed(data, def):
		return {}
	var st: Dictionary = data["challenges"]
	(st["claimed"] as Array).append(key_of(def))
	var base: Dictionary = cfg.get("rewards", {}).get(def["kind"], {})
	var reward := {"coins": int(base.get("coins", 0)), "xp": int(base.get("xp", 0)),
			"points": int(base.get("points", 0)), "streak": 0}
	if def["kind"] == "daily":
		var day := day_of(unix_time)
		if int(st.get("last_claim_day", -100)) != day:
			st["streak"] = int(st.get("streak", 0)) + 1 if int(st["last_claim_day"]) == day - 1 else 1
			st["last_claim_day"] = day
			var days := mini(int(st["streak"]), int(cfg.get("streak_max", 7)))
			reward["coins"] += days * int(cfg.get("streak_bonus_coins", 10))
			reward["streak"] = int(st["streak"])
	return reward


## Text with "{n}" replaced by the target.
static func text(def: Dictionary, locale: String) -> String:
	var t: Dictionary = def.get("name", {})
	var s := String(t.get(locale.substr(0, 2), t.get("en", "")))
	return s.replace("{n}", str(int(def["target"])))


# --- seasons ---

## Season number for a day (0 = first season since the epoch).
static func season_number(day: int, seasons: Dictionary) -> int:
	var length := maxi(int(seasons.get("length_days", 28)), 1)
	return int(floor(float(day - int(seasons.get("epoch_day", 0))) / length))


static func theme_of(number: int, seasons: Dictionary) -> Dictionary:
	var themes: Array = seasons.get("themes", [])
	return themes[posmod(number, themes.size())] if not themes.is_empty() else {}


static func season_seconds_left(unix_time: int, seasons: Dictionary) -> int:
	var length := maxi(int(seasons.get("length_days", 28)), 1)
	var end_day := (season_number(day_of(unix_time), seasons) + 1) * length + int(seasons.get("epoch_day", 0))
	return end_day * SECONDS_PER_DAY - unix_time


## Resets points and claimed tiers when a new season has started. Returns true if reset.
static func refresh_season(data: Dictionary, seasons: Dictionary, unix_time: int) -> bool:
	var number := season_number(day_of(unix_time), seasons)
	var s: Dictionary = data.get("season", {})
	if not data.has("season") or int(s.get("number", -999)) != number:
		data["season"] = {"number": number, "points": 0, "claimed": []}
		return true
	return false


static func add_points(data: Dictionary, amount: int) -> void:
	data["season"]["points"] = int(data["season"]["points"]) + maxi(amount, 0)


## Season points for one finished race, doubled on the season's featured track.
static func race_points(info: Dictionary, seasons: Dictionary, number: int) -> int:
	var table: Dictionary = seasons.get("points", {})
	var pts := 0
	var is_tt := bool(info.get("time_trial", false))
	if not is_tt and not bool(info.get("battle", false)):
		pts += int(table.get("races", 0))
		if int(info.get("place", 0)) == 1:
			pts += int(table.get("wins", 0))
	if bool(info.get("new_record", false)):
		pts += int(table.get("tt_records", 0))
	if String(info.get("track_id", "")) == String(theme_of(number, seasons).get("track", "-")):
		pts *= int(table.get("featured_multiplier", 1))
	return pts


## Index of the next tier that is reached but not yet claimed, or -1.
static func claimable_tier(data: Dictionary, seasons: Dictionary) -> int:
	var tiers: Array = seasons.get("tiers", [])
	for i in tiers.size():
		if int(data["season"]["points"]) >= int(tiers[i]["points"]) \
				and not (data["season"]["claimed"] as Array).has(i):
			return i
	return -1


## Claims tier `index`. Applies the free unlock (if any) to the save; coins are returned for the
## caller to add. Returns {} if not claimable, else {coins, unlock: "category:id" or ""}.
static func claim_tier(data: Dictionary, seasons: Dictionary, index: int) -> Dictionary:
	var tiers: Array = seasons.get("tiers", [])
	if index < 0 or index >= tiers.size():
		return {}
	var t: Dictionary = tiers[index]
	var claimed: Array = data["season"]["claimed"]
	if claimed.has(index) or int(data["season"]["points"]) < int(t["points"]):
		return {}
	claimed.append(index)
	var unlock := ""
	var u: Array = t.get("unlock", [])
	if u.size() == 2:
		var list: Array = data["unlocked"].get(u[0], [])
		if not list.has(u[1]):
			list.append(u[1])
			data["unlocked"][u[0]] = list
			unlock = "%s:%s" % [u[0], u[1]]
	return {"coins": int(t.get("coins", 0)), "unlock": unlock}
