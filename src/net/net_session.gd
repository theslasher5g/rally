extends Node
## Online session (autoload `NetSession`): connection, lobby roster and race start.
## Transport is ENet (direct IP, used in tests and as fallback) or Steam (SteamLobby). Everything
## above the transport is the same: the host owns the roster and the race simulation.
## Unreliable game packets go through `DebugOverlay.net_sim` so lag and loss can be simulated.

signal roster_changed
signal connection_succeeded
signal connection_failed(reason: String)
signal session_closed
signal race_starting(config: Dictionary)
## Status text for the lobby screen (localization key), e.g. while reconnecting.
signal status_changed(key: String)
## Host, during a race: a player's connection is gone / a player (again) finished loading the track.
signal racer_left(peer_id: int)
signal racer_loaded(peer_id: int, old_id: int)
signal pickups_received(data: PackedByteArray)
signal battle_received(data: PackedByteArray)

enum Mode { OFFLINE, HOST, CLIENT }

const DEFAULT_PORT := 24680
## Raise it whenever packets or RPCs change, so different builds refuse each other with a clear message.
const PROTOCOL := 2
const RECONNECT_SECONDS := 30.0        # how long a client tries to get back into a running race
const RECONNECT_ATTEMPT_S := 5.0       # one connection attempt
const LOBBY_SCENE := "res://scenes/menu/lobby_menu.tscn"
const MAX_HUMANS := 8
## Bot level in online races: -1 = automatic (by number of humans), else BotDriver.Difficulty.
const BOT_AUTO := -1
## Rubberbanding multiplier for online bots (they keep slower humans in the pack).
const ONLINE_RUBBER := 1.6
## Quick match: seconds the host waits for more players before filling up with bots.
const QUICK_WAIT_S := 20.0
const QUICK_JOIN_BONUS_S := 5.0
const QUICK_MAX_WAIT_S := 35.0
const QUICK_FULL_WAIT_S := 5.0
## Grid slots handed out to human players in order; the remaining slots are bots.
const HUMAN_SLOTS: Array[int] = [5, 4, 6, 3, 2, 7, 1, 0]
const RACE_SCENE := "res://scenes/race_test.tscn"

var mode := Mode.OFFLINE
var local_name := "Player"
## How many local (split screen) players this machine brings into the session.
var local_players := 1
## peer_id -> {"name", "locals", "ready", "driver", "kart", "tires", "spoiler", "waiting"}
## "waiting": joined while a race is running, takes part in the next one.
var roster: Dictionary = {}
## Set when a race is about to start / is running. Empty offline.
var race_config: Dictionary = {}
var lobby: SteamLobby
## Bot level the host picked for the next race (BOT_AUTO or a BotDriver.Difficulty).
var bot_level := BOT_AUTO
## True while this host is waiting in a quick-match lobby (auto start with bot fill-up).
var quick_host := false
## This lobby came from quick match: after a race the next one starts by itself again.
var quick_session := false
## Why the last session ended (localization key), shown once by the lobby screen.
var last_reason := ""

var _token := ""                    # identifies this running game to the host after a connection loss
var _tokens: Dictionary = {}        # host: peer_id -> token (never sent to other players)
var _dropped: Dictionary = {}       # host, during a race: token -> {"peer": int, "entry": Dictionary}
var _loaded: Dictionary = {}        # host: peer_id -> true once the race scene stands
var _old_ids: Dictionary = {}       # host: new peer_id -> peer_id before the connection loss
var _enet_target: Array = []        # client: [address, port] of the current host (empty: Steam)
var _reconnect_left := 0.0
var _attempt_left := 0.0
var _host_said_bye := false
var _sim_now := 0.0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_token = "%08x%08x%08x" % [randi(), randi(), Time.get_ticks_usec() & 0xFFFFFFFF]
	lobby = SteamLobby.new()
	lobby.name = "SteamLobby"
	add_child(lobby)
	lobby.session = self


func is_online() -> bool:
	return mode != Mode.OFFLINE


func is_host() -> bool:
	return mode == Mode.HOST


func my_id() -> int:
	return multiplayer.get_unique_id() if is_online() else 1


# --- Connecting ---

func host_enet(port := DEFAULT_PORT) -> Error:
	if is_online():
		return ERR_ALREADY_IN_USE
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_HUMANS - 1)
	if err != OK:
		return err
	_become_host(peer)
	return OK


