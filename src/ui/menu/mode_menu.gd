class_name ModeMenu
extends MenuScreen
## Mode selection after the driver/kart choice: Grand Prix (cup), single race, time trial,
## battle (balloons / capture the flag) and mirror mode. Fills GameSession and starts the race.

const CUP_DIR := "res://data/cups"
const TRACK_DIR := "res://data/tracks"

const MODES: Array[GameMode.Kind] = [
	GameMode.Kind.GRAND_PRIX, GameMode.Kind.SINGLE_RACE, GameMode.Kind.TIME_TRIAL,
	GameMode.Kind.BATTLE_BALLOON, GameMode.Kind.BATTLE_CTF,
]

var _cups: Array[CupData] = []
var _tracks: Array[TrackData] = []
var _mode_spinner: OptionSpinner
var _cup_spinner: OptionSpinner
var _track_spinner: OptionSpinner
var _mirror_spinner: OptionSpinner
var _bonus_spinner: OptionSpinner
var _start: Button
var _info: Label
var _preview: VBoxContainer


static func load_tracks() -> Array[TrackData]:
	var out: Array[TrackData] = []
	out.assign(SelectMenu.load_resources(TRACK_DIR))
	return out


static func track_labels(tracks: Array[TrackData]) -> Array[String]:
	var out: Array[String] = []
	for t in tracks:
		var lock := "" if SaveManager.is_unlocked("tracks", String(t.id)) else "  [x]"
		out.append(TranslationServer.translate(t.display_key) + lock)
	return out


func _ready() -> void:
	back_scene = SELECT_MENU
	_cups.assign(SelectMenu.load_resources(CUP_DIR))
	_tracks = load_tracks()
	super()


