class_name ItemPool
extends RefCounted
## The items that can come out of an item box in the current build (M3 ships five).
## Probabilities by race position live in the ItemData resources (`position_weights`).

const ACTIVE_IDS: Array[StringName] = [&"mud_bomb", &"nitro", &"oil_slick", &"homing_rocket", &"shield"]

static var _cache: Array[ItemData] = []


static func active_items() -> Array[ItemData]:
	if _cache.is_empty():
		for id in ACTIVE_IDS:
			var path := "res://data/items/%s.tres" % id
			if ResourceLoader.exists(path):
				_cache.append(load(path))
	return _cache


## Rolls an item for a 0-based race position with a seeded RNG (deterministic for netcode).
static func roll(position_index: int, rng: RandomNumberGenerator) -> ItemData:
	return ItemData.roll(active_items(), position_index, rng)


## Placeholder icon colour per item until the real HUD icons exist.
static func color_for(id: StringName) -> Color:
	match id:
		&"mud_bomb": return Color(0.45, 0.28, 0.12)
		&"nitro": return Color(0.2, 0.6, 1.0)
		&"oil_slick": return Color(0.12, 0.12, 0.16)
		&"homing_rocket": return Color(0.95, 0.25, 0.2)
		&"shield": return Color(0.4, 0.95, 0.6)
	return Color.MAGENTA
