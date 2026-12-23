extends Node
## Autoload: daily/weekly challenges and the season track. Counts the local player's stats from
## EventBus.stat_added, awards season points and pays out claimed rewards. State is in the save
## (works offline); the season points are mirrored to a Steam leaderboard.

var cfg: Dictionary = {}
var seasons: Dictionary = {}


func _ready() -> void:
	cfg = ChallengeRules.load_config()
	seasons = ChallengeRules.load_seasons()
	EventBus.stat_added.connect(_on_stat_added)
	EventBus.player_race_result.connect(_on_race_result)
	refresh()


func now() -> int:
	return int(Time.get_unix_time_from_system())


## Rolls daily/weekly/season state over when the date changed. Call when opening the menu.
func refresh() -> void:
	var data := SaveManager.data
	var changed := ChallengeRules.refresh(data, cfg, now())
	changed = ChallengeRules.refresh_season(data, seasons, now()) or changed
	if changed:
		SaveManager.save_game()


func season_number() -> int:
	return int(SaveManager.data["season"]["number"])


func theme() -> Dictionary:
	return ChallengeRules.theme_of(season_number(), seasons)


## Claims a finished challenge and pays coins, xp and season points. Returns the unlock summary
## from Progression (level-ups) merged with the reward, or {} if nothing was claimable.
func claim(def: Dictionary) -> Dictionary:
	var data := SaveManager.data
	var reward := ChallengeRules.claim(data, cfg, def, now())
	if reward.is_empty():
		return {}
	var summary := Progression.apply_reward(data, reward, 0, UnlockCatalog.entries())
	_add_season_points(int(reward["points"]))
	summary["points"] = int(reward["points"])
	summary["streak"] = int(reward["streak"])
	SaveManager.save_game()
	return summary


func claim_tier(index: int) -> Dictionary:
	var data := SaveManager.data
	var res := ChallengeRules.claim_tier(data, seasons, index)
	if res.is_empty():
		return {}
	SaveManager.add_coins(int(res["coins"]))
	SaveManager.save_game()
	return res


## Number of rewards waiting to be claimed (for a badge in the main menu).
func claimable_count() -> int:
	var data := SaveManager.data
	var n := 0
	for kind in ["daily", "weekly"]:
		for d in ChallengeRules.active(data, cfg, kind):
			if ChallengeRules.is_complete(data, d) and not ChallengeRules.is_claimed(data, d):
				n += 1
	for i in (seasons.get("tiers", []) as Array).size():
		if int(data["season"]["points"]) >= int(seasons["tiers"][i]["points"]) \
				and not (data["season"]["claimed"] as Array).has(i):
			n += 1
	return n


func _on_stat_added(stat: String, amount: int) -> void:
	refresh()
	for key in ChallengeRules.add_stat(SaveManager.data, cfg, stat, amount):
		EventBus.challenge_completed.emit(key)
		_toast_challenge(key)


func _toast_challenge(key: String) -> void:
	for kind in ["daily", "weekly"]:
		for d in ChallengeRules.active(SaveManager.data, cfg, kind):
			if ChallengeRules.key_of(d) == key:
				ToastStack.push(get_tree(), tr("TOAST_CHALLENGE"), ChallengeRules.text(d, TranslationServer.get_locale()),
						AssetLoader.ui_path("challenge_%s" % kind))
				return


func _on_race_result(info: Dictionary) -> void:
	var mode := int(info.get("mode", GameMode.Kind.SINGLE_RACE))
	var enriched := info.duplicate()
	enriched["time_trial"] = mode == GameMode.Kind.TIME_TRIAL
	enriched["battle"] = GameMode.is_battle(mode as GameMode.Kind)
	_add_season_points(ChallengeRules.race_points(enriched, seasons, season_number()))
	SaveManager.save_game()


func _add_season_points(points: int) -> void:
	if points <= 0:
		return
	var tiers: Array = seasons.get("tiers", [])
	var before := int(SaveManager.data["season"]["points"])
	ChallengeRules.add_points(SaveManager.data, points)
	var after := before + points
	for i in tiers.size():
		if before < int(tiers[i]["points"]) and after >= int(tiers[i]["points"]):
			EventBus.season_tier_reached.emit(i)
			ToastStack.push(get_tree(), tr("TOAST_SEASON"), "%s %d" % [tr("CH_TIER"), i + 1],
					AssetLoader.ui_path("season_tier_%d" % mini(i + 1, 3)))
	Leaderboards.submit_season_points(season_number(), after)
