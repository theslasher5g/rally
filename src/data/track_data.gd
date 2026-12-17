class_name TrackData
extends Resource
## Metadata for one race track. The playable scene is added in M1 (graybox) and later.

@export var id: StringName = &"farm"
@export var display_key: String = "TRACK_FARM"
@export var track_asset_id: String = "farm"             # /assets/tracks/{id}/
@export var scene: PackedScene
@export var laps: int = 3
@export var twist_key: String = "TWIST_FARM"            # short description of the track twist
@export var twist_script: Script                        # reusable twist component (later milestones)
@export var music_track: String = "farm"
@export var unlock_cost: int = 0
@export var unlock_level: int = 0                       # 0 = not level-gated; see UnlockCatalog
