class_name BluffBotAI
extends RefCounted
## Pure AI decision logic for Bluff bots across 3 personalities (zero UI or Node dependencies).

enum Personality {
	CAUTIOUS,
	AGGRESSIVE,
	UNPREDICTABLE,
}

static var _shared_rng: RandomNumberGenerator = null


static func personality_label(personality: int) -> String:
	match personality:
		Personality.CAUTIOUS:
			return "Cautious"
		Personality.AGGRESSIVE:
			return "Aggressive"
		Personality.UNPREDICTABLE:
			return "Unpredictable"
	return "Bot"


static func _get_rng(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	if _shared_rng == null:
		_shared_rng = RandomNumberGenerator.new()
		_shared_rng.randomize()
	return _shared_rng


static func choose_bluff_call(
	bot_id: int,
	hand: Array,
	public_state: Dictionary,
	config: BluffConfig,
	personality: int,
	rng: RandomNumberGenerator = null
) -> bool:
	if config == null or bool(public_state.get("is_finished", false)):
		return false

	var last_play: Dictionary = public_state.get("last_play", {})
	if last_play.is_empty():
		return false

	var accused_id: int = int(last_play.get("player_id", -1))
	if accused_id == -1 or accused_id == bot_id:
		return false

	if config.bluff_caller_mode == BluffConfig.BluffCallerMode.NEXT_PLAYER_ONLY:
		var order: Array = public_state.get("player_order", [])
		var passes: Array = public_state.get("passes_since_last_play", [])
		if not passes.is_empty():
			return false
		var accused_idx: int = order.find(accused_id)
		if accused_idx == -1 or order.is_empty():
			return false
		var expected_next: int = int(order[(accused_idx + 1) % order.size()])
		if bot_id != expected_next:
			return false

	var declared_rank: int = int(last_play.get("declared_rank", 0))
	var play_count: int = int(last_play.get("count", 0))
	if declared_rank < 1 or declared_rank > 13 or play_count <= 0:
		return false

	var cards_of_rank_in_hand := 0
	for card in hand:
		if int(card["rank"]) == declared_rank:
			cards_of_rank_in_hand += 1

	var total_copies_in_match := config.sanitized_deck_count() * 4
	# Mathematical impossibility: bot holds enough copies of this rank that play_count cannot be truthful.
	if cards_of_rank_in_hand + play_count > total_copies_in_match:
		return true

	var active_rng := _get_rng(rng)
	var suspicion := 0.04
	match personality:
		Personality.CAUTIOUS:
			suspicion = 0.02
		Personality.AGGRESSIVE:
			suspicion = 0.07
		Personality.UNPREDICTABLE:
			suspicion = 0.04

	# Larger play claims carry higher suspicion, especially if bot also holds copies of that rank.
	if play_count >= 4:
		suspicion += 0.16
	elif play_count == 3:
		suspicion += 0.14
	elif play_count == 2:
		suspicion += 0.06

	# Holding multiple cards of the declared rank reduces the odds the opponent also had them.
	if cards_of_rank_in_hand > 0:
		var ratio := float(cards_of_rank_in_hand) / float(maxi(1, total_copies_in_match))
		suspicion += ratio * 0.50

	var pile_count: int = int(public_state.get("center_pile_count", 0))
	if pile_count >= 10:
		if personality == Personality.CAUTIOUS:
			suspicion -= 0.08
		elif personality == Personality.UNPREDICTABLE:
			suspicion -= 0.03
	elif pile_count <= 2 and personality == Personality.AGGRESSIVE and play_count >= 2:
		suspicion += 0.08

	var pending_winner_id: int = int(public_state.get("pending_winner_id", -1))
	var hand_counts: Dictionary = public_state.get("hand_counts", {})
	var accused_cards_left: int = int(hand_counts.get(accused_id, 10))
	if pending_winner_id == accused_id:
		# High alert on a pending-win final play: calling bluff is the only way to stop defeat.
		suspicion += 0.72 if personality != Personality.CAUTIOUS else 0.62
	elif accused_cards_left <= 2:
		suspicion += 0.25
	elif play_count == 1 and cards_of_rank_in_hand == 0:
		suspicion *= 0.65

	suspicion = clampf(suspicion, 0.01, 0.96)
	return active_rng.randf() < suspicion


static func choose_turn_action(
	_bot_id: int,
	hand: Array,
	public_state: Dictionary,
	config: BluffConfig,
	personality: int,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if config == null or hand.is_empty():
		return {"action": "pass"}

	# During pending-win resolution, playing cards is illegal; only pass or call_bluff are valid.
	if int(public_state.get("pending_winner_id", -1)) != -1:
		return {"action": "pass"}

	var active_rng := _get_rng(rng)
	var max_cards: int = mini(config.sanitized_max_cards_per_turn(), hand.size())
	var last_play: Dictionary = public_state.get("last_play", {})
	var can_pass: bool = config.allow_pass and not last_play.is_empty()

	var required_rank := 0
	if config.uses_sequential_ranks():
		required_rank = int(public_state.get("sequential_next_rank", 1))
	else:
		required_rank = int(public_state.get("current_declared_rank", 0))

	# Free-rank lead (INDIAN_FREE_RANK or CUSTOM with no active rank).
	if required_rank == 0:
		return _choose_free_rank_lead(hand, max_cards, personality, active_rng)

	# Following an active rank (or sequential turn).
	var matching: Array = []
	var non_matching: Array = []
	for card in hand:
		if int(card["rank"]) == required_rank:
			matching.append(card)
		else:
			non_matching.append(card)

	if not matching.is_empty():
		var chosen_ids: Array[int] = []
		var truthful_take := mini(matching.size(), max_cards)
		for i in range(truthful_take):
			chosen_ids.append(int(matching[i]["instance_id"]))

		# Aggressive bots occasionally slip 1 extra non-matching card on larger hands.
		if (
			personality == Personality.AGGRESSIVE
			and chosen_ids.size() < max_cards
			and non_matching.size() >= 2
			and hand.size() >= 6
			and active_rng.randf() < 0.16
		):
			chosen_ids.append(int(non_matching[0]["instance_id"]))

		return {
			"action": "play",
			"instance_ids": chosen_ids,
			"declared_rank": required_rank,
		}

	# Bot does not hold the required rank.
	if can_pass:
		var bluff_prob := _pass_vs_bluff_probability(hand.size(), int(public_state.get("center_pile_count", 0)), personality)
		if active_rng.randf() >= bluff_prob:
			return {"action": "pass"}

	# Must bluff (or chose to bluff).
	var bluff_count := 1
	if (
		personality == Personality.AGGRESSIVE
		and hand.size() >= 5
		and max_cards >= 2
		and active_rng.randf() < 0.35
	):
		bluff_count = 2
	elif (
		personality == Personality.UNPREDICTABLE
		and hand.size() >= 7
		and max_cards >= 2
		and active_rng.randf() < 0.20
	):
		bluff_count = 2

	bluff_count = mini(bluff_count, mini(max_cards, hand.size()))
	var bluff_ids: Array[int] = []
	var shuffled := hand.duplicate()
	_shuffle_array(shuffled, active_rng)
	for i in range(bluff_count):
		bluff_ids.append(int(shuffled[i]["instance_id"]))

	return {
		"action": "play",
		"instance_ids": bluff_ids,
		"declared_rank": required_rank,
	}


static func _choose_free_rank_lead(
	hand: Array,
	max_cards: int,
	personality: int,
	rng: RandomNumberGenerator
) -> Dictionary:
	var by_rank: Dictionary = {}
	for card in hand:
		var r: int = int(card["rank"])
		if not by_rank.has(r):
			by_rank[r] = []
		(by_rank[r] as Array).append(card)

	var best_rank := int(hand[0]["rank"])
	var best_count := 0
	var ranked_keys: Array = by_rank.keys()
	ranked_keys.sort()
	for r in ranked_keys:
		var group: Array = by_rank[r]
		if group.size() > best_count:
			best_count = group.size()
			best_rank = int(r)

	# Aggressive bots occasionally lead a bold bluff when holding larger hands.
	if (
		personality == Personality.AGGRESSIVE
		and hand.size() >= 5
		and by_rank.size() >= 2
		and rng.randf() < 0.22
	):
		var bluff_rank := 1
		for candidate_rank in range(1, 14):
			if not by_rank.has(candidate_rank):
				bluff_rank = candidate_rank
				break
		if by_rank.has(bluff_rank):
			bluff_rank = (best_rank % 13) + 1

		var bluff_take := mini(2 if (max_cards >= 2 and rng.randf() < 0.45) else 1, mini(max_cards, hand.size()))
		var pool := hand.duplicate()
		_shuffle_array(pool, rng)
		var bluff_ids: Array[int] = []
		for i in range(bluff_take):
			bluff_ids.append(int(pool[i]["instance_id"]))
		return {
			"action": "play",
			"instance_ids": bluff_ids,
			"declared_rank": bluff_rank,
		}

	var best_group: Array = by_rank[best_rank]
	var take := mini(best_group.size(), max_cards)
	var ids: Array[int] = []
	for i in range(take):
		ids.append(int(best_group[i]["instance_id"]))

	return {
		"action": "play",
		"instance_ids": ids,
		"declared_rank": best_rank,
	}


static func _pass_vs_bluff_probability(hand_size: int, pile_count: int, personality: int) -> float:
	var prob := 0.24
	match personality:
		Personality.CAUTIOUS:
			prob = 0.12
		Personality.AGGRESSIVE:
			prob = 0.42
		Personality.UNPREDICTABLE:
			prob = 0.26

	if hand_size <= 2:
		prob += 0.30
	if pile_count >= 6:
		prob -= 0.16
	return clampf(prob, 0.05, 0.85)


static func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
