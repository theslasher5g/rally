shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Stylised water of the farm (ford, brook, ponds): glossy surface, travelling ripples,
// sky-blue fresnel sheen and small white glints on the wave crests, like Astra's preview renders.

uniform vec4 shallow_color : source_color = vec4(0.36, 0.72, 0.76, 1.0);
uniform vec4 deep_color : source_color = vec4(0.07, 0.33, 0.45, 1.0);
uniform vec4 sky_color : source_color = vec4(0.62, 0.82, 0.95, 1.0);
uniform float ripple_scale = 0.9;
uniform float ripple_strength = 0.22;
uniform float flow_speed = 0.35;
uniform vec2 flow_dir = vec2(0.0, -1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Height field made of a few crossing sine waves; returns height in x and gradient in yz.
vec3 waves(vec2 p, float t) {
	vec2 d1 = normalize(vec2(1.0, 0.35));
	vec2 d2 = normalize(vec2(-0.6, 1.0));
	vec2 d3 = normalize(vec2(0.2, -1.0));
	float a1 = dot(p, d1) * 2.3 * ripple_scale + t * 1.1;
	float a2 = dot(p, d2) * 3.7 * ripple_scale - t * 1.4;
	float a3 = dot(p, d3) * 6.1 * ripple_scale + t * 2.0;
	float h = sin(a1) * 0.5 + sin(a2) * 0.3 + sin(a3) * 0.2;
	vec2 g = d1 * cos(a1) * 0.5 * 2.3 + d2 * cos(a2) * 0.3 * 3.7 + d3 * cos(a3) * 0.2 * 6.1;
	return vec3(h, g * ripple_scale);
}

void fragment() {
	float t = TIME;
	vec2 p = wpos.xz + flow_dir * t * flow_speed;
	vec3 w = waves(p, t);
	vec3 wn = normalize(vec3(-w.y * ripple_strength, 1.0, -w.z * ripple_strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 body = mix(shallow_color.rgb, deep_color.rgb, clamp(0.5 - w.x * 0.25, 0.0, 1.0));
	float glint = smoothstep(0.78, 1.0, w.x * 0.5 + 0.5 + sin(p.x * 9.0 + p.y * 7.0 + t * 3.0) * 0.12);
	ALBEDO = mix(body, sky_color.rgb, fres * 0.65) + vec3(glint * 0.35);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	EMISSION = body * 0.08;
}
