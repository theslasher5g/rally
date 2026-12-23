class_name SteamLobby
extends Node
## Steam lobbies on top of GodotSteam. Matchmaking (create, list, join, friends) uses the
## `Steam` singleton through `SteamService.api()`. The game traffic then runs over
## `SteamMultiplayerPeer` (GodotSteam MultiplayerPeer extension), so `NetSession` does not care
## whether ENet or Steam carries it.
## Not testable without the Steam client: the logic is kept thin and every call is guarded.

enum LobbyType { PRIVATE, FRIENDS_ONLY, PUBLIC }

const GAME_KEY := "game"
const GAME_VALUE := "mudrush"

var session: Node          # NetSession
var lobby_id := 0
## Quick match: how often the lobby list is asked before we host our own lobby.
const QUICK_SEARCH_TRIES := 3
const QUICK_SEARCH_RETRY_S := 1.5
## Emitted while quick match runs: "search" (n of tries), "host" (own lobby, waiting for players).
signal quick_state(kind: String, arg: int)

var _quick_match := false
var _quick_tries := 0
var _peer: MultiplayerPeer
var _hosting_quick := false


func _ready() -> void:
	if SteamService.is_available():
		_start_listening.call_deferred()


## Invites must work from the first menu on, and when Steam starts the game to join a friend.
func _start_listening() -> void:
	if not is_supported():
		return
	_connect_signals()
	var args := OS.get_cmdline_args()
	var i := args.find("+connect_lobby")
	if i >= 0 and i + 1 < args.size() and int(args[i + 1]) != 0:
		_accept_invite(int(args[i + 1]))


func is_supported() -> bool:
	return SteamService.is_available() and ClassDB.class_exists("SteamMultiplayerPeer")


func create(type: LobbyType) -> bool:
	if not is_supported():
		return false
	_connect_signals()
	SteamService.api().createLobby(int(type), NetSession.MAX_HUMANS)
	return true


## Looks for an open public lobby and joins it, otherwise creates one.
func quick_match() -> bool:
	if not is_supported():
		return false
	_connect_signals()
	_quick_match = true
	_quick_tries = 0
	_request_list()
	return true


func _request_list() -> void:
	var steam := SteamService.api()
	_quick_tries += 1
	quick_state.emit("search", _quick_tries)
	steam.addRequestLobbyListStringFilter(GAME_KEY, GAME_VALUE, 0)
	steam.addRequestLobbyListStringFilter("open", "1", 0)       # not already racing
	steam.addRequestLobbyListStringFilter("protocol", str(NetSession.PROTOCOL), 0)
	steam.addRequestLobbyListFilterSlotsAvailable(1)
	steam.addRequestLobbyListDistanceFilter(3)                  # worldwide: fastest fill beats low ping
	steam.requestLobbyList()


## Host: the race starts. Quick match skips this lobby now; friends can still come in and wait for the
## next race, and a player who lost the connection can return.
func close_for_race() -> void:
	_set_open(false)


## Host: back in the lobby, quick match may find it again.
func reopen() -> void:
	_set_open(true)


func _set_open(open: bool) -> void:
	if lobby_id != 0 and SteamService.is_available():
		SteamService.api().setLobbyData(lobby_id, "open", "1" if open else "0")


## Client: a fresh connection to the owner of the lobby we are still in (reconnect). Null if impossible.
func make_client_peer() -> MultiplayerPeer:
	if lobby_id == 0 or not is_supported():
		return null
	var host_id := int(SteamService.api().getLobbyOwner(lobby_id))
	if host_id == 0 or host_id == SteamService.get_steam_id():
		return null                      # the host left, Steam passed the lobby on to us
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	if int(peer.call("create_client", host_id, 0)) != OK:
		return null
	_peer = peer
	return peer


func join(id: int) -> bool:
	if not is_supported():
		return false
	_connect_signals()
	SteamService.api().joinLobby(id)
	return true


## Joins from any screen: leaves the current session or race and shows the lobby.
func _accept_invite(id: int) -> void:
	if id == lobby_id:
		return
	session.close()
	session._go_to_lobby()
	if not join(id):
		session.connection_failed.emit("NET_FAILED")


func leave() -> void:
	if lobby_id != 0 and SteamService.is_available():
		SteamService.api().leaveLobby(lobby_id)
	lobby_id = 0
	_peer = null
	_hosting_quick = false
	_quick_match = false


func _connect_signals() -> void:
	var steam := SteamService.api()
	for pair in [["lobby_created", _on_created], ["lobby_joined", _on_joined],
			["lobby_match_list", _on_match_list], ["join_requested", _on_join_requested]]:
		if not steam.is_connected(pair[0], pair[1]):
			steam.connect(pair[0], pair[1])


func _on_created(result: int, id: int) -> void:
	if result != 1:       # k_EResultOK
		push_warning("[Steam] lobby creation failed (%d)" % result)
		_hosting_quick = false
		session.connection_failed.emit("NET_FAILED")
		return
	lobby_id = id
	var steam := SteamService.api()
	steam.setLobbyData(id, GAME_KEY, GAME_VALUE)
	steam.setLobbyData(id, "host_name", SteamService.get_persona_name())
	steam.setLobbyData(id, "protocol", str(NetSession.PROTOCOL))
	_peer = ClassDB.instantiate("SteamMultiplayerPeer")
	if int(_peer.call("create_host", 0)) != OK:
		leave()
		session.connection_failed.emit("NET_FAILED")
		return
	if _hosting_quick:
		session.quick_host = true
		session.quick_session = true
		quick_state.emit("host", 0)
	session.attach_peer(_peer, true)
	steam.setLobbyData(id, "open", "1")       # only now somebody can really connect


func _on_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _peer != null and session.is_host():
		return                           # our own lobby, handled in _on_created
	if response != 1:        # k_EChatRoomEnterResponseSuccess
		push_warning("[Steam] could not join lobby (%d)" % response)
		session.connection_failed.emit("NET_FAILED")
		return
	lobby_id = id
	var peer := make_client_peer()
	if peer == null:
		leave()
		session.connection_failed.emit("NET_FAILED")
		return
	session.attach_peer(peer, false)


func _on_match_list(lobbies: Array) -> void:
	if not _quick_match:
		return
	if lobbies.is_empty():
		if _quick_tries < QUICK_SEARCH_TRIES:
			await get_tree().create_timer(QUICK_SEARCH_RETRY_S).timeout
			if _quick_match:
				_request_list()
			return
		# Nobody found: open our own public lobby, the host fills up with bots after a timeout.
		_quick_match = false
		_hosting_quick = true
		create(LobbyType.PUBLIC)
	else:
		_quick_match = false
		# Prefer the fullest lobby so races start fast.
		var best := int(lobbies[0])
		var best_n := -1
		for l in lobbies:
			var n := int(SteamService.api().getNumLobbyMembers(int(l)))
			if n > best_n:
				best_n = n
				best = int(l)
		join(best)


## Friend invite / "Join game" from the Steam overlay.
func _on_join_requested(id: int, _friend_id: int) -> void:
	_accept_invite(id)
