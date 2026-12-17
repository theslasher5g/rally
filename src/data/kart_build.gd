class_name KartBuild
extends RefCounted
## Combines a kart body (KartStats) with equipped tires and spoiler into the stats used in a race.

const PART_DIR := "res://data/parts"
const KART_DIR := "res://data/karts"
const DEFAULT_KART := "kart_default"


## Applies the percentage modifiers of tires and spoiler on top of the body stats.
static func build(body: KartStats, tires: PartData, spoiler: PartData) -> KartStats:
	var out := body.duplicate() as KartStats
	var speed := 0.0
	var accel := 0.0
	var handling := 0.0
	var grip := 0.0
	var drift := 0.0
	var mass := 0.0
	for p: PartData in [tires, spoiler]:
		if p == null:
			continue
		speed += p.speed_mod
		accel += p.accel_mod
		handling += p.handling_mod
		grip += p.grip_mod
		drift += p.drift_mod
		mass += p.mass_mod
	out.top_speed = body.top_speed * (1.0 + speed)
	out.acceleration = body.acceleration * (1.0 + accel)
	out.handling = body.handling * (1.0 + handling)
	out.grip = body.grip * (1.0 + grip)
	out.drift_boost = body.drift_boost * (1.0 + drift)
	out.mass = maxf(0.5, body.mass * (1.0 + mass))
	return out


## Builds the stats for the kart + parts stored in a save dictionary. Falls back to the default kart.
static func from_save(save: Dictionary) -> KartStats:
	var sel: Dictionary = save.get("selected", {})
	var eq: Dictionary = save.get("equipped", {})
	var body := load_kart(str(sel.get("kart", DEFAULT_KART)))
	return build(body, load_part(str(eq.get("tires", ""))), load_part(str(eq.get("spoiler", ""))))


static func load_kart(id: String) -> KartStats:
	var path := "%s/%s.tres" % [KART_DIR, id]
	if id != "" and ResourceLoader.exists(path):
		var k := load(path) as KartStats
		if k != null:
			return k
	return load("%s/%s.tres" % [KART_DIR, DEFAULT_KART]) as KartStats


static func load_part(id: String) -> PartData:
	var path := "%s/%s.tres" % [PART_DIR, id]
	if id != "" and ResourceLoader.exists(path):
		return load(path) as PartData
	return null
