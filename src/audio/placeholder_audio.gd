class_name PlaceholderAudio
extends RefCounted
## Generates stand-in sounds at runtime (sine / noise / sweeps) for every sfx_*.ogg, music_*.ogg
## and voice clip that is not delivered yet. Real files in assets/audio/ always win, see
## AudioManager.get_sfx(). Output is 16-bit mono AudioStreamWAV, deterministic per name.

const SFX_RATE := 22050
const MUSIC_RATE := 11025
const MUSIC_BPM := 120.0
const MUSIC_BARS := 4
const TAU_F := TAU

## Spec per sfx name: kind (tone|noise|sweep|loop_tone|loop_noise|blip), f0/f1 in Hz, dur in
## seconds, vol 0..1. Unknown names fall back to a short neutral blip.
const SFX_SPECS := {
	&"engine_idle": {"kind": "loop_tone", "f0": 55.0, "dur": 0.5, "vol": 0.5, "saw": true},
	&"engine_rev": {"kind": "loop_tone", "f0": 140.0, "dur": 0.5, "vol": 0.5, "saw": true},
	&"drift_loop": {"kind": "loop_noise", "dur": 0.6, "vol": 0.35, "lp": 0.35},
	&"mud_loop": {"kind": "loop_noise", "dur": 0.6, "vol": 0.5, "lp": 0.08},
	&"sand_loop": {"kind": "loop_noise", "dur": 0.6, "vol": 0.3, "lp": 0.2},
	&"gravel_loop": {"kind": "loop_noise", "dur": 0.6, "vol": 0.4, "lp": 0.5},
	&"asphalt_loop": {"kind": "loop_noise", "dur": 0.6, "vol": 0.18, "lp": 0.15},
	&"boost": {"kind": "sweep", "f0": 200.0, "f1": 900.0, "dur": 0.5, "vol": 0.6},
	&"mini_turbo": {"kind": "sweep", "f0": 400.0, "f1": 1200.0, "dur": 0.25, "vol": 0.5},
	&"item_pickup": {"kind": "sweep", "f0": 500.0, "f1": 1000.0, "dur": 0.2, "vol": 0.5},
	&"item_roulette": {"kind": "tone", "f0": 880.0, "dur": 0.05, "vol": 0.35},
	&"item_use": {"kind": "sweep", "f0": 700.0, "f1": 300.0, "dur": 0.2, "vol": 0.5},
	&"hit": {"kind": "sweep", "f0": 300.0, "f1": 60.0, "dur": 0.45, "vol": 0.8, "noise": 0.4},
	&"bump": {"kind": "sweep", "f0": 140.0, "f1": 70.0, "dur": 0.18, "vol": 0.6, "noise": 0.3},
	&"land": {"kind": "sweep", "f0": 110.0, "f1": 45.0, "dur": 0.25, "vol": 0.7},
	&"splash": {"kind": "noise", "dur": 0.4, "vol": 0.5, "lp": 0.3, "decay": 4.0},
	&"countdown_beep": {"kind": "tone", "f0": 520.0, "dur": 0.2, "vol": 0.5},
	&"countdown_go": {"kind": "tone", "f0": 780.0, "dur": 0.5, "vol": 0.55},
	&"lap": {"kind": "sweep", "f0": 600.0, "f1": 900.0, "dur": 0.35, "vol": 0.5},
	&"final_lap": {"kind": "sweep", "f0": 500.0, "f1": 1100.0, "dur": 0.6, "vol": 0.55},
	&"win": {"kind": "sweep", "f0": 440.0, "f1": 1320.0, "dur": 1.0, "vol": 0.55},
	&"coin": {"kind": "sweep", "f0": 1200.0, "f1": 1700.0, "dur": 0.1, "vol": 0.35},
	&"crate_break": {"kind": "noise", "dur": 0.3, "vol": 0.6, "lp": 0.6, "decay": 6.0},
	&"wash": {"kind": "noise", "dur": 0.6, "vol": 0.4, "lp": 0.5, "decay": 2.0},
	&"ui_move": {"kind": "tone", "f0": 660.0, "dur": 0.05, "vol": 0.3},
	&"ui_select": {"kind": "sweep", "f0": 600.0, "f1": 900.0, "dur": 0.12, "vol": 0.4},
	&"ui_back": {"kind": "sweep", "f0": 600.0, "f1": 400.0, "dur": 0.12, "vol": 0.4},
}

## Voice event -> blip pitch range (placeholder "grunts" until real voice lines exist).
const VOICE_PITCH := {
	&"hit": [180.0, 120.0], &"overtake": [300.0, 480.0], &"overtaken": [320.0, 200.0],
	&"win": [400.0, 700.0], &"lose": [260.0, 140.0], &"boost": [350.0, 520.0],
	&"item": [380.0, 440.0], &"final_lap": [330.0, 520.0],
}

## Music stems: layer -> generator style.
const MUSIC_LAYERS := [&"base", &"drums", &"lead"]


