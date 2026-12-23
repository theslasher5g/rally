class_name ModeMenu
extends MenuScreen
## Mode selection after the driver/kart choice: Grand Prix (cup), single race, time trial,
## battle (balloons / capture the flag) and mirror mode. Fills GameSession and starts the race.

const CUP_DIR := "res://data/cups"
const TRACK_DIR := "res://data/tracks"

## Single race: 0 = the track's own lap count, otherwise a fixed number of laps.
const LAP_CHOICES: Array[int] = [0, 1, 2, 3, 5]

const MODES: Array[GameMode.Kind] = [
	GameMode.Kind.GRAND_PRIX, GameMode.Kind.SINGLE_RACE, GameMode.Kind.TIME_TRIAL,
	GameMode.Kind.BATTLE_BALLOON, GameMode.Kind.BATTLE_CTF,
]

const MODE_ICONS := {
	GameMode.Kind.GRAND_PRIX: "mode_grand_prix", GameMode.Kind.SINGLE_RACE: "mode_single_race",
	GameMode.Kind.TIME_TRIAL: "mode_time_trial", GameMode.Kind.BATTLE_BALLOON: "mode_battle_balloon",
	GameMode.Kind.BATTLE_CTF: "mode_battle_ctf",
}

## Last choice of this session, so a second race does not start at the first entry again.
static var _memory := {"mode": 0, "cup": "", "track": "", "laps": 0, "mirror": 0}

var _cups: Array[CupData] = []
var _tracks: Array[TrackData] = []
var _mode_spinner: OptionSpinner
var _cup_spinner: OptionSpinner
var _track_spinner: OptionSpinner
var _mirror_spinner: OptionSpinner
var _laps_spinner: OptionSpinner
var _bonus_spinner: OptionSpinner
var _bots_spinner: OptionSpinner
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
		var lock := "" if SaveManager.is_unlocked("tracks", String(t.id)) \
				else "  [%s]" % TranslationServer.translate("SELECT_LOCKED")
		out.append(TranslationServer.translate(t.display_key) + lock)
	return out


## Menu map of a track (variants such as "night" share the map of their base track).
static func map_id(t: TrackData) -> StringName:
	var asset := StringName(t.track_asset_id)
	return asset if TrackMapData.LINES.has(asset) or TrackDefs.has(asset) else t.id


func _ready() -> void:
	back_scene = SELECT_MENU
	title_key = "MODE_TITLE"
	bg_name = "mode"
	_cups.assign(SelectMenu.load_resources(CUP_DIR))
	_tracks = load_tracks()
	super()


