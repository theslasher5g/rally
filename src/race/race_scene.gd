extends Node3D
## Playable race test scene (M3): graybox track, 8 karts (1 player + 7 bots), item boxes, coins,
## chase camera, comic VFX and the full HUD.
##
## Command line (after `--`): `--autorace` lets the player kart be driven by a bot (CI),
## `--laps=N`, `--difficulty=easy|normal|hard`, `--timescale=X`, `--quit-on-finish`,
## `--screenshots` (saves 3 PNGs and prints [screenshot] lines).

const KART_COUNT := 8
const PLAYER_SLOT := 5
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
var _players := 1
var _net_active := false
var _net_slots: Dictionary = {}      # grid slot -> human entry of the online race config
var _net: NetRace
var _reset_held: Dictionary = {}
var _track_id := "farm"
var _env: Environment
var _sun: DirectionalLight3D
var weather: WeatherTwist
var _shots_taken := 0
var _frame := 0
var _end_timer := -1.0
var _stats := {"respawns": 0, "items_used": 0, "hits": 0, "nitro_charges": 0, "start_boosts": 0}


func _ready() -> void:
	_parse_args()
	_setup_net()
	_build_environment()
	var half_width := GrayboxTrack.ROAD_HALF_WIDTH
	if _track_id == "graybox":
		track = GrayboxTrack.new()
		track.name = "GrayboxTrack"
	elif TrackDefs.has(StringName(_track_id)):
		track = RallyTrack.new(StringName(_track_id))
		track.name = "RallyTrack"
		half_width = (track as RallyTrack).half_width_for(StringName(_track_id))
	else:
		track = FarmTrack.new()
		track.name = "FarmTrack"
		half_width = FarmTrack.HALF_WIDTH
	add_child(track)

	var path := TrackPath.new(track.centerline, half_width)
	race = RaceManager.new()
	race.name = "RaceManager"
	add_child(race)
	race.setup(path, _laps, int(NetSession.race_config.get("seed", 12345)) if _net_active else 12345)

	var stats: KartStats = KartBuild.from_save(SaveManager.data)
	var viewed: Dictionary = {}
	var kart_by_id: Dictionary = {}
	var net_local_ids: Array[int] = []
	var net_remote_owner: Dictionary = {}
	var devices := LocalInput.assign_devices(_players, Input.get_connected_joypads())
	for slot in KART_COUNT:
		var kart := KartBody.new()
		kart.name = "Kart%d" % slot
		kart.kart_id = 0 if slot == PLAYER_SLOT else (slot + 1 if slot < PLAYER_SLOT else slot)
		kart.stats = stats
		kart.transform = race.grid_transform(slot)
		add_child(kart)
		var visual := KartVisual.new()
		visual.name = "Visual"
		visual.kart = kart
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
		race.add_racer(kart, level)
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

	race.populate_pickups()
	if track is FarmTrack:
		_add_weather_twist()
	elif track is RallyTrack:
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

	var audio := RaceAudio.new()
	audio.name = "RaceAudio"
	audio.laps = _laps
	add_child(audio)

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
		_net.setup(race, kart_by_id, net_local_ids, net_remote_owner, NetSession.is_host())
	race.start_countdown()


## Weather twist of the farm: changes every lap, rain makes the ground muddier.
func _add_weather_twist() -> void:
	weather = WeatherTwist.new()
	weather.name = "WeatherTwist"
	add_child(weather)
	weather.setup(race, _laps, _env, _sun, player)
	var farm := track as FarmTrack
	for m in farm.materials:
		weather.register_wet_material(m)
	for p in farm.puddles:
		weather.register_puddle(p["body"], p["mesh"])


## Twist of an M5 track (see TwistRules); deterministic from the race seed.
func _add_track_twist() -> void:
	var rt := track as RallyTrack
	var twist := TrackTwist.new()
	twist.name = "TrackTwist"
	add_child(twist)
	twist.follow = player
	twist.setup(race, _laps, _env, _sun, rt, rt.def["twist"],
			int(NetSession.race_config.get("seed", 12345)) if _net_active else 12345)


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
	if event.is_action_pressed(&"reset_kart") and humans.size() <= 1:
		_respawn_kart(player)
	elif event.is_action_pressed(&"ui_cancel"):
		if NetSession.is_online():
			NetSession.close()
		get_tree().change_scene_to_file("res://scenes/boot.tscn")


func _process(delta: float) -> void:
	_frame += 1
	_poll_split_resets()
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
	if player != null and kart_id == player.kart_id and not _autorace:
		_award_player(place)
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
	var reward := Progression.race_reward(place, race.racers.size(), player.coins)
	var summary := Progression.apply_reward(SaveManager.data, reward, place, UnlockCatalog.entries())
	summary["total_xp"] = int(SaveManager.data["xp"])
	SaveManager.save_game()
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		add_child(RewardPanel.new(summary)))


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
	sun.shadow_enabled = true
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
	var sky_path := AssetLoader.skybox_path("farm")
	if _track_id == "farm" and ResourceLoader.exists(sky_path):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load(sky_path)
		sky.sky_material = pano
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	if TrackDefs.has(StringName(_track_id)):
		TrackDefs.apply_environment(TrackDefs.resolve(StringName(_track_id)), env, sun)
	var we := WorldEnvironment.new()
	we.environment = env
	_env = env
	add_child(we)
