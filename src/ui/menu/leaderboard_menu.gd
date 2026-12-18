extends MenuScreen
## Time trial leaderboards per track (Steam). Left/right buttons switch the track, a toggle
## switches between global and friends. Offline it shows the player's own best time.

const ROWS := 12

var _tracks: Array[Dictionary] = []
var _index := 0
var _friends := false
var _title: Label
var _rows: VBoxContainer
var _status: Label
var _first: Button


func _ready() -> void:
	back_scene = MAIN_MENU
	title_key = "LB_TITLE"
	bg_name = "leaderboard"
	for e in UnlockCatalog.entries():
		if e["category"] == "tracks" and SaveManager.is_unlocked("tracks", String(e["id"])):
			_tracks.append(e)
	Leaderboards.entries_ready.connect(_on_entries)
	super()
	_reload()


func _build(root: Control) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	root.add_child(col)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	col.add_child(nav)
	var prev := make_button("LB_PREV", func() -> void: _step(-1), 110, "arrow_left")
	prev.text = ""
	_first = prev
	nav.add_child(prev)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 42)
	nav.add_child(_title)
	var next := make_button("LB_NEXT", func() -> void: _step(1), 110, "arrow_right")
	next.text = ""
	nav.add_child(next)
	var scope := make_button("LB_GLOBAL", func() -> void: pass, 330)
	scope.add_theme_font_size_override("font_size", 32)
	scope.pressed.connect(func() -> void:
		_friends = not _friends
		scope.text = (tr("LB_FRIENDS") if _friends else tr("LB_GLOBAL")).to_upper()
		_reload())
	nav.add_child(scope)

	# Column header, then the scrolling standings rows.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_cell(tr("LB_COL_DRIVER"), 0, HORIZONTAL_ALIGNMENT_LEFT, true, 130))
	head.add_child(_cell(tr("LB_COL_TIME"), 260, HORIZONTAL_ALIGNMENT_RIGHT, false, 0))
	col.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	_status = Label.new()
	_status.theme_type_variation = &"HintLabel"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)


## Yellow column-header / row cell. `fill` = expands; `pad` = left padding (room for the place medal).
func _cell(text: String, width: int, align: HorizontalAlignment, fill: bool, pad: int) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.horizontal_alignment = align
	l.custom_minimum_size.x = width + pad
	if fill:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", ComicTheme.YELLOW)
	l.add_theme_font_size_override("font_size", 24)
	return l


func _first_focus() -> Control:
	return _first


func _step(dir: int) -> void:
	if _tracks.is_empty():
		return
	_index = posmod(_index + dir, _tracks.size())
	_reload()


func _track_id() -> String:
	return String(_tracks[_index]["id"]) if not _tracks.is_empty() else ""


func _reload() -> void:
	if _title == null or _tracks.is_empty():
		return
	_title.text = tr(String(_tracks[_index]["key"]))
	for c in _rows.get_children():
		c.queue_free()
	var local := Leaderboards.local_entry(_track_id())
	if Leaderboards.is_online():
		_status.text = tr("LB_LOADING")
		Leaderboards.request(Leaderboards.track_board(_track_id()), _friends)
	else:
		_status.text = tr("LB_OFFLINE")
		_show([local] if not local.is_empty() else [])


func _on_entries(board: String, entries: Array) -> void:
	if _tracks.is_empty() or board != Leaderboards.track_board(_track_id()):
		return
	_status.text = "" if not entries.is_empty() else tr("LB_EMPTY")
	_show(entries)


func _show(entries: Array) -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for e: Dictionary in entries.slice(0, ROWS):
		_rows.add_child(_make_row(e))


## One standings row: place medal (ui_place_1..8, plain number beyond), name, time. Own row = yellow.
func _make_row(e: Dictionary) -> Button:
	var me := bool(e["is_me"])
	var row := Button.new()
	row.theme_type_variation = &"ResultsRowYou" if me else &"ResultsRow"
	row.focus_mode = Control.FOCUS_ALL
	row.custom_minimum_size = Vector2(0, 92)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_entered.connect(row.grab_focus)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 14)
	row.add_child(margin)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(h)
	var rank := int(e["rank"])
	var place := AssetLoader.ui_path("place_%d" % rank)
	if rank >= 1 and rank <= 8 and AssetLoader.has_asset(place):
		var m := TextureRect.new()
		m.texture = load(place)
		m.custom_minimum_size = Vector2(64, 64)
		m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(m)
	else:
		var n := Label.new()
		n.text = "%d" % rank
		n.custom_minimum_size.x = 64
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(n)
	var name_l := Label.new()
	name_l.text = String(e["name"])
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	var time_l := Label.new()
	time_l.text = Leaderboards.score_to_text(int(e["score"]))
	time_l.custom_minimum_size.x = 240
	time_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var labels: Array[Label] = [name_l, time_l]
	for l in labels:
		l.add_theme_font_size_override("font_size", 32)
		l.add_theme_color_override("font_color", ComicTheme.INK if me else ComicTheme.PAPER)
		l.add_theme_constant_override("outline_size", 0 if me else 4)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
	row.focus_entered.connect(func() -> void:
		for l in labels:
			l.add_theme_color_override("font_color", ComicTheme.INK)
			l.add_theme_constant_override("outline_size", 0))
	row.focus_exited.connect(func() -> void:
		for l in labels:
			l.add_theme_color_override("font_color", ComicTheme.INK if me else ComicTheme.PAPER)
			l.add_theme_constant_override("outline_size", 0 if me else 4))
	return row
