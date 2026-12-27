class_name BluffMatchController
extends Node
## Network-ready match controller sitting between BluffEngine and BluffTable UI.
## Supports both OFFLINE_BOTS and host-authoritative LAN ENet multiplayer over the exact same signals.

signal state_changed
signal play_announced(player_id: int, count: int, declared_rank: int)
signal player_passed(player_id: int)
signal bluff_resolved(result_dict: Dictionary)
signal pile_cleared
signal match_won(winner_id: int, stats_dict: Dictionary)

enum MatchPhase {
	IDLE,
	AWAITING_TURN,
	BLUFF_REVEAL,
	FINISHED,
}

const ROUTINE_PACE_MIN_SEC := 0.90
const ROUTINE_PACE_MAX_SEC := 1.20
const DELIBERATE_PACE_MIN_SEC := 0.90
const DELIBERATE_PACE_MAX_SEC := 1.20
const PACE_JITTER_SEC := 0.05
const BOT_POST_ACTION_PAUSE_SEC := 0.75
const BOT_REACTION_MIN_SEC := 1.20
const BOT_REACTION_MAX_SEC := 1.35
const BLUFF_CHALLENGE_GRACE_SEC := 2.80
const BLUFF_REVEAL_SEC := 1.80
const PENDING_WIN_HUMAN_WINDOW_SEC := 4.50
const BOT_CHALLENGE_HESITATION_MIN_SEC := 0.40
const BOT_CHALLENGE_HESITATION_MAX_SEC := 0.90
const BOT_DISPLAY_NAMES := ["Nova", "Raze", "Koi", "Vex", "Juno", "Zed", "Mira"]

var engine: BluffEngine = BluffEngine.new()
var config: BluffConfig
var human_player_id: int = 1
var local_player_id: int = 1
var is_lan_mode: bool = false
var is_host_authority: bool = true
var network_manager: Node = null

var player_profiles: Dictionary = {}
var player_statuses: Dictionary = {}
var bot_memories: Dictionary = {}
var last_bluff_result: Dictionary = {}
var last_event_text: String = ""

var _phase: MatchPhase = MatchPhase.IDLE
var _match_epoch: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _turn_timer: Timer
var _reveal_timer: Timer
var _pending_win_timer: Timer
var _grace_timer: Timer
var _readability_timer: Timer

var _stats: Dictionary = {}
var _last_play_secret_bluff: bool = false
var _just_had_play: bool = false
var _public_turn_log: Array[Dictionary] = []
var _last_play_was_free_lead: bool = true
var _pending_challengers: Array[int] = []
var _cached_public_state: Dictionary = {}
var _cached_private_hand: Array[Dictionary] = []
var _client_pending_timer_sec: float = 0.0
var _grace_active: bool = false
var _grace_total_sec: float = 0.0
var _post_action_pause_active: bool = false
var _thinking_pid: int = -1
var _client_grace_remaining: float = 0.0
var _client_grace_total: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_turn_timer = Timer.new()
	_turn_timer.one_shot = true
	_turn_timer.timeout.connect(_on_turn_timer_timeout)
	add_child(_turn_timer)

	_reveal_timer = Timer.new()
	_reveal_timer.one_shot = true
	_reveal_timer.timeout.connect(_on_reveal_timer_timeout)
	add_child(_reveal_timer)

	_pending_win_timer = Timer.new()
	_pending_win_timer.one_shot = true
	_pending_win_timer.timeout.connect(_on_pending_win_timer_timeout)
	add_child(_pending_win_timer)

	_grace_timer = Timer.new()
	_grace_timer.one_shot = true
	_grace_timer.timeout.connect(_on_grace_timer_timeout)
	add_child(_grace_timer)

	_readability_timer = Timer.new()
	_readability_timer.one_shot = true
	_readability_timer.timeout.connect(_on_readability_timer_timeout)
	add_child(_readability_timer)


func _process(delta: float) -> void:
	if is_lan_mode and not is_host_authority:
		if _client_pending_timer_sec > 0.0:
			_client_pending_timer_sec = maxf(0.0, _client_pending_timer_sec - delta)
		if _client_grace_remaining > 0.0:
			_client_grace_remaining = maxf(0.0, _client_grace_remaining - delta)


func set_network_manager(net: Node) -> void:
	network_manager = net


func _get_net() -> Node:
	if network_manager != null:
		return network_manager
	return get_node_or_null("/root/NetworkManager")


func start_offline_match(p_config: BluffConfig, total_players: int = 4, rng_seed: int = 0) -> Dictionary:
	_stop_all_timers()
	_match_epoch += 1
	is_lan_mode = false
	is_host_authority = true
	local_player_id = 1
	human_player_id = 1

	config = p_config if p_config != null else BluffConfig.create_indian_free_rank(1)
	var count := clampi(total_players, 2, 6)
	var player_ids: Array[int] = []
	player_profiles.clear()
	player_statuses.clear()
	last_bluff_result.clear()
	_cached_public_state.clear()
	_cached_private_hand.clear()

	player_ids.append(1)
	player_profiles[1] = {
		"id": 1,
		"name": "You",
		"is_bot": false,
		"personality": -1,
		"personality_label": "Human",
	}
	player_statuses[1] = "Ready"

	var personalities := [
		BluffBotAI.Personality.CAUTIOUS,
		BluffBotAI.Personality.AGGRESSIVE,
		BluffBotAI.Personality.UNPREDICTABLE,
	]
	for i in range(1, count):
		var bot_id := i + 1
		var p_idx: int = personalities[(i - 1) % personalities.size()]
		player_ids.append(bot_id)
		player_profiles[bot_id] = {
			"id": bot_id,
			"name": BOT_DISPLAY_NAMES[(i - 1) % BOT_DISPLAY_NAMES.size()],
			"is_bot": true,
			"personality": p_idx,
			"personality_label": BluffBotAI.personality_label(p_idx),
		}
		player_statuses[bot_id] = "Ready"

	var actual_seed := rng_seed if rng_seed != 0 else int(Time.get_ticks_usec() ^ _rng.randi())
	var setup_res := engine.setup_match(player_ids, config, actual_seed)
	if not setup_res.get("ok", false):
		_phase = MatchPhase.IDLE
		return setup_res

	_reset_match_stats()
	_init_bot_memories()
	_phase = MatchPhase.AWAITING_TURN
	var decks_n := config.sanitized_deck_count()
	var deck_phrase := "1 deck" if decks_n == 1 else "%d decks" % decks_n
	last_event_text = "Match started (%d players, %s) — Your lead!" % [count, deck_phrase]

	state_changed.emit()
	_schedule_if_needed()
	return setup_res


