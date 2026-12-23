class_name Leaderboard
extends CanvasLayer
## Shown after every race (replaces the podium): rank, name and – in a Grand Prix – points plus
## an arrow for how the overall position changed compared with the previous race.
## Emits `finished` when the player continues.

signal finished

const COL_UP := Color(0.3, 1.0, 0.4)
const COL_DOWN := Color(1.0, 0.35, 0.3)
const COL_SAME := Color(0.8, 0.8, 0.8)

var _done := false
var _rows: Array = []   # [{id, name, points (-1 = none), delta (+ up, - down, 0 same), is_player, new (no previous)}]


func _init() -> void:
	layer = 25


## `order`: kart ids from 1st to last. `names`: kart_id -> display name.
## `info`: kart_id -> {"char": character id (portrait), "time": finish time in s, < 0 = none}.
## `points`: kart_id -> total points (empty = not a Grand Prix). `previous`: kart ids in the
## ranking before this race (empty on the first race / outside a Grand Prix).
func setup(order: Array[int], names: Dictionary, player_id: int, points := {}, previous: Array[int] = [], info := {}) -> void:
	_rows.clear()
	for i in order.size():
		var id := order[i]
		var delta := 0
		var prev_idx := previous.find(id)
		if prev_idx >= 0:
			delta = prev_idx - i
		_rows.append({
			"id": id, "name": names.get(id, str(id)), "points": int(points.get(id, -1)),
			"delta": delta, "is_player": id == player_id, "new": prev_idx < 0,
			"char": String(info.get(id, {}).get("char", "")), "time": float(info.get(id, {}).get("time", -1.0)),
		})


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = ComicTheme.build()
	add_child(root)
	var backdrop := ComicBackdrop.new()
	backdrop.bg_name = "results"
	root.add_child(backdrop)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stage)
	var content := MenuFrame.build(stage, tr("RES_TITLE"))
	_add_trophy(stage)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	content.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(_label(tr("RES_DRIVER").to_upper(), 0, HORIZONTAL_ALIGNMENT_LEFT, false, ComicTheme.YELLOW, 24, 136))
	head.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _has_points():
		head.add_child(_label(tr("RES_POINTS").to_upper(), 140, HORIZONTAL_ALIGNMENT_RIGHT, false, ComicTheme.YELLOW, 24))
		head.add_child(_label("", 120, HORIZONTAL_ALIGNMENT_LEFT, false, ComicTheme.YELLOW, 24))
	else:
		head.add_child(_label(tr("TT_TIME").to_upper(), 220, HORIZONTAL_ALIGNMENT_RIGHT, false, ComicTheme.YELLOW, 24, 30))
	col.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	var own: Button = null
	for i in _rows.size():
		var r := _make_row(i, _rows[i])
		list.add_child(r)
		_reveal(r, i)
		if _rows[i]["is_player"]:
			own = r

	var footer := HintFooter.new()
	footer.show_back = false
	footer.confirm_key = "LB_CONTINUE"
	footer.confirm_pressed.connect(_continue)
	stage.add_child(footer)
	# Own row has the focus (scrolls into view); accept on any row continues.
	(func() -> void:
		var target: Button = own if own != null else (list.get_child(0) as Button if list.get_child_count() > 0 else null)
		if target != null and is_instance_valid(target) and target.is_inside_tree():
			target.grab_focus()).call_deferred()


func _has_points() -> bool:
	return not _rows.is_empty() and int(_rows[0]["points"]) >= 0


func _continue() -> void:
	if _done:
		return
	_done = true
	AudioManager.play_sfx(&"ui_select", "UI")
	finished.emit()
	queue_free()


## Rows fade in from the winner down.
func _reveal(row: Control, i: int) -> void:
	row.modulate.a = 0.0
	var tw := row.create_tween()
	tw.tween_interval(0.12 + 0.07 * i)
	tw.tween_callback(func() -> void: AudioManager.play_sfx(&"ui_move", "UI", null, 1.3 - 0.05 * i, -6.0))
	tw.tween_property(row, "modulate:a", 1.0, 0.18)


