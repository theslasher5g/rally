shader_type spatial;
// Inverted-hull outline: used as next_pass of the cel material.
render_mode unshaded, cull_front;

uniform vec4 outline_color : source_color = vec4(0.06, 0.04, 0.03, 1.0);
uniform float outline_width = 0.04;

void vertex() {
	// Finer line up close, thicker far away, so distant karts keep a readable comic contour.
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * outline_width * clamp(dist / 9.0, 0.65, 3.0);
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