func _build(root: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	root.add_child(row)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 520
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	_preview = VBoxContainer.new()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.alignment = BoxContainer.ALIGNMENT_CENTER
	_preview.add_theme_constant_override("separation", 10)
	row.add_child(_preview)

	var mode_labels: Array[String] = []
	for m in MODES:
		mode_labels.append(tr(GameMode.name_key(m)))
	_mode_spinner = OptionSpinner.new().setup(mode_labels, int(_memory["mode"]))
	_mode_spinner.changed.connect(func(_i: int) -> void: _refresh())
	col.add_child(_mode_spinner)

	_cup_spinner = OptionSpinner.new().setup(_cup_labels(), maxi(SelectMenu._index_of_id(_cups, _memory["cup"]), 0))
	_cup_spinner.changed.connect(func(_i: int) -> void: _refresh())
	col.add_child(_cup_spinner)

	_track_spinner = OptionSpinner.new().setup(track_labels(_tracks), maxi(SelectMenu._index_of_id(_tracks, _memory["track"]), 0))
	_track_spinner.changed.connect(func(_i: int) -> void: _refresh())
	col.add_child(_track_spinner)

	var lap_labels: Array[String] = []
	for n in LAP_CHOICES:
		lap_labels.append(tr("MODE_LAPS_DEFAULT") if n == 0 else tr("MODE_LAPS_N") % n)
	_laps_spinner = OptionSpinner.new().setup(lap_labels, int(_memory["laps"]))
	col.add_child(_laps_spinner)

	_bots_spinner = OptionSpinner.new().setup(
			[tr("LOBBY_BOTS_EASY"), tr("LOBBY_BOTS_NORMAL"), tr("LOBBY_BOTS_HARD")] as Array[String], int(GameSession.bot_level()))
	_bots_spinner.changed.connect(func(i: int) -> void:
		Settings.set_value("gameplay", "bot_level", i)
		Settings.save_settings())
	col.add_child(_bots_spinner)

	_mirror_spinner = OptionSpinner.new().setup([tr("MODE_MIRROR_OFF"), tr("MODE_MIRROR_ON")] as Array[String], int(_memory["mirror"]))
	_mirror_spinner.changed.connect(func(_i: int) -> void: _refresh())
	col.add_child(_mirror_spinner)

	# Lobby switch for tiny driver passives (default off, keeps online matches fair).
	_bonus_spinner = OptionSpinner.new().setup([tr("LOBBY_DRIVER_BONUSES_OFF"), tr("LOBBY_DRIVER_BONUSES_ON")] as Array[String], 1 if GameSession.driver_bonuses else 0)
	_bonus_spinner.changed.connect(func(i: int) -> void: GameSession.driver_bonuses = i == 1)
	col.add_child(_bonus_spinner)

	_info = Label.new()
	_info.theme_type_variation = &"HintLabel"
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", ComicTheme.YELLOW)
	col.add_child(_info)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	_start = make_button("SELECT_START", _on_start, 440)
	col.add_child(_start)
	_refresh()


func _first_focus() -> Control:
	return _mode_spinner


func _mode() -> GameMode.Kind:
	return MODES[_mode_spinner.index]


func _refresh() -> void:
	var mode := _mode()
	_cup_spinner.visible = mode == GameMode.Kind.GRAND_PRIX and not _cups.is_empty()
	_track_spinner.visible = mode == GameMode.Kind.SINGLE_RACE or mode == GameMode.Kind.TIME_TRIAL
	# Point-to-point tracks have exactly one run.
	_laps_spinner.visible = mode == GameMode.Kind.SINGLE_RACE and not _tracks.is_empty() \
			and not TrackMapData.OPEN.has(map_id(_tracks[_track_spinner.index]))
	_mirror_spinner.visible = GameMode.supports_mirror(mode)
	_bots_spinner.visible = GameMode.has_bots(mode)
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
	_start.text = tr("SELECT_START").to_upper()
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
		grid.add_theme_constant_override("v_separation", 10)
		for t in cup.tracks:
			grid.add_child(_track_card(t, 320, 168))
		_preview.add_child(grid)
	elif _track_spinner.visible and not _tracks.is_empty():
		var t := _tracks[_track_spinner.index]
		_preview.add_child(_track_card(t, 640, 340))
		var twist := Label.new()
		twist.text = tr(t.twist_key)
		twist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		twist.custom_minimum_size.x = 640
		twist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		twist.add_theme_font_size_override("font_size", 24)
		_preview.add_child(twist)
		var best := GhostStore.best_time(String(t.id))
		if best >= 0.0:
			var best_l := Label.new()
			best_l.text = "%s  %s" % [tr("TT_BEST"), RaceHud._format_time(best)]
			best_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			best_l.add_theme_font_size_override("font_size", 30)
			best_l.add_theme_color_override("font_color", ComicTheme.YELLOW)
			_preview.add_child(best_l)
	else:
		_preview.add_child(_mode_icon(mode, 220))
		var l := make_label(GameMode.name_key(mode), "TitleLabel")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_preview.add_child(l)


## Kit icon of a game mode (ui_mode_*.png), centred; an empty spacer when the texture is missing.
func _mode_icon(mode: GameMode.Kind, px: int) -> Control:
	var path := AssetLoader.ui_path(MODE_ICONS.get(mode, "mode_single_race"))
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(px, px)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if AssetLoader.has_asset(path):
		icon.texture = load(path)
	return icon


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
	# Best trophy won in this cup so far.
	var tier := int(SaveManager.data.get("trophies", {}).get(String(cup.id), 0))
	var tier_name: String = {1: "gold", 2: "silver", 3: "bronze"}.get(tier, "")
	var trophy_path := AssetLoader.ui_path("trophy_" + tier_name)
	if tier_name != "" and AssetLoader.has_asset(trophy_path):
		var cup_icon := TextureRect.new()
		cup_icon.texture = load(trophy_path)
		cup_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cup_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cup_icon.custom_minimum_size = Vector2(84, 84)
		h.add_child(cup_icon)
	return h


func _track_card(t: TrackData, w: int, h: int) -> Control:
	var locked := not SaveManager.is_unlocked("tracks", String(t.id))
	var box := VBoxContainer.new()
	var map := TrackMap.new()
	map.custom_minimum_size = Vector2(w, h)
	map.set_track(map_id(t), locked)
	box.add_child(map)
	var icon_path := AssetLoader.ui_path("track_%s" % t.id)
	if AssetLoader.has_asset(icon_path):
		var badge := TextureRect.new()
		badge.texture = load(icon_path)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var px := 56 if w < 400 else 88
		badge.custom_minimum_size = Vector2(px, px)
		badge.size = Vector2(px, px)
		badge.position = Vector2(6, 6)
		badge.modulate = Color(1, 1, 1, 0.55) if locked else Color.WHITE
		map.add_child(badge)
	var n := Label.new()
	n.text = tr(t.display_key)
	if locked:
		n.add_theme_color_override("font_color", ComicTheme.DISABLED)
	n.add_theme_font_size_override("font_size", 24)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.clip_text = true
	n.custom_minimum_size.x = w
	box.add_child(n)
	return box


func _cup_labels() -> Array[String]:
	var out: Array[String] = []
	for c in _cups:
		var lock := "" if SaveManager.is_unlocked("cups", String(c.id)) else "  [%s]" % tr("SELECT_LOCKED")
		out.append(tr(c.display_key) + lock)
	return out


func _on_start() -> void:
	var mode := _mode()
	var mirror := _mirror_spinner.visible and _mirror_spinner.index == 1
	_memory = {"mode": _mode_spinner.index, "laps": _laps_spinner.index, "mirror": _mirror_spinner.index,
		"cup": String(_cups[_cup_spinner.index].id) if not _cups.is_empty() else "",
		"track": String(_tracks[_track_spinner.index].id) if not _tracks.is_empty() else ""}
	match mode:
		GameMode.Kind.GRAND_PRIX:
			var cup := _cups[_cup_spinner.index]
			if not SaveManager.is_unlocked("cups", String(cup.id)):
				return
			GameSession.start_grand_prix(cup, mirror)
		GameMode.Kind.SINGLE_RACE, GameMode.Kind.TIME_TRIAL:
			GameSession.start_single(mode, _tracks[_track_spinner.index], mirror)
			if _laps_spinner.visible and LAP_CHOICES[_laps_spinner.index] > 0:
				GameSession.laps = LAP_CHOICES[_laps_spinner.index]
		_:
			GameSession.start_battle(mode)
	go(RACE_SCENE, GameSession.track)
