extends Control
## Native phone-first Bluff table (960x440 baseline): perimeter arc seating,
## procedural oval tabletop + center drop ring, large tappable cards, and right-hand thumb cluster.

const CardViewScene := preload("res://games/bluff/ui/CardView.gd")
const UiIconScene := preload("res://hub/ui/UiIcon.gd")
const ToastBannerScene := preload("res://hub/ui/ToastBanner.gd")
const CardFlipShader := preload("res://games/bluff/shaders/card_flip.gdshader")
const MAX_PILE_VISUAL_CARDS := 8
const HAND_H_PAD := 16.0
const HAND_CARD_W := 68.0
const HAND_CARD_TOP_Y := 2.0
const MIN_READABLE_STEP := 34.0
const FLIGHT_STAGGER_SEC := 0.080
const SWEEP_STAGGER_SEC := 0.100
const REVEAL_FLIP_STAGGER_SEC := 0.105
const REVEAL_FLIP_DUR_SEC := 0.30
const MAX_HISTORY_ENTRIES := 25
const PREVIEW_CARD_SIZE := Vector2(116.0, 164.0)

enum SortMode { RANK, SUIT, DEAL }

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

class SeatHaloRing extends Control:
	var halo_color: Color = Color("#FF5A36")
	var blend: float = 0.0:
		set(v):
			blend = clampf(v, 0.0, 1.0)
			visible = blend > 0.01
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if blend <= 0.01:
			return
		var c := size * 0.5
		var base_r := minf(size.x, size.y) * 0.5
		var r1 := base_r - 1.5
		var r2 := base_r + 2.8 * blend
		draw_arc(c, r1, 0.0, TAU, 28, Color(halo_color.r, halo_color.g, halo_color.b, 0.58 * blend), 1.6, true)
		draw_arc(c, r2, 0.0, TAU, 28, Color(halo_color.r, halo_color.g, halo_color.b, 0.22 * blend), 1.2, true)

@onready var _background: ColorRect = $Background
@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _stage_root: Control = $SafeMargin/StageRoot
@onready var _top_bar_hbox: HBoxContainer = $SafeMargin/StageRoot/TopBarHBox
@onready var _info_cluster_pill: PanelContainer = $SafeMargin/StageRoot/TopBarHBox/InfoClusterPill
@onready var _match_info_label: Label = $SafeMargin/StageRoot/TopBarHBox/InfoClusterPill/InfoMargin/MatchInfoLabel
@onready var _top_center_toast_slot: CenterContainer = $SafeMargin/StageRoot/TopBarHBox/TopCenterToastSlot
@onready var _table_toast_banner: ToastBannerScene = $SafeMargin/StageRoot/TopBarHBox/TopCenterToastSlot/TableToastBanner
@onready var _fps_pill: PanelContainer = $SafeMargin/StageRoot/TopBarHBox/FpsPill
@onready var _fps_label: Label = $SafeMargin/StageRoot/TopBarHBox/FpsPill/FpsMargin/FpsLabel
@onready var _controls_cluster_pill: PanelContainer = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill
@onready var _controls_hbox: HBoxContainer = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill/ControlsMargin/ControlsHBox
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
@onready var _bottom_area: Control = $SafeMargin/StageRoot/BottomArea

@onready var _reveal_backdrop_overlay: ColorRect = $RevealBackdropOverlay
@onready var _reveal_modal_container: CenterContainer = $RevealBackdropOverlay/RevealModalContainer
@onready var _reveal_strip_panel: PanelContainer = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel
@onready var _reveal_banner_label: Label = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealBannerLabel
@onready var _reveal_cards_hbox: HBoxContainer = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealCardsHBox
@onready var _reveal_outcome_pill: PanelContainer = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealOutcomePill
@onready var _reveal_outcome_label: Label = $RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealOutcomePill/RevealOutcomeMargin/RevealOutcomeLabel

@onready var _hand_zone_vbox: VBoxContainer = $SafeMargin/StageRoot/BottomArea/HandZoneVBox
@onready var _hand_tools_hbox: HBoxContainer = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox
@onready var _sort_btn: Button = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/SortButton
@onready var _clear_sel_btn: Button = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/ClearSelectionButton
@onready var _hand_count_pill: PanelContainer = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/HandCountPill
@onready var _hand_count_label: Label = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/HandCountPill/HandCountMargin/HandCountLabel
@onready var _hand_scroll: HandTrayScroller = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandScroll
@onready var _hand_hbox: Control = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandScroll/HandHBox

@onready var _thumb_cluster_vbox: VBoxContainer = $SafeMargin/StageRoot/BottomArea/ThumbClusterVBox
@onready var _call_bluff_btn: Button = $SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/CallBluffButton
@onready var _play_btn: Button = $SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/PlayButton
@onready var _pass_btn: Button = $SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/PassButton

@onready var _fx_layer: Control = $FxLayer
@onready var _rank_picker_anchor: ColorRect = $RankPickerAnchor
@onready var _rank_center: CenterContainer = $RankPickerAnchor/RankCenter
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

var _sort_mode: int = SortMode.RANK
var _deal_seq_map: Dictionary = {}
var _next_deal_seq: int = 0
var _match_rule_preset: int = BluffConfig.RulePreset.INDIAN_FREE_RANK
var _match_deck_count: int = 1
var _match_player_count: int = 4

var _is_action_pending: bool = false
var _action_lock_timer: Timer = null
var _pending_flight_origins: Array[Dictionary] = []
var _active_flight_proxies: Array[CardView] = []
var _flight_proxy_pool: Array[CardView] = []
const MAX_FLIGHT_POOL := 8
const MAX_REVEAL_POOL := 6
const REVEAL_VP_SIZE := Vector2i(84, 114)
const REVEAL_SUPERSAMPLE := 3
var _last_hand_order_ids: Array[int] = []
var _was_bluff_reveal: bool = false
var _suppressed_statuses: Dictionary = {}
var _last_known_hand_counts: Dictionary = {}
var _display_hand_counts_snapshot: Dictionary = {}
var _suppress_hand_sync_during_reveal: bool = false
var _pending_penalty_sweep: Dictionary = {}
var _sweep_sync_timer: Timer = null
var _reveal_flip_tweens: Array[Tween] = []
var _reveal_pool_holder: Control = null
var _reveal_pool: Array[Dictionary] = []
var _reveal_active_slots: Array[Dictionary] = []
var _reveal_alloc_count: int = 0
var _reveal_panel_sb: StyleBoxFlat = null
var _reveal_outcome_sb: StyleBoxFlat = null
var _p_phase_pill_sb: StyleBoxFlat = null
var _p_sel_pill_sb: StyleBoxFlat = null
var _last_reveal_was_bluff: bool = true
var _last_nonzero_rank: int = 1

var _transient_phase_text: String = ""
var _transient_phase_timer: Timer = null
var _last_phase_status_text: String = ""
var _phase_fade_tween: Tween = null

# Dual-orientation Portrait 5-Zone Shell (Phase M1)
var _is_portrait: bool = false
var _layout_initialized: bool = false
var _last_layout_vp: Vector2 = Vector2(412.0, 915.0)
var _flip_seq: int = 0
var _portrait_shell: VBoxContainer = null
var _p_zone1: HBoxContainer = null
var _p_back_slot: CenterContainer = null
var _p_info_slot: CenterContainer = null
var _p_history_slot: CenterContainer = null
var _p_mute_slot: CenterContainer = null
var _p_theme_slot: CenterContainer = null
var _p_hub_icon: UiIconScene = null
var _p_history_icon: UiIconScene = null
var _p_mute_icon: UiIconScene = null
var _p_theme_icon: UiIconScene = null
var _history_btn: Button = null
var _p_zone2: Control = null
var _p_opp_hbox: HBoxContainer = null
var _p_opp_grid: GridContainer = null
var _p_zone3_arena: PanelContainer = null
var _p_arena_clip: Panel = null
var _p_arena_bg: ColorRect = null
var _p_toast_slot: CenterContainer = null
var _p_center_stack: VBoxContainer = null
var _p_phase_pill: PanelContainer = null
var _p_phase_lbl: Label = null
var _p_decl_pill: PanelContainer = null
var _p_decl_pill_sb: StyleBoxFlat = null
var _p_decl_prefix: Label = null
var _p_decl_rank: Label = null
var _p_pile_slot: CenterContainer = null
var _p_pile_count_lbl: Label = null
var _p_zone4: VBoxContainer = null
var _p_hand_header_left: HBoxContainer = null
var _p_hand_header_right: HBoxContainer = null
var _p_hand_title: Label = null
var _p_sel_pill: PanelContainer = null
var _p_sel_lbl: Label = null
var _p_hand_scroll_host: Control = null
var _p_fade_left: TextureRect = null
var _p_fade_right: TextureRect = null
var _p_scroll_track: Panel = null
var _p_scroll_thumb: Panel = null
var _p_zone5: VBoxContainer = null
var _p_dock_row1: HBoxContainer = null
var _p_dock_row2: HBoxContainer = null
var _bluff_grace_bar_track: ColorRect = null
var _bluff_grace_bar_fill: ColorRect = null
var _grace_continue_btn: Button = null
var _current_hand_card_size: Vector2 = Vector2(68.0, 96.0)

# Phase M2: Guidance bar, long-press preview, Declare Rank bottom sheet, Match History drawer
var _p_guidance_row: HBoxContainer = null
var _p_guidance_dot: UiIconScene = null
var _p_guidance_lbl: Label = null
var _guidance_override_text: String = ""
var _guidance_override_timer: Timer = null
var _guidance_last_text: String = ""
var _hand_scroll_tween: Tween = null

var _card_preview_cv: CardView = null
var _card_preview_tween: Tween = null
var _active_preview_iid: int = -1

var _p_rank_sheet: PanelContainer = null
var _p_rank_sheet_margin: MarginContainer = null
var _p_rank_handle: ColorRect = null
var _p_rank_title: Label = null
var _p_rank_subtitle: Label = null
var _p_rank_cancel_btn: Button = null
var _p_rank_buttons: Array[Button] = []
var _p_rank_rows: Array[HBoxContainer] = []
var _rank_sheet_tween: Tween = null

var _match_history: Array[Dictionary] = []
var _last_pile_count_seen: int = 0
var _fps_refresh_accum: float = 0.0
var _history_overlay: ColorRect = null
var _history_panel: PanelContainer = null
var _history_margin: MarginContainer = null
var _history_handle: ColorRect = null
var _history_title_lbl: Label = null
var _history_count_pill: PanelContainer = null
var _history_count_lbl: Label = null
var _history_close_btn: Button = null
var _history_list_vbox: VBoxContainer = null
var _history_empty_lbl: Label = null
var _history_tween: Tween = null


func _ready() -> void:
	ViewportManager.apply_orientation_for_game("bluff")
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

	_guidance_override_timer = Timer.new()
	_guidance_override_timer.one_shot = true
	_guidance_override_timer.timeout.connect(func() -> void:
		_guidance_override_text = ""
		if _controller != null:
			_refresh_selection_guidance(_controller.get_public_state())
	)
	add_child(_guidance_override_timer)

	if _table_toast_banner != null:
		_table_toast_banner.set_compact(true)

	_apply_fonts()
	_build_portrait_shell()
	_build_portrait_rank_sheet()
	_build_history_drawer()
	_build_card_preview_overlay()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_on_viewport_resized)
	ViewportManager.layout_mode_changed.connect(_on_layout_mode_changed)

	_build_rank_picker()
	_wire_signals()

	ThemeManager.theme_changed.connect(_on_theme_changed)
	ThemeManager.sound_setting_changed.connect(_on_sound_setting_changed)
	ThemeManager.fps_setting_changed.connect(_on_fps_setting_changed)

	_apply_orientation_layout(ViewportManager.is_portrait, ViewportManager.logical_size, false)
	_apply_theme(false)
	_sync_fps_visibility()
	_update_mute_label()
	if get_tree() != null:
		get_tree().set_quit_on_go_back(false)
	_setup_reveal_pool_holder()
	_start_new_match()
	call_deferred("_prewarm_reveal_pool")


func _exit_tree() -> void:
	_hide_card_preview(true)
	_kill_reveal_flip_tweens()
	_destroy_reveal_pool()
	_destroy_flight_proxies()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_action()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_handle_back_action()


func _refresh_safe_area() -> void:
	if _is_portrait:
		ViewportManager.apply_safe_margins(_safe_margin, 0, 2, 0, 4)
	else:
		ThemeManager.apply_safe_margins(_safe_margin, 18, 10, 18, 18)
	call_deferred("_update_drop_ring_coords")


func _on_viewport_resized() -> void:
	_refresh_safe_area()


func _on_layout_mode_changed(is_port: bool, vp_sz: Vector2) -> void:
	_apply_orientation_layout(is_port, vp_sz, true)


