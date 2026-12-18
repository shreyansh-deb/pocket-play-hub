extends SceneTree
## Headless integration test spinning up real Host + 2 Clients over 127.0.0.1 ENetMultiplayerPeer
## using isolated SceneMultiplayer branch roots.

const NetworkManagerScript := preload("res://hub/autoload/NetworkManager.gd")
const BluffControllerScript := preload("res://games/bluff/BluffMatchController.gd")
const LanDiscoveryScript := preload("res://hub/network/LanDiscovery.gd")

const TEST_PORT := 17877
const TIMEOUT_SEC := 15.0

var _passed: int = 0
var _failed: int = 0

var _net_host: Node
var _net_c2: Node
var _net_c3: Node
var _ctrl_host: BluffMatchController
var _ctrl_c2: BluffMatchController
var _ctrl_c3: BluffMatchController

var _phase: int = 0
var _elapsed: float = 0.0
var _initialized: bool = false
var _c2_id: int = 0
var _c3_id: int = 0
var _second_pid: int = 0
var _third_pid: int = 0
var _truth_rank: int = 1
var _spoof_wait_frames: int = 0
var _turn_before_bot: int = 0
var _bot_turn_seen: bool = false
var _human_step_cooldown: float = 0.0
var _c2_returned_to_lobby: bool = false
var _host_returned_to_lobby: bool = false
var _c2_saw_disconnect_banner: bool = false


func _process(delta: float) -> bool:
	if not _initialized:
		_initialized = true
		_setup_test_branches()
		return false

	_elapsed += delta
	if _elapsed > TIMEOUT_SEC:
		_assert(false, "LAN multiplayer test timed out in phase %d" % _phase)
		_finish_and_quit()
		return true

	match _phase:
		1:
			_tick_phase_1_lobby_sync()
		2:
			_tick_phase_2_wait_hands()
		29:
			_tick_phase_29_verify_spoof_rejected()
		30:
			_tick_phase_30_wait_second_play()
		31:
			_tick_phase_31_wait_bluff_reveal_start()
		3:
			_tick_phase_3_wait_reveal_and_disconnect()
		40:
			_tick_phase_40_wait_bot_takeover()
		41:
			_tick_phase_41_wait_bot_turn(delta)
		5:
			_tick_phase_5_wait_return_to_lobby()

	return false


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("ASSERT FAILED: %s" % msg)
		print("FAIL: ", msg)


func _setup_test_branches() -> void:
	print("-- Test: LanDiscovery packet parse & expiry --")
	var disc := LanDiscoveryScript.new()
	root.add_child(disc)
	var sample_bytes := JSON.stringify({
		"app": "pocket_play_hub",
		"room_name": "ProbeRoom",
		"host_name": "Host",
		"game_id": "bluff",
		"players": 2,
		"max_players": 4,
		"port": TEST_PORT,
	}).to_utf8_buffer()
	_assert(disc._ingest_packet(sample_bytes, "192.168.1.44"), "LanDiscovery parses valid beacon")
	_assert(disc.get_rooms().size() == 1, "LanDiscovery stores discovered room")
	disc.queue_free()

	print("-- Phase 1: Spin up Host + 2 ENet Clients on 127.0.0.1:%d --" % TEST_PORT)
	var hb := _create_branch("HostBranch", "HostPlayer")
	_net_host = hb["net"]
	_ctrl_host = hb["ctrl"]

	var c2b := _create_branch("Client2Branch", "ClientTwo")
	_net_c2 = c2b["net"]
	_ctrl_c2 = c2b["ctrl"]

	var c3b := _create_branch("Client3Branch", "ClientThree")
	_net_c3 = c3b["net"]
	_ctrl_c3 = c3b["ctrl"]

	_net_host.game_transition_requested.connect(func(_gid: String, cfg: Dictionary) -> void:
		_ctrl_host.start_lan_match(cfg)
	)
	_net_c2.game_transition_requested.connect(func(_gid: String, cfg: Dictionary) -> void:
		_ctrl_c2.start_lan_match(cfg)
	)
	_net_c3.game_transition_requested.connect(func(_gid: String, cfg: Dictionary) -> void:
		_ctrl_c3.start_lan_match(cfg)
	)
	_net_host.return_to_lobby_requested.connect(func() -> void:
		_host_returned_to_lobby = true
	)
	_net_c2.return_to_lobby_requested.connect(func() -> void:
		_c2_returned_to_lobby = true
	)
	_ctrl_c2.state_changed.connect(func() -> void:
		if _ctrl_c2.last_event_text.contains("disconnected — Bot took over"):
			_c2_saw_disconnect_banner = true
	)

	var host_err: int = _net_host.host_lan_room("LoopbackRoom", TEST_PORT, 3)
	_assert(host_err == OK, "Host ENet server started on 127.0.0.1:%d" % TEST_PORT)
	_net_host.update_room_config({
		"game_id": "bluff",
		"rule_preset": 0,
		"deck_count": 1,
		"fill_with_bots": false,
		"target_players": 3,
	})

	_assert(_net_c2.join_lan_room("127.0.0.1", TEST_PORT) == OK, "Client 2 initiated ENet connect")
	_assert(_net_c3.join_lan_room("127.0.0.1", TEST_PORT) == OK, "Client 3 initiated ENet connect")
	_phase = 1


