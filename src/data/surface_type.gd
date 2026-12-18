class_name SurfaceType
extends Resource
## Describes how a ground surface behaves and looks. Referenced by track collision via
## PhysicsMaterial + metadata "surface_id", see docs/ARCHITECTURE.md.

@export var id: StringName = &"asphalt"
@export var display_key: String = "SURFACE_ASPHALT"
@export var physics_material: PhysicsMaterial

@export_group("Driving")
## Multiplier on lateral grip (1.0 = baseline asphalt).
@export_range(0.0, 2.0, 0.01) var grip: float = 1.0
## Multiplier on top speed.
@export_range(0.0, 2.0, 0.01) var speed_multiplier: float = 1.0
## Multiplier on acceleration.
@export_range(0.0, 2.0, 0.01) var acceleration_multiplier: float = 1.0
## Extra drag applied while on this surface (mud brakes, sand slows).
@export_range(0.0, 5.0, 0.01) var drag: float = 0.0
## How easily the kart drifts (higher = slides more).
@export_range(0.0, 2.0, 0.01) var drift_factor: float = 1.0

@export_group("Visuals")
## Color that accumulates on karts (mud brown, sand beige, snow white).
@export var dirt_color: Color = Color(0.35, 0.22, 0.12)
## Dirt added per second while driving (0 = no dirt, negative = washes off, e.g. water).
@export_range(-2.0, 2.0, 0.01) var dirt_rate: float = 0.0
@export var particle_scene: PackedScene
@export var tire_track_decal: StringName = &""
## How deep the kart sinks into this surface (metres, visual only; mud / shallow water).
@export_range(0.0, 0.5, 0.01) var sink_depth: float = 0.0

@export_group("Audio")
@export var sfx_loop_name: StringName = &""
@export var rumble_strength: float = 0.0
