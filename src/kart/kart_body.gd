class_name KartBody
extends RigidBody3D
## Arcade kart: RigidBody3D with raycast suspension on four wheels, a custom grip model,
## drift / mini-turbo and surface-dependent handling. All tunable numbers live in KartStats
## and SurfaceType resources; the math itself is in KartPhysics (unit-tested).

signal boosted(level: int)

const WHEEL_COUNT := 4
const WHEEL_RADIUS := 0.27
const MOUNT_Y := 0.35
const REST_LENGTH := 0.45
const SAG := 0.12
const DAMPING_RATIO := 0.55
const GROUND_MASK := 1
## Local wheel mount points: FL, FR, RL, RR (-Z is forward).
const WHEEL_MOUNTS: Array[Vector3] = [
	Vector3(-0.55, MOUNT_Y, -0.61), Vector3(0.55, MOUNT_Y, -0.61),
	Vector3(-0.55, MOUNT_Y, 0.61), Vector3(0.55, MOUNT_Y, 0.61),
]
const BASE_MASS := 150.0

@export var kart_id: int = 0
@export var stats: KartStats
## If true the kart polls the local InputMap each physics frame.
@export var use_local_input: bool = true

var input := KartInput.new()
var drift := DriftSystem.new()

# --- Read-only state for camera, visuals, HUD and audio ---
var forward_speed := 0.0
var lateral_speed := 0.0
var grounded_wheels := 0
var wheel_contact: Array[bool] = [false, false, false, false]
var wheel_spring_length: Array[float] = [REST_LENGTH, REST_LENGTH, REST_LENGTH, REST_LENGTH]
var surface: SurfaceType
var boost_time := 0.0
var dirt := 0.0          # 0..1, accumulated dirt (rendered by the cel shader, see KartFx)
var airtime := 0.0
var spawn_transform := Transform3D.IDENTITY

var _stiffness := 0.0
var _damping := 0.0
var _last_drift_level := 0
var _last_surface_id: StringName = &""
var _last_forward_speed := 0.0
var _pending_landing_speed := 0.0


func _ready() -> void:
	if stats == null:
		stats = KartStats.new()
	# Working copy that is overwritten each physics tick with the blended ground properties.
	surface = SurfaceRegistry.get_surface(SurfaceRegistry.DEFAULT_ID).duplicate()
	mass = BASE_MASS * stats.mass
	collision_layer = 2
	collision_mask = 1 | 2
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.15, 0)
	angular_damp = 3.0
	linear_damp = 0.0
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	if get_child_count() == 0 or not _has_collision_shape():
		_add_default_collision()
	_stiffness = KartPhysics.stiffness_for_sag(mass, WHEEL_COUNT, SAG)
	_damping = KartPhysics.damping_for_ratio(_stiffness, mass, WHEEL_COUNT, DAMPING_RATIO)
	spawn_transform = global_transform


func reset_to_spawn() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = spawn_transform
	boost_time = 0.0
	dirt = 0.0
	drift.cancel()


func is_boosting() -> bool:
	return boost_time > 0.0


func grant_boost(seconds: float) -> void:
	boost_time = maxf(boost_time, seconds)


