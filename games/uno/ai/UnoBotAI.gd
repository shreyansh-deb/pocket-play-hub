class_name UnoBotAI
extends RefCounted
## Fair-play UNO Classic & No Mercy Bot AI operating EXCLUSIVELY on UnoEngine.UnoBotObservation.
## Never inspects opponent hands, draw pile order, or hidden +4 legality flags.

const UNO_CALL_PROBABILITY := 0.88


static func is_card_playable_from_obs(obs: UnoEngine.UnoBotObservation, card_dict: Dictionary) -> bool:
	if obs == null or obs.winner_id != 0 or obs.bot_id != obs.current_player_id:
		return false
	if obs.eliminated_seats.has(obs.bot_id):
		return false
	var c_col := int(card_dict.get("color", -1))
	var c_val := int(card_dict.get("value", -1))
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE:
		if obs.bot_id != obs.pending_target_id or obs.pending_draw_stack <= 0:
			return false
		var pen := UnoCardData.draw_penalty_amount(c_val)
		return pen > 0 and pen >= obs.min_stack_value
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_DRAWN_DECISION:
		if int(card_dict.get("instance_id", -1)) != int(obs.pending_drawn_card.get("instance_id", -2)):
			return false
	if c_col == UnoCardData.CardColor.WILD or UnoCardData.is_wild_value(c_val):
		return true
	if c_col == obs.active_color:
		return true
	if not obs.top_discard.is_empty() and c_val == int(obs.top_discard.get("value", -99)):
		return true
	return false


static func choose_best_color(obs: UnoEngine.UnoBotObservation, rng: RandomNumberGenerator = null) -> int:
	var valid_cols := UnoCardData.side_colors(obs.active_side)
	var counts := {}
	for vc in valid_cols:
		counts[vc] = 0
	for c in obs.own_hand:
		var col := int(c.get("color", -1))
		if counts.has(col):
			var weight := 2 if UnoCardData.is_action_value(int(c.get("value", 0))) else 1
			counts[col] = int(counts[col]) + weight

	var best_cols: Array[int] = []
	var best_score := -1
	for col in valid_cols:
		var sc := int(counts[col])
		if sc > best_score:
			best_score = sc
			best_cols = [int(col)]
		elif sc == best_score:
			best_cols.append(int(col))
	if best_cols.is_empty():
		return valid_cols[0]
	if rng != null and best_cols.size() > 1:
		return best_cols[rng.randi_range(0, best_cols.size() - 1)]
	return best_cols[0]


static func choose_swap_target(obs: UnoEngine.UnoBotObservation, rng: RandomNumberGenerator) -> int:
	var best_pids: Array[int] = []
	var min_cnt := 999
	for pid in obs.player_order:
		if pid == obs.bot_id or obs.eliminated_seats.has(pid):
			continue
		var cnt := int(obs.hand_counts.get(pid, 7))
		if cnt < min_cnt:
			min_cnt = cnt
			best_pids = [pid]
		elif cnt == min_cnt:
			best_pids.append(pid)
	if best_pids.is_empty():
		return 0
	if rng != null and best_pids.size() > 1:
		return best_pids[rng.randi_range(0, best_pids.size() - 1)]
	return best_pids[0]


