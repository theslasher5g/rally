class_name KartAudio
extends Node3D
## Per-kart continuous sounds: engine (idle + rev layers crossfaded by simulated rpm), the
## surface rolling loop and the drift squeal. Attached as a child of a KartBody. 3D players
## with Doppler so passing karts whoosh by.

const MAX_DISTANCE := 70.0
const UNIT_SIZE := 9.0
const SURFACE_FADE_RATE := 14.0

var kart: KartBody
var rpm := AudioMath.IDLE_RPM

var _idle: AudioStreamPlayer3D
var _rev: AudioStreamPlayer3D
var _surface: AudioStreamPlayer3D
var _drift: AudioStreamPlayer3D
var _boost: AudioStreamPlayer3D
var _boost_vol := 0.0
var _surface_id: StringName = &""
var _screech_cooldown := 0.0
var _surface_target: StringName = &""
var _surface_vol := 0.0
var _drift_vol := 0.0
var _local := false
var _was_touching := false
var _scrape: AudioStreamPlayer3D
var _scrape_vol := 0.0
var _speed_before := 0.0
## Other karts sit behind the player's own engine in the mix.
const OTHER_ENGINE_DB := -7.0
const OTHER_TIRES_DB := -5.0
const BUMP_COOLDOWN := 0.35
var _bump_cooldown := 0.0


func _ready() -> void:
	if kart == null:
		kart = get_parent() as KartBody
	_idle = _make_player(&"engine_idle", "Engine")
	_rev = _make_player(&"engine_rev", "Engine")
	_boost = _make_player(&"engine_boost_loop", "Engine")
	_surface = _make_player(&"asphalt_loop", "SFX")
	_drift = _make_player(&"drift_loop", "SFX")
	_local = kart != null and AudioManager.is_local(kart.kart_id)
	if _local:
		_scrape = _make_player(&"wall_scrape", "SFX")
	_surface_target = &"asphalt_loop"
	EventBus.kart_surface_changed.connect(_on_surface_changed)
	if kart != null and kart.surface != null:
		_surface_target = AudioMath.surface_loop_name(kart.surface)


