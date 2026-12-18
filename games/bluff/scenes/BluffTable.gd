extends Control
## Playable Offline vs Bots Bluff Table UI powered by BluffMatchController,
## procedural CardView widgets, BluffSfx audio, and live ThemeManager presets.

const CardViewScript := preload("res://games/bluff/ui/CardView.gd")
const BluffSfxScript := preload("res://games/bluff/audio/BluffSfx.gd")
const BluffControllerScript := preload("res://games/bluff/BluffMatchController.gd")
const BluffConfigScript := preload("res://games/bluff/core/BluffConfig.gd")

enum SortMode { RANK, SUIT }

@onready var _bg_rect: ColorRect = $Background
@onready var _top_bar_panel: PanelContainer = $SafeMargin/RootVBox/TopBarPanel
@onready var _match_info_label: Label = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/MatchInfoLabel
@onready var _theme_btn: Button = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/ThemeButton
@onready var _mute_btn: Button = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/MuteButton
@onready var _hub_btn: Button = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/HubButton

@onready var _opponent_strip: HBoxContainer = $SafeMargin/RootVBox/OpponentStripHBox
@onready var _center_panel: PanelContainer = $SafeMargin/RootVBox/CenterTablePanel
@onready var _pile_stack_ctrl: Control = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/PileSection/PileStackControl
@onready var _rank_pill_panel: PanelContainer = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/PileSection/PileCountersVBox/RankPillPanel
@onready var _declared_rank_label: Label = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/PileSection/PileCountersVBox/RankPillPanel/RankPillMargin/DeclaredRankLabel
@onready var _pile_count_label: Label = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/PileSection/PileCountersVBox/PileCountsRow/PileCountLabel
@onready var _discard_count_label: Label = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/PileSection/PileCountersVBox/PileCountsRow/DiscardCountLabel
@onready var _event_label: Label = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/PileSection/PileCountersVBox/EventLabel

@onready var _reveal_strip_panel: PanelContainer = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/RevealStripPanel
@onready var _reveal_banner_label: Label = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/RevealStripPanel/RevealMargin/RevealVBox/RevealBannerLabel
@onready var _reveal_cards_hbox: HBoxContainer = $SafeMargin/RootVBox/CenterTablePanel/CenterMargin/CenterHBox/RevealStripPanel/RevealMargin/RevealVBox/RevealCardsHBox

@onready var _rank_picker_panel: PanelContainer = $SafeMargin/RootVBox/RankPickerPanel
@onready var _rank_picker_hbox: HBoxContainer = $SafeMargin/RootVBox/RankPickerPanel/RankPickerMargin/RankPickerHBox

@onready var _hand_tray_panel: PanelContainer = $SafeMargin/RootVBox/BottomHBox/HandTrayPanel
@onready var _hand_count_label: Label = $SafeMargin/RootVBox/BottomHBox/HandTrayPanel/HandTrayMargin/HandTrayVBox/HandHeaderHBox/HandCountLabel
@onready var _clear_sel_btn: Button = $SafeMargin/RootVBox/BottomHBox/HandTrayPanel/HandTrayMargin/HandTrayVBox/HandHeaderHBox/ClearSelectionButton
@onready var _sort_btn: Button = $SafeMargin/RootVBox/BottomHBox/HandTrayPanel/HandTrayMargin/HandTrayVBox/HandHeaderHBox/SortButton
@onready var _hand_hbox: HBoxContainer = $SafeMargin/RootVBox/BottomHBox/HandTrayPanel/HandTrayMargin/HandTrayVBox/HandScroll/HandHBox

@onready var _action_bar_panel: PanelContainer = $SafeMargin/RootVBox/BottomHBox/ActionBarPanel
@onready var _play_btn: Button = $SafeMargin/RootVBox/BottomHBox/ActionBarPanel/ActionMargin/ActionVBox/PlayButton
@onready var _pass_btn: Button = $SafeMargin/RootVBox/BottomHBox/ActionBarPanel/ActionMargin/ActionVBox/PassButton
@onready var _call_bluff_btn: Button = $SafeMargin/RootVBox/BottomHBox/ActionBarPanel/ActionMargin/ActionVBox/CallBluffButton

