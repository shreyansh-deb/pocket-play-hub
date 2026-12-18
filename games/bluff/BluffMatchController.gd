class_name BluffMatchController
extends Node
## Network-ready match controller sitting between BluffEngine and BluffTable UI.
## All actions route through request_play / request_pass / request_call_bluff so Phase 3
## LAN/Online RPCs can hook straight into the same command boundary.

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

const BOT_TURN_MIN_SEC := 0.60
const BOT_TURN_MAX_SEC := 1.00
const BLUFF_REVEAL_SEC := 1.80
const PENDING_WIN_HUMAN_WINDOW_SEC := 4.50

var engine: BluffEngine = BluffEngine.new()
var config: BluffConfig
var human_player_id: int = 1
var player_profiles: Dictionary = {}
var player_statuses: Dictionary = {}
var last_bluff_result: Dictionary = {}
var last_event_text: String = ""

var _phase: MatchPhase = MatchPhase.IDLE
var _match_epoch: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _turn_timer: Timer
var _reveal_timer: Timer
var _pending_win_timer: Timer

var _stats: Dictionary = {}
var _last_play_secret_bluff: bool = false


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


func start_offline_match(p_config: BluffConfig, total_players: int = 4, rng_seed: int = 0) -> Dictionary:
	_stop_all_timers()
	_match_epoch += 1

	config = p_config if p_config != null else BluffConfig.create_indian_free_rank(1)
	var count := clampi(total_players, 2, 4)
	var player_ids: Array[int] = []
	player_profiles.clear()
	player_statuses.clear()
	last_bluff_result.clear()

	human_player_id = 1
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
			"name": "Bot %d" % i,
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

	_stats = {
		"bluffs_caught": 0,
		"successful_bluffs": 0,
		"false_bluff_calls": 0,
		"turns_played": 0,
	}
	_last_play_secret_bluff = false
	_phase = MatchPhase.AWAITING_TURN
	last_event_text = "Match started (%d players, %d decks) — Your lead!" % [count, config.sanitized_deck_count()]

	state_changed.emit()
	_schedule_if_needed()
	return setup_res


func request_play(player_id: int, instance_ids: Array[int], declared_rank: int) -> Dictionary:
	if _phase != MatchPhase.AWAITING_TURN:
		return {"ok": false, "error": "Match is not awaiting a turn"}

	_stop_turn_and_win_timers()
	var res := engine.play_cards(player_id, instance_ids, declared_rank)
	if not res.get("ok", false):
		_schedule_if_needed()
		return res

	# Previous unchallenged play in same round survived.
	if _last_play_secret_bluff:
		_stats["successful_bluffs"] = int(_stats["successful_bluffs"]) + 1
	_last_play_secret_bluff = _did_last_play_bluff()

	_stats["turns_played"] = engine.turn_number
	var rank_str := CardData.rank_name(declared_rank)
	var count := int(res.get("count", instance_ids.size()))
	player_statuses[player_id] = "Played %dx %s" % [count, rank_str]
	last_event_text = "%s played %dx %s" % [get_player_name(player_id), count, rank_str]
	if int(res.get("pending_winner_id", -1)) == player_id:
		last_event_text = "%s played final %dx %s — Bluff check!" % [get_player_name(player_id), count, rank_str]

	play_announced.emit(player_id, count, declared_rank)
	state_changed.emit()
	_schedule_if_needed()
	return res


func request_pass(player_id: int) -> Dictionary:
	if _phase != MatchPhase.AWAITING_TURN:
		return {"ok": false, "error": "Match is not awaiting a turn"}

	_stop_turn_and_win_timers()
	var res := engine.pass_turn(player_id)
	if not res.get("ok", false):
		_schedule_if_needed()
		return res

	_stats["turns_played"] = engine.turn_number
	player_statuses[player_id] = "Passed"
	last_event_text = "%s passed" % get_player_name(player_id)
	player_passed.emit(player_id)

	if res.get("pile_cleared", false):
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

	state_changed.emit()
	_schedule_if_needed()
	return res


func request_call_bluff(caller_id: int) -> Dictionary:
	if _phase != MatchPhase.AWAITING_TURN:
		return {"ok": false, "error": "Cannot call bluff right now"}

	_stop_turn_and_win_timers()
	var res := engine.call_bluff(caller_id)
	if not res.get("ok", false):
		_schedule_if_needed()
		return res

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

	for pid in player_statuses.keys():
		player_statuses[pid] = "Waiting"
	player_statuses[caller_id] = "BLUFF!"
	if was_bluff:
		player_statuses[accused_id] = "Caught! +%d" % picked
		last_event_text = "%s caught %s lying! %s takes %d cards." % [
			get_player_name(caller_id),
			get_player_name(accused_id),
			get_player_name(loser_id),
			picked,
		]
	else:
		player_statuses[caller_id] = "False! +%d" % picked
		last_event_text = "%s told the truth! %s takes %d cards." % [
			get_player_name(accused_id),
			get_player_name(loser_id),
			picked,
		]

	last_bluff_result = res.duplicate(true)
	_phase = MatchPhase.BLUFF_REVEAL
	bluff_resolved.emit(last_bluff_result)
	state_changed.emit()
	_reveal_timer.start(BLUFF_REVEAL_SEC)
	return res


func get_public_state() -> Dictionary:
	return engine.get_public_state()


func get_human_hand() -> Array[Dictionary]:
	return engine.get_player_hand(human_player_id)


func get_player_info(pid: int) -> Dictionary:
	return (player_profiles.get(pid, {}) as Dictionary).duplicate()


