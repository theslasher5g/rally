class_name TrackMover
extends Node3D
## Small decorative animations for track dressing (no collision, no gameplay): animals that pace
## back and forth, boats that bob, cranes that sway, windmills that turn, gulls that circle.
## Driven by the engine clock only, so every client shows the same thing without any sync.

enum Mode { PACE, DRIVE, BOB, SPIN, SWAY, ORBIT }

var mode := Mode.PACE
var dist := 10.0            # PACE / DRIVE: length of the path in metres; ORBIT: radius
var speed := 1.5            # metres per second (PACE / DRIVE), radians per second (SPIN / ORBIT)
var heading := Vector3.RIGHT  # PACE / DRIVE: direction of the path (in the parent's space)
var amount := 0.05          # BOB: roll in radians, SWAY: yaw in radians
var height := 0.0           # ORBIT: flight height; BOB: heave in metres
var phase := 0.0
var hop := 0.12             # PACE: step bounce in metres
var _base := Vector3.ZERO
var _yaw := 0.0
var _t := 0.0


func setup(cfg: Dictionary) -> void:
	match String(cfg.get("mode", "pace")):
		"drive": mode = Mode.DRIVE
		"bob": mode = Mode.BOB
		"spin": mode = Mode.SPIN
		"sway": mode = Mode.SWAY
		"orbit": mode = Mode.ORBIT
		_: mode = Mode.PACE
	dist = float(cfg.get("dist", 10.0))
	speed = float(cfg.get("speed", 1.5))
	amount = float(cfg.get("amount", 0.05))
	height = float(cfg.get("height", 0.0))
	phase = float(cfg.get("phase", 0.0))
	hop = float(cfg.get("hop", 0.12))
	var h: Vector3 = cfg.get("heading", Vector3.RIGHT)
	heading = h.normalized()


func _ready() -> void:
	_base = position
	_yaw = rotation.y
	_t = phase


func _process(delta: float) -> void:
	_t += delta
	match mode:
		Mode.PACE, Mode.DRIVE:
			# Triangle wave along the path with a short stop at both ends.
			var period := 2.0 * dist / maxf(speed, 0.01) + 2.0
			var u := fposmod(_t, period)
			var half := dist / maxf(speed, 0.01)
			var s := 0.0
			var forward := true
			if u < half:
				s = u * speed
			elif u < half + 1.0:
				s = dist
			elif u < 2.0 * half + 1.0:
				s = dist - (u - half - 1.0) * speed
				forward = false
			position = _base + heading * (s - dist * 0.5)
			var look := heading if forward else -heading
			rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z) + _yaw, minf(1.0, delta * 4.0))
			var walking := (u < half) or (u >= half + 1.0 and u < 2.0 * half + 1.0)
			if mode == Mode.PACE and walking:
				position.y += absf(sin(_t * 6.0)) * hop
		Mode.BOB:
			position.y = _base.y + sin(_t * 1.3 + phase) * height
			rotation.z = sin(_t * 0.9 + phase) * amount
			rotation.x = sin(_t * 0.7 + phase * 1.7) * amount * 0.6
		Mode.SPIN:
			rotation.y += speed * delta
		Mode.SWAY:
			rotation.y = _yaw + sin(_t * speed + phase) * amount
		Mode.ORBIT:
			var a := _t * speed + phase
			position = _base + Vector3(cos(a) * dist, height + sin(a * 2.3) * 1.5, sin(a) * dist)
			rotation.y = -a
			rotation.z = -0.25
