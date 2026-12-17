class_name ComicBackdrop
extends Control
## Animated comic background: sunburst rays and a halftone dot field. Pure drawing, no assets.

@export var ray_color_a := Color(0.95, 0.55, 0.12)
@export var ray_color_b := Color(0.85, 0.38, 0.1)
@export var dot_color := Color(0.0, 0.0, 0.0, 0.14)
@export var ray_count := 18
@export var rotate_speed := 0.03

var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var rect := get_rect()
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
