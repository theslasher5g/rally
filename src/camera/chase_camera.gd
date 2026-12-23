class_name ChaseCamera
extends Node3D
## Mario-Kart style chase camera: delayed yaw that follows the travel direction in drifts (you see
## the kart's side and the corner exit), speed-dependent FOV and distance with a boost kick, slope
## and corner look-ahead, softened bumps, landing dip, instant rear-view, wall avoidance and shake.
## Add as a sibling of the kart (not a child) and assign `target`.

@export var target: KartBody
@export var distance := 5.2
@export var height := 2.1
@export var look_height := 1.0
@export var yaw_lag := 6.0            # higher = tighter follow
@export var base_fov := 75.0
@export var max_fov_bonus := 14.0
@export var boost_fov_kick := 10.0
@export var max_roll := 0.07          # radians
@export var boost_distance := 0.9     # extra metres behind the kart while boosting
@export var drift_follow := 0.55      # 0 = behind the nose, 1 = behind the travel direction
@export var corner_look := 0.9        # metres the view shifts into the corner

const SLOPE_SHARE := 0.7              # how much of the road's slope the camera takes over
const MAX_HEIGHT_LAG := 0.6
const TELEPORT_DISTANCE := 15.0       # a jump this far within one frame is a teleport: cut

var camera: Camera3D

var _yaw := 0.0
var _fov_bonus := 0.0
var _roll := 0.0
var _distance := 0.0
var _slope := 0.0
var _side := 0.0
var _y := 0.0
var _clear := 1.0            # share of the way to the wanted position that is free of walls
var _dip := 0.0
var _dip_velocity := 0.0
var _last_origin := Vector3.ZERO
var _last_target: KartBody
var _trauma := 0.0
var _hit_punch := 0.0
var _noise_time := 0.0
var _initialized := false


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.far = 600.0
	# Leichte Tiefenunschärfe nur in der Ferne: Berge/Hintergrund wirken weicher und gedämpft.
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = 70.0
	attr.dof_blur_far_transition = 140.0
	attr.dof_blur_amount = 0.06
	camera.attributes = attr
	camera.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
	add_child(camera)
	camera.make_current()
	top_level = true
	EventBus.kart_landed.connect(_on_landed)
	EventBus.kart_hit.connect(_on_hit)
	EventBus.kart_respawned.connect(_on_respawned)
	EventBus.settings_changed.connect(_on_settings_changed)
	_apply_settings()


