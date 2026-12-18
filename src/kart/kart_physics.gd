class_name KartPhysics
extends RefCounted
## Pure, stateless driving math (no scene access). Keeping this separate from the
## RigidBody makes it unit-testable and reusable for client prediction in M4.

const REVERSE_SPEED_FRACTION := 0.35
const BRAKE_DECEL := 32.0           # m/s^2
const ROLLING_DRAG := 0.05          # 1/s
const SURFACE_DRAG_SCALE := 0.12    # 1/s per unit of SurfaceType.drag
const BASE_GRIP_RATE := 9.0         # 1/s lateral velocity removal at grip 1.0
const DRIFT_GRIP_FACTOR := 0.35
## While drifting the kart is held at a slip angle (nose points into the turn, velocity points
## along the outer arc). Counter-steer widens the angle slightly, steering in reduces it.
const DRIFT_SLIP_MIN := 0.3     # rad
const DRIFT_SLIP_MAX := 0.78     # rad
const DRIFT_HOLD_RATE := 3.6     # 1/s: how firmly the slip angle is held (x grip)
const DRIFT_EXIT_TIME := 0.35    # s: grip blends back to normal after a drift
const DRIFT_HOP_SPEED := 2.6     # m/s upward kick when the drift starts
const HANDBRAKE_GRIP_FACTOR := 0.2
const BOOST_TOP_SPEED_MULT := 1.3
const BOOST_ACCEL_MULT := 2.2
const DIRT_SPEED_PENALTY := 0.08    # max top-speed loss at fully dirty kart


## Maximum forward speed in m/s for the given stats/surface/boost/dirt state.
static func top_speed(stats: KartStats, surface: SurfaceType, boosting: bool, dirt: float = 0.0) -> float:
	var v := stats.top_speed * surface.speed_multiplier
	v *= 1.0 - DIRT_SPEED_PENALTY * clampf(dirt, 0.0, 1.0)
	if boosting:
		v = maxf(v, stats.top_speed * BOOST_TOP_SPEED_MULT)
	return v


## Longitudinal acceleration (m/s^2, signed along the kart's forward axis).
static func longitudinal_accel(forward_speed: float, throttle: float, brake: float,
		stats: KartStats, surface: SurfaceType, boosting: bool, dirt: float = 0.0) -> float:
	var top := top_speed(stats, surface, boosting, dirt)
	var accel := stats.accel_value() * surface.acceleration_multiplier
	if boosting:
		accel *= BOOST_ACCEL_MULT
	var a := 0.0
	if throttle > 0.0:
		if forward_speed < -0.5:
			a += BRAKE_DECEL * throttle      # throttle while rolling backwards = brake
		else:
			a += accel * throttle * clampf(1.0 - forward_speed / top, 0.0, 1.0)
	if brake > 0.0:
		if forward_speed > 0.5:
			a -= BRAKE_DECEL * brake
		else:
			var rev_top := top * REVERSE_SPEED_FRACTION
			a -= accel * 0.6 * brake * clampf(1.0 + forward_speed / rev_top, 0.0, 1.0)
	# Rolling + surface drag (mud brakes, sand slows).
	a -= (ROLLING_DRAG + surface.drag * SURFACE_DRAG_SCALE) * forward_speed
	# Hard cap when above top speed without boost (e.g. after boost ends).
	if forward_speed > top and throttle > 0.0:
		a -= (forward_speed - top) * 2.0
	return a


## Rate (1/s) at which lateral velocity is removed. Lower = more sliding.
static func lateral_grip_rate(stats: KartStats, surface: SurfaceType, drifting: bool, handbrake: bool) -> float:
	var rate := BASE_GRIP_RATE * stats.grip * surface.grip * float(stats.surface_grip.get(surface.id, 1.0))
	if drifting:
		rate *= DRIFT_GRIP_FACTOR
	if handbrake:
		rate *= HANDBRAKE_GRIP_FACTOR
	return rate / maxf(0.25, surface.drift_factor if (drifting or handbrake) else 1.0)


