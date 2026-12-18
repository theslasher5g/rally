class_name TrackDefs
extends RefCounted
## Data for the graybox tracks of M5 (everything except the farm and the test graybox).
## A track is a closed star-shaped spline (radius varies with the angle, so it can never cross
## itself), a road surface plus surface stretches, colours and a time of day. Variants
## (city_night, quarry_floodlight, village_fog) reuse the base def with another time of day.
## Pure data and pure functions: safe to call on host and clients alike.

const SURFACE_COLORS := {
	&"asphalt": Color(0.22, 0.22, 0.24), &"grass": Color(0.30, 0.50, 0.20),
	&"gravel": Color(0.55, 0.47, 0.36), &"mud": Color(0.35, 0.22, 0.12),
	&"sand": Color(0.85, 0.74, 0.48), &"dust": Color(0.70, 0.55, 0.38),
	&"clay": Color(0.66, 0.36, 0.22), &"snow": Color(0.93, 0.95, 1.0),
	&"packed_snow": Color(0.80, 0.85, 0.92), &"ice": Color(0.65, 0.85, 0.98),
	&"water": Color(0.20, 0.45, 0.75), &"rock": Color(0.40, 0.38, 0.38),
	&"black_sand": Color(0.12, 0.12, 0.14), &"wood": Color(0.50, 0.35, 0.20),
	&"leaves": Color(0.78, 0.40, 0.12), &"cobblestone": Color(0.50, 0.48, 0.46),
	&"curb": Color(0.85, 0.15, 0.15), &"rails": Color(0.35, 0.30, 0.28),
}

## Time-of-day presets: sun energy, sky colours, base fog density and whether lamps are lit.
const TOD := {
	&"day": {"sun": 1.0, "top": Color(0.25, 0.5, 0.95), "hor": Color(0.75, 0.88, 1.0),
		"fog": 0.0, "fog_color": Color(0.8, 0.85, 0.9), "lamps": false},
	&"dusk": {"sun": 0.55, "top": Color(0.30, 0.28, 0.55), "hor": Color(1.0, 0.62, 0.42),
		"fog": 0.001, "fog_color": Color(0.85, 0.6, 0.5), "lamps": false},
	&"night": {"sun": 0.45, "top": Color(0.05, 0.08, 0.22), "hor": Color(0.18, 0.24, 0.42),
		"fog": 0.002, "fog_color": Color(0.14, 0.18, 0.32), "lamps": true},
	&"fog": {"sun": 0.5, "top": Color(0.62, 0.62, 0.64), "hor": Color(0.72, 0.72, 0.74),
		"fog": 0.022, "fog_color": Color(0.72, 0.72, 0.74), "lamps": false},
}

## Base tracks. Layout: `R` radius (m), `aspect` stretch along x, two harmonics (k, a, p).
## `road` is the default surface, `ranges` are [from, to, surface] as lap fractions.
## `patches`: [from, to, surface, count] = einzelne Hindernisfelder (z. B. Sand) auf der Fahrlinie,
## denen man ausweichen muss; die Fahrlinie selbst bleibt schnell.
## `scenery`: trees, rocks, buildings, containers, cacti. `shortcut`: surface or "" (none).
static var _defs: Dictionary = {}

const VARIANTS := {
	&"city_night": {"base": &"city", "tod": &"night"},
	&"quarry_floodlight": {"base": &"quarry", "tod": &"night"},
	&"village_fog": {"base": &"village", "tod": &"fog"},
}


