class_name DriverData
extends Resource
## A playable character. Drivers are mostly cosmetic (model, portrait, voice, gags, unlock cost).
## Performance comes from the vehicle (see KartStats). The only gameplay hook is an optional,
## tiny passive bonus (max +-DriverBonus.MAX_PERCENT, default 0) that applies only when the global
## lobby switch "driver bonuses" is ON (default OFF). See docs/GAME_DESIGN.md.

@export var id: StringName = &"driver_default"
@export var display_key: String = "DRIVER_DEFAULT"
@export var char_id: String = "default"                  # asset id in /assets/characters/
@export var unlock_cost: int = 0
@export var unlock_level: int = 0                       # 0 = not level-gated; see UnlockCatalog
@export var sort_order: int = 0                         # order in the selection menu
@export var voice_set: StringName = &"default"

@export_group("Cosmetics")
## Horn clip set: audio/horn_SET_N.ogg. Empty = the shared kart horn.
@export var horn_set: StringName = &""
## Victory pose played on the podium (animation name in the character GLB).
@export var win_pose: StringName = &"win"
## Visual/audio gag ids, see DriverGags. Local only, never networked.
@export var gags: Array[StringName] = []

@export_group("Passive")
## Which value the passive touches: "", "grip", "top_speed", "accel", "handling".
@export var passive_stat: StringName = &""
## Surface id the passive is limited to ("" = all surfaces).
@export var passive_surface: StringName = &""
## Percent change, clamped to +-DriverBonus.MAX_PERCENT. 0 = no passive.
@export var passive_percent: float = 0.0
