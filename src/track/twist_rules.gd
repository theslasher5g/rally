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

const MONOTONIC := [&"day_night_freeze", &"aurora_moose_drifts", &"thin_ice", &"peat_bog_storm"]
const ALTERNATING := [&"flash_flood", &"tides", &"season_cycle_herds", &"cave_collapse"]
const KNOWN := [&"ash_fog_rockfall", &"day_night_freeze", &"sandstorm_dunes", &"flash_flood", &"tides",
		&"blasting_traffic", &"leaves_farm_traffic", &"cranes_ferries", &"aurora_moose_drifts",
		&"season_cycle_herds", &"roadworks_tram", &"cave_collapse", &"rides_lightshow", &"thin_ice", &"avalanche_lifts", &"peat_bog_storm"]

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
	&"rides_lightshow": "TWISTHINT_FUNFAIR",
	&"thin_ice": "TWISTHINT_THIN_ICE",
	&"avalanche_lifts": "TWISTHINT_AVALANCHE",
	&"peat_bog_storm": "TWISTHINT_PEAT",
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
		&"peat_bog_storm":
			# Moorland fog thickens lap by lap (0.003 -> 0.01 like the track file).
			e["fog"] = 0.003 + 0.007 * level
			e["fog_color"] = Color(0.62, 0.68, 0.66)
			e["sun_scale"] = lerpf(1.0, 0.7, level)
		&"aurora_moose_drifts":
			var pulse := 0.5 + 0.5 * sin(clock * 0.6 + phase)
			e["sky_tint"] = Color(0.2, 0.9, 0.55).lerp(Color(0.6, 0.3, 0.9), pulse)
			e["tint_amount"] = 0.35
		&"season_cycle_herds":
			e["fog"] = 0.001 + 0.004 * level
			e["fog_color"] = Color(0.55, 0.6, 0.65)
			e["sun_scale"] = lerpf(1.0, 0.6, level)
		&"rides_lightshow":
			# Light show: coloured haze bursts that blind for a moment, stronger with every lap.
			var beat := 0.5 + 0.5 * sin(clock * 1.7 + phase)
			var flash := clampf((sin(clock * 0.8 + phase) - 0.45) * 3.0, 0.0, 1.0)
			e["fog"] = 0.0015 + flash * (0.006 + 0.014 * level)
			e["fog_color"] = Color(1.0, 0.35, 0.85).lerp(Color(0.35, 0.95, 1.0), beat)
			e["sky_tint"] = Color(0.9, 0.3, 0.8).lerp(Color(0.3, 0.8, 1.0), beat)
			e["tint_amount"] = 0.2 + 0.4 * flash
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
		&"thin_ice":
			fx["snow"] = 0.15 + 0.35 * level
		&"aurora_moose_drifts":
			fx["snow"] = 0.35 + 0.4 * level
		&"avalanche_lifts":
			fx["snow"] = 0.3 + 0.3 * level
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


