class_name AstraLook
## Per-track light values from Astra's render notes (docs/ASTRA_LOOK.md). Relative to the farm
## reference (sun 2.45, sky 1.48, EV +0.10) they scale the in-game sun, ambient and exposure.

const REF_SUN := 2.45
const REF_SKY := 1.48
const REF_EV := 0.10

## id -> [sun_w, Color sun, sky_strength, ev]
const TABLE := {
	&"glacier": [2.15, Color(0.94, 0.97, 1), 1.50, +0.15],
	&"volcano": [2.6, Color(1, 0.78, 0.58), 1.40, +0.10],
	&"farm": [2.45, Color(1, 0.9, 0.74), 1.48, +0.10],
	&"canyon": [2.5, Color(1, 0.84, 0.65), 1.46, +0.10],
	&"jungle": [2.23, Color(1, 0.91, 0.77), 1.51, +0.12],
	&"coast": [2.52, Color(1, 0.93, 0.84), 1.50, +0.09],
	&"quarry": [2.32, Color(1, 0.84, 0.66), 1.46, +0.13],
	&"village": [2.22, Color(1, 0.86, 0.66), 1.50, +0.14],
	&"harbor": [0, Color(1, 0.86, 0.66), 1.12, +0.19],
	&"nordic": [0.76, Color(0.75, 0.86, 1), 1.26, +0.18],
	&"savanna": [2.48, Color(1, 0.76, 0.55), 1.46, +0.11],
	&"city": [2.42, Color(1, 0.92, 0.87), 1.48, +0.12],
	&"cave": [0, Color(1, 0.86, 0.66), 1.02, +0.17],
	&"funfair": [0, Color(1, 0.86, 0.66), 0.52, +0.17],
	&"city_night": [0, Color(0.71, 0.82, 1), 1.04, +0.20],
	&"quarry_floodlight": [0, Color(0.71, 0.82, 1), 1.07, +0.20],
	&"village_fog": [0.36, Color(0.84, 0.93, 1), 1.55, +0.12],
	&"frozen_lake": [2.64, Color(1, 0.9, 0.78), 1.45, +0.12],
	&"ski_resort": [2.64, Color(1, 0.92, 0.82), 1.4, +0.1],
}
const FOG_VILLAGE := Color("#bbd4ed")
const FOG_VILLAGE_DENSITY := 0.0035


## Applies Astra's values on top of the base look. `day` = sun-lit track (full set), otherwise only a
## weak sun (nordic, village_fog) gets her colour and strength.
static func apply(id: StringName, env: Environment, sun: DirectionalLight3D, day: bool) -> void:
	if not TABLE.has(id):
		return
	var e: Array = TABLE[id]
	var sun_w: float = e[0]
	if sun_w > 0.0:
		var dir := Vector3(0.68, -0.76, -0.47).normalized()   # rays, Godot axes
		sun.basis = Basis.looking_at(dir, Vector3.UP)
		sun.light_color = e[1]
		sun.light_energy = 0.85 * sun_w / REF_SUN
	if day:
		var sky_ratio: float = float(e[2]) / REF_SKY
		env.ambient_light_energy = 0.45 * sky_ratio
		env.background_energy_multiplier = 0.62 * sky_ratio
		env.tonemap_exposure = 0.72 * pow(2.0, float(e[3]) - REF_EV)
		env.fog_enabled = false
	if id == &"village_fog":
		env.fog_enabled = true
		env.fog_light_color = FOG_VILLAGE
		env.fog_density = FOG_VILLAGE_DENSITY