func _build_portrait_shell() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	_portrait_shell = VBoxContainer.new()
	_portrait_shell.name = "PortraitShell"
	_portrait_shell.visible = false
	_portrait_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_shell.add_theme_constant_override("separation", 8)
	_portrait_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_portrait_shell)

	# ZONE 1 — Top Navigation (48px)
	_p_zone1 = HBoxContainer.new()
	_p_zone1.name = "Zone1TopNav"
	_p_zone1.custom_minimum_size = Vector2(0, 48)
	_p_zone1.add_theme_constant_override("separation", 6)
	_p_zone1.alignment = BoxContainer.ALIGNMENT_CENTER
	_portrait_shell.add_child(_p_zone1)

	_p_back_slot = CenterContainer.new()
	_p_back_slot.custom_minimum_size = Vector2(44, 44)
	_p_zone1.add_child(_p_back_slot)

	_p_info_slot = CenterContainer.new()
	_p_info_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_zone1.add_child(_p_info_slot)

	_p_history_slot = CenterContainer.new()
	_p_history_slot.custom_minimum_size = Vector2(40, 40)
	_p_zone1.add_child(_p_history_slot)

	_p_mute_slot = CenterContainer.new()
	_p_mute_slot.custom_minimum_size = Vector2(40, 40)
	_p_zone1.add_child(_p_mute_slot)

	_p_theme_slot = CenterContainer.new()
	_p_theme_slot.custom_minimum_size = Vector2(44, 44)
	_p_zone1.add_child(_p_theme_slot)

	_history_btn = Button.new()
	_history_btn.name = "HistoryButton"
	_history_btn.custom_minimum_size = Vector2(40, 40)
	_history_btn.tooltip_text = "Match history"
	_history_btn.text = ""
	_history_btn.add_theme_font_size_override("font_size", 12)
	_p_history_slot.add_child(_history_btn)

	_p_hub_icon = _attach_center_icon(_hub_btn, "back", Vector2(18, 18))
	_p_history_icon = _attach_center_icon(_history_btn, "history", Vector2(16, 16))
	_p_mute_icon = _attach_center_icon(_mute_btn, "sound_on", Vector2(16, 16))
	_p_theme_icon = _attach_center_icon(_theme_btn, "palette", Vector2(18, 18))

	# ZONE 2 — Compact Opponent Strip (94px)
	var z2_margin := MarginContainer.new()
	z2_margin.name = "Zone2Opponents"
	z2_margin.custom_minimum_size = Vector2(0, 94)
	z2_margin.add_theme_constant_override("margin_left", 2)
	z2_margin.add_theme_constant_override("margin_right", 2)
	z2_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_shell.add_child(z2_margin)
	_p_zone2 = z2_margin

	var opp_switch := VBoxContainer.new()
	opp_switch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opp_switch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	z2_margin.add_child(opp_switch)

	_p_opp_hbox = HBoxContainer.new()
	_p_opp_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_opp_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_p_opp_hbox.add_theme_constant_override("separation", 8)
	_p_opp_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opp_switch.add_child(_p_opp_hbox)

	_p_opp_grid = GridContainer.new()
	_p_opp_grid.visible = false
	_p_opp_grid.columns = 2
	_p_opp_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_opp_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_p_opp_grid.add_theme_constant_override("h_separation", 8)
	_p_opp_grid.add_theme_constant_override("v_separation", 6)
	_p_opp_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opp_switch.add_child(_p_opp_grid)

	# ZONE 3 — Central Gameplay Arena (SIZE_EXPAND_FILL)
	_p_zone3_arena = PanelContainer.new()
	_p_zone3_arena.name = "Zone3Arena"
	_p_zone3_arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_zone3_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_p_zone3_arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_shell.add_child(_p_zone3_arena)

	_p_arena_clip = Panel.new()
	_p_arena_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_p_arena_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_zone3_arena.add_child(_p_arena_clip)

	_p_arena_bg = ColorRect.new()
	_p_arena_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_p_arena_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_arena_clip.add_child(_p_arena_bg)

	var arena_overlay := Control.new()
	arena_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_zone3_arena.add_child(arena_overlay)

	_p_toast_slot = CenterContainer.new()
	_p_toast_slot.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_p_toast_slot.offset_top = 10.0
	_p_toast_slot.offset_bottom = 44.0
	_p_toast_slot.offset_left = 10.0
	_p_toast_slot.offset_right = -10.0
	_p_toast_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_overlay.add_child(_p_toast_slot)

	var center_holder := CenterContainer.new()
	center_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_overlay.add_child(center_holder)

	_p_center_stack = VBoxContainer.new()
	_p_center_stack.add_theme_constant_override("separation", 14)
	_p_center_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	_p_center_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_holder.add_child(_p_center_stack)

	_p_phase_pill = PanelContainer.new()
	_p_phase_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_p_phase_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ph_pad := MarginContainer.new()
	ph_pad.add_theme_constant_override("margin_left", 12)
	ph_pad.add_theme_constant_override("margin_right", 12)
	ph_pad.add_theme_constant_override("margin_top", 4)
	ph_pad.add_theme_constant_override("margin_bottom", 4)
	ph_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_phase_pill.add_child(ph_pad)
	_p_phase_lbl = Label.new()
	_p_phase_lbl.text = "Your turn"
	_p_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_p_phase_lbl.add_theme_font_size_override("font_size", 11)
	if semi != null:
		_p_phase_lbl.add_theme_font_override("font", semi)
	_p_phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph_pad.add_child(_p_phase_lbl)
	_p_center_stack.add_child(_p_phase_pill)

	# Floating glass-tinted declaration pill with 1px vertical specular top rim
	_p_decl_pill = PanelContainer.new()
	_p_decl_pill.name = "PortraitDeclarationPill"
	_p_decl_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_p_decl_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var decl_pad := MarginContainer.new()
	decl_pad.add_theme_constant_override("margin_left", 14)
	decl_pad.add_theme_constant_override("margin_right", 14)
	decl_pad.add_theme_constant_override("margin_top", 5)
	decl_pad.add_theme_constant_override("margin_bottom", 5)
	decl_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_decl_pill.add_child(decl_pad)
	var decl_row := HBoxContainer.new()
	decl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	decl_row.add_theme_constant_override("separation", 6)
	decl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_decl_prefix = Label.new()
	_p_decl_prefix.text = "Free lead"
	_p_decl_prefix.add_theme_font_size_override("font_size", 13)
	if semi != null:
		_p_decl_prefix.add_theme_font_override("font", semi)
	_p_decl_prefix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decl_row.add_child(_p_decl_prefix)
	_p_decl_rank = Label.new()
	_p_decl_rank.text = ""
	_p_decl_rank.add_theme_font_size_override("font_size", 15)
	if bold != null:
		_p_decl_rank.add_theme_font_override("font", bold)
	_p_decl_rank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decl_row.add_child(_p_decl_rank)
	decl_pad.add_child(decl_row)
	ThemeManager.attach_specular_rim(_p_decl_pill, 999, 0.18, 0.03)
	_p_center_stack.add_child(_p_decl_pill)

	_p_pile_slot = CenterContainer.new()
	_p_pile_slot.custom_minimum_size = Vector2(130, 122)
	_p_pile_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_p_pile_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_center_stack.add_child(_p_pile_slot)

	_p_pile_count_lbl = Label.new()
	_p_pile_count_lbl.text = "Pile empty"
	_p_pile_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_p_pile_count_lbl.add_theme_font_size_override("font_size", 13)
	if semi != null:
		_p_pile_count_lbl.add_theme_font_override("font", semi)
	_p_pile_count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_center_stack.add_child(_p_pile_count_lbl)

	# ZONE 4 — Dedicated Full-Width Player Hand (184px incl. 3px scroll position bar)
	_p_zone4 = VBoxContainer.new()
	_p_zone4.name = "Zone4Hand"
	_p_zone4.custom_minimum_size = Vector2(0, 184)
	_p_zone4.add_theme_constant_override("separation", 3)
	_p_zone4.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_shell.add_child(_p_zone4)

	var z4_hdr_margin := MarginContainer.new()
	z4_hdr_margin.custom_minimum_size = Vector2(0, 30)
	z4_hdr_margin.add_theme_constant_override("margin_left", 4)
	z4_hdr_margin.add_theme_constant_override("margin_right", 4)
	z4_hdr_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_zone4.add_child(z4_hdr_margin)

	var z4_hdr := HBoxContainer.new()
	z4_hdr.add_theme_constant_override("separation", 6)
	z4_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	z4_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z4_hdr_margin.add_child(z4_hdr)

	_p_hand_header_left = HBoxContainer.new()
	_p_hand_header_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_hand_header_left.add_theme_constant_override("separation", 6)
	_p_hand_header_left.alignment = BoxContainer.ALIGNMENT_BEGIN
	_p_hand_header_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z4_hdr.add_child(_p_hand_header_left)

	_p_hand_title = Label.new()
	_p_hand_title.text = "Your hand · 13 cards"
	_p_hand_title.add_theme_font_size_override("font_size", 13)
	_p_hand_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if semi != null:
		_p_hand_title.add_theme_font_override("font", semi)
	_p_hand_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_hand_header_left.add_child(_p_hand_title)

	_p_sel_pill = PanelContainer.new()
	_p_sel_pill.visible = false
	_p_sel_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_p_sel_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sel_pad := MarginContainer.new()
	sel_pad.add_theme_constant_override("margin_left", 8)
	sel_pad.add_theme_constant_override("margin_right", 8)
	sel_pad.add_theme_constant_override("margin_top", 2)
	sel_pad.add_theme_constant_override("margin_bottom", 2)
	_p_sel_pill.add_child(sel_pad)
	_p_sel_lbl = Label.new()
	_p_sel_lbl.text = "0 sel"
	_p_sel_lbl.add_theme_font_size_override("font_size", 11)
	if bold != null:
		_p_sel_lbl.add_theme_font_override("font", bold)
	sel_pad.add_child(_p_sel_lbl)
	_p_hand_header_left.add_child(_p_sel_pill)

	_p_hand_header_right = HBoxContainer.new()
	_p_hand_header_right.add_theme_constant_override("separation", 6)
	_p_hand_header_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z4_hdr.add_child(_p_hand_header_right)

	_p_hand_scroll_host = Control.new()
	_p_hand_scroll_host.custom_minimum_size = Vector2(0, 146)
	_p_hand_scroll_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_hand_scroll_host.clip_contents = false
	_p_hand_scroll_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_zone4.add_child(_p_hand_scroll_host)

	_p_fade_left = _make_edge_fade_rect(true)
	_p_fade_right = _make_edge_fade_rect(false)
	_p_hand_scroll_host.add_child(_p_fade_left)
	_p_hand_scroll_host.add_child(_p_fade_right)

	_p_scroll_track = Panel.new()
	_p_scroll_track.name = "ScrollIndicatorTrack"
	_p_scroll_track.visible = false
	_p_scroll_track.custom_minimum_size = Vector2(0, 3)
	_p_scroll_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_scroll_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_zone4.add_child(_p_scroll_track)

	_p_scroll_thumb = Panel.new()
	_p_scroll_thumb.name = "ScrollIndicatorThumb"
	_p_scroll_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_scroll_thumb.anchor_left = 0.0
	_p_scroll_thumb.anchor_right = 0.0
	_p_scroll_thumb.anchor_top = 0.0
	_p_scroll_thumb.anchor_bottom = 1.0
	_p_scroll_thumb.offset_top = 0.0
	_p_scroll_thumb.offset_bottom = 0.0
	_p_scroll_track.add_child(_p_scroll_thumb)

	# Phase M2: Compact single-line selection & turn guidance right above Zone 5 dock (zero layout jump)
	var g_margin := MarginContainer.new()
	g_margin.name = "GuidanceRow"
	g_margin.custom_minimum_size = Vector2(0, 18)
	g_margin.add_theme_constant_override("margin_left", 6)
	g_margin.add_theme_constant_override("margin_right", 6)
	g_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_shell.add_child(g_margin)

	_p_guidance_row = HBoxContainer.new()
	_p_guidance_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_p_guidance_row.add_theme_constant_override("separation", 6)
	_p_guidance_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g_margin.add_child(_p_guidance_row)

	_p_guidance_dot = UiIconScene.new()
	_p_guidance_dot.configure("dot", ThemeManager.get_table_theme()["accent"], Vector2(7, 7))
	_p_guidance_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_p_guidance_row.add_child(_p_guidance_dot)

	_p_guidance_lbl = Label.new()
	_p_guidance_lbl.text = "Select 1–4 cards to start the round"
	_p_guidance_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_p_guidance_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_p_guidance_lbl.max_lines_visible = 1
	_p_guidance_lbl.add_theme_font_size_override("font_size", 12)
	if semi != null:
		_p_guidance_lbl.add_theme_font_override("font", semi)
	_p_guidance_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_guidance_row.add_child(_p_guidance_lbl)

	# ZONE 5 — Dedicated Bottom Action Dock (102px + bottom safe inset)
	var z5_pad := MarginContainer.new()
	z5_pad.name = "Zone5Dock"
	z5_pad.custom_minimum_size = Vector2(0, 102)
	z5_pad.add_theme_constant_override("margin_left", 2)
	z5_pad.add_theme_constant_override("margin_right", 2)
	_portrait_shell.add_child(z5_pad)

	_p_zone5 = VBoxContainer.new()
	_p_zone5.add_theme_constant_override("separation", 8)
	z5_pad.add_child(_p_zone5)

	_p_dock_row1 = HBoxContainer.new()
	_p_dock_row1.custom_minimum_size = Vector2(0, 50)
	_p_dock_row1.add_theme_constant_override("separation", 10)
	_p_zone5.add_child(_p_dock_row1)

	_p_dock_row2 = HBoxContainer.new()
	_p_dock_row2.custom_minimum_size = Vector2(0, 44)
	_p_dock_row2.add_theme_constant_override("separation", 10)
	_p_zone5.add_child(_p_dock_row2)

	_bluff_grace_bar_track = ColorRect.new()
	_bluff_grace_bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bluff_grace_bar_track.visible = false
	_bluff_grace_bar_track.anchor_left = 0.0
	_bluff_grace_bar_track.anchor_right = 1.0
	_bluff_grace_bar_track.anchor_top = 1.0
	_bluff_grace_bar_track.anchor_bottom = 1.0
	_bluff_grace_bar_track.offset_left = 18.0
	_bluff_grace_bar_track.offset_right = -18.0
	_bluff_grace_bar_track.offset_top = -6.0
	_bluff_grace_bar_track.offset_bottom = -3.0
	_bluff_grace_bar_track.color = Color(1.0, 1.0, 1.0, 0.24)
	_call_bluff_btn.add_child(_bluff_grace_bar_track)

	_bluff_grace_bar_fill = ColorRect.new()
	_bluff_grace_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bluff_grace_bar_fill.anchor_left = 0.0
	_bluff_grace_bar_fill.anchor_right = 1.0
	_bluff_grace_bar_fill.anchor_top = 0.0
	_bluff_grace_bar_fill.anchor_bottom = 1.0
	_bluff_grace_bar_fill.color = Color("#FFFDF9")
	_bluff_grace_bar_track.add_child(_bluff_grace_bar_fill)

	_grace_continue_btn = Button.new()
	_grace_continue_btn.name = "ContinueGraceButton"
	_grace_continue_btn.text = "Continue"
	_grace_continue_btn.visible = false
	_grace_continue_btn.focus_mode = Control.FOCUS_NONE
	_grace_continue_btn.custom_minimum_size = Vector2(0, 44)
	_grace_continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grace_continue_btn.add_theme_font_size_override("font_size", 14)
	if semi != null:
		_grace_continue_btn.add_theme_font_override("font", semi)
	Motion.attach_button_feedback(_grace_continue_btn, 8)
	_p_dock_row2.add_child(_grace_continue_btn)

	if _hand_scroll != null and not _hand_scroll.scroll_changed.is_connected(_on_hand_scroll_changed):
		_hand_scroll.scroll_changed.connect(_on_hand_scroll_changed)


func _attach_center_icon(btn: Button, icon_kind: String, icon_sz: Vector2) -> UiIconScene:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)
	var ic := UiIconScene.new()
	ic.configure(icon_kind, Color.WHITE, icon_sz)
	ic.visible = false
	cc.add_child(ic)
	return ic


func _make_edge_fade_rect(is_left: bool) -> TextureRect:
	var tr := TextureRect.new()
	tr.visible = false
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.z_index = 4
	if is_left:
		tr.anchor_left = 0.0
		tr.anchor_right = 0.0
		tr.anchor_top = 0.0
		tr.anchor_bottom = 1.0
		tr.offset_left = 0.0
		tr.offset_right = 20.0
	else:
		tr.anchor_left = 1.0
		tr.anchor_right = 1.0
		tr.anchor_top = 0.0
		tr.anchor_bottom = 1.0
		tr.offset_left = -20.0
		tr.offset_right = 0.0
	return tr


func _update_edge_fade_textures(tt: Dictionary) -> void:
	var bg: Color = tt["bg_primary"]
	var opaque := Color(bg.r, bg.g, bg.b, 0.94)
	var clear := Color(bg.r, bg.g, bg.b, 0.0)
	if _p_fade_left != null:
		var gl := Gradient.new()
		gl.set_color(0, opaque)
		gl.set_color(1, clear)
		var tl := GradientTexture2D.new()
		tl.gradient = gl
		tl.width = 24
		tl.height = 4
		tl.fill_from = Vector2(0.0, 0.5)
		tl.fill_to = Vector2(1.0, 0.5)
		_p_fade_left.texture = tl
	if _p_fade_right != null:
		var gr := Gradient.new()
		gr.set_color(0, clear)
		gr.set_color(1, opaque)
		var tr := GradientTexture2D.new()
		tr.gradient = gr
		tr.width = 24
		tr.height = 4
		tr.fill_from = Vector2(0.0, 0.5)
		tr.fill_to = Vector2(1.0, 0.5)
		_p_fade_right.texture = tr


func _on_hand_scroll_changed(_val: float) -> void:
	_update_scroll_fades()


func _update_scroll_fades() -> void:
	if _p_fade_left == null or _p_fade_right == null:
		return
	if not _is_portrait or _hand_scroll == null:
		if _p_fade_left.visible:
			_p_fade_left.visible = false
		if _p_fade_right.visible:
			_p_fade_right.visible = false
		if _p_scroll_track != null and _p_scroll_track.visible:
			_p_scroll_track.visible = false
		return
	var max_s := _hand_scroll.get_max_scroll()
	var cur := _hand_scroll.scroll_horizontal
	var needs_s := max_s > 4.0
	var want_l := needs_s and cur > 2.0
	var want_r := needs_s and cur < max_s - 2.0
	if _p_fade_left.visible != want_l:
		_p_fade_left.visible = want_l
	if _p_fade_right.visible != want_r:
		_p_fade_right.visible = want_r
	if _p_scroll_track != null and _p_scroll_thumb != null:
		if _p_scroll_track.visible != needs_s:
			_p_scroll_track.visible = needs_s
		if needs_s:
			var track_w := _p_scroll_track.size.x
			if track_w <= 4.0:
				track_w = maxf(120.0, _hand_scroll.size.x)
			var total_w := maxf(_hand_scroll.content_width, _hand_scroll.size.x + max_s)
			var ratio := clampf(_hand_scroll.size.x / maxf(1.0, total_w), 0.14, 0.85)
			var thumb_w := maxf(28.0, track_w * ratio)
			var t := clampf(cur / maxf(1.0, max_s), 0.0, 1.0)
			var lx := t * (track_w - thumb_w)
			_p_scroll_thumb.offset_left = lx
			_p_scroll_thumb.offset_right = lx + thumb_w


func _reparent_safe(node: Control, new_parent: Node, idx: int = -1) -> void:
	if node == null or new_parent == null:
		return
	if node.get_parent() != new_parent:
		node.reparent(new_parent, false)
	if idx >= 0 and idx < new_parent.get_child_count():
		new_parent.move_child(node, idx)


