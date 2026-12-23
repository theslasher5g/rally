class_name GlbTrack
extends Node3D
## Track built from a finished level GLB (assets/tracks/<id>/track_<id>.glb, made by the art
## pipeline) instead of generated geometry. Marker conventions of the file:
##   CL_000..CL_n      centreline, driving direction = local -Z. Loop: CL_n connects to CL_000. Point-to-point
##                     (a Finish_Line marker exists): open line from CL_000 to the Finish_Line
##   Respawn_nnn / ItemBox_nnn / Kill_Plane / Hazard_* / Edge_*   respawn spots, item boxes, fall limit, danger info
##   Twist_<id>_nnn    twist description markers (id = twist), TwistSpot_nnn / TwistCross_nnn candidate spots
##   Road_* / Ground_* / Water_* / Solid_*   visible meshes, get trimesh collision (both sides)
##   Wall_*-col        invisible collision walls, collide from both sides
##   Spawn_<prop>_nnn  empties: prop instances, drawn as spatially grouped MultiMeshes
##   Twist_weather_cycle_n, CP_nn, Grid_nn, Boost_nnn   gameplay markers
##   Shortcut_<k>_Start/End + edge lines Deco_lane_<2k>/<2k+1>   shortcut lanes (k = 1, 2)
##   Deco_switch_000   barrier of the twist-dependent shortcut (extras.states, extras.raise_m)
##   Solid_<x>_a_n / _b_n, Road_* with extras.collapse_id   state A (calm) / state B (twist level >= 0.5)
##   Mover_*           moving rides (visual only)
## Exposes the same interface as FarmTrack (`centerline`, `materials`, `puddles`).

const HALF_WIDTH := 7.5
const VIEW_END := 220.0               # Spawn props are hidden beyond this distance (metres)
const CELL := 96.0                    # spatial grouping of Spawn props
const SUN_ELEVATION_DEG := 38.0
const FOG_DENSITY := 0.0008           # light haze, noticeable from ~140 m
const PROP_DIRS: Array[String] = ["res://assets/tracks/%s/", "res://assets/tracks/common/"]
const FOLIAGE_SHADER := "res://src/track/shaders/foliage_wind.gdshader"
const MUD_SHADER := "res://src/track/shaders/road_mud_patch.gdshader"
const WATER_SHADER := "res://src/track/shaders/farm_water.gdshader"
const GROUND_SHADER := "res://src/track/shaders/farm_ground.gdshader"
const NO_SHADOW_PROPS: Array[String] = ["meadow", "daisy", "poppy", "rushes", "wheat", "maize", "sunflower",
		"rail_post", "mailbox"]
const ASTRA_LIGHTS := "res://data/astra_lights.txt"
const TOON_SHADER := "res://src/shaders/astra_toon.gdshader"
## Slow road surfaces: on the road they only exist as small dodge-able patches (a MudPatchMap),
## everywhere else the road is the fast fallback surface. Mud is handled separately (Road_mud).
const SLOW_ROAD_FALLBACK := {&"sand": &"gravel", &"black_sand": &"rock", &"clay": &"gravel", &"snow": &"packed_snow",
		&"dust": &"gravel", &"leaves": &"gravel", &"ice": &"packed_snow"}
const BOOST_SECONDS := 1.3

const TIME_OF_DAY := {&"cave": &"night", &"funfair": &"night", &"harbor": &"night", &"nordic": &"dusk",
		&"city_night": &"night", &"quarry_floodlight": &"night", &"village_fog": &"fog"}
const DARK_LIGHT_TRACKS: Array[StringName] = [&"cave", &"funfair", &"harbor", &"city_night", &"quarry_floodlight"]
const SURFACE_IDS: Array[String] = ["asphalt", "black_sand", "clay", "cobblestone", "curb", "dust", "grass", "gravel",
		"ice", "leaves", "mud", "packed_snow", "rails", "rock", "sand", "snow", "water", "wood"]

var track_id := &"farm"
var asset_id := &"farm"             # directory of the GLB (variants like city_night use the base track's file)
var open := false                   # point-to-point: no lap closure
var twist_id: StringName = &""      # from the Twist_<id>_nnn markers (&"weather_cycle" on the farm)
var kill_y := -10.0
var respawn_points: Array[Dictionary] = []   # {seg, pos}
var item_boxes: Array[Vector3] = []
var shortcut_gate: TwistGate = null          # barrier of the twist-dependent shortcut (null: always open)
var shortcut_lanes: Array[ShortcutLane] = []
var _collapse: Array[Node3D] = []            # nodes that belong to twist state A or B
var _jump_segs: Array[int] = []              # ramps on the main road: no twist object near them
var _movers: Array[Dictionary] = []          # {node, kind, base}
var _mover_time := 0.0
var _lamps: Array[Dictionary] = []           # {light, energy}
var _lamp_factor := 1.0
var half_width := HALF_WIDTH
var centerline := PackedVector3Array()
var materials: Array[StandardMaterial3D] = []
## Ground shader materials with a `wetness` uniform (driven by the weather twist).
var wet_shaders: Array[ShaderMaterial] = []
var puddles: Array[Dictionary] = []

var twist_markers := PackedVector3Array()
## TwistSpot_nn (road spots with a `twist_group` 0..2), TwistCross_nn (crossing spots) and the
## Twist_<id>_nnn markers of the file: where the twist objects stand (see `twist_slots`).
var twist_spot_nodes: Array[Dictionary] = []     # {pos, group, marker, tag}
var twist_cross_nodes: Array[Dictionary] = []    # {pos}
var checkpoints: Array[Transform3D] = []
var boost_pads: Array[Transform3D] = []
var grid: Array[Transform3D] = []
var shortcut_from := 0
var shortcut_to := 0
var shortcut_side := -1.0
var mud_map: MudPatchMap
var slow_map: MudPatchMap

var _scene: Node3D
var _prop_cache: Dictionary = {}
var _foliage_cache: Dictionary = {}
var _boost_cooldown: Dictionary = {}
var _water_boxes: Array[AABB] = []



## Same interface as RallyTrack: the surface materials the weather twist darkens and glosses when wet.
func wet_materials() -> Array[StandardMaterial3D]:
	return materials


func _init(id: StringName = &"farm") -> void:
	track_id = id
	asset_id = asset_of(id)
	name = "GlbTrack"


## Directory id of the GLB: the id itself, or the base track for variants (city_night -> city).
static func asset_of(id: StringName) -> StringName:
	if ResourceLoader.exists(glb_path(id)):
		return id
	return TrackDefs.base_id(id) if TrackDefs.VARIANTS.has(id) else id


static func glb_path(id: StringName) -> String:
	return "res://assets/tracks/%s/track_%s.glb" % [id, id]


static func available(id: StringName) -> bool:
	return ResourceLoader.exists(glb_path(asset_of(id)))


static func time_of_day(id: StringName) -> StringName:
	return TIME_OF_DAY.get(id, &"day")


## Position on the centreline at a lap fraction (0..1) plus a lateral offset (for the twist objects).
func point_at(frac: float, lateral := 0.0) -> Vector3:
	var i := _frac_index(frac)
	var t := tangent_at(i)
	return centerline[i] + t.cross(Vector3.UP).normalized() * lateral


func dir_at(frac: float) -> Vector3:
	return tangent_at(_frac_index(frac))


func _frac_index(frac: float) -> int:
	var n := centerline.size()
	return clampi(roundi(frac * float(n - 1)), 0, n - 1) if open else posmod(roundi(frac * float(n)), n)


