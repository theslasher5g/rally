class_name KartItems
extends RefCounted
## Item slot of one kart with the roulette animation. The result is decided when the box is
## hit (seeded RNG, so it is deterministic for netcode); the roulette is only presentation.

const ROULETTE_TIME := 1.6
const TICK := 0.09

var held: ItemData = null          # usable item (null while rolling or empty)
var rolling := false
var display: ItemData = null       # what the HUD shows (cycles during the roulette)

var _pending: ItemData = null
var _time_left := 0.0
var _tick_acc := 0.0
var _tick_index := 0


func has_item() -> bool:
	return held != null


func can_receive() -> bool:
	return held == null and not rolling


## Starts the roulette. Returns false if the slot is not free or nothing could be rolled.
func receive(item: ItemData) -> bool:
	if not can_receive() or item == null:
		return false
	_pending = item
	rolling = true
	_time_left = ROULETTE_TIME
	_tick_acc = 0.0
	return true


func update(delta: float) -> void:
	if not rolling:
		return
	_time_left -= delta
	_tick_acc += delta
	if _tick_acc >= TICK:
		_tick_acc = 0.0
		var pool := ItemPool.active_items()
		if not pool.is_empty():
			_tick_index = (_tick_index + 1) % pool.size()
			display = pool[_tick_index]
	if _time_left <= 0.0:
		rolling = false
		held = _pending
		display = held
		_pending = null


## Consumes and returns the held item (null if none).
func take() -> ItemData:
	var it := held
	held = null
	display = null
	return it


func clear() -> void:
	held = null
	display = null
	_pending = null
	rolling = false