@onready var _match_over_overlay: ColorRect = $MatchOverOverlay
@onready var _modal_panel: PanelContainer = $MatchOverOverlay/Center/ModalPanel
@onready var _winner_label: Label = $MatchOverOverlay/Center/ModalPanel/ModalMargin/ModalVBox/WinnerLabel
@onready var _stats_label: Label = $MatchOverOverlay/Center/ModalPanel/ModalMargin/ModalVBox/StatsLabel
@onready var _rematch_btn: Button = $MatchOverOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ButtonsRow/RematchButton
@onready var _back_to_hub_btn: Button = $MatchOverOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ButtonsRow/BackToHubButton

var _controller: BluffMatchController
var _sfx: BluffSfx
var _active_config: BluffConfig
var _player_count: int = 4
var _sort_mode: SortMode = SortMode.RANK
var _selected_ids: Array[int] = []
var _hand_cards: Array = []
var _opponent_badges: Dictionary = {}
var _rank_buttons: Array[Button] = []


func _ready() -> void:
	_sfx = BluffSfxScript.new()
	add_child(_sfx)

	_controller = BluffControllerScript.new()
	_controller.name = "BluffMatchController"
	add_child(_controller)

	_build_rank_picker()
	_connect_signals()
	_load_handoff_config()
	_start_new_match()
	_apply_theme()


func _process(_delta: float) -> void:
	if _controller == null:
		return
	var time_left := _controller.get_pending_win_time_left()
	if time_left > 0.0:
		var pub := _controller.get_public_state()
		var pwin := int(pub.get("pending_winner_id", -1))
		if pwin != -1:
			_event_label.text = "%s played final card! Tap CALL BLUFF or PASS (%.1fs)" % [
				_controller.get_player_name(pwin),
				time_left,
			]


func _load_handoff_config() -> void:
	var cfg_dict: Dictionary = NetworkManager.pending_match_config
	var preset := int(cfg_dict.get("rule_preset", BluffConfigScript.RulePreset.INDIAN_FREE_RANK))
	var decks := clampi(int(cfg_dict.get("deck_count", 1)), 1, 4)
	_player_count = clampi(int(cfg_dict.get("player_count", maxi(2, NetworkManager.players.size()))), 2, 4)

	match preset:
		BluffConfigScript.RulePreset.SEQUENTIAL_A_TO_K:
			_active_config = BluffConfigScript.create_sequential_a_to_k(decks)
		BluffConfigScript.RulePreset.CUSTOM:
			_active_config = BluffConfigScript.create_custom(decks)
		_:
			_active_config = BluffConfigScript.create_indian_free_rank(decks)


func _start_new_match() -> void:
	_selected_ids.clear()
	_rank_picker_panel.visible = false
	_match_over_overlay.visible = false
	_reveal_strip_panel.visible = false
	if NetworkManager.session_mode == NetworkManager.SessionMode.LAN:
		_controller.start_lan_match(NetworkManager.pending_match_config)
		if _controller.config != null:
			_active_config = _controller.config
		_hub_btn.text = "Leave"
	else:
		_controller.start_offline_match(_active_config, _player_count)
		_hub_btn.text = "Hub"
	_rebuild_opponent_strip()
	_refresh_all()