## Where the twist objects go, as `TwistRules.placements` slots: {"spots": [{frac, group, pos, dir,
## marker}], "cross": [{frac, pos, dir}]}. Spots come from the file's TwistSpot / Twist_<id> markers
## (road spots snap to the centre line, markers off the road keep their position) and are topped up
## on long tracks so there is about one spot per 270 m.
func twist_slots() -> Dictionary:
	var n := centerline.size()
	if n < 8:
		return {}
	var spots: Array[Dictionary] = []
	for s in twist_spot_nodes:
		var slot := _slot_at(s["pos"], int(s["group"]), bool(s["marker"]))
		slot["tag"] = int(s.get("tag", -1))
		if not s["marker"] and _near_jump(_nearest_segment(s["pos"])):
			continue        # nobody can dodge something that stands in the landing zone
		spots.append(slot)
	var cross: Array[Dictionary] = []
	for c in twist_cross_nodes:
		cross.append(_slot_at(c["pos"], 0, false))
	# arc length for the synthetic spots on long tracks
	var cum := PackedFloat32Array()
	cum.resize(n)
	var total := 0.0
	for i in n:
		cum[i] = total
		total += Vector2(centerline[i].x - centerline[(i + 1) % n].x, centerline[i].z - centerline[(i + 1) % n].z).length() \
				if (i < n - 1 or not open) else 0.0
	var step := 270.0
	var want := int(total / step)
	var added := 0
	for k in want:
		var at := total * (0.07 + 0.89 * (float(k) + 0.5) / float(want))
		var i := clampi(cum.bsearch(at) - 1, 0, n - 1)
		var too_close := _near_jump(i)
		for s in spots:
			var j := clampi(roundi(float(s["frac"]) * float(n - 1 if open else n)), 0, n - 1)
			if absf(cum[j] - cum[i]) < 90.0:
				too_close = true
				break
		if too_close:
			continue
		spots.append(_slot_at(centerline[i], (spots.size() + added) % 3, false))
		added += 1
	spots.sort_custom(func(a, b): return float(a["frac"]) < float(b["frac"]))
	cross.sort_custom(func(a, b): return float(a["frac"]) < float(b["frac"]))
	return {"spots": spots, "cross": cross}


func _slot_at(p: Vector3, group: int, marker: bool) -> Dictionary:
	var i := _nearest_segment(p)
	var n := centerline.size()
	var frac := float(i) / float(n - 1) if open else float(i) / float(n)
	var off := Vector2(centerline[i].x - p.x, centerline[i].z - p.z).length()
	var slot := {"frac": frac, "group": group, "marker": marker}
	if marker and off > half_width:
		# Off the main road (shortcut lane): keep the marker's own position and the road's direction.
		slot["pos"] = p
		slot["dir"] = tangent_at(i)
	return slot


## True from just before a ramp of the main road to the end of its landing zone.
func _near_jump(seg: int) -> bool:
	for j in _jump_segs:
		if seg >= j - 3 and seg <= j + 7:
			return true
	return false


func set_shortcut_open(value: bool) -> void:
	if shortcut_gate != null:
		shortcut_gate.set_open(value)


## Twist level 0..1: below 0.5 state A of the file is shown and solid (rocks still under the ceiling,
## bridges whole), from 0.5 on state B (fallen rocks, broken bridges, avalanche on the piste).
func set_twist_level(level: float) -> void:
	for n in _collapse:
		var group_a := not String(n.name).contains("_b_")
		var active := group_a != (level >= 0.5)
		n.visible = active
		for cs in n.find_children("*", "CollisionShape3D", true, false):
			(cs as CollisionShape3D).set_deferred("disabled", not active)


func _ready() -> void:
	build()


func start_transform(lane_offset := 0.0) -> Transform3D:
	var t := tangent_at(0)
	var right := t.cross(Vector3.UP).normalized()
	return Transform3D(Basis.looking_at(t, Vector3.UP), centerline[0] + right * lane_offset + Vector3.UP)


func tangent_at(index: int) -> Vector3:
	var n := centerline.size()
	if open:
		index = clampi(index, 0, n - 2)      # the last point of an open track has no successor
	return (centerline[(index + 1) % n] - centerline[posmod(index, n)]).normalized()


func segment_count() -> int:
	return centerline.size()


func build() -> void:
	var packed := load(glb_path(asset_id)) as PackedScene
	if packed == null:
		push_error("GlbTrack: cannot load %s" % glb_path(asset_id))
		return
	_scene = packed.instantiate() as Node3D
	add_child(_scene)
	var nodes: Array[Node] = _scene.find_children("*", "Node3D", true, false)
	var cl: Dictionary = {}
	var spawns: Array[Node3D] = []
	var surfaces: Array[MeshInstance3D] = []
	var walls: Array[Node3D] = []
	var markers: Dictionary = {}
	var lights: Array[Node3D] = []
	var lane_edges: Dictionary = {}
	var jumps: Array[Vector3] = []
	var gate_node: Node3D = null
	for n in nodes:
		var nm := String(n.name)
		if nm.begins_with("Solid_collapse_") or nm.begins_with("Solid_avalanche_") or _extras(n).has("collapse_id"):
			_collapse.append(n as Node3D)        # also a surface: handled below
		if nm.begins_with("Spawn_"):
			spawns.append(n as Node3D)
		elif nm.begins_with("CL_"):
			cl[nm.substr(3).to_int()] = _xf(n as Node3D).origin
		elif nm == "Walls_Offset":
			walls_preoffset = true       # the GLB already has its walls placed outside the road edge
		elif nm.begins_with("Wall_"):
			walls.append(n as Node3D)
		elif n is MeshInstance3D and (nm.begins_with("Road_") or nm.begins_with("Ground_")
				or nm.begins_with("Water_") or nm.begins_with("Solid_")):
			surfaces.append(n as MeshInstance3D)
		elif nm.begins_with("TwistSpot_"):
			var extras := _extras(n)
			twist_spot_nodes.append({"pos": _xf(n as Node3D).origin, "group": int(extras.get("twist_group", twist_spot_nodes.size() % 3)),
					"marker": false})
		elif nm.begins_with("TwistCross_"):
			twist_cross_nodes.append({"pos": _xf(n as Node3D).origin})
		elif nm.begins_with("CP_") or nm.begins_with("Grid_") or nm.begins_with("Boost_") \
				or nm.begins_with("Twist_") or nm.begins_with("Shortcut_") or nm.begins_with("Respawn_") \
				or nm.begins_with("ItemBox_") or nm == "Kill_Plane" or nm == "Finish_Line":
			if nm.begins_with("Twist_") and _extras(n).has("states"):
				continue        # stands for the shortcut barrier, not for an obstacle
			markers[nm] = _xf(n as Node3D)
		elif nm.begins_with("Deco_switch_"):
			gate_node = n as Node3D
		elif nm.begins_with("Deco_lane_") and n is MeshInstance3D:
			lane_edges[nm.substr(10).to_int()] = n
		elif nm.begins_with("Jump_"):
			if int(_extras(n).get("route", 0)) == 0:
				jumps.append(_xf(n as Node3D).origin)
		elif nm.begins_with("Mover_"):
			_add_mover(n as Node3D, nm)
		elif nm.begins_with("Light_") or nm.begins_with("CaveLight"):
			lights.append(n as Node3D)
	open = markers.has("Finish_Line")
	_build_centerline(cl)
	_build_surfaces(surfaces)
	for w in walls:
		_setup_wall(w)
	_collect_markers(markers)
	for p in jumps:
		_jump_segs.append(_nearest_segment(p))
	_build_lanes(markers, lane_edges)
	_build_gate(gate_node)
	_build_puddles()
	_build_spawns(spawns)
	for s in spawns:
		s.queue_free()
	_dress_async()
	_build_lights(lights)
	_set_twist_level_initial()


func _set_twist_level_initial() -> void:
	if not _collapse.is_empty():
		set_twist_level(0.0)


