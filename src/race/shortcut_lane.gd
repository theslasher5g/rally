class_name ShortcutLane
extends RefCounted
## A shortcut that leaves the centre line at segment `from_seg` and joins it again at `to_seg`.
## `points` is the middle of the lane, start to end. While a kart is on the lane its race position is
## read from here: the centre line is up to 100 m away, so distance checks against it would respawn it.

const REACH := 7.5           # metres to the side that still count as "on the lane"
const DROP := 14.0           # metres below the lane until it lets go (the fall check fires earlier)

var from_seg := 0
var to_seg := 0
var points := PackedVector3Array()

var _cum := PackedFloat32Array()
var _length := 0.0


func _init(from_index := 0, to_index := 0, lane_points := PackedVector3Array()) -> void:
	from_seg = from_index
	to_seg = to_index
	points = lane_points
	_cum.resize(points.size())
	for i in points.size():
		if i > 0:
			_length += _flat(points[i] - points[i - 1]).length()
		_cum[i] = _length


## Position on the lane: x = share of the lane (0..1), y = height of the lane there, z = sideways distance.
func locate(pos: Vector3) -> Vector3:
	var best := Vector3(0.0, 0.0, INF)
	for i in points.size() - 1:
		var a := points[i]
		var ab := _flat(points[i + 1] - a)
		var len2 := maxf(ab.length_squared(), 0.0001)
		var t := clampf(_flat(pos - a).dot(ab) / len2, 0.0, 1.0)
		var d := _flat(pos - a).distance_to(ab * t)
		if d < best.z:
			best = Vector3((_cum[i] + sqrt(len2) * t) / maxf(_length, 0.001), lerpf(a.y, points[i + 1].y, t), d)
	return best


## Segment position on the centre line that a share of the lane stands for.
func segment_at(share: float) -> float:
	return lerpf(float(from_seg), float(to_seg), clampf(share, 0.0, 1.0))


func covers(seg: int, margin := 0) -> bool:
	return seg >= from_seg - margin and seg <= to_seg + margin


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
