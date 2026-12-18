class_name CupData
extends Resource
## A cup: ordered list of tracks plus the Grand Prix point table (8 players).

@export var id: StringName = &"cup_mud"
@export var display_key: String = "CUP_MUD"
@export var tracks: Array[TrackData] = []
@export var unlock_cost: int = 0
@export var unlock_level: int = 0                       # 0 = not level-gated; see UnlockCatalog
## Cup that must be finished on the podium (top 3) to unlock this one. Empty = open from the start.
@export var requires_cup: StringName = &""
@export var sort_order: int = 0                         # order in the menus
@export var points_table: PackedInt32Array = PackedInt32Array([15, 12, 10, 8, 6, 4, 2, 1])


func points_for_place(place_index: int) -> int:
	if place_index < 0 or place_index >= points_table.size():
		return 0
	return points_table[place_index]
