class_name BluffEngine
extends RefCounted
## Pure deterministic host-authoritative state machine for Bluff (zero UI or Node dependencies).

var config: BluffConfig
var player_order: Array[int] = []
var hands: Dictionary = {}
var center_pile: Array[CardData] = []
var discard_pile: Array[CardData] = []
var current_turn_index: int = 0
var current_declared_rank: int = 0
var sequential_next_rank: int = 1
var last_play: Dictionary = {}
var active_rank_play_counts: Dictionary = {}
var active_rank_pile_count: int = 0
var passes_since_last_play: Array[int] = []
var passed_players_this_round: Array[int] = []
var pending_winner_id: int = -1
var winner_id: int = -1
var turn_number: int = 0
var round_number: int = 1
var is_finished: bool = false


func setup_match(p_player_ids: Array[int], p_config: BluffConfig, rng_seed: int) -> Dictionary:
	if p_config == null:
		return _err("BluffConfig cannot be null")
	if p_player_ids.size() < 2:
		return _err("At least 2 players are required")

	var seen: Dictionary = {}
	var clean_order: Array[int] = []
	for pid in p_player_ids:
		if seen.has(pid):
			return _err("Duplicate player_id: %d" % pid)
		seen[pid] = true
		clean_order.append(pid)

	config = p_config
	player_order = clean_order
	hands.clear()
	for pid in player_order:
		var empty_hand: Array[CardData] = []
		hands[pid] = empty_hand

	center_pile.clear()
	discard_pile.clear()
	passes_since_last_play.clear()
	passed_players_this_round.clear()
	last_play.clear()
	active_rank_play_counts.clear()
	active_rank_pile_count = 0
	current_turn_index = 0
	current_declared_rank = 0
	sequential_next_rank = 1
	pending_winner_id = -1
	winner_id = -1
	turn_number = 0
	round_number = 1
	is_finished = false

	var decks := config.sanitized_deck_count()
	var full_deck: Array[CardData] = []
	var next_instance_id := 0
	for _d in range(decks):
		for suit in range(4):
			for rank in range(1, 14):
				full_deck.append(CardData.new(next_instance_id, rank, suit))
				next_instance_id += 1

	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for i in range(full_deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := full_deck[i]
		full_deck[i] = full_deck[j]
		full_deck[j] = tmp

	for idx in range(full_deck.size()):
		var target_pid: int = player_order[idx % player_order.size()]
		var hand_ref: Array[CardData] = hands[target_pid]
		hand_ref.append(full_deck[idx])

	return {
		"ok": true,
		"total_cards": full_deck.size(),
		"player_count": player_order.size(),
		"first_player_id": get_current_player_id(),
	}


func get_current_player_id() -> int:
	if player_order.is_empty():
		return -1
	return player_order[current_turn_index]


func play_cards(player_id: int, instance_ids: Array[int], declared_rank: int) -> Dictionary:
	if is_finished:
		return _err("Match is already finished")
	if pending_winner_id != -1:
		return _err("Pending win must be resolved via call_bluff, pass_turn, or resolve_pending_win")
	if player_id != get_current_player_id():
		return _err("Not player %d's turn (current: %d)" % [player_id, get_current_player_id()])
	if instance_ids.is_empty():
		return _err("Must play at least 1 card")
	if instance_ids.size() > config.sanitized_max_cards_per_turn():
		return _err("Cannot play more than %d cards per turn" % config.sanitized_max_cards_per_turn())
	if declared_rank < 1 or declared_rank > 13:
		return _err("declared_rank must be between 1 and 13")

	if config.uses_sequential_ranks():
		if declared_rank != sequential_next_rank:
			return _err("Sequential mode requires declared_rank=%d, got %d" % [sequential_next_rank, declared_rank])
	else:
		if current_declared_rank != 0 and declared_rank != current_declared_rank:
			return _err("Active round requires declared_rank=%d, got %d" % [current_declared_rank, declared_rank])

	var hand: Array[CardData] = hands.get(player_id, [])
	var seen_ids: Dictionary = {}
	var played_cards: Array[CardData] = []
	var remaining_hand: Array[CardData] = []

	for cid in instance_ids:
		if seen_ids.has(cid):
			return _err("Duplicate card instance_id %d in play" % cid)
		seen_ids[cid] = true

	var found_map: Dictionary = {}
	for card in hand:
		if seen_ids.has(card.instance_id):
			found_map[card.instance_id] = card
		else:
			remaining_hand.append(card)

	if found_map.size() != instance_ids.size():
		return _err("Player %d does not own all specified instance_ids" % player_id)

	for cid in instance_ids:
		var card_obj: CardData = found_map[cid]
		played_cards.append(card_obj)
		center_pile.append(card_obj)

	hands[player_id] = remaining_hand
	current_declared_rank = declared_rank
	if config.uses_sequential_ranks():
		sequential_next_rank = (sequential_next_rank % 13) + 1
		active_rank_play_counts.clear()
		active_rank_play_counts[player_id] = played_cards.size()
		active_rank_pile_count = played_cards.size()
		passed_players_this_round.clear()
	else:
		active_rank_play_counts[player_id] = int(active_rank_play_counts.get(player_id, 0)) + played_cards.size()
		active_rank_pile_count = center_pile.size()

	last_play = {
		"player_id": player_id,
		"declared_rank": declared_rank,
		"cards": played_cards,
		"count": played_cards.size(),
	}
	passes_since_last_play.clear()
	turn_number += 1

	if remaining_hand.is_empty():
		pending_winner_id = player_id

	_advance_turn()

	return {
		"ok": true,
		"action": "play",
		"player_id": player_id,
		"declared_rank": declared_rank,
		"count": played_cards.size(),
		"center_pile_count": center_pile.size(),
		"pending_winner_id": pending_winner_id,
		"next_player_id": get_current_player_id(),
	}


func pass_turn(player_id: int) -> Dictionary:
	if is_finished:
		return _err("Match is already finished")
	if player_id != get_current_player_id():
		return _err("Not player %d's turn (current: %d)" % [player_id, get_current_player_id()])

	if pending_winner_id != -1:
		if not passes_since_last_play.has(player_id):
			passes_since_last_play.append(player_id)
		turn_number += 1
		var required_passes := 1 if config.bluff_caller_mode == BluffConfig.BluffCallerMode.NEXT_PLAYER_ONLY else (player_order.size() - 1)
		if passes_since_last_play.size() >= required_passes:
			winner_id = pending_winner_id
			pending_winner_id = -1
			is_finished = true
			return {
				"ok": true,
				"action": "pass",
				"player_id": player_id,
				"winner_id": winner_id,
				"match_finished": true,
			}
		_advance_turn()
		return {
			"ok": true,
			"action": "pass",
			"player_id": player_id,
			"pending_winner_id": pending_winner_id,
			"next_player_id": get_current_player_id(),
			"match_finished": false,
		}

	if not config.allow_pass:
		return _err("Passing is disabled in current config")
	if last_play.is_empty():
		return _err("Cannot pass on a fresh lead")

	if not passes_since_last_play.has(player_id):
		passes_since_last_play.append(player_id)
	if not passed_players_this_round.has(player_id):
		passed_players_this_round.append(player_id)
	turn_number += 1

	var last_player_id: int = last_play["player_id"]
	if passes_since_last_play.size() >= player_order.size() - 1:
		var cleared_count := center_pile.size()
		for card in center_pile:
			discard_pile.append(card)
		center_pile.clear()
		last_play.clear()
		active_rank_play_counts.clear()
		active_rank_pile_count = 0
		passes_since_last_play.clear()
		passed_players_this_round.clear()
		current_declared_rank = 0
		current_turn_index = player_order.find(last_player_id)
		round_number += 1
		return {
			"ok": true,
			"action": "pass",
			"player_id": player_id,
			"pile_cleared": true,
			"cleared_count": cleared_count,
			"next_lead_player_id": get_current_player_id(),
		}

	_advance_turn()
	return {
		"ok": true,
		"action": "pass",
		"player_id": player_id,
		"pile_cleared": false,
		"next_player_id": get_current_player_id(),
	}


func call_bluff(caller_id: int) -> Dictionary:
	if is_finished:
		return _err("Match is already finished")
	if last_play.is_empty():
		return _err("There is no active play to challenge")
	if not player_order.has(caller_id):
		return _err("Unknown caller_id: %d" % caller_id)

	var accused_id: int = last_play["player_id"]
	if caller_id == accused_id:
		return _err("Player cannot call bluff on themselves")

	if config.bluff_caller_mode == BluffConfig.BluffCallerMode.NEXT_PLAYER_ONLY:
		var expected_next := _next_player_after(accused_id)
		if caller_id != expected_next or not passes_since_last_play.is_empty():
			return _err("Only next player (%d) may call bluff before passing" % expected_next)

	var declared_rank: int = last_play["declared_rank"]
	var actual_cards: Array[CardData] = last_play["cards"]
	var revealed_dicts: Array[Dictionary] = []
	var was_bluff := false
	for card in actual_cards:
		revealed_dicts.append(card.to_dict())
		if card.rank != declared_rank:
			was_bluff = true

	var picked_up_count := center_pile.size()
	var loser_id: int = accused_id if was_bluff else caller_id
	var loser_hand: Array[CardData] = hands[loser_id]
	for card in center_pile:
		loser_hand.append(card)
	center_pile.clear()
	last_play.clear()
	active_rank_play_counts.clear()
	active_rank_pile_count = 0
	passes_since_last_play.clear()
	passed_players_this_round.clear()
	current_declared_rank = 0

	turn_number += 1
	round_number += 1

	if was_bluff:
		pending_winner_id = -1
		current_turn_index = player_order.find(caller_id)
	else:
		if pending_winner_id == accused_id:
			winner_id = accused_id
			pending_winner_id = -1
			is_finished = true
		else:
			current_turn_index = player_order.find(accused_id)

	return {
		"ok": true,
		"action": "call_bluff",
		"caller_id": caller_id,
		"accused_id": accused_id,
		"was_bluff": was_bluff,
		"declared_rank": declared_rank,
		"revealed_cards": revealed_dicts,
		"pile_picked_up_count": picked_up_count,
		"loser_id": loser_id,
		"next_leader_id": -1 if is_finished else get_current_player_id(),
		"winner_id": winner_id,
		"match_finished": is_finished,
	}


func resolve_pending_win() -> Dictionary:
	if is_finished:
		return {"ok": true, "winner_id": winner_id, "match_finished": true}
	if pending_winner_id == -1:
		return _err("No pending winner to resolve")
	winner_id = pending_winner_id
	pending_winner_id = -1
	is_finished = true
	return {
		"ok": true,
		"winner_id": winner_id,
		"match_finished": true,
	}


func get_public_state() -> Dictionary:
	var hand_counts: Dictionary = {}
	for pid in player_order:
		var h: Array[CardData] = hands.get(pid, [])
		hand_counts[pid] = h.size()

	var public_last_play: Dictionary = {}
	if not last_play.is_empty():
		public_last_play = {
			"player_id": last_play["player_id"],
			"declared_rank": last_play["declared_rank"],
			"count": last_play["count"],
		}

	var declared_active := int(last_play.get("declared_rank", current_declared_rank))
	return {
		"player_order": player_order.duplicate(),
		"hand_counts": hand_counts,
		"player_hand_counts": hand_counts.duplicate(),
		"center_pile_count": center_pile.size(),
		"pile_count": center_pile.size(),
		"active_rank_pile_count": active_rank_pile_count,
		"active_rank_play_counts": active_rank_play_counts.duplicate(),
		"player_claimed_this_round": active_rank_play_counts.duplicate(),
		"discard_pile_count": discard_pile.size(),
		"discard_count": discard_pile.size(),
		"current_player_id": get_current_player_id(),
		"current_declared_rank": current_declared_rank,
		"active_rank": declared_active,
		"sequential_next_rank": sequential_next_rank,
		"last_play": public_last_play,
		"last_play_player_id": int(last_play.get("player_id", -1)),
		"last_play_count": int(last_play.get("count", 0)),
		"passes_since_last_play": passes_since_last_play.duplicate(),
		"passed_players_this_round": passed_players_this_round.duplicate(),
		"pending_winner_id": pending_winner_id,
		"winner_id": winner_id,
		"is_finished": is_finished,
		"turn_number": turn_number,
		"round_number": round_number,
		"config": config.to_dict() if config != null else {},
	}


func get_player_hand(player_id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var hand: Array[CardData] = hands.get(player_id, [])
	var sorted_hand := hand.duplicate()
	sorted_hand.sort_custom(func(a: CardData, b: CardData) -> bool:
		if a.rank != b.rank:
			return a.rank < b.rank
		if a.suit != b.suit:
			return a.suit < b.suit
		return a.instance_id < b.instance_id
	)
	for card in sorted_hand:
		result.append(card.to_dict())
	return result


func _advance_turn() -> void:
	if player_order.is_empty():
		return
	var count := player_order.size()
	for step in range(1, count + 1):
		var idx := (current_turn_index + step) % count
		var pid := player_order[idx]
		if pid != pending_winner_id:
			current_turn_index = idx
			return


func _next_player_after(pid: int) -> int:
	var idx := player_order.find(pid)
	if idx == -1 or player_order.is_empty():
		return -1
	return player_order[(idx + 1) % player_order.size()]


func _err(message: String) -> Dictionary:
	return {"ok": false, "error": message}
