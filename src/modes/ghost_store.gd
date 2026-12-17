class_name GhostStore
extends RefCounted
## Time trial records in the save file: best time and ghost samples per track.
## A sample is 4 floats: x, y, z, yaw; one sample every `GhostRecorder.INTERVAL` seconds.


static func best_time(track_id: String) -> float:
	return float(SaveManager.data.get("best_times", {}).get(track_id, -1.0))


static func load_samples(track_id: String) -> PackedFloat32Array:
	var entry: Dictionary = SaveManager.data.get("ghosts", {}).get(track_id, {})
	var out := PackedFloat32Array()
	for v: Variant in entry.get("samples", []):
		out.append(float(v))
	return out


## Stores the run if it beats the saved best. Returns true for a new record.
static func save_if_better(track_id: String, time: float, samples: PackedFloat32Array) -> bool:
	var best := best_time(track_id)
	if best >= 0.0 and time >= best:
		return false
	var arr: Array = []
	for v in samples:
		arr.append(snappedf(v, 0.01))
	SaveManager.data["best_times"][track_id] = time
	SaveManager.data["ghosts"][track_id] = {"time": time, "samples": arr}
	SaveManager.save_game()
	return true
