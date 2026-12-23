class_name InputGlyphs
extends RefCounted
## Short names of bound inputs, and which device the player touched last (for on-screen hints).

const JOY_BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
	JOY_BUTTON_DPAD_UP: "D-Pad ^", JOY_BUTTON_DPAD_DOWN: "D-Pad v",
	JOY_BUTTON_DPAD_LEFT: "D-Pad <", JOY_BUTTON_DPAD_RIGHT: "D-Pad >",
}
const JOY_AXES := {
	JOY_AXIS_LEFT_X: ["LS <", "LS >"], JOY_AXIS_LEFT_Y: ["LS ^", "LS v"],
	JOY_AXIS_RIGHT_X: ["RS <", "RS >"], JOY_AXIS_RIGHT_Y: ["RS ^", "RS v"],
	JOY_AXIS_TRIGGER_LEFT: ["LT", "LT"], JOY_AXIS_TRIGGER_RIGHT: ["RT", "RT"],
}

static var _known := false
static var _pad := false


## True when hints should show gamepad buttons. Before any input: a connected pad wins.
static func using_pad() -> bool:
	return _pad if _known else not Input.get_connected_joypads().is_empty()


## Feed every input event; returns true when the device kind changed.
static func track(event: InputEvent) -> bool:
	var pad := _pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	else:
		return false
	var changed := pad != using_pad()
	_known = true
	_pad = pad
	return changed


## Name of the first key (or pad button with `joy`) bound to an action; "-" when unbound.
static func text(action: StringName, joy: bool) -> String:
	if not InputMap.has_action(action):
		return "-"
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and not joy:
			var code := (ev as InputEventKey).physical_keycode
			# The label printed on this keyboard (Z/Y swap on German layouts).
			if DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(code)
			return OS.get_keycode_string(code)
		if ev is InputEventJoypadButton and joy:
			var b := (ev as InputEventJoypadButton).button_index
			return JOY_BUTTONS.get(b, "#%d" % b)
		if ev is InputEventJoypadMotion and joy:
			var m := ev as InputEventJoypadMotion
			return JOY_AXES.get(m.axis, ["-", "+"])[0 if m.axis_value < 0.0 else 1]
	return "-"
