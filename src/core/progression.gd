class_name Progression
extends RefCounted
## Pure progression rules: XP curve, race rewards, level-up unlocks. No state of its own: it works on
## the save dictionary (SaveManager.data) so it can be unit-tested without autoloads.

const MAX_LEVEL := 50
## Extra coins per finishing place (index 0 = 1st). Coins picked up on the track are added on top.
const PLACE_COINS: Array[int] = [60, 45, 35, 25, 18, 12, 8, 5]
const BASE_XP := 40
const XP_PER_BEATEN_KART := 15
const WIN_XP := 50


## Total XP needed to reach `level` (level 1 = 0).
static func xp_for_level(level: int) -> int:
	if level <= 1:
		return 0
	return int(round(60.0 * pow(float(level - 1), 1.6)))


static func level_for_xp(xp: int) -> int:
	var level := 1
	while level < MAX_LEVEL and xp >= xp_for_level(level + 1):
		level += 1
	return level


## 0..1 progress inside the current level (1.0 at max level).
static func level_progress(xp: int) -> float:
	var level := level_for_xp(xp)
	if level >= MAX_LEVEL:
		return 1.0
	var lo := xp_for_level(level)
	var hi := xp_for_level(level + 1)
	return clampf(float(xp - lo) / float(hi - lo), 0.0, 1.0)


## Reward for one finished race. `place` is 1-based.
static func race_reward(place: int, racer_count: int, coins_collected: int) -> Dictionary:
	var idx := clampi(place - 1, 0, PLACE_COINS.size() - 1)
	var beaten := maxi(racer_count - place, 0)
	var xp := BASE_XP + beaten * XP_PER_BEATEN_KART + (WIN_XP if place == 1 else 0)
	return {"coins": maxi(coins_collected, 0) + PLACE_COINS[idx], "xp": xp}


## Adds a reward to the save data, updates stats and level, and gives level rewards.
## `catalog` is UnlockCatalog.entries() (injectable for tests). Returns a summary for the UI.
static func apply_reward(data: Dictionary, reward: Dictionary, place: int, catalog: Array[Dictionary]) -> Dictionary:
	var level_before := int(data.get("level", 1))
	data["coins"] = maxi(0, int(data.get("coins", 0)) + int(reward["coins"]))
	data["xp"] = int(data.get("xp", 0)) + int(reward["xp"])
	var stats: Dictionary = data["stats"]
	stats["races"] = int(stats.get("races", 0)) + 1
	if place == 1:
		stats["wins"] = int(stats.get("wins", 0)) + 1
	var level_after := level_for_xp(int(data["xp"]))
	data["level"] = level_after
	return {
		"coins": int(reward["coins"]),
		"xp": int(reward["xp"]),
		"level_before": level_before,
		"level_after": level_after,
		"unlocks": grant_level_rewards(data, catalog),
	}


## Unlocks every free level reward up to the current level. Returns "category:id" strings of new ones.
static func grant_level_rewards(data: Dictionary, catalog: Array[Dictionary]) -> Array[String]:
	var granted: Array[String] = []
	var level := int(data.get("level", 1))
	var unlocked: Dictionary = data["unlocked"]
	for e in catalog:
		if not UnlockCatalog.is_level_reward(e) or int(e["level"]) > level:
			continue
		var list: Array = unlocked.get(e["category"], [])
		if not list.has(e["id"]):
			list.append(e["id"])
			unlocked[e["category"]] = list
			granted.append("%s:%s" % [e["category"], e["id"]])
	return granted


## Why an entry cannot be bought right now. "" = it can be bought (or is already owned).
static func purchase_block(data: Dictionary, e: Dictionary) -> String:
	var list: Array = data["unlocked"].get(e["category"], [])
	if list.has(e["id"]):
		return ""
	if int(data.get("level", 1)) < int(e["level"]):
		return "level"
	if int(e["cost"]) <= 0:
		return "level"
	if int(data.get("coins", 0)) < int(e["cost"]):
		return "coins"
	return ""
