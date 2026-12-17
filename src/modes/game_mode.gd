class_name GameMode
extends RefCounted
## Game mode ids and rule helpers. Pure data, no scene access.

enum Kind { GRAND_PRIX, SINGLE_RACE, TIME_TRIAL, BATTLE_BALLOON, BATTLE_CTF }

const NAME_KEYS := {
	Kind.GRAND_PRIX: "MODE_GRAND_PRIX",
	Kind.SINGLE_RACE: "MODE_SINGLE_RACE",
	Kind.TIME_TRIAL: "MODE_TIME_TRIAL",
	Kind.BATTLE_BALLOON: "MODE_BATTLE_BALLOON",
	Kind.BATTLE_CTF: "MODE_BATTLE_CTF",
}

const BATTLE_BALLOONS := 3
const BATTLE_TIME_BALLOON := 180.0
const BATTLE_TIME_CTF := 240.0
const CTF_CAPTURES_TO_WIN := 3
const ARENA_TRACK_ID := "arena"


static func is_battle(kind: Kind) -> bool:
	return kind == Kind.BATTLE_BALLOON or kind == Kind.BATTLE_CTF


static func is_race(kind: Kind) -> bool:
	return not is_battle(kind)


## Time trial: one kart, no items, no bots, ghost of the best run.
static func has_bots(kind: Kind) -> bool:
	return kind != Kind.TIME_TRIAL


static func has_items(kind: Kind) -> bool:
	return kind != Kind.TIME_TRIAL


static func supports_mirror(kind: Kind) -> bool:
	return is_race(kind)


static func name_key(kind: Kind) -> String:
	return NAME_KEYS.get(kind, "MODE_SINGLE_RACE")
