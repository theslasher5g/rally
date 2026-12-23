class_name NetCodec
extends RefCounted
## Binary wire format of the M4 netcode: client input packets and host snapshots.
## Pure functions, no scene access, so the format is unit-testable.

const FLAG_DRIFT := 1
const FLAG_HANDBRAKE := 2
const FLAG_LOOK_BACK := 4
const FLAG_USE_ITEM := 8
const FLAG_NITRO := 16
const FLAG_TRICK := 32
const NO_ITEM := 255
const NO_KART := 255
const INPUT_BYTES := 8          # size of one input command
const SNAPSHOT_HEAD := 14
const KART_BYTES := 45          # size of one kart in a snapshot
const PROJECTILE_BYTES := 19
## Status timers are sent in steps of 50 ms (one byte covers 12.75 s).
const TIMER_STEP := 0.05


## One input sample of one kart at a client tick.
class InputCmd:
	extends RefCounted
	var tick := 0
	var throttle := 0.0
	var brake := 0.0
	var steer := 0.0
	var flags := 0

	static func from_input(t: int, input: KartInput, mirrored := false) -> InputCmd:
		var c := InputCmd.new()
		c.tick = t
		c.throttle = input.throttle
		c.brake = input.brake
		c.steer = input.steer
		if mirrored:
			c.steer = -c.steer       # the host does not know this player's mirrored view
		c.flags = NetCodec.pack_flags(input)
		return c


## Replicated state of one kart (host to clients).
class KartState:
	extends RefCounted
	var kart_id := 0
	var ack_tick := 0               # last input tick of the owning client that the host applied
	var position := Vector3.ZERO
	var rotation := Quaternion.IDENTITY
	var velocity := Vector3.ZERO
	var boost := 0.0
	var shield := 0.0
	var stun := 0.0
	var slip := 0.0
	var dirt := 0.0
	var drift_active := false
	var drift_dir := 0.0
	var drift_level := 0
	var nitro_burning := false
	var finished := false
	var autopilot := false
	var wrong_way := false
	var grounded := 4
	var place := 1
	var lap := 1
	var item_idx := NetCodec.NO_ITEM
	var fx := 0                     # ItemStatus flags
	var coins := 0
	var spin_right := false         # direction of the current spin-out
	var rocket := false             # Rally Rocket: the host flies this kart
	var tow_id := NetCodec.NO_KART  # Tow Rope: kart being followed


class Snapshot:
	extends RefCounted
	var host_tick := 0
	var race_time := 0.0
	var state := 0
	var countdown := 0.0
	var karts: Array[KartState] = []


static func pack_flags(input: KartInput) -> int:
	var f := 0
	if input.drift: f |= FLAG_DRIFT
	if input.handbrake: f |= FLAG_HANDBRAKE
	if input.look_back: f |= FLAG_LOOK_BACK
	if input.use_item: f |= FLAG_USE_ITEM
	if input.nitro: f |= FLAG_NITRO
	if input.trick: f |= FLAG_TRICK
	return f


## Applies a command to a kart's input. Edge flags (item, trick) are OR-ed so a lost or late
## packet never swallows a button press; the caller clears them after the physics step.
static func apply_cmd(cmd: InputCmd, input: KartInput) -> void:
	input.throttle = cmd.throttle
	input.brake = cmd.brake
	input.steer = cmd.steer
	input.drift = cmd.flags & FLAG_DRIFT != 0
	input.handbrake = cmd.flags & FLAG_HANDBRAKE != 0
	input.look_back = cmd.flags & FLAG_LOOK_BACK != 0
	input.nitro = cmd.flags & FLAG_NITRO != 0
	input.use_item = input.use_item or cmd.flags & FLAG_USE_ITEM != 0
	input.trick = input.trick or cmd.flags & FLAG_TRICK != 0


# --- Input packets: kart_id, count, then `count` commands (oldest first, redundant history) ---

static func encode_inputs(kart_id: int, cmds: Array[InputCmd]) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(kart_id)
	b.put_u8(cmds.size())
	for c in cmds:
		b.put_u32(c.tick)
		b.put_u8(roundi(clampf(c.throttle, 0.0, 1.0) * 255.0))
		b.put_u8(roundi(clampf(c.brake, 0.0, 1.0) * 255.0))
		b.put_8(roundi(clampf(c.steer, -1.0, 1.0) * 127.0))
		b.put_u8(c.flags)
	return b.data_array


