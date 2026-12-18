class_name BluffBotAI
extends RefCounted
## Strategic, strictly-fair Bluff AI with 3 distinct persona profiles, exact hypergeometric
## probability estimation, pass discipline, Trojan Horse mixing, reputation, and endgame logic.

enum Personality {
	CAUTIOUS,     # Nova (Calculated)
	AGGRESSIVE,   # Raze (Aggressive)
	UNPREDICTABLE # Koi (Adaptive / Tricky)
}

static var _shared_rng: RandomNumberGenerator = null
static var _log_factorials: PackedFloat64Array = PackedFloat64Array()


static func personality_label(personality: int) -> String:
	match personality:
		Personality.CAUTIOUS:
			return "Calculated"
		Personality.AGGRESSIVE:
			return "Aggressive"
		Personality.UNPREDICTABLE:
			return "Adaptive"
	return "Bot"


static func get_profile(personality: int, memory: BotMemory = null, hand_size: int = 10) -> Dictionary:
	match personality:
		Personality.AGGRESSIVE:
			return {
				"persona": "Raze",
				"pass_discipline": 0.42,
				"max_pure_bluff_pile": 5,
				"trojan_rate": 0.24,
				"pure_lead_bluff_rate": 0.10,
				"call_base_threshold": 0.52,
				"reputation_weight": 0.70,
				"memory_accuracy": 0.68,
			}
		Personality.UNPREDICTABLE:
			var koi_rep := memory.get_reputation(memory.bot_id) if memory != null else 0.0
			return {
				"persona": "Koi",
				"pass_discipline": 0.44 if hand_size <= 4 else 0.58,
				"max_pure_bluff_pile": 4 if koi_rep <= -0.10 else 3,
				"trojan_rate": 0.16,
				"pure_lead_bluff_rate": 0.05,
				"call_base_threshold": 0.60,
				"reputation_weight": 1.20,
				"memory_accuracy": 0.82,
			}
		_:
			return {
				"persona": "Nova",
				"pass_discipline": 0.68,
				"max_pure_bluff_pile": 2,
				"trojan_rate": 0.08,
				"pure_lead_bluff_rate": 0.02,
				"call_base_threshold": 0.68,
				"reputation_weight": 0.85,
				"memory_accuracy": 0.90,
			}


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
	rng: RandomNumberGenerator = null,
	memory: BotMemory = null
) -> bool:
	if config == null or bool(public_state.get("is_finished", false)):
		return false

	var last_play: Dictionary = public_state.get("last_play", {})
	var accused_id: int = int(last_play.get("player_id", public_state.get("last_play_player_id", -1)))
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

	var declared_rank: int = int(last_play.get("declared_rank", public_state.get("active_rank", 0)))
	var play_count: int = int(last_play.get("count", public_state.get("last_play_count", 0)))
	if declared_rank < 1 or declared_rank > 13 or play_count <= 0:
		return false

	var cards_of_rank_in_hand := 0
	for card in hand:
		if int(card["rank"]) == declared_rank:
			cards_of_rank_in_hand += 1

	var total_copies_in_match := config.sanitized_deck_count() * 4
	var claimed_map: Dictionary = public_state.get("player_claimed_this_round", public_state.get("active_rank_play_counts", {}))
	var accused_cumulative := int(claimed_map.get(accused_id, claimed_map.get(str(accused_id), play_count)))
	var passed_this_round: Array = public_state.get("passed_players_this_round", [])

	# Layer A — Deterministic 100% catches
	if cards_of_rank_in_hand + play_count > total_copies_in_match:
		return true
	if cards_of_rank_in_hand + accused_cumulative > total_copies_in_match:
		return true
	if passed_this_round.has(accused_id):
		return true

	# Layer B — Hypergeometric lie probability + table context
	var profile := get_profile(personality, memory, hand.size())
	var known_cleared_r: float = memory.get_known_cleared(declared_rank) if memory != null else 0.0
	var unknown_r: int = maxi(0, roundi(float(total_copies_in_match - cards_of_rank_in_hand) - known_cleared_r))

	var hand_counts: Dictionary = public_state.get("player_hand_counts", public_state.get("hand_counts", {}))
	var pile_count: int = int(public_state.get("pile_count", public_state.get("center_pile_count", 0)))
	var active_rank_pile := int(public_state.get("active_rank_pile_count", pile_count))

	var other_hands_total := 0
	for pid_var in public_state.get("player_order", hand_counts.keys()):
		var pid := int(pid_var)
		if pid != bot_id:
			other_hands_total += int(hand_counts.get(pid, hand_counts.get(str(pid), 0)))

	var n_unk := maxi(1, other_hands_total + pile_count)
	unknown_r = mini(unknown_r, n_unk)
	var accused_now := int(hand_counts.get(accused_id, hand_counts.get(str(accused_id), 4)))
	var n_opp := mini(accused_now + play_count, n_unk)

	var p_has := _hypergeo_at_least(n_unk, unknown_r, n_opp, play_count)
	var prior_lie := 1.0 - p_has
	# On an unforced Free-Rank lead, opponents actively pick a real rank from hand rather than random draw.
	var is_opening_lead := (not config.uses_sequential_ranks()) and (pile_count == play_count) and (passed_this_round.is_empty())
	if is_opening_lead:
		prior_lie *= 0.52

	var check_pile := pile_count if not config.uses_sequential_ranks() else active_rank_pile
	var crowd_boost := 0.0
	if check_pile + cards_of_rank_in_hand > total_copies_in_match:
		var overflow := (check_pile + cards_of_rank_in_hand) - total_copies_in_match
		crowd_boost = minf(0.50, 0.25 + 0.08 * float(overflow))

	var is_forced_seq := config.uses_sequential_ranks() or not config.allow_pass
	var pending_winner_id: int = int(public_state.get("pending_winner_id", -1))
	# In forced-rank Sequential (or no-pass), let 1-2 card piles form unless Layer A proves a lie or accused is winning.
	if is_forced_seq and pile_count <= 2 and play_count == 1 and pending_winner_id != accused_id and accused_now > 0:
		return false

	var rep := memory.get_reputation(accused_id) if memory != null else 0.0
	var rep_mode_scale := 0.55 if is_forced_seq else 1.0
	var endgame_boost := (0.08 if is_forced_seq else 0.18) if accused_now <= 2 else 0.0
	var lie_score := prior_lie + crowd_boost + (rep * float(profile["reputation_weight"]) * rep_mode_scale) + endgame_boost

	# Layer C — Risk-vs-Reward Gate
	var threshold: float = float(profile["call_base_threshold"]) + 0.035 * float(pile_count) - 0.010 * float(mini(hand.size(), 6))
	if pending_winner_id == accused_id or accused_now == 0:
		threshold = 0.22

	var active_rng := _get_rng(rng)
	threshold += active_rng.randf_range(-0.04, 0.04)
	return lie_score >= threshold