func start_lan_match(serialized_config: Dictionary) -> Dictionary:
	_stop_all_timers()
	_match_epoch += 1
	is_lan_mode = true

	var net := _get_net()
	is_host_authority = true if net == null else bool(net.get("is_host"))
	local_player_id = 1 if net == null else int(net.get("local_player_id"))
	human_player_id = local_player_id

	if net != null and net.has_signal("peer_disconnected_in_match"):
		var cb := Callable(self, "_on_peer_disconnected_in_match")
		if not net.is_connected("peer_disconnected_in_match", cb):
			net.connect("peer_disconnected_in_match", cb)

	var preset := int(serialized_config.get("rule_preset", BluffConfig.RulePreset.INDIAN_FREE_RANK))
	var decks := clampi(int(serialized_config.get("deck_count", 1)), 1, 4)
	match preset:
		BluffConfig.RulePreset.SEQUENTIAL_A_TO_K:
			config = BluffConfig.create_sequential_a_to_k(decks)
		BluffConfig.RulePreset.CUSTOM:
			config = BluffConfig.create_custom(
				decks,
				int(serialized_config.get("custom_caller_mode", BluffConfig.BluffCallerMode.ANYONE)),
				bool(serialized_config.get("custom_allow_pass", true)),
				int(serialized_config.get("custom_max_cards", 4)),
				bool(serialized_config.get("custom_sequential", false))
			)
		_:
			config = BluffConfig.create_indian_free_rank(decks)

	player_profiles.clear()
	player_statuses.clear()
	last_bluff_result.clear()
	_cached_public_state.clear()
	_cached_private_hand.clear()

	var human_players: Dictionary = serialized_config.get("players", {})
	var peer_ids: Array = human_players.keys()
	peer_ids.sort()

	var ordered_ids: Array[int] = []
	for pid_var in peer_ids:
		var pid := int(pid_var)
		var info: Dictionary = human_players[pid_var]
		ordered_ids.append(pid)
		player_profiles[pid] = {
			"id": pid,
			"name": str(info.get("name", "Player %d" % pid)),
			"is_bot": bool(info.get("is_bot", false)),
			"personality": -1,
			"personality_label": "Host" if pid == 1 else "Player",
		}
		player_statuses[pid] = "Ready"

	var target_players := clampi(int(serialized_config.get("target_players", ordered_ids.size())), 2, 6)
	var fill_with_bots := bool(serialized_config.get("fill_with_bots", true))
	var personalities := [
		BluffBotAI.Personality.CAUTIOUS,
		BluffBotAI.Personality.AGGRESSIVE,
		BluffBotAI.Personality.UNPREDICTABLE,
	]
	if fill_with_bots:
		var bot_num := 1
		while ordered_ids.size() < target_players:
			var bot_id := -bot_num
			var p_idx: int = personalities[(bot_num - 1) % personalities.size()]
			ordered_ids.append(bot_id)
			player_profiles[bot_id] = {
				"id": bot_id,
				"name": BOT_DISPLAY_NAMES[(bot_num - 1) % BOT_DISPLAY_NAMES.size()],
				"is_bot": true,
				"personality": p_idx,
				"personality_label": BluffBotAI.personality_label(p_idx),
			}
			player_statuses[bot_id] = "Ready"
			bot_num += 1

	_reset_match_stats()

	if is_host_authority:
		var actual_seed := int(serialized_config.get("rng_seed", 0))
		if actual_seed == 0:
			actual_seed = int(Time.get_ticks_usec() ^ _rng.randi())
		var setup_res := engine.setup_match(ordered_ids, config, actual_seed)
		if not setup_res.get("ok", false):
			_phase = MatchPhase.IDLE
			return setup_res

		_phase = MatchPhase.AWAITING_TURN
		_init_bot_memories()
		var decks_n := config.sanitized_deck_count()
		var deck_phrase := "1 deck" if decks_n == 1 else "%d decks" % decks_n
		last_event_text = "LAN Match started (%d players, %s) — %s leads!" % [
			ordered_ids.size(),
			deck_phrase,
			get_player_name(engine.get_current_player_id()),
		]
		_broadcast_all_hands()
		_broadcast_public_state({"type": "start"})
		state_changed.emit()
		_schedule_if_needed()
		return setup_res

	_phase = MatchPhase.AWAITING_TURN
	last_event_text = "Synced with Host — waiting for initial deal..."
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		rpc_id(1, "server_client_ready")
	state_changed.emit()
	return {"ok": true, "mode": "lan_client"}