func _connect_signals() -> void:
	ThemeManager.theme_changed.connect(_apply_theme)

	_theme_btn.pressed.connect(_cycle_table_theme)
	_mute_btn.pressed.connect(_toggle_mute)
	_hub_btn.pressed.connect(_go_to_hub)
	_back_to_hub_btn.pressed.connect(_go_to_hub)
	_rematch_btn.pressed.connect(_on_rematch_or_lobby_pressed)

	_sort_btn.pressed.connect(_toggle_sort_mode)
	_clear_sel_btn.pressed.connect(func() -> void:
		_selected_ids.clear()
		_rank_picker_panel.visible = false
		_refresh_hand()
		_refresh_action_bar()
	)

	_play_btn.pressed.connect(_on_play_pressed)
	_pass_btn.pressed.connect(_on_pass_pressed)
	_call_bluff_btn.pressed.connect(_on_call_bluff_pressed)

	_controller.state_changed.connect(_refresh_all)
	_controller.play_announced.connect(_on_play_announced)
	_controller.player_passed.connect(func(_pid: int) -> void:
		_sfx.play_sfx("pass")
	)
	_controller.bluff_resolved.connect(_on_bluff_resolved)
	_controller.pile_cleared.connect(func() -> void:
		_sfx.play_sfx("pass")
	)
	_controller.match_won.connect(_on_match_won)


func _build_rank_picker() -> void:
	for child in _rank_picker_hbox.get_children():
		child.queue_free()
	_rank_buttons.clear()

	var prompt_lbl := Label.new()
	prompt_lbl.text = "Declare:"
	prompt_lbl.add_theme_font_size_override("font_size", 14)
	_rank_picker_hbox.add_child(prompt_lbl)

	for rank_val in range(1, 14):
		var r := rank_val
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(54, 46)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = CardData.rank_name(r)
		btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(func() -> void:
			_commit_human_play(r)
		)
		_rank_picker_hbox.add_child(btn)
		_rank_buttons.append(btn)

	var cancel_btn := Button.new()
	cancel_btn.custom_minimum_size = Vector2(54, 46)
	cancel_btn.text = "✕"
	cancel_btn.add_theme_font_size_override("font_size", 16)
	cancel_btn.pressed.connect(func() -> void:
		_rank_picker_panel.visible = false
	)
	_rank_picker_hbox.add_child(cancel_btn)
	_rank_buttons.append(cancel_btn)


func _rebuild_opponent_strip() -> void:
	for child in _opponent_strip.get_children():
		child.queue_free()
	_opponent_badges.clear()

	var pub := _controller.get_public_state()
	var order: Array = pub.get("player_order", [])
	for pid_var in order:
		var pid := int(pid_var)
		if pid == _controller.human_player_id:
			continue
		var info := _controller.get_player_info(pid)
		var badge := PanelContainer.new()
		badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		badge.custom_minimum_size = Vector2(210, 66)

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 12)
		margin.add_theme_constant_override("margin_top", 8)
		margin.add_theme_constant_override("margin_right", 12)
		margin.add_theme_constant_override("margin_bottom", 8)
		badge.add_child(margin)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		margin.add_child(row)

		var left_box := VBoxContainer.new()
		left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_box.add_theme_constant_override("separation", 2)
		row.add_child(left_box)

		var name_lbl := Label.new()
		name_lbl.text = "%s (%s)" % [str(info.get("name", "Bot")), str(info.get("personality_label", "Bot"))]
		name_lbl.add_theme_font_size_override("font_size", 15)
		left_box.add_child(name_lbl)

		var status_lbl := Label.new()
		status_lbl.text = "Waiting"
		status_lbl.add_theme_font_size_override("font_size", 13)
		left_box.add_child(status_lbl)

		var count_lbl := Label.new()
		count_lbl.text = "13"
		count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_lbl.add_theme_font_size_override("font_size", 22)
		row.add_child(count_lbl)

		_opponent_strip.add_child(badge)
		_opponent_badges[pid] = {
			"panel": badge,
			"name_label": name_lbl,
			"status_label": status_lbl,
			"count_label": count_lbl,
		}