static func _build() -> void:
	if not _defs.is_empty():
		return
	_defs = {
		&"volcano": {"twist": &"ash_fog_rockfall", "tod": &"day", "R": 165.0, "aspect": 1.25,
			"k1": 2, "a1": 0.18, "p1": 0.4, "k2": 5, "a2": 0.07, "p2": 1.3, "n": 18,
			"road": &"asphalt", "base": &"black_sand", "wall": Color(0.25, 0.22, 0.22),
			"ranges": [[0.58, 0.70, &"rock"]],
			"patches": [[0.16, 0.34, &"black_sand", 6]],
			"scenery": &"rocks", "shortcut": &"black_sand", "gate": false, "lamps": false},
		&"glacier": {"twist": &"day_night_freeze", "tod": &"dusk", "R": 170.0, "aspect": 1.1,
			"k1": 3, "a1": 0.20, "p1": 1.0, "k2": 2, "a2": 0.12, "p2": 0.2, "n": 18,
			"road": &"packed_snow", "base": &"snow", "wall": Color(0.75, 0.85, 0.95),
			"ranges": [[0.10, 0.18, &"gravel"]],
			"patches": [[0.32, 0.46, &"ice", 5], [0.70, 0.82, &"ice", 5]],
			"scenery": &"trees", "shortcut": &"snow", "gate": false, "lamps": false},
		&"canyon": {"twist": &"sandstorm_dunes", "tod": &"day", "R": 175.0, "aspect": 1.5,
			"k1": 2, "a1": 0.15, "p1": 2.0, "k2": 4, "a2": 0.10, "p2": 0.7, "n": 18,
			"road": &"gravel", "base": &"sand", "wall": Color(0.62, 0.38, 0.22),
			"ranges": [[0.62, 0.70, &"rock"]],
			"patches": [[0.20, 0.40, &"sand", 7]],
			"scenery": &"rocks", "shortcut": &"sand", "gate": false, "lamps": false},
		&"jungle": {"twist": &"flash_flood", "tod": &"day", "R": 155.0, "aspect": 1.2,
			"k1": 3, "a1": 0.22, "p1": 0.1, "k2": 5, "a2": 0.08, "p2": 2.2, "n": 20,
			"road": &"gravel", "base": &"grass", "wall": Color(0.20, 0.35, 0.15),
			"ranges": [[0.14, 0.21, &"wood"], [0.82, 0.88, &"wood"]],
			"patches": [[0.48, 0.58, &"water", 3]],
			"scenery": &"trees", "shortcut": &"gravel", "lamps": false},
		&"coast": {"twist": &"tides", "tod": &"day", "R": 180.0, "aspect": 1.7,
			"k1": 2, "a1": 0.12, "p1": 0.9, "k2": 3, "a2": 0.10, "p2": 2.5, "n": 18,
			"road": &"asphalt", "base": &"sand", "wall": Color(0.90, 0.88, 0.82),
			"ranges": [[0.28, 0.40, &"cobblestone"]],
			"patches": [[0.56, 0.70, &"sand", 5]],
			"scenery": &"buildings", "shortcut": &"sand", "lamps": false},
		&"quarry": {"twist": &"blasting_traffic", "tod": &"day", "R": 150.0, "aspect": 1.15,
			"k1": 4, "a1": 0.17, "p1": 0.6, "k2": 2, "a2": 0.14, "p2": 1.8, "n": 20,
			"road": &"gravel", "base": &"dust", "wall": Color(0.45, 0.42, 0.40),
			"ranges": [],
			"patches": [[0.18, 0.40, &"dust", 5], [0.68, 0.82, &"dust", 4]],
			"scenery": &"rocks", "shortcut": &"dust", "gate": false, "lamps": false, "towers": true},
		&"village": {"twist": &"leaves_farm_traffic", "tod": &"day", "R": 160.0, "aspect": 1.3,
			"k1": 3, "a1": 0.16, "p1": 1.7, "k2": 6, "a2": 0.06, "p2": 0.3, "n": 20,
			"road": &"asphalt", "base": &"grass", "wall": Color(0.55, 0.40, 0.28),
			"ranges": [[0.40, 0.50, &"cobblestone"]],
			"patches": [[0.12, 0.28, &"leaves", 5], [0.62, 0.74, &"leaves", 4]],
			"scenery": &"buildings", "shortcut": &"gravel", "gate": false, "lamps": false},
		&"harbor": {"twist": &"cranes_ferries", "tod": &"night", "R": 170.0, "aspect": 1.6,
			"k1": 2, "a1": 0.10, "p1": 0.0, "k2": 4, "a2": 0.12, "p2": 1.0, "n": 18,
			"road": &"asphalt", "base": &"asphalt", "wall": Color(0.55, 0.30, 0.15),
			"ranges": [[0.22, 0.26, &"rails"], [0.62, 0.66, &"rails"]],
			"scenery": &"containers", "shortcut": &"", "lamps": true, "towers": true},
		&"nordic": {"twist": &"aurora_moose_drifts", "tod": &"dusk", "R": 165.0, "aspect": 1.2,
			"k1": 3, "a1": 0.19, "p1": 2.4, "k2": 2, "a2": 0.13, "p2": 1.1, "n": 18,
			"road": &"packed_snow", "base": &"snow", "wall": Color(0.85, 0.90, 0.95),
			"ranges": [],
			"patches": [[0.30, 0.46, &"ice", 5], [0.78, 0.86, &"ice", 3]],
			"scenery": &"trees", "shortcut": &"snow", "gate": false, "lamps": false},
		&"savanna": {"twist": &"season_cycle_herds", "tod": &"day", "R": 185.0, "aspect": 1.4,
			"k1": 2, "a1": 0.16, "p1": 1.5, "k2": 3, "a2": 0.11, "p2": 0.5, "n": 18,
			"road": &"gravel", "base": &"grass", "wall": Color(0.55, 0.45, 0.25),
			"ranges": [[0.68, 0.80, &"grass"]],
			"patches": [[0.24, 0.44, &"sand", 6]],
			"scenery": &"cacti", "shortcut": &"grass", "gate": false, "lamps": false},
		&"city": {"twist": &"roadworks_tram", "tod": &"day", "R": 160.0, "aspect": 1.35,
			"k1": 4, "a1": 0.13, "p1": 0.8, "k2": 2, "a2": 0.12, "p2": 2.0, "n": 20,
			"road": &"asphalt", "base": &"asphalt", "wall": Color(0.60, 0.60, 0.65),
			"half_width": 7.5,
			"ranges": [[0.34, 0.44, &"cobblestone"], [0.80, 0.83, &"curb"]],
			"scenery": &"buildings", "shortcut": &"", "lamps": false},
	}


