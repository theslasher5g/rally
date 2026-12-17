class_name KartInput
extends RefCounted
## Plain input state for one kart. Local players fill it from the InputMap; bots and
## network clients fill it from their own logic, so the kart never reads devices directly.

var throttle := 0.0     # 0..1
var brake := 0.0        # 0..1
var steer := 0.0        # -1 (left) .. 1 (right)
var drift := false
var handbrake := false
var look_back := false
var use_item := false
var nitro := false      # hold to burn the drift nitro tank
var trick := false      # pressed in the air for a jump trick


func poll_local() -> void:
	throttle = Input.get_action_strength(&"accelerate")
	brake = Input.get_action_strength(&"brake")
	steer = Input.get_axis(&"steer_left", &"steer_right")
	drift = Input.is_action_pressed(&"drift")
	handbrake = Input.is_action_pressed(&"handbrake")
	look_back = Input.is_action_pressed(&"look_back")
	use_item = Input.is_action_just_pressed(&"use_item")
	nitro = Input.is_action_pressed(&"nitro")
	trick = Input.is_action_just_pressed(&"trick")


func clear() -> void:
	throttle = 0.0
	brake = 0.0
	steer = 0.0
	drift = false
	handbrake = false
	look_back = false
	use_item = false
	nitro = false
	trick = false
