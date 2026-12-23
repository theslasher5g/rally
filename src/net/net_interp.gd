class_name NetInterp
extends RefCounted
## Snapshot buffer for remote karts. Snapshots are stamped with their arrival time and played
## back `delay` seconds in the past, so there is almost always a pair to interpolate between.
## When packets are late the last known velocity is extrapolated for a short time.

const DEFAULT_DELAY := 0.1
const MAX_EXTRAPOLATION := 0.2
const MAX_BUFFER := 32
## Dead reckoning (`predict`): how far a kart is carried beyond its newest snapshot.
const TICK := 1.0 / 60.0
const MAX_PREDICT := 0.35
const TREND_SNAPSHOTS := 3          # acceleration and spin are measured over this many snapshots
const MAX_ACCEL := 22.0             # m/s^2, larger changes are hits and bumps, not driving
const MAX_SPIN := 3.5               # rad/s
const TELEPORT_DISTANCE := 12.0     # between two snapshots: a respawn, never blend across it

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


## kart_id -> KartState carried forward to the host tick `host_tick`. The local kart is driven ahead of
## the newest snapshot, so rivals are shown (and bumped into) where the host will have them at the same
## moment instead of several metres behind.
func predict(host_tick: float) -> Dictionary:
	var out := {}
	if _snaps.is_empty():
		return out
	var last: NetCodec.Snapshot = _snaps[-1]
	var seconds := clampf((host_tick - float(last.host_tick)) * TICK, 0.0, MAX_PREDICT)
	var older := {}
	var span := 0.0
	if _snaps.size() >= 2:
		var o: NetCodec.Snapshot = _snaps[maxi(0, _snaps.size() - TREND_SNAPSHOTS)]
		span = float(last.host_tick - o.host_tick) * TICK
		if span <= 0.25:
			for k in o.karts:
				older[k.kart_id] = k
	for k in last.karts:
		out[k.kart_id] = project(k, older.get(k.kart_id), span, seconds)
	return out


## `k` moved `seconds` ahead with its velocity, plus the acceleration and turn rate since `older`.
static func project(k: NetCodec.KartState, older: NetCodec.KartState, span: float, seconds: float) -> NetCodec.KartState:
	if seconds <= 0.0:
		return k
	var s := blend(k, k, 0.0)
	var accel := Vector3.ZERO
	if older != null and span > 0.001 and k.stun <= 0.0 and k.position.distance_to(older.position) < TELEPORT_DISTANCE:
		accel = (k.velocity - older.velocity) / span
		accel.y = 0.0
		accel = accel.limit_length(MAX_ACCEL)
		var turn := (k.rotation * older.rotation.inverse()).normalized()
		if turn.w < 0.0:
			turn = -turn
		var angle := turn.get_angle()
		if angle > 0.001:
			var rate := minf(angle / span, MAX_SPIN)
			s.rotation = (Quaternion(turn.get_axis().normalized(), rate * seconds) * k.rotation).normalized()
	if k.grounded == 0:
		accel.y = -9.8
	s.position = k.position + k.velocity * seconds + accel * 0.5 * seconds * seconds
	s.velocity = k.velocity + accel * seconds
	return s


static func blend(a: NetCodec.KartState, b: NetCodec.KartState, f: float) -> NetCodec.KartState:
	var s := NetCodec.KartState.new()
	# Discrete fields come from the newer state once we are past the middle.
	var src := b if f >= 0.5 else a
	s.kart_id = a.kart_id
	s.ack_tick = src.ack_tick
	s.position = a.position.lerp(b.position, f) if a.position.distance_to(b.position) < TELEPORT_DISTANCE else src.position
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
	s.spin_right = src.spin_right
	s.rocket = src.rocket
	s.tow_id = src.tow_id
	return s


static func extrapolate(k: NetCodec.KartState, seconds: float) -> NetCodec.KartState:
	if seconds <= 0.0:
		return k
	var s := blend(k, k, 0.0)
	s.position = k.position + k.velocity * seconds
	return s
