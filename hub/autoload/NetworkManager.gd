extends Node
## Transport-agnostic session & lobby manager supporting Offline Bots, LAN ENet, and Phase 4 Online Rooms.

const LanDiscoveryScript := preload("res://hub/network/LanDiscovery.gd")
const GameRegistryScript := preload("res://hub/autoload/GameRegistry.gd")
const SETTINGS_PATH := "user://settings.cfg"
const PROFILE_SECTION := "profile"

enum SessionMode { OFFLINE_BOTS, LAN, ONLINE_ROOM }

signal player_joined(player_id: int, player_info: Dictionary)
signal player_left(player_id: int)
signal lobby_updated
signal match_started(session_info: Dictionary)
signal game_transition_requested(game_id: String, serialized_config: Dictionary)
signal return_to_lobby_requested
signal room_closed(reason: String)
signal connection_failed(reason: String)
signal peer_disconnected_in_match(peer_id: int, player_info: Dictionary)

var session_mode: SessionMode = SessionMode.OFFLINE_BOTS
var players: Dictionary = {}
var local_player_id: int = 1
var is_host: bool = true
var room_code: String = ""
var last_status_message: String = ""
var pending_match_config: Dictionary = {}
var pending_toast_message: String = ""
var nickname: String = "Player_0001"
var in_match: bool = false
var auto_change_scene: bool = true

var room_config: Dictionary = {
	"room_name": "Pocket Room",
	"game_id": "bluff",
	"rule_preset": 0,
	"deck_count": 1,
	"fill_with_bots": true,
	"target_players": 4,
	"port": 7777,
}

var _lan_discovery: LanDiscovery
var _bound_multiplayer: MultiplayerAPI = null


func _ready() -> void:
	_load_profile()
	_lan_discovery = LanDiscoveryScript.new()
	_lan_discovery.name = "LanDiscovery"
	add_child(_lan_discovery)
	configure_offline_bots(3)


func _load_profile() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK and cfg.has_section_key(PROFILE_SECTION, "nickname"):
		var saved := str(cfg.get_value(PROFILE_SECTION, "nickname", "")).strip_edges()
		if not saved.is_empty():
			nickname = saved
			return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	nickname = "Player_%04d" % rng.randi_range(1000, 9999)
	_save_profile()


func _save_profile() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(PROFILE_SECTION, "nickname", nickname)
	cfg.save(SETTINGS_PATH)


func set_nickname(new_name: String) -> void:
	var cleaned := new_name.strip_edges().substr(0, 20)
	if cleaned.is_empty() or cleaned == nickname:
		return
	nickname = cleaned
	_save_profile()
	if session_mode == SessionMode.LAN and has_active_peer():
		if is_host:
			if players.has(1):
				players[1]["name"] = nickname
				_sync_lobby_to_all()
		elif multiplayer.get_unique_id() > 0:
			rpc_id(1, "_server_update_nickname", nickname)


func consume_pending_toast() -> String:
	var msg := pending_toast_message
	pending_toast_message = ""
	return msg


func get_lan_discovery() -> LanDiscovery:
	return _lan_discovery


func has_active_peer() -> bool:
	return multiplayer != null and multiplayer.has_multiplayer_peer()


func configure_offline_bots(bot_count: int = 3) -> Dictionary:
	_teardown_network_peer()
	clear_players()
	session_mode = SessionMode.OFFLINE_BOTS
	is_host = true
	local_player_id = 1
	in_match = false
	room_code = ""
	_add_player(1, "You", false, true)
	var clamped_bots := clampi(bot_count, 0, 7)
	for i in range(clamped_bots):
		var bot_id := i + 2
		_add_player(bot_id, "Bot %d" % (i + 1), true, true)
	last_status_message = "Offline Bots ready (%d players)." % players.size()
	lobby_updated.emit()
	return {"ok": true, "mode": session_mode, "player_count": players.size(), "message": last_status_message}


