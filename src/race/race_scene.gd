extends Node3D
## Playable race test scene (M3): graybox track, 8 karts (1 player + 7 bots), item boxes, coins,
## chase camera, comic VFX and the full HUD.
##
## Command line (after `--`): `--autorace` lets the player kart be driven by a bot (CI),
## `--laps=N`, `--difficulty=easy|normal|hard`, `--timescale=X`, `--quit-on-finish`,
## `--screenshots` (saves 3 PNGs and prints [screenshot] lines).

const KART_COUNT := 8
const PLAYER_SLOT := 5
const LOBBY_SCENE := "res://scenes/menu/lobby_menu.tscn"
## Grid slots of the local human players (player 1 first).
const HUMAN_SLOTS := [5, 4, 6, 3]
const SHOT_TIMES := [1.5, 14.0, 30.0]    # seconds of race time (first one during the countdown)

var track: Node3D                 # GrayboxTrack or FarmTrack (both expose `centerline`)
var race: RaceManager
var player: KartBody
var cam: ChaseCamera
var split: SplitScreen
## Local human karts in player order (player is humans[0]).
var humans: Array[KartBody] = []

var _autorace := false
var _screenshots := false
var _quit_on_finish := false
var _difficulty := BotDriver.Difficulty.NORMAL
var _laps := 3
var _seed_offline := 0
var _players := 1
var _net_active := false
var _net_slots: Dictionary = {}      # grid slot -> human entry of the online race config
var _net: NetRace
var _drivers: Dictionary = {}        # kart_id -> DriverData (cosmetics + optional capped passive)
var _bonuses_on := false
var _gags: DriverGags
var _gag_fx: DriverGagFx
var _reset_held: Dictionary = {}
var _track_id := "farm"
var _env: Environment
var _sun: DirectionalLight3D
var weather: WeatherTwist
var _shots_taken := 0
var _frame := 0
var _end_timer := -1.0
var _mode: GameMode.Kind = GameMode.Kind.SINGLE_RACE
var _mirror := false
var _battle: BattleMode
var _recorder: GhostRecorder
var _replay: ReplayRecorder
var _reward_panel: RewardPanel
var _trophy_lines: PackedStringArray = []     # trophy and unlock lines of a finished cup
var _post_started := false
var _result_reported := false
var _slowmo_token := 0
var _stats := {"respawns": 0, "items_used": 0, "hits": 0, "nitro_charges": 0, "start_boosts": 0}


func _exit_tree() -> void:
	Headlights.level = 0.0


## True for the slot that owns the local save's cosmetics (offline player, or first local human online).
func human_index_is_first(slot: int) -> bool:
	if _net_active:
		var ns: Dictionary = _net_slots.get(slot, {})
		return not ns.is_empty() and int(ns.get("local", 0)) == 0
	return slot == PLAYER_SLOT


