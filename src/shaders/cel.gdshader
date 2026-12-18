shader_type spatial;
// MUD RUSH cel shader: 3 light bands, halftone dots in shadow, rim light and
// object-space dirt accumulation (bottom-up, driven by a grayscale dirt mask).

uniform bool use_textures = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

uniform sampler2D dirt_mask : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 dirt_color : source_color = vec4(0.35, 0.22, 0.12, 1.0);
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dirt_height_min = 0.0;
uniform float dirt_height_max = 0.8;
uniform float dirt_mask_scale = 1.6;
// Dirt only reaches up to this fraction of the height range (lower half of the kart).
uniform float dirt_cover_top : hint_range(0.1, 1.0) = 0.5;

uniform vec3 shade_tint : source_color = vec3(0.45, 0.40, 0.65);
uniform float band1 = 0.30;
uniform float band2 = 0.72;
uniform float halftone_size = 7.0;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.35;

varying vec3 obj_pos;
varying vec3 obj_normal;

void vertex() {
	obj_pos = VERTEX;
	obj_normal = NORMAL;
}

void fragment() {
	vec3 col = base_color.rgb;
	vec3 orm = vec3(1.0, 0.8, 0.0);
	if (use_textures) {
		col *= texture(albedo_tex, UV).rgb;
		orm = texture(orm_tex, UV).rgb;
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}

	// Dirt: triplanar sample of the mask in object space, dirtier towards the bottom.
	vec3 n = abs(normalize(obj_normal)) + vec3(0.0001);
	vec3 p = obj_pos * dirt_mask_scale;
	float m = texture(dirt_mask, p.xz).r * n.y + texture(dirt_mask, p.xy).r * n.z + texture(dirt_mask, p.zy).r * n.x;
	m /= (n.x + n.y + n.z);
	float h = clamp((obj_pos.y - dirt_height_min) / max(dirt_height_max - dirt_height_min, 0.001), 0.0, 1.0);
	// Strongest at wheels and sills, fading out towards dirt_cover_top; never above it.
	float level = dirt_amount * 1.3 - h * 0.9;
	float threshold = 1.0 - m;
	float d = smoothstep(threshold - 0.08, threshold + 0.08, level) * smoothstep(0.0, 0.05, dirt_amount);
	d *= 1.0 - smoothstep(dirt_cover_top * 0.6, dirt_cover_top, h);

	ALBEDO = mix(col, dirt_color.rgb, d);
	ROUGHNESS = mix(orm.g, 0.95, d);
	METALLIC = mix(orm.b, 0.0, d);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.5;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * ATTENUATION;
	float s1 = smoothstep(band1 - 0.03, band1 + 0.03, ndl);
	float s2 = smoothstep(band2 - 0.03, band2 + 0.03, ndl);
	float lit = mix(mix(0.30, 0.68, s1), 1.0, s2);

	// Comic halftone dots inside the darkest band.
	vec2 g = fract(FRAGCOORD.xy / halftone_size) - 0.5;
	float dots = step(length(g), 0.30);
	lit *= 1.0 - (1.0 - s1) * 0.22 * (1.0 - dots);

	vec3 tint = mix(shade_tint * 0.7, vec3(1.0), lit);
	DIFFUSE_LIGHT += LIGHT_COLOR * tint * lit * 0.9;

	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	SPECULAR_LIGHT += LIGHT_COLOR * rim * rim_strength * smoothstep(0.0, 0.3, ndl);
}