func _create_branch(branch_name: String, nick: String) -> Dictionary:
	var branch := Node.new()
	branch.name = branch_name
	root.add_child(branch)

	var mp := SceneMultiplayer.new()
	mp.root_path = branch.get_path()
	set_multiplayer(mp, branch.get_path())

	var net := NetworkManagerScript.new()
	net.name = "NetworkManager"
	net.auto_change_scene = false
	branch.add_child(net)
	net.nickname = nick

	var ctrl := BluffControllerScript.new()
	ctrl.name = "BluffMatchController"
	ctrl.set_network_manager(net)
	branch.add_child(ctrl)

	return {"branch": branch, "mp": mp, "net": net, "ctrl": ctrl}


func _tick_phase_1_lobby_sync() -> void:
	if _net_host.players.size() != 3 or _net_c2.players.size() != 3 or _net_c3.players.size() != 3:
		return
	var c2_id: int = _net_c2.local_player_id
	var c3_id: int = _net_c3.local_player_id
	if c2_id <= 1 or c3_id <= 1:
		return
	if str(_net_c2.players.get(c3_id, {}).get("name", "")) != "ClientThree":
		return
	if str(_net_c3.players.get(c2_id, {}).get("name", "")) != "ClientTwo":
		return

	_c2_id = c2_id
	_c3_id = c3_id
	_assert(_c2_id != _c3_id, "Distinct remote ENet peer IDs assigned")
	_assert(str(_net_c2.room_config.get("room_name", "")) == "LoopbackRoom", "Client 2 synced room_config")
	_assert(str(_net_c3.room_config.get("room_name", "")) == "LoopbackRoom", "Client 3 synced room_config")
	_assert(str(_net_c2.players[_c3_id]["name"]) == "ClientThree", "Client 2 sees Client 3 nickname")

	print("-- Phase 2: Start match & verify private hand isolation --")
	var start_res: Dictionary = _net_host.request_start_match()
	_assert(start_res.get("ok", false), "Host request_start_match succeeded")
	_phase = 2