## Resource ids (file name without .tres) in a data folder, minus the excluded ones.
static func _list_ids(dir_path: String, exclude: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var names := DirAccess.get_files_at(dir_path)
	names.sort()
	for f in names:
		var f2 := f.trim_suffix(".remap")
		if not f2.ends_with(".tres"):
			continue
		var id := f2.trim_suffix(".tres")
		if id in exclude:
			continue
		out.append(id)
	return out


func _ready() -> void:
	_apply_session()
	_parse_args()
	_setup_net()
	_build_environment()
	var half_width := GrayboxTrack.ROAD_HALF_WIDTH
	if _track_id == GameMode.ARENA_TRACK_ID:
		track = BattleArena.new()
		track.name = "BattleArena"
		half_width = BattleArena.HALF_WIDTH
	elif _track_id == "graybox":
		track = GrayboxTrack.new()
		track.name = "GrayboxTrack"
	elif GlbTrack.available(StringName(_track_id)):
		track = GlbTrack.new(StringName(_track_id))
		half_width = GlbTrack.HALF_WIDTH
	elif TrackDefs.has(StringName(_track_id)):
		track = RallyTrack.new(StringName(_track_id))
		track.name = "RallyTrack"
		half_width = (track as RallyTrack).half_width_for(StringName(_track_id))
	else:
		var scene_track := _instance_track_scene()
		if scene_track != null:
			track = scene_track
			half_width = float(scene_track.get("half_width")) if "half_width" in scene_track else half_width
		else:
			track = FarmTrack.new()
			track.name = "FarmTrack"
			half_width = FarmTrack.HALF_WIDTH
	add_child(track)

	var is_open: bool = track is GlbTrack and (track as GlbTrack).open
	if is_open:
		_laps = 1       # point-to-point: one run from start to finish
	var path := TrackPath.new(track.centerline, half_width, is_open)
	race = RaceManager.new()
	race.name = "RaceManager"
	add_child(race)
	race.setup(path, _laps, _race_seed())
	race.field_seed = GameSession.field_seed if _is_grand_prix() else _race_seed()
	race.catch_up = _net_active or bool(Settings.get_value("gameplay", "rubberbanding"))
	if _track_id != GameMode.ARENA_TRACK_ID:
		HazardPatches.build(track, StringName(_track_id), path)
		CornerZones.build(track, StringName(_track_id), path)
	if track is GlbTrack:
		var glb := track as GlbTrack
		race.kill_y = glb.kill_y
		race.respawn_points = glb.respawn_points
		race.shortcut_lanes = glb.shortcut_lanes
		if glb.shortcut_to != glb.shortcut_from:
			race.shortcut_from = glb.shortcut_from
			race.shortcut_to = glb.shortcut_to
		race.item_box_points = glb.item_boxes
		if is_open:
			race.grid_points = glb.grid

	var stats: KartStats = KartBuild.from_save(SaveManager.data)
	_bonuses_on = bool(NetSession.race_config.get("driver_bonuses", false)) if _net_active else GameSession.driver_bonuses
	_gags = DriverGags.new()
	_gags.name = "DriverGags"
	add_child(_gags)
	_gag_fx = DriverGagFx.new()
	_gag_fx.name = "DriverGagFx"
	add_child(_gag_fx)
	var viewed: Dictionary = {}
	var kart_by_id: Dictionary = {}
	var net_local_ids: Array[int] = []
	var net_remote_owner: Dictionary = {}
	var devices := LocalInput.assign_devices(_players, Input.get_connected_joypads())
	# Bots: own random kart + driver each, avoiding what the humans picked. Seeded so that
	# every online peer picks the same ones.
	var bot_rng := RandomNumberGenerator.new()
	bot_rng.seed = int(NetSession.race_config.get("seed", 0)) if _net_active else race.field_seed
	var used_drivers: Array[String] = []
	var used_karts: Array[String] = []
	if not _net_active:
		used_drivers.append(str(SaveManager.data.get("selected", {}).get("driver", "")))
		used_karts.append(str(SaveManager.data.get("selected", {}).get("kart", "")))
	else:
		for hs in _net_slots.values():
			used_drivers.append(str(hs.get("driver", "")))
			used_karts.append(str(hs.get("kart", "")))
	var bot_drivers := _list_ids("res://data/drivers", used_drivers)
	var bot_karts := _list_ids("res://data/karts", used_karts)
	for slot in KART_COUNT:
		if not GameMode.has_bots(_mode):
			# Time trial: no bots. Offline alone on the track, online only the human slots.
			if (_net_active and not _net_slots.has(slot)) or (not _net_active and slot != PLAYER_SLOT):
				continue
		var kart := KartBody.new()
		kart.name = "Kart%d" % slot
		kart.kart_id = 0 if slot == PLAYER_SLOT else (slot + 1 if slot < PLAYER_SLOT else slot)
		kart.driver_bonuses_on = _bonuses_on
		var driver_id := ""
		var kart_pick := ""
		var is_local_human := false
		if _net_active:
			var ns: Dictionary = _net_slots.get(slot, {})
			driver_id = str(ns.get("driver", ""))
			kart_pick = str(ns.get("kart", ""))
			is_local_human = not ns.is_empty() and int(ns["peer"]) == NetSession.my_id()
		elif slot == PLAYER_SLOT:
			driver_id = str(SaveManager.data.get("selected", {}).get("driver", ""))
			is_local_human = true
		var is_human_slot := is_local_human or (_net_active and _net_slots.has(slot))
		if not is_human_slot:
			# Bot: random unused driver and kart (reuse when the pool is empty).
			if bot_drivers.is_empty():
				bot_drivers = _list_ids("res://data/drivers", [])
			if bot_karts.is_empty():
				bot_karts = _list_ids("res://data/karts", [])
			driver_id = bot_drivers.pop_at(bot_rng.randi() % bot_drivers.size()) if not bot_drivers.is_empty() else ""
			kart_pick = bot_karts.pop_at(bot_rng.randi() % bot_karts.size()) if not bot_karts.is_empty() else ""
		if _net_active and is_human_slot:
			# Built from the shared config on every machine: host and owner must drive the same vehicle.
			var hs: Dictionary = _net_slots[slot]
			kart.stats = KartBuild.build(KartBuild.load_kart(kart_pick),
					KartBuild.load_part(str(hs.get("tires", ""))), KartBuild.load_part(str(hs.get("spoiler", ""))))
		elif is_local_human:
			kart.stats = stats
		else:
			kart.stats = KartBuild.load_kart(kart_pick)
		var driver_res := "res://data/drivers/driver_%s.tres" % driver_id
		if not ResourceLoader.exists(driver_res):
			driver_res = "res://data/drivers/%s.tres" % driver_id
		if driver_id != "" and ResourceLoader.exists(driver_res):
			kart.driver = load(driver_res) as DriverData
			_drivers[kart.kart_id] = kart.driver
			_gags.set_driver(kart.kart_id, kart.driver)
			_gag_fx.set_driver(kart.kart_id, kart.driver)
		kart.transform = race.grid_transform(slot)
		if _mode == GameMode.Kind.TIME_TRIAL and _net_active:
			kart.collision_mask = 1       # online time trial: karts ghost through each other
		add_child(kart)
		var visual := KartVisual.new()
		visual.name = "Visual"
		visual.kart = kart
		if kart.driver != null:
			visual.driver_char_id = kart.driver.char_id
		visual.model_id = kart.stats.model_id
		visual.is_local = is_local_human or (not _net_active and HUMAN_SLOTS.find(slot) in range(_players))
		if is_local_human and human_index_is_first(slot):
			visual.cosmetics = KartCosmetics.from_save()
		kart.add_child(visual)
		var human_index := HUMAN_SLOTS.find(slot)
		var human := human_index >= 0 and human_index < _players and not _autorace
		var remote_human := false
		if _net_active:
			# Online: the host's race config says who sits in which slot.
			var nh: Dictionary = _net_slots.get(slot, {})
			human_index = -1
			human = false
			if not nh.is_empty():
				if int(nh["peer"]) == NetSession.my_id():
					human_index = int(nh["local"])
					human = true
				else:
					remote_human = true
		var level := -1
		if not human and not remote_human:
			level = _difficulty if slot != PLAYER_SLOT else BotDriver.Difficulty.HARD
		elif human and _players > 1:
			kart.local_input = LocalInput.new(devices[human_index])
		var racer := race.add_racer(kart, level)
		if racer.bot != null and _net_active:
			racer.bot.rubber_scale = NetSession.ONLINE_RUBBER
		elif racer.bot != null and not bool(Settings.get_value("gameplay", "rubberbanding")):
			racer.bot.rubber_scale = 0.0      # "catch-up help" switched off in the options
		if human and _mirror and _players <= 1:
			kart.mirror_steer = true
		kart_by_id[kart.kart_id] = kart
		if human and _net_active:
			net_local_ids.append(kart.kart_id)
			if human_index == 0:
				player = kart
		elif remote_human:
			kart.use_local_input = false
			net_remote_owner[kart.kart_id] = int(_net_slots[slot]["peer"])
		if human_index >= 0 and human_index < _players and _players > 1:
			viewed[human_index] = kart
		if slot == PLAYER_SLOT and not _net_active:
			player = kart

	if GameMode.has_items(_mode):
		race.populate_pickups()
	if track is FarmTrack or (track is GlbTrack and (track as GlbTrack).twist_id == &"weather_cycle"):
		_add_weather_twist()
	elif track is RallyTrack or track is GlbTrack:
		_add_track_twist()

	for i in _players:
		if viewed.has(i):
			humans.append(viewed[i])
	if _players > 1 and not humans.is_empty():
		# Split screen: every player gets a viewport with camera, comic VFX and HUD.
		player = humans[0]
		var layer := CanvasLayer.new()
		layer.name = "SplitLayer"
		add_child(layer)
		split = SplitScreen.new()
		split.name = "SplitScreen"
		layer.add_child(split)
		split.setup(race, humans, Vector2(get_viewport().get_visible_rect().size))
	else:
		cam = ChaseCamera.new()
		cam.name = "ChaseCamera"
		cam.target = player
		add_child(cam)

		var comic := ComicVfx.new()
		comic.name = "ComicVfx"
		comic.kart = player
		add_child(comic)

		var hud := RaceHud.new()
		hud.name = "RaceHud"
		hud.race = race
		hud.kart = player
		add_child(hud)
	var subtitles := Subtitles.new()
	subtitles.name = "Subtitles"
	add_child(subtitles)

	_register_local_karts()
	var audio := RaceAudio.new()
	audio.name = "RaceAudio"
	audio.race = race
	audio.laps = _laps
	audio.track_id = StringName(_music_track_id())
	add_child(audio)

	_setup_mode_nodes()
	if player != null:
		EventBus.local_kart_registered.emit(player.kart_id)
	EventBus.race_finished.connect(_on_race_finished)
	EventBus.kart_respawned.connect(func(_id): _stats["respawns"] += 1)
	EventBus.item_used.connect(func(_id, _item): _stats["items_used"] += 1)
	EventBus.kart_hit.connect(func(_id, _src): _stats["hits"] += 1)
	EventBus.nitro_charged.connect(func(_id, _f, _l): _stats["nitro_charges"] += 1)
	EventBus.start_boost_result.connect(func(_id, kind): _stats["start_boosts"] += 1 if kind == &"perfect" else 0)
	if _net_active:
		_net = NetRace.new()
		_net.name = "NetRace"
		add_child(_net)
		_net.battle = _battle
		if "props" in track:
			_net.props = (track.get("props") as Array).duplicate()
		_net.setup(race, kart_by_id, net_local_ids, net_remote_owner, NetSession.is_host())
	_start_sequence()


## Tells the sound which karts belong to this machine (2D feedback, voices, lap music).
func _register_local_karts() -> void:
	var ids: Array[int] = []
	for k in humans:
		ids.append(k.kart_id)
	if player != null and not ids.has(player.kart_id):
		ids.append(player.kart_id)
	AudioManager.set_local_karts(ids)


## Weather twist of the farm: changes every lap, rain makes the ground muddier.
func _add_weather_twist() -> void:
	weather = WeatherTwist.new()
	weather.name = "WeatherTwist"
	add_child(weather)
	weather.setup(race, _laps, _env, _sun, player, _race_seed())
	var farm: Variant = track
	for m in farm.materials:
		weather.register_wet_material(m)
	for p in farm.puddles:
		weather.register_puddle(p["body"], p["mesh"])
	if "wet_shaders" in farm:
		for sm in farm.wet_shaders:
			weather.register_wet_shader(sm)
	if track is GlbTrack:
		# Rain turns the meadow shortcut into a bog: the barrier goes up.
		weather.weather_changed.connect(func(kind: int, _lap: int) -> void:
			(track as GlbTrack).set_shortcut_open(kind != Weather.Kind.RAIN and kind != Weather.Kind.STORM))


## Seed of this race: online the host's, offline a new one per race so the twist never runs the same way
## twice. Time trials and automated runs stay comparable with a fixed seed.
func _race_seed() -> int:
	if _net_active:
		return int(NetSession.race_config.get("seed", 12345))
	if _seed_offline == 0:
		_seed_offline = 12345 if _autorace or _mode == GameMode.Kind.TIME_TRIAL else randi_range(1, 0x7FFFFFF)
	return _seed_offline


## Twist of an M5 track (see TwistRules); deterministic from the race seed.
func _add_track_twist() -> void:
	var rt: Node3D = track
	var twist_name: StringName = (track as RallyTrack).def["twist"] if track is RallyTrack else (track as GlbTrack).twist_id
	if not TwistRules.is_known(twist_name):
		return
	var twist := TrackTwist.new()
	twist.name = "TrackTwist"
	add_child(twist)
	twist.follow = player
	twist.setup(race, _laps, _env, _sun, rt, twist_name, _race_seed())
	twist.level_changed.connect(func(_level, lap) -> void:
		if lap > 1 and AudioManager.race_sfx != null:
			AudioManager.race_sfx.on_twist_level(twist_name))


## Respawn of a local kart. Online clients ask the host, which owns the checkpoint data.
func _respawn_kart(k: KartBody) -> void:
	if _net != null and not NetSession.is_host():
		_net.request_respawn(k.kart_id)
		return
	var r := race.racer_for(k.kart_id)
	if r != null:
		race.respawn(r)


## Online race: takes laps, track and the human slots from the config the host sent.
func _setup_net() -> void:
	if not NetSession.is_online() or NetSession.race_config.is_empty():
		return
	var cfg: Dictionary = NetSession.race_config
	_net_active = true
	_autorace = false
	_laps = int(cfg["laps"])
	_track_id = str(cfg["track"])
	_mode = int(cfg.get("mode", GameMode.Kind.SINGLE_RACE)) as GameMode.Kind
	_mirror = bool(cfg.get("mirror", false)) and GameMode.supports_mirror(_mode)
	_difficulty = clampi(int(cfg.get("bots", BotDriver.Difficulty.NORMAL)), 0, 2) as BotDriver.Difficulty
	var mine := 0
	for h: Dictionary in cfg["humans"]:
		_net_slots[int(h["slot"])] = h
		if int(h["peer"]) == NetSession.my_id():
			mine += 1
	_players = clampi(mine, 1, SplitScreen.MAX_PLAYERS)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autorace":
			_autorace = true
		elif a == "--screenshots":
			_screenshots = true
		elif a == "--quit-on-finish":
			_quit_on_finish = true
		elif a.begins_with("--players="):
			_players = clampi(int(a.get_slice("=", 1)), 1, SplitScreen.MAX_PLAYERS)
		elif a.begins_with("--track="):
			_track_id = a.get_slice("=", 1)
		elif a.begins_with("--laps="):
			_laps = maxi(1, int(a.get_slice("=", 1)))
		elif a.begins_with("--timescale="):
			Engine.time_scale = clampf(float(a.get_slice("=", 1)), 0.1, 8.0)
			Engine.max_physics_steps_per_frame = 32
		elif a.begins_with("--difficulty="):
			match a.get_slice("=", 1):
				"easy":
					_difficulty = BotDriver.Difficulty.EASY
				"hard":
					_difficulty = BotDriver.Difficulty.HARD
				_:
					_difficulty = BotDriver.Difficulty.NORMAL


func _unhandled_input(event: InputEvent) -> void:
	if has_meta(&"intro_skip"):
		(get_meta(&"intro_skip") as Callable).call(event)
		return
	if event.is_action_pressed(&"reset_kart") and humans.size() <= 1:
		_respawn_kart(player)


## ESC / Start works at every moment of the race (also during flyover and countdown). B is not
## used here: on a gamepad it fires the item.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause") or event.is_echo():
		return
	if _pause_menu != null or _post_menu != null or _options_layer != null or _post_started \
			or _replay_director != null or is_instance_valid(_reward_panel):
		return
	get_viewport().set_input_as_handled()
	_open_pause_menu()


## Offline the game stops. Online the race goes on behind the menu.
func _open_pause_menu() -> void:
	var online := _net_active      # also while the connection is being restored
	var actions: Array = [["POST_RESUME", &"resume"]]
	if not online and _mode != GameMode.Kind.GRAND_PRIX:
		actions.append(["POST_RESTART", &"restart"])
	actions.append(["MENU_OPTIONS", &"options"])
	if cam != null and split == null and not online:
		actions.append(["POST_PHOTO", &"photo"])
	actions.append(["POST_MENU", &"menu"])
	_pause_menu = PostRaceMenu.new(PackedStringArray([tr("PAUSE_TITLE")]), actions)
	_pause_menu.cancel_action = &"resume"
	_pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_menu)
	get_tree().paused = not online
	_pause_menu.chosen.connect(func(action: StringName) -> void:
		var m := _pause_menu
		_pause_menu = null
		m.queue_free()
		if action == &"photo":
			_start_photo_mode()
			return
		if action == &"options":
			_open_options()
			return
		get_tree().paused = false
		if action == &"restart":
			Engine.time_scale = 1.0
			process_mode = Node.PROCESS_MODE_DISABLED
			ScreenWipe.reload(get_tree(), GameSession.track)
		elif action == &"menu":
			_leave_race())


