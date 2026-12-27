class_name UnoEngine
extends RefCounted
## Pure, deterministic, host-authoritative UNO engine supporting:
## - UNO Classic (108 cards)
## - UNO Show 'Em No Mercy (168 cards, Stacking, 25-card Mercy KO, 7's Swap, 0's Pass, Discard All, Color Roulette)
## - UNO Flip (112 double-sided Light/Dark cards, synchronized Flip, +1/+5, Skip Everyone, Wild +2, Wild Draw Color)
## ZERO UI or Node dependencies. Exposes read-only UnoBotObservation snapshots so bots
## cannot peek at opponent hands, hidden opposite faces, or draw pile order.

enum PendingPhase {
	NONE = 0,
	AWAITING_COLOR_CHOICE = 1,
	AWAITING_WILD4_RESPONSE = 2,
	AWAITING_DRAWN_DECISION = 3,
	AWAITING_STACK_RESPONSE = 4,
	AWAITING_SWAP_TARGET = 5,
	AWAITING_ROULETTE_COLOR = 6,
	AWAITING_LIARS_CHALLENGE = 7,
}

class UnoBotObservation:
	extends RefCounted
	var bot_id: int = 0
	var own_hand: Array[Dictionary] = []
	var top_discard: Dictionary = {}
	var active_side: int = UnoCardData.DeckSide.LIGHT
	var active_color: int = UnoCardData.CardColor.RED
	var previous_active_color: int = UnoCardData.CardColor.RED
	var direction: int = 1
	var current_player_id: int = 0
	var player_order: Array[int] = []
	var eliminated_seats: Array[int] = []
	var active_player_count: int = 4
	var hand_counts: Dictionary = {}
	var uno_called: Dictionary = {}
	var uno_vulnerable: Dictionary = {}
	var pending_phase: int = PendingPhase.NONE
	var pending_target_id: int = 0
	var pending_drawn_card: Dictionary = {}
	var pending_wild4_player_id: int = 0
	var pending_challenge_kind: String = ""
	var pending_draw_stack: int = 0
	var min_stack_value: int = 0
	var draw_pile_count: int = 0
	var discard_pile_count: int = 0
	var winner_id: int = 0
	var recent_events: Array[Dictionary] = []
	var ruleset_mode_id: String = "uno_classic"
	var mercy_hand_limit: int = 0
	# Liar's UNO strictly public observations (zero hidden card identities)
	var top_discard_face_down: bool = false
	var pending_liars_player_id: int = 0
	var pending_liars_claim: Dictionary = {}
	var pending_liars_last_card: bool = false
	var visible_discard_counts: Dictionary = {}
	var liar_stats_by_player: Dictionary = {}


const CLASSIC_DECK_SIZE := 108
const NO_MERCY_DECK_SIZE := 168
const FLIP_DECK_SIZE := 112
const LIARS_DECK_SIZE := 112
const MAX_RECENT_EVENTS := 12

var ruleset: UnoRuleset = UnoRuleset.classic()
var player_order: Array[int] = []
var eliminated_players: Array[int] = []
var eliminated_cards: Array[Dictionary] = []
var hands: Dictionary = {} # player_id -> Array[Dictionary]
var draw_pile: Array[Dictionary] = []
var discard_pile: Array[Dictionary] = []

var active_side: int = UnoCardData.DeckSide.LIGHT
var active_color: int = UnoCardData.CardColor.RED
var previous_active_color: int = UnoCardData.CardColor.RED
var direction: int = 1 # 1 = clockwise, -1 = counter-clockwise
var current_player_index: int = 0
var winner_id: int = 0
var round_points: int = 0
var score_breakdown: Dictionary = {}

var pending_phase: int = PendingPhase.NONE
var pending_target_id: int = 0
var pending_drawn_card_id: int = -1
var pending_wild4_player_id: int = 0
var pending_challenge_kind: String = ""
var pending_draw_stack: int = 0
var pending_stack_chain: Array[int] = []
var min_stack_value: int = 0
var _pending_wild_is_draw4: bool = false
var _pending_wild_is_reverse: bool = false
var _pending_wild_draw_amount: int = 0
var _pending_wild4_was_legal: bool = true
var _pending_opening_color_pick: bool = false
var _pending_stack_source_player_id: int = 0

# Liar's UNO state (public claims vs secret host-only face-down card)
var top_discard_face_down: bool = false
var top_discard_claim: Dictionary = {}
var _pending_liars_card: Dictionary = {}
var _pending_liars_player_id: int = 0
var _pending_liars_claim: Dictionary = {}
var _pending_liars_prev_active_color: int = UnoCardData.CardColor.RED
var _pending_liars_prev_prev_active_color: int = UnoCardData.CardColor.RED
var _pending_liars_prev_face_down: bool = false
var _pending_liars_prev_claim: Dictionary = {}
var _pending_liars_was_winning_play: bool = false
var _revealed_discard_ids: Dictionary = {} # instance_id -> true (for fair public card counting)
var liar_stats_by_player: Dictionary = {}

var uno_called: Dictionary = {} # player_id -> bool
var uno_prearmed: Dictionary = {} # player_id -> bool
var uno_vulnerable: Dictionary = {} # player_id -> bool
var _uno_grace_turns: Dictionary = {} # player_id -> int

var recent_events: Array[Dictionary] = []
var turn_number: int = 0
var last_rng_seed: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func build_official_108_deck() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	var next_id := 0
	for col in [
		UnoCardData.CardColor.RED,
		UnoCardData.CardColor.YELLOW,
		UnoCardData.CardColor.GREEN,
		UnoCardData.CardColor.BLUE,
	]:
		deck.append({"instance_id": next_id, "color": col, "value": UnoCardData.CardValue.ZERO})
		next_id += 1
		for val in range(UnoCardData.CardValue.ONE, UnoCardData.CardValue.DRAW_TWO + 1):
			deck.append({"instance_id": next_id, "color": col, "value": val})
			next_id += 1
			deck.append({"instance_id": next_id, "color": col, "value": val})
			next_id += 1
	for _i in range(4):
		deck.append({"instance_id": next_id, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD})
		next_id += 1
	for _j in range(4):
		deck.append({"instance_id": next_id, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_FOUR})
		next_id += 1
	return deck


static func build_uno_liars_112_deck() -> Array[Dictionary]:
	var deck := build_official_108_deck()
	var next_id := deck.size()
	for _k in range(4):
		deck.append({"instance_id": next_id, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.LIARS_WILD})
		next_id += 1
	return deck


static func build_no_mercy_168_deck() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	var next_id := 0
	for col in [
		UnoCardData.CardColor.RED,
		UnoCardData.CardColor.YELLOW,
		UnoCardData.CardColor.GREEN,
		UnoCardData.CardColor.BLUE,
	]:
		# 20 Number cards per color (two each of 0..9 = 80 total)
		for num in range(UnoCardData.CardValue.ZERO, UnoCardData.CardValue.NINE + 1):
			deck.append({"instance_id": next_id, "color": col, "value": num})
			next_id += 1
			deck.append({"instance_id": next_id, "color": col, "value": num})
			next_id += 1
		# 16 Colored Action cards per color (64 total)
		var colored_counts := [
			[UnoCardData.CardValue.DRAW_TWO, 3],
			[UnoCardData.CardValue.DRAW_FOUR, 2],
			[UnoCardData.CardValue.SKIP, 3],
			[UnoCardData.CardValue.SKIP_EVERYONE, 2],
			[UnoCardData.CardValue.REVERSE, 3],
			[UnoCardData.CardValue.DISCARD_ALL, 3],
		]
		for pair in colored_counts:
			var val := int(pair[0])
			var cnt := int(pair[1])
			for _k in range(cnt):
				deck.append({"instance_id": next_id, "color": col, "value": val})
				next_id += 1

	# 24 Wild Cards
	var wild_counts := [
		[UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR, 8],
		[UnoCardData.CardValue.WILD_DRAW_SIX, 4],
		[UnoCardData.CardValue.WILD_DRAW_TEN, 4],
		[UnoCardData.CardValue.WILD_COLOR_ROULETTE, 8],
	]
	for wp in wild_counts:
		var wv := int(wp[0])
		var wc := int(wp[1])
		for _m in range(wc):
			deck.append({"instance_id": next_id, "color": UnoCardData.CardColor.WILD, "value": wv})
			next_id += 1
	return deck


