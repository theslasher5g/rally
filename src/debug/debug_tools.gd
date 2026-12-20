class_name DebugTools
extends CanvasLayer
## Debug tools for testing (see docs/DEBUG_TOOLS.md): item spawner, bot spectator mode, track /
## weather / twist switcher, checkpoint teleport, time scale, network overlay and an in-game
## NetSim toggle. Only active in debug builds or with the `--debug-tools` command line argument,
## so release builds never contain a reachable cheat. Everything that changes the race state is
## offline / host only: an online client never gets a different race than the host.

enum View { CHASE, OVERHEAD }

const TIME_SCALES: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0]
## Tracks of the switcher (ids of data/tracks/*.tres).
const TRACKS: Array[String] = [
	"farm", "volcano", "glacier", "canyon", "cave", "funfair", "city", "city_night", "coast", "harbor", "jungle",
	"nordic", "quarry", "quarry_floodlight", "savanna", "village", "village_fog", "frozen_lake", "ski_resort", "highlands"]
const TWIST_LEVELS: Array[float] = [0.0, 0.5, 1.0]
## NetSim presets: [label, latency ms, jitter ms, loss %]; the first one is "off".
const NET_PRESETS: Array = [
	["off", 0.0, 0.0, 0.0], ["50 ms", 50.0, 5.0, 0.0], ["100 ms, jitter 20", 100.0, 20.0, 0.0],
	["150 ms, 5% loss", 150.0, 30.0, 5.0], ["250 ms, 10% loss", 250.0, 50.0, 10.0]]
const HELP := """DEBUG TOOLS (F1 = hide)
F3  overlay      F4  free camera
F5  give item (Shift: previous, Ctrl: clear)
F6  spawn item box ahead of the kart
F7  bot spectator on/off     PgUp/PgDn  watch other kart
F8  camera: chase / overhead
F9  teleport to next checkpoint (Shift: previous)
F10 time scale (0.25x .. 4x)
F11 network overlay (Shift: NetSim preset)
F2  next track (Shift: previous)
F12 weather (farm)  /  Shift+F12 twist level"""

var _label := Label.new()
var _status := Label.new()
var _help := Label.new()
var _net_label := Label.new()
var _toast_time := 0.0
var _item_index := -1
var _scale_index := 2
var _net_preset := 0
var _weather_index := -1
var _twist_index := -1
var _view := View.CHASE
var _overhead: Camera3D
var _spectating := false
var _watch := -1                 # kart_id watched by the spectator camera, -1 = own kart
var _net_visible := false


static func is_enabled() -> bool:
	return OS.is_debug_build() or OS.get_cmdline_user_args().has("--debug-tools")


func _ready() -> void:
	layer = 99
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_label(_label, Vector2(12, 120), Color.WHITE)
	_setup_label(_status, Vector2(12, 150), Color.CYAN)
	_setup_label(_help, Vector2(12, 260), Color.WHITE)
	_setup_label(_net_label, Vector2(12, 520), Color.LIGHT_GREEN)
	_help.text = HELP
	_help.visible = false
	_net_label.visible = false


func _setup_label(l: Label, pos: Vector2, color: Color) -> void:
	l.position = pos
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color.BLACK)
	l.add_theme_constant_override(&"outline_size", 4)
	add_child(l)


func _process(delta: float) -> void:
	_toast_time -= delta
	_label.visible = _toast_time > 0.0
	_update_status()
	if _net_visible:
		_net_label.text = _net_text()
	var race := _race()
	if race == null:
		return
	if _spectating:
		_update_spectator_camera(race)
	elif _view == View.OVERHEAD:
		_update_overhead(race.player)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var shift := key.shift_pressed
	match key.physical_keycode:
		KEY_F1:
			_help.visible = not _help.visible
		KEY_F2:
			_switch_track(-1 if shift else 1)
		KEY_F5:
			_give_item(-1 if shift else 1, key.ctrl_pressed)
		KEY_F6:
			_spawn_item_box()
		KEY_F7:
			_toggle_spectator()
		KEY_PAGEUP:
			_cycle_watch(-1)
		KEY_PAGEDOWN:
			_cycle_watch(1)
		KEY_F8:
			_cycle_view()
		KEY_F9:
			_teleport_checkpoint(-1 if shift else 1)
		KEY_F10:
			_cycle_time_scale()
		KEY_F11:
			if shift:
				_cycle_net_preset()
			else:
				_net_visible = not _net_visible
				_net_label.visible = _net_visible
		KEY_F12:
			if shift:
				_cycle_twist_level()
			else:
				_cycle_weather()


# --- Helpers ---------------------------------------------------------------------------------

## The race scene (script `race_scene.gd`), or null outside of a race.
func _race() -> Node:
	var scene := get_tree().current_scene
	if scene != null and "race" in scene and scene.race != null and "player" in scene:
		return scene
	return null


## True when this instance may change the race (offline or online host).
func _authority() -> bool:
	return not NetSession.is_online() or NetSession.is_host()


