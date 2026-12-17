class_name MirrorFx
extends CanvasLayer
## Mirror mode: flips the rendered 3D image horizontally (below the HUD layer). Steering is
## inverted on the kart (`KartBody.mirror_steer`), so the track behaves like its mirror image.

func _ready() -> void:
	layer = 0
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
void fragment() {
	COLOR = texture(screen_tex, vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	add_child(rect)