func _apply_orientation_layout(is_port: bool, vp_sz: Vector2, rebuild_after: bool) -> void:
	var should_flip := _layout_initialized and rebuild_after and (is_port != _is_portrait)
	var old_rects: Dictionary = {}
	var old_vp := _last_layout_vp
	if should_flip:
		Motion.cancel_orientation_reflow(_get_reflow_nodes(_is_portrait))
		old_rects = Motion.capture_rects(_get_reflow_nodes(_is_portrait))
	_is_portrait = is_port
	_last_layout_vp = vp_sz
	_layout_initialized = true
	_top_bar_hbox.visible = not is_port
	_seat_perimeter_layer.visible = not is_port
	_center_focal_vbox.visible = (not is_port) and (not _reveal_backdrop_overlay.visible)
	_bottom_area.visible = not is_port
	_portrait_shell.visible = is_port

	_p_hub_icon.visible = is_port
	_p_mute_icon.visible = is_port
	_p_theme_icon.visible = is_port

	if is_port:
		var is_short_p := vp_sz.y < 700.0
		_portrait_shell.add_theme_constant_override("separation", 4 if is_short_p else 8)
		if _p_zone1 != null:
			_p_zone1.custom_minimum_size = Vector2(0, 44 if is_short_p else 48)
		if _p_zone2 != null:
			_p_zone2.custom_minimum_size = Vector2(0, 74 if is_short_p else 94)
		if _p_pile_slot != null:
			_p_pile_slot.custom_minimum_size = Vector2(98, 94) if is_short_p else Vector2(130, 122)
		if _p_center_stack != null:
			_p_center_stack.add_theme_constant_override("separation", 4 if is_short_p else 14)
		if _p_zone4 != null:
			_p_zone4.custom_minimum_size = Vector2(0, 155 if is_short_p else 184)
		if _p_hand_scroll_host != null:
			_p_hand_scroll_host.custom_minimum_size = Vector2(0, 118 if is_short_p else 146)
		var z5_node := _portrait_shell.get_node_or_null("Zone5Dock") as Control
		if z5_node != null:
			z5_node.custom_minimum_size = Vector2(0, 96 if is_short_p else 102)
		_reparent_safe(_hub_btn, _p_back_slot)
		_reparent_safe(_info_cluster_pill, _p_info_slot)
		_reparent_safe(_history_btn, _p_history_slot)
		_reparent_safe(_mute_btn, _p_mute_slot)
		_reparent_safe(_theme_btn, _p_theme_slot)
		_reparent_safe(_table_toast_banner, _p_toast_slot)
		_reparent_safe(_pile_stack_ctrl, _p_pile_slot)
		_reparent_safe(_clear_sel_btn, _p_hand_header_left)
		_reparent_safe(_sort_btn, _p_hand_header_right)
		_hand_scroll.custom_minimum_size = Vector2(0, 118 if is_short_p else 146)
		_reparent_safe(_hand_scroll, _p_hand_scroll_host, 0)
		_hand_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
		_hand_scroll.offset_left = 0.0
		_hand_scroll.offset_top = 0.0
		_hand_scroll.offset_right = 0.0
		_hand_scroll.offset_bottom = 0.0
		_reparent_safe(_play_btn, _p_dock_row1, 0)
		_reparent_safe(_call_bluff_btn, _p_dock_row1, 1)
		_reparent_safe(_pass_btn, _p_dock_row2, 0)
		if _grace_continue_btn != null:
			_reparent_safe(_grace_continue_btn, _p_dock_row2, 1)
			_grace_continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_grace_continue_btn.custom_minimum_size = Vector2(0, 44)

		_hub_btn.custom_minimum_size = Vector2(44, 44)
		_history_btn.custom_minimum_size = Vector2(40, 40)
		_theme_btn.custom_minimum_size = Vector2(44, 44)
		_mute_btn.custom_minimum_size = Vector2(40, 40)
		_hub_btn.text = ""
		_history_btn.text = ""
		_theme_btn.text = ""
		_mute_btn.text = ""
		_p_history_icon.visible = true
		_match_info_label.add_theme_font_size_override("font_size", 11 if vp_sz.x < 390.0 else 12)
		_sort_btn.custom_minimum_size = Vector2(76 if vp_sz.x < 350.0 else 88, 34 if is_short_p else 36)
		_clear_sel_btn.custom_minimum_size = Vector2(48, 28)
		_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_play_btn.size_flags_stretch_ratio = 0.54
		_play_btn.custom_minimum_size = Vector2(0, 46 if is_short_p else 50)
		_call_bluff_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_call_bluff_btn.size_flags_stretch_ratio = 0.46
		_call_bluff_btn.custom_minimum_size = Vector2(0, 46 if is_short_p else 50)
		_pass_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pass_btn.custom_minimum_size = Vector2(0, 44)
		_play_btn.add_theme_font_size_override("font_size", 16)
		_call_bluff_btn.add_theme_font_size_override("font_size", 15)
		_pass_btn.add_theme_font_size_override("font_size", 14)

		# Portrait modal sizing (Declare Rank uses dedicated bottom sheet in M2)
		_rank_center.visible = false
		if _p_rank_sheet != null:
			_p_rank_sheet.visible = true
			_apply_bottom_sheet_safe_padding(_p_rank_sheet_margin, 16, 12, 16, 14)
		if _history_panel != null:
			_history_panel.custom_minimum_size = Vector2(vp_sz.x, 0.0)
			_apply_bottom_sheet_safe_padding(_history_margin, 16, 10, 16, 14)
		_leave_panel.custom_minimum_size = Vector2(minf(364.0, maxf(290.0, vp_sz.x - 28.0)), 0.0)
		_modal_panel.custom_minimum_size = Vector2(minf(372.0, maxf(292.0, vp_sz.x - 24.0)), 0.0)
		_reveal_strip_panel.custom_minimum_size = Vector2(minf(vp_sz.x - 24.0, 384.0), 0.0)
		var btns_row := _modal_panel.get_node_or_null("ModalMargin/ModalVBox/ButtonsRow") as BoxContainer
		if btns_row != null:
			btns_row.vertical = true
	else:
		_reparent_safe(_info_cluster_pill, _top_bar_hbox, 0)
		_reparent_safe(_table_toast_banner, _top_center_toast_slot, 0)
		_reparent_safe(_history_btn, _controls_hbox, 0)
		_reparent_safe(_theme_btn, _controls_hbox, 1)
		_reparent_safe(_mute_btn, _controls_hbox, 2)
		_reparent_safe(_hub_btn, _controls_hbox, 3)
		_reparent_safe(_pile_stack_ctrl, _center_focal_vbox, 1)
		_reparent_safe(_sort_btn, _hand_tools_hbox, 0)
		_reparent_safe(_clear_sel_btn, _hand_tools_hbox, 1)
		_hand_scroll.custom_minimum_size = Vector2(0, 118)
		_reparent_safe(_hand_scroll, _hand_zone_vbox, 1)
		_hand_scroll.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_reparent_safe(_call_bluff_btn, _thumb_cluster_vbox, 0)
		_reparent_safe(_play_btn, _thumb_cluster_vbox, 1)
		_reparent_safe(_pass_btn, _thumb_cluster_vbox, 2)
		if _grace_continue_btn != null:
			_reparent_safe(_grace_continue_btn, _thumb_cluster_vbox, 3)
			_grace_continue_btn.size_flags_horizontal = Control.SIZE_FILL
			_grace_continue_btn.custom_minimum_size = Vector2(168, 34)

		_hub_btn.custom_minimum_size = Vector2(60, 30)
		_hub_btn.text = "Leave" if (_controller != null and _controller.is_lan_mode) else "Exit"
		_history_btn.custom_minimum_size = Vector2(52, 30)
		_history_btn.text = "Log"
		_p_history_icon.visible = false
		_theme_btn.custom_minimum_size = Vector2(80, 30)
		_mute_btn.custom_minimum_size = Vector2(60, 30)
		_match_info_label.add_theme_font_size_override("font_size", 13)
		_sort_btn.custom_minimum_size = Vector2(96, 24)
		_clear_sel_btn.custom_minimum_size = Vector2(66, 24)
		_call_bluff_btn.size_flags_horizontal = Control.SIZE_FILL
		_call_bluff_btn.custom_minimum_size = Vector2(168, 38)
		_play_btn.size_flags_horizontal = Control.SIZE_FILL
		_play_btn.custom_minimum_size = Vector2(168, 46)
		_pass_btn.size_flags_horizontal = Control.SIZE_FILL
		_pass_btn.custom_minimum_size = Vector2(168, 34)
		_play_btn.add_theme_font_size_override("font_size", 17)
		_call_bluff_btn.add_theme_font_size_override("font_size", 15)
		_pass_btn.add_theme_font_size_override("font_size", 14)

		_rank_center.visible = true
		if _p_rank_sheet != null:
			_p_rank_sheet.visible = false
		_rank_center.anchor_left = 0.0
		_rank_center.anchor_right = 1.0
		_rank_center.anchor_top = 0.0
		_rank_center.anchor_bottom = 0.0
		_rank_center.offset_left = 0.0
		_rank_center.offset_right = 0.0
		_rank_center.offset_top = 86.0
		_rank_center.offset_bottom = 258.0
		_rank_picker_panel.custom_minimum_size = Vector2(420, 152)
		_rank_row1_hbox.add_theme_constant_override("separation", 8)
		_rank_row2_hbox.add_theme_constant_override("separation", 8)
		for rb in _rank_picker_buttons:
			rb.custom_minimum_size = Vector2(46, 38)
		if _history_panel != null:
			_history_panel.custom_minimum_size = Vector2(minf(540.0, vp_sz.x - 40.0), 0.0)
			_apply_bottom_sheet_safe_padding(_history_margin, 20, 12, 20, 16)
		_leave_panel.custom_minimum_size = Vector2(420, 0)
		_modal_panel.custom_minimum_size = Vector2(520, 240)
		_reveal_strip_panel.custom_minimum_size = Vector2(360, 0)
		var btns_row := _modal_panel.get_node_or_null("ModalMargin/ModalVBox/ButtonsRow") as BoxContainer
		if btns_row != null:
			btns_row.vertical = false

	_refresh_safe_area()
	if rebuild_after and _controller != null:
		_apply_theme(false)
		_update_mute_label()
		_rebuild_opponent_badges()
		_refresh_all_ui()
		call_deferred("_layout_hand_cards", false)
		call_deferred("_update_drop_ring_coords")
	if should_flip:
		_flip_seq += 1
		call_deferred("_run_orientation_flip", _flip_seq, old_rects, old_vp, vp_sz)


func _get_reflow_nodes(for_portrait: bool) -> Array:
	if for_portrait:
		var z5_node: Control = _portrait_shell.get_node_or_null("Zone5Dock") as Control if _portrait_shell != null else null
		return [_p_zone1, _p_zone2, _p_zone3_arena, _p_zone4, z5_node]
	return [_top_bar_hbox, _seat_perimeter_layer, _center_focal_vbox, _hand_zone_vbox, _thumb_cluster_vbox]


func _run_orientation_flip(seq_id: int, old_rects: Dictionary, old_vp: Vector2, new_vp: Vector2) -> void:
	if seq_id != _flip_seq or not is_inside_tree():
		return
	Motion.animate_orientation_reflow(_get_reflow_nodes(_is_portrait), old_rects, Motion.DUR_ORIENTATION_REFLOW, old_vp, new_vp)


func _process(delta: float) -> void:
	if _fps_pill.visible:
		_fps_refresh_accum += delta
		if _fps_refresh_accum >= 0.25:
			_fps_refresh_accum = 0.0
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if _controller != null and _bluff_grace_bar_track != null and _bluff_grace_bar_fill != null:
		var ginfo: Dictionary = _controller.get_challenge_grace_info()
		var show_bar := bool(ginfo.get("active", false)) and _call_bluff_btn != null and not _call_bluff_btn.disabled
		_bluff_grace_bar_track.visible = show_bar
		if show_bar:
			var tot := maxf(0.01, float(ginfo.get("total", 2.8)))
			var rem := maxf(0.0, float(ginfo.get("remaining", 0.0)))
			_bluff_grace_bar_fill.anchor_right = clampf(rem / tot, 0.0, 1.0)
			if _p_guidance_lbl != null and not _controller.is_human_turn():
				var pub_g := _controller.get_public_state()
				var last_pid := int(pub_g.get("last_play_player_id", -1))
				var last_cnt := int(pub_g.get("last_play_count", 0))
				if last_pid != -1 and last_pid != _controller.local_player_id and last_cnt > 0:
					_p_guidance_lbl.text = "%s played %d · Call Bluff or Continue (%.1fs)" % [_controller.get_player_name(last_pid), last_cnt, rem]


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
		_history_btn, _theme_btn, _mute_btn, _hub_btn, _sort_btn, _clear_sel_btn,
		_play_btn, _pass_btn, _call_bluff_btn, _rematch_btn, _back_to_hub_btn, _rank_cancel_btn,
		_stay_btn, _confirm_leave_btn, _p_rank_cancel_btn, _history_close_btn
	]:
		if btn != null:
			Motion.attach_button_feedback(btn)

	if _history_btn != null:
		_history_btn.pressed.connect(_open_history_drawer)
	_theme_btn.pressed.connect(_on_cycle_theme)
	_mute_btn.pressed.connect(_on_toggle_mute)
	_hub_btn.pressed.connect(_on_exit_requested)
	_sort_btn.pressed.connect(_on_toggle_sort)
	_clear_sel_btn.pressed.connect(_on_clear_selection)

	_play_btn.pressed.connect(_on_play_pressed)
	_pass_btn.pressed.connect(_on_pass_pressed)
	_call_bluff_btn.pressed.connect(_on_call_bluff_pressed)
	if _grace_continue_btn != null:
		_grace_continue_btn.pressed.connect(_on_continue_grace_pressed)
	_rank_cancel_btn.pressed.connect(_collapse_rank_picker)
	_rank_picker_anchor.gui_input.connect(_on_rank_picker_backdrop_input)
	_leave_overlay.gui_input.connect(_on_leave_overlay_backdrop_input)
	_stay_btn.pressed.connect(_close_leave_modal)
	_confirm_leave_btn.pressed.connect(_on_back_to_hub)
	_hand_scroll.resized.connect(func() -> void:
		if is_inside_tree() and _hand_scroll.is_inside_tree():
			_layout_hand_cards(false)
	)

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
	if _history_overlay != null:
		_history_overlay.visible = false
	_hide_card_preview(true)
	_match_history.clear()
	_last_pile_count_seen = 0
	_deal_seq_map.clear()
	_next_deal_seq = 0
	_guidance_override_text = ""
	_guidance_last_text = ""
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
		_match_player_count = clampi(int(lan_cfg.get("target_players", 4)), 2, 6)
		_controller.start_lan_match(lan_cfg)
		_hub_btn.text = "" if _is_portrait else "Leave"
	else:
		_match_player_count = clampi(int(pending.get("player_count", NetworkManager.players.size())), 2, 6)
		var cfg := _build_config(_match_rule_preset, _match_deck_count, pending)
		_controller.start_offline_match(cfg, _match_player_count)
		_hub_btn.text = "" if _is_portrait else "Exit"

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
		_seat_perimeter_layer.remove_child(child)
		child.queue_free()
	if _p_opp_hbox != null:
		for child in _p_opp_hbox.get_children():
			_p_opp_hbox.remove_child(child)
			child.queue_free()
	if _p_opp_grid != null:
		for child in _p_opp_grid.get_children():
			_p_opp_grid.remove_child(child)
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

	if _is_portrait and _p_opp_hbox != null and _p_opp_grid != null:
		var use_grid := opponents.size() >= 4
		_p_opp_hbox.visible = not use_grid
		_p_opp_grid.visible = use_grid
		_p_opp_grid.columns = 3 if opponents.size() <= 5 else 4
		if _p_zone2 != null:
			_p_zone2.custom_minimum_size = Vector2(0, 110 if use_grid else 94)
		var host_box: Control = _p_opp_grid if use_grid else _p_opp_hbox
		var tt_cur := ThemeManager.get_table_theme()
		var surf_elev: Color = tt_cur["surface_elevated"]
		var surf_sec: Color = tt_cur["surface_secondary"]
		var border_col: Color = tt_cur["border"]
		var text_prim: Color = tt_cur["text_primary"]
		var text_sec: Color = tt_cur["text_secondary"]
		var accent_col: Color = tt_cur["accent"]
		for i in range(opponents.size()):
			var pid := opponents[i]
			var pname := _controller.get_player_name(pid)
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			card.custom_minimum_size = Vector2(0, 52 if use_grid else 90)
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pill_sb := ThemeManager.make_stylebox(surf_elev, border_col, 16 if use_grid else 18, 1, 8, Vector2(0, 3))
			card.add_theme_stylebox_override("panel", pill_sb)
			host_box.add_child(card)

			var pad := MarginContainer.new()
			pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pad.add_theme_constant_override("margin_left", 7 if use_grid else 10)
			pad.add_theme_constant_override("margin_right", 7 if use_grid else 10)
			pad.add_theme_constant_override("margin_top", 5 if use_grid else 9)
			pad.add_theme_constant_override("margin_bottom", 5 if use_grid else 9)
			card.add_child(pad)

			var vb := VBoxContainer.new()
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_theme_constant_override("separation", 6 if not use_grid else 4)
			vb.alignment = BoxContainer.ALIGNMENT_CENTER
			pad.add_child(vb)

			# Top row: stylized monogram avatar badge + concentric turn halo + player name
			var r1 := HBoxContainer.new()
			r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r1.add_theme_constant_override("separation", 5 if use_grid else 6)
			r1.alignment = BoxContainer.ALIGNMENT_CENTER
			vb.add_child(r1)

			var av_wrap := Control.new()
			av_wrap.custom_minimum_size = Vector2(30, 30) if not use_grid else Vector2(20, 20)
			av_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			av_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r1.add_child(av_wrap)

			var halo := SeatHaloRing.new()
			halo.halo_color = accent_col
			halo.set_anchors_preset(Control.PRESET_FULL_RECT)
			av_wrap.add_child(halo)

			var av := PanelContainer.new()
			av.set_anchors_preset(Control.PRESET_FULL_RECT)
			av.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var av_sb := ThemeManager.make_stylebox(surf_sec, border_col, 999, 1, 0)
			av.add_theme_stylebox_override("panel", av_sb)
			av_wrap.add_child(av)

			var av_lbl := Label.new()
			av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			av_lbl.add_theme_font_size_override("font_size", 13 if not use_grid else 10)
			if bold != null:
				av_lbl.add_theme_font_override("font", bold)
			av_lbl.add_theme_color_override("font_color", text_prim)
			av_lbl.text = pname.substr(0, 1).to_upper() if not pname.is_empty() else "P"
			av_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			av.add_child(av_lbl)

			var name_col := VBoxContainer.new()
			name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_col.add_theme_constant_override("separation", 1)
			name_col.alignment = BoxContainer.ALIGNMENT_CENTER
			name_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r1.add_child(name_col)

			var name_lbl := Label.new()
			name_lbl.clip_text = true
			name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			name_lbl.add_theme_font_size_override("font_size", 12 if use_grid else 13)
			if semi != null:
				name_lbl.add_theme_font_override("font", semi)
			name_lbl.text = pname
			name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			name_col.add_child(name_lbl)

			# Bold tabular card-stack pill (mini cards SVG + count)
			var stack_pill := PanelContainer.new()
			stack_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			stack_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var count_sb := ThemeManager.make_stylebox(surf_sec, border_col, 999, 1, 0)
			stack_pill.add_theme_stylebox_override("panel", count_sb)
			var sp_pad := MarginContainer.new()
			sp_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sp_pad.add_theme_constant_override("margin_left", 4 if use_grid else 5)
			sp_pad.add_theme_constant_override("margin_right", 5 if use_grid else 6)
			sp_pad.add_theme_constant_override("margin_top", 2 if use_grid else 3)
			sp_pad.add_theme_constant_override("margin_bottom", 2 if use_grid else 3)
			stack_pill.add_child(sp_pad)
			var sp_hb := HBoxContainer.new()
			sp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
			sp_hb.add_theme_constant_override("separation", 3)
			sp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sp_pad.add_child(sp_hb)
			var cards_ic := UiIconScene.new()
			cards_ic.configure("cards", text_sec, Vector2(10, 10) if use_grid else Vector2(11, 11))
			cards_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sp_hb.add_child(cards_ic)
			var count_lbl := Label.new()
			count_lbl.add_theme_font_size_override("font_size", 11 if use_grid else 12)
			count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if bold != null:
				count_lbl.add_theme_font_override("font", bold)
			count_lbl.text = "0"
			count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sp_hb.add_child(count_lbl)

			var turn_dot := UiIconScene.new()
			turn_dot.configure("dot", accent_col, Vector2(6, 6))
			turn_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			turn_dot.pivot_offset = Vector2(3.0, 3.0)
			turn_dot.visible = false
			turn_dot.modulate.a = 0.0
			r1.add_child(turn_dot)

			# Bottom row: quiet single status line + card-stack badge (both 3-opp and multi-row grids)
			var status_row := HBoxContainer.new()
			status_row.add_theme_constant_override("separation", 3)
			status_row.alignment = BoxContainer.ALIGNMENT_CENTER
			status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(status_row)

			var status_lbl := Label.new()
			status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			status_lbl.clip_text = true
			status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			status_lbl.max_lines_visible = 1
			status_lbl.add_theme_font_size_override("font_size", 10)
			if semi != null:
				status_lbl.add_theme_font_override("font", semi)
			status_lbl.text = "Ready"
			status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			status_row.add_child(status_lbl)
			status_row.add_child(stack_pill)

			_opponent_badges[pid] = {
				"is_portrait_card": true,
				"slot": card,
				"pill": card,
				"pill_sb": pill_sb,
				"avatar_sb": av_sb,
				"halo_ring": halo,
				"avatar_lbl": av_lbl,
				"name_lbl": name_lbl,
				"turn_dot": turn_dot,
				"count_pill": stack_pill,
				"count_sb": count_sb,
				"count_lbl": count_lbl,
				"cards_icon": cards_ic,
				"cards_unit_lbl": null,
				"status_lbl": status_lbl,
				"action_chip": null,
				"chip_lbl": null,
				"last_chip_text": "",
				"active_blend": 0.0,
				"is_turn_cached": false,
				"turn_tween": null,
			}
		return

	var tt_land := ThemeManager.get_table_theme()
	var l_surf_elev: Color = tt_land["surface_elevated"]
	var l_surf_sec: Color = tt_land["surface_secondary"]
	var l_border: Color = tt_land["border"]
	var l_text: Color = tt_land["text_primary"]
	var l_accent: Color = tt_land["accent"]
	for i in range(opponents.size()):
		var pid := opponents[i]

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
		var pill_sb := ThemeManager.make_stylebox(l_surf_elev, l_border, 999, 1, 4, Vector2(0, 2))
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
		var av_sb := ThemeManager.make_stylebox(l_surf_sec, l_border, 999, 1, 0)
		avatar_panel.add_theme_stylebox_override("panel", av_sb)
		hbox.add_child(avatar_panel)

		var avatar_lbl := Label.new()
		avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		avatar_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		avatar_lbl.add_theme_font_size_override("font_size", 14)
		if bold != null:
			avatar_lbl.add_theme_font_override("font", bold)
		avatar_lbl.add_theme_color_override("font_color", l_text)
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
		turn_dot.configure("dot", l_accent, Vector2(8, 8))
		turn_dot.pivot_offset = Vector2(4, 4)
		turn_dot.modulate.a = 0.0
		turn_dot_slot.add_child(turn_dot)

		var count_pill := PanelContainer.new()
		count_pill.custom_minimum_size = Vector2(36, 24)
		count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		count_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var count_sb := ThemeManager.make_stylebox(l_surf_sec, l_border, 999, 1, 0)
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
			"avatar_sb": av_sb,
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
	if total_opp == 3:
		if idx == 0:
			return "upper_left"
		if idx == 1:
			return "top_center"
		return "upper_right"
	if total_opp == 4:
		var slots4 := ["upper_left", "top_mid_left", "top_mid_right", "upper_right"]
		return slots4[clampi(idx, 0, 3)]
	var slots5 := ["upper_left", "top_mid_left", "top_center", "top_mid_right", "upper_right"]
	return slots5[clampi(idx, 0, 4)]


