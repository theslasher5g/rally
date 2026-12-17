class_name DriverBonus
extends RefCounted
## Driver passive bonuses. Hard limit: +-MAX_PERCENT on one value or one surface, default 0.
## Only active when the lobby switch is ON (GameSession.driver_bonuses, default OFF).
## Pure functions, deterministic: safe to evaluate identically on every peer.

const MAX_PERCENT := 3.0
const STATS: Array[StringName] = [&"grip", &"top_speed", &"accel", &"handling"]


## Percent of a driver's passive that is actually applied (clamped, 0 when switched off).
static func effective_percent(driver: DriverData, enabled: bool) -> float:
	if driver == null or not enabled:
		return 0.0
	return clampf(driver.passive_percent, -MAX_PERCENT, MAX_PERCENT)


## Multiplier (1.0 = no change) for `stat` on `surface_id`.
static func multiplier(driver: DriverData, enabled: bool, stat: StringName, surface_id: StringName) -> float:
	if driver == null or driver.passive_stat != stat:
		return 1.0
	if driver.passive_surface != &"" and driver.passive_surface != surface_id:
		return 1.0
	return 1.0 + effective_percent(driver, enabled) / 100.0


## True if the driver's raw data respects the limit and names a known stat.
static func is_valid(driver: DriverData) -> bool:
	if absf(driver.passive_percent) > MAX_PERCENT:
		return false
	if driver.passive_percent != 0.0 and not STATS.has(driver.passive_stat):
		return false
	return true
