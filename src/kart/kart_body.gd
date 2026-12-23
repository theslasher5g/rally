class_name KartBody
extends RigidBody3D
## Arcade kart: RigidBody3D with raycast suspension on four wheels, a custom grip model,
## drift / mini-turbo and surface-dependent handling. All tunable numbers live in KartStats
## and SurfaceType resources; the math itself is in KartPhysics (unit-tested).

signal boosted(level: int)
signal hit(source_item_id: StringName)
signal trick_started
## Crash into a wall or another kart; strength = impact speed in m/s.
signal bumped(strength: float)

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
var pace_scale := 1.0       # share of the normal top speed (bots: difficulty and catch-up, set by RaceManager)
var fx := ItemStatus.new()   # timed item effects (M5)

var _stiffness := 0.0
var _damping := 0.0
var _last_drift_level := 0
var _last_surface_id: StringName = &""
var _pending_landing_speed := 0.0
const STEER_RATE := 9.0          # 1/s: how fast the wheels follow the (often digital) steering input
const BUMP_COOLDOWN := 0.35
const BUMP_LOOSE_TIME := 0.25    # s of reduced grip after a bump, so the push is felt
const WALL_CRASH_SPEED := 9.0    # m/s into a wall: ends a drift
const BUMP_STOP := 0.3           # m of compression after which the springs get much stiffer
const BOOST_KICK_COOLDOWN := 1.0
var _steer := 0.0                # smoothed steering
var _hop_time := 0.0
var _bump_cooldown := 0.0
var _loose_time := 0.0
var _boost_kick_cooldown := 0.0
var _was_boosting := false
var _drift_button := false
var _last_velocity := Vector3.ZERO   # velocity before the last physics step (impact speed)
var _wall_yaw := 0.0             # yaw rate that turns the nose along a touched wall


func _init() -> void:
	# Only karts (and everything attached to them) are interpolated between physics ticks, see Settings.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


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
	max_contacts_reported = 6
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
	reset_physics_interpolation()
	dirt = 0.0
	stun_time = 0.0
	_clear_motion_state()


## Places the kart somewhere else (respawn, grid) and clears all transient state.
func teleport_to(xform: Transform3D) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = xform
	reset_physics_interpolation()
	stun_time = 0.0
	invuln_time = RESPAWN_INVULN
	_clear_motion_state()


## Forgets everything that belongs to the motion before a teleport (a respawn after a fall must not
## count as a hard landing).
func _clear_motion_state() -> void:
	slip_time = 0.0
	stall_time = 0.0
	boost_time = 0.0
	airtime = 0.0
	forward_speed = 0.0
	lateral_speed = 0.0
	drift.cancel()
	trick.land(0.0)
	_pending_landing_speed = 0.0
	_steer = 0.0
	_hop_time = 0.0
	_loose_time = 0.0
	_wall_yaw = 0.0
	_was_boosting = false
	_last_velocity = Vector3.ZERO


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
	start_spin(stun_seconds)
	hit.emit(source_item_id)
	EventBus.kart_hit.emit(kart_id, source_item_id)
	EventBus.kart_hit_by.emit(kart_id, last_attacker_id, source_item_id)
	last_attacker_id = -1
	return true


