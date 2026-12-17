shader_type spatial;
// Inverted-hull outline: used as next_pass of the cel material.
render_mode unshaded, cull_front;

uniform vec4 outline_color : source_color = vec4(0.06, 0.04, 0.03, 1.0);
uniform float outline_width = 0.022;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
