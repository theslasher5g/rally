class_name ItemData
extends Resource
## One power-up. Pick weights (percent, each position sums to 100) are per race position: index 0 = 1st place ... index 7 = 8th place.

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

@export var id: StringName = &"mud_bomb"
@export var display_key: String = "ITEM_MUD_BOMB"
@export var asset_id: String = "mud_bomb"               # /assets/items/item_{asset_id}.glb
@export var uses: int = 1
## One of attack, defense, boost, tactic, chaos (see docs/GAME_DESIGN.md).
@export var category: StringName = &"attack"
@export var rarity: Rarity = Rarity.COMMON
## Only rolled in team modes (e.g. Radio Call).
@export var team_only: bool = false
@export var scene: PackedScene                          # gameplay scene (added in M3)
## Probability weight per position (8 entries). Back positions get stronger items.
@export var position_weights: PackedFloat32Array = PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1])


func weight_for_position(position_index: int) -> float:
	if position_weights.is_empty():
		return 0.0
	return position_weights[clampi(position_index, 0, position_weights.size() - 1)]


## Picks an item for a race position using a seeded RNG (deterministic for network sync).
## Items flagged `team_only` are skipped unless `team_mode` is true, and so are the ids in `blocked`.
static func roll(items: Array[ItemData], position_index: int, rng: RandomNumberGenerator,
		team_mode: bool = false, blocked: Array[StringName] = []) -> ItemData:
	var pool: Array[ItemData] = []
	var total := 0.0
	for it in items:
		if (it.team_only and not team_mode) or blocked.has(it.id):
			continue
		pool.append(it)
		total += it.weight_for_position(position_index)
	if total <= 0.0:
		return null
	var r := rng.randf() * total
	for it in pool:
		r -= it.weight_for_position(position_index)
		if r <= 0.0:
			return it
	return pool[pool.size() - 1]

