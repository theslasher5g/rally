shader_type canvas_item;
// Rain drops on the camera lens: two layers of drops that swell, slide down and refract the
// picture behind them. `strength` 0..1 sets how many cells carry a drop.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// xy = refraction offset, z = drop mask
vec3 drops(vec2 uv, float cells, float t) {
	vec2 g = uv * vec2(cells, cells * 0.55);
	float column = floor(g.x);
	g.y -= t * (0.12 + 0.22 * hash(vec2(column, 3.0)));
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(id);
	float life = fract(t * 0.18 + h * 7.0);
	float size = (0.10 + 0.16 * hash(id + 9.0)) * smoothstep(0.0, 0.15, life) * (1.0 - smoothstep(0.75, 1.0, life));
	vec2 centre = (vec2(hash(id + 1.7), hash(id + 4.3)) - 0.5) * 0.45;
	vec2 d = f - centre;
	d.y *= 0.75;
	float mask = smoothstep(size, size * 0.75, length(d)) * step(h, strength * 0.4) * step(0.01, size);
	return vec3(d, mask);
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 uv = SCREEN_UV * vec2(aspect, 1.0);
	vec3 a = drops(uv, 11.0, TIME);
	vec3 b = drops(uv + 3.7, 23.0, TIME * 1.3);
	vec3 drop = a.z > b.z ? a : b;
	// The view ahead stays clear: drops thin out towards the middle of the screen.
	float edge = smoothstep(0.12, 0.45, length((SCREEN_UV - 0.5) * vec2(1.0, 0.85)));
	float mask = drop.z * edge;
	vec3 col = texture(screen_tex, SCREEN_UV - drop.xy * 0.22 * mask).rgb;
	col += mask * smoothstep(0.02, 0.16, -drop.x - drop.y) * 0.22;
	COLOR = vec4(col, mask);
}
