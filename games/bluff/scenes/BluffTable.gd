extends Control
## Native phone-first Bluff table (960x440 baseline): perimeter arc seating,
## procedural oval tabletop + center drop ring, large tappable cards, and right-hand thumb cluster.

const CardViewScene := preload("res://games/bluff/ui/CardView.gd")
const UiIconScene := preload("res://hub/ui/UiIcon.gd")
const ToastBannerScene := preload("res://hub/ui/ToastBanner.gd")
const CardFlipShader := preload("res://games/bluff/shaders/card_flip.gdshader")
const MAX_PILE_VISUAL_CARDS := 8
const HAND_H_PAD := 12.0
const HAND_CARD_W := 68.0
const HAND_CARD_TOP_Y := 2.0
const MIN_READABLE_STEP := 34.0
const FLIGHT_STAGGER_SEC := 0.052
const SWEEP_STAGGER_SEC := 0.040
const REVEAL_FLIP_STAGGER_SEC := 0.105
const REVEAL_FLIP_DUR_SEC := 0.30

const PILE_LAYER_OFFSETS: Array[Vector2] = [
	Vector2(-10.0, 4.0),
	Vector2(9.0, -3.0),
	Vector2(-6.0, -5.0),
	Vector2(10.0, 4.0),
	Vector2(-10.0, -1.0),
	Vector2(6.0, -5.0),
	Vector2(-3.0, 5.0),
	Vector2(9.0, -1.0),
]
const PILE_LAYER_ANGLES: Array[float] = [
	-13.5, 11.5, -5.5, 13.5, -11.0, 7.5, -14.0, 9.0,
]

const SEAT_AVATAR_COLORS := [
	Color(0.32, 0.72, 0.96, 1.0),
	Color(0.95, 0.62, 0.24, 1.0),
	Color(0.70, 0.45, 0.96, 1.0),
	Color(0.24, 0.80, 0.62, 1.0),
]

@onready var _background: ColorRect = $Background
@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _info_cluster_pill: PanelContainer = $SafeMargin/StageRoot/TopBarHBox/InfoClusterPill
@onready var _match_info_label: Label = $SafeMargin/StageRoot/TopBarHBox/InfoClusterPill/InfoMargin/MatchInfoLabel
@onready var _table_toast_banner: ToastBannerScene = $SafeMargin/StageRoot/TopBarHBox/TopCenterToastSlot/TableToastBanner
@onready var _fps_pill: PanelContainer = $SafeMargin/StageRoot/TopBarHBox/FpsPill
@onready var _fps_label: Label = $SafeMargin/StageRoot/TopBarHBox/FpsPill/FpsMargin/FpsLabel
@onready var _controls_cluster_pill: PanelContainer = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill
@onready var _theme_btn: Button = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill/ControlsMargin/ControlsHBox/ThemeButton
@onready var _mute_btn: Button = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill/ControlsMargin/ControlsHBox/MuteButton
@onready var _hub_btn: Button = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill/ControlsMargin/ControlsHBox/HubButton

@onready var _seat_perimeter_layer: Control = $SafeMargin/StageRoot/SeatPerimeterLayer
@onready var _center_focal_vbox: VBoxContainer = $SafeMargin/StageRoot/CenterFocalVBox
@onready var _claim_banner_pill: PanelContainer = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill
@onready var _declared_prefix_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/DeclaredGroupHBox/DeclaredPrefixLabel
@onready var _declared_rank_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/DeclaredGroupHBox/DeclaredRankLabel
@onready var _pile_dot_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/PileDotLabel
@onready var _pile_prefix_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/PileGroupHBox/PilePrefixLabel
@onready var _pile_count_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/PileGroupHBox/PileCountLabel
@onready var _pile_stack_ctrl: Control = $SafeMargin/StageRoot/CenterFocalVBox/PileStackControl
@onready var _event_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/EventLabel

@onready var _reveal_backdrop_overlay: ColorRect = $RevealBackdropOverlay
@onready var _reveal_modal_container: CenterContainer = $RevealBackdropOverlay/RevealModalContainer
@onready var _reveal_strip_panel: PanelContainer = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel
@onready var _reveal_banner_label: Label = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealBannerLabel
@onready var _reveal_cards_hbox: HBoxContainer = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealCardsHBox
@onready var _reveal_outcome_pill: PanelContainer = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealOutcomePill
@onready var _reveal_outcome_label: Label = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealOutcomePill/RevealOutcomeMargin/RevealOutcomeLabel

@onready var _sort_btn: Button = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/SortButton
@onready var _clear_sel_btn: Button = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/ClearSelectionButton
@onready var _hand_count_pill: PanelContainer = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/HandCountPill
@onready var _hand_count_label: Label = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/HandCountPill/HandCountMargin/HandCountLabel
@onready var _hand_scroll: ScrollContainer = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandScroll
@onready var _hand_hbox: Control = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandScroll/HandHBox

@onready var _call_bluff_btn: Button = $SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/CallBluffButton
@onready var _play_btn: Button = $SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/PlayButton
@onready var _pass_btn: Button = $SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/PassButton

@onready var _fx_layer: Control = $FxLayer
@onready var _rank_picker_anchor: ColorRect = $RankPickerAnchor
@onready var _rank_picker_panel: PanelContainer = $RankPickerAnchor/RankCenter/RankPickerPanel
@onready var _rank_title_label: Label = $RankPickerAnchor/RankCenter/RankPickerPanel/RankPickerMargin/RankPickerVBox/RankHeaderHBox/RankTitleLabel
@onready var _rank_cancel_btn: Button = $RankPickerAnchor/RankCenter/RankPickerPanel/RankPickerMargin/RankPickerVBox/RankHeaderHBox/RankCancelButton
@onready var _rank_row1_hbox: HBoxContainer = $RankPickerAnchor/RankCenter/RankPickerPanel/RankPickerMargin/RankPickerVBox/RankRow1HBox
@onready var _rank_row2_hbox: HBoxContainer = $RankPickerAnchor/RankCenter/RankPickerPanel/RankPickerMargin/RankPickerVBox/RankRow2HBox

@onready var _match_over_overlay: ColorRect = $MatchOverOverlay
@onready var _modal_panel: PanelContainer = $MatchOverOverlay/Center/ModalPanel
@onready var _winner_label: Label = $MatchOverOverlay/Center/ModalPanel/ModalMargin/ModalVBox/WinnerLabel
@onready var _stats_label: Label = $MatchOverOverlay/Center/ModalPanel/ModalMargin/ModalVBox/StatsLabel
@onready var _rematch_btn: Button = $MatchOverOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ButtonsRow/RematchButton
@onready var _back_to_hub_btn: Button = $MatchOverOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ButtonsRow/BackToHubButton

@onready var _leave_overlay: ColorRect = $LeaveMatchOverlay
@onready var _leave_panel: PanelContainer = $LeaveMatchOverlay/Center/LeaveMatchPanel
@onready var _leave_title_label: Label = $LeaveMatchOverlay/Center/LeaveMatchPanel/LeaveMargin/LeaveVBox/LeaveTitleLabel
@onready var _leave_desc_label: Label = $LeaveMatchOverlay/Center/LeaveMatchPanel/LeaveMargin/LeaveVBox/LeaveDescLabel
@onready var _stay_btn: Button = $LeaveMatchOverlay/Center/LeaveMatchPanel/LeaveMargin/LeaveVBox/LeaveButtonsRow/StayButton
@onready var _confirm_leave_btn: Button = $LeaveMatchOverlay/Center/LeaveMatchPanel/LeaveMargin/LeaveVBox/LeaveButtonsRow/ConfirmLeaveButton

var _controller: BluffMatchController = null
var _sfx: BluffSfx = null

var _selected_ids: Array[int] = []
var _hand_views: Dictionary = {}
var _opponent_badges: Dictionary = {}
var _rank_picker_buttons: Array[Button] = []
var _pile_card_nodes: Array[CardView] = []
var _last_pile_visual_count: int = -1
var _last_turn_player_id: int = -999
var _last_declared_rank: int = -1

var _sort_by_suit: bool = false
var _match_rule_preset: int = BluffConfig.RulePreset.INDIAN_FREE_RANK
var _match_deck_count: int = 1
var _match_player_count: int = 4

var _is_action_pending: bool = false
var _action_lock_timer: Timer = null
var _pending_flight_origins: Array[Dictionary] = []
var _active_flight_proxies: Array[CardView] = []
var _flight_proxy_pool: Array[CardView] = []
const MAX_FLIGHT_POOL := 8
var _last_hand_order_ids: Array[int] = []
var _was_bluff_reveal: bool = false
var _suppressed_statuses: Dictionary = {}
var _last_known_hand_counts: Dictionary = {}
var _display_hand_counts_snapshot: Dictionary = {}
var _suppress_hand_sync_during_reveal: bool = false
var _pending_penalty_sweep: Dictionary = {}
var _sweep_sync_timer: Timer = null
var _reveal_flip_tweens: Array[Tween] = []
var _last_reveal_was_bluff: bool = true
var _last_nonzero_rank: int = 1

var _transient_phase_text: String = ""
var _transient_phase_timer: Timer = null
var _last_phase_status_text: String = ""
var _phase_fade_tween: Tween = null


func _ready() -> void:
	_controller = BluffMatchController.new()
	_controller.network_manager = NetworkManager
	add_child(_controller)

	_sfx = BluffSfx.new()
	add_child(_sfx)
	_sfx.set_muted(ThemeManager.sound_muted)

	_transient_phase_timer = Timer.new()
	_transient_phase_timer.one_shot = true
	_transient_phase_timer.timeout.connect(func() -> void:
		_transient_phase_text = ""
		if _controller != null:
			_refresh_phase_status_label(_controller.get_public_state())
	)
	add_child(_transient_phase_timer)

	_action_lock_timer = Timer.new()
	_action_lock_timer.one_shot = true
	_action_lock_timer.timeout.connect(_clear_action_pending)
	add_child(_action_lock_timer)

	_sweep_sync_timer = Timer.new()
	_sweep_sync_timer.one_shot = true
	_sweep_sync_timer.timeout.connect(_finish_penalty_sweep_sync)
	add_child(_sweep_sync_timer)

	if _table_toast_banner != null:
		_table_toast_banner.set_compact(true)

	_apply_fonts()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_on_viewport_resized)

	_build_rank_picker()
	_wire_signals()

	ThemeManager.theme_changed.connect(_on_theme_changed)
	ThemeManager.sound_setting_changed.connect(_on_sound_setting_changed)
	ThemeManager.fps_setting_changed.connect(_on_fps_setting_changed)

	_apply_theme(false)
	_sync_fps_visibility()
	_update_mute_label()
	if get_tree() != null:
		get_tree().set_quit_on_go_back(false)
	_start_new_match()


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().set_quit_on_go_back(true)
	_kill_reveal_flip_tweens()
	_destroy_flight_proxies()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_action()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_handle_back_action()


