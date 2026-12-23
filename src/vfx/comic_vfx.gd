class_name ComicVfx
extends CanvasLayer
## Screen-space comic presentation for one local kart: onomatopoeia popups (BAM/WHOOSH/SPLASH/SPLAT),
## boost speedlines, impact flash and a mud splat on the "windshield".
## Popups are requested via EventBus.comic_popup_requested(word, world_position).

const MAX_POPUPS := 6
const POPUP_TIME := 0.9
const SPEEDLINES_SHADER := preload("res://src/shaders/speedlines.gdshader")
const IMPACT_SHADER := preload("res://src/shaders/comic_impact.gdshader")
const RADIAL_BLUR_SHADER := preload("res://src/shaders/radial_blur.gdshader")
## word -> [text, fill colour, outline colour]
const WORD_STYLE := {
	&"bam": ["BAM!", Color(1.0, 0.85, 0.1), Color(0.55, 0.05, 0.05)],
	&"wham": ["WHAM!", Color(1.0, 0.5, 0.1), Color(0.4, 0.05, 0.05)],
	&"whoosh": ["WHOOSH!", Color(0.5, 0.9, 1.0), Color(0.05, 0.2, 0.5)],
	&"splash": ["SPLASH!", Color(0.45, 0.8, 1.0), Color(0.05, 0.25, 0.55)],
	&"splat": ["SPLAT!", Color(0.65, 0.4, 0.2), Color(0.2, 0.1, 0.03)],
	&"boom": ["BOOM!", Color(1.0, 0.6, 0.1), Color(0.5, 0.05, 0.0)],
	&"pow": ["POW!", Color(1.0, 0.9, 0.2), Color(0.6, 0.1, 0.1)],
	&"crash": ["CRASH!", Color(1.0, 0.35, 0.2), Color(0.35, 0.03, 0.03)],
	&"whack": ["WHACK!", Color(1.0, 0.8, 0.2), Color(0.45, 0.1, 0.05)],
	&"zap": ["ZAP!", Color(0.7, 1.0, 0.4), Color(0.1, 0.3, 0.05)],
}
## Hit source (item id) -> onomatopoeia word shown when the local kart is hit.
const HIT_WORDS := {
	&"rock_cannon": &"wham", &"rock": &"wham", &"tire_stack": &"whack",
	&"homing_rocket": &"boom", &"mud_comet": &"boom", &"mud_bomb": &"splat",
	&"water_cannon": &"splash", &"oil_slick": &"whoosh", &"leader_hunter": &"pow",
}
const HIT_WORD_DEFAULT := &"bam"
const CRASH_LANDING_SPEED := 12.0
## Short slow motion on a hit (single player only; never online or in split screen).
const HIT_SLOWMO_SCALE := 0.4
const HIT_SLOWMO_TIME := 0.35
static var _slowmo_token := 0
const HARD_LANDING_SPEED := 7.0
const MUD_SPLAT_MIN_SPEED := 14.0
## Mud on the "windshield": small drops along the bottom edge instead of one big splat.
const MUD_DROP_COUNT := 9

@export var kart: KartBody
## Split screen: only show popups that happen near this player's kart.
@export var local_only := false
const LOCAL_POPUP_RANGE := 30.0

var speedlines_intensity := 0.0

var _speedlines: ColorRect
var _blur: ColorRect
var _blur_mat: ShaderMaterial
var _flash: ColorRect
var _flash_mat: ShaderMaterial
var _flash_tween: Tween
var _splat: Control
var _splat_alpha := 0.0
var _popups: Array[Control] = []
var _lines_mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _cooldown: Dictionary = {}
var _was_boosting := false


