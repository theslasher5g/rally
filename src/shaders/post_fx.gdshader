shader_type canvas_item;
// Full-screen finishing pass drawn below the HUD: vignette, light chromatic aberration at the
// edges, sun-side warm lift and fine film grain. All values subtle on purpose (comic look stays).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float vignette : hint_range(0.0, 1.0) = 0.38;
uniform float aberration : hint_range(0.0, 0.01) = 0.0009;
uniform float grain : hint_range(0.0, 0.1) = 0.018;
uniform vec3 shadow_tint : source_color = vec3(0.92, 0.97, 1.08);
uniform vec3 highlight_tint : source_color = vec3(1.06, 1.02, 0.94);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec2 off = c * r2 * aberration * 14.0;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	// Split toning: cool shadows, warm highlights.
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col *= mix(shadow_tint, highlight_tint, smoothstep(0.15, 0.85, l));
	col *= 1.0 - vignette * smoothstep(0.12, 0.62, r2) ;
	col += (hash12(FRAGCOORD.xy + fract(TIME) * 100.0) - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
