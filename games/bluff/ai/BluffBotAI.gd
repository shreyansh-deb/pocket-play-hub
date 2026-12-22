class_name BluffBotAI
extends RefCounted
## Bluff Bot AI v3.0 — Strict Zero-Peeking Sandbox, Short-Term Turn Memory,
## Fair Suspicion Scoring, and Active Bluffing (pure bluffs + mixed-truth padding).
## Accepts ONLY BotObservation (public info + this bot's own hand) and isolated BotMemory.

enum Personality {
	CAUTIOUS,     # Nova (Sharp Card Counter)
	AGGRESSIVE,   # Raze (Bold Skeptic)
	UNPREDICTABLE # Koi (Opportunist)
}

static var _shared_rng: RandomNumberGenerator = null


static func personality_label(personality: int) -> String:
	match personality:
		Personality.CAUTIOUS:
			return "Card Counter"
		Personality.AGGRESSIVE:
			return "Bold Skeptic"
		Personality.UNPREDICTABLE:
			return "Opportunist"
	return "Bot"


static func get_profile(personality: int, _memory: BotMemory = null, _hand_size: int = 10) -> Dictionary:
	match personality:
		Personality.AGGRESSIVE: # Raze
			return {
				"persona": "Raze",
				"bluff_small_pile": 0.62,
				"bluff_mid_pile": 0.40,
				"bluff_high_pile": 0.18,
				"pad_chance": 0.32,
				"sneaky_chance": 0.10,
				"theta_probe": 0.26,
				"theta_certain": 0.60,
				"aggression": 0.92,
				"memory_accuracy": 1.0,
			}
		Personality.UNPREDICTABLE: # Koi
			return {
				"persona": "Koi",
				"bluff_small_pile": 0.52,
				"bluff_mid_pile": 0.34,
				"bluff_high_pile": 0.14,
				"pad_chance": 0.26,
				"sneaky_chance": 0.08,
				"theta_probe": 0.30,
				"theta_certain": 0.64,
				"aggression": 0.82,
				"memory_accuracy": 1.0,
			}
		_: # Nova
			return {
				"persona": "Nova",
				"bluff_small_pile": 0.44,
				"bluff_mid_pile": 0.28,
				"bluff_high_pile": 0.10,
				"pad_chance": 0.22,
				"sneaky_chance": 0.06,
				"theta_probe": 0.34,
				"theta_certain": 0.66,
				"aggression": 0.78,
				"memory_accuracy": 1.0,
			}