func _refresh_safe_area() -> void:
	ThemeManager.apply_safe_margins(_safe_margin, 18, 10, 18, 18)
	call_deferred("_update_drop_ring_coords")


func _on_viewport_resized() -> void:
	_refresh_safe_area()


func _process(_delta: float) -> void:
	if _fps_pill.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _apply_fonts() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()
	if bold != null:
		_declared_rank_label.add_theme_font_override("font", bold)
		_pile_count_label.add_theme_font_override("font", bold)
		_play_btn.add_theme_font_override("font", bold)
		_call_bluff_btn.add_theme_font_override("font", bold)
		_winner_label.add_theme_font_override("font", bold)
		_reveal_banner_label.add_theme_font_override("font", bold)
		_rank_title_label.add_theme_font_override("font", bold)
		_leave_title_label.add_theme_font_override("font", bold)
		_confirm_leave_btn.add_theme_font_override("font", bold)
	if semi != null:
		_match_info_label.add_theme_font_override("font", semi)
		_declared_prefix_label.add_theme_font_override("font", semi)
		_pile_prefix_label.add_theme_font_override("font", semi)
		_hand_count_label.add_theme_font_override("font", semi)
		_pass_btn.add_theme_font_override("font", semi)
		_event_label.add_theme_font_override("font", semi)
		_stay_btn.add_theme_font_override("font", semi)


func _wire_signals() -> void:
	for btn in [
		_theme_btn, _mute_btn, _hub_btn, _sort_btn, _clear_sel_btn,
		_play_btn, _pass_btn, _call_bluff_btn, _rematch_btn, _back_to_hub_btn, _rank_cancel_btn,
		_stay_btn, _confirm_leave_btn
	]:
		Motion.attach_button_feedback(btn)

	_theme_btn.pressed.connect(_on_cycle_theme)
	_mute_btn.pressed.connect(_on_toggle_mute)
	_hub_btn.pressed.connect(_on_exit_requested)
	_sort_btn.pressed.connect(_on_toggle_sort)
	_clear_sel_btn.pressed.connect(_on_clear_selection)

	_play_btn.pressed.connect(_on_play_pressed)
	_pass_btn.pressed.connect(_on_pass_pressed)
	_call_bluff_btn.pressed.connect(_on_call_bluff_pressed)
	_rank_cancel_btn.pressed.connect(_collapse_rank_picker)
	_rank_picker_anchor.gui_input.connect(_on_rank_picker_backdrop_input)
	_leave_overlay.gui_input.connect(_on_leave_overlay_backdrop_input)
	_stay_btn.pressed.connect(_close_leave_modal)
	_confirm_leave_btn.pressed.connect(_on_back_to_hub)
	_hand_scroll.resized.connect(func() -> void: _layout_hand_cards(false))

	_rematch_btn.pressed.connect(_on_rematch_pressed)
	_back_to_hub_btn.pressed.connect(_on_back_to_hub)

	_controller.state_changed.connect(_on_state_changed)
	_controller.play_announced.connect(_on_play_announced)
	_controller.player_passed.connect(_on_player_passed)
	_controller.bluff_resolved.connect(_on_bluff_resolved)
	_controller.pile_cleared.connect(_on_pile_cleared)
	_controller.match_won.connect(_on_match_won)

	NetworkManager.room_closed.connect(_on_network_terminated_to_hub)
	NetworkManager.return_to_lobby_requested.connect(_on_returned_to_lobby)


func _start_new_match() -> void:
	_clear_selection()
	_clear_action_pending()
	_kill_reveal_flip_tweens()
	_recycle_all_flight_proxies()
	if _sweep_sync_timer != null:
		_sweep_sync_timer.stop()
	if _table_toast_banner != null:
		_table_toast_banner.hide_immediate()
	_pending_flight_origins.clear()
	_pending_penalty_sweep.clear()
	_suppressed_statuses.clear()
	_last_known_hand_counts.clear()
	_display_hand_counts_snapshot.clear()
	_suppress_hand_sync_during_reveal = false
	_was_bluff_reveal = false
	_last_hand_order_ids.clear()
	_match_over_overlay.visible = false
	_leave_overlay.visible = false
	_reveal_backdrop_overlay.visible = false
	_reveal_modal_container.visible = false
	_center_focal_vbox.visible = true
	_last_pile_visual_count = -1
	_last_turn_player_id = -999
	_last_declared_rank = -1

	var pending: Dictionary = NetworkManager.pending_match_config
	_match_rule_preset = int(pending.get("rule_preset", BluffConfig.RulePreset.INDIAN_FREE_RANK))
	_match_deck_count = clampi(int(pending.get("deck_count", 1)), 1, 4)

	if NetworkManager.session_mode == NetworkManager.SessionMode.LAN:
		var lan_cfg := pending.duplicate(true)
		if not lan_cfg.has("players"):
			lan_cfg["players"] = NetworkManager.players.duplicate(true)
		if not lan_cfg.has("target_players"):
			lan_cfg["target_players"] = NetworkManager.room_config.get("target_players", NetworkManager.players.size())
		if not lan_cfg.has("fill_with_bots"):
			lan_cfg["fill_with_bots"] = NetworkManager.room_config.get("fill_with_bots", true)
		_match_player_count = clampi(int(lan_cfg.get("target_players", 4)), 2, 4)
		_controller.start_lan_match(lan_cfg)
		_hub_btn.text = "Leave"
	else:
		_match_player_count = clampi(int(pending.get("player_count", NetworkManager.players.size())), 2, 4)
		var cfg := _build_config(_match_rule_preset, _match_deck_count, pending)
		_controller.start_offline_match(cfg, _match_player_count)
		_hub_btn.text = "Exit"

	_rebuild_opponent_badges()
	_refresh_all_ui()


func _build_config(preset: int, deck_count: int, opts: Dictionary = {}) -> BluffConfig:
	match preset:
		BluffConfig.RulePreset.SEQUENTIAL_A_TO_K:
			return BluffConfig.create_sequential_a_to_k(deck_count)
		BluffConfig.RulePreset.CUSTOM:
			return BluffConfig.create_custom(
				deck_count,
				int(opts.get("custom_caller_mode", BluffConfig.BluffCallerMode.ANYONE)),
				bool(opts.get("custom_allow_pass", true)),
				int(opts.get("custom_max_cards", 4)),
				bool(opts.get("custom_sequential", false))
			)
		_:
			return BluffConfig.create_indian_free_rank(deck_count)


func _build_rank_picker() -> void:
	for child in _rank_row1_hbox.get_children():
		child.queue_free()
	for child in _rank_row2_hbox.get_children():
		child.queue_free()
	_rank_picker_buttons.clear()

	var bold := ThemeManager.get_bold_font()
	for r in range(1, 14):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(46, 38)
		btn.add_theme_font_size_override("font_size", 15)
		if bold != null:
			btn.add_theme_font_override("font", bold)
		btn.text = CardData.rank_name(r)
		ThemeManager.attach_press_feel(btn, 8)
		btn.pressed.connect(_on_rank_chosen.bind(r))
		_rank_picker_buttons.append(btn)
		if r <= 7:
			_rank_row1_hbox.add_child(btn)
		else:
			_rank_row2_hbox.add_child(btn)


func _rebuild_opponent_badges() -> void:
	for child in _seat_perimeter_layer.get_children():
		child.queue_free()
	_opponent_badges.clear()

	var opponents: Array[int] = []
	var order := _controller.engine.player_order
	if order.is_empty():
		var pub := _controller.get_public_state()
		for pid_var in pub.get("player_order", []):
			order.append(int(pid_var))
	for pid in order:
		if pid != _controller.local_player_id:
			opponents.append(pid)

	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	for i in range(opponents.size()):
		var pid := opponents[i]
		var avatar_col: Color = SEAT_AVATAR_COLORS[i % SEAT_AVATAR_COLORS.size()]

		var seat_anchor := _compute_seat_slot_type(i, opponents.size())
		var slot := VBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_constant_override("separation", 4)
		slot.alignment = BoxContainer.ALIGNMENT_BEGIN
		_apply_seat_perimeter_anchors(slot, seat_anchor)
		_seat_perimeter_layer.add_child(slot)

		var pill := PanelContainer.new()
		pill.custom_minimum_size = Vector2(176, 40)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pill_sb := ThemeManager.make_stylebox(ThemeManager.get_table_theme()["bg_surface"], ThemeManager.get_table_theme().get("border", Color(1, 1, 1, 0.07)), 999, 1, 4, Vector2(0, 2))
		pill.add_theme_stylebox_override("panel", pill_sb)
		slot.add_child(pill)

		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 7)
		margin.add_theme_constant_override("margin_top", 5)
		margin.add_theme_constant_override("margin_right", 8)
		margin.add_theme_constant_override("margin_bottom", 5)
		pill.add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 7)
		margin.add_child(hbox)

		var avatar_panel := PanelContainer.new()
		avatar_panel.custom_minimum_size = Vector2(28, 28)
		avatar_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		avatar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		avatar_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(avatar_col.r, avatar_col.g, avatar_col.b, 0.20), Color(avatar_col.r, avatar_col.g, avatar_col.b, 0.35), 999, 1, 0))
		hbox.add_child(avatar_panel)

		var avatar_lbl := Label.new()
		avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		avatar_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		avatar_lbl.add_theme_font_size_override("font_size", 14)
		if bold != null:
			avatar_lbl.add_theme_font_override("font", bold)
		avatar_lbl.add_theme_color_override("font_color", avatar_col)
		var pname := _controller.get_player_name(pid)
		avatar_lbl.text = pname.substr(0, 1).to_upper() if not pname.is_empty() else "P"
		avatar_panel.add_child(avatar_lbl)

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.add_theme_font_size_override("font_size", 13)
		if semi != null:
			name_lbl.add_theme_font_override("font", semi)
		name_lbl.text = pname
		hbox.add_child(name_lbl)

		var turn_dot_slot := CenterContainer.new()
		turn_dot_slot.custom_minimum_size = Vector2(10, 10)
		turn_dot_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		turn_dot_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(turn_dot_slot)

		var turn_dot := UiIconScene.new()
		turn_dot.configure("dot", ThemeManager.get_table_theme()["accent"], Vector2(8, 8))
		turn_dot.pivot_offset = Vector2(4, 4)
		turn_dot.modulate.a = 0.0
		turn_dot_slot.add_child(turn_dot)

		var count_pill := PanelContainer.new()
		count_pill.custom_minimum_size = Vector2(36, 24)
		count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		count_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var count_sb := ThemeManager.make_stylebox(ThemeManager.get_table_theme()["bg_elevated"], ThemeManager.get_table_theme().get("border", Color(1, 1, 1, 0.07)), 999, 1, 0)
		count_pill.add_theme_stylebox_override("panel", count_sb)
		hbox.add_child(count_pill)

		var count_lbl := Label.new()
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count_lbl.add_theme_font_size_override("font_size", 13)
		if bold != null:
			count_lbl.add_theme_font_override("font", bold)
		count_lbl.text = "0"
		count_pill.add_child(count_lbl)

		var action_chip := PanelContainer.new()
		action_chip.visible = false
		action_chip.custom_minimum_size = Vector2(0, 18)
		action_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		action_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(action_chip)

		var chip_margin := MarginContainer.new()
		chip_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_margin.add_theme_constant_override("margin_left", 9)
		chip_margin.add_theme_constant_override("margin_top", 2)
		chip_margin.add_theme_constant_override("margin_right", 9)
		chip_margin.add_theme_constant_override("margin_bottom", 2)
		action_chip.add_child(chip_margin)

		var chip_lbl := Label.new()
		chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_lbl.add_theme_font_size_override("font_size", 11)
		if semi != null:
			chip_lbl.add_theme_font_override("font", semi)
		chip_margin.add_child(chip_lbl)

		_opponent_badges[pid] = {
			"slot": slot,
			"pill": pill,
			"pill_sb": pill_sb,
			"avatar_lbl": avatar_lbl,
			"name_lbl": name_lbl,
			"turn_dot": turn_dot,
			"count_pill": count_pill,
			"count_sb": count_sb,
			"count_lbl": count_lbl,
			"action_chip": action_chip,
			"chip_lbl": chip_lbl,
			"last_chip_text": "",
			"active_blend": 0.0,
			"is_turn_cached": false,
			"turn_tween": null,
		}