func _apply_seat_perimeter_anchors(slot: Control, kind: String) -> void:
	const SEAT_W := 160.0
	match kind:
		"top_center":
			slot.anchor_left = 0.5
			slot.anchor_right = 0.5
			slot.anchor_top = 0.0
			slot.offset_left = -SEAT_W * 0.5
			slot.offset_right = SEAT_W * 0.5
			slot.offset_top = 34.0
			slot.offset_bottom = 96.0
		"top_mid_left":
			slot.anchor_left = 0.34
			slot.anchor_right = 0.34
			slot.anchor_top = 0.0
			slot.offset_left = -SEAT_W * 0.5
			slot.offset_right = SEAT_W * 0.5
			slot.offset_top = 36.0
			slot.offset_bottom = 98.0
		"top_mid_right":
			slot.anchor_left = 0.66
			slot.anchor_right = 0.66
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
	set_process(_fps_pill.visible)


func _apply_theme(animate: bool) -> void:
	var tt := ThemeManager.get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var muted_col: Color = tt["text_muted"]
	var accent: Color = tt["accent"]
	var primary_btn: Color = tt["primary_btn"]
	var primary_fg: Color = tt["primary_btn_text"]
	var err_col: Color = tt["error"]
	var success_col: Color = tt["success"]
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var border_std: Color = tt["border"]
	var sort_bg: Color = tt.get("sort_bg", elevated)
	var pill_glass := Color(surface.r, surface.g, surface.b, 0.94)
	var icon_accent: Color = primary_btn if is_light else accent

	var ring_uv := _compute_drop_ring_uv()
	if _is_portrait:
		# Clean borderless atmospheric gradient outside Zone 3 (no double outer rail)
		ThemeManager.apply_table_backdrop(_background, false, false, Vector2(0.5, 0.2), 0.0, 0.14, false)
		if _p_zone3_arena != null:
			var blended_arena: Color = tt["bg_main"].lerp(surface, 0.42)
			var arena_sb := ThemeManager.make_stylebox(blended_arena, border_std, 28, 1, 0)
			arena_sb.set_content_margin_all(0.0)
			_p_zone3_arena.add_theme_stylebox_override("panel", arena_sb)
		if _p_arena_clip != null:
			_p_arena_clip.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_main"].lerp(surface, 0.42), Color.TRANSPARENT, 28, 0, 0))
		if _p_arena_bg != null:
			var p_ring_uv := _compute_portrait_ring_uv()
			ThemeManager.apply_table_backdrop(_p_arena_bg, animate, true, p_ring_uv, -0.22, 0.178)
		_update_edge_fade_textures(tt)
	else:
		ThemeManager.apply_table_backdrop(_background, animate, true, ring_uv, 0.036, 0.155)

	ThemeManager.morph_panel_style(_info_cluster_pill, pill_glass, border_std, 999, 1, 8, Vector2(0, 3), animate, 0.22)
	ThemeManager.attach_specular_rim(_info_cluster_pill, 999, 0.14, 0.03)
	_match_info_label.add_theme_color_override("font_color", text_col)

	ThemeManager.morph_panel_style(_fps_pill, pill_glass, border_std, 999, 1, 6, Vector2(0, 2), animate, 0.22)
	_fps_label.add_theme_color_override("font_color", sec_col)

	ThemeManager.morph_panel_style(_controls_cluster_pill, pill_glass, border_std, 999, 1, 8, Vector2(0, 3), animate, 0.22)
	ThemeManager.style_button(_theme_btn, elevated, border_std, text_col, 999, 1, 2)
	ThemeManager.style_button(_mute_btn, elevated, border_std, text_col, 999, 1, 2)
	ThemeManager.style_button(_hub_btn, Color(err_col.r, err_col.g, err_col.b, 0.18) if not _is_portrait else elevated, border_std, text_col, 999, 1, 2)
	_theme_btn.text = "" if _is_portrait else str(tt["name"]).split(" ")[0]
	if _p_hub_icon != null:
		_p_hub_icon.icon_color = text_col
	if _p_theme_icon != null:
		_p_theme_icon.icon_color = icon_accent
	if _p_history_icon != null:
		_p_history_icon.icon_color = sec_col
	if _history_btn != null:
		ThemeManager.style_button(_history_btn, elevated, border_std, text_col, 999, 1, 2)
	if _p_mute_icon != null:
		_p_mute_icon.icon_color = err_col if ThemeManager.sound_muted else sec_col
		_p_mute_icon.kind = "sound_off" if ThemeManager.sound_muted else "sound_on"
	_apply_m2_surfaces_theme(tt)

	if _p_hand_title != null:
		_p_hand_title.add_theme_color_override("font_color", sec_col)
	if _p_sel_pill != null:
		var sel_pill_bg := accent if is_light else Color(accent.r, accent.g, accent.b, 0.20)
		var sel_pill_bd := primary_btn if is_light else Color(accent.r, accent.g, accent.b, 0.45)
		if _p_sel_pill_sb == null:
			_p_sel_pill_sb = ThemeManager.make_stylebox(sel_pill_bg, sel_pill_bd, 999, 1, 0)
			_p_sel_pill.add_theme_stylebox_override("panel", _p_sel_pill_sb)
		else:
			_p_sel_pill_sb.bg_color = sel_pill_bg
			_p_sel_pill_sb.border_color = sel_pill_bd
	if _p_sel_lbl != null:
		_p_sel_lbl.add_theme_color_override("font_color", tt["accent_text"] if is_light else accent)
	if _p_decl_pill != null:
		var decl_bg := Color(elevated.r, elevated.g, elevated.b, 0.96)
		if _p_decl_pill_sb == null:
			_p_decl_pill_sb = ThemeManager.make_stylebox(decl_bg, border_std, 999, 1, 8, Vector2(0, 3))
			_p_decl_pill.add_theme_stylebox_override("panel", _p_decl_pill_sb)
		else:
			_p_decl_pill_sb.bg_color = decl_bg
			_p_decl_pill_sb.border_color = border_std
			_p_decl_pill_sb.shadow_color = tt["shadow"]
	if _p_decl_prefix != null:
		_p_decl_prefix.add_theme_color_override("font_color", sec_col)
	if _p_pile_count_lbl != null:
		_p_pile_count_lbl.add_theme_color_override("font_color", sec_col)
	if _p_scroll_track != null:
		_p_scroll_track.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt.get("surface_neutral", elevated), Color.TRANSPARENT, 999, 0, 0))
	if _p_scroll_thumb != null:
		_p_scroll_thumb.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(icon_accent, Color.TRANSPARENT, 999, 0, 0))

	ThemeManager.morph_panel_style(_claim_banner_pill, Color(elevated.r, elevated.g, elevated.b, 0.94), border_std, 999, 1, 10, Vector2(0, 4), animate, 0.22)
	ThemeManager.attach_specular_rim(_claim_banner_pill, 999, 0.14, 0.03)
	_declared_prefix_label.add_theme_color_override("font_color", sec_col)
	_pile_dot_label.add_theme_color_override("font_color", muted_col)
	_pile_prefix_label.add_theme_color_override("font_color", sec_col)
	_pile_count_label.add_theme_color_override("font_color", text_col)
	_event_label.add_theme_color_override("font_color", sec_col)

	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	var rev_trim: Color = err_col if _last_reveal_was_bluff else success_col
	var scrim_col := Motion.get_scrim_color(-1.0)
	_rank_picker_anchor.color = scrim_col
	_reveal_backdrop_overlay.color = scrim_col
	_match_over_overlay.color = scrim_col
	ThemeManager.morph_panel_style(_reveal_strip_panel, solid_modal, rev_trim, 26, 2, 24, Vector2(0, 10), animate, 0.22)
	_reveal_outcome_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, Color(rev_trim.r, rev_trim.g, rev_trim.b, 0.45), 999, 1, 0))
	_reveal_outcome_label.add_theme_color_override("font_color", text_col)
	ThemeManager.morph_panel_style(_rank_picker_panel, solid_modal, border_std, 26, 1, 24, Vector2(0, 10), animate, 0.22)
	_rank_title_label.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_rank_cancel_btn, elevated, border_std, text_col, 999, 1, 0)
	_refresh_rank_picker_styles(tt)

	ThemeManager.morph_panel_style(_hand_count_pill, Color(elevated.r, elevated.g, elevated.b, 0.92), border_std, 999, 1, 4, Vector2(0, 2), animate, 0.22)
	_hand_count_label.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_sort_btn, sort_bg, border_std, text_col, 999, 1, 4)
	ThemeManager.style_button(_clear_sel_btn, Color(err_col.r, err_col.g, err_col.b, 0.16), Color(err_col.r, err_col.g, err_col.b, 0.48), err_col if is_light else text_col, 999, 1, 4)

	_apply_button_hierarchy_style(tt)

	ThemeManager.morph_panel_style(_modal_panel, solid_modal, border_std, 26, 1, 28, Vector2(0, 12), animate, 0.22)
	_winner_label.add_theme_color_override("font_color", text_col)
	_stats_label.add_theme_color_override("font_color", sec_col)
	ThemeManager.style_button(_rematch_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 10)
	ThemeManager.style_button(_back_to_hub_btn, elevated, border_std, text_col, 999, 1, 4)

	_leave_overlay.color = scrim_col
	ThemeManager.morph_panel_style(_leave_panel, solid_modal, border_std, 26, 1, 26, Vector2(0, 10), animate, 0.22)
	_leave_title_label.add_theme_color_override("font_color", text_col)
	_leave_desc_label.add_theme_color_override("font_color", sec_col)
	ThemeManager.style_button(_stay_btn, elevated, border_std, text_col, 999, 1, 2)
	ThemeManager.style_button(_confirm_leave_btn, tt["call_bluff_btn"], Color.TRANSPARENT, tt["call_bluff_text"], 999, 0, 6)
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
	for rc_slot in _reveal_active_slots:
		var rcv: Variant = rc_slot.get("card_view", null)
		if rcv is CardView:
			(rcv as CardView).apply_theme_colors()
	_refresh_opponent_badges(true)
	call_deferred("_update_drop_ring_coords")


func _compute_drop_ring_uv() -> Vector2:
	if _background != null and _background.size.x > 10.0 and _background.size.y > 10.0 and _pile_stack_ctrl != null:
		var pr := _pile_stack_ctrl.get_global_rect()
		if pr.size.y > 10.0:
			return pr.get_center() / _background.size
	return Vector2(0.5, 0.445)


func _compute_portrait_ring_uv() -> Vector2:
	if _p_arena_bg != null and _p_arena_bg.size.x > 10.0 and _p_arena_bg.size.y > 10.0 and _pile_stack_ctrl != null:
		var ar := _p_arena_bg.get_global_rect()
		var pr := _pile_stack_ctrl.get_global_rect()
		if pr.size.y > 10.0 and ar.size.y > 10.0:
			return (pr.get_center() - ar.position) / ar.size
	return Vector2(0.5, 0.56)


func _update_drop_ring_coords() -> void:
	if _is_portrait:
		if _p_arena_bg != null and _p_arena_bg.material is ShaderMaterial:
			(_p_arena_bg.material as ShaderMaterial).set_shader_parameter("drop_ring_center", _compute_portrait_ring_uv())
	elif _background != null and _background.material is ShaderMaterial:
		(_background.material as ShaderMaterial).set_shader_parameter("drop_ring_center", _compute_drop_ring_uv())


func _apply_button_hierarchy_style(tt: Dictionary) -> void:
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var primary_btn: Color = tt["primary_btn"]
	var primary_fg: Color = tt["primary_btn_text"]
	var bluff_col: Color = tt["call_bluff_btn"]
	var bluff_fg: Color = tt["call_bluff_text"]
	var text_col: Color = tt["text_primary"]
	var text_dis: Color = tt["text_disabled"]
	var border_std: Color = tt["border"]
	var is_light := bool(tt.get("is_light", false))

	var dis_bg: Color = tt["disabled_bg"]
	var dis_border: Color = tt["disabled_border"]
	var dis_sb := ThemeManager.make_stylebox(dis_bg, dis_border, 999, 1, 0)
	var focus_ring_col := Color(text_col.r, text_col.g, text_col.b, 0.72)

	# Play (Primary CTA — theme's primary button color + high-contrast text)
	var play_norm := ThemeManager.make_stylebox(primary_btn, Color.TRANSPARENT, 999, 0, 10, Vector2(0, 4))
	play_norm.shadow_color = Color(primary_btn.r, primary_btn.g, primary_btn.b, 0.28)
	var play_hover := ThemeManager.make_stylebox(primary_btn.darkened(0.06) if is_light else primary_btn.lerp(Color.WHITE, 0.08), Color.TRANSPARENT, 999, 0, 12, Vector2(0, 4))
	play_hover.shadow_color = Color(primary_btn.r, primary_btn.g, primary_btn.b, 0.34)
	var play_press := ThemeManager.make_stylebox(primary_btn.darkened(0.12), Color.TRANSPARENT, 999, 0, 4, Vector2(0, 1))
	var play_focus := ThemeManager.make_stylebox(primary_btn.darkened(0.08), focus_ring_col, 999, 2, 8, Vector2(0, 2))
	_set_button_styleboxes(_play_btn, play_norm, play_hover, play_press, play_focus, dis_sb, primary_fg, text_dis)

	# Call Bluff (High-stakes danger — deep crimson #C82342 on coral themes, #E03E52 semantic danger elsewhere)
	var bluff_rim := Color(1.0, 1.0, 1.0, 0.22) if bluff_col != tt["error"] else Color.TRANSPARENT
	var bluff_bw := 1 if bluff_rim != Color.TRANSPARENT else 0
	var bluff_norm := ThemeManager.make_stylebox(bluff_col, bluff_rim, 999, bluff_bw, 8, Vector2(0, 3))
	bluff_norm.shadow_color = Color(bluff_col.r, bluff_col.g, bluff_col.b, 0.28)
	var bluff_hover := ThemeManager.make_stylebox(bluff_col.lightened(0.06), bluff_rim, 999, bluff_bw, 10, Vector2(0, 3))
	var bluff_press := ThemeManager.make_stylebox(bluff_col.darkened(0.14), Color.TRANSPARENT, 999, 0, 3, Vector2(0, 1))
	var bluff_focus := ThemeManager.make_stylebox(bluff_col, focus_ring_col, 999, 2, 6, Vector2(0, 2))
	_set_button_styleboxes(_call_bluff_btn, bluff_norm, bluff_hover, bluff_press, bluff_focus, dis_sb, bluff_fg, text_dis)

	# Pass (Secondary — surface_secondary + border + text_primary on dark; Baby Blue #97C6E0 + #243A49 on Light Theme)
	var pass_bg: Color = tt.get("pass_bg", elevated)
	var pass_fg: Color = tt.get("pass_text", text_col)
	var pass_border: Color = pass_bg.darkened(0.14) if is_light else border_std
	var pass_bw := 1
	var pass_hov_bg: Color = pass_bg.darkened(0.06) if is_light else tt.get("bg_hover", elevated.lightened(0.08))
	var pass_press_bg: Color = pass_bg.darkened(0.12)
	var pass_norm := ThemeManager.make_stylebox(pass_bg, pass_border, 999, pass_bw, 4, Vector2(0, 2))
	var pass_hover := ThemeManager.make_stylebox(pass_hov_bg, accent, 999, 1, 5, Vector2(0, 2))
	var pass_press := ThemeManager.make_stylebox(pass_press_bg, pass_border, 999, 1, 2, Vector2(0, 1))
	var pass_focus := ThemeManager.make_stylebox(pass_hov_bg, accent, 999, 2, 4, Vector2(0, 2))
	_set_button_styleboxes(_pass_btn, pass_norm, pass_hover, pass_press, pass_focus, dis_sb, pass_fg, text_dis)
	if _grace_continue_btn != null:
		var cont_norm := ThemeManager.make_stylebox(pass_bg, Color(accent.r, accent.g, accent.b, 0.55), 999, 1, 4, Vector2(0, 2))
		_set_button_styleboxes(_grace_continue_btn, cont_norm, pass_hover, pass_press, pass_focus, dis_sb, pass_fg, text_dis)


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
		_cancel_all_card_long_presses()
		_hide_card_preview(true)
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
	_last_pile_count_seen += count
	_sfx.play_sfx("play", 10 if player_id == _controller.local_player_id else 0)
	if player_id == _controller.local_player_id:
		Motion.haptic(20, 0.50)
	_spawn_flying_cards(player_id, mini(count, 4))
	_set_transient_phase_status("Cards played", 0.55)
	var actor := "You" if player_id == _controller.local_player_id else _controller.get_player_name(player_id)
	var cw := "card" if count == 1 else "cards"
	_record_history("%s played %d %s · Rank %s" % [actor, count, cw, CardData.rank_name(declared_rank)], "play")
	if player_id != _controller.local_player_id:
		if _is_portrait:
			_show_table_toast("%s played %d %s · Rank %s" % [_controller.get_player_name(player_id), count, cw, CardData.rank_name(declared_rank)], "info", 1.5)
		else:
			_show_table_toast("%s played %dx %s" % [_controller.get_player_name(player_id), count, CardData.rank_name(declared_rank)], "info", 1.4)