## The options screen as an overlay; the pause menu comes back when it closes.
func _open_options() -> void:
	var screen := (load(MenuScreen.OPTIONS_MENU) as PackedScene).instantiate() as MenuScreen
	screen.overlay = true
	_options_layer = CanvasLayer.new()
	_options_layer.layer = 26
	_options_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_options_layer)
	_options_layer.add_child(screen)
	screen.closed.connect(func() -> void:
		_options_layer.queue_free()
		_options_layer = null
		_open_pause_menu())


## Photo mode keeps the game paused; the pause menu comes back when it closes.
func _start_photo_mode() -> void:
	var pm := PhotoMode.new()
	pm.name = "PhotoMode"
	pm.setup(cam.camera, player)
	add_child(pm)
	pm.closed.connect(_open_pause_menu)


var _options_layer: CanvasLayer
var _pause_menu: PostRaceMenu
var _post_menu: PostRaceMenu


func _leave_race() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if _net_active or NetSession.is_online():
		NetSession.close()
	process_mode = Node.PROCESS_MODE_DISABLED      # frozen picture behind the wipe, no more net traffic
	ScreenWipe.go(get_tree(), GameSession.MAIN_MENU)
	GameSession.reset()


func _process(delta: float) -> void:
	_frame += 1
	_poll_split_resets()
	_update_mode(delta)
	if _screenshots and _shots_taken < SHOT_TIMES.size():
		var t: float = SHOT_TIMES[_shots_taken]
		var now := race.race_time if _shots_taken > 0 else (RaceManager.COUNTDOWN_SECONDS - race.countdown_left)
		if now >= t:
			_save_screenshot(_shots_taken)
			_shots_taken += 1
	if _autorace and _frame % 300 == 0:
		_print_status()
	if _end_timer >= 0.0:
		_end_timer -= delta
		if _end_timer <= 0.0:
			_print_result()
			get_tree().quit()


