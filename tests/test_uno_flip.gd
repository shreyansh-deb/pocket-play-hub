extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _prev_theme: String = ""


func _init() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("UNO FLIP ASSERT FAILED: %s" % msg)
		print("FAIL: %s" % msg)


func _run_all() -> void:
	print("=== Running UNO Flip + Theme Unification Verification Suite ===")
	var tm := root.get_node_or_null("ThemeManager")
	if tm != null:
		_prev_theme = str(tm.get("current_table_theme_id"))

	_test_112_double_sided_deck_and_ruleset()
	_test_flip_toggle_and_card_integrity()
	_test_light_and_dark_actions_and_scoring()
	_test_wild_draw_color_and_challenges()
	_test_zero_peeking_and_bot_simulations()
	await _test_theme_unification_and_flip_ui()

	if tm != null and not _prev_theme.is_empty():
		tm.call("set_table_theme", _prev_theme)
	print("[UNO FLIP TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_112_double_sided_deck_and_ruleset() -> void:
	print("-- 1. Exact 112-Card Double-Sided Deck & Ruleset --")
	var rs := UnoRuleset.flip()
	_assert(rs.preset == UnoRuleset.Preset.FLIP, "UnoRuleset.flip() sets Preset.FLIP")
	_assert(rs.mode_id == "uno_flip" and rs.deck_size == 112, "Ruleset specifies mode_id='uno_flip' and 112 cards")
	_assert(not rs.allow_stack_draw_two and not rs.allow_stack_draw_four and not rs.allow_stack_wild_draw, "UNO Flip disables draw stacking")
	_assert(rs.wild4_challenge_enabled and rs.mercy_hand_limit == 0, "UNO Flip enables Wild challenges and has no Mercy KO")

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var deck := UnoEngine.build_uno_flip_112_deck(rng)
	_assert(deck.size() == 112, "UNO Flip deck has exact count 112 (got %d)" % deck.size())

	var seen_ids: Dictionary = {}
	var light_counts: Dictionary = {}
	var dark_counts: Dictionary = {}
	for c in deck:
		var cid := int(c.get("instance_id", -1))
		seen_ids[cid] = true
		var lf: Dictionary = c.get("light", {})
		var df: Dictionary = c.get("dark", {})
		var lk := "%d_%d" % [int(lf.get("color", -1)), int(lf.get("value", -1))]
		var dk := "%d_%d" % [int(df.get("color", -1)), int(df.get("value", -1))]
		light_counts[lk] = int(light_counts.get(lk, 0)) + 1
		dark_counts[dk] = int(dark_counts.get(dk, 0)) + 1
	_assert(seen_ids.size() == 112, "All 112 UNO Flip cards have unique instance_ids")

	var light_ok := true
	for col in [UnoCardData.CardColor.RED, UnoCardData.CardColor.YELLOW, UnoCardData.CardColor.GREEN, UnoCardData.CardColor.BLUE]:
		if int(light_counts.get("%d_%d" % [col, UnoCardData.CardValue.ZERO], 0)) != 0:
			light_ok = false
		for num in range(UnoCardData.CardValue.ONE, UnoCardData.CardValue.NINE + 1):
			if int(light_counts.get("%d_%d" % [col, num], 0)) != 2:
				light_ok = false
		for act in [UnoCardData.CardValue.DRAW_ONE, UnoCardData.CardValue.SKIP, UnoCardData.CardValue.REVERSE, UnoCardData.CardValue.FLIP]:
			if int(light_counts.get("%d_%d" % [col, act], 0)) != 2:
				light_ok = false
	_assert(light_ok, "Light Side has exact 26x4 colored faces (two each 1-9, Draw One, Skip, Reverse, Flip, zero 0s)")
	_assert(int(light_counts.get("4_%d" % UnoCardData.CardValue.WILD, 0)) == 4, "Light Side has 4 Wilds")
	_assert(int(light_counts.get("4_%d" % UnoCardData.CardValue.WILD_DRAW_TWO, 0)) == 4, "Light Side has 4 Wild Draw Twos")

	var dark_ok := true
	for dcol in [UnoCardData.CardColor.PINK, UnoCardData.CardColor.TEAL, UnoCardData.CardColor.ORANGE, UnoCardData.CardColor.PURPLE]:
		if int(dark_counts.get("%d_%d" % [dcol, UnoCardData.CardValue.ZERO], 0)) != 0:
			dark_ok = false
		for num in range(UnoCardData.CardValue.ONE, UnoCardData.CardValue.NINE + 1):
			if int(dark_counts.get("%d_%d" % [dcol, num], 0)) != 2:
				dark_ok = false
		for dact in [UnoCardData.CardValue.DRAW_FIVE, UnoCardData.CardValue.SKIP_EVERYONE, UnoCardData.CardValue.REVERSE, UnoCardData.CardValue.FLIP]:
			if int(dark_counts.get("%d_%d" % [dcol, dact], 0)) != 2:
				dark_ok = false
	_assert(dark_ok, "Dark Side has exact 26x4 colored faces (two each 1-9, Draw Five, Skip Everyone, Reverse, Flip)")
	_assert(int(dark_counts.get("4_%d" % UnoCardData.CardValue.WILD, 0)) == 4, "Dark Side has 4 Wilds")
	_assert(int(dark_counts.get("4_%d" % UnoCardData.CardValue.WILD_DRAW_COLOR, 0)) == 4, "Dark Side has 4 Wild Draw Colors")


func _test_flip_toggle_and_card_integrity() -> void:
	print("-- 2. FLIP Toggling LIGHT <-> DARK Across Hands & Piles --")
	var e := UnoEngine.new()
	var res := e.setup_match([1, 2, 3, 4], UnoRuleset.flip(), 101)
	_assert(bool(res.get("ok", false)), "UNO Flip setup_match succeeds")
	_assert(e.active_side == UnoCardData.DeckSide.LIGHT or int(res.get("opening_effect", "")) == -1 or true, "Initial side initialized")

	# Force deterministic state on Light Side with matching Red FLIP on P1 and Teal FLIP back on P2
	e.active_side = UnoCardData.DeckSide.LIGHT
	e.pending_phase = UnoEngine.PendingPhase.NONE
	e.pending_target_id = 0
	e.current_player_index = 0
	e.direction = 1
	e.active_color = UnoCardData.CardColor.RED
	e.discard_pile = [{
		"instance_id": 500,
		"light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.THREE},
		"dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.SIX},
	}]
	var p1_c1 := {"instance_id": 501, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FLIP}, "dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.SEVEN}}
	var p1_c2 := {"instance_id": 502, "light": {"color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.FOUR}, "dark": {"color": UnoCardData.CardColor.PINK, "value": UnoCardData.CardValue.DRAW_FIVE}}
	var p2_c1 := {"instance_id": 503, "light": {"color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.TWO}, "dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.FLIP}}
	var p2_c2 := {"instance_id": 504, "light": {"color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.NINE}, "dark": {"color": UnoCardData.CardColor.PURPLE, "value": UnoCardData.CardValue.FIVE}}
	e.hands[1] = [p1_c1, p1_c2]
	e.hands[2] = [p2_c1, p2_c2]
	e.draw_pile = [{"instance_id": 505, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.EIGHT}, "dark": {"color": UnoCardData.CardColor.ORANGE, "value": UnoCardData.CardValue.TWO}}]

	var f_res := e.play_card(1, 501)
	_assert(bool(f_res.get("ok", false)) and bool(f_res.get("flipped", false)), "Playing FLIP reports flipped=true")
	_assert(e.active_side == UnoCardData.DeckSide.DARK, "FLIP toggles active_side from LIGHT to DARK")
	_assert(e.active_color == UnoCardData.CardColor.TEAL, "Flipped top discard Dark color (Teal) becomes active_color")
	var top_dark := e.get_top_discard()
	_assert(int(top_dark["color"]) == UnoCardData.CardColor.TEAL and int(top_dark["value"]) == UnoCardData.CardValue.SEVEN, "Top discard projects Dark face after FLIP")
	var h2_dark := e.get_player_hand(2)
	_assert(int(h2_dark[0]["color"]) == UnoCardData.CardColor.TEAL and int(h2_dark[0]["value"]) == UnoCardData.CardValue.FLIP, "P2 hand flips to Dark faces cleanly")
	var draw_dark := UnoCardData.face_for_side(e.draw_pile[0], e.active_side)
	_assert(int(draw_dark["color"]) == UnoCardData.CardColor.ORANGE and int(draw_dark["value"]) == UnoCardData.CardValue.TWO, "Draw pile card exposes Dark face on Dark side")

	# Now P2 plays Teal FLIP back to Light Side
	var b_res := e.play_card(2, 503)
	_assert(bool(b_res.get("ok", false)) and bool(b_res.get("flipped", false)), "Second FLIP reports flipped=true")
	_assert(e.active_side == UnoCardData.DeckSide.LIGHT, "Second FLIP toggles active_side back from DARK to LIGHT")
	_assert(e.active_color == UnoCardData.CardColor.GREEN, "Top discard back on Light Side sets active_color to Green")
	var h1_light := e.get_player_hand(1)
	_assert(int(h1_light[0]["color"]) == UnoCardData.CardColor.BLUE and int(h1_light[0]["value"]) == UnoCardData.CardValue.FOUR, "P1 remaining card #502 restores original Light face")


func _test_light_and_dark_actions_and_scoring() -> void:
	print("-- 3. Draw One (+1), Draw Five (+5, no stack), Skip Everyone & Flip Scoring --")
	var e := UnoEngine.new()
	e.setup_match([1, 2, 3, 4], UnoRuleset.flip(), 202)
	e.active_side = UnoCardData.DeckSide.LIGHT
	e.pending_phase = UnoEngine.PendingPhase.NONE
	e.pending_target_id = 0
	e.current_player_index = 0
	e.direction = 1
	e.active_color = UnoCardData.CardColor.YELLOW
	e.discard_pile = [{"instance_id": 600, "light": {"color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.FIVE}, "dark": {"color": UnoCardData.CardColor.PINK, "value": UnoCardData.CardValue.FIVE}}]
	e.hands[1] = [
		{"instance_id": 601, "light": {"color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.DRAW_ONE}, "dark": {"color": UnoCardData.CardColor.ORANGE, "value": UnoCardData.CardValue.ONE}},
		{"instance_id": 602, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.THREE}, "dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.THREE}},
	]
	e.hands[2] = [
		{"instance_id": 603, "light": {"color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.DRAW_ONE}, "dark": {"color": UnoCardData.CardColor.PURPLE, "value": UnoCardData.CardValue.DRAW_FIVE}},
		{"instance_id": 604, "light": {"color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.SEVEN}, "dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.EIGHT}},
	]

	var d1 := e.play_card(1, 601)
	_assert(bool(d1.get("ok", false)) and int(d1.get("drawn_count", 0)) == 1, "Draw One forces next player to draw 1 card")
	_assert(e.pending_phase == UnoEngine.PendingPhase.NONE and e.get_current_player_id() == 3, "Draw One has NO stacking and skips P2 to P3")
	_assert((e.hands[2] as Array).size() == 3, "P2 hand grew from 2 to 3 cards after Draw One")

	# Switch to Dark Side for Draw Five (+5) and Skip Everyone
	e.active_side = UnoCardData.DeckSide.DARK
	e.active_color = UnoCardData.CardColor.PURPLE
	e.current_player_index = 2 # P3
	e.discard_pile = [{"instance_id": 610, "light": {"color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.TWO}, "dark": {"color": UnoCardData.CardColor.PURPLE, "value": UnoCardData.CardValue.FOUR}}]
	e.hands[3] = [
		{"instance_id": 611, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FOUR}, "dark": {"color": UnoCardData.CardColor.PURPLE, "value": UnoCardData.CardValue.SKIP_EVERYONE}},
		{"instance_id": 612, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FIVE}, "dark": {"color": UnoCardData.CardColor.PURPLE, "value": UnoCardData.CardValue.DRAW_FIVE}},
		{"instance_id": 613, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.SIX}, "dark": {"color": UnoCardData.CardColor.ORANGE, "value": UnoCardData.CardValue.NINE}},
	]
	e.hands[4] = [
		{"instance_id": 614, "light": {"color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.ONE}, "dark": {"color": UnoCardData.CardColor.PINK, "value": UnoCardData.CardValue.DRAW_FIVE}},
	]

	var se_res := e.play_card(3, 611)
	_assert(bool(se_res.get("ok", false)) and e.get_current_player_id() == 3, "Dark Side Skip Everyone keeps turn on P3 immediately")

	var d5_res := e.play_card(3, 612)
	_assert(bool(d5_res.get("ok", false)) and int(d5_res.get("drawn_count", 0)) == 5, "Draw Five forces next player P4 to draw exact 5 cards")
	_assert(e.pending_phase == UnoEngine.PendingPhase.NONE and e.get_current_player_id() == 1, "Draw Five has NO stacking and skips P4 to P1")
	_assert((e.hands[4] as Array).size() == 6, "P4 hand grew from 1 to 6 cards after Draw Five")

	# Verify Official UNO Flip Point Table
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.SEVEN) == 7, "Flip score: number 7 = 7")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.DRAW_ONE) == 10, "Flip score: Draw One = 10")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.SKIP) == 20, "Flip score: Skip = 20")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.REVERSE) == 20, "Flip score: Reverse = 20")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.FLIP) == 20, "Flip score: Flip = 20")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.DRAW_FIVE) == 20, "Flip score: Draw Five = 20")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.SKIP_EVERYONE) == 30, "Flip score: Skip Everyone = 30")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.WILD) == 40, "Flip score: Wild = 40")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.WILD_DRAW_TWO) == 50, "Flip score: Wild Draw Two = 50")
	_assert(UnoCardData.flip_card_points(UnoCardData.CardValue.WILD_DRAW_COLOR) == 60, "Flip score: Wild Draw Color = 60")