## Warm/cold lamp markers become real lights on dark tracks (capped, no shadows).
func _build_lights(lights: Array[Node3D]) -> void:
	if not DARK_LIGHT_TRACKS.has(track_id):
		return
	if _build_astra_lights():
		return
	var step := maxi(1, int(ceil(float(lights.size()) / 40.0)))
	for i in range(0, lights.size(), step):
		var l := OmniLight3D.new()
		var nm := String(lights[i].name)
		l.light_color = Color(0.7, 0.85, 1.0) if nm.contains("cold") else Color(1.0, 0.78, 0.5)
		l.light_energy = 1.6
		l.omni_range = 16.0
		l.shadow_enabled = false
		l.position = _xf(lights[i]).origin
		add_child(l)
		_lamps.append({"light": l, "energy": l.light_energy})
		_add_flood_spot(l)


## High lamps (floodlights) also get a downward spot cone so the light actually reaches the road
## instead of a weak 16 m omni glow hanging in the air.
func _add_flood_spot(lamp: OmniLight3D) -> void:
	var h := lamp.position.y
	if h < 6.0:
		return
	var sp := SpotLight3D.new()
	sp.position = lamp.position
	sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sp.light_color = lamp.light_color
	sp.light_energy = lamp.light_energy * 3.0
	sp.spot_range = h * 3.0
	sp.spot_angle = 55.0
	sp.spot_attenuation = 0.8
	sp.shadow_enabled = false
	add_child(sp)
	_lamps.append({"light": sp, "energy": sp.light_energy})


## Brightness of all lamps, 0..1 (blackouts of the floodlit quarry).
func set_lamps(factor: float) -> void:
	if is_equal_approx(factor, _lamp_factor):
		return
	_lamp_factor = factor
	for l in _lamps:
		(l["light"] as Light3D).light_energy = float(l["energy"]) * factor


## Astra's lamp list (data/astra_lights.txt: map,marker,x,y,z,r,g,b,power_w,radius_m).
func _build_astra_lights() -> bool:
	var f := FileAccess.open(ASTRA_LIGHTS, FileAccess.READ)
	if f == null:
		return false
	var count := 0
	f.get_line()    # header
	while not f.eof_reached():
		var c := f.get_line().split(",")
		if c.size() < 10 or c[0] != String(track_id):
			continue
		var l := OmniLight3D.new()
		l.light_color = Color(float(c[5]), float(c[6]), float(c[7]))
		var power := float(c[8])
		l.light_energy = 1.6 * power / 5200.0
		l.omni_range = 16.0 * (1.0 + 0.4 * (float(c[9]) - 1.0) / 2.4)
		l.shadow_enabled = false
		l.position = Vector3(float(c[2]), float(c[3]), float(c[4]))
		add_child(l)
		_lamps.append({"light": l, "energy": l.light_energy})
		_add_flood_spot(l)
		count += 1
	return count > 0


# --- Shortcuts, barrier and rides --------------------------------------------------------------

static func _extras(n: Node) -> Dictionary:
	var e: Variant = n.get_meta("extras") if n.has_meta("extras") else null
	return e if e is Dictionary else {}


const LANE_BINS := 12


## Middle of every shortcut lane, averaged from its two painted edge lines (straight start-to-end
## line where the file has none).
func _build_lanes(markers: Dictionary, edges: Dictionary) -> void:
	for k in [1, 2]:
		var a_name := "Shortcut_%d_Start" % k
		var b_name := "Shortcut_%d_End" % k
		if not markers.has(a_name) or not markers.has(b_name):
			continue
		var a := (markers[a_name] as Transform3D).origin
		var b := (markers[b_name] as Transform3D).origin
		var from_seg := _nearest_segment(a)
		var to_seg := _nearest_segment(b)
		if to_seg <= from_seg:
			continue
		var pts := PackedVector3Array([a])
		if edges.has(2 * k) and edges.has(2 * k + 1):
			var left := _edge_bins(edges[2 * k] as MeshInstance3D, a, b)
			var right := _edge_bins(edges[2 * k + 1] as MeshInstance3D, a, b)
			for i in LANE_BINS:
				if left.has(i) and right.has(i):
					pts.append(((left[i] as Vector3) + (right[i] as Vector3)) * 0.5)
		pts.append(b)
		shortcut_lanes.append(ShortcutLane.new(from_seg, to_seg, pts))


## Mean vertex of an edge line per twelfth of the way from `a` to `b`: bin -> Vector3.
func _edge_bins(mi: MeshInstance3D, a: Vector3, b: Vector3) -> Dictionary:
	var sums := {}
	var counts := {}
	var xf := _xf(mi)
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var len2 := maxf(ab.length_squared(), 0.001)
	for s in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
		for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			var w := xf * v
			var t := Vector2(w.x - a.x, w.z - a.z).dot(ab) / len2
			if t < 0.0 or t >= 1.0:
				continue
			var i := int(t * LANE_BINS)
			sums[i] = (sums.get(i, Vector3.ZERO) as Vector3) + w
			counts[i] = int(counts.get(i, 0)) + 1
	for i: int in sums:
		sums[i] = (sums[i] as Vector3) / float(counts[i])
	return sums


func _build_gate(node: Node3D) -> void:
	if node == null:
		return
	var ex := _extras(node)
	var states: Variant = ex.get("states", ["open", "closed"])
	if states is Array and not (states as Array).has("closed"):
		return
	shortcut_gate = TwistGate.new()
	shortcut_gate.setup(node, _xf(node), float(ex.get("raise_m", 2.2)))
	add_child(shortcut_gate)


func _add_mover(n: Node3D, nm: String) -> void:
	for kind in ["carousel", "wheel", "coaster", "mirror_gate"]:
		if nm.begins_with("Mover_" + kind):
			_movers.append({"node": n, "kind": kind, "base": n.transform})


## Rides of the funfair: carousel and ferris wheel turn (the gondolas stay upright), coaster cars run
## along their rail above the road, the mirror gate swings.
func _update_movers(delta: float) -> void:
	_mover_time += delta
	for m in _movers:
		var node := m["node"] as Node3D
		var base := m["base"] as Transform3D
		match String(m["kind"]):
			"carousel":
				node.rotate_object_local(Vector3.UP, delta * 0.5)
			"wheel":
				node.rotate_object_local(Vector3.BACK, delta * 0.12)
				for g in node.get_children():
					if g is Node3D:
						(g as Node3D).rotate_object_local(Vector3.BACK, -delta * 0.12)
			"coaster":
				node.transform = base.translated_local(Vector3(0.0, 0.0, sin(_mover_time * 0.7) * 29.0))
			"mirror_gate":
				node.transform = base.rotated_local(Vector3.UP, sin(_mover_time * 0.8) * 0.5)


# --- Markers -------------------------------------------------------------------------------

