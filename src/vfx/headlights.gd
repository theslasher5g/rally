class_name Headlights
extends Node3D
## Two kart headlights: a spot light on the road, glowing lenses and a faint volumetric-looking
## beam. Only active on dark tracks (see `level`). The real spot light is limited to the local
## player's kart; bots get lenses and beams only, which keeps the light count low.

## 0 = off (day). Set per race by TrackDefs.apply_environment.
static var level := 0.0

const LENS_X := 0.42
const LENS_Y := 0.42
const LENS_Z := -1.05

var with_spot := false
var _lights: Array[SpotLight3D] = []


static func level_for_tod(tod: StringName) -> float:
	match tod:
		&"night":
			return 1.0
		&"fog":
			return 0.6
		&"dusk":
			return 0.3
	return 0.0


## Adds headlights to `kart_root` when the current track is dark; returns the node or null.
static func attach(kart_root: Node3D, spot: bool) -> Headlights:
	if level <= 0.0:
		return null
	var h := Headlights.new()
	h.name = "Headlights"
	h.with_spot = spot
	kart_root.add_child(h)
	return h


func _ready() -> void:
	var warm := Color(1.0, 0.95, 0.78)
	for side in [-1.0, 1.0]:
		var lens := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		lens.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = warm
		mat.emission_enabled = true
		mat.emission = warm
		mat.emission_energy_multiplier = 2.5
		lens.material_override = mat
		lens.position = Vector3(LENS_X * side, LENS_Y, LENS_Z)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lens)
		var beam := LightShafts.beam(16.0, 0.12, 2.4, Color(1.0, 0.93, 0.72), 0.32 * level, 0.25)
		beam.position = Vector3.ZERO
		var origin := Node3D.new()
		origin.position = Vector3(LENS_X * side, LENS_Y, LENS_Z)
		origin.rotation_degrees = Vector3(-4.0, side * 2.0, 0.0)
		origin.add_child(beam)
		add_child(origin)
		if with_spot:
			var sp := SpotLight3D.new()
			sp.position = Vector3(LENS_X * side, LENS_Y, LENS_Z)
			sp.rotation_degrees = Vector3(-7.0, side * 2.0, 0.0)
			sp.light_color = warm
			sp.light_energy = 6.0 * level
			sp.spot_range = 38.0
			sp.spot_angle = 34.0
			sp.spot_attenuation = 0.8
			sp.shadow_enabled = false
			add_child(sp)
			_lights.append(sp)