func join_enet(address: String, port := DEFAULT_PORT) -> Error:
	if is_online():
		return ERR_ALREADY_IN_USE
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	mode = Mode.CLIENT
	_enet_target = [address, port]
	multiplayer.multiplayer_peer = peer
	return OK


## Called by SteamLobby once its peer is ready.
func attach_peer(peer: MultiplayerPeer, as_host: bool) -> void:
	if as_host:
		_become_host(peer)
	else:
		mode = Mode.CLIENT
		_enet_target = []
		multiplayer.multiplayer_peer = peer


func _become_host(peer: MultiplayerPeer) -> void:
	mode = Mode.HOST
	multiplayer.multiplayer_peer = peer
	roster = {1: _my_entry()}
	roster_changed.emit()
	connection_succeeded.emit()


## Ends the session. `reason` (localization key) is only given when it was not the player's choice:
## a running race is then left for the lobby screen, which shows it.
func close(reason := "") -> void:
	var was_racing := in_race()
	if is_host() and not multiplayer.get_peers().is_empty():
		_cl_bye.rpc()
	_drop_peer()
	lobby.leave()
	quick_host = false
	quick_session = false
	_reconnect_left = 0.0
	_host_said_bye = false
	_enet_target = []
	roster.clear()
	race_config = {}
	_clear_race_state()
	_tokens.clear()
	last_reason = reason
	session_closed.emit()
	if reason != "":
		print("[Net] closed: %s" % reason)
		if was_racing:
			_go_to_lobby()


func in_race() -> bool:
	return not race_config.is_empty()


func _drop_peer() -> void:
	mode = Mode.OFFLINE
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null


func _clear_race_state() -> void:
	_dropped.clear()
	_loaded.clear()
	_old_ids.clear()


func _go_to_lobby() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameSession.reset()
	get_tree().change_scene_to_file.call_deferred(LOBBY_SCENE)


func _fail(reason: String) -> void:
	close(reason)
	connection_failed.emit(reason)


func _my_driver() -> String:
	return str(SaveManager.data.get("selected", {}).get("driver", ""))


func _my_kart() -> String:
	return str(SaveManager.data.get("selected", {}).get("kart", ""))


func _my_part(slot: String) -> String:
	return str(SaveManager.data.get("equipped", {}).get(slot, ""))


func _my_entry() -> Dictionary:
	return {"name": local_name, "locals": local_players, "ready": false, "driver": _my_driver(), "kart": _my_kart(),
		"tires": _my_part("tires"), "spoiler": _my_part("spoiler"), "waiting": false}


func _on_connected_to_server() -> void:
	_reconnect_left = 0.0
	_host_said_bye = false
	connection_succeeded.emit()
	var info := _my_entry()
	info["protocol"] = PROTOCOL
	info["token"] = _token
	_srv_register.rpc_id(1, info)


func _on_connection_failed() -> void:
	if _reconnect_left > 0.0:
		_drop_peer()                    # `_process` starts the next attempt
		return
	_fail("NET_FAILED")


## The line to the host is gone. In a race we try to come back, a bot drives for us meanwhile.
func _on_server_disconnected() -> void:
	if _host_said_bye or not in_race():
		close("NET_HOST_LEFT")
		return
	_drop_peer()
	roster.clear()
	race_config = {}
	_reconnect_left = RECONNECT_SECONDS
	_attempt_left = 1.0
	last_reason = "NET_RECONNECTING"
	print("[Net] connection lost, trying to reconnect")
	session_closed.emit()
	_go_to_lobby()


func is_reconnecting() -> bool:
	return _reconnect_left > 0.0


func _step_reconnect(delta: float) -> void:
	_reconnect_left -= delta
	_attempt_left -= delta
	if _reconnect_left <= 0.0:
		close("NET_LOST")
		connection_failed.emit("NET_LOST")
		return
	if _attempt_left > 0.0:
		return
	_attempt_left = RECONNECT_ATTEMPT_S
	_drop_peer()
	status_changed.emit("NET_RECONNECTING")
	if not _enet_target.is_empty():
		join_enet(str(_enet_target[0]), int(_enet_target[1]))
	else:
		var peer := lobby.make_client_peer()
		if peer != null:
			attach_peer(peer, false)


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	if not is_host() or not roster.has(id):
		return
	var entry: Dictionary = roster[id]
	roster.erase(id)
	_loaded.erase(id)
	if in_race() and not bool(entry.get("waiting", false)):
		_dropped[_tokens.get(id, "")] = {"peer": id, "entry": entry}
		racer_left.emit(id)
	_tokens.erase(id)
	_broadcast_roster()