func _physics_process(delta: float) -> void:
	if use_local_input:
		input.poll_local()
	boost_time = maxf(0.0, boost_time - delta)
	if grounded_wheels > 0:
		dirt = DirtModel.step(dirt, surface.dirt_rate, forward_speed, delta)
	# Drift state machine runs on the physics tick using the speeds from the last integration.
	var earned := drift.update(delta, input.drift, input.steer, forward_speed, grounded_wheels >= 2)
	if drift.level != _last_drift_level:
		_last_drift_level = drift.level
		EventBus.kart_drift_level_changed.emit(kart_id, drift.level)
	if earned > 0:
		grant_boost(DriftSystem.boost_time_for_level(earned))
		boosted.emit(earned)
		EventBus.kart_boosted.emit(kart_id, earned)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	var xform := state.transform
	var up := xform.basis.y
	var space := state.get_space_state()

	# --- Suspension ---
	grounded_wheels = 0
	var normal_sum := Vector3.ZERO
	var surface_acc := {"grip": 0.0, "speed": 0.0, "accel": 0.0, "drag": 0.0, "drift": 0.0}
	var ground_surface: SurfaceType = null
	var ray_len := REST_LENGTH + WHEEL_RADIUS
	for i in WHEEL_COUNT:
		var mount_world := xform * WHEEL_MOUNTS[i]
		var params := PhysicsRayQueryParameters3D.create(mount_world, mount_world - up * ray_len, GROUND_MASK)
		params.exclude = [get_rid()]
		var hit := space.intersect_ray(params)
		if hit.is_empty():
			wheel_contact[i] = false
			wheel_spring_length[i] = lerpf(wheel_spring_length[i], REST_LENGTH, 10.0 * dt)
			continue
		wheel_contact[i] = true
		grounded_wheels += 1
		var dist: float = (hit["position"] - mount_world).length()
		var spring_len := clampf(dist - WHEEL_RADIUS, 0.0, REST_LENGTH)
		var compression := REST_LENGTH - spring_len
		var point_vel := state.get_velocity_at_local_position(mount_world - xform.origin)
		var normal: Vector3 = hit["normal"]
		var compression_speed := -point_vel.dot(normal)
		var force_mag := KartPhysics.suspension_force(compression, compression_speed, _stiffness, _damping)
		state.apply_force(normal * force_mag, mount_world - xform.origin)
		wheel_spring_length[i] = spring_len
		normal_sum += normal
		var s := SurfaceRegistry.from_collider(hit["collider"])
		ground_surface = s
		surface_acc["grip"] += s.grip
		surface_acc["speed"] += s.speed_multiplier
		surface_acc["accel"] += s.acceleration_multiplier
		surface_acc["drag"] += s.drag
		surface_acc["drift"] += s.drift_factor

	# --- Surface blend (average of wheels in contact) ---
	var eff_surface := surface
	if grounded_wheels > 0:
		var n := float(grounded_wheels)
		eff_surface.id = ground_surface.id
		eff_surface.grip = surface_acc["grip"] / n
		eff_surface.speed_multiplier = surface_acc["speed"] / n
		eff_surface.acceleration_multiplier = surface_acc["accel"] / n
		eff_surface.drag = surface_acc["drag"] / n
		eff_surface.drift_factor = surface_acc["drift"] / n
		eff_surface.dirt_color = ground_surface.dirt_color
		eff_surface.dirt_rate = ground_surface.dirt_rate
		eff_surface.tire_track_decal = ground_surface.tire_track_decal
		eff_surface.rumble_strength = ground_surface.rumble_strength
		if eff_surface.id != _last_surface_id:
			_last_surface_id = eff_surface.id
			EventBus.kart_surface_changed.emit(kart_id, eff_surface.id)

	# --- Velocity decomposition on the ground plane ---
	var ground_normal := (normal_sum / maxf(1.0, float(grounded_wheels))).normalized() if grounded_wheels > 0 else up
	var fwd := (-xform.basis.z - ground_normal * (-xform.basis.z).dot(ground_normal)).normalized()
	var right := fwd.cross(ground_normal).normalized()
	var vel := state.linear_velocity
	forward_speed = vel.dot(fwd)
	lateral_speed = vel.dot(right)

	# --- Landing detection ---
	if grounded_wheels == 0:
		airtime += dt
		_pending_landing_speed = maxf(_pending_landing_speed, -vel.y)
	else:
		if airtime > 0.25:
			EventBus.kart_landed.emit(kart_id, _pending_landing_speed)
		airtime = 0.0
		_pending_landing_speed = 0.0

	var contact_factor := clampf(float(grounded_wheels) / 4.0, 0.0, 1.0)
	if grounded_wheels >= 2:
		# --- Drive ---
		var a := KartPhysics.longitudinal_accel(forward_speed, input.throttle, input.brake,
			stats, eff_surface, is_boosting(), dirt)
		state.apply_central_force(fwd * a * mass * contact_factor)

		# --- Lateral grip (grip removes sideways velocity; drift lets it slide) ---
		var rate := KartPhysics.lateral_grip_rate(stats, eff_surface, drift.active, input.handbrake)
		var removal := 1.0 - exp(-rate * dt)
		state.apply_central_impulse(-right * lateral_speed * mass * removal * contact_factor)

		# --- Steering (yaw rate control around the ground normal) ---
		var steer := input.steer
		if drift.active:
			steer = KartPhysics.drift_steer(drift.direction, input.steer)
		var target_yaw := KartPhysics.yaw_rate(steer, forward_speed, stats, eff_surface)
		var w := state.angular_velocity
		var current_yaw := w.dot(ground_normal)
		w += ground_normal * (target_yaw - current_yaw) * clampf(12.0 * dt, 0.0, 1.0)
		state.angular_velocity = w
		_apply_rumble(eff_surface)
	else:
		# Airborne: mild damping, no steering authority.
		state.angular_velocity = state.angular_velocity * (1.0 - clampf(1.5 * dt, 0.0, 1.0))
	_last_forward_speed = forward_speed


func _apply_rumble(s: SurfaceType) -> void:
	if not Settings.get_value("gameplay", "vibration") or s.rumble_strength <= 0.0 or not use_local_input:
		return
	if Engine.get_physics_frames() % 6 == 0:
		var speed_scale := clampf(absf(forward_speed) / 30.0, 0.0, 1.0)
		Input.start_joy_vibration(0, s.rumble_strength * 0.5 * speed_scale, s.rumble_strength * speed_scale, 0.12)


func _has_collision_shape() -> bool:
	for c in get_children():
		if c is CollisionShape3D:
			return true
	return false


func _add_default_collision() -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.15, 0.5, 2.0)
	cs.shape = box
	cs.position = Vector3(0, 0.55, 0)
	add_child(cs)