func _ready() -> void:
	layer = 5
	_rng.seed = 11
	_splat = Control.new()
	_splat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splat.modulate.a = 0.0
	add_child(_splat)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.30, 0.18, 0.09, 1.0), Color(0.30, 0.18, 0.09, 1.0), Color(0.30, 0.18, 0.09, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	var drop_tex := GradientTexture2D.new()
	drop_tex.gradient = grad
	drop_tex.fill = GradientTexture2D.FILL_RADIAL
	drop_tex.fill_from = Vector2(0.5, 0.5)
	drop_tex.fill_to = Vector2(1.0, 0.5)
	drop_tex.width = 64
	drop_tex.height = 64
	for i in MUD_DROP_COUNT:
		var d := TextureRect.new()
		d.texture = drop_tex
		d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		d.stretch_mode = TextureRect.STRETCH_SCALE
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_splat.add_child(d)
	_scatter_drops()

	_blur = ColorRect.new()
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = RADIAL_BLUR_SHADER
	_blur.material = _blur_mat
	_blur.visible = false
	add_child(_blur)

	_speedlines = ColorRect.new()
	_speedlines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speedlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines_mat = ShaderMaterial.new()
	_lines_mat.shader = SPEEDLINES_SHADER
	_speedlines.material = _lines_mat
	add_child(_speedlines)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = IMPACT_SHADER
	_flash.material = _flash_mat
	_flash.visible = false
	add_child(_flash)

	EventBus.comic_popup_requested.connect(_on_popup_requested)
	EventBus.kart_landed.connect(_on_landed)
	EventBus.kart_hit.connect(_on_hit)
	EventBus.kart_hit_by.connect(_on_hit_by)
	EventBus.kart_surface_changed.connect(_on_surface_changed)


## Pure rule: target speedline intensity (0..1) from boost state and speed.
static func speedlines_target(boosting: bool, speed: float) -> float:
	var base := clampf((absf(speed) - 24.0) / 16.0, 0.0, 1.0) * 0.35
	return 1.0 if boosting else base


func _process(delta: float) -> void:
	if kart == null:
		return
	var boosting := kart.is_boosting()
	_was_boosting = boosting
	var target := speedlines_target(boosting, kart.forward_speed)
	speedlines_intensity = lerpf(speedlines_intensity, target, clampf(6.0 * delta, 0.0, 1.0))
	var size := get_viewport().get_visible_rect().size
	_lines_mat.set_shader_parameter("intensity", speedlines_intensity)
	_lines_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	_speedlines.visible = speedlines_intensity > 0.01 and bool(Settings.get_value("gameplay", "speedlines"))
	var blur_on := bool(Settings.get_value("gameplay", "radial_blur"))
	_blur_mat.set_shader_parameter("intensity", speedlines_intensity)
	_blur.visible = blur_on and speedlines_intensity > 0.05
	_splat_alpha = maxf(0.0, _splat_alpha - delta / 2.5)
	_splat.modulate.a = clampf(_splat_alpha * 1.2, 0.0, 0.9)
	for k in _cooldown.keys():
		_cooldown[k] -= delta


## Comic impact frame for a moment (hits, hard landings): wedges and halftone dots from the screen edge.
func flash(strength := 0.5) -> void:
	var size := get_viewport().get_visible_rect().size
	_flash_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	_flash_mat.set_shader_parameter("seed", float(_rng.randi_range(0, 50)))
	_flash.visible = true
	_flash.color.a = strength
	if _flash_tween != null:
		_flash_tween.kill()      # an older, weaker flash must not end the new one early
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, 0.28)
	_flash_tween.tween_callback(_flash.hide)


func splat_mud(strength := 1.0) -> void:
	if _splat_alpha < 0.05:
		_scatter_drops()
	_splat_alpha = maxf(_splat_alpha, strength)


## Random small drops in the bottom ~16 % of the screen.
func _scatter_drops() -> void:
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	for d: Control in _splat.get_children():
		var r := _rng.randf_range(0.018, 0.045) * vs.y
		d.size = Vector2(r * 2.0, r * _rng.randf_range(2.0, 2.8))
		d.position = Vector2(_rng.randf() * (vs.x - d.size.x), vs.y * _rng.randf_range(0.84, 0.99) - d.size.y * 0.5)


func active_popups() -> int:
	return _popups.size()


## Only lettering right at the local kart gets through (shield absorbed a hit, mud storm ...);
## everything that happens to other karts is ignored, so bot-vs-bot never pops up.
const POPUP_NEAR_RANGE := 2.6


func _on_popup_requested(word: StringName, world_position: Vector3) -> void:
	if kart == null or kart.global_position.distance_to(world_position) > POPUP_NEAR_RANGE:
		return
	show_popup(word, world_position)


## The local kart hit somebody else: lettering over the victim.
func _on_hit_by(victim_id: int, attacker_id: int, source: StringName) -> void:
	if kart == null or attacker_id != kart.kart_id or victim_id == kart.kart_id:
		return
	for k in get_tree().get_nodes_in_group(&"karts"):
		if k is KartBody and k.kart_id == victim_id:
			_cooldown.erase(hit_word(source))
			show_popup(hit_word(source), k.global_position + Vector3.UP * 1.5, 1.2)
			return


