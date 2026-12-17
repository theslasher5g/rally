shader_type canvas_item;
// Radial comic speedlines around the screen edge. `intensity` 0..1.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.85);
uniform float aspect = 1.78;
uniform float line_count = 72.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= aspect;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	float bin = floor((a + 3.14159265) / 6.2831853 * line_count);
	float f = fract((a + 3.14159265) / 6.2831853 * line_count);
	float h = hash(bin + floor(TIME * 24.0) * 13.0);
	float line = smoothstep(0.0, 0.25, f) * smoothstep(1.0, 0.75, f);
	float present = step(1.0 - 0.45 * (0.4 + 0.6 * intensity), h);
	float radial = smoothstep(0.38, 0.85, r / (0.5 * aspect));
	float alpha = line * present * radial * intensity;
	COLOR = vec4(line_color.rgb, alpha * line_color.a);
}