## Spin-out without the hit rules. Online clients replay the host's hit on their own kart with it.
func start_spin(seconds: float) -> void:
	stun_time = seconds
	invuln_time = seconds + HIT_INVULN_EXTRA
	drift.cancel()
	boost_time = 0.0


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
	if freeze or net_puppet:
		return   # network puppets, replay and eliminated karts: their state is written from outside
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
	# Like in Mario Kart the drift button works too: one press does the trick and lands into a drift.
	var drift_pressed := input.drift and not _drift_button
	_drift_button = input.drift
	if trick.update(delta, airtime, input.trick or drift_pressed):
		trick_started.emit()
		EventBus.kart_trick_performed.emit(kart_id)
	if grounded_wheels > 0:
		dirt = DirtModel.step(dirt, surface.dirt_rate, forward_speed, delta)
	# Drift state machine runs on the physics tick using the speeds from the last integration.
	var earned := 0
	if not input_locked and stun_time <= 0.0:
		earned = drift.update(delta, input.drift, effective_steer(), forward_speed, grounded_wheels >= 2)
	if drift.active and grounded_wheels >= 2:
		nitro.add(NitroTank.trickle_gain(drift.level) * delta * stats.drift_boost)
	if drift.level != _last_drift_level:
		_last_drift_level = drift.level
		EventBus.kart_drift_level_changed.emit(kart_id, drift.level)
	if earned > 0:
		# Mini-turbo: short instant boost per level, plus banking into the nitro tank.
		grant_boost(DriftSystem.boost_time_for_level(earned) * 0.75 * lerpf(1.0, stats.drift_boost, 0.5))
		nitro.add(NitroTank.release_gain(earned) * stats.drift_boost)
		EventBus.nitro_charged.emit(kart_id, nitro.fraction(), earned)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	if not freeze:
		_update_stuck(dt)
	_hop_time = maxf(0.0, _hop_time - dt)
	_bump_cooldown = maxf(0.0, _bump_cooldown - dt)
	_loose_time = maxf(0.0, _loose_time - dt)
	_boost_kick_cooldown = maxf(0.0, _boost_kick_cooldown - dt)
	_steer = move_toward(_steer, effective_steer(), STEER_RATE * dt)
	# During the first half of the hop the springs let go, otherwise their damping swallows it.
	var spring_scale := 0.0 if _hop_time > KartPhysics.DRIFT_HOP_TIME * 0.55 else 1.0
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
		if hit.is_empty() or (hit["normal"] as Vector3).dot(up) < 0.3:   # nothing there, or a wall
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
		# Stiffer at the end of the travel (no bottoming out), more damping on rebound (no pogo after landings).
		var damping := _damping if compression_speed > 0.0 else _damping * 1.4
		var force_mag := KartPhysics.suspension_force(compression + maxf(0.0, compression - BUMP_STOP) * 4.0,
			compression_speed, _stiffness, damping)
		state.apply_force(normal * force_mag * spring_scale, mount_world - xform.origin)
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
		if eff_surface.speed_multiplier < 1.0:
			# Off-road vehicles lose less on slow ground, road cars more.
			var rough := KartPhysics.off_road_factor(stats)
			eff_surface.speed_multiplier = 1.0 - (1.0 - eff_surface.speed_multiplier) * rough
			eff_surface.acceleration_multiplier = 1.0 - (1.0 - eff_surface.acceleration_multiplier) * rough
			eff_surface.drag *= rough
		eff_surface.dirt_color = ground_surface.dirt_color
		eff_surface.dirt_rate = ground_surface.dirt_rate
		eff_surface.tire_track_decal = ground_surface.tire_track_decal
		eff_surface.rumble_strength = ground_surface.rumble_strength
		if eff_surface.id != _last_surface_id:
			_last_surface_id = eff_surface.id
			EventBus.kart_surface_changed.emit(kart_id, eff_surface.id)

	if freeze:
		return   # speeds and landings of puppets come from outside

	# --- Velocity decomposition on the ground plane ---
	var ground_normal := (normal_sum / maxf(1.0, float(grounded_wheels))).normalized() if grounded_wheels > 0 else up
	var fwd := (-xform.basis.z - ground_normal * (-xform.basis.z).dot(ground_normal)).normalized()
	var right := fwd.cross(ground_normal).normalized()
	var vel := state.linear_velocity
	forward_speed = vel.dot(fwd)
	lateral_speed = vel.dot(right)
	_handle_contacts(state, fwd)

	# --- Landing detection ---
	if grounded_wheels == 0:
		airtime += dt
		_pending_landing_speed = maxf(_pending_landing_speed, -vel.y)
	else:
		if airtime > 0.25:
			EventBus.kart_landed.emit(kart_id, _pending_landing_speed)
			_pulse(clampf(_pending_landing_speed * 0.05, 0.1, 0.8), 0.15)
			# Plant the kart: keep the yaw, drop most of the tumbling.
			var yaw_part := ground_normal * state.angular_velocity.dot(ground_normal)
			state.angular_velocity = yaw_part + (state.angular_velocity - yaw_part) * 0.35
		var trick_boost := trick.land(airtime)
		if airtime > 0.0 and trick_boost > 0.0:
			grant_boost(trick_boost)
			boosted.emit(2)
			EventBus.kart_boosted.emit(kart_id, 2)
		airtime = 0.0
		_pending_landing_speed = 0.0

	if _hop_time > 0.0:
		state.apply_central_force(Vector3.DOWN * mass * KartPhysics.DRIFT_HOP_GRAVITY)
	elif grounded_wheels >= 3:
		var ratio := clampf(absf(forward_speed) / maxf(1.0, stats.top_speed), 0.0, 1.0)
		state.apply_central_force(-ground_normal * mass * KartPhysics.DOWNFORCE * ratio * ratio)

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
		var surface_speed := eff_surface.speed_multiplier
		eff_surface.speed_multiplier = surface_speed * pace_scale
		# While sliding sideways the engine sees the real speed, not just the part along the nose
		# (otherwise a wide drift would keep accelerating far beyond top speed).
		var planar := Vector2(lateral_speed, forward_speed)
		var drive_speed := planar.length() if drift.active and forward_speed > 0.0 else forward_speed
		var a := KartPhysics.longitudinal_accel(drive_speed, effective_throttle(), effective_brake(),
			stats, eff_surface, is_boosting(), dirt)
		eff_surface.speed_multiplier = surface_speed
		if stun_time > 0.0:
			a -= forward_speed * 2.2   # spinning out scrubs speed
		state.apply_central_force(fwd * a * mass * contact_factor)
		# Boost start: an instant shove on top of the higher acceleration.
		if is_boosting() and not _was_boosting and _boost_kick_cooldown <= 0.0 and stun_time <= 0.0:
			_boost_kick_cooldown = BOOST_KICK_COOLDOWN
			var room := KartPhysics.top_speed(stats, eff_surface, true, dirt) - drive_speed
			state.apply_central_impulse(fwd * mass * clampf(room, 0.0, KartPhysics.BOOST_KICK))

		# --- Lateral grip (normal: removes sideways velocity; drift: holds a fixed slip angle) ---
		var rate: float
		var slip := 0.0
		var exiting := not drift.active and drift.exit_time < KartPhysics.DRIFT_EXIT_TIME
		if drift.active:
			slip = KartPhysics.drift_slip_angle(drift.direction, _steer)
			rate = KartPhysics.drift_hold_rate(stats, eff_surface)
		else:
			rate = KartPhysics.lateral_grip_rate(stats, eff_surface, false, input.handbrake)
			# Stable exit: grip returns smoothly so the kart snaps straight without a wobble.
			if exiting:
				rate *= lerpf(0.25, 1.0, drift.exit_time / KartPhysics.DRIFT_EXIT_TIME)
		if _loose_time > 0.0:
			rate *= 0.3
		var removal := (1.0 - exp(-rate * dt)) * contact_factor
		if (drift.active or exiting) and forward_speed > 1.0:
			var turned := KartPhysics.turn_velocity(planar, slip, removal) - planar
			state.apply_central_impulse((right * turned.x + fwd * turned.y) * mass)
		else:
			state.apply_central_impulse(-right * lateral_speed * mass * removal)
		# Drift button: Mario-Kart style little hop; the drift itself kicks the nose into the turn.
		if drift.hopped:
			_hop_time = KartPhysics.DRIFT_HOP_TIME
			state.apply_central_impulse(ground_normal * mass * KartPhysics.DRIFT_HOP_SPEED)
		if drift.just_started:
			state.angular_velocity += ground_normal * -drift.direction * KartPhysics.DRIFT_START_YAW

		# --- Steering (yaw rate control around the ground normal) ---
		var steer := _steer
		if drift.active:
			steer = KartPhysics.drift_steer(drift.direction, steer)
		var target_yaw := KartPhysics.yaw_rate(steer, forward_speed, stats, eff_surface) * (0.7 if fx.giant > 0.0 else 1.0)
		if exiting and stun_time <= 0.0:
			target_yaw += KartPhysics.drift_exit_yaw(lateral_speed, forward_speed, drift.exit_time / KartPhysics.DRIFT_EXIT_TIME)
		if stun_time > 0.0:
			# Only the model spins (KartVisual). The body keeps its heading, so the camera stays calm,
			# the kart drives on in its old direction and network clients predict the same path.
			target_yaw = 0.0
		target_yaw += _wall_yaw
		var w := state.angular_velocity
		var current_yaw := w.dot(ground_normal)
		w += ground_normal * (target_yaw - current_yaw) * clampf(12.0 * dt, 0.0, 1.0)
		state.angular_velocity = w
		_apply_rumble(eff_surface)
	else:
		# Airborne: damped tumbling and a bit of yaw control to line up the landing.
		var air_yaw := state.angular_velocity.dot(up)
		var tumble := state.angular_velocity - up * air_yaw
		var air_steer := KartPhysics.drift_steer(drift.direction, _steer) if drift.active else _steer
		var air_target := KartPhysics.yaw_rate(air_steer, forward_speed, stats, surface) * 0.6 if stun_time <= 0.0 else 0.0
		air_yaw += (air_target - air_yaw) * clampf(6.0 * dt, 0.0, 1.0)
		state.angular_velocity = up * air_yaw + tumble * (1.0 - clampf(4.0 * dt, 0.0, 1.0))
	_was_boosting = is_boosting()
	_wall_yaw = 0.0
	# Never roll over: pull the kart back upright (to the ground normal, or world up in the air).
	var u := state.transform.basis.y
	var target_up := ground_normal
	if grounded_wheels < 2:
		# In the air the nose follows the flight path a little (up after take-off, down before landing).
		target_up = Vector3.UP
		var flat := Vector3(vel.x, 0.0, vel.z)
		if forward_speed > 8.0 and flat.length() > 8.0:
			var pitch := clampf(atan2(vel.y, flat.length()), -0.5, 0.5) * 0.6
			target_up = Vector3.UP.rotated(flat.normalized().cross(Vector3.UP), pitch)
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
	_last_velocity = state.linear_velocity


