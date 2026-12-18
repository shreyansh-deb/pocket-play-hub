extends SceneTree
## Headless strategic bot AI verification suite (PRD Section 6 acceptance criteria).
## Verifies mathematical catches, pass-then-play contradiction, cumulative math traps,
## BotMemory reputation/cooldown, and 12 full 4-player simulated matches.

const BluffConfigScript := preload("res://games/bluff/core/BluffConfig.gd")
const BluffEngineScript := preload("res://games/bluff/core/BluffEngine.gd")
const BluffBotAIScript := preload("res://games/bluff/ai/BluffBotAI.gd")
const BotMemoryScript := preload("res://games/bluff/ai/BotMemory.gd")

const MAX_TURNS := 2200

var _passed: int = 0
var _failed: int = 0

# Aggregate simulation metrics across the 12-match suite
var _sim_matches_finished: int = 0
var _sim_total_plays: int = 0
var _sim_total_bluffs: int = 0
var _sim_free_zero_match_turns: int = 0
var _sim_free_zero_match_passes: int = 0
var _sim_total_bluff_calls: int = 0
var _sim_bluffs_caught: int = 0


func _init() -> void:
	_run_all()
	print("[BOT TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _run_all() -> void:
	_test_mathematical_impossibility_calls()
	_test_cumulative_pile_calls()
	_test_pass_then_play_trap()
	_test_bot_memory_reputation_and_cooldown()

	var scenarios := [
		{"name": "1-deck Free-Rank #1", "cfg": BluffConfigScript.create_indian_free_rank(1), "seed": 1001},
		{"name": "1-deck Free-Rank #2", "cfg": BluffConfigScript.create_indian_free_rank(1), "seed": 1002},
		{"name": "1-deck Free-Rank #3", "cfg": BluffConfigScript.create_indian_free_rank(1), "seed": 1003},
		{"name": "1-deck Free-Rank #4", "cfg": BluffConfigScript.create_indian_free_rank(1), "seed": 1004},
		{"name": "2-deck Free-Rank #1", "cfg": BluffConfigScript.create_indian_free_rank(2), "seed": 2001},
		{"name": "2-deck Free-Rank #2", "cfg": BluffConfigScript.create_indian_free_rank(2), "seed": 2002},
		{"name": "2-deck Free-Rank #3", "cfg": BluffConfigScript.create_indian_free_rank(2), "seed": 2003},
		{"name": "2-deck Free-Rank #4", "cfg": BluffConfigScript.create_indian_free_rank(2), "seed": 2004},
		{"name": "1-deck Sequential #1", "cfg": BluffConfigScript.create_sequential_a_to_k(1), "seed": 3001},
		{"name": "1-deck Sequential #2", "cfg": BluffConfigScript.create_sequential_a_to_k(1), "seed": 3002},
		{"name": "2-deck Sequential #1", "cfg": BluffConfigScript.create_sequential_a_to_k(2), "seed": 4001},
		{"name": "2-deck Sequential #2", "cfg": BluffConfigScript.create_sequential_a_to_k(2), "seed": 4002},
	]
	print("-- Simulation: 12 full 4-player strategic AI matches --")
	for sc in scenarios:
		_simulate_ai_match(sc["name"], sc["cfg"], int(sc["seed"]))

	var pass_disc_rate := (float(_sim_free_zero_match_passes) / float(maxi(1, _sim_free_zero_match_turns))) * 100.0
	var bluff_rate := (float(_sim_total_bluffs) / float(maxi(1, _sim_total_plays))) * 100.0
	var catch_acc := (float(_sim_bluffs_caught) / float(maxi(1, _sim_total_bluff_calls))) * 100.0
	print("[REALISM METRICS] matches=%d/12 plays=%d bluffs=%d (%.1f%%) free_0match_pass=%d/%d (%.1f%%) bluff_calls=%d caught=%d (%.1f%%)" % [
		_sim_matches_finished,
		_sim_total_plays,
		_sim_total_bluffs,
		bluff_rate,
		_sim_free_zero_match_passes,
		_sim_free_zero_match_turns,
		pass_disc_rate,
		_sim_total_bluff_calls,
		_sim_bluffs_caught,
		catch_acc,
	])

	_assert(_sim_matches_finished == 12, "12/12 matches completed within turn cap")
	_assert(pass_disc_rate >= 35.0, "Free-Rank 0-match pass discipline %.1f%% >= 35%%" % pass_disc_rate)
	_assert(bluff_rate >= 12.0 and bluff_rate <= 45.0, "Realistic bluff rate %.1f%% in [12%%, 45%%]" % bluff_rate)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("ASSERT FAILED: %s" % msg)
		print("FAIL: ", msg)


func _test_mathematical_impossibility_calls() -> void:
	print("-- Test: 100% mathematical impossibility bluff call --")
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var bot_hand := [
		{"instance_id": 12, "rank": 13, "suit": 0},
		{"instance_id": 25, "rank": 13, "suit": 1},
		{"instance_id": 38, "rank": 13, "suit": 2},
	]
	var pub := {
		"is_finished": false,
		"player_order": [1, 2, 3, 4],
		"hand_counts": {1: 5, 2: 3, 3: 6, 4: 4},
		"player_hand_counts": {1: 5, 2: 3, 3: 6, 4: 4},
		"center_pile_count": 2,
		"pile_count": 2,
		"pending_winner_id": -1,
		"passes_since_last_play": [],
		"passed_players_this_round": [],
		"last_play": {"player_id": 1, "declared_rank": 13, "count": 2},
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for p in [BluffBotAIScript.Personality.CAUTIOUS, BluffBotAIScript.Personality.AGGRESSIVE, BluffBotAIScript.Personality.UNPREDICTABLE]:
		var called := BluffBotAIScript.choose_bluff_call(2, bot_hand, pub, cfg1, p, rng)
		_assert(called, "Personality %d calls 100%% on 3+2>4 Kings" % p)


func _test_cumulative_pile_calls() -> void:
	print("-- Test: Cumulative active-rank pile & per-player play detection --")
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var eng := BluffEngineScript.new()
	eng.setup_match([1, 2, 3], cfg1, 888)
	var h1 := eng.get_player_hand(1)
	var h2 := eng.get_player_hand(2)
	var h3 := eng.get_player_hand(3)
	eng.play_cards(1, [h1[0]["instance_id"], h1[1]["instance_id"]], 13)
	eng.play_cards(2, [h2[0]["instance_id"]], 13)
	eng.play_cards(3, [h3[0]["instance_id"]], 13)
	eng.play_cards(1, [h1[2]["instance_id"]], 13)
	var pub := eng.get_public_state()
	_assert(int(pub.get("active_rank_pile_count", 0)) == 5, "Engine tracks active_rank_pile_count=5")
	_assert(int(pub.get("player_claimed_this_round", {}).get(1, 0)) == 3, "Engine tracks P1 player_claimed_this_round=3")

	var bot_hand_2_kings := [
		{"instance_id": 500, "rank": 13, "suit": 0},
		{"instance_id": 501, "rank": 13, "suit": 1},
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for p in [BluffBotAIScript.Personality.CAUTIOUS, BluffBotAIScript.Personality.AGGRESSIVE, BluffBotAIScript.Personality.UNPREDICTABLE]:
		var must_call := BluffBotAIScript.choose_bluff_call(2, bot_hand_2_kings, pub, cfg1, p, rng)
		_assert(must_call, "Personality %d calls 100%% when accused claimed (3) + bot (2) > 4" % p)

	var balloon_pub := {
		"is_finished": false,
		"player_order": [1, 2, 3, 4],
		"hand_counts": {1: 6, 2: 6, 3: 6, 4: 6},
		"player_hand_counts": {1: 6, 2: 6, 3: 6, 4: 6},
		"center_pile_count": 6,
		"pile_count": 6,
		"active_rank_pile_count": 6,
		"player_claimed_this_round": {1: 2, 3: 2, 4: 2},
		"pending_winner_id": -1,
		"passes_since_last_play": [],
		"passed_players_this_round": [],
		"last_play": {"player_id": 3, "declared_rank": 13, "count": 2},
	}
	var calls := 0
	for _trial in range(40):
		if BluffBotAIScript.choose_bluff_call(2, bot_hand_2_kings, balloon_pub, cfg1, BluffBotAIScript.Personality.CAUTIOUS, rng):
			calls += 1
	_assert(calls >= 30, "Nova (Calculated) sharply escalates on ballooning 1-deck pile (called %d/40)" % calls)


func _test_pass_then_play_trap() -> void:
	print("-- Test: Pass-then-play contradiction trap --")
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var eng := BluffEngineScript.new()
	eng.setup_match([1, 2, 3], cfg1, 612)
	var h1 := eng.get_player_hand(1)
	var h2 := eng.get_player_hand(2)
	var h3 := eng.get_player_hand(3)

	# P1 leads 7, P2 passes on 7, P3 follows 7, P1 plays 7, P2 now plays 7 (contradiction!)
	eng.play_cards(1, [h1[0]["instance_id"]], 7)
	eng.pass_turn(2)
	var pub_after_pass := eng.get_public_state()
	_assert((pub_after_pass.get("passed_players_this_round", []) as Array).has(2), "Engine records P2 in passed_players_this_round")

	eng.play_cards(3, [h3[0]["instance_id"]], 7)
	eng.play_cards(1, [h1[1]["instance_id"]], 7)
	eng.play_cards(2, [h2[0]["instance_id"]], 7)
	var pub := eng.get_public_state()
	_assert((pub.get("passed_players_this_round", []) as Array).has(2), "P2 remains in passed_players_this_round across subsequent plays before clear")

	var rng := RandomNumberGenerator.new()
	rng.seed = 444
	for p in [BluffBotAIScript.Personality.CAUTIOUS, BluffBotAIScript.Personality.AGGRESSIVE, BluffBotAIScript.Personality.UNPREDICTABLE]:
		var must_call := BluffBotAIScript.choose_bluff_call(3, eng.get_player_hand(3), pub, cfg1, p, rng)
		_assert(must_call, "Personality %d catches P2 100%% on pass-then-play contradiction" % p)


func _test_bot_memory_reputation_and_cooldown() -> void:
	print("-- Test: BotMemory reputation, cooldown, & cleared-card tracking --")
	var mem := BotMemoryScript.new(2, 0.90)
	mem.record_self_play([{"rank": 10}, {"rank": 10}])
	mem.on_pile_cleared()
	_assert(absf(mem.get_known_cleared(10) - 1.8) < 0.01, "BotMemory adds self-played cards on clear scaled by accuracy")

	mem.on_bluff_resolved(3, 2, true) # bot 2 caught lying
	_assert(mem.self_caught_cooldown == 2, "Caught lying sets self_caught_cooldown=2")
	_assert(absf(mem.get_reputation(2) - 0.22) < 0.01, "Caught lying increases reputation by +0.22")

	mem.on_bluff_resolved(3, 1, false) # truthful check (also decays prior rep by 0.85x)
	_assert(mem.self_caught_cooldown == 1, "Next bluff resolution decrements cooldown to 1")
	_assert(absf(mem.get_reputation(1) - (-0.16)) < 0.01, "Proven truthful shifts reputation by -0.16")

	mem.on_pile_cleared()
	_assert(mem.self_caught_cooldown == 0, "Pile clear decrements cooldown to 0")
	_assert(absf(mem.get_reputation(2) - 0.22 * 0.85 * 0.85) < 0.01, "Round decays reputation by 0.85x")


func _simulate_ai_match(label: String, cfg: BluffConfig, match_seed: int) -> void:
	var eng := BluffEngineScript.new()
	var player_ids: Array[int] = [1, 2, 3, 4]
	var setup_res := eng.setup_match(player_ids, cfg, match_seed)
	_assert(setup_res.get("ok", false), "%s: setup ok" % label)

	var personalities := {
		1: BluffBotAIScript.Personality.CAUTIOUS,     # Nova
		2: BluffBotAIScript.Personality.AGGRESSIVE,   # Raze
		3: BluffBotAIScript.Personality.UNPREDICTABLE,# Koi
		4: BluffBotAIScript.Personality.CAUTIOUS,     # Nova
	}
	var memories: Dictionary = {}
	for pid in player_ids:
		var pers := int(personalities[pid])
		var acc := float(BluffBotAIScript.get_profile(pers)["memory_accuracy"])
		var m := BotMemoryScript.new(pid, acc)
		m.reset_from_public_state(pid, acc, eng.get_public_state())
		memories[pid] = m

	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed + 5000

	var expected_total := cfg.sanitized_deck_count() * 52
	var steps := 0
	var plays_in_match := 0
	var bluffs_in_match := 0
	var bluff_calls := 0
	var caught_in_match := 0
	var illegal_moves := 0
	var check_bluff_after_play := false
	var is_free_rank := not cfg.uses_sequential_ranks()

	while not eng.is_finished and steps < MAX_TURNS:
		steps += 1
		var pub := eng.get_public_state()
		_assert(_sum_cards(pub) == expected_total, "%s step %d card conservation (%d)" % [label, steps, expected_total])

		var challenged := false
		var last_play: Dictionary = pub.get("last_play", {})
		if check_bluff_after_play and not last_play.is_empty():
			check_bluff_after_play = false
			var accused_id: int = int(last_play.get("player_id", -1))
			for pid in player_ids:
				if pid == accused_id:
					continue
				if cfg.bluff_caller_mode == BluffConfigScript.BluffCallerMode.NEXT_PLAYER_ONLY and pid != eng.get_current_player_id():
					continue
				var b_hand := eng.get_player_hand(pid)
				if BluffBotAIScript.choose_bluff_call(pid, b_hand, pub, cfg, int(personalities[pid]), rng, memories[pid]):
					var call_res := eng.call_bluff(pid)
					if not call_res.get("ok", false):
						illegal_moves += 1
					else:
						var wb := bool(call_res.get("was_bluff", false))
						if wb:
							caught_in_match += 1
						for m_var in memories.values():
							(m_var as BotMemory).on_bluff_resolved(pid, accused_id, wb)
					_assert(call_res.get("ok", false), "%s step %d call_bluff by P%d valid: %s" % [label, steps, pid, str(call_res)])
					bluff_calls += 1
					challenged = true
					break

		if challenged:
			continue

		var curr_pid := eng.get_current_player_id()
		var hand := eng.get_player_hand(curr_pid)
		var req_rank := int(pub.get("current_declared_rank", 0))
		var has_match_before := false
		if is_free_rank and req_rank > 0 and int(pub.get("pending_winner_id", -1)) == -1 and cfg.allow_pass:
			for c in hand:
				if int(c["rank"]) == req_rank:
					has_match_before = true
					break
			if not has_match_before:
				_sim_free_zero_match_turns += 1

		var decision := BluffBotAIScript.choose_turn_action(curr_pid, hand, pub, cfg, int(personalities[curr_pid]), rng, memories[curr_pid])
		var action := str(decision.get("action", "pass"))
		var step_res: Dictionary
		if action == "play":
			var raw_ids: Array = decision.get("instance_ids", [])
			var ids: Array[int] = []
			for cid in raw_ids:
				ids.append(int(cid))
			var d_rank := int(decision.get("declared_rank", 1))
			step_res = eng.play_cards(curr_pid, ids, d_rank)
			if step_res.get("ok", false):
				plays_in_match += 1
				var actual_cards: Array = eng.last_play.get("cards", [])
				(memories[curr_pid] as BotMemory).record_self_play(actual_cards)
				var is_bluff := false
				for ac in actual_cards:
					if int(ac.rank) != d_rank:
						is_bluff = true
						break
				if is_bluff:
					bluffs_in_match += 1
			check_bluff_after_play = step_res.get("ok", false)
		else:
			if is_free_rank and req_rank > 0 and not has_match_before and int(pub.get("pending_winner_id", -1)) == -1 and cfg.allow_pass:
				_sim_free_zero_match_passes += 1
			step_res = eng.pass_turn(curr_pid)
			if step_res.get("ok", false) and bool(step_res.get("pile_cleared", false)):
				for m_var in memories.values():
					(m_var as BotMemory).on_pile_cleared()
			check_bluff_after_play = false

		if not step_res.get("ok", false):
			illegal_moves += 1
		_assert(step_res.get("ok", false), "%s step %d %s by P%d valid: %s" % [label, steps, action, curr_pid, str(step_res)])

	var final_pub := eng.get_public_state()
	_assert(_sum_cards(final_pub) == expected_total, "%s final card conservation" % label)
	_assert(eng.is_finished, "%s finished within %d steps (took %d)" % [label, MAX_TURNS, steps])
	_assert(player_ids.has(eng.winner_id), "%s valid winner_id=%d" % [label, eng.winner_id])
	_assert(illegal_moves == 0, "%s had 0 illegal moves" % label)

	if eng.is_finished:
		_sim_matches_finished += 1
	_sim_total_plays += plays_in_match
	_sim_total_bluffs += bluffs_in_match
	_sim_total_bluff_calls += bluff_calls
	_sim_bluffs_caught += caught_in_match

	var m_bluff_pct := (float(bluffs_in_match) / float(maxi(1, plays_in_match))) * 100.0
	print("  OK %-22s winner=P%d turns=%d plays=%d bluffs=%.1f%% calls=%d caught=%d" % [
		label,
		eng.winner_id,
		eng.turn_number,
		plays_in_match,
		m_bluff_pct,
		bluff_calls,
		caught_in_match,
	])


func _sum_cards(pub: Dictionary) -> int:
	var total := int(pub.get("center_pile_count", 0)) + int(pub.get("discard_pile_count", 0))
	var hc: Dictionary = pub.get("hand_counts", {})
	for pid in hc.keys():
		total += int(hc[pid])
	return total