func _compute_seat_slot_type(idx: int, total_opp: int) -> String:
	if total_opp == 1:
		return "top_center"
	if total_opp == 2:
		return "upper_left" if idx == 0 else "upper_right"
	if idx == 0:
		return "upper_left"
	if idx == 1:
		return "top_center"
	return "upper_right"


func _apply_seat_perimeter_anchors(slot: Control, kind: String) -> void:
	const SEAT_W := 176.0
	match kind:
		"top_center":
			slot.anchor_left = 0.5
			slot.anchor_right = 0.5
			slot.anchor_top = 0.0
			slot.offset_left = -SEAT_W * 0.5
			slot.offset_right = SEAT_W * 0.5
			slot.offset_top = 36.0
			slot.offset_bottom = 98.0
		"upper_right":
			slot.anchor_left = 1.0
			slot.anchor_right = 1.0
			slot.anchor_top = 0.0
			slot.offset_left = -SEAT_W - 4.0
			slot.offset_right = -4.0
			slot.offset_top = 42.0
			slot.offset_bottom = 104.0
		_:
			slot.anchor_left = 0.0
			slot.anchor_right = 0.0
			slot.anchor_top = 0.0
			slot.offset_left = 4.0
			slot.offset_right = SEAT_W + 4.0
			slot.offset_top = 42.0
			slot.offset_bottom = 104.0


func _on_theme_changed() -> void:
	_apply_theme(true)


func _on_sound_setting_changed(_muted: bool) -> void:
	if _sfx != null:
		_sfx.set_muted(ThemeManager.sound_muted)
	_update_mute_label()


func _on_fps_setting_changed(_enabled: bool) -> void:
	_sync_fps_visibility()


func _sync_fps_visibility() -> void:
	_fps_pill.visible = ThemeManager.fps_overlay_enabled


func _apply_theme(animate: bool) -> void:
	var tt := ThemeManager.get_table_theme()
	var text_col: Color = tt["text_primary"]
	var muted_col: Color = tt["text_muted"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var coral: Color = tt["coral"]
	var on_coral: Color = tt.get("text_on_coral", ThemeManager.contrast_ink(coral))
	var trim: Color = tt.get("trim_color", accent)
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var pill_bg: Color = tt["bg_pill"]
	var pill_glass := Color(surface.r, surface.g, surface.b, 0.86)

	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))
	var border_elev: Color = tt.get("border_elevated", Color(1, 1, 1, 0.12))
	var ring_uv := _compute_drop_ring_uv()
	ThemeManager.apply_table_backdrop(_background, animate, true, ring_uv, 0.036, 0.132)

	ThemeManager.morph_panel_style(_info_cluster_pill, pill_glass, border_std, 999, 1, 4, Vector2(0, 2), animate, 0.22)
	_match_info_label.add_theme_color_override("font_color", text_col)

	ThemeManager.morph_panel_style(_fps_pill, pill_glass, border_std, 999, 1, 4, Vector2(0, 2), animate, 0.22)
	_fps_label.add_theme_color_override("font_color", muted_col)

	ThemeManager.morph_panel_style(_controls_cluster_pill, pill_glass, border_std, 999, 1, 4, Vector2(0, 2), animate, 0.22)
	ThemeManager.style_button(_theme_btn, pill_bg, border_std, text_col, 999, 1, 0)
	ThemeManager.style_button(_mute_btn, pill_bg, border_std, text_col, 999, 1, 0)
	ThemeManager.style_button(_hub_btn, Color(coral.r, coral.g, coral.b, 0.18), Color(coral.r, coral.g, coral.b, 0.35), text_col, 999, 1, 0)
	_theme_btn.text = str(tt["name"]).split(" ")[0]

	ThemeManager.morph_panel_style(_claim_banner_pill, Color(surface.r, surface.g, surface.b, 0.96), border_elev, 999, 1, 6, Vector2(0, 3), animate, 0.22)
	_declared_prefix_label.add_theme_color_override("font_color", tt.get("text_secondary", muted_col))
	_pile_dot_label.add_theme_color_override("font_color", muted_col)
	_pile_prefix_label.add_theme_color_override("font_color", tt.get("text_secondary", muted_col))
	_pile_count_label.add_theme_color_override("font_color", text_col)
	_event_label.add_theme_color_override("font_color", tt.get("text_secondary", muted_col))

	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	var rev_trim: Color = tt.get("crimson", coral) if _last_reveal_was_bluff else tt.get("success", accent)
	_rank_picker_anchor.color = Color(0.0, 0.0, 0.0, 0.62)
	_reveal_backdrop_overlay.color = Color(0.0, 0.0, 0.0, 0.56)
	_match_over_overlay.color = Color(0.0, 0.0, 0.0, 0.66)
	ThemeManager.morph_panel_style(_reveal_strip_panel, solid_modal, Color(rev_trim.r, rev_trim.g, rev_trim.b, 0.62), 22, 2, 18, Vector2(0, 8), animate, 0.22)
	_reveal_outcome_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surface.lerp(rev_trim, 0.14), Color(rev_trim.r, rev_trim.g, rev_trim.b, 0.30), 999, 1, 0))
	_reveal_outcome_label.add_theme_color_override("font_color", text_col)
	ThemeManager.morph_panel_style(_rank_picker_panel, solid_modal, Color(trim.r, trim.g, trim.b, 0.35), 22, 1, 22, Vector2(0, 8), animate, 0.22)
	_rank_title_label.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_rank_cancel_btn, pill_bg, Color.TRANSPARENT, text_col, 999, 0, 0)
	_refresh_rank_picker_styles(tt)

	ThemeManager.morph_panel_style(_hand_count_pill, pill_glass, Color.TRANSPARENT, 999, 0, 4, Vector2(0, 2), animate, 0.22)
	_hand_count_label.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_sort_btn, pill_glass, Color.TRANSPARENT, text_col, 999, 0, 4)
	ThemeManager.style_button(_clear_sel_btn, Color(coral.r, coral.g, coral.b, 0.24), Color.TRANSPARENT, text_col, 999, 0, 4)

	_apply_button_hierarchy_style(tt)

	var border_violet: Color = tt.get("border_violet", accent)
	ThemeManager.morph_panel_style(_modal_panel, solid_modal, border_elev, 26, 1, 26, Vector2(0, 10), animate, 0.22)
	_winner_label.add_theme_color_override("font_color", text_col)
	_stats_label.add_theme_color_override("font_color", tt.get("text_secondary", muted_col))
	ThemeManager.style_button(_rematch_btn, accent, border_violet, on_accent, 999, 1, 10)
	ThemeManager.style_button(_back_to_hub_btn, elevated, border_elev, text_col, 999, 1, 4)

	_leave_overlay.color = Color(0.0, 0.0, 0.0, 0.64)
	ThemeManager.morph_panel_style(_leave_panel, solid_modal, border_elev, 22, 1, 22, Vector2(0, 8), animate, 0.22)
	_leave_title_label.add_theme_color_override("font_color", text_col)
	_leave_desc_label.add_theme_color_override("font_color", tt.get("text_secondary", muted_col))
	ThemeManager.style_button(_stay_btn, elevated, border_elev, text_col, 999, 1, 2)
	var crimson_leave: Color = tt.get("crimson", coral).lerp(surface, 0.08)
	ThemeManager.style_button(_confirm_leave_btn, crimson_leave, Color(coral.r, coral.g, coral.b, 0.55), on_coral, 999, 1, 6)
	if _table_toast_banner != null:
		_table_toast_banner.refresh_theme()
	if _controller != null:
		var pub_theme := _controller.get_public_state()
		_refresh_center_table(pub_theme)
		_refresh_action_buttons(pub_theme)

	for view in _hand_views.values():
		(view as CardView).apply_theme_colors()
	for pv in _pile_card_nodes:
		pv.apply_theme_colors()
	for rc in _reveal_cards_hbox.get_children():
		if rc is CardView:
			(rc as CardView).apply_theme_colors()
	_refresh_opponent_badges(true)
	call_deferred("_update_drop_ring_coords")


func _compute_drop_ring_uv() -> Vector2:
	if _background != null and _background.size.x > 10.0 and _background.size.y > 10.0 and _pile_stack_ctrl != null:
		var pr := _pile_stack_ctrl.get_global_rect()
		if pr.size.y > 10.0:
			return pr.get_center() / _background.size
	return Vector2(0.5, 0.445)


func _update_drop_ring_coords() -> void:
	if _background != null and _background.material is ShaderMaterial:
		(_background.material as ShaderMaterial).set_shader_parameter("drop_ring_center", _compute_drop_ring_uv())


