class_name Weather
extends RefCounted
## Pure weather rules for the farm twist: which weather each lap has and how wet the ground is.
## Deterministic from a seed so a host and its clients (M4) agree without sending any state.

enum Kind { SUNNY, CLOUDY, RAIN, STORM }

## Ground wetness (0 = dry, 1 = soaked) each weather moves towards.
const TARGET_WETNESS := {
	Kind.SUNNY: 0.0,
	Kind.CLOUDY: 0.1,
	Kind.RAIN: 0.75,
	Kind.STORM: 1.0,
}
const WET_RATE := 0.05      # per second while it rains (about 20 s from dry to soaked)
const DRY_RATE := 0.02      # per second while it dries (slow: the mud stays a while)

## How strongly a surface turns into mud when wet (1 = fully, 0 = unaffected).
const SUSCEPTIBILITY := {
	&"asphalt": 0.35,
	&"gravel": 0.55,
	&"grass": 0.75,
	&"sand": 0.5,
	&"mud": 0.0,
}


## Weather for each lap. Lap 1 is always dry so every race starts the same way, and a
## storm never directly follows a sunny lap, so the player sees clouds first.
static func schedule(seed_value: int, laps: int) -> Array[Kind]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[Kind] = []
	for lap in laps:
		if lap == 0:
			out.append(Kind.SUNNY)
			continue
		var prev: Kind = out[lap - 1]
		var pick := rng.randi_range(0, 3) as Kind
		if pick == prev:
			pick = ((pick + 1) % 4) as Kind
		if pick == Kind.STORM and prev == Kind.SUNNY:
			pick = Kind.CLOUDY
		out.append(pick)
	# A race of 2+ laps always has at least one rain lap, otherwise the twist would be invisible.
	if laps >= 2 and not (Kind.RAIN in out or Kind.STORM in out):
		out[1] = Kind.RAIN
	return out


static func target_wetness(kind: Kind) -> float:
	return TARGET_WETNESS[kind]


## Moves wetness towards the target of `kind`.
static func step_wetness(wetness: float, kind: Kind, delta: float) -> float:
	var target := target_wetness(kind)
	if wetness < target:
		return minf(target, wetness + WET_RATE * delta)
	return maxf(target, wetness - DRY_RATE * delta)


## True while it is actually raining.
static func is_raining(kind: Kind) -> bool:
	return kind == Kind.RAIN or kind == Kind.STORM


## Rain intensity 0..1 for particles and sound.
static func rain_intensity(kind: Kind) -> float:
	match kind:
		Kind.RAIN:
			return 0.6
		Kind.STORM:
			return 1.0
	return 0.0


## Blend weight of the mud look/handling for a surface at the given wetness.
static func mud_weight(surface_id: StringName, wetness: float) -> float:
	return clampf(wetness * float(SUSCEPTIBILITY.get(surface_id, 0.0)), 0.0, 1.0)


## Returns `base` blended towards `mud` by `weight`. `base` stays untouched, the result is new.
static func blend_surface(base: SurfaceType, mud: SurfaceType, weight: float) -> SurfaceType:
	var s := base.duplicate() as SurfaceType
	if weight <= 0.0:
		return s
	s.grip = lerpf(base.grip, mud.grip, weight)
	s.speed_multiplier = lerpf(base.speed_multiplier, mud.speed_multiplier, weight)
	s.acceleration_multiplier = lerpf(base.acceleration_multiplier, mud.acceleration_multiplier, weight)
	s.drag = lerpf(base.drag, mud.drag, weight)
	s.drift_factor = lerpf(base.drift_factor, mud.drift_factor, weight)
	s.dirt_rate = lerpf(base.dirt_rate, mud.dirt_rate, weight)
	s.dirt_color = base.dirt_color.lerp(mud.dirt_color, weight)
	s.rumble_strength = lerpf(base.rumble_strength, mud.rumble_strength, weight)
	s.sink_depth = lerpf(base.sink_depth, mud.sink_depth, weight)
	if weight >= 0.5:
		s.tire_track_decal = mud.tire_track_decal
	return s
