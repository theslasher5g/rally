class_name TrackRelief
extends RefCounted
## Pure maths of the road's third dimension: centre height per segment (rolling hills plus jump
## kickers) and banking per segment (steep corners). The race code stays 2.5D: the centerline
## keeps one point per segment, it just gets a y. Deterministic, no scene access.

## Height of a kicker relative to its take-off height, per segment offset from the take-off point:
## a short steep ramp (about 12 degrees) followed by a long gentle descent.
const KICK: Array[float] = [0.0, 1.0, 0.86, 0.46, 0.16, 0.03]
const FLAT_START := 0.035      # lap fraction around the start line that stays dead flat
const FLAT_BLEND := 0.10       # ... and the stretch that blends into the full relief


## `rel`: {"amp": metres, "waves": [[k, weight, phase], ...], "jumps": [[lap fraction, height], ...]}.
static func heights(rel: Dictionary, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var amp: float = rel.get("amp", 0.0)
	var waves: Array = rel.get("waves", [])
	for i in n:
		var s := float(i) / float(n)
		var y := 0.0
		for w: Array in waves:
			y += float(w[1]) * sin(TAU * float(w[0]) * s + float(w[2]))
		var d := minf(s, 1.0 - s)
		out[i] = y * amp * smoothstep(FLAT_START, FLAT_BLEND, d)
	for j: Array in rel.get("jumps", []):
		var i0 := roundi(float(j[0]) * float(n))
		for k in KICK.size():
			var idx := posmod(i0 + k, n)
			out[idx] += KICK[k] * float(j[1])
	# Lift the whole road so its lowest point is y = 0 (the race code respawns karts below y = -10).
	var low := 1.0e9
	for v in out:
		low = minf(low, v)
	for i in n:
		out[i] -= low
	return out


## Cross slope per segment (metres of height per metre to the right of the centre line): corners
## are banked towards their inside. Positive = the right edge is higher (left turn).
static func banks(cl: PackedVector3Array, gain: float, max_slope: float, mask: PackedByteArray) -> PackedFloat32Array:
	var n := cl.size()
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		var turn := TrackSpline.turning(cl, i - 3, 6) / 6.0
		raw[i] = turn
	var out := PackedFloat32Array()
	out.resize(n)
	for pass_i in 2:
		for i in n:
			out[i] = (raw[posmod(i - 1, n)] + 2.0 * raw[i] + raw[posmod(i + 1, n)]) * 0.25
		raw = out.duplicate()
	for i in n:
		var v := absf(raw[i]) * gain - 0.02
		out[i] = signf(raw[i]) * clampf(v, 0.0, max_slope)
		if mask.size() == n and mask[i] != 0:
			out[i] = 0.0
	return out