## Split screen: each player resets with the reset button of their own device (hold-free).
func _poll_split_resets() -> void:
	for k in humans:
		if k.local_input == null:
			continue
		var held := k.local_input.is_pressed(&"reset_kart")
		var was: bool = _reset_held.get(k.kart_id, false)
		_reset_held[k.kart_id] = held
		if held and not was:
			_respawn_kart(k)


func _on_race_finished(kart_id: int, place: int) -> void:
	if player != null and kart_id == player.kart_id and _is_cinematic():
		_finish_cinematic()
	if player != null and kart_id == player.kart_id and not _autorace:
		_award_player(place)
		_report_result()      # right away, so leaving before the last bot is through loses nothing
	if _quit_on_finish and race.state != RaceManager.State.COUNTDOWN and _end_timer < 0.0:
		# Wait until everybody is done (or the grace timer closes the race).
		var all := true
		for r in race.racers:
			if r.finish_time < 0.0:
				all = false
		if all:
			_end_timer = 0.5
		else:
			get_tree().create_timer(0.5).timeout.connect(_check_finish_later)


## Pays out coins and XP for the human player and shows the reward overlay.
func _award_player(place: int) -> void:
	var reward := Progression.race_reward(place, race.racers.size(), player.coins,
			BotDriver.Difficulty.NORMAL if _net_active else _difficulty)
	var summary := Progression.apply_reward(SaveManager.data, reward, place, UnlockCatalog.entries())
	summary["total_xp"] = int(SaveManager.data["xp"])
	SaveManager.save_game()
	get_tree().create_timer(2.5, false).timeout.connect(func() -> void:
		while split != null and race.state != RaceManager.State.FINISHED:
			await get_tree().create_timer(0.3).timeout      # do not cover the screen of the others
		_reward_panel = RewardPanel.new(summary)
		add_child(_reward_panel))


