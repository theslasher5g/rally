class_name AudioMath
extends RefCounted
## Pure helper functions for the audio logic (no nodes, fully unit-testable).

const GEARS := 5
const IDLE_RPM := 0.18
const RPM_SMOOTH := 10.0
## Surface id -> sfx loop name, used when SurfaceType.sfx_loop_name is empty.
const SURFACE_LOOPS := {
	&"asphalt": &"asphalt_loop", &"grass": &"gravel_loop", &"gravel": &"gravel_loop", &"rock": &"gravel_loop",
	&"curb": &"asphalt_loop", &"mud": &"mud_loop", &"clay": &"mud_loop",
	&"sand": &"sand_loop", &"black_sand": &"sand_loop",
	&"ice": &"ice_loop", &"snow": &"snow_loop", &"packed_snow": &"snow_loop",
	&"dust": &"dust_loop", &"leaves": &"leaves_loop", &"wood": &"wood_loop",
	&"cobblestone": &"cobble_loop", &"rails": &"rails_loop", &"water": &"water_loop",
}
## One-shot played when a kart enters a surface at speed.
const SURFACE_ENTER_SFX := {&"water": &"water_enter", &"mud": &"mud_splat"}
## One-shot played when a kart leaves a surface at speed.
const SURFACE_EXIT_SFX := {&"water": &"water_exit"}


## Simulated engine load 0..1 from speed. Climbs through each gear and drops on shifting.
static func engine_rpm(speed: float, top_speed: float, throttle: float) -> float:
	var f := clampf(absf(speed) / maxf(top_speed, 0.001), 0.0, 1.2)
	var gear_pos := f * float(GEARS)
	var gear := mini(int(gear_pos), GEARS - 1)
	var within := gear_pos - float(gear) if gear < GEARS - 1 else clampf(gear_pos - float(gear), 0.0, 1.0)
	var rpm := lerpf(0.4, 1.0, clampf(within, 0.0, 1.0)) if gear > 0 else lerpf(IDLE_RPM, 1.0, clampf(within, 0.0, 1.0))
	# Lifting the throttle lets the revs fall back towards idle.
	return lerpf(lerpf(IDLE_RPM, rpm, 0.55), rpm, clampf(throttle, 0.0, 1.0))


## Pitch scale of the engine layers for a given rpm, plus an offset while boosting.
static func engine_pitch(rpm: float, boosting: bool) -> float:
	return lerpf(0.75, 1.7, clampf(rpm, 0.0, 1.0)) + (0.12 if boosting else 0.0)


## Linear volumes (idle, rev) for the two engine layers; they crossfade over the rpm range.
static func engine_mix(rpm: float) -> Vector2:
	var r := clampf(rpm, 0.0, 1.0)
	return Vector2(clampf(1.0 - r * 1.3, 0.0, 1.0), clampf(r * 1.3 - 0.15, 0.0, 1.0))


static func surface_loop_name(surface: SurfaceType) -> StringName:
	if surface == null:
		return &"asphalt_loop"
	if surface.sfx_loop_name != &"":
		return surface.sfx_loop_name
	return SURFACE_LOOPS.get(surface.id, &"asphalt_loop")


## Linear volume of the surface rolling loop: silent in the air or standing still.
static func surface_volume(speed: float, top_speed: float, grounded_wheels: int) -> float:
	if grounded_wheels < 2:
		return 0.0
	return clampf(absf(speed) / maxf(top_speed, 0.001) * 1.3, 0.0, 1.0)


## Linear volume of the tire squeal: drifting or sliding sideways on the ground.
static func drift_volume(drifting: bool, lateral_speed: float, grounded_wheels: int) -> float:
	if grounded_wheels < 2:
		return 0.0
	var slide := clampf((absf(lateral_speed) - 2.0) / 8.0, 0.0, 1.0)
	return maxf(slide, 0.8 if drifting else 0.0)


## Target linear volume per music stem. `final_lap` is true once the last lap has started.
static func music_targets(racing: bool, final_lap: bool, finished: bool) -> Dictionary:
	if not racing:
		return {&"base": 0.8, &"drums": 0.0, &"lead": 0.0}
	if finished:
		return {&"base": 0.6, &"drums": 0.0, &"lead": 0.5}
	if final_lap:
		return {&"base": 1.0, &"drums": 1.0, &"lead": 1.0}
	return {&"base": 1.0, &"drums": 0.55, &"lead": 0.0}


## True when the lap just completed (count `completed`) means the last lap begins.
static func is_final_lap_start(completed: int, laps: int) -> bool:
	return laps > 1 and completed == laps - 1


## Exponential smoothing factor for frame-rate independent fades.
static func smooth_factor(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


static func to_db(linear: float) -> float:
	return linear_to_db(maxf(linear, 0.0001))