func _on_player_passed(player_id: int) -> void:
	_suppressed_statuses.erase(player_id)
	_sfx.play_sfx("pass")
	if player_id == _controller.local_player_id:
		Motion.haptic(20, 0.50)
	var actor := "You" if player_id == _controller.local_player_id else _controller.get_player_name(player_id)
	_record_history("%s passed" % actor, "pass")


func _on_pile_cleared() -> void:
	_clear_selection()
	_snapshot_suppressed_statuses()
	var cleared_n := _last_pile_count_seen
	_last_pile_count_seen = 0
	if cleared_n > 0:
		_record_history("Pile cleared (%d %s)" % [cleared_n, "card" if cleared_n == 1 else "cards"], "clear")
	else:
		_record_history("Pile cleared", "clear")
	_last_pile_visual_count = -1
	_transient_phase_text = ""
	if _transient_phase_timer != null:
		_transient_phase_timer.stop()
	_sfx.play_sfx("pass")


func _on_bluff_resolved(res: Dictionary) -> void:
	_clear_selection()
	_cancel_all_card_long_presses()
	_hide_card_preview(true)
	# Snapshot pre-challenge counts so badges & hand tray never spoil the penalty before reveal flips
	_display_hand_counts_snapshot = _last_known_hand_counts.duplicate(true)
	_suppress_hand_sync_during_reveal = true
	var picked := int(res.get("pile_picked_up_count", 0))
	var caller_id := int(res.get("caller_id", -1))
	var accused_id := int(res.get("accused_id", -1))
	var loser_id := int(res.get("loser_id", -1))
	_last_pile_count_seen = 0
	_pending_penalty_sweep = {
		"loser_id": loser_id,
		"count": picked,
	}
	_suppressed_statuses.erase(caller_id)
	_suppressed_statuses.erase(accused_id)
	_transient_phase_text = "Bluff challenged"
	if _transient_phase_timer != null:
		_transient_phase_timer.start(0.32)
	_sfx.play_sfx("bluff", 16)
	var was_bluff := bool(res.get("was_bluff", false))
	Motion.haptic(42 if was_bluff else 24, 0.85 if was_bluff else 0.55)
	var caller_name := "You" if caller_id == _controller.local_player_id else _controller.get_player_name(caller_id)
	var loser_name := "You" if loser_id == _controller.local_player_id else _controller.get_player_name(loser_id)
	var pcw := "card" if picked == 1 else "cards"
	if was_bluff:
		_record_history("%s called Bluff — caught lying (+%d %s)" % [caller_name, picked, pcw], "bluff_caught")
	else:
		_record_history("Bluff failed — %s took %d %s" % [loser_name, picked, pcw], "bluff_failed")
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
	_cancel_all_card_long_presses()
	_hide_card_preview(true)
	_suppress_hand_sync_during_reveal = false
	_pending_penalty_sweep.clear()
	if _sweep_sync_timer != null:
		_sweep_sync_timer.stop()
	_hide_reveal_strip()
	_close_history_drawer()
	_transient_phase_text = ""
	if _transient_phase_timer != null:
		_transient_phase_timer.stop()
	var wname := "You" if winner_id == _controller.local_player_id else _controller.get_player_name(winner_id)
	_record_history("%s won the match" % wname, "win")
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
	if _is_portrait:
		_match_info_label.text = "Bluff · %d Decks" % _match_deck_count if _match_deck_count > 1 else "Bluff · %s" % _short_preset_label(_match_rule_preset)
	else:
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
		_center_focal_vbox.visible = not _is_portrait
		if _p_center_stack != null:
			_p_center_stack.visible = true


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
	var is_light := bool(tt.get("is_light", false))
	var accent: Color = tt["accent"]
	var active_ink: Color = tt["primary_btn"] if is_light else accent
	var err_col: Color = tt["error"]
	var warn_col: Color = tt["warning"]
	var success: Color = tt["success"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var muted_col: Color = tt["text_muted"]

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
		var action_chip: PanelContainer = entry.get("action_chip", null)
		var chip_lbl: Label = entry.get("chip_lbl", null)
		var p_status_lbl: Label = entry.get("status_lbl", null)
		var is_p_card := bool(entry.get("is_portrait_card", false))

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
		var dur := 0.0 if (force_snap or Motion.reduced_motion or not is_inside_tree()) else (0.28 if is_p_card else Motion.DUR_TURN_TRANSITION)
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
		if is_p_card and p_status_lbl != null:
			var disp_txt := chip_txt
			if disp_txt.is_empty():
				disp_txt = "Thinking…" if is_turn else "Waiting"
			elif disp_txt.begins_with("Played "):
				disp_txt = disp_txt.trim_prefix("Played ").replace("x ", "× ")
			elif disp_txt.contains("x "):
				disp_txt = disp_txt.replace("x ", "× ")
			elif disp_txt.begins_with("Caught! "):
				disp_txt = disp_txt.replace("Caught! ", "Caught ")
			elif disp_txt == "BLUFF!":
				disp_txt = "Bluff!"
			elif disp_txt == "0 cards • Out":
				disp_txt = "Out"
			elif disp_txt == "Turn":
				disp_txt = "Thinking…" if _controller.is_seat_thinking(pid) else "Ready"
			p_status_lbl.clip_text = true
			p_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			p_status_lbl.text = disp_txt
			var st_col: Color = sec_col
			if is_turn:
				st_col = active_ink
			elif disp_txt.begins_with("Bluff") or disp_txt.begins_with("Caught") or disp_txt.begins_with("False"):
				st_col = err_col
			elif disp_txt == "Disconnected":
				st_col = warn_col
			elif disp_txt == "Out":
				st_col = success
			elif chip_txt.is_empty():
				st_col = muted_col
			p_status_lbl.add_theme_color_override("font_color", st_col)
			var cards_unit: Label = entry.get("cards_unit_lbl", null)
			if cards_unit != null:
				cards_unit.add_theme_color_override("font_color", muted_col)
		elif action_chip != null and chip_lbl != null:
			action_chip.visible = not chip_txt.is_empty()
			if action_chip.visible:
				var chip_bg: Color = status_info["bg"]
				var chip_border: Color = status_info["border"]
				var chip_ink: Color = status_info["ink"]
				var chip_sb: StyleBoxFlat = entry.get("chip_sb", null)
				if chip_sb == null:
					chip_sb = ThemeManager.make_stylebox(chip_bg, chip_border, 999, 1 if chip_border != Color.TRANSPARENT else 0, 2, Vector2(0, 1))
					entry["chip_sb"] = chip_sb
					action_chip.add_theme_stylebox_override("panel", chip_sb)
				else:
					chip_sb.bg_color = chip_bg
					chip_sb.border_color = chip_border
					chip_sb.set_border_width_all(1 if chip_border != Color.TRANSPARENT else 0)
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
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt["accent_text"]
	var primary_btn: Color = tt["primary_btn"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var border_std: Color = tt["border"]
	var idle_shadow: Color = tt["shadow"]
	var is_light := bool(tt.get("is_light", false))
	var glyph_accent: Color = primary_btn if is_light else accent

	# Active turn: surface_secondary with clean 2px theme accent border. Idle: surface_elevated with 1px subtle border.
	var pill_sb: StyleBoxFlat = entry["pill_sb"]
	var halo_glow := Color(accent.r, accent.g, accent.b, 0.26)
	pill_sb.bg_color = surface.lerp(elevated, t)
	pill_sb.border_color = border_std.lerp(accent, t)
	pill_sb.set_border_width_all(2 if t >= 0.2 else 1)
	pill_sb.shadow_color = idle_shadow.lerp(halo_glow, t)
	pill_sb.shadow_size = int(round(lerpf(6.0, 12.0, t)))

	var av_sb_var: Variant = entry.get("avatar_sb", null)
	if av_sb_var is StyleBoxFlat:
		var av_sb := av_sb_var as StyleBoxFlat
		av_sb.bg_color = elevated.lerp(accent, t)
		av_sb.border_color = border_std.lerp(accent, t)
	var av_lbl_v: Variant = entry.get("avatar_lbl", null)
	if av_lbl_v is Label:
		(av_lbl_v as Label).add_theme_color_override("font_color", text_col.lerp(on_accent, t))
	var cards_ic_v: Variant = entry.get("cards_icon", null)
	if cards_ic_v is UiIconScene:
		(cards_ic_v as UiIconScene).icon_color = sec_col.lerp(glyph_accent, t)

	var halo_var: Variant = entry.get("halo_ring", null)
	if halo_var is SeatHaloRing:
		var halo_node := halo_var as SeatHaloRing
		halo_node.halo_color = accent
		halo_node.blend = t

	var turn_dot: UiIconScene = entry["turn_dot"]
	turn_dot.icon_color = glyph_accent
	turn_dot.modulate.a = t
	turn_dot.scale = Vector2.ONE * lerpf(0.55, 1.0, t)

	var count_sb_var: Variant = entry.get("count_sb", null)
	if count_sb_var is StyleBoxFlat:
		var count_sb := count_sb_var as StyleBoxFlat
		count_sb.bg_color = elevated.lerp(accent, t)
		count_sb.border_color = border_std.lerp(accent, t)
		(entry["count_lbl"] as Label).add_theme_color_override("font_color", text_col.lerp(on_accent, t))
	else:
		(entry["count_lbl"] as Label).add_theme_color_override("font_color", text_col)
	(entry["name_lbl"] as Label).add_theme_color_override("font_color", sec_col.lerp(text_col, 0.65 + 0.35 * t))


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
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var err_col: Color = tt["error"]
	var warn_col: Color = tt["warning"]
	var success: Color = tt["success"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var border_std: Color = tt["border"]

	var info := _controller.get_player_info(pid)
	var is_disconnected := raw_status == "Bot Takeover" or str(info.get("personality_label", "")) == "Bot (Takeover)"
	if is_disconnected:
		return {"text": "Disconnected", "bg": surface.lerp(warn_col, 0.20), "border": Color(warn_col.r, warn_col.g, warn_col.b, 0.45), "ink": text_col}

	if cards_left <= 0:
		if is_finished or winner_id == pid or pending_win != pid:
			return {"text": "0 cards • Out", "bg": surface.lerp(success, 0.20), "border": Color(success.r, success.g, success.b, 0.45), "ink": text_col}
		return {"text": "0 cards", "bg": surface.lerp(accent, 0.20), "border": accent, "ink": text_col}

	if raw_status.begins_with("BLUFF") or raw_status.begins_with("Caught") or raw_status.begins_with("False"):
		return {"text": raw_status, "bg": surface.lerp(err_col, 0.22), "border": Color(err_col.r, err_col.g, err_col.b, 0.50), "ink": text_col}

	if is_turn:
		return {"text": "Turn", "bg": elevated, "border": accent, "ink": text_col}

	if raw_status.is_empty() or raw_status == "Ready" or raw_status == "Waiting":
		return {"text": "", "bg": elevated, "border": Color.TRANSPARENT, "ink": sec_col}

	return {"text": raw_status, "bg": elevated, "border": border_std, "ink": text_col}


func _refresh_center_table(pub: Dictionary) -> void:
	var tt := ThemeManager.get_table_theme()
	var accent: Color = tt["primary_btn"] if bool(tt.get("is_light", false)) else tt["accent"]
	var text_col: Color = tt["text_primary"]

	var pile_count := int(pub.get("center_pile_count", 0))
	var declared_rank := int(pub.get("current_declared_rank", 0))
	var seq_next := int(pub.get("sequential_next_rank", 1))

	if _controller.config != null and _controller.config.uses_sequential_ranks():
		var active_seq := declared_rank if declared_rank > 0 else seq_next
		_declared_prefix_label.text = "Declared"
		_declared_rank_label.text = CardData.rank_name(active_seq)
		_declared_rank_label.add_theme_color_override("font_color", accent)
		if _p_decl_prefix != null and _p_decl_rank != null:
			_p_decl_prefix.text = "Declared ·"
			_p_decl_rank.text = CardData.rank_name(active_seq)
			_p_decl_rank.visible = true
			_p_decl_rank.add_theme_color_override("font_color", accent)
	elif declared_rank > 0:
		_declared_prefix_label.text = "Declared"
		_declared_rank_label.text = CardData.rank_name(declared_rank)
		_declared_rank_label.add_theme_color_override("font_color", accent)
		if _p_decl_prefix != null and _p_decl_rank != null:
			_p_decl_prefix.text = "Declared ·"
			_p_decl_rank.text = CardData.rank_name(declared_rank)
			_p_decl_rank.visible = true
			_p_decl_rank.add_theme_color_override("font_color", accent)
	else:
		_declared_prefix_label.text = "Round"
		_declared_rank_label.text = "Free lead"
		_declared_rank_label.add_theme_color_override("font_color", text_col)
		if _p_decl_prefix != null and _p_decl_rank != null:
			_p_decl_prefix.text = "Free lead"
			_p_decl_rank.text = ""
			_p_decl_rank.visible = false

	_pile_count_label.text = str(pile_count)
	if _p_pile_count_lbl != null:
		if pile_count <= 0:
			_p_pile_count_lbl.text = "Pile empty"
		elif pile_count == 1:
			_p_pile_count_lbl.text = "1 card in pile"
		else:
			_p_pile_count_lbl.text = "%d cards in pile" % pile_count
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
	var err_col: Color = tt["error"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var success: Color = tt["success"]
	var is_light := bool(tt.get("is_light", false))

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
		col = err_col
	elif not _transient_phase_text.is_empty():
		msg = _transient_phase_text
		col = err_col if _transient_phase_text == "Bluff challenged" else text_col
	elif pending_win != -1:
		if pending_win == _controller.local_player_id:
			msg = "Waiting on opponents"
			col = sec_col
		else:
			msg = "Bluff check — %s played last cards" % _controller.get_player_name(pending_win)
			col = err_col if _controller.can_player_call_bluff(_controller.local_player_id) else sec_col
	elif _controller.is_human_turn():
		msg = "Your turn"
		col = text_col
	else:
		msg = "Waiting for %s" % _controller.get_player_name(current_pid)
		col = sec_col

	_event_label.add_theme_color_override("font_color", col)
	if _p_phase_lbl != null and _p_phase_pill != null:
		var p_surface: Color = tt["surface_elevated"]
		var p_sec: Color = tt["surface_secondary"]
		var p_border: Color = tt["border"]
		var p_accent: Color = tt["accent"]
		var use_accent := false
		var p_tint: Color = sec_col
		if is_finished:
			p_tint = success
			use_accent = true
		elif _controller.is_human_turn() and not _controller.is_bluff_reveal_active() and _transient_phase_text.is_empty() and pending_win == -1:
			p_tint = p_accent
			use_accent = true
		elif _controller.is_bluff_reveal_active() or _transient_phase_text == "Bluff challenged" or (pending_win != -1 and pending_win != _controller.local_player_id):
			p_tint = err_col
			use_accent = true
		_p_phase_lbl.text = msg if msg.length() <= 26 else ("Bluff check" if pending_win != -1 else msg)
		var ph_bg := p_surface.lerp(p_tint, 0.22) if use_accent else p_sec
		var ph_bd := Color(p_tint.r, p_tint.g, p_tint.b, 0.50) if use_accent else p_border
		var ph_fg := text_col if (use_accent or is_light) else sec_col
		if _p_phase_pill_sb == null:
			_p_phase_pill_sb = ThemeManager.make_stylebox(ph_bg, ph_bd, 999, 1, 0)
			_p_phase_pill.add_theme_stylebox_override("panel", _p_phase_pill_sb)
		else:
			_p_phase_pill_sb.bg_color = ph_bg
			_p_phase_pill_sb.border_color = ph_bd
		_p_phase_lbl.add_theme_color_override("font_color", ph_fg)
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
		c.set_custom_card_size(Vector2(66.0, 92.0), 6)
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
	proxy.set_custom_card_size(pile_size, clampi(roundi(pile_size.x * 0.09), 5, 11))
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

	if not is_inside_tree() or origins.is_empty():
		return

	var pile_size := Vector2(66.0, 92.0)
	var dest_center := _pile_stack_ctrl.get_global_rect().get_center()
	var base_pile_idx := maxi(0, _pile_card_nodes.size() - origins.size())
	var fly_dur := 0.12 if Motion.reduced_motion else Motion.DUR_CARD_MOVE
	var stagger := 0.0 if Motion.reduced_motion else FLIGHT_STAGGER_SEC

	for i in range(origins.size()):
		var orig: Dictionary = origins[i]
		var start_center: Vector2 = orig["pos"]
		var start_sz: Vector2 = orig["size"]
		var start_rot := float(orig["rot"])
		var layer_idx := (base_pile_idx + i) % PILE_LAYER_OFFSETS.size()
		var land_offset: Vector2 = PILE_LAYER_OFFSETS[layer_idx]
		var target_pos := dest_center + land_offset - pile_size * 0.5
		var target_rot: float = PILE_LAYER_ANGLES[layer_idx] if Motion.reduced_motion else clampf(PILE_LAYER_ANGLES[layer_idx], -8.0, 8.0)

		var proxy := _acquire_flight_proxy(pile_size)
		proxy.pivot_offset = pile_size * 0.5
		proxy.global_position = start_center - pile_size * 0.5
		proxy.scale = Vector2(start_sz.x / pile_size.x, start_sz.y / pile_size.y)
		proxy.rotation_degrees = 0.0 if Motion.reduced_motion else (start_rot + randf_range(-4.0, 4.0))
		proxy.modulate = Color(1.0, 1.0, 1.0, 0.98)
		_active_flight_proxies.append(proxy)

		var tw := create_tween()
		proxy.set_meta("_flight_tw", tw)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if i > 0 and stagger > 0.0:
			tw.tween_interval(float(i) * stagger)
		tw.tween_property(proxy, "global_position", target_pos, fly_dur)
		tw.parallel().tween_property(proxy, "scale", Vector2(1.04, 1.04) if not Motion.reduced_motion else Vector2.ONE, fly_dur * 0.55)
		tw.parallel().tween_property(proxy, "rotation_degrees", target_rot, fly_dur)
		var is_last := (i == origins.size() - 1)
		tw.tween_callback(func() -> void:
			_release_flight_proxy(proxy)
			if is_last and not Motion.reduced_motion and not _pile_card_nodes.is_empty():
				var top_pile := _pile_card_nodes[_pile_card_nodes.size() - 1]
				if is_instance_valid(top_pile):
					top_pile.pivot_offset = top_pile.card_size * 0.5
					top_pile.scale = Vector2(1.08, 1.08)
					var stw := create_tween()
					stw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
					stw.tween_property(top_pile, "scale", Vector2.ONE, 0.14)
		)


func _get_seat_origin_global(pid: int) -> Vector2:
	if pid == _controller.local_player_id:
		var hr := _hand_scroll.get_global_rect()
		return hr.get_center()
	if _opponent_badges.has(pid):
		var pill: Control = _opponent_badges[pid]["pill"]
		return pill.get_global_rect().get_center()
	return Vector2(size.x * 0.5, 64.0)


static func compute_hand_layout(tray_w: float, count: int) -> Dictionary:
	return compute_hand_layout_for_mode(tray_w, count, false)


static func compute_hand_layout_for_mode(tray_w: float, count: int, is_port: bool) -> Dictionary:
	var safe_w := maxf(tray_w, 100.0)
	var card_w := HAND_CARD_W
	var card_h := 96.0
	var pad_x := HAND_H_PAD
	var min_step := MIN_READABLE_STEP
	var max_step := 74.0 if count <= 5 else 54.0
	var top_y := HAND_CARD_TOP_Y

	if is_port:
		if count <= 7:
			card_w = 74.0
			card_h = 106.0
			pad_x = 12.0
			min_step = 44.0
			max_step = 86.0 # 12px gap when space allows
			top_y = 14.0
		elif count <= 13:
			card_w = 66.0
			card_h = 96.0
			pad_x = 10.0
			min_step = 25.0
			max_step = 74.0
			top_y = 20.0
		elif count <= 20:
			card_w = 66.0
			card_h = 94.0
			pad_x = 16.0
			min_step = 28.0
			max_step = 72.0
			top_y = 22.0
		else:
			card_w = 66.0
			card_h = 94.0
			pad_x = 16.0
			min_step = 32.0
			max_step = 72.0
			top_y = 22.0

	if count <= 0:
		return {"step": 0.0, "start_x": 0.0, "content_w": safe_w, "needs_scroll": false, "card_size": Vector2(card_w, card_h), "pad_x": pad_x, "top_y": top_y}
	if count == 1:
		return {
			"step": 0.0,
			"start_x": maxf(pad_x, floorf((safe_w - card_w) * 0.5)),
			"content_w": maxf(safe_w, card_w + pad_x * 2.0),
			"needs_scroll": false,
			"card_size": Vector2(card_w, card_h),
			"pad_x": pad_x,
			"top_y": top_y,
		}
	var inner_w := maxf(safe_w - pad_x * 2.0, card_w)
	var raw_step := (inner_w - card_w) / float(count - 1)
	var step := clampf(raw_step, min_step, max_step)
	var span_w := card_w + step * float(count - 1)
	var needs_scroll := span_w > inner_w + 0.5
	var content_w := (span_w + pad_x * 2.0) if needs_scroll else safe_w
	var start_x := pad_x if needs_scroll else floorf((safe_w - span_w) * 0.5)
	return {
		"step": step,
		"start_x": start_x,
		"content_w": content_w,
		"needs_scroll": needs_scroll,
		"card_size": Vector2(card_w, card_h),
		"pad_x": pad_x,
		"top_y": top_y,
	}


func _update_portrait_hand_header(total_cards: int) -> void:
	if _p_hand_title == null or _p_sel_pill == null or _p_sel_lbl == null:
		return
	var sel_n := _selected_ids.size()
	var is_narrow := ViewportManager.logical_size.x < 405.0
	if sel_n > 0 and is_narrow:
		_p_hand_title.text = "Hand · %d" % total_cards
	else:
		_p_hand_title.text = "Your hand · %d %s" % [total_cards, "card" if total_cards == 1 else "cards"]
	_p_sel_pill.visible = sel_n > 0
	if sel_n > 0:
		_p_sel_lbl.text = ("%d sel" % sel_n) if ViewportManager.logical_size.x < 405.0 else ("%d selected" % sel_n)


func _refresh_hand_tray(allow_reflow_anim: bool = true) -> void:
	var hand := _controller.get_human_hand()
	# Track stable presentation-only deal/pickup order without mutating BluffEngine hand order
	for c_raw in hand:
		var raw_iid := int(c_raw["instance_id"])
		if not _deal_seq_map.has(raw_iid):
			_deal_seq_map[raw_iid] = _next_deal_seq
			_next_deal_seq += 1

	match _sort_mode:
		SortMode.SUIT:
			hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if int(a["suit"]) != int(b["suit"]):
					return int(a["suit"]) < int(b["suit"])
				if int(a["rank"]) != int(b["rank"]):
					return int(a["rank"]) < int(b["rank"])
				return int(a["instance_id"]) < int(b["instance_id"])
			)
		SortMode.DEAL:
			hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var sa := int(_deal_seq_map.get(int(a["instance_id"]), 0))
				var sb := int(_deal_seq_map.get(int(b["instance_id"]), 0))
				if sa != sb:
					return sa < sb
				return int(a["instance_id"]) < int(b["instance_id"])
			)
		_:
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
			var want_sel := _selected_ids.has(iid)
			if cv.selected != want_sel:
				cv.set_selected(want_sel, false)
		else:
			cv = CardViewScene.new()
			cv.setup_from_dict(c_dict, true, false)
			cv.set_selected(_selected_ids.has(iid), false)
			cv.card_pressed.connect(_on_card_tapped)
			cv.card_long_press_started.connect(_on_card_long_press_started)
			cv.card_long_press_ended.connect(_on_card_long_press_ended)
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
	_update_portrait_hand_header(n)
	_clear_sel_btn.visible = not _selected_ids.is_empty()

	_layout_hand_cards(allow_reflow_anim and had_existing)
	if not had_existing:
		call_deferred("_layout_hand_cards", false)


func _layout_hand_cards(animate: bool) -> void:
	if _controller == null or _hand_scroll == null or _hand_hbox == null or not _hand_scroll.is_inside_tree():
		return
	var n := _last_hand_order_ids.size()
	var tray_w := _hand_scroll.size.x
	if tray_w < 100.0:
		tray_w = (ViewportManager.logical_size.x - 20.0) if _is_portrait else 742.0
	var layout := compute_hand_layout_for_mode(tray_w, n, _is_portrait)
	var step := float(layout["step"])
	var start_x := float(layout["start_x"])
	var content_w := float(layout["content_w"])
	var needs_scroll := bool(layout["needs_scroll"])
	var tier_sz: Vector2 = layout["card_size"]
	var top_y := float(layout["top_y"])
	var tray_h := 142.0 if _is_portrait else 118.0

	_current_hand_card_size = tier_sz
	_hand_scroll.set_content_width(content_w, tray_h, tier_sz.x)
	if not needs_scroll:
		_hand_scroll.scroll_horizontal = 0.0

	var use_fan := (not _is_portrait) and n >= 3 and n <= 16
	var reflow_dur := Motion.DUR_HAND_REFLOW if animate else 0.0
	for i in range(n):
		var iid := _last_hand_order_ids[i]
		if not _hand_views.has(iid) or not is_instance_valid(_hand_views[iid]):
			continue
		var cv := _hand_views[iid] as CardView
		if cv.card_size != tier_sz:
			cv.set_custom_card_size(tier_sz, clampi(roundi(tier_sz.x * 0.09), 5, 11))
		var target_pos := Vector2(start_x + float(i) * step, top_y)
		var target_angle := 0.0
		if use_fan:
			target_angle = lerpf(-4.0, 4.0, float(i) / float(maxi(1, n - 1)))
		if cv.has_meta("_just_spawned"):
			cv.remove_meta("_just_spawned")
			cv.animate_to_layout(target_pos, target_angle, 0.0)
		else:
			cv.animate_to_layout(target_pos, target_angle, reflow_dur)
	_hand_scroll.refresh_culling()
	call_deferred("_update_scroll_fades")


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
	if is_reveal or is_free or active_rank == 0 or not can_play:
		_play_btn.text = "Play (%d)" % sel_count if (sel_count > 0 and not is_reveal and (is_free or active_rank == 0)) else "Play"
	else:
		_play_btn.text = "Play %d× %s" % [sel_count, CardData.rank_name(active_rank)]

	_pass_btn.disabled = _is_action_pending or (not _controller.can_player_pass(_controller.local_player_id))
	var can_call := (not _is_action_pending) and _controller.can_player_call_bluff(_controller.local_player_id)
	_call_bluff_btn.disabled = not can_call
	if _grace_continue_btn != null:
		var ginfo := _controller.get_challenge_grace_info()
		var show_cont := bool(ginfo.get("active", false)) and (not is_reveal) and (not bool(pub.get("is_finished", false))) and (not is_my_turn or pending_win != -1)
		_grace_continue_btn.visible = show_cont
	_clear_sel_btn.visible = not _selected_ids.is_empty()
	_refresh_selection_guidance(pub)


func _compute_guidance_info(pub: Dictionary) -> Dictionary:
	var tt := ThemeManager.get_table_theme()
	var sec_col: Color = tt["text_secondary"]
	var accent: Color = tt["primary_btn"] if bool(tt.get("is_light", false)) else tt["accent"]
	var success: Color = tt["success"]
	var err_col: Color = tt["error"]
	var warn_col: Color = tt["warning"]

	if not _guidance_override_text.is_empty():
		return {"text": _guidance_override_text, "dot": err_col, "fg": err_col}

	var is_finished := bool(pub.get("is_finished", false))
	if is_finished:
		return {"text": "Match complete", "dot": success, "fg": sec_col}
	if _controller.is_bluff_reveal_active():
		return {"text": "Revealing played cards...", "dot": err_col, "fg": sec_col}

	var pending_win := int(pub.get("pending_winner_id", -1))
	if pending_win != -1:
		if pending_win == _controller.local_player_id:
			return {"text": "Waiting on opponents...", "dot": sec_col, "fg": sec_col}
		var pw_name := _controller.get_player_name(pending_win)
		return {"text": "%s played last cards · Call Bluff or wait" % pw_name, "dot": err_col, "fg": tt["text_primary"]}

	var max_cards := _controller.config.max_cards_per_turn if _controller.config != null else 4
	var sel_count := _selected_ids.size()
	if _controller.is_human_turn():
		if sel_count > max_cards:
			return {"text": "Max %d cards per turn" % max_cards, "dot": warn_col, "fg": warn_col}
		if sel_count > 0:
			return {"text": "%d selected · Ready to play" % sel_count, "dot": success, "fg": tt["text_primary"]}
		var active_rank := int(pub.get("current_declared_rank", 0))
		if active_rank == 0 and _controller.config != null and _controller.config.uses_sequential_ranks():
			active_rank = int(pub.get("sequential_next_rank", 1))
		if _controller.is_free_rank_lead() or active_rank == 0:
			return {"text": "Select 1–%d cards to start the round" % max_cards, "dot": accent, "fg": sec_col}
		return {"text": "Select 1–%d cards to play as Rank %s" % [max_cards, CardData.rank_name(active_rank)], "dot": accent, "fg": sec_col}

	var cur_pid := int(pub.get("current_player_id", -1))
	var cur_name := _controller.get_player_name(cur_pid)
	var last_pid := int(pub.get("last_play_player_id", -1))
	var last_cnt := int(pub.get("last_play_count", 0))
	if _controller.can_player_call_bluff(_controller.local_player_id) and last_pid != -1 and last_pid != _controller.local_player_id and last_cnt > 0:
		var lp_name := _controller.get_player_name(last_pid)
		return {"text": "%s played %d · Call Bluff or wait" % [lp_name, last_cnt], "dot": err_col, "fg": tt["text_primary"]}
	return {"text": "Waiting for %s..." % cur_name, "dot": sec_col, "fg": sec_col}


func _refresh_selection_guidance(pub: Dictionary) -> void:
	var info := _compute_guidance_info(pub)
	_guidance_last_text = str(info["text"])
	if _p_guidance_lbl != null:
		_p_guidance_lbl.text = _guidance_last_text
		_p_guidance_lbl.add_theme_color_override("font_color", info["fg"])
	if _p_guidance_dot != null:
		_p_guidance_dot.icon_color = info["dot"]


func _begin_action_lock() -> void:
	_is_action_pending = true
	if _action_lock_timer != null:
		_action_lock_timer.start(0.90 if _controller.is_lan_mode else 0.45)


func _clear_action_pending() -> void:
	_is_action_pending = false
	if _action_lock_timer != null and not _action_lock_timer.is_stopped():
		_action_lock_timer.stop()


func _on_card_tapped(instance_id: int) -> void:
	if _is_action_pending or _controller.is_bluff_reveal_active() or _rank_picker_anchor.visible or (_history_overlay != null and _history_overlay.visible):
		return
	if not _controller.is_human_turn():
		return
	var pub := _controller.get_public_state()
	if int(pub.get("pending_winner_id", -1)) != -1:
		return

	var max_cards := _controller.config.max_cards_per_turn if _controller.config != null else 4
	var is_deselect := _selected_ids.has(instance_id)
	if is_deselect:
		_selected_ids.erase(instance_id)
	else:
		if _selected_ids.size() >= max_cards:
			_guidance_override_text = "Max %d cards per turn" % max_cards
			if _guidance_override_timer != null:
				_guidance_override_timer.start(1.4)
			_refresh_selection_guidance(pub)
			_sfx.play_sfx("pass")
			Motion.haptic(18, 0.45)
			return
		_selected_ids.append(instance_id)

	Motion.haptic(12, 0.35)
	_sfx.play_sfx("deselect" if is_deselect else "select", 0)
	if _hand_views.has(instance_id):
		var cv := _hand_views[instance_id] as CardView
		cv.set_selected(_selected_ids.has(instance_id), true)
		_ensure_card_visible(cv)
	_update_portrait_hand_header(_last_hand_order_ids.size())
	_refresh_action_buttons(pub)


func _ensure_card_visible(cv: CardView) -> void:
	if _hand_scroll == null or cv == null or not is_inside_tree():
		return
	var tray_w := _hand_scroll.size.x
	var max_s := _hand_scroll.get_max_scroll()
	if tray_w < 50.0 or max_s <= 1.0:
		return
	var cur := _hand_scroll.scroll_horizontal
	var card_left := cv.position.x
	var card_right := cv.position.x + cv.card_size.x
	var target := cur
	var margin := 12.0
	if card_left < cur + margin:
		target = maxf(0.0, card_left - margin)
	elif card_right > cur + tray_w - margin:
		target = minf(max_s, card_right - tray_w + margin)
	if absf(target - cur) < 2.0:
		return
	_hand_scroll.scroll_to_x(target, 0.0 if Motion.reduced_motion else 0.18)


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
	_cancel_all_card_long_presses()
	_hide_card_preview(true)
	_close_history_drawer()
	for rb in _rank_picker_buttons:
		rb.release_focus()
		rb.button_pressed = false
	for pb in _p_rank_buttons:
		pb.release_focus()
		pb.button_pressed = false
	if _p_rank_subtitle != null:
		var sel_n := _selected_ids.size()
		_p_rank_subtitle.text = "Playing %d %s face down" % [sel_n, "card" if sel_n == 1 else "cards"]
	_refresh_rank_picker_styles(ThemeManager.get_table_theme())
	if _is_portrait and _p_rank_sheet != null:
		_open_portrait_rank_sheet()
	else:
		Motion.open_modal(_rank_picker_anchor, _rank_picker_panel, Motion.DUR_MODAL_ENTER)
	_sfx.play_sfx("select", 8)


func _collapse_rank_picker() -> void:
	if _rank_picker_anchor == null or not _rank_picker_anchor.visible:
		return
	if _is_portrait and _p_rank_sheet != null:
		_close_portrait_rank_sheet()
	else:
		Motion.close_modal(_rank_picker_anchor, _rank_picker_panel, Callable(), Motion.DUR_MODAL_EXIT)


func _open_portrait_rank_sheet() -> void:
	_rank_center.visible = false
	_p_rank_sheet.visible = true
	_rank_picker_anchor.visible = true
	_apply_bottom_sheet_safe_padding(_p_rank_sheet_margin, 20, 14, 20, 16)
	if _rank_sheet_tween != null and _rank_sheet_tween.is_valid():
		_rank_sheet_tween.kill()
	var vp_h := ViewportManager.logical_size.y
	if vp_h < 100.0:
		vp_h = 915.0
	var sheet_h := maxf(_p_rank_sheet.size.y, _p_rank_sheet.get_combined_minimum_size().y)
	if sheet_h < 220.0:
		sheet_h = 330.0
	var target_y := roundf(vp_h - sheet_h)
	_p_rank_sheet.anchor_left = 0.0
	_p_rank_sheet.anchor_right = 1.0
	_p_rank_sheet.anchor_top = 1.0
	_p_rank_sheet.anchor_bottom = 1.0
	_p_rank_sheet.offset_left = 0.0
	_p_rank_sheet.offset_right = 0.0
	_p_rank_sheet.offset_bottom = 0.0
	_p_rank_sheet.offset_top = -roundf(sheet_h)
	_p_rank_sheet.scale = Vector2.ONE
	Motion.animate_frosted_in(_rank_picker_anchor, 0.74, Motion.DUR_SCRIM_BLUR)
	if Motion.reduced_motion or not is_inside_tree():
		_p_rank_sheet.modulate = Color.WHITE
		_p_rank_sheet.position = Vector2(0.0, target_y)
		return
	_p_rank_sheet.modulate = Color.WHITE
	_p_rank_sheet.position = Vector2(0.0, roundf(vp_h))
	_rank_sheet_tween = create_tween()
	_rank_sheet_tween.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_rank_sheet_tween.tween_property(_p_rank_sheet, "position:y", target_y, Motion.DUR_MODAL_ENTER)
	_rank_sheet_tween.tween_callback(func() -> void:
		if is_instance_valid(_p_rank_sheet):
			_p_rank_sheet.position = Vector2(0.0, target_y)
			_p_rank_sheet.scale = Vector2.ONE
	)


func _close_portrait_rank_sheet() -> void:
	if _rank_sheet_tween != null and _rank_sheet_tween.is_valid():
		_rank_sheet_tween.kill()
	Motion.animate_frosted_out(_rank_picker_anchor, Callable(), 0.18)
	if Motion.reduced_motion or not is_inside_tree():
		_rank_picker_anchor.visible = false
		_p_rank_sheet.offset_bottom = 0.0
		return
	var vp_h := ViewportManager.logical_size.y
	if vp_h < 100.0:
		vp_h = 915.0
	_rank_sheet_tween = create_tween()
	_rank_sheet_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_rank_sheet_tween.tween_property(_p_rank_sheet, "position:y", vp_h, Motion.DUR_MODAL_EXIT)
	_rank_sheet_tween.tween_callback(func() -> void:
		if is_instance_valid(_rank_picker_anchor):
			_rank_picker_anchor.visible = false
	)


func _refresh_rank_picker_styles(tt: Dictionary) -> void:
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var primary_btn: Color = tt["primary_btn"]
	var primary_fg: Color = tt["primary_btn_text"]
	var text_col: Color = tt["text_primary"]
	var border_std: Color = tt["border"]
	var focus_sb := ThemeManager.make_stylebox(elevated, accent, 999, 2, 4)
	var press_sb := ThemeManager.make_stylebox(primary_btn, accent, 999, 1, 4)
	for rb in _rank_picker_buttons:
		ThemeManager.style_button(rb, elevated, border_std, text_col, 999, 1, 2)
		rb.add_theme_stylebox_override("focus", focus_sb)
		rb.add_theme_stylebox_override("pressed", press_sb)
		rb.add_theme_color_override("font_pressed_color", primary_fg)
	var is_light := bool(tt.get("is_light", false))
	var p_pill_bg: Color = elevated
	var p_pill_hov: Color = tt.get("bg_hover", elevated.darkened(0.06) if is_light else elevated.lightened(0.08))
	var p_pill_fg: Color = text_col
	var sheen_col := Color(1.0, 1.0, 1.0, 0.28) if is_light else Color(1.0, 1.0, 1.0, 0.08)
	var p_focus_sb := ThemeManager.make_stylebox(p_pill_bg, accent, 14, 2, 4)
	var p_press_sb := ThemeManager.make_stylebox(primary_btn, Color.TRANSPARENT, 14, 0, 6)
	var p_hov_sb := ThemeManager.make_stylebox(p_pill_hov, border_std, 14, 1, 3)
	for pb in _p_rank_buttons:
		ThemeManager.style_button(pb, p_pill_bg, border_std, p_pill_fg, 14, 1, 2)
		pb.add_theme_stylebox_override("hover", p_hov_sb)
		pb.add_theme_stylebox_override("focus", p_focus_sb)
		pb.add_theme_stylebox_override("pressed", p_press_sb)
		pb.add_theme_color_override("font_color", p_pill_fg)
		pb.add_theme_color_override("font_hover_color", p_pill_fg)
		pb.add_theme_color_override("font_focus_color", p_pill_fg)
		pb.add_theme_color_override("font_pressed_color", primary_fg)
		if pb.has_meta("_top_sheen"):
			var ts := pb.get_meta("_top_sheen") as ColorRect
			if is_instance_valid(ts):
				ts.color = sheen_col


func _on_rank_picker_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var active_panel: Control = _p_rank_sheet if (_is_portrait and _p_rank_sheet != null) else _rank_picker_panel
		if not active_panel.get_global_rect().has_point(event.global_position):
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
	Motion.haptic(35, 0.75)
	_begin_action_lock()
	var res := _controller.request_call_bluff(_controller.local_player_id)
	if not res.get("ok", false):
		_clear_action_pending()
		_event_label.text = str(res.get("error", "Cannot call bluff"))
		_refresh_action_buttons(_controller.get_public_state())


func _on_continue_grace_pressed() -> void:
	Motion.haptic(10, 0.4)
	_sfx.play_sfx("select")
	_controller.request_skip_grace_window(_controller.local_player_id)


func _kill_reveal_flip_tweens() -> void:
	for tw in _reveal_flip_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_reveal_flip_tweens.clear()


func _show_table_toast(msg: String, kind: String = "info", hold_sec: float = 1.8) -> void:
	if _table_toast_banner != null:
		_table_toast_banner.show_toast(msg, kind, hold_sec)


func _setup_reveal_pool_holder() -> void:
	if _reveal_pool_holder != null:
		return
	_reveal_pool_holder = Control.new()
	_reveal_pool_holder.name = "RevealPoolHolder"
	_reveal_pool_holder.visible = false
	_reveal_pool_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reveal_pool_holder)


func _create_reveal_slot() -> Dictionary:
	_reveal_alloc_count += 1
	var slot := Control.new()
	slot.visible = false
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reveal_pool_holder.add_child(slot)

	var vp := SubViewport.new()
	# 3x Retina backing resolution for razor-sharp flipped cards and LIE badges
	vp.size = REVEAL_VP_SIZE * REVEAL_SUPERSAMPLE
	vp.size_2d_override = REVEAL_VP_SIZE
	vp.size_2d_override_stretch = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# 3x supersampled resolution (252x342) already delivers smooth AA without mobile TBDR MSAA resolve overhead
	vp.msaa_2d = Viewport.MSAA_DISABLED
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	slot.add_child(vp)

	var card_view := CardViewScene.new()
	card_view.shadow_size_override = 2
	card_view.setup_from_dict({"instance_id": -1, "rank": 1, "suit": 0}, false, true)
	card_view.set_custom_card_size(Vector2(74.0, 104.0), 7)
	card_view.position = Vector2(5.0, 5.0)
	vp.add_child(card_view)

	var tex_rect := TextureRect.new()
	tex_rect.size = Vector2(REVEAL_VP_SIZE)
	tex_rect.pivot_offset = Vector2(REVEAL_VP_SIZE) * 0.5
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex_rect.texture = vp.get_texture()
	var mat := ShaderMaterial.new()
	mat.shader = CardFlipShader
	mat.set_shader_parameter("flip_progress", 1.0)
	mat.set_shader_parameter("perspective_strength", 0.18)
	tex_rect.material = mat
	slot.add_child(tex_rect)

	return {
		"slot": slot,
		"vp": vp,
		"card_view": card_view,
		"tex_rect": tex_rect,
		"mat": mat,
		"pooled": true,
	}


func _prewarm_reveal_pool() -> void:
	if not is_inside_tree():
		return
	_setup_reveal_pool_holder()
	while _reveal_pool.size() + _reveal_active_slots.size() < MAX_REVEAL_POOL:
		var entry := _create_reveal_slot()
		var vp := entry["vp"] as SubViewport
		if DisplayServer.get_name() != "headless":
			# Render 1 tiny warm frame so Vulkan framebuffer & card_flip.gdshader pipeline compile upfront
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_reveal_pool.append(entry)


func _acquire_reveal_slot() -> Dictionary:
	_setup_reveal_pool_holder()
	if not _reveal_pool.is_empty():
		var entry: Dictionary = _reveal_pool.pop_back()
		if is_instance_valid(entry.get("slot", null)):
			return entry
	var overflow := _create_reveal_slot()
	overflow["pooled"] = false
	return overflow


func _release_active_reveal_slots() -> void:
	_kill_reveal_flip_tweens()
	for entry in _reveal_active_slots:
		var slot: Control = entry.get("slot", null)
		var vp: SubViewport = entry.get("vp", null)
		var tex_rect: TextureRect = entry.get("tex_rect", null)
		if is_instance_valid(vp):
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if is_instance_valid(tex_rect):
			tex_rect.modulate = Color.WHITE
		if is_instance_valid(slot):
			if bool(entry.get("pooled", true)) and _reveal_pool_holder != null and is_instance_valid(_reveal_pool_holder):
				slot.visible = false
				if slot.get_parent() != _reveal_pool_holder:
					slot.reparent(_reveal_pool_holder, false)
				_reveal_pool.append(entry)
			else:
				if slot.get_parent() != null:
					slot.get_parent().remove_child(slot)
				slot.queue_free()
	_reveal_active_slots.clear()
	if _reveal_strip_panel != null and _reveal_strip_panel.has_meta("_modal_tw"):
		var mtw_var: Variant = _reveal_strip_panel.get_meta("_modal_tw")
		if mtw_var is Tween and (mtw_var as Tween).is_valid():
			(mtw_var as Tween).kill()
		_reveal_strip_panel.remove_meta("_modal_tw")
	if _reveal_backdrop_overlay != null:
		_reveal_backdrop_overlay.color = Motion.get_scrim_color(0.56)
	for child in _reveal_cards_hbox.get_children():
		_reveal_cards_hbox.remove_child(child)
		child.queue_free()


func _destroy_reveal_pool() -> void:
	_release_active_reveal_slots()
	for entry in _reveal_pool:
		var slot: Control = entry.get("slot", null)
		if is_instance_valid(slot):
			slot.queue_free()
	_reveal_pool.clear()


func _show_reveal_strip(res: Dictionary) -> void:
	_release_active_reveal_slots()

	var cards: Array = res.get("revealed_cards", [])
	var declared := int(res.get("declared_rank", 1))
	var was_bluff := bool(res.get("was_bluff", false))
	_last_reveal_was_bluff = was_bluff
	var outcome := _controller.format_bluff_outcome(res)
	var tt := ThemeManager.get_table_theme()
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var text_col: Color = tt["text_primary"]
	var err_col: Color = tt["error"]
	var success: Color = tt["success"]
	var trim_col: Color = err_col if was_bluff else success

	_reveal_banner_label.text = "Caught lying!" if was_bluff else "Truthful play!"
	_reveal_banner_label.add_theme_color_override("font_color", err_col if was_bluff else success)
	_reveal_outcome_label.text = str(outcome["event_text"])
	_reveal_outcome_label.add_theme_color_override("font_color", text_col)

	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	if _reveal_panel_sb == null:
		_reveal_panel_sb = ThemeManager.make_stylebox(solid_modal, trim_col, 22, 2, 18, Vector2(0, 8))
	else:
		_reveal_panel_sb.bg_color = solid_modal
		_reveal_panel_sb.border_color = trim_col
	if _reveal_strip_panel.has_meta("_morph_tw"):
		var rmtw: Variant = _reveal_strip_panel.get_meta("_morph_tw")
		if rmtw is Tween and (rmtw as Tween).is_valid():
			(rmtw as Tween).kill()
		_reveal_strip_panel.remove_meta("_morph_tw")
	_reveal_strip_panel.add_theme_stylebox_override("panel", _reveal_panel_sb)
	_reveal_panel_sb.shadow_color = Color(trim_col.r, trim_col.g, trim_col.b, 0.22)
	var pill_tint := elevated.lerp(trim_col, 0.14)
	if _reveal_outcome_sb == null:
		_reveal_outcome_sb = ThemeManager.make_stylebox(pill_tint, Color(trim_col.r, trim_col.g, trim_col.b, 0.40), 999, 1, 0)
	else:
		_reveal_outcome_sb.bg_color = pill_tint
		_reveal_outcome_sb.border_color = Color(trim_col.r, trim_col.g, trim_col.b, 0.40)
	_reveal_outcome_pill.add_theme_stylebox_override("panel", _reveal_outcome_sb)

	_center_focal_vbox.visible = false
	if _p_center_stack != null:
		_p_center_stack.visible = false
	var reduced := Motion.reduced_motion
	var count := cards.size()
	var use_two_rows := _is_portrait and count >= 5
	var card_sz := Vector2(74.0, 104.0) if (_is_portrait and count <= 3) else Vector2(66.0, 92.0)
	var slot_sz := card_sz + Vector2(10.0, 10.0)
	var gap := 6 if (_is_portrait and count >= 4) else 10
	_reveal_cards_hbox.add_theme_constant_override("separation", gap)
	_reveal_cards_hbox.custom_minimum_size = Vector2(0.0, slot_sz.y * 2.0 + 8.0 if use_two_rows else slot_sz.y)

	var row_containers: Array[HBoxContainer] = []
	if use_two_rows:
		var wrap := VBoxContainer.new()
		wrap.alignment = BoxContainer.ALIGNMENT_CENTER
		wrap.add_theme_constant_override("separation", 8)
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reveal_cards_hbox.add_child(wrap)
		var r1 := HBoxContainer.new()
		r1.alignment = BoxContainer.ALIGNMENT_CENTER
		r1.add_theme_constant_override("separation", gap)
		r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r2 := HBoxContainer.new()
		r2.alignment = BoxContainer.ALIGNMENT_CENTER
		r2.add_theme_constant_override("separation", gap)
		r2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(r1)
		wrap.add_child(r2)
		row_containers = [r1, r2]
	var split_idx := int(ceil(float(count) * 0.5))

	for i in range(count):
		var c: Dictionary = cards[i]
		var fan_offset := lerpf(-4.0, 4.0, float(i) / float(maxi(1, count - 1))) if (count > 1 and not use_two_rows) else 0.0
		var entry := _acquire_reveal_slot()
		_reveal_active_slots.append(entry)
		var slot: Control = entry["slot"]
		var vp: SubViewport = entry["vp"]
		var card_view: CardView = entry["card_view"]
		var tex_rect: TextureRect = entry["tex_rect"]
		var mat: ShaderMaterial = entry["mat"]

		slot.custom_minimum_size = slot_sz
		slot.size = slot_sz
		slot.visible = true
		var target_parent: Node = row_containers[0 if i < split_idx else 1] if use_two_rows else _reveal_cards_hbox
		if slot.get_parent() != target_parent:
			slot.reparent(target_parent, false)

		# Fixed REVEAL_VP_SIZE avoids mid-match framebuffer reallocation; tex_rect scales cleanly
		card_view.set_card_data(int(c.get("instance_id", -1)), int(c.get("rank", 1)), int(c.get("suit", 0)))
		card_view.set_lie_highlight(int(c.get("rank", -1)) != declared)
		card_view.set_face_down(not reduced)
		card_view.apply_theme_colors()

		tex_rect.size = slot_sz
		tex_rect.pivot_offset = slot_sz * 0.5
		tex_rect.rotation_degrees = fan_offset
		tex_rect.modulate = Color.WHITE
		mat.set_shader_parameter("flip_progress", 1.0 if reduced else 0.0)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE if reduced else SubViewport.UPDATE_ALWAYS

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
				if not is_instance_valid(mat) or not is_instance_valid(card_view):
					return
				mat.set_shader_parameter("flip_progress", p)
				if p >= 0.5 and not bool(swapped["done"]):
					swapped["done"] = true
					card_view.set_face_down(false)
					if is_instance_valid(_sfx):
						_sfx.play_sfx("flip")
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
		_release_active_reveal_slots()
		_center_focal_vbox.visible = not _is_portrait
		if _p_center_stack != null:
			_p_center_stack.visible = true
		if on_closed.is_valid():
			on_closed.call()
		return
	Motion.close_modal(_reveal_backdrop_overlay, _reveal_strip_panel, func() -> void:
		_release_active_reveal_slots()
		_reveal_modal_container.visible = false
		_center_focal_vbox.visible = not _is_portrait
		if _p_center_stack != null:
			_p_center_stack.visible = true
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
		var vis_n := clampi(picked_count, 2, 8)
		_spawn_penalty_sweep(loser_id, vis_n)
		var sweep_wait := Motion.DUR_CARD_DRAW + SWEEP_STAGGER_SEC * float(maxi(0, vis_n - 1)) + 0.04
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
	var draw_dur := 0.12 if Motion.reduced_motion else Motion.DUR_CARD_DRAW
	var stag := 0.0 if Motion.reduced_motion else SWEEP_STAGGER_SEC

	for i in range(visual_count):
		var proxy := _acquire_flight_proxy(pile_size)
		proxy.pivot_offset = pile_size * 0.5
		var spread := (float(i) - float(visual_count - 1) * 0.5) * 9.0
		proxy.global_position = start_center + Vector2(spread, 0.0) - pile_size * 0.5
		proxy.scale = Vector2.ONE
		proxy.rotation_degrees = 0.0 if Motion.reduced_motion else lerpf(-8.0, 8.0, float(i) / float(maxi(1, visual_count - 1)))
		proxy.modulate = Color(1.0, 1.0, 1.0, 0.96)
		_active_flight_proxies.append(proxy)

		var tw := create_tween()
		proxy.set_meta("_flight_tw", tw)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if i > 0 and stag > 0.0:
			tw.tween_interval(float(i) * stag)
		tw.tween_property(proxy, "global_position", dest_center - pile_size * 0.5, draw_dur)
		tw.parallel().tween_property(proxy, "scale", target_scale, draw_dur)
		tw.parallel().tween_property(proxy, "rotation_degrees", 0.0 if Motion.reduced_motion else randf_range(-8.0, 8.0), draw_dur)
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
	_update_portrait_hand_header(_last_hand_order_ids.size())


func _on_toggle_sort() -> void:
	_sort_mode = (_sort_mode + 1) % 3
	match _sort_mode:
		SortMode.SUIT:
			_sort_btn.text = "Sort: Suit"
		SortMode.DEAL:
			_sort_btn.text = "Sort: Deal"
		_:
			_sort_btn.text = "Sort: Rank"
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
	_mute_btn.text = "" if _is_portrait else ("Muted" if ThemeManager.sound_muted else "SFX")
	if _p_mute_icon != null:
		var tt := ThemeManager.get_table_theme()
		_p_mute_icon.kind = "sound_off" if ThemeManager.sound_muted else "sound_on"
		_p_mute_icon.icon_color = tt["coral"] if ThemeManager.sound_muted else tt.get("text_secondary", tt["text_primary"])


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
	if _history_overlay != null and _history_overlay.visible:
		_close_history_drawer()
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
	_cancel_all_card_long_presses()
	_hide_card_preview(true)
	_close_history_drawer()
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


# ============================================================
# Phase M2 Helpers: Bottom Sheet, Preview, Guidance, History
# ============================================================

func _make_bottom_sheet_stylebox(bg: Color, _border: Color, shadow_sz: int = 22) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg.r, bg.g, bg.b, 1.0)
	sb.border_width_left = 0
	sb.border_width_right = 0
	sb.border_width_top = 0
	sb.border_width_bottom = 0
	sb.corner_radius_top_left = 26
	sb.corner_radius_top_right = 26
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	if shadow_sz > 0:
		sb.shadow_size = mini(shadow_sz, 12)
		sb.shadow_offset = Vector2(0.0, -3.0)
		var tm := ThemeManager.get_table_theme()
		var sh: Color = tm.get("shadow", Color(0.0, 0.0, 0.0, 0.34))
		sb.shadow_color = Color(sh.r, sh.g, sh.b, minf(sh.a, 0.34))
	return sb


func _apply_bottom_sheet_safe_padding(margin: MarginContainer, pad_l: int, pad_t: int, pad_r: int, extra_b: int) -> void:
	if margin == null:
		return
	var insets := ViewportManager.get_logical_safe_insets(get_viewport())
	margin.add_theme_constant_override("margin_left", pad_l)
	margin.add_theme_constant_override("margin_top", pad_t)
	margin.add_theme_constant_override("margin_right", pad_r)
	margin.add_theme_constant_override("margin_bottom", int(insets["bottom"]) + extra_b)


func _build_portrait_rank_sheet() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	_p_rank_sheet = PanelContainer.new()
	_p_rank_sheet.name = "PortraitRankSheet"
	_p_rank_sheet.visible = false
	_p_rank_sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_rank_picker_anchor.add_child(_p_rank_sheet)

	_p_rank_sheet_margin = MarginContainer.new()
	_p_rank_sheet.add_child(_p_rank_sheet_margin)
	_apply_bottom_sheet_safe_padding(_p_rank_sheet_margin, 16, 12, 16, 14)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_p_rank_sheet_margin.add_child(vb)

	var handle_cc := CenterContainer.new()
	_p_rank_handle = ColorRect.new()
	_p_rank_handle.custom_minimum_size = Vector2(36, 4)
	_p_rank_handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	handle_cc.add_child(_p_rank_handle)
	vb.add_child(handle_cc)

	var hdr := VBoxContainer.new()
	hdr.add_theme_constant_override("separation", 2)
	vb.add_child(hdr)

	_p_rank_title = Label.new()
	_p_rank_title.text = "Declare rank"
	_p_rank_title.add_theme_font_size_override("font_size", 17)
	if bold != null:
		_p_rank_title.add_theme_font_override("font", bold)
	hdr.add_child(_p_rank_title)

	_p_rank_subtitle = Label.new()
	_p_rank_subtitle.text = "Playing 1 card face down"
	_p_rank_subtitle.add_theme_font_size_override("font_size", 12)
	if semi != null:
		_p_rank_subtitle.add_theme_font_override("font", semi)
	hdr.add_child(_p_rank_subtitle)

	# Balanced 3-row symmetric rank grid (5 / 5 / centered 3 with identical pill widths)
	var rows_vbox := VBoxContainer.new()
	rows_vbox.name = "RankRowsVBox"
	rows_vbox.add_theme_constant_override("separation", 8)
	vb.add_child(rows_vbox)

	_p_rank_buttons.clear()
	_p_rank_rows.clear()
	var rank_groups := [
		[1, 2, 3, 4, 5],
		[6, 7, 8, 9, 10],
		[11, 12, 13],
	]
	for g_idx in range(rank_groups.size()):
		var grp: Array = rank_groups[g_idx]
		var row := HBoxContainer.new()
		row.name = "RankRow%d" % (g_idx + 1)
		row.add_theme_constant_override("separation", 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows_vbox.add_child(row)
		_p_rank_rows.append(row)

		if grp.size() == 3:
			var sp_l := Control.new()
			sp_l.custom_minimum_size = Vector2(46, 52)
			sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sp_l)

		for r_var in grp:
			var r := int(r_var)
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(46, 52)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.add_theme_font_size_override("font_size", 18)
			if bold != null:
				btn.add_theme_font_override("font", bold)
			btn.text = CardData.rank_name(r)
			var top_sheen := ColorRect.new()
			top_sheen.name = "TopSheen"
			top_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_sheen.set_anchors_preset(Control.PRESET_TOP_WIDE)
			top_sheen.offset_left = 10.0
			top_sheen.offset_right = -10.0
			top_sheen.offset_top = 0.5
			top_sheen.offset_bottom = 1.5
			top_sheen.color = Color(1.0, 1.0, 1.0, 0.08)
			btn.add_child(top_sheen)
			btn.set_meta("_top_sheen", top_sheen)
			Motion.attach_button_feedback(btn, 8)
			btn.pressed.connect(_on_rank_chosen.bind(r))
			_p_rank_buttons.append(btn)
			row.add_child(btn)

		if grp.size() == 3:
			var sp_r := Control.new()
			sp_r.custom_minimum_size = Vector2(46, 52)
			sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sp_r)

	_p_rank_cancel_btn = Button.new()
	_p_rank_cancel_btn.text = "Cancel"
	_p_rank_cancel_btn.custom_minimum_size = Vector2(0, 50)
	_p_rank_cancel_btn.add_theme_font_size_override("font_size", 15)
	if semi != null:
		_p_rank_cancel_btn.add_theme_font_override("font", semi)
	_p_rank_cancel_btn.pressed.connect(_collapse_rank_picker)
	vb.add_child(_p_rank_cancel_btn)


