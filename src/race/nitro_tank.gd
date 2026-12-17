class_name NitroTank
extends RefCounted
## Drift nitro: good drifts fill a tank which the player burns whenever they want (hold the
## nitro button). Unlike the classic mini-turbo, the reward is stored, not paid out on release.

const CAPACITY := 1.0
## Seconds of nitro burn at full tank.
const FULL_BURN_SECONDS := 4.0
## Tank gained when a drift of level 0..3 ends ("perfect" drift = level 3).
const RELEASE_GAIN: Array[float] = [0.0, 0.10, 0.22, 0.40]
## Tank gained per second while a drift of level 0..3 is held (small trickle).
const TRICKLE_GAIN: Array[float] = [0.0, 0.03, 0.05, 0.08]
const MIN_USE := 0.03

var charge := 0.0
var burning := false


static func release_gain(level: int) -> float:
	return RELEASE_GAIN[clampi(level, 0, RELEASE_GAIN.size() - 1)]


static func trickle_gain(level: int) -> float:
	return TRICKLE_GAIN[clampi(level, 0, TRICKLE_GAIN.size() - 1)]


func add(amount: float) -> void:
	charge = clampf(charge + amount, 0.0, CAPACITY)


func fraction() -> float:
	return charge / CAPACITY


func is_full() -> bool:
	return charge >= CAPACITY - 0.001


## Called every physics tick. Returns true while nitro is burning (the kart should boost).
func update(delta: float, wanted: bool) -> bool:
	if wanted and charge > (0.0 if burning else MIN_USE):
		burning = true
		charge = maxf(0.0, charge - delta * CAPACITY / FULL_BURN_SECONDS)
		if charge <= 0.0:
			burning = false
		return burning
	burning = false
	return false
