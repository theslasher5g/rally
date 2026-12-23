class_name KartFx
extends Node3D
## Per-kart effects driver: dirt accumulation on the cel material, surface spray at the rear
## wheels, drift sparks, boost flame and tire tracks. Reads state from KartBody each frame.

const SPRAY_MIN_SPEED := 3.0
const REAR_WHEELS: Array[int] = [2, 3]

var kart: KartBody
var is_local := false
## Cel materials of this kart (uniform `dirt_amount`, `dirt_color`, `dirt_mask` are driven here).
var materials: Array[ShaderMaterial] = []

var tracks: TireTracks
var ripples: WaterRipples
var _sprays: Array[WheelFx] = []
var _sparks: Array[WheelFx] = []
var _clods: Array[WheelFx] = []        # one per wheel: rear = thrown back, front = thrown out sideways
var _burst := 0.0                       # > 0 after driving into mud / water: full-power splash
var _flame: WheelFx
var _spark_light: OmniLight3D       # coloured glow on the ground / kart while drift sparks fly
var _spark_level := 0
var _spark_flash := 0.0               # extra light kick when a drift level is reached
var _dirt_color := Color(0.35, 0.22, 0.12)
var _mask_key := ""
var _shown_dirt := 0.0
var _dirt_wet := 0.0                    # 1 = fresh mud, dries matt within MUD_DRY_TIME
var _paint_wet := 0.0                   # 1 = dripping wet from a ford or rain
var _land_puff := 0.0                   # > 0 right after a hard landing: dust burst at the wheels
var _boost_t := 0.0

const MUD_DRY_TIME := 14.0
const PAINT_DRY_TIME := 7.0
const HARD_SURFACES: Array[StringName] = [&"asphalt", &"cobblestone", &"curb", &"rock", &"wood", &"rails"]
const LAND_PUFF_IMPACT := 4.0
const BOOST_GLOW := Color(1.0, 0.55, 0.2)


func _ready() -> void:
	if kart == null:
		kart = get_parent().get_parent() as KartBody
	var density := (1.0 if is_local else 0.55) * (1.0 if GraphicsFx.quality() >= 2 else 0.6)
	for i in REAR_WHEELS:
		var m := KartBody.WHEEL_MOUNTS[i]
		var spray := WheelFx.create(WheelFx.Kind.SPRAY, density)
		spray.position = Vector3(m.x, 0.15, m.z + 0.2)
		add_child(spray)
		_sprays.append(spray)
		var sparks := WheelFx.create(WheelFx.Kind.SPARKS, density)
		sparks.position = Vector3(m.x, 0.12, m.z + 0.25)
		add_child(sparks)
		_sparks.append(sparks)
	for i in KartBody.WHEEL_MOUNTS.size():
		var cm := KartBody.WHEEL_MOUNTS[i]
		var clod := WheelFx.create(WheelFx.Kind.CLODS, density)
		clod.side = 0.0 if REAR_WHEELS.has(i) else signf(cm.x)
		clod.position = Vector3(cm.x, 0.15, cm.z + (0.2 if REAR_WHEELS.has(i) else -0.1))
		add_child(clod)
		_clods.append(clod)
	EventBus.kart_surface_changed.connect(_on_surface_changed)
	EventBus.kart_landed.connect(_on_landed)
	EventBus.kart_hit.connect(_on_hit)
	_flame = WheelFx.create(WheelFx.Kind.FLAME)
	_flame.position = Vector3(0.0, 0.45, 1.0)
	add_child(_flame)
	_spark_light = OmniLight3D.new()
	_spark_light.position = Vector3(0.0, 0.25, 0.9)
	_spark_light.omni_range = 4.5
	_spark_light.light_energy = 0.0
	_spark_light.shadow_enabled = false
	_spark_light.visible = false
	add_child(_spark_light)
	Headlights.attach(self, is_local)
	tracks = TireTracks.new()
	tracks.name = "TireTracks"
	tracks.capacity = 160 if is_local else 36
	add_child(tracks)
	ripples = WaterRipples.new()
	ripples.name = "WaterRipples"
	add_child(ripples)


func _on_surface_changed(kart_id: int, surface_id: StringName) -> void:
	if kart != null and kart_id == kart.kart_id and (surface_id == &"mud" or surface_id == &"water") \
			and absf(kart.forward_speed) > 6.0:
		_burst = 0.45
		if surface_id == &"water" and ripples != null and kart.grounded_wheels > 0:
			ripples.splash(kart.global_position, kart.global_transform.basis.y)


func _on_landed(kart_id: int, impact: float) -> void:
	if kart != null and kart_id == kart.kart_id and impact >= LAND_PUFF_IMPACT:
		_land_puff = 0.22


func _on_hit(kart_id: int, source: StringName) -> void:
	if kart != null and kart_id == kart.kart_id:
		ImpactFx.spawn(self, kart.global_position + Vector3.UP * 0.9, ComicVfx.hit_word(source))


func _process(delta: float) -> void:
	if kart == null:
		return
	_burst = maxf(0.0, _burst - delta)
	_land_puff = maxf(0.0, _land_puff - delta)
	_update_dirt_visual(delta)
	_update_particles()
	_update_tracks()


