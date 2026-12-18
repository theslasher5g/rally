class_name TwistRules
extends RefCounted
## Pure, deterministic rules of the M5 track twists (everything except `weather_cycle`).
## Nothing here touches the scene tree or global randomness: the same (twist, seed, laps) always
## gives the same lap levels and object placements, so a host and its clients agree without
## sending any twist state. `TrackTwist` turns the placements into nodes.
##
## Lap "level" is 0..1: 0 = base state of lap 1 (dry, day, low tide, ...), 1 = extreme state.
## Objects:
##  crosser: moves across the road on a clock (excavator, tractor, moose, herd, tram, ferry).
##  blocker: solid box on the road, active while level is in [min_level, max_level].
##  patch:   thin surface slab (ice, leaves, snow drift, sand dune, flood water), same gating.

const MONOTONIC := [&"day_night_freeze", &"aurora_moose_drifts"]
const ALTERNATING := [&"flash_flood", &"tides", &"season_cycle_herds", &"cave_collapse"]
const KNOWN := [&"ash_fog_rockfall", &"day_night_freeze", &"sandstorm_dunes", &"flash_flood", &"tides",
		&"blasting_traffic", &"leaves_farm_traffic", &"cranes_ferries", &"aurora_moose_drifts",
		&"season_cycle_herds", &"roadworks_tram", &"cave_collapse", &"rides_lightshow"]

## Localization keys of the lap hints (strings.csv). Shortcut twists use <key>_OPEN / <key>_CLOSED.
const SHORTCUT_HINTS := [&"flash_flood", &"tides"]

const HINTS := {
	&"ash_fog_rockfall": "TWISTHINT_ASH",
	&"day_night_freeze": "TWISTHINT_NIGHT",
	&"sandstorm_dunes": "TWISTHINT_SAND",
	&"flash_flood": "TWISTHINT_FLOOD",
	&"tides": "TWISTHINT_TIDES",
	&"blasting_traffic": "TWISTHINT_BLAST",
	&"leaves_farm_traffic": "TWISTHINT_LEAVES",
	&"cranes_ferries": "TWISTHINT_CRANES",
	&"aurora_moose_drifts": "TWISTHINT_AURORA",
	&"season_cycle_herds": "TWISTHINT_SEASON",
	&"roadworks_tram": "TWISTHINT_ROADWORKS",
}


static func is_known(twist_id: StringName) -> bool:
	return KNOWN.has(twist_id)


## Level of every lap. Lap 1 is always 0 so each race starts the same way.
static func levels(twist_id: StringName, seed_value: int, laps: int) -> Array[float]:
	var out: Array[float] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + hash(String(twist_id))
	for lap in laps:
		if lap == 0:
			out.append(0.0)
		elif MONOTONIC.has(twist_id):
			# Rising, but with a random step size per lap (strength varies by seed).
			var steps: Array[float] = []
			var total := 0.0
			for i in laps - 1:
				var st := 0.6 + rng.randf() * 0.8
				steps.append(st)
				total += st
			var acc := 0.0
			for i in lap:
				acc += steps[i]
			out.append(clampf(acc / maxf(0.001, total), 0.0, 1.0))
		elif ALTERNATING.has(twist_id):
			# Open/closed flips with 70 % chance per lap; strength inside each state is random.
			var closed: bool = out[lap - 1] >= 0.5
			if rng.randf() < 0.7:
				closed = not closed
			out.append(0.65 + rng.randf() * 0.35 if closed else rng.randf() * 0.3)
		else:
			var opts: Array[float] = [0.0, 0.5, 1.0]
			opts.erase(out[lap - 1])
			var pick: float = opts[rng.randi() % opts.size()]
			out.append(pick)
	return out


## True when the track's shortcut gate is open at this level (flood: low water, tide: low tide).
static func shortcut_open(twist_id: StringName, level: float) -> bool:
	return level < 0.5


