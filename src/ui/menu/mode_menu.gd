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
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)
	col.add_child(make_label("MODE_TITLE", "TitleLabel"))

	var mode_labels: Array[String] = []
	for m in MODES:
		mode_labels.append(tr(GameMode.name_key(m)))
	_mode_spinner = OptionSpinner.new().setup(mode_labels, 0)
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
	var buy_cost := 0
	if mode == GameMode.Kind.GRAND_PRIX and not _cups.is_empty() \
			and not SaveManager.is_unlocked("cups", String(_cups[_cup_spinner.index].id)):
		reason = tr("MODE_LOCKED_CUP")
		if Progression.purchase_block(SaveManager.data, _cup_entry(_cups[_cup_spinner.index])) == "":
			buy_cost = _cups[_cup_spinner.index].unlock_cost    # priced cups are bought here
			reason = ""
	elif _track_spinner.visible and not _tracks.is_empty() \
			and not SaveManager.is_unlocked("tracks", String(_tracks[_track_spinner.index].id)):
		reason = tr("MODE_LOCKED_TRACK")
	elif _mirror_spinner.visible and _mirror_spinner.index == 1 and not GameSession.is_mirror_unlocked():
		reason = tr("MODE_LOCKED_MIRROR")
	_info.text = reason
	_start.disabled = reason != ""
	_start.text = "%s (%d)" % [tr("SELECT_BUY"), buy_cost] if buy_cost > 0 else tr("SELECT_START")


func _cup_labels() -> Array[String]:
	var out: Array[String] = []
	for c in _cups:
		var lock := "" if SaveManager.is_unlocked("cups", String(c.id)) else "  [x]"
		out.append(tr(c.display_key) + lock)
	return out


func _rebuild_cup_labels() -> void:
	_cup_spinner.choices = _cup_labels()
	_cup_spinner.index = _cup_spinner.index


func _cup_entry(c: CupData) -> Dictionary:
	return UnlockCatalog.make_entry("cups", String(c.id), c.display_key, c.unlock_cost, c.unlock_level)


func _on_start() -> void:
	var mode := _mode()
	var mirror := _mirror_spinner.visible and _mirror_spinner.index == 1
	match mode:
		GameMode.Kind.GRAND_PRIX:
			var cup := _cups[_cup_spinner.index]
			if not SaveManager.is_unlocked("cups", String(cup.id)):
				if Progression.purchase_block(SaveManager.data, _cup_entry(cup)) != "":
					return
				SaveManager.add_coins(-cup.unlock_cost)
				SaveManager.unlock("cups", String(cup.id))
				SaveManager.save_game()
				_rebuild_cup_labels()
				_refresh()
				return
			GameSession.start_grand_prix(_cups[_cup_spinner.index], mirror)
		GameMode.Kind.SINGLE_RACE, GameMode.Kind.TIME_TRIAL:
			GameSession.start_single(mode, _tracks[_track_spinner.index], mirror)
		_:
			GameSession.start_battle(mode)
	go(RACE_SCENE)