static func make_sfx(sfx_name: StringName) -> AudioStreamWAV:
	var spec: Dictionary = SFX_SPECS.get(sfx_name, {"kind": "tone", "f0": 440.0, "dur": 0.1, "vol": 0.3})
	var rng := RandomNumberGenerator.new()
	rng.seed = String(sfx_name).hash()
	var n := maxi(1, int(float(spec["dur"]) * SFX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var kind: String = spec["kind"]
	var looped := kind.begins_with("loop_")
	var vol: float = spec.get("vol", 0.5)
	var phase := 0.0
	var lp_state := 0.0
	for i in n:
		var t := float(i) / float(n)
		var v := 0.0
		match kind:
			"tone", "loop_tone":
				var f: float = spec["f0"]
				if looped:
					# Whole number of cycles so the loop point is seamless.
					var cycles := maxf(1.0, roundf(f * float(spec["dur"])))
					f = cycles / float(spec["dur"])
				phase += f / SFX_RATE
				v = _wave(phase, spec.get("saw", false))
			"sweep":
				var f2: float = lerpf(spec["f0"], spec["f1"], t)
				phase += f2 / SFX_RATE
				v = _wave(phase, false)
			"noise", "loop_noise":
				var raw := rng.randf_range(-1.0, 1.0)
				lp_state = lerpf(lp_state, raw, float(spec.get("lp", 0.5)))
				v = lp_state * 2.0
		if spec.has("noise") and kind == "sweep":
			v = lerpf(v, rng.randf_range(-1.0, 1.0), float(spec["noise"]))
		if not looped:
			v *= _envelope(t, float(spec.get("decay", 3.0)))
		samples[i] = v * vol
	return _to_wav(samples, SFX_RATE, looped)


## Short voice-like blip. Variant changes pitch slightly so repeated lines are not identical.
static func make_voice(voice_set: StringName, event_id: StringName, variant: int) -> AudioStreamWAV:
	var range_hz: Array = VOICE_PITCH.get(event_id, [300.0, 300.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s_%s_%d" % [voice_set, event_id, variant]).hash()
	var shift := 1.0 + rng.randf_range(-0.12, 0.12) + float(voice_set.hash() % 7) * 0.02
	var dur := 0.35
	var n := int(dur * SFX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f: float = lerpf(range_hz[0], range_hz[1], t) * shift
		f *= 1.0 + 0.04 * sin(t * 40.0)   # vibrato for a vocal feel
		phase += f / SFX_RATE
		samples[i] = (_wave(phase, true) * 0.6 + sin(phase * TAU_F * 2.0) * 0.2) * _envelope(t, 2.5) * 0.5
	return _to_wav(samples, SFX_RATE, false)


## One stem of a looping track. All layers have identical length so they stay in sync.
static func make_music(track: StringName, layer: StringName) -> AudioStreamWAV:
	var beat := 60.0 / MUSIC_BPM
	var total_beats := MUSIC_BARS * 4
	var n := int(total_beats * beat * MUSIC_RATE)
	var root := 110.0 * pow(2.0, float(String(track).hash() % 5) / 12.0)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s_%s" % [track, layer]).hash()
	var scale_steps := [0, 3, 5, 7, 10, 12]
	for i in n:
		var time := float(i) / MUSIC_RATE
		var b := time / beat
		var in_beat := fmod(b, 1.0)
		var v := 0.0
		match layer:
			&"base":
				var bar := int(b / 4.0) % 4
				var step: int = [0, 5, 3, 7][bar]
				var f := root * pow(2.0, float(step) / 12.0)
				var eighth := int(b * 2.0) % 2
				v = _wave(time * f * (2.0 if eighth == 1 else 1.0), true) * 0.25 * _envelope(fmod(b * 2.0, 1.0), 1.5)
			&"drums":
				var kick := sin(TAU_F * (60.0 - 40.0 * in_beat) * in_beat * 0.5) * exp(-in_beat * 8.0)
				var hat_phase := fmod(b * 2.0, 1.0)
				var hat := rng.randf_range(-1.0, 1.0) * exp(-hat_phase * 20.0) * 0.25
				v = kick * 0.6 + hat
			&"lead":
				var note: int = scale_steps[int(b * 2.0 + float(int(b / 4.0))) % scale_steps.size()]
				var f2 := root * 4.0 * pow(2.0, float(note) / 12.0)
				v = sin(TAU_F * f2 * time) * 0.18 * _envelope(fmod(b * 2.0, 1.0), 2.0)
		samples[i] = v
	return _to_wav(samples, MUSIC_RATE, true)


static func music_length_seconds() -> float:
	return float(MUSIC_BARS * 4) * 60.0 / MUSIC_BPM


static func _wave(phase: float, saw: bool) -> float:
	if saw:
		return fposmod(phase, 1.0) * 2.0 - 1.0
	return sin(phase * TAU_F)


static func _envelope(t: float, decay: float) -> float:
	var attack := clampf(t * 40.0, 0.0, 1.0)
	return attack * exp(-t * decay) * (1.0 - t * t)


static func _to_wav(samples: PackedFloat32Array, rate: int, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