func _refresh_all() -> void:
	if _controller == null:
		return
	var pub := _controller.get_public_state()
	var decks := _active_config.sanitized_deck_count()
	_match_info_label.text = "Bluff  •  %s  •  %d %s" % [
		BluffConfigScript.preset_label(_active_config.rule_preset),
		decks,
		"Deck" if decks == 1 else "Decks",
	]

	_refresh_opponents(pub)
	_refresh_center_zone(pub)
	_refresh_hand()
	_refresh_action_bar()
	_apply_theme()


func _refresh_opponents(pub: Dictionary) -> void:
	var order: Array = pub.get("player_order", [])
	var expected_opponents := maxi(0, order.size() - (1 if order.has(_controller.local_player_id) else 0))
	if _opponent_badges.size() != expected_opponents:
		_rebuild_opponent_strip()

	var current_pid := int(pub.get("current_player_id", -1))
	var hand_counts: Dictionary = pub.get("hand_counts", {})
	var tt := ThemeManager.get_table_theme()

	for pid_var in _opponent_badges.keys():
		var pid := int(pid_var)
		var entry: Dictionary = _opponent_badges[pid]
		var panel: PanelContainer = entry["panel"]
		var name_lbl: Label = entry["name_label"]
		var status_lbl: Label = entry["status_label"]
		var count_lbl: Label = entry["count_label"]

		var info := _controller.get_player_info(pid)
		name_lbl.text = "%s (%s)" % [str(info.get("name", "Player")), str(info.get("personality_label", "Bot"))]
		var cards_left := int(hand_counts.get(pid, 0))
		count_lbl.text = "%d" % cards_left
		status_lbl.text = _controller.get_player_status(pid)

		var is_active: bool = (pid == current_pid and not _controller.is_bluff_reveal_active() and not bool(pub.get("is_finished", false)))
		panel.add_theme_stylebox_override(
			"panel",
			_make_box(
				tt["bg_surface"] if is_active else tt["bg_elevated"],
				tt["accent"] if is_active else tt["border"],
				12,
				3 if is_active else 1
			)
		)
		name_lbl.add_theme_color_override("font_color", tt["accent"] if is_active else tt["text_primary"])
		status_lbl.add_theme_color_override("font_color", tt["text_muted"])
		count_lbl.add_theme_color_override("font_color", tt["text_primary"])


func _refresh_center_zone(pub: Dictionary) -> void:
	var pile_count := int(pub.get("center_pile_count", 0))
	var discard_count := int(pub.get("discard_pile_count", 0))
	_pile_count_label.text = "Pile: %d" % pile_count
	_discard_count_label.text = "Discard: %d" % discard_count

	if _active_config.uses_sequential_ranks():
		var next_r := int(pub.get("sequential_next_rank", 1))
		_declared_rank_label.text = "NEXT: %s" % CardData.rank_name(next_r)
	else:
		var curr_r := int(pub.get("current_declared_rank", 0))
		_declared_rank_label.text = "FREE LEAD" if curr_r == 0 else "RANK: %s" % CardData.rank_name(curr_r)

	if _controller.get_pending_win_time_left() <= 0.0:
		_event_label.text = _controller.last_event_text

	_rebuild_pile_stack(pile_count)

	if not _controller.is_bluff_reveal_active():
		_reveal_strip_panel.visible = false


func _rebuild_pile_stack(pile_count: int) -> void:
	for child in _pile_stack_ctrl.get_children():
		child.queue_free()

	var layers := clampi(pile_count, 0, 3)
	if layers == 0:
		var empty_slot := PanelContainer.new()
		empty_slot.position = Vector2(10, 6)
		empty_slot.custom_minimum_size = Vector2(72, 102)
		var tt := ThemeManager.get_table_theme()
		empty_slot.add_theme_stylebox_override("panel", _make_box(tt["bg_primary"] * Color(1, 1, 1, 0.35), tt["border"], 10, 1))
		var lbl := Label.new()
		lbl.text = "EMPTY"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", tt["text_muted"])
		empty_slot.add_child(lbl)
		_pile_stack_ctrl.add_child(empty_slot)
		return

	for i in range(layers):
		var back := CardViewScript.new()
		back.setup(-1, 1, 0, false, false, Vector2(72, 102))
		back.position = Vector2(float(i) * 6.0 + 4.0, float(layers - 1 - i) * 3.0 + 4.0)
		_pile_stack_ctrl.add_child(back)


