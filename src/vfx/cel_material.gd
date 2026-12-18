class_name CelMaterial
extends RefCounted
## Builds cel-shaded materials (with inverted-hull outline pass) for karts and props.

const CEL_SHADER := preload("res://src/shaders/cel.gdshader")
const OUTLINE_SHADER := preload("res://src/shaders/outline.gdshader")


static func make_outline(width := 0.022, color := Color(0.06, 0.04, 0.03)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = OUTLINE_SHADER
	m.set_shader_parameter("outline_width", width)
	m.set_shader_parameter("outline_color", color)
	return m


## Solid-color cel material (placeholder models, graybox props).
static func make_solid(color: Color, outline_width := 0.022) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CEL_SHADER
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("use_textures", false)
	m.next_pass = make_outline(outline_width)
	return m


## Textured PBR cel material for a kart: albedo + normal + ORM maps and a dirt mask.
static func make_kart(albedo: Texture2D, normal: Texture2D, orm: Texture2D, dirt_mask: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CEL_SHADER
	m.set_shader_parameter("use_textures", true)
	m.set_shader_parameter("albedo_tex", albedo)
	m.set_shader_parameter("normal_tex", normal)
	m.set_shader_parameter("orm_tex", orm)
	m.set_shader_parameter("dirt_mask", dirt_mask)
	m.next_pass = make_outline()
	return m


## Adds a thin comic outline (inverted hull as material overlay) to every mesh below `root`
## without touching its own materials. Used for drivers and items; the track stays outline-free.
static func add_outline(root: Node, width := 0.02, color := Color(0.06, 0.04, 0.03)) -> void:
	if root == null:
		return
	var outline := make_outline(width, color)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = outline


## Applies `material` to every MeshInstance3D below `root`.
static func apply_to_meshes(root: Node, material: Material) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = material
