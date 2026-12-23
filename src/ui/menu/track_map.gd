class_name TrackMap
extends Control
## Comic top-down map of one track for the menus: the centerline drawn as a thick road with ink
## outline, start flag and a little dot that drives the lap. Uses TrackDefs data (pure, cheap);
## tracks without a def (farm) get a baked farm loop.

## Farm centerline (x/z of the CL_* markers in track_farm.glb, every 6th marker).
const FARM_POINTS := [
	Vector2(0, 0), Vector2(0, -60), Vector2(0, -120), Vector2(0, -180), Vector2(2, -240), Vector2(36, -287), Vector2(93, -299), Vector2(144, -269), Vector2(160, -212), Vector2(160, -153), Vector2(160, -93), Vector2(207, -87), Vector2(209, -147), Vector2(210, -206), Vector2(248, -247), Vector2(306, -237), Vector2(337, -187), Vector2(317, -132), Vector2(333, -78), Vector2(374, -35), Vector2(379, 24), Vector2(379, 84), Vector2(338, 105), Vector2(328, 48), Vector2(274, 32), Vector2(214, 32), Vector2(154, 32), Vector2(103, 56), Vector2(97, 115), Vector2(42, 128), Vector2(0, 100), Vector2(0, 40),
]

static var _cache: Dictionary = {}

var track_id: StringName = &""
var locked := false
var _points := PackedVector2Array()      # normalised 0..1
var _t := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(220, 150)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_track(id: StringName, is_locked := false) -> void:
	track_id = id
	locked = is_locked
	_points = _normalised_points(id)
	queue_redraw()


static func _normalised_points(id: StringName) -> PackedVector2Array:
	if _cache.has(id):
		return _cache[id]
	var out := PackedVector2Array()
	var line := PackedVector2Array()
	var base := TrackDefs.base_id(id)
	if TrackMapData.LINES.has(base):
		for p: Vector2 in TrackMapData.LINES[base]:
			line.append(p)
	elif TrackDefs.has(id):
		var def := TrackDefs.resolve(id)
		for p in TrackSpline.build_centerline(TrackDefs.control_points(def), 12.0):
			line.append(Vector2(p.x, p.z))
	else:
		for p: Vector2 in FARM_POINTS:
			line.append(p)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in line:
		lo = lo.min(p)
		hi = hi.max(p)
	var span := hi - lo
	var k := 1.0 / maxf(span.x, span.y)
	var off := (Vector2.ONE - span * k) * 0.5
	for p in line:
		out.append((p - lo) * k + off)
	_cache[id] = out
	return out


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, ComicTheme.MAP, true)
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
	if not TrackMapData.OPEN.has(TrackDefs.base_id(track_id)):
		closed.append(pts[0])      # point-to-point tracks stay open: start and finish are not connected
	var w := maxf(4.0, side * 0.05)
	draw_polyline(closed, ComicTheme.INK, w + 6.0, true)
	draw_polyline(closed, ComicTheme.TEAL if not locked else ComicTheme.DISABLED, w, true)
	# Start/finish flag.
	draw_circle(pts[0], w * 0.9, ComicTheme.INK)
	draw_circle(pts[0], w * 0.6, Color.WHITE)
	var is_open := TrackMapData.OPEN.has(TrackDefs.base_id(track_id))
	if is_open:
		# Point-to-point: checkered square at the finish.
		var c := w * 0.55
		for i in 4:
			draw_rect(Rect2(pts[-1] + Vector2((i % 2) - 1, (i / 2) - 1) * c, Vector2(c, c)),
					ComicTheme.PAPER if i in [0, 3] else ComicTheme.INK)
	if locked:
		var lock_path := AssetLoader.ui_path("lock")
		if AssetLoader.has_asset(lock_path):
			var px := minf(size.x, size.y) * 0.42
			draw_texture_rect(load(lock_path), Rect2((size - Vector2(px, px)) * 0.5, Vector2(px, px)), false)
		return
	# Lap dot.
	var f := fposmod(_t * 0.18, 1.0) * float(pts.size() - 1 if is_open else pts.size())
	var i := int(f) % pts.size()
	var dot := pts[i].lerp(pts[(i + 1) % pts.size()], f - floorf(f))
	draw_circle(dot, w * 0.9, ComicTheme.INK)
	draw_circle(dot, w * 0.6, ComicTheme.YELLOW)