func host_lan_room(room_name: String, port: int = 7777, max_players: int = 4) -> Error:
	_teardown_network_peer()
	clear_players()

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, maxi(7, max_players - 1))
	if err != OK:
		last_status_message = "Failed to host LAN room on port %d (err %d)." % [port, err]
		connection_failed.emit(last_status_message)
		return err

	_bind_multiplayer_signals()
	multiplayer.multiplayer_peer = peer

	session_mode = SessionMode.LAN
	is_host = true
	local_player_id = 1
	in_match = false
	var clean_room := room_name.strip_edges()
	if clean_room.is_empty():
		clean_room = "%s's Room" % nickname

	room_config = {
		"room_name": clean_room,
		"game_id": str(room_config.get("game_id", "bluff")),
		"rule_preset": int(room_config.get("rule_preset", 0)),
		"deck_count": clampi(int(room_config.get("deck_count", 1)), 1, 4),
		"fill_with_bots": bool(room_config.get("fill_with_bots", true)),
		"target_players": clampi(max_players, 2, _current_mode_max_players()),
		"port": port,
	}
	room_code = "%s:%d" % [LanDiscoveryScript.get_primary_local_ipv4(), port]
	_add_player(1, nickname, false, true, true)
	last_status_message = "Hosting LAN room '%s' on %s" % [clean_room, room_code]

	_update_lan_beacon()
	lobby_updated.emit()
	return OK


func join_lan_room(ip: String, port: int = 7777) -> Error:
	var clean_ip := ip.strip_edges()
	if clean_ip.is_empty():
		return ERR_INVALID_PARAMETER

	_teardown_network_peer()
	clear_players()

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_ip, port)
	if err != OK:
		last_status_message = "Failed to connect to %s:%d (err %d)." % [clean_ip, port, err]
		connection_failed.emit(last_status_message)
		return err

	_bind_multiplayer_signals()
	multiplayer.multiplayer_peer = peer

	session_mode = SessionMode.LAN
	is_host = false
	local_player_id = 0
	in_match = false
	room_code = "%s:%d" % [clean_ip, port]
	last_status_message = "Connecting to %s..." % room_code
	return OK


func prepare_online_room(code: String = "") -> Dictionary:
	_teardown_network_peer()
	clear_players()
	session_mode = SessionMode.ONLINE_ROOM
	is_host = code.is_empty()
	local_player_id = 1 if is_host else 2
	in_match = false
	room_code = code if not code.is_empty() else "HUB-0001"
	_add_player(local_player_id, nickname, false, is_host, true)
	last_status_message = "Online Room (%s) stub ready — relay matchmaking arrives in Phase 4." % room_code
	lobby_updated.emit()
	return {"ok": true, "mode": session_mode, "room_code": room_code, "message": last_status_message}


func _current_mode_max_players() -> int:
	return GameRegistryScript.get_mode_max_players(str(room_config.get("game_id", "bluff")), str(room_config.get("uno_mode", "uno_classic")))


func apply_hub_preferences(patch: Dictionary) -> void:
	for k in patch.keys():
		room_config[k] = patch[k]
	room_config["deck_count"] = clampi(int(room_config.get("deck_count", 1)), 1, 4)
	room_config["target_players"] = clampi(int(room_config.get("target_players", 4)), 2, _current_mode_max_players())


func update_room_config(patch: Dictionary) -> void:
	if not is_host or session_mode != SessionMode.LAN:
		return
	for k in patch.keys():
		room_config[k] = patch[k]
	room_config["deck_count"] = clampi(int(room_config.get("deck_count", 1)), 1, 4)
	room_config["target_players"] = clampi(int(room_config.get("target_players", 4)), 2, _current_mode_max_players())
	_sync_lobby_to_all()


func set_local_ready(is_ready: bool) -> void:
	if session_mode != SessionMode.LAN or not has_active_peer():
		return
	if is_host:
		if players.has(1):
			players[1]["ready"] = is_ready
			_sync_lobby_to_all()
	else:
		rpc_id(1, "_server_set_ready", is_ready)


func get_effective_participant_count() -> int:
	var human_count := players.size()
	var target := clampi(int(room_config.get("target_players", 4)), 2, _current_mode_max_players())
	if bool(room_config.get("fill_with_bots", true)):
		return maxi(human_count, target)
	return human_count


func request_start_match() -> Dictionary:
	if session_mode == SessionMode.LAN:
		if not is_host:
			return {"ok": false, "error": "Only the Host can start the match"}
		var total := get_effective_participant_count()
		if total < 2:
			return {"ok": false, "error": "Need at least 2 players (or enable Fill with Bots) to start"}

		var game_id := str(room_config.get("game_id", "bluff"))
		var serialized := room_config.duplicate(true)
		serialized["players"] = players.duplicate(true)
		serialized["player_count"] = total
		serialized["rng_seed"] = int(Time.get_ticks_usec() ^ randi())
		in_match = true
		if _lan_discovery != null:
			_lan_discovery.stop_broadcasting()
		rpc("client_load_game", game_id, serialized)
		return {"ok": true, "game_id": game_id, "player_count": total}

	return request_match_start(str(room_config.get("game_id", "bluff")), pending_match_config)


