shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Additive light shaft / beam on an open cylinder or cone. UV.y runs 1 (source) -> 0 (far end), as on a Godot CylinderMesh whose bottom is the source.
// Fades towards the far end, at the silhouette (so it reads as volume, not a hard mesh) and
// close to the camera. Faint streaks drift slowly so the beam feels like it hangs in dusty air.

uniform vec4 shaft_color : source_color = vec4(1.0, 0.92, 0.7, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 0.6;
uniform float streaks : hint_range(0.0, 1.0) = 0.5;
uniform float streak_count = 7.0;
uniform float flicker = 0.0;
uniform float near_fade = 3.0;

void fragment() {
	float along = pow(clamp(UV.y, 0.0, 1.0), 1.4);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(facing, 1.6);
	float s = 0.5 + 0.5 * sin(UV.x * 6.2831853 * streak_count + TIME * 0.35 + UV.y * 3.0);
	float streak = mix(1.0, 0.35 + 0.65 * s, streaks);
	float dist = length(VERTEX);
	float cam = smoothstep(0.0, near_fade, dist);
	float fl = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 41.0 + UV.x * 9.0));
	ALBEDO = shaft_color.rgb;
	ALPHA = clamp(along * edge * streak * cam * fl * intensity * shaft_color.a, 0.0, 1.0);
}
