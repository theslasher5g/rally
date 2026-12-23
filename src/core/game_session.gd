extends Node
## Autoload: the selected game mode and the progress through a Grand Prix. Menus fill it, the
## race scene reads it. When `active` is false (command line / CI runs) the race scene keeps its
## own defaults.

const RACE_SCENE := "res://scenes/race_test.tscn"
const MAIN_MENU := "res://scenes/menu/main_menu.tscn"
const MODE_MENU := "res://scenes/menu/mode_menu.tscn"

var active := false
var mode: GameMode.Kind = GameMode.Kind.SINGLE_RACE
var mirror := false
## Lobby switch "Fahrer-Boni": driver passives (max +-3 %) apply only when true. Default OFF.
## Deliberately not cleared by reset(); the lobby host syncs it to all peers.
var driver_bonuses := false
var cup: CupData
var track: TrackData
var track_index := 0
var laps := 3
## Fixed for a whole Grand Prix: the same opponents (driver, vehicle, strength) in every race.
var field_seed := 0
var standings := CupStandings.new()
var last_race_places: Dictionary = {}   # kart_id -> place index of the race that just ended


func reset() -> void:
	active = false
	mode = GameMode.Kind.SINGLE_RACE
	mirror = false
	cup = null
	track = null
	track_index = 0
	standings.clear()
	last_race_places.clear()


func start_single(kind: GameMode.Kind, track_data: TrackData, mirrored := false) -> void:
	reset()
	active = true
	mode = kind
	track = track_data
	laps = track_data.laps if track_data != null else 3
	mirror = mirrored and GameMode.supports_mirror(kind)


func start_battle(kind: GameMode.Kind) -> void:
	reset()
	active = true
	mode = kind
	laps = 999


func start_grand_prix(cup_data: CupData, mirrored := false) -> void:
	reset()
	active = true
	mode = GameMode.Kind.GRAND_PRIX
	field_seed = randi()
	cup = cup_data
	mirror = mirrored
	_select_track(0)


func _select_track(index: int) -> void:
	track_index = index
	track = cup.tracks[index] if cup != null and index < cup.tracks.size() else null
	laps = track.laps if track != null else 3


## Race scene track id: arena for battles, otherwise the id of the selected track.
func track_id() -> String:
	if GameMode.is_battle(mode):
		return GameMode.ARENA_TRACK_ID
	return String(track.id) if track != null else "farm"


## Bot difficulty the player picked for offline races (remembered in the settings).
func bot_level() -> BotDriver.Difficulty:
	return clampi(int(Settings.get_value("gameplay", "bot_level")), 0, 2) as BotDriver.Difficulty


func has_next_race() -> bool:
	return mode == GameMode.Kind.GRAND_PRIX and cup != null and track_index + 1 < cup.tracks.size()


## Called by the race scene when a race ends. `places`: kart_id -> place index (0 = 1st).
func report_race(places: Dictionary) -> void:
	last_race_places = places
	if mode == GameMode.Kind.GRAND_PRIX:
		standings.add_race(places, cup)


## Moves a Grand Prix to the next track. Returns false when the cup is over.
func advance() -> bool:
	if not has_next_race():
		return false
	_select_track(track_index + 1)
	return true


func is_mirror_unlocked() -> bool:
	return SaveManager.is_unlocked("modes", "mode_mirror") or int(SaveManager.data.get("level", 1)) >= 10
