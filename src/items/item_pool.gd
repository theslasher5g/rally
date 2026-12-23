class_name ItemPool
extends RefCounted
## The items that can come out of an item box in the current build (22 items; see docs/GAME_DESIGN.md).
## Probabilities by race position live in the ItemData resources (`position_weights`).

const ACTIVE_IDS: Array[StringName] = [
	&"mud_bomb", &"tire_stack", &"nitro", &"jump_ramp", &"shield", &"air_horn",
	&"homing_rocket", &"water_cannon", &"workshop_boost", &"mud_armor", &"disco_ball", &"radio_call",
	&"leader_hunter", &"rock_cannon", &"tow_rope", &"mud_comet", &"shrink_ray", &"monster_wheels",
	&"chaos_dice", &"mud_wave", &"triple_nitro", &"rally_rocket",   # appended: net item index = position here
]

## Item ids that exist as thrown/placed objects (index = id in the projectile packets, M5 netcode).
const PROJECTILE_IDS: Array[StringName] = [
	&"mud_bomb", &"oil_slick", &"homing_rocket", &"leader_hunter", &"tire_stack", &"rock_cannon", &"jump_ramp",
	&"mud_comet",   # appended last: the index is the id in the network packets
]

static var _cache: Array[ItemData] = []


static func active_items() -> Array[ItemData]:
	if _cache.is_empty():
		for id in ACTIVE_IDS:
			var path := "res://data/items/%s.tres" % id
			if ResourceLoader.exists(path):
				_cache.append(load(path))
	return _cache


## Rolls an item for a 0-based race position with a seeded RNG (deterministic for netcode).
static func roll(position_index: int, rng: RandomNumberGenerator, team_mode := false,
		blocked: Array[StringName] = []) -> ItemData:
	return ItemData.roll(active_items(), position_index, rng, team_mode, blocked)


## Creates the projectile object for an item id (null if the item is not a thrown object).
static func create_projectile(id: StringName) -> ItemProjectile:
	match id:
		&"mud_bomb": return MudBomb.new()
		&"oil_slick": return OilSlick.new()
		&"homing_rocket": return HomingRocket.new()
		&"leader_hunter": return FlareShell.new()
		&"tire_stack": return TireStack.new()
		&"rock_cannon": return RockProjectile.new()
		&"jump_ramp": return JumpRamp.new()
		&"mud_comet": return MudComet.new()
	return null


## Placeholder icon colour per item until the real HUD icons exist.
static func color_for(id: StringName) -> Color:
	match id:
		&"mud_bomb": return Color(0.45, 0.28, 0.12)
		&"nitro": return Color(0.2, 0.6, 1.0)
		&"oil_slick": return Color(0.12, 0.12, 0.16)
		&"homing_rocket": return Color(0.95, 0.25, 0.2)
		&"shield": return Color(0.4, 0.95, 0.6)
		&"tire_stack": return Color(0.18, 0.18, 0.18)
		&"water_cannon": return Color(0.35, 0.75, 1.0)
		&"leader_hunter": return Color(1.0, 0.85, 0.3)
		&"rock_cannon": return Color(0.5, 0.46, 0.4)
		&"mud_armor": return Color(0.55, 0.38, 0.2)
		&"jump_ramp": return Color(0.95, 0.75, 0.2)
		&"workshop_boost": return Color(0.9, 0.9, 0.95)
		&"tow_rope": return Color(0.75, 0.6, 0.3)
		&"radio_call": return Color(0.3, 0.8, 0.9)
		&"air_horn": return Color(1.0, 0.8, 0.1)
		&"mud_comet": return Color(0.55, 0.32, 0.12)
		&"shrink_ray": return Color(0.5, 1.0, 0.4)
		&"disco_ball": return Color(1.0, 0.4, 0.85)
		&"monster_wheels": return Color(0.9, 0.35, 0.1)
		&"chaos_dice": return Color(0.75, 0.3, 0.95)
		&"mud_wave": return Color(0.5, 0.33, 0.15)
		&"triple_nitro": return Color(0.1, 0.8, 1.0)
		&"rally_rocket": return Color(1.0, 0.45, 0.1)
	return Color.MAGENTA
