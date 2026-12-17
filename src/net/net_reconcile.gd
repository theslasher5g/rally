class_name NetReconcile
extends RefCounted
## Client-side prediction error handling for the local kart. The Godot physics engine is not
## deterministic enough to replay inputs, so the client compares its own state at the tick the
## host has acknowledged with the host state and corrects the difference: ignore tiny errors,
## blend medium ones over a few ticks, snap to the host for large ones (collisions, hits).

enum Action { NONE, SMOOTH, SNAP }

const IGNORE_DISTANCE := 0.06
const SNAP_DISTANCE := 3.0
const SMOOTH_FACTOR := 0.2
const HISTORY := 120


## One sample of the predicted state, stored per client tick.
class Sample:
	extends RefCounted
	var tick := 0
	var position := Vector3.ZERO
	var velocity := Vector3.ZERO


var _history: Array[Sample] = []


func record(tick: int, position: Vector3, velocity: Vector3) -> void:
	var s := Sample.new()
	s.tick = tick
	s.position = position
	s.velocity = velocity
	_history.append(s)
	while _history.size() > HISTORY:
		_history.pop_front()


func clear() -> void:
	_history.clear()


func sample_at(tick: int) -> Sample:
	for i in range(_history.size() - 1, -1, -1):
		if _history[i].tick == tick:
			return _history[i]
		if _history[i].tick < tick:
			break
	return null


static func decide(position_error: float) -> Action:
	if position_error < IGNORE_DISTANCE:
		return Action.NONE
	if position_error > SNAP_DISTANCE:
		return Action.SNAP
	return Action.SMOOTH


## Shifts all stored samples by an applied correction, so the next (delayed) host snapshot is not
## corrected for the same error a second time.
func shift_history(delta_position: Vector3, delta_velocity: Vector3) -> void:
	for s in _history:
		s.position += delta_position
		s.velocity += delta_velocity


## Compares the host state with our history. Returns {"action", "dpos", "dvel"} where dpos/dvel
## are the corrections to apply to the live kart (already scaled for SMOOTH), or an empty
## dictionary when no matching sample exists.
func evaluate(auth: NetCodec.KartState) -> Dictionary:
	var s := sample_at(auth.ack_tick)
	if s == null:
		return {}
	var err := auth.position - s.position
	var action := decide(err.length())
	match action:
		Action.NONE:
			return {"action": action, "dpos": Vector3.ZERO, "dvel": Vector3.ZERO}
		Action.SMOOTH:
			return {"action": action, "dpos": err * SMOOTH_FACTOR,
				"dvel": (auth.velocity - s.velocity) * SMOOTH_FACTOR}
	return {"action": action, "dpos": err, "dvel": auth.velocity - s.velocity}
