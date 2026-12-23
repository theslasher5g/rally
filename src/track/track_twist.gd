class_name TrackTwist
extends Node
## Reusable twist component for the M5 tracks: builds the hazards of `TwistRules` on a
## `RallyTrack` and drives them. Everything depends only on the seed, the leader's lap and the
## race clock (`RaceManager.race_time`), never on global randomness, so every peer in an online
## race sees the same twist without extra network messages.

signal level_changed(level: float, lap: int)

const EASE_SPEED := 2.5          # activation per second of blockers and patches
const LEVEL_FADE := 0.2          # visual fade speed of fog, sun and sky between laps
const WET_RATE := 0.05
const HINT_SECONDS := 4.0
const BLOCKER_ENTRY_KEEP := 0.7      # speed kept when a kart crashes into a blocker
const BLOCKER_DRAG := 1.6            # per second, while a kart pushes through
const BLOCKER_MIN_SPEED := 9.0       # blockers slow karts down but never stop them (m/s)
const KART_LAYER := 2
const STAGES := 3                    # point-to-point tracks: the twist changes per third of the route
const STAGE_CHECK := 0.5             # seconds between two looks at the leader's position
const MODEL_DIR := "res://assets/tracks/"

var twist_id: StringName = &""
var lap := 1
var level := 0.0
## Debug: >= 0 pins the twist level and ignores the lap schedule (see `force_level`).
var forced_level := -1.0
var wetness := 0.0
## Kart whose view is shown; its fog light item (`fx.fog` > 0) cuts the twist fog.
var follow: KartBody

var _race: RaceManager
var _track: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _laps := 3
var _seed := 12345
var _levels: Array[float] = []
var _objects: Array[Dictionary] = []     # {spec, body, shape, base, right, active}
var _level_visual := 0.0
var _base_fog := 0.0
var _base_fog_color := Color.WHITE
var _base_sun := 1.0
var _base_top := Color.WHITE
var _base_hor := Color.WHITE
var _sky: ProceduralSkyMaterial
var _hint: Label
var _hint_layer: CanvasLayer
var _hint_time := 0.0
var _fx: WeatherFx
var _wet_mats: Array[Dictionary] = []     # {mat, color, roughness}
var _wet_visual := 0.0
var _open := false
var _variant: Dictionary = {}      # extras of night / fog variants (TwistRules.variant)
var _track_id: StringName = &""
var _stage := 1
var _stage_timer := 0.0


func setup(race: RaceManager, laps: int, env: Environment, sun: DirectionalLight3D, track: Node3D,
		twist: StringName, seed_value := 12345) -> void:
	_race = race
	_laps = laps
	_env = env
	_sun = sun
	_track = track
	twist_id = twist
	_seed = seed_value
	_track_id = track.get(&"track_id") if track != null and track.get(&"track_id") != null else &""
	_variant = TwistRules.variant(_track_id, 0.0, 0.0, seed_value)
	_open = track != null and track.get(&"open") == true
	if _open:
		_laps = STAGES
	_levels = TwistRules.levels(twist_id, seed_value, _laps)
	if _laps == 1:
		# One lap only: pick a seeded non-trivial state instead of the always calm lap 1.
		_levels = [TwistRules.levels(twist_id, seed_value, 3)[1]]
	level = _levels[0]
	_level_visual = level
	if env != null:
		_base_fog = env.fog_density if env.fog_enabled else 0.0
		_base_fog_color = env.fog_light_color
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			_sky = env.sky.sky_material
			_base_top = _sky.sky_top_color
			_base_hor = _sky.sky_horizon_color
	_base_sun = sun.light_energy if sun != null else 1.0
	_build_objects()
	_build_hint()
	_build_weather_fx()
	_apply_level(true)


func _exit_tree() -> void:
	SurfaceRegistry.set_wetness(0.0)      # global state: never leak it into the next scene


## Lap levels (for tests and the HUD).
func lap_levels() -> Array[float]:
	return _levels


func object_count() -> int:
	return _objects.size()