func _check_finish_later() -> void:
	if race.state == RaceManager.State.FINISHED:
		_end_timer = 0.5
	else:
		get_tree().create_timer(0.5).timeout.connect(_check_finish_later)


func _print_status() -> void:
	var parts: PackedStringArray = []
	for k in race.standings():
		var r := race.racer_for(k.kart_id)
		parts.append("k%d(L%d,%.0fkm/h)" % [k.kart_id, r.progress.laps_done + 1, absf(k.forward_speed) * 3.6])
	print("[race] t=%.1f state=%d order=%s" % [race.race_time, race.state, " ".join(parts)])


func _print_result() -> void:
	var order: PackedStringArray = []
	for r in race.racers:
		order.append("k%d=%d@%.1fs" % [r.kart.kart_id, r.place, r.finish_time])
	var coins := 0
	for r in race.racers:
		coins += r.kart.coins
	print("[race] RESULT finished=%d/%d time=%.1f places=%s coins=%d stats=%s" % [
		_count_finished(), race.racers.size(), race.race_time, " ".join(order), coins, _stats])


func _count_finished() -> int:
	var n := 0
	for r in race.racers:
		if r.finish_time >= 0.0:
			n += 1
	return n


func _save_screenshot(n: int) -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	var path := "user://race_shot_%d.png" % n
	img.save_png(path)
	var r := race.racer_for(player.kart_id)
	print("[screenshot] %s %s race_time=%.1f place=%d lap=%d speed=%.1f" % [
		ProjectSettings.globalize_path(path), img.get_size(), race.race_time, r.place,
		r.progress.current_lap(), player.forward_speed])