func _refresh_hand() -> void:
	var hand := _controller.get_human_hand()
	if _sort_mode == SortMode.SUIT:
		hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["suit"]) != int(b["suit"]):
				return int(a["suit"]) < int(b["suit"])
			if int(a["rank"]) != int(b["rank"]):
				return int(a["rank"]) < int(b["rank"])
			return int(a["instance_id"]) < int(b["instance_id"])
		)

	# Drop selected IDs that are no longer in hand.
	var owned_set: Dictionary = {}
	for c in hand:
		owned_set[int(c["instance_id"])] = true
	var cleaned_sel: Array[int] = []
	for cid in _selected_ids:
		if owned_set.has(cid):
			cleaned_sel.append(cid)
	_selected_ids = cleaned_sel

	for child in _hand_hbox.get_children():
		child.queue_free()
	_hand_cards.clear()

	# Responsive card spacing for 52..208 card multi-deck matches.
	var count := hand.size()
	var sep := 6
	if count >= 45:
		sep = -40
	elif count >= 25:
		sep = -28
	elif count >= 13:
		sep = -14
	_hand_hbox.add_theme_constant_override("separation", sep)

	for c in hand:
		var cid := int(c["instance_id"])
		var cv := CardViewScript.new()
		cv.setup(cid, int(c["rank"]), int(c["suit"]), true, true, Vector2(82, 118))
		cv.set_selected(_selected_ids.has(cid), false)
		cv.card_pressed.connect(_on_card_toggled)
		_hand_hbox.add_child(cv)
		_hand_cards.append(cv)

	var turn_tag := "  •  YOUR TURN" if _controller.is_human_turn() else ""
	_hand_count_label.text = "Your Hand (%d)%s" % [count, turn_tag]
	_clear_sel_btn.visible = not _selected_ids.is_empty()
	_sort_btn.text = "Sort: Rank" if _sort_mode == SortMode.RANK else "Sort: Suit"

	if _selected_ids.is_empty() or not _controller.is_human_turn():
		_rank_picker_panel.visible = false


func _refresh_action_bar() -> void:
	var human_id := _controller.human_player_id
	var pub := _controller.get_public_state()
	var pending_win := int(pub.get("pending_winner_id", -1)) != -1
	var can_play := _controller.is_human_turn() and not pending_win and not _selected_ids.is_empty()

	_play_btn.text = "PLAY (%d)" % _selected_ids.size()
	_play_btn.disabled = not can_play
	_pass_btn.disabled = not _controller.can_player_pass(human_id)
	_call_bluff_btn.disabled = not _controller.can_player_call_bluff(human_id)


func _on_card_toggled(instance_id: int) -> void:
	if _controller.is_bluff_reveal_active():
		return
	var max_cards := _active_config.sanitized_max_cards_per_turn()
	var idx := _selected_ids.find(instance_id)
	if idx != -1:
		_selected_ids.remove_at(idx)
	else:
		if _selected_ids.size() >= max_cards:
			_event_label.text = "Max %d cards per turn — tap a selected card to swap." % max_cards
			return
		_selected_ids.append(instance_id)

	_sfx.play_sfx("select")
	for cv in _hand_cards:
		if cv.instance_id == instance_id:
			cv.set_selected(_selected_ids.has(instance_id), true)
			break

	_clear_sel_btn.visible = not _selected_ids.is_empty()
	if _selected_ids.is_empty():
		_rank_picker_panel.visible = false
	_refresh_action_bar()


