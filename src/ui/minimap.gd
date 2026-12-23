class_name Minimap
extends Control
## Top-down minimap drawn from the track centerline: card with the road, the start or finish,
## a dot per racer and an arrow for the own kart.

const MAP_SIZE := Vector2(280, 220)
const PADDING := 22.0

var path: TrackPath
var race: RaceManager
var player: KartBody

var _min := Vector2.ZERO
var _scale := 1.0
var _offset := Vector2.ZERO
var _line := PackedVector2Array()
var _card: StyleBoxFlat


func _ready() -> void:
	custom_minimum_size = MAP_SIZE
	_card = ComicTheme.hud_box()


func set_path(p: TrackPath) -> void:
	path = p
	_line = PackedVector2Array()
	if path == null or path.points.is_empty():
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for pt in path.points:
		lo = lo.min(Vector2(pt.x, pt.z))
		hi = hi.max(Vector2(pt.x, pt.z))
	_min = lo
	var span := hi - lo
	var avail := MAP_SIZE - Vector2(PADDING, PADDING) * 2.0
	_scale = minf(avail.x / maxf(span.x, 1.0), avail.y / maxf(span.y, 1.0))
	_offset = (MAP_SIZE - span * _scale) * 0.5
	for pt in path.points:
		_line.append(to_map(pt))
	if not path.open:
		_line.append(_line[0])
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func to_map(world: Vector3) -> Vector2:
	return (Vector2(world.x, world.z) - _min) * _scale + _offset


func _draw() -> void:
	draw_style_box(_card, Rect2(Vector2.ZERO, MAP_SIZE))
	if _line.size() < 2:
		return
	draw_polyline(_line, ComicTheme.INK, 12.0, true)
	draw_polyline(_line, ComicTheme.TEAL.darkened(0.12), 6.5, true)
	_flag(_line[0])
	if path.open:
		_flag(_line[_line.size() - 1])
	if race == null:
		return
	for r in race.racers:
		if r.kart != player and is_instance_valid(r.kart):
			var pos := to_map(r.kart.global_position)
			draw_circle(pos, 7.5, ComicTheme.INK, true, -1.0, true)
			draw_circle(pos, 5.5, Accessibility.racer_color(r.kart.kart_id), true, -1.0, true)
	# The own kart is drawn last so it never disappears in the pack.
	if player != null and is_instance_valid(player):
		_arrow(to_map(player.global_position), -player.global_transform.basis.z)


func _flag(at: Vector2) -> void:
	const CELL := 4.5
	for i in 9:
		var o := Vector2(i % 3 - 1.5, i / 3 - 1.5) * CELL
		draw_rect(Rect2(at + o, Vector2(CELL, CELL)), ComicTheme.PAPER if i % 2 == 0 else ComicTheme.INK)


func _arrow(at: Vector2, forward: Vector3) -> void:
	var f := Vector2(forward.x, forward.z)
	f = f.normalized() if f.length() > 0.01 else Vector2.UP
	var n := f.orthogonal()
	for pass_i in 2:
		var s := 15.0 if pass_i == 0 else 10.5
		draw_colored_polygon(PackedVector2Array([at + f * s * 1.15, at - f * s * 0.8 + n * s * 0.85,
				at - f * s * 0.35, at - f * s * 0.8 - n * s * 0.85]),
				ComicTheme.INK if pass_i == 0 else Accessibility.player_marker())
