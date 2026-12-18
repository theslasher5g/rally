shader_type canvas_item;
// Heat haze: wobbles the screen a little, strongest near the horizon (upper-middle of the picture)
// and fading out towards the bottom where the kart is.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	float band = smoothstep(0.25, 0.55, uv.y) * (1.0 - smoothstep(0.62, 0.9, uv.y));
	float t = TIME;
	float w = sin(uv.y * 90.0 + t * 3.1) * 0.6 + sin(uv.y * 41.0 - t * 2.3 + uv.x * 12.0) * 0.4;
	vec2 off = vec2(w * 0.0035, cos(uv.x * 70.0 + t * 2.0) * 0.0012) * strength * band;
	COLOR = vec4(texture(screen_tex, uv + off).rgb, 1.0);
}