func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = bool(Settings.get_value("graphics", "shadows"))
	EventBus.settings_changed.connect(func(section: StringName, key: StringName) -> void:
		if section == &"graphics" and key == &"shadows" and _sun != null:
			_sun.shadow_enabled = bool(Settings.get_value("graphics", "shadows")))
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	_sun = sun
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.5, 0.95)
	sky_mat.sky_horizon_color = Color(0.75, 0.88, 1.0)
	sky.sky_material = sky_mat
	env.sky = sky
	var sky_path := AssetLoader.skybox_path(_track_id)
	if not ResourceLoader.exists(sky_path):
		sky_path = AssetLoader.skybox_path(String(GlbTrack.asset_of(StringName(_track_id))))
	if GlbTrack.available(StringName(_track_id)) and ResourceLoader.exists(sky_path):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load(sky_path)
		sky.sky_material = pano
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	Headlights.level = 0.0
	if GlbTrack.available(StringName(_track_id)):
		GlbTrack.apply_environment(env, sun, GlbTrack.time_of_day(StringName(_track_id)), StringName(_track_id))
	elif TrackDefs.has(StringName(_track_id)):
		TrackDefs.apply_environment(TrackDefs.resolve(StringName(_track_id)), env, sun)
	var tod: StringName = &"day"
	if GlbTrack.available(StringName(_track_id)):
		tod = GlbTrack.time_of_day(StringName(_track_id))
	elif TrackDefs.has(StringName(_track_id)):
		tod = TrackDefs.resolve(StringName(_track_id))["tod"]
	GraphicsFx.apply(env, sun, tod, env.sky.sky_material is PanoramaSkyMaterial)
	add_child(GraphicsFx.make_post_layer(tod))
	var we := WorldEnvironment.new()
	we.environment = env
	_env = env
	add_child(we)
	EventBus.settings_changed.connect(_on_graphics_changed)


func _on_graphics_changed(section: StringName, key: StringName) -> void:
	if section == &"graphics" and key == &"preset" and _env != null:
		GraphicsFx.apply_quality(_env, _sun)


# --- game modes (M5) -------------------------------------------------------------------------

## Takes mode, track, laps and mirror from the menu selection (GameSession). Command line
## arguments are parsed afterwards and override it.
func _apply_session() -> void:
	if not GameSession.active:
		return
	_mode = GameSession.mode
	_mirror = GameSession.mirror
	_difficulty = GameSession.bot_level()
	_track_id = GameSession.track_id()
	_laps = GameSession.laps


## Music set of the selected track (TrackData.music_track, e.g. "city_night"); falls back to the track id.
func _music_track_id() -> String:
	var td: TrackData = GameSession.track if GameSession.active and not _net_active else null
	if td == null and ResourceLoader.exists("res://data/tracks/%s.tres" % _track_id):
		td = load("res://data/tracks/%s.tres" % _track_id) as TrackData
	if td != null and td.music_track != "":
		return td.music_track
	return _track_id


## Track scene of the selected TrackData (added by the track threads); null = use the farm.
func _instance_track_scene() -> Node3D:
	var td: TrackData = GameSession.track if GameSession.active and not _net_active else null
	if td == null and ResourceLoader.exists("res://data/tracks/%s.tres" % _track_id):
		td = load("res://data/tracks/%s.tres" % _track_id) as TrackData
	if td == null or td.scene == null or String(td.id) == "farm":
		return null
	var inst := td.scene.instantiate()
	if inst is Node3D and "centerline" in inst:
		return inst
	inst.queue_free()
	return null


## Adds the nodes of the selected mode: battle rules, ghost, replay recording, mirror image.
func _setup_mode_nodes() -> void:
	_replay = ReplayRecorder.new()
	_replay.name = "ReplayRecorder"
	_replay.race = race
	for r in race.racers:
		_replay.karts.append(r.kart)
	add_child(_replay)
	if GameMode.is_battle(_mode):
		_battle = BattleMode.new()
		_battle.name = "BattleMode"
		_battle.race = race
		_battle.kind = _mode
		_battle.net_client = _net_active and not NetSession.is_host()
		add_child(_battle)
	elif _mode == GameMode.Kind.TIME_TRIAL:
		_recorder = GhostRecorder.new()
		_recorder.name = "GhostRecorder"
		_recorder.race = race
		_recorder.kart = player
		_recorder.track_id = _track_id
		add_child(_recorder)
		var samples := GhostStore.load_samples(_track_id)
		if samples.size() >= 8:
			var ghost := GhostPlayer.new()
			ghost.name = "Ghost"
			ghost.race = race
			ghost.samples = samples
			add_child(ghost)
	if _mirror and humans.size() <= 1:
		add_child(MirrorFx.new())


func _is_cinematic() -> bool:
	return not _autorace and not _net_active and not _screenshots and humans.size() <= 1


## Leaderboard and post-race menu: every race a human drives, also online and in split screen.
func _has_post_race() -> bool:
	return not _autorace and not _screenshots


func _is_grand_prix() -> bool:
	return _mode == GameMode.Kind.GRAND_PRIX and GameSession.active and not _net_active


