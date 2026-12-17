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
var _quick_match := false
var _peer: MultiplayerPeer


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
	var steam := SteamService.api()
	steam.addRequestLobbyListStringFilter(GAME_KEY, GAME_VALUE, 0)
	steam.addRequestLobbyListFilterSlotsAvailable(1)
	steam.requestLobbyList()
	return true


func join(id: int) -> bool:
	if not is_supported():
		return false
	_connect_signals()
	SteamService.api().joinLobby(id)
	return true


func leave() -> void:
	if lobby_id != 0 and SteamService.is_available():
		SteamService.api().leaveLobby(lobby_id)
	lobby_id = 0
	_peer = null


func _connect_signals() -> void:
	var steam := SteamService.api()
	for pair in [["lobby_created", _on_created], ["lobby_joined", _on_joined],
			["lobby_match_list", _on_match_list], ["join_requested", _on_join_requested]]:
		if not steam.is_connected(pair[0], pair[1]):
			steam.connect(pair[0], pair[1])


func _on_created(result: int, id: int) -> void:
	if result != 1:       # k_EResultOK
		session.connection_failed.emit("lobby creation failed (%d)" % result)
		return
	lobby_id = id
	var steam := SteamService.api()
	steam.setLobbyData(id, GAME_KEY, GAME_VALUE)
	steam.setLobbyData(id, "host_name", SteamService.get_persona_name())
	_peer = ClassDB.instantiate("SteamMultiplayerPeer")
	_peer.call("create_host", 0)
	session.attach_peer(_peer, true)


func _on_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _peer != null and session.is_host():
		return                           # our own lobby, handled in _on_created
	if response != 1:        # k_EChatRoomEnterResponseSuccess
		session.connection_failed.emit("could not join lobby (%d)" % response)
		return
	lobby_id = id
	var host_id := int(SteamService.api().getLobbyOwner(id))
	_peer = ClassDB.instantiate("SteamMultiplayerPeer")
	_peer.call("create_client", host_id, 0)
	session.attach_peer(_peer, false)


func _on_match_list(lobbies: Array) -> void:
	if not _quick_match:
		return
	_quick_match = false
	if lobbies.is_empty():
		create(LobbyType.PUBLIC)
	else:
		join(int(lobbies[0]))


## Friend invite / "Join game" from the Steam overlay.
func _on_join_requested(id: int, _friend_id: int) -> void:
	join(id)
