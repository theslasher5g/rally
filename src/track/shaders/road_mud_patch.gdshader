shader_type spatial;
// Gravel road with blotches of wet mud. The mask is the same MudPatchMap the physics uses.

uniform sampler2D gravel_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D patch_mask : filter_linear, repeat_disable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normals = false;
uniform vec4 gravel_tint : source_color = vec4(1.0);
uniform vec4 mud_tint : source_color = vec4(0.62, 0.45, 0.30, 1.0);
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(1.0);
uniform float gravel_roughness = 0.9;
uniform float mud_roughness = 0.28;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;   // weather: darker, glossier, puddles

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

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
	float rough = mix(gravel_roughness, mud_roughness, m);
	if (use_normals) {
		vec3 go = texture(gravel_orm, UV).rgb;
		vec3 mo = texture(mud_orm, UV).rgb;
		AO = mix(go.r, mo.r, m);
		AO_LIGHT_AFFECT = 0.6;
		rough *= mix(0.55 + go.g * 0.5, 0.8 + mo.g * 0.3, m);
		NORMAL_MAP = mix(texture(gravel_normal, UV).rgb, texture(mud_normal, UV).rgb, m);
		NORMAL_MAP_DEPTH = mix(1.0, 1.3, m);
	}
	float pn = vnoise(wpos.xz * 0.35) * 0.7 + vnoise(wpos.xz * 1.1) * 0.3;
	// Deep mud is never dry: glossy, slightly darker wet film in irregular blotches.
	float slick = smoothstep(0.6, 0.95, m) * smoothstep(0.38, 0.6, pn) * (1.0 - step(0.5, mud_roughness));   // sand & co. use this shader too: stay matt
	ALBEDO *= 1.0 - 0.22 * slick;
	rough = mix(rough, 0.2, slick * 0.85);
	float puddle = smoothstep(0.5, 0.9, wetness) * smoothstep(0.55, 0.75, 0.6 * m + 0.75 * pn);
	ALBEDO *= 1.0 - 0.35 * wetness - 0.25 * puddle;
	rough = mix(rough, rough * 0.5, wetness);
	ROUGHNESS = clamp(mix(rough, 0.05, puddle), 0.05, 1.0);
	SPECULAR = mix(mix(0.3, 0.7, m), 0.9, max(puddle, wetness * 0.4));
}
