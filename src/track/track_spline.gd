class_name TrackSpline
extends RefCounted
## Closed Catmull-Rom spline helpers for the modular track system. A track is authored as a few
## control points; `build_centerline` turns them into an evenly spaced polyline (one point per
## race segment) that feeds `TrackPath`, the road mesh builder and the bots.


## Point on a closed Catmull-Rom spline. `i` is the span start, `t` in [0, 1].
static func catmull_rom(ctrl: PackedVector3Array, i: int, t: float) -> Vector3:
	var n := ctrl.size()
	var p0 := ctrl[posmod(i - 1, n)]
	var p1 := ctrl[posmod(i, n)]
	var p2 := ctrl[posmod(i + 1, n)]
	var p3 := ctrl[posmod(i + 2, n)]
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
			+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## Dense polyline through the control points (closed, last point does not repeat the first).
static func sample(ctrl: PackedVector3Array, samples_per_span := 24) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in ctrl.size():
		for k in samples_per_span:
			out.append(catmull_rom(ctrl, i, float(k) / float(samples_per_span)))
	return out


static func polyline_length(poly: PackedVector3Array) -> float:
	var total := 0.0
	for i in poly.size():
		total += poly[i].distance_to(poly[(i + 1) % poly.size()])
	return total


## Resamples a closed polyline into `count` points with equal arc-length spacing.
static func resample(poly: PackedVector3Array, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var total := polyline_length(poly)
	if poly.size() < 2 or count < 3 or total <= 0.0:
		return poly
	var step := total / float(count)
	var seg := 0
	var seg_start := 0.0          # arc length at poly[seg]
	for k in count:
		var target := step * float(k)
		while true:
			var a := poly[seg % poly.size()]
			var b := poly[(seg + 1) % poly.size()]
			var l := a.distance_to(b)
			if seg_start + l >= target or seg >= poly.size() * 2:
				var f := 0.0 if l <= 0.0 else clampf((target - seg_start) / l, 0.0, 1.0)
				out.append(a.lerp(b, f))
				break
			seg_start += l
			seg += 1
	return out


## Control points -> evenly spaced centerline with roughly `spacing` meters between points.
static func build_centerline(ctrl: PackedVector3Array, spacing := 10.0) -> PackedVector3Array:
	var dense := sample(ctrl)
	var count := maxi(8, roundi(polyline_length(dense) / spacing))
	return resample(dense, count)


## Signed turning angle (radians, + = left seen from above) summed over `window` segments from `i`.
static func turning(poly: PackedVector3Array, i: int, window: int) -> float:
	var n := poly.size()
	var total := 0.0
	for k in window:
		var a := (poly[posmod(i + k + 1, n)] - poly[posmod(i + k, n)]).normalized()
		var b := (poly[posmod(i + k + 2, n)] - poly[posmod(i + k + 1, n)]).normalized()
		total += atan2(a.cross(b).y, a.dot(b))
	return total
