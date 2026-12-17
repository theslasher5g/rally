class_name StartBoost
extends RefCounted
## Rocket start: press the throttle in the last moments of the countdown for a boost.
## Pressing too early makes the wheels spin and the kart stalls.

const PERFECT_WINDOW := 0.5     # seconds before GO
const OKAY_WINDOW := 1.0
const PERFECT_SECONDS := 1.5
const OKAY_SECONDS := 0.7
const STALL_SECONDS := 0.8


## `seconds_before_go`: when the throttle was first pressed, as time left on the countdown
## (negative = after GO, a very negative value or INF = not pressed). Returns
## {"kind": &"perfect"|&"okay"|&"stall"|&"none", "seconds": float}.
static func evaluate(seconds_before_go: float) -> Dictionary:
	if is_inf(seconds_before_go) or seconds_before_go < 0.0:
		return {"kind": &"none", "seconds": 0.0}
	if seconds_before_go > OKAY_WINDOW:
		return {"kind": &"stall", "seconds": STALL_SECONDS}
	if seconds_before_go > PERFECT_WINDOW:
		return {"kind": &"okay", "seconds": OKAY_SECONDS}
	return {"kind": &"perfect", "seconds": PERFECT_SECONDS}