static func has(id: StringName) -> bool:
	_build()
	return _defs.has(id) or VARIANTS.has(id)


static func base_id(id: StringName) -> StringName:
	return VARIANTS[id]["base"] if VARIANTS.has(id) else id


## Resolved def of a track or variant (a copy: callers may not mutate the shared data).
static func resolve(id: StringName) -> Dictionary:
	_build()
	var d: Dictionary = (_defs[base_id(id)] as Dictionary).duplicate()
	if VARIANTS.has(id):
		d["tod"] = VARIANTS[id]["tod"]
	d["id"] = id
	return d


## Control points (world space, y = 0) of a def: a star-shaped closed loop.
static func control_points(def: Dictionary) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var n: int = def["n"]
	for i in n:
		var th := TAU * float(i) / float(n)
		var r: float = def["R"] * (1.0 + float(def["a1"]) * cos(float(def["k1"]) * th + float(def["p1"]))
				+ float(def["a2"]) * cos(float(def["k2"]) * th + float(def["p2"])))
		pts.append(Vector3(r * cos(th) * float(def["aspect"]), 0.0, r * sin(th)))
	return pts


static func surface_color(id: StringName) -> Color:
	return SURFACE_COLORS.get(id, Color(0.5, 0.5, 0.5))


## Sky, sun and fog of a def's time of day. Used by the race scene before the track exists.
static func apply_environment(def: Dictionary, env: Environment, sun: DirectionalLight3D) -> void:
	var t: Dictionary = TOD[def["tod"]]
	sun.light_energy = t["sun"]
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		var sm: ProceduralSkyMaterial = env.sky.sky_material
		sm.sky_top_color = t["top"]
		sm.sky_horizon_color = t["hor"]
		sm.ground_horizon_color = t["hor"]
	Headlights.level = Headlights.level_for_tod(def["tod"])
	env.fog_enabled = float(t["fog"]) > 0.0
	env.fog_density = t["fog"]
	env.fog_light_color = t["fog_color"]
	if def["tod"] == &"night":
		# Moonlight: cool blue key light plus a flat blue ambient so the track stays readable.
		sun.light_color = Color(0.62, 0.74, 1.0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.32, 0.4, 0.62)
		env.ambient_light_energy = 0.9
