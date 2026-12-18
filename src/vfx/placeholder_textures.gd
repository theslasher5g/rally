class_name PlaceholderTextures
extends RefCounted
## Generated stand-ins for VFX/decal textures until the final assets are delivered.


## Soft white circle (alpha falloff) for particles.
static func soft_circle(size := 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return ImageTexture.create_from_image(img)


## Double tire track strip; long axis is vertical (V = along the track).
static func tire_track(width := 64, length := 256, color := Color(0.05, 0.03, 0.02)) -> ImageTexture:
	var img := Image.create(width, length, false, Image.FORMAT_RGBA8)
	for y in length:
		var tread := 1.0 if (y / 8) % 2 == 0 else 0.55
		for x in width:
			var u := float(x) / float(width)
			var a := 0.0
			for center in [0.22, 0.78]:
				var dx := absf(u - center)
				if dx < 0.12:
					a = maxf(a, (1.0 - dx / 0.12) * 0.9 * tread)
			img.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	return ImageTexture.create_from_image(img)


## Thin white ring with soft edges (water ripple); tinted bluish-white.
static func ripple_ring(size := 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / (size * 0.5)
			var a := clampf(1.0 - absf(d - 0.8) / 0.12, 0.0, 1.0)
			var inner := clampf(1.0 - absf(d - 0.5) / 0.08, 0.0, 1.0) * 0.5
			img.set_pixel(x, y, Color(0.85, 0.95, 1.0, maxf(a, inner) * 0.85))
	return ImageTexture.create_from_image(img)


## Irregular blob for the screen mud splat.
static func splat(size := 256, color := Color(0.35, 0.22, 0.12)) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var blobs: Array[Vector3] = []   # x,y = center (0..1), z = radius
	for i in 14:
		var ang := rng.randf() * TAU
		var dist := rng.randf() * 0.28
		blobs.append(Vector3(0.5 + cos(ang) * dist, 0.5 + sin(ang) * dist, rng.randf_range(0.06, 0.2)))
	for y in size:
		for x in size:
			var p := Vector2(float(x) / size, float(y) / size)
			var a := 0.0
			for b in blobs:
				a = maxf(a, clampf(1.0 - Vector2(b.x, b.y).distance_to(p) / b.z, 0.0, 1.0))
			img.set_pixel(x, y, Color(color.r, color.g, color.b, clampf(a * 3.0, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## Soft tiling-ish grayscale noise used as a dirt mask when the delivered mask is missing.
static func noise_mask(size := 128) -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.04
	noise.seed = 3
	var img := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			var v := clampf(noise.get_noise_2d(x, y) * 0.5 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Comic starburst used for impact flashes when `vfx_impact_star` is missing.
static func starburst(size := 256) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var ang := atan2(d.y, d.x)
			var r := d.length() / (size * 0.5)
			var edge := 0.55 + 0.4 * (0.5 + 0.5 * cos(ang * 8.0))
			var a := clampf((edge - r) * 12.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.95, 0.4, a))
	return ImageTexture.create_from_image(img)
