class_name Slipstream
extends RefCounted
## Drafting: staying close behind another kart for a moment gives a short speed boost.

const MAX_DISTANCE := 22.0
const MIN_DISTANCE := 2.0
const MAX_ANGLE_DEG := 14.0
const MIN_SPEED := 14.0
const CHARGE_TIME := 1.2
const BOOST_SECONDS := 1.0
const COOLDOWN := 3.0

var charge := 0.0
var cooldown := 0.0


## True if `pos` (moving along `fwd`) sits in the wake of the other kart.
static func in_draft(pos: Vector3, fwd: Vector3, other_pos: Vector3, other_fwd: Vector3, other_speed: float, max_angle_deg := MAX_ANGLE_DEG) -> bool:
	if other_speed < MIN_SPEED:
		return false
	var to_other := other_pos - pos
	var dist := to_other.length()
	if dist > MAX_DISTANCE or dist < MIN_DISTANCE:
		return false
	var dir := to_other / dist
	if dir.dot(fwd) < cos(deg_to_rad(max_angle_deg)):
		return false
	# The leader must drive roughly the same way.
	return other_fwd.dot(fwd) > 0.7


## Advances the draft charge. Returns the boost duration when it triggers, else 0.
func update(delta: float, drafting: bool) -> float:
	cooldown = maxf(0.0, cooldown - delta)
	if cooldown > 0.0:
		charge = 0.0
		return 0.0
	if drafting:
		charge += delta
		if charge >= CHARGE_TIME:
			charge = 0.0
			cooldown = COOLDOWN
			return BOOST_SECONDS
	else:
		charge = maxf(0.0, charge - delta * 2.0)
	return 0.0