## Target yaw rate in rad/s. Steering needs speed, is inverted in reverse and weaker on slippery ground.
static func yaw_rate(steer: float, forward_speed: float, stats: KartStats, surface: SurfaceType) -> float:
	var speed_ratio := clampf(absf(forward_speed) / maxf(1.0, stats.top_speed), 0.0, 1.0)
	var max_rate := stats.handling * lerpf(2.3, 1.15, speed_ratio)
	var authority := clampf(absf(forward_speed) / 3.0, 0.0, 1.0)
	var surface_authority := lerpf(0.45, 1.0, clampf(surface.grip, 0.0, 1.0))
	var direction := 1.0 if forward_speed >= -0.5 else -1.0
	# Positive steer input = turn right = negative yaw rotation around +Y.
	return -steer * max_rate * authority * surface_authority * direction


## Mario-Kart style drift steering: the input only widens/tightens the arc around the drift direction.
## Counter-steering (against the drift direction) stays in the drift and widens the arc clearly,
## steering into it tightens the arc; neutral keeps a medium arc.
const DRIFT_ARC_WIDE := 0.2
const DRIFT_ARC_NEUTRAL := 1.0
const DRIFT_ARC_TIGHT := 1.7


static func drift_steer(drift_dir: float, steer_input: float) -> float:
	var s := clampf(steer_input * drift_dir, -1.0, 1.0)
	var factor := lerpf(DRIFT_ARC_NEUTRAL, DRIFT_ARC_TIGHT, s) if s >= 0.0 else lerpf(DRIFT_ARC_NEUTRAL, DRIFT_ARC_WIDE, -s)
	return drift_dir * factor


## Spring + damper force magnitude for one wheel.
static func suspension_force(compression: float, compression_velocity: float, stiffness: float, damping: float) -> float:
	return maxf(0.0, stiffness * compression + damping * compression_velocity)


## Spring stiffness so that `sag` meters of compression carry one wheel's share of the weight.
static func stiffness_for_sag(mass: float, wheels: int, sag: float, gravity: float = 9.8) -> float:
	return mass * gravity / float(wheels) / maxf(0.01, sag)


## Damping at `ratio` of critical damping for a single wheel's share of the mass.
static func damping_for_ratio(stiffness: float, mass: float, wheels: int, ratio: float) -> float:
	return ratio * 2.0 * sqrt(stiffness * mass / float(wheels))


## Target lateral speed (m/s along the kart's right axis) that holds the drift slip angle.
## Drifting right (dir +1) means the nose points right of the velocity, so velocity has a
## negative right-component. steer_input in -1..1 (positive = into the drift).
static func drift_target_lateral(drift_dir: float, steer_input: float, forward_speed: float) -> float:
	var into := clampf(steer_input * drift_dir, -1.0, 1.0)
	var slip := lerpf(DRIFT_SLIP_MIN, DRIFT_SLIP_MAX, (1.0 - into) * 0.5)
	return -drift_dir * absf(forward_speed) * tan(slip)


## Lateral grip rate while drifting (holds the slip angle rather than letting the kart skate).
static func drift_hold_rate(stats: KartStats, surface: SurfaceType) -> float:
	return DRIFT_HOLD_RATE * stats.grip * clampf(surface.grip, 0.3, 1.0) / maxf(0.5, surface.drift_factor)


## Yaw rate (rad/s) that swings the nose back onto the travel direction right after a drift ends,
## so an early release keeps the path instead of curling further into the old drift direction.
static func drift_exit_yaw(lateral_speed: float, forward_speed: float, exit_t: float) -> float:
	var slip := clampf(lateral_speed / maxf(2.0, absf(forward_speed)), -1.0, 1.0)
	return -slip * 5.0 * (1.0 - clampf(exit_t, 0.0, 1.0))
