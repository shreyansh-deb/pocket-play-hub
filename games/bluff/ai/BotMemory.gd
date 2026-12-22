class_name BotMemory
extends RefCounted
## Isolated per-bot fair-play memory updated strictly from own_hand + public turn_log events.
## Structurally incapable of inspecting other seats' hands or unrevealed pile cards.

const TRUST_MIN := -0.20
const TRUST_MAX := 0.25
const TRUST_CAUGHT_DELTA := 0.10
const TRUST_TRUTHFUL_DELTA := -0.05
const RECENT_TURNS_WINDOW := 8
const RECENT_ROUNDS_WINDOW := 3

var bot_id: int = -1
var memory_accuracy: float = 1.0

# Exact rank counts currently held in this bot's own hand (1..13 -> int).
var own_count: Dictionary = {}
# Total cards claimed as rank r in the current unrevealed pile (reset on REVEAL / PILE_CLEARED).
var pile_claimed: Dictionary = {}
# Rolling window over last 8 turns / 3 rounds: seat -> { rank -> { "turns": int, "cards": int } }.
var recent_rank_claims: Dictionary = {}
# seat -> { rank -> bool } true if seat passed on rank r during current pile cycle.
var passed_on_rank: Dictionary = {}
# Per-match reputation clamped to [-0.20, +0.25].
var actor_trust: Dictionary = {}
# Backwards-friendly alias/counters
var self_caught_cooldown: int = 0

var _claim_history: Array[Dictionary] = []
var _turn_seq: int = 0
var _round_seq: int = 1
var _last_seen_log_len: int = 0


func _init(p_bot_id: int = -1, p_accuracy: float = 1.0) -> void:
	bot_id = p_bot_id
	memory_accuracy = clampf(p_accuracy, 0.0, 1.0)
	_init_rank_dicts()


func _init_rank_dicts() -> void:
	own_count.clear()
	pile_claimed.clear()
	for r in range(1, 14):
		own_count[r] = 0
		pile_claimed[r] = 0


func reset_from_public_state(p_bot_id: int, p_accuracy: float, public_state: Dictionary = {}) -> void:
	bot_id = p_bot_id
	memory_accuracy = clampf(p_accuracy, 0.0, 1.0)
	_init_rank_dicts()
	recent_rank_claims.clear()
	passed_on_rank.clear()
	actor_trust.clear()
	_claim_history.clear()
	_turn_seq = 0
	_round_seq = 1
	_last_seen_log_len = 0
	self_caught_cooldown = 0
	for pid_var in public_state.get("player_order", []):
		var pid := int(pid_var)
		actor_trust[pid] = 0.0
		passed_on_rank[pid] = {}
		recent_rank_claims[pid] = {}


func update_own_hand(own_hand: Array) -> void:
	for r in range(1, 14):
		own_count[r] = 0
	for card in own_hand:
		var r := int(card.rank) if card is CardData else int(card.get("rank", 0))
		if r >= 1 and r <= 13:
			own_count[r] = int(own_count.get(r, 0)) + 1


func sync_from_observation(obs: Dictionary) -> void:
	if obs.has("own_hand"):
		update_own_hand(obs["own_hand"] as Array)
	for pid_var in obs.get("player_order", []):
		var pid := int(pid_var)
		if not actor_trust.has(pid):
			actor_trust[pid] = 0.0
		if not passed_on_rank.has(pid):
			passed_on_rank[pid] = {}
		if not recent_rank_claims.has(pid):
			recent_rank_claims[pid] = {}
	if obs.has("turn_log"):
		sync_turn_log(obs["turn_log"] as Array)


func sync_turn_log(turn_log: Array) -> void:
	if turn_log.size() < _last_seen_log_len:
		# New match started — rebuild strictly from the fresh log while preserving bot_id/accuracy.
		_init_rank_dicts()
		recent_rank_claims.clear()
		passed_on_rank.clear()
		actor_trust.clear()
		_claim_history.clear()
		_turn_seq = 0
		_round_seq = 1
		_last_seen_log_len = 0
		self_caught_cooldown = 0
	while _last_seen_log_len < turn_log.size():
		var ev_var: Variant = turn_log[_last_seen_log_len]
		_last_seen_log_len += 1
		if ev_var is Dictionary:
			apply_event(ev_var as Dictionary)