func _build_history_drawer() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	_history_overlay = ColorRect.new()
	_history_overlay.name = "HistoryDrawerOverlay"
	_history_overlay.visible = false
	_history_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_history_overlay.color = Motion.get_scrim_color(0.56)
	_history_overlay.gui_input.connect(_on_history_backdrop_input)
	add_child(_history_overlay)

	_history_panel = PanelContainer.new()
	_history_panel.name = "HistoryDrawerPanel"
	_history_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_history_overlay.add_child(_history_panel)

	_history_margin = MarginContainer.new()
	_history_panel.add_child(_history_margin)
	_apply_bottom_sheet_safe_padding(_history_margin, 16, 10, 16, 14)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_history_margin.add_child(vb)

	var hcc := CenterContainer.new()
	_history_handle = ColorRect.new()
	_history_handle.custom_minimum_size = Vector2(36, 4)
	_history_handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hcc.add_child(_history_handle)
	vb.add_child(hcc)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	_history_title_lbl = Label.new()
	_history_title_lbl.text = "Match history"
	_history_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_title_lbl.add_theme_font_size_override("font_size", 17)
	if bold != null:
		_history_title_lbl.add_theme_font_override("font", bold)
	hdr.add_child(_history_title_lbl)

	_history_count_pill = PanelContainer.new()
	_history_count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cp_pad := MarginContainer.new()
	cp_pad.add_theme_constant_override("margin_left", 9)
	cp_pad.add_theme_constant_override("margin_right", 9)
	cp_pad.add_theme_constant_override("margin_top", 2)
	cp_pad.add_theme_constant_override("margin_bottom", 2)
	_history_count_pill.add_child(cp_pad)
	_history_count_lbl = Label.new()
	_history_count_lbl.text = "0"
	_history_count_lbl.add_theme_font_size_override("font_size", 12)
	if bold != null:
		_history_count_lbl.add_theme_font_override("font", bold)
	cp_pad.add_child(_history_count_lbl)
	hdr.add_child(_history_count_pill)

	_history_close_btn = Button.new()
	_history_close_btn.text = "Close"
	_history_close_btn.custom_minimum_size = Vector2(72, 36)
	_history_close_btn.add_theme_font_size_override("font_size", 13)
	if semi != null:
		_history_close_btn.add_theme_font_override("font", semi)
	_history_close_btn.pressed.connect(_close_history_drawer)
	hdr.add_child(_history_close_btn)

	var scroll := ScrollContainer.new()
	scroll.name = "HistoryScroll"
	scroll.custom_minimum_size = Vector2(0, 180)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_history_list_vbox = VBoxContainer.new()
	_history_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_history_list_vbox)

	_history_empty_lbl = Label.new()
	_history_empty_lbl.text = "No moves yet — play cards to start the log."
	_history_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_history_empty_lbl.add_theme_font_size_override("font_size", 13)
	_history_list_vbox.add_child(_history_empty_lbl)


