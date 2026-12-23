class_name ImpactFx
extends RefCounted
## One-shot comic impacts in the world: animated flipbook billboard (explosion, impact star, mud or
## water splash) with a short light flash. Everything frees itself after the animation.

## word of ComicVfx.hit_word -> [sheet, size in metres, seconds, light colour]
const LOOKS := {
	&"boom": ["explosion", 5.0, 0.75, Color(1.0, 0.6, 0.25)],
	&"pow": ["explosion", 4.0, 0.65, Color(1.0, 0.7, 0.3)],
	&"splat": ["mud_splash", 5.0, 0.7, Color.BLACK],
	&"splash": ["water_splash", 5.0, 0.7, Color.BLACK],
}
const DEFAULT_LOOK := ["impact_star", 3.6, 0.45, Color(1.0, 0.9, 0.5)]
const FRAMES := {"impact_star": Vector2i(4, 4)}      # all other sheets are 8 x 4


## Spawns the effect for a hit word (see ComicVfx.HIT_WORDS) at a world position.
static func spawn(parent: Node, world_pos: Vector3, word: StringName) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var look: Array = LOOKS.get(word, DEFAULT_LOOK)
	var path := AssetLoader.vfx_sheet_path(look[0])
	if not AssetLoader.has_asset(path):
		return
	var grid: Vector2i = FRAMES.get(look[0], Vector2i(8, 4))
	var tex: Texture2D = load(path)
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.hframes = grid.x
	sp.vframes = grid.y
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.pixel_size = float(look[1]) / maxf(float(tex.get_height()) / grid.y, 1.0)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.top_level = true
	parent.add_child(sp)
	sp.global_position = world_pos
	var time: float = look[2]
	var tw := sp.create_tween()
	tw.tween_property(sp, "frame", grid.x * grid.y - 1, time).from(0)
	tw.tween_callback(sp.queue_free)
	var glow: Color = look[3]
	if glow == Color.BLACK:
		return
	var light := OmniLight3D.new()
	light.light_color = glow
	light.omni_range = 9.0
	light.light_energy = 6.0
	light.shadow_enabled = false
	sp.add_child(light)
	light.create_tween().tween_property(light, "light_energy", 0.0, time * 0.6)