## Astra models of the twist objects (path below res://assets/tracks/). Without a model (or when the
## file is missing) an object is a plain coloured box. Roles: blocker, patch, crosser.
const MODELS := {
	&"ash_fog_rockfall": {"blocker": ["volcano/prop_volcano_boulder.glb", "volcano/prop_volcano_lava_rock.glb"]},
	&"day_night_freeze": {"patch": ["surfaces/hazard_patch_ice_large.glb", "surfaces/hazard_patch_ice_small.glb"]},
	&"sandstorm_dunes": {"patch": ["canyon/prop_canyon_dune.glb"]},
	&"avalanche_lifts": {"blocker": ["nordic/prop_nordic_snow_drift.glb"]},
	&"thin_ice": {"patch": ["surfaces/hazard_patch_ice_large.glb", "surfaces/hazard_patch_ice_small.glb"]},
	&"blasting_traffic": {"blocker": ["quarry/prop_quarry_gravel_pile.glb", "quarry/prop_quarry_explosive_crate.glb"],
		"crosser": ["quarry/prop_quarry_dump_truck.glb", "quarry/prop_quarry_excavator.glb"]},
	&"leaves_farm_traffic": {"patch": ["surfaces/hazard_patch_leaves_large.glb", "surfaces/hazard_patch_leaves_small.glb"],
		"crosser": ["village/prop_village_tractor.glb", "village/prop_village_hay_wagon.glb", "village/prop_village_tractor.glb"]},
	&"cranes_ferries": {"blocker": ["harbor/prop_harbor_container_single.glb", "harbor/prop_harbor_container_stack.glb"],
		"crosser": ["harbor/prop_harbor_ferry.glb"]},
	&"aurora_moose_drifts": {"patch": ["nordic/prop_nordic_snow_drift.glb"], "crosser": ["nordic/prop_nordic_moose.glb"]},
	&"season_cycle_herds": {"crosser": ["savanna/prop_savanna_zebra.glb", "savanna/prop_savanna_antelope_herd.glb",
		"savanna/prop_savanna_elephant.glb"]},
	&"roadworks_tram": {"blocker": ["city/prop_city_barrier_roadwork.glb", "city/prop_city_construction_barrier.glb"],
		"crosser": ["city/prop_city_tram.glb"]},
	&"peat_bog_storm": {"blocker": ["highlands/prop_highlands_barrel.glb"],
		"crosser": ["highlands/prop_highlands_sheep_a.glb", "highlands/prop_highlands_sheep_b.glb"]},
	&"rides_lightshow": {"blocker": ["funfair/prop_funfair_barrier_a.glb", "funfair/prop_funfair_tires_a.glb",
		"funfair/prop_funfair_barrier_b.glb"], "crosser": ["funfair/prop_funfair_coaster_car_a.glb",
		"funfair/prop_funfair_coaster_car_b.glb"]},
}

## Pieces of one twist object: a herd is several animals in a row.
const HERD_COPIES := {"prop_savanna_zebra.glb": 4, "prop_savanna_elephant.glb": 2}


static func _model(twist_id: StringName, role: String, k: int) -> String:
	var list: Array = (MODELS.get(twist_id, {}) as Dictionary).get(role, [])
	return String(list[k % list.size()]) if not list.is_empty() else ""