func _build_card_preview_overlay() -> void:
	_card_preview_cv = CardViewScene.new()
	_card_preview_cv.name = "LongPressPreviewCard"
	_card_preview_cv.visible = false
	_card_preview_cv.interactive = false
	_card_preview_cv.shadow_size_override = 16
	_card_preview_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_preview_cv.z_index = 20
	_card_preview_cv.set_custom_card_size(PREVIEW_CARD_SIZE, 10)
	_card_preview_cv.pivot_offset = PREVIEW_CARD_SIZE * 0.5
	_fx_layer.add_child(_card_preview_cv)


func _apply_m2_surfaces_theme(tt: Dictionary) -> void:
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var muted_col: Color = tt["text_muted"]
	var border_std: Color = tt["border"]
	var solid_bg := Color(surface.r, surface.g, surface.b, 1.0)
	var handle_col := Color(muted_col.r, muted_col.g, muted_col.b, 0.55)

	if _p_rank_sheet != null:
		_p_rank_sheet.add_theme_stylebox_override("panel", _make_bottom_sheet_stylebox(solid_bg, border_std, 26))
	if _p_rank_handle != null:
		_p_rank_handle.color = handle_col
	if _p_rank_title != null:
		_p_rank_title.add_theme_color_override("font_color", text_col)
	if _p_rank_subtitle != null:
		_p_rank_subtitle.add_theme_color_override("font_color", sec_col)
	if _p_rank_cancel_btn != null:
		ThemeManager.style_button(_p_rank_cancel_btn, elevated, border_std, text_col, 999, 1, 0)

	if _history_overlay != null:
		_history_overlay.color = Motion.get_scrim_color(0.56)
	if _history_panel != null:
		_history_panel.add_theme_stylebox_override("panel", _make_bottom_sheet_stylebox(solid_bg, border_std, 26))
	if _history_handle != null:
		_history_handle.color = handle_col
	if _history_title_lbl != null:
		_history_title_lbl.add_theme_color_override("font_color", text_col)
	if _history_count_pill != null:
		_history_count_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_std, 999, 1, 0))
	if _history_count_lbl != null:
		_history_count_lbl.add_theme_color_override("font_color", sec_col)
	if _history_close_btn != null:
		ThemeManager.style_button(_history_close_btn, elevated, border_std, text_col, 999, 1, 0)
	if _card_preview_cv != null:
		_card_preview_cv.apply_theme_colors()
	if _history_overlay != null and _history_overlay.visible:
		_rebuild_history_list()


