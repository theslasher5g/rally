class_name Minimap
extends Control
## Top-down minimap drawn from the track centerline (placeholder until minimap_frame art exists).

var path: TrackPath
var race: RaceManager
var player: KartBody

var _min := Vector2.ZERO
var _scale := 1.0
var _offset := Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(240, 170)
	size = custom_minimum_size


func set_path(p: TrackPath) -> void:
	path = p
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for pt in path.points:
		lo = lo.min(Vector2(pt.x, pt.z))
		hi = hi.max(Vector2(pt.x, pt.z))
	_min = lo
	var span := hi - lo
	var avail := size - Vector2(24, 24)
	_scale = minf(avail.x / maxf(span.x, 1.0), avail.y / maxf(span.y, 1.0))
	_offset = (size - span * _scale) * 0.5
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func to_map(world: Vector3) -> Vector2:
	return (Vector2(world.x, world.z) - _min) * _scale + _offset


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.08, 0.55), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.8), false, 3.0)
	if path == null:
		return
	var pts := PackedVector2Array()
	for pt in path.points:
		pts.append(to_map(pt))
	if not path.open:
		pts.append(pts[0])
	draw_polyline(pts, Color(0, 0, 0, 0.9), 9.0)
	draw_polyline(pts, Color(0.85, 0.85, 0.9), 5.0)
	# Start line.
	draw_circle(pts[0], 5.0, Color(1, 1, 1))
	if race == null:
		return
	for r in race.racers:
		var is_player := r.kart == player
		var col := Accessibility.racer_color(r.kart.kart_id)
		if is_player:
			col = Accessibility.player_marker()
		var pos := to_map(r.kart.global_position)
		draw_circle(pos, 8.0 if is_player else 5.5, Color.BLACK)
		draw_circle(pos, 6.0 if is_player else 4.0, col)
