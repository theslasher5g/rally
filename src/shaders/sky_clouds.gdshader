shader_type sky;
// Procedural sky: gradient, sun disc with halo, stars at night and ray-marched volumetric cloud
// layer (lit by the sun with self-shadowing and silver lining). The radiance cubemap pass uses a
// cheap version of the same clouds, so reflections and ambient light match the visible sky.
render_mode use_debanding;

uniform vec3 top_color : source_color = vec3(0.12, 0.33, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.70, 0.84, 1.0);
uniform vec3 ground_color : source_color = vec3(0.55, 0.62, 0.68);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform vec3 cloud_shade_color : source_color = vec3(0.48, 0.56, 0.72);
uniform float sun_strength = 1.0;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.55;
uniform float cloud_base = 1100.0;
uniform float cloud_thickness = 700.0;
uniform float cloud_speed = 6.0;
uniform float cloud_density = 1.0;
uniform float star_amount : hint_range(0.0, 1.0) = 0.0;
// Mood set by the track twists (GraphicsFx.set_sky_mood), same names as in sky_pano.
uniform vec3 mood_tint : source_color = vec3(1.0);
uniform float mood_amount : hint_range(0.0, 1.0) = 0.0;
uniform float mood_flash = 0.0;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x),
			mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x),
			mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p, int oct) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < oct; i++) {
		s += a * noise3(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

float cloud_dens(vec3 p, int oct) {
	float h = clamp((p.y - cloud_base) / cloud_thickness, 0.0, 1.0);
	float shape = smoothstep(0.0, 0.18, h) * smoothstep(1.0, 0.55, h);
	vec3 q = p * 0.00085 + vec3(TIME * cloud_speed * 0.00085, 0.0, TIME * cloud_speed * 0.0003);
	float coverage = noise3(q * 0.35 + 7.0);                // big-scale: clear gaps between clumps
	float d = fbm(q, oct) * 0.75 + coverage * 0.45;
	float thresh = mix(0.95, 0.38, cloud_cover);
	return clamp((d - thresh) * 5.0, 0.0, 1.0) * shape * cloud_density;
}

float hg(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / (4.0 * 3.14159 * pow(1.0 + g2 - 2.0 * g * c, 1.5));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 sun_dir = normalize(LIGHT0_DIRECTION);
	float sun_dot = dot(dir, sun_dir);
	float sun_up = clamp(sun_dir.y * 3.0 + 0.4, 0.0, 1.0);

	// Base gradient.
	vec3 sky_col = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.45));
	// Warm glow around the sun.
	sky_col += sun_color * sun_strength * (pow(max(sun_dot, 0.0), 8.0) * 0.18 + pow(max(sun_dot, 0.0), 64.0) * 0.5);
	vec3 col = sky_col;
	if (up < 0.0) {
		col = mix(horizon_color, ground_color, smoothstep(0.0, -0.25, up));
	}

	// Stars.
	if (star_amount > 0.0 && up > 0.0) {
		vec3 sp = dir * 220.0;
		float s = hash13(floor(sp));
		float tw = 0.75 + 0.25 * sin(TIME * 3.0 + s * 60.0);
		col += vec3(step(0.9965, s) * tw) * star_amount * smoothstep(0.0, 0.25, up);
	}

	// Sun disc (HDR so the glow pass blooms it).
	if (up > -0.02) {
		col += sun_color * sun_strength * smoothstep(0.9993, 0.9998, sun_dot) * 14.0;
	}

	// Volumetric clouds.
	if (up > 0.015) {
		int steps = AT_CUBEMAP_PASS ? 8 : 26;
		int oct = AT_CUBEMAP_PASS ? 3 : 5;
		float t0 = cloud_base / up;
		float t1 = (cloud_base + cloud_thickness) / up;
		float dt = (t1 - t0) / float(steps);
		float jitter = AT_CUBEMAP_PASS ? 0.5 : fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
		float trans = 1.0;
		vec3 acc = vec3(0.0);
		float phase = mix(hg(sun_dot, 0.15), hg(sun_dot, 0.78), 0.45) * 4.0;
		vec3 amb_top = mix(horizon_color, top_color, 0.6) * 1.15;
		for (int i = 0; i < steps; i++) {
			float t = t0 + (float(i) + jitter) * dt;
			vec3 p = dir * t;
			float d = cloud_dens(p, oct);
			if (d > 0.01) {
				// Two taps towards the sun give self-shadowing.
				float ls = 0.0;
				if (!AT_CUBEMAP_PASS) {
					ls += cloud_dens(p + sun_dir * 90.0, 3);
					ls += cloud_dens(p + sun_dir * 260.0, 3);
				} else {
					ls = d * 1.5;
				}
				float lit = exp(-ls * 1.6);
				float h = clamp((p.y - cloud_base) / cloud_thickness, 0.0, 1.0);
				vec3 amb = mix(cloud_shade_color, amb_top, h);
				vec3 light = sun_color * sun_strength * lit * (0.55 + phase) * sun_up + amb * 0.75;
				float a = d * dt * 0.0042;
				float ext = 1.0 - exp(-a * 4.0);
				acc += trans * ext * light;
				trans *= 1.0 - ext;
				if (trans < 0.02) {
					break;
				}
			}
		}
		// Distant clouds melt into the horizon haze.
		float haze = 1.0 - exp(-t0 * 0.00022);
		float vis = smoothstep(0.015, 0.14, up);
		vec3 cloud_rgb = mix(acc, horizon_color * (1.0 - trans), clamp(haze * 0.75, 0.0, 1.0));
		float cover = (1.0 - trans) * vis;
		col = mix(col, cloud_rgb / max(1.0 - trans, 0.001), cover);
	}
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, mood_tint * (0.15 + luma), mood_amount);
	COLOR = col + vec3(0.6, 0.7, 1.0) * mood_flash;
}
