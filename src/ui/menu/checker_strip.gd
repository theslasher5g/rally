class_name CheckerStrip
extends Control
## Two rows of ink/paper checker squares (frame header decoration from the menu mockups).

const CELL := 22
@export var columns := 8


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	return Vector2(columns * CELL, 2 * CELL)


func _draw() -> void:
	for y in 2:
		for x in columns:
			var c := ComicTheme.PAPER if (x + y) % 2 == 0 else ComicTheme.INK
			draw_rect(Rect2(x * CELL, y * CELL, CELL, CELL), c)
