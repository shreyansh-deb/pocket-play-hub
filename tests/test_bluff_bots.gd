extends SceneTree
## Headless AI-only match simulation tests for BluffBotAI + BluffEngine.

const BluffConfigScript := preload("res://games/bluff/core/BluffConfig.gd")
const BluffEngineScript := preload("res://games/bluff/core/BluffEngine.gd")
const BluffBotAIScript := preload("res://games/bluff/ai/BluffBotAI.gd")

const MAX_TURNS := 1500

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run_all()
	print("[BOT TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _run_all() -> void:
	_test_mathematical_impossibility_calls()

	var scenarios := [
		{"name": "1-deck Indian Free-Rank #1", "cfg": BluffConfigScript.create_indian_free_rank(1), "seed": 1001},
		{"name": "1-deck Indian Free-Rank #2", "cfg": BluffConfigScript.create_indian_free_rank(1), "seed": 1002},
		{"name": "2-deck Indian Free-Rank #1", "cfg": BluffConfigScript.create_indian_free_rank(2), "seed": 2001},
		{"name": "2-deck Indian Free-Rank #2", "cfg": BluffConfigScript.create_indian_free_rank(2), "seed": 2002},
		{"name": "1-deck Sequential A-to-K #1", "cfg": BluffConfigScript.create_sequential_a_to_k(1), "seed": 3001},
		{"name": "1-deck Sequential A-to-K #2", "cfg": BluffConfigScript.create_sequential_a_to_k(1), "seed": 3002},
	]
	for sc in scenarios:
		_simulate_ai_match(sc["name"], sc["cfg"], int(sc["seed"]))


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
		"center_pile_count": 2,
		"pending_winner_id": -1,
		"passes_since_last_play": [],
		"last_play": {"player_id": 1, "declared_rank": 13, "count": 2},
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for p in [BluffBotAIScript.Personality.CAUTIOUS, BluffBotAIScript.Personality.AGGRESSIVE, BluffBotAIScript.Personality.UNPREDICTABLE]:
		var called := BluffBotAIScript.choose_bluff_call(2, bot_hand, pub, cfg1, p, rng)
		_assert(called, "Personality %d calls 100%% on 3+2>4 Kings" % p)


func _simulate_ai_match(label: String, cfg: BluffConfig, match_seed: int) -> void:
	var eng := BluffEngineScript.new()
	var player_ids: Array[int] = [1, 2, 3, 4]
	var setup_res := eng.setup_match(player_ids, cfg, match_seed)
	_assert(setup_res.get("ok", false), "%s: setup ok" % label)

	var personalities := {
		1: BluffBotAIScript.Personality.CAUTIOUS,
		2: BluffBotAIScript.Personality.AGGRESSIVE,
		3: BluffBotAIScript.Personality.UNPREDICTABLE,
		4: BluffBotAIScript.Personality.AGGRESSIVE,
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed + 5000

	var expected_total := cfg.sanitized_deck_count() * 52
	var steps := 0
	var bluff_calls := 0
	var illegal_moves := 0
	var check_bluff_after_play := false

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
				if BluffBotAIScript.choose_bluff_call(pid, b_hand, pub, cfg, int(personalities[pid]), rng):
					var call_res := eng.call_bluff(pid)
					if not call_res.get("ok", false):
						illegal_moves += 1
					_assert(call_res.get("ok", false), "%s step %d call_bluff by P%d valid: %s" % [label, steps, pid, str(call_res)])
					bluff_calls += 1
					challenged = true
					break

		if challenged:
			continue

		var curr_pid := eng.get_current_player_id()
		var hand := eng.get_player_hand(curr_pid)
		var decision := BluffBotAIScript.choose_turn_action(curr_pid, hand, pub, cfg, int(personalities[curr_pid]), rng)
		var action := str(decision.get("action", "pass"))
		var step_res: Dictionary
		if action == "play":
			var raw_ids: Array = decision.get("instance_ids", [])
			var ids: Array[int] = []
			for cid in raw_ids:
				ids.append(int(cid))
			step_res = eng.play_cards(curr_pid, ids, int(decision.get("declared_rank", 1)))
			check_bluff_after_play = step_res.get("ok", false)
		else:
			step_res = eng.pass_turn(curr_pid)
			check_bluff_after_play = false

		if not step_res.get("ok", false):
			illegal_moves += 1
		_assert(step_res.get("ok", false), "%s step %d %s by P%d valid: %s" % [label, steps, action, curr_pid, str(step_res)])

	var final_pub := eng.get_public_state()
	_assert(_sum_cards(final_pub) == expected_total, "%s final card conservation" % label)
	_assert(eng.is_finished, "%s finished within %d steps (took %d)" % [label, MAX_TURNS, steps])
	_assert(player_ids.has(eng.winner_id), "%s valid winner_id=%d" % [label, eng.winner_id])
	_assert(illegal_moves == 0, "%s had 0 illegal moves" % label)
	print("  OK %-30s winner=P%d steps=%d turns=%d bluff_calls=%d discard=%d" % [
		label,
		eng.winner_id,
		steps,
		eng.turn_number,
		bluff_calls,
		final_pub["discard_pile_count"],
	])


func _sum_cards(pub: Dictionary) -> int:
	var total := int(pub.get("center_pile_count", 0)) + int(pub.get("discard_pile_count", 0))
	var hc: Dictionary = pub.get("hand_counts", {})
	for pid in hc.keys():
		total += int(hc[pid])
	return total
