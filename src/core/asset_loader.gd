extends Node
## Central access point for all assets defined in the ASSET MANIFEST (see docs/ASSET_REQUESTS.md).
## If a final asset is missing, a generated placeholder is returned so the game always runs.
## Final assets only need to be dropped into the correct path; no code change required.

const ROOT := "res://assets"

var _cache: Dictionary = {}
var _missing: Dictionary = {}


# --- Path builders (single source of truth for the manifest naming) ---

static func kart_model_path(id: String) -> String:
	return "%s/karts/%s/kart_%s.glb" % [ROOT, id, id]

static func kart_texture_path(id: String, kind: String) -> String:
	return "%s/karts/%s/kart_%s_%s.png" % [ROOT, id, id, kind] # kind: albedo|normal|orm

static func character_model_path(id: String) -> String:
	return "%s/characters/%s/char_%s.glb" % [ROOT, id, id]

## Driver model with the seat/steer/drift/boost clips (same skeleton as char_<id>.glb).
static func character_anim_path(id: String) -> String:
	return "%s/characters/%s/char_%s_anim.glb" % [ROOT, id, id]

static func character_portrait_path(id: String) -> String:
	return "%s/characters/%s/char_%s_portrait.png" % [ROOT, id, id]

static func character_icon_path(id: String) -> String:
	return "%s/characters/%s/char_%s_icon.png" % [ROOT, id, id]

static func item_model_path(id: String) -> String:
	return "%s/items/item_%s.glb" % [ROOT, id]

static func item_icon_path(id: String) -> String:
	return "%s/items/item_%s_icon.png" % [ROOT, id]

static func vfx_sheet_path(vfx_name: String) -> String:
	return "%s/vfx/vfx_%s_sheet.png" % [ROOT, vfx_name]

static func onomatopoeia_path(word: String) -> String:
	return "%s/vfx/onomatopoeia/ono_%s.png" % [ROOT, word]

static func decal_path(decal_name: String) -> String:
	return "%s/decals/decal_%s.png" % [ROOT, decal_name]

static func dirt_mask_path(surface: String) -> String:
	return "%s/dirt/dirt_mask_%s.png" % [ROOT, surface]

static func ui_path(element: String) -> String:
	return "%s/ui/ui_%s.png" % [ROOT, element]

static func skybox_path(track_id: String) -> String:
	return "%s/tracks/%s/skybox_%s.png" % [ROOT, track_id, track_id]

static func part_model_path(part_id: String) -> String:
	return "%s/parts/part_%s.glb" % [ROOT, part_id]   # part_id e.g. tires_drift, spoiler_wing

static func sticker_path(part_id: String) -> String:
	return "%s/parts/%s.png" % [ROOT, part_id]        # part_id e.g. sticker_star

static func font_path(font_name: String) -> String:
	return "%s/ui/fonts/font_%s.ttf" % [ROOT, font_name]   # title | body | body_bold

static func achievement_icon_path(icon: String, unlocked := true) -> String:
	return "%s/steam/achievements/%s%s.png" % [ROOT, icon, "" if unlocked else "_off"]

static func sfx_path(sfx_name: String) -> String:
	return "%s/audio/sfx_%s.ogg" % [ROOT, sfx_name]

static func music_path(track: String, layer: String) -> String:
	return "%s/audio/music_%s_%s.ogg" % [ROOT, track, layer]


# --- Loading with fallback ---

## True if the real (non-placeholder) asset exists.
func has_asset(path: String) -> bool:
	return ResourceLoader.exists(path)


## Loads a texture or returns a generated placeholder of the given size and base color.
func load_texture(path: String, size := Vector2i(64, 64), color := Color.MAGENTA) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D
	if ResourceLoader.exists(path):
		tex = load(path)
	else:
		_report_missing(path)
		tex = make_placeholder_texture(path, size, color)
	_cache[path] = tex
	return tex


## Loads a texture or builds a fallback with `factory` (a Callable returning a Texture2D).
func load_texture_or(path: String, factory: Callable) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D
	if ResourceLoader.exists(path):
		tex = load(path)
	else:
		_report_missing(path)
		tex = factory.call()
	_cache[path] = tex
	return tex


## Loads a GLB/PackedScene and instantiates it, or builds a primitive placeholder.
## placeholder_size is the AABB size in meters (x width, y height, z length).
func instantiate_model(path: String, placeholder_size := Vector3(1, 1, 1)) -> Node3D:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is PackedScene:
			return res.instantiate() as Node3D
	_report_missing(path)
	return make_placeholder_model(path, placeholder_size)


## Loads an audio stream; returns null when missing (silence is an acceptable fallback).
func load_audio(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path)
	_report_missing(path)
	return null


# --- Placeholder generation ---

## Deterministic color derived from a string, so the same asset always gets the same color.
static func color_from_string(s: String) -> Color:
	var h := s.hash()
	return Color.from_hsv(float(h % 360) / 360.0, 0.55, 0.9)


static func make_placeholder_texture(path: String, size: Vector2i, base := Color.MAGENTA) -> ImageTexture:
	var c := color_from_string(path) if base == Color.MAGENTA else base
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var cell := maxi(4, mini(size.x, size.y) / 8)
	var c2 := c.darkened(0.25)
	for y in size.y:
		for x in size.x:
			img.set_pixel(x, y, c if ((x / cell + y / cell) % 2 == 0) else c2)
	return ImageTexture.create_from_image(img)


static func make_placeholder_model(path: String, size: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Placeholder_%s" % path.get_file().get_basename()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_from_string(path)
	mi.material_override = mat
	mi.position.y = size.y * 0.5
	root.add_child(mi)
	# Front marker (-Z is forward) so orientation is visible on placeholders.
	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(size.x * 0.4, size.y * 0.3, size.z * 0.15)
	nose.mesh = nose_mesh
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = Color.WHITE
	nose.material_override = nose_mat
	nose.position = Vector3(0, size.y * 0.6, -size.z * 0.5)
	root.add_child(nose)
	return root


func get_missing_assets() -> PackedStringArray:
	return PackedStringArray(_missing.keys())


func _report_missing(path: String) -> void:
	if _missing.has(path):
		return
	_missing[path] = true
	push_warning("[asset] fallback used for missing asset: %s" % path)
	EventBus.asset_fallback_used.emit(path)