func _tick_phase_2_wait_hands() -> void:
	var h1 := _ctrl_host.get_human_hand()
	var h2 := _ctrl_c2.get_human_hand()
	var h3 := _ctrl_c3.get_human_hand()
	var p2 := _ctrl_c2.get_public_state()
	var p3 := _ctrl_c3.get_public_state()

	if h1.is_empty() or h2.is_empty() or h3.is_empty() or p2.is_empty() or p3.is_empty():
		return

	_assert(h1.size() + h2.size() + h3.size() == 52, "52 cards dealt across Host + 2 Clients")
	var unique_ids: Dictionary = {}
	for hand in [h1, h2, h3]:
		for c in hand:
			unique_ids[int(c["instance_id"])] = true
	_assert(unique_ids.size() == 52, "Zero overlap between Host, Client 2, and Client 3 private hands")
	_assert(not p2.has("hands") and not p3.has("hands"), "Public state never leaks hands dict")

	print("-- Phase 3: RPC Play, spoof rejection, and RPC Call Bluff --")
	_assert(int(p2["current_player_id"]) == 1, "Host (peer 1) leads first")

	var h1_card := h1[0]
	_truth_rank = int(h1_card["rank"])
	_assert(_ctrl_host.request_play(1, [int(h1_card["instance_id"])], _truth_rank).get("ok", false), "Host plays lead card")

	var pub_after_h1 := _ctrl_host.get_public_state()
	_second_pid = int(pub_after_h1["current_player_id"])
	var order: Array = pub_after_h1["player_order"]
	_third_pid = int(order[(order.find(_second_pid) + 1) % order.size()])

	# Test out-of-turn spoof rejection from third player first
	var third_ctrl := _ctrl_c3 if _third_pid == _c3_id else _ctrl_c2
	var third_first_card := int(_ctrl_host.engine.get_player_hand(_third_pid)[0]["instance_id"])
	third_ctrl.request_play(_third_pid, [third_first_card], _truth_rank)
	_spoof_wait_frames = 0
	_phase = 29


func _tick_phase_29_verify_spoof_rejected() -> void:
	_spoof_wait_frames += 1
	if _spoof_wait_frames < 8:
		return

	_assert(_ctrl_host.engine.turn_number == 1, "Out-of-turn spoof RPC ignored; turn_number stayed 1")
	_assert(_ctrl_host.engine.get_current_player_id() == _second_pid, "Turn still belongs to second client")

	var second_ctrl := _ctrl_c2 if _second_pid == _c2_id else _ctrl_c3
	var second_hand := second_ctrl.get_human_hand()
	var liar_card := second_hand[0]
	for c in second_hand:
		if int(c["rank"]) != _truth_rank:
			liar_card = c
			break
	_assert(int(liar_card["rank"]) != _truth_rank, "Second client holds a non-matching card to bluff")
	second_ctrl.request_play(_second_pid, [int(liar_card["instance_id"])], _truth_rank)
	_phase = 30


func _tick_phase_30_wait_second_play() -> void:
	var pub := _ctrl_host.get_public_state()
	var lp: Dictionary = pub.get("last_play", {})
	if not lp.is_empty() and int(lp.get("player_id", -1)) == _second_pid:
		var third_ctrl := _ctrl_c3 if _third_pid == _c3_id else _ctrl_c2
		third_ctrl.request_call_bluff(_third_pid)
		_phase = 31


func _tick_phase_31_wait_bluff_reveal_start() -> void:
	var pub := _ctrl_host.get_public_state()
	if _ctrl_host.is_bluff_reveal_active() and int(pub.get("center_pile_count", 1)) == 0:
		_assert(_ctrl_host.last_bluff_result.get("was_bluff", false), "Host resolved Bluff as was_bluff=true")
		_assert(int(_ctrl_host.last_bluff_result.get("loser_id", -1)) == _second_pid, "Bluffing client picked up pile")
		_phase = 3


func _tick_phase_3_wait_reveal_and_disconnect() -> void:
	if _ctrl_host.is_bluff_reveal_active():
		return

	_assert(_ctrl_host.get_public_state()["center_pile_count"] == 0, "Center pile cleared after Bluff resolution")
	_assert(_ctrl_c2.get_public_state()["center_pile_count"] == 0, "Client 2 synced pile=0 after Bluff")
	_assert(_ctrl_c3.get_public_state()["center_pile_count"] == 0, "Client 3 synced pile=0 after Bluff")
	_assert(_ctrl_host.get_public_state()["current_player_id"] == _third_pid, "Caller leads after catching Bluff")

	print("-- Phase 4: Disconnect Client 3 mid-match -> CAUTIOUS bot takeover --")
	_turn_before_bot = _ctrl_host.engine.turn_number
	var c3_mp := _net_c3.multiplayer
	c3_mp.multiplayer_peer.close()
	c3_mp.multiplayer_peer = null
	_phase = 40


