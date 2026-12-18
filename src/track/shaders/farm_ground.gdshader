shader_type spatial;
// Meadow / verge ground of the farm: the GLB's albedo, normal and ORM maps plus a large-scale tint
// (lush green to dry straw patches) and a second, rotated sample that hides texture tiling.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_normal = false;
uniform bool use_orm = false;
uniform float roughness = 1.0;
uniform float macro_scale = 0.018;
uniform float macro_strength = 0.22;
uniform vec3 dry_color : source_color = vec3(1.12, 1.0, 0.7);
uniform vec3 lush_color : source_color = vec3(0.86, 1.08, 0.82);
// Weather: 0 = dry, 1 = soaked. Wet ground gets darker and glossy, puddles collect in hollows.
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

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
	float n = vnoise(wpos.xz * macro_scale) * 0.65 + vnoise(wpos.xz * macro_scale * 3.1) * 0.35;
	float blend = smoothstep(0.35, 0.65, vnoise(wpos.xz * 0.011 + 7.0));
	vec2 uv2 = vec2(UV.y, -UV.x) * 0.37 + vec2(0.31, 0.57);
	vec3 a = mix(texture(albedo_tex, UV).rgb, texture(albedo_tex, uv2).rgb, blend * 0.5);
	vec3 patch = mix(lush_color, dry_color, n);
	ALBEDO = a * tint.rgb * mix(vec3(1.0), patch, macro_strength * 2.4);
	ALBEDO *= 1.0 - 0.4 * wetness;
	float rough = roughness;
	if (use_orm) {
		vec3 o = texture(orm_tex, UV).rgb;
		rough *= o.g;
		AO = o.r;
		AO_LIGHT_AFFECT = 0.6;
	}
	rough = mix(rough, rough * 0.45, wetness);
	// Puddles: low-frequency noise above a threshold that drops as the ground gets wetter.
	float pn = vnoise(wpos.xz * 0.09) * 0.7 + vnoise(wpos.xz * 0.31) * 0.3;
	float puddle = smoothstep(0.62 - 0.22 * wetness, 0.68 - 0.22 * wetness, pn) * smoothstep(0.35, 0.7, wetness);
	ALBEDO *= 1.0 - 0.35 * puddle;
	ROUGHNESS = clamp(mix(rough, 0.04, puddle), 0.04, 1.0);
	SPECULAR = mix(0.5, 0.9, max(puddle, wetness * 0.5));
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = mix(0.9, 0.05, puddle);
	}
}
