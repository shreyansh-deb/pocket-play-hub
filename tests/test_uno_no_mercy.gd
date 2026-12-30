extends SceneTree
## Comprehensive headless verification suite for UNO Show 'Em No Mercy (Phase 2):
## 168-card deck, draw stacking, 25-card Mercy KO & reshuffle, 7's Swap, 0's Pass,
## Skip Everyone, Discard All, Wild Reverse +4 (incl. 2-survivor self-target),
## Wild Color Roulette, zero-peeking bot proof, and Hub/UnoTable No Mercy UI.

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("NO MERCY ASSERT FAILED: %s" % msg)
		print("FAIL: ", msg)


func _run_all() -> void:
	print("=== Running UNO Show 'Em No Mercy Verification Suite ===")
	_test_168_deck_and_number_start()
	_test_draw_stacking_and_rejection()
	_test_mercy_knockout_reshuffle_and_scoring()
	_test_actions_swap_pass_skip_everyone_discard_all()
	_test_wild_reverse_draw4_and_color_roulette()
	_test_bot_zero_peeking_and_simulations()
	_test_hub_and_no_mercy_ui_smoke()
	await _test_hand_swipe_and_bluff_scroll()
	print("[NO MERCY TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_168_deck_and_number_start() -> void:
	print("-- 1. Exact 168-Card Deck & Number-Only Opening Card --")
	var deck := UnoEngine.build_no_mercy_168_deck()
	_assert(deck.size() == 168, "Official No Mercy deck has exactly 168 cards")

	var num_cnt := 0
	var action_cnt := 0
	var wild_cnt := 0
	var counts := {}
	var seen_ids := {}
	for c in deck:
		seen_ids[int(c["instance_id"])] = true
		var v := int(c["value"])
		counts[v] = int(counts.get(v, 0)) + 1
		if UnoCardData.is_number_value(v):
			num_cnt += 1
		elif UnoCardData.is_action_value(v):
			action_cnt += 1
		elif UnoCardData.is_wild_value(v):
			wild_cnt += 1

	_assert(seen_ids.size() == 168, "All 168 instance_ids unique")
	_assert(num_cnt == 80, "80 Number cards (got %d)" % num_cnt)
	_assert(action_cnt == 64, "64 Colored Action cards (got %d)" % action_cnt)
	_assert(wild_cnt == 24, "24 Wild cards (got %d)" % wild_cnt)
	_assert(int(counts.get(UnoCardData.CardValue.DRAW_TWO, 0)) == 12, "12 colored +2")
	_assert(int(counts.get(UnoCardData.CardValue.DRAW_FOUR, 0)) == 8, "8 colored +4")
	_assert(int(counts.get(UnoCardData.CardValue.SKIP, 0)) == 12, "12 colored Skip")
	_assert(int(counts.get(UnoCardData.CardValue.SKIP_EVERYONE, 0)) == 8, "8 Skip Everyone")
	_assert(int(counts.get(UnoCardData.CardValue.REVERSE, 0)) == 12, "12 colored Reverse")
	_assert(int(counts.get(UnoCardData.CardValue.DISCARD_ALL, 0)) == 12, "12 Discard All")
	_assert(int(counts.get(UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR, 0)) == 8, "8 Wild Reverse Draw 4")
	_assert(int(counts.get(UnoCardData.CardValue.WILD_DRAW_SIX, 0)) == 4, "4 Wild Draw 6")
	_assert(int(counts.get(UnoCardData.CardValue.WILD_DRAW_TEN, 0)) == 4, "4 Wild Draw 10")
	_assert(int(counts.get(UnoCardData.CardValue.WILD_COLOR_ROULETTE, 0)) == 8, "8 Wild Color Roulette")

	for s in [101, 202, 303, 404]:
		var eng := UnoEngine.new()
		var res := eng.setup_match([1, 2, 3, 4], UnoRuleset.no_mercy(), s)
		_assert(res.get("ok", false), "Setup No Mercy seed %d ok" % s)
		var open_v := int((res.get("opening_card", {}) as Dictionary).get("value", -1))
		_assert(UnoCardData.is_number_value(open_v), "Opening discard card in No Mercy must be numbered (got %d)" % open_v)


func _test_draw_stacking_and_rejection() -> void:
	print("-- 2. Draw Stacking (+2 -> +4 -> +6 -> +10 = +22) & Rejection --")
	var eng := UnoEngine.new()
	eng.setup_match([1, 2, 3, 4], UnoRuleset.no_mercy(), 555)
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.direction = 1
	eng.current_player_index = 0
	eng.active_color = UnoCardData.CardColor.RED
	eng.discard_pile = [{"instance_id": 900, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FIVE}]
	eng.hands[1] = [{"instance_id": 11, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.DRAW_TWO}, {"instance_id": 12, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.ONE}]
	eng.hands[2] = [{"instance_id": 21, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.DRAW_FOUR}, {"instance_id": 22, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.DRAW_TWO}]
	eng.hands[3] = [
		{"instance_id": 31, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.DRAW_TWO},
		{"instance_id": 32, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_COLOR_ROULETTE},
		{"instance_id": 33, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_SIX},
		{"instance_id": 34, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.THREE},
	]
	eng.hands[4] = [{"instance_id": 41, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_TEN}, {"instance_id": 42, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.NINE}]

	var r1 := eng.play_card(1, 11) # +2
	_assert(r1.get("ok", false) and eng.pending_draw_stack == 2 and eng.min_stack_value == 2, "+2 opens stack=2 min=2")
	_assert(eng.get_current_player_id() == 2, "Stack passes turn to P2")

	var r2 := eng.play_card(2, 21) # Colored +4
	_assert(r2.get("ok", false) and eng.pending_draw_stack == 6 and eng.min_stack_value == 4, "+4 stacks to 6 min=4")

	# Reject +2 and Color Roulette on +4
	var bad_low := eng.play_card(3, 31)
	_assert(not bad_low.get("ok", false), "Rejects +2 stacked onto +4 (min_stack=4)")
	var bad_roul := eng.play_card(3, 32)
	_assert(not bad_roul.get("ok", false), "Rejects Wild Color Roulette during stack")

	var r3 := eng.play_card(3, 33, UnoCardData.CardColor.GREEN) # Wild +6
	_assert(r3.get("ok", false) and eng.pending_draw_stack == 12 and eng.min_stack_value == 6, "+6 stacks to 12 min=6")

	var r4 := eng.play_card(4, 41, UnoCardData.CardColor.YELLOW) # Wild +10 -> target P1 (stack=22)
	_assert(r4.get("ok", false) and eng.pending_draw_stack == 22 and eng.min_stack_value == 10, "+10 stacks to 22 min=10 on P1")
	_assert(eng.get_current_player_id() == 1, "Final stack targets P1")

	var acc := eng.accept_draw_penalty(1)
	_assert(acc.get("ok", false) and int(acc.get("drawn_count", 0)) == 22, "P1 draws 22 cumulative stack cards (hand=23)")
	_assert(eng.get_player_hand(1).size() == 23 and eng.pending_draw_stack == 0, "P1 survives under 25 (23 cards) and stack clears")


func _test_mercy_knockout_reshuffle_and_scoring() -> void:
	print("-- 3. Mercy Rule Knockout (>= 25), Eliminated Pool Reshuffle & KO Scoring --")
	var eng := UnoEngine.new()
	eng.setup_match([1, 2, 3], UnoRuleset.no_mercy(), 777)
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.direction = 1
	eng.current_player_index = 0
	eng.active_color = UnoCardData.CardColor.RED
	eng.discard_pile = [{"instance_id": 900, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.ONE}]

	# Give P2 22 cards so Draw 4 pushes P2 to 26 (>= 25 -> KO!)
	eng.hands[1] = [{"instance_id": 11, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.DRAW_FOUR}, {"instance_id": 12, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.THREE}]
	var p2_cards: Array = []
	for i in range(22):
		p2_cards.append({"instance_id": 300 + i, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.TWO})
	eng.hands[2] = p2_cards
	eng.hands[3] = [{"instance_id": 31, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FOUR}]

	eng.play_card(1, 11)
	var ko_res := eng.accept_draw_penalty(2)
	_assert(ko_res.get("ok", false) and (ko_res.get("ko_players", []) as Array).has(2), "P2 hits 26 >= 25 and is knocked out")
	_assert(eng.eliminated_players.has(2) and eng.get_player_hand(2).is_empty(), "P2 eliminated and hand moved to pool")
	_assert(eng.eliminated_cards.size() == 26, "26 eliminated cards stored in eliminated_cards pool (got %d)" % eng.eliminated_cards.size())
	_assert(eng.get_current_player_id() == 3, "Knocked-out P2 skipped directly to P3")

	# Test draw_pile reshuffle uses eliminated_cards pool cleanly when empty
	eng.draw_pile = []
	eng.draw_card(3)
	_assert(eng.eliminated_cards.is_empty() and eng.draw_pile.size() > 0, "Empty draw_pile reshuffled from eliminated_cards pool cleanly")

	# Push P3 >= 25 -> P1 wins Last Survivor standing + KO bonus (+250 * 2 = 500)!
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.current_player_index = 0
	eng.hands[1] = [{"instance_id": 12, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.THREE}, {"instance_id": 13, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_SIX}]
	var p3_cards: Array = []
	for j in range(20):
		p3_cards.append({"instance_id": 400 + j, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.ONE})
	eng.hands[3] = p3_cards
	eng.play_card(1, 13, UnoCardData.CardColor.GREEN)
	var win_ko := eng.accept_draw_penalty(3)
	_assert(bool(win_ko.get("won", false)) and eng.winner_id == 1, "All opponents KO -> P1 wins as Last Survivor")
	_assert(eng.round_points == 500, "Scoreboard awards +250 per KO opponent (got %d)" % eng.round_points)


func _test_actions_swap_pass_skip_everyone_discard_all() -> void:
	print("-- 4. 7's Swap, 0's Pass (Active Only), Skip Everyone & Discard All --")
	var eng := UnoEngine.new()
	eng.setup_match([1, 2, 3, 4], UnoRuleset.no_mercy(), 888)
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.direction = 1
	eng.eliminated_players = [3] # Seat 3 is KO'd!
	eng.hands[3] = []
	eng.current_player_index = 0
	eng.active_color = UnoCardData.CardColor.RED
	eng.discard_pile = [{"instance_id": 900, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FIVE}]

	# 7's Swap (P1 plays Red 7 and chooses P4)
	eng.hands[1] = [{"instance_id": 11, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.SEVEN}, {"instance_id": 12, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.NINE}]
	eng.hands[2] = [{"instance_id": 21, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.ZERO}, {"instance_id": 22, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.TWO}]
	eng.hands[4] = [{"instance_id": 41, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.EIGHT}, {"instance_id": 42, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.ONE}, {"instance_id": 43, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.SKIP_EVERYONE}]
	var p7 := eng.play_card(1, 11)
	_assert(bool(p7.get("needs_swap_target", false)) and eng.pending_phase == UnoEngine.PendingPhase.AWAITING_SWAP_TARGET, "Playing 7 prompts swap target")
	var sw := eng.choose_swap_target(1, 4)
	_assert(sw.get("ok", false) and eng.get_player_hand(1).size() == 3 and eng.get_player_hand(4).size() == 1, "7's Swap exchanges P1 & P4 hands completely")
	_assert(eng.get_current_player_id() == 2, "Turn advances to P2")

	# 0's Pass (P2 plays Green 0 -> passes P2's leftover [22] -> P4, P4's [12] -> P1, P1's [41,42,43] -> P2, skipping KO seat 3!)
	eng.active_color = UnoCardData.CardColor.GREEN
	var z_res := eng.play_card(2, 21)
	_assert(bool(z_res.get("hands_rotated", false)), "Playing 0 rotates all active hands")
	_assert(eng.get_player_hand(4).size() == 1 and int(eng.get_player_hand(4)[0]["instance_id"]) == 22, "0's Pass moves P2 hand to P4 skipping KO seat 3")
	_assert(eng.get_player_hand(1).size() == 1 and int(eng.get_player_hand(1)[0]["instance_id"]) == 12, "0's Pass moves P4 hand to P1")
	_assert(eng.get_player_hand(2).size() == 3, "0's Pass moves P1 3-card hand to P2")
	_assert(eng.get_current_player_id() == 4, "Turn advances to P4 (skipping KO seat 3)")

	# Skip Everyone (P2 plays Green Skip Everyone -> goes again!)
	eng.current_player_index = 1
	eng.active_color = UnoCardData.CardColor.GREEN
	var sk := eng.play_card(2, 43)
	_assert(sk.get("ok", false) and eng.get_current_player_id() == 2, "Skip Everyone keeps turn on P2 immediately")

	# Discard All (P2 now holds [Red 8, Red 1], add Red Discard All -> empties P2's hand cleanly and wins!)
	eng.hands[2].append({"instance_id": 44, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.DISCARD_ALL})
	eng.active_color = UnoCardData.CardColor.RED
	var da := eng.play_card(2, 44)
	_assert(da.get("ok", false) and int(da.get("discarded_extra", 0)) == 2, "Discard All discards all 2 other Red cards")
	_assert(bool(da.get("won", false)) and eng.winner_id == 2, "Discard All emptying last cards wins immediately")


func _test_wild_reverse_draw4_and_color_roulette() -> void:
	print("-- 5. Wild Reverse +4 (2-Survivor Self-Target) & Wild Color Roulette --")
	var eng := UnoEngine.new()
	eng.setup_match([1, 2], UnoRuleset.no_mercy(), 999) # 2 players
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.direction = 1
	eng.current_player_index = 0
	eng.active_color = UnoCardData.CardColor.BLUE
	eng.discard_pile = [{"instance_id": 900, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.FOUR}]

	# 2 survivors: P1 plays Wild Reverse +4 -> flips direction AND targets SELF (P1) with +4, who stacks +6 back onto P2!
	eng.hands[1] = [
		{"instance_id": 11, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR},
		{"instance_id": 12, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_SIX},
		{"instance_id": 13, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.ONE},
	]
	eng.hands[2] = [
		{"instance_id": 21, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_COLOR_ROULETTE},
		{"instance_id": 22, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.TWO},
	]

	var wr4 := eng.play_card(1, 11, UnoCardData.CardColor.RED)
	_assert(wr4.get("ok", false) and eng.direction == -1 and eng.pending_draw_stack == 4, "Wild Reverse +4 flips direction and adds +4")
	_assert(eng.get_current_player_id() == 1 and eng.pending_phase == UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE, "In 2-survivor state, Wild Reverse +4 targets SELF (P1) for stack/take")

	var bounce := eng.play_card(1, 12, UnoCardData.CardColor.GREEN) # Stack +6 back onto P2!
	_assert(bounce.get("ok", false) and eng.pending_draw_stack == 10 and eng.get_current_player_id() == 2, "Player stacks +6 from self-targeted Rev +4 back onto P2 (stack=10)")
	var p2_acc := eng.accept_draw_penalty(2)
	_assert(p2_acc.get("ok", false) and int(p2_acc.get("drawn_count", 0)) == 10, "P2 accepts +10 stack")

	# Wild Color Roulette: P1 plays Roulette, P2 picks RED; ensure Wild cards on top of draw pile are drawn WITHOUT stopping!
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.current_player_index = 0
	eng.hands[1] = [{"instance_id": 14, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_COLOR_ROULETTE}, {"instance_id": 15, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.NINE}]
	eng.draw_pile = [
		{"instance_id": 803, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FIVE},   # 3rd drawn (stops!)
		{"instance_id": 802, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_TEN}, # 2nd drawn (Wild doesn't match RED!)
		{"instance_id": 801, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.TWO},  # 1st drawn
	]
	var rr := eng.play_card(1, 14)
	_assert(bool(rr.get("needs_roulette_color", false)) and eng.pending_target_id == 2, "Color Roulette prompts next active player P2 to pick color")
	var rres := eng.choose_roulette_color(2, UnoCardData.CardColor.RED)
	_assert(rres.get("ok", false) and int(rres.get("drawn_count", 0)) == 3, "Roulette skips Wild & draws exactly 3 cards until RED")
	_assert(eng.active_color == UnoCardData.CardColor.RED and eng.get_current_player_id() == 1, "Roulette loses P2's turn and resumes on P1 with chosen RED")


func _test_bot_zero_peeking_and_simulations() -> void:
	print("-- 6. Zero-Peeking Bot Sandbox & Simulated No Mercy Matches --")
	var eng_a := UnoEngine.new()
	eng_a.setup_match([1, -1, -2, -3], UnoRuleset.no_mercy(), 1337)
	var eng_b := UnoEngine.new()
	eng_b.setup_match([1, -1, -2, -3], UnoRuleset.no_mercy(), 1337)

	# Mutate secret opponent hands & draw pile in eng_b keeping -1's hand & public counts identical
	for idx in range(eng_b.hands[1].size()):
		eng_b.hands[1][idx] = {"instance_id": 950 + idx, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_TEN}
	eng_b.draw_pile.reverse()

	var obs_a := eng_a.get_bot_observation(-1)
	var obs_b := eng_b.get_bot_observation(-1)
	_assert(obs_a.mercy_hand_limit == 25 and obs_b.mercy_hand_limit == 25, "Observation exposes public mercy_hand_limit")
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 4242
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 4242
	_assert(str(UnoBotAI.choose_turn_action(obs_a, rng_a)) == str(UnoBotAI.choose_turn_action(obs_b, rng_b)), "No Mercy Bot AI relies 0%% on opponent hands or draw pile order")

	# Simulate 4 full 4-bot No Mercy matches to natural finish
	var sim_rng := RandomNumberGenerator.new()
	sim_rng.seed = 6543
	var completed := 0
	for s in [101, 202, 303, 404]:
		var eng := UnoEngine.new()
		eng.setup_match([-1, -2, -3, -4], UnoRuleset.no_mercy(), s)
		var guard := 0
		while eng.winner_id == 0 and guard < 800:
			guard += 1
			var actor := eng.get_current_player_id()
			var obs := eng.get_bot_observation(actor)
			var act := UnoBotAI.choose_turn_action(obs, sim_rng)
			match str(act.get("action", "")):
				"choose_color":
					eng.choose_wild_color(actor, int(act["color"]))
				"swap_target":
					eng.choose_swap_target(actor, int(act["target_id"]))
				"roulette_color":
					eng.choose_roulette_color(actor, int(act["color"]))
				"accept_penalty":
					eng.accept_draw_penalty(actor)
				"play":
					if bool(act.get("call_uno", false)):
						eng.declare_uno(actor)
					eng.play_card(actor, int(act["instance_id"]), int(act.get("color", -1)), int(act.get("swap_target", 0)))
				"keep_drawn":
					eng.keep_drawn_card(actor)
				"draw":
					eng.draw_card(actor)
		if eng.winner_id != 0:
			completed += 1
	_assert(completed == 4, "All 4 full 4-bot UNO No Mercy matches terminated cleanly (%d/4)" % completed)


func _test_hub_and_no_mercy_ui_smoke() -> void:
	print("-- 7. Hub UNO No Mercy Unlock & UnoTable No Mercy UI Check --")
	var hub := (load("res://hub/scenes/HubMain.tscn") as PackedScene).instantiate() as Control
	root.add_child(hub)
	current_scene = hub
	hub.call("_on_game_tile_pressed", "uno", true, "UNO")
	var tiles: Array = hub.get("_uno_mode_tiles")
	var mercy_tile: Dictionary = tiles[1]
	_assert(bool(mercy_tile["playable"]), "UNO No Mercy mode tile is unlocked (playable == true)")
	_assert(not (mercy_tile["badge_pill"] as Control).visible, "UNO No Mercy has no Soon lock badge")
	(mercy_tile["button"] as Button).pressed.emit()
	_assert(str(hub.get("_selected_uno_mode")) == "uno_no_mercy", "Selecting UNO No Mercy sets _selected_uno_mode = 'uno_no_mercy'")
	_assert(str((hub.get("_hero_summary_label") as Label).text).contains("168 Cards"), "Hero summary updates to 168 Cards for No Mercy")
	hub.queue_free()

	var net := root.get_node_or_null("NetworkManager")
	net.call("configure_offline_bots", 3)
	net.set("pending_match_config", {"game_id": "uno", "uno_mode": "uno_no_mercy", "player_count": 4})
	var table := (load("res://games/uno/scenes/UnoTable.tscn") as PackedScene).instantiate() as Control
	root.add_child(table)
	current_scene = table
	var ctrl: UnoMatchController = table.get("_controller")
	_assert(ctrl.engine.ruleset.preset == UnoRuleset.Preset.NO_MERCY, "UnoTable runs NO_MERCY ruleset")
	_assert(ctrl.engine.draw_pile.size() + ctrl.engine.discard_pile.size() + 28 == 168, "UnoTable deals from full 168-card No Mercy deck")
	_assert((table.get("_title_lbl") as Label).text == "UNO No Mercy", "Zone 1 top badge displays 'UNO No Mercy'")
	_assert(str((table.get("_hand_info_lbl") as Label).text).contains("/25"), "Zone 4 hand counter shows '/25' Mercy indicator")

	var hs := table.get("_hand_scroll") as Control
	var hstage := table.get("_hand_stage") as Control
	_assert(hs != null and hs is HandTrayScroller and HandTrayScroller.DRAG_THRESHOLD_PX >= 14.0, "UnoTable uses HandTrayScroller with >=14px touch drag threshold")
	_assert(hstage != null and hstage.mouse_filter == Control.MOUSE_FILTER_IGNORE, "UnoTable HandStage uses MOUSE_FILTER_IGNORE so empty/between-card swipes pan smoothly")
	var lay16: Dictionary = table.call("compute_hand_layout", 360.0, 20)
	_assert(bool(lay16["needs_scroll"]) and is_equal_approx(float(lay16["start_x"]), 16.0), "UnoTable large hand uses 16px horizontal tray padding (start_x=%.1f)" % float(lay16["start_x"]))

	# Card Visual Craft & BaseCardView Inheritance: Curvy 6/9 SVG, 3-4px underline gap, lighter shadow, uniform dark scrim
	var u6 := UnoCardView.new()
	u6.setup_from_dict({"instance_id": 9106, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.SIX}, true, false)
	u6.set_playable(false, true, false)
	root.add_child(u6)
	_assert(u6 is BaseCardView and is_equal_approx(BaseCardView.DRAG_THRESHOLD_PX, 14.0), "UnoCardView extends BaseCardView with 14px drag threshold")
	_assert(u6.mouse_filter == Control.MOUSE_FILTER_PASS, "UnoCardView uses MOUSE_FILTER_PASS for scroll bubbling")
	var cu6 := u6.get("_center_underline") as Control
	var tlu6 := u6.get("_tl_underline") as Control
	var bru6 := u6.get("_br_underline") as Control
	var brc6 := u6.get("_br_corner") as Control
	var body6 := u6.get("_body") as Control
	var face6 := u6.get("_face_root") as Control
	var sdf6 := u6.get("_edge_sdf_rect") as ColorRect
	var clbl6 := u6.get("_center_label") as Label
	var csvg6 := u6.get("_center_num_svg") as TextureRect
	var tlsvg6 := u6.get("_tl_num_svg") as TextureRect
	_assert(csvg6 != null and csvg6.visible and csvg6.texture == UnoCardView.NUM_SIX_TEX and tlsvg6 != null and tlsvg6.visible, "UNO '6' renders curvy 4x SVG numeral in center and corners")
	var gap6 := cu6.position.y - (csvg6.position.y + csvg6.size.y * 0.78125)
	_assert(cu6 != null and cu6.visible and gap6 >= 3.0 and tlu6 != null and tlu6.visible and bru6 != null and bru6.visible, "UNO '6' renders rounded underline with >=3px clear gap (gap=%.1f)" % gap6)
	_assert(brc6 != null and is_equal_approx(brc6.rotation_degrees, 180.0), "UNO CardView bottom-right corner rotated 180 deg")
	_assert(clbl6 != null and clbl6.get_theme_constant("outline_size") == 0, "UNO center numeral avoids heavy bloated outline halo")
	_assert(sdf6 != null and sdf6.material is ShaderMaterial and is_equal_approx(float((sdf6.material as ShaderMaterial).get_shader_parameter("disabled_amount")), 1.0), "Unplayable UNO card sets uniform shader disabled_amount scrim")
	_assert(face6 != null and is_equal_approx(face6.modulate.a, 1.0) and face6.modulate.r < 0.78 and body6.modulate.is_equal_approx(Color.WHITE), "Unplayable UNO card uses opaque uniform dark veil without washing out or double-darkening")
	_assert(UnoCardData.color_to_color(UnoCardData.CardColor.RED) == Color("#D72600"), "UNO Red uses official Pantone #D72600")

	var u9 := UnoCardView.new()
	u9.setup_from_dict({"instance_id": 9109, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.NINE}, true, false)
	root.add_child(u9)
	var csvg9 := u9.get("_center_num_svg") as TextureRect
	var cu9 := u9.get("_center_underline") as Control
	var gap9 := cu9.position.y - (csvg9.position.y + csvg9.size.y * 0.78125)
	_assert(csvg9 != null and csvg9.texture == UnoCardView.NUM_NINE_TEX and cu9.visible and gap9 >= 3.0, "UNO '9' renders curvy 4x SVG numeral with >=3px underline gap (gap=%.1f)" % gap9)
	u9.queue_free()

	var u_play := UnoCardView.new()
	u_play.setup_from_dict({"instance_id": 9107, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.SEVEN}, true, false)
	u_play.set_playable(true, false, false)
	root.add_child(u_play)
	var body_p := u_play.get("_body") as Control
	var face_p := u_play.get("_face_root") as Control
	_assert(body_p != null and body6 != null and (body6.position.y - body_p.position.y) >= 13.5, "Playable UNO card lifts -14px cleanly above resting card (diff=%.1f)" % (body6.position.y - body_p.position.y))
	_assert(face_p != null and face_p.modulate.is_equal_approx(Color.WHITE), "Playable UNO card renders at 100% full brightness")
	u_play.queue_free()
	u6.queue_free()

	var u_back := UnoCardView.new()
	u_back.setup_from_dict({"instance_id": 9100, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD}, false, true)
	root.add_child(u_back)
	var back_art := u_back.get("_back_oval") as TextureRect
	_assert(back_art != null and back_art.texture == UnoCardView.UNO_BACK_EMBLEM_TEX, "UNO card back renders official tilted UNO emblem SVG")
	u_back.queue_free()

	# Verify all 10 custom 4x SVG numerals (0-9), white glyph + black drop shadow, and PaceMode.RELAXED defaults
	var all_digits_svg_ok := true
	for dv in range(10):
		var uc := UnoCardView.new()
		uc.setup_from_dict({"instance_id": 9400 + dv, "color": UnoCardData.CardColor.YELLOW if dv == 5 else UnoCardData.CardColor.RED, "value": dv}, true, false)
		root.add_child(uc)
		var cs := uc.get("_center_num_svg") as TextureRect
		var cssh := uc.get("_center_num_svg_sh") as TextureRect
		var ts := uc.get("_tl_num_svg") as TextureRect
		var ov := uc.get("_oval_rect") as TextureRect
		if cs == null or not cs.visible or cs.texture != UnoCardView.NUM_TEXTURES[dv] or cssh == null or not cssh.visible or ts == null or not ts.visible or ov == null or not ov.visible:
			all_digits_svg_ok = false
		if dv == 5 and cssh != null and cs != null and (cssh.position.x - cs.position.x) < 2.2:
			all_digits_svg_ok = false
		uc.queue_free()
	_assert(all_digits_svg_ok, "All 0-9 UNO numerals use 4x SVG textures, tilted oval ring, and hard drop shadows")

	var pace_ctrl: UnoMatchController = table.get("_controller")
	var saved_pm := pace_ctrl.get_pace_mode()
	pace_ctrl.set_pace_mode(UnoMatchController.PaceMode.RELAXED)
	var pt := pace_ctrl.get_pace_timings()
	_assert(pace_ctrl.get_pace_mode() == UnoMatchController.PaceMode.RELAXED and is_equal_approx(float(pt["pre_action_think"]), 1.30) and is_equal_approx(float(pt["play_flight"]), 0.58) and is_equal_approx(float(pt["draw_flight"]), 0.50) and is_equal_approx(float(pt["draw_stagger"]), 0.18) and is_equal_approx(float(pt["post_action_hold"]), 1.20) and is_equal_approx(float(pt["major_event_extra"]), 0.80), "UnoMatchController Relaxed pace defaults match deliberate timing spec")
	var p_btns: Dictionary = table.get("_rules_pace_btns")
	_assert(p_btns.size() == 3, "UNO Rules & Pace modal exposes Relaxed / Normal / Fast selector")
	(p_btns[UnoMatchController.PaceMode.FAST] as Button).pressed.emit()
	_assert(pace_ctrl.get_pace_mode() == UnoMatchController.PaceMode.FAST, "Tapping Fast pace button switches controller to PaceMode.FAST")
	pace_ctrl.set_pace_mode(saved_pm)
	pace_ctrl.set_pace_mode(UnoMatchController.PaceMode.RELAXED)

	# Req #3: Evident Plus-Card Stacking HUD & +STACK Spotlight on Hand Cards
	var nm_ctrl: UnoMatchController = table.get("_controller")
	var nm_eng := nm_ctrl.engine
	nm_eng.hands[1] = [
		{"instance_id": 9601, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.DRAW_FOUR},
		{"instance_id": 9602, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.DRAW_TWO},
		{"instance_id": 9603, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.NINE},
	]
	nm_eng.discard_pile.append({"instance_id": 9600, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.DRAW_TWO})
	nm_eng.active_color = UnoCardData.CardColor.YELLOW
	nm_eng.pending_phase = UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE
	nm_eng.pending_target_id = 1
	nm_eng.current_player_index = 0
	nm_eng.pending_draw_stack = 4
	nm_eng.pending_stack_chain = [2, 2]
	nm_eng.min_stack_value = 2
	nm_ctrl.state_changed.emit()
	await process_frame
	var stk_pill := table.get("_stack_badge_pill") as Control
	var stk_lbl := table.get("_stack_badge_lbl") as Label
	var stk_chain := table.get("_stack_chain_lbl") as Label
	var take_btn := table.get("_take_stack_btn") as Button
	var hv: Dictionary = table.get("_hand_views")
	_assert(stk_pill != null and stk_pill.visible and stk_lbl.text == "STACK +4", "Stacking arena shows bold 'STACK +4' pill")
	_assert(stk_chain != null and stk_chain.text.contains("+2 → +2 = +4"), "Stacking arena shows live stack chain readout (got: %s)" % (stk_chain.text if stk_chain else ""))
	_assert(take_btn != null and take_btn.visible and take_btn.text == "Take +4", "Prominent 'Take +4' button shown when stacking")
	_assert((hv[9601] as UnoCardView).stack_highlight and (hv[9602] as UnoCardView).stack_highlight and not (hv[9603] as UnoCardView).stack_highlight, "+STACK badge highlights ONLY stackable draw cards in hand")
	table.queue_free()

	# Req #6: 6-player UNO No Mercy support
	net.call("configure_offline_bots", 5)
	net.set("pending_match_config", {"game_id": "uno", "uno_mode": "uno_no_mercy", "player_count": 6})
	var table6 := (load("res://games/uno/scenes/UnoTable.tscn") as PackedScene).instantiate() as Control
	root.add_child(table6)
	await process_frame
	var seats6: Dictionary = table6.get("_seat_widgets")
	var grid6 := table6.get("_opponents_grid") as GridContainer
	_assert(seats6.size() == 5 and grid6 != null and grid6.visible and grid6.columns == 3, "6-player UNO No Mercy mounts 5 opponents in balanced 3-col grid (seats=%d)" % seats6.size())
	table6.queue_free()


func _test_hand_swipe_and_bluff_scroll() -> void:
	root.size = Vector2i(1200, 2670)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i(412, 915)

	var hs := HandTrayScroller.new()
	hs.position = Vector2(16, 700)
	hs.size = Vector2(360, 126)

	var total_w := 16.0 + 14.0 * 44.0 + 76.0 + 16.0
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.custom_minimum_size = Vector2(total_w, 126)
	stage.size = Vector2(total_w, 126)
	hs.add_child(stage)
	root.add_child(hs)
	hs.set_hand_strip(stage)
	hs.set_content_width(total_w, 126.0, 76.0)

	var taps: Array[int] = []
	var cards: Array[UnoCardView] = []
	for i in range(15):
		var c := UnoCardView.new()
		c.set_custom_card_size(Vector2(76, 106), 7)
		c.set_card_data(800 + i, i % 4, (i % 9) + 1)
		c.position = Vector2(16.0 + float(i) * 44.0, 16.0)
		c.interactive = true
		c.card_pressed.connect(func(id: int) -> void:
			taps.append(id)
		)
		stage.add_child(c)
		cards.append(c)

	await process_frame
	await process_frame

	_assert(cards[0].mouse_filter == Control.MOUSE_FILTER_PASS, "Hand cards use MOUSE_FILTER_PASS for swipe pass-through")
	_assert(hs.get_max_scroll() > 100.0, "15-card UNO hand produces scrollable overflow (max=%.0f)" % hs.get_max_scroll())

	var scale_f := float(root.size.x) / float(root.content_scale_size.x)
	# Push emulated mouse BEFORE ScreenTouch to match real Godot Android event ordering!
	var emu_down := InputEventMouseButton.new()
	emu_down.device = -1
	emu_down.button_index = MOUSE_BUTTON_LEFT
	emu_down.pressed = true
	emu_down.position = Vector2(280, 770) * scale_f
	emu_down.global_position = Vector2(280, 770) * scale_f
	root.push_input(emu_down)
	var st_down := InputEventScreenTouch.new()
	st_down.index = 0
	st_down.pressed = true
	st_down.position = Vector2(280, 770) * scale_f
	root.push_input(st_down)
	await process_frame

	for step_x in [255, 220, 180, 140]:
		var emu_mv := InputEventMouseMotion.new()
		emu_mv.device = -1
		emu_mv.position = Vector2(step_x, 770) * scale_f
		emu_mv.global_position = Vector2(step_x, 770) * scale_f
		emu_mv.relative = Vector2(-35, 0) * scale_f
		root.push_input(emu_mv)
		var sd := InputEventScreenDrag.new()
		sd.index = 0
		sd.position = Vector2(step_x, 770) * scale_f
		sd.relative = Vector2(-35, 0) * scale_f
		root.push_input(sd)
		await process_frame

	var emu_up := InputEventMouseButton.new()
	emu_up.device = -1
	emu_up.button_index = MOUSE_BUTTON_LEFT
	emu_up.pressed = false
	emu_up.position = Vector2(140, 770) * scale_f
	emu_up.global_position = Vector2(140, 770) * scale_f
	root.push_input(emu_up)
	var st_up := InputEventScreenTouch.new()
	st_up.index = 0
	st_up.pressed = false
	st_up.position = Vector2(140, 770) * scale_f
	root.push_input(st_up)
	await process_frame

	var release_scroll: float = hs.scroll_horizontal
	_assert(release_scroll > 40.0 and taps.is_empty(), "Touch swipe pans HandTrayScroller smoothly (scroll=%.2f) with zero accidental card taps" % release_scroll)

	for _i in range(4):
		await process_frame
	_assert(hs.scroll_horizontal > release_scroll + 5.0, "Touch release glides with momentum inertia (%.2f -> %.2f)" % [release_scroll, hs.scroll_horizontal])

	for _i in range(90):
		await process_frame
		if not hs.is_actively_scrolling() and hs.scroll_horizontal <= hs.get_max_scroll() + 0.5:
			break
	await create_timer(0.16).timeout
	var right_margin := hs.get_global_rect().end.x - cards[14].get_global_rect().end.x
	_assert(hs.scroll_horizontal >= hs.get_max_scroll() - 2.0 and right_margin >= 14.0, "Scroll reaches far-right card cleanly with >=14px right margin (scroll=%.2f, margin=%.1f)" % [hs.scroll_horizontal, right_margin])

	await create_timer(0.18).timeout
	var tap_pos := cards[14].get_global_rect().get_center()
	var tap_down := InputEventScreenTouch.new()
	tap_down.index = 0
	tap_down.pressed = true
	tap_down.position = tap_pos * scale_f
	root.push_input(tap_down)
	var tap_m_down := InputEventMouseButton.new()
	tap_m_down.device = -1
	tap_m_down.button_index = MOUSE_BUTTON_LEFT
	tap_m_down.pressed = true
	tap_m_down.position = tap_pos * scale_f
	tap_m_down.global_position = tap_pos * scale_f
	root.push_input(tap_m_down)
	await process_frame

	var tap_up := InputEventScreenTouch.new()
	tap_up.index = 0
	tap_up.pressed = false
	tap_up.position = (tap_pos + Vector2(3, 1)) * scale_f
	root.push_input(tap_up)
	var tap_m_up := InputEventMouseButton.new()
	tap_m_up.device = -1
	tap_m_up.button_index = MOUSE_BUTTON_LEFT
	tap_m_up.pressed = false
	tap_m_up.position = (tap_pos + Vector2(3, 1)) * scale_f
	tap_m_up.global_position = (tap_pos + Vector2(3, 1)) * scale_f
	root.push_input(tap_m_up)
	await process_frame
	_assert(taps == [814], "Crisp <14px tap after scrolling emits card_pressed cleanly (taps=%s)" % [taps])
	hs.queue_free()

	var bluff_scene := load("res://games/bluff/scenes/BluffTable.tscn") as PackedScene
	if bluff_scene != null:
		var bluff := bluff_scene.instantiate()
		root.add_child(bluff)
		await process_frame
		await process_frame
		var b_scroll := bluff.find_child("HandScroll", true, false)
		_assert(b_scroll is HandTrayScroller, "BluffTable HandScroll uses HandTrayScroller")
		var cv_probe := CardView.new()
		root.add_child(cv_probe)
		await process_frame
		var cv_body := cv_probe.get("_body") as Control
		_assert(cv_probe.mouse_filter == Control.MOUSE_FILTER_PASS and cv_body != null and cv_body.mouse_filter == Control.MOUSE_FILTER_PASS, "Bluff CardView uses MOUSE_FILTER_PASS")
		cv_probe.queue_free()
		bluff.queue_free()
	else:
		_assert(false, "BluffTable.tscn loads for HandScroll check")

	# 26-card off-screen culling & rubber-band spring-back check
	var hs2 := HandTrayScroller.new()
	hs2.position = Vector2(18, 700)
	hs2.size = Vector2(376, 118)
	var strip2 := Control.new()
	strip2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var total26 := 16.0 + 25.0 * 26.0 + 68.0 + 16.0
	hs2.add_child(strip2)
	for i in range(26):
		var c26 := CardView.new()
		c26.card_size = Vector2(68, 95)
		c26.position = Vector2(16.0 + float(i) * 26.0, 12.0)
		strip2.add_child(c26)
	root.add_child(hs2)
	hs2.set_hand_strip(strip2)
	hs2.set_content_width(total26, 118.0, 68.0)
	await process_frame
	var vis_start := 0
	for ch in strip2.get_children():
		if (ch as CanvasItem).visible:
			vis_start += 1
	_assert(vis_start <= 15, "26-card HandTrayScroller culls off-screen cards at rest (%d/26 visible)" % vis_start)

	# Rubber-band drag past left bound (negative overscroll) springs back to 0.0
	var os_down := InputEventScreenTouch.new()
	os_down.index = 0
	os_down.pressed = true
	os_down.position = Vector2(100, 760) * scale_f
	root.push_input(os_down)
	await process_frame
	for sx_step in [125, 165, 205]:
		var os_drag := InputEventScreenDrag.new()
		os_drag.index = 0
		os_drag.position = Vector2(sx_step, 760) * scale_f
		root.push_input(os_drag)
		await process_frame
	_assert(strip2.position.x > 18.0 and strip2.position.x < 36.0, "Left-edge overscroll applies 0.35x rubber-band resistance (strip_x=%.1f)" % strip2.position.x)
	var os_up := InputEventScreenTouch.new()
	os_up.index = 0
	os_up.pressed = false
	os_up.position = Vector2(205, 760) * scale_f
	root.push_input(os_up)
	await create_timer(0.45).timeout
	_assert(absf(hs2.scroll_horizontal) <= 0.6, "Rubber-band springs smoothly back to 0.0 on release (scroll=%.2f)" % hs2.scroll_horizontal)
	hs2.queue_free()