func get_player_name(pid: int) -> String:
	var info: Dictionary = player_profiles.get(pid, {})
	return str(info.get("name", "Player %d" % pid))


func get_player_status(pid: int) -> String:
	return str(player_statuses.get(pid, "Waiting"))


func get_match_stats() -> Dictionary:
	var out := _stats.duplicate(true)
	out["turns_played"] = engine.turn_number
	return out


func is_bluff_reveal_active() -> bool:
	return _phase == MatchPhase.BLUFF_REVEAL


func is_human_turn() -> bool:
	return _phase == MatchPhase.AWAITING_TURN and engine.get_current_player_id() == human_player_id


func is_free_rank_lead() -> bool:
	if config == null:
		return false
	if config.uses_sequential_ranks():
		return false
	return engine.current_declared_rank == 0


func get_pending_win_time_left() -> float:
	if _pending_win_timer != null and not _pending_win_timer.is_stopped():
		return _pending_win_timer.time_left
	return 0.0


func can_player_pass(pid: int) -> bool:
	if _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		return false
	if engine.get_current_player_id() != pid:
		return false
	if engine.pending_winner_id != -1:
		return true
	return config != null and config.allow_pass and not engine.last_play.is_empty()


func can_player_call_bluff(pid: int) -> bool:
	if _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		return false
	if engine.last_play.is_empty():
		return false
	var accused_id: int = int(engine.last_play.get("player_id", -1))
	if accused_id == -1 or pid == accused_id:
		return false
	if config != null and config.bluff_caller_mode == BluffConfig.BluffCallerMode.NEXT_PLAYER_ONLY:
		if not engine.passes_since_last_play.is_empty():
			return false
		var order: Array = engine.player_order
		var accused_idx := order.find(accused_id)
		if accused_idx == -1:
			return false
		var expected_next: int = int(order[(accused_idx + 1) % order.size()])
		return pid == expected_next
	return true


func _schedule_if_needed() -> void:
	if _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		return
	var current_pid := engine.get_current_player_id()
	var profile: Dictionary = player_profiles.get(current_pid, {})
	if bool(profile.get("is_bot", false)):
		_turn_timer.start(_rng.randf_range(BOT_TURN_MIN_SEC, BOT_TURN_MAX_SEC))
	elif current_pid == human_player_id and engine.pending_winner_id != -1:
		_pending_win_timer.start(PENDING_WIN_HUMAN_WINDOW_SEC)


func _on_turn_timer_timeout() -> void:
	if _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		return

	var pub := engine.get_public_state()
	# In ANYONE mode, check if any eligible bot wants to challenge the latest play first.
	var current_pid := engine.get_current_player_id()
	if not engine.last_play.is_empty():
		var accused_id: int = int(engine.last_play.get("player_id", -1))
		var challenger_candidates: Array[int] = []
		if can_player_call_bluff(current_pid) and bool(player_profiles.get(current_pid, {}).get("is_bot", false)):
			challenger_candidates.append(current_pid)
		var passes: Array = pub.get("passes_since_last_play", [])
		if config != null and config.bluff_caller_mode == BluffConfig.BluffCallerMode.ANYONE:
			for pid in engine.player_order:
				if pid != current_pid and pid != accused_id and not passes.has(pid) and bool(player_profiles.get(pid, {}).get("is_bot", false)):
					challenger_candidates.append(pid)

		for bot_pid in challenger_candidates:
			var bot_hand := engine.get_player_hand(bot_pid)
			var personality := int(player_profiles[bot_pid]["personality"])
			if BluffBotAI.choose_bluff_call(bot_pid, bot_hand, pub, config, personality, _rng):
				request_call_bluff(bot_pid)
				return

	# Current bot takes its play/pass turn.
	if not bool(player_profiles.get(current_pid, {}).get("is_bot", false)):
		return

	var hand := engine.get_player_hand(current_pid)
	var personality := int(player_profiles[current_pid]["personality"])
	var decision := BluffBotAI.choose_turn_action(current_pid, hand, pub, config, personality, _rng)
	if str(decision.get("action", "pass")) == "play":
		var raw_ids: Array = decision.get("instance_ids", [])
		var ids: Array[int] = []
		for cid in raw_ids:
			ids.append(int(cid))
		var rank := int(decision.get("declared_rank", 1))
		var res := request_play(current_pid, ids, rank)
		if not res.get("ok", false) and can_player_pass(current_pid):
			request_pass(current_pid)
	else:
		request_pass(current_pid)


func _on_reveal_timer_timeout() -> void:
	if _phase != MatchPhase.BLUFF_REVEAL:
		return
	last_bluff_result.clear()
	if engine.is_finished:
		_finish_match()
	else:
		_phase = MatchPhase.AWAITING_TURN
		state_changed.emit()
		_schedule_if_needed()


func _on_pending_win_timer_timeout() -> void:
	if _phase != MatchPhase.AWAITING_TURN or engine.is_finished:
		return
	if engine.pending_winner_id != -1 and engine.get_current_player_id() == human_player_id:
		request_pass(human_player_id)


func _finish_match() -> void:
	_stop_all_timers()
	_phase = MatchPhase.FINISHED
	var stats := get_match_stats()
	last_event_text = "%s wins the match!" % get_player_name(engine.winner_id)
	state_changed.emit()
	match_won.emit(engine.winner_id, stats)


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


func _stop_all_timers() -> void:
	_stop_turn_and_win_timers()
	if _reveal_timer != null:
		_reveal_timer.stop()