## Environment modifiers at a level and race clock: {fog, fog_color, sun_scale, sky_tint, tint_amount}.
static func environment(twist_id: StringName, level: float, clock: float, seed_value: int) -> Dictionary:
	var phase := float(seed_value % 628) * 0.01
	var e := {"fog": 0.0, "fog_color": Color(0.8, 0.8, 0.8), "sun_scale": 1.0,
			"sky_tint": Color.WHITE, "tint_amount": 0.0}
	match twist_id:
		&"ash_fog_rockfall":
			e["fog"] = 0.004 + 0.022 * level
			e["fog_color"] = Color(0.35, 0.33, 0.33)
			e["sun_scale"] = lerpf(1.0, 0.6, level)
		&"day_night_freeze":
			e["sun_scale"] = lerpf(1.0, 0.12, level)
			e["sky_tint"] = Color(0.02, 0.04, 0.14)
			e["tint_amount"] = level * 0.85
		&"sandstorm_dunes":
			var wave := 0.5 + 0.5 * sin(clock * 0.35 + phase)
			e["fog"] = 0.002 + (0.004 + 0.014 * level) * wave
			e["fog_color"] = Color(0.8, 0.65, 0.4)
		&"flash_flood":
			e["fog"] = 0.002 + 0.009 * level
			e["fog_color"] = Color(0.45, 0.55, 0.6)
			e["sun_scale"] = lerpf(1.0, 0.45, level)
			e["sky_tint"] = Color(0.3, 0.33, 0.38)
			e["tint_amount"] = level * 0.6
		&"blasting_traffic":
			e["fog"] = 0.001 + 0.006 * level
			e["fog_color"] = Color(0.6, 0.55, 0.5)
		&"aurora_moose_drifts":
			var pulse := 0.5 + 0.5 * sin(clock * 0.6 + phase)
			e["sky_tint"] = Color(0.2, 0.9, 0.55).lerp(Color(0.6, 0.3, 0.9), pulse)
			e["tint_amount"] = 0.35
		&"season_cycle_herds":
			e["fog"] = 0.001 + 0.004 * level
			e["fog_color"] = Color(0.55, 0.6, 0.65)
			e["sun_scale"] = lerpf(1.0, 0.6, level)
	return e


## Target ground wetness (SurfaceRegistry) at a level: savanna rainy season and the jungle flood.
static func wetness(twist_id: StringName, level: float) -> float:
	match twist_id:
		&"season_cycle_herds":
			return 0.8 * level
		&"flash_flood":
			return 0.7 * level
	return 0.0


## Weather effects at a level and race clock, each 0..1: {rain, snow, dust, heat}.
## Rain: flood and savanna rainy season. Snow: glacier freeze and the nordic drifts. Dust: desert
## sandstorm and the savanna dry season. Heat: shimmering air over canyon, savanna and volcano.
static func weather_fx(twist_id: StringName, level: float, clock: float, seed_value: int) -> Dictionary:
	var fx := {"rain": 0.0, "snow": 0.0, "dust": 0.0, "heat": 0.0}
	var phase := float(seed_value % 628) * 0.01
	match twist_id:
		&"flash_flood":
			fx["rain"] = 0.25 + 0.75 * level
		&"season_cycle_herds":
			fx["rain"] = clampf(level * 1.2 - 0.1, 0.0, 1.0)
			fx["dust"] = 0.5 * (1.0 - level)
			fx["heat"] = 0.7 * (1.0 - level)
		&"day_night_freeze":
			fx["snow"] = 0.2 + 0.8 * level
		&"aurora_moose_drifts":
			fx["snow"] = 0.35 + 0.4 * level
		&"sandstorm_dunes":
			var wave := 0.5 + 0.5 * sin(clock * 0.35 + phase)      # same wave as the fog
			fx["dust"] = clampf(0.25 + (0.15 + 0.6 * level) * wave, 0.0, 1.0)
			fx["heat"] = 0.8 * (1.0 - 0.5 * level)
		&"ash_fog_rockfall":
			fx["dust"] = 0.2 + 0.5 * level
			fx["heat"] = 0.5 + 0.5 * level
	return fx


## Localization key of the hint shown at the start of a lap (empty: none).
static func hint_key(twist_id: StringName, level: float) -> String:
	var key: String = HINTS.get(twist_id, "")
	if key != "" and SHORTCUT_HINTS.has(twist_id):
		key += "_OPEN" if shortcut_open(twist_id, level) else "_CLOSED"
	return key


## Translated hint text in the current locale (empty: none).
static func hint(twist_id: StringName, level: float) -> String:
	var key := hint_key(twist_id, level)
	return TranslationServer.translate(key) if key != "" else ""