func _toast(text: String) -> void:
	_label.text = text
	_toast_time = 2.5


## Returns the race scene if the change is allowed, otherwise shows why not.
func _guard(host_only := true) -> Node:
	var scene := _race()
	if scene == null:
		_toast("Not in a race")
		return null
	if host_only and not _authority():
		_toast("Host / offline only")
		return null
	return scene


func _update_status() -> void:
	var parts: PackedStringArray = []
	if not is_equal_approx(Engine.time_scale, 1.0):
		parts.append("time x%.2f" % Engine.time_scale)
	if _spectating:
		parts.append("bot spectator (kart %d)" % _watched_id())
	if _view == View.OVERHEAD:
		parts.append("overhead cam")
	var scene := _race()
	if scene != null:
		if scene.weather != null and scene.weather.forced:
			parts.append("weather: %s" % Weather.Kind.keys()[scene.weather.current])
		var twist := scene.get_node_or_null(^"TrackTwist") as TrackTwist
		if twist != null and twist.forced_level >= 0.0:
			parts.append("twist level %.1f" % twist.forced_level)
	if DebugOverlay.net_sim.enabled:
		parts.append("NetSim %s" % NET_PRESETS[_net_preset][0])
	_status.text = "[debug] " + ", ".join(parts) if not parts.is_empty() else ""


# --- Item spawner -----------------------------------------------------------------------------

func _give_item(step: int, clear: bool) -> void:
	var scene := _guard()
	if scene == null:
		return
	var r: RaceManager.Racer = scene.race.racer_for(scene.player.kart_id)
	if clear:
		r.items.clear()
		_toast("Item cleared")
		return
	var items := ItemPool.active_items()
	if items.is_empty():
		return
	_item_index = posmod(_item_index + step, items.size())
	var item := items[_item_index]
	r.items.clear()
	r.items.held = item
	r.items.display = item
	_toast("Item: %s (%d/%d)" % [item.id, _item_index + 1, items.size()])


func _spawn_item_box() -> void:
	var scene := _guard()
	if scene == null:
		return
	var kart: KartBody = scene.player
	var pos := kart.global_position - kart.global_transform.basis.z * 15.0 + Vector3.UP * 0.5
	scene.race.add_pickup(Pickup.make(Pickup.Kind.ITEM_BOX, pos))
	_toast("Item box spawned 15 m ahead")


# --- Bot spectator ----------------------------------------------------------------------------

func _toggle_spectator() -> void:
	var scene := _guard()
	if scene == null:
		return
	if scene.cam == null:
		_toast("Not available in split screen")
		return
	if NetSession.is_online():
		_toast("Offline only")
		return
	var r: RaceManager.Racer = scene.race.racer_for(scene.player.kart_id)
	_spectating = not _spectating
	if _spectating:
		if r.bot == null:
			r.bot = BotDriver.new(BotDriver.Difficulty.HARD, 99)
		scene.player.use_local_input = false
		_watch = -1
		_toast("Bot spectator ON (PgUp/PgDn: watch other kart)")
	else:
		r.bot = null
		scene.player.use_local_input = true
		scene.cam.target = scene.player
		_toast("Bot spectator OFF")


func _watched_id() -> int:
	var scene := _race()
	return _watch if _watch >= 0 or scene == null else scene.player.kart_id


func _cycle_watch(step: int) -> void:
	var scene := _race()
	if scene == null or not _spectating:
		return
	var order: Array[KartBody] = scene.race.standings()
	var index := 0
	for i in order.size():
		if order[i].kart_id == _watched_id():
			index = i
	_watch = order[posmod(index + step, order.size())].kart_id
	_toast("Watching kart %d (place %d)" % [_watch, posmod(index + step, order.size()) + 1])


func _update_spectator_camera(scene: Node) -> void:
	var r: RaceManager.Racer = scene.race.racer_for(_watched_id())
	if r == null:
		return
	if _view == View.OVERHEAD:
		_update_overhead(r.kart)
	elif scene.cam.target != r.kart:
		scene.cam.target = r.kart


# --- Cameras ----------------------------------------------------------------------------------

func _cycle_view() -> void:
	var scene := _race()
	if scene == null:
		return
	_view = View.OVERHEAD if _view == View.CHASE else View.CHASE
	if _view == View.OVERHEAD:
		if _overhead == null:
			_overhead = Camera3D.new()
			_overhead.far = 2000.0
			get_tree().root.add_child(_overhead)
		_overhead.make_current()
		_toast("Overhead camera")
	else:
		if _overhead != null:
			_overhead.queue_free()
			_overhead = null
		if scene.cam != null:
			scene.cam.camera.make_current()
		_toast("Chase camera")


func _update_overhead(target: KartBody) -> void:
	if _overhead == null or target == null:
		return
	_overhead.global_position = target.global_position + Vector3(0.0, 55.0, 14.0)
	_overhead.look_at(target.global_position, Vector3.UP)