func _apply_button_hierarchy_style(tt: Dictionary) -> void:
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var hover_bg: Color = tt.get("bg_hover", elevated.lightened(0.08))
	var accent: Color = tt["accent"]
	var accent_deep: Color = tt.get("accent_deep", accent.darkened(0.14))
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var coral: Color = tt["coral"]
	var on_coral: Color = tt.get("text_on_coral", ThemeManager.contrast_ink(coral))
	var text_col: Color = tt["text_primary"]
	var text_dis: Color = tt.get("text_disabled", Color(0.275, 0.310, 0.384, 1.0))
	var border_std: Color = tt.get("border", Color(1.0, 1.0, 1.0, 0.07))
	var border_elev: Color = tt.get("border_elevated", Color(1.0, 1.0, 1.0, 0.12))
	var border_violet: Color = tt.get("border_violet", accent)
	var is_light := bool(tt.get("is_light", false))

	var dis_bg: Color = tt.get("bg_secondary", surface) if is_light else surface
	var dis_sb := ThemeManager.make_stylebox(dis_bg, border_std, 999, 1, 0)
	var focus_ring_col := Color(text_col.r, text_col.g, text_col.b, 0.72)

	# PLAY (Primary action — violet)
	var play_norm := ThemeManager.make_stylebox(accent, border_violet, 999, 1, 8, Vector2(0, 3))
	play_norm.shadow_color = Color(accent.r, accent.g, accent.b, 0.22)
	var play_hover := ThemeManager.make_stylebox(accent.lerp(Color.WHITE, 0.09), border_violet, 999, 1, 10, Vector2(0, 3))
	play_hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
	var play_press := ThemeManager.make_stylebox(accent_deep, border_violet, 999, 1, 4, Vector2(0, 1))
	var play_focus := ThemeManager.make_stylebox(accent_deep, focus_ring_col, 999, 2, 8, Vector2(0, 2))
	_set_button_styleboxes(_play_btn, play_norm, play_hover, play_press, play_focus, dis_sb, on_accent, text_dis)

	# CALL BLUFF! (High-stakes — restrained crimson when active, dark muted when unavailable)
	var bluff_base := coral.lerp(surface, 0.08)
	var bluff_border := Color(coral.r, coral.g, coral.b, 0.55)
	var bluff_norm := ThemeManager.make_stylebox(bluff_base, bluff_border, 999, 1, 6, Vector2(0, 2))
	bluff_norm.shadow_color = Color(coral.r, coral.g, coral.b, 0.22)
	var bluff_hover := ThemeManager.make_stylebox(coral, bluff_border, 999, 1, 8, Vector2(0, 2))
	bluff_hover.shadow_color = Color(coral.r, coral.g, coral.b, 0.28)
	var bluff_press := ThemeManager.make_stylebox(coral.darkened(0.14), bluff_border, 999, 1, 3, Vector2(0, 1))
	var bluff_focus := ThemeManager.make_stylebox(bluff_base, focus_ring_col, 999, 2, 6, Vector2(0, 2))
	_set_button_styleboxes(_call_bluff_btn, bluff_norm, bluff_hover, bluff_press, bluff_focus, dis_sb, on_coral, text_dis)

	# PASS (Secondary — crisp elevated surface with clear border & shadow contrast, especially on Warm Light)
	var pass_bg: Color = surface if is_light else elevated
	var pass_border: Color = Color(text_col.r, text_col.g, text_col.b, 0.34) if is_light else border_elev
	var pass_hov_bg: Color = Color(0.95, 0.96, 0.99, 1.0) if is_light else hover_bg
	var pass_press_bg: Color = tt.get("bg_elevated", elevated) if is_light else hover_bg.darkened(0.08)
	var pass_shadow := 5 if is_light else 4
	var pass_norm := ThemeManager.make_stylebox(pass_bg, pass_border, 999, 1, pass_shadow, Vector2(0, 2))
	var pass_hover := ThemeManager.make_stylebox(pass_hov_bg, border_violet, 999, 1, pass_shadow + 1, Vector2(0, 2))
	var pass_press := ThemeManager.make_stylebox(pass_press_bg, pass_border, 999, 1, 2, Vector2(0, 1))
	var pass_focus := ThemeManager.make_stylebox(pass_hov_bg, accent, 999, 2, pass_shadow, Vector2(0, 2))
	_set_button_styleboxes(_pass_btn, pass_norm, pass_hover, pass_press, pass_focus, dis_sb, text_col, text_dis)


func _set_button_styleboxes(
	btn: Button,
	norm: StyleBoxFlat,
	hov: StyleBoxFlat,
	press: StyleBoxFlat,
	foc: StyleBoxFlat,
	dis: StyleBoxFlat,
	fg: Color,
	fg_dis: Color
) -> void:
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", press)
	btn.add_theme_stylebox_override("focus", foc)
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", fg_dis)


func _on_state_changed() -> void:
	_clear_action_pending()
	var is_reveal := _controller.is_bluff_reveal_active()
	var reveal_just_ended := _was_bluff_reveal and not is_reveal
	if reveal_just_ended:
		_snapshot_suppressed_statuses()
		_begin_reveal_exit_and_sweep()
	_was_bluff_reveal = is_reveal

	var pub := _controller.get_public_state()
	if not is_reveal and not _suppress_hand_sync_during_reveal and pub.has("hand_counts"):
		_last_known_hand_counts = (pub["hand_counts"] as Dictionary).duplicate(true)

	if pub.has("player_order") and _opponent_badges.size() != maxi(0, (pub["player_order"] as Array).size() - 1):
		_rebuild_opponent_badges()

	var curr_turn := int(pub.get("current_player_id", -1))
	var curr_decl := int(pub.get("current_declared_rank", 0))
	if curr_turn != _last_turn_player_id or curr_decl != _last_declared_rank:
		if curr_turn != _controller.local_player_id:
			_clear_selection()
		else:
			_collapse_rank_picker()
	_last_turn_player_id = curr_turn
	_last_declared_rank = curr_decl
	if curr_decl > 0:
		_last_nonzero_rank = curr_decl

	_refresh_all_ui()


func _on_play_announced(player_id: int, count: int, declared_rank: int) -> void:
	_suppressed_statuses.erase(player_id)
	_sfx.play_sfx("play", 10 if player_id == _controller.local_player_id else 0)
	_spawn_flying_cards(player_id, mini(count, 4))
	_set_transient_phase_status("Cards played", 0.55)
	if player_id != _controller.local_player_id:
		_show_table_toast("%s played %dx %s" % [_controller.get_player_name(player_id), count, CardData.rank_name(declared_rank)], "info", 1.4)


func _on_player_passed(player_id: int) -> void:
	_suppressed_statuses.erase(player_id)
	_sfx.play_sfx("pass")


func _on_pile_cleared() -> void:
	_clear_selection()
	_snapshot_suppressed_statuses()
	_last_pile_visual_count = -1
	_transient_phase_text = ""
	if _transient_phase_timer != null:
		_transient_phase_timer.stop()
	_sfx.play_sfx("pass")


func _on_bluff_resolved(res: Dictionary) -> void:
	_clear_selection()
	# Snapshot pre-challenge counts so badges & hand tray never spoil the penalty before reveal flips
	_display_hand_counts_snapshot = _last_known_hand_counts.duplicate(true)
	_suppress_hand_sync_during_reveal = true
	_pending_penalty_sweep = {
		"loser_id": int(res.get("loser_id", -1)),
		"count": int(res.get("pile_picked_up_count", 0)),
	}
	_suppressed_statuses.erase(int(res.get("caller_id", -1)))
	_suppressed_statuses.erase(int(res.get("accused_id", -1)))
	_transient_phase_text = "Bluff challenged"
	if _transient_phase_timer != null:
		_transient_phase_timer.start(0.32)
	_sfx.play_sfx("bluff", 16)
	var was_bluff := bool(res.get("was_bluff", false))
	_show_table_toast("Caught lying" if was_bluff else "Truthful play", "danger" if was_bluff else "success", 1.7)
	_show_reveal_strip(res)


func _snapshot_suppressed_statuses() -> void:
	if _controller == null:
		return
	for pid_var in _opponent_badges.keys():
		var pid := int(pid_var)
		var raw := _controller.get_player_status(pid)
		if not raw.is_empty():
			_suppressed_statuses[pid] = raw


func _on_match_won(winner_id: int, stats: Dictionary) -> void:
	_clear_selection()
	_suppress_hand_sync_during_reveal = false
	_pending_penalty_sweep.clear()
	if _sweep_sync_timer != null:
		_sweep_sync_timer.stop()
	_hide_reveal_strip()
	_transient_phase_text = ""
	if _transient_phase_timer != null:
		_transient_phase_timer.stop()
	_sfx.play_sfx("win", 20)
	_show_match_over(winner_id, stats)


func _on_network_terminated_to_hub(reason: String) -> void:
	if not reason.is_empty():
		NetworkManager.pending_toast_message = reason
	if is_inside_tree():
		get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")


func _on_returned_to_lobby() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file("res://hub/scenes/RoomLobby.tscn")


func _refresh_all_ui() -> void:
	var pub := _controller.get_public_state()
	if not _controller.is_bluff_reveal_active() and not _suppress_hand_sync_during_reveal and pub.has("hand_counts"):
		_last_known_hand_counts = (pub["hand_counts"] as Dictionary).duplicate(true)
	var mode_tag := "LAN" if _controller.is_lan_mode else "Solo"
	var deck_str := "1 Deck" if _match_deck_count == 1 else "%d Decks" % _match_deck_count
	_match_info_label.text = "Bluff  •  %s  •  %s  •  %s" % [
		_short_preset_label(_match_rule_preset),
		deck_str,
		mode_tag,
	]

	_refresh_opponent_badges()
	_refresh_center_table(pub)
	if not _suppress_hand_sync_during_reveal:
		_refresh_hand_tray()
	_refresh_action_buttons(pub)

	if not _controller.is_bluff_reveal_active() and not _reveal_backdrop_overlay.visible:
		_center_focal_vbox.visible = true


func _short_preset_label(preset: int) -> String:
	match preset:
		BluffConfig.RulePreset.SEQUENTIAL_A_TO_K:
			return "Sequential"
		BluffConfig.RulePreset.CUSTOM:
			return "Custom"
		_:
			return "Free-Rank"