func request_play(player_id: int, instance_ids: Array[int], declared_rank: int) -> Dictionary:
	if is_lan_mode and not is_host_authority:
		if _phase != MatchPhase.AWAITING_TURN:
			return {"ok": false, "error": "Match is not awaiting a turn"}
		rpc_id(1, "server_request_play", instance_ids, declared_rank)
		return {"ok": true, "pending": true}
	return _execute_play(player_id, instance_ids, declared_rank)


func request_pass(player_id: int) -> Dictionary:
	if is_lan_mode and not is_host_authority:
		if _phase != MatchPhase.AWAITING_TURN:
			return {"ok": false, "error": "Match is not awaiting a turn"}
		rpc_id(1, "server_request_pass")
		return {"ok": true, "pending": true}
	return _execute_pass(player_id)


func request_call_bluff(caller_id: int) -> Dictionary:
	if is_lan_mode and not is_host_authority:
		if _phase != MatchPhase.AWAITING_TURN:
			return {"ok": false, "error": "Cannot call bluff right now"}
		rpc_id(1, "server_request_call_bluff")
		return {"ok": true, "pending": true}
	return _execute_call_bluff(caller_id)


func request_skip_grace_window(player_id: int = -1) -> void:
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_skip_grace")
		_client_grace_remaining = 0.0
		state_changed.emit()
		return
	var caller := player_id if player_id != -1 else local_player_id
	_execute_skip_grace(caller)


@rpc("any_peer", "reliable")
func server_client_ready() -> void:
	if not is_lan_mode or not is_host_authority or _phase == MatchPhase.IDLE:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1:
		return
	if engine.player_order.has(sender_id):
		rpc_id(sender_id, "client_receive_private_hand", engine.get_player_hand(sender_id))
	var event_payload := {
		"type": "sync",
		"phase": _phase,
		"last_event_text": last_event_text,
		"player_statuses": player_statuses.duplicate(true),
		"player_profiles": player_profiles.duplicate(true),
		"stats": get_match_stats(),
		"last_bluff_result": last_bluff_result.duplicate(true),
	}
	rpc_id(sender_id, "client_receive_public_state", engine.get_public_state(), event_payload)


@rpc("any_peer", "reliable")
func server_request_play(instance_ids: Array, declared_rank: int) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not engine.player_order.has(sender_id):
		return
	var typed_ids: Array[int] = []
	for cid in instance_ids:
		typed_ids.append(int(cid))
	_execute_play(sender_id, typed_ids, declared_rank)


@rpc("any_peer", "reliable")
func server_request_pass() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not engine.player_order.has(sender_id):
		return
	_execute_pass(sender_id)


@rpc("any_peer", "reliable")
func server_request_call_bluff() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not engine.player_order.has(sender_id):
		return
	_execute_call_bluff(sender_id)


@rpc("any_peer", "reliable")
func server_request_skip_grace() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not engine.player_order.has(sender_id):
		return
	_execute_skip_grace(sender_id)


@rpc("authority", "call_remote", "reliable")
func client_receive_private_hand(hand_cards: Array) -> void:
	if is_host_authority:
		return
	var typed_hand: Array[Dictionary] = []
	for item in hand_cards:
		if item is Dictionary:
			typed_hand.append((item as Dictionary).duplicate(true))
	_cached_private_hand = typed_hand
	state_changed.emit()


@rpc("authority", "call_remote", "reliable")
func client_receive_public_state(pub_state: Dictionary, event_info: Dictionary) -> void:
	if is_host_authority:
		return
	_cached_public_state = pub_state.duplicate(true)
	if event_info.has("player_statuses"):
		player_statuses = (event_info["player_statuses"] as Dictionary).duplicate(true)
	if event_info.has("player_profiles"):
		player_profiles = (event_info["player_profiles"] as Dictionary).duplicate(true)
	if event_info.has("last_event_text"):
		last_event_text = str(event_info["last_event_text"])
	if event_info.has("stats"):
		_stats = (event_info["stats"] as Dictionary).duplicate(true)

	var ev_type := str(event_info.get("type", ""))
	if ev_type == "bluff":
		last_bluff_result = (event_info.get("bluff_result", {}) as Dictionary).duplicate(true)
		_phase = MatchPhase.BLUFF_REVEAL
		_client_pending_timer_sec = 0.0
		last_event_text = str(format_bluff_outcome(last_bluff_result)["event_text"])
		bluff_resolved.emit(last_bluff_result)
	elif ev_type == "reveal_end":
		last_bluff_result.clear()
		_phase = MatchPhase.AWAITING_TURN
	elif ev_type == "match_won":
		last_bluff_result.clear()
		_phase = MatchPhase.FINISHED
		_client_pending_timer_sec = 0.0
		state_changed.emit()
		match_won.emit(int(pub_state.get("winner_id", -1)), _stats.duplicate(true))
		return
	elif event_info.has("phase"):
		_phase = int(event_info["phase"]) as MatchPhase
	else:
		_phase = MatchPhase.FINISHED if bool(pub_state.get("is_finished", false)) else MatchPhase.AWAITING_TURN

	if ev_type == "play":
		play_announced.emit(
			int(event_info.get("player_id", -1)),
			int(event_info.get("count", 0)),
			int(event_info.get("declared_rank", 1))
		)
	elif ev_type == "pass":
		player_passed.emit(int(event_info.get("player_id", -1)))
		if bool(event_info.get("pile_cleared", false)):
			pile_cleared.emit()

	if (
		_phase == MatchPhase.AWAITING_TURN
		and int(pub_state.get("pending_winner_id", -1)) != -1
		and int(pub_state.get("current_player_id", -1)) == local_player_id
	):
		_client_pending_timer_sec = PENDING_WIN_HUMAN_WINDOW_SEC
	else:
		_client_pending_timer_sec = 0.0

	if ev_type == "play" and float(event_info.get("grace_total", 0.0)) > 0.0:
		_client_grace_total = float(event_info.get("grace_total", 0.0))
		_client_grace_remaining = _client_grace_total
	elif ev_type in ["bluff", "pass", "grace_skip", "match_won"] or _phase != MatchPhase.AWAITING_TURN:
		_client_grace_remaining = 0.0
		_client_grace_total = 0.0

	state_changed.emit()