## Walls: glancing hits slide along and turn the nose parallel, head-on hits bounce back.
## Karts: a clear shove away from each other, heavier karts push harder.
func _handle_contacts(state: PhysicsDirectBodyState3D, fwd: Vector3) -> void:
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		if n.dot(state.transform.origin - state.get_contact_local_position(i)) < 0.0:
			n = -n                      # always pointing from the obstacle to this kart
		if absf(n.y) > 0.6:
			continue
		n.y = 0.0
		n = n.normalized()
		var other := state.get_contact_collider_object(i) as KartBody
		if other != null:
			if _bump_cooldown > 0.0:
				continue
			var closing := maxf(0.0, -(_last_velocity - other.linear_velocity).dot(n))
			var share := 2.0 * other.mass / (mass + other.mass)
			state.linear_velocity += n * clampf(1.5 + closing * 0.4, 1.5, 5.0) * share
			_loose_time = BUMP_LOOSE_TIME
			_on_bump(closing)
			continue
		var into := -_last_velocity.dot(n)
		var along := fwd - n * fwd.dot(n)
		if fwd.dot(n) < -0.02 and forward_speed > 2.0 and along.length() > 0.5:
			_wall_yaw = clampf(fwd.signed_angle_to(along.normalized() + n * 0.06, Vector3.UP) * 9.0, -3.5, 3.5)
		if into > 4.0 and _bump_cooldown <= 0.0:
			if along.length() < 0.6:
				state.linear_velocity += n * minf(into * 0.2, 5.0)
			if into > WALL_CRASH_SPEED:
				drift.cancel()
			_on_bump(into)


func _on_bump(strength: float) -> void:
	_bump_cooldown = BUMP_COOLDOWN
	if strength < 2.0:
		return
	bumped.emit(strength)
	EventBus.sfx_requested.emit(&"bump", global_position)
	_pulse(clampf(strength * 0.06, 0.15, 1.0), 0.2)


## Short gamepad kick for the local player.
func _pulse(strength: float, seconds: float) -> void:
	if not use_local_input or not Settings.get_value("gameplay", "vibration"):
		return
	var pad := 0 if local_input == null else local_input.device
	if pad >= 0:
		Input.start_joy_vibration(pad, strength * 0.5, strength, seconds)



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
