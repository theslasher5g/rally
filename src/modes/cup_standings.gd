class_name CupStandings
extends RefCounted
## Grand Prix point table: accumulates points per kart over the races of a cup. Pure logic.

var points: Dictionary = {}       # kart_id -> total points
var last_place: Dictionary = {}   # kart_id -> place index (0 = 1st) of the latest race, used as tie-break
var races_done := 0


func clear() -> void:
	points.clear()
	last_place.clear()
	races_done = 0


## `places`: kart_id -> place index (0-based). Adds the cup's points for each kart.
func add_race(places: Dictionary, cup: CupData) -> void:
	for id: int in places:
		var idx := int(places[id])
		points[id] = int(points.get(id, 0)) + (cup.points_for_place(idx) if cup != null else 0)
		last_place[id] = idx
	races_done += 1


## Kart ids sorted by points (desc); ties go to the better result in the latest race.
func ranking() -> Array[int]:
	var ids: Array[int] = []
	for id: int in points:
		ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		if points[a] != points[b]:
			return points[a] > points[b]
		if last_place.get(a, 99) != last_place.get(b, 99):
			return last_place.get(a, 99) < last_place.get(b, 99)
		return a < b)
	return ids