func _xf(n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != _scene and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## CL_000..CL_n in order; the loop closes from the last marker back to CL_000 (TrackPath wraps).
func _build_centerline(cl: Dictionary) -> void:
	var keys := cl.keys()
	keys.sort()
	centerline = PackedVector3Array()
	for k in keys:
		centerline.append(cl[k])
	if centerline.size() < 8:
		push_error("GlbTrack: centreline markers (CL_*) missing in %s" % glb_path(asset_id))


func _collect_markers(markers: Dictionary) -> void:
	if open:
		var fin := (markers["Finish_Line"] as Transform3D).origin
		if centerline[centerline.size() - 1].distance_to(fin) > 2.0:
			centerline.append(fin)
	var names := markers.keys()
	names.sort()
	for nm: String in names:
		var xf: Transform3D = markers[nm]
		if nm.begins_with("CP_"):
			checkpoints.append(xf)
		elif nm.begins_with("Grid_"):
			grid.append(xf)
		elif nm.begins_with("Boost_"):
			boost_pads.append(xf)
		elif nm.begins_with("Twist_weather_cycle_"):
			twist_markers.append(xf.origin)
			twist_id = &"weather_cycle"
		elif nm.begins_with("Twist_"):
			twist_id = StringName(_twist_name(nm))
			twist_spot_nodes.append({"pos": xf.origin, "group": twist_spot_nodes.size() % 3, "marker": true,
					"tag": nm.get_slice("_", nm.get_slice_count("_") - 1).to_int()})
		elif nm.begins_with("Respawn_"):
			respawn_points.append({"seg": _nearest_segment(xf.origin), "pos": xf.origin})
		elif nm.begins_with("ItemBox_"):
			item_boxes.append(xf.origin)
	if markers.has("Kill_Plane"):
		kill_y = (markers["Kill_Plane"] as Transform3D).origin.y
	respawn_points.sort_custom(func(a, b): return int(a["seg"]) < int(b["seg"]))
	if markers.has("Shortcut_Gate") and markers.has("Shortcut_Exit"):
		shortcut_from = _nearest_segment((markers["Shortcut_Gate"] as Transform3D).origin)
		shortcut_to = _nearest_segment((markers["Shortcut_Exit"] as Transform3D).origin)


static func _twist_name(marker: String) -> String:
	var re := RegEx.new()
	re.compile("^Twist_(.+)_\\d+$")
	var m := re.search(marker)
	return m.get_string(1) if m != null else ""


func _nearest_segment(p: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in centerline.size():
		var d := Vector2(centerline[i].x - p.x, centerline[i].z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best


# --- Surfaces and collision -----------------------------------------------------------------

static func surface_for(node_name: String) -> StringName:
	if node_name.begins_with("Road_mud") or node_name.begins_with("Road_gravel"):
		return &"gravel"
	if node_name.begins_with("Water_"):
		return &"water"
	if node_name.begins_with("Solid_barn"):
		return &"wood"
	# Road_<surface>[_nnn] / Ground_<surface>[_nnn]: the surface name is part of the node name.
	for prefix in ["Road_", "Ground_"]:
		if node_name.begins_with(prefix):
			var rest := node_name.trim_prefix(prefix)
			var best := ""
			for sid in SURFACE_IDS:
				if (rest == sid or rest.begins_with(sid + "_")) and sid.length() > best.length():
					best = sid
			if best != "":
				return StringName(best)
	if node_name.begins_with("Road_grass") or node_name.begins_with("Ground_"):
		return &"grass"
	return &"rock"


func _build_surfaces(surfaces: Array[MeshInstance3D]) -> void:
	var mud_meshes: Array[MeshInstance3D] = []
	var slow_meshes: Array[MeshInstance3D] = []
	var gravel_mat: Material
	var mud_mat: Material
	var bounds := AABB()
	var first := true
	var seen: Array[Material] = []
	for mi in surfaces:
		var nm := String(mi.name)
		var mat: Material = mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null
		if nm.begins_with("Road_mud"):
			mud_meshes.append(mi)
			mud_mat = mat
			var b := mi.global_transform * mi.mesh.get_aabb()
			bounds = b if first else bounds.merge(b)
			first = false
		elif nm.begins_with("Road_gravel") and gravel_mat == null:
			gravel_mat = mat
		if mi.mesh != null and nm.begins_with("Road_") and not nm.begins_with("Road_mud") and SLOW_ROAD_FALLBACK.has(surface_for(nm)):
			slow_meshes.append(mi)
		if nm.begins_with("Water_"):
			_water_boxes.append(mi.global_transform * mi.mesh.get_aabb())
		if nm.begins_with("Water_") or nm.begins_with("Deco_brook"):
			mi.material_override = _water_material()
		elif (nm.begins_with("Ground_grass") or nm.begins_with("Road_grass")) and mat is BaseMaterial3D:
			mi.material_override = _ground_material(mat as BaseMaterial3D)
		elif toon_enabled() and not nm.begins_with("Road_mud") and not nm.begins_with("Deco_brook") \
				and not (nm.begins_with("Road_") and SLOW_ROAD_FALLBACK.has(surface_for(nm))):
			var tm := _toon_material(mat)
			if tm != null:
				mi.material_override = tm
		if mat is StandardMaterial3D and not nm.begins_with("Water_") and not nm.begins_with("Solid_") and not seen.has(mat):
			seen.append(mat)
			materials.append(mat as StandardMaterial3D)
	if not mud_meshes.is_empty():
		bounds = bounds.grow(6.0)
		mud_map = MudPatchMap.build(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z), 7331, centerline)
		var patch_mat := _mud_patch_material(gravel_mat, mud_mat)
		for mi in mud_meshes:
			mi.material_override = patch_mat
	var slow_mats: Dictionary = {}
	if not slow_meshes.is_empty():
		var sb := AABB()
		for i in slow_meshes.size():
			var b2 := slow_meshes[i].global_transform * slow_meshes[i].mesh.get_aabb()
			sb = b2 if i == 0 else sb.merge(b2)
		sb = sb.grow(6.0)
		slow_map = MudPatchMap.build(Rect2(sb.position.x, sb.position.z, sb.size.x, sb.size.z), 4242, centerline)
		for mi in slow_meshes:
			var src: Material = mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null
			if not slow_mats.has(src):
				slow_mats[src] = _slow_patch_material(src)
			mi.material_override = slow_mats[src]
	for mi in surfaces:
		var nm := String(mi.name)
		if slow_meshes.has(mi):
			var sid := surface_for(nm)
			_add_collision(mi, SLOW_ROAD_FALLBACK[sid], slow_map, sid)
		else:
			_add_collision(mi, surface_for(nm), mud_map if nm.begins_with("Road_mud") else null)


func _add_collision(mi: MeshInstance3D, surface: StringName, patch: MudPatchMap, patch_surface := &"mud") -> void:
	if mi.mesh == null:
		return
	var body := StaticBody3D.new()
	body.name = "Col_%s" % mi.name
	body.collision_layer = 1
	body.set_meta(&"surface_id", surface)
	if patch != null:
		body.set_meta(&"patch_map", patch)
		body.set_meta(&"patch_surface", patch_surface)
	var shape := mi.mesh.create_trimesh_shape()
	shape.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


## Invisible walls: hide the meshes and make sure the trimesh collides from both sides.
func _setup_wall(w: Node3D) -> void:
	var meshes: Array[MeshInstance3D] = []
	if w is MeshInstance3D:
		meshes.append(w as MeshInstance3D)
	for m in w.find_children("*", "MeshInstance3D", true, false):
		meshes.append(m as MeshInstance3D)
	var shapes: Array[Node] = w.find_children("*", "CollisionShape3D", true, false)
	if w.get_parent() is StaticBody3D:
		shapes.append_array(w.get_parent().find_children("*", "CollisionShape3D", true, false))
	var has_col := false
	for s in shapes:
		var cshape := s as CollisionShape3D
		var shape := cshape.shape as ConcavePolygonShape3D
		if shape != null:
			if walls_preoffset:
				shape.backface_collision = true
			else:
				cshape.shape = _pushed_wall_shape(shape, cshape.global_transform)
			has_col = true
	for m in meshes:
		m.visible = false
		if not has_col and m.mesh != null:
			_add_collision(m, &"rock", null)
	if w is StaticBody3D:
		(w as StaticBody3D).collision_layer = 1
	var bodies: Array[StaticBody3D] = []
	if w is StaticBody3D:
		bodies.append(w as StaticBody3D)
	if w.get_parent() is StaticBody3D:
		bodies.append(w.get_parent() as StaticBody3D)
	for m in meshes:
		for b in m.find_children("*", "StaticBody3D", true, false):
			bodies.append(b as StaticBody3D)
	for b in bodies:
		b.physics_material_override = _slide_material()


## Like Mario Kart: the barrier does not stand at the road edge, there is a strip of offroad (grass, sand,
## gravel) in front of it that can be driven (slowly, faster with a boost). The invisible wall shapes are
## moved outwards by WALL_PUSH metres, away from the nearest centreline point.
const WALL_PUSH := 5.0
var walls_preoffset := false    # empty node `Walls_Offset` in the GLB: skip the WALL_PUSH shift


func _pushed_wall_shape(shape: ConcavePolygonShape3D, xf: Transform3D) -> ConcavePolygonShape3D:
	var faces := shape.get_faces()
	var inv := xf.affine_inverse()
	var cl_xz := PackedVector2Array()
	for c in centerline:
		cl_xz.append(Vector2(c.x, c.z))
	var cache: Dictionary = {}
	for i in faces.size():
		var w := xf * faces[i]
		var key := Vector2i(roundi(w.x * 4.0), roundi(w.z * 4.0))
		var best := 0
		if cache.has(key):
			best = cache[key]
		else:
			var q := Vector2(w.x, w.z)
			var best_d := INF
			for k in cl_xz.size():
				var d := q.distance_squared_to(cl_xz[k])
				if d < best_d:
					best_d = d
					best = k
			cache[key] = best
		var away := Vector3(w.x - centerline[best].x, 0.0, w.z - centerline[best].z)
		if away.length() > 0.01:
			w += away.normalized() * WALL_PUSH
		faces[i] = inv * w
	var out := ConcavePolygonShape3D.new()
	out.set_faces(faces)
	out.backface_collision = true
	return out


## Frictionless, slightly bouncy material of walls and rails: karts glide along them.
static func _slide_material() -> PhysicsMaterial:
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = 0.12
	return pm


func _water_material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(WATER_SHADER) as Shader
	return sm


func _ground_material(src: BaseMaterial3D) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(GROUND_SHADER) as Shader
	wet_shaders.append(sm)
	sm.set_shader_parameter("tint", src.albedo_color)
	if src.albedo_texture != null:
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
	if src.normal_enabled and src.normal_texture != null:
		sm.set_shader_parameter("normal_tex", src.normal_texture)
		sm.set_shader_parameter("use_normal", true)
	if src.roughness_texture != null:
		sm.set_shader_parameter("orm_tex", src.roughness_texture)
		sm.set_shader_parameter("use_orm", true)
	return sm


## A slow road mesh drawn as firm (darker, compacted) ground with loose patches (lighter) where the
## patch mask is set - the same mask the physics reads.
func _slow_patch_material(src: Material) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(MUD_SHADER) as Shader
	wet_shaders.append(sm)
	sm.set_shader_parameter("patch_mask", slow_map.texture)
	sm.set_shader_parameter("mask_origin", slow_map.origin)
	sm.set_shader_parameter("mask_size", slow_map.size)
	sm.set_shader_parameter("gravel_tint", Color(0.80, 0.76, 0.72))
	sm.set_shader_parameter("mud_tint", Color(1.12, 1.10, 1.05))
	sm.set_shader_parameter("gravel_roughness", 0.85)
	sm.set_shader_parameter("mud_roughness", 0.95)
	if src is BaseMaterial3D:
		var m := src as BaseMaterial3D
		sm.set_shader_parameter("gravel_tint", m.albedo_color * Color(0.80, 0.76, 0.72))
		sm.set_shader_parameter("mud_tint", m.albedo_color * Color(1.12, 1.10, 1.05))
		if m.albedo_texture != null:
			sm.set_shader_parameter("gravel_tex", m.albedo_texture)
			sm.set_shader_parameter("mud_tex", m.albedo_texture)
		if m.normal_enabled and m.normal_texture != null:
			sm.set_shader_parameter("gravel_normal", m.normal_texture)
			sm.set_shader_parameter("mud_normal", m.normal_texture)
			if m.roughness_texture != null:
				sm.set_shader_parameter("gravel_orm", m.roughness_texture)
				sm.set_shader_parameter("mud_orm", m.roughness_texture)
			sm.set_shader_parameter("use_normals", true)
	return sm


func _mud_patch_material(gravel_src: Material, mud_src: Material) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(MUD_SHADER) as Shader
	wet_shaders.append(sm)
	sm.set_shader_parameter("patch_mask", mud_map.texture)
	sm.set_shader_parameter("mask_origin", mud_map.origin)
	sm.set_shader_parameter("mask_size", mud_map.size)
	if gravel_src is BaseMaterial3D:
		var g := gravel_src as BaseMaterial3D
		sm.set_shader_parameter("gravel_tint", g.albedo_color * Color(0.82, 0.76, 0.72))
		if g.albedo_texture != null:
			sm.set_shader_parameter("gravel_tex", g.albedo_texture)
	if gravel_src is BaseMaterial3D and mud_src is BaseMaterial3D:
		var gb := gravel_src as BaseMaterial3D
		var mb := mud_src as BaseMaterial3D
		if gb.normal_texture != null and mb.normal_texture != null:
			sm.set_shader_parameter("gravel_normal", gb.normal_texture)
			sm.set_shader_parameter("mud_normal", mb.normal_texture)
			if gb.roughness_texture != null:
				sm.set_shader_parameter("gravel_orm", gb.roughness_texture)
			if mb.roughness_texture != null:
				sm.set_shader_parameter("mud_orm", mb.roughness_texture)
			sm.set_shader_parameter("use_normals", true)
	if mud_src is BaseMaterial3D:
		var m := mud_src as BaseMaterial3D
		sm.set_shader_parameter("mud_tint", Color(m.albedo_color.r * 0.7, m.albedo_color.g * 0.7, m.albedo_color.b * 0.7))
		if m.albedo_texture != null:
			sm.set_shader_parameter("mud_tex", m.albedo_texture)
	return sm


# --- Weather twist: puddles at the five Twist_weather_cycle markers -------------------------------

func _build_puddles() -> void:
	var i := 0
	for p in twist_markers:
		var in_water := false
		for b in _water_boxes:
			if p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z:
				in_water = true
		if in_water:
			continue
		var radius := 3.4
		var body := StaticBody3D.new()
		body.name = "Puddle%d" % i
		i += 1
		body.set_meta(&"surface_id", &"water")
		body.position = p + Vector3.UP * 0.03
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = radius
		cyl.height = 0.08
		cs.shape = cyl
		body.add_child(cs)
		var mesh := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.02
		cm.radial_segments = 20
		mesh.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.26, 0.2, 0.8)
		mat.roughness = 0.05
		mat.metallic_specular = 1.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = mat
		body.add_child(mesh)
		add_child(body)
		puddles.append({"body": body, "mesh": mesh})


# --- Spawn props (MultiMesh per prop and map cell) -------------------------------------------------

static func prop_name_of(node_name: String) -> String:
	var s := node_name.trim_prefix("Spawn_")
	var re := RegEx.new()
	re.compile("[_@]?\\d+$")
	return re.sub(s, "")


func _prop_path(prop: String) -> String:
	for d in PROP_DIRS:
		var p := (d % asset_id if d.contains("%s") else d) + prop + ".glb"
		if ResourceLoader.exists(p):
			return p
	return ""


func _build_spawns(spawns: Array[Node3D]) -> void:
	var groups: Dictionary = {}     # "prop|cx|cz" -> Array[Transform3D]
	for n in spawns:
		var prop := prop_name_of(String(n.name))
		var xf := _xf(n)
		var landmark: bool = n.has_meta("extras") and n.get_meta("extras") is Dictionary \
				and (n.get_meta("extras") as Dictionary).has("landmark_m")
		var sink := _sink_fraction(prop, landmark)
		if sink > 0.0:
			# Astra: new props stand on a flat base at Y = 0 and are lowered into the terrain.
			xf.origin.y -= sink * _prop_height(prop) * xf.basis.get_scale().y
		var key := "%s|%d|%d" % [prop, floori(xf.origin.x / CELL), floori(xf.origin.z / CELL)]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(xf)
	var root := Node3D.new()
	root.name = "Props"
	add_child(root)
	_emit_groups(groups, root, VIEW_END, {})


## Turns grouped transforms ("prop|cx|cz" -> Array[Transform3D]) into MultiMeshes below `root`.
## `no_shadow_props`: prop names that never cast shadows (on top of NO_SHADOW_PROPS).
func _emit_groups(groups: Dictionary, root: Node3D, view_end: float, no_shadow_props: Dictionary) -> void:
	for key: String in groups:
		var bits := key.split("|")
		var prop := bits[0]
		var xforms: Array = groups[key]
		var center := Vector3.ZERO
		for xf: Transform3D in xforms:
			center += xf.origin
		center /= float(xforms.size())
		var no_shadow := no_shadow_props.has(prop)
		for s in NO_SHADOW_PROPS:
			if prop.contains(s):
				no_shadow = true
		for part: Dictionary in _prop_parts(prop):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part["mesh"]
			mm.instance_count = xforms.size()
			for i in xforms.size():
				var xf: Transform3D = xforms[i]
				xf.origin -= center
				mm.set_instance_transform(i, xf * (part["xf"] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%s_%s" % [prop, bits[1], bits[2]]
			mmi.multimesh = mm
			mmi.position = center
			mmi.visibility_range_end = view_end
			mmi.visibility_range_end_margin = 20.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			if no_shadow:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)


const ROCK_FORMS := ["_small", "_medium", "_large", "_slab", "_spire", "_cap"]
const ROCK_WORDS := ["rock", "kopje", "stone", "crystal", "geode", "rubble", "stalagmite", "pillar", "moraine"]
const PLANT_WORDS := ["tree", "pine", "fir", "palm", "oak", "birch", "willow", "bush", "fern", "heath", "grass",
		"shrub", "agave", "aloe", "cactus", "bamboo", "acacia", "baobab", "flower", "bells", "edelweiss"]
const ROCK_SINK := 0.14
const PLANT_SINK := 0.12
const LANDMARK_SINK := 0.10


## Fraction of its scaled height a prop is lowered into the ground (Astra: rocks 14 %, plants and
## trees 12 %, landmark structures 10 %).
static func _sink_fraction(prop: String, landmark: bool) -> float:
	var rock := false
	for f in ROCK_FORMS:
		if prop.ends_with(f):
			for w in ROCK_WORDS:
				if prop.contains(w):
					rock = true
	if rock:
		return ROCK_SINK
	if landmark:
		return LANDMARK_SINK
	for w in PLANT_WORDS:
		if prop.contains(w):
			return PLANT_SINK
	return 0.0


func _prop_height(prop: String) -> float:
	var top := 0.0
	for part: Dictionary in _prop_parts(prop):
		var bb: AABB = (part["xf"] as Transform3D) * (part["mesh"] as Mesh).get_aabb()
		top = maxf(top, bb.end.y)
	return top


## Meshes of a prop GLB with their transform relative to the prop root (cached). Surfaces whose
## material is called "*_foliage" get the wind shader.
func _prop_parts(prop: String) -> Array:
	if _prop_cache.has(prop):
		return _prop_cache[prop]
	var parts: Array = []
	var path := _prop_path(prop)
	if path == "":
		push_warning("GlbTrack: prop %s not found" % prop)
	else:
		var scene := load(path) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			for node in inst.find_children("*", "MeshInstance3D", true, false):
				var mi := node as MeshInstance3D
				if mi.mesh == null:
					continue
				var xf := Transform3D.IDENTITY
				var cur: Node = mi
				while cur != null and cur != inst:
					xf = (cur as Node3D).transform * xf
					cur = cur.get_parent()
				parts.append({"mesh": _toonify(_with_foliage(prop, mi.mesh)), "xf": xf})
			inst.free()
	_prop_cache[prop] = parts
	return parts


## Optional graphics setting: opaque standard materials are replaced by Astra's three-step toon
## shader (docs/ASTRA_TOON.md). Foliage, water, ground and transparent materials stay as they are.
static func toon_enabled() -> bool:
	return bool(Settings.get_value("graphics", "astra_toon"))


static var _toon_cache: Dictionary = {}


static func _toon_material(src: Material) -> Material:
	if not (src is StandardMaterial3D):
		return null
	var m := src as StandardMaterial3D
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.cull_mode != BaseMaterial3D.CULL_BACK \
			or m.albedo_texture == null or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return null
	if _toon_cache.has(m):
		return _toon_cache[m]
	var sm := ShaderMaterial.new()
	sm.shader = load(TOON_SHADER)
	sm.set_shader_parameter("base_tex", m.albedo_texture)
	sm.set_shader_parameter("tint", m.albedo_color)
	sm.set_shader_parameter("use_vertex_tint", m.vertex_color_use_as_albedo)
	sm.set_shader_parameter("uv_scale", Vector2(m.uv1_scale.x, m.uv1_scale.y))
	if m.normal_enabled and m.normal_texture != null:
		sm.set_shader_parameter("normal_tex", m.normal_texture)
	else:
		sm.set_shader_parameter("normal_gain", 0.0)
	if m.roughness_texture != null:
		sm.set_shader_parameter("orm_tex", m.roughness_texture)
		sm.set_shader_parameter("rough_factor", m.roughness)
		sm.set_shader_parameter("metal_factor", 1.0 if m.metallic_texture != null else 0.0)
	else:
		sm.set_shader_parameter("rough_factor", m.roughness)
		sm.set_shader_parameter("metal_factor", m.metallic)
	_toon_cache[m] = sm
	return sm


static func _toonify(mesh: Mesh) -> Mesh:
	if mesh == null or not toon_enabled():
		return mesh
	var out := mesh
	var copied := false
	for i in mesh.get_surface_count():
		var tm := _toon_material(mesh.surface_get_material(i))
		if tm == null:
			continue
		if not copied:
			out = mesh.duplicate()
			copied = true
		out.surface_set_material(i, tm)
	return out


func _with_foliage(prop: String, mesh: Mesh) -> Mesh:
	var has_foliage := false
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m != null and m.resource_name.ends_with("_foliage"):
			has_foliage = true
	if not has_foliage:
		return mesh
	var out := ArrayMesh.new()
	var height := maxf(mesh.get_aabb().size.y, 0.5)
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(i), arrays)
		var m := mesh.surface_get_material(i)
		if m != null and m.resource_name.ends_with("_foliage"):
			out.surface_set_material(i, _foliage_material(prop, m, height))
		else:
			out.surface_set_material(i, m)
	return out


func _foliage_material(prop: String, src: Material, height: float) -> ShaderMaterial:
	var key := "%s/%s" % [prop, src.resource_name]
	if _foliage_cache.has(key):
		return _foliage_cache[key]
	var sm := ShaderMaterial.new()
	sm.shader = load(FOLIAGE_SHADER) as Shader
	sm.set_shader_parameter("wind_height", height)
	sm.set_shader_parameter("wind_strength", clampf(0.03 * height, 0.04, 0.25))
	if src is BaseMaterial3D:
		var b := src as BaseMaterial3D
		sm.set_shader_parameter("albedo", b.albedo_color)
		sm.set_shader_parameter("roughness", b.roughness)
		sm.set_shader_parameter("use_cut", b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
		sm.set_shader_parameter("alpha_cut", b.alpha_scissor_threshold)
		if b.albedo_texture != null:
			sm.set_shader_parameter("albedo_tex", b.albedo_texture)
	_foliage_cache[key] = sm
	return sm


## Feeds the kart positions to the foliage shader so plants bend away from passing karts.
func _process(delta: float) -> void:
	if not _movers.is_empty():
		_update_movers(delta)
	if _foliage_cache.is_empty():
		return
	var arr := PackedVector4Array()
	for n in get_tree().get_nodes_in_group(&"karts"):
		var kart := n as KartBody
		if kart != null and arr.size() < 8:
			arr.append(Vector4(kart.global_position.x, kart.global_position.y, kart.global_position.z,
					kart.linear_velocity.length()))
	while arr.size() < 8:
		arr.append(Vector4(0.0, 0.0, 0.0, -1.0))
	for sm in _foliage_cache.values():
		(sm as ShaderMaterial).set_shader_parameter("karts", arr)


# --- Extra roadside dressing ---------------------------------------------------------------------

## Astra's Spawn_ markers are thin on the long tracks, so the code adds a seeded layer of the track's
## own props on both sides, evenly spread from start to finish: small details close to the road,
## medium and large props further out, a far row of big silhouettes and a few structures. Visual
## only (no collision). The ground comes from raycasts, so it runs after two physics frames.
## Row: class, count per 100 m and side, distance from the road edge [min, max] (m), scale [min, max].
const DRESS_ROWS := [
	["small", 18.0, 2.5, 9.0, 0.9, 1.5],
	["medium", 9.0, 3.0, 16.0, 0.9, 1.4],
	["large", 6.0, 5.0, 28.0, 0.9, 1.5],
	["large", 3.0, 28.0, 70.0, 1.6, 2.7],
	["landmark", 0.9, 9.0, 45.0, 1.0, 1.3],
]
const DRESS_FAR_VIEW := 340.0
const DRESS_FAMILIES_PER_CLASS := 9
const DRESS_SKIP: Array[String] = ["rail", "verge_", "bend_", "bridge", "gate", "start_", "checkpoint", "puddle",
		"stream", "arch", "skybox", "broken", "tram", "track_", "rock_wall", "crane", "ferry", "boat", "parked",
		"runabout", "jeep", "truck", "excavator", "forklift", "conveyor", "crusher", "ramp", "lava_stream",
		"waterhole", "watering_hole", "frozen_lake", "ford", "terrace", "coaster", "shop_fronts", "curb", "kerb",
		"manhole", "ice_fishing", "lake", "tractor", "hay_wagon", "arrow_sign", "tunnel", "gondola", "cart_",
		"timber_a", "timber_b", "tape_", "warning_", "ice_spikes", "root_arch", "idol", "gantry"]
const DRESS_STRUCTURE_WORDS: Array[String] = ["house", "hut", "barn", "silo", "windmill", "shop", "creamery",
		"granary", "stable", "chapel", "homestead", "shed", "tower", "hotel", "hall", "cinema", "arcade",
		"gallery", "station", "deck", "kiosk", "church", "cabin", "sauna", "warehouse", "temple", "lighthouse",
		"pylon", "fountain", "carousel", "ferris", "tent", "stall", "building", "mill", "greenhouse", "coffee",
		"stilt", "clock", "bus_stop", "lottery", "popcorn", "ticket", "shoot", "lollipop", "candy", "clown",
		"chalet", "lodge", "apres_ski", "ski_hire", "ski_school", "tavern", "croft", "cottage", "kiln",
		"mirrors", "balloons", "lights_", "termite", "baobab", "stack", "pillar"]
const DRESS_TREE_WORDS: Array[String] = ["tree", "pine", "fir", "palm", "oak", "birch", "spruce", "acacia",
		"banyan", "cypress", "bamboo", "maple", "lime", "plane", "orchard", "willow", "stalagmite_large",
		"stalagmite_spire", "stalactite", "giant", "dead_tree", "cedar"]
const DRESS_SMALL_WORDS: Array[String] = ["detail_", "grass", "flower", "fern", "heath", "bells", "edelweiss",
		"daisy", "poppy", "meadow", "rushes", "tulip", "rose", "moss", "mushroom", "berry", "weed", "tuft",
		"shard", "clump", "phormium", "needle", "lily", "aloe", "agave", "spore", "sunflower", "wheat", "maize",
		"pebble", "leaf_pile", "snowbank", "snow_drift", "dwarf", "rubble", "brush", "cattle", "skull", "pole",
		"post", "cone", "bin_", "ash_mound"]


func _dress_async() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree() or centerline.size() < 8:
		return
	_scatter_dressing()


## "small" / "medium" / "large" / "landmark" of a prop by its name ("" = never scattered).
static func dress_class(prop: String) -> String:
	for w in DRESS_SKIP:
		if prop.contains(w):
			return ""
	for f in ROCK_FORMS:
		if prop.ends_with(f):
			for w in ROCK_WORDS:
				if prop.contains(w):
					match f:
						"_small":
							return "small"
						"_medium", "_slab", "_cap":
							return "medium"
						_:
							return "large"
	if prop.contains("dwarf") or prop.contains("detail_"):
		return "small"
	for w in DRESS_STRUCTURE_WORDS:
		if prop.contains(w):
			return "landmark"
	for w in DRESS_TREE_WORDS:
		if prop.contains(w):
			return "large"
	for w in DRESS_SMALL_WORDS:
		if prop.contains(w):
			return "small"
	return "medium"


static func dress_family(prop: String) -> String:
	var f := prop
	for suf in ["_a", "_b", "_c", "_d"]:
		if f.ends_with(suf):
			f = f.trim_suffix(suf)
	for form in ROCK_FORMS:
		if f.ends_with(form):
			f = f.trim_suffix(form)
	return f


## class -> Array of families (each an Array of prop names), at most DRESS_FAMILIES_PER_CLASS per class.
func _dress_pools() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(asset_id)) ^ 0xD3C0
	var raw := {"small": {}, "medium": {}, "large": {}, "landmark": {}}
	var dirs: Array[String] = ["res://assets/tracks/%s" % asset_id, "res://assets/tracks/common"]
	for d in dirs:
		var common := d.ends_with("/common")
		for f in TrackProps.list_glb(d):
			var prop := f.trim_suffix(".glb")
			if not prop.begins_with("prop_"):
				continue
			if common and not (prop.contains("detail_") or prop.contains("_cone") or prop.contains("tire_stack")):
				continue
			var cls := dress_class(prop)
			if cls == "":
				continue
			var fam := dress_family(prop)
			var bucket: Dictionary = raw[cls]
			if not bucket.has(fam):
				bucket[fam] = []
			(bucket[fam] as Array).append(prop)
	var out := {}
	for cls: String in raw:
		var bucket: Dictionary = raw[cls]
		var keys: Array = bucket.keys()
		keys.sort()
		for i in range(keys.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var t = keys[i]
			keys[i] = keys[j]
			keys[j] = t
		var fams: Array = []
		for k in keys.slice(0, DRESS_FAMILIES_PER_CLASS):
			fams.append(bucket[k])
		out[cls] = fams
	return out


func _flat_tangent(i: int) -> Vector3:
	var t := tangent_at(i)
	t.y = 0.0
	return t.normalized() if t.length_squared() > 0.0001 else Vector3.FORWARD


func _scatter_dressing() -> void:
	var pools := _dress_pools()
	var n := centerline.size()
	var cum := PackedFloat32Array()
	cum.resize(n)
	var total := 0.0
	for i in n:
		cum[i] = total
		if i < n - 1 or not open:
			var a := centerline[i]
			var b := centerline[(i + 1) % n]
			total += Vector2(a.x - b.x, a.z - b.z).length()
	if total < 50.0:
		return
	var grid: Dictionary = {}
	for i in n:
		var cell := Vector2i(floori(centerline[i].x / 24.0), floori(centerline[i].z / 24.0))
		if not grid.has(cell):
			grid[cell] = []
		(grid[cell] as Array).append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(asset_id)) ^ 0x5CA77E4
	var space := get_world_3d().direct_space_state
	var near_groups: Dictionary = {}
	var far_groups: Dictionary = {}
	var small_props: Dictionary = {}
	var min_clear := half_width + 2.0
	var footprints := {}
	var box := BoxShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	var up := 4.0 if asset_id == &"cave" else 9.0       # caves have a ceiling the ray must not start above
	for row: Array in DRESS_ROWS:
		var cls: String = row[0]
		var fams: Array = pools.get(cls, [])
		if fams.is_empty():
			continue
		var is_far: bool = float(row[2]) >= 20.0 and cls == "large"
		var count := int(round(float(row[1]) / 100.0 * total))
		for side: float in [-1.0, 1.0]:
			for k in count:
				var pos_s := (float(k) + rng.randf()) / float(count) * total
				var i := clampi(cum.bsearch(pos_s) - 1, 0, n - 1)
				var t := _flat_tangent(i)
				var right := t.cross(Vector3.UP)
				var lat := half_width + rng.randf_range(float(row[2]), float(row[3]))
				var p := centerline[i] + right * side * lat + t * rng.randf_range(-4.0, 4.0)
				var fam: Array = fams[rng.randi() % fams.size()]
				var prop: String = fam[rng.randi() % fam.size()]
				var sc := rng.randf_range(float(row[4]), float(row[5]))
				var sy := sc * rng.randf_range(0.92, 1.1)
				var yaw := rng.randf() * TAU
				if _near_other_road(p, i, grid, min_clear):
					continue
				var from := Vector3(p.x, centerline[i].y + up, p.z)
				var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0, 1)
				var hit := space.intersect_ray(q)
				if hit.is_empty():
					continue
				var col := hit["collider"] as Node
				if col == null or not String(col.name).begins_with("Col_Ground_"):
					continue
				var pos: Vector3 = hit["position"]
				var dy := pos.y - centerline[i].y
				if (hit["normal"] as Vector3).y < 0.72 or dy > up - 0.5 or dy < (-30.0 if is_far else -14.0):
					continue
				if _in_water(pos):
					continue
				if cls == "landmark":
					var toward := centerline[i] - pos
					yaw = atan2(-toward.x, -toward.z) + PI
				if not footprints.has(prop):
					footprints[prop] = _dress_bounds(prop)
				var bounds: AABB = footprints[prop]
				if not bounds.has_surface():
					continue
				var sink := maxf(_sink_fraction(prop, cls == "landmark"), 0.08) * bounds.end.y * sy
				pos.y -= sink
				var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sy, sc)), pos)
				# A ground hit at the pivot alone lets eaves and walls cover turns and shortcuts.
				var world_bounds := xf * bounds
				var clearance := 0.35 if cls == "small" else 1.0
				if cls == "landmark" or world_bounds.size.y > 3.0:
					clearance = 8.0 if walls_preoffset else 5.0
				if _overlaps_road(space, query, box, world_bounds, clearance):
					continue
				var key := "%s|%d|%d" % [prop, floori(pos.x / CELL), floori(pos.z / CELL)]
				var groups := far_groups if is_far else near_groups
				if not groups.has(key):
					groups[key] = []
				(groups[key] as Array).append(xf)
				if cls == "small":
					small_props[prop] = true
	var root := Node3D.new()
	root.name = "Dressing"
	add_child(root)
	_emit_groups(near_groups, root, VIEW_END, small_props)
	_emit_groups(far_groups, root, DRESS_FAR_VIEW, small_props)


