extends SceneTree
## Headless verification suite for Pocket Play Hub's pure Bluff engine.

const CardDataScript := preload("res://games/bluff/core/CardData.gd")
const BluffConfigScript := preload("res://games/bluff/core/BluffConfig.gd")
const BluffEngineScript := preload("res://games/bluff/core/BluffEngine.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run_all()
	print("[TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _run_all() -> void:
	_test_deck_counts_and_unique_ids()
	_test_indian_free_rank_play_pass_clear_cycle()
	_test_sequential_a_to_k_progression()
	_test_bluff_catch_liar_picks_up_pile()
	_test_false_bluff_call_caller_picks_up_pile()
	_test_final_card_pending_win_resolution()


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("ASSERT FAILED: %s" % msg)
		print("FAIL: ", msg)


func _test_deck_counts_and_unique_ids() -> void:
	print("-- Test 1: 1-deck & 3-deck unique IDs + secrecy --")
	# 1-deck across 4 players
	var e1 := BluffEngineScript.new()
	var cfg1 := BluffConfigScript.create_indian_free_rank(1)
	var r1 := e1.setup_match([1, 2, 3, 4], cfg1, 42)
	_assert(r1.get("ok", false), "1-deck setup_match ok")
	_assert(r1.get("total_cards", 0) == 52, "1-deck deals 52 cards")

	var seen1: Dictionary = {}
	for pid in [1, 2, 3, 4]:
		var hand := e1.get_player_hand(pid)
		_assert(hand.size() == 13, "1-deck player %d gets 13 cards" % pid)
		for c in hand:
			seen1[c["instance_id"]] = true
	_assert(seen1.size() == 52, "1-deck has 52 unique instance_ids")

	# 3-deck across 4 players
	var e3 := BluffEngineScript.new()
	var cfg3 := BluffConfigScript.create_indian_free_rank(3)
	var r3 := e3.setup_match([1, 2, 3, 4], cfg3, 99)
	_assert(r3.get("ok", false), "3-deck setup_match ok")
	_assert(r3.get("total_cards", 0) == 156, "3-deck deals 156 cards")

	var seen3: Dictionary = {}
	for pid in [1, 2, 3, 4]:
		var hand := e3.get_player_hand(pid)
		_assert(hand.size() == 39, "3-deck player %d gets 39 cards" % pid)
		for c in hand:
			seen3[c["instance_id"]] = true
	_assert(seen3.size() == 156, "3-deck has 156 unique instance_ids (0..155)")

	var pub := e3.get_public_state()
	_assert(pub.has("hand_counts") and not pub.has("hands"), "public state exposes hand_counts only, not hands")


func _test_indian_free_rank_play_pass_clear_cycle() -> void:
	print("-- Test 2: Indian Free-Rank play / pass / pile-clear cycle --")
	var eng := BluffEngineScript.new()
	var cfg := BluffConfigScript.create_indian_free_rank(1)
	_assert(eng.setup_match([1, 2, 3], cfg, 101).get("ok", false), "setup 3-player Indian Free-Rank")

	# Cannot pass on fresh lead
	_assert(not eng.pass_turn(1).get("ok", true), "cannot pass on fresh lead")

	# Player 1 leads declaring rank 7
	var p1_c := eng.get_player_hand(1)[0]
	var res1 := eng.play_cards(1, [p1_c["instance_id"]], 7)
	_assert(res1.get("ok", false), "P1 plays card declaring rank 7")
	_assert(eng.get_public_state()["current_declared_rank"] == 7, "declared rank locked to 7")

	# Player 2 cannot declare a different rank (8) mid-round
	var p2_c := eng.get_player_hand(2)[0]
	_assert(not eng.play_cards(2, [p2_c["instance_id"]], 8).get("ok", true), "P2 rejected for declaring rank 8 in rank-7 round")

	# Player 2 matches declared rank 7
	var res2 := eng.play_cards(2, [p2_c["instance_id"]], 7)
	_assert(res2.get("ok", false), "P2 plays card declaring rank 7")
	_assert(eng.get_public_state()["center_pile_count"] == 2, "center pile has 2 cards")

	# Player 3 passes, then Player 1 passes -> pile clears and Player 2 gets fresh lead
	var pass3 := eng.pass_turn(3)
	_assert(pass3.get("ok", false) and not pass3.get("pile_cleared", true), "P3 passes without clearing pile yet")
	var pass1 := eng.pass_turn(1)
	_assert(pass1.get("ok", false) and pass1.get("pile_cleared", false), "P1 pass clears pile after all others passed")
	_assert(pass1.get("next_lead_player_id", -1) == 2, "P2 gets fresh free-rank lead")

	var pub := eng.get_public_state()
	_assert(pub["center_pile_count"] == 0, "center pile empty after clear")
	_assert(pub["discard_pile_count"] == 2, "discard pile has 2 cleared cards")
	_assert(pub["current_declared_rank"] == 0, "declared rank reset to 0")

	# Player 2 now freely leads with Queen (12)
	var p2_next := eng.get_player_hand(2)[0]
	var lead_q := eng.play_cards(2, [p2_next["instance_id"]], 12)
	_assert(lead_q.get("ok", false), "P2 leads new round declaring rank 12")


func _test_sequential_a_to_k_progression() -> void:
	print("-- Test 3: Sequential A-to-K rank progression --")
	var eng := BluffEngineScript.new()
	var cfg := BluffConfigScript.create_sequential_a_to_k(1)
	_assert(eng.setup_match([1, 2, 3], cfg, 202).get("ok", false), "setup Sequential A-to-K")

	# Wrong initial rank rejected
	var first_card := eng.get_player_hand(1)[0]
	_assert(not eng.play_cards(1, [first_card["instance_id"]], 2).get("ok", true), "rejects rank 2 when expecting Ace (1)")

	var pids := [1, 2, 3]
	for step in range(13):
		var expected_rank := step + 1
		var pid: int = pids[step % 3]
		var card := eng.get_player_hand(pid)[0]
		var play_res := eng.play_cards(pid, [card["instance_id"]], expected_rank)
		_assert(play_res.get("ok", false), "sequential step rank %d succeeds for P%d" % [expected_rank, pid])

	_assert(eng.get_public_state()["sequential_next_rank"] == 1, "wraps back to Ace (1) after King (13)")
	var wrap_pid := eng.get_current_player_id()
	var wrap_card := eng.get_player_hand(wrap_pid)[0]
	_assert(eng.play_cards(wrap_pid, [wrap_card["instance_id"]], 1).get("ok", false), "wrapped Ace play succeeds")


func _test_bluff_catch_liar_picks_up_pile() -> void:
	print("-- Test 4: Bluff catch (liar picks up pile) + caller mode --")
	var eng := BluffEngineScript.new()
	var cfg := BluffConfigScript.create_indian_free_rank(1, BluffConfigScript.BluffCallerMode.NEXT_PLAYER_ONLY)
	eng.setup_match([1, 2, 3], cfg, 303)

	# P1 plays truthfully to put 1 card in center pile
	var p1_c := eng.get_player_hand(1)[0]
	var r1: int = p1_c["rank"]
	_assert(eng.play_cards(1, [p1_c["instance_id"]], r1).get("ok", false), "P1 plays truthfully")

	# P2 lies (declares r1 using a card whose rank != r1, if available; else force pick non-r1 card)
	var p2_hand := eng.get_player_hand(2)
	var liar_card := p2_hand[0]
	for c in p2_hand:
		if c["rank"] != r1:
			liar_card = c
			break
	if liar_card["rank"] == r1:
		# Edge fallback if P2 literally held only r1 cards
		_assert(false, "Expected at least one non-matching card in P2 hand")
		return

	_assert(eng.play_cards(2, [liar_card["instance_id"]], r1).get("ok", false), "P2 plays bluff claiming rank %d" % r1)
	var p2_size_before := eng.get_player_hand(2).size()

	# In NEXT_PLAYER_ONLY mode, P1 cannot call bluff on P2 (only P3 can)
	_assert(not eng.call_bluff(1).get("ok", true), "NEXT_PLAYER_ONLY blocks P1 from calling bluff on P2")

	var catch_res := eng.call_bluff(3)
	_assert(catch_res.get("ok", false), "P3 calls bluff on P2")
	_assert(catch_res.get("was_bluff", false) == true, "bluff detected accurately")
	_assert(catch_res.get("loser_id", -1) == 2, "accused P2 is loser")
	_assert(catch_res.get("pile_picked_up_count", 0) == 2, "2 cards picked up from center pile")
	_assert(eng.get_player_hand(2).size() == p2_size_before + 2, "liar P2 hand increased by 2")
	_assert(eng.get_public_state()["center_pile_count"] == 0, "center pile cleared after bluff catch")
	_assert(eng.get_current_player_id() == 3, "caller P3 leads next")


func _test_false_bluff_call_caller_picks_up_pile() -> void:
	print("-- Test 5: False bluff call (caller picks up pile) --")
	var eng := BluffEngineScript.new()
	var cfg := BluffConfigScript.create_indian_free_rank(1, BluffConfigScript.BluffCallerMode.ANYONE)
	eng.setup_match([1, 2, 3], cfg, 404)

	var p1_c := eng.get_player_hand(1)[0]
	var truth_rank: int = p1_c["rank"]
	_assert(eng.play_cards(1, [p1_c["instance_id"]], truth_rank).get("ok", false), "P1 plays truthfully")

	var p3_size_before := eng.get_player_hand(3).size()
	var false_call := eng.call_bluff(3)
	_assert(false_call.get("ok", false), "ANYONE mode allows P3 to challenge P1")
	_assert(false_call.get("was_bluff", true) == false, "truthful play recognized as non-bluff")
	_assert(false_call.get("loser_id", -1) == 3, "false caller P3 picks up pile")
	_assert(eng.get_player_hand(3).size() == p3_size_before + 1, "caller P3 gained 1 pile card")
	_assert(eng.get_public_state()["center_pile_count"] == 0, "center pile cleared")
	_assert(eng.get_current_player_id() == 1, "accused truthful player P1 leads next")


func _test_final_card_pending_win_resolution() -> void:
	print("-- Test 6: Final-card win check & bluff-check window --")
	# 6a: Liar on final card gets caught and loses pending victory
	var eng_a := BluffEngineScript.new()
	var cfg := BluffConfigScript.create_indian_free_rank(1, BluffConfigScript.BluffCallerMode.ANYONE, 26)
	eng_a.setup_match([1, 2], cfg, 505)

	var hand_a := eng_a.get_player_hand(1)
	var bulk_a: Array[int] = []
	for i in range(25):
		bulk_a.append(hand_a[i]["instance_id"])
	_assert(eng_a.play_cards(1, bulk_a, 5).get("ok", false), "P1 plays 25 cards")
	_assert(eng_a.pass_turn(2).get("pile_cleared", false), "P2 passes so P1 leads again with 1 card")

	var last_a := eng_a.get_player_hand(1)[0]
	var lie_rank: int = (int(last_a["rank"]) % 13) + 1
	var final_lie := eng_a.play_cards(1, [last_a["instance_id"]], lie_rank)
	_assert(final_lie.get("ok", false), "P1 plays final card as bluff")
	_assert(eng_a.get_public_state()["pending_winner_id"] == 1, "victory held in pending_winner_id=1")
	_assert(not eng_a.get_public_state()["is_finished"], "match not finished during bluff-check window")

	var caught_a := eng_a.call_bluff(2)
	_assert(caught_a.get("ok", false) and caught_a.get("was_bluff", false), "P2 catches final-card bluff")
	_assert(not eng_a.get_public_state()["is_finished"], "match continues after catching final-card bluff")
	_assert(eng_a.get_public_state()["pending_winner_id"] == -1, "pending_winner_id cleared")
	_assert(eng_a.get_player_hand(1).size() == 1, "P1 picks back up the final card")

	# 6b: Truthful final card challenged -> accused wins immediately
	var eng_b := BluffEngineScript.new()
	eng_b.setup_match([1, 2], cfg, 606)
	var hand_b := eng_b.get_player_hand(1)
	var bulk_b: Array[int] = []
	for i in range(25):
		bulk_b.append(hand_b[i]["instance_id"])
	eng_b.play_cards(1, bulk_b, 5)
	eng_b.pass_turn(2)

	var last_b := eng_b.get_player_hand(1)[0]
	eng_b.play_cards(1, [last_b["instance_id"]], last_b["rank"])
	_assert(eng_b.get_public_state()["pending_winner_id"] == 1, "pending_winner_id held before challenge")
	var truth_call := eng_b.call_bluff(2)
	_assert(truth_call.get("ok", false) and not truth_call.get("was_bluff", true), "truthful final play confirmed")
	_assert(truth_call.get("match_finished", false) and truth_call.get("winner_id", -1) == 1, "P1 wins immediately after surviving bluff challenge")

	# 6c: Final card unchallenged (other player passes) -> accused wins
	var eng_c := BluffEngineScript.new()
	eng_c.setup_match([1, 2], cfg, 707)
	var hand_c := eng_c.get_player_hand(1)
	var bulk_c: Array[int] = []
	for i in range(25):
		bulk_c.append(hand_c[i]["instance_id"])
	eng_c.play_cards(1, bulk_c, 5)
	eng_c.pass_turn(2)

	var last_c := eng_c.get_player_hand(1)[0]
	eng_c.play_cards(1, [last_c["instance_id"]], last_c["rank"])
	var pass_win := eng_c.pass_turn(2)
	_assert(pass_win.get("ok", false) and pass_win.get("match_finished", false) and pass_win.get("winner_id", -1) == 1, "unchallenged pass resolves P1 victory")

	var eng6 := BluffEngineScript.new()
	var cfg6 := BluffConfigScript.create_indian_free_rank(1, BluffConfigScript.BluffCallerMode.ANYONE)
	_assert(eng6.setup_match([1, 2, 3, 4, 5, 6], cfg6, 808).get("ok", false), "BluffEngine deals clean 6-player match on 1 deck")
	var sum6 := 0
	for pid in [1, 2, 3, 4, 5, 6]:
		sum6 += eng6.get_player_hand(pid).size()
	_assert(sum6 == 52, "6-player Bluff deal distributes all 52 cards (sum=%d)" % sum6)