static func choose_turn_action(obs: UnoEngine.UnoBotObservation, rng: RandomNumberGenerator) -> Dictionary:
	if obs == null or obs.winner_id != 0 or obs.eliminated_seats.has(obs.bot_id):
		return {"action": "none"}

	# 1. Pending opening / wild color pick
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_COLOR_CHOICE and obs.pending_target_id == obs.bot_id:
		return {"action": "choose_color", "color": choose_best_color(obs, rng)}

	# 2. Pending Classic Wild +4 challenge / accept prompt
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_WILD4_RESPONSE and obs.pending_target_id == obs.bot_id:
		var should_challenge := _should_challenge_wild4(obs, rng)
		return {"action": "respond_wild4", "challenge": should_challenge}

	# 3. Pending 7's Swap target selection
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_SWAP_TARGET and obs.pending_target_id == obs.bot_id:
		return {"action": "swap_target", "target_id": choose_swap_target(obs, rng)}

	# 4. Pending Wild Color Roulette color selection
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_ROULETTE_COLOR and obs.pending_target_id == obs.bot_id:
		return {"action": "roulette_color", "color": choose_best_color(obs, rng)}

	# 5. Pending No Mercy Draw Stack response: play lowest valid stack card or accept penalty
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE and obs.pending_target_id == obs.bot_id:
		var stackable: Array[Dictionary] = []
		for c in obs.own_hand:
			if is_card_playable_from_obs(obs, c):
				stackable.append(c)
		if stackable.is_empty():
			return {"action": "accept_penalty"}
		# Prefer lowest valid stack value (saving +10 for emergencies)
		stackable.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var pa := UnoCardData.draw_penalty_amount(int(a.get("value", 0)))
			var pb := UnoCardData.draw_penalty_amount(int(b.get("value", 0)))
			if pa != pb:
				return pa < pb
			return int(a.get("color", 0)) < int(b.get("color", 0))
		)
		var picked: Dictionary = stackable[0]
		var picked_c := choose_best_color(obs, rng) if int(picked.get("color", -1)) == UnoCardData.CardColor.WILD else -1
		return {
			"action": "play",
			"instance_id": int(picked.get("instance_id", -1)),
			"color": picked_c,
			"call_uno": _should_call_uno_on_play(obs, rng),
		}

	# 5b. Pending Liar's UNO Challenge / Trust decision
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_LIARS_CHALLENGE and obs.pending_target_id == obs.bot_id:
		return {"action": "respond_liars", "challenge": _should_call_liar(obs, rng)}

	# 6. Pending Play Drawn vs Keep & Pass decision
	if obs.pending_phase == UnoEngine.PendingPhase.AWAITING_DRAWN_DECISION and obs.pending_target_id == obs.bot_id:
		var drawn := obs.pending_drawn_card
		if not drawn.is_empty() and is_card_playable_from_obs(obs, drawn):
			var dv := int(drawn.get("value", 0))
			var chosen_c := choose_best_color(obs, rng) if (int(drawn.get("color", -1)) == UnoCardData.CardColor.WILD and dv != UnoCardData.CardValue.WILD_COLOR_ROULETTE) else -1
			var swap_t := choose_swap_target(obs, rng) if (obs.ruleset_mode_id == "uno_no_mercy" and dv == UnoCardData.CardValue.SEVEN) else 0
			return {
				"action": "play",
				"instance_id": int(drawn.get("instance_id", -1)),
				"color": chosen_c,
				"swap_target": swap_t,
				"call_uno": _should_call_uno_on_play(obs, rng),
			}
		return {"action": "keep_drawn"}

	if obs.bot_id != obs.current_player_id or obs.pending_phase != UnoEngine.PendingPhase.NONE:
		return {"action": "none"}

	var is_liars := (obs.ruleset_mode_id == "uno_liars")
	var legal: Array[Dictionary] = []
	for c in obs.own_hand:
		if is_card_playable_from_obs(obs, c):
			legal.append(c)

	if is_liars and not obs.own_hand.is_empty():
		var liars_choice := _choose_liars_turn_action(obs, legal, rng)
		if not liars_choice.is_empty():
			return liars_choice

	if legal.is_empty():
		return {"action": "draw"}

	var is_mercy := (obs.ruleset_mode_id == "uno_no_mercy")
	var is_flip := (obs.ruleset_mode_id == "uno_flip")
	var next_pid := _get_next_active_player_id(obs)
	var next_count := int(obs.hand_counts.get(next_pid, 7))
	var urgent_attack := next_count <= (3 if is_mercy else 2)
	var has_active_col := _has_active_color_in_own_hand(obs)

	var min_opp_count := 99
	for pid in obs.player_order:
		if pid != obs.bot_id and not obs.eliminated_seats.has(pid):
			min_opp_count = mini(min_opp_count, int(obs.hand_counts.get(pid, 7)))

	var color_totals := _count_by_color(obs.own_hand)
	var active_col_cnt := int(color_totals.get(obs.active_color, 0))

	var best_card: Dictionary = legal[0]
	var best_score := -9999.0
	for c in legal:
		var val := int(c.get("value", 0))
		var col := int(c.get("color", 0))
		var pts := UnoCardData.flip_card_points(val) if is_flip else UnoCardData.card_points(val)
		var score := float(pts) * 1.1

		if col == obs.active_color:
			score += 6.0

		if is_mercy:
			if val == UnoCardData.CardValue.DISCARD_ALL:
				var same_c := int(color_totals.get(col, 0))
				score += 58.0 if same_c >= 3 else (24.0 if same_c == 2 else 2.0)
			elif val == UnoCardData.CardValue.SKIP_EVERYONE:
				score += 36.0
			elif val == UnoCardData.CardValue.SEVEN:
				# Swap when holding big hand against small opponent, avoid if bot already near win!
				if obs.own_hand.size() >= min_opp_count + 2:
					score += 42.0
				elif obs.own_hand.size() <= 2 and min_opp_count > 3:
					score -= 48.0
			elif val == UnoCardData.CardValue.ZERO:
				if obs.own_hand.size() >= next_count + 3:
					score += 28.0
				elif obs.own_hand.size() <= 2 and next_count > 3:
					score -= 40.0

		if is_flip:
			if val == UnoCardData.CardValue.FLIP:
				# Smart Flip heuristic: flip when stuck on weak color OR opponent nears UNO (<= 2 cards)
				if min_opp_count <= 2:
					score += 44.0
				elif active_col_cnt <= 1 and obs.own_hand.size() >= 3:
					score += 34.0
				elif active_col_cnt >= 4 and obs.own_hand.size() >= 5:
					score -= 18.0
			elif val == UnoCardData.CardValue.SKIP_EVERYONE:
				score += 38.0

		if urgent_attack:
			var draw_amt := UnoCardData.draw_penalty_amount(val)
			if draw_amt > 0:
				score += 35.0 + float(draw_amt) * 4.0
			elif val == UnoCardData.CardValue.WILD_DRAW_COLOR:
				score += 52.0
			elif val == UnoCardData.CardValue.WILD_COLOR_ROULETTE:
				score += 40.0
			elif val == UnoCardData.CardValue.SKIP or val == UnoCardData.CardValue.SKIP_EVERYONE:
				score += 42.0
			elif val == UnoCardData.CardValue.REVERSE:
				score += 34.0
		else:
			if val == UnoCardData.CardValue.WILD_DRAW_SIX or val == UnoCardData.CardValue.WILD_DRAW_TEN:
				# Keep massive stack weapons in reserve unless hand is huge or emptying
				if obs.own_hand.size() > 3:
					score -= 26.0
			elif val == UnoCardData.CardValue.WILD_DRAW_FOUR or val == UnoCardData.CardValue.WILD_DRAW_TWO or val == UnoCardData.CardValue.WILD_DRAW_COLOR:
				if has_active_col and not is_mercy:
					score -= 35.0
				elif obs.own_hand.size() > 3:
					score -= 12.0
			elif val == UnoCardData.CardValue.WILD:
				score -= 8.0

		if obs.own_hand.size() == 1:
			score += 120.0
		elif obs.own_hand.size() == 2 and col != UnoCardData.CardColor.WILD:
			score += 10.0

		if rng != null:
			score += rng.randf_range(-2.5, 2.5)
		if score > best_score:
			best_score = score
			best_card = c

	var b_val := int(best_card.get("value", 0))
	var picked_color := -1
	if int(best_card.get("color", -1)) == UnoCardData.CardColor.WILD and b_val != UnoCardData.CardValue.WILD_COLOR_ROULETTE:
		picked_color = choose_best_color(obs, rng)
	var swap_t := choose_swap_target(obs, rng) if (is_mercy and b_val == UnoCardData.CardValue.SEVEN) else 0

	return {
		"action": "play",
		"instance_id": int(best_card.get("instance_id", -1)),
		"color": picked_color,
		"swap_target": swap_t,
		"call_uno": _should_call_uno_on_play(obs, rng),
	}


