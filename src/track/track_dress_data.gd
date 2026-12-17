class_name TrackDressData
extends RefCounted
## Authoring data of the M5 tracks' look: relief (hills, kickers, banking), terrain, ground
## textures, scenery, landmarks, tunnels, stands, ambient effects and backdrop. Pure data, consumed
## by `RallyTrack` and `TrackDress`. Asset paths are relative to res://assets/tracks/.
##
## relief:    amp (m), waves [[k, weight, phase]...] (k whole waves per lap), jumps [[lap fraction, height]...]
## terrain:   amp, freq, follow (how much the ground follows the road hills), off, span (blend distance),
##            ridge (valley wall slope), ridge_from, ridge_max, terrace, tint/tint2, rock, surface
## water:     y, color (low areas of the terrain become lake / sea)
## scatter:   f, n, d0, d1, s [min, max], mode edge|field, area all|in|out, falloff
## landmarks: f, at + lat (or center [dx, dz]), s, yaw, y, mover {...}, box [w, h, d]
## tunnels:   at, len (segments), color, accent, height
## stands:    at, side, len, rows, color, band, flag_a, flag_b
## ambient:   kind, at [...] or n, lat, ext, y
## backdrop:  kind mountains|mesas|skyline|dunes, n, color, peak, h, w, cone {...}

const TEXMAP := {
	&"canyon": {&"dust": ["main", Color(1.25, 1.1, 0.9)], &"sand": ["wet", Color(1.3, 1.2, 1.0)],
		&"rock": ["secondary", Color(1, 1, 1)]},
	&"city": {&"asphalt": ["main", Color(0.85, 0.85, 0.88)], &"cobblestone": ["secondary", Color(1, 1, 1)],
		&"curb": ["main", Color(1.0, 0.3, 0.3)], &"water": ["wet", Color(1, 1, 1)]},
	&"coast": {&"asphalt": ["main", Color(0.9, 0.9, 0.92)], &"cobblestone": ["secondary", Color(1, 1, 1)],
		&"sand": ["wet", Color(1, 0.97, 0.9)]},
	&"glacier": {&"snow": ["main", Color(1, 1, 1)], &"gravel": ["secondary", Color(1, 1, 1)],
		&"ice": ["wet", Color(1, 1, 1)]},
	&"harbor": {&"asphalt": ["main", Color(0.8, 0.8, 0.85)], &"rails": ["secondary", Color(1, 1, 1)],
		&"water": ["wet", Color(1, 1, 1)]},
	&"jungle": {&"clay": ["main", Color(1, 0.9, 0.85)], &"wood": ["secondary", Color(1, 1, 1)],
		&"water": ["wet", Color(0.6, 0.85, 1.0)], &"grass": ["wet", Color(0.75, 1.0, 0.7)]},
	&"nordic": {&"packed_snow": ["main", Color(0.95, 0.97, 1.0)], &"ice": ["secondary", Color(1, 1, 1)],
		&"snow": ["wet", Color(1, 1, 1)]},
	&"quarry": {&"gravel": ["main", Color(1, 1, 1)], &"dust": ["secondary", Color(1, 0.95, 0.85)]},
	&"savanna": {&"clay": ["main", Color(1, 0.95, 0.9)], &"sand": ["secondary", Color(1.0, 0.95, 0.7)],
		&"grass": ["secondary", Color(0.95, 1.0, 0.8)]},
	&"village": {&"asphalt": ["main", Color(0.85, 0.85, 0.88)], &"cobblestone": ["secondary", Color(1, 1, 1)],
		&"leaves": ["wet", Color(1, 1, 1)], &"grass": ["main", Color(0.55, 0.85, 0.4)]},
	&"volcano": {&"asphalt": ["road_asphalt", Color(1, 1, 1)], &"black_sand": ["secondary", Color(1, 1, 1)],
		&"rock": ["main", Color(1, 1, 1)]},
}

static var _cache: Dictionary = {}