func _update_dirt_visual(delta: float) -> void:
	var s := kart.surface
	# The dirt colour follows the surface the kart is currently dirtying itself on.
	if s.dirt_rate > 0.0 and kart.grounded_wheels > 0:
		_dirt_color = _dirt_color.lerp(s.dirt_color, clampf(2.0 * delta, 0.0, 1.0))
		var key := DirtModel.mask_key_for_surface(s.id)
		if key != _mask_key:
			_mask_key = key
			var mask := AssetLoader.load_texture_or(AssetLoader.dirt_mask_path(key),
				func() -> Texture2D: return PlaceholderTextures.noise_mask())
			for m in materials:
				m.set_shader_parameter("dirt_mask", mask)
	# The first mud patch should already be visible, so the look rises faster than the dirt value.
	_shown_dirt = lerpf(_shown_dirt, pow(clampf(kart.dirt, 0.0, 1.0), 0.6), clampf(6.0 * delta, 0.0, 1.0))
	var grounded := kart.grounded_wheels > 0
	var raining := SurfaceRegistry.wetness() > 0.5
	if grounded and (s.id == &"mud" or s.id == &"clay"):
		_dirt_wet = move_toward(_dirt_wet, 1.0, 2.0 * delta)
	elif not raining:
		_dirt_wet = move_toward(_dirt_wet, 0.0, delta / MUD_DRY_TIME)
	if raining or (grounded and s.id == &"water"):
		_paint_wet = move_toward(_paint_wet, 1.0, 1.5 * delta)
	else:
		_paint_wet = move_toward(_paint_wet, 0.0, delta / PAINT_DRY_TIME)
	for m in materials:
		m.set_shader_parameter("dirt_amount", _shown_dirt)
		m.set_shader_parameter("dirt_wet", _dirt_wet)
		m.set_shader_parameter("paint_wet", _paint_wet)
		m.set_shader_parameter("dirt_color", _dirt_color)


func _surface_sprays(s: SurfaceType) -> bool:
	if s.id == &"grass":
		return absf(kart.forward_speed) > 12.0
	return absf(s.dirt_rate) > 0.05


func _update_particles() -> void:
	var s := kart.surface
	var speed := absf(kart.forward_speed)
	var intensity := clampf(speed / 22.0, 0.15, 1.0)
	for k in _sprays.size():
		var wheel := REAR_WHEELS[k]
		var revving := kart.is_revving() and kart.wheel_contact[wheel]
		var rolling := kart.wheel_contact[wheel] and speed > SPRAY_MIN_SPEED and _surface_sprays(s)
		var sliding := kart.wheel_contact[wheel] and kart.drift.active and speed > SPRAY_MIN_SPEED
		var landing := _land_puff > 0.0
		# Spinning or sliding tyres on a hard surface throw grey smoke instead of dirt.
		var look: StringName = s.id if _surface_sprays(s) or s.id == &"ice" else (&"dust" if landing else &"smoke")
		_sprays[k].apply_surface(look)
		_sprays[k].set_state(rolling or sliding or revving or landing,
				WheelFx.tint_for(look, s.dirt_color if look == s.id else Color(0.7, 0.6, 0.45), Headlights.level),
				1.0 if revving or landing or sliding else intensity)
	var chunky := s.id == &"mud" or s.id == &"water"
	var clod_power := 1.0 if _burst > 0.0 else intensity
	for k in _clods.size():
		var on_c := chunky and kart.wheel_contact[k] and speed > SPRAY_MIN_SPEED
		_clods[k].apply_surface(s.id)
		_clods[k].set_state(on_c, s.dirt_color, clod_power)
	var spark_color := DriftSystem.spark_color(kart.drift.level)
	var sparking := kart.drift.active and kart.drift.level > 0
	var lvl := kart.drift.level if sparking else 0
	if lvl > _spark_level:
		_spark_flash = 1.0
	_spark_level = lvl
	_spark_flash = maxf(0.0, _spark_flash - get_process_delta_time() * 5.0)
	for sp in _sparks:
		sp.set_state(sparking, spark_color, 1.0)
	var glow := (0.8 + 0.6 * float(maxi(lvl, 1) - 1) + 3.0 * _spark_flash) if sparking else 0.0
	var boosting := kart.is_boosting()
	if boosting and not sparking:
		# Flickering fire light on the road and the rear of the kart.
		_boost_t += get_process_delta_time()
		glow = 2.4 + 0.7 * sin(_boost_t * 47.0) + 0.5 * sin(_boost_t * 31.0)
		spark_color = BOOST_GLOW
	_spark_light.visible = glow > 0.01
	_spark_light.light_energy = glow
	_spark_light.light_color = spark_color
	_flame.set_state(boosting, Color.WHITE, 1.0)


func _update_tracks() -> void:
	var xf := kart.global_transform
	var up := xf.basis.y
	var heading := -xf.basis.z
	var decal := kart.surface.tire_track_decal
	if decal == &"" and HARD_SURFACES.has(kart.surface.id) and (kart.drift.active or kart.is_revving()):
		decal = &"skid_mark"
	var in_water := kart.surface.id == &"water"
	var speed := absf(kart.forward_speed)
	for i in KartBody.WHEEL_MOUNTS.size():
		var mount := xf * KartBody.WHEEL_MOUNTS[i]
		var ground := mount - up * (kart.wheel_spring_length[i] + KartBody.WHEEL_RADIUS)
		if REAR_WHEELS.has(i):
			tracks.update_wheel(i, ground, up, heading, decal, kart.wheel_contact[i], kart.surface.dirt_color)
		ripples.update_wheel(i, ground, up, in_water, kart.wheel_contact[i], speed)