func _build(root: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	root.add_child(row)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	row.add_child(col)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	_preview = VBoxContainer.new()
	_preview.alignment = BoxContainer.ALIGNMENT_CENTER
	_preview.add_theme_constant_override("separation", 14)
	panel.add_child(_preview)
	col.add_child(make_label("MODE_TITLE", "TitleLabel"))

	var mode_labels: Array[String] = []
	for m in MODES:
		mode_labels.append(tr(GameMode.name_key(m)))
	_mode_spinner = OptionSpinner.new().setup(mode_labels, 0)
	_mode_spinner.custom_minimum_size.x = 520
	_mode_spinner.changed.connect(func(_i: int) -> void: _refresh())
	col.add_child(_mode_spinner)

	_cup_spinner = OptionSpinner.new().setup(_cup_labels(), 0)
	_cup_spinner.changed.connect(func(_i: int) -> void: _refresh())
	col.add_child(_cup_spinner)

	_track_spinner = OptionSpinner.new().setup(track_labels(_tracks), 0)
	_track_spinner.changed.connect(func(_i: int) -> void: _refresh())
	col.add_child(_track_spinner)

	_mirror_spinner = OptionSpinner.new().setup([tr("MODE_MIRROR_OFF"), tr("MODE_MIRROR_ON")] as Array[String], 0)
	_mirror_spinner.changed.connect(func(_i: int) -> void: _refresh())
	col.add_child(_mirror_spinner)

	# Lobby switch for tiny driver passives (default off, keeps online matches fair).
	_bonus_spinner = OptionSpinner.new().setup([tr("LOBBY_DRIVER_BONUSES_OFF"), tr("LOBBY_DRIVER_BONUSES_ON")] as Array[String], 1 if GameSession.driver_bonuses else 0)
	_bonus_spinner.changed.connect(func(i: int) -> void: GameSession.driver_bonuses = i == 1)
	col.add_child(_bonus_spinner)

	_info = Label.new()
	col.add_child(_info)
	_start = make_button("SELECT_START", _on_start, 380)
	col.add_child(_start)
	col.add_child(make_button("MENU_BACK", _on_back, 380))
	_refresh()


func _first_focus() -> Control:
	return _mode_spinner


func _mode() -> GameMode.Kind:
	return MODES[_mode_spinner.index]


func _refresh() -> void:
	var mode := _mode()
	_cup_spinner.visible = mode == GameMode.Kind.GRAND_PRIX and not _cups.is_empty()
	_track_spinner.visible = mode == GameMode.Kind.SINGLE_RACE or mode == GameMode.Kind.TIME_TRIAL
	_mirror_spinner.visible = GameMode.supports_mirror(mode)
	var reason := ""
	if mode == GameMode.Kind.GRAND_PRIX and not _cups.is_empty() \
			and not SaveManager.is_unlocked("cups", String(_cups[_cup_spinner.index].id)):
		var need := _cups[_cup_spinner.index].requires_cup
		reason = tr("MODE_LOCKED_CUP") % tr("CUP_" + String(need).trim_prefix("cup_").to_upper()) \
				if need != &"" else tr("MODE_LOCKED_CUP_GENERIC")
	elif _track_spinner.visible and not _tracks.is_empty() \
			and not SaveManager.is_unlocked("tracks", String(_tracks[_track_spinner.index].id)):
		reason = tr("MODE_LOCKED_TRACK")
	elif _mirror_spinner.visible and _mirror_spinner.index == 1 and not GameSession.is_mirror_unlocked():
		reason = tr("MODE_LOCKED_MIRROR")
	_info.text = reason
	_start.disabled = reason != ""
	_start.text = tr("SELECT_START")
	_refresh_preview(mode)


## Right-hand panel: cup card with the top-down maps of its tracks, or the map of one track.
func _refresh_preview(mode: GameMode.Kind) -> void:
	for c in _preview.get_children():
		_preview.remove_child(c)
		c.queue_free()
	if mode == GameMode.Kind.GRAND_PRIX and not _cups.is_empty():
		var cup := _cups[_cup_spinner.index]
		_preview.add_child(_cup_header(cup))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.add_theme_constant_override("h_separation", 20)
		grid.add_theme_constant_override("v_separation", 16)
		for t in cup.tracks:
			grid.add_child(_track_card(t, 420, 220))
		_preview.add_child(grid)
	elif _track_spinner.visible and not _tracks.is_empty():
		var t := _tracks[_track_spinner.index]
		_preview.add_child(_track_card(t, 620, 380))
		var twist := Label.new()
		twist.text = tr(t.twist_key)
		twist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		twist.custom_minimum_size.x = 620
		twist.add_theme_font_size_override("font_size", 24)
		_preview.add_child(twist)
	else:
		var l := make_label(GameMode.name_key(_mode()), "TitleLabel")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_preview.add_child(l)


func _cup_header(cup: CupData) -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 18)
	var icon_id := String(cup.id).trim_prefix("cup_")
	var path := AssetLoader.ui_path("cup_icon_" + ("sand" if icon_id == "sun" else icon_id))
	if AssetLoader.has_asset(path):
		var tr_ := TextureRect.new()
		tr_.texture = load(path)
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_.custom_minimum_size = Vector2(96, 96)
		h.add_child(tr_)
		var tw := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tr_.pivot_offset = Vector2(48, 48)
		tw.tween_property(tr_, "rotation_degrees", 6.0, 0.9)
		tw.tween_property(tr_, "rotation_degrees", -6.0, 0.9)
	var name_l := make_label(cup.display_key, "TitleLabel")
	h.add_child(name_l)
	return h


func _track_card(t: TrackData, w: int, h: int) -> Control:
	var locked := not SaveManager.is_unlocked("tracks", String(t.id))
	var box := VBoxContainer.new()
	var map := TrackMap.new()
	map.custom_minimum_size = Vector2(w, h)
	map.set_track(StringName(t.track_asset_id) if TrackDefs.has(StringName(t.track_asset_id)) else t.id, locked)
	box.add_child(map)
	var n := Label.new()
	n.text = tr(t.display_key) + ("  [x]" if locked else "")
	n.add_theme_font_size_override("font_size", 26)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.clip_text = true
	n.custom_minimum_size.x = w
	box.add_child(n)
	return box


func _cup_labels() -> Array[String]:
	var out: Array[String] = []
	for c in _cups:
		var lock := "" if SaveManager.is_unlocked("cups", String(c.id)) else "  [x]"
		out.append(tr(c.display_key) + lock)
	return out


func _on_start() -> void:
	var mode := _mode()
	var mirror := _mirror_spinner.visible and _mirror_spinner.index == 1
	match mode:
		GameMode.Kind.GRAND_PRIX:
			var cup := _cups[_cup_spinner.index]
			if not SaveManager.is_unlocked("cups", String(cup.id)):
				return
			GameSession.start_grand_prix(cup, mirror)
		GameMode.Kind.SINGLE_RACE, GameMode.Kind.TIME_TRIAL:
			GameSession.start_single(mode, _tracks[_track_spinner.index], mirror)
		_:
			GameSession.start_battle(mode)
	go(RACE_SCENE)
