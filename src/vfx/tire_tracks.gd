class_name TireTracks
extends Node3D
## Leaves fading tire-track decals on soft surfaces (mud, sand, snow) and skid marks on hard ones.
## Decals live in a fixed ring buffer, so the cost is bounded no matter how long the race runs.

const MAX_DECALS := 120
const LIFETIME := 14.0
const FADE_TIME := 4.0
const SPACING := 1.4          # meters between decals
const TRACK_WIDTH := 0.38
const TRACK_LENGTH := 1.5
const DRAW_DISTANCE := 55.0

## Size of the ring buffer; set before adding to the tree. Bots get fewer because the renderer only
## handles about 500 visible decals and lights at once.
var capacity := MAX_DECALS

var _decals: Array[Decal] = []
var _ages: Array[float] = []
var _next := 0
var _distance: Dictionary = {}     # wheel index -> distance since last decal
var _last_pos: Dictionary = {}     # wheel index -> Vector3


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in capacity:
		var d := Decal.new()
		d.visible = false
		d.size = Vector3(TRACK_WIDTH, 0.8, TRACK_LENGTH)
		d.cull_mask = 1          # ground only, the karts are on layer 2 (KartVisual)
		d.distance_fade_enabled = true
		d.distance_fade_begin = DRAW_DISTANCE
		d.distance_fade_length = 15.0
		add_child(d)
		_decals.append(d)
		_ages.append(LIFETIME)


## Call each physics frame per rear wheel. `ground_normal` is the surface normal under the wheel.
func update_wheel(wheel: int, world_pos: Vector3, ground_normal: Vector3, heading: Vector3,
		decal_id: StringName, touching: bool, surface_color: Color) -> void:
	if not touching or decal_id == &"":
		_last_pos.erase(wheel)
		return
	if not _last_pos.has(wheel):
		_last_pos[wheel] = world_pos
		_distance[wheel] = SPACING   # place a mark right away
	var moved: float = (world_pos - _last_pos[wheel]).length()
	_last_pos[wheel] = world_pos
	_distance[wheel] = _distance.get(wheel, 0.0) + moved
	if _distance[wheel] >= SPACING:
		_distance[wheel] = 0.0
		_place(world_pos, ground_normal, heading, decal_id, surface_color)


func active_count() -> int:
	var n := 0
	for d in _decals:
		if d.visible:
			n += 1
	return n


func clear() -> void:
	for i in _decals.size():
		_decals[i].visible = false
		_ages[i] = LIFETIME


func _place(pos: Vector3, normal: Vector3, heading: Vector3, decal_id: StringName, color: Color) -> void:
	var dir := (heading - normal * heading.dot(normal))
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	var up := normal.normalized()
	var x := up.cross(dir).normalized()
	var d := _decals[_next]
	var tex := AssetLoader.load_texture_or(
		AssetLoader.decal_path(String(decal_id)),
		func() -> Texture2D: return PlaceholderTextures.tire_track(64, 256, color.darkened(0.55)))
	d.texture_albedo = tex
	d.global_transform = Transform3D(Basis(x, up, dir), pos + up * 0.05)
	d.modulate = Color(1, 1, 1, 1)
	d.visible = true
	_ages[_next] = 0.0
	_next = (_next + 1) % capacity


func _process(delta: float) -> void:
	for i in _decals.size():
		var d := _decals[i]
		if not d.visible:
			continue
		_ages[i] += delta
		var remaining := LIFETIME - _ages[i]
		if remaining <= 0.0:
			d.visible = false
		elif remaining < FADE_TIME:
			d.modulate.a = remaining / FADE_TIME
