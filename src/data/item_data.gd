class_name ItemData
extends Resource
## One power-up. Pick weights are per race position: index 0 = 1st place ... index 7 = 8th place.

@export var id: StringName = &"mud_bomb"
@export var display_key: String = "ITEM_MUD_BOMB"
@export var asset_id: String = "mud_bomb"               # /assets/items/item_{asset_id}.glb
@export var uses: int = 1
@export var scene: PackedScene                          # gameplay scene (added in M3)
## Probability weight per position (8 entries). Back positions get stronger items.
@export var position_weights: PackedFloat32Array = PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1])


func weight_for_position(position_index: int) -> float:
	if position_weights.is_empty():
		return 0.0
	return position_weights[clampi(position_index, 0, position_weights.size() - 1)]


## Picks an item for a race position using a seeded RNG (deterministic for network sync).
static func roll(items: Array[ItemData], position_index: int, rng: RandomNumberGenerator) -> ItemData:
	var total := 0.0
	for it in items:
		total += it.weight_for_position(position_index)
	if total <= 0.0:
		return null
	var r := rng.randf() * total
	for it in items:
		r -= it.weight_for_position(position_index)
		if r <= 0.0:
			return it
	return items[items.size() - 1]