func request_match_start(game_id: String, match_config: Dictionary) -> Dictionary:
	pending_match_config = match_config.duplicate(true)
	var reg := get_node_or_null("/root/GameRegistry")
	var game_meta: Dictionary = reg.call("get_game", game_id) if reg != null else {}
	var entry_scene := str(game_meta.get("entry_scene", ""))
	var is_mode_supported := (session_mode == SessionMode.OFFLINE_BOTS or session_mode == SessionMode.LAN)
	var is_playable := bool(game_meta.get("is_playable_phase", game_id == "bluff")) and not entry_scene.is_empty()
	var can_start := is_playable and is_mode_supported

	var err_msg := ""
	if game_meta.is_empty() or entry_scene.is_empty():
		err_msg = "Game '%s' is not available." % game_id
	elif not is_mode_supported:
		err_msg = "Select Play Solo or LAN Room to start."
	elif not bool(game_meta.get("is_playable_phase", false)):
		err_msg = "%s is coming soon." % str(game_meta.get("title", game_id))

	var info := {
		"ok": can_start,
		"entry_scene": entry_scene,
		"error": err_msg,
		"game_id": game_id,
		"session_mode": session_mode,
		"players": players.duplicate(true),
		"match_config": pending_match_config.duplicate(true),
		"phase_ready": can_start,
	}
	if can_start:
		in_match = true
		match_started.emit(info)
	return info


func return_to_lobby() -> void:
	if session_mode != SessionMode.LAN or not is_host or not has_active_peer():
		return
	in_match = false
	_update_lan_beacon()
	rpc("client_return_to_lobby")
	_sync_lobby_to_all()


func leave_room(target_scene: String = "res://hub/scenes/HubMain.tscn") -> void:
	_teardown_network_peer()
	clear_players()
	in_match = false
	session_mode = SessionMode.OFFLINE_BOTS
	is_host = true
	local_player_id = 1
	configure_offline_bots(3)
	if auto_change_scene and get_tree() != null:
		get_tree().change_scene_to_file(target_scene)


func clear_players() -> void:
	var existing_ids := players.keys()
	for pid in existing_ids:
		players.erase(pid)
		player_left.emit(int(pid))


func get_session_mode_name(mode: SessionMode = session_mode) -> String:
	match mode:
		SessionMode.OFFLINE_BOTS:
			return "Offline Bots"
		SessionMode.LAN:
			return "LAN"
		SessionMode.ONLINE_ROOM:
			return "Online Room"
	return "Unknown"


func _add_player(pid: int, display_name: String, is_bot: bool, ready_val: bool = true, host_flag: bool = false) -> void:
	var info := {
		"id": pid,
		"name": display_name,
		"is_bot": is_bot,
		"ready": ready_val,
		"is_host": host_flag,
	}
	players[pid] = info
	player_joined.emit(pid, info)


func _bind_multiplayer_signals() -> void:
	if _bound_multiplayer == multiplayer:
		return
	if _bound_multiplayer != null:
		_unbind_multiplayer_signals(_bound_multiplayer)
	_bound_multiplayer = multiplayer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _unbind_multiplayer_signals(mp: MultiplayerAPI) -> void:
	if mp.peer_connected.is_connected(_on_peer_connected):
		mp.peer_connected.disconnect(_on_peer_connected)
	if mp.peer_disconnected.is_connected(_on_peer_disconnected):
		mp.peer_disconnected.disconnect(_on_peer_disconnected)
	if mp.connected_to_server.is_connected(_on_connected_to_server):
		mp.connected_to_server.disconnect(_on_connected_to_server)
	if mp.connection_failed.is_connected(_on_connection_failed):
		mp.connection_failed.disconnect(_on_connection_failed)
	if mp.server_disconnected.is_connected(_on_server_disconnected):
		mp.server_disconnected.disconnect(_on_server_disconnected)


func _teardown_network_peer() -> void:
	if _lan_discovery != null:
		_lan_discovery.stop_all()
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null


func _update_lan_beacon() -> void:
	if _lan_discovery == null or not is_host or session_mode != SessionMode.LAN or in_match:
		return
	_lan_discovery.start_broadcasting({
		"room_name": str(room_config.get("room_name", "Pocket Room")),
		"host_name": nickname,
		"game_id": str(room_config.get("game_id", "bluff")),
		"players": players.size(),
		"max_players": int(room_config.get("target_players", 4)),
		"port": int(room_config.get("port", 7777)),
	})