func _on_play_pressed() -> void:
	if not _controller.is_human_turn() or _selected_ids.is_empty():
		return
	if _controller.is_free_rank_lead():
		_rank_picker_panel.visible = not _rank_picker_panel.visible
		return

	var pub := _controller.get_public_state()
	var target_rank := int(pub.get("sequential_next_rank", 1)) if _active_config.uses_sequential_ranks() else int(pub.get("current_declared_rank", 1))
	_commit_human_play(target_rank)


func _commit_human_play(declared_rank: int) -> void:
	_rank_picker_panel.visible = false
	var ids_copy: Array[int] = _selected_ids.duplicate()
	var res := _controller.request_play(_controller.human_player_id, ids_copy, declared_rank)
	if res.get("ok", false):
		_selected_ids.clear()
	else:
		_event_label.text = str(res.get("error", "Invalid play"))
	_refresh_all()


func _on_pass_pressed() -> void:
	_rank_picker_panel.visible = false
	var res := _controller.request_pass(_controller.human_player_id)
	if not res.get("ok", false):
		_event_label.text = str(res.get("error", "Cannot pass"))


func _on_call_bluff_pressed() -> void:
	_rank_picker_panel.visible = false
	_controller.request_call_bluff(_controller.human_player_id)


func _on_play_announced(player_id: int, _count: int, _declared_rank: int) -> void:
	_sfx.play_sfx("play")
	_animate_slide_card_to_pile(player_id == _controller.human_player_id)


