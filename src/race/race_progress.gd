class_name RaceProgress
extends RefCounted
## Lap and checkpoint bookkeeping for one kart. Checkpoints are evenly spaced gates along the
## track path; a lap only counts after all gates were passed in order, which makes shortcuts
## across the grass worthless. `progress` is a monotonic score used to rank the karts.

var segment_count: int
var checkpoint_count: int
var total_laps: int
var checkpoints_passed := 0     # total gates passed over the whole race (gate 0 = start line)
var laps_done := 0
var finished := false
var lap_start_time := 0.0
var best_lap := INF
var last_checkpoint_segment := 0
var open := false               # point-to-point: gates are linear, the last gate is the finish line
var segment_pos := 0.0          # last known fractional segment position


func _init(segments := 96, checkpoints := 8, laps := 3, is_open := false) -> void:
	open = is_open
	segment_count = segments
	checkpoint_count = checkpoints
	total_laps = laps


func step_size() -> float:
	return float(segment_count) / float(checkpoint_count)


func checkpoint_segment(gate: int) -> float:
	if open:
		# Linear; the final gate sits one segment before the end so the clamped position reaches it.
		return minf(float(gate) * step_size(), float(segment_count) - 1.0)
	return fposmod(float(gate % checkpoint_count) * step_size(), float(segment_count))


func next_gate() -> int:
	return (checkpoints_passed + 1) % checkpoint_count


func current_lap() -> int:
	return mini(laps_done + 1, total_laps)


## Feeds a new fractional segment position. Returns the lap number if a lap was completed
## this call, otherwise 0. `time` is the race time in seconds.
func update(seg_pos: float, time: float) -> int:
	segment_pos = seg_pos
	if finished:
		return 0
	var gate := (checkpoints_passed + 1)
	var gate_seg := checkpoint_segment(gate)
	var d := seg_pos - gate_seg if open else fposmod(seg_pos - gate_seg, float(segment_count))
	# Passing window: just after the gate, but never more than one gate span ahead.
	if d >= 0.0 and d < step_size() * 0.9:
		checkpoints_passed += 1
		last_checkpoint_segment = int(gate_seg)
		if checkpoints_passed % checkpoint_count == 0:
			laps_done += 1
			var lap_time := time - lap_start_time
			best_lap = minf(best_lap, lap_time)
			lap_start_time = time
			if laps_done >= total_laps:
				finished = true
			return laps_done
	return 0


## Ranking score: whole gates passed plus the distance beyond the last gate.
func progress() -> float:
	var last_seg := checkpoint_segment(checkpoints_passed)
	var d := signed_wrap(segment_pos - last_seg)
	return float(checkpoints_passed) * step_size() + clampf(d, -step_size(), step_size())


func signed_wrap(d: float) -> float:
	if open:
		return d
	var r := fposmod(d, float(segment_count))
	if r > segment_count * 0.5:
		r -= segment_count
	return r