# --- Teleport, time scale ---------------------------------------------------------------------

func _teleport_checkpoint(step: int) -> void:
	var scene := _guard()
	if scene == null:
		return
	var race: RaceManager = scene.race
	var r := race.racer_for(scene.player.kart_id)
	var p := r.progress
	var gate := clampi(p.checkpoints_passed + step, 0, p.total_laps * p.checkpoint_count - 1)
	var seg := race.path.wrap_index(int(p.checkpoint_segment(gate)) + 1)
	p.checkpoints_passed = gate
	p.laps_done = gate / p.checkpoint_count
	p.last_checkpoint_segment = int(p.checkpoint_segment(gate))
	p.segment_pos = float(seg)
	p.lap_start_time = race.race_time
	r.seg = seg
	r.wrong_way_time = 0.0
	var xf := Transform3D(Basis.looking_at(race.path.tangent(seg), Vector3.UP),
			race.path.point(seg) + Vector3.UP * 1.0)
	r.kart.teleport_to(xf)
	_toast("Checkpoint %d (lap %d)" % [gate % p.checkpoint_count, p.laps_done + 1])


func _cycle_time_scale() -> void:
	if NetSession.is_online():
		_toast("Offline only")
		return
	_scale_index = (_scale_index + 1) % TIME_SCALES.size()
	Engine.time_scale = TIME_SCALES[_scale_index]
	Engine.max_physics_steps_per_frame = 32
	_toast("Time scale x%.2f" % Engine.time_scale)


# --- Track, weather, twist --------------------------------------------------------------------

func _switch_track(step: int) -> void:
	if _race() == null:
		_toast("Not in a race")
		return
	if NetSession.is_online():
		_toast("Offline only")
		return
	var current := GameSession.track_id() if GameSession.active else "farm"
	var index := posmod(TRACKS.find(current) + step, TRACKS.size())
	var path := "res://data/tracks/%s.tres" % TRACKS[index]
	if not ResourceLoader.exists(path):
		_toast("Track data missing: %s" % TRACKS[index])
		return
	GameSession.start_single(GameMode.Kind.SINGLE_RACE, load(path) as TrackData, GameSession.mirror)
	_toast("Loading %s ..." % TRACKS[index])
	get_tree().reload_current_scene.call_deferred()


func _cycle_weather() -> void:
	var scene := _guard()
	if scene == null:
		return
	if scene.weather == null:
		_toast("Weather switcher: farm only (other tracks: Shift+F12)")
		return
	_weather_index = (_weather_index + 1) % Weather.Kind.size()
	scene.weather.force_weather(_weather_index as Weather.Kind)
	_toast("Weather: %s" % Weather.Kind.keys()[_weather_index])


func _cycle_twist_level() -> void:
	var scene := _guard()
	if scene == null:
		return
	var twist := scene.get_node_or_null(^"TrackTwist") as TrackTwist
	if twist == null:
		_toast("This track has no twist level")
		return
	_twist_index = (_twist_index + 1) % TWIST_LEVELS.size()
	twist.force_level(TWIST_LEVELS[_twist_index])
	_toast("Twist level %.1f (%s)" % [TWIST_LEVELS[_twist_index], twist.twist_id])


# --- Network overlay --------------------------------------------------------------------------

func _cycle_net_preset() -> void:
	_net_preset = (_net_preset + 1) % NET_PRESETS.size()
	var p: Array = NET_PRESETS[_net_preset]
	var sim := DebugOverlay.net_sim
	sim.enabled = _net_preset > 0
	sim.latency_ms = p[1]
	sim.jitter_ms = p[2]
	sim.loss_percent = p[3]
	_toast("NetSim: %s" % p[0])


func _net_text() -> String:
	var lines: PackedStringArray = ["NETWORK"]
	if not NetSession.is_online():
		lines.append("offline")
	else:
		var st := NetSession.net_stats()
		lines.append("%s, %d players" % ["host" if NetSession.is_host() else "client", NetSession.human_count()])
		lines.append("ping: %s   loss: %s" % [
			"n/a" if st["rtt_ms"] < 0.0 else "%.0f ms" % st["rtt_ms"],
			"n/a" if st["loss_pct"] < 0.0 else "%.1f%%" % st["loss_pct"]])
		var scene := _race()
		var net: NetRace = scene.get_node_or_null(^"NetRace") if scene != null else null
		if net != null:
			var s: Dictionary = net.debug_stats
			lines.append("prediction: %d ok, %d smoothed, %d snapped" % [s["ignored"], s["smoothed"], s["snapped"]])
			lines.append("last error: %.2f m" % s["last_error"])
	var sim := DebugOverlay.net_sim
	lines.append("NetSim: %s" % ("%s (%d ms, +-%d, %.0f%% loss)" % [NET_PRESETS[_net_preset][0], sim.latency_ms, sim.jitter_ms, sim.loss_percent] if sim.enabled else "off"))
	return "\n".join(lines)
