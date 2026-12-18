extends MenuScreen
## Online lobby: host or join (Steam lobbies, quick match, or direct IP over ENet), roster with
## ready state, number of local (split screen) players, and "Start" for the host.

var _status: Label
var _roster: Label
var _address: LineEdit
var _connect_box: VBoxContainer
var _lobby_box: VBoxContainer
var _local_button: Button
var _ready_button: Button
var _start_button: Button
## Modes the host can pick online (Grand Prix needs the offline cup flow).
const ONLINE_MODES: Array[GameMode.Kind] = [
	GameMode.Kind.SINGLE_RACE, GameMode.Kind.TIME_TRIAL,
	GameMode.Kind.BATTLE_BALLOON, GameMode.Kind.BATTLE_CTF,
]

var _mode_spinner: OptionSpinner
var _tracks: Array[TrackData] = []
var _track_spinner: OptionSpinner
var _mirror_spinner: OptionSpinner
var _bots_spinner: OptionSpinner
var _quick_elapsed := 0.0
var _quick_deadline := NetSession.QUICK_WAIT_S
var _quick_humans := 1
var _first: Control


func _ready() -> void:
	back_scene = MAIN_MENU
	super()
	NetSession.roster_changed.connect(_refresh)
	NetSession.connection_succeeded.connect(_refresh)
	NetSession.connection_failed.connect(func(reason: String) -> void: _set_status(reason))
	NetSession.session_closed.connect(_refresh)
	NetSession.lobby.quick_state.connect(_on_quick_state)
	_refresh()


func _build(root: Control) -> void:
	NetSession.end_race()
	NetSession.local_name = SteamService.get_persona_name()
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)
	box.add_child(make_label("MENU_ONLINE", "TitleLabel"))
	_status = make_label("LOBBY_CONNECTING", "HintLabel")
	_status.text = ""
	box.add_child(_status)

	# Not connected: ways to host or join.
	_connect_box = VBoxContainer.new()
	_connect_box.add_theme_constant_override("separation", 12)
	box.add_child(_connect_box)
	_local_button = make_button("LOBBY_LOCAL_PLAYERS", _cycle_locals)
	_connect_box.add_child(_local_button)
	_first = make_button("LOBBY_QUICK", func() -> void: _steam(func() -> bool: return NetSession.lobby.quick_match()))
	_connect_box.add_child(_first)
	_connect_box.add_child(make_button("LOBBY_PUBLIC", func() -> void:
		_steam(func() -> bool: return NetSession.lobby.create(SteamLobby.LobbyType.PUBLIC))))
	_connect_box.add_child(make_button("LOBBY_FRIENDS", func() -> void:
		_steam(func() -> bool: return NetSession.lobby.create(SteamLobby.LobbyType.FRIENDS_ONLY))))
	_connect_box.add_child(make_button("LOBBY_PRIVATE", func() -> void:
		_steam(func() -> bool: return NetSession.lobby.create(SteamLobby.LobbyType.PRIVATE))))
	_connect_box.add_child(make_button("LOBBY_HOST_LAN", func() -> void:
		_set_status(tr("LOBBY_CONNECTING") if NetSession.host_enet() == OK else "port in use")))
	_address = LineEdit.new()
	_address.placeholder_text = "127.0.0.1"
	_address.custom_minimum_size = Vector2(460, 64)
	_connect_box.add_child(_address)
	_connect_box.add_child(make_button("LOBBY_JOIN", func() -> void:
		var addr := _address.text.strip_edges()
		if NetSession.join_enet(addr if addr != "" else "127.0.0.1") != OK:
			_set_status("invalid address")
		else:
			_set_status(tr("LOBBY_CONNECTING"))))
	_connect_box.add_child(make_button("MENU_BACK", _on_back))

	# Connected: roster and start.
	_lobby_box = VBoxContainer.new()
	_lobby_box.add_theme_constant_override("separation", 12)
	box.add_child(_lobby_box)
	_roster = Label.new()
	_lobby_box.add_child(_roster)
	_ready_button = make_button("LOBBY_READY", func() -> void:
		var me: Dictionary = NetSession.roster.get(NetSession.my_id(), {})
		NetSession.set_ready(not bool(me.get("ready", false))))
	_lobby_box.add_child(_ready_button)
	# Host options: mode, track and mirror (mirror and track only apply to race modes).
	var mode_labels: Array[String] = []
	for m in ONLINE_MODES:
		mode_labels.append(tr(GameMode.name_key(m)))
	_mode_spinner = OptionSpinner.new().setup(mode_labels, 0)
	_mode_spinner.changed.connect(func(_i: int) -> void: _refresh())
	_lobby_box.add_child(_mode_spinner)
	_tracks = ModeMenu.load_tracks()
	_track_spinner = OptionSpinner.new().setup(ModeMenu.track_labels(_tracks), 0)
	_lobby_box.add_child(_track_spinner)
	_mirror_spinner = OptionSpinner.new().setup([tr("MODE_MIRROR_OFF"), tr("MODE_MIRROR_ON")] as Array[String], 0)
	_lobby_box.add_child(_mirror_spinner)
	var bot_labels: Array[String] = [tr("LOBBY_BOTS_AUTO"), tr("LOBBY_BOTS_EASY"), tr("LOBBY_BOTS_NORMAL"), tr("LOBBY_BOTS_HARD")]
	_bots_spinner = OptionSpinner.new().setup(bot_labels, 0)
	_bots_spinner.changed.connect(func(i: int) -> void: NetSession.bot_level = i - 1)
	_lobby_box.add_child(_bots_spinner)
	var bonus_spinner := OptionSpinner.new().setup([tr("LOBBY_DRIVER_BONUSES_OFF"), tr("LOBBY_DRIVER_BONUSES_ON")] as Array[String], 1 if GameSession.driver_bonuses else 0)
	bonus_spinner.changed.connect(func(i: int) -> void: GameSession.driver_bonuses = i == 1)
	_lobby_box.add_child(bonus_spinner)
	_start_button = make_button("LOBBY_START", _start_race)
	_lobby_box.add_child(_start_button)
	_lobby_box.add_child(make_button("LOBBY_LEAVE", func() -> void: NetSession.close()))


