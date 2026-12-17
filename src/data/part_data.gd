class_name PartData
extends Resource
## One kart part or cosmetic: tires, spoiler/glider, paint, sticker, horn, victory pose or game mode.
## Stat parts carry small percentage modifiers. Each part trades strengths for weaknesses (the sum of
## the five main modifiers is ~0), so no part is strictly better than another: no pay-to-win.

const SLOTS: Array[String] = ["tires", "spoiler", "paint", "sticker", "horn", "pose", "mode"]

@export var id: StringName = &"tires_default"
@export var display_key: String = "PART_TIRES_DEFAULT"
@export_enum("tires", "spoiler", "paint", "sticker", "horn", "pose", "mode") var slot: String = "tires"
@export_range(-0.3, 0.3) var speed_mod: float = 0.0
@export_range(-0.3, 0.3) var accel_mod: float = 0.0
@export_range(-0.3, 0.3) var handling_mod: float = 0.0
@export_range(-0.3, 0.3) var grip_mod: float = 0.0
@export_range(-0.3, 0.3) var drift_mod: float = 0.0
@export_range(-0.5, 0.5) var mass_mod: float = 0.0
@export var color: Color = Color.WHITE                  # paint only
@export var asset_id: String = ""                       # sticker/horn/pose asset id
@export var unlock_cost: int = 0
@export var unlock_level: int = 0                       # see UnlockCatalog for the rule


## Sum of the five performance modifiers. ~0 for every balanced part.
func balance() -> float:
	return speed_mod + accel_mod + handling_mod + grip_mod + drift_mod


## Save-file category (plural) for a slot name, e.g. "spoiler" -> "spoilers".
static func category_for_slot(slot_name: String) -> String:
	if slot_name == "mode":
		return "modes"
	return slot_name if slot_name.ends_with("s") else slot_name + "s"