## Track intro flyover (skippable), then the countdown.
func _start_sequence() -> void:
	if GameSession.active and _is_cinematic() and cam != null:
		var fly := CinematicCamera.new()
		fly.name = "IntroCamera"
		add_child(fly)
		# Short intro: about 5 s regardless of track length, skippable.
		fly.play_flyover(track.centerline, 5.0)
		AudioManager.music.play_intro(StringName(_music_track_id()))
		var card := TrackIntroCard.new(GameSession.track)
		card.name = "TrackIntroCard"
		add_child(card)
		var skip_watch := func(event: InputEvent) -> void:
			if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") \
					or (event is InputEventMouseButton and event.pressed) \
					or (event is InputEventJoypadButton and event.pressed):
				fly.skip()
		set_meta(&"intro_skip", skip_watch)
		await fly.finished
		remove_meta(&"intro_skip")
		AudioManager.music.stop_intro()
		card.leave()
		fly.queue_free()
		cam.camera.make_current()
	if not _net_active:
		race.start_countdown()      # online the host starts it once everybody has loaded (NetRace)


## Slow motion and an orbit shot when the player crosses the line.
func _finish_cinematic() -> void:
	if cam == null or _battle != null:
		return
	_slowmo_token += 1
	var token := _slowmo_token
	Engine.time_scale = 0.35
	var orbit := CinematicCamera.new()
	orbit.name = "FinishCamera"
	add_child(orbit)
	orbit.play_orbit(player, 2.4, 7.0, 2.2, 1.1)
	await get_tree().create_timer(1.2, true, false, true).timeout
	if token == _slowmo_token:
		Engine.time_scale = 1.0
	await orbit.finished
	orbit.queue_free()
	if _replay_director == null:
		cam.camera.make_current()


var _replay_director: ReplayDirector


func _update_mode(_delta: float) -> void:
	if _battle != null and cam != null and player != null:
		var r := race.racer_for(player.kart_id)
		if r != null and r.eliminated:
			var t := _battle.spectate_target()
			if t != null:
				cam.target = t
	_update_spectate()
	if not _post_started and race.state == RaceManager.State.FINISHED and _has_post_race():
		_post_started = true
		_end_of_race()


## After the local player crossed the line, the chase camera follows the best kart still racing;
## ui_left / ui_right switch between the remaining karts.
func _update_spectate() -> void:
	if _battle != null or cam == null or player == null or not _is_cinematic() or _post_started:
		return
	var me := race.racer_for(player.kart_id)
	if me == null or me.finish_time < 0.0 or race.state == RaceManager.State.FINISHED:
		return
	var running: Array = []
	for r in race.racers:
		if r.finish_time < 0.0:
			running.append(r)
	if running.is_empty():
		return
	running.sort_custom(func(a, b) -> bool: return a.place < b.place)
	var idx := -1
	for i in running.size():
		if running[i].kart == cam.target:
			idx = i
	var step := 0
	if Input.is_action_just_pressed(&"ui_right"):
		step = 1
	elif Input.is_action_just_pressed(&"ui_left"):
		step = -1
	if idx < 0:
		idx = 0
	elif step != 0:
		idx = posmod(idx + step, running.size())
	cam.target = running[idx].kart


## All karts are done: report to the session, show the leaderboard, then the post-race menu.
func _end_of_race() -> void:
	var places := {}
	var order: Array[int] = []
	for r in race.racers:
		places[r.kart.kart_id] = r.place - 1
	var sorted_racers := race.racers.duplicate()
	sorted_racers.sort_custom(func(a, b) -> bool: return a.place < b.place)
	for r in sorted_racers:
		order.append(r.kart.kart_id)
	var previous: Array[int] = []
	if GameSession.active and not _net_active:
		if _mode == GameMode.Kind.GRAND_PRIX and GameSession.standings.races_done > 0:
			previous = GameSession.standings.ranking()
		GameSession.report_race(places)
	if player != null and not _autorace:
		_report_result()
		_report_cup()
	await get_tree().create_timer(3.0, true, false, true).timeout   # let slow-mo and the reward panel appear
	if _reward_panel != null and is_instance_valid(_reward_panel):
		await _reward_panel.closed
	Engine.time_scale = 1.0
	for hud_name in ["RaceHud", "Subtitles"]:
		var hud_layer := get_node_or_null(hud_name) as CanvasLayer
		if hud_layer != null:
			hud_layer.visible = false      # results, menus and the replay get a clean picture
	if _mode != GameMode.Kind.TIME_TRIAL and order.size() >= 2:
		var names := {}
		var info := {}
		for id in order:
			var drv: DriverData = _drivers.get(id)
			var racer_name := _racer_name(id)
			names[id] = "%s (%s)" % [racer_name, tr("GP_PLAYER")] if player != null and id == player.kart_id \
					and racer_name != tr("GP_PLAYER") else racer_name
			info[id] = {"char": drv.char_id if drv != null else "",
				"time": -1.0 if GameMode.is_battle(_mode) else race.racer_for(id).finish_time}
		var lb_order := order
		var pts := {}
		if _is_grand_prix():
			lb_order = GameSession.standings.ranking()
			pts = GameSession.standings.points
		var board := Leaderboard.new()
		board.name = "Leaderboard"
		board.setup(lb_order, names, player.kart_id if player != null else -1, pts, previous, info)
		add_child(board)
		await board.finished
	_show_post_menu()


## Name in the result list: "You", the other humans, and the bots by their driver.
func _racer_name(id: int) -> String:
	if player != null and id == player.kart_id:
		return tr("GP_PLAYER") if humans.size() <= 1 else "%s 1" % tr("GP_PLAYER")
	for slot in _net_slots:
		if NetSession.kart_id_for_slot(int(slot)) == id:
			return str(_net_slots[slot].get("name", "?"))
	for i in humans.size():
		if humans[i].kart_id == id:
			return "%s %d" % [tr("GP_PLAYER"), i + 1]
	var drv: DriverData = _drivers.get(id)
	return tr(drv.display_key) if drv != null else "%s %d" % [tr("GP_CPU"), id]