func _tick_phase_40_wait_bot_takeover() -> void:
	var p3_info: Dictionary = _ctrl_host.player_profiles.get(_c3_id, {})
	if bool(p3_info.get("is_bot", false)) and _c2_saw_disconnect_banner:
		_assert(int(p3_info.get("personality", -1)) == 0, "Disconnected client swapped to CAUTIOUS bot")
		_assert(_c2_saw_disconnect_banner, "Remaining Client 2 received bot takeover banner")
		_bot_turn_seen = false
		_human_step_cooldown = 0.0
		_phase = 41


func _tick_phase_41_wait_bot_turn(delta: float) -> void:
	if _ctrl_host.is_bluff_reveal_active():
		if _bot_turn_seen:
			_assert(true, "Disconnected seat bot triggered bluff reveal cleanly")
			print("-- Phase 5: Return to Lobby keeps remaining peers connected --")
			_net_host.return_to_lobby()
			_phase = 5
		return

	var curr := _ctrl_host.engine.get_current_player_id()
	if curr == _c3_id:
		if not _bot_turn_seen:
			_bot_turn_seen = true
			_turn_before_bot = _ctrl_host.engine.turn_number
		return

	if _bot_turn_seen and _ctrl_host.engine.turn_number > _turn_before_bot:
		_assert(true, "Disconnected seat bot acted cleanly without deadlock")
		print("-- Phase 5: Return to Lobby keeps remaining peers connected --")
		_net_host.return_to_lobby()
		_phase = 5
		return

	_human_step_cooldown -= delta
	if _human_step_cooldown > 0.0:
		return

	# Advance human turn(s) so execution reaches the disconnected bot seat (_c3_id).
	if curr == 1:
		if _ctrl_host.can_player_pass(1):
			_ctrl_host.request_pass(1)
		else:
			var h1 := _ctrl_host.get_human_hand()
			var r := _ctrl_host.engine.current_declared_rank
			if r == 0:
				r = int(h1[0]["rank"])
			_ctrl_host.request_play(1, [int(h1[0]["instance_id"])], r)
		_human_step_cooldown = 0.25
	elif curr == _c2_id:
		if _ctrl_c2.can_player_pass(_c2_id):
			_ctrl_c2.request_pass(_c2_id)
		else:
			var h2 := _ctrl_c2.get_human_hand()
			var r2 := int(_ctrl_c2.get_public_state().get("current_declared_rank", 0))
			if r2 == 0 and not h2.is_empty():
				r2 = int(h2[0]["rank"])
			if not h2.is_empty():
				_ctrl_c2.request_play(_c2_id, [int(h2[0]["instance_id"])], r2)
		_human_step_cooldown = 0.25


func _tick_phase_5_wait_return_to_lobby() -> void:
	if _host_returned_to_lobby and _c2_returned_to_lobby:
		_assert(not _net_host.in_match and not _net_c2.in_match, "Both Host and Client 2 left match back to lobby")
		_assert(_net_c2.has_active_peer(), "Client 2 ENet connection stayed alive across Return to Lobby")
		_assert(_net_host.players.has(_c2_id), "Host still tracks Client 2 in RoomLobby")
		_finish_and_quit()


func _finish_and_quit() -> void:
	if _net_host != null:
		_net_host._teardown_network_peer()
	if _net_c2 != null:
		_net_c2._teardown_network_peer()
	if _net_c3 != null:
		_net_c3._teardown_network_peer()
	print("[LAN TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