static func pick_catchable_target(obs: UnoEngine.UnoBotObservation, rng: RandomNumberGenerator) -> int:
	if obs == null or obs.winner_id != 0 or obs.eliminated_seats.has(obs.bot_id):
		return 0
	for pid in obs.player_order:
		if pid == obs.bot_id or obs.eliminated_seats.has(pid):
			continue
		if int(obs.hand_counts.get(pid, 7)) == 1 and bool(obs.uno_vulnerable.get(pid, false)):
			if rng.randf() < 0.65:
				return pid
	return 0


static func _count_by_color(hand: Array[Dictionary]) -> Dictionary:
	var counts := {}
	for c in hand:
		var col := int(c.get("color", -1))
		if col != UnoCardData.CardColor.WILD:
			counts[col] = int(counts.get(col, 0)) + 1
	return counts


static func _should_call_uno_on_play(obs: UnoEngine.UnoBotObservation, rng: RandomNumberGenerator) -> bool:
	if obs.own_hand.size() != 2:
		return false
	if rng != null:
		return rng.randf() < UNO_CALL_PROBABILITY
	return randf() < UNO_CALL_PROBABILITY


static func _should_challenge_wild4(obs: UnoEngine.UnoBotObservation, rng: RandomNumberGenerator) -> bool:
	var offender := obs.pending_wild4_player_id
	var offender_cards := int(obs.hand_counts.get(offender, 7))
	var chance := 0.28
	if offender_cards >= 5:
		chance += 0.14
	elif offender_cards <= 1:
		chance += 0.18
	var my_prev_col := 0
	for c in obs.own_hand:
		if int(c.get("color", -1)) == obs.previous_active_color:
			my_prev_col += 1
	if my_prev_col <= 1:
		chance += 0.10
	elif my_prev_col >= 4:
		chance -= 0.12
	return rng.randf() < clampf(chance, 0.15, 0.60)