func _refresh_opponent_badges(force_snap: bool = false) -> void:
	var tt := ThemeManager.get_table_theme()
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var coral: Color = tt["coral"]
	var on_coral: Color = tt.get("text_on_coral", ThemeManager.contrast_ink(coral))
	var success: Color = tt.get("success", accent)
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])

	var pub := _controller.get_public_state()
	var current_pid := int(pub.get("current_player_id", -1))
	var is_finished := bool(pub.get("is_finished", false))
	var winner_id := int(pub.get("winner_id", -1))
	var pending_win := int(pub.get("pending_winner_id", -1))
	var hand_counts: Dictionary = _display_hand_counts_snapshot if (_suppress_hand_sync_during_reveal and not _display_hand_counts_snapshot.is_empty()) else pub.get("hand_counts", {})

	for pid_var in _opponent_badges.keys():
		var pid := int(pid_var)
		var entry: Dictionary = _opponent_badges[pid_var]
		var name_lbl: Label = entry["name_lbl"]
		var count_lbl: Label = entry["count_lbl"]
		var action_chip: PanelContainer = entry["action_chip"]
		var chip_lbl: Label = entry["chip_lbl"]

		var cards_left := int(hand_counts.get(pid, hand_counts.get(str(pid), 0)))
		var raw_status := _controller.get_player_status(pid)
		if _suppressed_statuses.has(pid):
			if raw_status == str(_suppressed_statuses[pid]):
				raw_status = ""
			else:
				_suppressed_statuses.erase(pid)
		var is_turn := (pid == current_pid and not is_finished)

		name_lbl.text = _controller.get_player_name(pid)
		name_lbl.add_theme_color_override("font_color", text_col)
		count_lbl.text = str(cards_left)

		var target_blend := 1.0 if is_turn else 0.0
		var was_turn := bool(entry.get("is_turn_cached", false))
		entry["is_turn_cached"] = is_turn
		var dur := 0.0 if (force_snap or Motion.reduced_motion or not is_inside_tree()) else Motion.DUR_TURN_TRANSITION
		var old_tw: Variant = entry.get("turn_tween", null)
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()

		if dur > 0.0 and (was_turn != is_turn):
			var start_t := float(entry.get("active_blend", 0.0))
			var tw := create_tween()
			entry["turn_tween"] = tw
			tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(t: float) -> void: _apply_badge_turn_visuals(entry, t, tt), start_t, target_blend, dur)
		else:
			_apply_badge_turn_visuals(entry, target_blend, tt)

		var status_info := _resolve_badge_status(pid, cards_left, raw_status, is_turn, is_finished, winner_id, pending_win, tt)
		var chip_txt := str(status_info["text"])
		action_chip.visible = not chip_txt.is_empty()
		if action_chip.visible:
			var chip_bg: Color = status_info["bg"]
			var chip_border: Color = status_info["border"]
			var chip_ink: Color = status_info["ink"]
			action_chip.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(chip_bg, chip_border, 999, 1 if chip_border != Color.TRANSPARENT else 0, 2, Vector2(0, 1)))
			chip_lbl.add_theme_color_override("font_color", chip_ink)
			chip_lbl.text = chip_txt
			if str(entry.get("last_chip_text", "")) != chip_txt:
				entry["last_chip_text"] = chip_txt
				if not Motion.reduced_motion and is_inside_tree():
					action_chip.modulate.a = 0.25
					var ctw := action_chip.create_tween()
					ctw.tween_property(action_chip, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			entry["last_chip_text"] = ""


func _apply_badge_turn_visuals(entry: Dictionary, t: float, tt: Dictionary) -> void:
	entry["active_blend"] = t
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))
	var idle_shadow: Color = tt.get("shadow", Color(0, 0, 0, 0.35))

	var pill_sb: StyleBoxFlat = entry["pill_sb"]
	var active_fill := surface.lerp(accent, 0.16)
	var violet_glow := Color(accent.r, accent.g, accent.b, 0.26)
	pill_sb.bg_color = surface.lerp(active_fill, t)
	pill_sb.border_color = border_std.lerp(accent, t)
	pill_sb.set_border_width_all(2 if t >= 0.22 else 1)
	pill_sb.shadow_color = idle_shadow.lerp(violet_glow, t)
	pill_sb.shadow_size = int(round(lerpf(4.0, 10.0, t)))

	var turn_dot: UiIconScene = entry["turn_dot"]
	turn_dot.icon_color = accent
	turn_dot.modulate.a = t
	turn_dot.scale = Vector2.ONE * lerpf(0.55, 1.0, t)

	var count_sb: StyleBoxFlat = entry["count_sb"]
	var active_cnt_fill := accent.lerp(surface, 0.15)
	count_sb.bg_color = elevated.lerp(active_cnt_fill, t)
	count_sb.border_color = border_std.lerp(tt.get("border_violet", accent), t)
	(entry["count_lbl"] as Label).add_theme_color_override("font_color", text_col.lerp(on_accent, t))
	(entry["name_lbl"] as Label).add_theme_color_override("font_color", sec_col.lerp(text_col, 0.45 + 0.55 * t))


func _resolve_badge_status(
	pid: int,
	cards_left: int,
	raw_status: String,
	is_turn: bool,
	is_finished: bool,
	winner_id: int,
	pending_win: int,
	tt: Dictionary
) -> Dictionary:
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var accent: Color = tt["accent"]
	var coral: Color = tt["coral"]
	var success: Color = tt.get("success", accent)
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))

	var info := _controller.get_player_info(pid)
	var is_disconnected := raw_status == "Bot Takeover" or str(info.get("personality_label", "")) == "Bot (Takeover)"
	if is_disconnected:
		return {"text": "Disconnected", "bg": surface.lerp(coral, 0.20), "border": Color(coral.r, coral.g, coral.b, 0.40), "ink": text_col}

	if cards_left <= 0:
		if is_finished or winner_id == pid or pending_win != pid:
			return {"text": "0 cards • Out", "bg": surface.lerp(success, 0.20), "border": Color(success.r, success.g, success.b, 0.42), "ink": text_col}
		return {"text": "0 cards", "bg": surface.lerp(accent, 0.20), "border": tt.get("border_violet", accent), "ink": text_col}

	if raw_status.begins_with("BLUFF") or raw_status.begins_with("Caught") or raw_status.begins_with("False"):
		return {"text": raw_status, "bg": surface.lerp(coral, 0.24), "border": Color(coral.r, coral.g, coral.b, 0.48), "ink": text_col}

	if is_turn:
		return {"text": "Turn", "bg": surface.lerp(accent, 0.24), "border": tt.get("border_violet", accent), "ink": text_col}

	if raw_status.is_empty() or raw_status == "Ready" or raw_status == "Waiting":
		return {"text": "", "bg": elevated, "border": Color.TRANSPARENT, "ink": sec_col}

	return {"text": raw_status, "bg": Color(elevated.r, elevated.g, elevated.b, 0.94), "border": border_std, "ink": text_col}


func _refresh_center_table(pub: Dictionary) -> void:
	var tt := ThemeManager.get_table_theme()
	var accent: Color = tt["accent"]
	var text_col: Color = tt["text_primary"]

	var pile_count := int(pub.get("center_pile_count", 0))
	var declared_rank := int(pub.get("current_declared_rank", 0))
	var seq_next := int(pub.get("sequential_next_rank", 1))

	if _controller.config != null and _controller.config.uses_sequential_ranks():
		var active_seq := declared_rank if declared_rank > 0 else seq_next
		_declared_prefix_label.text = "Declared"
		_declared_rank_label.text = CardData.rank_name(active_seq)
		_declared_rank_label.add_theme_color_override("font_color", accent.lerp(text_col, 0.28))
	elif declared_rank > 0:
		_declared_prefix_label.text = "Declared"
		_declared_rank_label.text = CardData.rank_name(declared_rank)
		_declared_rank_label.add_theme_color_override("font_color", accent.lerp(text_col, 0.28))
	else:
		_declared_prefix_label.text = "Round"
		_declared_rank_label.text = "Free Lead"
		_declared_rank_label.add_theme_color_override("font_color", text_col)

	_pile_count_label.text = str(pile_count)
	_refresh_phase_status_label(pub)
	_sync_center_pile_stack(pile_count)


func _set_transient_phase_status(msg: String, duration_sec: float) -> void:
	_transient_phase_text = msg
	if _transient_phase_timer != null:
		_transient_phase_timer.start(duration_sec)
	if _controller != null:
		_refresh_phase_status_label(_controller.get_public_state())


