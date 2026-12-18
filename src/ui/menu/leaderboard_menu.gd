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
	for e in UnlockCatalog.entries():
		if e["category"] == "tracks" and SaveManager.is_unlocked("tracks", String(e["id"])):
			_tracks.append(e)
	Leaderboards.entries_ready.connect(_on_entries)
	super()
	_reload()


func _build(root: Control) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)
	col.add_child(make_label("LB_TITLE", "TitleLabel"))
	var trophy_path := AssetLoader.ui_path("rank_trophy")
	if AssetLoader.has_asset(trophy_path):
		var trophy := TextureRect.new()
		trophy.texture = load(trophy_path)
		trophy.custom_minimum_size = Vector2(96, 96)
		trophy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		trophy.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(trophy)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 20)
	col.add_child(nav)
	var prev := make_button("LB_PREV", func() -> void: _step(-1), 120)
	nav.add_child(prev)
	_first = prev
	_title = Label.new()
	_title.custom_minimum_size.x = 760
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 38)
	nav.add_child(_title)
	nav.add_child(make_button("LB_NEXT", func() -> void: _step(1), 120))
	var scope := make_button("LB_GLOBAL", func() -> void: pass, 360)
	scope.pressed.connect(func() -> void:
		_friends = not _friends
		scope.text = tr("LB_FRIENDS") if _friends else tr("LB_GLOBAL")
		_reload())
	col.add_child(scope)
	_rows = VBoxContainer.new()
	_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	col.add_child(_rows)
	_status = Label.new()
	_status.theme_type_variation = &"HintLabel"
	col.add_child(_status)
	col.add_child(make_button("MENU_BACK", _on_back, 460))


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
		c.queue_free()
	for e: Dictionary in entries.slice(0, ROWS):
		var l := Label.new()
		l.text = "%3d.  %-24s %s" % [int(e["rank"]), String(e["name"]), Leaderboards.score_to_text(int(e["score"]))]
		l.add_theme_font_size_override("font_size", 30)
		l.add_theme_color_override("font_color", ComicTheme.YELLOW if e["is_me"] else ComicTheme.PAPER)
		_rows.add_child(l)