## Back (B / Esc) continues as well: there is nothing to go back to.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_continue()


## Gold cup in the frame's top right corner (like mockup_results).
func _add_trophy(stage: Control) -> void:
	var path := AssetLoader.ui_path("cup_trophy")
	if not AssetLoader.has_asset(path):
		return
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.anchor_left = 1450.0 / 1920.0
	t.anchor_right = 1670.0 / 1920.0
	t.anchor_top = 50.0 / 1080.0
	t.anchor_bottom = 270.0 / 1080.0
	t.rotation_degrees = 8.0
	stage.add_child(t)


func _make_row(i: int, row: Dictionary) -> Button:
	var me: bool = row["is_player"]
	var b := Button.new()
	b.theme_type_variation = &"ResultsRowYou" if me else &"ResultsRow"
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 90)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(_continue)
	b.mouse_entered.connect(b.grab_focus)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 14)
	b.add_child(margin)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(h)
	var place := AssetLoader.ui_path("place_%d" % (i + 1))
	if i < 8 and AssetLoader.has_asset(place):
		var m := TextureRect.new()
		m.texture = load(place)
		m.custom_minimum_size = Vector2(64, 64)
		m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(m)
	else:
		h.add_child(_label("%d." % (i + 1), 64, HORIZONTAL_ALIGNMENT_CENTER, me, ComicTheme.PAPER, 32))
	var face := AssetLoader.character_icon_path(String(row["char"]))
	if String(row["char"]) != "" and AssetLoader.has_asset(face):
		var f := TextureRect.new()
		f.texture = load(face)
		f.custom_minimum_size = Vector2(64, 64)
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(f)
	var name_l := _label(String(row["name"]), 0, HORIZONTAL_ALIGNMENT_LEFT, me, ComicTheme.PAPER, 32)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	h.add_child(name_l)
	if int(row["points"]) >= 0:
		h.add_child(_label("%d" % row["points"], 140, HORIZONTAL_ALIGNMENT_RIGHT, me, ComicTheme.PAPER, 32))
		var arrow := "" if row["new"] else ("▲ %d" % row["delta"] if row["delta"] > 0 else ("▼ %d" % -row["delta"] if row["delta"] < 0 else "–"))
		var al := _label(arrow, 120, HORIZONTAL_ALIGNMENT_LEFT, me, COL_SAME, 28)
		if not me:
			var ac: Color = COL_UP if row["delta"] > 0 else (COL_DOWN if row["delta"] < 0 else COL_SAME)
			al.add_theme_color_override("font_color", ac)
			al.set_meta("base_color", ac)
		h.add_child(al)
	elif float(row["time"]) >= 0.0:
		h.add_child(_label(RaceHud._format_time(row["time"]), 220, HORIZONTAL_ALIGNMENT_RIGHT, me, ComicTheme.PAPER, 32))
	# Dark text on the yellow focus/own row, light text with outline on dark rows.
	var labels: Array = []
	for c in h.get_children():
		if c is Label:
			labels.append(c)
	b.focus_entered.connect(func() -> void:
		for l: Label in labels:
			l.add_theme_constant_override("outline_size", 0)
			l.add_theme_color_override("font_color", ComicTheme.INK))
	b.focus_exited.connect(func() -> void:
		for l: Label in labels:
			l.add_theme_constant_override("outline_size", 0 if me else 4)
			if me:
				l.add_theme_color_override("font_color", ComicTheme.INK)
			elif l.get_meta("base_color", null) != null:
				l.add_theme_color_override("font_color", l.get_meta("base_color")))
	return b


## `me` rows (yellow) use dark text. The colour is remembered so focus changes can restore it.
func _label(text: String, width: int, align: HorizontalAlignment, me: bool, color: Color, size: int, extra := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = width + extra
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	var c := ComicTheme.INK if me else color
	l.add_theme_color_override("font_color", c)
	l.set_meta("base_color", c)
	l.add_theme_constant_override("outline_size", 0 if me else 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
