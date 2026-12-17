class_name ItemPool
extends RefCounted
## The items that can come out of an item box in the current build (M3 ships five).
## Probabilities by race position live in the ItemData resources (`position_weights`).

const ACTIVE_IDS: Array[StringName] = [
	&"mud_bomb", &"oil_slick", &"tire_stack", &"homing_rocket", &"water_cannon", &"leader_hunter",
	&"rock_cannon", &"spare_tire", &"fog_light", &"shield", &"mud_armor", &"nitro", &"jump_ramp",
	&"slipstream_capsule", &"workshop_boost", &"nitro_triple", &"tow_rope", &"compass", &"magnet",
	&"rear_reflector", &"radio_call", &"chaos_dice",
]

## Item ids that exist as thrown/placed objects (index = id in the projectile packets, M5 netcode).
const PROJECTILE_IDS: Array[StringName] = [
	&"mud_bomb", &"oil_slick", &"homing_rocket", &"leader_hunter", &"tire_stack", &"rock_cannon", &"jump_ramp",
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
static func roll(position_index: int, rng: RandomNumberGenerator, team_mode := false) -> ItemData:
	return ItemData.roll(active_items(), position_index, rng, team_mode)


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
		&"spare_tire": return Color(0.3, 0.3, 0.35)
		&"fog_light": return Color(0.95, 0.95, 0.7)
		&"mud_armor": return Color(0.55, 0.38, 0.2)
		&"jump_ramp": return Color(0.95, 0.75, 0.2)
		&"slipstream_capsule": return Color(0.6, 0.85, 1.0)
		&"workshop_boost": return Color(0.9, 0.9, 0.95)
		&"nitro_triple": return Color(0.1, 0.45, 1.0)
		&"tow_rope": return Color(0.75, 0.6, 0.3)
		&"compass": return Color(0.9, 0.5, 0.2)
		&"magnet": return Color(0.9, 0.2, 0.3)
		&"rear_reflector": return Color(0.85, 0.85, 0.2)
		&"radio_call": return Color(0.3, 0.8, 0.9)
		&"chaos_dice": return Color(0.75, 0.3, 0.95)
	return Color.MAGENTA