func _physics_process(delta: float) -> void:
	if _race == null:
		return
	var new_lap := _leader_stage(delta) if _open else _leader_lap()
	if forced_level >= 0.0:
		new_lap = lap
	if new_lap != lap:
		lap = new_lap
		var new_level := _levels[clampi(lap - 1, 0, _levels.size() - 1)]
		if not is_equal_approx(new_level, level) or lap == 1:
			level = new_level
			_apply_level(false)
		level_changed.emit(level, lap)
	var clock := _race.race_time
	_level_visual = move_toward(_level_visual, level, delta * LEVEL_FADE)
	_variant = TwistRules.variant(_track_id, _level_visual, clock, _seed)
	if _track.has_method(&"set_lamps"):
		_track.set_lamps(_variant["lamps"])
	_update_environment(clock)
	wetness = move_toward(wetness, maxf(TwistRules.wetness(twist_id, level), _variant["wet"]), delta * WET_RATE)
	SurfaceRegistry.set_wetness(wetness)
	_update_weather_fx(clock)
	for o in _objects:
		_update_object(o, clock, delta)
	if _hint_time > 0.0:
		_hint_time -= delta
		_hint.modulate.a = clampf(_hint_time, 0.0, 1.0)
		_hint.visible = _hint_time > 0.0


## Debug: pins the twist level (0 = calm, 1 = full effect).
func force_level(value: float) -> void:
	forced_level = clampf(value, 0.0, 1.0)
	level = forced_level
	_apply_level(false)
	level_changed.emit(level, lap)


## Point-to-point: third of the route the leading kart has reached, never going back. Read from the kart
## positions, which online clients know as well.
func _leader_stage(delta: float) -> int:
	_stage_timer -= delta
	if _stage_timer <= 0.0 and _race.path != null and _race.state == RaceManager.State.RACING:
		_stage_timer = STAGE_CHECK
		var best := 0
		for r in _race.racers:
			best = maxi(best, _race.path.nearest_index(r.kart.global_position))
		_stage = maxi(_stage, 1 + best * STAGES / maxi(1, _race.path.count))
	return mini(_stage, STAGES)


func _leader_lap() -> int:
	var best := 1
	for r in _race.racers:
		best = maxi(best, r.progress.current_lap())
	return mini(best, _laps)


func _apply_level(initial: bool) -> void:
	if _track != null and _track.get(&"shortcut_gate") != null:
		_track.set_shortcut_open(TwistRules.shortcut_open(twist_id, level))
	if _track != null and _track.has_method(&"set_twist_level"):
		_track.set_twist_level(level)
	var text := TwistRules.hint(twist_id, level)
	if not initial and _track != null and _track.get(&"shortcut_gate") != null and not TwistRules.SHORTCUT_HINTS.has(twist_id):
		var gate_key := "TWISTHINT_SHORTCUT_OPEN" if TwistRules.shortcut_open(twist_id, level) else "TWISTHINT_SHORTCUT_CLOSED"
		text = (text + "\n" + tr(gate_key)).strip_edges()
	if text != "" and (not initial or twist_id == &"tides" or twist_id == &"flash_flood"):
		_hint.text = text
		_hint_time = HINT_SECONDS


# --- Objects -------------------------------------------------------------------------------

