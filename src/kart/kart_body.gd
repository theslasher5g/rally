class_name KartBody
extends RigidBody3D
## Arcade kart: RigidBody3D with raycast suspension on four wheels, a custom grip model,
## drift / mini-turbo and surface-dependent handling. All tunable numbers live in KartStats
## and SurfaceType resources; the math itself is in KartPhysics (unit-tested).

signal boosted(level: int)
signal hit(source_item_id: StringName)
signal trick_started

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
## Split screen: when set, this kart reads only that device instead of every device.
var local_input: LocalInput = null

## Online client: this kart is placed by NetRace from host snapshots, it runs no driving logic itself.
var net_puppet := false

var input := KartInput.new()
var drift := DriftSystem.new()
var nitro := NitroTank.new()
var trick := TrickSystem.new()
var slipstream := Slipstream.new()
## Race state: when true the kart ignores throttle/brake (countdown, finished karts coast).
var input_locked := false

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
## Optional driver passive (see DriverBonus); null/off = no effect.
var driver: DriverData
var driver_bonuses_on := false
var _stuck_time := 0.0
var _is_stuck := false
var last_attacker_id := -1    # set by whatever is about to call apply_hit (projectile owner)
var tow_target: KartBody = null   # Tow Rope: kart being followed (visual rope)
var shield_time := 0.0   # >0: the next hit is absorbed
var stun_time := 0.0     # >0: spinning out after a hit, no control
var invuln_time := 0.0   # >0: no new hits (during the spin-out and after a respawn)
const HIT_INVULN_EXTRA := 1.0   # protection after the spin ends
const RESPAWN_INVULN := 2.0
var slip_time := 0.0     # >0: oil slick, almost no grip
var stall_time := 0.0    # >0: wheelspin after a bad start, no acceleration
var coins := 0
var mirror_steer := false   # mirror mode: steering input is inverted (the image is flipped by MirrorFx)
var drafting := false
var fx := ItemStatus.new()   # timed item effects (M5)

var _stiffness := 0.0
var _damping := 0.0
var _last_drift_level := 0
var _last_surface_id: StringName = &""
var _last_forward_speed := 0.0
var _pending_landing_speed := 0.0
var _stun_spin := 0.0
var _stun_heading := Vector3.ZERO   # Fahrtrichtung beim Treffer; danach dreht sich der Kart wieder dorthin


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
	# Walls and rails: slide along them instead of sticking (the wheels' grip comes from the suspension, not from contact friction).
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = 0.12
	physics_material_override = pm
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	if get_child_count() == 0 or not _has_collision_shape():
		_add_default_collision()
	_stiffness = KartPhysics.stiffness_for_sag(mass, WHEEL_COUNT, SAG)
	_damping = KartPhysics.damping_for_ratio(_stiffness, mass, WHEEL_COUNT, DAMPING_RATIO)
	spawn_transform = global_transform
	add_to_group(&"karts")


func reset_to_spawn() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = spawn_transform
	boost_time = 0.0
	dirt = 0.0
	stun_time = 0.0
	slip_time = 0.0
	stall_time = 0.0
	airtime = 0.0
	drift.cancel()
	trick.land(0.0)


## Places the kart somewhere else (respawn, grid) and clears all transient state.
func teleport_to(xform: Transform3D) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = xform
	reset_physics_interpolation()
	stun_time = 0.0
	invuln_time = RESPAWN_INVULN
	slip_time = 0.0
	stall_time = 0.0
	boost_time = 0.0
	airtime = 0.0
	drift.cancel()
	trick.land(0.0)


func is_boosting() -> bool:
	return boost_time > 0.0


func grant_boost(seconds: float) -> void:
	boost_time = maxf(boost_time, seconds)