static func choose_turn_action(
	bot_id: int,
	hand: Array,
	public_state: Dictionary,
	config: BluffConfig,
	personality: int,
	rng: RandomNumberGenerator = null,
	memory: BotMemory = null
) -> Dictionary:
	if config == null or hand.is_empty():
		return {"action": "pass", "pace": "routine"}

	if int(public_state.get("pending_winner_id", -1)) != -1:
		return {"action": "pass", "pace": "routine"}

	var active_rng := _get_rng(rng)
	var profile := get_profile(personality, memory, hand.size())
	var max_cards: int = mini(config.sanitized_max_cards_per_turn(), hand.size())
	var total_copies_in_match := config.sanitized_deck_count() * 4
	var last_play: Dictionary = public_state.get("last_play", {})
	var can_pass: bool = config.allow_pass and not last_play.is_empty()
	var pile_count: int = int(public_state.get("pile_count", public_state.get("center_pile_count", 0)))
	var cooldown: int = memory.self_caught_cooldown if memory != null else 0

	var required_rank := 0
	if config.uses_sequential_ranks():
		required_rank = int(public_state.get("sequential_next_rank", 1))
	else:
		required_rank = int(public_state.get("current_declared_rank", 0))

	# Branch 1: Free Lead
	if required_rank == 0:
		return _choose_free_rank_lead(hand, max_cards, total_copies_in_match, profile, cooldown, memory, active_rng)

	# Branch 2: Following Active Rank or Sequential Turn
	var by_rank := _group_by_rank(hand)
	var matching: Array = by_rank.get(required_rank, [])
	var singleton_pool: Array = []
	var fallback_non_matching: Array = []
	for card in hand:
		var cr := int(card["rank"])
		if cr == required_rank:
			continue
		fallback_non_matching.append(card)
		if (by_rank.get(cr, []) as Array).size() == 1:
			singleton_pool.append(card)

	var claimed_map: Dictionary = public_state.get("player_claimed_this_round", public_state.get("active_rank_play_counts", {}))
	var bot_claimed := int(claimed_map.get(bot_id, claimed_map.get(str(bot_id), 0)))

	# Sub-case 2A: Bot holds >= 1 real copy of required_rank
	if not matching.is_empty():
		var real_take := mini(matching.size(), max_cards)
		var chosen_ids: Array[int] = []
		for i in range(real_take):
			chosen_ids.append(int(matching[i]["instance_id"]))

		var deck_n := config.sanitized_deck_count()
		var truth_trap := (real_take >= 2 and pile_count >= 4 * deck_n)
		var pace := "routine"
		var trojan_candidates := singleton_pool if not singleton_pool.is_empty() else (_sort_smallest_groups_first(fallback_non_matching, by_rank) if hand.size() >= 6 else [])
		if (
			not truth_trap
			and pile_count <= 3 * deck_n
			and cooldown == 0
			and not trojan_candidates.is_empty()
			and real_take + 1 <= max_cards
			and bot_claimed + real_take + 1 <= total_copies_in_match
			and active_rng.randf() < float(profile["trojan_rate"])
		):
			if singleton_pool.is_empty():
				chosen_ids.append(int(trojan_candidates[0]["instance_id"]))
			else:
				_shuffle_array(singleton_pool, active_rng)
				chosen_ids.append(int(singleton_pool[0]["instance_id"]))
			pace = "deliberate"

		return {
			"action": "play",
			"instance_ids": chosen_ids,
			"declared_rank": required_rank,
			"pace": pace,
		}

	# Sub-case 2B: Bot holds 0 real copies of required_rank
	var passed_this_round: Array = public_state.get("passed_players_this_round", [])
	var active_pile := int(public_state.get("active_rank_pile_count", pile_count))
	var check_pile := pile_count if not config.uses_sequential_ranks() else active_pile

	if can_pass:
		var viability := 0.55
		# Penalties
		viability -= 0.11 * float(maxi(0, pile_count - 1))
		if pile_count > int(profile["max_pure_bluff_pile"]):
			viability -= 0.35
		if check_pile + 1 > total_copies_in_match:
			viability -= 0.45
		if cooldown > 0:
			viability -= 0.30
		if passed_this_round.has(bot_id):
			viability -= 0.25
		if config.uses_sequential_ranks():
			viability -= 0.18
		# Bonuses
		if pile_count <= 2:
			viability += 0.18
		if hand.size() <= 3:
			viability += 0.22
		if passed_this_round.size() >= 2:
			viability += 0.12
		if hand.size() == 1:
			viability += 0.28

		if viability < float(profile["pass_discipline"]):
			return {"action": "pass", "pace": "routine"}

	# Choose singletons first over breaking existing Sets.
	var dump_pool := singleton_pool.duplicate() if not singleton_pool.is_empty() else _sort_smallest_groups_first(fallback_non_matching, by_rank)
	_shuffle_array(dump_pool, active_rng)

	var bluff_count := 1
	if pile_count <= 1 and hand.size() >= 4 and dump_pool.size() >= 2 and 2 <= max_cards and active_rng.randf() < 0.32:
		bluff_count = 2
	bluff_count = mini(bluff_count, mini(max_cards, dump_pool.size()))

	var bluff_ids: Array[int] = []
	for i in range(bluff_count):
		bluff_ids.append(int(dump_pool[i]["instance_id"]))

	return {
		"action": "play",
		"instance_ids": bluff_ids,
		"declared_rank": required_rank,
		"pace": "deliberate",
	}


