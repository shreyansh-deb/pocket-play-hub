class_name BotMemory
extends RefCounted
## Fair, per-bot table memory tracking only public events and this bot's own played cards.

const REP_MIN := -0.35
const REP_MAX := 0.45

var bot_id: int = -1
var memory_accuracy: float = 0.85
var known_cleared_by_rank: Dictionary = {}
var player_reputation: Dictionary = {}
var self_caught_cooldown: int = 0

var _self_played_this_round: Dictionary = {}


func _init(p_bot_id: int = -1, p_accuracy: float = 0.85) -> void:
	bot_id = p_bot_id
	memory_accuracy = clampf(p_accuracy, 0.0, 1.0)


func reset_from_public_state(p_bot_id: int, p_accuracy: float, public_state: Dictionary = {}) -> void:
	bot_id = p_bot_id
	memory_accuracy = clampf(p_accuracy, 0.0, 1.0)
	known_cleared_by_rank.clear()
	player_reputation.clear()
	self_caught_cooldown = 0
	_self_played_this_round.clear()
	for pid_var in public_state.get("player_order", []):
		player_reputation[int(pid_var)] = 0.0


func record_self_play(played_cards: Array) -> void:
	for card in played_cards:
		var r := int(card.rank) if card is CardData else int(card.get("rank", 0))
		if r >= 1 and r <= 13:
			_self_played_this_round[r] = int(_self_played_this_round.get(r, 0)) + 1


func on_pile_cleared() -> void:
	for rank_var in _self_played_this_round.keys():
		var r := int(rank_var)
		var cnt := int(_self_played_this_round[rank_var])
		known_cleared_by_rank[r] = float(known_cleared_by_rank.get(r, 0.0)) + float(cnt) * memory_accuracy
	_self_played_this_round.clear()

	for pid_var in player_reputation.keys():
		player_reputation[pid_var] = float(player_reputation[pid_var]) * 0.85

	if self_caught_cooldown > 0:
		self_caught_cooldown -= 1


func on_bluff_resolved(_caller_id: int, accused_id: int, was_bluff: bool) -> void:
	# Center pile returned to loser's hand, so pending round self-plays are back in play.
	_self_played_this_round.clear()

	# Round ends on every bluff resolution too (essential in Sequential mode without pass-clears).
	for pid_var in player_reputation.keys():
		player_reputation[pid_var] = float(player_reputation[pid_var]) * 0.85

	var cur := float(player_reputation.get(accused_id, 0.0))
	if was_bluff:
		player_reputation[accused_id] = clampf(cur + 0.22, REP_MIN, REP_MAX)
	else:
		player_reputation[accused_id] = clampf(cur - 0.16, REP_MIN, REP_MAX)

	if was_bluff and accused_id == bot_id:
		self_caught_cooldown = 2
	elif self_caught_cooldown > 0:
		self_caught_cooldown -= 1


func get_reputation(pid: int) -> float:
	return float(player_reputation.get(pid, 0.0))


func get_known_cleared(rank: int) -> float:
	return float(known_cleared_by_rank.get(rank, 0.0))
