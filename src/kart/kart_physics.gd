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
const DRIFT_SLIP_MAX := 0.62     # rad
const DRIFT_HOLD_RATE := 3.6     # 1/s: how firmly the slip angle is held (x grip)
const DRIFT_EXIT_TIME := 0.35    # s: grip blends back to normal after a drift
const DRIFT_HOP_SPEED := 3.4     # m/s upward kick when the drift button is pressed
const DRIFT_HOP_GRAVITY := 16.0  # m/s^2 extra pull during the hop: short and crisp, not floaty
const DRIFT_HOP_TIME := 0.28     # s
const DRIFT_START_YAW := 1.8     # rad/s nose kick into the drift
const DOWNFORCE := 5.0           # m/s^2 at top speed: keeps the wheels down over crests
## Exponent of the acceleration curve: higher = strong pull for longer, late fade near top speed.
const ACCEL_CURVE := 1.5
## Boost punches through rough ground: minimum acceleration share and remaining surface drag.
const BOOST_MIN_SURFACE_ACCEL := 0.85
const BOOST_SURFACE_DRAG := 0.35
const BOOST_KICK := 4.0          # m/s added at once when a boost starts
## How strongly KartStats.off_road_resistance (0.5 = neutral) scales the off-road penalty.
const OFF_ROAD_INFLUENCE := 0.8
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
	var surface_accel := surface.acceleration_multiplier
	var surface_drag := surface.drag
	if boosting:
		surface_accel = maxf(surface_accel, BOOST_MIN_SURFACE_ACCEL) * BOOST_ACCEL_MULT
		surface_drag *= BOOST_SURFACE_DRAG
	var accel := stats.accel_value() * surface_accel
	var a := 0.0
	if throttle > 0.0:
		if forward_speed < -0.5:
			a += BRAKE_DECEL * throttle      # throttle while rolling backwards = brake
		else:
			a += accel * throttle * (1.0 - pow(clampf(forward_speed / top, 0.0, 1.0), ACCEL_CURVE))
	if brake > 0.0:
		if forward_speed > 0.5:
			a -= BRAKE_DECEL * brake
		else:
			var rev_top := top * REVERSE_SPEED_FRACTION
			a -= accel * 0.6 * brake * clampf(1.0 + forward_speed / rev_top, 0.0, 1.0)
	# Rolling + surface drag (mud brakes, sand slows).
	a -= (ROLLING_DRAG + surface_drag * SURFACE_DRAG_SCALE) * forward_speed
	# Above top speed (boost ended, slow ground): bleed off gently on the road, firmly off-road.
	if forward_speed > top and throttle > 0.0:
		a -= (forward_speed - top) * (2.0 if surface.speed_multiplier < 0.9 else 0.9)
	return a


## Share (~0.6..1.4) of the off-road penalty this vehicle feels; 1.0 at the neutral resistance 0.5.
static func off_road_factor(stats: KartStats) -> float:
	return 1.0 - (stats.off_road_resistance - 0.5) * OFF_ROAD_INFLUENCE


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
	var max_rate := stats.handling * lerpf(1.9, 0.8, speed_ratio)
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


## Signed angle (rad) between the nose and the velocity that a drift holds. Drifting right (dir +1)
## means the nose points right of the velocity, so the velocity sits at a negative (left) angle.
## steer_input in -1..1 (positive = right): steering in reduces the angle, counter-steering widens it.
static func drift_slip_angle(drift_dir: float, steer_input: float) -> float:
	var into := clampf(steer_input * drift_dir, -1.0, 1.0)
	return -drift_dir * lerpf(DRIFT_SLIP_MIN, DRIFT_SLIP_MAX, (1.0 - into) * 0.5)


## Turns the planar velocity (x = right, y = forward) towards `slip` (rad off the nose) by `share`
## (0..1) without changing its length: drifting neither adds nor scrubs speed.
static func turn_velocity(planar: Vector2, slip: float, share: float) -> Vector2:
	var angle := atan2(planar.x, planar.y)
	var next := angle + wrapf(slip - angle, -PI, PI) * clampf(share, 0.0, 1.0)
	return Vector2(sin(next), cos(next)) * planar.length()


## Lateral grip rate while drifting (holds the slip angle rather than letting the kart skate).
static func drift_hold_rate(stats: KartStats, surface: SurfaceType) -> float:
	return DRIFT_HOLD_RATE * stats.grip * float(stats.surface_grip.get(surface.id, 1.0)) * clampf(surface.grip, 0.3, 1.0) / maxf(0.5, surface.drift_factor)


## Yaw rate (rad/s) that swings the nose back onto the travel direction right after a drift ends,
## so an early release keeps the path instead of curling further into the old drift direction.
static func drift_exit_yaw(lateral_speed: float, forward_speed: float, exit_t: float) -> float:
	var slip := clampf(lateral_speed / maxf(2.0, absf(forward_speed)), -1.0, 1.0)
	return -slip * 5.0 * (1.0 - clampf(exit_t, 0.0, 1.0))
