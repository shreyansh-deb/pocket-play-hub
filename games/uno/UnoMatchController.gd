class_name UnoMatchController
extends Node
## Network-ready UNO Classic & No Mercy match controller sitting cleanly between UnoEngine and UnoTable UI.
## Supports both OFFLINE_BOTS and host-authoritative ENet LAN multiplayer over identical signals.

signal state_changed
signal card_played(player_id: int, card_dict: Dictionary, chosen_color: int, affected_player_id: int, drawn_count: int)
signal card_drawn(player_id: int, drawn_count: int, playable_offer: bool)
signal direction_changed(new_direction: int)
signal flip_triggered(new_side: int, active_color: int)
signal uno_shouted(player_id: int)
signal uno_caught(catcher_id: int, target_id: int, penalty_count: int)
signal wild4_resolved(challenger_id: int, offender_id: int, guilty: bool, drawer_id: int, drawn_count: int)
signal mercy_knockout(player_id: int)
signal hand_swapped(actor_id: int, target_id: int)
signal hands_rotated(dir: int)
signal roulette_resolved(target_id: int, chosen_color: int, revealed_cards: Array)
signal liars_play_announced(bluffer_id: int, target_id: int, claim_color: int, claim_value: int, is_last_card: bool)
signal liars_challenge_resolved(challenger_id: int, bluffer_id: int, lied: bool, was_liars_wild: bool, claim: Dictionary, revealed_card: Dictionary, drawer_id: int, drawn_count: int)
signal liars_trusted(truster_id: int, bluffer_id: int, claim: Dictionary)
signal skipped_seat_highlighted(skipped_pid: int, actor_id: int)
signal pace_changed(new_mode: int)
signal match_won(winner_id: int, stats_dict: Dictionary)

enum PaceMode {
	RELAXED = 0,
	NORMAL = 1,
	FAST = 2,
}

const UNO_SETTINGS_PATH := "user://settings.cfg"
const UNO_SETTINGS_SECTION := "uno"
const UNO_PACE_KEY := "pace"

const PACE_CONFIGS := {
	PaceMode.RELAXED: {
		"id": "relaxed",
		"label": "Relaxed",
		"pre_action_think": 1.30,
		"quick_think": 0.72,
		"play_flight": 0.58,
		"draw_flight": 0.50,
		"draw_stagger": 0.18,
		"post_action_hold": 1.20,
		"major_event_extra": 0.80,
		"liars_reaction": 1.35,
		"liars_reveal_pause": 2.10,
		"catch_check": 1.20,
	},
	PaceMode.NORMAL: {
		"id": "normal",
		"label": "Normal",
		"pre_action_think": 0.85,
		"quick_think": 0.50,
		"play_flight": 0.42,
		"draw_flight": 0.36,
		"draw_stagger": 0.12,
		"post_action_hold": 0.80,
		"major_event_extra": 0.50,
		"liars_reaction": 1.05,
		"liars_reveal_pause": 1.60,
		"catch_check": 0.95,
	},
	PaceMode.FAST: {
		"id": "fast",
		"label": "Fast",
		"pre_action_think": 0.42,
		"quick_think": 0.28,
		"play_flight": 0.24,
		"draw_flight": 0.22,
		"draw_stagger": 0.06,
		"post_action_hold": 0.40,
		"major_event_extra": 0.25,
		"liars_reaction": 0.75,
		"liars_reveal_pause": 1.05,
		"catch_check": 0.70,
	},
}

const BOT_TURN_MIN_SEC := 1.30
const BOT_TURN_MAX_SEC := 1.30
const BOT_POST_ACTION_PAUSE_SEC := 1.20
const BOT_QUICK_SEC := 0.72
const BOT_LIARS_REACTION_SEC := 1.35
const BOT_LIARS_REVEAL_PAUSE_SEC := 2.10
const BOT_CATCH_CHECK_SEC := 1.20
const BOT_NAMES := ["Nova", "Raze", "Koi", "Vex", "Juno", "Zed", "Mira"]

var pace_mode: int = PaceMode.RELAXED

var engine: UnoEngine = UnoEngine.new()
var ruleset: UnoRuleset = UnoRuleset.classic()
var human_player_id: int = 1
var local_player_id: int = 1
var is_lan_mode: bool = false
var is_host_authority: bool = true
var network_manager: Node = null

var player_profiles: Dictionary = {}
var last_event_text: String = ""

var _turn_timer: Timer = null
var _catch_timer: Timer = null
var _readability_timer: Timer = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _match_epoch: int = 0
var _cached_public_state: Dictionary = {}
var _cached_private_hand: Array[Dictionary] = []
var _cached_drawn_playable_id: int = -1
var _reveal_pause_pending: bool = false
var _post_action_pause_active: bool = false
var _post_action_actor_id: int = 0
var _thinking_seat_id: int = 0
var _stats: Dictionary = {}


func _ready() -> void:
	_rng.randomize()
	_load_pace_setting()
	_turn_timer = Timer.new()
	_turn_timer.one_shot = true
	_turn_timer.timeout.connect(_on_turn_timer_timeout)
	add_child(_turn_timer)

	_catch_timer = Timer.new()
	_catch_timer.one_shot = true
	_catch_timer.timeout.connect(_on_catch_timer_timeout)
	add_child(_catch_timer)

	_readability_timer = Timer.new()
	_readability_timer.one_shot = true
	_readability_timer.timeout.connect(_on_readability_timer_timeout)
	add_child(_readability_timer)


func _load_pace_setting() -> void:
	pace_mode = PaceMode.RELAXED
	var cfg := ConfigFile.new()
	if cfg.load(UNO_SETTINGS_PATH) == OK and cfg.has_section_key(UNO_SETTINGS_SECTION, UNO_PACE_KEY):
		var raw := str(cfg.get_value(UNO_SETTINGS_SECTION, UNO_PACE_KEY, "relaxed")).to_lower()
		for pm in PACE_CONFIGS.keys():
			if str((PACE_CONFIGS[pm] as Dictionary).get("id", "")) == raw:
				pace_mode = int(pm)
				break


func set_pace_mode(p_mode: int) -> void:
	var clamped := clampi(p_mode, PaceMode.RELAXED, PaceMode.FAST)
	if pace_mode == clamped:
		return
	pace_mode = clamped
	var cfg := ConfigFile.new()
	cfg.load(UNO_SETTINGS_PATH)
	cfg.set_value(UNO_SETTINGS_SECTION, UNO_PACE_KEY, str((PACE_CONFIGS[pace_mode] as Dictionary)["id"]))
	cfg.save(UNO_SETTINGS_PATH)
	pace_changed.emit(pace_mode)
	state_changed.emit()