func apply_event(ev: Dictionary) -> void:
	var ev_type := str(ev.get("type", "")).to_upper()
	match ev_type:
		"PLAY":
			_turn_seq += 1
			var seat := int(ev.get("seat", -1))
			var claimed_r := int(ev.get("claimed_rank", 0))
			var cnt := int(ev.get("count", 0))
			if claimed_r >= 1 and claimed_r <= 13 and cnt > 0:
				pile_claimed[claimed_r] = int(pile_claimed.get(claimed_r, 0)) + cnt
				_claim_history.append({
					"seat": seat,
					"rank": claimed_r,
					"cards": cnt,
					"turn_seq": _turn_seq,
					"round": _round_seq,
				})
				_rebuild_recent_claims()
		"PASS":
			_turn_seq += 1
			var seat := int(ev.get("seat", -1))
			var active_r := int(ev.get("active_rank", -1))
			if seat != -1 and active_r >= 1 and active_r <= 13 and not bool(ev.get("is_pending_win_pass", false)):
				if not passed_on_rank.has(seat):
					passed_on_rank[seat] = {}
				(passed_on_rank[seat] as Dictionary)[active_r] = true
			_rebuild_recent_claims()
		"REVEAL":
			var taker := int(ev.get("taker_seat", -1))
			var accused := int(ev.get("accused_seat", ev.get("liar_seat", -1)))
			var liar := int(ev.get("liar_seat", -1))
			var was_bluff := bool(ev.get("was_bluff", liar != -1))
			for r in range(1, 14):
				pile_claimed[r] = 0
			if taker != -1:
				passed_on_rank[taker] = {}
			var trust_target := liar if (was_bluff and liar != -1) else accused
			if trust_target != -1:
				var cur := float(actor_trust.get(trust_target, 0.0))
				var delta := TRUST_CAUGHT_DELTA if was_bluff else TRUST_TRUTHFUL_DELTA
				actor_trust[trust_target] = clampf(cur + delta, TRUST_MIN, TRUST_MAX)
			if was_bluff and trust_target == bot_id:
				self_caught_cooldown = 1
			elif self_caught_cooldown > 0:
				self_caught_cooldown -= 1
			_round_seq += 1
			_rebuild_recent_claims()
		"PILE_CLEARED":
			for r in range(1, 14):
				pile_claimed[r] = 0
			for seat_var in passed_on_rank.keys():
				passed_on_rank[seat_var] = {}
			if self_caught_cooldown > 0:
				self_caught_cooldown -= 1
			_round_seq += 1
			_rebuild_recent_claims()


func _rebuild_recent_claims() -> void:
	var pruned: Array[Dictionary] = []
	recent_rank_claims.clear()
	for entry in _claim_history:
		var dt := _turn_seq - int(entry["turn_seq"])
		var dr := _round_seq - int(entry["round"])
		if dt <= RECENT_TURNS_WINDOW and dr <= RECENT_ROUNDS_WINDOW:
			pruned.append(entry)
			var seat := int(entry["seat"])
			var r := int(entry["rank"])
			var cards := int(entry["cards"])
			if not recent_rank_claims.has(seat):
				recent_rank_claims[seat] = {}
			var by_r: Dictionary = recent_rank_claims[seat]
			if not by_r.has(r):
				by_r[r] = {"turns": 0, "cards": 0}
			var rec: Dictionary = by_r[r]
			rec["turns"] = int(rec["turns"]) + 1
			rec["cards"] = int(rec["cards"]) + cards
	_claim_history = pruned


func get_own_count(rank: int) -> int:
	return int(own_count.get(rank, 0))


func get_pile_claimed(rank: int) -> int:
	return int(pile_claimed.get(rank, 0))


func get_recent_claims(seat: int, rank: int) -> Dictionary:
	if not recent_rank_claims.has(seat):
		return {"turns": 0, "cards": 0}
	var by_r: Dictionary = recent_rank_claims[seat]
	if not by_r.has(rank):
		return {"turns": 0, "cards": 0}
	return by_r[rank] as Dictionary


func has_passed_on_rank(seat: int, rank: int) -> bool:
	if not passed_on_rank.has(seat):
		return false
	var by_r: Dictionary = passed_on_rank[seat]
	return bool(by_r.get(rank, false))


func get_actor_trust(seat: int) -> float:
	return float(actor_trust.get(seat, 0.0))


func get_reputation(seat: int) -> float:
	return get_actor_trust(seat)
