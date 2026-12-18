class_name Leaderboard
extends CanvasLayer
## Shown after every race (replaces the podium): rank, name and – in a Grand Prix – points plus
## an arrow for how the overall position changed compared with the previous race.
## Emits `finished` when the player continues.

signal finished

const COL_UP := Color(0.3, 1.0, 0.4)
const COL_DOWN := Color(1.0, 0.35, 0.3)
const COL_SAME := Color(0.8, 0.8, 0.8)

var _rows: Array = []   # [{id, name, points (-1 = none), delta (+ up, - down, 0 same), is_player, new (no previous)}]


func _init() -> void:
	layer = 25


## `order`: kart ids from 1st to last. `names`: kart_id -> display name.
## `points`: kart_id -> total points (empty = not a Grand Prix). `previous`: kart ids in the
## ranking before this race (empty on the first race / outside a Grand Prix).
func setup(order: Array[int], names: Dictionary, player_id: int, points := {}, previous: Array[int] = []) -> void:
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
		})


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.theme = ComicTheme.build()
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	center.add_child(col)
	var title := Label.new()
	title.text = tr("LB_TITLE")
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	for i in _rows.size():
		col.add_child(_make_row(i, _rows[i]))
	var b := Button.new()
	b.text = tr("LB_CONTINUE")
	b.custom_minimum_size = Vector2(520, 70)
	b.pressed.connect(func() -> void:
		finished.emit()
		queue_free())
	col.add_child(b)
	(func() -> void:
		if is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()).call_deferred()


func _make_row(i: int, row: Dictionary) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var cells := [
		["%d." % (i + 1), 70, HORIZONTAL_ALIGNMENT_RIGHT],
		[row["name"], 260, HORIZONTAL_ALIGNMENT_LEFT],
		[("%d" % row["points"]) if row["points"] >= 0 else "", 90, HORIZONTAL_ALIGNMENT_RIGHT],
	]
	for c in cells:
		h.add_child(_label(c[0], c[1], c[2], row["is_player"]))
	var arrow := "" if row["new"] else ("▲ %d" % row["delta"] if row["delta"] > 0 else ("▼ %d" % -row["delta"] if row["delta"] < 0 else "–"))
	var al := _label(arrow, 90, HORIZONTAL_ALIGNMENT_LEFT, false)
	al.add_theme_color_override("font_color", COL_UP if row["delta"] > 0 else (COL_DOWN if row["delta"] < 0 else COL_SAME))
	h.add_child(al)
	return h


func _label(text: String, width: int, align: HorizontalAlignment, highlight: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = width
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", 30)
	if highlight:
		l.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
	return l