func _record_history(text: String, kind: String = "info") -> void:
	_match_history.push_front({"text": text, "kind": kind})
	if _match_history.size() > MAX_HISTORY_ENTRIES:
		_match_history.resize(MAX_HISTORY_ENTRIES)
	if _history_overlay != null and _history_overlay.visible:
		_rebuild_history_list()


func _rebuild_history_list() -> void:
	if _history_list_vbox == null:
		return
	for ch in _history_list_vbox.get_children():
		_history_list_vbox.remove_child(ch)
		ch.queue_free()
	if _history_count_lbl != null:
		_history_count_lbl.text = str(_match_history.size())

	var tt := ThemeManager.get_table_theme()
	var elevated: Color = tt["surface_secondary"]
	var border_std: Color = tt["border"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var accent: Color = tt["primary_btn"] if bool(tt.get("is_light", false)) else tt["accent"]
	var crimson: Color = tt["error"]
	var success: Color = tt["success"]
	var semi := ThemeManager.get_semibold_font()

	if _match_history.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No moves yet — play cards to start the log."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", sec_col)
		_history_list_vbox.add_child(empty_lbl)
		return

	for entry_var in _match_history:
		var entry: Dictionary = entry_var
		var kind := str(entry.get("kind", "info"))
		var dot_col: Color = accent
		match kind:
			"bluff_caught": dot_col = crimson
			"bluff_failed": dot_col = success
			"win": dot_col = success
			"play": dot_col = accent
			"clear": dot_col = tt["warning"]
			_: dot_col = sec_col

		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_std, 12, 1, 0))
		var rpad := MarginContainer.new()
		rpad.add_theme_constant_override("margin_left", 10)
		rpad.add_theme_constant_override("margin_right", 10)
		rpad.add_theme_constant_override("margin_top", 7)
		rpad.add_theme_constant_override("margin_bottom", 7)
		row_card.add_child(rpad)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 8)
		rpad.add_child(rh)

		var dot := UiIconScene.new()
		dot.configure("dot", dot_col, Vector2(8, 8))
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rh.add_child(dot)

		var lbl := Label.new()
		lbl.text = str(entry.get("text", ""))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)
		if semi != null:
			lbl.add_theme_font_override("font", semi)
		lbl.add_theme_color_override("font_color", text_col)
		rh.add_child(lbl)
		_history_list_vbox.add_child(row_card)


func _open_history_drawer() -> void:
	if _history_overlay == null:
		return
	_cancel_all_card_long_presses()
	_hide_card_preview(true)
	_rebuild_history_list()
	_apply_bottom_sheet_safe_padding(_history_margin, 20, 14, 20, 16)
	var vp := ViewportManager.logical_size
	if vp.y < 100.0:
		vp = Vector2(412.0, 915.0)
	var max_h := vp.y * 0.54
	var sheet_h := clampf(max_h, 260.0, 490.0)
	_history_panel.offset_left = 0.0
	_history_panel.offset_right = 0.0
	_history_panel.offset_bottom = 0.0
	_history_panel.offset_top = -sheet_h
	_history_overlay.visible = true
	if _history_tween != null and _history_tween.is_valid():
		_history_tween.kill()
	Motion.animate_frosted_in(_history_overlay, 0.74, Motion.DUR_SCRIM_BLUR)
	var h_target_y := roundf(vp.y - sheet_h)
	_history_panel.scale = Vector2.ONE
	if Motion.reduced_motion or not is_inside_tree():
		_history_panel.position = Vector2(0.0, h_target_y)
		return
	_history_panel.position = Vector2(0.0, roundf(vp.y))
	_history_tween = create_tween()
	_history_tween.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_history_tween.tween_property(_history_panel, "position:y", h_target_y, Motion.DUR_MODAL_ENTER)
	_history_tween.tween_callback(func() -> void:
		if is_instance_valid(_history_panel):
			_history_panel.position = Vector2(0.0, h_target_y)
			_history_panel.scale = Vector2.ONE
	)
	_sfx.play_sfx("select", 8)


func _close_history_drawer() -> void:
	if _history_overlay == null or not _history_overlay.visible:
		return
	if _history_tween != null and _history_tween.is_valid():
		_history_tween.kill()
	Motion.animate_frosted_out(_history_overlay, Callable(), 0.16)
	if Motion.reduced_motion or not is_inside_tree():
		_history_overlay.visible = false
		return
	var vp_h := ViewportManager.logical_size.y
	if vp_h < 100.0:
		vp_h = 915.0
	_history_tween = create_tween()
	_history_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_history_tween.tween_property(_history_panel, "position:y", vp_h, Motion.DUR_MODAL_EXIT)
	_history_tween.tween_callback(func() -> void:
		if is_instance_valid(_history_overlay):
			_history_overlay.visible = false
	)


func _on_history_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _history_panel.get_global_rect().has_point(event.global_position):
			_close_history_drawer()


func _cancel_all_card_long_presses() -> void:
	for view in _hand_views.values():
		if is_instance_valid(view):
			(view as CardView).cancel_long_press()


func _on_card_long_press_started(instance_id: int, card_node: CardView) -> void:
	if _card_preview_cv == null or card_node == null:
		return
	if _controller.is_bluff_reveal_active() or _rank_picker_anchor.visible or (_history_overlay != null and _history_overlay.visible) or _leave_overlay.visible:
		return
	_active_preview_iid = instance_id
	_card_preview_cv.set_card_data(instance_id, card_node.rank, card_node.suit)
	_card_preview_cv.set_face_down(false)
	_card_preview_cv.apply_theme_colors()

	var vp := ViewportManager.logical_size
	if vp.x < 100.0:
		vp = Vector2(412.0, 915.0)
	var insets := ViewportManager.get_logical_safe_insets(get_viewport())
	var safe_l := float(insets["left"])
	var safe_r := float(insets["right"])
	var safe_t := float(insets["top"])

	var card_center_x := card_node.get_body_global_center().x
	var tray_top := _hand_scroll.get_global_rect().position.y
	if tray_top < 100.0:
		tray_top = vp.y - 290.0
	var target_x := clampf(card_center_x - PREVIEW_CARD_SIZE.x * 0.5, safe_l + 12.0, vp.x - safe_r - 12.0 - PREVIEW_CARD_SIZE.x)
	var target_y := maxf(safe_t + 10.0, tray_top - PREVIEW_CARD_SIZE.y - 10.0)
	_card_preview_cv.position = Vector2(target_x, target_y)
	_card_preview_cv.pivot_offset = PREVIEW_CARD_SIZE * 0.5
	_card_preview_cv.visible = true
	Motion.haptic(14, 0.40)

	if _card_preview_tween != null and _card_preview_tween.is_valid():
		_card_preview_tween.kill()
	if Motion.reduced_motion or not is_inside_tree():
		_card_preview_cv.scale = Vector2.ONE
		_card_preview_cv.modulate = Color.WHITE
		return
	_card_preview_cv.scale = Vector2(0.90, 0.90)
	_card_preview_cv.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_card_preview_tween = create_tween()
	_card_preview_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_card_preview_tween.tween_property(_card_preview_cv, "scale", Vector2.ONE, 0.14)
	_card_preview_tween.parallel().tween_property(_card_preview_cv, "modulate:a", 1.0, 0.12)


func _on_card_long_press_ended(instance_id: int) -> void:
	if _active_preview_iid == instance_id or _active_preview_iid == -1:
		_hide_card_preview(false)


func _hide_card_preview(immediate: bool = false) -> void:
	_active_preview_iid = -1
	if _card_preview_cv == null or not _card_preview_cv.visible:
		return
	if _card_preview_tween != null and _card_preview_tween.is_valid():
		_card_preview_tween.kill()
	if immediate or Motion.reduced_motion or not is_inside_tree():
		_card_preview_cv.visible = false
		_card_preview_cv.scale = Vector2.ONE
		_card_preview_cv.modulate = Color.WHITE
		return
	_card_preview_tween = create_tween()
	_card_preview_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_card_preview_tween.tween_property(_card_preview_cv, "modulate:a", 0.0, 0.10)
	_card_preview_tween.parallel().tween_property(_card_preview_cv, "scale", Vector2(0.94, 0.94), 0.10)
	_card_preview_tween.tween_callback(func() -> void:
		if is_instance_valid(_card_preview_cv):
			_card_preview_cv.visible = false
			_card_preview_cv.scale = Vector2.ONE
			_card_preview_cv.modulate = Color.WHITE
	)
