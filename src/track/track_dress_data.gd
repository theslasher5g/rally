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
	&"canyon": {&"gravel": ["main", Color(1.25, 1.1, 0.9)], &"dust": ["main", Color(1.25, 1.1, 0.9)], &"sand": ["wet", Color(1.3, 1.2, 1.0)],
		&"rock": ["secondary", Color(1, 1, 1)]},
	&"city": {&"asphalt": ["main", Color(0.85, 0.85, 0.88)], &"cobblestone": ["secondary", Color(1, 1, 1)],
		&"curb": ["main", Color(1.0, 0.3, 0.3)], &"water": ["wet", Color(1, 1, 1)]},
	&"coast": {&"asphalt": ["main", Color(0.9, 0.9, 0.92)], &"cobblestone": ["secondary", Color(1, 1, 1)],
		&"sand": ["wet", Color(1, 0.97, 0.9)]},
	&"glacier": {&"packed_snow": ["main", Color(1, 1, 1)], &"snow": ["main", Color(1, 1, 1)], &"gravel": ["secondary", Color(1, 1, 1)],
		&"ice": ["wet", Color(1, 1, 1)]},
	&"harbor": {&"asphalt": ["main", Color(0.8, 0.8, 0.85)], &"rails": ["secondary", Color(1, 1, 1)],
		&"water": ["wet", Color(1, 1, 1)]},
	&"jungle": {&"gravel": ["main", Color(1, 0.9, 0.85)], &"clay": ["main", Color(1, 0.9, 0.85)], &"wood": ["secondary", Color(1, 1, 1)],
		&"water": ["wet", Color(0.6, 0.85, 1.0)], &"grass": ["wet", Color(0.75, 1.0, 0.7)]},
	&"nordic": {&"packed_snow": ["main", Color(0.95, 0.97, 1.0)], &"ice": ["secondary", Color(1, 1, 1)],
		&"snow": ["wet", Color(1, 1, 1)]},
	&"quarry": {&"gravel": ["main", Color(1, 1, 1)], &"dust": ["secondary", Color(1, 0.95, 0.85)]},
	&"savanna": {&"gravel": ["main", Color(1, 0.95, 0.9)], &"clay": ["main", Color(1, 0.95, 0.9)], &"sand": ["secondary", Color(1.0, 0.95, 0.7)],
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
		&"volcano": {
			"relief": {"amp": 8.0, "waves": [[2, 1.0, 1.0], [3, 0.5, 0.2], [5, 0.2, 2.0]], "jumps": [[0.22, 2.4], [0.75, 2.8]]},
			"terrain": {"amp": 12.0, "freq": 0.008, "follow": 0.75, "span": 30.0, "ridge": 0.7, "ridge_from": 28.0,
				"ridge_max": 45.0, "tint": Color(0.7, 0.62, 0.62), "tint2": Color(0.5, 0.44, 0.46), "rock": Color(0.2, 0.17, 0.18),
				"surface": &"black_sand", "bowl": 40.0},
			"scatter": [
				{"f": "volcano/prop_volcano_rock_spire.glb", "n": 60, "d0": 14.0, "d1": 90.0, "s": [1.8, 3.5], "falloff": 1.4},
				{"f": "volcano/prop_volcano_boulder.glb", "n": 90, "d0": 12.0, "d1": 100.0, "s": [1.5, 4.0]},
				{"f": "volcano/prop_volcano_dead_tree.glb", "n": 40, "d0": 14.0, "d1": 80.0, "s": [1.4, 2.0]},
				{"f": "volcano/prop_volcano_lava_stream.glb", "n": 26, "d0": 20.0, "d1": 120.0, "s": [3.0, 6.0], "mode": "field"},
				{"f": "volcano/prop_volcano_obsidian.glb", "n": 40, "d0": 30.0, "d1": 200.0, "s": [2.0, 4.0], "mode": "field", "area": "in"},
			],
			"landmarks": [
				{"f": "volcano/prop_volcano_rock_arch.glb", "at": 0.45, "lat": 36.0, "s": 3.0},
				{"f": "volcano/prop_volcano_steam_vent.glb", "at": 0.30, "lat": 14.0, "s": 2.0},
				{"f": "volcano/prop_volcano_warning_sign.glb", "at": 0.20, "lat": 12.0, "s": 1.6},
				{"f": "volcano/prop_volcano_warning_sign.glb", "at": 0.73, "lat": -12.0, "s": 1.6},
			],
			"tunnels": [{"at": 0.50, "len": 4, "color": Color(0.3, 0.26, 0.27), "accent": Color(0.55, 0.25, 0.12), "lamp": Color(1.0, 0.55, 0.25)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.35, 0.32, 0.35), "band": Color(0.95, 0.4, 0.1)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.95, 0.4, 0.1)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.95, 0.4, 0.1)}],
			"ambient": [{"kind": "embers", "n": 8, "lat": 20.0, "ext": Vector3(50, 12, 40), "y": 3.0},
				{"kind": "steam", "at": [0.30, 0.58, 0.85], "lat": 16.0, "ext": Vector3(3, 1, 3)}],
			"backdrop": {"kind": "mountains", "n": 22, "color": Color(0.22, 0.18, 0.2), "peak": Color(0.4, 0.3, 0.3), "h": [60.0, 130.0], "w": [120.0, 240.0],
				"cone": {"off": [0.0, 0.0], "r": 150.0, "h": 150.0}},
		},
		&"glacier": {
			"relief": {"amp": 8.0, "waves": [[3, 1.0, 0.5], [2, 0.5, 2.5], [5, 0.2, 1.0]], "jumps": [[0.30, 2.4], [0.85, 2.6]]},
			"terrain": {"amp": 12.0, "freq": 0.007, "follow": 0.8, "span": 34.0, "ridge": 0.75, "ridge_from": 30.0, "ridge_max": 60.0,
				"tint": Color(0.95, 0.97, 1.0), "tint2": Color(0.8, 0.9, 1.0), "rock": Color(0.45, 0.5, 0.58), "surface": &"snow", "bowl": 45.0},
			"scatter": [
				{"f": "glacier/prop_glacier_pine_snow.glb", "n": 120, "d0": 12.0, "d1": 90.0, "s": [1.3, 2.2], "falloff": 1.2},
				{"f": "glacier/prop_glacier_pine.glb", "n": 60, "d0": 12.0, "d1": 90.0, "s": [1.3, 2.0]},
				{"f": "glacier/prop_glacier_rock_wall.glb", "n": 30, "d0": 24.0, "d1": 120.0, "s": [2.0, 3.5]},
				{"f": "glacier/prop_glacier_ice_spikes.glb", "n": 50, "d0": 14.0, "d1": 100.0, "s": [2.0, 4.0]},
				{"f": "glacier/prop_glacier_ice_blocks.glb", "n": 40, "d0": 14.0, "d1": 100.0, "s": [1.6, 3.0]},
				{"f": "glacier/prop_glacier_pine_snow.glb", "n": 50, "d0": 30.0, "d1": 200.0, "s": [1.8, 2.8], "mode": "field", "area": "in"},
			],
			"landmarks": [
				{"f": "glacier/prop_glacier_hut.glb", "at": 0.10, "lat": 24.0, "s": 2.0},
				{"f": "glacier/prop_glacier_timber_hut.glb", "at": 0.12, "lat": -26.0, "s": 2.0},
				{"f": "glacier/prop_glacier_snowman.glb", "at": 0.07, "lat": 13.0, "s": 2.6},
				{"f": "glacier/prop_glacier_snowman.glb", "at": 0.93, "lat": -13.0, "s": 2.6},
				{"f": "glacier/prop_glacier_cable_pylon.glb", "at": 0.40, "lat": 40.0, "s": 2.0},
				{"f": "glacier/prop_glacier_cable_pylon.glb", "at": 0.48, "lat": 42.0, "s": 2.0},
				{"f": "glacier/prop_glacier_cable_pylon.glb", "at": 0.56, "lat": 44.0, "s": 2.0},
			],
			"tunnels": [{"at": 0.62, "len": 4, "color": Color(0.7, 0.85, 0.95), "accent": Color(0.55, 0.75, 0.9), "lamp": Color(0.7, 0.9, 1.0)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.7, 0.75, 0.85), "band": Color(0.2, 0.5, 0.9), "flag_a": Color(0.2, 0.5, 0.9)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.2, 0.5, 0.9)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.2, 0.5, 0.9)}],
			"ambient": [{"kind": "snow", "n": 9, "lat": 10.0, "ext": Vector3(70, 30, 70), "y": 14.0}],
			"backdrop": {"kind": "mountains", "n": 24, "color": Color(0.55, 0.65, 0.8), "peak": Color(1.0, 1.0, 1.0), "h": [90.0, 190.0], "w": [140.0, 260.0]},
		},
		&"jungle": {
			"relief": {"amp": 6.0, "waves": [[3, 1.0, 0.1], [2, 0.5, 1.5], [6, 0.18, 0.4]], "jumps": [[0.40, 2.4], [0.70, 2.4]]},
			"terrain": {"amp": 11.0, "freq": 0.009, "follow": 0.7, "span": 30.0, "ridge": 0.55, "ridge_from": 24.0, "ridge_max": 40.0, "off": 0.0,
				"tint": Color(0.5, 0.85, 0.4), "tint2": Color(0.3, 0.6, 0.25), "rock": Color(0.35, 0.33, 0.28), "surface": &"grass", "bowl": 38.0},
			"scatter": [
				{"f": "jungle/prop_jungle_tree_banyan.glb", "n": 90, "d0": 14.0, "d1": 90.0, "s": [1.4, 2.4], "falloff": 1.3},
				{"f": "jungle/prop_jungle_bamboo.glb", "n": 110, "d0": 12.0, "d1": 80.0, "s": [1.5, 2.4], "falloff": 1.5},
				{"f": "jungle/prop_jungle_giant_fern.glb", "n": 160, "d0": 11.0, "d1": 70.0, "s": [2.0, 3.5], "falloff": 1.6},
				{"f": "jungle/prop_jungle_fern.glb", "n": 120, "d0": 10.0, "d1": 50.0, "s": [1.8, 3.0], "falloff": 1.8},
				{"f": "jungle/prop_jungle_tree_banyan.glb", "n": 50, "d0": 30.0, "d1": 200.0, "s": [1.8, 3.0], "mode": "field", "area": "in"},
			],
			"landmarks": [
				{"f": "jungle/prop_jungle_temple_ruin.glb", "at": 0.20, "lat": 34.0, "s": 2.4},
				{"f": "jungle/prop_jungle_stilt_hut.glb", "at": 0.58, "lat": -24.0, "s": 2.0},
				{"f": "jungle/prop_jungle_stilt_hut.glb", "at": 0.60, "lat": 28.0, "s": 1.8},
				{"f": "jungle/prop_jungle_idol_statue.glb", "at": 0.17, "lat": -13.0, "s": 2.4},
				{"f": "jungle/prop_jungle_idol_statue.glb", "at": 0.23, "lat": 13.0, "s": 2.4},
				{"f": "jungle/prop_jungle_rice_terrace.glb", "at": 0.85, "lat": 40.0, "s": 2.5},
				{"f": "jungle/prop_jungle_temple_ruin.glb", "center": [0.0, 0.0], "s": 5.0},
			],
			"tunnels": [{"at": 0.28, "len": 4, "color": Color(0.22, 0.4, 0.2), "accent": Color(0.4, 0.3, 0.2), "lamp": Color(0.8, 1.0, 0.6)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.45, 0.32, 0.2), "band": Color(0.95, 0.75, 0.1), "flag_a": Color(0.95, 0.75, 0.1)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.95, 0.75, 0.1)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.95, 0.75, 0.1)}],
			"ambient": [{"kind": "fireflies", "n": 12, "lat": 20.0, "ext": Vector3(40, 8, 40), "y": 3.0}, {"kind": "steam", "n": 4, "lat": 28.0, "ext": Vector3(30, 2, 30), "amount_scale": 0.6}],
			"water": {"color": Color(0.15, 0.5, 0.55, 0.88), "lift": 0.0},
			"backdrop": {"kind": "mountains", "n": 22, "color": Color(0.18, 0.42, 0.2), "peak": Color(0.3, 0.55, 0.3), "h": [80.0, 150.0], "w": [140.0, 260.0]},
		},
		&"coast": {
			"relief": {"amp": 6.0, "waves": [[2, 1.0, 0.9], [3, 0.5, 2.5], [5, 0.18, 0.3]], "jumps": [[0.25, 2.4], [0.72, 2.4]]},
			"terrain": {"amp": 7.0, "freq": 0.008, "follow": 0.6, "off": -5.0, "span": 40.0, "tint": Color(1.0, 0.96, 0.82), "tint2": Color(0.9, 0.85, 0.65),
				"rock": Color(0.6, 0.55, 0.5), "surface": &"sand", "bowl": 0.0},
			"scatter": [
				{"f": "coast/prop_coast_palm.glb", "n": 90, "d0": 12.0, "d1": 70.0, "s": [1.4, 2.0], "falloff": 1.3},
				{"f": "coast/prop_coast_cypress.glb", "n": 60, "d0": 14.0, "d1": 90.0, "s": [1.6, 2.4]},
				{"f": "coast/prop_coast_house_white.glb", "n": 26, "d0": 22.0, "d1": 90.0, "s": [1.5, 2.2]},
				{"f": "coast/prop_coast_house_white_b.glb", "n": 26, "d0": 22.0, "d1": 90.0, "s": [1.5, 2.2]},
				{"f": "coast/prop_coast_parasol.glb", "n": 40, "d0": 11.0, "d1": 40.0, "s": [1.6, 2.2]},
			],
			"landmarks": [
				{"f": "coast/prop_coast_lighthouse.glb", "at": 0.40, "lat": 60.0, "s": 2.2},
				{"f": "coast/prop_coast_ice_cream_cart.glb", "at": 0.06, "lat": 17.0, "s": 2.0},
				{"f": "coast/prop_coast_ice_cream_cart.glb", "at": 0.90, "lat": -17.0, "s": 2.0},
				{"f": "coast/prop_coast_fishing_boat.glb", "at": 0.15, "lat": 70.0, "s": 2.5, "y": 0.0, "mover": {"mode": "bob", "height": 0.25, "amount": 0.06}},
				{"f": "coast/prop_coast_boat.glb", "at": 0.50, "lat": -75.0, "s": 2.5, "mover": {"mode": "bob", "height": 0.25, "amount": 0.07, "phase": 2.0}},
				{"f": "coast/prop_coast_fishing_boat.glb", "at": 0.78, "lat": 80.0, "s": 2.5, "mover": {"mode": "bob", "height": 0.25, "amount": 0.06, "phase": 4.0}},
				{"f": "harbor/prop_harbor_detail_gull_a.glb", "at": 0.40, "lat": 60.0, "s": 5.0, "y": 24.0, "mover": {"mode": "orbit", "dist": 22.0, "speed": 0.8, "height": 0.0}},
				{"f": "harbor/prop_harbor_detail_gull_b.glb", "at": 0.40, "lat": 60.0, "s": 5.0, "y": 30.0, "mover": {"mode": "orbit", "dist": 30.0, "speed": 0.6, "phase": 2.0}},
			],
			"tunnels": [{"at": 0.55, "len": 4, "color": Color(0.8, 0.78, 0.7), "accent": Color(0.95, 0.95, 0.9), "lamp": Color(1.0, 0.9, 0.7)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.9, 0.9, 0.85), "band": Color(0.1, 0.5, 0.85), "flag_a": Color(0.1, 0.5, 0.85)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.1, 0.5, 0.85)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.1, 0.5, 0.85)}],
			"ambient": [{"kind": "spray", "n": 8, "lat": 30.0, "ext": Vector3(20, 2, 20), "y": -3.0}],
			"water": {"color": Color(0.1, 0.5, 0.75, 0.9), "lift": 2.5},
			"backdrop": {"kind": "mountains", "n": 16, "color": Color(0.5, 0.6, 0.55), "peak": Color(0.75, 0.8, 0.7), "h": [50.0, 100.0], "w": [160.0, 280.0]},
		},
		&"quarry": {
			"relief": {"amp": 9.0, "waves": [[2, 1.0, 0.2], [4, 0.45, 1.3], [3, 0.4, 2.0]], "jumps": [[0.18, 3.0], [0.70, 3.0]]},
			"terrain": {"amp": 10.0, "freq": 0.008, "follow": 0.8, "span": 28.0, "ridge": 0.8, "ridge_from": 26.0, "ridge_max": 50.0, "terrace": 7.0,
				"tint": Color(0.8, 0.78, 0.74), "tint2": Color(0.65, 0.6, 0.55), "rock": Color(0.5, 0.45, 0.4), "surface": &"dust", "bowl": 38.0},
			"scatter": [
				{"f": "quarry/prop_quarry_rock_wall.glb", "n": 60, "d0": 16.0, "d1": 110.0, "s": [2.0, 3.5]},
				{"f": "quarry/prop_quarry_gravel_pile.glb", "n": 60, "d0": 12.0, "d1": 70.0, "s": [2.5, 4.5]},
				{"f": "quarry/prop_quarry_barrier_jersey.glb", "n": 30, "d0": 10.0, "d1": 20.0, "s": [1.5, 1.8]},
				{"f": "quarry/prop_quarry_rock_wall_blasted.glb", "n": 20, "d0": 30.0, "d1": 160.0, "s": [2.5, 4.0], "mode": "field", "area": "in"},
			],
			"landmarks": [
				{"f": "quarry/prop_quarry_crusher.glb", "at": 0.38, "lat": 36.0, "s": 2.2},
				{"f": "quarry/prop_quarry_conveyor.glb", "at": 0.41, "lat": 22.0, "s": 2.0},
				{"f": "quarry/prop_quarry_excavator.glb", "at": 0.10, "lat": 26.0, "s": 2.4, "mover": {"mode": "sway", "speed": 0.7, "amount": 0.5}},
				{"f": "quarry/prop_quarry_dump_truck.glb", "at": 0.52, "lat": 28.0, "s": 2.0, "mover": {"mode": "drive", "dist": 40.0, "speed": 4.0, "heading": Vector3(0.0, 0, 1)}},
				{"f": "quarry/prop_quarry_dump_truck.glb", "at": 0.88, "lat": -30.0, "s": 2.0, "mover": {"mode": "drive", "dist": 36.0, "speed": 3.5, "heading": Vector3(0.0, 0, 1), "phase": 5.0}},
				{"f": "quarry/prop_quarry_floodlight_tower.glb", "at": 0.30, "lat": 18.0, "s": 1.6},
				{"f": "quarry/prop_quarry_floodlight_tower.glb", "at": 0.62, "lat": -18.0, "s": 1.6},
			],
			"tunnels": [{"at": 0.80, "len": 4, "color": Color(0.5, 0.46, 0.42), "accent": Color(0.9, 0.75, 0.1), "lamp": Color(1.0, 0.95, 0.8)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.55, 0.52, 0.5), "band": Color(0.95, 0.75, 0.1), "flag_a": Color(0.95, 0.75, 0.1)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.95, 0.75, 0.1)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.95, 0.75, 0.1)}],
			"ambient": [{"kind": "dust", "n": 8, "lat": 24.0, "ext": Vector3(50, 8, 40), "y": 2.0}],
			"backdrop": {"kind": "mesas", "n": 20, "color": Color(0.6, 0.56, 0.5), "peak": Color(0.75, 0.7, 0.62), "h": [50.0, 100.0], "w": [90.0, 170.0]},
		},
		&"village": {
			"relief": {"amp": 6.0, "waves": [[3, 1.0, 1.7], [2, 0.5, 0.3], [6, 0.15, 1.0]], "jumps": [[0.33, 2.2], [0.80, 2.2]]},
			"terrain": {"amp": 9.0, "freq": 0.009, "follow": 0.75, "span": 34.0, "ridge": 0.4, "ridge_from": 30.0, "ridge_max": 30.0,
				"tint": Color(0.55, 0.85, 0.4), "tint2": Color(0.7, 0.8, 0.35), "rock": Color(0.5, 0.45, 0.4), "surface": &"grass", "bowl": 30.0},
			"scatter": [
				{"f": "village/prop_village_tree_autumn.glb", "n": 120, "d0": 12.0, "d1": 90.0, "s": [1.3, 2.0], "falloff": 1.3},
				{"f": "village/prop_village_tree_autumn_b.glb", "n": 100, "d0": 12.0, "d1": 90.0, "s": [1.3, 2.0], "falloff": 1.3},
				{"f": "village/prop_village_house_timber.glb", "n": 30, "d0": 16.0, "d1": 70.0, "s": [1.3, 1.7], "falloff": 1.2},
				{"f": "village/prop_village_house_timber_b.glb", "n": 30, "d0": 16.0, "d1": 70.0, "s": [1.3, 1.7], "falloff": 1.2},
				{"f": "village/prop_village_firewood_stack.glb", "n": 20, "d0": 11.0, "d1": 40.0, "s": [1.5, 2.0]},
				{"f": "village/prop_village_lamp_post.glb", "n": 50, "d0": 10.0, "d1": 16.0, "s": [1.4, 1.6]},
			],
			"landmarks": [
				{"f": "village/prop_village_church.glb", "at": 0.45, "lat": 48.0, "s": 1.8},
				{"f": "village/prop_village_fountain.glb", "at": 0.42, "lat": 17.0, "s": 2.6},
				{"f": "village/prop_village_market_stall.glb", "at": 0.40, "lat": -17.0, "s": 2.0},
				{"f": "village/prop_village_market_stall.glb", "at": 0.44, "lat": -17.0, "s": 2.0},
				{"f": "village/prop_village_tractor.glb", "at": 0.65, "lat": 24.0, "s": 2.0, "mover": {"mode": "drive", "dist": 30.0, "speed": 3.0, "heading": Vector3(1, 0, 0)}},
				{"f": "village/prop_village_hay_wagon.glb", "at": 0.66, "lat": 30.0, "s": 2.0},
				{"f": "village/prop_village_leaf_pile.glb", "at": 0.12, "lat": 12.0, "s": 3.0},
			],
			"tunnels": [{"at": 0.55, "len": 4, "color": Color(0.55, 0.4, 0.28), "accent": Color(0.45, 0.3, 0.2), "lamp": Color(1.0, 0.8, 0.5)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.6, 0.45, 0.3), "band": Color(0.85, 0.3, 0.15), "flag_a": Color(0.85, 0.3, 0.15)},
				{"at": 0.43, "side": -1.0, "len": 24.0, "rows": 3, "color": Color(0.6, 0.45, 0.3), "band": Color(0.2, 0.6, 0.3)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.85, 0.3, 0.15)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.85, 0.3, 0.15)}],
			"ambient": [{"kind": "leaves", "n": 10, "lat": 14.0, "ext": Vector3(60, 14, 60), "y": 9.0}, {"kind": "smoke", "at": [0.46, 0.2, 0.7], "lat": 30.0, "ext": Vector3(1, 1, 1), "y": 10.0, "amount_scale": 0.5}],
			"backdrop": {"kind": "mountains", "n": 22, "color": Color(0.42, 0.55, 0.35), "peak": Color(0.6, 0.62, 0.45), "h": [50.0, 110.0], "w": [140.0, 260.0]},
		},
		&"harbor": {
			"relief": {"amp": 3.5, "waves": [[2, 1.0, 0.2], [4, 0.4, 1.3]], "jumps": [[0.30, 2.2], [0.85, 2.2]]},
			"terrain": {"amp": 4.0, "freq": 0.01, "follow": 0.5, "off": -5.0, "span": 36.0, "tint": Color(0.6, 0.62, 0.68), "tint2": Color(0.45, 0.48, 0.55),
				"rock": Color(0.35, 0.35, 0.4), "surface": &"asphalt", "bowl": 0.0},
			"scatter": [
				{"f": "harbor/prop_harbor_container_stack.glb", "n": 50, "d0": 14.0, "d1": 70.0, "s": [1.4, 2.0], "falloff": 1.3},
				{"f": "harbor/prop_harbor_container_single.glb", "n": 70, "d0": 12.0, "d1": 70.0, "s": [1.4, 2.0]},
				{"f": "harbor/prop_harbor_pallet_stack.glb", "n": 40, "d0": 11.0, "d1": 40.0, "s": [1.6, 2.2]},
				{"f": "harbor/prop_harbor_warehouse.glb", "n": 12, "d0": 24.0, "d1": 90.0, "s": [1.4, 1.8]},
				{"f": "harbor/prop_harbor_bollard.glb", "n": 40, "d0": 10.0, "d1": 20.0, "s": [2.0, 2.4]},
			],
			"landmarks": [
				{"f": "harbor/prop_harbor_container_crane.glb", "at": 0.18, "lat": 50.0, "s": 1.4, "mover": {"mode": "sway", "speed": 0.2, "amount": 0.08}},
				{"f": "harbor/prop_harbor_container_crane.glb", "at": 0.52, "lat": -55.0, "s": 1.4, "mover": {"mode": "sway", "speed": 0.17, "amount": 0.08, "phase": 2.0}},
				{"f": "harbor/prop_harbor_ferry.glb", "at": 0.70, "lat": 85.0, "s": 1.8, "mover": {"mode": "bob", "height": 0.2, "amount": 0.025}},
				{"f": "harbor/prop_harbor_forklift.glb", "at": 0.12, "lat": 20.0, "s": 2.0, "mover": {"mode": "drive", "dist": 24.0, "speed": 3.0, "heading": Vector3(0, 0, 1)}},
				{"f": "harbor/prop_harbor_forklift.glb", "at": 0.60, "lat": -20.0, "s": 2.0, "mover": {"mode": "drive", "dist": 20.0, "speed": 2.6, "heading": Vector3(0, 0, 1), "phase": 3.0}},
				{"f": "harbor/prop_harbor_rail_crossing.glb", "at": 0.24, "lat": 0.0, "on_road": true, "s": 1.4, "face": false, "yaw": 90.0},
			],
			"tunnels": [{"at": 0.42, "len": 5, "color": Color(0.5, 0.52, 0.58), "accent": Color(0.9, 0.6, 0.1), "lamp": Color(1.0, 0.92, 0.7), "height": 7.5}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.45, 0.47, 0.55), "band": Color(0.95, 0.6, 0.1), "flag_a": Color(0.95, 0.6, 0.1)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.95, 0.6, 0.1)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.95, 0.6, 0.1)}],
			"ambient": [{"kind": "steam", "n": 6, "lat": 18.0, "ext": Vector3(3, 1, 3), "amount_scale": 0.6}],
			"water": {"color": Color(0.05, 0.15, 0.3, 0.92), "lift": 3.0},
			"backdrop": {"kind": "skyline", "n": 30, "color": Color(0.3, 0.33, 0.4), "h": [60.0, 140.0], "w": [80.0, 160.0], "night": true, "gap": 70.0},
		},
		&"nordic": {
			"relief": {"amp": 7.0, "waves": [[3, 1.0, 2.4], [2, 0.5, 1.1], [5, 0.2, 0.5]], "jumps": [[0.25, 2.4], [0.70, 2.6]]},
			"terrain": {"amp": 10.0, "freq": 0.008, "follow": 0.75, "off": -2.0, "span": 32.0, "ridge": 0.55, "ridge_from": 28.0, "ridge_max": 40.0,
				"tint": Color(0.92, 0.96, 1.0), "tint2": Color(0.78, 0.88, 0.98), "rock": Color(0.4, 0.45, 0.5), "surface": &"snow", "bowl": 35.0},
			"scatter": [
				{"f": "nordic/prop_nordic_spruce.glb", "n": 190, "d0": 12.0, "d1": 90.0, "s": [1.4, 2.4], "falloff": 1.3},
				{"f": "nordic/prop_nordic_spruce_small.glb", "n": 100, "d0": 11.0, "d1": 60.0, "s": [1.5, 2.4]},
				{"f": "nordic/prop_nordic_birch_bare.glb", "n": 60, "d0": 12.0, "d1": 80.0, "s": [1.4, 2.0]},
				{"f": "nordic/prop_nordic_snow_drift.glb", "n": 40, "d0": 11.0, "d1": 50.0, "s": [1.6, 2.4]},
				{"f": "nordic/prop_nordic_spruce.glb", "n": 60, "d0": 30.0, "d1": 200.0, "s": [2.0, 3.0], "mode": "field", "area": "in"},
			],
			"landmarks": [
				{"f": "nordic/prop_nordic_log_cabin.glb", "at": 0.12, "lat": 28.0, "s": 2.0},
				{"f": "nordic/prop_nordic_sauna_hut.glb", "at": 0.14, "lat": -28.0, "s": 2.2},
				{"f": "nordic/prop_nordic_moose.glb", "at": 0.45, "lat": 26.0, "s": 2.4, "mover": {"mode": "pace", "dist": 16.0, "speed": 1.2, "heading": Vector3(0.3, 0, 1)}},
				{"f": "nordic/prop_nordic_moose.glb", "at": 0.47, "lat": 32.0, "s": 2.2, "mover": {"mode": "pace", "dist": 12.0, "speed": 1.0, "heading": Vector3(0.3, 0, 1), "phase": 3.0}},
				{"f": "nordic/prop_nordic_wood_sign.glb", "at": 0.20, "lat": 12.0, "s": 1.8},
				{"f": "nordic/prop_nordic_ice_fishing_hole.glb", "at": 0.60, "lat": -30.0, "s": 2.5},
			],
			"tunnels": [{"at": 0.55, "len": 4, "color": Color(0.8, 0.88, 0.96), "accent": Color(0.4, 0.3, 0.22), "lamp": Color(1.0, 0.85, 0.6)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.5, 0.38, 0.28), "band": Color(0.2, 0.6, 0.85), "flag_a": Color(0.2, 0.6, 0.85)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.2, 0.6, 0.85)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.2, 0.6, 0.85)}],
			"ambient": [{"kind": "snow", "n": 9, "lat": 10.0, "ext": Vector3(70, 30, 70), "y": 14.0}, {"kind": "smoke", "at": [0.12, 0.14], "lat": 28.0, "ext": Vector3(1, 1, 1), "y": 8.0, "amount_scale": 0.5}],
			"water": {"color": Color(0.7, 0.85, 0.95, 1.0), "lift": 0.0},
			"backdrop": {"kind": "mountains", "n": 22, "color": Color(0.5, 0.58, 0.72), "peak": Color(1.0, 1.0, 1.0), "h": [80.0, 170.0], "w": [140.0, 260.0]},
		},
		&"savanna": {
			"relief": {"amp": 5.0, "waves": [[2, 1.0, 1.5], [3, 0.5, 0.5], [5, 0.2, 2.0]], "jumps": [[0.33, 2.4], [0.80, 2.4]]},
			"terrain": {"amp": 8.0, "freq": 0.007, "follow": 0.7, "span": 36.0, "ridge": 0.25, "ridge_from": 35.0, "ridge_max": 22.0,
				"tint": Color(1.0, 0.9, 0.6), "tint2": Color(0.85, 0.8, 0.45), "rock": Color(0.6, 0.45, 0.3), "surface": &"grass", "bowl": 26.0},
			"scatter": [
				{"f": "savanna/prop_savanna_acacia.glb", "n": 70, "d0": 12.0, "d1": 100.0, "s": [1.5, 2.3]},
				{"f": "savanna/prop_savanna_baobab.glb", "n": 16, "d0": 20.0, "d1": 120.0, "s": [1.6, 2.4]},
				{"f": "savanna/prop_savanna_termite_mound.glb", "n": 40, "d0": 11.0, "d1": 70.0, "s": [1.8, 2.8]},
				{"f": "savanna/prop_savanna_grass_tuft.glb", "n": 200, "d0": 10.0, "d1": 60.0, "s": [2.0, 3.5], "falloff": 1.4, "shadow": false},
				{"f": "savanna/prop_savanna_rocks.glb", "n": 40, "d0": 12.0, "d1": 80.0, "s": [1.6, 2.8]},
				{"f": "savanna/prop_savanna_acacia.glb", "n": 30, "d0": 30.0, "d1": 200.0, "s": [1.8, 2.6], "mode": "field", "area": "in"},
			],
			"landmarks": [
				{"f": "savanna/prop_savanna_rock_kopje.glb", "at": 0.50, "lat": 40.0, "s": 5.0},
				{"f": "savanna/prop_savanna_elephant.glb", "at": 0.22, "lat": 32.0, "s": 2.4, "mover": {"mode": "pace", "dist": 20.0, "speed": 1.0, "heading": Vector3(0.3, 0, 1)}},
				{"f": "savanna/prop_savanna_zebra.glb", "at": 0.26, "lat": 24.0, "s": 2.2, "mover": {"mode": "pace", "dist": 14.0, "speed": 2.2, "heading": Vector3(0.3, 0, 1)}},
				{"f": "savanna/prop_savanna_zebra.glb", "at": 0.265, "lat": 27.0, "s": 2.2, "mover": {"mode": "pace", "dist": 16.0, "speed": 2.0, "phase": 2.0, "heading": Vector3(0.3, 0, 1)}},
				{"f": "savanna/prop_savanna_antelope_herd.glb", "at": 0.62, "lat": -30.0, "s": 2.2, "mover": {"mode": "pace", "dist": 30.0, "speed": 3.0, "heading": Vector3(1, 0, 0.3)}},
				{"f": "savanna/prop_savanna_jeep_wreck.glb", "at": 0.15, "lat": -16.0, "s": 2.0},
				{"f": "savanna/prop_savanna_safari_sign.glb", "at": 0.05, "lat": 13.0, "s": 2.0},
				{"f": "savanna/prop_savanna_waterhole.glb", "at": 0.70, "lat": 40.0, "s": 3.0},
			],
			"tunnels": [{"at": 0.58, "len": 4, "color": Color(0.62, 0.48, 0.3), "accent": Color(0.5, 0.35, 0.2), "lamp": Color(1.0, 0.85, 0.55)}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.7, 0.55, 0.35), "band": Color(0.9, 0.5, 0.1), "flag_a": Color(0.9, 0.5, 0.1)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.9, 0.5, 0.1)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.9, 0.5, 0.1)}],
			"ambient": [{"kind": "pollen", "n": 10, "lat": 18.0, "ext": Vector3(50, 8, 50), "y": 3.0}, {"kind": "dust", "n": 4, "lat": 40.0, "ext": Vector3(50, 6, 40), "y": 2.0, "amount_scale": 0.5}],
			"backdrop": {"kind": "dunes", "n": 20, "color": Color(0.7, 0.58, 0.32), "peak": Color(0.85, 0.7, 0.4), "h": [30.0, 60.0], "w": [180.0, 320.0]},
		},
		&"city": {
			"relief": {"amp": 7.0, "waves": [[2, 1.0, 0.0], [4, 0.45, 1.0], [3, 0.4, 2.2]], "jumps": [[0.26, 2.2], [0.72, 2.6]], "max_bank": 0.16},
			"terrain": {"amp": 4.0, "freq": 0.012, "follow": 0.9, "span": 26.0, "tint": Color(0.5, 0.52, 0.56), "tint2": Color(0.42, 0.44, 0.5),
				"rock": Color(0.4, 0.4, 0.44), "surface": &"asphalt", "bowl": 0.0, "margin": 200.0},
			"scatter": [
				{"f": "city/prop_city_building_a.glb", "n": 90, "d0": 11.0, "d1": 46.0, "s": [1.3, 2.4], "falloff": 0.8},
				{"f": "city/prop_city_building_b.glb", "n": 90, "d0": 11.0, "d1": 46.0, "s": [1.3, 2.4], "falloff": 0.8},
				{"f": "city/prop_city_building_c.glb", "n": 90, "d0": 11.0, "d1": 46.0, "s": [1.3, 2.4], "falloff": 0.8},
				{"f": "city/prop_city_shop_fronts.glb", "n": 30, "d0": 10.5, "d1": 14.0, "s": [1.3, 1.5]},
				{"f": "city/prop_city_traffic_light.glb", "n": 24, "d0": 10.0, "d1": 12.0, "s": [1.6, 1.8]},
				{"f": "city/prop_city_building_a.glb", "n": 70, "d0": 40.0, "d1": 220.0, "s": [1.6, 3.0], "mode": "field", "area": "in"},
				{"f": "city/prop_city_building_b.glb", "n": 70, "d0": 40.0, "d1": 220.0, "s": [1.6, 3.0], "mode": "field", "area": "in"},
			],
			"landmarks": [
				{"f": "city/prop_city_construction_crane.glb", "at": 0.35, "lat": 40.0, "s": 1.6, "mover": {"mode": "sway", "speed": 0.3, "amount": 0.35}},
				{"f": "city/prop_city_tram_stop.glb", "at": 0.55, "lat": 14.5, "s": 1.6},
				{"f": "city/prop_city_kiosk.glb", "at": 0.10, "lat": 14.0, "s": 1.8},
				{"f": "city/prop_city_kiosk.glb", "at": 0.90, "lat": -14.0, "s": 1.8},
				{"f": "city/prop_city_tram.glb", "at": 0.45, "lat": 24.0, "s": 1.3, "mover": {"mode": "drive", "dist": 60.0, "speed": 6.0, "heading": Vector3(0, 0, 1)}},
			],
			"tunnels": [{"at": 0.60, "len": 5, "color": Color(0.62, 0.62, 0.68), "accent": Color(0.45, 0.45, 0.52), "lamp": Color(1.0, 0.95, 0.85), "height": 7.5, "tex": false}],
			"stands": [{"at": 0.0, "side": 0.0, "len": 40.0, "rows": 4, "color": Color(0.5, 0.5, 0.58), "band": Color(0.9, 0.2, 0.3), "flag_a": Color(0.9, 0.2, 0.3)},
				{"at": 0.50, "side": 1.0, "len": 30.0, "rows": 3, "color": Color(0.5, 0.5, 0.58), "band": Color(0.2, 0.6, 0.9)}],
			"flags": [{"from": 0.95, "to": 1.0, "every": 20.0, "a": Color(0.9, 0.2, 0.3)}, {"from": 0.0, "to": 0.05, "every": 20.0, "a": Color(0.9, 0.2, 0.3)}],
			"ambient": [{"kind": "steam", "n": 6, "lat": 10.0, "ext": Vector3(2, 1, 2), "amount_scale": 0.6}],
			"backdrop": {"kind": "skyline", "n": 34, "color": Color(0.3, 0.33, 0.4), "h": [90.0, 200.0], "w": [80.0, 160.0], "night": false, "gap": 60.0},
		},
	}