static func _get_rng(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	if _shared_rng == null:
		_shared_rng = RandomNumberGenerator.new()
		_shared_rng.randomize()
	return _shared_rng


static func compute_suspicion(
	obs: Dictionary,
	personality: int,
	memory: BotMemory
) -> Dictionary:
	var lp: Dictionary = obs.get("last_play", {})
	var actor_seat := int(lp.get("seat", lp.get("player_id", -1)))
	var claimed_r := int(lp.get("claimed_rank", lp.get("declared_rank", -1)))
	var k := int(lp.get("count", 0))
	var was_free_lead := bool(lp.get("was_free_lead", false))
	var num_decks := maxi(1, int(obs.get("num_decks", 1)))
	var c_max := 4 * num_decks
	var pile_count := int(obs.get("pile_count", 0))
	var own_hand: Array = obs.get("own_hand", [])
	var public_counts: Dictionary = obs.get("public_hand_counts", {})
	var actor_left := int(public_counts.get(actor_seat, public_counts.get(str(actor_seat), 4)))

	var own_r := memory.get_own_count(claimed_r)
	var pile_r := maxi(memory.get_pile_claimed(claimed_r), k)

	# Hard proof checks (immediate challenge probabilities)
	if own_r + k > c_max:
		return {"hard_proof": true, "proof_prob": 1.00, "suspicion": 1.0, "reason": "impossible_single_play"}
	if own_r + pile_r > c_max:
		return {"hard_proof": true, "proof_prob": 0.98, "suspicion": 1.0, "reason": "impossible_pile_count"}
	if actor_left == 0:
		return {"hard_proof": true, "proof_prob": 0.96, "suspicion": 1.0, "reason": "winning_play_guard"}

	# Fair suspicion score S in [0.0, 1.0]
	var s_base := 0.18
	if k == 1:
		s_base = 0.13 if was_free_lead else 0.18
	elif k == 2:
		s_base = 0.20
	elif k == 3:
		s_base = 0.30
	else:
		s_base = 0.45

	var unseen := maxi(1, c_max - own_r)
	var rho := float(pile_r) / float(unseen)
	var s_depletion := 0.35 * pow(maxf(0.0, rho), 1.6) + 0.12 * (float(own_r) / float(num_decks))

	var rec := memory.get_recent_claims(actor_seat, claimed_r)
	var rec_turns := int(rec.get("turns", 0))
	var rec_cards := int(rec.get("cards", 0))
	var s_repeat := 0.0
	if rec_turns >= 3:
		s_repeat += 0.34
	elif rec_turns == 2:
		s_repeat += 0.16
	if rec_cards >= 3 * num_decks:
		s_repeat += 0.15

	var s_contradiction := 0.48 if memory.has_passed_on_rank(actor_seat, claimed_r) else 0.0

	var s_pressure := 0.0
	if actor_left >= 1 and actor_left <= 2:
		s_pressure = 0.22
	elif actor_left == 3:
		s_pressure = 0.10

	var r_pile := 0.0
	if pile_count > 4:
		r_pile = clampf(float(pile_count - 4) * 0.032, 0.0, 0.28)
		if own_hand.size() >= 14:
			r_pile *= 0.5

	var trust := memory.get_actor_trust(actor_seat)
	var total_s := clampf(s_base + s_depletion + s_repeat + s_contradiction + s_pressure + trust - r_pile, 0.0, 1.0)
	var profile := get_profile(personality, memory, own_hand.size())
	return {
		"hard_proof": false,
		"proof_prob": 0.0,
		"suspicion": total_s,
		"theta_probe": float(profile["theta_probe"]),
		"theta_certain": float(profile["theta_certain"]),
		"aggression": float(profile["aggression"]),
		"strong_evidence": (s_contradiction > 0.0 or rec_turns >= 3),
		"rec_turns": rec_turns,
		"s_contradiction": s_contradiction,
		"reason": "score",
	}


static func choose_bluff_call_from_observation(
	obs: Dictionary,
	personality: int,
	rng: RandomNumberGenerator = null,
	memory: BotMemory = null
) -> bool:
	if bool(obs.get("is_finished", false)):
		return false
	var bot_id := int(obs.get("bot_id", -1))
	var lp: Dictionary = obs.get("last_play", {})
	var actor_seat := int(lp.get("seat", lp.get("player_id", -1)))
	var claimed_r := int(lp.get("claimed_rank", lp.get("declared_rank", -1)))
	var k := int(lp.get("count", 0))
	if actor_seat == -1 or actor_seat == bot_id or claimed_r < 1 or claimed_r > 13 or k <= 0:
		return false

	# Respect NEXT_PLAYER_ONLY rule
	var caller_mode := int(obs.get("bluff_caller_mode", BluffConfig.BluffCallerMode.ANYONE))
	if caller_mode == BluffConfig.BluffCallerMode.NEXT_PLAYER_ONLY:
		var passes: Array = obs.get("passes_since_last_play", [])
		if not passes.is_empty():
			return false
		var order: Array = obs.get("player_order", [])
		var actor_idx := order.find(actor_seat)
		if actor_idx == -1 or order.is_empty():
			return false
		if bot_id != int(order[(actor_idx + 1) % order.size()]):
			return false

	var mem := memory if memory != null else BotMemory.new(bot_id, 1.0)
	mem.sync_from_observation(obs)

	var active_rng := _get_rng(rng)
	var eval := compute_suspicion(obs, personality, mem)
	if bool(eval["hard_proof"]):
		return active_rng.randf() < float(eval["proof_prob"])

	# In forced-rank Sequential mode (no pass-clear), let 1-3 card piles form unless hard proof,
	# pass contradiction, or 3rd repeated claim triggers.
	var uses_seq := bool(obs.get("uses_sequential", false))
	var pile_count := int(obs.get("pile_count", 0))
	var strong_evidence := bool(eval.get("strong_evidence", false))
	if uses_seq and pile_count <= 3 and k == 1 and not strong_evidence:
		return false

	var s := float(eval["suspicion"])
	var theta_certain := float(eval["theta_certain"])
	var theta_probe := float(eval["theta_probe"])
	var aggression := float(eval["aggression"])

	# Normalize soft non-proof probabilities for multi-bot tables so 3 bots don't compound to ~85%.
	var order: Array = obs.get("player_order", [])
	var other_seats := maxi(1, order.size() - 1) if caller_mode == BluffConfig.BluffCallerMode.ANYONE else 1
	var soft_scale := clampf(1.0 / float(other_seats), 0.30, 1.0)

	if s >= theta_certain:
		if strong_evidence:
			return true
		return active_rng.randf() < clampf(0.28 * (1.0 if other_seats >= 2 else 2.5), 0.25, 0.90)
	if s >= theta_probe:
		var prob := smoothstep(theta_probe, theta_certain, s) * aggression * soft_scale
		return active_rng.randf() < prob
	return false


static func choose_turn_action_from_observation(
	obs: Dictionary,
	personality: int,
	rng: RandomNumberGenerator = null,
	memory: BotMemory = null
) -> Dictionary:
	var own_hand: Array = obs.get("own_hand", [])
	if own_hand.is_empty():
		return {"action": "pass", "pace": "routine"}
	if int(obs.get("pending_winner_id", -1)) != -1:
		return {"action": "pass", "pace": "routine"}

	var bot_id := int(obs.get("bot_id", -1))
	var mem := memory if memory != null else BotMemory.new(bot_id, 1.0)
	mem.sync_from_observation(obs)

	var active_rng := _get_rng(rng)
	var profile := get_profile(personality, mem, own_hand.size())
	var max_cards := mini(maxi(1, int(obs.get("max_cards_per_turn", 4))), own_hand.size())
	var num_decks := maxi(1, int(obs.get("num_decks", 1)))
	var c_max := 4 * num_decks
	var lp: Dictionary = obs.get("last_play", {})
	var can_pass := bool(obs.get("allow_pass", true)) and not lp.is_empty()
	var pile_count := int(obs.get("pile_count", 0))
	var uses_seq := bool(obs.get("uses_sequential", false))
	var active_rank := int(obs.get("active_rank", -1))
	var next_seq_rank := int(obs.get("sequential_next_rank", -1))

	# Branch 1: Free Lead
	if active_rank <= 0:
		return _choose_free_lead(own_hand, max_cards, c_max, mem, active_rng, next_seq_rank if uses_seq else -1)

	# Branch 2: Follow-up on required rank R
	var req_rank := active_rank
	var by_rank := _group_by_rank(own_hand)
	var matching: Array = by_rank.get(req_rank, [])
	var pile_claimed_r := mem.get_pile_claimed(req_rank)
	var protected_seq := (next_seq_rank if uses_seq else -1)
	var junk_pool := _build_junk_candidates(own_hand, by_rank, req_rank, protected_seq, active_rng)

	# Sub-case 2A: Bot holds M >= 1 real copies of R
	if not matching.is_empty():
		var m := matching.size()
		var real_take := mini(m, max_cards)
		var roll := active_rng.randf()
		var pad_chance := float(profile["pad_chance"]) * (0.25 if uses_seq else 1.0)
		var sneaky_chance := 0.0 if uses_seq else float(profile["sneaky_chance"])

		# Sneaky 1-card bluff (hold real Rs, slip 1 junk card when pile_count <= 4)
		if (
			pile_count <= 4
			and not junk_pool.is_empty()
			and pile_claimed_r + 1 <= c_max
			and roll < sneaky_chance
		):
			return {
				"action": "play",
				"instance_ids": [int(junk_pool[0]["instance_id"])],
				"declared_rank": req_rank,
				"pace": "deliberate",
			}

		# Mixed-truth padding bluff (1..M real copies + 1 isolated junk card)
		if (
			not junk_pool.is_empty()
			and real_take + 1 <= max_cards
			and pile_claimed_r + real_take + 1 <= c_max
			and roll < sneaky_chance + pad_chance
		):
			var ids_pad: Array[int] = []
			for i in range(real_take):
				ids_pad.append(int(matching[i]["instance_id"]))
			ids_pad.append(int(junk_pool[0]["instance_id"]))
			return {
				"action": "play",
				"instance_ids": ids_pad,
				"declared_rank": req_rank,
				"pace": "deliberate",
			}

		# Pure truth (1..min(M, max_cards) real copies)
		var ids_truth: Array[int] = []
		for i in range(real_take):
			ids_truth.append(int(matching[i]["instance_id"]))
		return {
			"action": "play",
			"instance_ids": ids_truth,
			"declared_rank": req_rank,
			"pace": "routine",
		}

	# Sub-case 2B: Bot holds M == 0 real copies of R
	var remaining_legal := c_max - pile_claimed_r
	var is_desperate := own_hand.size() <= 2
	if can_pass:
		# Anti-suicide guard: never bluff past c_max unless desperate
		if remaining_legal <= 0 and not is_desperate:
			return {"action": "pass", "pace": "routine"}
		var bluff_prob := 0.0
		if is_desperate:
			bluff_prob = 0.70
		elif pile_count <= 4:
			bluff_prob = float(profile["bluff_small_pile"]) * (0.75 if uses_seq else 1.0)
		elif pile_count <= 8:
			bluff_prob = float(profile["bluff_mid_pile"]) * (0.65 if uses_seq else 1.0)
		else:
			bluff_prob = float(profile["bluff_high_pile"]) * (0.50 if uses_seq else 1.0)

		if active_rng.randf() >= bluff_prob:
			return {"action": "pass", "pace": "routine"}

	# Commit to bluff play (prefer 1 card, occasionally 2 when pile small and safe)
	if junk_pool.is_empty():
		return {"action": "pass", "pace": "routine"} if can_pass else {"action": "play", "instance_ids": [int(own_hand[0]["instance_id"])], "declared_rank": req_rank, "pace": "deliberate"}

	var bluff_count := 1
	if (
		pile_count <= 3
		and max_cards >= 2
		and junk_pool.size() >= 2
		and (remaining_legal >= 2 or is_desperate)
		and active_rng.randf() < 0.24
	):
		bluff_count = 2
	if not is_desperate and remaining_legal > 0:
		bluff_count = mini(bluff_count, remaining_legal)
	bluff_count = clampi(bluff_count, 1, mini(max_cards, junk_pool.size()))

	var bluff_ids: Array[int] = []
	for i in range(bluff_count):
		bluff_ids.append(int(junk_pool[i]["instance_id"]))
	return {
		"action": "play",
		"instance_ids": bluff_ids,
		"declared_rank": req_rank,
		"pace": "deliberate",
	}


static func _choose_free_lead(
	own_hand: Array,
	max_cards: int,
	c_max: int,
	mem: BotMemory,
	rng: RandomNumberGenerator,
	protected_seq_rank: int
) -> Dictionary:
	var by_rank := _group_by_rank(own_hand)
	var ranks_sorted: Array[int] = []
	for r_var in by_rank.keys():
		ranks_sorted.append(int(r_var))
	ranks_sorted.sort_custom(func(a: int, b: int) -> bool:
		var sa := (by_rank[a] as Array).size()
		var sb := (by_rank[b] as Array).size()
		if sa != sb:
			return sa > sb # prefer 2+ of a kind first
		return a < b # lowest rank tie-break
	)

	var lead_rank := ranks_sorted[0]
	var lead_group: Array = by_rank[lead_rank]
	var take := mini(lead_group.size(), max_cards)
	var junk_pool := _build_junk_candidates(own_hand, by_rank, lead_rank, protected_seq_rank, rng)
	var roll := rng.randf()

	# 68% truthful lead, 18% mixed-truth lead (1-2 real + 1 junk), 14% pure bluff lead
	if roll < 0.68:
		var ids: Array[int] = []
		for i in range(take):
			ids.append(int(lead_group[i]["instance_id"]))
		return {"action": "play", "instance_ids": ids, "declared_rank": lead_rank, "pace": "deliberate"}

	if roll < 0.86 and not junk_pool.is_empty() and max_cards >= 2:
		var real_keep := mini(take, mini(2, max_cards - 1))
		if real_keep >= 1 and real_keep + 1 <= c_max:
			var mixed_ids: Array[int] = []
			for i in range(real_keep):
				mixed_ids.append(int(lead_group[i]["instance_id"]))
			mixed_ids.append(int(junk_pool[0]["instance_id"]))
			return {"action": "play", "instance_ids": mixed_ids, "declared_rank": lead_rank, "pace": "deliberate"}

	# 14% pure bluff lead (believable rank + 1-2 isolated singletons)
	var all_junk := _build_junk_candidates(own_hand, by_rank, -1, protected_seq_rank, rng)
	if not all_junk.is_empty():
		var claim_rank := _pick_believable_bluff_rank(by_rank, mem, c_max, rng)
		var cnt := 2 if (all_junk.size() >= 2 and max_cards >= 2 and c_max >= 2 and rng.randf() < 0.30) else 1
		var bluff_ids: Array[int] = []
		for i in range(cnt):
			bluff_ids.append(int(all_junk[i]["instance_id"]))
		# Ensure at least one card lies (avoid accidentally playing a truthful card)
		var all_real := true
		for i in range(cnt):
			if int(all_junk[i]["rank"]) != claim_rank:
				all_real = false
				break
		if all_real:
			claim_rank = ((claim_rank) % 13) + 1
		return {"action": "play", "instance_ids": bluff_ids, "declared_rank": claim_rank, "pace": "deliberate"}

	var fallback_ids: Array[int] = []
	for i in range(take):
		fallback_ids.append(int(lead_group[i]["instance_id"]))
	return {"action": "play", "instance_ids": fallback_ids, "declared_rank": lead_rank, "pace": "deliberate"}


static func _build_junk_candidates(
	own_hand: Array,
	by_rank: Dictionary,
	exclude_rank: int,
	protected_seq_rank: int,
	rng: RandomNumberGenerator
) -> Array:
	var singletons: Array = []
	var pairs: Array = []
	var protected_cards: Array = []
	var big_sets: Array = []
	for card in own_hand:
		var r := int(card["rank"])
		if r == exclude_rank:
			continue
		var grp_sz := (by_rank.get(r, []) as Array).size()
		if r == protected_seq_rank:
			protected_cards.append(card)
		elif grp_sz == 1:
			singletons.append(card)
		elif grp_sz == 2:
			pairs.append(card)
		else:
			big_sets.append(card)
	_shuffle_array(singletons, rng)
	_shuffle_array(pairs, rng)
	_shuffle_array(protected_cards, rng)
	_shuffle_array(big_sets, rng)
	var out: Array = []
	out.append_array(singletons)
	out.append_array(pairs)
	out.append_array(protected_cards)
	out.append_array(big_sets)
	return out


static func _pick_believable_bluff_rank(
	by_rank: Dictionary,
	mem: BotMemory,
	c_max: int,
	rng: RandomNumberGenerator
) -> int:
	var best: Array[int] = []
	for r in range(1, 14):
		if mem.get_own_count(r) == 0 and mem.get_pile_claimed(r) < c_max:
			best.append(r)
	if not best.is_empty():
		return best[rng.randi_range(0, best.size() - 1)]
	for r in range(1, 14):
		if not by_rank.has(r):
			return r
	return rng.randi_range(4, 10)


# Compatibility wrappers mapping legacy signatures straight through BotObservation sandbox.
static func choose_bluff_call(
	bot_id: int,
	hand: Array,
	public_state: Dictionary,
	config: BluffConfig,
	personality: int,
	rng: RandomNumberGenerator = null,
	memory: BotMemory = null
) -> bool:
	if config == null:
		return false
	var obs := _wrap_legacy_obs(bot_id, hand, public_state, config, true)
	return choose_bluff_call_from_observation(obs, personality, rng, memory)


static func choose_turn_action(
	bot_id: int,
	hand: Array,
	public_state: Dictionary,
	config: BluffConfig,
	personality: int,
	rng: RandomNumberGenerator = null,
	memory: BotMemory = null
) -> Dictionary:
	if config == null:
		return {"action": "pass", "pace": "routine"}
	var obs := _wrap_legacy_obs(bot_id, hand, public_state, config, false)
	return choose_turn_action_from_observation(obs, personality, rng, memory)


static func _wrap_legacy_obs(bot_id: int, hand: Array, public_state: Dictionary, config: BluffConfig, for_call: bool) -> Dictionary:
	var lp_src: Dictionary = public_state.get("last_play", {})
	var lp: Dictionary = {}
	if not lp_src.is_empty():
		lp = {
			"seat": int(lp_src.get("player_id", lp_src.get("seat", -1))),
			"claimed_rank": int(lp_src.get("declared_rank", lp_src.get("claimed_rank", -1))),
			"count": int(lp_src.get("count", 0)),
			"was_free_lead": bool(lp_src.get("was_free_lead", false)),
		}
	var active_r := -1
	if for_call:
		active_r = int(lp.get("claimed_rank", -1))
	elif config.uses_sequential_ranks():
		active_r = int(public_state.get("sequential_next_rank", 1))
	else:
		var cur_d := int(public_state.get("current_declared_rank", 0))
		active_r = cur_d if cur_d > 0 else -1
	var hc: Dictionary = public_state.get("player_hand_counts", public_state.get("hand_counts", {}))
	var log_src: Array = public_state.get("turn_log", [])
	return {
		"bot_id": bot_id,
		"own_hand": hand.duplicate(true),
		"active_rank": active_r,
		"sequential_next_rank": int(public_state.get("sequential_next_rank", 1)),
		"pile_count": int(public_state.get("pile_count", public_state.get("center_pile_count", 0))),
		"num_decks": config.sanitized_deck_count(),
		"max_cards_per_turn": config.sanitized_max_cards_per_turn(),
		"rule_mode": "sequential" if config.uses_sequential_ranks() else "free_rank",
		"uses_sequential": config.uses_sequential_ranks(),
		"allow_pass": config.allow_pass,
		"bluff_caller_mode": config.bluff_caller_mode,
		"player_order": (public_state.get("player_order", []) as Array).duplicate(),
		"public_hand_counts": hc.duplicate(true),
		"passes_since_last_play": (public_state.get("passes_since_last_play", []) as Array).duplicate(),
		"pending_winner_id": int(public_state.get("pending_winner_id", -1)),
		"is_finished": bool(public_state.get("is_finished", false)),
		"last_play": lp,
		"turn_log": log_src.duplicate(true),
	}


static func _group_by_rank(hand: Array) -> Dictionary:
	var by_rank: Dictionary = {}
	for card in hand:
		var r := int(card["rank"])
		if not by_rank.has(r):
			by_rank[r] = []
		(by_rank[r] as Array).append(card)
	return by_rank


static func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
