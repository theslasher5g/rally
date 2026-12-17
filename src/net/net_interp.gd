class_name NetInterp
extends RefCounted
## Snapshot buffer for remote karts. Snapshots are stamped with their arrival time and played
## back `delay` seconds in the past, so there is almost always a pair to interpolate between.
## When packets are late the last known velocity is extrapolated for a short time.

const DEFAULT_DELAY := 0.1
const MAX_EXTRAPOLATION := 0.2
const MAX_BUFFER := 32

var delay := DEFAULT_DELAY
var _times: Array[float] = []
var _snaps: Array[NetCodec.Snapshot] = []


func push(snap: NetCodec.Snapshot, arrival_time: float) -> void:
	# Ignore reordered/duplicate packets.
	if not _snaps.is_empty() and snap.host_tick <= _snaps[-1].host_tick:
		return
	_times.append(arrival_time)
	_snaps.append(snap)
	while _snaps.size() > MAX_BUFFER:
		_snaps.pop_front()
		_times.pop_front()


func size() -> int:
	return _snaps.size()


func latest() -> NetCodec.Snapshot:
	return _snaps[-1] if not _snaps.is_empty() else null


## kart_id -> interpolated KartState for the given local time. Empty if nothing was received.
func sample(now: float) -> Dictionary:
	var out := {}
	if _snaps.is_empty():
		return out
	var t := now - delay
	if t <= _times[0]:
		for k in _snaps[0].karts:
			out[k.kart_id] = k
		return out
	var last := _snaps.size() - 1
	if t >= _times[last]:
		var over := minf(t - _times[last], MAX_EXTRAPOLATION)
		for k in _snaps[last].karts:
			out[k.kart_id] = extrapolate(k, over)
		return out
	var i := 0
	while i < last - 1 and _times[i + 1] <= t:
		i += 1
	var span := maxf(_times[i + 1] - _times[i], 0.0001)
	var f := clampf((t - _times[i]) / span, 0.0, 1.0)
	var next_by_id := {}
	for k in _snaps[i + 1].karts:
		next_by_id[k.kart_id] = k
	for a in _snaps[i].karts:
		out[a.kart_id] = blend(a, next_by_id[a.kart_id], f) if next_by_id.has(a.kart_id) else a
	return out


static func blend(a: NetCodec.KartState, b: NetCodec.KartState, f: float) -> NetCodec.KartState:
	var s := NetCodec.KartState.new()
	# Discrete fields come from the newer state once we are past the middle.
	var src := b if f >= 0.5 else a
	s.kart_id = a.kart_id
	s.ack_tick = src.ack_tick
	s.position = a.position.lerp(b.position, f)
	s.rotation = a.rotation.slerp(b.rotation, f)
	s.velocity = a.velocity.lerp(b.velocity, f)
	s.boost = src.boost
	s.shield = src.shield
	s.stun = src.stun
	s.slip = src.slip
	s.dirt = lerpf(a.dirt, b.dirt, f)
	s.drift_active = src.drift_active
	s.drift_dir = src.drift_dir
	s.drift_level = src.drift_level
	s.nitro_burning = src.nitro_burning
	s.finished = src.finished
	s.autopilot = src.autopilot
	s.wrong_way = src.wrong_way
	s.grounded = src.grounded
	s.place = src.place
	s.lap = src.lap
	s.item_idx = src.item_idx
	s.coins = src.coins
	s.fx = src.fx
	return s


static func extrapolate(k: NetCodec.KartState, seconds: float) -> NetCodec.KartState:
	if seconds <= 0.0:
		return k
	var s := blend(k, k, 0.0)
	s.position = k.position + k.velocity * seconds
	return s
