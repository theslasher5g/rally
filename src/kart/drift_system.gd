class_name DriftSystem
extends RefCounted
## Mario-Kart style drift: hold drift while steering to charge up to 3 mini-turbo levels
## (blue / orange / purple). Releasing the drift button grants a boost matching the level.

const MIN_SPEED := 8.0
const MIN_STEER := 0.15   # low threshold: a light stick tilt is enough to start (hop-drift)
## Charge time (seconds) needed to reach level 1, 2, 3.
const LEVEL_TIMES: Array[float] = [0.8, 1.7, 2.7]
## Boost duration (seconds) for level 0..3.
const BOOST_TIMES: Array[float] = [0.0, 0.7, 1.1, 1.6]
const COLORS: Array[Color] = [Color.WHITE, Color(0.2, 0.5, 1.0), Color(1.0, 0.6, 0.1), Color(0.7, 0.2, 1.0)]

var active := false
var direction := 0.0     # -1 left, +1 right (sign of steering when drift started)
var charge := 0.0
var level := 0
## True for exactly one tick after a drift started (kart_body kicks the nose into the turn).
var just_started := false
## True for one tick after a fresh press of the drift button on the ground (little hop). Steering
## while the button is still held then slides into the drift without a second hop.
var hopped := false
## Seconds since the drift ended (grip is blended back in over this time for a stable exit).
var exit_time := 99.0

var _was_pressed := false


## Advances the drift state. Returns the boost level earned this tick (0 = none).
func update(delta: float, drift_pressed: bool, steer: float, forward_speed: float, grounded: bool) -> int:
	var earned := 0
	just_started = false
	hopped = false
	exit_time += delta
	var just_pressed := drift_pressed and not _was_pressed
	_was_pressed = drift_pressed

	if not active:
		hopped = just_pressed and grounded and forward_speed > MIN_SPEED
		if drift_pressed and grounded and forward_speed > MIN_SPEED and absf(steer) > MIN_STEER:
			active = true
			direction = signf(steer)
			charge = 0.0
			level = 0
			just_started = true
		return 0

	if not drift_pressed or forward_speed < MIN_SPEED * 0.5:
		earned = level
		_reset()
		return earned

	if grounded:
		# Steering into the drift direction charges faster, against it slower.
		var alignment := clampf(steer * direction, -1.0, 1.0)
		charge += delta * lerpf(0.6, 1.4, (alignment + 1.0) * 0.5)
		level = level_for_charge(charge)
	return 0


func cancel() -> void:
	just_started = false
	hopped = false
	_reset()


static func level_for_charge(c: float) -> int:
	var lvl := 0
	for i in LEVEL_TIMES.size():
		if c >= LEVEL_TIMES[i]:
			lvl = i + 1
	return lvl


static func boost_time_for_level(lvl: int) -> float:
	return BOOST_TIMES[clampi(lvl, 0, BOOST_TIMES.size() - 1)]


static func spark_color(lvl: int) -> Color:
	return Accessibility.drift_color(lvl)


func _reset() -> void:
	if active:
		exit_time = 0.0
	active = false
	direction = 0.0
	charge = 0.0
	level = 0
