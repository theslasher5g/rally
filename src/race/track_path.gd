class_name TrackPath
extends RefCounted
## Closed centerline of a track used for race progress, bot racing lines and respawns.
## Indices are segment indices; a "segment position" is a float (index + fraction).

var points: PackedVector3Array
var half_width := 8.0
var count := 0
## Mean distance between two points in metres (GLB tracks: 10 m, generated tracks: shorter).
var seg_length := 1.0
## Open (point-to-point) tracks: no wrap-around, indices are clamped to the first/last point.
var open := false

var _tangents: PackedVector3Array = PackedVector3Array()
var _curvature: PackedFloat32Array = PackedFloat32Array()


func _init(centerline := PackedVector3Array(), road_half_width := 8.0, is_open := false) -> void:
	points = centerline
	half_width = road_half_width
	open = is_open
	count = points.size()
	_rebuild()


func _rebuild() -> void:
	_tangents.resize(count)
	_curvature.resize(count)
	if count > 1:
		seg_length = maxf(total_length() / float(span()), 0.5)
	for i in count:
		_tangents[i] = (points[nxt(i)] - points[i]).normalized()
	if open and count > 1:
		_tangents[count - 1] = _tangents[count - 2]
	for i in count:
		# Signed turning (radians, + = left) over the next few segments.
		var a := _tangents[i]
		var b := _tangents[wrap_index(i + 3)]
		_curvature[i] = atan2(a.cross(b).y, a.dot(b))


func wrap_index(i: int) -> int:
	return clampi(i, 0, count - 1) if open else posmod(i, count)


## Index of the point after i (the last point of an open track is its own successor).
func nxt(i: int) -> int:
	return mini(i + 1, count - 1) if open else (i + 1) % count


## Number of segment positions between start and finish (open: count - 1, closed: count).
func span() -> int:
	return count - 1 if open else count


func tangent(i: int) -> Vector3:
	return _tangents[wrap_index(i)]


func right(i: int) -> Vector3:
	return tangent(i).cross(Vector3.UP).normalized()


func point(i: int) -> Vector3:
	return points[wrap_index(i)]


## Signed turning at segment i (radians over three segments, positive = left turn).
func curvature(i: int) -> float:
	return _curvature[wrap_index(i)]


## Largest absolute turning within the next `ahead` segments (for braking decisions).
func max_curvature_ahead(i: int, ahead: int) -> float:
	var best := 0.0
	for k in range(0, ahead + 1):
		if absf(curvature(i + k)) > absf(best):
			best = curvature(i + k)
	return best


## Signed difference b - a on the loop, in (-count/2, count/2].
func signed_delta(a: float, b: float) -> float:
	if open:
		return b - a
	var d := fposmod(b - a, float(count))
	if d > count * 0.5:
		d -= count
	return d


## Nearest segment index to a position. `hint` (previous index) limits the search to a window,
## which makes it cheap and prevents jumping to a far-away overlapping part of the track.
func nearest_index(pos: Vector3, hint := -1, window := 10) -> int:
	var best := 0
	var best_d := INF
	if hint < 0:
		for i in count:
			var d := points[i].distance_squared_to(pos)
			if d < best_d:
				best_d = d
				best = i
		return best
	for k in range(-window, window + 1):
		var i := wrap_index(hint + k)
		var d := points[i].distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best


## Fractional segment position of `pos` projected onto the segment after `index`.
func segment_position(pos: Vector3, index: int) -> float:
	var i := wrap_index(index)
	var a := points[i]
	var b := points[nxt(i)]
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.0001)
	var t := (pos - a).dot(ab) / len2
	if t < 0.0:
		# Closer to the previous segment: express relative to it.
		var p := points[wrap_index(i - 1)]
		var pa := a - p
		var tp := (pos - p).dot(pa) / maxf(pa.length_squared(), 0.0001)
		return float(i - 1) + clampf(tp, 0.0, 1.0)
	return float(i) + clampf(t, 0.0, 1.0)


## Signed lateral distance from the centerline (positive = right of travel direction).
func lateral_offset(pos: Vector3, index: int) -> float:
	var i := wrap_index(index)
	return (pos - points[i]).dot(right(i))


## Distance from the centerline polyline around `index` (used for off-track checks).
func distance_to_line(pos: Vector3, index: int) -> float:
	var best := INF
	for k in range(-1, 2):
		var i := wrap_index(index + k)
		var a := points[i]
		var b := points[nxt(i)]
		var ab := b - a
		var t := clampf((pos - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, (a + ab * t - pos).length())
	return best


## Lateral racing-line offset (meters, + = right) at segment i: inside of the upcoming turn.
func racing_line_offset(i: int, aggression := 0.6) -> float:
	var c := 0.0
	# Weighted look at the turning a few segments ahead so the kart sets up early.
	# About 36 m, whatever the point spacing is, so the kart does not cut in long before the bend.
	var n := clampi(int(ceil(36.0 / seg_length)), 3, 8)
	for k in range(0, n):
		c += curvature(i + k) * (1.0 - float(k) / float(n))
	c /= float(n) * 0.5
	# Left turn (c > 0) -> hug the left side (negative offset).
	return clampf(-c * 4.0, -1.0, 1.0) * half_width * aggression


func total_length() -> float:
	var l := 0.0
	for i in count:
		l += points[i].distance_to(points[nxt(i)])
	return l
