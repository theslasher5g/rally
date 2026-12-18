class_name MudPatchMap
extends RefCounted
## Irregular mud blotches on a road: a baked noise mask over a world rectangle. The same mask is
## sampled by gameplay (SurfaceRegistry.from_hit) and drawn by the road shader, so what you see is
## what you drive through. Deterministic from the seed (identical on host and clients).

const CELL := 1.5               # metres per mask pixel
const FREQUENCY := 0.12         # blotch size ~ 5-7 m (separate islands, always dodgeable)
const THRESHOLD := 0.62         # higher = fewer, smaller patches

var origin := Vector2.ZERO
var size := Vector2.ONE
var texture: ImageTexture

var _img: Image
var _w := 1
var _h := 1


## `carve`: optional racing line (world points). Along it the mask is cleared (radius CARVE_RADIUS)
## except in every third stretch, so the line stays fast but there is still something to dodge.
const CARVE_RADIUS := 2.6
const CARVE_STRETCH := 6


static func build(bounds: Rect2, seed_value: int, carve := PackedVector3Array()) -> MudPatchMap:
	var m := MudPatchMap.new()
	m.origin = bounds.position
	m.size = bounds.size
	m._w = maxi(2, ceili(bounds.size.x / CELL))
	m._h = maxi(2, ceili(bounds.size.y / CELL))
	var big := FastNoiseLite.new()
	big.seed = seed_value
	big.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	big.frequency = FREQUENCY
	big.fractal_octaves = 2
	var rim := FastNoiseLite.new()
	rim.seed = seed_value + 17
	rim.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rim.frequency = FREQUENCY * 3.0
	m._img = Image.create(m._w, m._h, false, Image.FORMAT_L8)
	for y in m._h:
		for x in m._w:
			var wx := m.origin.x + (float(x) + 0.5) * m.size.x / float(m._w)
			var wz := m.origin.y + (float(y) + 0.5) * m.size.y / float(m._h)
			var v := big.get_noise_2d(wx, wz) * 0.5 + 0.5
			v += rim.get_noise_2d(wx, wz) * 0.10          # ragged edges
			var w := smoothstep(THRESHOLD, THRESHOLD + 0.05, v)
			m._img.set_pixel(x, y, Color(w, w, w))
	for ci in carve.size():
		if (ci / CARVE_STRETCH) % 3 == 0:
			continue
		m._clear_disc(carve[ci].x, carve[ci].z, CARVE_RADIUS)
	m.texture = ImageTexture.create_from_image(m._img)
	return m


func _clear_disc(wx: float, wz: float, radius: float) -> void:
	var cx := (wx - origin.x) / size.x * float(_w)
	var cy := (wz - origin.y) / size.y * float(_h)
	var rx := radius / size.x * float(_w)
	var ry := radius / size.y * float(_h)
	for y in range(maxi(0, floori(cy - ry)), mini(_h, ceili(cy + ry) + 1)):
		for x in range(maxi(0, floori(cx - rx)), mini(_w, ceili(cx + rx) + 1)):
			var dx := (float(x) + 0.5 - cx) / rx
			var dy := (float(y) + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_img.set_pixel(x, y, Color(0, 0, 0))


## Mud weight 0..1 at a world position (0 outside the mask).
func weight_at(x: float, z: float) -> float:
	var u := (x - origin.x) / size.x
	var v := (z - origin.y) / size.y
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return 0.0
	return _img.get_pixel(int(u * _w), int(v * _h)).r
