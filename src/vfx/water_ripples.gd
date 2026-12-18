class_name WaterRipples
extends Node3D
## Expanding ripple rings on the water surface under the wheels (plus a big ring when the kart
## plunges in). Rings live in a fixed ring buffer of flat quads, so the cost is bounded.

const MAX_RINGS := 36
const LIFETIME := 0.9
const SPACING := 2.0           # meters between rings per wheel
const START_SIZE := 0.6
const END_SIZE := 3.2
const SPLASH_SCALE := 2.0

var _rings: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _scales: Array[float] = []
var _next := 0
var _distance: Dictionary = {}
var _last_pos: Dictionary = {}


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = PlaceholderTextures.ripple_ring()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	quad.material = mat
	for i in MAX_RINGS:
		var m := MeshInstance3D.new()
		m.mesh = quad
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_rings.append(m)
		_ages.append(LIFETIME)
		_scales.append(1.0)


## Call each physics frame per wheel. Rings are only spawned while `in_water` and touching.
func update_wheel(wheel: int, world_pos: Vector3, ground_normal: Vector3, in_water: bool,
		touching: bool, speed: float) -> void:
	if not in_water or not touching or speed < 1.5:
		_last_pos.erase(wheel)
		return
	if not _last_pos.has(wheel):
		_last_pos[wheel] = world_pos
		_distance[wheel] = SPACING
	_distance[wheel] += (world_pos - _last_pos[wheel]).length()
	_last_pos[wheel] = world_pos
	if _distance[wheel] >= SPACING:
		_distance[wheel] = 0.0
		_place(world_pos, ground_normal, 1.0)


## Big ring, e.g. when the kart plunges into water.
func splash(world_pos: Vector3, ground_normal: Vector3) -> void:
	_place(world_pos, ground_normal, SPLASH_SCALE)


func active_count() -> int:
	var n := 0
	for r in _rings:
		if r.visible:
			n += 1
	return n


func clear() -> void:
	for i in _rings.size():
		_rings[i].visible = false
		_ages[i] = LIFETIME


func _place(pos: Vector3, normal: Vector3, scale_factor: float) -> void:
	var up := normal.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := up.cross(ref).normalized()
	var z := x.cross(up).normalized()
	var r := _rings[_next]
	r.global_transform = Transform3D(Basis(x, up, z) * Basis.from_scale(Vector3.ONE * START_SIZE * scale_factor),
		pos + up * 0.04)
	r.transparency = 0.0
	r.visible = true
	_ages[_next] = 0.0
	_scales[_next] = scale_factor
	_next = (_next + 1) % MAX_RINGS


func _process(delta: float) -> void:
	for i in _rings.size():
		var r := _rings[i]
		if not r.visible:
			continue
		_ages[i] += delta
		var t := _ages[i] / LIFETIME
		if t >= 1.0:
			r.visible = false
			continue
		var size := lerpf(START_SIZE, END_SIZE, t) * _scales[i]
		var b := r.global_transform.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * size)
		r.global_transform = Transform3D(b, r.global_transform.origin)
		r.transparency = t * t
