class_name StartBoost
extends RefCounted
## Mario Kart style rocket start. Countdown 3-2-1-GO: hold the throttle right after the "2"
## appears for a rocket start. Pressing earlier (during "3") over-revs the engine: wheelspin
## and no acceleration for a moment. Pressing later is a normal start.

const EARLY_BEFORE := 2.1       # time left on the countdown: earlier than this = too early
const PERFECT_UNTIL := 1.5      # between EARLY_BEFORE and this = rocket start
const PERFECT_SECONDS := 1.5
const STALL_SECONDS := 0.8


## `seconds_before_go`: time left on the countdown when the throttle was pressed
## (INF = not pressed). Returns {"kind": &"perfect"|&"stall"|&"none", "seconds": float}.
static func evaluate(seconds_before_go: float) -> Dictionary:
	if is_inf(seconds_before_go) or seconds_before_go < PERFECT_UNTIL:
		return {"kind": &"none", "seconds": 0.0}
	if seconds_before_go > EARLY_BEFORE:
		return {"kind": &"stall", "seconds": STALL_SECONDS}
	return {"kind": &"perfect", "seconds": PERFECT_SECONDS}
