class_name StartBoost
extends RefCounted
## Rocket start: press the throttle in the last moments of the countdown for a boost.
## Pressing too early makes the wheels spin and the kart stalls; pressing after GO is "late".
## Feedback while revving (sparks at the exhaust + HUD hint): red = too early, orange = okay,
## cyan = perfect, grey = too late.

const PERFECT_WINDOW := 0.45    # seconds before GO
const OKAY_WINDOW := 1.0
const PERFECT_SECONDS := 1.5
const OKAY_SECONDS := 0.7
const STALL_SECONDS := 0.8
const LATE_AFTER := 0.3         # throttle first pressed this long after GO counts as late
const LATE_SECONDS := 0.4       # sluggish start after a late press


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


## Colour of the rev sparks for a timing result (`&"late"` included).
static func rev_color(kind: StringName) -> Color:
	match kind:
		&"perfect":
			return Color(0.25, 0.95, 1.0)
		&"okay":
			return Color(1.0, 0.65, 0.15)
		&"stall":
			return Color(1.0, 0.15, 0.1)
		_:
			return Color(0.65, 0.65, 0.65)