func _build_objects() -> void:
	var slots: Dictionary = _track.twist_slots() if _track.has_method("twist_slots") else {}
	for spec in TwistRules.placements(twist_id, _seed, _track.half_width, slots):
		var body := AnimatableBody3D.new()
		body.sync_to_physics = true
		body.collision_layer = 1
		body.set_meta(&"surface_id", spec["surface"])
		var visual := _build_visual(spec, body)
		var size: Vector3 = spec["size"]
		var shapes: Array[CollisionShape3D] = []
		if spec.get("hull", false):
			shapes = _hull_shapes(visual)
		if shapes.is_empty():
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = size
			cs.shape = shape
			shapes.append(cs)
		var is_blocker: bool = spec["type"] == &"blocker"
		var sensor: Area3D = null
		if is_blocker:
			# Breakable: karts drive through the blocker (slowed) instead of bouncing off.
			body.collision_layer = 0
			sensor = Area3D.new()
			sensor.name = "Sensor"
			sensor.collision_layer = 0
			sensor.collision_mask = KART_LAYER
			sensor.monitoring = true
			body.add_child(sensor)
			for cs in shapes:
				var sc := CollisionShape3D.new()
				sc.shape = cs.shape
				sc.transform = cs.transform
				sensor.add_child(sc)
			shapes = []
			var sensor_shapes: Array[CollisionShape3D] = []
			for c in sensor.get_children():
				sensor_shapes.append(c as CollisionShape3D)
			shapes = sensor_shapes
		else:
			for cs in shapes:
				body.add_child(cs)
		var sm := PhysicsMaterial.new()
		sm.friction = 0.0
		sm.bounce = 0.1
		body.physics_material_override = sm
		var dir: Vector3
		var base: Vector3
		if spec.has("pos"):
			base = spec["pos"]
			dir = spec["dir"]
		else:
			dir = _track.dir_at(spec["frac"])
			base = _track.point_at(spec["frac"], 0.0)
		var right: Vector3 = dir.cross(Vector3.UP).normalized()
		body.name = "%s_%d" % [spec["type"], _objects.size()]
		# Long axis along the crossing direction for crossers, along the road otherwise.
		var look := right if spec["type"] == &"crosser" else dir
		body.transform = Transform3D(Basis.looking_at(look, Vector3.UP), base)
		_track.add_child(body)
		_objects.append({"spec": spec, "body": body, "shapes": shapes, "base": base, "right": right,
				"look": look, "visual": visual, "prev_lat": 0.0, "sensor": sensor, "inside": {},
				"active": 0.0 if spec["type"] != &"crosser" else 1.0})
		if spec["type"] != &"crosser":
			for cs in shapes:
				cs.disabled = true
			body.visible = false


## Visual of one twist object below `body`: the Astra model of the spec fitted to its footprint
## (updates `spec["size"]` to the collision box that matches the model), water as a rippling plane,
## else a coloured box. Returns the container node.
func _build_visual(spec: Dictionary, body: Node3D) -> Node3D:
	var vis := Node3D.new()
	vis.name = "Visual"
	body.add_child(vis)
	var size: Vector3 = spec["size"]
	var kind: StringName = spec["type"]
	var path := String(spec.get("model", ""))
	if path != "" and ResourceLoader.exists(MODEL_DIR + path):
		var scene := load(MODEL_DIR + path) as PackedScene
		if scene != null:
			var first := scene.instantiate() as Node3D
			var bb := _aabb_of(first)
			if bb.size.x > 0.01 and bb.size.y > 0.01 and bb.size.z > 0.01:
				var c := bb.get_center()
				match kind:
					&"crosser":
						var copies: int = TwistRules.HERD_COPIES.get(path.get_file(), 1)
						var each := size.z / float(copies) * (0.9 if copies > 1 else 1.0)
						var sc := each / bb.size.z
						var nsize := Vector3(maxf(bb.size.x * sc, 1.2), bb.size.y * sc, size.z)
						spec["size"] = nsize
						spec["hull"] = true
						for k in copies:
							var node := first if k == 0 else scene.instantiate() as Node3D
							node.scale = Vector3.ONE * sc
							var zk := (float(k) - float(copies - 1) * 0.5) * size.z / float(copies)
							node.position = Vector3(-c.x * sc, -nsize.y * 0.5 - bb.position.y * sc, zk - c.z * sc)
							vis.add_child(node)
						return vis
					&"blocker":
						var sc := size.y / bb.size.y
						if bb.size.x * sc > size.x * 1.3:
							sc = size.x * 1.3 / bb.size.x
						var tiles := maxi(1, roundi(size.x / (bb.size.x * sc)))
						var nsize := Vector3(float(tiles) * bb.size.x * sc, bb.size.y * sc, maxf(bb.size.z * sc, 0.5))
						spec["size"] = nsize
						spec["hull"] = true
						for k in tiles:
							var node := first if k == 0 else scene.instantiate() as Node3D
							node.scale = Vector3.ONE * sc
							var xk := (float(k) - float(tiles - 1) * 0.5) * bb.size.x * sc
							node.position = Vector3(xk - c.x * sc, -nsize.y * 0.5 - bb.position.y * sc, -c.z * sc)
							vis.add_child(node)
						return vis
					_:
						# patch: stretched over its footprint; flat decals keep their thickness, mounds
						# (dunes, snow drifts) grow with the footprint and get a low collision slab.
						var sx := size.x / bb.size.x
						var sz := size.z / bb.size.z
						var mound := bb.size.y > 0.4
						var sy := minf(clampf(sqrt(sx * sz), 0.5, 2.0), 0.8 / bb.size.y) if mound else 1.0
						var h := bb.size.y * sy if mound else maxf(size.y, 0.06)
						spec["size"] = Vector3(size.x, h, size.z)
						spec["hull"] = mound      # a mound collides as its real shape, decals stay flat slabs
						first.scale = Vector3(sx, sy, sz)
						first.position = Vector3(-c.x * sx, h * 0.5 - bb.end.y * sy, -c.z * sz)
						vis.add_child(first)
						return vis
			first.free()
	if spec["surface"] == &"water" and kind == &"patch":
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(size.x, size.z)
		plane.mesh = pm
		var sm := ShaderMaterial.new()
		sm.shader = load(GlbTrack.WATER_SHADER) as Shader
		plane.material_override = sm
		plane.position.y = size.y * 0.5 + 0.01
		vis.add_child(plane)
		return vis
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = spec["color"]
	mat.roughness = 0.85
	mi.material_override = mat
	vis.add_child(mi)
	return vis