static func build_uno_flip_112_deck(p_rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var light_faces: Array[Dictionary] = []
	for col in [
		UnoCardData.CardColor.RED,
		UnoCardData.CardColor.YELLOW,
		UnoCardData.CardColor.GREEN,
		UnoCardData.CardColor.BLUE,
	]:
		# Two each of 1..9 (no 0s in official UNO Flip) = 18 per color
		for num in range(UnoCardData.CardValue.ONE, UnoCardData.CardValue.NINE + 1):
			light_faces.append({"color": col, "value": num})
			light_faces.append({"color": col, "value": num})
		# Two each of Draw One, Skip, Reverse, Flip = 8 per color
		for act in [
			UnoCardData.CardValue.DRAW_ONE,
			UnoCardData.CardValue.SKIP,
			UnoCardData.CardValue.REVERSE,
			UnoCardData.CardValue.FLIP,
		]:
			light_faces.append({"color": col, "value": act})
			light_faces.append({"color": col, "value": act})
	for _lw in range(4):
		light_faces.append({"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD})
	for _lwd2 in range(4):
		light_faces.append({"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_TWO})

	var dark_faces: Array[Dictionary] = []
	for dcol in [
		UnoCardData.CardColor.PINK,
		UnoCardData.CardColor.TEAL,
		UnoCardData.CardColor.ORANGE,
		UnoCardData.CardColor.PURPLE,
	]:
		# Two each of 1..9 = 18 per color
		for num in range(UnoCardData.CardValue.ONE, UnoCardData.CardValue.NINE + 1):
			dark_faces.append({"color": dcol, "value": num})
			dark_faces.append({"color": dcol, "value": num})
		# Two each of Draw Five, Skip Everyone, Reverse, Flip = 8 per color
		for dact in [
			UnoCardData.CardValue.DRAW_FIVE,
			UnoCardData.CardValue.SKIP_EVERYONE,
			UnoCardData.CardValue.REVERSE,
			UnoCardData.CardValue.FLIP,
		]:
			dark_faces.append({"color": dcol, "value": dact})
			dark_faces.append({"color": dcol, "value": dact})
	for _dw in range(4):
		dark_faces.append({"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD})
	for _dwc in range(4):
		dark_faces.append({"color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD_DRAW_COLOR})

	if p_rng != null:
		for i in range(light_faces.size() - 1, 0, -1):
			var j := p_rng.randi_range(0, i)
			var tmp := light_faces[i]
			light_faces[i] = light_faces[j]
			light_faces[j] = tmp
		for i in range(dark_faces.size() - 1, 0, -1):
			var j := p_rng.randi_range(0, i)
			var tmp := dark_faces[i]
			dark_faces[i] = dark_faces[j]
			dark_faces[j] = tmp

	var deck: Array[Dictionary] = []
	for idx in range(112):
		deck.append({
			"instance_id": idx,
			"light": light_faces[idx],
			"dark": dark_faces[idx],
		})
	return deck


func _project_card(card_dict: Dictionary) -> Dictionary:
	return UnoCardData.face_for_side(card_dict, active_side)


func get_opposite_side() -> int:
	return UnoCardData.DeckSide.DARK if active_side == UnoCardData.DeckSide.LIGHT else UnoCardData.DeckSide.LIGHT


func setup_match(p_player_ids: Array[int], p_ruleset: UnoRuleset = null, p_rng_seed: int = 0) -> Dictionary:
	ruleset = p_ruleset if p_ruleset != null else UnoRuleset.classic()
	if p_player_ids.size() < 2 or p_player_ids.size() > 8:
		return {"ok": false, "error": "UNO supports 2 to 8 players"}

	last_rng_seed = p_rng_seed if p_rng_seed != 0 else int(Time.get_ticks_usec() ^ randi())
	_rng.seed = last_rng_seed

	player_order.clear()
	eliminated_players.clear()
	eliminated_cards.clear()
	hands.clear()
	uno_called.clear()
	uno_prearmed.clear()
	uno_vulnerable.clear()
	_uno_grace_turns.clear()
	recent_events.clear()
	draw_pile.clear()
	discard_pile.clear()

	for pid in p_player_ids:
		player_order.append(int(pid))
		hands[int(pid)] = []
		uno_called[int(pid)] = false
		uno_prearmed[int(pid)] = false
		uno_vulnerable[int(pid)] = false
		liar_stats_by_player[int(pid)] = {"claims": 0, "bluffs_caught": 0, "truths_proven": 0}

	active_side = UnoCardData.DeckSide.LIGHT
	direction = 1
	current_player_index = 0
	winner_id = 0
	round_points = 0
	score_breakdown.clear()
	turn_number = 1
	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	pending_drawn_card_id = -1
	pending_wild4_player_id = 0
	pending_challenge_kind = ""
	pending_draw_stack = 0
	pending_stack_chain.clear()
	min_stack_value = 0
	_pending_wild_is_draw4 = false
	_pending_wild_is_reverse = false
	_pending_wild_draw_amount = 0
	_pending_wild4_was_legal = true
	_pending_opening_color_pick = false
	_pending_stack_source_player_id = 0
	top_discard_face_down = false
	top_discard_claim.clear()
	_revealed_discard_ids.clear()
	_clear_pending_liars()

	if ruleset.preset == UnoRuleset.Preset.NO_MERCY:
		draw_pile = build_no_mercy_168_deck()
	elif ruleset.preset == UnoRuleset.Preset.FLIP:
		draw_pile = build_uno_flip_112_deck(_rng)
	elif ruleset.preset == UnoRuleset.Preset.LIARS:
		draw_pile = build_uno_liars_112_deck()
	else:
		draw_pile = build_official_108_deck()
	var total_deck_size := draw_pile.size()
	_shuffle_array(draw_pile)

	for _c in range(ruleset.starting_hand_size):
		for pid in player_order:
			if draw_pile.is_empty():
				break
			var card: Dictionary = draw_pile.pop_back()
			(hands[pid] as Array).append(card)

	# Flip first valid starting discard card
	var first_card := {}
	var safety := 0
	while safety < 64 and not draw_pile.is_empty():
		safety += 1
		var candidate: Dictionary = draw_pile.pop_back()
		var cand_face := _project_card(candidate)
		var c_col := int(cand_face.get("color", UnoCardData.CardColor.RED))
		var c_val := int(cand_face.get("value", -1))
		if ruleset.starting_card_must_be_number:
			if not UnoCardData.is_number_value(c_val):
				draw_pile.push_front(candidate)
				_shuffle_array(draw_pile)
				continue
		elif ruleset.preset == UnoRuleset.Preset.FLIP:
			if c_col == UnoCardData.CardColor.WILD or UnoCardData.is_wild_value(c_val):
				draw_pile.push_front(candidate)
				_shuffle_array(draw_pile)
				continue
		else:
			if c_val == UnoCardData.CardValue.WILD_DRAW_FOUR or c_val == UnoCardData.CardValue.LIARS_WILD:
				draw_pile.push_front(candidate)
				_shuffle_array(draw_pile)
				continue
		first_card = candidate
		break

	if first_card.is_empty() and not draw_pile.is_empty():
		first_card = draw_pile.pop_back()

	discard_pile.append(first_card)
	_revealed_discard_ids[int(first_card.get("instance_id", -1))] = true
	var f_face := _project_card(first_card)
	var f_col := int(f_face.get("color", UnoCardData.CardColor.RED))
	var f_val := int(f_face.get("value", UnoCardData.CardValue.ZERO))
	active_color = f_col if f_col != UnoCardData.CardColor.WILD else UnoCardData.CardColor.RED
	previous_active_color = active_color

	var opening_effect := "none"
	if not ruleset.starting_card_must_be_number:
		if f_val == UnoCardData.CardValue.WILD:
			pending_phase = PendingPhase.AWAITING_COLOR_CHOICE
			pending_target_id = player_order[0]
			_pending_wild_is_draw4 = false
			_pending_wild_draw_amount = 0
			_pending_opening_color_pick = true
			opening_effect = "wild_pick"
		elif f_val == UnoCardData.CardValue.SKIP:
			current_player_index = _next_active_index(0, 1)
			opening_effect = "skip"
		elif f_val == UnoCardData.CardValue.REVERSE:
			direction = -1
			if get_active_players().size() == 2 and ruleset.reverse_as_skip_2p:
				current_player_index = 1
			else:
				current_player_index = player_order.size() - 1
			opening_effect = "reverse"
		elif f_val == UnoCardData.CardValue.DRAW_TWO:
			var starter := player_order[0]
			_draw_cards_internal(starter, 2)
			current_player_index = _next_active_index(0, 1)
			opening_effect = "draw_two"
		elif f_val == UnoCardData.CardValue.DRAW_ONE:
			var starter_d1 := player_order[0]
			_draw_cards_internal(starter_d1, 1)
			current_player_index = _next_active_index(0, 1)
			opening_effect = "draw_one"
		elif f_val == UnoCardData.CardValue.FLIP:
			active_side = UnoCardData.DeckSide.DARK
			f_face = _project_card(first_card)
			var df_col := int(f_face.get("color", UnoCardData.CardColor.PINK))
			if df_col == UnoCardData.CardColor.WILD:
				active_color = UnoCardData.CardColor.PINK
			else:
				active_color = df_col
			previous_active_color = active_color
			opening_effect = "flip"

	_record_event("start", player_order[current_player_index], {
		"opening_card": f_face.duplicate(),
		"opening_effect": opening_effect,
		"active_side": active_side,
		"active_color": active_color,
	})

	return {
		"ok": true,
		"deck_size": total_deck_size,
		"opening_card": f_face.duplicate(),
		"opening_effect": opening_effect,
		"active_side": active_side,
		"active_color": active_color,
		"current_player_id": get_current_player_id(),
	}


func is_player_active(player_id: int) -> bool:
	return player_order.has(player_id) and not eliminated_players.has(player_id)


func get_active_players() -> Array[int]:
	var active: Array[int] = []
	for pid in player_order:
		if not eliminated_players.has(pid):
			active.append(pid)
	return active


func get_current_player_id() -> int:
	if player_order.is_empty():
		return 0
	return player_order[current_player_index]


func get_top_discard() -> Dictionary:
	if discard_pile.is_empty():
		return {}
	if top_discard_face_down and not top_discard_claim.is_empty():
		# Never leak hidden face-down card identity; return public declared claim only.
		return {
			"instance_id": -100,
			"color": int(top_discard_claim.get("color", active_color)),
			"value": int(top_discard_claim.get("value", UnoCardData.CardValue.ZERO)),
			"side": active_side,
			"face_down": true,
			"claimed": true,
		}
	return _project_card(discard_pile[discard_pile.size() - 1] as Dictionary)


func get_player_hand(player_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var src: Array = hands.get(player_id, [])
	for c in src:
		out.append(_project_card(c as Dictionary))
	return out


func is_card_playable(player_id: int, card_dict: Dictionary) -> bool:
	if winner_id != 0 or not is_player_active(player_id) or player_id != get_current_player_id():
		return false
	if pending_phase in [PendingPhase.AWAITING_COLOR_CHOICE, PendingPhase.AWAITING_WILD4_RESPONSE, PendingPhase.AWAITING_SWAP_TARGET, PendingPhase.AWAITING_ROULETTE_COLOR, PendingPhase.AWAITING_LIARS_CHALLENGE]:
		return false
	var face := _project_card(card_dict)
	var c_col := int(face.get("color", -1))
	var c_val := int(face.get("value", -1))
	if pending_phase == PendingPhase.AWAITING_STACK_RESPONSE:
		if player_id != pending_target_id or pending_draw_stack <= 0:
			return false
		var pen := UnoCardData.draw_penalty_amount(c_val)
		return pen > 0 and pen >= min_stack_value
	if pending_phase == PendingPhase.AWAITING_DRAWN_DECISION:
		if int(card_dict.get("instance_id", -1)) != pending_drawn_card_id:
			return false
	if c_col == UnoCardData.CardColor.WILD or UnoCardData.is_wild_value(c_val):
		return true
	if c_col == active_color:
		return true
	var top := get_top_discard()
	if not top.is_empty() and c_val == int(top.get("value", -99)):
		return true
	return false


func get_playable_card_ids(player_id: int) -> Array[int]:
	var ids: Array[int] = []
	for c in hands.get(player_id, []):
		var d: Dictionary = c
		if is_card_playable(player_id, d):
			ids.append(int(d.get("instance_id", -1)))
	return ids


func has_matching_active_color(player_id: int) -> bool:
	for c in hands.get(player_id, []):
		var d := _project_card(c as Dictionary)
		if int(d.get("color", -1)) == active_color:
			return true
	return false


func play_card(player_id: int, instance_id: int, chosen_color: int = -1, swap_target_id: int = 0) -> Dictionary:
	if winner_id != 0:
		return {"ok": false, "error": "Match already finished"}
	if not is_player_active(player_id):
		return {"ok": false, "error": "Player is knocked out"}
	if player_id != get_current_player_id():
		return {"ok": false, "error": "Not your turn"}
	if pending_phase in [PendingPhase.AWAITING_COLOR_CHOICE, PendingPhase.AWAITING_WILD4_RESPONSE, PendingPhase.AWAITING_SWAP_TARGET, PendingPhase.AWAITING_ROULETTE_COLOR, PendingPhase.AWAITING_LIARS_CHALLENGE]:
		return {"ok": false, "error": "Resolve pending prompt first"}
	if pending_phase == PendingPhase.AWAITING_DRAWN_DECISION and instance_id != pending_drawn_card_id:
		return {"ok": false, "error": "Play or keep the drawn card"}

	var hand: Array = hands.get(player_id, [])
	var found_idx := -1
	var card_dict := {}
	for i in range(hand.size()):
		if int((hand[i] as Dictionary).get("instance_id", -1)) == instance_id:
			found_idx = i
			card_dict = (hand[i] as Dictionary).duplicate()
			break
	if found_idx == -1:
		return {"ok": false, "error": "Card not in hand"}
	if not is_card_playable(player_id, card_dict):
		if pending_phase == PendingPhase.AWAITING_STACK_RESPONSE:
			return {"ok": false, "error": "Stack requires +%d or higher" % min_stack_value}
		return {"ok": false, "error": "Card does not match color, number, or symbol"}

	var played_face := _project_card(card_dict)
	var val := int(played_face.get("value", 0))
	var col := int(played_face.get("color", 0))
	if col == UnoCardData.CardColor.WILD and val != UnoCardData.CardValue.WILD_COLOR_ROULETTE and chosen_color != -1 and not UnoCardData.is_valid_color_for_side(chosen_color, active_side):
		return {"ok": false, "error": "Invalid Wild color"}

	# Official +4 / +2 / Draw Color legality check MUST inspect hand before removing card
	var had_color_match := has_matching_active_color(player_id)
	previous_active_color = active_color

	hand.remove_at(found_idx)

	# Handle Discard All: gather all other cards of matching color from hand underneath Discard All!
	var discarded_extra: Array[Dictionary] = []
	if val == UnoCardData.CardValue.DISCARD_ALL:
		var remain: Array = []
		for c_rem in hand:
			var cd: Dictionary = c_rem
			if int(_project_card(cd).get("color", -1)) == col:
				discarded_extra.append(cd)
			else:
				remain.append(cd)
		hands[player_id] = remain
		hand = remain
		for ex in discarded_extra:
			discard_pile.append(ex)
			_revealed_discard_ids[int(ex.get("instance_id", -1))] = true

	discard_pile.append(card_dict)
	_revealed_discard_ids[int(card_dict.get("instance_id", -1))] = true
	top_discard_face_down = false
	top_discard_claim.clear()
	pending_drawn_card_id = -1
	var was_stacking := (pending_phase == PendingPhase.AWAITING_STACK_RESPONSE)
	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	_pending_opening_color_pick = false

	_age_uno_grace(player_id)
	_sync_uno_state_after_hand_change(player_id)

	# Check immediate round win on empty hand
	if hand.is_empty():
		var pen_win := UnoCardData.draw_penalty_amount(val)
		if val == UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR:
			direction *= -1
		if col == UnoCardData.CardColor.WILD:
			active_color = chosen_color if UnoCardData.is_valid_color_for_side(chosen_color, active_side) else active_color
		else:
			active_color = col
		var dt_target := player_order[_next_active_index(current_player_index, 1)]
		if val == UnoCardData.CardValue.WILD_DRAW_COLOR:
			_draw_until_color_internal(dt_target, active_color)
		elif pen_win > 0:
			var total_pen := pending_draw_stack + pen_win if was_stacking else pen_win
			pending_draw_stack = 0
			pending_stack_chain.clear()
			min_stack_value = 0
			_draw_cards_internal(dt_target, total_pen)
		_finalize_win(player_id)
		_record_event("play_win", player_id, {
			"card": played_face,
			"active_side": active_side,
			"active_color": active_color,
			"points": round_points,
			"discarded_extra": discarded_extra.size(),
		})
		return {
			"ok": true,
			"won": true,
			"winner_id": winner_id,
			"points": round_points,
			"card": played_face,
			"active_side": active_side,
			"active_color": active_color,
			"discarded_extra": discarded_extra.size(),
		}

	# Check Draw Stacking Rule (both when stacking OR when starting a stack in No Mercy)
	var draw_amt := UnoCardData.draw_penalty_amount(val)
	if draw_amt > 0 and _is_stacking_enabled_for_value(val):
		_pending_wild_draw_amount = draw_amt
		_pending_wild_is_reverse = (val == UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR)
		_pending_wild_is_draw4 = false
		pending_challenge_kind = ""
		_pending_stack_source_player_id = player_id
		pending_draw_stack += draw_amt
		pending_stack_chain.append(draw_amt)
		min_stack_value = draw_amt

		if col != UnoCardData.CardColor.WILD:
			active_color = col
			return _begin_stack_prompt_after_color(player_id, played_face)
		if UnoCardData.is_valid_color_for_side(chosen_color, active_side):
			return _apply_wild_color_resolution(player_id, chosen_color, played_face)
		pending_phase = PendingPhase.AWAITING_COLOR_CHOICE
		pending_target_id = player_id
		_record_event("play", player_id, {"card": played_face, "needs_color": true, "pending_draw_stack": pending_draw_stack})
		return {
			"ok": true,
			"won": false,
			"needs_color_choice": true,
			"card": played_face,
			"pending_draw_stack": pending_draw_stack,
			"current_player_id": get_current_player_id(),
		}

	# Wild Color Roulette: Next active player picks the color!
	if val == UnoCardData.CardValue.WILD_COLOR_ROULETTE:
		var roulette_idx := _next_active_index(current_player_index, 1)
		current_player_index = roulette_idx
		pending_target_id = player_order[roulette_idx]
		pending_phase = PendingPhase.AWAITING_ROULETTE_COLOR
		turn_number += 1
		_record_event("roulette_start", player_id, {"card": played_face, "target_id": pending_target_id})
		return {
			"ok": true,
			"won": false,
			"needs_roulette_color": true,
			"target_id": pending_target_id,
			"card": played_face,
			"current_player_id": get_current_player_id(),
		}

	# UNO Flip: Playing FLIP immediately toggles LIGHT <-> DARK across all hands, draw, and discard!
	if val == UnoCardData.CardValue.FLIP and ruleset.preset == UnoRuleset.Preset.FLIP:
		active_side = UnoCardData.DeckSide.DARK if active_side == UnoCardData.DeckSide.LIGHT else UnoCardData.DeckSide.LIGHT
		var flipped_face := _project_card(card_dict)
		var f_col := int(flipped_face.get("color", UnoCardData.CardColor.PINK if active_side == UnoCardData.DeckSide.DARK else UnoCardData.CardColor.RED))
		if f_col == UnoCardData.CardColor.WILD:
			_pending_wild_is_draw4 = false
			_pending_wild_is_reverse = false
			_pending_wild_draw_amount = 0
			pending_challenge_kind = ""
			if UnoCardData.is_valid_color_for_side(chosen_color, active_side):
				active_color = chosen_color
				current_player_index = _next_active_index(current_player_index, 1)
				turn_number += 1
				_record_event("flip", player_id, {
					"card": flipped_face,
					"played_card": played_face,
					"active_side": active_side,
					"active_color": active_color,
				})
				return {
					"ok": true,
					"won": false,
					"flipped": true,
					"active_side": active_side,
					"needs_color_choice": false,
					"card": flipped_face,
					"played_card": played_face,
					"active_color": active_color,
					"direction": direction,
					"current_player_id": get_current_player_id(),
				}
			pending_phase = PendingPhase.AWAITING_COLOR_CHOICE
			pending_target_id = player_id
			_record_event("flip", player_id, {
				"card": flipped_face,
				"played_card": played_face,
				"active_side": active_side,
				"needs_color": true,
			})
			return {
				"ok": true,
				"won": false,
				"flipped": true,
				"active_side": active_side,
				"needs_color_choice": true,
				"card": flipped_face,
				"played_card": played_face,
				"current_player_id": get_current_player_id(),
			}
		active_color = f_col
		current_player_index = _next_active_index(current_player_index, 1)
		turn_number += 1
		_record_event("flip", player_id, {
			"card": flipped_face,
			"played_card": played_face,
			"active_side": active_side,
			"active_color": active_color,
		})
		return {
			"ok": true,
			"won": false,
			"flipped": true,
			"active_side": active_side,
			"needs_color_choice": false,
			"card": flipped_face,
			"played_card": played_face,
			"active_color": active_color,
			"direction": direction,
			"current_player_id": get_current_player_id(),
		}

	# Classic / Flip / non-stack Wild cards (player who played chooses color)
	if col == UnoCardData.CardColor.WILD:
		_pending_wild_is_draw4 = val in [
			UnoCardData.CardValue.WILD_DRAW_FOUR,
			UnoCardData.CardValue.WILD_DRAW_TWO,
			UnoCardData.CardValue.WILD_DRAW_COLOR,
		]
		pending_challenge_kind = "wild_draw_two" if val == UnoCardData.CardValue.WILD_DRAW_TWO else ("wild_draw_color" if val == UnoCardData.CardValue.WILD_DRAW_COLOR else ("wild4" if val == UnoCardData.CardValue.WILD_DRAW_FOUR else ""))
		_pending_wild_is_reverse = false
		_pending_wild_draw_amount = 0
		_pending_wild4_was_legal = not had_color_match
		if UnoCardData.is_valid_color_for_side(chosen_color, active_side):
			return _apply_wild_color_resolution(player_id, chosen_color, played_face)
		pending_phase = PendingPhase.AWAITING_COLOR_CHOICE
		pending_target_id = player_id
		_record_event("play", player_id, {"card": played_face, "needs_color": true})
		return {
			"ok": true,
			"won": false,
			"needs_color_choice": true,
			"card": played_face,
			"current_player_id": get_current_player_id(),
		}

	# Standard Colored Cards + No Mercy + UNO Flip Colored Actions
	active_color = col
	var affected_player_id := 0
	var drawn_by_target := 0
	var ko_players: Array[int] = []
	var swapped_with := 0
	var hands_rotated := false

	if val == UnoCardData.CardValue.SKIP:
		affected_player_id = player_order[_next_active_index(current_player_index, 1)]
		current_player_index = _next_active_index(current_player_index, 2)
	elif val == UnoCardData.CardValue.SKIP_EVERYONE:
		affected_player_id = player_id # skips everyone else, current player plays again!
	elif val == UnoCardData.CardValue.REVERSE:
		direction *= -1
		if get_active_players().size() == 2 and ruleset.reverse_as_skip_2p:
			affected_player_id = player_order[_next_active_index(current_player_index, 1)]
		else:
			current_player_index = _next_active_index(current_player_index, 1)
	elif val == UnoCardData.CardValue.DRAW_ONE:
		affected_player_id = player_order[_next_active_index(current_player_index, 1)]
		drawn_by_target = _draw_cards_internal(affected_player_id, 1).size()
		ko_players = _check_mercy_eliminations()
		if winner_id == 0:
			current_player_index = _next_active_index(current_player_index, 2 if is_player_active(affected_player_id) else 1)
	elif val == UnoCardData.CardValue.DRAW_TWO:
		affected_player_id = player_order[_next_active_index(current_player_index, 1)]
		drawn_by_target = _draw_cards_internal(affected_player_id, 2).size()
		ko_players = _check_mercy_eliminations()
		if winner_id == 0:
			current_player_index = _next_active_index(current_player_index, 2 if is_player_active(affected_player_id) else 1)
	elif val == UnoCardData.CardValue.DRAW_FIVE:
		affected_player_id = player_order[_next_active_index(current_player_index, 1)]
		drawn_by_target = _draw_cards_internal(affected_player_id, 5).size()
		ko_players = _check_mercy_eliminations()
		if winner_id == 0:
			current_player_index = _next_active_index(current_player_index, 2 if is_player_active(affected_player_id) else 1)
	elif val == UnoCardData.CardValue.SEVEN and ruleset.seven_swap_enabled:
		var active := get_active_players()
		var candidates: Array[int] = []
		for apid in active:
			if apid != player_id:
				candidates.append(apid)
		if swap_target_id != 0 and candidates.has(swap_target_id):
			_execute_hand_swap_internal(player_id, swap_target_id)
			swapped_with = swap_target_id
			current_player_index = _next_active_index(current_player_index, 1)
		elif candidates.size() == 1:
			_execute_hand_swap_internal(player_id, candidates[0])
			swapped_with = candidates[0]
			current_player_index = _next_active_index(current_player_index, 1)
		elif candidates.size() > 1:
			pending_phase = PendingPhase.AWAITING_SWAP_TARGET
			pending_target_id = player_id
			_record_event("swap_prompt", player_id, {"card": played_face, "active_color": active_color})
			return {
				"ok": true,
				"won": false,
				"needs_swap_target": true,
				"card": played_face,
				"active_color": active_color,
				"current_player_id": get_current_player_id(),
			}
		else:
			current_player_index = _next_active_index(current_player_index, 1)
	elif val == UnoCardData.CardValue.ZERO and ruleset.zero_pass_enabled:
		_execute_zero_pass_internal()
		hands_rotated = true
		current_player_index = _next_active_index(current_player_index, 1)
	else:
		current_player_index = _next_active_index(current_player_index, 1)

	turn_number += 1
	_record_event("play", player_id, {
		"card": played_face,
		"active_color": active_color,
		"affected_player_id": affected_player_id,
		"drawn_count": drawn_by_target,
		"discarded_extra": discarded_extra.size(),
		"swapped_with": swapped_with,
		"hands_rotated": hands_rotated,
		"ko_players": ko_players,
	})
	return {
		"ok": true,
		"won": winner_id != 0,
		"winner_id": winner_id,
		"needs_color_choice": false,
		"card": played_face,
		"active_color": active_color,
		"direction": direction,
		"affected_player_id": affected_player_id,
		"drawn_count": drawn_by_target,
		"discarded_extra": discarded_extra.size(),
		"swapped_with": swapped_with,
		"hands_rotated": hands_rotated,
		"ko_players": ko_players,
		"current_player_id": get_current_player_id(),
	}


func _is_stacking_enabled_for_value(val: int) -> bool:
	match val:
		UnoCardData.CardValue.DRAW_TWO:
			return ruleset.allow_stack_draw_two
		UnoCardData.CardValue.DRAW_FOUR, UnoCardData.CardValue.WILD_DRAW_FOUR:
			return ruleset.allow_stack_draw_four
		UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR, UnoCardData.CardValue.WILD_DRAW_SIX, UnoCardData.CardValue.WILD_DRAW_TEN:
			return ruleset.allow_stack_wild_draw
	return false


func _begin_stack_prompt_after_color(player_id: int, card_dict: Dictionary) -> Dictionary:
	var target_idx := current_player_index
	if _pending_wild_is_reverse:
		direction *= -1
		if get_active_players().size() <= 2:
			# In 2-player survivor state, Wild Reverse +4 reverses back onto self!
			target_idx = player_order.find(player_id)
		else:
			target_idx = _next_active_index(current_player_index, 1)
	else:
		target_idx = _next_active_index(current_player_index, 1)

	current_player_index = target_idx
	pending_target_id = player_order[target_idx]
	pending_phase = PendingPhase.AWAITING_STACK_RESPONSE
	_pending_wild_is_reverse = false
	_pending_wild_draw_amount = 0
	turn_number += 1
	_record_event("stack_play", player_id, {
		"card": card_dict,
		"active_color": active_color,
		"target_id": pending_target_id,
		"pending_draw_stack": pending_draw_stack,
		"min_stack_value": min_stack_value,
	})
	return {
		"ok": true,
		"won": false,
		"card": card_dict,
		"active_color": active_color,
		"direction": direction,
		"stack_pending": true,
		"target_id": pending_target_id,
		"pending_draw_stack": pending_draw_stack,
		"min_stack_value": min_stack_value,
		"current_player_id": get_current_player_id(),
	}


func choose_wild_color(player_id: int, chosen_color: int) -> Dictionary:
	if winner_id != 0:
		return {"ok": false, "error": "Match finished"}
	if pending_phase != PendingPhase.AWAITING_COLOR_CHOICE or player_id != pending_target_id:
		return {"ok": false, "error": "Not awaiting color choice for player"}
	if not UnoCardData.is_valid_color_for_side(chosen_color, active_side):
		return {"ok": false, "error": "Invalid color choice"}
	return _apply_wild_color_resolution(player_id, chosen_color, get_top_discard())


func _apply_wild_color_resolution(player_id: int, chosen_color: int, card_dict: Dictionary) -> Dictionary:
	active_color = chosen_color
	pending_phase = PendingPhase.NONE
	pending_target_id = 0

	if _pending_opening_color_pick:
		_pending_opening_color_pick = false
		turn_number += 1
		_record_event("opening_color", player_id, {"active_color": active_color})
		return {
			"ok": true,
			"won": false,
			"active_color": active_color,
			"current_player_id": get_current_player_id(),
			"wild4_pending": false,
		}

	if _pending_wild_draw_amount > 0:
		return _begin_stack_prompt_after_color(player_id, card_dict)

	if _pending_wild_is_draw4 and ruleset.wild4_challenge_enabled:
		var target_idx := _next_active_index(current_player_index, 1)
		current_player_index = target_idx
		pending_wild4_player_id = player_id
		pending_target_id = player_order[target_idx]
		pending_phase = PendingPhase.AWAITING_WILD4_RESPONSE
		turn_number += 1
		var ckind := pending_challenge_kind if not pending_challenge_kind.is_empty() else "wild4"
		pending_challenge_kind = ckind
		_record_event("wild4_play", player_id, {
			"card": card_dict,
			"active_color": active_color,
			"target_id": pending_target_id,
			"challenge_kind": ckind,
		})
		return {
			"ok": true,
			"won": false,
			"card": card_dict,
			"active_color": active_color,
			"wild4_pending": true,
			"challenge_kind": ckind,
			"target_id": pending_target_id,
			"current_player_id": get_current_player_id(),
		}

	if _pending_wild_is_draw4:
		var target_id := player_order[_next_active_index(current_player_index, 1)]
		var drawn := 0
		if pending_challenge_kind == "wild_draw_color":
			drawn = _draw_until_color_internal(target_id, active_color).size()
		elif pending_challenge_kind == "wild_draw_two":
			drawn = _draw_cards_internal(target_id, 2).size()
		else:
			drawn = _draw_cards_internal(target_id, 4).size()
		pending_challenge_kind = ""
		var kos := _check_mercy_eliminations()
		if winner_id == 0:
			current_player_index = _next_active_index(current_player_index, 2 if is_player_active(target_id) else 1)
		turn_number += 1
		_record_event("wild4_draw", player_id, {"card": card_dict, "active_color": active_color, "target_id": target_id, "drawn": drawn, "ko_players": kos})
		return {
			"ok": true,
			"won": winner_id != 0,
			"winner_id": winner_id,
			"card": card_dict,
			"active_color": active_color,
			"wild4_pending": false,
			"affected_player_id": target_id,
			"drawn_count": drawn,
			"ko_players": kos,
			"current_player_id": get_current_player_id(),
		}

	current_player_index = _next_active_index(current_player_index, 1)
	turn_number += 1
	_record_event("play", player_id, {"card": card_dict, "active_color": active_color})
	return {
		"ok": true,
		"won": false,
		"card": card_dict,
		"active_color": active_color,
		"wild4_pending": false,
		"current_player_id": get_current_player_id(),
	}


func accept_draw_penalty(target_id: int) -> Dictionary:
	if winner_id != 0:
		return {"ok": false, "error": "Match finished"}
	if pending_phase != PendingPhase.AWAITING_STACK_RESPONSE or target_id != pending_target_id:
		return {"ok": false, "error": "Not awaiting stacked draw penalty"}
	var stack_amt := pending_draw_stack
	pending_draw_stack = 0
	pending_stack_chain.clear()
	min_stack_value = 0
	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	_pending_stack_source_player_id = 0

	var drawn := _draw_cards_internal(target_id, stack_amt)
	var kos := _check_mercy_eliminations()
	if winner_id == 0:
		current_player_index = _next_active_index(current_player_index, 1)
	turn_number += 1
	_record_event("stack_accept", target_id, {
		"drawn_count": drawn.size(),
		"ko_players": kos,
	})
	return {
		"ok": true,
		"won": winner_id != 0,
		"winner_id": winner_id,
		"drawer_id": target_id,
		"drawn_count": drawn.size(),
		"ko_players": kos,
		"current_player_id": get_current_player_id(),
	}


func choose_swap_target(player_id: int, target_id: int) -> Dictionary:
	if winner_id != 0:
		return {"ok": false, "error": "Match finished"}
	if pending_phase != PendingPhase.AWAITING_SWAP_TARGET or player_id != pending_target_id:
		return {"ok": false, "error": "Not awaiting 7's Swap target"}
	if not is_player_active(target_id) or target_id == player_id:
		return {"ok": false, "error": "Invalid swap target"}

	_execute_hand_swap_internal(player_id, target_id)
	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	current_player_index = _next_active_index(current_player_index, 1)
	turn_number += 1
	_record_event("hand_swap", player_id, {"target_id": target_id})
	return {
		"ok": true,
		"swapped_with": target_id,
		"current_player_id": get_current_player_id(),
	}


func choose_roulette_color(target_id: int, chosen_color: int) -> Dictionary:
	if winner_id != 0:
		return {"ok": false, "error": "Match finished"}
	if pending_phase != PendingPhase.AWAITING_ROULETTE_COLOR or target_id != pending_target_id:
		return {"ok": false, "error": "Not awaiting Wild Color Roulette choice"}
	if chosen_color < 0 or chosen_color > 3:
		return {"ok": false, "error": "Invalid roulette color"}

	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	active_color = chosen_color

	var revealed: Array[Dictionary] = []
	var hand: Array = hands.get(target_id, [])
	var safety := 0
	while safety < 180:
		safety += 1
		_ensure_draw_pile()
		if draw_pile.is_empty():
			break
		var card: Dictionary = draw_pile.pop_back()
		revealed.append(card.duplicate())
		hand.append(card)
		if int(card.get("color", -1)) == chosen_color:
			break
	_sync_uno_state_after_hand_change(target_id)
	var kos := _check_mercy_eliminations()
	if winner_id == 0:
		current_player_index = _next_active_index(current_player_index, 1)
	turn_number += 1
	_record_event("roulette_resolve", target_id, {
		"chosen_color": chosen_color,
		"revealed_count": revealed.size(),
		"ko_players": kos,
	})
	return {
		"ok": true,
		"won": winner_id != 0,
		"winner_id": winner_id,
		"target_id": target_id,
		"chosen_color": chosen_color,
		"revealed_cards": revealed,
		"drawn_count": revealed.size(),
		"ko_players": kos,
		"current_player_id": get_current_player_id(),
	}


func accept_wild4(target_id: int) -> Dictionary:
	if pending_phase != PendingPhase.AWAITING_WILD4_RESPONSE or target_id != pending_target_id:
		return {"ok": false, "error": "Not awaiting Wild challenge response"}
	var ckind := pending_challenge_kind if not pending_challenge_kind.is_empty() else "wild4"
	var drawn: Array[Dictionary] = []
	if ckind == "wild_draw_color":
		drawn = _draw_until_color_internal(target_id, active_color)
	elif ckind == "wild_draw_two":
		drawn = _draw_cards_internal(target_id, 2)
	else:
		drawn = _draw_cards_internal(target_id, 4)
	var offender := pending_wild4_player_id
	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	pending_wild4_player_id = 0
	pending_challenge_kind = ""
	var kos := _check_mercy_eliminations()
	if winner_id == 0:
		current_player_index = _next_active_index(current_player_index, 1)
	turn_number += 1
	_record_event("wild4_accept", target_id, {"challenge_kind": ckind, "drawn_count": drawn.size(), "offender_id": offender, "ko_players": kos})
	return {
		"ok": true,
		"challenged": false,
		"guilty": false,
		"challenge_kind": ckind,
		"drawer_id": target_id,
		"drawn_count": drawn.size(),
		"offender_id": offender,
		"current_player_id": get_current_player_id(),
	}


func challenge_wild4(challenger_id: int) -> Dictionary:
	if pending_phase != PendingPhase.AWAITING_WILD4_RESPONSE or challenger_id != pending_target_id:
		return {"ok": false, "error": "Not awaiting Wild challenge"}
	var ckind := pending_challenge_kind if not pending_challenge_kind.is_empty() else "wild4"
	var offender := pending_wild4_player_id
	var guilty := not _pending_wild4_was_legal
	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	pending_wild4_player_id = 0
	pending_challenge_kind = ""
	turn_number += 1

	if guilty:
		var drawn: Array[Dictionary] = []
		if ckind == "wild_draw_color":
			drawn = _draw_until_color_internal(offender, active_color)
		elif ckind == "wild_draw_two":
			drawn = _draw_cards_internal(offender, 2)
		else:
			drawn = _draw_cards_internal(offender, 4)
		_record_event("wild4_challenge", challenger_id, {
			"guilty": true,
			"challenge_kind": ckind,
			"drawer_id": offender,
			"drawn_count": drawn.size(),
			"offender_id": offender,
		})
		return {
			"ok": true,
			"challenged": true,
			"guilty": true,
			"challenge_kind": ckind,
			"drawer_id": offender,
			"drawn_count": drawn.size(),
			"offender_id": offender,
			"current_player_id": get_current_player_id(),
		}

	var penalty: Array[Dictionary] = []
	if ckind == "wild_draw_color":
		penalty = _draw_until_color_internal(challenger_id, active_color)
		penalty.append_array(_draw_cards_internal(challenger_id, 2))
	elif ckind == "wild_draw_two":
		penalty = _draw_cards_internal(challenger_id, 4)
	else:
		penalty = _draw_cards_internal(challenger_id, 6)
	current_player_index = _next_active_index(current_player_index, 1)
	_record_event("wild4_challenge", challenger_id, {
		"guilty": false,
		"challenge_kind": ckind,
		"drawer_id": challenger_id,
		"drawn_count": penalty.size(),
		"offender_id": offender,
	})
	return {
		"ok": true,
		"challenged": true,
		"guilty": false,
		"challenge_kind": ckind,
		"drawer_id": challenger_id,
		"drawn_count": penalty.size(),
		"offender_id": offender,
		"current_player_id": get_current_player_id(),
	}


func draw_card(player_id: int) -> Dictionary:
	if winner_id != 0:
		return {"ok": false, "error": "Match already finished"}
	if not is_player_active(player_id):
		return {"ok": false, "error": "Player knocked out"}
	if player_id != get_current_player_id():
		return {"ok": false, "error": "Not your turn"}
	if pending_phase != PendingPhase.NONE:
		return {"ok": false, "error": "Resolve pending decision first"}

	_age_uno_grace(player_id)
	var drawn := _draw_cards_internal(player_id, 1)
	var kos := _check_mercy_eliminations()
	if winner_id != 0 or not is_player_active(player_id):
		if winner_id == 0:
			current_player_index = _next_active_index(current_player_index, 1)
		turn_number += 1
		_record_event("draw_ko", player_id, {"ko_players": kos})
		return {
			"ok": true,
			"won": winner_id != 0,
			"winner_id": winner_id,
			"drawn_card": drawn[0].duplicate() if not drawn.is_empty() else {},
			"playable": false,
			"ko_players": kos,
			"current_player_id": get_current_player_id(),
		}

	if drawn.is_empty():
		current_player_index = _next_active_index(current_player_index, 1)
		turn_number += 1
		_record_event("draw_empty", player_id, {})
		return {
			"ok": true,
			"drawn_card": {},
			"playable": false,
			"current_player_id": get_current_player_id(),
		}

	var card: Dictionary = drawn[0]
	var can_play := ruleset.force_play_drawn_option and is_card_playable(player_id, card)
	if can_play:
		pending_phase = PendingPhase.AWAITING_DRAWN_DECISION
		pending_target_id = player_id
		pending_drawn_card_id = int(card.get("instance_id", -1))
		_record_event("draw_playable", player_id, {})
		return {
			"ok": true,
			"drawn_card": card.duplicate(),
			"playable": true,
			"current_player_id": get_current_player_id(),
		}

	current_player_index = _next_active_index(current_player_index, 1)
	turn_number += 1
	_record_event("draw", player_id, {})
	return {
		"ok": true,
		"drawn_card": card.duplicate(),
		"playable": false,
		"current_player_id": get_current_player_id(),
	}


func keep_drawn_card(player_id: int) -> Dictionary:
	if pending_phase != PendingPhase.AWAITING_DRAWN_DECISION or player_id != pending_target_id:
		return {"ok": false, "error": "No drawn card awaiting decision"}
	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	pending_drawn_card_id = -1
	current_player_index = _next_active_index(current_player_index, 1)
	turn_number += 1
	_record_event("keep_drawn", player_id, {})
	return {"ok": true, "current_player_id": get_current_player_id()}


static func is_claim_value_allowed(val: int) -> bool:
	return val >= UnoCardData.CardValue.ZERO and val <= UnoCardData.CardValue.DRAW_TWO


func is_valid_liar_claim(claimed_color: int, claimed_value: int) -> bool:
	if ruleset.preset != UnoRuleset.Preset.LIARS:
		return false
	if not UnoCardData.is_valid_color_for_side(claimed_color, active_side):
		return false
	if not is_claim_value_allowed(claimed_value):
		return false
	if claimed_color == active_color:
		return true
	var top := get_top_discard()
	var top_val := int(top.get("value", -99))
	return is_claim_value_allowed(top_val) and claimed_value == top_val


func get_valid_liar_claims() -> Array[Dictionary]:
	var claims: Array[Dictionary] = []
	if ruleset.preset != UnoRuleset.Preset.LIARS:
		return claims
	var top := get_top_discard()
	var top_val := int(top.get("value", -99))
	# Match top number/symbol across other colors first
	if is_claim_value_allowed(top_val):
		for c in UnoCardData.side_colors(active_side):
			if int(c) != active_color:
				claims.append({"color": int(c), "value": top_val})
	# Match active color with 0..9, Skip, Reverse, Draw Two
	for v in range(UnoCardData.CardValue.ZERO, UnoCardData.CardValue.DRAW_TWO + 1):
		claims.append({"color": active_color, "value": v})
	return claims


func play_face_down(player_id: int, instance_id: int, claimed_color: int, claimed_value: int) -> Dictionary:
	if winner_id != 0:
		return {"ok": false, "error": "Match already finished"}
	if ruleset.preset != UnoRuleset.Preset.LIARS:
		return {"ok": false, "error": "Face-down plays only allowed in Liar's UNO"}
	if not is_player_active(player_id):
		return {"ok": false, "error": "Player is knocked out"}
	if player_id != get_current_player_id():
		return {"ok": false, "error": "Not your turn"}
	if pending_phase != PendingPhase.NONE and not (pending_phase == PendingPhase.AWAITING_DRAWN_DECISION and player_id == pending_target_id and instance_id == pending_drawn_card_id):
		return {"ok": false, "error": "Resolve pending prompt first"}
	if not is_valid_liar_claim(claimed_color, claimed_value):
		return {"ok": false, "error": "Claim must match active color or top card"}

	var hand: Array = hands.get(player_id, [])
	var found_idx := -1
	var card_dict := {}
	for i in range(hand.size()):
		if int((hand[i] as Dictionary).get("instance_id", -1)) == instance_id:
			found_idx = i
			card_dict = (hand[i] as Dictionary).duplicate()
			break
	if found_idx == -1:
		return {"ok": false, "error": "Card not in hand"}

	_pending_liars_card = card_dict.duplicate()
	_pending_liars_player_id = player_id
	_pending_liars_claim = {"color": claimed_color, "value": claimed_value}
	_pending_liars_prev_active_color = active_color
	_pending_liars_prev_prev_active_color = previous_active_color
	_pending_liars_prev_face_down = top_discard_face_down
	_pending_liars_prev_claim = top_discard_claim.duplicate()

	hand.remove_at(found_idx)
	discard_pile.append(card_dict)
	pending_drawn_card_id = -1
	_age_uno_grace(player_id)
	_sync_uno_state_after_hand_change(player_id)
	_pending_liars_was_winning_play = hand.is_empty()

	top_discard_face_down = true
	top_discard_claim = {"color": claimed_color, "value": claimed_value}
	previous_active_color = active_color
	active_color = claimed_color

	var st: Dictionary = liar_stats_by_player.get(player_id, {"claims": 0, "bluffs_caught": 0, "truths_proven": 0})
	st["claims"] = int(st.get("claims", 0)) + 1
	liar_stats_by_player[player_id] = st

	var next_idx := _next_active_index(current_player_index, 1)
	current_player_index = next_idx
	pending_phase = PendingPhase.AWAITING_LIARS_CHALLENGE
	pending_target_id = player_order[next_idx]
	turn_number += 1

	_record_event("liars_play", player_id, {
		"claim_color": claimed_color,
		"claim_value": claimed_value,
		"target_id": pending_target_id,
		"last_card": _pending_liars_was_winning_play,
	})
	return {
		"ok": true,
		"won": false,
		"challenge_pending": true,
		"bluffer_id": player_id,
		"target_id": pending_target_id,
		"claim_color": claimed_color,
		"claim_value": claimed_value,
		"last_card": _pending_liars_was_winning_play,
		"active_color": active_color,
		"current_player_id": get_current_player_id(),
	}


func resolve_liars_challenge(actor_id: int, do_challenge: bool) -> Dictionary:
	if winner_id != 0:
		return {"ok": false, "error": "Match already finished"}
	if ruleset.preset != UnoRuleset.Preset.LIARS or pending_phase != PendingPhase.AWAITING_LIARS_CHALLENGE:
		return {"ok": false, "error": "No face-down play awaiting challenge"}
	if not is_player_active(actor_id):
		return {"ok": false, "error": "Player is not active"}
	if actor_id == _pending_liars_player_id:
		return {"ok": false, "error": "Cannot challenge your own play"}

	if not do_challenge:
		if actor_id != pending_target_id:
			return {"ok": false, "error": "Only the next player accepts/trusts a play"}
		var bluffer := _pending_liars_player_id
		var claim := _pending_liars_claim.duplicate()
		var was_win := _pending_liars_was_winning_play
		active_color = int(claim.get("color", active_color))
		pending_phase = PendingPhase.NONE
		pending_target_id = 0
		_clear_pending_liars()

		if was_win:
			_finalize_win(bluffer)
			turn_number += 1
			_record_event("liars_trust_win", actor_id, {"bluffer_id": bluffer, "winner_id": winner_id, "claim": claim})
			return {
				"ok": true,
				"challenged": false,
				"won": true,
				"winner_id": winner_id,
				"points": round_points,
				"bluffer_id": bluffer,
				"claim": claim,
			}

		turn_number += 1
		_record_event("liars_trust", actor_id, {"bluffer_id": bluffer, "claim": claim})
		return {
			"ok": true,
			"challenged": false,
			"won": false,
			"bluffer_id": bluffer,
			"claim": claim,
			"active_color": active_color,
			"current_player_id": get_current_player_id(),
		}

	# Challenge ("Call Liar!") -> Reveal hidden card!
	var hidden_card := _pending_liars_card.duplicate()
	var bluffer_id := _pending_liars_player_id
	var claim := _pending_liars_claim.duplicate()
	var was_win := _pending_liars_was_winning_play
	var prev_col := _pending_liars_prev_active_color
	var prev_prev_col := _pending_liars_prev_prev_active_color
	var prev_fd := _pending_liars_prev_face_down
	var prev_claim := _pending_liars_prev_claim.duplicate()
	var prev_target := pending_target_id

	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	_clear_pending_liars()

	var real_col := int(hidden_card.get("color", -1))
	var real_val := int(hidden_card.get("value", -1))
	var claim_col := int(claim.get("color", -1))
	var claim_val := int(claim.get("value", -1))
	var was_liars_wild := (real_val == UnoCardData.CardValue.LIARS_WILD)
	var is_truthful := was_liars_wild or (real_col == claim_col and real_val == claim_val)
	var lied := not is_truthful

	var st: Dictionary = liar_stats_by_player.get(bluffer_id, {"claims": 0, "bluffs_caught": 0, "truths_proven": 0})
	if lied:
		st["bluffs_caught"] = int(st.get("bluffs_caught", 0)) + 1
	else:
		st["truths_proven"] = int(st.get("truths_proven", 0)) + 1
	liar_stats_by_player[bluffer_id] = st

	if lied:
		# Caught lying: bluffer takes back the revealed card + draws 2 penalty cards; challenger keeps the turn!
		if not discard_pile.is_empty():
			var top_c: Dictionary = discard_pile[discard_pile.size() - 1]
			if int(top_c.get("instance_id", -1)) == int(hidden_card.get("instance_id", -2)):
				discard_pile.pop_back()
		(hands[bluffer_id] as Array).append(hidden_card)
		top_discard_face_down = prev_fd
		top_discard_claim = prev_claim
		active_color = prev_col
		previous_active_color = prev_prev_col
		var pen := _draw_cards_internal(bluffer_id, 2)
		_sync_uno_state_after_hand_change(bluffer_id)
		var c_idx := player_order.find(actor_id)
		if c_idx != -1:
			current_player_index = c_idx
		turn_number += 1
		_record_event("liars_reveal", actor_id, {
			"bluffer_id": bluffer_id,
			"lied": true,
			"was_liars_wild": false,
			"revealed_card": hidden_card,
			"claim": claim,
			"drawer_id": bluffer_id,
			"drawn_count": pen.size(),
		})
		return {
			"ok": true,
			"challenged": true,
			"lied": true,
			"was_liars_wild": false,
			"bluffer_id": bluffer_id,
			"challenger_id": actor_id,
			"revealed_card": hidden_card.duplicate(),
			"claim": claim.duplicate(),
			"drawer_id": bluffer_id,
			"drawn_count": pen.size(),
			"returned_card": true,
			"active_color": active_color,
			"won": false,
			"current_player_id": get_current_player_id(),
		}

	# Truthful or LIAR'S WILD trap: played card stands revealed; accuser draws 2 & loses turn!
	top_discard_face_down = false
	top_discard_claim.clear()
	_revealed_discard_ids[int(hidden_card.get("instance_id", -1))] = true
	active_color = claim_col
	var pen_acc := _draw_cards_internal(actor_id, 2)

	if was_win:
		_finalize_win(bluffer_id)
		turn_number += 1
		_record_event("liars_reveal", actor_id, {
			"bluffer_id": bluffer_id,
			"lied": false,
			"was_liars_wild": was_liars_wild,
			"revealed_card": hidden_card,
			"claim": claim,
			"drawer_id": actor_id,
			"drawn_count": pen_acc.size(),
			"winner_id": winner_id,
		})
		return {
			"ok": true,
			"challenged": true,
			"lied": false,
			"was_liars_wild": was_liars_wild,
			"bluffer_id": bluffer_id,
			"challenger_id": actor_id,
			"revealed_card": hidden_card.duplicate(),
			"claim": claim.duplicate(),
			"drawer_id": actor_id,
			"drawn_count": pen_acc.size(),
			"returned_card": false,
			"active_color": active_color,
			"won": true,
			"winner_id": winner_id,
			"points": round_points,
		}

	var acc_idx := player_order.find(actor_id)
	if actor_id == prev_target and acc_idx != -1:
		current_player_index = _next_active_index(acc_idx, 1)
	elif acc_idx != -1 and player_order.find(prev_target) == -1:
		current_player_index = _next_active_index(acc_idx, 1)
	turn_number += 1
	_record_event("liars_reveal", actor_id, {
		"bluffer_id": bluffer_id,
		"lied": false,
		"was_liars_wild": was_liars_wild,
		"revealed_card": hidden_card,
		"claim": claim,
		"drawer_id": actor_id,
		"drawn_count": pen_acc.size(),
	})
	return {
		"ok": true,
		"challenged": true,
		"lied": false,
		"was_liars_wild": was_liars_wild,
		"bluffer_id": bluffer_id,
		"challenger_id": actor_id,
		"revealed_card": hidden_card.duplicate(),
		"claim": claim.duplicate(),
		"drawer_id": actor_id,
		"drawn_count": pen_acc.size(),
		"returned_card": false,
		"active_color": active_color,
		"won": false,
		"current_player_id": get_current_player_id(),
	}


func _clear_pending_liars() -> void:
	_pending_liars_card.clear()
	_pending_liars_player_id = 0
	_pending_liars_claim.clear()
	_pending_liars_prev_active_color = active_color
	_pending_liars_prev_prev_active_color = previous_active_color
	_pending_liars_prev_face_down = false
	_pending_liars_prev_claim.clear()
	_pending_liars_was_winning_play = false


func declare_uno(player_id: int) -> Dictionary:
	if winner_id != 0 or not is_player_active(player_id) or not hands.has(player_id):
		return {"ok": false, "error": "Invalid player"}
	var sz := (hands[player_id] as Array).size()
	if sz > 2:
		return {"ok": false, "error": "Call UNO only with 1 or 2 cards"}
	if sz == 2:
		uno_prearmed[player_id] = true
		return {"ok": true, "prearmed": true, "player_id": player_id}
	uno_called[player_id] = true
	uno_vulnerable[player_id] = false
	_uno_grace_turns.erase(player_id)
	_record_event("uno_call", player_id, {})
	return {"ok": true, "prearmed": false, "player_id": player_id}


func catch_uno(catcher_id: int, target_id: int) -> Dictionary:
	if winner_id != 0 or not is_player_active(target_id) or catcher_id == target_id:
		return {"ok": false, "error": "Invalid catch target"}
	var sz := (hands[target_id] as Array).size()
	if sz != 1 or bool(uno_called.get(target_id, false)) or not bool(uno_vulnerable.get(target_id, false)):
		return {"ok": false, "error": "Player is not catchable"}
	var pen := _draw_cards_internal(target_id, ruleset.uno_penalty_cards)
	uno_vulnerable[target_id] = false
	uno_called[target_id] = false
	uno_prearmed[target_id] = false
	_uno_grace_turns.erase(target_id)
	_record_event("uno_catch", catcher_id, {"target_id": target_id, "drawn_count": pen.size()})
	return {
		"ok": true,
		"catcher_id": catcher_id,
		"target_id": target_id,
		"penalty_count": pen.size(),
	}


func get_public_state() -> Dictionary:
	var counts: Dictionary = {}
	for pid in player_order:
		counts[pid] = (hands[pid] as Array).size()
	var ev_copy: Array[Dictionary] = []
	for e in recent_events:
		ev_copy.append(e.duplicate(true))
	var draw_back_face: Dictionary = {}
	var opp_back_faces: Dictionary = {}
	var sec_discard: Dictionary = {}
	if discard_pile.size() >= 2 and not top_discard_face_down:
		sec_discard = _project_card(discard_pile[discard_pile.size() - 2] as Dictionary)
	if ruleset.preset == UnoRuleset.Preset.FLIP:
		var opp_side := get_opposite_side()
		if not draw_pile.is_empty():
			var top_d: Dictionary = draw_pile[draw_pile.size() - 1]
			draw_back_face = UnoCardData.face_for_side(top_d, opp_side)
			draw_back_face["instance_id"] = int(top_d.get("instance_id", -1))
		for pid in player_order:
			var arr: Array[Dictionary] = []
			for c in hands.get(pid, []):
				var cd: Dictionary = c
				var opp_f := UnoCardData.face_for_side(cd, opp_side)
				opp_f["instance_id"] = int(cd.get("instance_id", -1))
				arr.append(opp_f)
			opp_back_faces[pid] = arr
	return {
		"ruleset_mode_id": ruleset.mode_id,
		"mercy_hand_limit": ruleset.mercy_hand_limit,
		"ko_bonus_points": ruleset.ko_bonus_points,
		"player_order": player_order.duplicate(),
		"eliminated_players": eliminated_players.duplicate(),
		"active_player_count": get_active_players().size(),
		"hand_counts": counts,
		"top_discard": get_top_discard(),
		"second_discard": sec_discard,
		"draw_pile_back_face": draw_back_face,
		"opponent_back_faces": opp_back_faces,
		"active_side": active_side,
		"active_color": active_color,
		"previous_active_color": previous_active_color,
		"direction": direction,
		"current_player_id": get_current_player_id(),
		"winner_id": winner_id,
		"round_points": round_points,
		"score_breakdown": score_breakdown.duplicate(true),
		"pending_phase": pending_phase,
		"pending_target_id": pending_target_id,
		"pending_wild4_player_id": pending_wild4_player_id,
		"pending_challenge_kind": pending_challenge_kind,
		"pending_draw_stack": pending_draw_stack,
		"pending_stack_chain": pending_stack_chain.duplicate(),
		"min_stack_value": min_stack_value,
		"draw_pile_count": draw_pile.size(),
		"discard_pile_count": discard_pile.size(),
		"eliminated_cards_count": eliminated_cards.size(),
		"uno_called": uno_called.duplicate(true),
		"uno_vulnerable": uno_vulnerable.duplicate(true),
		"uno_prearmed": uno_prearmed.duplicate(true),
		"top_discard_face_down": top_discard_face_down,
		"top_discard_claim": top_discard_claim.duplicate(true),
		"pending_liars_player_id": _pending_liars_player_id,
		"pending_liars_claim": _pending_liars_claim.duplicate(true),
		"pending_liars_last_card": _pending_liars_was_winning_play,
		"liar_stats_by_player": liar_stats_by_player.duplicate(true),
		"turn_number": turn_number,
		"recent_events": ev_copy,
	}


func get_bot_observation(bot_id: int) -> UnoBotObservation:
	## Strict fair-play sandbox: builds read-only snapshot with ONLY bot's own hand
	## active-side faces + public table state. Zero opponent hands, zero opposite faces,
	## zero unrevealed face-down card identities, zero draw pile order.
	var obs := UnoBotObservation.new()
	obs.bot_id = bot_id
	obs.own_hand = get_player_hand(bot_id)
	obs.top_discard = get_top_discard()
	obs.active_side = active_side
	obs.active_color = active_color
	obs.previous_active_color = previous_active_color
	obs.direction = direction
	obs.current_player_id = get_current_player_id()
	obs.player_order = player_order.duplicate()
	obs.eliminated_seats = eliminated_players.duplicate()
	obs.active_player_count = get_active_players().size()
	for pid in player_order:
		obs.hand_counts[pid] = (hands[pid] as Array).size()
	obs.uno_called = uno_called.duplicate(true)
	obs.uno_vulnerable = uno_vulnerable.duplicate(true)
	obs.pending_phase = pending_phase
	obs.pending_target_id = pending_target_id
	if pending_phase == PendingPhase.AWAITING_DRAWN_DECISION and bot_id == pending_target_id:
		for c in hands.get(bot_id, []):
			if int((c as Dictionary).get("instance_id", -1)) == pending_drawn_card_id:
				obs.pending_drawn_card = _project_card(c as Dictionary)
				break
	obs.pending_wild4_player_id = pending_wild4_player_id
	obs.pending_challenge_kind = pending_challenge_kind
	obs.pending_draw_stack = pending_draw_stack
	obs.min_stack_value = min_stack_value
	obs.draw_pile_count = draw_pile.size()
	obs.discard_pile_count = discard_pile.size()
	obs.winner_id = winner_id
	obs.ruleset_mode_id = ruleset.mode_id
	obs.mercy_hand_limit = ruleset.mercy_hand_limit
	obs.top_discard_face_down = top_discard_face_down
	obs.pending_liars_player_id = _pending_liars_player_id
	obs.pending_liars_claim = _pending_liars_claim.duplicate(true)
	obs.pending_liars_last_card = _pending_liars_was_winning_play
	obs.liar_stats_by_player = liar_stats_by_player.duplicate(true)
	# Public card counting from revealed discard pile entries ONLY (never counts face-down cards!)
	var vis_cnts: Dictionary = {}
	for dc in discard_pile:
		var ddict: Dictionary = dc
		var iid := int(ddict.get("instance_id", -1))
		if _revealed_discard_ids.has(iid):
			var dface := _project_card(ddict)
			var k := "%d_%d" % [int(dface.get("color", -1)), int(dface.get("value", -1))]
			vis_cnts[k] = int(vis_cnts.get(k, 0)) + 1
	obs.visible_discard_counts = vis_cnts
	for e in recent_events:
		obs.recent_events.append(e.duplicate(true))
	return obs


func calculate_hand_points(player_id: int) -> int:
	var pts := 0
	var is_flip := (ruleset.preset == UnoRuleset.Preset.FLIP)
	for c in hands.get(player_id, []):
		var face := _project_card(c as Dictionary)
		var v := int(face.get("value", 0))
		pts += UnoCardData.flip_card_points(v) if is_flip else UnoCardData.card_points(v)
	return pts


func _execute_hand_swap_internal(pid_a: int, pid_b: int) -> void:
	var tmp: Array = (hands.get(pid_a, []) as Array).duplicate()
	hands[pid_a] = (hands.get(pid_b, []) as Array).duplicate()
	hands[pid_b] = tmp
	_sync_uno_state_after_hand_change(pid_a)
	_sync_uno_state_after_hand_change(pid_b)


func _execute_zero_pass_internal() -> void:
	var active := get_active_players()
	if active.size() < 2:
		return
	var saved: Dictionary = {}
	for pid in active:
		saved[pid] = (hands.get(pid, []) as Array).duplicate()
	var n := active.size()
	for i in range(n):
		var sender := active[i]
		var receiver := active[posmod(i + direction, n)]
		hands[receiver] = saved[sender]
	for pid in active:
		_sync_uno_state_after_hand_change(pid)


func _check_mercy_eliminations() -> Array[int]:
	var newly_eliminated: Array[int] = []
	if ruleset.mercy_hand_limit <= 0:
		return newly_eliminated
	for pid in player_order:
		if not is_player_active(pid):
			continue
		var h: Array = hands.get(pid, [])
		if h.size() >= ruleset.mercy_hand_limit:
			for c in h:
				eliminated_cards.append(c)
			hands[pid] = []
			eliminated_players.append(pid)
			uno_called[pid] = false
			uno_vulnerable[pid] = false
			uno_prearmed[pid] = false
			_uno_grace_turns.erase(pid)
			newly_eliminated.append(pid)

	if not newly_eliminated.is_empty():
		var active := get_active_players()
		if active.size() == 1 and winner_id == 0:
			_finalize_win(active[0])
	return newly_eliminated


func _finalize_win(p_winner_id: int) -> void:
	winner_id = p_winner_id
	pending_phase = PendingPhase.NONE
	pending_target_id = 0
	pending_drawn_card_id = -1
	pending_wild4_player_id = 0
	pending_draw_stack = 0
	pending_stack_chain.clear()
	min_stack_value = 0
	var total := 0
	score_breakdown.clear()
	for pid in player_order:
		if pid == winner_id:
			continue
		if eliminated_players.has(pid):
			score_breakdown[pid] = ruleset.ko_bonus_points
			total += ruleset.ko_bonus_points
		else:
			var p := calculate_hand_points(pid)
			score_breakdown[pid] = p
			total += p
	round_points = total


func _sync_uno_state_after_hand_change(player_id: int) -> void:
	if not is_player_active(player_id):
		return
	var sz := (hands.get(player_id, []) as Array).size()
	if sz == 1:
		if bool(uno_prearmed.get(player_id, false)):
			uno_called[player_id] = true
			uno_vulnerable[player_id] = false
			uno_prearmed[player_id] = false
		else:
			uno_called[player_id] = false
			uno_vulnerable[player_id] = true
			_uno_grace_turns[player_id] = maxi(1, get_active_players().size() - 1)
	else:
		uno_called[player_id] = false
		uno_vulnerable[player_id] = false
		_uno_grace_turns.erase(player_id)
		if sz > 2:
			uno_prearmed[player_id] = false


func _age_uno_grace(acting_player_id: int) -> void:
	for pid in _uno_grace_turns.keys():
		if int(pid) == acting_player_id:
			continue
		var rem := int(_uno_grace_turns[pid]) - 1
		if rem <= 0:
			uno_vulnerable[int(pid)] = false
			_uno_grace_turns.erase(pid)
		else:
			_uno_grace_turns[pid] = rem


func _draw_cards_internal(player_id: int, count: int) -> Array[Dictionary]:
	var drawn: Array[Dictionary] = []
	var hand: Array = hands.get(player_id, [])
	for _i in range(count):
		_ensure_draw_pile()
		if draw_pile.is_empty():
			break
		var card: Dictionary = draw_pile.pop_back()
		hand.append(card)
		drawn.append(_project_card(card))
	_sync_uno_state_after_hand_change(player_id)
	return drawn


func _draw_until_color_internal(player_id: int, target_color: int) -> Array[Dictionary]:
	var drawn: Array[Dictionary] = []
	var hand: Array = hands.get(player_id, [])
	var safety := 0
	while safety < 140:
		safety += 1
		_ensure_draw_pile()
		if draw_pile.is_empty():
			break
		var card: Dictionary = draw_pile.pop_back()
		hand.append(card)
		var face := _project_card(card)
		drawn.append(face)
		if int(face.get("color", -1)) == target_color:
			break
	_sync_uno_state_after_hand_change(player_id)
	return drawn


func _ensure_draw_pile() -> void:
	if not draw_pile.is_empty():
		return
	var added := false
	if not eliminated_cards.is_empty():
		while not eliminated_cards.is_empty():
			draw_pile.append(eliminated_cards.pop_back())
		added = true
	if draw_pile.is_empty() and discard_pile.size() > 1:
		var top: Dictionary = discard_pile.pop_back()
		while not discard_pile.is_empty():
			var d_old: Dictionary = discard_pile.pop_back()
			_revealed_discard_ids.erase(int(d_old.get("instance_id", -1)))
			draw_pile.append(d_old)
		discard_pile.append(top)
		added = true
	if added:
		_shuffle_array(draw_pile)


func _next_active_index(from_idx: int, steps: int = 1) -> int:
	var n := player_order.size()
	if n <= 0:
		return 0
	var active := get_active_players()
	if active.is_empty():
		return 0
	if active.size() == 1:
		return player_order.find(active[0])
	var idx := from_idx
	var rem := steps
	var guard := 0
	while rem > 0 and guard < n * 4:
		guard += 1
		idx = posmod(idx + direction, n)
		if is_player_active(player_order[idx]):
			rem -= 1
	return idx


func _shuffle_array(arr: Array[Dictionary]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _record_event(ev_type: String, actor_id: int, payload: Dictionary) -> void:
	var rec := {
		"type": ev_type,
		"actor_id": actor_id,
		"turn": turn_number,
		"payload": payload.duplicate(true),
	}
	recent_events.append(rec)
	if recent_events.size() > MAX_RECENT_EVENTS:
		recent_events.remove_at(0)