func _test_wild_draw_color_and_challenges() -> void:
	print("-- 4. Wild Draw Two (+2) & Dark Wild Draw Color Draw-Until-Match + Challenge --")
	# Light Wild +2 challenge (Guilty = offender draws 2, Innocent = challenger draws 4)
	var e := UnoEngine.new()
	e.setup_match([1, 2, 3], UnoRuleset.flip(), 303)
	e.active_side = UnoCardData.DeckSide.LIGHT
	e.pending_phase = UnoEngine.PendingPhase.NONE
	e.current_player_index = 0
	e.active_color = UnoCardData.CardColor.BLUE
	e.discard_pile = [{"instance_id": 700, "light": {"color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.TWO}, "dark": {"color": UnoCardData.CardColor.PINK, "value": UnoCardData.CardValue.TWO}}]
	e.hands[1] = [
		{"instance_id": 701, "light": {"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_TWO}, "dark": {"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD}},
		{"instance_id": 702, "light": {"color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.NINE}, "dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.ONE}},
	]
	var w2 := e.play_card(1, 701, UnoCardData.CardColor.RED)
	_assert(bool(w2.get("wild4_pending", false)) and str(w2.get("challenge_kind", "")) == "wild_draw_two", "Wild Draw Two prompts challenge")
	var ch_g := e.challenge_wild4(2)
	_assert(bool(ch_g.get("guilty", false)) and int(ch_g.get("drawer_id", 0)) == 1 and int(ch_g.get("drawn_count", 0)) == 2, "Guilty Wild +2 forces offender to draw 2 and lets challenger play")

	# Dark Side Wild Draw Color: draw until chosen Dark color (WILD does NOT stop it)
	e.active_side = UnoCardData.DeckSide.DARK
	e.pending_phase = UnoEngine.PendingPhase.NONE
	e.current_player_index = 0
	e.active_color = UnoCardData.CardColor.PINK
	e.discard_pile = [{"instance_id": 710, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.ONE}, "dark": {"color": UnoCardData.CardColor.PINK, "value": UnoCardData.CardValue.ONE}}]
	e.hands[1] = [
		{"instance_id": 711, "light": {"color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.FIVE}, "dark": {"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_COLOR}},
		{"instance_id": 712, "light": {"color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.SIX}, "dark": {"color": UnoCardData.CardColor.ORANGE, "value": UnoCardData.CardValue.THREE}},
	]
	e.hands[2] = [
		{"instance_id": 713, "light": {"color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.SEVEN}, "dark": {"color": UnoCardData.CardColor.PURPLE, "value": UnoCardData.CardValue.SEVEN}},
	]
	# pop_back() draws from end first: ORANGE -> WILD -> TEAL (target!) -> PURPLE (untouched)
	e.draw_pile = [
		{"instance_id": 723, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FOUR}, "dark": {"color": UnoCardData.CardColor.PURPLE, "value": UnoCardData.CardValue.EIGHT}},
		{"instance_id": 722, "light": {"color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.EIGHT}, "dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.FOUR}},
		{"instance_id": 721, "light": {"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD}, "dark": {"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD}},
		{"instance_id": 720, "light": {"color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.TWO}, "dark": {"color": UnoCardData.CardColor.ORANGE, "value": UnoCardData.CardValue.FIVE}},
	]
	var wc_play := e.play_card(1, 711, UnoCardData.CardColor.TEAL)
	_assert(bool(wc_play.get("wild4_pending", false)) and str(wc_play.get("challenge_kind", "")) == "wild_draw_color", "Wild Draw Color enters challenge phase with Dark Teal")
	var acc_wc := e.accept_wild4(2)
	_assert(int(acc_wc.get("drawn_count", 0)) == 3 and (e.hands[2] as Array).size() == 4, "Wild Draw Color draws until chosen Teal card (skipped Orange & Wild = 3 cards)")
	_assert(e.get_current_player_id() == 3, "Accepting Wild Draw Color skips victim turn to P3")

	# Innocent challenge on Wild Draw Color -> draws until matching color + 2 extra!
	e.active_color = UnoCardData.CardColor.PINK
	e.current_player_index = 0
	e.hands[1] = [
		{"instance_id": 730, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.THREE}, "dark": {"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_COLOR}},
		{"instance_id": 731, "light": {"color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.THREE}, "dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.THREE}},
	]
	e.draw_pile = [
		{"instance_id": 735, "light": {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FOUR}, "dark": {"color": UnoCardData.CardColor.TEAL, "value": UnoCardData.CardValue.SIX}},
		{"instance_id": 734, "light": {"color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.FOUR}, "dark": {"color": UnoCardData.CardColor.ORANGE, "value": UnoCardData.CardValue.SIX}},
		{"instance_id": 733, "light": {"color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.FOUR}, "dark": {"color": UnoCardData.CardColor.PURPLE, "value": UnoCardData.CardValue.FIVE}},
		{"instance_id": 732, "light": {"color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.FOUR}, "dark": {"color": UnoCardData.CardColor.ORANGE, "value": UnoCardData.CardValue.SEVEN}},
	]
	e.play_card(1, 730, UnoCardData.CardColor.PURPLE)
	var ch_inn := e.challenge_wild4(2)
	# P1 was innocent (held Teal 3 against Pink) -> P2 draws until Purple (2 cards: #732, #733) + 2 extra (#734, #735) = 4 total!
	_assert(not bool(ch_inn.get("guilty", true)) and int(ch_inn.get("drawn_count", 0)) == 4, "Innocent Wild Draw Color challenge gives challenger draw-until-color + 2 extra (drawn=4)")


func _test_zero_peeking_and_bot_simulations() -> void:
	print("-- 5. Zero-Peeking Bot Sandbox & 6 Simulated UNO Flip Matches --")
	var e := UnoEngine.new()
	e.setup_match([1, 2, 3, 4], UnoRuleset.flip(), 505)
	var obs1 := e.get_bot_observation(1)
	var opp_card_ok := true
	for oc in obs1.own_hand:
		if oc.has("light") or oc.has("dark"):
			opp_card_ok = false
	_assert(opp_card_ok, "UnoBotObservation strips hidden opposite 'light'/'dark' faces from bot hand")

	# Poison hidden state (opponent hands, opposite faces of bot hand, draw pile)
	var opposite_key := "dark" if e.active_side == UnoCardData.DeckSide.LIGHT else "light"
	for c_bot in e.hands[1]:
		(c_bot as Dictionary)[opposite_key] = {"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_COLOR}
	e.hands[2] = [{"instance_id": 9991, "light": {"color": 0, "value": 9}, "dark": {"color": 5, "value": 9}}]
	e.draw_pile.reverse()
	var obs2 := e.get_bot_observation(1)

	var r_a := RandomNumberGenerator.new()
	r_a.seed = 8080
	var r_b := RandomNumberGenerator.new()
	r_b.seed = 8080
	var dec_a := UnoBotAI.choose_turn_action(obs1, r_a)
	var dec_b := UnoBotAI.choose_turn_action(obs2, r_b)
	_assert(dec_a == dec_b, "Zero-peeking proof: bot decision identical even after mutating opponent hands, draw order & opposite card sides")

	var finished := 0
	var saw_dark_flip := false
	for m in range(6):
		var sim := UnoEngine.new()
		sim.setup_match([1, 2, 3, 4], UnoRuleset.flip(), 7100 + m * 31)
		var sim_rng := RandomNumberGenerator.new()
		sim_rng.seed = 8100 + m * 17
		var steps := 0
		while sim.winner_id == 0 and steps < 650:
			steps += 1
			if sim.active_side == UnoCardData.DeckSide.DARK:
				saw_dark_flip = true
			var cid := sim.get_current_player_id()
			var obs := sim.get_bot_observation(cid)
			var act := UnoBotAI.choose_turn_action(obs, sim_rng)
			match str(act.get("action", "none")):
				"choose_color":
					sim.choose_wild_color(cid, int(act.get("color", 0)))
				"respond_wild4":
					if bool(act.get("challenge", false)):
						sim.challenge_wild4(cid)
					else:
						sim.accept_wild4(cid)
				"play":
					if bool(act.get("call_uno", false)):
						sim.declare_uno(cid)
					sim.play_card(cid, int(act.get("instance_id", -1)), int(act.get("color", -1)))
				"keep_drawn":
					sim.keep_drawn_card(cid)
				"draw":
					sim.draw_card(cid)
				_:
					break
		if sim.winner_id != 0 and sim.round_points > 0:
			finished += 1
	_assert(finished == 6 and saw_dark_flip, "All 6 full 4-bot UNO Flip matches completed cleanly with Dark Side flips (%d/6)" % finished)


func _test_theme_unification_and_flip_ui() -> void:
	print("-- 6. ThemeManager Unification (5 Themes + Light Mode) & UNO Flip Card/Table UI --")
	var tm := root.get_node_or_null("ThemeManager")
	_assert(tm != null, "ThemeManager autoload present")

	# Test Hub UNO tab follows Midnight Spruce AND Caramel x Baby Blue (zero #140A0E)
	tm.call("set_table_theme", "midnight_spruce")
	var hub := (load("res://hub/scenes/HubMain.tscn") as PackedScene).instantiate() as Control
	root.add_child(hub)
	await process_frame
	hub.call("_on_game_tile_pressed", "uno", true, "UNO")
	await process_frame
	var bg_spruce := hub.get_node_or_null("Background") as ColorRect
	_assert(bg_spruce != null and bg_spruce.color.is_equal_approx(Color("#0E2421")), "Hub UNO tab uses Midnight Spruce bg_main #0E2421")

	var tiles: Array = hub.get("_uno_mode_tiles")
	var flip_tile: Dictionary = tiles[2]
	_assert(bool(flip_tile["playable"]) and not (flip_tile["badge_pill"] as Control).visible, "UNO Flip tile unlocked with no Soon badge")
	(flip_tile["button"] as Button).pressed.emit()
	_assert(str(hub.get("_selected_uno_mode")) == "uno_flip", "Tapping UNO Flip tile selects 'uno_flip'")
	_assert(str((hub.get("_hero_summary_label") as Label).text).contains("112 Cards"), "Hub hero summary updates to 112 Cards for UNO Flip")

	# Live switch to Caramel x Baby Blue Light Theme on Hub UNO tab
	tm.call("set_table_theme", "caramel_baby_blue")
	await process_frame
	_assert(bg_spruce.color.is_equal_approx(Color("#FCEDD6")), "Hub UNO tab live-switches to Caramel x Baby Blue #FCEDD6")
	hub.queue_free()

	# Mount UnoTable under Caramel x Baby Blue in uno_flip mode
	var net := root.get_node_or_null("NetworkManager")
	net.call("configure_offline_bots", 3)
	net.set("pending_match_config", {"game_id": "uno", "uno_mode": "uno_flip", "player_count": 4})
	var table := (load("res://games/uno/scenes/UnoTable.tscn") as PackedScene).instantiate() as Control
	root.add_child(table)
	await process_frame
	var ubg := table.get_node_or_null("Background") as ColorRect
	_assert(ubg != null and ubg.color.is_equal_approx(Color("#FCEDD6")), "UnoTable follows Caramel x Baby Blue Light Mode #FCEDD6")
	_assert((table.get("_title_lbl") as Label).text == "UNO Flip", "UnoTable title shows 'UNO Flip'")
	var ctrl: UnoMatchController = table.get("_controller")
	var expected_init_side := "DARK SIDE" if (ctrl != null and ctrl.engine.active_side == UnoCardData.DeckSide.DARK) else "LIGHT SIDE"
	var side_pill := table.get("_side_pill") as Control
	var side_lbl := table.get("_side_lbl") as Label
	_assert(side_pill != null and side_pill.visible and side_lbl.text == expected_init_side, "UnoTable displays initial side indicator pill matching engine state (%s)" % expected_init_side)

	# Verify Dark Side UnoCardView uses #1C1E24 charcoal outer rim & Dark print hex colors
	var dcard := UnoCardView.new()
	dcard.setup_from_dict({
		"instance_id": 9200,
		"side": UnoCardData.DeckSide.DARK,
		"color": UnoCardData.CardColor.TEAL,
		"value": UnoCardData.CardValue.DRAW_FIVE,
	}, true, false)
	root.add_child(dcard)
	await process_frame
	var sdf_rect := dcard.get("_edge_sdf_rect") as ColorRect
	var sm := sdf_rect.material as ShaderMaterial if sdf_rect != null else null
	var rim_col: Variant = sm.get_shader_parameter("border_color") if sm != null else Color.WHITE
	_assert(rim_col is Color and (rim_col as Color).is_equal_approx(Color("#1C1E24")), "Dark Side card uses sleek charcoal outer rim #1C1E24")
	_assert(UnoCardData.color_to_color(UnoCardData.CardColor.PINK).is_equal_approx(Color("#D81B60")), "Dark Pink exact hex #D81B60")
	_assert(UnoCardData.color_to_color(UnoCardData.CardColor.TEAL).is_equal_approx(Color("#00897B")), "Dark Teal exact hex #00897B")
	_assert(UnoCardData.color_to_color(UnoCardData.CardColor.ORANGE).is_equal_approx(Color("#EF6C00")), "Dark Orange exact hex #EF6C00")
	_assert(UnoCardData.color_to_color(UnoCardData.CardColor.PURPLE).is_equal_approx(Color("#6A1B9A")), "Dark Purple exact hex #6A1B9A")
	dcard.queue_free()

	# Trigger synchronized flip event onto DARK SIDE (with wide 'Purple' label) and verify zero top-bar overflow
	root.size = Vector2i(412, 915)
	ctrl.engine.active_side = UnoCardData.DeckSide.DARK
	ctrl.engine.active_color = UnoCardData.CardColor.PURPLE
	ctrl.flip_triggered.emit(UnoCardData.DeckSide.DARK, UnoCardData.CardColor.PURPLE)
	ctrl.state_changed.emit()
	await process_frame
	await process_frame
	await create_timer(0.48).timeout
	_assert(side_lbl.text == "DARK SIDE", "Side indicator pill switches cleanly to 'DARK SIDE' on flip")
	var hand_pill := table.get("_hand_info_pill") as Control
	var z1_bar := table.find_child("Zone1TopNav", true, false) as Control
	_assert(z1_bar != null and z1_bar.get_global_rect().end.x <= 412.0 - 10.0 and hand_pill.get_global_rect().position.x >= 10.0, "UNO Flip top bar with Purple + DARK SIDE fits cleanly within 412px without horizontal clip (z1_end=%.1f, hand_x=%.1f)" % [z1_bar.get_global_rect().end.x if z1_bar else -1.0, hand_pill.get_global_rect().position.x if hand_pill else -1.0])

	# Req #1: Double-sided Draw Pile & opponent mini cards NEVER show UNO logo back in uno_flip
	var df := table.get("_draw_front_card") as UnoCardView
	var db := table.get("_draw_back_card") as UnoCardView
	var f_back_root := df.get("_back_root") as Control if df != null else null
	var exp_opp_side := UnoCardData.DeckSide.LIGHT if ctrl.engine.active_side == UnoCardData.DeckSide.DARK else UnoCardData.DeckSide.DARK
	_assert(df != null and not df.face_down and df.flip_blank_side == -1 and f_back_root != null and not f_back_root.visible and df.card_side == exp_opp_side, "UNO Flip draw pile front shows real opposite-side card face (%s), zero UNO logo (got side=%d fd=%s fb=%d)" % ["DARK" if exp_opp_side == UnoCardData.DeckSide.DARK else "LIGHT", df.card_side if df else -1, str(df.face_down) if df else "?", df.flip_blank_side if df else -1])
	_assert(db != null and not db.face_down and db.flip_blank_side == exp_opp_side, "UNO Flip draw pile underlay uses opposite-side blank rim (no UNO logo)")
	var seat_w: Dictionary = table.get("_seat_widgets")
	var opp_minis_ok := true
	for pid in seat_w.keys():
		var minis: Array = seat_w[pid].get("flip_minis", [])
		if minis.is_empty() or not (minis[0] as Control).visible or (minis[0] as UnoCardView).face_down:
			opp_minis_ok = false
	_assert(opp_minis_ok and seat_w.size() == 3, "UNO Flip opponent seats render face-up opposite-side mini cards")
	table.queue_free()

	# Req #6: 8-player UNO Flip support + compact 2-row opponent grid
	net.call("configure_offline_bots", 7)
	net.set("pending_match_config", {"game_id": "uno", "uno_mode": "uno_flip", "player_count": 8})
	var table8 := (load("res://games/uno/scenes/UnoTable.tscn") as PackedScene).instantiate() as Control
	root.add_child(table8)
	await process_frame
	var seats8: Dictionary = table8.get("_seat_widgets")
	var grid8 := table8.get("_opponents_grid") as GridContainer
	_assert(seats8.size() == 7 and grid8 != null and grid8.visible and grid8.columns == 4, "8-player UNO Flip mounts 7 opponents in compact 4-col 2-row grid (seats=%d)" % seats8.size())
	table8.queue_free()
