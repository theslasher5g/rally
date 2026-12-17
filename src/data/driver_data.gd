class_name DriverData
extends Resource
## A playable character. Drivers are purely cosmetic (model, portrait, voice, unlock cost):
## they have NO stats or abilities. All performance comes from the vehicle (see KartStats).

@export var id: StringName = &"driver_default"
@export var display_key: String = "DRIVER_DEFAULT"
@export var char_id: String = "default"                  # asset id in /assets/characters/
@export var unlock_cost: int = 0
@export var unlock_level: int = 0                       # 0 = not level-gated; see UnlockCatalog
@export var voice_set: StringName = &"default"
