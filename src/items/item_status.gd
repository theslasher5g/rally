class_name ItemStatus
extends RefCounted
## Timed item effects on one kart (M5). Plain timers so the state packs into a few snapshot bits.
## Host: the timers run down. Client (own kart): `mirror_flags` refreshes them from snapshots.

const F_INVERT := 1
const F_GIANT := 2
const F_MINI := 4
const F_REFLECT := 8
const F_SPARE := 16
const F_ARMOR := 32
const F_FOG := 64
const F_MAGNET := 128
const F_COMPASS := 256
const F_DRAFT := 512
const F_NITRO_SHIFT := 10          # bits 10-11: remaining extra nitro charges (0..3)

const MIRROR_HOLD := 0.25          # seconds a mirrored flag stays on without a new snapshot

var invert := 0.0                  # steering inverted (Chaos Dice)
var giant := 0.0                   # huge tyres: ignores off-road, heavy, wide turns (Chaos Dice)
var mini := 0.0                    # mini tyres: slow and slippery (Chaos Dice)
var reflect := 0.0                 # Rear-view Reflector window
var spare := 0.0                   # Spare Tire mounted
var grip_bonus := 0.0              # short grip bonus after the spare tire absorbed a hit
var armor := 0.0                   # Mud Armor active
var armor_hits := 0                # hits the armor can still absorb
var fog := 0.0                     # Fog Light: ignore visibility penalties
var magnet := 0.0
var compass := 0.0
var draft := 0.0                   # Slipstream Capsule
var nitro_charges := 0             # extra Turbo Nitro x3 charges still to spend


func update(delta: float) -> void:
	invert = maxf(0.0, invert - delta)
	giant = maxf(0.0, giant - delta)
	mini = maxf(0.0, mini - delta)
	reflect = maxf(0.0, reflect - delta)
	spare = maxf(0.0, spare - delta)
	grip_bonus = maxf(0.0, grip_bonus - delta)
	armor = maxf(0.0, armor - delta)
	if armor <= 0.0:
		armor_hits = 0
	fog = maxf(0.0, fog - delta)
	magnet = maxf(0.0, magnet - delta)
	compass = maxf(0.0, compass - delta)
	draft = maxf(0.0, draft - delta)


func clear() -> void:
	invert = 0.0
	giant = 0.0
	mini = 0.0
	reflect = 0.0
	spare = 0.0
	grip_bonus = 0.0
	armor = 0.0
	armor_hits = 0
	fog = 0.0
	magnet = 0.0
	compass = 0.0
	draft = 0.0
	nitro_charges = 0


func flags() -> int:
	var f := 0
	if invert > 0.0: f |= F_INVERT
	if giant > 0.0: f |= F_GIANT
	if mini > 0.0: f |= F_MINI
	if reflect > 0.0: f |= F_REFLECT
	if spare > 0.0: f |= F_SPARE
	if armor > 0.0 and armor_hits > 0: f |= F_ARMOR
	if fog > 0.0: f |= F_FOG
	if magnet > 0.0: f |= F_MAGNET
	if compass > 0.0: f |= F_COMPASS
	if draft > 0.0: f |= F_DRAFT
	f |= clampi(nitro_charges, 0, 3) << F_NITRO_SHIFT
	return f


## Client side: sets the timers from replicated flags (on = short hold, off = cleared).
func mirror_flags(f: int) -> void:
	invert = _mirror(invert, f & F_INVERT != 0)
	giant = _mirror(giant, f & F_GIANT != 0)
	mini = _mirror(mini, f & F_MINI != 0)
	reflect = _mirror(reflect, f & F_REFLECT != 0)
	spare = _mirror(spare, f & F_SPARE != 0)
	armor = _mirror(armor, f & F_ARMOR != 0)
	if armor > 0.0 and armor_hits <= 0:
		armor_hits = 1
	fog = _mirror(fog, f & F_FOG != 0)
	magnet = _mirror(magnet, f & F_MAGNET != 0)
	compass = _mirror(compass, f & F_COMPASS != 0)
	draft = _mirror(draft, f & F_DRAFT != 0)
	nitro_charges = (f >> F_NITRO_SHIFT) & 3


static func _mirror(current: float, on: bool) -> float:
	if not on:
		return 0.0
	return maxf(current, MIRROR_HOLD)