## Shield, Spare Tire and Mud Armor absorb a hit (in that order). True if the hit was absorbed.
func try_absorb_hit() -> bool:
	if invuln_time > 0.0:
		return true   # invulnerable: hit passes without using up a shield
	var pos := global_position + Vector3.UP * 1.5
	if shield_time > 0.0:
		shield_time = 0.0
		EventBus.comic_popup_requested.emit(&"pow", pos)
		return true
	if fx.spare > 0.0:
		fx.spare = 0.0
		fx.grip_bonus = 4.0
		EventBus.comic_popup_requested.emit(&"pow", pos)
		return true
	if fx.armor > 0.0 and fx.armor_hits > 0:
		fx.armor_hits -= 1
		dirt = maxf(0.0, dirt - 0.25)       # every absorbed hit strips dirt
		if fx.armor_hits <= 0:
			fx.armor = 0.0
		EventBus.comic_popup_requested.emit(&"pow", pos)
		return true
	return false


## A weapon hit. A shield absorbs it; otherwise the kart spins out for a moment.
## Returns true if the hit went through.
func apply_hit(source_item_id: StringName, stun_seconds := 1.3) -> bool:
	if try_absorb_hit():
		return false
	start_spin(stun_seconds, randf() < 0.5)
	hit.emit(source_item_id)
	EventBus.kart_hit.emit(kart_id, source_item_id)
	EventBus.kart_hit_by.emit(kart_id, last_attacker_id, source_item_id)
	last_attacker_id = -1
	return true


## Spin-out without the hit rules. Online clients replay the host's hit on their own kart with it.
func start_spin(seconds: float, to_right: bool) -> void:
	stun_time = seconds
	invuln_time = seconds + HIT_INVULN_EXTRA
	_stun_spin = 9.0 if to_right else -9.0
	var h := linear_velocity - global_transform.basis.y * linear_velocity.dot(global_transform.basis.y)
	if h.length() < 3.0 or h.dot(-global_transform.basis.z) < 0.0:
		h = -global_transform.basis.z
	_stun_heading = h.normalized()
	drift.cancel()
	boost_time = 0.0


func is_spin_right() -> bool:
	return _stun_spin > 0.0


## Throttle after race rules (locked, stunned, wheelspin) are applied.
## Cosmetic only: emits EventBus.kart_stuck when full throttle gets nowhere for a while.
func _update_stuck(delta: float) -> void:
	var blocked := grounded_wheels > 0 and effective_throttle() > 0.5 and absf(forward_speed) < 1.0 and stun_time <= 0.0
	_stuck_time = _stuck_time + delta if blocked else 0.0
	var now := _stuck_time > 2.5
	if now != _is_stuck:
		_is_stuck = now
		EventBus.kart_stuck.emit(kart_id, now)


## Wheels spin without grip: gas held on the grid during the countdown, or a failed start.
func is_revving() -> bool:
	return (input_locked and input.throttle > 0.1) or stall_time > 0.0


func effective_throttle() -> float:
	if input_locked or stun_time > 0.0 or stall_time > 0.0:
		return 0.0
	return input.throttle


func effective_brake() -> float:
	if input_locked and not (stun_time > 0.0):
		return 0.0
	return input.brake


func effective_steer() -> float:
	if stun_time > 0.0:
		return 0.0
	return -input.steer if (fx.invert > 0.0) != mirror_steer else input.steer