static func _has_active_color_in_own_hand(obs: UnoEngine.UnoBotObservation) -> bool:
	for c in obs.own_hand:
		if int(c.get("color", -1)) == obs.active_color:
			return true
	return false


static func _get_next_active_player_id(obs: UnoEngine.UnoBotObservation) -> int:
	var n := obs.player_order.size()
	if n <= 0:
		return 0
	var idx := obs.player_order.find(obs.bot_id)
	if idx == -1:
		return obs.player_order[0]
	for _i in range(n):
		idx = posmod(idx + obs.direction, n)
		var cand := obs.player_order[idx]
		if not obs.eliminated_seats.has(cand):
			return cand
	return obs.bot_id


static func _seen_card_count(obs: UnoEngine.UnoBotObservation, col: int, val: int) -> int:
	var seen := int(obs.visible_discard_counts.get("%d_%d" % [col, val], 0))
	for c in obs.own_hand:
		if int(c.get("color", -1)) == col and int(c.get("value", -1)) == val:
			seen += 1
	return seen


static func _should_call_liar(obs: UnoEngine.UnoBotObservation, rng: RandomNumberGenerator) -> bool:
	var offender := obs.pending_liars_player_id
	var claim := obs.pending_liars_claim
	var c_col := int(claim.get("color", -1))
	var c_val := int(claim.get("value", -1))
	var seen := _seen_card_count(obs, c_col, c_val)
	var max_copies := 1 if c_val == UnoCardData.CardValue.ZERO else 2

	var chance := 0.22
	# Card counting: impossible printed count (only LIAR'S WILD can make this true!)
	if seen >= max_copies:
		chance += 0.62
	elif max_copies == 2 and seen == 1:
		chance += 0.14

	# Recent repeated bluffing / claim history from public recent_events
	var consecutive_fd := 0
	for i in range(obs.recent_events.size() - 1, -1, -1):
		var ev: Dictionary = obs.recent_events[i]
		if str(ev.get("type", "")) == "liars_play" and int(ev.get("actor_id", 0)) == offender:
			consecutive_fd += 1
	if consecutive_fd >= 3:
		chance += 0.20

	var pstats: Dictionary = obs.liar_stats_by_player.get(offender, {})
	var caught := int(pstats.get("bluffs_caught", 0))
	var proven := int(pstats.get("truths_proven", 0))
	chance += clampf(float(caught - proven) * 0.12, -0.10, 0.30)

	# Heavy suspicion on final card face-down win attempts
	if obs.pending_liars_last_card:
		chance = maxf(chance + 0.35, 0.72)
	elif int(obs.hand_counts.get(offender, 7)) <= 2:
		chance += 0.14

	var roll := rng.randf() if rng != null else randf()
	return roll < clampf(chance, 0.12, 0.90)