## Returns {"kart_id": int, "cmds": Array[InputCmd]}.
static func decode_inputs(bytes: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var kart_id := b.get_u8()
	var n := mini(b.get_u8(), maxi(0, bytes.size() - 2) / INPUT_BYTES)
	var cmds: Array[InputCmd] = []
	for i in n:
		var c := InputCmd.new()
		c.tick = b.get_u32()
		c.throttle = b.get_u8() / 255.0
		c.brake = b.get_u8() / 255.0
		c.steer = maxf(b.get_8() / 127.0, -1.0)   # -128 would decode to -1.007
		c.flags = b.get_u8()
		cmds.append(c)
	return {"kart_id": kart_id, "cmds": cmds}


# --- Snapshots ---

static func encode_snapshot(s: Snapshot) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(s.host_tick)
	b.put_float(s.race_time)
	b.put_u8(s.state)
	b.put_float(s.countdown)
	b.put_u8(s.karts.size())
	for k in s.karts:
		b.put_u8(k.kart_id)
		b.put_u32(k.ack_tick)
		_put_v3(b, k.position)
		for q: float in [k.rotation.x, k.rotation.y, k.rotation.z, k.rotation.w]:
			b.put_16(roundi(clampf(q, -1.0, 1.0) * 32767.0))
		for v: float in [k.velocity.x, k.velocity.y, k.velocity.z]:
			b.put_16(roundi(clampf(v, -300.0, 300.0) * 100.0))     # cm/s
		b.put_u8(_timer_byte(k.boost))
		b.put_u8(_timer_byte(k.shield))
		b.put_u8(_timer_byte(k.stun))
		b.put_u8(_timer_byte(k.slip))
		b.put_u8(roundi(clampf(k.dirt, 0.0, 1.0) * 255.0))
		var f := 0
		if k.drift_active: f |= 1
		if k.drift_dir > 0.0: f |= 2
		f |= (clampi(k.drift_level, 0, 3)) << 2
		if k.nitro_burning: f |= 16
		if k.finished: f |= 32
		if k.autopilot: f |= 64
		if k.wrong_way: f |= 128
		b.put_u8(f)
		b.put_u8(clampi(k.grounded, 0, 4) | (8 if k.spin_right else 0) | (16 if k.rocket else 0))
		b.put_u8(clampi(k.place, 0, 255))
		b.put_u8(clampi(k.lap, 0, 255))
		b.put_u8(k.item_idx)
		b.put_u8(clampi(k.coins, 0, 255))
		b.put_u16(k.fx)
		b.put_u8(k.tow_id)
	return b.data_array


static func decode_snapshot(bytes: PackedByteArray) -> Snapshot:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var s := Snapshot.new()
	if bytes.size() < SNAPSHOT_HEAD:
		return s
	s.host_tick = b.get_u32()
	s.race_time = b.get_float()
	s.state = b.get_u8()
	s.countdown = b.get_float()
	var n := mini(b.get_u8(), (bytes.size() - SNAPSHOT_HEAD) / KART_BYTES)
	for i in n:
		var k := KartState.new()
		k.kart_id = b.get_u8()
		k.ack_tick = b.get_u32()
		k.position = _get_v3(b)
		var qx := b.get_16() / 32767.0
		var qy := b.get_16() / 32767.0
		var qz := b.get_16() / 32767.0
		var qw := b.get_16() / 32767.0
		var q := Quaternion(qx, qy, qz, qw)
		k.rotation = q.normalized() if q.length_squared() > 0.01 else Quaternion.IDENTITY
		var vx := b.get_16() / 100.0
		var vy := b.get_16() / 100.0
		var vz := b.get_16() / 100.0
		k.velocity = Vector3(vx, vy, vz)
		k.boost = b.get_u8() * TIMER_STEP
		k.shield = b.get_u8() * TIMER_STEP
		k.stun = b.get_u8() * TIMER_STEP
		k.slip = b.get_u8() * TIMER_STEP
		k.dirt = b.get_u8() / 255.0
		var f := b.get_u8()
		k.drift_active = f & 1 != 0
		k.drift_dir = 1.0 if f & 2 != 0 else -1.0
		k.drift_level = (f >> 2) & 3
		k.nitro_burning = f & 16 != 0
		k.finished = f & 32 != 0
		k.autopilot = f & 64 != 0
		k.wrong_way = f & 128 != 0
		var g := b.get_u8()
		k.grounded = g & 7
		k.spin_right = g & 8 != 0
		k.rocket = g & 16 != 0
		k.place = b.get_u8()
		k.lap = b.get_u8()
		k.item_idx = b.get_u8()
		k.coins = b.get_u8()
		k.fx = b.get_u16()
		k.tow_id = b.get_u8()
		s.karts.append(k)
	return s


static func _timer_byte(seconds: float) -> int:
	return clampi(ceili(seconds / TIMER_STEP), 0, 255)


static func _put_v3(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func _get_v3(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_float()
	var y := b.get_float()
	var z := b.get_float()
	return Vector3(x, y, z)


# --- Projectiles (thrown items, host to clients, M5) ---

class ProjectileState:
	extends RefCounted
	var id := 0
	var type := 0                   # index into ItemPool.PROJECTILE_IDS
	var position := Vector3.ZERO
	var yaw := 0.0


static func encode_projectiles(list: Array[ProjectileState]) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(mini(list.size(), 255))
	for i in mini(list.size(), 255):
		var p := list[i]
		b.put_u16(p.id & 0xFFFF)
		b.put_u8(p.type)
		_put_v3(b, p.position)
		b.put_float(p.yaw)
	return b.data_array


static func decode_projectiles(bytes: PackedByteArray) -> Array[ProjectileState]:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var out: Array[ProjectileState] = []
	var n := mini(b.get_u8(), maxi(0, bytes.size() - 1) / PROJECTILE_BYTES)
	for i in n:
		var p := ProjectileState.new()
		p.id = b.get_u16()
		p.type = b.get_u8()
		p.position = _get_v3(b)
		p.yaw = b.get_float()
		out.append(p)
	return out


# --- Pickups (item boxes and coins, host to clients) ---

## One bit per pickup in `RaceManager.pickups` order (identical on all machines); 1 = collected.
static func encode_pickups(pickups: Array[Pickup]) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize((pickups.size() + 7) / 8)
	for i in pickups.size():
		if not pickups[i].active:
			out[i >> 3] = out[i >> 3] | (1 << (i & 7))
	return out


static func apply_pickups(bytes: PackedByteArray, pickups: Array[Pickup]) -> void:
	for i in pickups.size():
		if (i >> 3) >= bytes.size():
			break
		pickups[i].active = (bytes[i >> 3] & (1 << (i & 7))) == 0