func _start_race() -> void:
	var mode := _selected_mode()
	if GameMode.is_battle(mode):
		NetSession.start_race(999, GameMode.ARENA_TRACK_ID, false, GameSession.driver_bonuses, mode)
		return
	var td: TrackData = _tracks[_track_spinner.index] if not _tracks.is_empty() else null
	var unlocked := td == null or SaveManager.is_unlocked("tracks", String(td.id))
	if not unlocked:
		return
	var mirror := _mirror_spinner.index == 1 and GameSession.is_mirror_unlocked() and GameMode.supports_mirror(mode)
	NetSession.start_race(td.laps if td != null else 3, String(td.id) if td != null else "farm", mirror, GameSession.driver_bonuses, mode)


## Quick-match host: picks a random unlocked track and starts once the wait is over; empty grid
## slots are filled by bots.
func _start_quick() -> void:
	var open: Array[int] = []
	for i in _tracks.size():
		if SaveManager.is_unlocked("tracks", String(_tracks[i].id)):
			open.append(i)
	if not open.is_empty():
		_track_spinner.index = open[randi() % open.size()]
	_mode_spinner.index = 0
	_start_race()


func _on_quick_state(kind: String, arg: int) -> void:
	if kind == "search":
		_set_status("%s (%d/%d)" % [tr("LOBBY_SEARCHING"), arg, SteamLobby.QUICK_SEARCH_TRIES])
	elif kind == "host":
		_quick_elapsed = 0.0
		_quick_deadline = NetSession.QUICK_WAIT_S
		_quick_humans = 1


func _process(delta: float) -> void:
	if not NetSession.quick_host or not NetSession.is_host() or _start_button == null:
		return
	_quick_elapsed += delta
	var humans := NetSession.human_count()
	if humans > _quick_humans:
		_quick_deadline = NetSession.quick_deadline(_quick_elapsed, _quick_deadline, humans)
	_quick_humans = humans
	var left := maxf(_quick_deadline - _quick_elapsed, 0.0)
	_set_status("%s %d" % [tr("LOBBY_QUICK_START_IN"), ceili(left)])
	if left <= 0.0:
		_start_quick()


func _selected_mode() -> GameMode.Kind:
	return ONLINE_MODES[_mode_spinner.index]


func _first_focus() -> Control:
	return _first


func _on_back() -> void:
	if NetSession.is_online():
		NetSession.close()
	super()


func _steam(action: Callable) -> void:
	if not action.call():
		_set_status(tr("LOBBY_STEAM_MISSING"))
	else:
		_set_status(tr("LOBBY_CONNECTING"))


func _cycle_locals() -> void:
	NetSession.local_players = NetSession.local_players % SplitScreen.MAX_PLAYERS + 1
	_refresh()


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text


func _refresh() -> void:
	if _connect_box == null:
		return
	var online := NetSession.is_online() and not NetSession.roster.is_empty()
	_connect_box.visible = not online
	_lobby_box.visible = online
	_local_button.text = "%s: %d" % [tr("LOBBY_LOCAL_PLAYERS"), NetSession.local_players]
	if not online:
		return
	var lines: PackedStringArray = ["%s %d/%d" % [tr("LOBBY_PLAYERS"), NetSession.human_count(), NetSession.MAX_HUMANS]]
	for id in NetSession.roster:
		var e: Dictionary = NetSession.roster[id]
		var tag := "[host]" if id == 1 else ("[ready]" if e["ready"] else "")
		lines.append("%s x%d %s" % [e["name"], e["locals"], tag])
	_roster.text = "\n".join(lines)
	_ready_button.visible = not NetSession.is_host()
	_start_button.visible = NetSession.is_host()
	var mode := _selected_mode()
	_mode_spinner.visible = NetSession.is_host()
	_track_spinner.visible = NetSession.is_host() and GameMode.is_race(mode)
	_mirror_spinner.visible = NetSession.is_host() and GameMode.supports_mirror(mode)
	_bots_spinner.visible = NetSession.is_host() and GameMode.has_bots(mode)
	_start_button.disabled = not NetSession.all_ready() and not NetSession.quick_host
