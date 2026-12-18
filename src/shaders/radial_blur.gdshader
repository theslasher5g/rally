shader_type canvas_item;
// Zoom/radial blur towards the screen centre for boost and high speed. `intensity` 0..1.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float strength = 0.06;
uniform float clear_radius = 0.22;

void fragment() {
	vec2 dir = SCREEN_UV - vec2(0.5);
	float d = length(dir);
	float mask = smoothstep(clear_radius, 0.75, d) * intensity;
	vec3 col = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		float s = 1.0 - strength * mask * float(i) / 5.0;
		col += texture(screen_tex, vec2(0.5) + dir * s).rgb;
	}
	COLOR = vec4(col / 6.0, 1.0);
}
