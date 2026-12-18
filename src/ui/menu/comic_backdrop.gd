class_name ComicBackdrop
extends Control
## Menu background. Uses Astra's per-menu illustration (assets/ui/ui_bg_<name>.png, full HD, cover-fit,
## slow breathing zoom) plus passing speed lines. Without the texture it falls back to the procedural
## sunburst + halftone dots.

## Name of the background ("main", "mode", ...). Empty = universal ui_menu_bg.png, missing file = procedural fallback.
var bg_name := ""
var _tex: Texture2D

@export var ray_color_a := Color(0.95, 0.55, 0.12)
@export var ray_color_b := Color(0.85, 0.38, 0.1)
@export var dot_color := Color(0.0, 0.0, 0.0, 0.14)
@export var ray_count := 18
@export var rotate_speed := 0.03

var _t := 0.0
## Mud splats that drift upwards: x, phase, speed, size (all 0..1 style seeds, fixed so the menu is calm).
const SPLATS := 16
var _splat_seed: Array[Vector4] = []


func _ready() -> void:
	var path := AssetLoader.ui_path("bg_" + bg_name if bg_name != "" else "menu_bg")
	if AssetLoader.has_asset(path):
		_tex = load(path)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in SPLATS:
		_splat_seed.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.02, 0.06), rng.randf_range(10.0, 34.0)))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var rect := get_rect()
	if _tex != null:
		_draw_texture_cover(rect.size)
		_draw_speed_lines(rect.size)
		return
	var center := rect.size * Vector2(0.62, 0.5)
	var radius := rect.size.length()
	var step := TAU / float(ray_count)
	for i in ray_count:
		var a0 := _t * rotate_speed * TAU + i * step
		var pts := PackedVector2Array([center, center + Vector2.from_angle(a0) * radius,
			center + Vector2.from_angle(a0 + step) * radius])
		draw_colored_polygon(pts, ray_color_a if i % 2 == 0 else ray_color_b)
	# Halftone dots fading toward the top-left corner.
	var spacing := 34.0
	var cols := int(rect.size.x / spacing) + 1
	var rows := int(rect.size.y / spacing) + 1
	for y in rows:
		for x in cols:
			var p := Vector2(x + (y % 2) * 0.5, y) * spacing
			var k := clampf(1.0 - p.distance_to(rect.size) / (rect.size.length() * 0.8), 0.0, 1.0)
			if k > 0.05:
				draw_circle(p, 2.0 + 9.0 * k, dot_color)
	_draw_splats(rect.size)
	_draw_speed_lines(rect.size)


func _draw_splats(sz: Vector2) -> void:
	var mud := Color(ComicTheme.MUD.r, ComicTheme.MUD.g, ComicTheme.MUD.b, 0.55)
	for sd in _splat_seed:
		var y := fposmod(sd.y - _t * sd.z, 1.0)
		var x := sd.x + sin(_t * 0.6 + sd.y * TAU) * 0.02
		var p := Vector2(x * sz.x, y * sz.y)
		var r := sd.w
		draw_circle(p, r + 3.0, ComicTheme.INK)
		draw_circle(p, r, mud)
		draw_circle(p + Vector2(r * 0.5, -r * 0.4), r * 0.35, mud)


func _draw_speed_lines(sz: Vector2) -> void:
	for i in 7:
		var y := fposmod(float(i) * 0.173 + 0.05, 1.0) * sz.y
		var x := fposmod(_t * (260.0 + i * 40.0) + i * 420.0, sz.x + 400.0) - 400.0
		draw_line(Vector2(x, y), Vector2(x + 220.0 + i * 20.0, y), Color(1, 1, 1, 0.16), 4.0)


## Cover-fit with a very slow breathing zoom (1.00 to 1.025) so the illustration is never static.
func _draw_texture_cover(sz: Vector2) -> void:
	var ts := _tex.get_size()
	var k := maxf(sz.x / ts.x, sz.y / ts.y) * (1.0 + 0.0125 * (1.0 + sin(_t * 0.35)))
	var draw_size := ts * k
	draw_texture_rect(_tex, Rect2((sz - draw_size) / 2.0, draw_size), false)