func _refresh_phase_status_label(pub: Dictionary) -> void:
	var tt := ThemeManager.get_table_theme()
	var coral: Color = tt["coral"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])
	var success: Color = tt.get("success", tt["accent"])

	var pending_win := int(pub.get("pending_winner_id", -1))
	var current_pid := int(pub.get("current_player_id", -1))
	var is_finished := bool(pub.get("is_finished", false))

	var msg := ""
	var col: Color = sec_col

	if is_finished:
		var wid := int(pub.get("winner_id", -1))
		msg = "Match complete — You win" if wid == _controller.local_player_id else "Match complete — %s wins" % _controller.get_player_name(wid)
		col = success
	elif _controller.is_bluff_reveal_active():
		msg = "Resolving challenge"
		col = coral
	elif not _transient_phase_text.is_empty():
		msg = _transient_phase_text
		col = coral if _transient_phase_text == "Bluff challenged" else text_col
	elif pending_win != -1:
		if pending_win == _controller.local_player_id:
			msg = "Waiting on opponents"
			col = sec_col
		else:
			msg = "Bluff check — %s played last cards" % _controller.get_player_name(pending_win)
			col = coral if _controller.can_player_call_bluff(_controller.local_player_id) else sec_col
	elif _controller.is_human_turn():
		msg = "Your turn — Free lead" if _controller.is_free_rank_lead() else "Your turn"
		col = text_col
	else:
		msg = "Waiting for %s" % _controller.get_player_name(current_pid)
		col = sec_col

	_event_label.add_theme_color_override("font_color", col)
	if msg != _last_phase_status_text:
		_last_phase_status_text = msg
		_event_label.text = msg
		if not Motion.reduced_motion and is_inside_tree():
			if _phase_fade_tween != null and _phase_fade_tween.is_valid():
				_phase_fade_tween.kill()
			_event_label.modulate.a = 0.25
			_phase_fade_tween = create_tween()
			_phase_fade_tween.tween_property(_event_label, "modulate:a", 1.0, Motion.fade_duration(0.18, 0.06)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_event_label.modulate.a = 1.0


func _sync_center_pile_stack(pile_count: int) -> void:
	var visual_n := 0 if pile_count <= 0 else clampi(pile_count, 1, MAX_PILE_VISUAL_CARDS)
	if visual_n == _last_pile_visual_count and _pile_card_nodes.size() == visual_n:
		return
	_last_pile_visual_count = visual_n

	if visual_n == 0:
		for child in _pile_stack_ctrl.get_children():
			child.queue_free()
		_pile_card_nodes.clear()
		return

	if _pile_card_nodes.size() > visual_n:
		for child in _pile_stack_ctrl.get_children():
			child.queue_free()
		_pile_card_nodes.clear()

	var base_center := _pile_stack_ctrl.custom_minimum_size * 0.5
	var start_idx := _pile_card_nodes.size()
	for i in range(start_idx, visual_n):
		var c := CardViewScene.new()
		c.interactive = false
		c.shadow_size_override = 4
		c.set_custom_card_size(Vector2(66.0, 92.0), 12)
		c.set_face_down(true)
		c.pivot_offset = c.card_size * 0.5
		_pile_stack_ctrl.add_child(c)
		_pile_card_nodes.append(c)

	# Explicitly apply deterministic layered offsets/rotations so pile_count >= 2 clearly fans
	for i in range(_pile_card_nodes.size()):
		var pv := _pile_card_nodes[i]
		pv.pivot_offset = pv.card_size * 0.5
		if visual_n == 1:
			pv.position = base_center - (pv.card_size * 0.5)
			pv.rotation_degrees = -1.5
		else:
			var layer_idx := i % PILE_LAYER_OFFSETS.size()
			var offset: Vector2 = PILE_LAYER_OFFSETS[layer_idx]
			pv.position = base_center - (pv.card_size * 0.5) + offset
			pv.rotation_degrees = PILE_LAYER_ANGLES[layer_idx]


func _acquire_flight_proxy(pile_size: Vector2) -> CardView:
	while not _flight_proxy_pool.is_empty():
		var pooled: CardView = _flight_proxy_pool.pop_back()
		if is_instance_valid(pooled):
			pooled.visible = true
			pooled.modulate = Color(1.0, 1.0, 1.0, 0.98)
			pooled.scale = Vector2.ONE
			pooled.rotation_degrees = 0.0
			pooled.apply_theme_colors()
			return pooled
	var proxy := CardViewScene.new()
	proxy.interactive = false
	proxy.shadow_size_override = 4
	proxy.set_custom_card_size(pile_size, 12)
	proxy.set_face_down(true)
	proxy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	proxy.pivot_offset = pile_size * 0.5
	_fx_layer.add_child(proxy)
	return proxy


func _release_flight_proxy(proxy: CardView) -> void:
	_active_flight_proxies.erase(proxy)
	if not is_instance_valid(proxy):
		return
	if proxy.has_meta("_flight_tw"):
		var tw_var: Variant = proxy.get_meta("_flight_tw")
		if tw_var is Tween and (tw_var as Tween).is_valid():
			(tw_var as Tween).kill()
		proxy.remove_meta("_flight_tw")
	if _flight_proxy_pool.size() < MAX_FLIGHT_POOL:
		proxy.visible = false
		_flight_proxy_pool.append(proxy)
	else:
		proxy.queue_free()


func _recycle_all_flight_proxies() -> void:
	var copy := _active_flight_proxies.duplicate()
	for proxy in copy:
		_release_flight_proxy(proxy)
	_active_flight_proxies.clear()


func _destroy_flight_proxies() -> void:
	for proxy in _active_flight_proxies:
		if is_instance_valid(proxy):
			if proxy.has_meta("_flight_tw"):
				var tw_var: Variant = proxy.get_meta("_flight_tw")
				if tw_var is Tween and (tw_var as Tween).is_valid():
					(tw_var as Tween).kill()
			proxy.queue_free()
	_active_flight_proxies.clear()
	for pooled in _flight_proxy_pool:
		if is_instance_valid(pooled):
			pooled.queue_free()
	_flight_proxy_pool.clear()


func _spawn_flying_cards(from_pid: int, visual_count: int) -> void:
	var origins: Array[Dictionary] = []
	if from_pid == _controller.local_player_id and not _pending_flight_origins.is_empty():
		origins = _pending_flight_origins.duplicate()
		_pending_flight_origins.clear()
	else:
		var seat_center := _get_seat_origin_global(from_pid)
		var count := mini(maxi(visual_count, 0), 4)
		for i in range(count):
			var spread_x := (float(i) - float(count - 1) * 0.5) * 10.0
			origins.append({
				"pos": seat_center + Vector2(spread_x, 0.0),
				"size": Vector2(40.0, 56.0),
				"rot": lerpf(-8.0, 8.0, float(i) / float(maxi(1, count - 1))) if count > 1 else 0.0,
			})

	if Motion.reduced_motion or not is_inside_tree() or origins.is_empty():
		return

	var pile_size := Vector2(66.0, 92.0)
	var dest_center := _pile_stack_ctrl.get_global_rect().get_center()
	var base_pile_idx := maxi(0, _pile_card_nodes.size() - origins.size())

	for i in range(origins.size()):
		var orig: Dictionary = origins[i]
		var start_center: Vector2 = orig["pos"]
		var start_sz: Vector2 = orig["size"]
		var start_rot := float(orig["rot"])
		var layer_idx := (base_pile_idx + i) % PILE_LAYER_OFFSETS.size()
		var land_offset: Vector2 = PILE_LAYER_OFFSETS[layer_idx]
		var target_pos := dest_center + land_offset - pile_size * 0.5
		var target_rot: float = PILE_LAYER_ANGLES[layer_idx]

		var proxy := _acquire_flight_proxy(pile_size)
		proxy.pivot_offset = pile_size * 0.5
		proxy.global_position = start_center - pile_size * 0.5
		proxy.scale = Vector2(start_sz.x / pile_size.x, start_sz.y / pile_size.y)
		proxy.rotation_degrees = start_rot + randf_range(-4.0, 4.0)
		proxy.modulate = Color(1.0, 1.0, 1.0, 0.98)
		_active_flight_proxies.append(proxy)

		var tw := create_tween()
		proxy.set_meta("_flight_tw", tw)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if i > 0:
			tw.tween_interval(float(i) * FLIGHT_STAGGER_SEC)
		tw.tween_property(proxy, "global_position", target_pos, Motion.DUR_CARD_MOVE)
		tw.parallel().tween_property(proxy, "scale", Vector2.ONE, Motion.DUR_CARD_MOVE)
		tw.parallel().tween_property(proxy, "rotation_degrees", target_rot, Motion.DUR_CARD_MOVE)
		tw.tween_callback(func() -> void: _release_flight_proxy(proxy))


func _get_seat_origin_global(pid: int) -> Vector2:
	if pid == _controller.local_player_id:
		var hr := _hand_scroll.get_global_rect()
		return hr.get_center()
	if _opponent_badges.has(pid):
		var pill: Control = _opponent_badges[pid]["pill"]
		return pill.get_global_rect().get_center()
	return Vector2(size.x * 0.5, 64.0)


static func compute_hand_layout(tray_w: float, count: int) -> Dictionary:
	var safe_w := maxf(tray_w, 100.0)
	if count <= 0:
		return {"step": 0.0, "start_x": 0.0, "content_w": safe_w, "needs_scroll": false}
	if count == 1:
		return {
			"step": 0.0,
			"start_x": maxf(HAND_H_PAD, (safe_w - HAND_CARD_W) * 0.5),
			"content_w": maxf(safe_w, HAND_CARD_W + HAND_H_PAD * 2.0),
			"needs_scroll": false,
		}
	var inner_w := maxf(safe_w - HAND_H_PAD * 2.0, HAND_CARD_W)
	var max_step := 74.0 if count <= 5 else 54.0
	var raw_step := (inner_w - HAND_CARD_W) / float(count - 1)
	var step := clampf(raw_step, MIN_READABLE_STEP, max_step)
	var span_w := HAND_CARD_W + step * float(count - 1)
	var needs_scroll := span_w > inner_w + 0.5
	var content_w := (span_w + HAND_H_PAD * 2.0) if needs_scroll else safe_w
	var start_x := HAND_H_PAD if needs_scroll else (safe_w - span_w) * 0.5
	return {
		"step": step,
		"start_x": start_x,
		"content_w": content_w,
		"needs_scroll": needs_scroll,
	}


func _refresh_hand_tray(allow_reflow_anim: bool = true) -> void:
	var hand := _controller.get_human_hand()
	if _sort_by_suit:
		hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["suit"]) != int(b["suit"]):
				return int(a["suit"]) < int(b["suit"])
			if int(a["rank"]) != int(b["rank"]):
				return int(a["rank"]) < int(b["rank"])
			return int(a["instance_id"]) < int(b["instance_id"])
		)
	else:
		hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["rank"]) != int(b["rank"]):
				return int(a["rank"]) < int(b["rank"])
			if int(a["suit"]) != int(b["suit"]):
				return int(a["suit"]) < int(b["suit"])
			return int(a["instance_id"]) < int(b["instance_id"])
		)

	var valid_ids: Dictionary = {}
	var new_order: Array[int] = []
	for c in hand:
		var iid_val := int(c["instance_id"])
		valid_ids[iid_val] = true
		new_order.append(iid_val)

	var pruned: Array[int] = []
	for sid in _selected_ids:
		if valid_ids.has(sid):
			pruned.append(sid)
	_selected_ids = pruned

	var had_existing := not _hand_views.is_empty()

	# Remove cards no longer in hand
	var removed_ids: Array[int] = []
	for old_id_var in _hand_views.keys():
		var old_id := int(old_id_var)
		if not valid_ids.has(old_id):
			removed_ids.append(old_id)
	for rid in removed_ids:
		var old_cv := _hand_views[rid] as CardView
		_hand_views.erase(rid)
		if is_instance_valid(old_cv):
			old_cv.queue_free()

	# Add new cards and reorder existing ones cleanly for smooth reflow
	for i in range(hand.size()):
		var c_dict := hand[i]
		var iid := int(c_dict["instance_id"])
		var cv: CardView = null
		if _hand_views.has(iid) and is_instance_valid(_hand_views[iid]):
			cv = _hand_views[iid] as CardView
			cv.set_card_data(iid, int(c_dict["rank"]), int(c_dict["suit"]))
			cv.set_selected(_selected_ids.has(iid), false)
		else:
			cv = CardViewScene.new()
			cv.setup_from_dict(c_dict, true, false)
			cv.set_selected(_selected_ids.has(iid), false)
			cv.card_pressed.connect(_on_card_tapped)
			cv.set_meta("_just_spawned", true)
			_hand_hbox.add_child(cv)
			_hand_views[iid] = cv
			if had_existing and not Motion.reduced_motion and is_inside_tree():
				cv.modulate.a = 0.0
				var ftw := cv.create_tween()
				ftw.tween_property(cv, "modulate:a", 1.0, Motion.fade_duration(0.20, 0.08)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_hand_hbox.move_child(cv, i)

	_last_hand_order_ids = new_order
	var n := hand.size()
	var card_word := "card" if n == 1 else "cards"
	_hand_count_label.text = "%d %s" % [n, card_word]
	_clear_sel_btn.visible = not _selected_ids.is_empty()

	_layout_hand_cards(allow_reflow_anim and had_existing)
	if not had_existing:
		call_deferred("_layout_hand_cards", false)


func _layout_hand_cards(animate: bool) -> void:
	if _controller == null or _hand_scroll == null or _hand_hbox == null:
		return
	var n := _last_hand_order_ids.size()
	var tray_w := _hand_scroll.size.x
	if tray_w < 100.0:
		tray_w = 742.0
	var layout := compute_hand_layout(tray_w, n)
	var step := float(layout["step"])
	var start_x := float(layout["start_x"])
	var content_w := float(layout["content_w"])
	var needs_scroll := bool(layout["needs_scroll"])

	_hand_hbox.custom_minimum_size = Vector2(content_w, 118.0)
	if not needs_scroll:
		_hand_scroll.scroll_horizontal = 0

	var use_fan := n >= 3 and n <= 16
	var reflow_dur := 0.25 if animate else 0.0
	for i in range(n):
		var iid := _last_hand_order_ids[i]
		if not _hand_views.has(iid) or not is_instance_valid(_hand_views[iid]):
			continue
		var cv := _hand_views[iid] as CardView
		var target_pos := Vector2(start_x + float(i) * step, HAND_CARD_TOP_Y)
		var target_angle := 0.0
		if use_fan:
			target_angle = lerpf(-4.0, 4.0, float(i) / float(maxi(1, n - 1)))
		if cv.has_meta("_just_spawned"):
			cv.remove_meta("_just_spawned")
			cv.animate_to_layout(target_pos, target_angle, 0.0)
		else:
			cv.animate_to_layout(target_pos, target_angle, reflow_dur)


func _refresh_action_buttons(pub: Dictionary) -> void:
	var is_my_turn := _controller.is_human_turn()
	var is_reveal := _controller.is_bluff_reveal_active()
	var is_free := _controller.is_free_rank_lead()
	var max_cards := _controller.config.max_cards_per_turn if _controller.config != null else 4
	var sel_count := _selected_ids.size()
	var pending_win := int(pub.get("pending_winner_id", -1))
	var can_play := (not _is_action_pending) and is_my_turn and (not is_reveal) and sel_count > 0 and sel_count <= max_cards and pending_win == -1

	_play_btn.disabled = not can_play
	var active_rank := int(pub.get("current_declared_rank", 0))
	if active_rank == 0 and _controller.config != null and _controller.config.uses_sequential_ranks() and not is_reveal:
		active_rank = int(pub.get("sequential_next_rank", 1))
	if is_reveal or is_free or active_rank == 0:
		_play_btn.text = "PLAY (%d)" % sel_count if (sel_count > 0 and not is_reveal) else "PLAY"
	else:
		var rname := CardData.rank_name(active_rank)
		_play_btn.text = "PLAY %d× %s" % [sel_count, rname] if sel_count > 0 else "SELECT %s" % rname

	_pass_btn.disabled = _is_action_pending or (not _controller.can_player_pass(_controller.local_player_id))
	var can_call := (not _is_action_pending) and _controller.can_player_call_bluff(_controller.local_player_id)
	_call_bluff_btn.disabled = not can_call
	_clear_sel_btn.visible = not _selected_ids.is_empty()


func _begin_action_lock() -> void:
	_is_action_pending = true
	if _action_lock_timer != null:
		_action_lock_timer.start(0.90 if _controller.is_lan_mode else 0.45)


func _clear_action_pending() -> void:
	_is_action_pending = false
	if _action_lock_timer != null and not _action_lock_timer.is_stopped():
		_action_lock_timer.stop()


func _on_card_tapped(instance_id: int) -> void:
	if _is_action_pending or _controller.is_bluff_reveal_active() or _rank_picker_anchor.visible:
		return
	if not _controller.is_human_turn():
		return
	var pub := _controller.get_public_state()
	if int(pub.get("pending_winner_id", -1)) != -1:
		return

	var max_cards := _controller.config.max_cards_per_turn if _controller.config != null else 4
	if _selected_ids.has(instance_id):
		_selected_ids.erase(instance_id)
	else:
		if _selected_ids.size() >= max_cards:
			_set_transient_phase_status("Select up to %d cards" % max_cards, 1.4)
			_sfx.play_sfx("pass")
			return
		_selected_ids.append(instance_id)

	_sfx.play_sfx("select", 10)
	if _hand_views.has(instance_id):
		(_hand_views[instance_id] as CardView).set_selected(_selected_ids.has(instance_id), true)
	_refresh_action_buttons(pub)


func _on_play_pressed() -> void:
	if _is_action_pending or _selected_ids.is_empty() or not _controller.is_human_turn():
		return
	if _controller.is_free_rank_lead():
		_open_rank_picker()
		return

	var pub := _controller.get_public_state()
	var target_rank := int(pub.get("current_declared_rank", 0))
	if target_rank == 0 and _controller.config != null and _controller.config.uses_sequential_ranks():
		target_rank = int(pub.get("sequential_next_rank", 1))
	_submit_human_play(target_rank)


func _open_rank_picker() -> void:
	for rb in _rank_picker_buttons:
		rb.release_focus()
		rb.button_pressed = false
	_refresh_rank_picker_styles(ThemeManager.get_table_theme())
	Motion.open_modal(_rank_picker_anchor, _rank_picker_panel, Motion.DUR_MODAL_ENTER)
	_sfx.play_sfx("select", 8)


func _collapse_rank_picker() -> void:
	if _rank_picker_anchor != null and _rank_picker_anchor.visible:
		Motion.close_modal(_rank_picker_anchor, _rank_picker_panel, Callable(), Motion.DUR_MODAL_EXIT)


func _refresh_rank_picker_styles(tt: Dictionary) -> void:
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var accent: Color = tt["accent"]
	var accent_deep: Color = tt.get("accent_deep", accent)
	var on_accent: Color = tt.get("text_on_accent", Color.WHITE)
	var text_col: Color = tt["text_primary"]
	var border_std: Color = tt.get("border", Color(1.0, 1.0, 1.0, 0.07))
	var border_violet: Color = tt.get("border_violet", accent)
	var base_bg := elevated.lerp(surface, 0.12)
	var focus_sb := ThemeManager.make_stylebox(elevated, accent, 999, 2, 4)
	var press_sb := ThemeManager.make_stylebox(accent_deep, border_violet, 999, 1, 4)
	for rb in _rank_picker_buttons:
		ThemeManager.style_button(rb, base_bg, border_std, text_col, 999, 1, 2)
		rb.add_theme_stylebox_override("focus", focus_sb)
		rb.add_theme_stylebox_override("pressed", press_sb)
		rb.add_theme_color_override("font_pressed_color", on_accent)


func _on_rank_picker_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _rank_picker_panel.get_global_rect().has_point(event.global_position):
			_collapse_rank_picker()


func _on_rank_chosen(rank: int) -> void:
	if _is_action_pending:
		return
	_collapse_rank_picker()
	_submit_human_play(rank)


func _submit_human_play(declared_rank: int) -> void:
	if _is_action_pending:
		return
	var ids_copy: Array[int] = _selected_ids.duplicate()
	_pending_flight_origins.clear()
	for iid in ids_copy:
		if _hand_views.has(iid) and is_instance_valid(_hand_views[iid]):
			var cv := _hand_views[iid] as CardView
			_pending_flight_origins.append({
				"pos": cv.get_body_global_center(),
				"size": cv.card_size,
				"rot": cv.get_body_rotation_degrees(),
			})
	_begin_action_lock()
	var res := _controller.request_play(_controller.local_player_id, ids_copy, declared_rank)
	if not res.get("ok", false):
		_clear_action_pending()
		_pending_flight_origins.clear()
		_event_label.text = str(res.get("error", "Illegal play"))
		_sfx.play_sfx("pass")
		_refresh_action_buttons(_controller.get_public_state())
		return
	_clear_selection()
	_refresh_action_buttons(_controller.get_public_state())


func _on_pass_pressed() -> void:
	if _is_action_pending:
		return
	_clear_selection()
	_begin_action_lock()
	var res := _controller.request_pass(_controller.local_player_id)
	if not res.get("ok", false):
		_clear_action_pending()
		_event_label.text = str(res.get("error", "Cannot pass"))
		_refresh_action_buttons(_controller.get_public_state())


func _on_call_bluff_pressed() -> void:
	if _is_action_pending:
		return
	_clear_selection()
	_begin_action_lock()
	var res := _controller.request_call_bluff(_controller.local_player_id)
	if not res.get("ok", false):
		_clear_action_pending()
		_event_label.text = str(res.get("error", "Cannot call bluff"))
		_refresh_action_buttons(_controller.get_public_state())


func _kill_reveal_flip_tweens() -> void:
	for tw in _reveal_flip_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_reveal_flip_tweens.clear()


func _show_table_toast(msg: String, kind: String = "info", hold_sec: float = 1.8) -> void:
	if _table_toast_banner != null:
		_table_toast_banner.show_toast(msg, kind, hold_sec)


func _show_reveal_strip(res: Dictionary) -> void:
	_kill_reveal_flip_tweens()
	for child in _reveal_cards_hbox.get_children():
		child.queue_free()

	var cards: Array = res.get("revealed_cards", [])
	var declared := int(res.get("declared_rank", 1))
	var was_bluff := bool(res.get("was_bluff", false))
	_last_reveal_was_bluff = was_bluff
	var outcome := _controller.format_bluff_outcome(res)
	var tt := ThemeManager.get_table_theme()
	var surface: Color = tt["bg_surface"]
	var text_col: Color = tt["text_primary"]
	var crimson: Color = tt.get("crimson", tt["coral"])
	var success: Color = tt.get("success", tt["accent"])
	var cyan: Color = tt.get("cyan", success)
	var trim_col: Color = crimson if was_bluff else success

	_reveal_banner_label.text = "CAUGHT LYING!" if was_bluff else "TRUTHFUL PLAY!"
	_reveal_banner_label.add_theme_color_override("font_color", crimson if was_bluff else success)
	_reveal_outcome_label.text = str(outcome["event_text"])
	_reveal_outcome_label.add_theme_color_override("font_color", text_col)

	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	var panel_sb := ThemeManager.make_stylebox(solid_modal, Color(trim_col.r, trim_col.g, trim_col.b, 0.65), 22, 2, 18, Vector2(0, 8))
	panel_sb.shadow_color = Color(trim_col.r, trim_col.g, trim_col.b, 0.22)
	_reveal_strip_panel.add_theme_stylebox_override("panel", panel_sb)
	var pill_tint := surface.lerp(trim_col if was_bluff else cyan, 0.14)
	_reveal_outcome_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(pill_tint, Color(trim_col.r, trim_col.g, trim_col.b, 0.34), 999, 1, 0))

	_center_focal_vbox.visible = false
	var reduced := Motion.reduced_motion

	for i in range(cards.size()):
		var c: Dictionary = cards[i]
		var fan_offset := lerpf(-4.0, 4.0, float(i) / float(maxi(1, cards.size() - 1))) if cards.size() > 1 else 0.0
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(76.0, 102.0)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reveal_cards_hbox.add_child(slot)

		var vp := SubViewport.new()
		vp.size = Vector2i(76, 102)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.gui_disable_input = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE if reduced else SubViewport.UPDATE_ALWAYS
		slot.add_child(vp)

		var card_view := CardViewScene.new()
		card_view.shadow_size_override = 2
		card_view.setup_from_dict(c, false, not reduced)
		card_view.set_compact_mode(true)
		card_view.set_lie_highlight(int(c.get("rank", -1)) != declared)
		card_view.position = Vector2(5.0, 5.0)
		vp.add_child(card_view)

		var tex_rect := TextureRect.new()
		tex_rect.size = Vector2(76.0, 102.0)
		tex_rect.pivot_offset = Vector2(38.0, 51.0)
		tex_rect.rotation_degrees = fan_offset
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.texture = vp.get_texture()
		var mat := ShaderMaterial.new()
		mat.shader = CardFlipShader
		mat.set_shader_parameter("flip_progress", 1.0 if reduced else 0.0)
		mat.set_shader_parameter("perspective_strength", 0.18)
		tex_rect.material = mat
		slot.add_child(tex_rect)

		if reduced:
			tex_rect.modulate.a = 0.0
			var ftw := create_tween()
			_reveal_flip_tweens.append(ftw)
			ftw.tween_property(tex_rect, "modulate:a", 1.0, Motion.fade_duration(0.08, 0.08))
		else:
			var swapped := {"done": false}
			var tw := create_tween()
			_reveal_flip_tweens.append(tw)
			if i > 0:
				tw.tween_interval(float(i) * REVEAL_FLIP_STAGGER_SEC)
			tw.tween_method(func(p: float) -> void:
				mat.set_shader_parameter("flip_progress", p)
				if p >= 0.5 and not bool(swapped["done"]):
					swapped["done"] = true
					card_view.set_face_down(false)
			, 0.0, 1.0, REVEAL_FLIP_DUR_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			tw.tween_callback(func() -> void:
				if is_instance_valid(vp):
					vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			)

	_reveal_modal_container.visible = true
	Motion.open_modal(_reveal_backdrop_overlay, _reveal_strip_panel, Motion.DUR_MODAL_ENTER)


func _hide_reveal_strip(on_closed: Callable = Callable()) -> void:
	_kill_reveal_flip_tweens()
	if _reveal_backdrop_overlay == null or not _reveal_backdrop_overlay.visible:
		_center_focal_vbox.visible = true
		if on_closed.is_valid():
			on_closed.call()
		return
	Motion.close_modal(_reveal_backdrop_overlay, _reveal_strip_panel, func() -> void:
		for child in _reveal_cards_hbox.get_children():
			child.queue_free()
		_reveal_modal_container.visible = false
		_center_focal_vbox.visible = true
		if on_closed.is_valid():
			on_closed.call()
	, Motion.DUR_MODAL_EXIT)


func _begin_reveal_exit_and_sweep() -> void:
	var loser_id := int(_pending_penalty_sweep.get("loser_id", -1))
	var picked_count := int(_pending_penalty_sweep.get("count", 0))
	_pending_penalty_sweep.clear()
	if loser_id < 0 or picked_count <= 0 or Motion.reduced_motion or not is_inside_tree():
		_hide_reveal_strip(func() -> void: _finish_penalty_sweep_sync(loser_id, picked_count))
		return
	# Launch sweep only AFTER RevealStripPanel finishes closing so cards never fly over the heading
	_hide_reveal_strip(func() -> void:
		if not is_inside_tree():
			return
		var vis_n := clampi(picked_count, 2, 5)
		_spawn_penalty_sweep(loser_id, vis_n)
		var sweep_wait := Motion.DUR_CARD_MOVE + SWEEP_STAGGER_SEC * float(maxi(0, vis_n - 1)) + 0.04
		if _sweep_sync_timer != null:
			_sweep_sync_timer.set_meta("_last_loser", loser_id)
			_sweep_sync_timer.set_meta("_last_count", picked_count)
			_sweep_sync_timer.start(sweep_wait)
		else:
			_finish_penalty_sweep_sync(loser_id, picked_count)
	)


func _spawn_penalty_sweep(loser_id: int, visual_count: int) -> void:
	if not is_inside_tree() or visual_count <= 0:
		return
	var pile_size := Vector2(66.0, 92.0)
	var start_center := _pile_stack_ctrl.get_global_rect().get_center()
	var dest_center := _get_seat_origin_global(loser_id)
	var target_scale := Vector2.ONE if loser_id == _controller.local_player_id else Vector2(0.56, 0.56)

	for i in range(visual_count):
		var proxy := _acquire_flight_proxy(pile_size)
		proxy.pivot_offset = pile_size * 0.5
		var spread := (float(i) - float(visual_count - 1) * 0.5) * 9.0
		proxy.global_position = start_center + Vector2(spread, 0.0) - pile_size * 0.5
		proxy.scale = Vector2.ONE
		proxy.rotation_degrees = lerpf(-10.0, 10.0, float(i) / float(maxi(1, visual_count - 1)))
		proxy.modulate = Color(1.0, 1.0, 1.0, 0.96)
		_active_flight_proxies.append(proxy)

		var tw := create_tween()
		proxy.set_meta("_flight_tw", tw)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if i > 0:
			tw.tween_interval(float(i) * SWEEP_STAGGER_SEC)
		tw.tween_property(proxy, "global_position", dest_center - pile_size * 0.5, Motion.DUR_CARD_MOVE)
		tw.parallel().tween_property(proxy, "scale", target_scale, Motion.DUR_CARD_MOVE)
		tw.parallel().tween_property(proxy, "rotation_degrees", randf_range(-10.0, 10.0), Motion.DUR_CARD_MOVE)
		tw.tween_callback(func() -> void: _release_flight_proxy(proxy))


func _finish_penalty_sweep_sync(override_loser: int = -1, override_count: int = 0) -> void:
	var loser_id := override_loser
	var picked := override_count
	if loser_id < 0 and _sweep_sync_timer != null and _sweep_sync_timer.has_meta("_last_loser"):
		loser_id = int(_sweep_sync_timer.get_meta("_last_loser"))
		picked = int(_sweep_sync_timer.get_meta("_last_count", 0))
		_sweep_sync_timer.remove_meta("_last_loser")
		_sweep_sync_timer.remove_meta("_last_count")

	_suppress_hand_sync_during_reveal = false
	_display_hand_counts_snapshot.clear()
	var pub := _controller.get_public_state()
	if pub.has("hand_counts"):
		_last_known_hand_counts = (pub["hand_counts"] as Dictionary).duplicate(true)
	_refresh_opponent_badges()
	_refresh_hand_tray(true)
	_refresh_action_buttons(pub)

	if loser_id >= 0 and picked > 0:
		var cw := "card" if picked == 1 else "cards"
		if loser_id == _controller.local_player_id:
			_show_table_toast("You picked up %d %s" % [picked, cw], "danger", 1.8)
		else:
			_show_table_toast("%s picked up %d %s" % [_controller.get_player_name(loser_id), picked, cw], "info", 1.6)


func _show_match_over(winner_id: int, stats: Dictionary) -> void:
	var tt := ThemeManager.get_table_theme()
	var winner_name := _controller.get_player_name(winner_id)
	var is_local_winner := (winner_id == _controller.local_player_id)
	_winner_label.text = "You Win!" if is_local_winner else "%s Wins!" % winner_name
	_winner_label.add_theme_color_override("font_color", tt["accent"] if is_local_winner else tt["text_primary"])

	_stats_label.text = "Turns: %d   •   Bluffs Caught: %d   •   Successful Bluffs: %d   •   False Calls: %d" % [
		int(stats.get("turns_played", 0)),
		int(stats.get("bluffs_caught", 0)),
		int(stats.get("successful_bluffs", 0)),
		int(stats.get("false_bluff_calls", 0)),
	]

	if _controller.is_lan_mode:
		_back_to_hub_btn.text = "Leave Room"
		if NetworkManager.is_host:
			_rematch_btn.text = "Return to Lobby"
			_rematch_btn.disabled = false
		else:
			_rematch_btn.text = "Waiting for Host"
			_rematch_btn.disabled = true
	else:
		_rematch_btn.text = "Rematch"
		_rematch_btn.disabled = false
		_back_to_hub_btn.text = "Back to Hub"

	Motion.open_modal(_match_over_overlay, _modal_panel, Motion.DUR_MODAL_ENTER)


func _pop_control(ctrl: Control) -> void:
	if ctrl == null or not is_inside_tree():
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.scale = Vector2(0.88, 0.88)
	ctrl.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.18)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.14)


