class_name TrackMap
extends Control
## Comic top-down map of one track for the menus: the centerline drawn as a thick road with ink
## outline, start flag and a little dot that drives the lap. Uses TrackDefs data (pure, cheap);
## tracks without a def (farm) get a hand-made loop.

const FALLBACK_POINTS := [
	Vector2(0.10, 0.55), Vector2(0.18, 0.25), Vector2(0.42, 0.12), Vector2(0.62, 0.25),
	Vector2(0.88, 0.18), Vector2(0.92, 0.50), Vector2(0.70, 0.62), Vector2(0.76, 0.86),
	Vector2(0.45, 0.88), Vector2(0.30, 0.70),
]

static var _cache: Dictionary = {}

var track_id: StringName = &""
var locked := false
var _points := PackedVector2Array()      # normalised 0..1
var _road := Color(0.85, 0.85, 0.9)
var _ground := Color(0.30, 0.19, 0.11)
var _t := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(220, 150)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_track(id: StringName, is_locked := false) -> void:
	track_id = id
	locked = is_locked
	_points = _normalised_points(id)
	var def: Dictionary = TrackDefs.resolve(id) if TrackDefs.has(id) else {}
	_road = TrackDefs.surface_color(def.get("road", &"gravel")).lightened(0.35)
	_ground = TrackDefs.surface_color(def.get("base", &"mud")).darkened(0.45)
	queue_redraw()


static func _normalised_points(id: StringName) -> PackedVector2Array:
	if _cache.has(id):
		return _cache[id]
	var out := PackedVector2Array()
	if TrackDefs.has(id):
		var def := TrackDefs.resolve(id)
		var line := TrackSpline.build_centerline(TrackDefs.control_points(def), 12.0)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in line:
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
		var span := hi - lo
		var k := 1.0 / maxf(span.x, span.y)
		var off := (Vector2.ONE - span * k) * 0.5
		for p in line:
			out.append((Vector2(p.x, p.z) - lo) * k + off)
	else:
		for p: Vector2 in FALLBACK_POINTS:
			out.append(p)
	_cache[id] = out
	return out


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, _ground, true)
	draw_rect(r, ComicTheme.INK, false, 5.0)
	if _points.size() < 3:
		return
	var m := minf(size.x, size.y) * 0.12
	var side := minf(size.x, size.y) - m * 2.0
	var origin := (size - Vector2(side, side)) * 0.5
	var pts := PackedVector2Array()
	for p in _points:
		pts.append(origin + p * side)
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	var w := maxf(4.0, side * 0.05)
	draw_polyline(closed, ComicTheme.INK, w + 6.0, true)
	draw_polyline(closed, _road if not locked else ComicTheme.DISABLED, w, true)
	# Start/finish flag.
	draw_circle(pts[0], w * 0.9, ComicTheme.INK)
	draw_circle(pts[0], w * 0.6, Color.WHITE)
	if locked:
		return
	# Lap dot.
	var f := fposmod(_t * 0.18, 1.0) * float(pts.size())
	var i := int(f) % pts.size()
	var dot := pts[i].lerp(pts[(i + 1) % pts.size()], f - floorf(f))
	draw_circle(dot, w * 0.9, ComicTheme.INK)
	draw_circle(dot, w * 0.6, ComicTheme.YELLOW)
