class_name Speedometer
extends Control
## Round speed gauge of the race HUD: dark disc, arc from mint to yellow, pink while boosting.

const START_ANGLE := deg_to_rad(140.0)
const SWEEP := deg_to_rad(260.0)
const TICKS := 9

var kart: KartBody
var _shown := 0.0
var _boost := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if kart == null or not is_instance_valid(kart):
		return
	_shown = lerpf(_shown, absf(kart.forward_speed), 1.0 - exp(-12.0 * delta))
	_boost = move_toward(_boost, 1.0 if kart.is_boosting() else 0.0, delta * 5.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c, r, Color(ComicTheme.INK, 0.78), true, -1.0, true)
	draw_arc(c, r - 2.0, 0.0, TAU, 64, Color(ComicTheme.TEAL, 0.6), 3.0, true)
	var top := kart.stats.top_speed if kart != null and is_instance_valid(kart) and kart.stats != null else 38.0
	var fill := clampf(_shown / (top * 1.3), 0.0, 1.0)
	var arc_r := r - 22.0
	draw_arc(c, arc_r, START_ANGLE, START_ANGLE + SWEEP, 48, Color(ComicTheme.MUD_LIGHT, 0.9), 15.0, true)
	if fill > 0.01:
		var tint := ComicTheme.TEAL.lerp(ComicTheme.YELLOW, clampf(fill * 1.25 - 0.25, 0.0, 1.0)).lerp(ComicTheme.RED, _boost)
		draw_arc(c, arc_r, START_ANGLE, START_ANGLE + SWEEP * fill, 48, tint, 15.0 + 5.0 * _boost, true)
	for i in TICKS:
		var dir := Vector2.from_angle(START_ANGLE + SWEEP * i / float(TICKS - 1))
		draw_line(c + dir * (arc_r - 18.0), c + dir * (arc_r - 11.0), Color(ComicTheme.PAPER, 0.6), 2.5, true)
	var font := get_theme_font(&"font", &"TitleLabel")
	_text(font, "%d" % roundi(_shown * 3.6), c + Vector2(0, 20), 62, ComicTheme.PAPER)
	_text(get_theme_default_font(), "km/h", c + Vector2(0, 52), 21, ComicTheme.ICE)


func _text(font: Font, text: String, at: Vector2, font_size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