static func _choose_best_plausible_claim(obs: UnoEngine.UnoBotObservation, rng: RandomNumberGenerator) -> Dictionary:
	var candidates: Array[Dictionary] = []
	var top_val := int(obs.top_discard.get("value", -99))
	if top_val >= UnoCardData.CardValue.ZERO and top_val <= UnoCardData.CardValue.DRAW_TWO:
		var best_alt_col := choose_best_color(obs, rng)
		candidates.append({"color": best_alt_col, "value": top_val})
		for col in UnoCardData.side_colors(obs.active_side):
			if int(col) != obs.active_color and int(col) != best_alt_col:
				candidates.append({"color": int(col), "value": top_val})
	for num in range(UnoCardData.CardValue.ZERO, UnoCardData.CardValue.DRAW_TWO + 1):
		candidates.append({"color": obs.active_color, "value": num})

	var best := {"color": obs.active_color, "value": UnoCardData.CardValue.SEVEN}
	var best_score := -9999.0
	for cand in candidates:
		var col := int(cand["color"])
		var val := int(cand["value"])
		var max_c := 1 if val == UnoCardData.CardValue.ZERO else 2
		var seen := _seen_card_count(obs, col, val)
		var sc := float(max_c - seen) * 20.0
		if val >= UnoCardData.CardValue.ONE and val <= UnoCardData.CardValue.NINE:
			sc += 6.0
		if rng != null:
			sc += rng.randf_range(0.0, 4.0)
		if sc > best_score:
			best_score = sc
			best = cand
	return best


static func _choose_liars_turn_action(obs: UnoEngine.UnoBotObservation, legal: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randf() if rng != null else randf()
	# 1. Check if holding LIAR'S WILD: often play it face-down as an unbeatable trap!
	for c in obs.own_hand:
		if int(c.get("value", -1)) == UnoCardData.CardValue.LIARS_WILD:
			if obs.own_hand.size() == 1 or r < 0.58:
				var cl := _choose_best_plausible_claim(obs, rng)
				return {
					"action": "play_face_down",
					"instance_id": int(c.get("instance_id", -1)),
					"claim_color": int(cl["color"]),
					"claim_value": int(cl["value"]),
					"call_uno": _should_call_uno_on_play(obs, rng),
				}
			break

	# 2. Has legal face-up plays: occasionally play a truthful colored card face-down as bait (~18%)
	if not legal.is_empty():
		var bait_candidates: Array[Dictionary] = []
		for lc in legal:
			var col := int(lc.get("color", -1))
			var val := int(lc.get("value", -1))
			if col != UnoCardData.CardColor.WILD and val >= UnoCardData.CardValue.ZERO and val <= UnoCardData.CardValue.DRAW_TWO:
				bait_candidates.append(lc)
		if not bait_candidates.is_empty() and r < (0.24 if obs.own_hand.size() <= 4 else 0.16):
			var pick := bait_candidates[0]
			return {
				"action": "play_face_down",
				"instance_id": int(pick.get("instance_id", -1)),
				"claim_color": int(pick.get("color", obs.active_color)),
				"claim_value": int(pick.get("value", UnoCardData.CardValue.ONE)),
				"call_uno": _should_call_uno_on_play(obs, rng),
			}
		return {} # fall through to normal legal face-up scoring

	# 3. No legal face-up cards: ~65% bluff face-down, ~35% draw
	if r < 0.65:
		var bluff_card: Dictionary = obs.own_hand[0]
		var hi_pts := -1
		for c in obs.own_hand:
			var pts := UnoCardData.card_points(int(c.get("value", 0)))
			if pts > hi_pts:
				hi_pts = pts
				bluff_card = c
		var cl := _choose_best_plausible_claim(obs, rng)
		return {
			"action": "play_face_down",
			"instance_id": int(bluff_card.get("instance_id", -1)),
			"claim_color": int(cl["color"]),
			"claim_value": int(cl["value"]),
			"call_uno": _should_call_uno_on_play(obs, rng),
		}
	return {"action": "draw"}
