shader_type canvas_item;
// Comic impact frame: ink-edged white wedges shoot in from the screen edge and halftone dots fill
// the corners. The middle of the picture stays clear. Strength = alpha of the ColorRect.

uniform float aspect = 1.78;
uniform float seed = 0.0;

float hash(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.5453);
}

void fragment() {
	float strength = COLOR.a;
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float r = length(p) / (0.5 * length(vec2(aspect, 1.0)));
	float turn = (atan(p.y, p.x) + PI) / TAU * 26.0;
	float id = mod(floor(turn), 26.0);
	float across = abs(fract(turn) - 0.5) * 2.0;
	// Each wedge has its own inner tip; it gets wider towards the edge.
	float tip = mix(0.95, 0.42, strength) + 0.28 * hash(id + seed);
	float width = clamp((r - tip) / 0.5, 0.0, 1.0);
	float wedge = 1.0 - smoothstep(width - 0.05, width, across);
	float ink = 1.0 - smoothstep(width + 0.07, width + 0.12, across);
	wedge *= step(tip, r);
	ink *= step(tip - 0.02, r);
	vec2 cell = fract(p * 46.0) - 0.5;
	float dots = step(length(cell), 0.55 * smoothstep(0.55, 1.1, r) * strength);
	vec3 col = mix(vec3(1.0, 0.82, 0.15), vec3(0.05, 0.03, 0.06), ink);
	col = mix(col, vec3(1.0), wedge);
	COLOR = vec4(col, max(max(wedge, ink) * min(strength * 1.6, 0.9), dots * 0.55 * strength));
}
