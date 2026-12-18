class_name LightShafts
extends RefCounted
## Builders for additive light-shaft meshes: sun rays through tree canopies, lamp cones at night
## and kart headlight beams. Purely visual (no collision, no shadows).

const SHADER_PATH := "res://src/shaders/light_shaft.gdshader"
static var _shader: Shader


static func material(color: Color, intensity: float, streaks := 0.5, flicker := 0.0) -> ShaderMaterial:
	if _shader == null:
		_shader = load(SHADER_PATH)
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("shaft_color", color)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("streaks", streaks)
	m.set_shader_parameter("flicker", flicker)
	return m


## Open cone/cylinder whose narrow end sits at the node origin and which points along -Z
## (so it can be parented to a light and aimed like it). `r0` = radius at the source, `r1` at the far end.
static func beam(length: float, r0: float, r1: float, color: Color, intensity: float,
		streaks := 0.5, flicker := 0.0) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r0
	cm.height = length
	cm.radial_segments = 20
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = material(color, intensity, streaks, flicker)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cylinder runs along +Y with the bottom (r0, UV.y = 1) at -h/2. Rotating by -90 degrees about X
	# puts the source at the origin and the far end along -Z.
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.position = Vector3(0.0, 0.0, -length * 0.5)
	return mi


## A tilted sun ray from `top` down to the ground at `top + dir * length`.
static func sun_ray(top: Vector3, dir: Vector3, length: float, width: float, color: Color,
		intensity: float) -> Node3D:
	var mi := beam(length, width * 0.6, width, color, intensity, 0.7)
	var holder := Node3D.new()
	holder.add_child(mi)
	holder.position = top
	holder.basis = Basis.looking_at(dir.normalized(), Vector3.UP)
	return holder


## Soft downward cone below a lamp head (night tracks).
static func lamp_cone(head: Vector3, height: float, radius: float, color: Color) -> Node3D:
	var mi := beam(height, 0.25, radius, color, 0.55, 0.15, 0.0)
	var holder := Node3D.new()
	holder.add_child(mi)
	holder.position = head
	holder.basis = Basis.looking_at(Vector3.DOWN, Vector3.FORWARD)
	return holder