## [texture kind (main / secondary / wet / road_asphalt), tint] of a surface on a track.
static func surface_texture(track: StringName, surface: StringName) -> Array:
	var m: Dictionary = TEXMAP.get(track, {})
	if m.has(surface):
		return m[surface]
	var fallback: Color = TrackDefs.surface_color(surface).lerp(Color.WHITE, 0.5)
	return ["main", fallback]


static func get_dress(id: StringName) -> Dictionary:
	if _cache.is_empty():
		_cache = _build()
	return _cache.get(id, {})


static func _build() -> Dictionary:
	return {
		&"canyon": {
			"relief": {"amp": 7.0, "waves": [[2, 1.0, 0.4], [3, 0.55, 2.0], [5, 0.2, 0.7]],
				"jumps": [[0.30, 2.4], [0.78, 2.8]]},
			"terrain": {"amp": 9.0, "freq": 0.007, "follow": 0.8, "span": 30.0, "ridge": 0.85, "ridge_from": 26.0,
				"ridge_max": 55.0, "tint": Color(0.82, 0.6, 0.45), "tint2": Color(0.7, 0.48, 0.36),
				"rock": Color(0.62, 0.3, 0.2), "surface": &"dust", "floor": -3.0},
			"scatter": [
				{"f": "canyon/prop_canyon_rock_pillar.glb", "n": 90, "d0": 14.0, "d1": 90.0, "s": [1.8, 3.6], "falloff": 1.4},
				{"f": "canyon/prop_canyon_palm.glb", "n": 36, "d0": 14.0, "d1": 70.0, "s": [1.2, 1.7]},
				{"f": "canyon/prop_canyon_rock_pillar.glb", "n": 40, "d0": 30.0, "d1": 200.0, "s": [2.5, 5.0], "mode": "field", "area": "in"},
				{"f": "canyon/prop_canyon_palm.glb", "n": 14, "d0": 30.0, "d1": 200.0, "s": [1.3, 1.9], "mode": "field", "area": "in"},
				{"f": "canyon/prop_canyon_dune.glb", "n": 16, "d0": 40.0, "d1": 160.0, "s": [2.5, 4.5], "mode": "field"},
			],
			"landmarks": [
				{"f": "canyon/prop_canyon_market_stall.glb", "at": 0.08, "lat": 19.0, "s": 1.5},
				{"f": "canyon/prop_canyon_market_stall.glb", "at": 0.095, "lat": 19.5, "s": 1.5},
				{"f": "canyon/prop_canyon_tent.glb", "at": 0.10, "lat": -21.0, "s": 1.8},
				{"f": "canyon/prop_canyon_camel.glb", "at": 0.12, "lat": 25.0, "s": 1.5,
					"mover": {"mode": "pace", "dist": 18.0, "speed": 1.3, "heading": Vector3(0.4, 0, 1)}},
				{"f": "canyon/prop_canyon_camel.glb", "at": 0.125, "lat": 28.0, "s": 1.4,
					"mover": {"mode": "pace", "dist": 14.0, "speed": 1.1, "phase": 4.0, "heading": Vector3(0.4, 0, 1)}},
				{"f": "canyon/prop_canyon_rock_arch.glb", "at": 0.55, "lat": 42.0, "s": 3.2},
				{"f": "canyon/prop_canyon_rock_arch.glb", "center": [20.0, -30.0], "s": 4.0},
			],
			"tunnels": [{"at": 0.17, "len": 4, "color": Color(0.7, 0.4, 0.26), "accent": Color(0.8, 0.55, 0.35)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.8, 0.6, 0.4)},
				{"at": 0.34, "side": 1.0, "len": 26.0, "rows": 3, "color": Color(0.8, 0.6, 0.4), "band": Color(0.2, 0.5, 0.85)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0}, {"from": 0.0, "to": 0.05, "every": 20.0}],
			"ambient": [{"kind": "dust", "n": 7, "lat": 24.0, "ext": Vector3(60, 10, 40), "y": 3.0}],
			"backdrop": {"kind": "mesas", "n": 22, "color": Color(0.78, 0.45, 0.28), "peak": Color(0.9, 0.65, 0.4),
				"h": [55.0, 120.0], "w": [90.0, 190.0]},
		},
	}