func _on_clear_selection() -> void:
	_clear_selection()
	_sfx.play_sfx("select", 6)
	_refresh_action_buttons(_controller.get_public_state())


func _clear_selection() -> void:
	_selected_ids.clear()
	_collapse_rank_picker()
	for view in _hand_views.values():
		(view as CardView).set_selected(false, false)
	_clear_sel_btn.visible = false


func _on_toggle_sort() -> void:
	_sort_by_suit = not _sort_by_suit
	_sort_btn.text = "Sort: Suit" if _sort_by_suit else "Sort: Rank"
	_sfx.play_sfx("select", 8)
	_refresh_hand_tray(true)


func _on_cycle_theme() -> void:
	var list := ThemeManager.get_table_themes()
	if list.is_empty():
		return
	var idx := 0
	for i in range(list.size()):
		if str(list[i]["id"]) == ThemeManager.current_table_theme_id:
			idx = i
			break
	var next_id := str(list[(idx + 1) % list.size()]["id"])
	ThemeManager.set_table_theme(next_id)
	_sfx.play_sfx("select", 8)


func _on_toggle_mute() -> void:
	ThemeManager.set_sound_muted(not ThemeManager.sound_muted)
	ThemeManager.vibrate_tap(8)
	if not ThemeManager.sound_muted:
		_sfx.play_sfx("select")


