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
signal pickups_received(data: PackedByteArray)
signal battle_received(data: PackedByteArray)

enum Mode { OFFLINE, HOST, CLIENT }

const DEFAULT_PORT := 24680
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
## peer_id -> {"name": String, "locals": int, "ready": bool}
var roster: Dictionary = {}
## Set when a race is about to start / is running. Empty offline.
var race_config: Dictionary = {}
var lobby: SteamLobby
## Bot level the host picked for the next race (BOT_AUTO or a BotDriver.Difficulty).
var bot_level := BOT_AUTO
## True while this host is waiting in a quick-match lobby (auto start with bot fill-up).
var quick_host := false

var _sim_now := 0.0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(func() -> void: _fail("connection failed"))
	multiplayer.server_disconnected.connect(func() -> void: close("server closed"))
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
	multiplayer.multiplayer_peer = peer
	return OK


## Called by SteamLobby once its peer is ready.
func attach_peer(peer: MultiplayerPeer, as_host: bool) -> void:
	if as_host:
		_become_host(peer)
	else:
		mode = Mode.CLIENT
		multiplayer.multiplayer_peer = peer


func _become_host(peer: MultiplayerPeer) -> void:
	mode = Mode.HOST
	multiplayer.multiplayer_peer = peer
	roster = {1: _my_entry()}
	roster_changed.emit()
	connection_succeeded.emit()


func close(reason := "") -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	lobby.leave()
	quick_host = false
	mode = Mode.OFFLINE
	roster.clear()
	race_config = {}
	session_closed.emit()
	if reason != "":
		print("[Net] closed: %s" % reason)


func _fail(reason: String) -> void:
	close(reason)
	connection_failed.emit(reason)


func _my_driver() -> String:
	return str(SaveManager.data.get("selected", {}).get("driver", ""))


func _my_kart() -> String:
	return str(SaveManager.data.get("selected", {}).get("kart", ""))


func _my_entry() -> Dictionary:
	return {"name": local_name, "locals": local_players, "ready": false, "driver": _my_driver(), "kart": _my_kart()}


func _on_connected_to_server() -> void:
	connection_succeeded.emit()
	_srv_register.rpc_id(1, local_name, local_players, _my_driver(), _my_kart())


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	if is_host() and roster.has(id):
		roster.erase(id)
		_broadcast_roster()


# --- Lobby roster (host owns it) ---

@rpc("any_peer", "call_remote", "reliable")
func _srv_register(player_name: String, locals: int, driver := "", kart := "") -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	locals = clampi(locals, 1, SplitScreen.MAX_PLAYERS)
	var total := locals
	for peer_id: int in roster:
		if peer_id != id:       # a repeated registration replaces the old entry
			total += int(roster[peer_id]["locals"])
	if total > MAX_HUMANS or not race_config.is_empty():
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	roster[id] = {"name": player_name.left(24), "locals": locals, "ready": false, "driver": driver.left(40), "kart": kart.left(40)}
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
				"slot": slot, "kart_id": kart_id_for_slot(slot), "driver": str(roster_data[id].get("driver", "")), "kart": str(roster_data[id].get("kart", ""))})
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
	if not is_host():
		return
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
	race_starting.emit(cfg)
	get_tree().change_scene_to_file(RACE_SCENE)


## Back to the lobby after a race (keeps the connection).
func end_race() -> void:
	race_config = {}


# --- Unreliable game traffic with optional simulated network conditions ---

func send_unreliable(peer_id: int, method: StringName, data: PackedByteArray) -> void:
	var sim: NetSim = DebugOverlay.net_sim
	if sim.enabled:
		sim.send({"peer": peer_id, "method": method, "data": data}, _sim_now)
	else:
		_dispatch(peer_id, method, data)


func _process(delta: float) -> void:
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
		rpc(method, data)
	else:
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


## Host -> clients: race events (item received/used, hits ...) re-emitted on the EventBus.
@rpc("authority", "call_remote", "reliable")
func net_event(kind: StringName, kart_id: int, arg: StringName) -> void:
	event_received.emit(kind, kart_id, arg)


## Client -> host: asks for a respawn of one of the sender's karts.
@rpc("any_peer", "call_remote", "reliable")
func net_respawn(kart_id: int) -> void:
	if is_host():
		respawn_requested.emit(multiplayer.get_remote_sender_id(), kart_id)


signal respawn_requested(peer_id: int, kart_id: int)
signal input_received(peer_id: int, data: PackedByteArray)
signal snapshot_received(data: PackedByteArray)
signal projectiles_received(data: PackedByteArray)
signal event_received(kind: StringName, kart_id: int, arg: StringName)
