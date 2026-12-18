shader_type spatial;
// Gravel road with blotches of wet mud. The mask is the same MudPatchMap the physics uses.

uniform sampler2D gravel_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D patch_mask : filter_linear, repeat_disable;
uniform vec4 gravel_tint : source_color = vec4(1.0);
uniform vec4 mud_tint : source_color = vec4(0.62, 0.45, 0.30, 1.0);
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(1.0);
uniform float gravel_roughness = 0.9;
uniform float mud_roughness = 0.28;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 muv = clamp((wpos.xz - mask_origin) / mask_size, vec2(0.0), vec2(1.0));
	float m = texture(patch_mask, muv).r;
	vec3 g = texture(gravel_tex, UV).rgb * gravel_tint.rgb;
	vec3 d = texture(mud_tex, UV).rgb * mud_tint.rgb;
	float rim = m * (1.0 - m) * 4.0;
	ALBEDO = mix(g, d, m) * (1.0 - 0.22 * rim);
	ROUGHNESS = mix(gravel_roughness, mud_roughness, m);
	SPECULAR = mix(0.3, 0.7, m);
}
