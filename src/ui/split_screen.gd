class_name SplitScreen
extends Control
## Local multiplayer view for 2 to 4 players. Each player gets a SubViewport that shares the
## 3D world of the main viewport and holds its own chase camera, comic VFX and HUD. With 3
## players the free fourth quadrant shows a live standings board.
##
## For a single player the race scene skips this class and adds camera and HUD directly.

const MAX_PLAYERS := 4
const GAP := 4.0
const HUD_WIDTH := 1920.0

var race: RaceManager
var views: Array[PlayerView] = []

var _board: Label
var _board_timer := 0.0


class PlayerView:
	extends RefCounted
	var index := 0
	var kart: KartBody
	var container: SubViewportContainer
	var viewport: SubViewport
	var camera: ChaseCamera
	var hud: RaceHud
	var comic: ComicVfx


## Pixel rectangles (position, size) for `count` players inside `area`, with a gap between them.
## 1: full screen. 2: stacked top/bottom. 3 and 4: 2x2 grid (the 4th cell is unused with 3 players).
static func layout_rects(count: int, area: Vector2, gap: float = GAP) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	match clampi(count, 1, MAX_PLAYERS):
		1:
			rects.append(Rect2(Vector2.ZERO, area))
		2:
			var h := (area.y - gap) * 0.5
			rects.append(Rect2(0, 0, area.x, h))
			rects.append(Rect2(0, h + gap, area.x, h))
		_:
			var w := (area.x - gap) * 0.5
			var h := (area.y - gap) * 0.5
			for i in clampi(count, 3, MAX_PLAYERS):
				rects.append(Rect2((i % 2) * (w + gap), (i / 2) * (h + gap), w, h))
	return rects


## The free quadrant used for the standings board (only with exactly 3 players).
static func spare_rect(count: int, area: Vector2, gap: float = GAP) -> Rect2:
	if count != 3:
		return Rect2()
	var w := (area.x - gap) * 0.5
	var h := (area.y - gap) * 0.5
	return Rect2(w + gap, h + gap, w, h)


## Height of the HUD design canvas (width is always 1920) so it matches a viewport's aspect.
static func hud_canvas_for(viewport_size: Vector2) -> Vector2:
	return Vector2(HUD_WIDTH, roundf(HUD_WIDTH * viewport_size.y / maxf(viewport_size.x, 1.0)))


## Builds the views. `karts` are the local players' karts in player order.
func setup(race_manager: RaceManager, karts: Array[KartBody], area: Vector2) -> void:
	race = race_manager
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var rects := layout_rects(karts.size(), area)
	for i in karts.size():
		views.append(_build_view(i, karts[i], rects[i]))
	var spare := spare_rect(karts.size(), area)
	if spare.size != Vector2.ZERO:
		_build_board(spare)


func _build_view(i: int, kart: KartBody, rect: Rect2) -> PlayerView:
	var v := PlayerView.new()
	v.index = i
	v.kart = kart
	v.container = SubViewportContainer.new()
	v.container.name = "View%d" % i
	v.container.stretch = true
	v.container.position = rect.position
	v.container.size = rect.size
	v.container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v.container)

	v.viewport = SubViewport.new()
	v.viewport.size = Vector2i(rect.size)
	v.viewport.handle_input_locally = false
	v.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Same 2D design width for every layout; the HUD handles the height itself.
	var canvas := hud_canvas_for(rect.size)
	v.viewport.size_2d_override = Vector2i(canvas)
	v.viewport.size_2d_override_stretch = true
	# Sub-viewports do not inherit the graphics settings of the window.
	v.viewport.msaa_3d = get_viewport().msaa_3d
	v.viewport.scaling_3d_mode = get_viewport().scaling_3d_mode
	v.viewport.scaling_3d_scale = get_viewport().scaling_3d_scale
	v.container.add_child(v.viewport)

	v.camera = ChaseCamera.new()
	v.camera.name = "ChaseCamera"
	v.camera.target = kart
	v.viewport.add_child(v.camera)

	v.comic = ComicVfx.new()
	v.comic.name = "ComicVfx"
	v.comic.kart = kart
	v.comic.local_only = true
	v.viewport.add_child(v.comic)

	v.hud = RaceHud.new()
	v.hud.name = "RaceHud"
	v.hud.race = race
	v.hud.kart = kart
	v.hud.canvas_size = canvas
	v.viewport.add_child(v.hud)
	return v


func _build_board(rect: Rect2) -> void:
	_board = Label.new()
	_board.position = rect.position + Vector2(24, 16)
	_board.size = rect.size - Vector2(48, 32)
	_board.add_theme_font_size_override(&"font_size", 34)
	_board.add_theme_color_override(&"font_color", Color.WHITE)
	_board.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_board.add_theme_constant_override(&"outline_size", 6)
	add_child(_board)


func _process(delta: float) -> void:
	if _board == null or race == null:
		return
	_board_timer -= delta
	if _board_timer > 0.0:
		return
	_board_timer = 0.25
	_board.text = standings_text(race)


## Text for the standings board: place, kart id and lap for the first 8 racers.
static func standings_text(race_manager: RaceManager) -> String:
	var lines: PackedStringArray = []
	var order := race_manager.standings()
	for i in mini(order.size(), 8):
		var k: KartBody = order[i]
		var r := race_manager.racer_for(k.kart_id)
		var tag := "P%d" % (k.kart_id + 1) if r != null and r.bot == null else "Bot %d" % k.kart_id
		lines.append("%d. %s  L%d" % [i + 1, tag, r.progress.current_lap() if r != null else 1])
	return "\n".join(lines)