func _physics_process(delta: float) -> void:
	if net_puppet:
		return
	if use_local_input:
		if local_input != null:
			local_input.poll(input)
		else:
			input.poll_local()
	boost_time = maxf(0.0, boost_time - delta)
	fx.update(delta)
	# Turbo Nitro x3: spend a stored charge when nitro is pressed and no boost is running.
	if fx.nitro_charges > 0 and input.nitro and boost_time <= 0.0 and not input_locked and stun_time <= 0.0:
		fx.nitro_charges -= 1
		grant_boost(2.2)
		EventBus.kart_boosted.emit(kart_id, 3)
	shield_time = maxf(0.0, shield_time - delta)
	stun_time = maxf(0.0, stun_time - delta)
	invuln_time = maxf(0.0, invuln_time - delta)
	slip_time = maxf(0.0, slip_time - delta)
	stall_time = maxf(0.0, stall_time - delta)
	if input_locked or stun_time > 0.0:
		# Drift and nitro are dead while locked or stunned.
		drift.cancel()
	# Drift nitro: burn the tank while the nitro button is held.
	if nitro.update(delta, input.nitro and not input_locked and stun_time <= 0.0):
		grant_boost(0.12)
	# Jump tricks.
	if trick.update(delta, airtime, input.trick):
		trick_started.emit()
		EventBus.kart_trick_performed.emit(kart_id)
	if grounded_wheels > 0:
		dirt = DirtModel.step(dirt, surface.dirt_rate, forward_speed, delta)
	# Drift state machine runs on the physics tick using the speeds from the last integration.
	var earned := 0
	if not input_locked and stun_time <= 0.0:
		earned = drift.update(delta, input.drift, effective_steer() if stun_time <= 0.0 else input.steer, forward_speed, grounded_wheels >= 2)
	if drift.active and grounded_wheels >= 2:
		nitro.add(NitroTank.trickle_gain(drift.level) * delta * stats.drift_boost)
	if drift.level != _last_drift_level:
		_last_drift_level = drift.level
		EventBus.kart_drift_level_changed.emit(kart_id, drift.level)
	if earned > 0:
		# Mini-turbo: short instant boost per level, plus banking into the nitro tank.
		grant_boost(DriftSystem.boost_time_for_level(earned) * 0.6)
		nitro.add(NitroTank.release_gain(earned) * stats.drift_boost)
		EventBus.nitro_charged.emit(kart_id, nitro.fraction(), earned)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_update_stuck(state.step)
	var dt := state.step
	var xform := state.transform
	var up := xform.basis.y
	var space := state.get_space_state()

	# --- Suspension ---
	grounded_wheels = 0
	var normal_sum := Vector3.ZERO
	var surface_acc := {"grip": 0.0, "speed": 0.0, "accel": 0.0, "drag": 0.0, "drift": 0.0, "sink": 0.0}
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
		var s := SurfaceRegistry.from_hit(hit["collider"], hit["position"])
		ground_surface = s
		surface_acc["grip"] += s.grip
		surface_acc["speed"] += s.speed_multiplier
		surface_acc["accel"] += s.acceleration_multiplier
		surface_acc["drag"] += s.drag
		surface_acc["drift"] += s.drift_factor
		surface_acc["sink"] += s.sink_depth

	# --- Surface blend (average of wheels in contact) ---
	var eff_surface := surface
	if grounded_wheels > 0:
		var n := float(grounded_wheels)
		eff_surface.id = ground_surface.id
		eff_surface.grip = surface_acc["grip"] / n * DriverBonus.multiplier(driver, driver_bonuses_on, &"grip", ground_surface.id)
		eff_surface.speed_multiplier = surface_acc["speed"] / n
		eff_surface.acceleration_multiplier = surface_acc["accel"] / n
		eff_surface.drag = surface_acc["drag"] / n
		eff_surface.drift_factor = surface_acc["drift"] / n
		eff_surface.sink_depth = surface_acc["sink"] / n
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
		var trick_boost := trick.land(airtime)
		if airtime > 0.0 and trick_boost > 0.0:
			grant_boost(trick_boost)
			boosted.emit(2)
			EventBus.kart_boosted.emit(kart_id, 2)
		airtime = 0.0
		_pending_landing_speed = 0.0

	var contact_factor := clampf(float(grounded_wheels) / 4.0, 0.0, 1.0)
	if grounded_wheels >= 2:
		# --- Drive ---
		if slip_time > 0.0:
			eff_surface.grip *= 0.25
		if fx.mini > 0.0:
			eff_surface.grip *= 0.6
			eff_surface.speed_multiplier *= 0.75
		if fx.giant > 0.0:
			# Giant wheels: off-road barely matters, but the kart is heavy and turns wide.
			eff_surface.speed_multiplier = maxf(eff_surface.speed_multiplier, 1.0)
			eff_surface.drag = minf(eff_surface.drag, 0.0)
			eff_surface.grip = maxf(eff_surface.grip, 0.9)
		if fx.grip_bonus > 0.0:
			eff_surface.grip *= 1.25
		var a := KartPhysics.longitudinal_accel(forward_speed, effective_throttle(), effective_brake(),
			stats, eff_surface, is_boosting(), dirt)
		if stun_time > 0.0:
			a -= forward_speed * 2.2   # spinning out scrubs speed
		state.apply_central_force(fwd * a * mass * contact_factor)

		# --- Lateral grip (normal: removes sideways velocity; drift: holds a fixed slip angle) ---
		var lat_target := 0.0
		var rate: float
		if drift.active:
			lat_target = KartPhysics.drift_target_lateral(drift.direction, effective_steer(), forward_speed)
			rate = KartPhysics.drift_hold_rate(stats, eff_surface)
		else:
			rate = KartPhysics.lateral_grip_rate(stats, eff_surface, false, input.handbrake)
			# Stable exit: grip returns smoothly so the kart snaps straight without a wobble.
			if drift.exit_time < KartPhysics.DRIFT_EXIT_TIME:
				rate *= lerpf(0.25, 1.0, drift.exit_time / KartPhysics.DRIFT_EXIT_TIME)
		var removal := 1.0 - exp(-rate * dt)
		state.apply_central_impulse(-right * (lateral_speed - lat_target) * mass * removal * contact_factor)
		# Drift start hop (Mario-Kart style little jump).
		if drift.just_started:
			state.apply_central_impulse(ground_normal * mass * KartPhysics.DRIFT_HOP_SPEED)
			state.angular_velocity += ground_normal * -drift.direction * 1.2

		# --- Steering (yaw rate control around the ground normal) ---
		var steer := effective_steer()
		if drift.active:
			steer = KartPhysics.drift_steer(drift.direction, steer)
		var target_yaw := KartPhysics.yaw_rate(steer, forward_speed, stats, eff_surface) * (0.7 if fx.giant > 0.0 else 1.0)
		if not drift.active and drift.exit_time < KartPhysics.DRIFT_EXIT_TIME and stun_time <= 0.0:
			target_yaw += KartPhysics.drift_exit_yaw(lateral_speed, forward_speed, drift.exit_time / KartPhysics.DRIFT_EXIT_TIME)
		if stun_time > 0.0:
			if stun_time > 0.4:
				target_yaw = _stun_spin * clampf((stun_time - 0.4) / 0.4, 0.0, 1.0)
			else:
				# Hit-Animation vorbei: direkt zurück in die ursprüngliche Fahrtrichtung drehen.
				var f := -xform.basis.z
				f = (f - ground_normal * f.dot(ground_normal)).normalized()
				var err := f.signed_angle_to(_stun_heading, ground_normal)
				target_yaw = clampf(err * 14.0, -12.0, 12.0)
		var w := state.angular_velocity
		var current_yaw := w.dot(ground_normal)
		w += ground_normal * (target_yaw - current_yaw) * clampf(12.0 * dt, 0.0, 1.0)
		state.angular_velocity = w
		_apply_rumble(eff_surface)
	else:
		# Airborne: mild damping, no steering authority.
		state.angular_velocity = state.angular_velocity * (1.0 - clampf(1.5 * dt, 0.0, 1.0))
	# Never roll over: pull the kart back upright (to the ground normal, or world up in the air).
	var u := state.transform.basis.y
	var target_up := ground_normal if grounded_wheels >= 2 else Vector3.UP
	if u.y < 0.15:
		var yaw_f := -state.transform.basis.z
		yaw_f.y = 0.0
		yaw_f = yaw_f.normalized() if yaw_f.length() > 0.01 else Vector3.FORWARD
		var t := state.transform
		t.basis = Basis.looking_at(yaw_f, Vector3.UP)
		state.transform = t
		state.angular_velocity = Vector3.ZERO
	elif grounded_wheels < 2 or u.y < 0.5:
		state.angular_velocity += u.cross(target_up) * (6.0 if grounded_wheels < 2 else 14.0) * dt * 8.0
	_last_forward_speed = forward_speed


func _apply_rumble(s: SurfaceType) -> void:
	if not Settings.get_value("gameplay", "vibration") or s.rumble_strength <= 0.0 or not use_local_input:
		return
	if Engine.get_physics_frames() % 6 == 0:
		var speed_scale := clampf(absf(forward_speed) / 30.0, 0.0, 1.0)
		var pad := 0 if local_input == null else local_input.device
		if pad < 0:
			return
		Input.start_joy_vibration(pad, s.rumble_strength * 0.5 * speed_scale, s.rumble_strength * speed_scale, 0.12)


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
