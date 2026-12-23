class_name ScreenWipe
extends CanvasLayer
## Scene change behind a slanted checker wipe. The node lives directly under the root, so it
## survives the change. With a track it also shows the loading card (map, twist, driving tip).
## Use: `ScreenWipe.go(get_tree(), path)` or `ScreenWipe.reload(get_tree())`.

const CLOSE_TIME := 0.24
const OPEN_TIME := 0.34
const TIP_COUNT := 8

static var _active: ScreenWipe
static var _tip := -1

var _cover: Cover
var _card: Control
var _track: TrackData
var _blocking := true


## The slanted slab. `progress` 0..1 closes from the left, 1..2 opens towards the right.
class Cover extends Control:
	const SKEW := 220.0
	const CELL := 36.0
	var progress := 0.0:
		set(v):
			progress = v
			queue_redraw()

	func _draw() -> void:
		var w := size.x + SKEW * 2.0
		var left := -SKEW * 2.0 if progress <= 1.0 else lerpf(-SKEW * 2.0, size.x + SKEW, progress - 1.0)
		var right := lerpf(-SKEW * 2.0, size.x + SKEW, progress) if progress <= 1.0 else w
		if right <= left:
			return
		draw_colored_polygon(PackedVector2Array([Vector2(left + SKEW, 0), Vector2(right + SKEW, 0),
				Vector2(right, size.y), Vector2(left, size.y)]), ComicTheme.INK)
		_edge(right if progress <= 1.0 else left - CELL * 2.0)

	func _edge(x: float) -> void:
		var rows := int(ceilf(size.y / CELL))
		for row in rows:
			var y := row * CELL
			var shift := SKEW * (1.0 - y / size.y)
			for c in 2:
				var tint := ComicTheme.PAPER if (row + c) % 2 == 0 else ComicTheme.TEAL
				draw_rect(Rect2(x + shift + c * CELL, y, CELL + 1.0, CELL + 1.0), tint)


## True while a change is on its way (further requests are ignored).
static func is_busy() -> bool:
	return is_instance_valid(_active)


static func go(tree: SceneTree, scene_path: String, track: TrackData = null) -> void:
	_start(tree, func() -> void: tree.change_scene_to_file(scene_path), track)


static func reload(tree: SceneTree, track: TrackData = null) -> void:
	_start(tree, func() -> void: tree.reload_current_scene(), track)


static func _start(tree: SceneTree, change: Callable, track: TrackData) -> void:
	if is_busy():
		return
	var wipe := ScreenWipe.new()
	wipe._track = track
	_active = wipe
	tree.root.add_child(wipe)
	wipe._run(change)


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover = Cover.new()
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_cover)


func _run(change: Callable) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_cover, "progress", 1.0, CLOSE_TIME)
	await tw.finished
	if _track != null:
		_build_card()
	# Draw the closed cover before loading blocks the main thread.
	await get_tree().process_frame
	await get_tree().process_frame
	change.call()
	# Skip the long frame(s) of the scene start, otherwise the opening would jump.
	for i in 4:
		await get_tree().process_frame
	_blocking = false
	_active = null
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _card != null:
		_card.visible = false
	tw = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cover, "progress", 2.0, OPEN_TIME)
	tw.tween_callback(queue_free)


## No clicks or button presses reach the old or half-built screen.
func _input(event: InputEvent) -> void:
	if _blocking and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


func _build_card() -> void:
	_card = CenterContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.theme = ComicTheme.build()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	_card.add_child(col)
	if GameSession.active and GameSession.mode == GameMode.Kind.GRAND_PRIX and GameSession.cup != null:
		col.add_child(_line("%s   %s %d/%d" % [tr(GameSession.cup.display_key), tr("GP_RACE"),
				GameSession.track_index + 1, GameSession.cup.tracks.size()], 34, ComicTheme.TEAL))
	var title := _line(tr(_track.display_key).to_upper(), 96, ComicTheme.PAPER)
	title.theme_type_variation = &"TitleLabel"
	col.add_child(title)
	var map := TrackMap.new()
	map.custom_minimum_size = Vector2(760, 380)
	map.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	map.set_track(ModeMenu.map_id(_track))
	col.add_child(map)
	col.add_child(_line(tr(_track.twist_key), 30, ComicTheme.YELLOW))
	_tip = (_tip + 1) % TIP_COUNT if _tip >= 0 else randi() % TIP_COUNT
	col.add_child(_line("%s %s" % [tr("LOAD_TIP"), tr("LOAD_TIP_%d" % (_tip + 1))], 26, ComicTheme.ICE))


static func _line(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 1300
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
