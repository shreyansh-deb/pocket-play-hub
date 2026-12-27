extends SceneTree
## Verification Suite for UNO Phase 4 — Liar's UNO:
## 1. Exact 112-card deck composition (108 base + 4 LIAR'S WILD) & Ruleset
## 2. Face-down bluffing, Trust, Caught Lying (+2 & return), Truthful Bait (+2 & skip), LIAR'S WILD trap
## 3. Last-card face-down challenge window before winning
## 4. Strict zero-peeking Bot Observation proof, card-counting suspicion & full 4-bot simulations
## 5. Hub all-4 unlocked tiles, LAN mode 'uno_liars', LIAR'S WILD 4x SVG art & UnoTable UI checks

var passed: int = 0
var failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("UNO LIARS ASSERT FAILED: " + msg)
		print("FAIL: " + msg)


func _init() -> void:
	await process_frame
	_test_112_deck_and_ruleset()
	_test_bluff_trust_and_liars_wild_mechanics()
	_test_last_card_challenge_window()
	_test_zero_peeking_and_bot_card_counting()
	_test_simulated_liars_matches()
	await _test_hub_lobby_card_art_and_ui()

	print("[LIARS UNO TEST SUMMARY] passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_112_deck_and_ruleset() -> void:
	print("-- 1. Exact 112-Card Liar's UNO Deck & Ruleset --")
	var rs := UnoRuleset.liars()
	_assert(rs.preset == UnoRuleset.Preset.LIARS and rs.mode_id == "uno_liars", "UnoRuleset.liars() sets LIARS preset & 'uno_liars' mode_id")
	_assert(rs.deck_size == 112, "Ruleset specifies 112 cards")
	var from_id := UnoRuleset.from_mode_id("uno_liars")
	_assert(from_id.preset == UnoRuleset.Preset.LIARS, "from_mode_id('uno_liars') resolves to LIARS")

	var deck := UnoEngine.build_uno_liars_112_deck()
	_assert(deck.size() == 112, "build_uno_liars_112_deck() creates exactly 112 cards")
	var seen_ids := {}
	var zeros := 0
	var nums_1_9 := 0
	var liars_wilds := 0
	var wild_draws := 0
	for c in deck:
		var cid := int(c["instance_id"])
		_assert(not seen_ids.has(cid), "Unique instance_id %d" % cid)
		seen_ids[cid] = true
		var val := int(c["value"])
		if val == UnoCardData.CardValue.ZERO:
			zeros += 1
		elif val >= UnoCardData.CardValue.ONE and val <= UnoCardData.CardValue.NINE:
			nums_1_9 += 1
		elif val == UnoCardData.CardValue.LIARS_WILD:
			liars_wilds += 1
		elif val == UnoCardData.CardValue.WILD_DRAW_FOUR:
			wild_draws += 1
	_assert(zeros == 4 and nums_1_9 == 72 and wild_draws == 4 and liars_wilds == 4, "Deck has 4 zeros, 72 1-9s, 4 Wild +4s, and 4 LIAR'S WILD cards")

	var eng := UnoEngine.new()
	var ids: Array[int] = [1, 2, 3, 4]
	var res := eng.setup_match(ids, UnoRuleset.liars(), 4242)
	_assert(res.get("ok", false) and int(res.get("deck_size", 0)) == 112, "setup_match initializes 112-card Liar's UNO cleanly")
	var top := eng.get_top_discard()
	_assert(int(top.get("value", -1)) != UnoCardData.CardValue.LIARS_WILD and int(top.get("value", -1)) != UnoCardData.CardValue.WILD_DRAW_FOUR, "Opening top discard skips Wild +4 & LIAR'S WILD")


func _test_bluff_trust_and_liars_wild_mechanics() -> void:
	print("-- 2. Face-Down Bluff, Caught Lying, Truthful Bait, LIAR'S WILD & Trust --")
	var eng := UnoEngine.new()
	var ids: Array[int] = [1, 2, 3, 4]
	eng.setup_match(ids, UnoRuleset.liars(), 101)

	# Controlled setup: top discard = Red 5
	eng.discard_pile = [{"instance_id": 500, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FIVE}]
	eng._revealed_discard_ids = {500: true}
	eng.active_color = UnoCardData.CardColor.RED
	eng.previous_active_color = UnoCardData.CardColor.RED
	eng.current_player_index = 0 # Player 1
	eng.top_discard_face_down = false
	eng.top_discard_claim.clear()

	# A) Bluff caught: P1 plays Blue 9 face-down claiming Red 7 (valid color match)
	eng.hands[1] = [
		{"instance_id": 601, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.NINE},
		{"instance_id": 602, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.TWO},
	]
	eng.hands[2] = [{"instance_id": 603, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.THREE}]
	var pfd := eng.play_face_down(1, 601, UnoCardData.CardColor.RED, UnoCardData.CardValue.SEVEN)
	_assert(pfd.get("ok", false) and eng.pending_phase == UnoEngine.PendingPhase.AWAITING_LIARS_CHALLENGE, "Face-down bluff enters AWAITING_LIARS_CHALLENGE")
	_assert(eng.pending_target_id == 2 and eng.top_discard_face_down, "Top discard stays hidden face-down for P2 challenge")
	var pub_top := eng.get_top_discard()
	_assert(int(pub_top.get("color", -1)) == UnoCardData.CardColor.RED and int(pub_top.get("value", -1)) == UnoCardData.CardValue.SEVEN and bool(pub_top.get("face_down", false)), "get_top_discard() exposes ONLY claimed Red 7 while hidden")
	_assert(int(pub_top.get("instance_id", -1)) != 601, "get_top_discard() does NOT leak secret instance_id 601")

	var res_caught := eng.resolve_liars_challenge(2, true)
	_assert(res_caught.get("ok", false) and bool(res_caught.get("lied", false)), "Calling Liar! catches Blue 9 claimed as Red 7")
	_assert((eng.hands[1] as Array).size() == 4, "Bluffer takes back revealed card (1->2) + draws 2 penalty cards (=4 total)")
	_assert(eng.get_current_player_id() == 2 and eng.active_color == UnoCardData.CardColor.RED, "Challenger P2 keeps the turn and active color restores to Red")
	_assert(not eng.top_discard_face_down and int(eng.get_top_discard().get("instance_id", -1)) == 500, "Discard pile restores previous Red 5 cleanly")

	# B) Truthful Bait: P2 plays actual Red 5 face-down claiming Red 5; P3 falsely calls Liar!
	eng.hands[2] = [
		{"instance_id": 610, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FIVE},
		{"instance_id": 611, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.FOUR},
	]
	eng.hands[3] = [{"instance_id": 612, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.ONE}]
	var pfd_bait := eng.play_face_down(2, 610, UnoCardData.CardColor.RED, UnoCardData.CardValue.FIVE)
	_assert(pfd_bait.get("ok", false), "Truthful card can be played face-down as bait")
	var res_bait := eng.resolve_liars_challenge(3, true)
	_assert(res_bait.get("ok", false) and not bool(res_bait.get("lied", true)), "Challenging truthful bait reveals truth (lied == false)")
	_assert((eng.hands[3] as Array).size() == 3 and (eng.hands[2] as Array).size() == 1, "False accuser P3 draws +2 penalty cards; bait stands")
	_assert(eng.get_current_player_id() == 4, "False accuser P3 loses their turn -> P4 is next")
	_assert(not eng.top_discard_face_down and int(eng.get_top_discard().get("instance_id", -1)) == 610, "Revealed truthful card stands face-up")

	# C) LIAR'S WILD Trap: P4 plays LIAR'S WILD face-down claiming Blue 5 (value match); P1 challenges -> accuser draws +2!
	eng.hands[4] = [
		{"instance_id": 108, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.LIARS_WILD},
		{"instance_id": 620, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.EIGHT},
	]
	var p1_before := (eng.hands[1] as Array).size()
	var pfd_lw := eng.play_face_down(4, 108, UnoCardData.CardColor.BLUE, UnoCardData.CardValue.FIVE)
	_assert(pfd_lw.get("ok", false), "LIAR'S WILD plays face-down with matching value claim Blue 5")
	var res_lw := eng.resolve_liars_challenge(1, true)
	_assert(res_lw.get("ok", false) and bool(res_lw.get("was_liars_wild", false)) and not bool(res_lw.get("lied", true)), "LIAR'S WILD passes any claim as truthful trap!")
	_assert((eng.hands[1] as Array).size() == p1_before + 2 and eng.active_color == UnoCardData.CardColor.BLUE, "Accuser draws +2 cards and claimed Blue becomes active color")
	_assert(eng.get_current_player_id() == 2, "Accuser P1 loses turn -> P2 up next")

	# D) Trust Flow + playing face-up on trusted card
	eng.hands[2] = [
		{"instance_id": 630, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.ONE},
		{"instance_id": 631, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.TWO},
	]
	eng.hands[3] = [
		{"instance_id": 632, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.NINE},
		{"instance_id": 633, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.THREE},
	]
	eng.play_face_down(2, 630, UnoCardData.CardColor.BLUE, UnoCardData.CardValue.SIX)
	var tr_res := eng.resolve_liars_challenge(3, false)
	_assert(tr_res.get("ok", false) and not bool(tr_res.get("challenged", true)), "Next player P3 trusts face-down play")
	_assert(eng.top_discard_face_down and eng.active_color == UnoCardData.CardColor.BLUE and eng.get_current_player_id() == 3, "Trusted card stays face-down, claimed color Blue active, P3 takes turn")
	var follow_up := eng.play_card(3, 632)
	_assert(follow_up.get("ok", false) and not eng.top_discard_face_down, "Playing legal face-up Blue 9 on trusted face-down card clears face-down state")

	# E) Jump-in Call Liar by non-next opponent (P4 jumping in when P1 is next after P3)
	eng.current_player_index = 2 # Restore turn to P3 cleanly
	eng.hands[3] = [{"instance_id": 640, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.ONE}]
	eng.play_face_down(3, 640, UnoCardData.CardColor.BLUE, UnoCardData.CardValue.FOUR) # bluff on final card, next is P4!
	# Let P1 (non-next opponent) call Liar directly before P4 trusts
	var jump_res := eng.resolve_liars_challenge(1, true)
	_assert(jump_res.get("ok", false) and bool(jump_res.get("lied", false)), "Non-next opponent P1 can jump in to call Liar before turn resolves")
	_assert(eng.get_current_player_id() == 1 and eng.winner_id == 0, "Catching P3 bluff denies victory and hands turn to P1")


func _test_last_card_challenge_window() -> void:
	print("-- 3. Last-Card Face-Down Challenge Window --")
	# Case 1: Last card bluff caught -> win denied!
	var eng := UnoEngine.new()
	var ids: Array[int] = [1, 2, 3]
	eng.setup_match(ids, UnoRuleset.liars(), 202)
	eng.discard_pile = [{"instance_id": 700, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.THREE}]
	eng.active_color = UnoCardData.CardColor.GREEN
	eng.top_discard_face_down = false
	eng.current_player_index = 0
	eng.hands[1] = [{"instance_id": 701, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.EIGHT}]
	eng.hands[2] = [{"instance_id": 702, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.TWO}]
	eng.hands[3] = [{"instance_id": 703, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.FOUR}]

	var lc := eng.play_face_down(1, 701, UnoCardData.CardColor.GREEN, UnoCardData.CardValue.SEVEN)
	_assert(lc.get("ok", false) and bool(lc.get("last_card", false)) and eng.winner_id == 0, "Final card played face-down opens challenge window before awarding win")
	var catch_lc := eng.resolve_liars_challenge(2, true)
	_assert(bool(catch_lc.get("lied", false)) and eng.winner_id == 0 and (eng.hands[1] as Array).size() == 3, "Catching final card bluff returns card +2 (=3) and prevents premature win")

	# Case 2: Final card is LIAR'S WILD & challenged -> accuser draws +2 then P1 wins with bonus points!
	eng.setup_match(ids, UnoRuleset.liars(), 203)
	eng.discard_pile = [{"instance_id": 710, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FOUR}]
	eng.active_color = UnoCardData.CardColor.RED
	eng.top_discard_face_down = false
	eng.current_player_index = 0
	eng.hands[1] = [{"instance_id": 109, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.LIARS_WILD}]
	eng.hands[2] = [{"instance_id": 711, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.ONE}]
	eng.hands[3] = [{"instance_id": 712, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.TWO}]

	eng.play_face_down(1, 109, UnoCardData.CardColor.RED, UnoCardData.CardValue.FOUR)
	var trap_win := eng.resolve_liars_challenge(2, true)
	_assert(trap_win.get("ok", false) and not bool(trap_win.get("lied", true)) and bool(trap_win.get("won", false)) and eng.winner_id == 1, "Challenging final-card LIAR'S WILD fails, awards +2 to accuser, then awards P1 win!")
	_assert((eng.hands[2] as Array).size() == 3 and int(eng.score_breakdown.get(2, 0)) >= 3, "Accuser P2 draws +2 penalty cards before round_points tally")

	# Case 3: Final card trusted -> winner awarded immediately!
	eng.setup_match(ids, UnoRuleset.liars(), 204)
	eng.discard_pile = [{"instance_id": 720, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.SIX}]
	eng.active_color = UnoCardData.CardColor.BLUE
	eng.top_discard_face_down = false
	eng.current_player_index = 0
	eng.hands[1] = [{"instance_id": 721, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.TWO}]
	eng.play_face_down(1, 721, UnoCardData.CardColor.BLUE, UnoCardData.CardValue.SIX)
	var tr_win := eng.resolve_liars_challenge(2, false)
	_assert(tr_win.get("ok", false) and bool(tr_win.get("won", false)) and eng.winner_id == 1, "Trusting final face-down bluff grants P1 victory")


func _test_zero_peeking_and_bot_card_counting() -> void:
	print("-- 4. Strict Zero-Peeking Sandbox & Fair Memory-Driven Bot AI --")
	var e1 := UnoEngine.new()
	var e2 := UnoEngine.new()
	var ids: Array[int] = [-1, -2, -3, -4]
	e1.setup_match(ids, UnoRuleset.liars(), 303)
	e2.setup_match(ids, UnoRuleset.liars(), 303)

	# Sync state up to P-1 playing a hidden face-down card claiming Green 6
	for e: UnoEngine in [e1, e2]:
		e.discard_pile.assign([{"instance_id": 800, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.TWO}])
		e._revealed_discard_ids = {800: true}
		e.active_color = UnoCardData.CardColor.GREEN
		e.top_discard_face_down = false
		e.current_player_index = 0
		e.hands[-1] = [
			{"instance_id": 801, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.NINE},
			{"instance_id": 802, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.ONE},
		]
	# On e2, mutate hidden face-down card into an actual Green 6 (truthful) while e1 stays lying Red 9, AND swap opponent hands!
	e2.hands[-1][0] = {"instance_id": 801, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.SIX}
	e2.hands[-3] = [{"instance_id": 898, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.ZERO}]
	e2.hands[-4] = [{"instance_id": 899, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.LIARS_WILD}]

	e1.play_face_down(-1, 801, UnoCardData.CardColor.GREEN, UnoCardData.CardValue.SIX)
	e2.play_face_down(-1, 801, UnoCardData.CardColor.GREEN, UnoCardData.CardValue.SIX)

	var o1 := e1.get_bot_observation(-2)
	var o2 := e2.get_bot_observation(-2)
	_assert(o1.top_discard == o2.top_discard, "Bot observation top_discard is bit-identical regardless of hidden face-down card")
	_assert(o1.visible_discard_counts == o2.visible_discard_counts, "visible_discard_counts ignores hidden face-down card completely")
	_assert(o1.own_hand == o2.own_hand, "Observing bot -2 sees identical own hand")

	var dec1 := UnoBotAI.choose_turn_action(o1, RandomNumberGenerator.new())
	# Re-seed identical RNGs for strict equality
	var ra := RandomNumberGenerator.new()
	ra.seed = 777
	var rb := RandomNumberGenerator.new()
	rb.seed = 777
	var d_a := UnoBotAI.choose_turn_action(o1, ra)
	var d_b := UnoBotAI.choose_turn_action(o2, rb)
	_assert(d_a == d_b and str(d_a.get("action", "")) == "respond_liars", "Bot Liar's decision is 100%% blind to secret card & opponent hands (dec1=%s)" % str(dec1))

	# Verify card counting escalates Call Liar! rate when both printed Red 7s are publicly visible!
	var obs_impossible := e1.get_bot_observation(-2)
	obs_impossible.pending_liars_claim = {"color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.SEVEN}
	obs_impossible.visible_discard_counts["%d_%d" % [UnoCardData.CardColor.RED, UnoCardData.CardValue.SEVEN]] = 2
	var caught_imp := 0
	var r_cnt := RandomNumberGenerator.new()
	r_cnt.seed = 909
	for _t in range(200):
		var cd := UnoBotAI.choose_turn_action(obs_impossible, r_cnt)
		if bool(cd.get("challenge", false)):
			caught_imp += 1
	_assert(caught_imp >= 145, "Card-counting bot challenges impossible 2/2 visible Red 7 claim reliably (%d/200)" % caught_imp)


func _test_simulated_liars_matches() -> void:
	print("-- 5. 6 Full 4-Bot Fair-Play Liar's UNO Simulations --")
	var finished := 0
	var total_bluffs := 0
	var total_challenges := 0
	for m in range(6):
		var eng := UnoEngine.new()
		var ids: Array[int] = [-1, -2, -3, -4]
		eng.setup_match(ids, UnoRuleset.liars(), 5000 + m * 71)
		var rng := RandomNumberGenerator.new()
		rng.seed = 6000 + m * 97
		var steps := 0
		while eng.winner_id == 0 and steps < 900:
			steps += 1
			var cur := eng.get_current_player_id()
			var obs := eng.get_bot_observation(cur)
			var act := UnoBotAI.choose_turn_action(obs, rng)
			var res := {}
			match str(act.get("action", "none")):
				"choose_color":
					res = eng.choose_wild_color(cur, int(act.get("color", 0)))
				"respond_wild4":
					res = eng.challenge_wild4(cur) if bool(act.get("challenge", false)) else eng.accept_wild4(cur)
				"respond_liars":
					var chg := bool(act.get("challenge", false))
					if chg:
						total_challenges += 1
					res = eng.resolve_liars_challenge(cur, chg)
				"play_face_down":
					total_bluffs += 1
					if bool(act.get("call_uno", false)):
						eng.declare_uno(cur)
					res = eng.play_face_down(cur, int(act.get("instance_id", -1)), int(act.get("claim_color", 0)), int(act.get("claim_value", 0)))
				"play":
					if bool(act.get("call_uno", false)):
						eng.declare_uno(cur)
					res = eng.play_card(cur, int(act.get("instance_id", -1)), int(act.get("color", -1)))
				"keep_drawn":
					res = eng.keep_drawn_card(cur)
				"draw":
					res = eng.draw_card(cur)
				_:
					break
			if not res.get("ok", false):
				push_error("Bot action failed in Liar's sim #%d: %s -> %s" % [m, str(act), str(res)])
				break
		if eng.winner_id != 0:
			finished += 1
	_assert(finished == 6 and total_bluffs > 0 and total_challenges > 0, "All 6 4-bot Liar's UNO matches finish cleanly (bluffs=%d, challenges=%d)" % [total_bluffs, total_challenges])


func _test_hub_lobby_card_art_and_ui() -> void:
	print("-- 6. Hub All-4 Unlocked, LAN 'uno_liars', LIAR'S WILD SVG & UnoTable Liar's UI --")
	var tm := root.get_node_or_null("ThemeManager")
	tm.call("set_table_theme", "midnight_spruce")
	var hub := (load("res://hub/scenes/HubMain.tscn") as PackedScene).instantiate() as Control
	root.add_child(hub)
	await process_frame

	hub.call("_on_game_tile_pressed", "uno", true, "UNO")
	await process_frame
	var tiles: Array = hub.get("_uno_mode_tiles")
	_assert(tiles.size() == 4, "Hub UNO mode grid displays 4 tiles")
	for idx in range(4):
		var t: Dictionary = tiles[idx]
		_assert(bool(t["playable"]) and not (t["badge_pill"] as Control).visible, "UNO mode tile %d is unlocked with no Soon badge" % idx)

	(tiles[3]["button"] as Button).pressed.emit()
	await process_frame
	_assert(str(hub.get("_selected_uno_mode")) == "uno_liars", "Tapping Liar's UNO tile sets _selected_uno_mode = 'uno_liars'")
	_assert(str((hub.get("_hero_summary_label") as Label).text).contains("112 Cards"), "Hub hero summary shows 112 Cards for Liar's UNO")
	_assert(str((hub.get("_uno_modes_hint") as Label).text) == "All 4 modes ready", "Hub mode header reads 'All 4 modes ready'")

	# Check LIAR'S WILD SVG artwork inside UnoCardView
	var lw_card := UnoCardView.new()
	lw_card.setup_from_dict({
		"instance_id": 9108,
		"color": UnoCardData.CardColor.WILD,
		"value": UnoCardData.CardValue.LIARS_WILD,
	}, true, false)
	root.add_child(lw_card)
	await process_frame
	_assert(lw_card is BaseCardView, "LIAR'S WILD card extends BaseCardView cardstock")
	var lw_cicon := lw_card.get("_center_icon") as TextureRect
	var lw_tl := lw_card.get("_tl_label") as Label
	var lw_oval := lw_card.get("_oval_rect") as TextureRect
	_assert(lw_oval != null and lw_oval.visible, "LIAR'S WILD shows tilted oval inside black card")
	_assert(lw_cicon != null and lw_cicon.visible and lw_cicon.texture == UnoCardView.WILD_LIARS_MASK_TEX, "LIAR'S WILD uses 4x SVG wild_liars_mask texture")
	_assert(lw_tl != null and lw_tl.text == "LIAR", "LIAR'S WILD corner badge displays 'LIAR'")
	lw_card.queue_free()

	# Verify LAN Room preference handoff sends game_id='uno' + uno_mode='uno_liars'
	var net := root.get_node_or_null("NetworkManager")
	net.call("apply_hub_preferences", {"game_id": "uno", "uno_mode": "uno_liars", "target_players": 4})
	_assert(str(net.get("room_config").get("uno_mode", "")) == "uno_liars", "NetworkManager room_config stores uno_mode='uno_liars' for LAN")
	hub.queue_free()

	# Mount UnoTable in Portrait 412x915 under 'uno_liars' and drive live bluff + reveal UI
	root.size = Vector2i(412, 915)
	net.call("configure_offline_bots", 3)
	net.set("pending_match_config", {"game_id": "uno", "uno_mode": "uno_liars", "player_count": 4})
	var table := (load("res://games/uno/scenes/UnoTable.tscn") as PackedScene).instantiate() as Control
	root.add_child(table)
	await process_frame

	var ctrl: UnoMatchController = table.get("_controller")
	_assert(ctrl.engine.ruleset.mode_id == "uno_liars" and (table.get("_title_lbl") as Label).text == "Liar's UNO", "UnoTable mounts Liar's UNO cleanly")

	# Put human in control of turn 1 & tap a card in hand -> verify Play Face-Down row appears inside bounds
	ctrl.engine.discard_pile = [{"instance_id": 950, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.FIVE}]
	ctrl.engine.active_color = UnoCardData.CardColor.RED
	ctrl.engine.top_discard_face_down = false
	ctrl.engine.pending_phase = UnoEngine.PendingPhase.NONE
	ctrl.engine.current_player_index = ctrl.engine.player_order.find(1)
	ctrl.engine.hands[1] = [
		{"instance_id": 951, "color": UnoCardData.CardColor.BLUE, "value": UnoCardData.CardValue.NINE},
		{"instance_id": 952, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.THREE},
	]
	ctrl.state_changed.emit()
	await process_frame

	table.call("_on_hand_card_pressed", 951)
	await process_frame
	var play_row := table.get("_liars_play_row") as Control
	var play_up := table.get("_liars_play_up_btn") as Button
	var play_down := table.get("_liars_play_down_btn") as Button
	_assert(play_row != null and play_row.visible and play_down.visible and not play_up.visible, "Selecting non-matching card hides Play and shows Play Face-Down")

	table.call("_on_hand_card_pressed", 952)
	await process_frame
	_assert(play_up.visible and play_down.visible, "Selecting matching card shows both Play and Play Face-Down side-by-side")

	# Open Claim Sheet and verify hole-free chip grids + Zone 5 safe bounds
	table.call("_on_liars_play_down_pressed")
	await process_frame
	var cl_ov := table.get("_claim_overlay") as Control
	var cl_num_grid := table.get("_claim_num_grid") as GridContainer
	var cl_act_row := table.get("_claim_act_row") as HBoxContainer
	var z5 := table.get("_zone5_panel") as Control
	_assert(cl_ov != null and cl_ov.visible, "Claim Sheet opens when tapping Play Face-Down")
	_assert(cl_num_grid.columns == 5 and cl_num_grid.get_child_count() == 10 and cl_act_row.get_child_count() == 3, "Claim Sheet has hole-free 5x2 number grid + 3-button action row")
	_assert(z5 != null and z5.get_global_rect().end.y <= 915.0, "Zone 5 hand tray stays cleanly inside 915px bottom bound")

	# Submit bluff claim via UI flow -> verify Claimed pill & face-down discard
	table.call("_submit_liars_claim", UnoCardData.CardColor.RED, UnoCardData.CardValue.SEVEN)
	await process_frame
	var ch_row := table.get("_liars_challenge_row") as Control
	var call_btn := table.get("_liars_call_btn") as Button
	var trust_btn := table.get("_liars_trust_btn") as Button
	var claim_pill := table.get("_claim_badge_pill") as Control
	var top_card: UnoCardView = table.get("_discard_top_card")
	_assert(claim_pill != null and claim_pill.visible and top_card.face_down, "Face-down play shows face-down discard + Claimed pill")
	_assert(not ch_row.visible, "Bluffer does not see Call Liar strip on their own bluff")

	# Have next bot trust, then have bot play a face-down bluff so Human sees Call Liar! + Trust!
	var next_bot := int(ctrl.engine.pending_target_id)
	ctrl.request_resolve_liars_challenge(next_bot, false)
	var prev_bot := int(ctrl.engine.player_order[ctrl.engine.player_order.size() - 1])
	ctrl.engine.current_player_index = ctrl.engine.player_order.find(prev_bot)
	ctrl.engine.hands[prev_bot] = [{"instance_id": 970, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.TWO}]
	ctrl.request_play_face_down(prev_bot, 970, UnoCardData.CardColor.RED, UnoCardData.CardValue.SEVEN, false)
	await process_frame
	_assert(ch_row != null and ch_row.visible and call_btn != null and call_btn.visible and trust_btn != null and trust_btn.visible, "Human sees Call Liar! and Trust buttons when previous opponent plays face-down")

	# Switch live to Caramel Light Mode and confirm Claimed badge + Call Liar! remain high contrast
	tm.call("set_table_theme", "caramel_baby_blue")
	await process_frame
	var ubg := table.get_node_or_null("Background") as ColorRect
	_assert(ubg != null and ubg.color.is_equal_approx(Color("#FCEDD6")), "Liar's UNO UnoTable follows Caramel x Baby Blue Light Mode")

	table.call("_on_liars_call_pressed")
	await process_frame
	var rev_ov := table.get("_liars_reveal_overlay") as Control
	_assert(rev_ov != null and rev_ov.visible, "Tapping Call Liar! opens perspective reveal flip overlay")
	tm.call("set_table_theme", "midnight_spruce")
	table.queue_free()
