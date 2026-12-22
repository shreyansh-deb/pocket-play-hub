extends SceneTree
## Headless Bluff Bot AI v3.0 quantitative verification suite:
## 1) Zero-Peeking Sandbox proof
## 2) 1-Card challenge rate (18%-35%) & 3rd repeated-claim catch (>= 60% with 0 copies held)
## 3) Impossible-count catch rate (>= 95%)
## 4) Active bot bluff rate (36%-48%) & 0-match follow-up pass rate (<= 65%) across 12 matches
## 5) Pass-contradiction catch rate (>= 65%)

const BluffConfigScript := preload("res://games/bluff/core/BluffConfig.gd")
const BluffEngineScript := preload("res://games/bluff/core/BluffEngine.gd")
const BluffBotAIScript := preload("res://games/bluff/ai/BluffBotAI.gd")
const BotMemoryScript := preload("res://games/bluff/ai/BotMemory.gd")
const BluffControllerScript := preload("res://games/bluff/BluffMatchController.gd")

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
var _sim_one_card_plays: int = 0
var _sim_one_card_calls: int = 0


func _init() -> void:
	_run_all()
	print("[BOT TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _run_all() -> void:
	_test_zero_peeking_sandbox()
	_test_bot_memory_v3()
	_test_impossible_count_catch_rate()
	_test_pass_contradiction_catch_rate()
	_test_repeat_claim_catch_rate()
	_test_one_card_challenge_rate()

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
	print("-- Simulation: 12 full 4-player v3.0 fair-play AI matches --")
	for sc in scenarios:
		_simulate_ai_match(sc["name"], sc["cfg"], int(sc["seed"]))

	var pass_rate := (float(_sim_free_zero_match_passes) / float(maxi(1, _sim_free_zero_match_turns))) * 100.0
	var bluff_rate := (float(_sim_total_bluffs) / float(maxi(1, _sim_total_plays))) * 100.0
	var catch_acc := (float(_sim_bluffs_caught) / float(maxi(1, _sim_total_bluff_calls))) * 100.0
	var sim_1c_rate := (float(_sim_one_card_calls) / float(maxi(1, _sim_one_card_plays))) * 100.0
	print("[REALISM METRICS] matches=%d/12 plays=%d bluffs=%d (%.1f%%) free_0match_pass=%d/%d (%.1f%%) bluff_calls=%d caught=%d (%.1f%%) sim_1card_call=%d/%d (%.1f%%)" % [
		_sim_matches_finished,
		_sim_total_plays,
		_sim_total_bluffs,
		bluff_rate,
		_sim_free_zero_match_passes,
		_sim_free_zero_match_turns,
		pass_rate,
		_sim_total_bluff_calls,
		_sim_bluffs_caught,
		catch_acc,
		_sim_one_card_calls,
		_sim_one_card_plays,
		sim_1c_rate,
	])

	_assert(_sim_matches_finished == 12, "12/12 matches completed within turn cap")
	_assert(bluff_rate >= 36.0 and bluff_rate <= 48.0, "Active bot bluff rate %.1f%% in [36%%, 48%%]" % bluff_rate)
	_assert(pass_rate <= 65.0, "Free-Rank 0-match pass rate %.1f%% <= 65%%" % pass_rate)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("ASSERT FAILED: %s" % msg)
		print("FAIL: ", msg)


func _test_zero_peeking_sandbox() -> void:
	print("-- Test 1: Zero-Peeking Sandbox proof --")
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var eng := BluffEngineScript.new()
	eng.setup_match([1, 2, 3, 4], cfg1, 1337)
	var h1 := eng.get_player_hand(1)
	eng.play_cards(1, [h1[0]["instance_id"]], 7)
	var turn_log := [{"type": "PLAY", "seat": 1, "claimed_rank": 7, "count": 1, "was_free_lead": true, "round": 1}]
	var own_hand_2 := eng.get_player_hand(2)
	var pub_a := eng.get_public_state()
	var obs_a := BluffControllerScript.build_bot_observation(2, own_hand_2, pub_a, cfg1, turn_log, true, true)
	var obs_turn_a := BluffControllerScript.build_bot_observation(2, own_hand_2, pub_a, cfg1, turn_log, true, false)

	# Verify observation exposes ZERO hidden fields
	_assert(not obs_a.has("hands") and not obs_a.has("pile_cards") and not obs_a.has("center_pile"), "BotObservation strips hidden hands and pile cards")

	# Mutate opponents' hidden hands and center_pile card identities inside BluffEngine!
	for other_pid in [1, 3, 4]:
		for card_obj in eng.hands[other_pid]:
			card_obj.rank = 13
			card_obj.suit = 3
	for pile_card in eng.center_pile:
		pile_card.rank = 12
		pile_card.suit = 2

	var pub_b := eng.get_public_state()
	var obs_b := BluffControllerScript.build_bot_observation(2, eng.get_player_hand(2), pub_b, cfg1, turn_log, true, true)
	var obs_turn_b := BluffControllerScript.build_bot_observation(2, eng.get_player_hand(2), pub_b, cfg1, turn_log, true, false)

	for p in [BluffBotAIScript.Personality.CAUTIOUS, BluffBotAIScript.Personality.AGGRESSIVE, BluffBotAIScript.Personality.UNPREDICTABLE]:
		var rng_a := RandomNumberGenerator.new()
		rng_a.seed = 4242 + p
		var rng_b := RandomNumberGenerator.new()
		rng_b.seed = 4242 + p
		var call_a := BluffBotAIScript.choose_bluff_call_from_observation(obs_a, p, rng_a, BotMemoryScript.new(2))
		var call_b := BluffBotAIScript.choose_bluff_call_from_observation(obs_b, p, rng_b, BotMemoryScript.new(2))
		_assert(call_a == call_b, "Zero-peeking call decision identical for persona %d after mutating hidden cards" % p)

		var rng_ta := RandomNumberGenerator.new()
		rng_ta.seed = 9191 + p
		var rng_tb := RandomNumberGenerator.new()
		rng_tb.seed = 9191 + p
		var act_a := BluffBotAIScript.choose_turn_action_from_observation(obs_turn_a, p, rng_ta, BotMemoryScript.new(2))
		var act_b := BluffBotAIScript.choose_turn_action_from_observation(obs_turn_b, p, rng_tb, BotMemoryScript.new(2))
		_assert(str(act_a) == str(act_b), "Zero-peeking turn decision identical for persona %d after mutating hidden cards" % p)


func _test_bot_memory_v3() -> void:
	print("-- Test 2: BotMemory v3.0 rolling window, trust clamps, & resets --")
	var mem := BotMemoryScript.new(2)
	mem.reset_from_public_state(2, 1.0, {"player_order": [1, 2, 3, 4]})
	mem.update_own_hand([{"rank": 7}, {"rank": 7}, {"rank": 9}])
	_assert(mem.get_own_count(7) == 2 and mem.get_own_count(9) == 1 and mem.get_own_count(1) == 0, "own_count tracks exact rank counts")

	var log: Array = [
		{"type": "PLAY", "seat": 1, "claimed_rank": 7, "count": 2, "was_free_lead": true},
		{"type": "PASS", "seat": 3, "active_rank": 7},
		{"type": "PLAY", "seat": 1, "claimed_rank": 7, "count": 1, "was_free_lead": false},
	]
	mem.sync_turn_log(log)
	_assert(mem.get_pile_claimed(7) == 3, "pile_claimed sums unrevealed claims (=3)")
	_assert(mem.has_passed_on_rank(3, 7), "passed_on_rank records seat 3 passing on rank 7")
	var rc := mem.get_recent_claims(1, 7)
	_assert(int(rc["turns"]) == 2 and int(rc["cards"]) == 3, "recent_rank_claims tracks {turns=2, cards=3}")

	# Caught lying trust +0.10, clamped at +0.25
	log.append({"type": "REVEAL", "actual_cards": [], "liar_seat": 1, "accused_seat": 1, "taker_seat": 1, "was_bluff": true})
	mem.sync_turn_log(log)
	_assert(mem.get_pile_claimed(7) == 0, "pile_claimed resets to 0 on REVEAL")
	_assert(is_equal_approx(mem.get_actor_trust(1), 0.10), "actor_trust +0.10 when caught lying")
	log.append({"type": "REVEAL", "actual_cards": [], "liar_seat": 1, "accused_seat": 1, "taker_seat": 1, "was_bluff": true})
	log.append({"type": "REVEAL", "actual_cards": [], "liar_seat": 1, "accused_seat": 1, "taker_seat": 1, "was_bluff": true})
	mem.sync_turn_log(log)
	_assert(is_equal_approx(mem.get_actor_trust(1), 0.25), "actor_trust clamped at +0.25")

	# Proven truthful -0.05, clamped at -0.20
	for _i in range(6):
		log.append({"type": "REVEAL", "actual_cards": [], "liar_seat": -1, "accused_seat": 4, "taker_seat": 2, "was_bluff": false})
	mem.sync_turn_log(log)
	_assert(is_equal_approx(mem.get_actor_trust(4), -0.20), "actor_trust clamped at -0.20")

	# Clearing passed_on_rank on taker pickup and PILE_CLEARED
	log.append({"type": "PASS", "seat": 3, "active_rank": 9})
	mem.sync_turn_log(log)
	_assert(mem.has_passed_on_rank(3, 9), "passed_on_rank sets seat 3 on rank 9")
	log.append({"type": "REVEAL", "actual_cards": [], "liar_seat": 4, "accused_seat": 4, "taker_seat": 3, "was_bluff": true})
	mem.sync_turn_log(log)
	_assert(not mem.has_passed_on_rank(3, 9), "passed_on_rank clears when seat 3 picks up pile")
	log.append({"type": "PASS", "seat": 1, "active_rank": 5})
	log.append({"type": "PILE_CLEARED"})
	mem.sync_turn_log(log)
	_assert(not mem.has_passed_on_rank(1, 5), "PILE_CLEARED clears passed_on_rank globally")


func _test_impossible_count_catch_rate() -> void:
	print("-- Test 3: Impossible-count catch rate (>= 95%) --")
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var hand_2_kings := [
		{"instance_id": 500, "rank": 13, "suit": 0},
		{"instance_id": 501, "rank": 13, "suit": 1},
	]
	var log := [
		{"type": "PLAY", "seat": 1, "claimed_rank": 13, "count": 2, "was_free_lead": true},
		{"type": "PLAY", "seat": 3, "claimed_rank": 13, "count": 1, "was_free_lead": false},
	]
	var pub := {
		"player_order": [1, 2, 3, 4],
		"public_hand_counts": {1: 5, 2: 2, 3: 6, 4: 4},
		"pile_count": 3,
		"last_play": {"player_id": 3, "declared_rank": 13, "count": 1},
	}
	var obs := BluffControllerScript.build_bot_observation(2, hand_2_kings, pub, cfg1, log, false, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var trials := 300
	var caught := 0
	for _i in range(trials):
		var pers := _i % 3
		if BluffBotAIScript.choose_bluff_call_from_observation(obs, pers, rng, BotMemoryScript.new(2)):
			caught += 1
	var rate := (float(caught) / float(trials)) * 100.0
	print("  Impossible pile count catch rate: %d/%d (%.1f%%)" % [caught, trials, rate])
	_assert(rate >= 95.0, "Impossible-count catch rate %.1f%% >= 95%%" % rate)

	# Single-play impossibility: 3 held + 2 played > 4 -> 100%
	var hand_3_kings := hand_2_kings + [{"instance_id": 502, "rank": 13, "suit": 2}]
	var log_single := [{"type": "PLAY", "seat": 1, "claimed_rank": 13, "count": 2, "was_free_lead": true}]
	var pub_single := {
		"player_order": [1, 2, 3, 4],
		"public_hand_counts": {1: 5, 2: 3, 3: 6, 4: 4},
		"pile_count": 2,
		"last_play": {"player_id": 1, "declared_rank": 13, "count": 2},
	}
	var obs_single := BluffControllerScript.build_bot_observation(2, hand_3_kings, pub_single, cfg1, log_single, true, true)
	var caught_single := 0
	for _j in range(60):
		if BluffBotAIScript.choose_bluff_call_from_observation(obs_single, _j % 3, rng, BotMemoryScript.new(2)):
			caught_single += 1
	_assert(caught_single == 60, "Impossible single play (3+2>4) catches 60/60 (100%%)")


func _test_pass_contradiction_catch_rate() -> void:
	print("-- Test 4: Pass-contradiction catch rate (>= 65%) --")
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var bot_hand_zero := [{"instance_id": 1, "rank": 2, "suit": 0}, {"instance_id": 2, "rank": 4, "suit": 1}, {"instance_id": 3, "rank": 9, "suit": 2}, {"instance_id": 4, "rank": 11, "suit": 3}, {"instance_id": 5, "rank": 12, "suit": 0}, {"instance_id": 6, "rank": 13, "suit": 1}]
	var log := [
		{"type": "PLAY", "seat": 1, "claimed_rank": 7, "count": 1, "was_free_lead": true},
		{"type": "PASS", "seat": 2, "active_rank": 7},
		{"type": "PLAY", "seat": 2, "claimed_rank": 7, "count": 1, "was_free_lead": false},
	]
	var pub := {
		"player_order": [1, 2, 3, 4],
		"public_hand_counts": {1: 8, 2: 7, 3: 6, 4: 8},
		"pile_count": 2,
		"last_play": {"player_id": 2, "declared_rank": 7, "count": 1},
	}
	var obs := BluffControllerScript.build_bot_observation(3, bot_hand_zero, pub, cfg1, log, false, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31415
	var trials := 300
	var caught := 0
	for _i in range(trials):
		if BluffBotAIScript.choose_bluff_call_from_observation(obs, _i % 3, rng, BotMemoryScript.new(3)):
			caught += 1
	var rate := (float(caught) / float(trials)) * 100.0
	print("  Pass-contradiction catch rate: %d/%d (%.1f%%)" % [caught, trials, rate])
	_assert(rate >= 65.0, "Pass-contradiction catch rate %.1f%% >= 65%%" % rate)


func _test_repeat_claim_catch_rate() -> void:
	print("-- Test 5: 3rd repeated claim catch rate (>= 60% with 0 copies held) --")
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var hand_zero := [
		{"instance_id": 1, "rank": 2, "suit": 0},
		{"instance_id": 2, "rank": 4, "suit": 1},
		{"instance_id": 3, "rank": 6, "suit": 2},
		{"instance_id": 4, "rank": 9, "suit": 3},
		{"instance_id": 5, "rank": 11, "suit": 0},
		{"instance_id": 6, "rank": 12, "suit": 1},
	]
	var log := [
		{"type": "PLAY", "seat": 1, "claimed_rank": 7, "count": 1, "was_free_lead": true},
		{"type": "PASS", "seat": 2, "active_rank": 7},
		{"type": "PLAY", "seat": 1, "claimed_rank": 7, "count": 1, "was_free_lead": false},
		{"type": "PASS", "seat": 3, "active_rank": 7},
		{"type": "PLAY", "seat": 1, "claimed_rank": 7, "count": 1, "was_free_lead": false},
	]
	var pub := {
		"player_order": [1, 2, 3, 4],
		"public_hand_counts": {1: 6, 2: 6, 3: 6, 4: 6},
		"pile_count": 3,
		"last_play": {"player_id": 1, "declared_rank": 7, "count": 1},
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 27182
	var trials := 300
	var caught := 0
	for _i in range(trials):
		var obs := BluffControllerScript.build_bot_observation(4, hand_zero, pub, cfg1, log, false, true)
		if BluffBotAIScript.choose_bluff_call_from_observation(obs, _i % 3, rng, BotMemoryScript.new(4)):
			caught += 1
	var rate := (float(caught) / float(trials)) * 100.0
	print("  3rd repeated-claim catch rate (0 copies held): %d/%d (%.1f%%)" % [caught, trials, rate])
	_assert(rate >= 60.0, "3rd repeated claim catch rate %.1f%% >= 60%%" % rate)


func _test_one_card_challenge_rate() -> void:
	print("-- Test 6: 1-card play table challenge rate (18%-35%) --")
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var eng := BluffEngineScript.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 80808
	var total_1c := 0
	var challenged_1c := 0
	var personalities := {
		2: BluffBotAIScript.Personality.CAUTIOUS,     # Nova
		3: BluffBotAIScript.Personality.AGGRESSIVE,   # Raze
		4: BluffBotAIScript.Personality.UNPREDICTABLE,# Koi
	}
	# Sample 400 realistic 1-card plays from seat 1 (actor picks a rank held on Free Lead; follow-up has 1 prior card)
	for trial in range(400):
		eng.setup_match([1, 2, 3, 4], cfg1, 10000 + trial)
		var turn_log: Array[Dictionary] = []
		var h1 := eng.get_player_hand(1)
		var claimed_r := int(h1[trial % h1.size()]["rank"])
		var is_free := (trial % 3 == 0)
		if not is_free:
			turn_log.append({"type": "PLAY", "seat": 4, "claimed_rank": claimed_r, "count": 1, "was_free_lead": true})
			eng.play_cards(1, [h1[0]["instance_id"]], claimed_r)
			turn_log.append({"type": "PLAY", "seat": 1, "claimed_rank": claimed_r, "count": 1, "was_free_lead": false})
			var pub := eng.get_public_state()
			pub["pile_count"] = 2 + (trial % 3)
			pub["center_pile_count"] = pub["pile_count"]
			var any_call := false
			for pid in [2, 3, 4]:
				var obs := BluffControllerScript.build_bot_observation(pid, eng.get_player_hand(pid), pub, cfg1, turn_log, false, true)
				if BluffBotAIScript.choose_bluff_call_from_observation(obs, int(personalities[pid]), rng, BotMemoryScript.new(pid)):
					any_call = true
					break
			if any_call:
				challenged_1c += 1
		else:
			eng.play_cards(1, [h1[0]["instance_id"]], claimed_r)
			turn_log.append({"type": "PLAY", "seat": 1, "claimed_rank": claimed_r, "count": 1, "was_free_lead": true})
			var pub := eng.get_public_state()
			var any_call := false
			for pid in [2, 3, 4]:
				var obs := BluffControllerScript.build_bot_observation(pid, eng.get_player_hand(pid), pub, cfg1, turn_log, true, true)
				if BluffBotAIScript.choose_bluff_call_from_observation(obs, int(personalities[pid]), rng, BotMemoryScript.new(pid)):
					any_call = true
					break
			if any_call:
				challenged_1c += 1
		total_1c += 1

	var rate := (float(challenged_1c) / float(total_1c)) * 100.0
	print("  1-card table challenge rate: %d/%d (%.1f%%)" % [challenged_1c, total_1c, rate])
	_assert(rate >= 18.0 and rate <= 35.0, "1-card challenge rate %.1f%% in [18%%, 35%%]" % rate)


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
	var turn_log: Array[Dictionary] = []
	for pid in player_ids:
		var m := BotMemoryScript.new(pid, 1.0)
		m.reset_from_public_state(pid, 1.0, eng.get_public_state())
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
	var last_was_free_lead := true
	var last_play_count := 0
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
			if last_play_count == 1:
				_sim_one_card_plays += 1
			for pid in player_ids:
				if pid == accused_id:
					continue
				if cfg.bluff_caller_mode == BluffConfigScript.BluffCallerMode.NEXT_PLAYER_ONLY and pid != eng.get_current_player_id():
					continue
				var obs_c := BluffControllerScript.build_bot_observation(pid, eng.get_player_hand(pid), pub, cfg, turn_log, last_was_free_lead, true)
				if BluffBotAIScript.choose_bluff_call_from_observation(obs_c, int(personalities[pid]), rng, memories[pid]):
					if last_play_count == 1:
						_sim_one_card_calls += 1
					var call_res := eng.call_bluff(pid)
					if not call_res.get("ok", false):
						illegal_moves += 1
					else:
						var wb := bool(call_res.get("was_bluff", false))
						if wb:
							caught_in_match += 1
						turn_log.append({
							"type": "REVEAL",
							"actual_cards": (call_res.get("revealed_cards", []) as Array).duplicate(true),
							"liar_seat": accused_id if wb else -1,
							"accused_seat": accused_id,
							"caller_seat": pid,
							"taker_seat": int(call_res.get("loser_id", -1)),
							"was_bluff": wb,
						})
						for m_var in memories.values():
							(m_var as BotMemory).sync_turn_log(turn_log)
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

		var obs_t := BluffControllerScript.build_bot_observation(curr_pid, hand, pub, cfg, turn_log, last_was_free_lead, false)
		var decision := BluffBotAIScript.choose_turn_action_from_observation(obs_t, int(personalities[curr_pid]), rng, memories[curr_pid])
		var action := str(decision.get("action", "pass"))
		var step_res: Dictionary
		if action == "play":
			var was_free_now := (eng.center_pile.is_empty() if cfg.uses_sequential_ranks() else (eng.current_declared_rank == 0))
			var raw_ids: Array = decision.get("instance_ids", [])
			var ids: Array[int] = []
			for cid in raw_ids:
				ids.append(int(cid))
			var d_rank := int(decision.get("declared_rank", 1))
			step_res = eng.play_cards(curr_pid, ids, d_rank)
			if step_res.get("ok", false):
				plays_in_match += 1
				last_was_free_lead = was_free_now
				last_play_count = ids.size()
				turn_log.append({
					"type": "PLAY",
					"seat": curr_pid,
					"claimed_rank": d_rank,
					"count": ids.size(),
					"was_free_lead": was_free_now,
				})
				for m_var in memories.values():
					(m_var as BotMemory).sync_turn_log(turn_log)
				var actual_cards: Array = eng.last_play.get("cards", [])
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
			var active_r_before := eng.current_declared_rank if eng.current_declared_rank > 0 else -1
			var was_pending_win := (eng.pending_winner_id != -1)
			step_res = eng.pass_turn(curr_pid)
			if step_res.get("ok", false):
				turn_log.append({
					"type": "PASS",
					"seat": curr_pid,
					"active_rank": active_r_before,
					"is_pending_win_pass": was_pending_win,
				})
				if bool(step_res.get("pile_cleared", false)):
					turn_log.append({"type": "PILE_CLEARED"})
				for m_var in memories.values():
					(m_var as BotMemory).sync_turn_log(turn_log)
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