## Host: is this a player who lost the connection during the running race? Puts them back in.
func _try_rejoin(id: int, token: String) -> bool:
	if token == "":
		return false
	for old: int in _tokens.keys():
		if _tokens[old] == token and old != id:
			# Back before the old connection timed out.
			multiplayer.multiplayer_peer.disconnect_peer(old, true)
			_on_peer_disconnected(old)
	if not _dropped.has(token):
		return false
	var d: Dictionary = _dropped[token]
	_dropped.erase(token)
	var old_id := int(d["peer"])
	for h: Dictionary in race_config["humans"]:
		if int(h["peer"]) == old_id:
			h["peer"] = id
	roster[id] = d["entry"]
	_tokens[id] = token
	_old_ids[id] = old_id
	_broadcast_roster()
	_cl_start.rpc_id(id, race_config)
	return true


## Tells a client why it cannot join, then disconnects it.
func _reject(id: int, reason: String) -> void:
	_cl_rejected.rpc_id(id, reason)
	await get_tree().create_timer(0.5).timeout
	if is_host() and multiplayer.get_peers().has(id):
		multiplayer.multiplayer_peer.disconnect_peer(id)


@rpc("authority", "call_remote", "reliable")
func _cl_rejected(reason: String) -> void:
	_fail(reason)


@rpc("authority", "call_remote", "reliable")
func _cl_bye() -> void:
	_host_said_bye = true


# --- Lobby roster (host owns it) ---