func _execute_play(player_id: int, instance_ids: Array[int], declared_rank: int) -> Dictionary:
	if _phase != MatchPhase.AWAITING_TURN:
		return {"ok": false, "error": "Match is not awaiting a turn"}

	_stop_turn_and_win_timers()
	var was_free_lead := (engine.center_pile.is_empty() if (config != null and config.uses_sequential_ranks()) else (engine.current_declared_rank == 0))
	var res := engine.play_cards(player_id, instance_ids, declared_rank)
	if not res.get("ok", false):
		_schedule_if_needed()
		return res

	if _last_play_secret_bluff:
		_stats["successful_bluffs"] = int(_stats["successful_bluffs"]) + 1
	_last_play_secret_bluff = _did_last_play_bluff()
	_last_play_was_free_lead = was_free_lead
	_just_had_play = true

	_stats["turns_played"] = engine.turn_number
	var rank_str := CardData.rank_name(declared_rank)
	var count := int(res.get("count", instance_ids.size()))
	_append_turn_event({
		"type": "PLAY",
		"seat": player_id,
		"claimed_rank": declared_rank,
		"count": count,
		"was_free_lead": was_free_lead,
		"round": engine.round_number,
	})
	_queue_pending_challengers(player_id)
	player_statuses[player_id] = "Played %dx %s" % [count, rank_str]
	last_event_text = "%s played %dx %s" % [get_player_name(player_id), count, rank_str]
	if int(res.get("pending_winner_id", -1)) == player_id:
		last_event_text = "%s played final %dx %s — Bluff check!" % [get_player_name(player_id), count, rank_str]

	var actor_is_bot := bool(player_profiles.get(player_id, {}).get("is_bot", false))
	var open_grace := actor_is_bot and (not engine.is_finished) and _has_any_human_challenger(player_id)
	if open_grace:
		_grace_total_sec = PENDING_WIN_HUMAN_WINDOW_SEC if int(res.get("pending_winner_id", -1)) != -1 else BLUFF_CHALLENGE_GRACE_SEC
		_grace_active = true
		_grace_timer.start(_grace_total_sec)
	elif actor_is_bot and not engine.is_finished and bool(player_profiles.get(engine.get_current_player_id(), {}).get("is_bot", false)):
		_post_action_pause_active = true
		_readability_timer.start(BOT_POST_ACTION_PAUSE_SEC)

	if is_lan_mode and is_host_authority:
		_send_private_hand(player_id)
		_broadcast_public_state({
			"type": "play",
			"player_id": player_id,
			"count": count,
			"declared_rank": declared_rank,
			"grace_total": _grace_total_sec if open_grace else 0.0,
		})

	play_announced.emit(player_id, count, declared_rank)
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_pass(player_id: int) -> Dictionary:
	if _phase != MatchPhase.AWAITING_TURN:
		return {"ok": false, "error": "Match is not awaiting a turn"}

	var actor_is_bot := bool(player_profiles.get(player_id, {}).get("is_bot", false))
	_stop_turn_and_win_timers()
	var active_rank_before := engine.current_declared_rank if engine.current_declared_rank > 0 else -1
	var was_pending_win := (engine.pending_winner_id != -1)
	var res := engine.pass_turn(player_id)
	if not res.get("ok", false):
		_schedule_if_needed()
		return res

	_just_had_play = false
	_pending_challengers.clear()
	_stats["turns_played"] = engine.turn_number
	_append_turn_event({
		"type": "PASS",
		"seat": player_id,
		"active_rank": active_rank_before,
		"is_pending_win_pass": was_pending_win,
		"round": engine.round_number,
	})
	player_statuses[player_id] = "Passed"
	last_event_text = "%s passed" % get_player_name(player_id)
	player_passed.emit(player_id)

	var was_cleared := bool(res.get("pile_cleared", false))
	if was_cleared:
		_append_turn_event({
			"type": "PILE_CLEARED",
			"round": engine.round_number,
		})
		if _last_play_secret_bluff:
			_stats["successful_bluffs"] = int(_stats["successful_bluffs"]) + 1
		_last_play_secret_bluff = false
		for pid in player_statuses.keys():
			player_statuses[pid] = "Waiting"
		var next_lead := int(res.get("next_lead_player_id", -1))
		player_statuses[next_lead] = "Leads"
		last_event_text = "Everyone passed — pile cleared! %s leads fresh." % get_player_name(next_lead)
		pile_cleared.emit()

	if res.get("match_finished", false):
		if _last_play_secret_bluff:
			_stats["successful_bluffs"] = int(_stats["successful_bluffs"]) + 1
			_last_play_secret_bluff = false
		_finish_match()
		return res

	if actor_is_bot and bool(player_profiles.get(engine.get_current_player_id(), {}).get("is_bot", false)):
		_post_action_pause_active = true
		_readability_timer.start(BOT_POST_ACTION_PAUSE_SEC)

	if is_lan_mode and is_host_authority:
		_broadcast_public_state({
			"type": "pass",
			"player_id": player_id,
			"pile_cleared": was_cleared,
		})

	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_call_bluff(caller_id: int) -> Dictionary:
	if _phase != MatchPhase.AWAITING_TURN:
		return {"ok": false, "error": "Cannot call bluff right now"}

	_stop_turn_and_win_timers()
	var res := engine.call_bluff(caller_id)
	if not res.get("ok", false):
		_schedule_if_needed()
		return res

	_just_had_play = false
	_pending_challengers.clear()
	_stats["turns_played"] = engine.turn_number
	var was_bluff := bool(res.get("was_bluff", false))
	var accused_id := int(res.get("accused_id", -1))
	var loser_id := int(res.get("loser_id", -1))
	var picked := int(res.get("pile_picked_up_count", 0))

	if was_bluff:
		_stats["bluffs_caught"] = int(_stats["bluffs_caught"]) + 1
	else:
		_stats["false_bluff_calls"] = int(_stats["false_bluff_calls"]) + 1
	_last_play_secret_bluff = false

	var rev_copy: Array = (res.get("revealed_cards", []) as Array).duplicate(true)
	_append_turn_event({
		"type": "REVEAL",
		"actual_cards": rev_copy,
		"liar_seat": accused_id if was_bluff else -1,
		"accused_seat": accused_id,
		"caller_seat": caller_id,
		"taker_seat": loser_id,
		"was_bluff": was_bluff,
		"round": engine.round_number,
	})

	for pid in player_statuses.keys():
		player_statuses[pid] = "Waiting"
	player_statuses[caller_id] = "BLUFF!"
	if was_bluff:
		player_statuses[accused_id] = "Caught! +%d" % picked
	else:
		player_statuses[caller_id] = "False! +%d" % picked
	last_event_text = str(format_bluff_outcome(res)["event_text"])

	last_bluff_result = res.duplicate(true)
	_phase = MatchPhase.BLUFF_REVEAL

	if is_lan_mode and is_host_authority:
		_send_private_hand(loser_id)
		_broadcast_public_state({
			"type": "bluff",
			"bluff_result": last_bluff_result,
		})

	bluff_resolved.emit(last_bluff_result)
	state_changed.emit()
	_reveal_timer.start(BLUFF_REVEAL_SEC)
	return res


