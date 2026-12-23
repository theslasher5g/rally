shader_type sky;
// Panorama sky of the finished tracks plus everything the twists need: mood tint (night, storm,
// flood), stars, aurora curtains and lightning. No TIME on purpose: that would re-render the
// reflection cubemap every frame; `aurora_time` is only advanced on tracks with an aurora.
render_mode use_debanding;

uniform sampler2D panorama : source_color, filter_linear, hint_default_black;
uniform vec3 mood_tint : source_color = vec3(1.0);
uniform float mood_amount : hint_range(0.0, 1.0) = 0.0;
uniform float mood_flash = 0.0;
uniform float star_amount : hint_range(0.0, 1.0) = 0.0;
uniform float aurora_amount : hint_range(0.0, 1.0) = 0.0;
uniform float aurora_time = 0.0;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash13(vec3(i, 1.0));
	float b = hash13(vec3(i + vec2(1.0, 0.0), 1.0));
	float c = hash13(vec3(i + vec2(0.0, 1.0), 1.0));
	float d = hash13(vec3(i + vec2(1.0, 1.0), 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void sky() {
	vec3 col = texture(panorama, SKY_COORDS).rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, mood_tint * (0.15 + luma), mood_amount);
	float up = EYEDIR.y;
	if (star_amount > 0.0 && up > 0.02) {
		// Only in the dark parts of the picture, so clouds and hills cover the stars.
		float dark = 1.0 - smoothstep(0.02, 0.22, dot(col, vec3(0.333)));
		float s = hash13(floor(EYEDIR * 240.0));
		col += vec3(0.9, 0.95, 1.0) * step(0.9968, s) * (0.4 + 0.6 * fract(s * 7919.0)) * star_amount * dark
				* smoothstep(0.02, 0.25, up);
	}
	if (aurora_amount > 0.0 && up > 0.03) {
		// Curtains on a plane high above: folded noise bands, fine vertical rays, green to violet.
		vec2 p = EYEDIR.xz / (up + 0.18);
		float warp = vnoise(p * 0.9 + vec2(aurora_time * 0.05, 0.0)) * 2.4;
		float band = abs(sin(p.x * 1.1 + warp + aurora_time * 0.08) + 0.35 * sin(p.y * 1.9 - warp));
		float curtain = pow(clamp(1.0 - band, 0.0, 1.0), 2.5);
		float rays = 0.55 + 0.45 * vnoise(vec2(p.x * 14.0 + warp * 4.0, p.y * 1.5 + aurora_time * 0.4));
		vec3 tone = mix(vec3(0.15, 1.0, 0.55), vec3(0.6, 0.25, 1.0), smoothstep(0.2, 0.75, up + 0.15 * warp - 0.15));
		col += tone * curtain * rays * aurora_amount * smoothstep(0.03, 0.22, up) * 0.9;
	}
	COLOR = col + vec3(0.6, 0.7, 1.0) * mood_flash * (0.5 + luma);
}
