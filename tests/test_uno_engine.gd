extends SceneTree
## Comprehensive headless verification suite for UNO Classic Engine, Fair-Play Zero-Peeking Bot AI,
## UnoTable 5-zone UI, and OG Funky UNO Hub 4-mode switching.

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("UNO ASSERT FAILED: %s" % msg)
		print("FAIL: ", msg)


func _run_all() -> void:
	print("=== Running UNO Classic Engine & Bot Sandbox Tests ===")
	_test_deck_integrity_and_deal()
	_test_matching_and_action_cards()
	_test_two_player_reverse_acts_as_skip()
	_test_wild_and_wild4_challenges()
	_test_draw_playable_and_reshuffle()
	_test_uno_callout_catch_and_scoring()
	_test_bot_zero_peeking_proof()
	_test_full_simulated_bot_matches()
	_test_hub_and_uno_table_ui()
	print("[UNO TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_deck_integrity_and_deal() -> void:
	print("-- 1. Deck Integrity (108 cards) & Even Deal --")
	var deck := UnoEngine.build_official_108_deck()
	_assert(deck.size() == 108, "Official UNO deck has exactly 108 cards")

	var zero_cnt := 0
	var wild_cnt := 0
	var wild4_cnt := 0
	var action_cnt := 0
	var seen_ids := {}
	for c in deck:
		seen_ids[int(c["instance_id"])] = true
		var v := int(c["value"])
		if v == UnoCardData.CardValue.ZERO:
			zero_cnt += 1
		elif v == UnoCardData.CardValue.WILD:
			wild_cnt += 1
		elif v == UnoCardData.CardValue.WILD_DRAW_FOUR:
			wild4_cnt += 1
		elif UnoCardData.is_action_value(v):
			action_cnt += 1
	_assert(seen_ids.size() == 108, "All 108 card instance_ids are unique")
	_assert(zero_cnt == 4, "4 zero cards")
	_assert(wild_cnt == 4, "4 Wild cards")
	_assert(wild4_cnt == 4, "4 Wild Draw Four cards")
	_assert(action_cnt == 24, "24 colored Action cards (8 Skip, 8 Reverse, 8 +2)")

	var eng := UnoEngine.new()
	var res := eng.setup_match([1, 2, 3, 4], UnoRuleset.classic(), 101)
	_assert(res.get("ok", false), "4-player match setup succeeds")
	_assert(int((res.get("opening_card", {}) as Dictionary).get("value", -1)) != UnoCardData.CardValue.WILD_DRAW_FOUR, "Opening discard card is never +4")
	var total := eng.draw_pile.size() + eng.discard_pile.size()
	for pid in [1, 2, 3, 4]:
		total += eng.get_player_hand(pid).size()
	_assert(total == 108, "Total cards conserved after deal (got %d)" % total)


func _test_matching_and_action_cards() -> void:
	print("-- 2. Color/Symbol Matching, Skip, Reverse, Draw Two --")
	var eng := UnoEngine.new()
	eng.setup_match([1, 2, 3, 4], UnoRuleset.classic(), 202)
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.pending_target_id = 0
	eng.direction = 1
	eng.current_player_index = 0
	eng.discard_pile = [{"instance_id": 500, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FIVE}]
	eng.active_color = UnoCardData.CardColor.RED
	eng.hands[1] = [
		{"instance_id": 1, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.TWO},
		{"instance_id": 2, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.FIVE},
		{"instance_id": 3, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.SKIP},
		{"instance_id": 99, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.ONE},
	]
	eng.hands[2] = [{"instance_id": 20, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.NINE}, {"instance_id": 21, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.ONE}]
	eng.hands[3] = [{"instance_id": 30, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.NINE}, {"instance_id": 31, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.REVERSE}]
	eng.hands[4] = [{"instance_id": 40, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.DRAW_TWO}, {"instance_id": 41, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.SEVEN}]

	var bad := eng.play_card(1, 1) # Blue 2 on Red 5
	_assert(not bad.get("ok", false), "Rejects card matching neither active color nor value")

	var match_val := eng.play_card(1, 2) # Blue 5 on Red 5
	_assert(match_val.get("ok", false) and eng.active_color == UnoCardData.CardColor.BLUE, "Number match switches active color to Blue")
	_assert(eng.get_current_player_id() == 2, "Normal play advances turn cleanly")

	# Reverse on seat 2 -> skip setup? Let's test Skip from seat 3
	eng.current_player_index = 2
	eng.hands[3] = [
		{"instance_id": 31, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.REVERSE},
		{"instance_id": 32, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.THREE},
	]
	var rev := eng.play_card(3, 31)
	_assert(rev.get("ok", false) and eng.direction == -1 and eng.get_current_player_id() == 2, "4p Reverse flips direction (-1) and moves counter-clockwise (3 -> 2)")

	# Draw Two on seat 2 targets seat 1 (since direction == -1) and advances to seat 4!
	eng.hands[2].append({"instance_id": 22, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.DRAW_TWO})
	var p1_before := eng.get_player_hand(1).size()
	var dt := eng.play_card(2, 22)
	_assert(dt.get("ok", false), "Draw Two plays validly on Blue")
	_assert(eng.get_player_hand(1).size() == p1_before + 2, "Next seat (1) draws +2 cards")
	_assert(eng.get_current_player_id() == 4, "Draw Two skips target (1) cleanly to seat 4")


func _test_two_player_reverse_acts_as_skip() -> void:
	print("-- 3. Official 2-Player Reverse Acts as Skip --")
	var eng := UnoEngine.new()
	eng.setup_match([10, 20], UnoRuleset.classic(), 303)
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.current_player_index = 0
	eng.discard_pile = [{"instance_id": 500, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.FOUR}]
	eng.active_color = UnoCardData.CardColor.GREEN
	eng.hands[10] = [
		{"instance_id": 101, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.REVERSE},
		{"instance_id": 102, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.ONE},
	]
	var r := eng.play_card(10, 101)
	_assert(r.get("ok", false) and eng.get_current_player_id() == 10, "In 2-player match, Reverse skips opponent and keeps turn on player")


func _test_wild_and_wild4_challenges() -> void:
	print("-- 4. Wild Color Pick & +4 Legality Challenge (Guilty +4 vs Innocent +6) --")
	var eng := UnoEngine.new()
	eng.setup_match([1, 2, 3], UnoRuleset.classic(), 404)
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.direction = 1
	eng.current_player_index = 0
	eng.discard_pile = [{"instance_id": 500, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.TWO}]
	eng.active_color = UnoCardData.CardColor.RED

	# Guilty +4: player 1 holds a RED card while playing +4
	eng.hands[1] = [
		{"instance_id": 11, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.THREE},
		{"instance_id": 12, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_FOUR},
	]
	eng.hands[2] = [{"instance_id": 21, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.SEVEN}, {"instance_id": 22, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.SEVEN}]
	var p1_play := eng.play_card(1, 12, -1)
	_assert(p1_play.get("needs_color_choice", false), "+4 without chosen_color enters AWAITING_COLOR_CHOICE")
	var pick := eng.choose_wild_color(1, UnoCardData.CardColor.GREEN)
	_assert(pick.get("wild4_pending", false) and eng.get_current_player_id() == 2, "Choosing Wild color prompts next seat for +4 response")

	var ch_guilty := eng.challenge_wild4(2)
	_assert(ch_guilty.get("ok", false) and bool(ch_guilty.get("guilty", false)), "Challenging illegal +4 catches guilt")
	_assert(eng.get_player_hand(1).size() == 5, "Guilty +4 player draws 4 penalty cards (1 + 4 = 5)")
	_assert(eng.get_current_player_id() == 2, "Challenger keeps turn after winning +4 challenge")

	# Innocent +4: player 2 holds NO Green card
	eng.hands[2] = [
		{"instance_id": 21, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.SEVEN},
		{"instance_id": 23, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_FOUR},
	]
	eng.hands[3] = [{"instance_id": 31, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.FOUR}]
	eng.play_card(2, 23, UnoCardData.CardColor.YELLOW)
	var ch_innocent := eng.challenge_wild4(3)
	_assert(ch_innocent.get("ok", false) and not bool(ch_innocent.get("guilty", true)), "Challenging legal +4 proves innocence")
	_assert(eng.get_player_hand(3).size() == 7, "Failed challenger draws 6 cards (1 + 6 = 7)")
	_assert(eng.get_current_player_id() == 1, "Failed challenger loses turn cleanly")


func _test_draw_playable_and_reshuffle() -> void:
	print("-- 5. Draw Playable Offer, Keep & Pass, Discard Reshuffle --")
	var eng := UnoEngine.new()
	eng.setup_match([1, 2], UnoRuleset.classic(), 505)
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.current_player_index = 0
	eng.active_color = UnoCardData.CardColor.RED
	eng.discard_pile = [
		{"instance_id": 601, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.ONE},
		{"instance_id": 602, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.SIX},
		{"instance_id": 603, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.SEVEN},
	]
	# Empty draw_pile to force discard reshuffle while keeping top card 603
	eng.draw_pile = []
	var dr := eng.draw_card(1)
	_assert(dr.get("ok", false), "Draw succeeds via automatic discard reshuffle")
	_assert(eng.discard_pile.size() == 1 and int(eng.get_top_discard()["instance_id"]) == 603, "Top discard card 603 preserved after reshuffle")
	if bool(dr.get("playable", false)):
		var keep := eng.keep_drawn_card(1)
		_assert(keep.get("ok", false) and eng.get_current_player_id() == 2, "Player can keep drawn playable card and pass")
	else:
		_assert(eng.get_current_player_id() == 2, "Unplayable drawn card advances turn cleanly")


func _test_uno_callout_catch_and_scoring() -> void:
	print("-- 6. UNO! Shoutout, +2 Catch Penalty & Official Point Scoring --")
	var eng := UnoEngine.new()
	eng.setup_match([1, 2, 3], UnoRuleset.classic(), 606)
	eng.pending_phase = UnoEngine.PendingPhase.NONE
	eng.direction = 1
	eng.current_player_index = 0
	eng.discard_pile = [{"instance_id": 500, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.NINE}]
	eng.active_color = UnoCardData.CardColor.RED

	# Forget UNO when going 2 -> 1
	eng.hands[1] = [
		{"instance_id": 11, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.ONE},
		{"instance_id": 12, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.FOUR},
	]
	eng.play_card(1, 11)
	_assert(bool(eng.uno_vulnerable.get(1, false)), "Hitting 1 card without UNO marks seat vulnerable")
	var c_res := eng.catch_uno(2, 1)
	_assert(c_res.get("ok", false) and eng.get_player_hand(1).size() == 3, "Catching missed UNO inflicts +2 penalty cards")

	# Protected UNO pre-arm -> cannot be caught -> play winning card -> official score tally
	eng.current_player_index = 0
	eng.hands[1] = [
		{"instance_id": 13, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.TWO},
		{"instance_id": 14, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.THREE},
	]
	eng.hands[2] = [{"instance_id": 21, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD}] # 50 pts
	eng.hands[3] = [{"instance_id": 31, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.SKIP}, {"instance_id": 32, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.FIVE}] # 25 pts
	eng.declare_uno(1)
	eng.play_card(1, 13)
	_assert(bool(eng.uno_called.get(1, false)) and not bool(eng.uno_vulnerable.get(1, false)), "Declared UNO protects 1-card seat")
	var fail_catch := eng.catch_uno(2, 1)
	_assert(not fail_catch.get("ok", false), "Catch rejected when UNO was properly called")

	eng.current_player_index = 0
	var win_res := eng.play_card(1, 14)
	_assert(bool(win_res.get("won", false)) and eng.winner_id == 1, "Emptying final card wins round cleanly")
	_assert(eng.round_points == 75, "Official UNO scoring totals opponent cards accurately (50 + 20 + 5 = 75, got %d)" % eng.round_points)


func _test_bot_zero_peeking_proof() -> void:
	print("-- 7. Strict Fair-Play Zero-Peeking Bot Sandbox Proof --")
	var eng_a := UnoEngine.new()
	eng_a.setup_match([1, -1, -2, -3], UnoRuleset.classic(), 777)
	var eng_b := UnoEngine.new()
	eng_b.setup_match([1, -1, -2, -3], UnoRuleset.classic(), 777)

	# Mutate secret opponent hands & draw pile inside eng_b keeping counts/cards for -1 identical
	var h1_b: Array = eng_b.hands[1]
	for idx in range(h1_b.size()):
		h1_b[idx] = {"instance_id": 800 + idx, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_FOUR}
	eng_b.draw_pile.reverse()
	eng_b._pending_wild4_was_legal = not eng_a._pending_wild4_was_legal

	var obs_a := eng_a.get_bot_observation(-1)
	var obs_b := eng_b.get_bot_observation(-1)

	# Confirm observation exposes ZERO hidden arrays or secret flags
	var obs_props := {}
	for p in obs_a.get_property_list():
		obs_props[str(p["name"])] = true
	_assert(not obs_props.has("hands") and not obs_props.has("draw_pile") and not obs_props.has("pending_wild4_was_legal"), "UnoBotObservation contains zero opponent hands, zero draw pile cards, and zero hidden +4 truth")

	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 9001
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 9001
	var act_a := UnoBotAI.choose_turn_action(obs_a, rng_a)
	var act_b := UnoBotAI.choose_turn_action(obs_b, rng_b)
	_assert(str(act_a) == str(act_b), "Bot decision depends 0%% on opponent private hands or draw pile order (%s == %s)" % [str(act_a), str(act_b)])


func _test_full_simulated_bot_matches() -> void:
	print("-- 8. Simulated Full 4-Bot UNO Classic Matches --")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var completed := 0
	for s in [11, 22, 33, 44]:
		var eng := UnoEngine.new()
		eng.setup_match([-1, -2, -3, -4], UnoRuleset.classic(), s)
		var guard := 0
		while eng.winner_id == 0 and guard < 600:
			guard += 1
			var actor := eng.get_current_player_id()
			var obs := eng.get_bot_observation(actor)
			var act := UnoBotAI.choose_turn_action(obs, rng)
			match str(act.get("action", "")):
				"choose_color":
					eng.choose_wild_color(actor, int(act["color"]))
				"respond_wild4":
					if bool(act["challenge"]):
						eng.challenge_wild4(actor)
					else:
						eng.accept_wild4(actor)
				"play":
					if bool(act.get("call_uno", false)):
						eng.declare_uno(actor)
					eng.play_card(actor, int(act["instance_id"]), int(act.get("color", -1)))
				"keep_drawn":
					eng.keep_drawn_card(actor)
				"draw":
					eng.draw_card(actor)
		if eng.winner_id != 0:
			completed += 1
	_assert(completed == 4, "All 4 full simulated UNO Classic matches completed cleanly without stall (%d/4)" % completed)


func _test_hub_and_uno_table_ui() -> void:
	print("-- 9. Hub 4-Mode Selector, Bluff Isolation & UnoTable Scene Smoke --")
	var hub_packed := load("res://hub/scenes/HubMain.tscn") as PackedScene
	_assert(hub_packed != null, "HubMain.tscn loads cleanly")
	var hub := hub_packed.instantiate() as Control
	root.add_child(hub)
	current_scene = hub

	var tm := root.get_node_or_null("ThemeManager")
	var theme_before := str(tm.get("current_table_theme_id"))
	hub.call("_on_game_tile_pressed", "uno", true, "UNO")
	_assert(str(hub.get("_selected_game_id")) == "uno", "Switching tab activates 'uno'")
	_assert(str(tm.get("current_table_theme_id")) == theme_before, "Selecting UNO does not mutate ThemeManager's Bluff preset")
	var tiles: Array = hub.get("_uno_mode_tiles")
	_assert(tiles.size() == 4, "Hub UNO mode grid displays all 4 Bento modes")
	var rules_sec := hub.get("_rules_section") as Control
	_assert(rules_sec != null and not rules_sec.visible, "Bluff rule controls hide cleanly on UNO tab")

	# Verify all 4 UNO modes (including UNO Flip & Liar's UNO) are unlocked
	_assert(bool(tiles[2]["playable"]) and bool(tiles[3]["playable"]), "UNO Flip and Liar's UNO tiles are unlocked (playable == true)")
	(tiles[3]["button"] as Button).pressed.emit()
	_assert(str(hub.get("_selected_uno_mode")) == "uno_liars", "Tapping Liar's UNO tile selects 'uno_liars'")
	(tiles[0]["button"] as Button).pressed.emit()
	_assert(str(hub.get("_selected_uno_mode")) == "uno_classic", "Tapping UNO Classic restores 'uno_classic'")

	# Switch back to Bluff cleanly
	hub.call("_on_game_tile_pressed", "bluff", true, "Bluff")
	_assert(rules_sec != null and rules_sec.visible, "Switching back to Bluff restores Bluff controls cleanly")

	hub.queue_free()

	# Mount UnoTable cleanly in Portrait and check legal highlights + SDF rim
	var net := root.get_node_or_null("NetworkManager")
	net.call("configure_offline_bots", 3)
	net.set("pending_match_config", {"game_id": "uno", "uno_mode": "uno_classic", "player_count": 4})
	var table_packed := load("res://games/uno/scenes/UnoTable.tscn") as PackedScene
	_assert(table_packed != null, "UnoTable.tscn loads cleanly")
	var table := table_packed.instantiate() as Control
	root.add_child(table)
	current_scene = table

	var controller: UnoMatchController = table.get("_controller")
	_assert(controller != null and controller.engine.ruleset.mode_id == "uno_classic", "UnoTable mounts UnoMatchController with UNO Classic ruleset")
	var expected_start := 7
	if controller != null and controller.engine != null and controller.engine.discard_pile.size() == 1:
		if int((controller.engine.discard_pile[0] as Dictionary).get("value", -1)) == UnoCardData.CardValue.DRAW_TWO:
			expected_start = 9
	var hand_views: Dictionary = table.get("_hand_views")
	_assert(hand_views.size() == expected_start, "UnoTable deals %d starting cards into bottom tray (got %d)" % [expected_start, hand_views.size()])
	var seats: Dictionary = table.get("_seat_widgets")
	_assert(seats.size() == 3, "UnoTable renders all 3 opponent seats (Nova, Raze, Koi)")
	table.queue_free()