func get_public_state() -> Dictionary:
	if is_lan_mode and not is_host_authority:
		return _cached_public_state.duplicate(true)
	return engine.get_public_state()


func get_human_hand() -> Array[Dictionary]:
	if is_lan_mode and not is_host_authority:
		var copy: Array[Dictionary] = []
		for c in _cached_private_hand:
			copy.append(c.duplicate(true))
		return copy
	return engine.get_player_hand(local_player_id)


func get_player_info(pid: int) -> Dictionary:
	return (player_profiles.get(pid, {}) as Dictionary).duplicate()


func get_player_name(pid: int) -> String:
	var info: Dictionary = player_profiles.get(pid, {})
	if pid == local_player_id and not is_lan_mode:
		return "You"
	return str(info.get("name", "Player %d" % pid))


func get_player_status(pid: int) -> String:
	return str(player_statuses.get(pid, "Waiting"))


func get_match_stats() -> Dictionary:
	if is_lan_mode and not is_host_authority:
		return _stats.duplicate(true)
	var out := _stats.duplicate(true)
	out["turns_played"] = engine.turn_number
	return out


func is_bluff_reveal_active() -> bool:
	return _phase == MatchPhase.BLUFF_REVEAL


func is_human_turn() -> bool:
	if _phase != MatchPhase.AWAITING_TURN:
		return false
	var pub := get_public_state()
	return int(pub.get("current_player_id", -1)) == local_player_id


func is_free_rank_lead() -> bool:
	if config == null or config.uses_sequential_ranks():
		return false
	var pub := get_public_state()
	return int(pub.get("current_declared_rank", 0)) == 0


func get_pending_win_time_left() -> float:
	if is_lan_mode and not is_host_authority:
		return _client_pending_timer_sec
	if _pending_win_timer != null and not _pending_win_timer.is_stopped():
		return _pending_win_timer.time_left
	if _grace_active and engine.pending_winner_id != -1 and _grace_timer != null and not _grace_timer.is_stopped():
		return _grace_timer.time_left
	return 0.0


func get_challenge_grace_info() -> Dictionary:
	if is_lan_mode and not is_host_authority:
		return {
			"active": _client_grace_remaining > 0.0 and _client_grace_total > 0.0,
			"remaining": _client_grace_remaining,
			"total": _client_grace_total,
		}
	var rem := _grace_timer.time_left if (_grace_active and _grace_timer != null and not _grace_timer.is_stopped()) else 0.0
	return {
		"active": _grace_active and rem > 0.0 and _grace_total_sec > 0.0,
		"remaining": rem,
		"total": _grace_total_sec,
	}


func is_post_action_pausing() -> bool:
	return _post_action_pause_active


func is_seat_thinking(pid: int) -> bool:
	return _thinking_pid == pid and _phase == MatchPhase.AWAITING_TURN and not _post_action_pause_active and not _grace_active


func _has_any_human_challenger(accused_id: int) -> bool:
	for pid_var in player_profiles.keys():
		var pid := int(pid_var)
		if not bool(player_profiles[pid_var].get("is_bot", false)) and can_player_call_bluff(pid) and pid != accused_id:
			return true
	return false