func _make_player(sfx_name: StringName, bus: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = AudioManager.get_sfx(sfx_name)
	p.bus = bus
	p.max_distance = MAX_DISTANCE
	p.unit_size = UNIT_SIZE
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


## Thump on impact and a scraping loop while the own kart rubs along a wall or another kart.
func _update_contacts(delta: float) -> void:
	_bump_cooldown = maxf(0.0, _bump_cooldown - delta)
	var speed := kart.linear_velocity.length()
	var walls := 0
	for body in kart.get_colliding_bodies():
		if body is KartBody or body is StaticBody3D or body is AnimatableBody3D:
			walls += 1
	var touching := walls > 0 and kart.stun_time <= 0.0
	var lost := _speed_before - speed
	if touching and not _was_touching and _bump_cooldown <= 0.0 and lost > 1.5:
		_bump_cooldown = BUMP_COOLDOWN
		AudioManager.play_sfx(&"bump", "SFX", null, randf_range(0.92, 1.08),
				linear_to_db(clampf(lost / 12.0, 0.25, 1.0)))
	_was_touching = touching
	_speed_before = speed
	var wanted := clampf((speed - 5.0) / 20.0, 0.0, 0.7) if touching and kart.grounded_wheels >= 2 else 0.0
	_scrape_vol = lerpf(_scrape_vol, wanted, AudioMath.smooth_factor(9.0, delta))
	_scrape.volume_db = AudioMath.to_db(_scrape_vol) if _scrape_vol > 0.01 else -80.0


func _process(delta: float) -> void:
	if kart == null or not is_instance_valid(kart):
		return
	var top := kart.stats.top_speed if kart.stats != null else 38.0
	var grounded := kart.grounded_wheels
	var throttle := clampf(kart.input.throttle, 0.0, 1.0)
	if (kart.input_locked and not kart.is_revving()) or kart.stun_time > 0.0:   # revving on the grid is audible
		throttle = 0.0
	var target := AudioMath.engine_rpm(kart.forward_speed, top, throttle)
	if grounded < 2:
		target = lerpf(target, 1.0, 0.5) if throttle > 0.0 else AudioMath.IDLE_RPM   # revving in the air
	rpm = lerpf(rpm, target, AudioMath.smooth_factor(AudioMath.RPM_SMOOTH, delta))
	var mix := AudioMath.engine_mix(rpm)
	var pitch := AudioMath.engine_pitch(rpm, kart.is_boosting())
	_idle.pitch_scale = pitch
	_rev.pitch_scale = pitch
	var engine_db := 0.0 if _local else OTHER_ENGINE_DB
	_idle.volume_db = AudioMath.to_db(mix.x) + engine_db
	_rev.volume_db = AudioMath.to_db(mix.y) + engine_db
	if _scrape != null:
		_update_contacts(delta)

	_boost_vol = lerpf(_boost_vol, 1.0 if kart.is_boosting() else 0.0, AudioMath.smooth_factor(10.0, delta))
	_boost.volume_db = AudioMath.to_db(_boost_vol) + engine_db if _boost_vol > 0.01 else -80.0
	_boost.pitch_scale = pitch
	_screech_cooldown = maxf(0.0, _screech_cooldown - delta)
	if _screech_cooldown <= 0.0 and grounded >= 2 and kart.input.brake > 0.6 and kart.forward_speed > 16.0:
		_screech_cooldown = 1.2
		AudioManager.play_sfx(&"tire_screech", "SFX", kart.global_position, randf_range(0.95, 1.08), -6.0)
	_update_surface(kart.forward_speed, top, grounded, delta)
	var drift_target := AudioMath.drift_volume(kart.drift.active, kart.lateral_speed, grounded)
	_drift_vol = lerpf(_drift_vol, drift_target, AudioMath.smooth_factor(12.0, delta))
	_drift.volume_db = AudioMath.to_db(_drift_vol) + (-2.0 if _local else OTHER_TIRES_DB)
	_drift.pitch_scale = 0.9 + 0.3 * clampf(absf(kart.forward_speed) / top, 0.0, 1.0)


func _update_surface(speed: float, top: float, grounded: int, delta: float) -> void:
	var wanted := AudioMath.surface_volume(speed, top, grounded)
	var current_name := _stream_name(_surface)
	if current_name != _surface_target:
		# Fade the old loop out, swap, then fade the new one in.
		_surface_vol = lerpf(_surface_vol, 0.0, AudioMath.smooth_factor(SURFACE_FADE_RATE, delta))
		if _surface_vol < 0.03:
			_surface.stream = AudioManager.get_sfx(_surface_target)
			_surface.set_meta(&"sfx_name", _surface_target)
			_surface.play()
	else:
		_surface_vol = lerpf(_surface_vol, wanted, AudioMath.smooth_factor(SURFACE_FADE_RATE, delta))
	_surface.volume_db = AudioMath.to_db(_surface_vol) + (0.0 if _local else OTHER_TIRES_DB)
	_surface.pitch_scale = 0.8 + 0.5 * clampf(absf(speed) / top, 0.0, 1.0)


func _stream_name(p: AudioStreamPlayer3D) -> StringName:
	return p.get_meta(&"sfx_name", &"asphalt_loop")


func _on_surface_changed(kart_id: int, surface_id: StringName) -> void:
	if kart == null or kart_id != kart.kart_id:
		return
	var s := SurfaceRegistry.get_surface(surface_id)
	_surface_target = AudioMath.surface_loop_name(s)
	var enter: StringName = AudioMath.SURFACE_ENTER_SFX.get(surface_id, &"")
	var leave: StringName = AudioMath.SURFACE_EXIT_SFX.get(_surface_id, &"")
	_surface_id = surface_id
	if absf(kart.forward_speed) > 4.0:
		if leave != &"" and leave != enter:
			AudioManager.play_sfx(leave, "SFX", kart.global_position)
		if enter != &"":
			AudioManager.play_sfx(enter, "SFX", kart.global_position)