## Feeds the local result to achievements, challenges and leaderboards (once per race).
func _report_result() -> void:
	if _result_reported:
		return
	_result_reported = true
	var racer := race.racer_for(player.kart_id)
	var drv: DriverData = _drivers.get(player.kart_id)
	EventBus.player_race_result.emit({
		"place": racer.place,
		"racers": race.racers.size(),
		"mode": _mode,
		"track_id": _track_id,
		"mirror": _mirror,
		"coins": player.coins,
		"online": _net_active,
		"driver_id": String(drv.id) if drv != null else "driver_default",
		"new_record": _recorder != null and _recorder.new_record,
		"time": racer.finish_time,
	})


## Grand Prix completion: needs the final standings, so it waits for the end of the race.
func _report_cup() -> void:
	if _is_grand_prix() and GameSession.cup != null and not GameSession.has_next_race():
		var rank := GameSession.standings.ranking().find(player.kart_id) + 1
		EventBus.cup_completed.emit(String(GameSession.cup.id), rank)
		_grant_cup_trophy(String(GameSession.cup.id), rank)


## Stores the cup trophy (1st = gold, 2nd = silver, 3rd = bronze) and unlocks new cups and vehicles.
func _grant_cup_trophy(cup_id: String, rank: int) -> void:
	_trophy_lines.clear()
	var tier := Progression.trophy_tier(rank)
	if tier == 0:
		return
	var unlocks := Progression.grant_cup_rewards(SaveManager.data, cup_id, rank, UnlockCatalog.entries())
	SaveManager.save_game()
	_trophy_lines.append(tr("TROPHY_GOLD") if tier == 1 else (tr("TROPHY_SILVER") if tier == 2 else tr("TROPHY_BRONZE")))
	for u in unlocks:
		var id := u.get_slice(":", 1)
		for e in UnlockCatalog.entries():
			if e["id"] == id:
				_trophy_lines.append("%s: %s" % [tr("REWARD_UNLOCKED"), tr(e["key"])])


func _show_post_menu() -> void:
	var lines := PackedStringArray()
	if _mode == GameMode.Kind.TIME_TRIAL:
		var r := race.racer_for(player.kart_id)
		lines.append("%s %s" % [tr("TT_TIME"), RaceHud._format_time(r.finish_time)])
		lines.append("%s %s" % [tr("TT_BEST"), RaceHud._format_time(GhostStore.best_time(_track_id))])
		if _recorder != null and _recorder.new_record:
			lines.append(tr("TT_NEW_RECORD"))
	elif _is_grand_prix():
		lines.append("%s %d/%d" % [tr("GP_RACE"), GameSession.track_index + 1, GameSession.cup.tracks.size()])
		if not GameSession.has_next_race():
			lines.append_array(_trophy_lines)
	elif player != null:
		var mine := race.racer_for(player.kart_id)
		lines.append("%s %d" % [tr("POST_PLACE"), mine.place])
		if not GameMode.is_battle(_mode) and mine.finish_time >= 0.0:
			lines.append("%s %s" % [tr("TT_TIME"), RaceHud._format_time(mine.finish_time)])
			if mine.progress.best_lap < INF and race.laps > 1:
				lines.append("%s %s" % [tr("POST_BEST_LAP"), RaceHud._format_time(mine.progress.best_lap)])
	var actions: Array = []
	if _net_active and NetSession.is_online():
		actions.append(["POST_LOBBY", &"lobby"])
	elif not _net_active:
		if _is_grand_prix() and GameSession.has_next_race():
			actions.append(["POST_NEXT", &"next"])
		if cam != null and split == null:
			actions.append(["POST_REPLAY", &"replay"])
		if _mode != GameMode.Kind.GRAND_PRIX:
			actions.append(["POST_RESTART", &"restart"])
	actions.append(["POST_MENU", &"menu"])
	var menu := PostRaceMenu.new(lines, actions)
	if AudioManager.music != null:
		var cup_done := _is_grand_prix() and not GameSession.has_next_race()
		if cup_done:
			AudioManager.music.play_single(&"podium")
			AudioManager.music.play_jingle(&"cup")
		else:
			AudioManager.music.play_single(&"results")
	_post_menu = menu
	add_child(menu)
	menu.chosen.connect(func(action: StringName) -> void:
		_post_menu = null
		menu.queue_free()
		_on_post_choice(action))


func _on_post_choice(action: StringName) -> void:
	match action:
		&"next":
			GameSession.advance()
			ScreenWipe.reload(get_tree(), GameSession.track)
		&"lobby":
			NetSession.end_race()
			ScreenWipe.go(get_tree(), LOBBY_SCENE)
		&"restart":
			ScreenWipe.reload(get_tree(), GameSession.track)
		&"replay":
			_replay_director = ReplayDirector.new()
			_replay_director.name = "ReplayDirector"
			_replay_director.recorder = _replay
			_replay_director.track_points = track.centerline
			_replay_director.player_kart_id = player.kart_id
			add_child(_replay_director)
			_replay_director.start(cam.camera)
			_replay_director.finished.connect(func() -> void:
				_replay_director = null
				_show_post_menu())
		_:
			_leave_race()