func _execute_skip_grace(_caller_id: int) -> void:
	if not _grace_active:
		return
	if _grace_timer != null:
		_grace_timer.stop()
	_grace_active = false
	_grace_total_sec = 0.0
	_client_grace_remaining = 0.0
	_client_grace_total = 0.0
	if is_lan_mode and is_host_authority:
		_broadcast_public_state({"type": "grace_skip"})
	if engine.pending_winner_id != -1 and not bool(player_profiles.get(engine.get_current_player_id(), {}).get("is_bot", false)):
		_execute_pass(engine.get_current_player_id())
		return
	state_changed.emit()
	_schedule_if_needed()


func _on_grace_timer_timeout() -> void:
	if not is_host_authority or _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		_grace_active = false
		return
	_grace_active = false
	_grace_total_sec = 0.0
	if engine.pending_winner_id != -1 and not bool(player_profiles.get(engine.get_current_player_id(), {}).get("is_bot", false)):
		_execute_pass(engine.get_current_player_id())
		return
	if is_lan_mode and is_host_authority:
		_broadcast_public_state({"type": "grace_skip"})
	state_changed.emit()
	_schedule_if_needed()


func _on_readability_timer_timeout() -> void:
	_post_action_pause_active = false
	_schedule_if_needed()


func can_player_pass(pid: int) -> bool:
	var pub := get_public_state()
	if _phase != MatchPhase.AWAITING_TURN or bool(pub.get("is_finished", false)):
		return false
	if int(pub.get("current_player_id", -1)) != pid:
		return false
	if int(pub.get("pending_winner_id", -1)) != -1:
		return true
	var lp: Dictionary = pub.get("last_play", {})
	return config != null and config.allow_pass and not lp.is_empty()


func can_player_call_bluff(pid: int) -> bool:
	var pub := get_public_state()
	if _phase != MatchPhase.AWAITING_TURN or bool(pub.get("is_finished", false)):
		return false
	var lp: Dictionary = pub.get("last_play", {})
	if lp.is_empty():
		return false
	var accused_id: int = int(lp.get("player_id", -1))
	if accused_id == -1 or pid == accused_id:
		return false
	if config != null and config.bluff_caller_mode == BluffConfig.BluffCallerMode.NEXT_PLAYER_ONLY:
		var passes: Array = pub.get("passes_since_last_play", [])
		if not passes.is_empty():
			return false
		var order: Array = pub.get("player_order", [])
		var accused_idx := order.find(accused_id)
		if accused_idx == -1 or order.is_empty():
			return false
		var expected_next: int = int(order[(accused_idx + 1) % order.size()])
		return pid == expected_next
	return true


static func build_bot_observation(
	bot_id: int,
	own_hand: Array,
	pub_state: Dictionary,
	p_config: BluffConfig,
	turn_log: Array,
	last_play_was_free_lead: bool = false,
	for_call_check: bool = false
) -> Dictionary:
	# Strictly read-only deep-copied observation containing ONLY public data + this bot's own hand.
	var own_copy: Array[Dictionary] = []
	for c in own_hand:
		if c is CardData:
			own_copy.append((c as CardData).to_dict())
		elif c is Dictionary:
			own_copy.append((c as Dictionary).duplicate(true))

	var lp_src: Dictionary = pub_state.get("last_play", {})
	var lp_copy: Dictionary = {}
	if not lp_src.is_empty():
		lp_copy = {
			"seat": int(lp_src.get("player_id", lp_src.get("seat", -1))),
			"claimed_rank": int(lp_src.get("declared_rank", lp_src.get("claimed_rank", -1))),
			"count": int(lp_src.get("count", 0)),
			"was_free_lead": last_play_was_free_lead,
		}

	var hc_src: Dictionary = pub_state.get("player_hand_counts", pub_state.get("hand_counts", {}))
	var hc_copy: Dictionary = {}
	for k in hc_src.keys():
		hc_copy[int(k)] = int(hc_src[k])

	var uses_seq := p_config != null and p_config.uses_sequential_ranks()
	var active_rank := -1
	if for_call_check:
		active_rank = int(lp_copy.get("claimed_rank", -1))
	elif uses_seq:
		active_rank = int(pub_state.get("sequential_next_rank", 1))
	else:
		var cur_d := int(pub_state.get("current_declared_rank", 0))
		active_rank = cur_d if cur_d > 0 else -1

	var rule_mode := "free_rank"
	if p_config != null:
		if uses_seq:
			rule_mode = "sequential"
		elif p_config.rule_preset == BluffConfig.RulePreset.CUSTOM:
			rule_mode = "custom"

	return {
		"bot_id": bot_id,
		"own_hand": own_copy,
		"active_rank": active_rank,
		"sequential_next_rank": int(pub_state.get("sequential_next_rank", 1)),
		"pile_count": int(pub_state.get("pile_count", pub_state.get("center_pile_count", 0))),
		"num_decks": p_config.sanitized_deck_count() if p_config != null else 1,
		"max_cards_per_turn": p_config.sanitized_max_cards_per_turn() if p_config != null else 4,
		"rule_mode": rule_mode,
		"uses_sequential": uses_seq,
		"allow_pass": p_config.allow_pass if p_config != null else true,
		"bluff_caller_mode": p_config.bluff_caller_mode if p_config != null else BluffConfig.BluffCallerMode.ANYONE,
		"player_order": (pub_state.get("player_order", []) as Array).duplicate(),
		"public_hand_counts": hc_copy,
		"passes_since_last_play": (pub_state.get("passes_since_last_play", []) as Array).duplicate(),
		"pending_winner_id": int(pub_state.get("pending_winner_id", -1)),
		"is_finished": bool(pub_state.get("is_finished", false)),
		"last_play": lp_copy,
		"turn_log": turn_log.duplicate(true),
	}