func _update_mute_label() -> void:
	_mute_btn.text = "Muted" if ThemeManager.sound_muted else "SFX"


func _on_rematch_pressed() -> void:
	_sfx.play_sfx("select", 10)
	if _controller.is_lan_mode:
		if NetworkManager.is_host:
			NetworkManager.return_to_lobby()
	else:
		_start_new_match()


func _handle_back_action() -> void:
	if _leave_overlay != null and _leave_overlay.visible:
		_close_leave_modal()
		return
	if _rank_picker_anchor != null and _rank_picker_anchor.visible:
		_collapse_rank_picker()
		return
	_on_exit_requested()


func _on_exit_requested() -> void:
	var pub := _controller.get_public_state() if _controller != null else {}
	if _match_over_overlay.visible or bool(pub.get("is_finished", false)):
		_on_back_to_hub()
		return
	_open_leave_modal()


func _open_leave_modal() -> void:
	_leave_title_label.text = "Leave match?"
	if _controller != null and _controller.is_lan_mode:
		if NetworkManager.is_host:
			_leave_desc_label.text = "Leaving will close the room for all connected players."
		else:
			_leave_desc_label.text = "A bot will take over your seat in this match."
	else:
		_leave_desc_label.text = "Your current game progress will be lost."
	Motion.open_modal(_leave_overlay, _leave_panel, Motion.DUR_MODAL_ENTER)
	_sfx.play_sfx("select", 8)


func _close_leave_modal() -> void:
	if _leave_overlay != null and _leave_overlay.visible:
		Motion.close_modal(_leave_overlay, _leave_panel, Callable(), Motion.DUR_MODAL_EXIT)
		_sfx.play_sfx("select", 6)


func _on_leave_overlay_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _leave_panel.get_global_rect().has_point(event.global_position):
			_close_leave_modal()


func _on_back_to_hub() -> void:
	_sfx.play_sfx("pass", 8)
	if NetworkManager.session_mode != NetworkManager.SessionMode.OFFLINE_BOTS:
		NetworkManager.leave_room()
	get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")