## Object placements for a twist as dictionaries:
## {type, frac, lateral, size: Vector3, color, surface, min_level, max_level, period, phase,
##  from_y, lateral_end}. `frac` is the lap fraction, `lateral` metres from the centre line.
static func placements(twist_id: StringName, seed_value: int, half_width: float) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + hash(String(twist_id))
	var out: Array[Dictionary] = []
	var hw := half_width
	var perm := _perm(rng)  # random order of the three level groups
	match twist_id:
		&"ash_fog_rockfall":
			# Rocks at fixed spots, three groups (one per lap level), dropping from the sky.
			var spots := _spots(rng, 9)
			for k in spots.size():
				var g: int = perm[k % 3]
				out.append(_blocker(spots[k], (rng.randf() - 0.5) * hw * 1.2, Vector3(2.6, 2.2, 2.6),
						Color(0.3, 0.27, 0.27), float(g) * 0.5 - 0.01, float(g) * 0.5 + 0.26, 14.0))
		&"day_night_freeze":
			# Ice patches that appear and grow with the night.
			var spots := _spots(rng, 8)
			for k in spots.size():
				out.append(_patch(spots[k], (rng.randf() - 0.5) * hw, Vector3(11.0, 0.1, 6.0), &"ice",
						float(k) / float(spots.size()) * 0.9))
		&"sandstorm_dunes":
			# Sand dunes whose lateral position moves with every lap: the ideal line shifts.
			var spots := _spots(rng, 7)
			for k in spots.size():
				var p := _patch(spots[k], 0.0, Vector3(9.0, 0.35, 5.0), &"sand", 0.0)
				p["lateral"] = (rng.randf() * 2.0 - 1.0) * hw * 0.6
				p["lateral_end"] = (rng.randf() * 2.0 - 1.0) * hw * 0.6
				out.append(p)
		&"flash_flood":
			# Flood water over the road in the low stretches once the level is high.
			for f: float in _spots(rng, 3):
				out.append(_patch(f, 0.0, Vector3(hw * 2.0, 0.25, 12.0), &"water", 0.5))
		&"tides":
			# High tide floods short beach stretches of the road.
			for f: float in _spots(rng, 2):
				out.append(_patch(f, 0.0, Vector3(hw * 2.0, 0.2, 14.0), &"water", 0.5))
		&"blasting_traffic":
			# Rock piles rise out of the ground in three blast groups; trucks cross the road.
			var spots := _spots(rng, 9)
			for k in spots.size():
				var g: int = perm[k % 3]
				out.append(_blocker(spots[k], (rng.randf() - 0.5) * hw * 1.3, Vector3(4.5, 2.4, 3.5),
						Color(0.5, 0.42, 0.36), float(g) * 0.5 - 0.01, float(g) * 0.5 + 0.26, -3.0))
			for f: float in _spots(rng, 2):
				out.append(_crosser(f, Vector3(5.0, 3.0, 9.0), Color(0.9, 0.7, 0.1), 14.0, rng.randf(), hw))
		&"leaves_farm_traffic":
			var spots := _spots(rng, 8)
			for k in spots.size():
				out.append(_patch(spots[k], (rng.randf() - 0.5) * hw * 1.2, Vector3(8.0, 0.05, 6.0), &"leaves",
						float(k) / float(spots.size()) * 0.9))
			for f: float in _spots(rng, 2):
				out.append(_crosser(f, Vector3(2.6, 2.4, 3.6), Color(0.15, 0.55, 0.2), 16.0, rng.randf(), hw))
			out.append(_crosser(_spots(rng, 1)[0], Vector3(2.4, 1.6, 5.0), Color(0.85, 0.75, 0.3), 18.0, rng.randf(), hw))
		&"cranes_ferries":
			# Containers close one side of the road per level group, ferries cross on a clock.
			var spots := _spots(rng, 6)
			for k in spots.size():
				var g: int = perm[k % 3]
				var side := 1.0 if k % 2 == 0 else -1.0
				out.append(_blocker(spots[k], side * hw * 0.5, Vector3(hw * 0.9, 2.6, 4.0),
						Color(0.8, 0.25, 0.2), float(g) * 0.5 - 0.01, float(g) * 0.5 + 0.26, 9.0))
			for f: float in _spots(rng, 2):
				out.append(_crosser(f, Vector3(7.0, 2.0, 16.0), Color(0.9, 0.9, 0.95), 22.0, rng.randf(), hw))
		&"aurora_moose_drifts":
			var spots := _spots(rng, 8)
			for k in spots.size():
				var p := _patch(spots[k], (rng.randf() - 0.5) * hw * 1.2, Vector3(9.0, 0.3, 5.0), &"snow",
						float(k) / float(spots.size()) * 0.85)
				out.append(p)
			for f: float in _spots(rng, 3):
				out.append(_crosser(f, Vector3(1.4, 2.2, 3.0), Color(0.4, 0.28, 0.2), 12.0, rng.randf(), hw))
		&"season_cycle_herds":
			for f: float in _spots(rng, 3):
				out.append(_crosser(f, Vector3(2.0, 1.6, 12.0), Color(0.6, 0.5, 0.35), 15.0, rng.randf(), hw))
		&"roadworks_tram":
			# Barriers close the left or right half of the road, a different set per lap level.
			var spots := _spots(rng, 9)
			for k in spots.size():
				var g: int = perm[k % 3]
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				out.append(_blocker(spots[k], side * hw * 0.5, Vector3(hw * 0.95, 1.2, 1.4),
						Color(1.0, 0.55, 0.05), float(g) * 0.5 - 0.01, float(g) * 0.5 + 0.26, 0.0))
			out.append(_crosser(_spots(rng, 1)[0], Vector3(4.0, 3.4, 14.0), Color(0.85, 0.15, 0.15), 20.0, 0.0, hw))
	return out