func _sync_lobby_to_all() -> void:
	if not is_host or session_mode != SessionMode.LAN or not has_active_peer():
		return
	_update_lan_beacon()
	rpc("_client_sync_lobby", players.duplicate(true), room_config.duplicate(true))


func _on_peer_connected(peer_id: int) -> void:
	if not is_host:
		return
	if in_match:
		# Reject late mid-match joiners cleanly.
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return
	if not players.has(peer_id):
		_add_player(peer_id, "Player_%d" % peer_id, false, false, false)
	_sync_lobby_to_all()


func _on_peer_disconnected(peer_id: int) -> void:
	if not is_host:
		return
	var removed: Dictionary = (players.get(peer_id, {}) as Dictionary).duplicate(true)
	if players.has(peer_id):
		players.erase(peer_id)
		player_left.emit(peer_id)
	if in_match:
		peer_disconnected_in_match.emit(peer_id, removed)
		rpc("_client_notify_peer_left_match", peer_id, removed)
	else:
		_sync_lobby_to_all()


func _on_connected_to_server() -> void:
	local_player_id = multiplayer.get_unique_id()
	last_status_message = "Connected to %s as peer %d" % [room_code, local_player_id]
	rpc_id(1, "_server_register_client", nickname)


func _on_connection_failed() -> void:
	_teardown_network_peer()
	last_status_message = "Connection to %s failed." % room_code
	connection_failed.emit(last_status_message)


func _on_server_disconnected() -> void:
	_teardown_network_peer()
	clear_players()
	in_match = false
	session_mode = SessionMode.OFFLINE_BOTS
	is_host = true
	local_player_id = 1
	pending_toast_message = "Host closed the room"
	last_status_message = pending_toast_message
	room_closed.emit(pending_toast_message)
	if auto_change_scene and get_tree() != null:
		get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")


@rpc("any_peer", "reliable")
func _server_register_client(client_name: String) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1:
		return
	var clean_name := client_name.strip_edges().substr(0, 20)
	if clean_name.is_empty():
		clean_name = "Player_%d" % sender_id
	if players.has(sender_id):
		players[sender_id]["name"] = clean_name
	else:
		_add_player(sender_id, clean_name, false, false, false)
	_sync_lobby_to_all()


@rpc("any_peer", "reliable")
func _server_update_nickname(new_name: String) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if players.has(sender_id):
		var clean_name := new_name.strip_edges().substr(0, 20)
		if not clean_name.is_empty():
			players[sender_id]["name"] = clean_name
			_sync_lobby_to_all()


@rpc("any_peer", "reliable")
func _server_set_ready(is_ready: bool) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if players.has(sender_id):
		players[sender_id]["ready"] = is_ready
		_sync_lobby_to_all()


@rpc("authority", "call_local", "reliable")
func _client_sync_lobby(synced_players: Dictionary, synced_config: Dictionary) -> void:
	players = synced_players.duplicate(true)
	room_config = synced_config.duplicate(true)
	lobby_updated.emit()


@rpc("authority", "call_local", "reliable")
func _client_notify_peer_left_match(peer_id: int, removed_info: Dictionary) -> void:
	if not is_host:
		if players.has(peer_id):
			players.erase(peer_id)
			player_left.emit(peer_id)
		peer_disconnected_in_match.emit(peer_id, removed_info)


@rpc("authority", "call_local", "reliable")
func client_load_game(game_id: String, serialized_config: Dictionary) -> void:
	in_match = true
	pending_match_config = serialized_config.duplicate(true)
	pending_match_config["game_id"] = game_id
	var info := {
		"game_id": game_id,
		"session_mode": session_mode,
		"players": players.duplicate(true),
		"match_config": pending_match_config.duplicate(true),
		"phase_ready": true,
	}
	match_started.emit(info)
	game_transition_requested.emit(game_id, pending_match_config)

	if auto_change_scene and get_tree() != null:
		var reg := get_node_or_null("/root/GameRegistry")
		if reg != null:
			var meta: Dictionary = reg.call("get_game", game_id)
			var entry_scene := str(meta.get("entry_scene", ""))
			if not entry_scene.is_empty():
				get_tree().change_scene_to_file(entry_scene)


@rpc("authority", "call_local", "reliable")
func client_return_to_lobby() -> void:
	in_match = false
	return_to_lobby_requested.emit()
	if auto_change_scene and get_tree() != null:
		get_tree().change_scene_to_file("res://hub/scenes/RoomLobby.tscn")
