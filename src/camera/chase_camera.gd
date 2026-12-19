class_name ChaseCamera
extends Node3D
## Mario-Kart style chase camera: delayed yaw for a sense of weight, speed-dependent FOV
## with a boost kick, roll into corners/drifts, rear-view, wall collision avoidance and shake.
## Add as a sibling of the kart (not a child) and assign `target`.

@export var target: KartBody
@export var distance := 5.2
@export var height := 2.1
@export var look_height := 1.0
@export var yaw_lag := 5.0            # higher = tighter follow
@export var base_fov := 75.0
@export var max_fov_bonus := 14.0
@export var boost_fov_kick := 10.0
@export var max_roll := 0.07          # radians

var camera: Camera3D

var _yaw := 0.0
var _fov_bonus := 0.0
var _roll := 0.0
var _look_back_blend := 0.0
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
	EventBus.settings_changed.connect(_on_settings_changed)
	_apply_settings()


## Adds screen shake (0..1). Scaled by the user's camera-shake setting.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var kart_xform := target.global_transform
	# Heading such that Vector3(-sin(yaw), 0, -cos(yaw)) is the kart's horizontal forward.
	var kart_yaw := atan2(kart_xform.basis.z.x, kart_xform.basis.z.z)

	# While drifting, look slightly into the drift direction so the exit of the corner stays visible.
	var drift_offset := 0.0
	if target.drift.active:
		drift_offset = target.drift.direction * 0.25
	if not _initialized:
		_yaw = kart_yaw
		_initialized = true
	var follow := 1.0 - exp(-yaw_lag * delta)
	_yaw = lerp_angle(_yaw, kart_yaw + drift_offset, follow)

	_look_back_blend = move_toward(_look_back_blend, 1.0 if target.input.look_back else 0.0, delta * 6.0)
	var yaw := _yaw + PI * _look_back_blend

	# Position behind the kart.
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))        # horizontal forward
	var pivot := kart_xform.origin + Vector3.UP * look_height
	var desired := kart_xform.origin - dir * distance + Vector3.UP * height
	var cam_pos := _avoid_walls(pivot, desired)

	# FOV: wider when fast, extra kick when boosting.
	var speed_ratio := clampf(absf(target.forward_speed) / maxf(1.0, target.stats.top_speed), 0.0, 1.3)
	var fov_target := speed_ratio * max_fov_bonus + (boost_fov_kick if target.is_boosting() else 0.0)
	_fov_bonus = lerpf(_fov_bonus, fov_target, clampf(5.0 * delta, 0.0, 1.0))

	# Roll into corners and drifts.
	var roll_target := -target.input.steer * max_roll * clampf(speed_ratio * 1.5, 0.0, 1.0)
	if target.drift.active:
		roll_target += -target.drift.direction * max_roll * 0.6
	_roll = lerpf(_roll, roll_target, clampf(4.0 * delta, 0.0, 1.0))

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

	global_position = cam_pos
	look_at(kart_xform.origin + Vector3.UP * look_height * 0.9 + dir * 2.0, Vector3.UP)
	camera.position = shake_offset
	camera.rotation.z = _roll + shake_roll
	_hit_punch = move_toward(_hit_punch, 0.0, delta * 40.0)
	camera.fov = base_fov + _fov_bonus + _hit_punch * shake_scale


## Pulls the camera in front of walls so it never clips through geometry.
func _avoid_walls(pivot: Vector3, desired: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(pivot, desired, 1)
	query.exclude = [target.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return desired
	return hit["position"] + hit["normal"] * 0.3


func _apply_settings() -> void:
	base_fov = Settings.get_value("graphics", "fov")


func _on_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"graphics" and key == &"fov":
		_apply_settings()


func _on_landed(id: int, impact: float) -> void:
	if target and id == target.kart_id:
		add_trauma(clampf(impact * 0.06, 0.1, 0.6))


func _on_hit(id: int, _source: StringName) -> void:
	if target and id == target.kart_id:
		add_trauma(0.7)
		_hit_punch = -6.0   # quick FOV snap on impact
