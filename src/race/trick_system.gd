class_name TrickSystem
extends RefCounted
## Jump tricks: press the trick button in the air, land cleanly and get a boost.

const MIN_AIRTIME_FOR_TRICK := 0.25
const MIN_AIRTIME_FOR_BOOST := 0.35
const SPIN_TIME := 0.6

var performing := false
var spin_progress := 0.0      # 0..1 over the trick animation
var performed_in_air := false


## Call every physics tick. Returns true when a trick starts this tick.
func update(delta: float, airtime: float, trick_pressed: bool) -> bool:
	var started := false
	if airtime >= MIN_AIRTIME_FOR_TRICK and trick_pressed and not performed_in_air:
		performed_in_air = true
		performing = true
		spin_progress = 0.0
		started = true
	if performing:
		spin_progress += delta / SPIN_TIME
		if spin_progress >= 1.0:
			performing = false
			spin_progress = 1.0
	return started


## Returns the boost seconds earned when landing (0 if no trick or the jump was too short).
func land(airtime: float) -> float:
	var earned := 0.0
	if performed_in_air and airtime >= MIN_AIRTIME_FOR_BOOST:
		earned = boost_for_airtime(airtime)
	performed_in_air = false
	performing = false
	spin_progress = 0.0
	return earned


static func boost_for_airtime(airtime: float) -> float:
	return clampf(0.6 + airtime * 0.8, 0.6, 1.6)