@rpc("any_peer", "call_remote", "reliable")
func _srv_register(info: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if int(info.get("protocol", 0)) != PROTOCOL:
		_reject(id, "NET_VERSION")
		return
	var token := str(info.get("token", "")).left(40)
	if in_race() and _try_rejoin(id, token):
		return
	var locals := clampi(int(info.get("locals", 1)), 1, SplitScreen.MAX_PLAYERS)
	var total := locals
	for d: Dictionary in _dropped.values():
		total += int(d["entry"]["locals"])      # the seat of a lost player stays reserved
	for peer_id: int in roster:
		if peer_id != id:       # a repeated registration replaces the old entry
			total += int(roster[peer_id]["locals"])
	if total > MAX_HUMANS:
		_reject(id, "NET_FULL")
		return
	var entry := {"name": str(info.get("name", "Player")).left(24), "locals": locals, "ready": false, "waiting": in_race()}
	for key: String in ["driver", "kart", "tires", "spoiler"]:
		entry[key] = str(info.get(key, "")).get_file().left(40)      # ids become file names: no paths
	roster[id] = entry
	_tokens[id] = token
	_broadcast_roster()


@rpc("any_peer", "call_remote", "reliable")
func _srv_set_ready(ready: bool) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if roster.has(id):
		roster[id]["ready"] = ready
		_broadcast_roster()


func set_ready(ready: bool) -> void:
	if is_host():
		roster[1]["ready"] = ready
		_broadcast_roster()
	elif is_online():
		_srv_set_ready.rpc_id(1, ready)


func _broadcast_roster() -> void:
	_cl_roster.rpc(roster)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _cl_roster(data: Dictionary) -> void:
	roster = data
	roster_changed.emit()


func human_count() -> int:
	var n := 0
	for e in roster.values():
		n += int(e["locals"])
	return n


func all_ready() -> bool:
	for id in roster:
		if id != 1 and not roster[id]["ready"]:
			return false
	return true


# --- Race start ---

## Builds the race config: one entry per human with their grid slot. Pure, so it is testable.
static func build_config(roster_data: Dictionary, seed_value: int, laps: int, track: String, mirror := false, driver_bonuses := false, game_mode := GameMode.Kind.SINGLE_RACE, bots := BOT_AUTO) -> Dictionary:
	var humans: Array = []
	var ids := roster_data.keys()
	ids.sort()
	var next := 0
	for id in ids:
		for li in int(roster_data[id]["locals"]):
			if next >= HUMAN_SLOTS.size():
				break
			var slot := HUMAN_SLOTS[next]
			humans.append({"peer": id, "local": li, "name": str(roster_data[id]["name"]),
				"slot": slot, "kart_id": kart_id_for_slot(slot), "driver": str(roster_data[id].get("driver", "")), "kart": str(roster_data[id].get("kart", "")),
				"tires": str(roster_data[id].get("tires", "")), "spoiler": str(roster_data[id].get("spoiler", ""))})
			next += 1
	var level := bots if bots >= 0 else auto_bot_level(humans.size())
	return {"seed": seed_value, "laps": laps, "track": track, "mirror": mirror, "driver_bonuses": driver_bonuses, "mode": int(game_mode), "humans": humans, "bots": level}


## Automatic bot level: alone in the lobby is relaxed, a full lobby of humans gets real opposition.
static func auto_bot_level(human_total: int) -> int:
	if human_total <= 1:
		return BotDriver.Difficulty.EASY
	if human_total >= 5:
		return BotDriver.Difficulty.HARD
	return BotDriver.Difficulty.NORMAL


## Quick match seconds left after a player joined (more players -> a little more waiting, capped).
static func quick_deadline(elapsed: float, deadline: float, humans: int) -> float:
	if humans >= MAX_HUMANS:
		return minf(deadline, elapsed + QUICK_FULL_WAIT_S)
	return minf(deadline + QUICK_JOIN_BONUS_S, QUICK_MAX_WAIT_S)


## Same mapping as the offline race scene (slot 5 is kart 0).
static func kart_id_for_slot(slot: int) -> int:
	return 0 if slot == 5 else (slot + 1 if slot < 5 else slot)


func start_race(laps := 3, track := "farm", mirror := false, driver_bonuses := false, game_mode := GameMode.Kind.SINGLE_RACE) -> void:
	if not is_host() or in_race():
		return
	_clear_race_state()
	var cfg := build_config(roster, int(Time.get_unix_time_from_system()), laps, track, mirror, driver_bonuses, game_mode, bot_level)
	quick_host = false
	lobby.close_for_race()
	_cl_start.rpc(cfg)
	_begin_race(cfg)


@rpc("authority", "call_remote", "reliable")
func _cl_start(cfg: Dictionary) -> void:
	_begin_race(cfg)


func _begin_race(cfg: Dictionary) -> void:
	race_config = cfg
	if is_host():
		for id in roster:
			roster[id]["ready"] = false     # everybody confirms anew, possibly before the host is back
		_broadcast_roster()
	set_tight_timeouts(false)
	race_starting.emit(cfg)
	get_tree().change_scene_to_file(RACE_SCENE)


## Back to the lobby after a race (keeps the connection). Host: opens the lobby again, players who
## came in during the race are part of the next one.
func end_race() -> void:
	var was_racing := in_race()
	race_config = {}
	_clear_race_state()
	if not was_racing or not is_online():
		return
	set_tight_timeouts(false)
	if is_host():
		for id in roster:
			roster[id]["waiting"] = false
		quick_host = quick_session
		lobby.reopen()
		_broadcast_roster()


# --- In-race bookkeeping ---

## Peers that play the current race and have loaded it (host).
func race_peers() -> Array[int]:
	var out: Array[int] = []
	for id: int in _loaded:
		if roster.has(id):
			out.append(id)
	return out


## Host: true once every connected player of this race stands on the grid.
func everyone_loaded() -> bool:
	for h: Dictionary in race_config.get("humans", []):
		var id := int(h["peer"])
		if id != 1 and roster.has(id) and not _loaded.has(id):
			return false
	return true


## Client: the race scene is built and listens for snapshots.
func report_loaded() -> void:
	_srv_loaded.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _srv_loaded() -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_host() or not in_race() or not roster.has(id) or bool(roster[id].get("waiting", false)):
		return
	_loaded[id] = true
	racer_loaded.emit(id, int(_old_ids.get(id, id)))


## ENet only: while driving a dead line is noticed after a few seconds, while loading a track (the
## game does not answer then) the patient defaults apply.
func set_tight_timeouts(tight: bool) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null or not is_online() or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var ids: PackedInt32Array = multiplayer.get_peers() if is_host() else PackedInt32Array([1])
	for id in ids:
		var pp := peer.get_peer(id)
		if pp != null:
			if tight:
				pp.set_timeout(32, 4000, 8000)
			else:
				pp.set_timeout(64, 30000, 60000)


# --- Unreliable game traffic with optional simulated network conditions ---

func send_unreliable(peer_id: int, method: StringName, data: PackedByteArray) -> void:
	var sim: NetSim = DebugOverlay.net_sim
	if sim.enabled:
		sim.send({"peer": peer_id, "method": method, "data": data}, _sim_now)
	else:
		_dispatch(peer_id, method, data)


func _process(delta: float) -> void:
	if _reconnect_left > 0.0:
		_step_reconnect(delta)
	_sim_now += delta
	var sim: NetSim = DebugOverlay.net_sim
	if sim.pending_count() > 0:
		for p in sim.poll(_sim_now):
			_dispatch(p["peer"], p["method"], p["data"])


## Connection quality for the debug network overlay: {"rtt_ms", "loss_pct"} (-1 = unknown).
## Host: average over all clients. Only ENet peers report statistics.
func net_stats() -> Dictionary:
	var out := {"rtt_ms": -1.0, "loss_pct": -1.0}
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return out
	var ids: PackedInt32Array = multiplayer.get_peers() if is_host() else PackedInt32Array([1])
	var rtt := 0.0
	var loss := 0.0
	var n := 0
	for id in ids:
		var pp := peer.get_peer(id)
		if pp == null:
			continue
		rtt += pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
		loss += pp.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / float(ENetPacketPeer.PACKET_LOSS_SCALE) * 100.0
		n += 1
	if n > 0:
		out["rtt_ms"] = rtt / n
		out["loss_pct"] = loss / n
	return out


func _dispatch(peer_id: int, method: StringName, data: PackedByteArray) -> void:
	if not is_online() or multiplayer.multiplayer_peer == null:
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if peer_id == 0:
		for id in race_peers():
			rpc_id(id, method, data)
	elif is_host() or peer_id == 1:
		rpc_id(peer_id, method, data)


## Client -> host: input packets of one local kart.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_inputs(data: PackedByteArray) -> void:
	input_received.emit(multiplayer.get_remote_sender_id(), data)


## Host -> clients: world snapshot.
@rpc("authority", "call_remote", "unreliable_ordered")
func net_snapshot(data: PackedByteArray) -> void:
	snapshot_received.emit(data)


## Host -> clients: positions of thrown items (visual only on clients).
@rpc("authority", "call_remote", "unreliable_ordered")
func net_projectiles(data: PackedByteArray) -> void:
	projectiles_received.emit(data)


## Host -> clients: collected state of item boxes and coins.
@rpc("authority", "call_remote", "unreliable_ordered")
func net_pickups(data: PackedByteArray) -> void:
	pickups_received.emit(data)


## Host -> clients: battle state (time, balloons, flags, team score).
@rpc("authority", "call_remote", "unreliable_ordered")
func net_battle(data: PackedByteArray) -> void:
	battle_received.emit(data)


## Host -> clients: race events (item received/used, hits ...) re-emitted on the EventBus by NetRace.
@rpc("authority", "call_remote", "reliable")
func net_event(kind: StringName, args: Array) -> void:
	event_received.emit(kind, args)


## Host: sends a race event to everybody in the race, or only to `peer_id`.
func send_event(kind: StringName, args: Array, peer_id := 0) -> void:
	if not is_host():
		return
	for id in race_peers():
		if peer_id == 0 or id == peer_id:
			net_event.rpc_id(id, kind, args)


func request_respawn(kart_id: int) -> void:
	if mode == Mode.CLIENT and multiplayer.multiplayer_peer != null \
			and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		net_respawn.rpc_id(1, kart_id)


## Client -> host: asks for a respawn of one of the sender's karts.
@rpc("any_peer", "call_remote", "reliable")
func net_respawn(kart_id: int) -> void:
	if is_host():
		respawn_requested.emit(multiplayer.get_remote_sender_id(), kart_id)


signal respawn_requested(peer_id: int, kart_id: int)
signal input_received(peer_id: int, data: PackedByteArray)
signal snapshot_received(data: PackedByteArray)
signal projectiles_received(data: PackedByteArray)
signal event_received(kind: StringName, args: Array)