static func _choose_free_rank_lead(
	hand: Array,
	max_cards: int,
	total_copies_in_match: int,
	profile: Dictionary,
	cooldown: int,
	memory: BotMemory,
	rng: RandomNumberGenerator
) -> Dictionary:
	var by_rank := _group_by_rank(hand)
	var set_ranks: Array[int] = []
	var singletons: Array = []

	for r_var in by_rank.keys():
		var r := int(r_var)
		var grp: Array = by_rank[r]
		if grp.size() >= 2:
			set_ranks.append(r)
		else:
			singletons.append(grp[0])

	if set_ranks.is_empty():
		var pool := hand.duplicate()
		_shuffle_array(pool, rng)
		# Rare pure bluff lead on singleton hand; default to playing 1 real singleton truthfully.
		if pool.size() >= 4 and rng.randf() < float(profile["pure_lead_bluff_rate"]):
			var claim_rank := _pick_plausible_bluff_rank(by_rank, total_copies_in_match, memory, rng)
			var cnt := 2 if (pool.size() >= 5 and max_cards >= 2 and rng.randf() < 0.25) else 1
			var bluff_ids: Array[int] = []
			for i in range(mini(cnt, mini(max_cards, pool.size()))):
				bluff_ids.append(int(pool[i]["instance_id"]))
			return {
				"action": "play",
				"instance_ids": bluff_ids,
				"declared_rank": claim_rank,
				"pace": "deliberate",
			}

		var honest_card: Dictionary = pool[0]
		return {
			"action": "play",
			"instance_ids": [int(honest_card["instance_id"])],
			"declared_rank": int(honest_card["rank"]),
			"pace": "deliberate",
		}

	# Score sets by size minus cleared-card staleness, keeping flexible depth near endgame
	set_ranks.sort_custom(func(a: int, b: int) -> bool:
		var sa := mini((by_rank[a] as Array).size(), max_cards)
		var sb := mini((by_rank[b] as Array).size(), max_cards)
		if sa != sb:
			return sa > sb
		var ca := memory.get_known_cleared(a) if memory != null else 0.0
		var cb := memory.get_known_cleared(b) if memory != null else 0.0
		return ca < cb
	)

	var best_rank := set_ranks[0]
	if set_ranks.size() >= 2 and hand.size() <= 5 and rng.randf() < 0.30:
		best_rank = set_ranks[1]
	var best_group: Array = by_rank[best_rank]
	var take := mini(best_group.size(), max_cards)

	# 2) Trojan Horse Lead
	var trojan_lead_pool := singletons
	if trojan_lead_pool.is_empty() and set_ranks.size() >= 2 and hand.size() >= 6:
		var smallest_rank := set_ranks[set_ranks.size() - 1]
		if smallest_rank != best_rank:
			trojan_lead_pool = by_rank[smallest_rank]
	if cooldown == 0 and not trojan_lead_pool.is_empty() and take + 1 <= max_cards and rng.randf() < float(profile["trojan_rate"]):
		_shuffle_array(trojan_lead_pool, rng)
		var trojan_ids: Array[int] = []
		for i in range(take):
			trojan_ids.append(int(best_group[i]["instance_id"]))
		trojan_ids.append(int(trojan_lead_pool[0]["instance_id"]))
		return {
			"action": "play",
			"instance_ids": trojan_ids,
			"declared_rank": best_rank,
			"pace": "deliberate",
		}

	# 3) Pure Bluff Lead
	if not singletons.is_empty() and hand.size() >= 4 and rng.randf() < float(profile["pure_lead_bluff_rate"]):
		_shuffle_array(singletons, rng)
		var claim_rank := _pick_plausible_bluff_rank(by_rank, total_copies_in_match, memory, rng)
		var pure_take := 2 if (singletons.size() >= 3 and max_cards >= 2 and rng.randf() < 0.35) else 1
		var pure_ids: Array[int] = []
		for i in range(mini(pure_take, mini(max_cards, singletons.size()))):
			pure_ids.append(int(singletons[i]["instance_id"]))
		return {
			"action": "play",
			"instance_ids": pure_ids,
			"declared_rank": claim_rank,
			"pace": "deliberate",
		}

	# 1) Default Truthful Set Lead
	var ids: Array[int] = []
	for i in range(take):
		ids.append(int(best_group[i]["instance_id"]))
	return {
		"action": "play",
		"instance_ids": ids,
		"declared_rank": best_rank,
		"pace": "deliberate",
	}


