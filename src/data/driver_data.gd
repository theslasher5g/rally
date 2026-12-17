class_name DriverData
extends Resource
## A playable character. Bonus stats are small modifiers on top of the kart build.

@export var id: StringName = &"driver_default"
@export var display_key: String = "DRIVER_DEFAULT"
@export var char_id: String = "default"                  # asset id in /assets/characters/
@export_range(-0.2, 0.2) var speed_bonus: float = 0.0
@export_range(-0.2, 0.2) var accel_bonus: float = 0.0
@export_range(-0.2, 0.2) var handling_bonus: float = 0.0
@export var unlock_cost: int = 0
@export var unlock_level: int = 0                       # 0 = not level-gated; see UnlockCatalog
@export var voice_set: StringName = &"default"