## Merge in prop-local space, retaining offset pivots and nested part transforms.
func _dress_bounds(prop: String) -> AABB:
	var result := AABB()
	for part: Dictionary in _prop_parts(prop):
		var bb: AABB = (part["xf"] as Transform3D) * (part["mesh"] as Mesh).get_aabb()
		result = result.merge(bb) if result.has_surface() else bb
	return result


## Query actual track collision, including shortcut meshes with no centreline markers.
## Use the projected footprint down to the ground, even when the pivot sits on a bank.
static func _overlaps_road(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D,
		box: BoxShape3D, bounds: AABB, clearance: float) -> bool:
	box.size = bounds.size + Vector3(2.0 * clearance, 8.0, 2.0 * clearance)
	query.transform = Transform3D(Basis.IDENTITY, bounds.get_center() + Vector3.DOWN * 2.0)
	for hit in space.intersect_shape(query):
		var body := hit["collider"] as StaticBody3D
		if body != null and (body.name.begins_with("Col_Road_") or body.name.begins_with("Col_Water_")):
			return true
	return false


## True when `p` is close to a part of the centre line other than the one it was placed next to.
func _near_other_road(p: Vector3, own: int, grid: Dictionary, clear: float) -> bool:
	var cx := floori(p.x / 24.0)
	var cz := floori(p.z / 24.0)
	var n := centerline.size()
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell := Vector2i(cx + dx, cz + dz)
			if not grid.has(cell):
				continue
			for j: int in grid[cell]:
				var d := mini(absi(j - own), n - absi(j - own))
				if d <= 1:
					continue
				var c := centerline[j]
				if Vector2(c.x - p.x, c.z - p.z).length() < clear:
					return true
	return false