func get_bot_observation(bot_id: int, for_call_check: bool = false) -> Dictionary:
	return build_bot_observation(
		bot_id,
		engine.get_player_hand(bot_id),
		engine.get_public_state(),
		config,
		_public_turn_log,
		_last_play_was_free_lead,
		for_call_check
	)


func _append_turn_event(ev: Dictionary) -> void:
	_public_turn_log.append(ev)
	for mem_var in bot_memories.values():
		(mem_var as BotMemory).sync_turn_log(_public_turn_log)


func _queue_pending_challengers(actor_id: int) -> void:
	_pending_challengers.clear()
	if config == null or engine.player_order.is_empty():
		return
	var order := engine.player_order
	var start_idx := order.find(actor_id)
	if start_idx == -1:
		return
	for step in range(1, order.size()):
		var pid := int(order[(start_idx + step) % order.size()])
		if not bool(player_profiles.get(pid, {}).get("is_bot", false)):
			continue
		if config.bluff_caller_mode == BluffConfig.BluffCallerMode.NEXT_PLAYER_ONLY and step != 1:
			break
		_pending_challengers.append(pid)


func _schedule_if_needed() -> void:
	if not is_host_authority:
		return
	if _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		return
	if _grace_active or _post_action_pause_active:
		return
	if not _pending_challengers.is_empty():
		_thinking_pid = -1
		_turn_timer.start(_rng.randf_range(BOT_CHALLENGE_HESITATION_MIN_SEC, BOT_CHALLENGE_HESITATION_MAX_SEC))
		return
	var current_pid := engine.get_current_player_id()
	var profile: Dictionary = player_profiles.get(current_pid, {})
	if bool(profile.get("is_bot", false)):
		_thinking_pid = current_pid
		var delay := _rng.randf_range(ROUTINE_PACE_MIN_SEC, ROUTINE_PACE_MAX_SEC)
		delay = clampf(delay + _rng.randf_range(-PACE_JITTER_SEC, PACE_JITTER_SEC), 0.90, 1.20)
		state_changed.emit()
		_turn_timer.start(delay)
	else:
		_thinking_pid = -1
		if engine.pending_winner_id != -1:
			_pending_win_timer.start(PENDING_WIN_HUMAN_WINDOW_SEC)


func _on_turn_timer_timeout() -> void:
	if not is_host_authority or _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		return
	_just_had_play = false

	# Sequential bot challenge evaluation with natural 0.4s-0.9s hesitation per seat.
	if not engine.last_play.is_empty() and not _pending_challengers.is_empty():
		var bot_pid := int(_pending_challengers.pop_front())
		if can_player_call_bluff(bot_pid) and bool(player_profiles.get(bot_pid, {}).get("is_bot", false)):
			var obs := get_bot_observation(bot_pid, true)
			var personality := int(player_profiles[bot_pid]["personality"])
			var bot_mem: BotMemory = bot_memories.get(bot_pid, null)
			if BluffBotAI.choose_bluff_call_from_observation(obs, personality, _rng, bot_mem):
				_pending_challengers.clear()
				_execute_call_bluff(bot_pid)
				return
		if not _pending_challengers.is_empty():
			_turn_timer.start(_rng.randf_range(BOT_CHALLENGE_HESITATION_MIN_SEC, BOT_CHALLENGE_HESITATION_MAX_SEC))
			return

	var current_pid := engine.get_current_player_id()
	if not bool(player_profiles.get(current_pid, {}).get("is_bot", false)):
		if engine.pending_winner_id != -1:
			_pending_win_timer.start(PENDING_WIN_HUMAN_WINDOW_SEC)
		return

	var turn_obs := get_bot_observation(current_pid, false)
	var personality := int(player_profiles[current_pid]["personality"])
	var turn_mem: BotMemory = bot_memories.get(current_pid, null)
	var decision := BluffBotAI.choose_turn_action_from_observation(turn_obs, personality, _rng, turn_mem)
	if str(decision.get("action", "pass")) == "play":
		var raw_ids: Array = decision.get("instance_ids", [])
		var ids: Array[int] = []
		for cid in raw_ids:
			ids.append(int(cid))
		var rank := int(decision.get("declared_rank", 1))
		var res := _execute_play(current_pid, ids, rank)
		if not res.get("ok", false) and can_player_pass(current_pid):
			_execute_pass(current_pid)
	else:
		_execute_pass(current_pid)


func _on_reveal_timer_timeout() -> void:
	if not is_host_authority or _phase != MatchPhase.BLUFF_REVEAL:
		return
	last_bluff_result.clear()
	if engine.is_finished:
		_finish_match()
	else:
		_phase = MatchPhase.AWAITING_TURN
		if is_lan_mode:
			_broadcast_public_state({"type": "reveal_end"})
		state_changed.emit()
		_schedule_if_needed()


func _on_pending_win_timer_timeout() -> void:
	if not is_host_authority or _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		return
	if engine.pending_winner_id != -1:
		_execute_pass(engine.get_current_player_id())