## Spawns a popup at `world_position` (projected through the current 3D camera).
func show_popup(word: StringName, world_position: Vector3, size_mult := 1.0) -> void:
	if _cooldown.get(word, 0.0) > 0.0 or _popups.size() >= MAX_POPUPS:
		return
	_cooldown[word] = 0.4
	var vp := get_viewport()
	var cam := vp.get_camera_3d()
	var pos := vp.get_visible_rect().size * Vector2(0.5, 0.35)
	if cam != null and not cam.is_position_behind(world_position):
		pos = cam.unproject_position(world_position) + Vector2(0, -60)
	var node := _make_popup_node(word)
	node.position = pos - node.size * 0.5
	node.pivot_offset = node.size * 0.5
	node.rotation = deg_to_rad(_rng.randf_range(-9.0, 9.0))
	node.scale = Vector2.ZERO
	add_child(node)
	var big := Vector2.ONE * size_mult
	_popups.append(node)
	var tw := create_tween()
	tw.tween_property(node, "scale", big * 1.25, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", big, 0.08)
	tw.tween_interval(POPUP_TIME - 0.5)
	tw.tween_property(node, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_free_popup.bind(node))


func _free_popup(node: Control) -> void:
	_popups.erase(node)
	node.queue_free()


func _make_popup_node(word: StringName) -> Control:
	var path := AssetLoader.onomatopoeia_path(String(word))
	if AssetLoader.has_asset(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(380, 380.0 * tr.texture.get_height() / maxf(tr.texture.get_width(), 1.0))
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	# Generated fallback: bold outlined lettering.
	var style: Array = WORD_STYLE.get(word, [String(word).to_upper() + "!", Color.WHITE, Color.BLACK])
	var label := Label.new()
	var word_key := "WORD_" + String(word).to_upper()
	var word_text := TranslationServer.translate(word_key)
	label.text = style[0] if word_text == word_key else word_text
	label.add_theme_font_size_override(&"font_size", 110)
	label.add_theme_color_override(&"font_color", style[1])
	label.add_theme_color_override(&"font_outline_color", style[2])
	label.add_theme_constant_override(&"outline_size", 26)
	label.add_theme_constant_override(&"shadow_offset_x", 6)
	label.add_theme_constant_override(&"shadow_offset_y", 8)
	label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.5))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size = label.get_minimum_size()
	return label


func _kart_pos() -> Vector3:
	return kart.global_position + Vector3(0, 1.4, 0)


func _is_mine(id: int) -> bool:
	return kart != null and id == kart.kart_id


func _on_landed(id: int, impact: float) -> void:
	# Popups are only for hits (given or taken); a hard landing just flashes the screen.
	if _is_mine(id) and impact >= HARD_LANDING_SPEED:
		flash(clampf(impact * 0.04, 0.2, 0.6))


## Pure rule: which lettering a hit from `source` gets.
static func hit_word(source: StringName) -> StringName:
	return HIT_WORDS.get(source, HIT_WORD_DEFAULT)


## Pure rule: slow motion only in offline single player (no split screen, no network).
static func slowmo_allowed(is_local_only: bool, online: bool) -> bool:
	return not is_local_only and not online


func _on_hit(id: int, source: StringName) -> void:
	if not _is_mine(id):
		return
	# The popup is forced past the per-word cooldown: a hit always deserves its lettering.
	_cooldown.erase(hit_word(source))
	show_popup(hit_word(source), _kart_pos(), 1.35)
	flash(0.7)
	if slowmo_allowed(local_only, NetSession.is_online()):
		_hit_slowmo()


func _hit_slowmo() -> void:
	if not is_equal_approx(Engine.time_scale, 1.0):
		return   # finish cinematic / debug scale already running
	_slowmo_token += 1
	var token := _slowmo_token
	Engine.time_scale = HIT_SLOWMO_SCALE
	await get_tree().create_timer(HIT_SLOWMO_TIME, true, false, true).timeout
	if token == _slowmo_token and is_equal_approx(Engine.time_scale, HIT_SLOWMO_SCALE):
		Engine.time_scale = 1.0


func _on_surface_changed(id: int, surface_id: StringName) -> void:
	# No lettering for mud / water any more (popups are for hits only); the windshield still gets muddy.
	if not _is_mine(id):
		return
	if surface_id == &"mud" and absf(kart.forward_speed) >= MUD_SPLAT_MIN_SPEED:
		splat_mud(1.0)
