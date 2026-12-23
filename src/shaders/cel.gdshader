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
// 1 = fresh, glossy mud, 0 = dried and matt (driven by KartFx).
uniform float dirt_wet : hint_range(0.0, 1.0) = 0.0;
// 1 = paint is dripping wet (rain, ford): glossier and slightly darker.
uniform float paint_wet : hint_range(0.0, 1.0) = 0.0;
uniform float highlight_strength : hint_range(0.0, 2.0) = 0.8;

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
	// The closed coat stays on the lower part, but climbs once the kart is really caked in mud.
	float cover = dirt_cover_top + 0.35 * smoothstep(0.55, 1.0, dirt_amount);
	d *= 1.0 - smoothstep(cover * 0.6, cover, h);
	// Single splashes thrown up onto the bodywork.
	vec3 ps = p * 2.3 + vec3(0.37, 0.11, 0.53);
	float speck = texture(dirt_mask, ps.xz).r * n.y + texture(dirt_mask, ps.xy).r * n.z + texture(dirt_mask, ps.zy).r * n.x;
	speck /= (n.x + n.y + n.z);
	float speck_cut = mix(0.92, 0.62, dirt_amount) + 0.22 * h;
	d = max(d, smoothstep(speck_cut, speck_cut + 0.06, speck) * smoothstep(0.05, 0.3, dirt_amount));

	// Mud has thickness: bump the normal along the coat's edges and lumps.
	float thick = d * (0.4 + 0.6 * m) * 0.02;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dFdx(thick) * r1 + dFdy(thick) * r2);
	vec3 bumped = abs(det) * NORMAL - grad;
	if (dirt_amount > 0.01 && dot(bumped, bumped) > 1e-18) {
		NORMAL = normalize(bumped);
	}

	vec3 mud = dirt_color.rgb * (0.7 + 0.5 * m) * mix(1.1, 0.72, dirt_wet);
	ALBEDO = mix(col * (1.0 - 0.15 * paint_wet), mud, d);
	ROUGHNESS = mix(mix(orm.g, orm.g * 0.35, paint_wet), mix(0.95, 0.28, dirt_wet), d);
	METALLIC = mix(orm.b, 0.0, d);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.5;
}

void light() {
	// LIGHT_COLOR already contains a factor PI (Godot convention), so it is divided out here;
	// 1.35 keeps the karts a little brighter than the track.
	vec3 energy = LIGHT_COLOR / PI * 1.35;
	float raw = dot(NORMAL, LIGHT);
	if (!LIGHT_IS_DIRECTIONAL) {
		// Lamps, headlights, sparks: banded too, but without the shadow floor. Otherwise they would
		// brighten faces turned away from them and pop at the edge of their range.
		float b = smoothstep(0.02, 0.10, raw) * 0.55 + smoothstep(0.45, 0.53, raw) * 0.45;
		DIFFUSE_LIGHT += energy * ATTENUATION * b;
	} else {
		float ndl = raw * ATTENUATION;
		float s1 = smoothstep(band1 - 0.03, band1 + 0.03, ndl);
		float s2 = smoothstep(band2 - 0.03, band2 + 0.03, ndl);
		float lit = mix(mix(0.30, 0.68, s1), 1.0, s2);

		// Comic halftone dots inside the darkest band; same size on every resolution.
		float cell = halftone_size * max(VIEWPORT_SIZE.y / 1080.0, 0.5);
		vec2 g = fract(FRAGCOORD.xy / cell) - 0.5;
		float dots = step(length(g), 0.30);
		lit *= 1.0 - (1.0 - s1) * 0.22 * (1.0 - dots);

		vec3 tint = mix(shade_tint * 0.7, vec3(1.0), lit);
		DIFFUSE_LIGHT += energy * tint * lit;

		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		SPECULAR_LIGHT += energy * rim * rim_strength * smoothstep(0.0, 0.3, ndl);
	}
	// Hard-edged comic highlight: crisp on paint and wet mud, gone on dry dirt and rubber.
	float gloss = 1.0 - ROUGHNESS;
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	float spot = smoothstep(0.42, 0.58, pow(nh, exp2(3.0 + 6.0 * gloss)));
	SPECULAR_LIGHT += energy * ATTENUATION * spot * gloss * gloss * highlight_strength * step(0.0, raw);
}