func get_pace_mode() -> int:
	return pace_mode


func get_pace_timings() -> Dictionary:
	return (PACE_CONFIGS.get(pace_mode, PACE_CONFIGS[PaceMode.RELAXED]) as Dictionary).duplicate()


func consume_human_readability_hold(player_id: int) -> void:
	if player_id != local_player_id or is_bot(player_id):
		return
	if _post_action_pause_active:
		_post_action_pause_active = false
		_post_action_actor_id = 0
		if _readability_timer != null:
			_readability_timer.stop()


func set_network_manager(net: Node) -> void:
	network_manager = net


func _get_net() -> Node:
	if network_manager != null:
		return network_manager
	return get_node_or_null("/root/NetworkManager")


func start_offline_match(p_ruleset: UnoRuleset = null, player_count: int = 4, rng_seed: int = 0) -> Dictionary:
	_stop_timers()
	_match_epoch += 1
	is_lan_mode = false
	is_host_authority = true
	local_player_id = 1
	human_player_id = 1
	ruleset = p_ruleset if p_ruleset != null else UnoRuleset.classic()

	var total := clampi(player_count, 2, 8)
	var ids: Array[int] = [1]
	player_profiles.clear()
	player_profiles[1] = {"id": 1, "name": "You", "is_bot": false}
	for b in range(total - 1):
		var bid := -(b + 1)
		ids.append(bid)
		player_profiles[bid] = {
			"id": bid,
			"name": BOT_NAMES[b % BOT_NAMES.size()],
			"is_bot": true,
		}

	_reset_stats()
	var res := engine.setup_match(ids, ruleset, rng_seed)
	if not res.get("ok", false):
		return res

	_format_opening_event(res)
	state_changed.emit()
	_schedule_if_needed()
	return res


func start_lan_match(serialized_config: Dictionary) -> Dictionary:
	_stop_timers()
	_match_epoch += 1
	is_lan_mode = true

	var net := _get_net()
	is_host_authority = true if net == null else bool(net.get("is_host"))
	local_player_id = 1 if net == null else int(net.get("local_player_id"))
	human_player_id = local_player_id

	if net != null and net.has_signal("peer_disconnected_in_match"):
		var cb := Callable(self, "_on_peer_disconnected_in_match")
		if not net.is_connected("peer_disconnected_in_match", cb):
			net.connect("peer_disconnected_in_match", cb)

	ruleset = UnoRuleset.from_mode_id(str(serialized_config.get("uno_mode", "uno_classic")))
	player_profiles.clear()
	_cached_public_state.clear()
	_cached_private_hand.clear()
	_reset_stats()

	var human_players: Dictionary = serialized_config.get("players", {})
	var peer_ids: Array = human_players.keys()
	peer_ids.sort()
	var ordered_ids: Array[int] = []
	for pid_var in peer_ids:
		var pid := int(pid_var)
		var info: Dictionary = human_players[pid_var]
		ordered_ids.append(pid)
		player_profiles[pid] = {
			"id": pid,
			"name": str(info.get("name", "Player %d" % pid)),
			"is_bot": bool(info.get("is_bot", false)),
		}

	var target := clampi(int(serialized_config.get("target_players", ordered_ids.size())), 2, 8)
	if bool(serialized_config.get("fill_with_bots", true)):
		var bot_num := 1
		while ordered_ids.size() < target:
			var bid := -bot_num
			ordered_ids.append(bid)
			player_profiles[bid] = {
				"id": bid,
				"name": BOT_NAMES[(bot_num - 1) % BOT_NAMES.size()],
				"is_bot": true,
			}
			bot_num += 1

	if is_host_authority:
		var seed_val := int(serialized_config.get("rng_seed", 0))
		if seed_val == 0:
			seed_val = int(Time.get_ticks_usec() ^ _rng.randi())
		var res := engine.setup_match(ordered_ids, ruleset, seed_val)
		if not res.get("ok", false):
			return res
		_format_opening_event(res)
		_broadcast_all_hands()
		_broadcast_public_state({"type": "start"})
		state_changed.emit()
		_schedule_if_needed()
		return res

	last_event_text = "Syncing UNO table with Host..."
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		rpc_id(1, "server_client_ready")
	state_changed.emit()
	return {"ok": true, "mode": "lan_client"}


func request_play_card(player_id: int, instance_id: int, chosen_color: int = -1, call_uno_before: bool = false, swap_target: int = 0) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_play_card", instance_id, chosen_color, call_uno_before, swap_target)
		return {"ok": true, "pending": true}
	return _execute_play_card(player_id, instance_id, chosen_color, call_uno_before, swap_target)


func request_choose_wild_color(player_id: int, chosen_color: int) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_choose_wild_color", chosen_color)
		return {"ok": true, "pending": true}
	return _execute_choose_wild_color(player_id, chosen_color)


func request_draw_card(player_id: int) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_draw_card")
		return {"ok": true, "pending": true}
	return _execute_draw_card(player_id)


func request_keep_drawn(player_id: int) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_keep_drawn")
		return {"ok": true, "pending": true}
	return _execute_keep_drawn(player_id)


func request_respond_wild4(player_id: int, do_challenge: bool) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_respond_wild4", do_challenge)
		return {"ok": true, "pending": true}
	return _execute_respond_wild4(player_id, do_challenge)


func request_accept_penalty(player_id: int) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_accept_penalty")
		return {"ok": true, "pending": true}
	return _execute_accept_penalty(player_id)


func request_swap_hand(player_id: int, target_id: int) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_swap_hand", target_id)
		return {"ok": true, "pending": true}
	return _execute_swap_hand(player_id, target_id)


func request_roulette_color(player_id: int, chosen_color: int) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_roulette_color", chosen_color)
		return {"ok": true, "pending": true}
	return _execute_roulette_color(player_id, chosen_color)


func request_declare_uno(player_id: int) -> Dictionary:
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_declare_uno")
		return {"ok": true, "pending": true}
	return _execute_declare_uno(player_id)


func request_catch_uno(catcher_id: int, target_id: int) -> Dictionary:
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_catch_uno", target_id)
		return {"ok": true, "pending": true}
	return _execute_catch_uno(catcher_id, target_id)


