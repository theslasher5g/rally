class_name ComicBackdrop
extends Control
## Illustrated map behind the menu. All coordinates are in the frame's design space.
var bg_name := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(1920, 1080))
	draw_rect(Rect2(0, 0, 1920, 1080), ComicTheme.INK)
	for x in range(0, 2080, 90):
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 46, 0),
			Vector2(x - 54, 195), Vector2(x - 100, 195)]), Color("102c39"))
	draw_rect(Rect2(0, 195, 1920, 760), ComicTheme.MAP)
	for row in range(1, 25):
		var points := PackedVector2Array()
		for x in range(0, 1930, 12):
			var tilt := sin(x * 0.011 + row * 0.4) + cos(x * 0.016 - row * 0.13)
			points.append(Vector2(x, 195 + row * 30 + 12 * tilt))
		draw_polyline(points, Color("21504f"), 1.3, true)
	if bg_name == "main":
		_draw_course()


func _draw_course() -> void:
	# A closed ribbon with the centre left clear for the player's 3D kart.
	var curve := Curve2D.new()
	var route := PackedVector2Array([Vector2(1000, 752), Vector2(846, 636), Vector2(957, 514),
		Vector2(920, 353), Vector2(1111, 297), Vector2(1373, 367), Vector2(1660, 298),
		Vector2(1810, 414), Vector2(1721, 550), Vector2(1816, 738), Vector2(1610, 842),
		Vector2(1403, 794), Vector2(1160, 854)])
	for i in route.size() + 1:
		var tangent := (route[(i + 1) % route.size()] - route[i - 1]) * 0.19
		curve.add_point(route[i % route.size()], -tangent, tangent)
	for p: Vector2 in [Vector2(823, 298), Vector2(982, 785), Vector2(1630, 413), Vector2(1830, 675)]:
		for i in 3:
			var dash := p + Vector2(14, 11) * i
			draw_line(dash, dash + Vector2(80 - 21 * i, 0), Color("427277"), 4.0, true)
	for p: Vector2 in [Vector2(993, 417), Vector2(1079, 243), Vector2(1571, 882),
			Vector2(1620, 697), Vector2(1860, 462), Vector2(793, 704)]:
		for i in 12:
			var petal := p + Vector2(i * 4, sin(i * 1.8) * 6)
			draw_circle(petal, 6.0, Color("cf96db") if i % 3 == 0 else Color("9668ae"), true, -1, true)
	var ribbon := curve.get_baked_points()
	draw_polyline(ribbon, ComicTheme.INK, 34, true)
	draw_polyline(ribbon, ComicTheme.TEAL, 23, true)
	for i in [1, 4, 7, 10]:
		var p := route[i]
		var f := (route[i + 1] - route[i - 1]).normalized()
		var n := f.orthogonal() * 8
		draw_colored_polygon(PackedVector2Array([p + f * 12, p - f * 9 + n, p - f * 4, p - f * 9 - n]), ComicTheme.INK)
	var start := route[3]
	draw_rect(Rect2(start - Vector2(21, 21), Vector2(42, 42)), ComicTheme.INK)
	for i in 9:
		if i % 2 == 0:
			draw_rect(Rect2(start + Vector2(i % 3 - 1, floori(i / 3.0) - 1) * 11 - Vector2(5.5, 5.5), Vector2(11, 11)), ComicTheme.PAPER)
	for p: Vector2 in [route[6], route[12]]:
		draw_rect(Rect2(p - Vector2(27, 21), Vector2(54, 42)), ComicTheme.INK)
		draw_rect(Rect2(p - Vector2(23, 17), Vector2(46, 34)), Color("bdff5b"))
		for x in [-8, 7]:
			var tip := 4 if p == route[6] else -4
			draw_polyline(PackedVector2Array([p + Vector2(x - tip, -9), p + Vector2(x + tip, 0),
				p + Vector2(x - tip, 9)]), ComicTheme.INK, 5, true)
	for p: Vector2 in [Vector2(865, 478), Vector2(944, 860), Vector2(1380, 300),
			Vector2(1813, 563), Vector2(804, 813), Vector2(1742, 923)]:
		_pine(p, 1.05)
		_pine(p + Vector2(34, 12), 0.8)
		_pine(p - Vector2(32, 4), 0.65)


func _pine(p: Vector2, scale_factor: float) -> void:
	draw_line(p, p - Vector2(0, 30 * scale_factor), ComicTheme.YELLOW, 5)
	for i in 3:
		var base := p - Vector2(0, (12 + 16 * i) * scale_factor)
		for side in [-1, 1]:
			var edge := Vector2(side * (24 - i * 4), -4) * scale_factor
			draw_colored_polygon(PackedVector2Array([base, base + edge, base - Vector2(0, 39 * scale_factor)]),
					Color("8abd69") if side < 0 else Color("3b926b"))