static func _pick_plausible_bluff_rank(
	by_rank: Dictionary,
	total_copies_in_match: int,
	memory: BotMemory,
	rng: RandomNumberGenerator
) -> int:
	var candidates: Array[int] = []
	for r in range(1, 14):
		var cleared := memory.get_known_cleared(r) if memory != null else 0.0
		if cleared < float(total_copies_in_match) - 0.5 and not by_rank.has(r):
			candidates.append(r)
	if not candidates.is_empty():
		return candidates[rng.randi_range(0, candidates.size() - 1)]
	return rng.randi_range(5, 10)


static func _group_by_rank(hand: Array) -> Dictionary:
	var by_rank: Dictionary = {}
	for card in hand:
		var r := int(card["rank"])
		if not by_rank.has(r):
			by_rank[r] = []
		(by_rank[r] as Array).append(card)
	return by_rank


static func _sort_smallest_groups_first(cards: Array, by_rank: Dictionary) -> Array:
	var copy := cards.duplicate()
	copy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ga := (by_rank.get(int(a["rank"]), []) as Array).size()
		var gb := (by_rank.get(int(b["rank"]), []) as Array).size()
		return ga < gb
	)
	return copy


static func _hypergeo_at_least(n_total: int, n_success: int, n_draws: int, min_k: int) -> float:
	if min_k <= 0:
		return 1.0
	if min_k > n_success or min_k > n_draws or n_total <= 0 or n_draws <= 0:
		return 0.0
	if n_draws > n_total:
		n_draws = n_total

	_ensure_log_factorials(n_total)
	var log_denom := _log_comb(n_total, n_draws)
	var sum_less := 0.0
	for x in range(min_k):
		var fail_draws := n_draws - x
		var fail_avail := n_total - n_success
		if x > n_success or fail_draws < 0 or fail_draws > fail_avail:
			continue
		var lp := _log_comb(n_success, x) + _log_comb(fail_avail, fail_draws) - log_denom
		sum_less += exp(lp)
	return clampf(1.0 - sum_less, 0.0, 1.0)


static func _ensure_log_factorials(needed_n: int) -> void:
	if _log_factorials.is_empty():
		_log_factorials.append(0.0)
	while _log_factorials.size() <= needed_n + 2:
		var idx := _log_factorials.size()
		_log_factorials.append(_log_factorials[idx - 1] + log(float(idx)))


static func _log_comb(n: int, k: int) -> float:
	if k < 0 or k > n:
		return -1e30
	return _log_factorials[n] - _log_factorials[k] - _log_factorials[n - k]


static func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