## Convex hulls of every mesh below `root` (in the body's space), so the hitbox is the model's real shape.
static func _hull_shapes(root: Node3D) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var hull := mi.mesh.create_convex_shape(true, true)
		if hull == null:
			continue
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur is Node3D:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
			if cur == root.get_parent():
				break
		var cs := CollisionShape3D.new()
		cs.shape = hull
		cs.transform = xf
		out.append(cs)
	return out


static func _aabb_of(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != root:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var b := xf * mi.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _update_object(o: Dictionary, clock: float, delta: float) -> void:
	var spec: Dictionary = o["spec"]
	var body: AnimatableBody3D = o["body"]
	var size: Vector3 = spec["size"]
	var base: Vector3 = o["base"]
	var right: Vector3 = o["right"]
	var look: Vector3 = o["look"]
	match spec["type"]:
		&"crosser":
			var lat := TwistRules.crosser_lateral(spec["period"], spec["phase"], _track.half_width, clock)
			var vis := o.get("visual") as Node3D
			if vis != null and absf(lat - float(o["prev_lat"])) > 0.0005:
				vis.rotation.y = PI if lat > float(o["prev_lat"]) else 0.0     # model front is +Z: face the way it drives
			o["prev_lat"] = lat
			if vis != null and spec.get("roll", false):
				vis.rotation = Vector3(-lat / maxf(size.y * 0.5, 0.3), 0.0, 0.0)
			# Crossers with a min_level (peat herd: last lap only) are hidden and out of the way below it.
			var on := TwistRules.active(spec, level)
			body.visible = on
			body.global_transform = Transform3D(Basis.looking_at(look, Vector3.UP),
					base + right * lat + Vector3.UP * (size.y * 0.5 if on else -50.0))
		_:
			var want := 1.0 if TwistRules.active(spec, level) and TwistRules.pulse_on(spec, clock) else 0.0
			var a := move_toward(float(o["active"]), want, delta * EASE_SPEED)
			o["active"] = a
			for cs: CollisionShape3D in o["shapes"]:
				cs.set_deferred("disabled", a < 0.99)
			body.visible = a > 0.01
			if o.get("sensor") != null and a >= 0.99:
				_push_through(o, body)
			var lat := TwistRules.patch_lateral(spec, _level_visual) if spec["type"] == &"patch" \
					else float(spec["lateral"])
			var rest := size.y * 0.5 + (RallyTrack.ROAD_Y + 0.01 if spec["type"] == &"patch" else 0.0)
			var y := rest + float(spec["from_y"]) * (1.0 - a)
			body.global_transform = Transform3D(Basis.looking_at(look, Vector3.UP),
					base + right * lat + Vector3.UP * y)


## Karts inside a blocker plough through it: one-off speed loss on entry, then drag down to a floor.
func _push_through(o: Dictionary, body: Node3D) -> void:
	var inside: Dictionary = o["inside"]
	var now := {}
	for b in (o["sensor"] as Area3D).get_overlapping_bodies():
		var kart := b as KartBody
		if kart == null:
			continue
		var id := kart.get_instance_id()
		now[id] = true
		var v := kart.linear_velocity
		var speed := v.length()
		if not inside.has(id):
			EventBus.sfx_requested.emit(&"prop_break", body.global_position)
			var tw := (o["visual"] as Node3D).create_tween()
			tw.tween_property(o["visual"], "scale", Vector3(1.12, 0.85, 1.12), 0.07)
			tw.tween_property(o["visual"], "scale", Vector3.ONE, 0.25)
			if speed > BLOCKER_MIN_SPEED:
				kart.linear_velocity = v * maxf(BLOCKER_ENTRY_KEEP, BLOCKER_MIN_SPEED / speed)
		elif speed > BLOCKER_MIN_SPEED:
			var f := maxf(1.0 - BLOCKER_DRAG * get_physics_process_delta_time(), BLOCKER_MIN_SPEED / speed)
			kart.linear_velocity = v * f
	o["inside"] = now


# --- Weather effects ------------------------------------------------------------------------

func _build_weather_fx() -> void:
	_fx = WeatherFx.new()
	_fx.name = "WeatherFx"
	_fx.follow = follow
	add_child(_fx)
	if _track != null:
		for m in _track.wet_materials():
			_wet_mats.append({"mat": m, "color": m.albedo_color, "roughness": m.roughness})


## Rain, snow, dust and heat haze of the twist; wet ground gets darker and glossy.
func _update_weather_fx(clock: float) -> void:
	if _fx == null:
		return
	if _fx.follow == null:
		_fx.follow = follow
	var fx := TwistRules.weather_fx(twist_id, _level_visual, clock, _seed)
	_fx.set_strengths(maxf(fx["rain"], _variant["rain"]), fx["snow"], fx["dust"], fx["heat"])
	_wet_visual = wetness
	for m in _wet_mats:
		var mat: StandardMaterial3D = m["mat"]
		mat.albedo_color = (m["color"] as Color).darkened(0.3 * _wet_visual)
		mat.roughness = lerpf(m["roughness"], 0.3, _wet_visual)
	if _track != null and "wet_shaders" in _track:
		for sm: ShaderMaterial in _track.wet_shaders:
			sm.set_shader_parameter("wetness", _wet_visual)


# --- Environment ---------------------------------------------------------------------------

func _update_environment(clock: float) -> void:
	if _env == null:
		return
	var e := TwistRules.environment(twist_id, _level_visual, clock, _seed)
	var fog: float = _base_fog + float(e["fog"]) + float(_variant["fog"])
	if follow != null and is_instance_valid(follow) and float(follow.fx.fog) > 0.0:
		fog *= 0.3
	_env.fog_enabled = fog > 0.0
	_env.fog_density = fog
	_env.fog_light_color = _base_fog_color.lerp(e["fog_color"], clampf(float(e["fog"]) * 80.0, 0.0, 1.0))
	if _sun != null:
		_sun.light_energy = _base_sun * float(e["sun_scale"])
	if _sky != null:
		var amount: float = e["tint_amount"]
		_sky.sky_top_color = _base_top.lerp(e["sky_tint"], amount)
		_sky.sky_horizon_color = _base_hor.lerp(e["sky_tint"], amount * 0.7)


func _build_hint() -> void:
	_hint_layer = CanvasLayer.new()
	_hint_layer.layer = 20
	add_child(_hint_layer)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_top = 90.0
	_hint.offset_left = -300.0
	_hint.offset_right = 300.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 28)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.visible = false
	_hint_layer.add_child(_hint)