## Position (lateral metres) of a crosser at a clock time: sweeps across and dwells off-road.
static func crosser_lateral(period: float, phase: float, half_width: float, clock: float) -> float:
	var w := clampf(sin(TAU * (clock / period + phase)) * 1.6, -1.0, 1.0)
	return w * (half_width + 9.0)


## Position of a gated object's activation (0..1 eased by the node) at a level.
static func active(p: Dictionary, level: float) -> bool:
	return level >= float(p["min_level"]) and level <= float(p["max_level"])


## Lateral position of a patch at a level (dunes move with the level).
static func patch_lateral(p: Dictionary, level: float) -> float:
	return lerpf(float(p["lateral"]), float(p["lateral_end"]), level)


# --- helpers -------------------------------------------------------------------------------

## Random permutation of the three level groups [0, 1, 2].
static func _perm(rng: RandomNumberGenerator) -> Array[int]:
	var a: Array[int] = [0, 1, 2]
	for i: int in [2, 1]:
		var j := rng.randi() % (i + 1)
		var t := a[i]
		a[i] = a[j]
		a[j] = t
	return a

## Sorted lap fractions, at least 0.05 apart, never on the start line.
static func _spots(rng: RandomNumberGenerator, count: int) -> Array[float]:
	var out: Array[float] = []
	var tries := 0
	while out.size() < count and tries < 400:
		tries += 1
		var f := 0.07 + rng.randf() * 0.88
		var ok := true
		for o in out:
			if absf(o - f) < 0.05:
				ok = false
				break
		if ok:
			out.append(f)
	out.sort()
	return out


static func _blocker(frac: float, lateral: float, size: Vector3, color: Color, min_level: float,
		max_level: float, from_y: float) -> Dictionary:
	return {"type": &"blocker", "frac": frac, "lateral": lateral, "lateral_end": lateral, "size": size,
			"color": color, "surface": &"asphalt", "min_level": min_level, "max_level": max_level,
			"from_y": from_y, "period": 0.0, "phase": 0.0}


static func _patch(frac: float, lateral: float, size: Vector3, surface: StringName, min_level: float) -> Dictionary:
	return {"type": &"patch", "frac": frac, "lateral": lateral, "lateral_end": lateral, "size": size,
			"color": TrackDefs.surface_color(surface), "surface": surface, "min_level": min_level,
			"max_level": 1.0, "from_y": 0.0, "period": 0.0, "phase": 0.0}


static func _crosser(frac: float, size: Vector3, color: Color, period: float, phase: float,
		half_width: float) -> Dictionary:
	return {"type": &"crosser", "frac": frac, "lateral": 0.0, "lateral_end": 0.0, "size": size,
			"color": color, "surface": &"asphalt", "min_level": 0.0, "max_level": 1.0, "from_y": 0.0,
			"period": period, "phase": phase}
