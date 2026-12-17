class_name NetSim
extends RefCounted
## Network condition simulator for testing prediction/reconciliation without a real bad connection.
## Wrap outgoing packets with `send()` and collect delivered ones with `poll()`.
## Deterministic when a seed is given (used in unit tests).

var latency_ms: float = 0.0
var jitter_ms: float = 0.0
var loss_percent: float = 0.0
var enabled: bool = false

var _queue: Array[Dictionary] = []   # {due: float, payload: Variant}
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


## Submit a packet at time `now` (seconds). Packets may be dropped or delayed.
func send(payload: Variant, now: float) -> void:
	if not enabled:
		_queue.append({"due": now, "payload": payload})
		return
	if _rng.randf() * 100.0 < loss_percent:
		return
	var delay := (latency_ms + _rng.randf_range(-jitter_ms, jitter_ms)) / 1000.0
	_queue.append({"due": now + maxf(0.0, delay), "payload": payload})


## Returns all packets that are due at time `now`, in due-time order.
func poll(now: float) -> Array:
	var ready: Array[Dictionary] = []
	var remaining: Array[Dictionary] = []
	for p in _queue:
		if p["due"] <= now:
			ready.append(p)
		else:
			remaining.append(p)
	_queue = remaining
	ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["due"] < b["due"])
	return ready.map(func(p: Dictionary) -> Variant: return p["payload"])


func pending_count() -> int:
	return _queue.size()
