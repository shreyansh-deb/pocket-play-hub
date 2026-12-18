extends Node
## Transport-agnostic session interface stub for Offline Bots, LAN ENet, and Online Rooms.
## Phase 3 swaps in ENetMultiplayerPeer / relay room discovery without changing Hub or Game rules.

enum SessionMode { OFFLINE_BOTS, LAN, ONLINE_ROOM }

signal player_joined(player_id: int, player_info: Dictionary)
signal player_left(player_id: int)
signal match_started(session_info: Dictionary)

var session_mode: SessionMode = SessionMode.OFFLINE_BOTS
var players: Dictionary = {}
var local_player_id: int = 1
var is_host: bool = true
var room_code: String = ""
var last_status_message: String = ""
var pending_match_config: Dictionary = {}


func _ready() -> void:
	configure_offline_bots(3)


func configure_offline_bots(bot_count: int = 3) -> Dictionary:
	clear_players()
	session_mode = SessionMode.OFFLINE_BOTS
	is_host = true
	local_player_id = 1
	room_code = ""
	_add_player(1, "You", false)
	var clamped_bots := clampi(bot_count, 1, 7)
	for i in range(clamped_bots):
		var bot_id := i + 2
		_add_player(bot_id, "Bot %d" % (i + 1), true)
	last_status_message = "Offline Bots ready (%d players). Gameplay table unlocks in Phase 2." % players.size()
	return {"ok": true, "mode": session_mode, "player_count": players.size(), "message": last_status_message}


func host_lan_session(port: int = 7777) -> Dictionary:
	clear_players()
	session_mode = SessionMode.LAN
	is_host = true
	local_player_id = 1
	room_code = "LAN:%d" % port
	_add_player(1, "Host", false)
	last_status_message = "LAN transport stub ready on port %d — ENet + UDP discovery arrives in Phase 3." % port
	return {"ok": true, "mode": session_mode, "port": port, "message": last_status_message}


func join_lan_session(host_ip: String, port: int = 7777) -> Dictionary:
	clear_players()
	session_mode = SessionMode.LAN
	is_host = false
	local_player_id = 2
	room_code = "%s:%d" % [host_ip, port]
	_add_player(local_player_id, "Player", false)
	last_status_message = "LAN join stub targeting %s:%d — ENet client sync arrives in Phase 3." % [host_ip, port]
	return {"ok": true, "mode": session_mode, "message": last_status_message}


func prepare_online_room(code: String = "") -> Dictionary:
	clear_players()
	session_mode = SessionMode.ONLINE_ROOM
	is_host = code.is_empty()
	local_player_id = 1 if is_host else 2
	room_code = code if not code.is_empty() else "HUB-0001"
	_add_player(local_player_id, "Host" if is_host else "Guest", false)
	last_status_message = "Online Room (%s) stub ready — relay matchmaking arrives in Phase 3." % room_code
	return {"ok": true, "mode": session_mode, "room_code": room_code, "message": last_status_message}


func request_match_start(game_id: String, match_config: Dictionary) -> Dictionary:
	pending_match_config = match_config.duplicate(true)
	var info := {
		"game_id": game_id,
		"session_mode": session_mode,
		"players": players.duplicate(true),
		"match_config": pending_match_config.duplicate(true),
		"phase_ready": game_id == "bluff" and session_mode == SessionMode.OFFLINE_BOTS,
	}
	match_started.emit(info)
	return info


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


func _add_player(pid: int, display_name: String, is_bot: bool) -> void:
	var info := {
		"id": pid,
		"name": display_name,
		"is_bot": is_bot,
		"ready": true,
	}
	players[pid] = info
	player_joined.emit(pid, info)