func _in_water(p: Vector3) -> bool:
	for b in _water_boxes:
		if p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z \
				and p.y <= b.end.y + 0.5:
			return true
	return false


# --- Boost pads ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if boost_pads.is_empty() or (NetSession.is_online() and not NetSession.is_host()):
		return
	for id in _boost_cooldown.keys():
		_boost_cooldown[id] = float(_boost_cooldown[id]) - delta
		if _boost_cooldown[id] <= 0.0:
			_boost_cooldown.erase(id)
	for n in get_tree().get_nodes_in_group(&"karts"):
		var kart := n as KartBody
		if kart == null or _boost_cooldown.has(kart.kart_id):
			continue
		for pad in boost_pads:
			var l := pad.affine_inverse() * kart.global_position
			if absf(l.x) < 3.6 and absf(l.z) < 3.0 and absf(l.y) < 2.5:
				kart.grant_boost(BOOST_SECONDS)
				EventBus.kart_boosted.emit(kart.kart_id, 2)
				_boost_cooldown[kart.kart_id] = 1.5
				break


# --- Environment (sun, haze) ---------------------------------------------------------------------

## Warm sun from the south-west at 38 degrees, cool sky light, light haze. The sky itself is
## skybox_farm.png (RaceScene).
static func apply_environment(env: Environment, sun: DirectionalLight3D, tod: StringName = &"day",
		track: StringName = &"") -> void:
	var elev := deg_to_rad(SUN_ELEVATION_DEG)
	var to_sun := Vector3(-cos(elev) * 0.7071, sin(elev), cos(elev) * 0.7071)    # -X = west, +Z = south
	sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 0.85
	sun.directional_shadow_max_distance = 160.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.83, 0.93)
	env.fog_density = FOG_DENSITY
	env.fog_sky_affect = 0.2
	# Astra's render look: filmic contrast, soft contact shadows, gentle bloom, a little more colour.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.72
	env.tonemap_white = 4.0
	env.ambient_light_energy = 0.45
	env.background_energy_multiplier = 0.62
	sun.shadow_blur = 1.6
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.0
	if tod != &"day":
		# Night / dusk / fog presets of the graybox tracks on top of the render look (sun, fog, moonlight).
		TrackDefs.apply_environment({"tod": tod}, env, sun)
		if tod == &"night":
			env.tonemap_exposure = 1.0
			env.background_energy_multiplier = 0.9
	AstraLook.apply(track, env, sun, tod == &"day")
