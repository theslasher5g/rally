shader_type spatial;
render_mode cull_disabled;
// Windshader for the "*_foliage" materials of the farm props: leaves, corn, meadow grass sway
// stronger towards the top and the phase depends on the world position (travelling gusts).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.85;
uniform bool use_cut = false;
uniform float alpha_cut = 0.5;
uniform float wind_strength = 0.14;
uniform float wind_speed = 1.7;
uniform float wind_height = 4.0;
// Karts pushing through the plants: xyz = world position, w = speed (m/s); w < 0 = unused slot.
uniform vec4 karts[8];
uniform float kart_radius = 2.4;
uniform float gust_scale = 1.0;   // >1 = stronger wind (set by the weather)

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / wind_height, 0.0, 1.0);
	float bend = h * h;
	float ph = wp.x * 0.31 + wp.z * 0.23;
	// slow large-scale wind waves rolling over the meadow plus fast flutter
	float wave = sin(TIME * 0.45 + wp.x * 0.05 + wp.z * 0.035) * 0.5 + 0.5;
	float amp = wind_strength * gust_scale * (0.7 + 0.8 * wave);
	float gust = sin(TIME * wind_speed + ph) + 0.5 * sin(TIME * wind_speed * 2.3 + ph * 1.7);
	vec3 off = vec3(gust * amp * bend, 0.0, cos(TIME * wind_speed * 0.8 + ph) * amp * 0.6 * bend);

	// kart interaction: plants within reach are pushed away from the kart and flattened
	vec3 vw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	for (int i = 0; i < 8; i++) {
		vec4 k = karts[i];
		if (k.w < 0.0) {
			continue;
		}
		vec2 d = vw.xz - k.xz;
		float dist = length(d);
		float reach = kart_radius + clamp(k.w, 0.0, 30.0) * 0.04;
		float f = smoothstep(reach, 0.0, dist) * step(abs(vw.y - k.y), 3.0);
		vec2 dir = dist > 0.001 ? d / dist : vec2(1.0, 0.0);
		float push = f * (0.5 + 0.5 * h) * h * wind_height * 0.55;
		off.x += dir.x * push;
		off.z += dir.y * push;
		off.y -= f * h * wind_height * 0.25;   // pressed down
	}
	// world offset -> model space (handles rotated / scaled props)
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * off);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	ALBEDO = t.rgb * albedo.rgb;
	ROUGHNESS = roughness;
	BACKLIGHT = ALBEDO * 0.35;   // sun shining through leaves
	if (use_cut) {
		ALPHA = t.a * albedo.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	}
}