func request_play_face_down(player_id: int, instance_id: int, claim_color: int, claim_value: int, call_uno_before: bool = false) -> Dictionary:
	consume_human_readability_hold(player_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_play_face_down", instance_id, claim_color, claim_value, call_uno_before)
		return {"ok": true, "pending": true}
	return _execute_play_face_down(player_id, instance_id, claim_color, claim_value, call_uno_before)


func request_resolve_liars_challenge(actor_id: int, do_challenge: bool) -> Dictionary:
	consume_human_readability_hold(actor_id)
	if is_lan_mode and not is_host_authority:
		rpc_id(1, "server_request_resolve_liars_challenge", do_challenge)
		return {"ok": true, "pending": true}
	return _execute_resolve_liars_challenge(actor_id, do_challenge)


@rpc("any_peer", "reliable")
func server_client_ready() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1:
		return
	if engine.player_order.has(sender_id):
		rpc_id(sender_id, "client_receive_private_hand", engine.get_player_hand(sender_id))
	rpc_id(sender_id, "client_receive_public_state", engine.get_public_state(), {
		"type": "sync",
		"last_event_text": last_event_text,
		"player_profiles": player_profiles.duplicate(true),
		"stats": _stats.duplicate(true),
	})


@rpc("any_peer", "reliable")
func server_request_play_card(instance_id: int, chosen_color: int, call_uno_before: bool, swap_target: int) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_play_card(multiplayer.get_remote_sender_id(), instance_id, chosen_color, call_uno_before, swap_target)


@rpc("any_peer", "reliable")
func server_request_choose_wild_color(chosen_color: int) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_choose_wild_color(multiplayer.get_remote_sender_id(), chosen_color)


@rpc("any_peer", "reliable")
func server_request_draw_card() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_draw_card(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func server_request_keep_drawn() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_keep_drawn(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func server_request_respond_wild4(do_challenge: bool) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_respond_wild4(multiplayer.get_remote_sender_id(), do_challenge)


@rpc("any_peer", "reliable")
func server_request_accept_penalty() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_accept_penalty(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func server_request_swap_hand(target_id: int) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_swap_hand(multiplayer.get_remote_sender_id(), target_id)


@rpc("any_peer", "reliable")
func server_request_roulette_color(chosen_color: int) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_roulette_color(multiplayer.get_remote_sender_id(), chosen_color)


@rpc("any_peer", "reliable")
func server_request_declare_uno() -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_declare_uno(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func server_request_catch_uno(target_id: int) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_catch_uno(multiplayer.get_remote_sender_id(), target_id)


@rpc("any_peer", "reliable")
func server_request_play_face_down(instance_id: int, claim_color: int, claim_value: int, call_uno_before: bool) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_play_face_down(multiplayer.get_remote_sender_id(), instance_id, claim_color, claim_value, call_uno_before)


@rpc("any_peer", "reliable")
func server_request_resolve_liars_challenge(do_challenge: bool) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_execute_resolve_liars_challenge(multiplayer.get_remote_sender_id(), do_challenge)


@rpc("authority", "reliable")
func client_receive_private_hand(hand_cards: Array) -> void:
	if is_host_authority:
		return
	_cached_private_hand.clear()
	for c in hand_cards:
		if c is Dictionary:
			_cached_private_hand.append((c as Dictionary).duplicate())
	state_changed.emit()


@rpc("authority", "reliable")
func client_receive_public_state(pub: Dictionary, ev: Dictionary) -> void:
	if is_host_authority:
		return
	var prev_dir := int(_cached_public_state.get("direction", 1))
	_cached_public_state = pub.duplicate(true)
	if ev.has("last_event_text"):
		last_event_text = str(ev["last_event_text"])
	if ev.has("player_profiles"):
		player_profiles = (ev["player_profiles"] as Dictionary).duplicate(true)
	if ev.has("stats"):
		_stats = (ev["stats"] as Dictionary).duplicate(true)
	var new_dir := int(pub.get("direction", 1))
	if new_dir != prev_dir:
		direction_changed.emit(new_dir)
	var ev_type := str(ev.get("type", ""))
	match ev_type:
		"play":
			card_played.emit(int(ev.get("player_id", 0)), ev.get("card", {}), int(ev.get("color", -1)), int(ev.get("affected", 0)), int(ev.get("drawn", 0)))
		"flip":
			card_played.emit(int(ev.get("player_id", 0)), ev.get("played_card", ev.get("card", {})), int(ev.get("color", -1)), 0, 0)
			flip_triggered.emit(int(ev.get("side", 0)), int(ev.get("color", -1)))
		"draw":
			_cached_drawn_playable_id = int(ev.get("drawn_card_id", -1)) if bool(ev.get("playable_offer", false)) else -1
			card_drawn.emit(int(ev.get("player_id", 0)), int(ev.get("count", 1)), bool(ev.get("playable_offer", false)))
		"uno":
			uno_shouted.emit(int(ev.get("player_id", 0)))
		"catch":
			uno_caught.emit(int(ev.get("catcher_id", 0)), int(ev.get("target_id", 0)), int(ev.get("penalty", 2)))
		"wild4_resolved":
			wild4_resolved.emit(int(ev.get("challenger_id", 0)), int(ev.get("offender_id", 0)), bool(ev.get("guilty", false)), int(ev.get("drawer_id", 0)), int(ev.get("drawn", 4)))
		"roulette":
			roulette_resolved.emit(int(ev.get("target_id", 0)), int(ev.get("color", 0)), ev.get("revealed", []))
		"swap":
			hand_swapped.emit(int(ev.get("actor_id", 0)), int(ev.get("target_id", 0)))
		"zero_pass":
			hands_rotated.emit(new_dir)
		"liars_play":
			liars_play_announced.emit(
				int(ev.get("bluffer_id", 0)),
				int(ev.get("target_id", 0)),
				int(ev.get("claim_color", 0)),
				int(ev.get("claim_value", 0)),
				bool(ev.get("last_card", false))
			)
		"liars_reveal":
			liars_challenge_resolved.emit(
				int(ev.get("challenger_id", 0)),
				int(ev.get("bluffer_id", 0)),
				bool(ev.get("lied", false)),
				bool(ev.get("was_liars_wild", false)),
				ev.get("claim", {}),
				ev.get("revealed_card", {}),
				int(ev.get("drawer_id", 0)),
				int(ev.get("drawn_count", 2))
			)
			if int(pub.get("winner_id", 0)) != 0:
				match_won.emit(int(pub.get("winner_id", 0)), _stats.duplicate(true))
		"liars_trust":
			liars_trusted.emit(int(ev.get("truster_id", 0)), int(ev.get("bluffer_id", 0)), ev.get("claim", {}))
		"win":
			match_won.emit(int(ev.get("winner_id", 0)), _stats.duplicate(true))
	for ko in ev.get("ko_players", []):
		mercy_knockout.emit(int(ko))
	state_changed.emit()


func _execute_play_card(player_id: int, instance_id: int, chosen_color: int, call_uno_before: bool, swap_target: int) -> Dictionary:
	var prev_dir := engine.direction
	if call_uno_before:
		var ures := engine.declare_uno(player_id)
		if ures.get("ok", false):
			_stats["uno_calls"] = int(_stats.get("uno_calls", 0)) + 1
			uno_shouted.emit(player_id)

	var res := engine.play_card(player_id, instance_id, chosen_color, swap_target)
	if not res.get("ok", false):
		return res

	_stats["cards_played"] = int(_stats.get("cards_played", 0)) + 1
	var card: Dictionary = res.get("card", {})
	var played_card: Dictionary = res.get("played_card", card)
	var val := int(played_card.get("value", 0))
	var cname := UnoCardData.card_display_name(int(played_card.get("color", 0)), val)
	var pname := get_player_name(player_id)
	var kos: Array = res.get("ko_players", [])

	if engine.direction != prev_dir:
		direction_changed.emit(engine.direction)

	if res.get("won", false):
		var pts := int(res.get("points", 0))
		last_event_text = "%s wins (%d pts)!" % [pname, pts]
		_emit_win_and_sync(played_card, kos)
		return res

	var affected := int(res.get("affected_player_id", 0))
	var drawn_cnt := int(res.get("drawn_count", 0))
	var ex_cnt := int(res.get("discarded_extra", 0))
	var swapped := int(res.get("swapped_with", 0))
	var rotated := bool(res.get("hands_rotated", false))
	var did_flip := bool(res.get("flipped", false))

	if did_flip:
		var side_tag := "DARK SIDE" if int(res.get("active_side", 0)) == UnoCardData.DeckSide.DARK else "LIGHT SIDE"
		if bool(res.get("needs_color_choice", false)):
			last_event_text = "%s flipped to %s — pick color!" % [pname, side_tag]
		else:
			last_event_text = "%s played FLIP! Switched to %s (%s)" % [
				pname,
				side_tag,
				UnoCardData.color_name(int(res.get("active_color", 0))),
			]
	elif bool(res.get("needs_color_choice", false)):
		last_event_text = "%s played %s — pick color" % [pname, cname]
	elif bool(res.get("needs_swap_target", false)):
		last_event_text = "%s played 7 — choose player to swap hands!" % pname
	elif bool(res.get("needs_roulette_color", false)):
		var rtgt := get_player_name(int(res.get("target_id", 0)))
		last_event_text = "%s played Color Roulette — %s picks color!" % [pname, rtgt]
	elif bool(res.get("stack_pending", false)):
		last_event_text = "STACK +%d on %s! Play >= +%d or Take +%d" % [
			int(res.get("pending_draw_stack", 0)),
			get_player_name(int(res.get("target_id", 0))),
			int(res.get("min_stack_value", 2)),
			int(res.get("pending_draw_stack", 0)),
		]
	elif ex_cnt > 0:
		last_event_text = "%s discarded %d extra %s cards!" % [pname, ex_cnt, UnoCardData.color_name(int(card.get("color", 0)))]
	elif val == UnoCardData.CardValue.SKIP_EVERYONE:
		last_event_text = "%s played Skip Everyone — goes again!" % pname
	elif swapped != 0:
		last_event_text = "%s swapped hands with %s!" % [pname, get_player_name(swapped)]
	elif rotated:
		last_event_text = "%s played 0 — all hands passed!" % pname
	elif bool(res.get("wild4_pending", false)):
		var ckind := str(res.get("challenge_kind", "wild4"))
		var card_tag := "Wild +2" if ckind == "wild_draw_two" else ("Draw Color" if ckind == "wild_draw_color" else "+4")
		last_event_text = "%s played %s → %s (%s may challenge)" % [
			pname,
			card_tag,
			UnoCardData.color_name(int(res.get("active_color", 0))),
			get_player_name(int(res.get("target_id", 0))),
		]
	elif affected != 0 and drawn_cnt > 0:
		last_event_text = "%s played %s — %s draws %d" % [pname, cname, get_player_name(affected), drawn_cnt]
	elif affected != 0:
		last_event_text = "%s skipped %s (%s)" % [pname, get_player_name(affected), cname]
	elif val == UnoCardData.CardValue.REVERSE:
		last_event_text = "%s reversed direction" % pname
	elif int(played_card.get("color", 0)) == UnoCardData.CardColor.WILD:
		last_event_text = "%s played %s → %s" % [pname, cname, UnoCardData.color_name(int(res.get("active_color", 0)))]
	else:
		last_event_text = "%s played %s" % [pname, cname]

	if bool(engine.uno_called.get(player_id, false)):
		last_event_text += " · UNO!"

	var is_major := (engine.direction != prev_dir) or (affected != 0) or (val == UnoCardData.CardValue.SKIP_EVERYONE) or (swapped != 0) or rotated or did_flip or bool(res.get("stack_pending", false)) or (int(played_card.get("color", 0)) == UnoCardData.CardColor.WILD)
	var ev_type := "flip" if did_flip else ("swap" if swapped != 0 else ("zero_pass" if rotated else "play"))
	_sync_lan_after_action({
		"type": ev_type,
		"player_id": player_id,
		"actor_id": player_id,
		"target_id": swapped,
		"side": engine.active_side,
		"card": card,
		"played_card": played_card,
		"color": int(res.get("active_color", -1)),
		"affected": affected,
		"drawn": drawn_cnt,
		"ko_players": kos,
	})
	card_played.emit(player_id, played_card, int(res.get("active_color", -1)), affected, drawn_cnt)
	if affected != 0:
		skipped_seat_highlighted.emit(affected, player_id)
	elif val == UnoCardData.CardValue.SKIP_EVERYONE:
		for apid in engine.get_active_players():
			if apid != player_id:
				skipped_seat_highlighted.emit(apid, player_id)
	if did_flip:
		flip_triggered.emit(engine.active_side, int(res.get("active_color", -1)))
	if swapped != 0:
		hand_swapped.emit(player_id, swapped)
	if rotated:
		hands_rotated.emit(engine.direction)
	for kp in kos:
		mercy_knockout.emit(int(kp))
	var pt := get_pace_timings()
	var d_extra := float(pt["draw_flight"]) + float(mini(maxi(drawn_cnt, 1), 8) - 1) * float(pt["draw_stagger"]) if drawn_cnt > 0 else float(pt["play_flight"])
	_arm_post_action_pause(player_id, is_major, maxf(float(pt["play_flight"]), d_extra))
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_choose_wild_color(player_id: int, chosen_color: int) -> Dictionary:
	var res := engine.choose_wild_color(player_id, chosen_color)
	if not res.get("ok", false):
		return res
	var col_name := UnoCardData.color_name(chosen_color)
	if bool(res.get("stack_pending", false)):
		last_event_text = "%s picked %s — STACK +%d on %s!" % [
			get_player_name(player_id),
			col_name,
			int(res.get("pending_draw_stack", 0)),
			get_player_name(int(res.get("target_id", 0))),
		]
	elif bool(res.get("wild4_pending", false)):
		var ckind := str(res.get("challenge_kind", "wild4"))
		var card_tag := "Wild +2" if ckind == "wild_draw_two" else ("Draw Color" if ckind == "wild_draw_color" else "+4")
		last_event_text = "%s played %s → %s (%s may challenge)" % [
			get_player_name(player_id),
			card_tag,
			col_name,
			get_player_name(int(res.get("target_id", 0))),
		]
	else:
		last_event_text = "%s chose %s" % [get_player_name(player_id), col_name]
	var kos: Array = res.get("ko_players", [])
	if res.get("won", false):
		_emit_win_and_sync(res.get("card", {}), kos)
		return res
	_sync_lan_after_action({"type": "play", "player_id": player_id, "card": res.get("card", {}), "color": chosen_color, "affected": 0, "drawn": 0, "ko_players": kos})
	for kp in kos:
		mercy_knockout.emit(int(kp))
	_arm_post_action_pause(player_id, true)
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_accept_penalty(player_id: int) -> Dictionary:
	var res := engine.accept_draw_penalty(player_id)
	if not res.get("ok", false):
		return res
	var cnt := int(res.get("drawn_count", 0))
	var kos: Array = res.get("ko_players", [])
	var pname := get_player_name(player_id)
	last_event_text = "%s took +%d cards%s" % [pname, cnt, (" — MERCY K.O.!" if kos.has(player_id) else "")]
	if res.get("won", false):
		_emit_win_and_sync({}, kos)
		return res
	_sync_lan_after_action({"type": "draw", "player_id": player_id, "count": cnt, "ko_players": kos})
	card_drawn.emit(player_id, cnt, false)
	for kp in kos:
		mercy_knockout.emit(int(kp))
	var pt := get_pace_timings()
	var d_flight := float(pt["draw_flight"]) + float(mini(maxi(cnt, 1), 8) - 1) * float(pt["draw_stagger"])
	_arm_post_action_pause(player_id, cnt >= 4, d_flight)
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_swap_hand(player_id: int, target_id: int) -> Dictionary:
	var res := engine.choose_swap_target(player_id, target_id)
	if not res.get("ok", false):
		return res
	last_event_text = "%s swapped hands with %s!" % [get_player_name(player_id), get_player_name(target_id)]
	_sync_lan_after_action({"type": "swap", "actor_id": player_id, "target_id": target_id})
	hand_swapped.emit(player_id, target_id)
	_arm_post_action_pause(player_id, true)
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_roulette_color(target_id: int, chosen_color: int) -> Dictionary:
	var res := engine.choose_roulette_color(target_id, chosen_color)
	if not res.get("ok", false):
		return res
	var rev: Array = res.get("revealed_cards", [])
	var kos: Array = res.get("ko_players", [])
	last_event_text = "%s picked %s on Roulette and drew %d%s" % [
		get_player_name(target_id),
		UnoCardData.color_name(chosen_color),
		rev.size(),
		(" — K.O.!" if kos.has(target_id) else ""),
	]
	if res.get("won", false):
		roulette_resolved.emit(target_id, chosen_color, rev)
		_emit_win_and_sync({}, kos)
		return res
	_sync_lan_after_action({"type": "roulette", "target_id": target_id, "color": chosen_color, "revealed": rev, "ko_players": kos})
	roulette_resolved.emit(target_id, chosen_color, rev)
	for kp in kos:
		mercy_knockout.emit(int(kp))
	_arm_post_action_pause(target_id, true)
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_draw_card(player_id: int) -> Dictionary:
	var res := engine.draw_card(player_id)
	if not res.get("ok", false):
		return res
	var pname := get_player_name(player_id)
	var playable := bool(res.get("playable", false))
	var kos: Array = res.get("ko_players", [])
	_stats["cards_drawn"] = int(_stats.get("cards_drawn", 0)) + 1
	if kos.has(player_id):
		last_event_text = "%s hit 25 cards — MERCY K.O.!" % pname
	elif playable:
		last_event_text = "%s drew a playable card" % pname
	else:
		last_event_text = "%s drew a card" % pname
	if res.get("won", false):
		_emit_win_and_sync({}, kos)
		return res
	var drawn_card: Dictionary = res.get("drawn_card", {})
	_sync_lan_after_action({
		"type": "draw",
		"player_id": player_id,
		"count": 1,
		"playable_offer": playable,
		"drawn_card_id": int(drawn_card.get("instance_id", -1)) if playable else -1,
		"ko_players": kos,
	})
	card_drawn.emit(player_id, 1, playable)
	for kp in kos:
		mercy_knockout.emit(int(kp))
	var pt := get_pace_timings()
	_arm_post_action_pause(player_id, false, float(pt["draw_flight"]))
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_keep_drawn(player_id: int) -> Dictionary:
	var res := engine.keep_drawn_card(player_id)
	if not res.get("ok", false):
		return res
	last_event_text = "%s kept drawn card" % get_player_name(player_id)
	_sync_lan_after_action({"type": "sync"})
	_arm_post_action_pause(player_id)
	_arm_post_action_pause(player_id, false, 0.25)
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_respond_wild4(player_id: int, do_challenge: bool) -> Dictionary:
	var res := engine.challenge_wild4(player_id) if do_challenge else engine.accept_wild4(player_id)
	if not res.get("ok", false):
		return res
	var p_name := get_player_name(player_id)
	var off_id := int(res.get("offender_id", 0))
	var off_name := get_player_name(off_id)
	var guilty := bool(res.get("guilty", false))
	var drawer := int(res.get("drawer_id", 0))
	var cnt := int(res.get("drawn_count", 4))
	var ckind := str(res.get("challenge_kind", "wild4"))
	var card_tag := "Wild +2" if ckind == "wild_draw_two" else ("Draw Color" if ckind == "wild_draw_color" else "+4")
	if do_challenge:
		_stats["wild4_challenges"] = int(_stats.get("wild4_challenges", 0)) + 1
		if guilty:
			last_event_text = "%s caught %s bluffing %s! %s draws %d" % [p_name, off_name, card_tag, off_name, cnt]
		else:
			last_event_text = "%s was legal! %s draws %d" % [off_name, p_name, cnt]
	else:
		last_event_text = "%s accepted %s and drew %d" % [p_name, card_tag, cnt]
	_sync_lan_after_action({
		"type": "wild4_resolved",
		"challenger_id": player_id if do_challenge else 0,
		"offender_id": off_id,
		"guilty": guilty,
		"drawer_id": drawer,
		"drawn": cnt,
	})
	wild4_resolved.emit(player_id if do_challenge else 0, off_id, guilty, drawer, cnt)
	var pt := get_pace_timings()
	var d_flight := float(pt["draw_flight"]) + float(mini(maxi(cnt, 1), 8) - 1) * float(pt["draw_stagger"])
	_arm_post_action_pause(player_id, do_challenge or cnt >= 4, d_flight)
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_declare_uno(player_id: int) -> Dictionary:
	var res := engine.declare_uno(player_id)
	if not res.get("ok", false):
		return res
	_stats["uno_calls"] = int(_stats.get("uno_calls", 0)) + 1
	last_event_text = "%s shouted UNO!" % get_player_name(player_id)
	_sync_lan_after_action({"type": "uno", "player_id": player_id})
	uno_shouted.emit(player_id)
	state_changed.emit()
	return res


func _execute_catch_uno(catcher_id: int, target_id: int) -> Dictionary:
	var res := engine.catch_uno(catcher_id, target_id)
	if not res.get("ok", false):
		return res
	_stats["uno_catches"] = int(_stats.get("uno_catches", 0)) + 1
	var pen := int(res.get("penalty_count", 2))
	last_event_text = "%s caught %s without UNO! +%d cards" % [
		get_player_name(catcher_id),
		get_player_name(target_id),
		pen,
	]
	_sync_lan_after_action({
		"type": "catch",
		"catcher_id": catcher_id,
		"target_id": target_id,
		"penalty": pen,
	})
	uno_caught.emit(catcher_id, target_id, pen)
	state_changed.emit()
	return res


func _execute_play_face_down(player_id: int, instance_id: int, claim_color: int, claim_value: int, call_uno_before: bool) -> Dictionary:
	if call_uno_before:
		var ures := engine.declare_uno(player_id)
		if ures.get("ok", false):
			_stats["uno_calls"] = int(_stats.get("uno_calls", 0)) + 1
			uno_shouted.emit(player_id)

	var res := engine.play_face_down(player_id, instance_id, claim_color, claim_value)
	if not res.get("ok", false):
		return res

	_stats["cards_played"] = int(_stats.get("cards_played", 0)) + 1
	var claim_txt := UnoCardData.card_display_name(claim_color, claim_value)
	var pname := get_player_name(player_id)
	var tgt_id := int(res.get("target_id", 0))
	var is_last := bool(res.get("last_card", false))
	last_event_text = "%s played face-down (%s%s)" % [
		pname,
		"FINAL CARD · " if is_last else "",
		claim_txt,
	]
	if bool(engine.uno_called.get(player_id, false)):
		last_event_text += " · UNO!"

	_sync_lan_after_action({
		"type": "liars_play",
		"bluffer_id": player_id,
		"target_id": tgt_id,
		"claim_color": claim_color,
		"claim_value": claim_value,
		"last_card": is_last,
	})
	liars_play_announced.emit(player_id, tgt_id, claim_color, claim_value, is_last)
	_arm_post_action_pause(player_id, false)
	state_changed.emit()
	_schedule_if_needed()
	return res


func _execute_resolve_liars_challenge(actor_id: int, do_challenge: bool) -> Dictionary:
	var res := engine.resolve_liars_challenge(actor_id, do_challenge)
	if not res.get("ok", false):
		return res

	if not do_challenge:
		var b_id := int(res.get("bluffer_id", 0))
		var cl: Dictionary = res.get("claim", {})
		var ctxt := UnoCardData.card_display_name(int(cl.get("color", 0)), int(cl.get("value", 0)))
		if res.get("won", false):
			last_event_text = "%s trusted %s (%s) — %s wins!" % [get_player_name(actor_id), get_player_name(b_id), ctxt, get_player_name(b_id)]
			_stats["winner_id"] = engine.winner_id
			_stats["round_points"] = engine.round_points
			_stats["score_breakdown"] = engine.score_breakdown.duplicate(true)
			_sync_lan_after_action({"type": "win", "winner_id": engine.winner_id, "ko_players": []})
			state_changed.emit()
			match_won.emit(engine.winner_id, _stats.duplicate(true))
			return res
		last_event_text = "%s trusted %s (%s)" % [get_player_name(actor_id), get_player_name(b_id), ctxt]
		_sync_lan_after_action({"type": "liars_trust", "truster_id": actor_id, "bluffer_id": b_id, "claim": cl})
		liars_trusted.emit(actor_id, b_id, cl)
		state_changed.emit()
		_schedule_if_needed()
		return res

	# Challenge reveal ("Call Liar!")
	_stats["liars_challenges"] = int(_stats.get("liars_challenges", 0)) + 1
	var bluffer_id := int(res.get("bluffer_id", 0))
	var lied := bool(res.get("lied", false))
	var was_lw := bool(res.get("was_liars_wild", false))
	var cl: Dictionary = res.get("claim", {})
	var rev: Dictionary = res.get("revealed_card", {})
	var drawer_id := int(res.get("drawer_id", 0))
	var cnt := int(res.get("drawn_count", 2))
	var bname := get_player_name(bluffer_id)
	var cname := get_player_name(actor_id)
	var rev_name := UnoCardData.card_display_name(int(rev.get("color", 0)), int(rev.get("value", 0)))

	if lied:
		last_event_text = "CAUGHT LYING! %s hid %s (+%d cards)" % [bname, rev_name, cnt]
	elif was_lw:
		last_event_text = "LIAR'S WILD TRAP! %s draws +%d" % [cname, cnt]
	else:
		last_event_text = "TRUTHFUL! %s hid %s · %s draws +%d" % [bname, rev_name, cname, cnt]

	_reveal_pause_pending = not bool(res.get("won", false))
	if bool(res.get("won", false)):
		_stats["winner_id"] = engine.winner_id
		_stats["round_points"] = engine.round_points
		_stats["score_breakdown"] = engine.score_breakdown.duplicate(true)

	_sync_lan_after_action({
		"type": "liars_reveal",
		"challenger_id": actor_id,
		"bluffer_id": bluffer_id,
		"lied": lied,
		"was_liars_wild": was_lw,
		"claim": cl,
		"revealed_card": rev,
		"drawer_id": drawer_id,
		"drawn_count": cnt,
	})
	liars_challenge_resolved.emit(actor_id, bluffer_id, lied, was_lw, cl, rev, drawer_id, cnt)
	state_changed.emit()
	if bool(res.get("won", false)):
		match_won.emit(engine.winner_id, _stats.duplicate(true))
	else:
		_schedule_if_needed()
	return res


func _emit_win_and_sync(card: Dictionary, kos: Array) -> void:
	_stats["winner_id"] = engine.winner_id
	_stats["round_points"] = engine.round_points
	_stats["score_breakdown"] = engine.score_breakdown.duplicate(true)
	_sync_lan_after_action({"type": "win", "winner_id": engine.winner_id, "ko_players": kos})
	if not card.is_empty():
		card_played.emit(engine.winner_id, card, engine.active_color, 0, 0)
	for kp in kos:
		mercy_knockout.emit(int(kp))
	state_changed.emit()
	match_won.emit(engine.winner_id, _stats.duplicate(true))


func _arm_post_action_pause(actor_id: int, is_major: bool = false, extra_flight_sec: float = -1.0) -> void:
	_thinking_seat_id = 0
	if not is_host_authority or engine.winner_id != 0:
		_post_action_pause_active = false
		_post_action_actor_id = 0
		return
	var next_pid := engine.get_current_player_id()
	# Do not block same-actor bot sub-decisions (e.g. picking Wild color) or human immediate modals
	if (actor_id == next_pid and is_bot(actor_id) and engine.pending_phase != UnoEngine.PendingPhase.NONE) or ((not is_bot(next_pid)) and engine.pending_phase != UnoEngine.PendingPhase.NONE):
		_post_action_pause_active = false
		_post_action_actor_id = 0
		return
	var pt := get_pace_timings()
	var flight_s := extra_flight_sec if extra_flight_sec >= 0.0 else float(pt["play_flight"])
	var base_hold := float(pt["post_action_hold"]) if is_bot(actor_id) else (float(pt["post_action_hold"]) * 0.65)
	var total_pause := flight_s + base_hold + (float(pt["major_event_extra"]) if is_major else 0.0)
	_post_action_actor_id = actor_id
	_post_action_pause_active = true
	if _readability_timer != null:
		_readability_timer.start(total_pause)


func _on_readability_timer_timeout() -> void:
	_post_action_pause_active = false
	_post_action_actor_id = 0
	state_changed.emit()
	_schedule_if_needed()


func is_seat_thinking(pid: int) -> bool:
	return _thinking_seat_id == pid and not _post_action_pause_active and engine.winner_id == 0


func is_post_action_holding() -> bool:
	return _post_action_pause_active and engine.winner_id == 0


func get_display_active_seat_id() -> int:
	if _post_action_pause_active and _post_action_actor_id != 0 and engine.winner_id == 0:
		return _post_action_actor_id
	var pub := get_public_state()
	return int(pub.get("current_player_id", 0))


func _schedule_if_needed() -> void:
	if not is_host_authority or engine.winner_id != 0:
		return
	if _post_action_pause_active:
		return
	var cur := engine.get_current_player_id()
	var pt := get_pace_timings()
	if is_bot(cur):
		var quick := engine.pending_phase in [
			UnoEngine.PendingPhase.AWAITING_DRAWN_DECISION,
			UnoEngine.PendingPhase.AWAITING_COLOR_CHOICE,
			UnoEngine.PendingPhase.AWAITING_SWAP_TARGET,
			UnoEngine.PendingPhase.AWAITING_ROULETTE_COLOR,
		]
		var wait := float(pt["liars_reveal_pause"]) if _reveal_pause_pending else (float(pt["liars_reaction"]) if engine.pending_phase == UnoEngine.PendingPhase.AWAITING_LIARS_CHALLENGE else (float(pt["quick_think"]) if quick else float(pt["pre_action_think"])))
		_reveal_pause_pending = false
		_thinking_seat_id = cur
		_turn_timer.start(wait)
		state_changed.emit()
	else:
		_thinking_seat_id = 0
	for pid in engine.get_active_players():
		if bool(engine.uno_vulnerable.get(pid, false)) and _catch_timer.is_stopped():
			_catch_timer.start(float(pt["catch_check"]))
			break


func _on_turn_timer_timeout() -> void:
	if not is_host_authority or engine.winner_id != 0:
		return
	var cur := engine.get_current_player_id()
	if not is_bot(cur):
		return
	var obs := engine.get_bot_observation(cur)
	var decision := UnoBotAI.choose_turn_action(obs, _rng)
	match str(decision.get("action", "none")):
		"choose_color":
			_execute_choose_wild_color(cur, int(decision.get("color", 0)))
		"respond_wild4":
			_execute_respond_wild4(cur, bool(decision.get("challenge", false)))
		"respond_liars":
			_execute_resolve_liars_challenge(cur, bool(decision.get("challenge", false)))
		"play_face_down":
			_execute_play_face_down(
				cur,
				int(decision.get("instance_id", -1)),
				int(decision.get("claim_color", 0)),
				int(decision.get("claim_value", 0)),
				bool(decision.get("call_uno", false))
			)
		"swap_target":
			_execute_swap_hand(cur, int(decision.get("target_id", 0)))
		"roulette_color":
			_execute_roulette_color(cur, int(decision.get("color", 0)))
		"accept_penalty":
			_execute_accept_penalty(cur)
		"play":
			_execute_play_card(
				cur,
				int(decision.get("instance_id", -1)),
				int(decision.get("color", -1)),
				bool(decision.get("call_uno", false)),
				int(decision.get("swap_target", 0))
			)
		"keep_drawn":
			_execute_keep_drawn(cur)
		"draw":
			_execute_draw_card(cur)


func _on_catch_timer_timeout() -> void:
	if not is_host_authority or engine.winner_id != 0:
		return
	for pid in engine.get_active_players():
		if not is_bot(pid):
			continue
		var obs := engine.get_bot_observation(pid)
		var target := UnoBotAI.pick_catchable_target(obs, _rng)
		if target != 0:
			_execute_catch_uno(pid, target)
			return


func _on_peer_disconnected_in_match(peer_id: int, _info: Dictionary) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	if player_profiles.has(peer_id):
		var prof: Dictionary = player_profiles[peer_id]
		prof["is_bot"] = true
		prof["name"] = "%s (Bot)" % str(prof.get("name", "Player"))
		last_event_text = "%s left — bot took over" % str(prof["name"])
		_sync_lan_after_action({"type": "sync"})
		state_changed.emit()
		_schedule_if_needed()


func _format_opening_event(res: Dictionary) -> void:
	var card: Dictionary = res.get("opening_card", {})
	var cname := UnoCardData.card_display_name(int(card.get("color", 0)), int(card.get("value", 0)))
	var cur := get_player_name(int(res.get("current_player_id", 1)))
	var is_me := (cur == "You")
	var tag := "No Mercy · " if ruleset.preset == UnoRuleset.Preset.NO_MERCY else ("UNO Flip · " if ruleset.preset == UnoRuleset.Preset.FLIP else ("Liar's UNO · " if ruleset.preset == UnoRuleset.Preset.LIARS else ""))
	match str(res.get("opening_effect", "none")):
		"wild_pick":
			last_event_text = "%sOpening Wild — %s color" % [tag, "You pick" if is_me else ("%s picks" % cur)]
		"skip":
			last_event_text = "%sOpening %s! %s" % [tag, cname, "Your turn" if is_me else ("%s starts" % cur)]
		"reverse":
			last_event_text = "%sOpening %s! Direction flipped" % [tag, cname]
		"draw_two":
			last_event_text = "%sOpening +2! %s" % [tag, "Your turn" if is_me else ("%s starts" % cur)]
		"draw_one":
			last_event_text = "%sOpening +1! %s" % [tag, "Your turn" if is_me else ("%s starts" % cur)]
		"flip":
			last_event_text = "%sOpening FLIP → DARK SIDE (%s)!" % [tag, cname]
		_:
			last_event_text = "%sTop: %s — %s" % [tag, cname, "Your lead" if is_me else ("%s leads" % cur)]


func get_public_state() -> Dictionary:
	if is_lan_mode and not is_host_authority:
		return _cached_public_state.duplicate(true)
	return engine.get_public_state()


func get_local_hand() -> Array[Dictionary]:
	if is_lan_mode and not is_host_authority:
		var out: Array[Dictionary] = []
		for c in _cached_private_hand:
			out.append(c.duplicate())
		return out
	return engine.get_player_hand(local_player_id)


func get_playable_local_ids() -> Array[int]:
	if not is_lan_mode or is_host_authority:
		return engine.get_playable_card_ids(local_player_id)
	var pub := get_public_state()
	var elim: Array = pub.get("eliminated_players", [])
	if int(pub.get("winner_id", 0)) != 0 or elim.has(local_player_id) or int(pub.get("current_player_id", 0)) != local_player_id:
		return []
	var phase := int(pub.get("pending_phase", 0))
	if phase in [UnoEngine.PendingPhase.AWAITING_COLOR_CHOICE, UnoEngine.PendingPhase.AWAITING_WILD4_RESPONSE, UnoEngine.PendingPhase.AWAITING_SWAP_TARGET, UnoEngine.PendingPhase.AWAITING_ROULETTE_COLOR, UnoEngine.PendingPhase.AWAITING_LIARS_CHALLENGE]:
		return []
	if phase == UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE:
		var min_v := int(pub.get("min_stack_value", 2))
		var s_ids: Array[int] = []
		for c in get_local_hand():
			var pen := UnoCardData.draw_penalty_amount(int(c.get("value", 0)))
			if pen >= min_v:
				s_ids.append(int(c.get("instance_id", -1)))
		return s_ids
	if phase == UnoEngine.PendingPhase.AWAITING_DRAWN_DECISION:
		if _cached_drawn_playable_id >= 0:
			return [_cached_drawn_playable_id]
		return []
	var top: Dictionary = pub.get("top_discard", {})
	var act_col := int(pub.get("active_color", 0))
	var ids: Array[int] = []
	for c in get_local_hand():
		var col := int(c.get("color", -1))
		var val := int(c.get("value", -1))
		if col == act_col or val == int(top.get("value", -99)) or col == UnoCardData.CardColor.WILD or UnoCardData.is_wild_value(val):
			ids.append(int(c.get("instance_id", -1)))
	return ids


func is_local_turn() -> bool:
	var pub := get_public_state()
	var elim: Array = pub.get("eliminated_players", [])
	return int(pub.get("winner_id", 0)) == 0 and not elim.has(local_player_id) and int(pub.get("current_player_id", 0)) == local_player_id


func is_bot(player_id: int) -> bool:
	return bool((player_profiles.get(player_id, {}) as Dictionary).get("is_bot", false))


func get_player_name(player_id: int) -> String:
	if player_id == local_player_id and not is_bot(player_id):
		return "You"
	return str((player_profiles.get(player_id, {}) as Dictionary).get("name", "Player"))


func get_match_stats() -> Dictionary:
	return _stats.duplicate(true)


func _reset_stats() -> void:
	_stats = {
		"cards_played": 0,
		"cards_drawn": 0,
		"uno_calls": 0,
		"uno_catches": 0,
		"wild4_challenges": 0,
		"liars_challenges": 0,
		"winner_id": 0,
		"round_points": 0,
		"score_breakdown": {},
	}


func _stop_timers() -> void:
	if _turn_timer != null:
		_turn_timer.stop()
	if _catch_timer != null:
		_catch_timer.stop()
	if _readability_timer != null:
		_readability_timer.stop()
	_post_action_pause_active = false
	_post_action_actor_id = 0
	_thinking_seat_id = 0


func _sync_lan_after_action(ev_payload: Dictionary) -> void:
	if not is_lan_mode or not is_host_authority:
		return
	_broadcast_all_hands()
	_broadcast_public_state(ev_payload)


func _broadcast_all_hands() -> void:
	if multiplayer == null or not multiplayer.has_multiplayer_peer():
		return
	for pid in engine.player_order:
		if pid > 1 and not is_bot(pid):
			rpc_id(pid, "client_receive_private_hand", engine.get_player_hand(pid))


func _broadcast_public_state(ev_payload: Dictionary) -> void:
	if multiplayer == null or not multiplayer.has_multiplayer_peer():
		return
	var payload := ev_payload.duplicate(true)
	payload["last_event_text"] = last_event_text
	payload["player_profiles"] = player_profiles.duplicate(true)
	payload["stats"] = _stats.duplicate(true)
	rpc("client_receive_public_state", engine.get_public_state(), payload)