func _animate_slide_card_to_pile(from_bottom: bool) -> void:
	var flyer := CardViewScript.new()
	flyer.setup(-1, 1, 0, false, false, Vector2(64, 92))
	flyer.modulate = Color(1.0, 1.0, 1.0, 0.95)
	_pile_stack_ctrl.add_child(flyer)
	flyer.position = Vector2(14.0, 72.0 if from_bottom else -68.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(flyer, "position", Vector2(12.0, 6.0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(flyer, "modulate:a", 0.0, 0.24)
	tw.chain().tween_callback(flyer.queue_free)


func _on_bluff_resolved(res: Dictionary) -> void:
	_sfx.play_sfx("bluff")
	_reveal_strip_panel.visible = true

	var was_bluff := bool(res.get("was_bluff", false))
	var loser_name := _controller.get_player_name(int(res.get("loser_id", -1)))
	var picked := int(res.get("pile_picked_up_count", 0))
	if was_bluff:
		_reveal_banner_label.text = "CAUGHT LYING! %s takes %d cards" % [loser_name, picked]
	else:
		_reveal_banner_label.text = "TRUTH! CALLER TAKES PILE (%s takes %d)" % [loser_name, picked]

	for child in _reveal_cards_hbox.get_children():
		child.queue_free()
	var revealed: Array = res.get("revealed_cards", [])
	for c in revealed:
		var cv := CardViewScript.new()
		cv.setup(int(c["instance_id"]), int(c["rank"]), int(c["suit"]), true, false, Vector2(64, 92))
		_reveal_cards_hbox.add_child(cv)


func _on_match_won(winner_id: int, stats: Dictionary) -> void:
	_sfx.play_sfx("win")
	_reveal_strip_panel.visible = false
	_rank_picker_panel.visible = false
	_match_over_overlay.visible = true

	var winner_name := _controller.get_player_name(winner_id)
	_winner_label.text = "You Win!" if winner_id == _controller.human_player_id else "%s Wins!" % winner_name
	_stats_label.text = "Bluffs Caught: %d   •   Successful Bluffs: %d\nFalse Bluff Calls: %d   •   Turns Played: %d" % [
		int(stats.get("bluffs_caught", 0)),
		int(stats.get("successful_bluffs", 0)),
		int(stats.get("false_bluff_calls", 0)),
		int(stats.get("turns_played", 0)),
	]

	if NetworkManager.session_mode == NetworkManager.SessionMode.LAN:
		_rematch_btn.text = "Return to Lobby" if NetworkManager.is_host else "Host Controls Lobby"
		_rematch_btn.disabled = not NetworkManager.is_host
		_back_to_hub_btn.text = "Leave Room"
	else:
		_rematch_btn.text = "Rematch"
		_rematch_btn.disabled = false
		_back_to_hub_btn.text = "Back to Hub"


func _on_rematch_or_lobby_pressed() -> void:
	if NetworkManager.session_mode == NetworkManager.SessionMode.LAN:
		if NetworkManager.is_host:
			NetworkManager.return_to_lobby()
	else:
		_start_new_match()


func _toggle_sort_mode() -> void:
	_sort_mode = SortMode.SUIT if _sort_mode == SortMode.RANK else SortMode.RANK
	_refresh_hand()


func _cycle_table_theme() -> void:
	var themes := ThemeManager.get_table_themes()
	if themes.is_empty():
		return
	var curr_idx := 0
	for i in range(themes.size()):
		if themes[i]["id"] == ThemeManager.current_table_theme_id:
			curr_idx = i
			break
	var next_theme: Dictionary = themes[(curr_idx + 1) % themes.size()]
	ThemeManager.set_table_theme(str(next_theme["id"]))


func _toggle_mute() -> void:
	var next_muted := not _sfx.muted
	_sfx.set_muted(next_muted)
	_mute_btn.text = "SFX: Off" if next_muted else "SFX: On"


func _go_to_hub() -> void:
	if NetworkManager.session_mode == NetworkManager.SessionMode.LAN:
		NetworkManager.leave_room()
	else:
		get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")


func _apply_theme() -> void:
	var tt := ThemeManager.get_table_theme()
	_bg_rect.color = tt["bg_primary"]
	_theme_btn.text = "Theme: %s" % tt["name"]

	_top_bar_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["border"], 12, 1))
	_center_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_surface"], tt["border"], 16, 1))
	_rank_pill_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["accent"], 12, 2))
	_reveal_strip_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["accent"], 14, 2))
	_rank_picker_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["accent"], 12, 2))
	_hand_tray_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["border"], 14, 1))
	_action_bar_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["border"], 14, 1))
	_modal_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["accent"], 18, 2))

	for lbl in [_match_info_label, _declared_rank_label, _pile_count_label, _hand_count_label, _winner_label]:
		lbl.add_theme_color_override("font_color", tt["text_primary"])
	for lbl in [_discard_count_label, _event_label, _stats_label]:
		lbl.add_theme_color_override("font_color", tt["text_muted"])
	_reveal_banner_label.add_theme_color_override("font_color", tt["accent"])

	_style_button(_theme_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 10)
	_style_button(_mute_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 10)
	_style_button(_hub_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 10)
	_style_button(_sort_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 10)
	_style_button(_clear_sel_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 10)

	_style_button(_play_btn, tt["accent"], tt["accent"], tt["bg_elevated"], 12, 2)
	_style_button(_pass_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 12, 1)
	_style_button(_call_bluff_btn, Color(0.84, 0.19, 0.27, 1.0), Color(0.98, 0.45, 0.52, 1.0), Color(1.0, 0.96, 0.96, 1.0), 12, 2)

	_style_button(_rematch_btn, tt["accent"], tt["accent"], tt["bg_elevated"], 12, 2)
	_style_button(_back_to_hub_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 12, 1)

	for r_btn in _rank_buttons:
		_style_button(r_btn, tt["bg_surface"], tt["accent"], tt["text_primary"], 8, 1)

	for cv in _hand_cards:
		cv.refresh_visuals()


func _style_button(btn: Control, bg: Color, border: Color, text_col: Color, radius: int, border_w: int = 1) -> void:
	ThemeManager.style_button(btn, bg, border, text_col, radius, border_w)


func _make_box(bg: Color, border: Color, radius: int, border_w: int = 1) -> StyleBoxFlat:
	return ThemeManager.make_stylebox(bg, border, radius, border_w)