## Adds screen shake (0..1). Scaled by the user's camera-shake setting.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target != _last_target:
		_change_target()
	var kart_xform := target.get_global_transform_interpolated()
	var origin := kart_xform.origin
	# Heading such that Vector3(-sin(yaw), 0, -cos(yaw)) is the kart's horizontal forward.
	var want_yaw := atan2(kart_xform.basis.z.x, kart_xform.basis.z.z)
	var speed_ratio := clampf(absf(target.forward_speed) / maxf(1.0, target.stats.top_speed), 0.0, 1.3)
	var boosting := target.is_boosting()

	# In a drift the nose points into the corner; staying closer to the travel direction shows where
	# the kart is really going.
	if target.drift.active and target.forward_speed > 5.0:
		var v := target.linear_velocity
		want_yaw = lerp_angle(want_yaw, atan2(-v.x, -v.z), drift_follow)
	var slope_target := 0.0
	if target.grounded_wheels >= 2:
		slope_target = clampf(-kart_xform.basis.z.y, -0.35, 0.35) * SLOPE_SHARE
	var distance_target := distance + 0.4 * speed_ratio + (boost_distance if boosting else 0.0)
	if not _initialized or origin.distance_to(_last_origin) > TELEPORT_DISTANCE:
		_initialized = true
		_yaw = want_yaw
		_slope = slope_target
		_distance = distance_target
		_y = origin.y
		_clear = 1.0
		_side = 0.0
	_last_origin = origin
	_yaw = lerp_angle(_yaw, want_yaw, 1.0 - exp(-yaw_lag * delta))
	_slope = lerpf(_slope, slope_target, 1.0 - exp(-4.0 * delta))
	_distance = lerpf(_distance, distance_target, 1.0 - exp(-4.0 * delta))
	# Small bumps and the drift hop move the kart, not the whole picture.
	_y = clampf(lerpf(_y, origin.y, 1.0 - exp(-14.0 * delta)), origin.y - MAX_HEIGHT_LAG, origin.y + MAX_HEIGHT_LAG)
	origin.y = _y

	# Rear view is a hard cut like in Mario Kart: no swinging around the kart.
	var look_back := target.input.look_back
	var yaw := _yaw + (PI if look_back else 0.0)
	var slope := -_slope if look_back else _slope

	# Position behind the kart; uphill the camera sits lower and looks up, downhill the other way round.
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))        # horizontal forward
	var pivot := origin + Vector3.UP * look_height
	var desired := origin - dir * _distance + Vector3.UP * (height - slope * _distance)
	var cam_pos := _avoid_walls(pivot, desired, delta)

	# Look a little into the corner.
	var side_target := target.drift.direction if target.drift.active else target.effective_steer() * 0.6
	if look_back:
		side_target = 0.0
	_side = lerpf(_side, side_target * clampf(speed_ratio, 0.0, 1.0) * corner_look, 1.0 - exp(-3.5 * delta))
	var right := Vector3(-dir.z, 0.0, dir.x)

	# FOV: wider when fast, extra kick when boosting.
	var fov_target := speed_ratio * max_fov_bonus + (boost_fov_kick if boosting else 0.0)
	_fov_bonus = lerpf(_fov_bonus, fov_target, 1.0 - exp(-(9.0 if boosting else 3.0) * delta))   # snaps open, eases back

	# Roll into corners and drifts.
	var roll_target := -target.effective_steer() * max_roll * clampf(speed_ratio * 1.5, 0.0, 1.0)
	if target.drift.active:
		roll_target += -target.drift.direction * max_roll * 0.6
	_roll = lerpf(_roll, roll_target, 1.0 - exp(-4.0 * delta))

	# Shake (decays quickly; trauma^2 gives a snappy falloff).
	var shake_offset := Vector3.ZERO
	var shake_roll := 0.0
	var shake_scale: float = Settings.get_value("gameplay", "camera_shake")
	if _trauma > 0.0 and shake_scale > 0.0:
		_noise_time += delta * 40.0
		var s := _trauma * _trauma * shake_scale
		shake_offset = Vector3(sin(_noise_time * 1.3), sin(_noise_time * 1.7 + 1.0), 0.0) * 0.25 * s
		shake_roll = sin(_noise_time * 2.1) * 0.05 * s
		_trauma = maxf(0.0, _trauma - delta * 1.8)

	# Landing dip: a quick damped spring.
	var step := minf(delta, 0.03)
	_dip_velocity += (-_dip * 140.0 - _dip_velocity * 15.0) * step
	_dip += _dip_velocity * step

	global_position = cam_pos
	look_at(origin + Vector3.UP * (look_height * 0.9 + slope * 2.0) + dir * 2.0 + right * _side, Vector3.UP)
	shake_offset.y += _dip * shake_scale
	camera.position = shake_offset
	camera.rotation.z = _roll + shake_roll
	_hit_punch = move_toward(_hit_punch, 0.0, delta * 40.0)
	camera.fov = base_fov + _fov_bonus + _hit_punch * shake_scale


## Pulls the camera in front of walls so it never clips through geometry. Pulling in is immediate,
## moving back out is gradual, so posts and gaps do not make the picture pop.
func _avoid_walls(pivot: Vector3, desired: Vector3, delta: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(pivot, desired, 1)
	query.exclude = [target.get_rid()]
	var hit := space.intersect_ray(query)
	var open_share := 1.0
	if not hit.is_empty():
		var reach := maxf(0.01, pivot.distance_to(desired))
		open_share = clampf((pivot.distance_to(hit["position"]) - 0.35) / reach, 0.15, 1.0)
	_clear = open_share if open_share < _clear else move_toward(_clear, open_share, 2.0 * delta)
	return pivot.lerp(desired, _clear)


## New kart to follow (race start, spectating): cut to it and listen to its crashes.
func _change_target() -> void:
	if is_instance_valid(_last_target) and _last_target.bumped.is_connected(_on_bumped):
		_last_target.bumped.disconnect(_on_bumped)
	_last_target = target
	target.bumped.connect(_on_bumped)
	_initialized = false


func _apply_settings() -> void:
	base_fov = Settings.get_value("graphics", "fov")


func _on_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"graphics" and key == &"fov":
		_apply_settings()


func _on_landed(id: int, impact: float) -> void:
	if target and id == target.kart_id:
		add_trauma(clampf(impact * 0.04, 0.05, 0.5))
		_dip_velocity -= clampf(impact * 0.35, 0.5, 4.0)


func _on_hit(id: int, _source: StringName) -> void:
	if target and id == target.kart_id:
		add_trauma(0.7)
		_hit_punch = -6.0   # quick FOV snap on impact


func _on_respawned(id: int) -> void:
	if target and id == target.kart_id:
		_initialized = false


func _on_bumped(strength: float) -> void:
	add_trauma(clampf(strength * 0.035, 0.1, 0.6))