## Slots of a track (see GlbTrack.twist_slots) as spots {frac, g, [pos, dir]}. Without slots (graybox
## tracks) `count` seeded fractions are used. `g` is the shuffled level group 0..2.
static func _spot_list(rng: RandomNumberGenerator, slots: Dictionary, perm: Array[int], count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var given: Array = slots.get("spots", [])
	if given.is_empty():
		var fr := _spots(rng, count)
		for k in fr.size():
			out.append({"frac": fr[k], "g": perm[k % 3], "marker": false})
		return out
	for s: Dictionary in given:
		var o := {"frac": float(s["frac"]), "g": perm[int(s["group"]) % 3], "marker": bool(s.get("marker", false))}
		if s.has("pos"):
			o["pos"] = s["pos"]
			o["dir"] = s["dir"]
		out.append(o)
	return out


## Crossing spots: the TwistCross markers first, topped up from `count` seeded fractions / road spots.
static func _cross_list(rng: RandomNumberGenerator, slots: Dictionary, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in slots.get("cross", []):
		out.append({"frac": float(c["frac"])})
	if out.size() >= count:
		return out
	var spots: Array = slots.get("spots", [])
	if not spots.is_empty():
		# Further crossings on road spots that are far from the ones we have (a long track gets more).
		var pool: Array[float] = []
		for s: Dictionary in spots:
			if not s.get("marker", false) and not s.has("pos"):
				pool.append(float(s["frac"]))
		for f in pool:
			var ok := true
			for o in out:
				if absf(float(o["frac"]) - f) < 0.06:
					ok = false
			if ok and out.size() < count:
				out.append({"frac": f})
		return out
	for f in _spots(rng, count - out.size()):
		out.append({"frac": f})
	return out


static func _place(spec: Dictionary, slot: Dictionary, model: String) -> Dictionary:
	if slot.has("pos"):
		spec["pos"] = slot["pos"]
		spec["dir"] = slot["dir"]
	spec["model"] = model
	return spec


## How many crossers a track gets: the base count, more on long tracks (about one per 1.5 km).
static func _cross_count(base: int, slots: Dictionary) -> int:
	return maxi(base, int(round(float((slots.get("spots", []) as Array).size()) / 4.5))) if slots.has("spots") else base


## Object placements for a twist as dictionaries:
## {type, frac, lateral, size: Vector3, color, surface, min_level, max_level, period, phase,
##  from_y, lateral_end, model, [pos, dir]}. `frac` is the lap fraction, `lateral` metres from the
## centre line. `slots` (optional, see GlbTrack.twist_slots) are the spots the track file provides;
## `pos` / `dir` are set for spots off the main road.
static func placements(twist_id: StringName, seed_value: int, half_width: float, slots := {}) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + hash(String(twist_id))
	var out: Array[Dictionary] = []
	var hw := half_width
	var perm := _perm(rng)  # random order of the three level groups
	var have_slots := not (slots.get("spots", []) as Array).is_empty()
	match twist_id:
		&"ash_fog_rockfall":
			# Rock piles drop from the sky, three groups (one per lap level): two boulders side by side
			# close about half of the road, the gap shifts from spot to spot.
			var spots := _spot_list(rng, slots, perm, 9)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var g: int = sp["g"]
				var l0 := (rng.randf() - 0.5) * hw * 0.9
				var lo := float(g) * 0.5 - 0.01
				var hi := float(g) * 0.5 + 0.26
				out.append(_place(_blocker(sp["frac"], l0 - 1.6, Vector3(3.2, 2.8, 3.2), Color(0.3, 0.27, 0.27), lo, hi, 16.0), sp, _model(twist_id, "blocker", k)))
				out.append(_place(_blocker(sp["frac"], l0 + 1.6, Vector3(2.6, 2.2, 2.6), Color(0.3, 0.27, 0.27), lo, hi, 22.0), sp, _model(twist_id, "blocker", k + 1)))
		&"day_night_freeze":
			# Ice patches that appear and grow with the night: one group per level step.
			var spots := _spot_list(rng, slots, perm, 8)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				out.append(_place(_patch(sp["frac"], (rng.randf() - 0.5) * hw * 0.8, Vector3(14.0, 0.1, 8.0), &"ice",
						float(sp["g"]) * 0.45), sp, _model(twist_id, "patch", k)))
		&"thin_ice":
			# Slippery thin ice from the start; with every lap more of it breaks and the patch turns into
			# slow, dragging water (group 1 from level 0.5, group 2 from 0.9).
			var spots := _spot_list(rng, slots, perm, 9)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var lat := (rng.randf() - 0.5) * hw * 0.7
				out.append(_place(_patch(sp["frac"], lat, Vector3(14.0, 0.1, 8.0), &"ice", 0.0), sp, _model(twist_id, "patch", k)))
				if int(sp["g"]) > 0:
					out.append(_place(_patch(sp["frac"], lat, Vector3(11.0, 0.25, 6.5), &"water", 0.5 if int(sp["g"]) == 1 else 0.9), sp, ""))
		&"sandstorm_dunes":
			# Sand dunes whose lateral position moves with every lap: the ideal line shifts.
			var spots := _spot_list(rng, slots, perm, 7)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var p := _patch(sp["frac"], 0.0, Vector3(10.0, 0.4, 6.0), &"sand", 0.0)
				p["lateral"] = (rng.randf() * 2.0 - 1.0) * hw * 0.6
				p["lateral_end"] = (rng.randf() * 2.0 - 1.0) * hw * 0.6
				out.append(_place(p, sp, _model(twist_id, "patch", k)))
		&"flash_flood", &"tides":
			# Water over the road: the low stretches (spots of one group) get flooded by a high level, the
			# markers of the file (the beach / ford shortcut) always carry water that deepens with the level.
			var spots := _spot_list(rng, slots, perm, 3)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var low := int(sp["g"]) == 0 or not have_slots
				if sp["marker"]:
					out.append(_place(_patch(sp["frac"], 0.0, Vector3(hw * 1.4, 0.25, 11.0), &"water", 0.5), sp, ""))
				elif low:
					out.append(_place(_patch(sp["frac"], 0.0, Vector3(hw * 2.0, 0.25, 12.0), &"water", 0.5), sp, ""))
				elif int(sp["g"]) == 1:
					out.append(_place(_patch(sp["frac"], (1.0 if k % 2 == 0 else -1.0) * hw * 0.45, Vector3(hw * 1.1, 0.2, 9.0),
							&"water", 0.5), sp, ""))
		&"blasting_traffic":
			# Rock piles rise out of the ground in three blast groups (two piles side by side); dump
			# trucks and an excavator cross the road.
			var spots := _spot_list(rng, slots, perm, 9)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var g: int = sp["g"]
				var l0 := (rng.randf() - 0.5) * hw * 0.9
				var lo := float(g) * 0.5 - 0.01
				var hi := float(g) * 0.5 + 0.26
				out.append(_place(_blocker(sp["frac"], l0 - 2.2, Vector3(4.5, 2.6, 4.0), Color(0.5, 0.42, 0.36), lo, hi, -3.5), sp, _model(twist_id, "blocker", 0)))
				out.append(_place(_blocker(sp["frac"], l0 + 2.4, Vector3(3.6, 2.0, 3.4), Color(0.5, 0.42, 0.36), lo, hi, -3.0), sp, _model(twist_id, "blocker", k)))
			var cr := _cross_list(rng, slots, _cross_count(3, slots))
			for k in cr.size():
				out.append(_place(_crosser(cr[k]["frac"], Vector3(5.0, 3.2, 9.0 if k % 2 == 0 else 7.0), Color(0.9, 0.7, 0.1), 14.0, rng.randf(), hw),
						cr[k], _model(twist_id, "crosser", k)))
		&"avalanche_lifts":
			# Avalanches bury the road in three groups (two snow piles side by side), released lap by lap.
			var spots := _spot_list(rng, slots, perm, 6)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var g: int = sp["g"]
				var l0 := (rng.randf() - 0.5) * hw * 0.8
				var lo := float(g) * 0.5 - 0.01
				var hi := float(g) * 0.5 + 0.26
				out.append(_place(_blocker(sp["frac"], l0 - 2.4, Vector3(5.0, 2.2, 5.0), Color(0.93, 0.95, 1.0), lo, hi, -3.0), sp, _model(twist_id, "blocker", 0)))
				out.append(_place(_blocker(sp["frac"], l0 + 2.6, Vector3(4.0, 1.8, 4.0), Color(0.93, 0.95, 1.0), lo, hi, -2.6), sp, _model(twist_id, "blocker", k)))
		&"leaves_farm_traffic":
			var spots := _spot_list(rng, slots, perm, 8)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				out.append(_place(_patch(sp["frac"], (rng.randf() - 0.5) * hw * 1.0, Vector3(12.0, 0.06, 8.0), &"leaves",
						float(sp["g"]) * 0.45), sp, _model(twist_id, "patch", k)))
			var cr := _cross_list(rng, slots, _cross_count(3, slots))
			for k in cr.size():
				var length := 4.2 if k % 3 != 1 else 6.0
				out.append(_place(_crosser(cr[k]["frac"], Vector3(2.6, 2.6, length), Color(0.15, 0.55, 0.2), 16.0 + 2.0 * k, rng.randf(), hw),
						cr[k], _model(twist_id, "crosser", k)))
		&"cranes_ferries":
			# Containers close one side of the road per level group, ferries cross on a clock.
			var spots := _spot_list(rng, slots, perm, 6)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var g: int = sp["g"]
				var side := 1.0 if k % 2 == 0 else -1.0
				out.append(_place(_blocker(sp["frac"], side * hw * 0.5, Vector3(hw * 0.95, 2.7, 6.0),
						Color(0.8, 0.25, 0.2), float(g) * 0.5 - 0.01, float(g) * 0.5 + 0.26, 12.0), sp, _model(twist_id, "blocker", k)))
			var cr := _cross_list(rng, slots, _cross_count(2, slots))
			for k in cr.size():
				out.append(_place(_crosser(cr[k]["frac"], Vector3(8.0, 2.4, 18.0), Color(0.9, 0.9, 0.95), 22.0, rng.randf(), hw),
						cr[k], _model(twist_id, "crosser", k)))
		&"peat_bog_storm":
			# Marker order of the track file: 0 bog, 1 crosswind (no object), 2 sheep herd, 3 peat-cut gate.
			# The bog grows per lap (three slabs), the herd only walks in the last lap, the gate shuts then.
			var spots := _spot_list(rng, slots, perm, 8)
			var marks: Array[Dictionary] = []
			var free: Array[Dictionary] = []
			for sp in spots:
				if sp.get("marker", false):
					marks.append(sp)
				else:
					free.append(sp)
			if marks.size() > 0:
				var b: Dictionary = marks[0]
				var bs: float = -1.0 if rng.randf() < 0.5 else 1.0
				for j in 3:
					var lvl := [0.0, 0.45, 0.9][j]
					out.append(_place(_patch(b["frac"], bs * hw * (0.25 + 0.15 * j), Vector3(8.0 + 3.0 * j, 0.06, 6.0 + 1.5 * j), &"mud", lvl), b, ""))
			for k in mini(free.size(), 4):
				var fp: Dictionary = free[k]
				out.append(_place(_patch(fp["frac"], (rng.randf() - 0.5) * hw * 0.9, Vector3(7.0, 0.06, 5.0), &"mud",
						0.0 if k < 2 else 0.9), fp, ""))
			if marks.size() > 2:
				var sh := _crosser(marks[2]["frac"], Vector3(2.4, 1.4, 6.0), Color(0.92, 0.9, 0.85), 16.0, rng.randf(), hw)
				sh["min_level"] = 0.9
				out.append(_place(sh, marks[2], _model(twist_id, "crosser", 0)))
			if marks.size() > 3:
				var gt := _blocker(marks[3]["frac"], 0.0, Vector3(6.0, 2.2, 1.2), Color(0.45, 0.32, 0.2), 0.9, 1.0, 6.0)
				out.append(_place(gt, marks[3], _model(twist_id, "blocker", 0)))
		&"aurora_moose_drifts":
			var spots := _spot_list(rng, slots, perm, 8)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				out.append(_place(_patch(sp["frac"], (rng.randf() - 0.5) * hw * 1.0, Vector3(11.0, 0.35, 7.0), &"snow",
						float(sp["g"]) * 0.45), sp, _model(twist_id, "patch", k)))
			var cr := _cross_list(rng, slots, _cross_count(3, slots))
			for k in cr.size():
				out.append(_place(_crosser(cr[k]["frac"], Vector3(1.6, 2.6, 3.4), Color(0.4, 0.28, 0.2), 12.0 + 1.5 * k, rng.randf(), hw),
						cr[k], _model(twist_id, "crosser", k)))
		&"season_cycle_herds":
			var cr := _cross_list(rng, slots, _cross_count(3, slots))
			for k in cr.size():
				out.append(_place(_crosser(cr[k]["frac"], Vector3(2.4, 2.4, 12.0), Color(0.6, 0.5, 0.35), 15.0 + 2.0 * k, rng.randf(), hw),
						cr[k], _model(twist_id, "crosser", k)))
		&"roadworks_tram":
			# Barriers close the left or right half of the road, a different set per lap level.
			var spots := _spot_list(rng, slots, perm, 9)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				out.append(_place(_blocker(sp["frac"], side * hw * 0.5, Vector3(hw * 0.95, 1.3, 1.6),
						Color(1.0, 0.55, 0.05), float(sp["g"]) * 0.5 - 0.01, float(sp["g"]) * 0.5 + 0.26, 0.0), sp, _model(twist_id, "blocker", k)))
			var cr := _cross_list(rng, slots, 1)
			for k in cr.size():
				out.append(_place(_crosser(cr[k]["frac"], Vector3(4.0, 3.6, 16.0), Color(0.85, 0.15, 0.15), 20.0, 0.0, hw),
						cr[k], _model(twist_id, "crosser", k)))
		&"rides_lightshow":
			# Funfair: barriers and tyre stacks of the rides narrow the road per level group, ride cars
			# swing across the track; the light show itself blinds in `environment`.
			var spots := _spot_list(rng, slots, perm, 9)
			for k in spots.size():
				var sp: Dictionary = spots[k]
				var side := 1.0 if k % 2 == 0 else -1.0
				out.append(_place(_blocker(sp["frac"], side * hw * 0.5, Vector3(hw * 0.95, 1.4, 2.0),
						Color(0.9, 0.2, 0.6), float(sp["g"]) * 0.5 - 0.01, float(sp["g"]) * 0.5 + 0.26, 0.0), sp, _model(twist_id, "blocker", k)))
			var cr := _cross_list(rng, slots, _cross_count(2, slots))
			for k in cr.size():
				out.append(_place(_crosser(cr[k]["frac"], Vector3(2.6, 2.4, 5.0), Color(0.95, 0.3, 0.7), 10.0 + 2.0 * k, rng.randf(), hw),
						cr[k], _model(twist_id, "crosser", k)))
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
