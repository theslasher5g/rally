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

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / wind_height, 0.0, 1.0);
	float bend = h * h;
	float ph = wp.x * 0.31 + wp.z * 0.23;
	float gust = sin(TIME * wind_speed + ph) + 0.5 * sin(TIME * wind_speed * 2.3 + ph * 1.7);
	VERTEX.x += gust * wind_strength * bend;
	VERTEX.z += cos(TIME * wind_speed * 0.8 + ph) * wind_strength * 0.6 * bend;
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