func _on_peer_disconnected_in_match(peer_id: int, removed_info: Dictionary) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	if not engine.player_order.has(peer_id):
		return
	var orig_name := str(removed_info.get("name", get_player_name(peer_id)))
	player_profiles[peer_id] = {
		"id": peer_id,
		"name": "%s (Bot)" % orig_name,
		"is_bot": true,
		"personality": BluffBotAI.Personality.CAUTIOUS,
		"personality_label": "Bot (Takeover)",
	}
	player_statuses[peer_id] = "Bot Takeover"
	var nova_acc := float(BluffBotAI.get_profile(BluffBotAI.Personality.CAUTIOUS)["memory_accuracy"])
	var takeover_mem := BotMemory.new(peer_id, nova_acc)
	takeover_mem.reset_from_public_state(peer_id, nova_acc, engine.get_public_state())
	takeover_mem.sync_turn_log(_public_turn_log)
	bot_memories[peer_id] = takeover_mem
	last_event_text = "%s disconnected — Bot took over" % orig_name
	_broadcast_public_state({"type": "bot_takeover", "peer_id": peer_id})
	state_changed.emit()
	_schedule_if_needed()


func _init_bot_memories() -> void:
	bot_memories.clear()
	var pub := engine.get_public_state()
	for pid_var in player_profiles.keys():
		var pid := int(pid_var)
		var info: Dictionary = player_profiles[pid_var]
		if bool(info.get("is_bot", false)):
			var p := int(info.get("personality", BluffBotAI.Personality.CAUTIOUS))
			var acc := float(BluffBotAI.get_profile(p)["memory_accuracy"])
			var mem := BotMemory.new(pid, acc)
			mem.reset_from_public_state(pid, acc, pub)
			bot_memories[pid] = mem


func _finish_match() -> void:
	_stop_all_timers()
	_phase = MatchPhase.FINISHED
	var stats := get_match_stats()
	if engine.winner_id == local_player_id:
		last_event_text = "You win the match!"
	else:
		last_event_text = "%s wins the match!" % get_player_name(engine.winner_id)
	if is_lan_mode and is_host_authority:
		_broadcast_public_state({"type": "match_won"})
	state_changed.emit()
	match_won.emit(engine.winner_id, stats)


func _broadcast_all_hands() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	for pid in engine.player_order:
		if pid > 1 and not bool(player_profiles.get(pid, {}).get("is_bot", false)):
			_send_private_hand(pid)


func _send_private_hand(pid: int) -> void:
	if not is_lan_mode or not is_host_authority or pid <= 1:
		return
	if bool(player_profiles.get(pid, {}).get("is_bot", false)):
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		rpc_id(pid, "client_receive_private_hand", engine.get_player_hand(pid))


func _broadcast_public_state(event_info: Dictionary) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	if multiplayer == null or not multiplayer.has_multiplayer_peer():
		return
	var payload := event_info.duplicate(true)
	payload["phase"] = _phase
	payload["last_event_text"] = last_event_text
	payload["player_statuses"] = player_statuses.duplicate(true)
	payload["player_profiles"] = player_profiles.duplicate(true)
	payload["stats"] = get_match_stats()
	rpc("client_receive_public_state", engine.get_public_state(), payload)


func _reset_match_stats() -> void:
	_stats = {
		"bluffs_caught": 0,
		"successful_bluffs": 0,
		"false_bluff_calls": 0,
		"turns_played": 0,
	}
	_last_play_secret_bluff = false
	_last_play_was_free_lead = true
	_just_had_play = false
	_public_turn_log.clear()
	_pending_challengers.clear()


func format_bluff_outcome(res: Dictionary) -> Dictionary:
	var was_bluff := bool(res.get("was_bluff", false))
	var caller_id := int(res.get("caller_id", -1))
	var accused_id := int(res.get("accused_id", -1))
	var loser_id := int(res.get("loser_id", -1))
	var picked := int(res.get("pile_picked_up_count", 0))
	var card_word := "card" if picked == 1 else "cards"

	var take_phrase := ""
	if loser_id == local_player_id:
		take_phrase = "You take %d %s" % [picked, card_word]
	else:
		take_phrase = "%s takes %d %s" % [get_player_name(loser_id), picked, card_word]

	var event_text := ""
	var reveal_banner := ""
	if was_bluff:
		var caller_subj := "You" if caller_id == local_player_id else get_player_name(caller_id)
		var accused_obj := "you" if accused_id == local_player_id else get_player_name(accused_id)
		event_text = "%s caught %s lying! %s." % [caller_subj, accused_obj, take_phrase]
		reveal_banner = "CAUGHT LYING! %s" % take_phrase
	else:
		var accused_subj := "You" if accused_id == local_player_id else get_player_name(accused_id)
		event_text = "%s told the truth! %s." % [accused_subj, take_phrase]
		reveal_banner = "TRUTH! CALLER TAKES PILE (%s)" % take_phrase

	return {
		"event_text": event_text,
		"reveal_banner": reveal_banner,
		"take_phrase": take_phrase,
	}


func _did_last_play_bluff() -> bool:
	if engine.last_play.is_empty():
		return false
	var declared: int = int(engine.last_play.get("declared_rank", 0))
	var cards: Array = engine.last_play.get("cards", [])
	for c in cards:
		if int(c.rank) != declared:
			return true
	return false


func _stop_turn_and_win_timers() -> void:
	if _turn_timer != null:
		_turn_timer.stop()
	if _pending_win_timer != null:
		_pending_win_timer.stop()
	if _grace_timer != null:
		_grace_timer.stop()
	if _readability_timer != null:
		_readability_timer.stop()
	_grace_active = false
	_grace_total_sec = 0.0
	_post_action_pause_active = false
	_thinking_pid = -1
	_client_grace_remaining = 0.0
	_client_grace_total = 0.0


func _stop_all_timers() -> void:
	_stop_turn_and_win_timers()
	if _reveal_timer != null:
		_reveal_timer.stop()
