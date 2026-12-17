class_name LocalInput
extends RefCounted
## Per-player input polling for local multiplayer (split screen). It reads the same InputMap
## actions as `KartInput.poll_local()`, but only the events of one device: the keyboard
## (`device == KEYBOARD`) or one gamepad (`device >= 0`). Rebinding in the options menu applies
## to every player because the bindings themselves are shared.

const KEYBOARD := -1
const DEADZONE := 0.2

var device := KEYBOARD
## Actions that were held in the previous poll (for "just pressed" detection).
var _held: Dictionary = {}


func _init(device_id: int = KEYBOARD) -> void:
	device = device_id


## Fills `into` from this device. Call once per physics tick.
func poll(into: KartInput) -> void:
	into.throttle = strength(&"accelerate")
	into.brake = strength(&"brake")
	into.steer = strength(&"steer_right") - strength(&"steer_left")
	into.drift = strength(&"drift") > 0.5
	into.handbrake = strength(&"handbrake") > 0.5
	into.look_back = strength(&"look_back") > 0.5
	into.nitro = strength(&"nitro") > 0.5
	into.use_item = _just_pressed(&"use_item")
	into.trick = _just_pressed(&"trick")


## True while the reset action is held on this device (used by the race scene).
func is_pressed(action: StringName) -> bool:
	return strength(action) > 0.5


## Analog strength (0..1) of an action, counting only events of this device.
func strength(action: StringName) -> float:
	if not InputMap.has_action(action):
		return 0.0
	var best := 0.0
	for ev in InputMap.action_get_events(action):
		best = maxf(best, event_strength(ev, device))
	return best


static func event_strength(ev: InputEvent, dev: int) -> float:
	if ev is InputEventKey:
		if dev != KEYBOARD:
			return 0.0
		var k := ev as InputEventKey
		if k.physical_keycode != KEY_NONE:
			return 1.0 if Input.is_physical_key_pressed(k.physical_keycode) else 0.0
		return 1.0 if Input.is_key_pressed(k.keycode) else 0.0
	if dev == KEYBOARD:
		return 0.0
	if ev is InputEventJoypadButton:
		return 1.0 if Input.is_joy_button_pressed(dev, (ev as InputEventJoypadButton).button_index) else 0.0
	if ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		var v := Input.get_joy_axis(dev, m.axis) * signf(m.axis_value)
		return clampf((v - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0) if v > DEADZONE else 0.0
	return 0.0


func _just_pressed(action: StringName) -> bool:
	var now := strength(action) > 0.5
	var was: bool = _held.get(action, false)
	_held[action] = now
	return now and not was


## Chooses the input device of each local player.
## With enough gamepads every player gets one. Otherwise player 1 uses the keyboard and the
## gamepads go to the following players in order. `pads` is `Input.get_connected_joypads()`.
static func assign_devices(player_count: int, pads: Array) -> Array[int]:
	var result: Array[int] = []
	if pads.size() >= player_count:
		for i in player_count:
			result.append(int(pads[i]))
		return result
	result.append(KEYBOARD)
	for i in range(1, player_count):
		result.append(int(pads[i - 1]) if i - 1 < pads.size() else KEYBOARD)
	return result
