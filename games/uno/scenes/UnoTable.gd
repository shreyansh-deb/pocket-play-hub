extends Control
## Official UNO Classic, No Mercy & Flip Table UI (5-zone Portrait-first responsive layout).
## Unified cleanly to ThemeManager's 5 editorial themes while keeping Mattel card faces sharp.
## Enforces Pocket Play Anti-AI-Slop rules: SDF AA cards, shared materials, zero BackBufferCopy blurs,
## tabular counts, Motion reduced-motion compliance, and global Back stack.

const UnoCardViewScene := preload("res://games/uno/ui/UnoCardView.gd")
const HandTrayScrollerScene := preload("res://shared/cards/HandTrayScroller.gd")
const UiIconScene := preload("res://hub/ui/UiIcon.gd")
const ToastBannerScene := preload("res://hub/ui/ToastBanner.gd")

const HAND_H_PAD := 16.0
const MIN_READABLE_STEP := 34.0
const MAX_HISTORY_ENTRIES := 30
const PREVIEW_CARD_SIZE := Vector2(115.0, 161.0)

enum SortMode { COLOR, VALUE, DEAL }


class ArenaRingControl extends Control:
	var direction: int = 1
	var ring_color: Color = Color("#D72600")
	var inner_line_color: Color = Color(1.0, 1.0, 1.0, 0.08)
	var ring_phase_deg: float = 0.0:
		set(v):
			ring_phase_deg = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var rx := maxf(48.0, size.x * 0.44)
		var ry := maxf(42.0, size.y * 0.42)
		var pts := PackedVector2Array()
		var steps := 48
		for i in range(steps + 1):
			var ang := (float(i) / float(steps)) * TAU
			pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
		draw_polyline(pts, Color(ring_color.r, ring_color.g, ring_color.b, 0.36), 2.0, true)
		var inner_pts := PackedVector2Array()
		for i in range(steps + 1):
			var ang := (float(i) / float(steps)) * TAU
			inner_pts.append(c + Vector2(cos(ang) * (rx - 7.0), sin(ang) * (ry - 7.0)))
		draw_polyline(inner_pts, inner_line_color, 1.0, true)

		# Two directional chevron markers orbiting along top & bottom arcs
		for base_deg in [90.0, 270.0]:
			var ang := deg_to_rad(base_deg + ring_phase_deg)
			var p := c + Vector2(cos(ang) * rx, sin(ang) * ry)
			var tangent := Vector2(-sin(ang) * rx, cos(ang) * ry).normalized() * float(direction)
			var perp := Vector2(-tangent.y, tangent.x)
			var tip := p + tangent * 6.5
			var tail1 := p - tangent * 4.5 + perp * 4.5
			var tail2 := p - tangent * 4.5 - perp * 4.5
			draw_colored_polygon(PackedVector2Array([tip, tail1, tail2]), Color(ring_color.r, ring_color.g, ring_color.b, 0.88))


@onready var _background: ColorRect = $Background
@onready var _safe_margin: MarginContainer = $SafeMargin

var _controller: UnoMatchController = null
var _sfx: UnoSfx = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _main_vbox: VBoxContainer = null
var _back_btn: Button = null
var _title_pill: PanelContainer = null
var _title_lbl: Label = null
var _title_div_dot: Label = null
var _active_color_dot: Panel = null
var _active_color_lbl: Label = null
var _side_pill: PanelContainer = null
var _side_lbl: Label = null
var _history_btn: Button = null
var _mute_btn: Button = null
var _mute_icon: UiIcon = null
var _rules_btn: Button = null

var _opponents_container: VBoxContainer = null
var _opponents_hbox: HBoxContainer = null
var _opponents_grid: GridContainer = null
var _seat_widgets: Dictionary = {} # pid -> dict
var _arena_panel: PanelContainer = null
var _arena_ring: ArenaRingControl = null
var _dir_badge_lbl: Label = null
var _stack_badge_pill: PanelContainer = null
var _stack_badge_lbl: Label = null
var _stack_chain_lbl: Label = null
var _stack_pulse_tw: Tween = null
var _claim_badge_pill: PanelContainer = null
var _claim_badge_dot: Panel = null
var _claim_badge_lbl: Label = null
var _draw_pile_btn: Button = null
var _draw_back_card: UnoCardView = null
var _draw_front_card: UnoCardView = null
var _draw_count_lbl: Label = null
var _discard_holder: Control = null
var _discard_back_card: UnoCardView = null
var _discard_top_card: UnoCardView = null
var _discard_title_lbl: Label = null
var _status_pill: PanelContainer = null
var _status_lbl: Label = null

var _zone4_vbox: VBoxContainer = null
var _hand_info_pill: PanelContainer = null
var _hand_info_sb: StyleBoxFlat = null
var _hand_info_lbl: Label = null
var _sort_btn: Button = null
var _sort_icon: UiIcon = null
var _sort_lbl: Label = null
var _uno_btn: Button = null
var _uno_btn_lbl: Label = null
var _uno_pulse_tw: Tween = null
var _drawn_decision_box: HBoxContainer = null
var _play_drawn_btn: Button = null
var _drawn_bluff_btn: Button = null
var _keep_drawn_btn: Button = null
var _take_stack_btn: Button = null
var _liars_play_row: HBoxContainer = null
var _liars_play_up_btn: Button = null
var _liars_play_down_btn: Button = null
var _liars_challenge_row: HBoxContainer = null
var _liars_trust_btn: Button = null
var _liars_call_btn: Button = null
var _selected_liar_card_id: int = -1

var _zone5_panel: PanelContainer = null
var _hand_scroll: HandTrayScroller = null
var _hand_stage: Control = null
var _hand_views: Dictionary = {} # instance_id -> UnoCardView
var _deal_order: Array[int] = []
var _sort_mode: int = SortMode.COLOR
var _current_card_size: Vector2 = UnoCardViewScene.DEFAULT_CARD_SIZE
var _flight_layer: Control = null
var _preview_card: UnoCardView = null
var _preview_tween: Tween = null
var _active_preview_id: int = -1

var _toast: ToastBannerScene = null

# Modals
var _modal_pairs: Array[Dictionary] = []
var _wild_overlay: ColorRect = null
var _wild_panel: PanelContainer = null
var _wild_title_lbl: Label = null
var _wild_sub_lbl: Label = null
var _wild_grid: GridContainer = null
var _wild_grid_side_built: int = -1
var _wild_is_roulette_mode: bool = false
var _swap_overlay: ColorRect = null
var _swap_panel: PanelContainer = null
var _swap_sub_lbl: Label = null
var _swap_btns_vbox: VBoxContainer = null
var _roulette_overlay: ColorRect = null
var _roulette_panel: PanelContainer = null
var _roulette_title_lbl: Label = null
var _roulette_sub_lbl: Label = null
var _roulette_cards_flow: HBoxContainer = null
var _roulette_skip_btn: Button = null
var _roulette_tween: Tween = null
var _challenge_overlay: ColorRect = null
var _challenge_panel: PanelContainer = null
var _challenge_title_lbl: Label = null
var _challenge_sub_lbl: Label = null
var _challenge_hint_lbl: Label = null
var _challenge_accept_btn: Button = null
var _challenge_btn: Button = null

var _win_overlay: ColorRect = null
var _win_panel: PanelContainer = null
var _win_title_lbl: Label = null
var _win_pts_lbl: Label = null
var _win_rows_vbox: VBoxContainer = null
var _win_again_btn: Button = null
var _win_hub_btn: Button = null

var _leave_overlay: ColorRect = null
var _leave_panel: PanelContainer = null
var _leave_sub_lbl: Label = null
var _leave_stay_btn: Button = null
var _leave_confirm_btn: Button = null

var _history_overlay: ColorRect = null
var _history_panel: PanelContainer = null
var _history_list_vbox: VBoxContainer = null
var _history_empty_lbl: Label = null
var _history_close_btn: Button = null

var _rules_overlay: ColorRect = null
var _rules_panel: PanelContainer = null
var _rules_pace_lbl: Label = null
var _rules_pace_btns: Dictionary = {}
var _rules_lines_vbox: VBoxContainer = null
var _rules_close_btn: Button = null

var _discard_flight_locks: int = 0
var _skipped_until_msec: Dictionary = {}
var _thinking_pulse_pid: int = 0
var _thinking_pulse_tw: Tween = null

var _claim_overlay: ColorRect = null
var _claim_panel: PanelContainer = null
var _claim_sub_lbl: Label = null
var _claim_bait_btn: Button = null
var _claim_match_val_lbl: Label = null
var _claim_match_val_row: HBoxContainer = null
var _claim_match_col_lbl: Label = null
var _claim_num_grid: GridContainer = null
var _claim_act_row: HBoxContainer = null
var _claim_cancel_btn: Button = null
var _claim_pending_card_id: int = -1

var _liars_reveal_overlay: ColorRect = null
var _liars_reveal_panel: PanelContainer = null
var _liars_reveal_title_lbl: Label = null
var _liars_reveal_sub_lbl: Label = null
var _liars_reveal_card: UnoCardView = null
var _liars_reveal_verdict_pill: PanelContainer = null
var _liars_reveal_verdict_lbl: Label = null
var _liars_reveal_close_btn: Button = null
var _liars_reveal_tween: Tween = null

var _history_entries: Array[Dictionary] = []
var _last_dir_seen: int = 1
var _last_color_seen: int = UnoCardData.CardColor.RED
var _last_side_seen: int = UnoCardData.DeckSide.LIGHT
var _last_top_id_seen: int = -1
var _flip_last_draw_back_face: Dictionary = {}
var _ring_tween: Tween = null
var _is_portrait: bool = true
var _match_active: bool = true


func _ready() -> void:
	_rng.randomize()
	ViewportManager.apply_orientation_for_game("uno")

	_controller = UnoMatchController.new()
	_controller.set_network_manager(NetworkManager)
	add_child(_controller)

	_sfx = UnoSfx.new()
	add_child(_sfx)
	_sfx.set_muted(ThemeManager.sound_muted)

	_build_ui()
	_connect_signals()
	_apply_theme(false)
	_start_match_from_context()
	_on_layout_mode_changed(ViewportManager.is_portrait, ViewportManager.logical_size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_action()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_handle_back_action()


func _handle_back_action() -> void:
	if _liars_reveal_overlay != null and _liars_reveal_overlay.visible:
		_finish_liars_reveal_early()
		return
	if _claim_overlay != null and _claim_overlay.visible:
		_close_modal(_claim_overlay, _claim_panel)
		return
	if _roulette_overlay != null and _roulette_overlay.visible:
		_finish_roulette_early()
		return
	if _rules_overlay != null and _rules_overlay.visible:
		_close_modal(_rules_overlay, _rules_panel)
		return
	if _history_overlay != null and _history_overlay.visible:
		_close_modal(_history_overlay, _history_panel)
		return
	if _leave_overlay != null and _leave_overlay.visible:
		_close_modal(_leave_overlay, _leave_panel)
		return
	if _win_overlay != null and _win_overlay.visible:
		_exit_to_hub()
		return
	_open_leave_modal()


func _start_match_from_context() -> void:
	_history_entries.clear()
	_deal_order.clear()
	_clear_hand_views()
	_selected_liar_card_id = -1
	_claim_pending_card_id = -1
	_match_active = true

	var mode_id := str(NetworkManager.pending_match_config.get("uno_mode", "uno_classic"))
	var rs := UnoRuleset.from_mode_id(mode_id)
	if NetworkManager.session_mode == NetworkManager.SessionMode.LAN and NetworkManager.has_active_peer():
		var cfg := NetworkManager.room_config.duplicate(true)
		if not NetworkManager.pending_match_config.is_empty():
			for k in NetworkManager.pending_match_config.keys():
				cfg[k] = NetworkManager.pending_match_config[k]
		_controller.start_lan_match(cfg)
	else:
		var count := clampi(int(NetworkManager.pending_match_config.get("player_count", 4)), 2, 8)
		_controller.start_offline_match(rs, count, 0)

	_rebuild_opponent_seats()
	_sync_rules_modal_content()
	_apply_theme(false)
	_refresh_all(false)
	_append_history("Match started (%s)" % rs.mode_title, UnoCardData.color_to_color(UnoCardData.CardColor.YELLOW))


func _connect_signals() -> void:
	ThemeManager.theme_changed.connect(func() -> void:
		_apply_theme(true)
	)
	ViewportManager.layout_mode_changed.connect(_on_layout_mode_changed)
	get_tree().root.size_changed.connect(_refresh_safe_area)

	_controller.state_changed.connect(func() -> void:
		_refresh_all(true)
	)
	_controller.card_played.connect(_on_card_played_event)
	_controller.card_drawn.connect(_on_card_drawn_event)
	_controller.direction_changed.connect(_on_direction_changed_event)
	_controller.flip_triggered.connect(_on_flip_triggered_event)
	_controller.uno_shouted.connect(_on_uno_shouted_event)
	_controller.uno_caught.connect(_on_uno_caught_event)
	_controller.wild4_resolved.connect(_on_wild4_resolved_event)
	_controller.mercy_knockout.connect(_on_mercy_knockout_event)
	_controller.hand_swapped.connect(_on_hand_swapped_event)
	_controller.hands_rotated.connect(_on_hands_rotated_event)
	_controller.roulette_resolved.connect(_on_roulette_resolved_event)
	_controller.liars_play_announced.connect(_on_liars_play_announced_event)
	_controller.liars_challenge_resolved.connect(_on_liars_challenge_resolved_event)
	_controller.liars_trusted.connect(_on_liars_trusted_event)
	_controller.skipped_seat_highlighted.connect(_on_skipped_seat_highlighted)
	_controller.pace_changed.connect(func(_pm: int) -> void: _sync_pace_buttons())
	_controller.match_won.connect(_on_match_won_event)

	_back_btn.pressed.connect(_handle_back_action)
	_history_btn.pressed.connect(_open_history_modal)
	_mute_btn.pressed.connect(_on_toggle_sound)
	_rules_btn.pressed.connect(func() -> void:
		_play_tap(8)
		_sync_pace_buttons()
		Motion.open_modal(_rules_overlay, _rules_panel, Motion.DUR_MODAL_ENTER)
	)
	_draw_pile_btn.pressed.connect(_on_draw_pile_pressed)
	_sort_btn.pressed.connect(_on_cycle_sort)
	_uno_btn.pressed.connect(_on_uno_btn_pressed)
	_play_drawn_btn.pressed.connect(_on_play_drawn_pressed)
	_drawn_bluff_btn.pressed.connect(_on_drawn_bluff_pressed)
	_keep_drawn_btn.pressed.connect(_on_keep_drawn_pressed)
	_take_stack_btn.pressed.connect(_on_take_stack_pressed)
	_liars_play_up_btn.pressed.connect(_on_liars_play_up_pressed)
	_liars_play_down_btn.pressed.connect(_on_liars_play_down_pressed)
	_liars_trust_btn.pressed.connect(_on_liars_trust_pressed)
	_liars_call_btn.pressed.connect(_on_liars_call_pressed)
	_challenge_accept_btn.pressed.connect(func() -> void:
		_play_tap(8)
		_close_modal(_challenge_overlay, _challenge_panel)
		_controller.request_respond_wild4(_controller.local_player_id, false)
	)
	_challenge_btn.pressed.connect(func() -> void:
		_play_tap(12)
		_close_modal(_challenge_overlay, _challenge_panel)
		_controller.request_respond_wild4(_controller.local_player_id, true)
	)
	_win_again_btn.pressed.connect(_on_play_again_pressed)
	_win_hub_btn.pressed.connect(_exit_to_hub)
	_leave_stay_btn.pressed.connect(func() -> void:
		_play_tap(6)
		_close_modal(_leave_overlay, _leave_panel)
	)
	_leave_confirm_btn.pressed.connect(_exit_to_hub)


func _build_ui() -> void:
	var tt := ThemeManager.get_table_theme()
	var surf: Color = tt["surface_elevated"]
	var surf_sec: Color = tt["surface_secondary"]
	var bdr: Color = tt["border"]
	var txt_p: Color = tt["text_primary"]
	var txt_s: Color = tt["text_secondary"]
	var txt_m: Color = tt["text_muted"]
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()
	var reg := ThemeManager.get_regular_font()

	_main_vbox = VBoxContainer.new()
	_main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_vbox.add_theme_constant_override("separation", 8)
	_safe_margin.add_child(_main_vbox)

	# ── ZONE 1: Top Navigation Bar ──
	var z1 := HBoxContainer.new()
	z1.name = "Zone1TopNav"
	z1.custom_minimum_size = Vector2(0, 42)
	z1.add_theme_constant_override("separation", 5)
	_main_vbox.add_child(z1)

	_back_btn = _make_icon_btn("back", txt_p, 40, "Leave match")
	_style_pill_btn(_back_btn, surf, bdr, 999, 1, txt_p)
	z1.add_child(_back_btn)

	_title_pill = PanelContainer.new()
	_title_pill.custom_minimum_size = Vector2(0, 38)
	_title_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_title_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf, bdr, 999, 1, 4))
	z1.add_child(_title_pill)

	var tm_pad := MarginContainer.new()
	tm_pad.add_theme_constant_override("margin_left", 9)
	tm_pad.add_theme_constant_override("margin_right", 9)
	_title_pill.add_child(tm_pad)
	var tm_hb := HBoxContainer.new()
	tm_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	tm_hb.add_theme_constant_override("separation", 4)
	tm_pad.add_child(tm_hb)

	_title_lbl = _make_label("UNO Classic", 12, bold, txt_p)
	tm_hb.add_child(_title_lbl)

	_title_div_dot = Label.new()
	_title_div_dot.text = "·"
	_title_div_dot.add_theme_font_size_override("font_size", 11)
	_title_div_dot.add_theme_color_override("font_color", txt_m)
	tm_hb.add_child(_title_div_dot)

	_active_color_dot = Panel.new()
	_active_color_dot.custom_minimum_size = Vector2(10, 10)
	_active_color_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_active_color_dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(UnoCardData.color_to_color(UnoCardData.CardColor.RED), Color("#FFFDF9"), 999, 1, 0))
	tm_hb.add_child(_active_color_dot)

	_active_color_lbl = _make_label("Red", 11, semi, txt_p)
	tm_hb.add_child(_active_color_lbl)

	_side_pill = PanelContainer.new()
	_side_pill.name = "SideBadgePill"
	_side_pill.visible = false
	_side_pill.custom_minimum_size = Vector2(0, 30)
	_side_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_side_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf_sec, bdr, 999, 1, 0))
	z1.add_child(_side_pill)
	var side_pad := MarginContainer.new()
	side_pad.add_theme_constant_override("margin_left", 7)
	side_pad.add_theme_constant_override("margin_right", 7)
	_side_pill.add_child(side_pad)
	_side_lbl = _make_label("LIGHT SIDE", 9, bold, txt_p)
	_side_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	side_pad.add_child(_side_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z1.add_child(spacer)

	_history_btn = _make_icon_btn("history", txt_s, 36, "Match log")
	_style_pill_btn(_history_btn, surf, bdr, 999, 1, txt_s)
	z1.add_child(_history_btn)

	_mute_btn = _make_icon_btn("sound_on" if not ThemeManager.sound_muted else "sound_off", txt_s, 36, "Sound")
	_mute_icon = _mute_btn.get_meta("_icon") as UiIcon
	_style_pill_btn(_mute_btn, surf, bdr, 999, 1, txt_s)
	z1.add_child(_mute_btn)

	_rules_btn = Button.new()
	_rules_btn.custom_minimum_size = Vector2(36, 36)
	_rules_btn.text = "?"
	if bold != null:
		_rules_btn.add_theme_font_override("font", bold)
	_rules_btn.add_theme_font_size_override("font_size", 14)
	_style_pill_btn(_rules_btn, surf, bdr, 999, 1, txt_p)
	Motion.attach_button_feedback(_rules_btn, 6)
	z1.add_child(_rules_btn)

	# ── ZONE 2: Opponents Row / Compact Multi-Seat Grid (2–8 Players) ──
	_opponents_container = VBoxContainer.new()
	_opponents_container.name = "Zone2Opponents"
	_opponents_container.custom_minimum_size = Vector2(0, 72)
	_opponents_container.add_theme_constant_override("separation", 4)
	_main_vbox.add_child(_opponents_container)

	_opponents_hbox = HBoxContainer.new()
	_opponents_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opponents_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_opponents_hbox.add_theme_constant_override("separation", 8)
	_opponents_container.add_child(_opponents_hbox)

	_opponents_grid = GridContainer.new()
	_opponents_grid.visible = false
	_opponents_grid.columns = 3
	_opponents_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opponents_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_opponents_grid.add_theme_constant_override("h_separation", 6)
	_opponents_grid.add_theme_constant_override("v_separation", 5)
	_opponents_container.add_child(_opponents_grid)

	# ── ZONE 3: Center Arena ──
	_arena_panel = PanelContainer.new()
	_arena_panel.name = "Zone3Arena"
	_arena_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_arena_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena_panel.size_flags_stretch_ratio = 1.0
	_arena_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(surf.r, surf.g, surf.b, 0.50), bdr, 24, 1, 0))
	_main_vbox.add_child(_arena_panel)

	var arena_stage := Control.new()
	arena_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arena_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena_panel.add_child(arena_stage)

	_arena_ring = ArenaRingControl.new()
	_arena_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	arena_stage.add_child(_arena_ring)

	var arena_vb := VBoxContainer.new()
	arena_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	arena_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	arena_vb.add_theme_constant_override("separation", 10)
	arena_stage.add_child(arena_vb)

	_dir_badge_lbl = _make_label("↻ Clockwise", 11, semi, txt_s)
	_dir_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arena_vb.add_child(_dir_badge_lbl)

	_stack_badge_pill = PanelContainer.new()
	_stack_badge_pill.visible = false
	_stack_badge_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stack_badge_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["danger_btn"], Color.TRANSPARENT, 999, 0, 6))
	arena_vb.add_child(_stack_badge_pill)
	var st_pad := MarginContainer.new()
	st_pad.add_theme_constant_override("margin_left", 14)
	st_pad.add_theme_constant_override("margin_right", 14)
	st_pad.add_theme_constant_override("margin_top", 5)
	st_pad.add_theme_constant_override("margin_bottom", 5)
	_stack_badge_pill.add_child(st_pad)
	var st_vb := VBoxContainer.new()
	st_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	st_vb.add_theme_constant_override("separation", 1)
	st_pad.add_child(st_vb)
	_stack_badge_lbl = _make_label("STACK +4", 14, bold, tt["danger_btn_text"])
	_stack_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_vb.add_child(_stack_badge_lbl)
	_stack_chain_lbl = _make_label("+2 → +4 = +6 · Min +4", 10, semi, tt["danger_btn_text"])
	_stack_chain_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_vb.add_child(_stack_chain_lbl)

	_claim_badge_pill = PanelContainer.new()
	_claim_badge_pill.visible = false
	_claim_badge_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_claim_badge_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf_sec, bdr, 999, 1, 4))
	arena_vb.add_child(_claim_badge_pill)
	var cl_pad := MarginContainer.new()
	cl_pad.add_theme_constant_override("margin_left", 12)
	cl_pad.add_theme_constant_override("margin_right", 12)
	cl_pad.add_theme_constant_override("margin_top", 3)
	cl_pad.add_theme_constant_override("margin_bottom", 3)
	_claim_badge_pill.add_child(cl_pad)
	var cl_hb := HBoxContainer.new()
	cl_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	cl_hb.add_theme_constant_override("separation", 6)
	cl_pad.add_child(cl_hb)
	_claim_badge_dot = Panel.new()
	_claim_badge_dot.custom_minimum_size = Vector2(9, 9)
	_claim_badge_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_claim_badge_dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(UnoCardData.color_to_color(UnoCardData.CardColor.RED), Color("#FFFDF9"), 999, 1, 0))
	cl_hb.add_child(_claim_badge_dot)
	_claim_badge_lbl = _make_label("Claimed: Red 7", 12, bold, txt_p)
	cl_hb.add_child(_claim_badge_lbl)

	var piles_center := CenterContainer.new()
	arena_vb.add_child(piles_center)

	var piles_hb := HBoxContainer.new()
	piles_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	piles_hb.add_theme_constant_override("separation", 28)
	piles_center.add_child(piles_hb)

	# Draw Pile Column
	var draw_col := VBoxContainer.new()
	draw_col.alignment = BoxContainer.ALIGNMENT_CENTER
	draw_col.add_theme_constant_override("separation", 6)
	piles_hb.add_child(draw_col)

	_draw_pile_btn = Button.new()
	_draw_pile_btn.custom_minimum_size = Vector2(78, 108)
	_draw_pile_btn.flat = true
	_draw_pile_btn.focus_mode = Control.FOCUS_NONE
	_draw_pile_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_draw_pile_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	_draw_pile_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	_draw_pile_btn.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	Motion.attach_button_feedback(_draw_pile_btn, 10)
	draw_col.add_child(_draw_pile_btn)

	_draw_back_card = UnoCardViewScene.new()
	_draw_back_card.setup_from_dict({"instance_id": 9001, "color": 4, "value": 13}, false, true)
	_draw_back_card.set_custom_card_size(Vector2(68, 95), 6)
	_draw_back_card.position = Vector2(2, 4)
	_draw_back_card.rotation_degrees = -4.5
	_draw_back_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_pile_btn.add_child(_draw_back_card)

	_draw_front_card = UnoCardViewScene.new()
	_draw_front_card.setup_from_dict({"instance_id": 9002, "color": 4, "value": 13}, false, true)
	_draw_front_card.set_custom_card_size(Vector2(68, 95), 6)
	_draw_front_card.position = Vector2(6, 2)
	_draw_front_card.rotation_degrees = 1.5
	_draw_front_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_pile_btn.add_child(_draw_front_card)

	_draw_count_lbl = _make_label("Draw · 79", 11, semi, txt_s)
	_draw_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	draw_col.add_child(_draw_count_lbl)

	# Discard Pile Column
	var disc_col := VBoxContainer.new()
	disc_col.alignment = BoxContainer.ALIGNMENT_CENTER
	disc_col.add_theme_constant_override("separation", 6)
	piles_hb.add_child(disc_col)

	_discard_holder = Control.new()
	_discard_holder.custom_minimum_size = Vector2(78, 108)
	_discard_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc_col.add_child(_discard_holder)

	_discard_back_card = UnoCardViewScene.new()
	_discard_back_card.visible = false
	_discard_back_card.set_custom_card_size(Vector2(68, 95), 6)
	_discard_back_card.position = Vector2(2, 4)
	_discard_back_card.rotation_degrees = -8.0
	_discard_back_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_discard_holder.add_child(_discard_back_card)

	_discard_top_card = UnoCardViewScene.new()
	_discard_top_card.set_custom_card_size(Vector2(68, 95), 6)
	_discard_top_card.position = Vector2(5, 2)
	_discard_top_card.rotation_degrees = 4.0
	_discard_top_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_discard_holder.add_child(_discard_top_card)

	_discard_title_lbl = _make_label("Discard", 11, semi, txt_s)
	_discard_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disc_col.add_child(_discard_title_lbl)

	_status_pill = PanelContainer.new()
	_status_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_status_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf, bdr, 999, 1, 4))
	arena_vb.add_child(_status_pill)
	var sp_pad := MarginContainer.new()
	sp_pad.add_theme_constant_override("margin_left", 14)
	sp_pad.add_theme_constant_override("margin_top", 5)
	sp_pad.add_theme_constant_override("margin_right", 14)
	sp_pad.add_theme_constant_override("margin_bottom", 5)
	_status_pill.add_child(sp_pad)
	_status_lbl = _make_label("Starting match...", 12, semi, txt_p)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sp_pad.add_child(_status_lbl)

	# ── ZONE 4: Action Strip & Utility Controls ──
	_zone4_vbox = VBoxContainer.new()
	_zone4_vbox.name = "Zone4ActionStrip"
	_zone4_vbox.add_theme_constant_override("separation", 6)
	_main_vbox.add_child(_zone4_vbox)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	_zone4_vbox.add_child(act_row)

	_hand_info_pill = PanelContainer.new()
	_hand_info_pill.custom_minimum_size = Vector2(0, 38)
	_hand_info_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hand_info_sb = ThemeManager.make_stylebox(surf, bdr, 14, 1, 0)
	_hand_info_pill.add_theme_stylebox_override("panel", _hand_info_sb)
	act_row.add_child(_hand_info_pill)
	var ip_pad := MarginContainer.new()
	ip_pad.add_theme_constant_override("margin_left", 12)
	ip_pad.add_theme_constant_override("margin_right", 10)
	_hand_info_pill.add_child(ip_pad)
	var ip_hb := HBoxContainer.new()
	ip_hb.add_theme_constant_override("separation", 8)
	ip_pad.add_child(ip_hb)
	_hand_info_lbl = _make_label("Your hand · 7 cards", 12, semi, txt_p)
	_hand_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hand_info_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ip_hb.add_child(_hand_info_lbl)

	_sort_btn = Button.new()
	_sort_btn.custom_minimum_size = Vector2(88, 38)
	_sort_btn.text = ""
	Motion.attach_button_feedback(_sort_btn, 6)
	_style_pill_btn(_sort_btn, tt.get("sort_bg", surf_sec), bdr, 14, 1, txt_p)
	var s_hb := HBoxContainer.new()
	s_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	s_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	s_hb.add_theme_constant_override("separation", 5)
	s_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sort_btn.add_child(s_hb)
	_sort_icon = UiIconScene.new()
	_sort_icon.configure("sort", txt_s, Vector2(13, 13))
	_sort_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s_hb.add_child(_sort_icon)
	_sort_lbl = _make_label("Color", 12, semi, txt_p)
	s_hb.add_child(_sort_lbl)
	act_row.add_child(_sort_btn)

	_uno_btn = Button.new()
	_uno_btn.custom_minimum_size = Vector2(96, 40)
	_uno_btn.text = ""
	_uno_btn.pivot_offset = Vector2(48, 20)
	Motion.attach_button_feedback(_uno_btn, 12)
	_uno_btn_lbl = _make_label("UNO!", 14, bold, txt_m)
	_uno_btn_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_uno_btn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_uno_btn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_uno_btn.add_child(_uno_btn_lbl)
	act_row.add_child(_uno_btn)

	_drawn_decision_box = HBoxContainer.new()
	_drawn_decision_box.visible = false
	_drawn_decision_box.add_theme_constant_override("separation", 8)
	_zone4_vbox.add_child(_drawn_decision_box)

	_play_drawn_btn = _make_text_btn("Play Drawn Card", 13, bold, 44)
	_play_drawn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_play_drawn_btn, tt["success"], Color.TRANSPARENT, 999, 0, Color.WHITE)
	_drawn_decision_box.add_child(_play_drawn_btn)

	_drawn_bluff_btn = _make_text_btn("Bluff Face-Down", 13, bold, 44)
	_drawn_bluff_btn.visible = false
	_drawn_bluff_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_drawn_bluff_btn, surf_sec, bdr, 999, 1, txt_p)
	_drawn_decision_box.add_child(_drawn_bluff_btn)

	_keep_drawn_btn = _make_text_btn("Keep & Pass", 13, semi, 44)
	_keep_drawn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_keep_drawn_btn, tt.get("pass_bg", surf_sec), bdr, 999, 1, tt.get("pass_text", txt_p))
	_drawn_decision_box.add_child(_keep_drawn_btn)

	_take_stack_btn = _make_text_btn("Take +2", 14, bold, 44)
	_take_stack_btn.visible = false
	_take_stack_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_take_stack_btn, tt["danger_btn"], Color.TRANSPARENT, 999, 0, tt["danger_btn_text"])
	_zone4_vbox.add_child(_take_stack_btn)

	_liars_play_row = HBoxContainer.new()
	_liars_play_row.name = "LiarsPlayRow"
	_liars_play_row.visible = false
	_liars_play_row.add_theme_constant_override("separation", 10)
	_zone4_vbox.add_child(_liars_play_row)

	_liars_play_up_btn = _make_text_btn("Play", 14, bold, 44)
	_liars_play_up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_liars_play_up_btn, tt["primary_btn"], Color.TRANSPARENT, 999, 0, tt["primary_btn_text"])
	_liars_play_row.add_child(_liars_play_up_btn)

	_liars_play_down_btn = _make_text_btn("Play Face-Down", 14, bold, 44)
	_liars_play_down_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_liars_play_down_btn, surf_sec, bdr, 999, 1, txt_p)
	_liars_play_row.add_child(_liars_play_down_btn)

	_liars_challenge_row = HBoxContainer.new()
	_liars_challenge_row.name = "LiarsChallengeRow"
	_liars_challenge_row.visible = false
	_liars_challenge_row.add_theme_constant_override("separation", 10)
	_zone4_vbox.add_child(_liars_challenge_row)

	_liars_trust_btn = _make_text_btn("Trust", 14, semi, 46)
	_liars_trust_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_liars_trust_btn, tt.get("pass_bg", surf_sec), bdr, 999, 1, tt.get("pass_text", txt_p))
	_liars_challenge_row.add_child(_liars_trust_btn)

	_liars_call_btn = _make_text_btn("Call Liar!", 14, bold, 46)
	_liars_call_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_liars_call_btn, Color("#C82342"), Color.TRANSPARENT, 999, 0, Color("#FFFFFF"))
	_liars_challenge_row.add_child(_liars_call_btn)

	# ── ZONE 5: Responsive Player Hand Tray ──
	_zone5_panel = PanelContainer.new()
	_zone5_panel.name = "Zone5HandTray"
	_zone5_panel.custom_minimum_size = Vector2(0, 134)
	_zone5_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(surf.r, surf.g, surf.b, 0.80), bdr, 20, 1, 0))
	_main_vbox.add_child(_zone5_panel)

	var z5_pad := MarginContainer.new()
	z5_pad.add_theme_constant_override("margin_left", 6)
	z5_pad.add_theme_constant_override("margin_right", 6)
	z5_pad.add_theme_constant_override("margin_top", 6)
	z5_pad.add_theme_constant_override("margin_bottom", 6)
	_zone5_panel.add_child(z5_pad)

	_hand_scroll = HandTrayScrollerScene.new()
	_hand_scroll.custom_minimum_size = Vector2(0, 126)
	_hand_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hand_scroll.resized.connect(func() -> void: _layout_hand_cards(false))
	z5_pad.add_child(_hand_scroll)

	_hand_stage = Control.new()
	_hand_stage.name = "HandStage"
	_hand_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_stage.custom_minimum_size = Vector2(360, 126)
	_hand_scroll.set_hand_strip(_hand_stage)

	# Flight & preview overlay layers (mouse_filter = IGNORE)
	_flight_layer = Control.new()
	_flight_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flight_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flight_layer)

	_toast = ToastBannerScene.new()
	_toast.set_compact(true)
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.offset_left = -150.0
	_toast.offset_right = 150.0
	add_child(_toast)

	_build_modals(bold, semi, reg)


func _build_modals(bold: Font, semi: Font, reg: Font) -> void:
	var tt := ThemeManager.get_table_theme()
	var surf: Color = tt["surface_elevated"]
	var surf_sec: Color = tt["surface_secondary"]
	var bdr: Color = tt["border"]
	var txt_p: Color = tt["text_primary"]
	var txt_s: Color = tt["text_secondary"]
	var txt_m: Color = tt["text_muted"]
	var prim_bg: Color = tt["primary_btn"]
	var prim_fg: Color = tt["primary_btn_text"]
	var dang_bg: Color = tt["danger_btn"]
	var dang_fg: Color = tt["danger_btn_text"]
	var pass_bg: Color = tt.get("pass_bg", surf_sec)
	var pass_fg: Color = tt.get("pass_text", txt_p)

	# 1. Wild 4-Color Picker Modal (dynamically swaps Light vs Dark palette)
	var w_pair := _create_opaque_modal(340.0, bold, "Pick Wild Color")
	_wild_overlay = w_pair["overlay"]
	_wild_panel = w_pair["panel"]
	_wild_title_lbl = w_pair["title_lbl"]
	var w_vb: VBoxContainer = w_pair["vbox"]
	_wild_sub_lbl = _make_label("Choose the active color for the next turn.", 12, reg, txt_s)
	_wild_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w_vb.add_child(_wild_sub_lbl)
	_wild_grid = GridContainer.new()
	_wild_grid.columns = 2
	_wild_grid.add_theme_constant_override("h_separation", 10)
	_wild_grid.add_theme_constant_override("v_separation", 10)
	w_vb.add_child(_wild_grid)
	_rebuild_wild_color_buttons(UnoCardData.DeckSide.LIGHT)

	# 1b. Swap Hand With... Modal (7's Swap)
	var sw_pair := _create_opaque_modal(340.0, bold, "Swap Hand With…")
	_swap_overlay = sw_pair["overlay"]
	_swap_panel = sw_pair["panel"]
	var sw_vb: VBoxContainer = sw_pair["vbox"]
	_swap_sub_lbl = _make_label("You played 7 — pick an active player to trade hands with.", 12, reg, txt_s)
	_swap_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sw_vb.add_child(_swap_sub_lbl)
	_swap_btns_vbox = VBoxContainer.new()
	_swap_btns_vbox.add_theme_constant_override("separation", 8)
	sw_vb.add_child(_swap_btns_vbox)

	# 1c. Color Roulette Reveal Modal
	var ro_pair := _create_opaque_modal(360.0, bold, "Color Roulette!")
	_roulette_overlay = ro_pair["overlay"]
	_roulette_panel = ro_pair["panel"]
	_roulette_title_lbl = ro_pair["title_lbl"]
	var ro_vb: VBoxContainer = ro_pair["vbox"]
	_roulette_sub_lbl = _make_label("Revealing cards until matching color...", 12, semi, txt_s)
	_roulette_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ro_vb.add_child(_roulette_sub_lbl)
	var ro_sc := ScrollContainer.new()
	ro_sc.custom_minimum_size = Vector2(0, 96)
	ro_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ro_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	ro_vb.add_child(ro_sc)
	_roulette_cards_flow = HBoxContainer.new()
	_roulette_cards_flow.add_theme_constant_override("separation", 6)
	ro_sc.add_child(_roulette_cards_flow)
	_roulette_skip_btn = _make_text_btn("Continue / Skip", 14, bold, 44)
	_style_pill_btn(_roulette_skip_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)
	_roulette_skip_btn.pressed.connect(_finish_roulette_early)
	ro_vb.add_child(_roulette_skip_btn)
	_roulette_overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_finish_roulette_early()
	)

	# 2. Wild Draw Challenge Modal (Classic +4, Flip Wild +2, Flip Wild Draw Color)
	var c_pair := _create_opaque_modal(356.0, bold, "Wild Draw Four!")
	_challenge_overlay = c_pair["overlay"]
	_challenge_panel = c_pair["panel"]
	_challenge_title_lbl = c_pair["title_lbl"]
	var c_vb: VBoxContainer = c_pair["vbox"]
	_challenge_sub_lbl = _make_label("Opponent played +4.", 13, semi, txt_p)
	_challenge_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c_vb.add_child(_challenge_sub_lbl)
	_challenge_hint_lbl = _make_label("Guilty = they draw 4 & you play · Innocent = you draw 6.", 12, reg, txt_s)
	_challenge_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c_vb.add_child(_challenge_hint_lbl)
	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 10)
	c_vb.add_child(c_row)
	_challenge_accept_btn = _make_text_btn("Accept (+4)", 14, semi, 46)
	_challenge_accept_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_challenge_accept_btn, pass_bg, bdr, 999, 1, pass_fg)
	c_row.add_child(_challenge_accept_btn)
	_challenge_btn = _make_text_btn("Challenge", 14, bold, 46)
	_challenge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_challenge_btn, dang_bg, Color.TRANSPARENT, 999, 0, dang_fg)
	c_row.add_child(_challenge_btn)

	# 3. Match Won & Official Score Modal
	var win_pair := _create_opaque_modal(356.0, bold, "Round Complete!")
	_win_overlay = win_pair["overlay"]
	_win_panel = win_pair["panel"]
	var win_vb: VBoxContainer = win_pair["vbox"]
	_win_title_lbl = _make_label("You Win!", 22, bold, tt["accent"])
	win_vb.add_child(_win_title_lbl)
	_win_pts_lbl = _make_label("+0 points", 14, semi, txt_p)
	win_vb.add_child(_win_pts_lbl)
	_win_rows_vbox = VBoxContainer.new()
	_win_rows_vbox.add_theme_constant_override("separation", 6)
	win_vb.add_child(_win_rows_vbox)
	var win_row := HBoxContainer.new()
	win_row.add_theme_constant_override("separation", 10)
	win_vb.add_child(win_row)
	_win_hub_btn = _make_text_btn("Back to Hub", 14, semi, 46)
	_win_hub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_win_hub_btn, pass_bg, bdr, 999, 1, pass_fg)
	win_row.add_child(_win_hub_btn)
	_win_again_btn = _make_text_btn("Play Again", 14, bold, 46)
	_win_again_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_win_again_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)
	win_row.add_child(_win_again_btn)

	# 4. Leave Match Confirmation Modal
	var lv_pair := _create_opaque_modal(340.0, bold, "Leave match?")
	_leave_overlay = lv_pair["overlay"]
	_leave_panel = lv_pair["panel"]
	var lv_vb: VBoxContainer = lv_pair["vbox"]
	_leave_sub_lbl = _make_label("Your current game progress will be lost.", 13, reg, txt_s)
	_leave_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv_vb.add_child(_leave_sub_lbl)
	var lv_row := HBoxContainer.new()
	lv_row.add_theme_constant_override("separation", 10)
	lv_vb.add_child(lv_row)
	_leave_stay_btn = _make_text_btn("Stay", 14, semi, 46)
	_leave_stay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_leave_stay_btn, pass_bg, bdr, 999, 1, pass_fg)
	lv_row.add_child(_leave_stay_btn)
	_leave_confirm_btn = _make_text_btn("Leave Match", 14, bold, 46)
	_leave_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_pill_btn(_leave_confirm_btn, dang_bg, Color.TRANSPARENT, 999, 0, dang_fg)
	lv_row.add_child(_leave_confirm_btn)

	# 5. Match History Drawer Modal
	var h_pair := _create_opaque_modal(360.0, bold, "Match History")
	_history_overlay = h_pair["overlay"]
	_history_panel = h_pair["panel"]
	var h_vb: VBoxContainer = h_pair["vbox"]
	_history_empty_lbl = _make_label("No moves yet.", 12, reg, txt_m)
	h_vb.add_child(_history_empty_lbl)
	var h_sc := ScrollContainer.new()
	h_sc.custom_minimum_size = Vector2(0, 220)
	h_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h_vb.add_child(h_sc)
	_history_list_vbox = VBoxContainer.new()
	_history_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_list_vbox.add_theme_constant_override("separation", 6)
	h_sc.add_child(_history_list_vbox)
	_history_close_btn = _make_text_btn("Close", 14, bold, 44)
	_style_pill_btn(_history_close_btn, pass_bg, bdr, 999, 1, pass_fg)
	_history_close_btn.pressed.connect(func() -> void: _close_modal(_history_overlay, _history_panel))
	h_vb.add_child(_history_close_btn)

	# 6. Official Rules & Turn Pace Modal
	var r_pair := _create_opaque_modal(360.0, bold, "UNO Rules & Pace")
	_rules_overlay = r_pair["overlay"]
	_rules_panel = r_pair["panel"]
	var r_vb: VBoxContainer = r_pair["vbox"]
	var pace_box := HBoxContainer.new()
	pace_box.add_theme_constant_override("separation", 6)
	r_vb.add_child(pace_box)
	_rules_pace_lbl = _make_label("Pace", 12, bold, txt_p)
	_rules_pace_lbl.custom_minimum_size = Vector2(46, 32)
	_rules_pace_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pace_box.add_child(_rules_pace_lbl)
	for pm_cfg in [
		[UnoMatchController.PaceMode.RELAXED, "Relaxed"],
		[UnoMatchController.PaceMode.NORMAL, "Normal"],
		[UnoMatchController.PaceMode.FAST, "Fast"],
	]:
		var pm_id := int(pm_cfg[0])
		var pm_lbl := str(pm_cfg[1])
		var pbtn := _make_text_btn(pm_lbl, 12, semi, 32)
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Motion.attach_button_feedback(pbtn, 6)
		pbtn.pressed.connect(func() -> void:
			_play_tap(8)
			if _controller != null:
				_controller.set_pace_mode(pm_id)
			_sync_pace_buttons()
			_toast.show_toast("Pace: %s" % pm_lbl, "info", 1.2)
		)
		pace_box.add_child(pbtn)
		_rules_pace_btns[pm_id] = pbtn
	_sync_pace_buttons()
	_rules_lines_vbox = VBoxContainer.new()
	_rules_lines_vbox.add_theme_constant_override("separation", 6)
	r_vb.add_child(_rules_lines_vbox)
	_rules_close_btn = _make_text_btn("Got it", 14, bold, 44)
	_style_pill_btn(_rules_close_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)
	_rules_close_btn.pressed.connect(func() -> void: _close_modal(_rules_overlay, _rules_panel))
	r_vb.add_child(_rules_close_btn)

	# 7. Liar's UNO Claim Sheet Modal (1-tap valid claims matching discard)
	var clm_pair := _create_opaque_modal(368.0, bold, "Declare Face-Down Claim")
	_claim_overlay = clm_pair["overlay"]
	_claim_panel = clm_pair["panel"]
	var clm_vb: VBoxContainer = clm_pair["vbox"]
	_claim_sub_lbl = _make_label("Claim a valid match for the top card:", 12, reg, txt_s)
	_claim_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clm_vb.add_child(_claim_sub_lbl)

	_claim_bait_btn = _make_text_btn("Truthful Bait", 13, bold, 42)
	_claim_bait_btn.visible = false
	clm_vb.add_child(_claim_bait_btn)

	_claim_match_val_lbl = _make_label("Match value across colors", 12, semi, txt_s)
	clm_vb.add_child(_claim_match_val_lbl)
	_claim_match_val_row = HBoxContainer.new()
	_claim_match_val_row.add_theme_constant_override("separation", 6)
	clm_vb.add_child(_claim_match_val_row)

	_claim_match_col_lbl = _make_label("Match active color", 12, semi, txt_s)
	clm_vb.add_child(_claim_match_col_lbl)
	_claim_num_grid = GridContainer.new()
	_claim_num_grid.columns = 5
	_claim_num_grid.add_theme_constant_override("h_separation", 6)
	_claim_num_grid.add_theme_constant_override("v_separation", 6)
	clm_vb.add_child(_claim_num_grid)

	_claim_act_row = HBoxContainer.new()
	_claim_act_row.add_theme_constant_override("separation", 6)
	clm_vb.add_child(_claim_act_row)

	_claim_cancel_btn = _make_text_btn("Cancel", 14, semi, 44)
	_style_pill_btn(_claim_cancel_btn, pass_bg, bdr, 999, 1, pass_fg)
	_claim_cancel_btn.pressed.connect(func() -> void:
		_play_tap(6)
		_close_modal(_claim_overlay, _claim_panel)
	)
	clm_vb.add_child(_claim_cancel_btn)

	# 8. Liar's UNO Perspective Reveal Flip Modal
	var lrev_pair := _create_opaque_modal(340.0, bold, "Checking Claim...")
	_liars_reveal_overlay = lrev_pair["overlay"]
	_liars_reveal_panel = lrev_pair["panel"]
	_liars_reveal_title_lbl = lrev_pair["title_lbl"]
	var lrev_vb: VBoxContainer = lrev_pair["vbox"]
	_liars_reveal_sub_lbl = _make_label("Revealing hidden card...", 13, semi, txt_s)
	_liars_reveal_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_liars_reveal_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lrev_vb.add_child(_liars_reveal_sub_lbl)

	var lrev_center := CenterContainer.new()
	lrev_center.custom_minimum_size = Vector2(0, 140)
	lrev_vb.add_child(lrev_center)
	_liars_reveal_card = UnoCardViewScene.new()
	_liars_reveal_card.setup_from_dict({"instance_id": 9300, "color": 4, "value": 13}, false, true)
	_liars_reveal_card.set_custom_card_size(Vector2(92, 129), 9)
	lrev_center.add_child(_liars_reveal_card)

	_liars_reveal_verdict_pill = PanelContainer.new()
	_liars_reveal_verdict_pill.visible = false
	_liars_reveal_verdict_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lrev_vb.add_child(_liars_reveal_verdict_pill)
	var v_pad := MarginContainer.new()
	v_pad.add_theme_constant_override("margin_left", 14)
	v_pad.add_theme_constant_override("margin_right", 14)
	v_pad.add_theme_constant_override("margin_top", 6)
	v_pad.add_theme_constant_override("margin_bottom", 6)
	_liars_reveal_verdict_pill.add_child(v_pad)
	_liars_reveal_verdict_lbl = _make_label("", 13, bold, Color.WHITE)
	v_pad.add_child(_liars_reveal_verdict_lbl)

	_liars_reveal_close_btn = _make_text_btn("Continue", 14, bold, 44)
	_style_pill_btn(_liars_reveal_close_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)
	_liars_reveal_close_btn.pressed.connect(_finish_liars_reveal_early)
	lrev_vb.add_child(_liars_reveal_close_btn)
	_liars_reveal_overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_finish_liars_reveal_early()
	)


func _rebuild_wild_color_buttons(side: int) -> void:
	if _wild_grid == null or _wild_grid_side_built == side:
		return
	_wild_grid_side_built = side
	for ch in _wild_grid.get_children():
		ch.queue_free()
	var bold := ThemeManager.get_bold_font()
	var cols := UnoCardData.side_colors(side)
	for cid in cols:
		var cname := UnoCardData.color_name(cid)
		var bg := UnoCardData.color_to_color(cid)
		var fg := Color("#1A1D24") if cid == UnoCardData.CardColor.YELLOW else Color("#FFFDF9")
		var bdr_c := Color("#1C1E24") if side == UnoCardData.DeckSide.DARK else Color("#FFFDF9")
		var btn := _make_text_btn(cname, 15, bold, 58)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_pill_btn(btn, bg, bdr_c, 16, 2, fg)
		btn.pressed.connect(func() -> void:
			_play_tap(12)
			var is_roul := _wild_is_roulette_mode
			_close_modal(_wild_overlay, _wild_panel)
			if is_roul:
				_controller.request_roulette_color(_controller.local_player_id, cid)
			else:
				_controller.request_choose_wild_color(_controller.local_player_id, cid)
		)
		_wild_grid.add_child(btn)


func _create_opaque_modal(max_w: float, bold: Font, title_str: String) -> Dictionary:
	var tt := ThemeManager.get_table_theme()
	var surf: Color = tt["surface_elevated"]
	var overlay := ColorRect.new()
	overlay.visible = false
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Motion.get_scrim_color(-1.0)
	add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(max_w, 0.0)
	panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(surf.r, surf.g, surf.b, 1.0), tt["border"], 24, 1, 18))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)

	var title_lbl := _make_label(title_str, 18, bold, tt["text_primary"])
	vb.add_child(title_lbl)

	var pair := {"overlay": overlay, "panel": panel, "vbox": vb, "title_lbl": title_lbl}
	_modal_pairs.append(pair)
	return pair


func _rebuild_opponent_seats() -> void:
	for ch in _opponents_hbox.get_children():
		_opponents_hbox.remove_child(ch)
		ch.queue_free()
	if _opponents_grid != null:
		for ch in _opponents_grid.get_children():
			_opponents_grid.remove_child(ch)
			ch.queue_free()
	_seat_widgets.clear()

	var tt := ThemeManager.get_table_theme()
	var surf: Color = tt["surface_elevated"]
	var surf_sec: Color = tt["surface_secondary"]
	var bdr: Color = tt["border"]
	var txt_p: Color = tt["text_primary"]
	var txt_m: Color = tt["text_muted"]
	var pub := _controller.get_public_state()
	var order: Array = pub.get("player_order", [])
	var is_flip := (str(pub.get("ruleset_mode_id", "")) == "uno_flip") or (_controller != null and _controller.ruleset.preset == UnoRuleset.Preset.FLIP)
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	var opp_ids: Array[int] = []
	for pid_var in order:
		var pid := int(pid_var)
		if pid == _controller.local_player_id and not _controller.is_bot(pid):
			continue
		opp_ids.append(pid)

	var use_grid := opp_ids.size() >= 4
	_opponents_hbox.visible = not use_grid
	if _opponents_grid != null:
		_opponents_grid.visible = use_grid
		_opponents_grid.columns = 3 if opp_ids.size() <= 5 else 4
	if _opponents_container != null:
		_opponents_container.custom_minimum_size = Vector2(0, 108 if use_grid else (84 if is_flip else 72))

	var target_container: Container = _opponents_grid if (use_grid and _opponents_grid != null) else _opponents_hbox
	var av_dim := 18 if use_grid else 20
	var name_fsz := 10 if use_grid else 11
	var cnt_fsz := 9 if use_grid else 10
	var st_fsz := 9 if use_grid else 10
	var mini_sz := Vector2(15, 21) if use_grid else Vector2(20, 28)
	var mini_slots := 2 if use_grid else 3

	for pid in opp_ids:
		var pname := _controller.get_player_name(pid)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_sb := ThemeManager.make_stylebox(surf, bdr, 14 if use_grid else 16, 1, 4)
		card.add_theme_stylebox_override("panel", card_sb)
		target_container.add_child(card)

		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 5 if use_grid else 6)
		pad.add_theme_constant_override("margin_top", 4 if use_grid else 6)
		pad.add_theme_constant_override("margin_right", 5 if use_grid else 6)
		pad.add_theme_constant_override("margin_bottom", 4 if use_grid else 6)
		card.add_child(pad)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 2 if use_grid else 4)
		pad.add_child(vb)

		var top_hb := HBoxContainer.new()
		top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		top_hb.add_theme_constant_override("separation", 3 if use_grid else 4)
		vb.add_child(top_hb)

		var av := PanelContainer.new()
		av.custom_minimum_size = Vector2(av_dim, av_dim)
		av.pivot_offset = Vector2(av_dim * 0.5, av_dim * 0.5)
		var av_sb := ThemeManager.make_stylebox(surf_sec, bdr, 999, 1, 0)
		av.add_theme_stylebox_override("panel", av_sb)
		var av_lbl := _make_label(pname.substr(0, 1).to_upper(), 9 if use_grid else 10, bold, txt_p)
		av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		av.add_child(av_lbl)
		top_hb.add_child(av)

		var name_lbl := _make_label(pname, name_fsz, semi, txt_p)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top_hb.add_child(name_lbl)

		var cnt_pill := PanelContainer.new()
		cnt_pill.custom_minimum_size = Vector2(24 if use_grid else 38, 17 if use_grid else 20)
		var cnt_sb := ThemeManager.make_stylebox(surf_sec, bdr, 999, 1, 0)
		cnt_pill.add_theme_stylebox_override("panel", cnt_sb)
		var cnt_lbl := _make_label("7", cnt_fsz, bold, txt_p)
		cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cnt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cnt_pill.add_child(cnt_lbl)
		if not use_grid:
			top_hb.add_child(cnt_pill)

		var bot_row := HBoxContainer.new()
		bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
		bot_row.add_theme_constant_override("separation", 3 if use_grid else 4)
		bot_row.custom_minimum_size = Vector2(0, 22 if not is_flip else (22 if use_grid else 29))
		vb.add_child(bot_row)

		var state_lbl := _make_label("Waiting", st_fsz, semi, txt_m)
		if use_grid:
			state_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			state_lbl.clip_text = true
			state_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bot_row.add_child(state_lbl)
		if use_grid:
			bot_row.add_child(cnt_pill)

		var flip_mini_hb := HBoxContainer.new()
		flip_mini_hb.visible = is_flip
		flip_mini_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		flip_mini_hb.add_theme_constant_override("separation", -6 if use_grid else -5)
		bot_row.add_child(flip_mini_hb)
		var flip_minis: Array[UnoCardView] = []
		for _mk in range(mini_slots):
			var mc := UnoCardViewScene.new()
			mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mc.setup_from_dict({"instance_id": 8500 + pid * 10 + _mk, "color": 4, "value": 1, "side": UnoCardData.DeckSide.DARK}, false, false)
			mc.set_custom_card_size(mini_sz, 3)
			mc.visible = false
			flip_mini_hb.add_child(mc)
			flip_minis.append(mc)

		var catch_btn := _make_text_btn("Catch! (+2)", cnt_fsz, bold, 20 if use_grid else 22)
		catch_btn.visible = false
		catch_btn.custom_minimum_size = Vector2(68 if use_grid else 82, 20 if use_grid else 22)
		_style_pill_btn(catch_btn, tt["danger_btn"], Color.TRANSPARENT, 999, 0, tt["danger_btn_text"])
		Motion.attach_button_feedback(catch_btn, 10)
		catch_btn.pressed.connect(func() -> void:
			_play_tap(12)
			_controller.request_catch_uno(_controller.local_player_id, pid)
		)
		bot_row.add_child(catch_btn)

		var skip_badge := PanelContainer.new()
		skip_badge.visible = false
		skip_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skip_badge.custom_minimum_size = Vector2(58 if use_grid else 68, 18 if use_grid else 20)
		skip_badge.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color("#C82342"), Color.TRANSPARENT, 999, 0, 0))
		var sk_lbl := _make_label("SKIPPED", 9 if use_grid else 10, bold, Color("#FFFFFF"))
		sk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sk_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		skip_badge.add_child(sk_lbl)
		bot_row.add_child(skip_badge)

		_seat_widgets[pid] = {
			"panel": card,
			"sb": card_sb,
			"av": av,
			"av_sb": av_sb,
			"av_lbl": av_lbl,
			"name_lbl": name_lbl,
			"cnt_sb": cnt_sb,
			"cnt_lbl": cnt_lbl,
			"state_lbl": state_lbl,
			"skip_badge": skip_badge,
			"flip_mini_hb": flip_mini_hb,
			"flip_minis": flip_minis,
			"catch_btn": catch_btn,
		}


func _refresh_all(animate: bool) -> void:
	var pub := _controller.get_public_state()
	if pub.is_empty():
		return

	var tt := ThemeManager.get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var surf: Color = tt["surface_elevated"]
	var surf_sec: Color = tt["surface_secondary"]
	var bdr: Color = tt["border"]
	var txt_p: Color = tt["text_primary"]
	var txt_s: Color = tt["text_secondary"]
	var txt_m: Color = tt["text_muted"]
	var acc: Color = tt["accent"]
	var turn_accent: Color = tt["primary_btn"] if is_light else acc
	var dang: Color = tt["danger_btn"]
	var warn: Color = tt.get("warning", Color("#F5A623"))

	var act_col := int(pub.get("active_color", UnoCardData.CardColor.RED))
	var act_c := UnoCardData.color_to_color(act_col)
	var cur_pid := int(pub.get("current_player_id", 0))
	var disp_cur_pid := _controller.get_display_active_seat_id()
	var pphase := int(pub.get("pending_phase", 0))
	var ptgt := int(pub.get("pending_target_id", 0))
	var dir := int(pub.get("direction", 1))
	var winner := int(pub.get("winner_id", 0))

	var mode_id := str(pub.get("ruleset_mode_id", "uno_classic"))
	var is_mercy := (mode_id == "uno_no_mercy")
	var is_flip := (mode_id == "uno_flip")
	var is_liars := (mode_id == "uno_liars" or mode_id == "liars_uno")
	var act_side := int(pub.get("active_side", UnoCardData.DeckSide.LIGHT))
	_last_side_seen = act_side
	var mercy_limit := int(pub.get("mercy_hand_limit", 0))
	var elim: Array = pub.get("eliminated_players", [])
	var draw_stack := int(pub.get("pending_draw_stack", 0))
	var min_stack := int(pub.get("min_stack_value", 0))

	if _title_lbl != null:
		_title_lbl.text = "UNO No Mercy" if is_mercy else ("UNO Flip" if is_flip else ("Liar's UNO" if is_liars else "UNO Classic"))
	if _side_pill != null:
		_side_pill.visible = is_flip
		if is_flip:
			var is_dark_s := (act_side == UnoCardData.DeckSide.DARK)
			_side_lbl.text = "DARK SIDE" if is_dark_s else "LIGHT SIDE"
			var sp_bg := surf_sec.lerp(acc, 0.14) if is_dark_s else surf_sec
			var sp_bdr := acc if is_dark_s else bdr
			_side_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(sp_bg, sp_bdr, 999, 1, 0))
			_side_lbl.add_theme_color_override("font_color", txt_p if is_dark_s else txt_s)

	# Top bar active color pill
	_active_color_dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(act_c, Color("#1C1E24") if act_side == UnoCardData.DeckSide.DARK else Color("#FFFDF9"), 999, 1, 0))
	_active_color_lbl.text = UnoCardData.color_name(act_col)

	if _stack_badge_pill != null:
		_stack_badge_pill.visible = (draw_stack > 0 and winner == 0)
		if _stack_badge_pill.visible:
			_stack_badge_lbl.text = "STACK +%d" % draw_stack
			var chain: Array = pub.get("pending_stack_chain", [])
			if _stack_chain_lbl != null:
				if chain.size() >= 2:
					var parts: Array[String] = []
					for ch_v in chain:
						parts.append("+%d" % int(ch_v))
					_stack_chain_lbl.text = "%s = +%d · Min +%d" % [" → ".join(parts), draw_stack, min_stack]
				else:
					_stack_chain_lbl.text = "Play +%d+ or Take +%d" % [min_stack, draw_stack]
			_start_stack_pulse()
		else:
			_stop_stack_pulse()

	# Arena directional ring & active color accent
	if _arena_ring != null:
		_arena_ring.direction = dir
		_arena_ring.ring_color = act_c
		_arena_ring.inner_line_color = Color(txt_p.r, txt_p.g, txt_p.b, 0.10)
		if animate and dir != _last_dir_seen:
			_sweep_ring_on_reverse()
		else:
			_arena_ring.queue_redraw()
	_last_dir_seen = dir
	_dir_badge_lbl.text = "↻ Clockwise" if dir == 1 else "↺ Counter-Clockwise"
	_last_color_seen = act_col

	# Piles (defer updating discard visual while a played card is mid-flight)
	var top_fd := bool(pub.get("top_discard_face_down", false))
	if _discard_flight_locks <= 0:
		_sync_discard_piles_from_pub(pub, act_col, act_side, is_flip)

	if _claim_badge_pill != null:
		_claim_badge_pill.visible = (is_liars and top_fd and winner == 0)
		if _claim_badge_pill.visible:
			var cl: Dictionary = pub.get("top_discard_claim", {})
			var cl_col := int(cl.get("color", act_col))
			var cl_val := int(cl.get("value", 0))
			_claim_badge_dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(UnoCardData.color_to_color(cl_col), Color("#FFFDF9"), 999, 1, 0))
			_claim_badge_lbl.text = "Claimed: %s" % UnoCardData.card_display_name(cl_col, cl_val)
			_claim_badge_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf_sec, acc if pphase == UnoEngine.PendingPhase.AWAITING_LIARS_CHALLENGE else bdr, 999, 1, 4))
			_claim_badge_lbl.add_theme_color_override("font_color", txt_p)

	var draw_cnt := int(pub.get("draw_pile_count", 0))
	_draw_count_lbl.text = "Draw · %d" % draw_cnt
	_draw_back_card.visible = draw_cnt >= 2
	_draw_front_card.visible = draw_cnt >= 1
	var opp_side := UnoCardData.DeckSide.LIGHT if act_side == UnoCardData.DeckSide.DARK else UnoCardData.DeckSide.DARK
	var draw_back_face: Dictionary = pub.get("draw_pile_back_face", {})
	if is_flip:
		_draw_back_card.set_flip_blank_back(opp_side)
		if not _draw_front_card.is_side_flipping():
			if not draw_back_face.is_empty():
				_draw_front_card.setup_from_dict(draw_back_face, false, false)
				_flip_last_draw_back_face = draw_back_face.duplicate()
			else:
				_draw_front_card.set_flip_blank_back(opp_side)
	else:
		_draw_back_card.setup_from_dict({"instance_id": 9001, "color": 4, "value": 13}, false, true)
		_draw_front_card.setup_from_dict({"instance_id": 9002, "color": 4, "value": 13}, false, true)
		_flip_last_draw_back_face.clear()

	# Opponents (uses ThemeManager accent 2px border on active turn!)
	var hand_counts: Dictionary = pub.get("hand_counts", {})
	var uno_called: Dictionary = pub.get("uno_called", {})
	var uno_vuln: Dictionary = pub.get("uno_vulnerable", {})
	var opp_back_faces: Dictionary = pub.get("opponent_back_faces", {})
	var ko_bg := Color("#FCE5E2") if is_light else Color("#3D1520")
	var ko_fg := Color("#B42318") if is_light else Color("#FF6B7D")
	var warn_bg := Color("#FEF0D7") if is_light else Color("#3C2B10")
	var warn_fg := Color("#9A5B00") if is_light else warn

	for pid in _seat_widgets.keys():
		var w: Dictionary = _seat_widgets[pid]
		var card_panel: PanelContainer = w["panel"]
		var sb: StyleBoxFlat = w["sb"]
		var av_sb: StyleBoxFlat = w["av_sb"]
		var av_lbl: Label = w["av_lbl"]
		var name_lbl: Label = w["name_lbl"]
		var cnt_sb: StyleBoxFlat = w["cnt_sb"]
		var cnt_lbl: Label = w["cnt_lbl"]
		var st_lbl: Label = w["state_lbl"]
		var c_btn: Button = w["catch_btn"]
		var skip_badge: Control = w.get("skip_badge", null)
		var f_hb: HBoxContainer = w.get("flip_mini_hb", null)
		var f_minis: Array = w.get("flip_minis", [])

		name_lbl.add_theme_color_override("font_color", txt_p)
		var is_ko := elim.has(pid)
		var cnt := int(hand_counts.get(pid, 0))
		card_panel.modulate.a = 0.50 if is_ko else 1.0
		if is_ko:
			cnt_lbl.text = "KO"
			cnt_sb.bg_color = ko_bg
			cnt_sb.border_color = dang
			cnt_lbl.add_theme_color_override("font_color", ko_fg)
			sb.border_color = bdr
			sb.set_border_width_all(1)
			sb.bg_color = surf
			av_sb.bg_color = surf_sec
			av_lbl.add_theme_color_override("font_color", txt_p)
			c_btn.visible = false
			if skip_badge != null:
				skip_badge.visible = false
			st_lbl.visible = true
			st_lbl.text = "K.O."
			st_lbl.add_theme_color_override("font_color", ko_fg)
			continue

		cnt_lbl.text = ("%d/%d" % [cnt, mercy_limit]) if mercy_limit > 0 else str(cnt)
		if mercy_limit > 0 and cnt >= 22:
			cnt_sb.bg_color = ko_bg
			cnt_sb.border_color = dang
			cnt_lbl.add_theme_color_override("font_color", ko_fg)
		elif mercy_limit > 0 and cnt >= 18:
			cnt_sb.bg_color = warn_bg
			cnt_sb.border_color = warn_fg
			cnt_lbl.add_theme_color_override("font_color", warn_fg)
		else:
			cnt_sb.bg_color = surf_sec
			cnt_sb.border_color = bdr
			cnt_lbl.add_theme_color_override("font_color", txt_p)

		var is_cur := (winner == 0 and disp_cur_pid == int(pid))
		sb.border_color = acc if is_cur else bdr
		sb.set_border_width_all(2 if is_cur else 1)
		sb.bg_color = surf.lerp(acc, 0.14 if is_light else 0.12) if is_cur else surf
		av_sb.bg_color = turn_accent if is_cur else surf_sec
		av_lbl.add_theme_color_override("font_color", tt["primary_btn_text"] if (is_cur and is_light) else (tt["accent_text"] if is_cur else txt_p))

		var is_thinking := _controller.is_seat_thinking(pid)
		if is_thinking:
			_start_seat_pulse(pid, w.get("av", null) as Control)
		elif _thinking_pulse_pid == int(pid):
			_stop_seat_pulse()

		var now_ms := Time.get_ticks_msec()
		var is_skipped := (now_ms < int(_skipped_until_msec.get(pid, 0))) and (winner == 0)
		var is_vuln := (cnt == 1 and bool(uno_vuln.get(pid, false)))
		var is_uno := (cnt == 1 and bool(uno_called.get(pid, false)))
		c_btn.visible = is_vuln and winner == 0
		if skip_badge != null:
			skip_badge.visible = is_skipped and (not c_btn.visible)
		var hide_st_for_grid_minis := false
		if f_hb != null:
			var p_back_faces: Array = opp_back_faces.get(pid, opp_back_faces.get(str(pid), []))
			var show_minis := is_flip and (not c_btn.visible) and (not is_skipped) and (not p_back_faces.is_empty()) and (winner == 0)
			f_hb.visible = show_minis
			if show_minis:
				hide_st_for_grid_minis = (f_minis.size() <= 2)
				var take_n := mini(f_minis.size(), p_back_faces.size())
				for mk in range(f_minis.size()):
					var mc: UnoCardView = f_minis[mk]
					if mk < take_n:
						var bf: Dictionary = p_back_faces[p_back_faces.size() - take_n + mk]
						mc.visible = true
						mc.setup_from_dict(bf, false, false)
					else:
						mc.visible = false
		st_lbl.visible = (not c_btn.visible) and (not is_skipped) and (not hide_st_for_grid_minis)
		if is_uno:
			st_lbl.text = "UNO!"
			st_lbl.add_theme_color_override("font_color", turn_accent)
		elif is_cur:
			st_lbl.text = "Thinking…" if is_thinking else "Ready"
			st_lbl.add_theme_color_override("font_color", txt_p)
		else:
			st_lbl.text = "%d left" % cnt
			st_lbl.add_theme_color_override("font_color", txt_m)

	# Status pill + Zone 4 UNO / Mercy danger / Stack / Draw offer
	var local_hand := _controller.get_local_hand()
	var local_id := _controller.local_player_id
	var my_ko := elim.has(local_id)
	var my_turn := (winner == 0 and not my_ko and cur_pid == local_id)
	var legal_ids := _controller.get_playable_local_ids()

	if winner == 0 and _controller.is_seat_thinking(cur_pid) and _controller.is_bot(cur_pid):
		_status_lbl.text = "%s's turn…" % _controller.get_player_name(cur_pid)
		if _status_pill != null:
			_status_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf.lerp(acc, 0.14), acc, 999, 1, 4))
	elif _controller.is_post_action_holding():
		_status_lbl.text = _controller.last_event_text if not _controller.last_event_text.is_empty() else "Ready"
		if _status_pill != null:
			_status_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf_sec.lerp(act_c, 0.16), act_c, 999, 1, 6))
	else:
		_status_lbl.text = _controller.last_event_text if not _controller.last_event_text.is_empty() else "Ready"
		if _status_pill != null:
			_status_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf, bdr, 999, 1, 4))
	if my_ko:
		_hand_info_lbl.text = "Knocked Out (Mercy 25)"
		_hand_info_lbl.add_theme_color_override("font_color", ko_fg)
		_hand_info_sb.border_color = dang
		_hand_info_sb.bg_color = ko_bg
	elif mercy_limit > 0:
		var hc := local_hand.size()
		_hand_info_lbl.text = "You · %d/%d cards" % [hc, mercy_limit]
		if hc >= 22:
			_hand_info_lbl.add_theme_color_override("font_color", ko_fg)
			_hand_info_sb.border_color = dang
			_hand_info_sb.bg_color = ko_bg
		elif hc >= 18:
			_hand_info_lbl.add_theme_color_override("font_color", warn_fg)
			_hand_info_sb.border_color = warn_fg
			_hand_info_sb.bg_color = warn_bg
		else:
			_hand_info_lbl.add_theme_color_override("font_color", txt_p)
			_hand_info_sb.border_color = bdr
			_hand_info_sb.bg_color = surf
	else:
		_hand_info_lbl.text = "You · %d %s%s" % [local_hand.size(), "card" if local_hand.size() == 1 else "cards", " · Tap card" if (is_liars and my_turn and pphase == UnoEngine.PendingPhase.NONE and _selected_liar_card_id < 0) else ""]
		_hand_info_lbl.add_theme_color_override("font_color", txt_p)
		_hand_info_sb.border_color = bdr
		_hand_info_sb.bg_color = surf

	_draw_pile_btn.disabled = not (my_turn and pphase == UnoEngine.PendingPhase.NONE)
	_draw_front_card.modulate = Color(1.0, 1.0, 1.0, 1.0) if not _draw_pile_btn.disabled else Color(0.85, 0.85, 0.85, 0.88)

	_drawn_decision_box.visible = (my_turn and pphase == UnoEngine.PendingPhase.AWAITING_DRAWN_DECISION and ptgt == local_id)
	if _drawn_bluff_btn != null:
		_drawn_bluff_btn.visible = is_liars and _drawn_decision_box.visible
		if _play_drawn_btn != null:
			_play_drawn_btn.visible = (not legal_ids.is_empty())
	_take_stack_btn.visible = (my_turn and pphase == UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE and ptgt == local_id and draw_stack > 0)
	if _take_stack_btn.visible:
		_take_stack_btn.custom_minimum_size = Vector2(0, 50)
		_take_stack_btn.text = "Take +%d" % draw_stack
		if not legal_ids.is_empty():
			_status_lbl.text = "Tap a +STACK card (>= +%d) or Take +%d" % [min_stack, draw_stack]
		else:
			_status_lbl.text = "No stackable card — tap Take +%d" % draw_stack

	var bluffer_id := int(pub.get("pending_liars_player_id", 0))
	var liars_challenge_open := (is_liars and winner == 0 and not my_ko and pphase == UnoEngine.PendingPhase.AWAITING_LIARS_CHALLENGE and bluffer_id != local_id)
	if _liars_challenge_row != null:
		_liars_challenge_row.visible = liars_challenge_open
		if liars_challenge_open:
			_liars_trust_btn.visible = (ptgt == local_id)
			_liars_call_btn.visible = true

	var sel_valid := false
	if is_liars and _selected_liar_card_id >= 0:
		for hc in local_hand:
			if int((hc as Dictionary).get("instance_id", -1)) == _selected_liar_card_id:
				sel_valid = true
				break
	if not sel_valid or not my_turn or pphase != UnoEngine.PendingPhase.NONE:
		_selected_liar_card_id = -1

	if _liars_play_row != null:
		var show_liar_play := (is_liars and winner == 0 and my_turn and pphase == UnoEngine.PendingPhase.NONE and _selected_liar_card_id >= 0)
		_liars_play_row.visible = show_liar_play
		if show_liar_play:
			var sel_legal_up := legal_ids.has(_selected_liar_card_id)
			_liars_play_up_btn.visible = sel_legal_up
			if sel_legal_up:
				_style_pill_btn(_liars_play_up_btn, tt["primary_btn"], Color.TRANSPARENT, 999, 0, tt["primary_btn_text"])
				_style_pill_btn(_liars_play_down_btn, tt.get("pass_bg", surf_sec), Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, tt.get("pass_text", txt_p))
			else:
				_style_pill_btn(_liars_play_down_btn, tt["primary_btn"], Color.TRANSPARENT, 999, 0, tt["primary_btn_text"])

	# UNO! shoutout button
	var can_call_uno := (winner == 0 and not my_ko and local_hand.size() >= 1 and local_hand.size() <= 2 and not bool(uno_called.get(local_id, false)) and not bool(pub.get("uno_prearmed", {}).get(local_id, false)))
	_uno_btn.disabled = not can_call_uno
	if can_call_uno:
		_style_pill_btn(_uno_btn, tt["primary_btn"], Color.TRANSPARENT, 999, 0, tt["primary_btn_text"])
		_uno_btn_lbl.add_theme_color_override("font_color", tt["primary_btn_text"])
		_start_uno_pulse()
	else:
		_stop_uno_pulse()
		_style_pill_btn(_uno_btn, surf_sec, bdr, 999, 1, txt_m)
		_uno_btn_lbl.add_theme_color_override("font_color", txt_m)

	# Context modals for local human (Wild color picker OR Color Roulette picker)
	var need_wild := (winner == 0 and ptgt == local_id and (pphase == UnoEngine.PendingPhase.AWAITING_COLOR_CHOICE or pphase == UnoEngine.PendingPhase.AWAITING_ROULETTE_COLOR))
	if need_wild:
		_rebuild_wild_color_buttons(act_side)
		_wild_is_roulette_mode = (pphase == UnoEngine.PendingPhase.AWAITING_ROULETTE_COLOR)
		_wild_title_lbl.text = "Color Roulette!" if _wild_is_roulette_mode else ("Pick Dark Color" if act_side == UnoCardData.DeckSide.DARK else "Pick Wild Color")
		_wild_sub_lbl.text = "Pick a color — draw until revealing one!" if _wild_is_roulette_mode else "Choose the active color for the next turn."
		if not _wild_overlay.visible:
			Motion.open_modal(_wild_overlay, _wild_panel, Motion.DUR_MODAL_ENTER)
	elif _wild_overlay.visible:
		_close_modal(_wild_overlay, _wild_panel)

	# Swap Hand With... modal (7's Swap)
	if winner == 0 and pphase == UnoEngine.PendingPhase.AWAITING_SWAP_TARGET and ptgt == local_id:
		if not _swap_overlay.visible:
			_populate_swap_targets(pub)
			Motion.open_modal(_swap_overlay, _swap_panel, Motion.DUR_MODAL_ENTER)
	elif _swap_overlay.visible:
		_close_modal(_swap_overlay, _swap_panel)

	if winner == 0 and pphase == UnoEngine.PendingPhase.AWAITING_WILD4_RESPONSE and ptgt == local_id:
		if not _challenge_overlay.visible:
			var off_name := _controller.get_player_name(int(pub.get("pending_wild4_player_id", 0)))
			var prev_c := UnoCardData.color_name(int(pub.get("previous_active_color", 0)))
			var picked_c := UnoCardData.color_name(act_col)
			var ckind := str(pub.get("pending_challenge_kind", "wild4"))
			if ckind == "wild_draw_two":
				_challenge_title_lbl.text = "Wild Draw Two!"
				_challenge_sub_lbl.text = "%s played Wild +2 and picked %s." % [off_name, picked_c]
				_challenge_hint_lbl.text = "Challenge checks if %s already held %s. Guilty = they draw 2 · Innocent = you draw 4." % [off_name, prev_c]
				_challenge_accept_btn.text = "Accept (+2)"
			elif ckind == "wild_draw_color":
				_challenge_title_lbl.text = "Wild Draw Color!"
				_challenge_sub_lbl.text = "%s played Draw Color and picked %s." % [off_name, picked_c]
				_challenge_hint_lbl.text = "Accept draws until %s. Challenge if they already held %s (Innocent = draw until %s + 2)." % [picked_c, prev_c, picked_c]
				_challenge_accept_btn.text = "Accept"
			else:
				_challenge_title_lbl.text = "Wild Draw Four!"
				_challenge_sub_lbl.text = "%s played +4 and picked %s." % [off_name, picked_c]
				_challenge_hint_lbl.text = "Challenge checks if %s already held %s. Guilty = they draw 4 · Innocent = you draw 6." % [off_name, prev_c]
				_challenge_accept_btn.text = "Accept (+4)"
			Motion.open_modal(_challenge_overlay, _challenge_panel, Motion.DUR_MODAL_ENTER)
	elif _challenge_overlay.visible:
		_close_modal(_challenge_overlay, _challenge_panel)

	# Hand sync
	_sync_hand_views(local_hand, my_turn, pphase, legal_ids, animate)


func _sync_hand_views(hand: Array[Dictionary], my_turn: bool, pphase: int, legal_ids: Array[int], animate: bool) -> void:
	var present_ids: Dictionary = {}
	for c in hand:
		var cid := int(c.get("instance_id", -1))
		present_ids[cid] = true
		if not _deal_order.has(cid):
			_deal_order.append(cid)
		var cv: UnoCardView = _hand_views.get(cid, null)
		if cv == null:
			cv = UnoCardViewScene.new()
			cv.z_index = 0
			cv.setup_from_dict(c, true, false)
			cv.card_pressed.connect(_on_hand_card_pressed)
			cv.card_long_press_started.connect(_on_card_long_press_started)
			cv.card_long_press_ended.connect(_on_card_long_press_ended)
			_hand_stage.add_child(cv)
			_hand_views[cid] = cv
		elif not cv.is_side_flipping():
			cv.set_card_data(cid, int(c.get("color", 0)), int(c.get("value", 0)), int(c.get("side", _last_side_seen)))

	# Clean up removed cards
	var to_remove: Array[int] = []
	for cid in _hand_views.keys():
		if not present_ids.has(cid):
			to_remove.append(int(cid))
	for r_id in to_remove:
		var rem_cv: UnoCardView = _hand_views[r_id]
		_hand_views.erase(r_id)
		_deal_order.erase(r_id)
		rem_cv.queue_free()

	# Update legal highlight / dimming cleanly + stack spotlight
	var is_liars_mode := (_controller != null and _controller.ruleset.preset == UnoRuleset.Preset.LIARS)
	var pub_st := _controller.get_public_state()
	var d_stack := int(pub_st.get("pending_draw_stack", 0))
	var is_stack_turn := my_turn and pphase == UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE and d_stack > 0
	var highlight_turn := my_turn and (pphase == UnoEngine.PendingPhase.NONE or pphase == UnoEngine.PendingPhase.AWAITING_DRAWN_DECISION or pphase == UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE)
	for cid in _hand_views.keys():
		var cv: UnoCardView = _hand_views[cid]
		var is_leg := highlight_turn and legal_ids.has(int(cid))
		var should_dim := highlight_turn and (not is_leg) and not (is_liars_mode and pphase == UnoEngine.PendingPhase.NONE)
		cv.set_stack_highlight(is_stack_turn and is_leg)
		cv.set_playable(is_leg, should_dim, animate)
		cv.set_selected(is_liars_mode and int(cid) == _selected_liar_card_id, animate)

	_layout_hand_cards(animate)


func _get_sorted_hand_ids() -> Array[int]:
	var items: Array[Dictionary] = []
	for cid in _hand_views.keys():
		var cv: UnoCardView = _hand_views[cid]
		items.append({
			"id": int(cid),
			"color": cv.card_color,
			"value": cv.card_value,
			"deal_idx": _deal_order.find(int(cid)),
		})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		match _sort_mode:
			SortMode.COLOR:
				if int(a["color"]) != int(b["color"]):
					return int(a["color"]) < int(b["color"])
				if int(a["value"]) != int(b["value"]):
					return int(a["value"]) < int(b["value"])
				return int(a["id"]) < int(b["id"])
			SortMode.VALUE:
				if int(a["value"]) != int(b["value"]):
					return int(a["value"]) < int(b["value"])
				return int(a["color"]) < int(b["color"])
			_:
				return int(a["deal_idx"]) < int(b["deal_idx"])
	)
	var out: Array[int] = []
	for it in items:
		out.append(int(it["id"]))
	return out


func compute_hand_layout(avail_w: float, count: int) -> Dictionary:
	var cw := _current_card_size.x
	if count <= 0:
		return {"step": cw, "total_w": avail_w, "start_x": 0.0, "needs_scroll": false}
	if count == 1:
		return {"step": cw, "total_w": avail_w, "start_x": maxf(HAND_H_PAD, (avail_w - cw) * 0.5), "needs_scroll": false}

	var usable_w := maxf(cw + 8.0, avail_w - HAND_H_PAD * 2.0)
	var max_step := cw + 6.0
	var fit_step := (usable_w - cw) / float(count - 1)
	if fit_step >= MIN_READABLE_STEP:
		var step := minf(fit_step, max_step)
		var group_w := cw + step * float(count - 1)
		return {
			"step": step,
			"total_w": avail_w,
			"start_x": maxf(HAND_H_PAD, (avail_w - group_w) * 0.5),
			"needs_scroll": false,
		}
	var sc_group := cw + MIN_READABLE_STEP * float(count - 1)
	return {
		"step": MIN_READABLE_STEP,
		"total_w": sc_group + HAND_H_PAD * 2.0,
		"start_x": HAND_H_PAD,
		"needs_scroll": true,
	}


func _layout_hand_cards(animate: bool) -> void:
	if _hand_scroll == null or _hand_stage == null:
		return
	var ordered := _get_sorted_hand_ids()
	var avail_w := _hand_scroll.size.x
	if avail_w < 40.0:
		avail_w = maxf(280.0, ViewportManager.logical_size.x - 40.0)
	var geom := compute_hand_layout(avail_w, ordered.size())
	var step := float(geom["step"])
	var start_x := float(geom["start_x"])
	var total_w := float(geom["total_w"])
	var dur := Motion.DUR_HAND_REFLOW if animate else 0.0

	var strip_h := _current_card_size.y + UnoCardViewScene.PLAY_LIFT_PX + UnoCardViewScene.TOP_PAD_PX + 4.0
	_hand_scroll.set_content_width(total_w, strip_h, _current_card_size.x)
	if not bool(geom["needs_scroll"]):
		_hand_scroll.scroll_horizontal = 0.0
	var next_rad := clampi(roundi(_current_card_size.x * 0.088), 5, 11)
	for i in range(ordered.size()):
		var cid := ordered[i]
		var cv: UnoCardView = _hand_views.get(cid, null)
		if cv == null:
			continue
		if cv.card_size != _current_card_size or cv.corner_radius != next_rad:
			cv.set_custom_card_size(_current_card_size, next_rad)
		_hand_stage.move_child(cv, i)
		cv.z_index = 0
		var tx := start_x + step * float(i)
		if animate and not Motion.reduced_motion:
			cv.animate_to_layout(Vector2(tx, 0.0), 0.0, dur)
		else:
			cv.position = Vector2(tx, 0.0)
	_hand_scroll.refresh_culling()


func _on_hand_card_pressed(cid: int) -> void:
	if not _controller.is_local_turn():
		_toast.show_toast("Wait for your turn", "info", 1.3)
		return
	var cv: UnoCardView = _hand_views.get(cid, null)
	if cv == null:
		return
	var pub := _controller.get_public_state()
	var pphase := int(pub.get("pending_phase", 0))
	if pphase in [UnoEngine.PendingPhase.AWAITING_COLOR_CHOICE, UnoEngine.PendingPhase.AWAITING_WILD4_RESPONSE, UnoEngine.PendingPhase.AWAITING_SWAP_TARGET, UnoEngine.PendingPhase.AWAITING_ROULETTE_COLOR, UnoEngine.PendingPhase.AWAITING_LIARS_CHALLENGE]:
		return

	if _controller.ruleset.preset == UnoRuleset.Preset.LIARS and pphase == UnoEngine.PendingPhase.NONE:
		_play_tap(6)
		_selected_liar_card_id = -1 if _selected_liar_card_id == cid else cid
		_refresh_all(true)
		return

	if not cv.legal_playable:
		_play_tap(6)
		if pphase == UnoEngine.PendingPhase.AWAITING_STACK_RESPONSE:
			_toast.show_toast("Stack +%d+ or tap Take +%d" % [int(pub.get("min_stack_value", 2)), int(pub.get("pending_draw_stack", 2))], "danger", 1.5)
		else:
			_toast.show_toast("Doesn't match %s or %s" % [UnoCardData.color_name(int(pub.get("active_color", 0))), UnoCardData.value_short_label(int((pub.get("top_discard", {}) as Dictionary).get("value", 0)))], "danger", 1.5)
		return

	# Capture origin cleanly before engine play removes view
	var start_pos := cv.get_body_global_center()
	var card_d := {"instance_id": cid, "color": cv.card_color, "value": cv.card_value, "side": cv.card_side}
	_spawn_flight_card(card_d, start_pos, _discard_top_card.get_body_global_center(), false)

	var res := _controller.request_play_card(_controller.local_player_id, cid, -1, false)
	if not res.get("ok", false) and not res.get("pending", false):
		_toast.show_toast(str(res.get("error", "Cannot play card")), "danger", 1.5)


func _on_draw_pile_pressed() -> void:
	if not _controller.is_local_turn():
		return
	_play_tap(8)
	_sfx.play_sfx("draw")
	_controller.request_draw_card(_controller.local_player_id)


func _on_play_drawn_pressed() -> void:
	var legal := _controller.get_playable_local_ids()
	if legal.is_empty():
		return
	var cid := int(legal[0])
	var src_cv: UnoCardView = _hand_views.get(cid, null)
	var start_pos := src_cv.get_body_global_center() if src_cv != null else _draw_front_card.get_body_global_center()
	var card_d := {"instance_id": cid, "color": src_cv.card_color if src_cv != null else 0, "value": src_cv.card_value if src_cv != null else 0, "side": src_cv.card_side if src_cv != null else _last_side_seen}
	_spawn_flight_card(card_d, start_pos, _discard_top_card.get_body_global_center(), false)
	_play_tap(10)
	_controller.request_play_card(_controller.local_player_id, cid, -1, false)


func _on_drawn_bluff_pressed() -> void:
	var pub := _controller.get_public_state()
	var hand := _controller.get_local_hand()
	if hand.is_empty():
		return
	var cid := _controller.engine.pending_drawn_card_id if (_controller.is_host_authority or not _controller.is_lan_mode) else int(hand[hand.size() - 1].get("instance_id", -1))
	if cid < 0:
		cid = int(hand[hand.size() - 1].get("instance_id", -1))
	if cid < 0 or pub.is_empty():
		return
	_play_tap(8)
	_open_liars_claim_modal(cid)


func _on_keep_drawn_pressed() -> void:
	_play_tap(6)
	_controller.request_keep_drawn(_controller.local_player_id)


func _on_take_stack_pressed() -> void:
	_play_tap(12)
	_sfx.play_sfx("penalty")
	_controller.request_accept_penalty(_controller.local_player_id)


func _on_liars_play_up_pressed() -> void:
	if _selected_liar_card_id < 0:
		return
	var cid := _selected_liar_card_id
	var cv: UnoCardView = _hand_views.get(cid, null)
	if cv == null or not cv.legal_playable:
		return
	_selected_liar_card_id = -1
	_play_tap(10)
	var card_d := {"instance_id": cid, "color": cv.card_color, "value": cv.card_value, "side": cv.card_side}
	_spawn_flight_card(card_d, cv.get_body_global_center(), _discard_top_card.get_body_global_center(), false)
	var res := _controller.request_play_card(_controller.local_player_id, cid, -1, false)
	if not res.get("ok", false) and not res.get("pending", false):
		_toast.show_toast(str(res.get("error", "Cannot play card")), "danger", 1.5)


func _on_liars_play_down_pressed() -> void:
	if _selected_liar_card_id < 0:
		return
	_play_tap(8)
	_open_liars_claim_modal(_selected_liar_card_id)


func _on_liars_trust_pressed() -> void:
	_play_tap(8)
	_controller.request_resolve_liars_challenge(_controller.local_player_id, false)


func _on_liars_call_pressed() -> void:
	_play_tap(14)
	_controller.request_resolve_liars_challenge(_controller.local_player_id, true)


func _open_liars_claim_modal(cid: int) -> void:
	var cv: UnoCardView = _hand_views.get(cid, null)
	if cv == null:
		return
	_claim_pending_card_id = cid
	var pub := _controller.get_public_state()
	var act_col := int(pub.get("active_color", UnoCardData.CardColor.RED))
	var top_d: Dictionary = pub.get("top_discard", {})
	var top_val := int(top_d.get("value", UnoCardData.CardValue.ZERO))
	var top_name := UnoCardData.card_display_name(act_col, top_val)

	var tt := ThemeManager.get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()
	var surf_sec: Color = tt["surface_secondary"]
	var bdr: Color = tt["border"]
	var txt_p: Color = tt["text_primary"]
	var pass_bg: Color = tt.get("pass_bg", surf_sec)
	var pass_fg: Color = tt.get("pass_text", txt_p)

	if cv.card_value == UnoCardData.CardValue.LIARS_WILD:
		_claim_sub_lbl.text = "LIAR'S WILD selected — passes ANY valid claim on %s!" % top_name
	else:
		_claim_sub_lbl.text = "Top: %s · Pick your face-down claim:" % top_name

	# 1-tap Truthful Bait shortcut if the held card is already valid & truthful
	for con in _claim_bait_btn.pressed.get_connections():
		_claim_bait_btn.pressed.disconnect(con["callable"])
	var own_is_valid := (cv.card_color != UnoCardData.CardColor.WILD and cv.card_value >= 0 and cv.card_value <= UnoCardData.CardValue.DRAW_TWO and (cv.card_color == act_col or (top_val >= 0 and top_val <= UnoCardData.CardValue.DRAW_TWO and cv.card_value == top_val)))
	_claim_bait_btn.visible = own_is_valid
	if own_is_valid:
		_claim_bait_btn.text = "Truthful Bait: %s" % UnoCardData.card_display_name(cv.card_color, cv.card_value)
		_style_pill_btn(_claim_bait_btn, tt["success"], Color.TRANSPARENT, 999, 0, Color.WHITE)
		_claim_bait_btn.pressed.connect(func() -> void:
			_submit_liars_claim(cv.card_color, cv.card_value)
		)

	# Row 1: Match top value across all 4 colors (zero holes!)
	for ch in _claim_match_val_row.get_children():
		ch.queue_free()
	var show_val_row := (top_val >= UnoCardData.CardValue.ZERO and top_val <= UnoCardData.CardValue.DRAW_TWO)
	_claim_match_val_lbl.visible = show_val_row
	_claim_match_val_row.visible = show_val_row
	if show_val_row:
		var val_lbl_str := UnoCardData.value_short_label(top_val)
		for c_idx in [UnoCardData.CardColor.RED, UnoCardData.CardColor.YELLOW, UnoCardData.CardColor.GREEN, UnoCardData.CardColor.BLUE]:
			var c_col := UnoCardData.color_to_color(c_idx)
			var c_btn := _make_text_btn("%s %s" % [UnoCardData.color_name(c_idx).substr(0, 1), val_lbl_str], 12, bold, 40)
			c_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var ink := Color("#17211E") if c_idx == UnoCardData.CardColor.YELLOW else Color("#FFFFFF")
			_style_pill_btn(c_btn, c_col, Color("#FFFDF9") if not is_light else Color("#141416"), 14, 1, ink)
			var target_col := int(c_idx)
			c_btn.pressed.connect(func() -> void:
				_submit_liars_claim(target_col, top_val)
			)
			_claim_match_val_row.add_child(c_btn)

	# Row 2: Match active color (5x2 numbers 0-9 + 3x1 actions = ZERO holes!)
	_claim_match_col_lbl.text = "Match active color (%s):" % UnoCardData.color_name(act_col)
	var act_rgb := UnoCardData.color_to_color(act_col)
	for ch in _claim_num_grid.get_children():
		ch.queue_free()
	for num in range(UnoCardData.CardValue.ZERO, UnoCardData.CardValue.NINE + 1):
		var nb := _make_text_btn(str(num), 14, bold, 40)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_pill_btn(nb, surf_sec, act_rgb, 12, 2, txt_p)
		var v_pick := int(num)
		nb.pressed.connect(func() -> void:
			_submit_liars_claim(act_col, v_pick)
		)
		_claim_num_grid.add_child(nb)

	for ch in _claim_act_row.get_children():
		ch.queue_free()
	for act_pair in [
		[UnoCardData.CardValue.SKIP, "Skip"],
		[UnoCardData.CardValue.REVERSE, "Reverse"],
		[UnoCardData.CardValue.DRAW_TWO, "+2"],
	]:
		var ab := _make_text_btn(str(act_pair[1]), 12, semi, 40)
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_pill_btn(ab, surf_sec, act_rgb, 12, 2, txt_p)
		var av_pick := int(act_pair[0])
		ab.pressed.connect(func() -> void:
			_submit_liars_claim(act_col, av_pick)
		)
		_claim_act_row.add_child(ab)

	_style_pill_btn(_claim_cancel_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	Motion.open_modal(_claim_overlay, _claim_panel, Motion.DUR_MODAL_ENTER)


func _submit_liars_claim(claim_col: int, claim_val: int) -> void:
	var cid := _claim_pending_card_id
	_claim_pending_card_id = -1
	_selected_liar_card_id = -1
	_play_tap(12)
	_close_modal(_claim_overlay, _claim_panel)
	if cid < 0:
		return
	var cv: UnoCardView = _hand_views.get(cid, null)
	if cv != null:
		_spawn_flight_card({"instance_id": cid, "color": 4, "value": 13}, cv.get_body_global_center(), _discard_top_card.get_body_global_center(), true)
	var res := _controller.request_play_face_down(_controller.local_player_id, cid, claim_col, claim_val, false)
	if not res.get("ok", false) and not res.get("pending", false):
		_toast.show_toast(str(res.get("error", "Invalid face-down claim")), "danger", 1.5)


func _finish_liars_reveal_early() -> void:
	if _liars_reveal_tween != null and _liars_reveal_tween.is_valid():
		_liars_reveal_tween.kill()
	_liars_reveal_tween = null
	_close_modal(_liars_reveal_overlay, _liars_reveal_panel)


func _populate_swap_targets(pub: Dictionary) -> void:
	if _swap_btns_vbox == null:
		return
	for ch in _swap_btns_vbox.get_children():
		ch.queue_free()
	var tt := ThemeManager.get_table_theme()
	var bold := ThemeManager.get_bold_font()
	var elim: Array = pub.get("eliminated_players", [])
	var h_cnts: Dictionary = pub.get("hand_counts", {})
	for pid_var in pub.get("player_order", []):
		var pid := int(pid_var)
		if pid == _controller.local_player_id or elim.has(pid):
			continue
		var cnt := int(h_cnts.get(pid, 0))
		var b := _make_text_btn("%s  ·  %d cards" % [_controller.get_player_name(pid), cnt], 14, bold, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_pill_btn(b, tt["surface_secondary"], tt["border"], 16, 1, tt["text_primary"])
		b.pressed.connect(func() -> void:
			_play_tap(12)
			_close_modal(_swap_overlay, _swap_panel)
			_controller.request_swap_hand(_controller.local_player_id, pid)
		)
		_swap_btns_vbox.add_child(b)


func _sync_rules_modal_content() -> void:
	if _rules_lines_vbox == null:
		return
	for ch in _rules_lines_vbox.get_children():
		ch.queue_free()
	var tt := ThemeManager.get_table_theme()
	var txt_s: Color = tt["text_secondary"]
	var reg := ThemeManager.get_regular_font()
	var preset := _controller.ruleset.preset if _controller != null else UnoRuleset.Preset.CLASSIC
	var lines: Array[String]
	if preset == UnoRuleset.Preset.NO_MERCY:
		lines = [
			"• 168 cards, 7 dealt per player (starts with a Number card).",
			"• Stack Draw cards >= previous penalty (+2 -> +4 -> +6 -> +10) or take total!",
			"• Mercy Rule: Hit 25+ cards and you're knocked out (last survivor also wins).",
			"• 7's Swap hands · 0's Pass hands · Discard All sheds matching color · Skip Everyone!",
			"• Wild Color Roulette: Next player picks color and draws until finding it.",
		]
	elif preset == UnoRuleset.Preset.FLIP:
		lines = [
			"• 112 double-sided cards: matches start on the Light Side (Red/Yellow/Green/Blue).",
			"• Play any FLIP card to flip every hand, draw pile & discard onto Dark Side (Pink/Teal/Orange/Purple)!",
			"• Light Side actions: Draw One (+1), Skip, Reverse, Wild & Wild Draw Two (+2, challengeable).",
			"• Dark Side actions: Draw Five (+5), Skip Everyone, Reverse, Wild & Wild Draw Color (draw until color).",
			"• Scoring: 1–9 face value · +1=10 · Skip/Rev/Flip/+5=20 · Skip All=30 · Wild=40 · +2=50 · Draw Color=60.",
		]
	elif preset == UnoRuleset.Preset.LIARS:
		lines = [
			"• 112 cards: Standard 108 UNO deck + 4 LIAR'S WILD cards.",
			"• Play any legal card Face-Up OR tap any card -> Play Face-Down with a matching claim.",
			"• Opponents can Trust (keep card hidden) or Call Liar! to flip-reveal the card:",
			"  – Caught Lying: Bluffer takes the card back +2 penalty; Challenger keeps the turn!",
			"  – Truthful or LIAR'S WILD: Challenger draws +2 and loses their turn!",
			"• Final card may be played face-down (triggers one last Call Liar! check before winning).",
		]
	else:
		lines = [
			"• 108 official cards, 7 dealt per player.",
			"• Match top discard by color, number, or symbol — or play any Wild.",
			"• No legal play? Tap Draw Pile; if drawn card matches, Play Drawn or Keep & Pass.",
			"• Call UNO! at 2 or 1 cards left. Opponents can Catch! uncalled 1-card hands for +2.",
			"• Wild Draw Four (+4) can be challenged: Guilty = +4 to player, Innocent = +6 to challenger.",
		]
	for line in lines:
		var lbl := _make_label(line, 12, reg, txt_s)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_rules_lines_vbox.add_child(lbl)


func _on_flip_triggered_event(new_side: int, act_col: int) -> void:
	_last_side_seen = new_side
	_sfx.play_sfx("flip", 10)
	var hand := _controller.get_local_hand()
	var by_id: Dictionary = {}
	for c in hand:
		by_id[int(c.get("instance_id", -1))] = c
	for cid_var in _hand_views.keys():
		var cid := int(cid_var)
		var cv: UnoCardView = _hand_views[cid]
		var cd: Dictionary = by_id.get(cid, {})
		if not cd.is_empty():
			cv.animate_flip_side(new_side, int(cd.get("color", 0)), int(cd.get("value", 0)), 0.35, Motion.reduced_motion)

	var pub := _controller.get_public_state()
	var new_top: Dictionary = pub.get("top_discard", {})
	if not new_top.is_empty() and _discard_top_card != null:
		_discard_top_card.animate_flip_side(new_side, int(new_top.get("color", 0)), int(new_top.get("value", 0)), Motion.duration(0.40), Motion.reduced_motion)
	if _draw_front_card != null:
		var opp_face: Dictionary = pub.get("draw_pile_back_face", {})
		if not opp_face.is_empty():
			_flip_last_draw_back_face = opp_face.duplicate()
			_draw_front_card.clear_flip_blank_back()
			_draw_front_card.set_face_up(true)
			_draw_front_card.animate_flip_side(int(opp_face.get("side", 1 - new_side)), int(opp_face.get("color", 0)), int(opp_face.get("value", 0)), Motion.duration(0.40), Motion.reduced_motion)
		else:
			_draw_front_card.set_flip_blank_back(1 - new_side)

	var is_dark := (new_side == UnoCardData.DeckSide.DARK)
	var msg := "FLIP! Dark Side active!" if is_dark else "FLIP! Light Side active!"
	_toast.show_toast(msg, "cyan" if is_dark else "info", 1.8)
	_append_history(msg, UnoCardData.color_to_color(act_col))


func _on_mercy_knockout_event(player_id: int) -> void:
	var tt := ThemeManager.get_table_theme()
	_sfx.play_sfx("penalty", 18)
	var msg := "%s hit 25+ cards — KNOCKED OUT!" % _controller.get_player_name(player_id)
	_toast.show_toast(msg, "danger", 2.5)
	_append_history(msg, tt["error"])


func _on_hand_swapped_event(actor_id: int, target_id: int) -> void:
	_sfx.play_sfx("wild", 12)
	var msg := "%s swapped hands with %s!" % [_controller.get_player_name(actor_id), _controller.get_player_name(target_id)]
	_toast.show_toast(msg, "cyan", 2.0)
	_append_history(msg, UnoCardData.color_to_color(UnoCardData.CardColor.YELLOW))


func _on_hands_rotated_event(_dir: int) -> void:
	_sfx.play_sfx("action", 10)
	var msg := "0's Pass — everyone rotated hands!"
	_toast.show_toast(msg, "cyan", 2.0)
	_append_history(msg, UnoCardData.color_to_color(UnoCardData.CardColor.BLUE))


func _on_roulette_resolved_event(target_id: int, chosen_color: int, revealed_cards: Array) -> void:
	_sfx.play_sfx("wild", 14)
	var cname := UnoCardData.color_name(chosen_color)
	var msg := "%s drew %d cards in %s Roulette" % [_controller.get_player_name(target_id), revealed_cards.size(), cname]
	_append_history(msg, UnoCardData.color_to_color(chosen_color))
	if revealed_cards.is_empty():
		return
	if _roulette_tween != null and _roulette_tween.is_valid():
		_roulette_tween.kill()
	for ch in _roulette_cards_flow.get_children():
		ch.queue_free()
	_roulette_title_lbl.text = "Color Roulette → %s" % cname
	_roulette_sub_lbl.text = "%s reveals cards until %s (+%d total):" % [_controller.get_player_name(target_id), cname, revealed_cards.size()]

	var created: Array[UnoCardView] = []
	for rc in revealed_cards:
		var cv := UnoCardViewScene.new()
		cv.setup_from_dict(rc as Dictionary, false, false)
		cv.set_custom_card_size(Vector2(55, 77), 5)
		if not Motion.reduced_motion:
			cv.modulate.a = 0.0
			cv.scale = Vector2(0.85, 0.85)
		_roulette_cards_flow.add_child(cv)
		created.append(cv)

	Motion.open_modal(_roulette_overlay, _roulette_panel, Motion.DUR_MODAL_ENTER)
	if Motion.reduced_motion:
		return
	_roulette_tween = create_tween()
	for idx in range(created.size()):
		var cnode := created[idx]
		_roulette_tween.tween_interval(0.22 if idx > 0 else 0.08)
		_roulette_tween.tween_callback(func() -> void:
			if is_instance_valid(cnode):
				cnode.modulate.a = 1.0
				cnode.scale = Vector2.ONE
				_sfx.play_sfx("flip", 4)
		)


func _finish_roulette_early() -> void:
	if _roulette_tween != null and _roulette_tween.is_valid():
		_roulette_tween.kill()
	_close_modal(_roulette_overlay, _roulette_panel)


func _on_uno_btn_pressed() -> void:
	_play_tap(14)
	var res := _controller.request_declare_uno(_controller.local_player_id)
	if res.get("ok", false) or res.get("pending", false):
		_sfx.play_sfx("uno")
		_toast.show_toast("UNO!", "cyan", 1.6)
	else:
		_toast.show_toast(str(res.get("error", "")), "info", 1.4)


func _on_cycle_sort() -> void:
	_sort_mode = (_sort_mode + 1) % 3
	match _sort_mode:
		SortMode.COLOR:
			_sort_lbl.text = "Color"
		SortMode.VALUE:
			_sort_lbl.text = "Value"
		SortMode.DEAL:
			_sort_lbl.text = "Deal"
	_play_tap(6)
	_layout_hand_cards(true)


func _on_card_played_event(player_id: int, card_dict: Dictionary, chosen_color: int, _affected: int, _drawn: int) -> void:
	var val := int(card_dict.get("value", 0))
	if val == UnoCardData.CardValue.WILD or val == UnoCardData.CardValue.WILD_DRAW_FOUR or val == UnoCardData.CardValue.WILD_DRAW_TWO or val == UnoCardData.CardValue.WILD_DRAW_COLOR or val == UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR or val == UnoCardData.CardValue.WILD_DRAW_SIX or val == UnoCardData.CardValue.WILD_DRAW_TEN or val == UnoCardData.CardValue.WILD_COLOR_ROULETTE:
		_sfx.play_sfx("wild")
	elif UnoCardData.is_action_value(val):
		_sfx.play_sfx("action")
	else:
		_sfx.play_sfx("play")

	if player_id != _controller.local_player_id and _seat_widgets.has(player_id):
		var seat_panel: Control = _seat_widgets[player_id]["panel"]
		_spawn_flight_card(card_dict, seat_panel.get_global_rect().get_center(), _discard_top_card.get_body_global_center(), false)

	var txt := "%s played %s" % [_controller.get_player_name(player_id), UnoCardData.card_display_name(int(card_dict.get("color", 0)), val)]
	var tc := UnoCardData.color_to_color(chosen_color if chosen_color >= 0 else int(card_dict.get("color", 0)))
	_append_history(txt, tc)


func _on_card_drawn_event(player_id: int, drawn_count: int, _playable_offer: bool) -> void:
	var tt := ThemeManager.get_table_theme()
	_sfx.play_sfx("draw")
	var is_flip_mode := (_controller != null and _controller.ruleset.preset == UnoRuleset.Preset.FLIP)
	var flight_card := _flip_last_draw_back_face if (is_flip_mode and not _flip_last_draw_back_face.is_empty()) else {"instance_id": 9999, "color": 4, "value": 13}
	var flight_down := not (is_flip_mode and not _flip_last_draw_back_face.is_empty())
	var vis_n := mini(maxi(drawn_count, 1), 8)
	var dest_pt := Vector2.ZERO
	if _seat_widgets.has(player_id):
		var seat_panel: Control = _seat_widgets[player_id]["panel"]
		dest_pt = seat_panel.get_global_rect().get_center()
	elif player_id == _controller.local_player_id:
		dest_pt = _hand_scroll.get_global_rect().get_center()
	if dest_pt != Vector2.ZERO:
		var pt := _controller.get_pace_timings() if _controller != null else {}
		var stagger := float(pt.get("draw_stagger", 0.18))
		for i in range(vis_n):
			var spread := Vector2(randf_range(-8.0, 8.0), randf_range(-4.0, 4.0))
			_spawn_flight_card(flight_card, _draw_front_card.get_body_global_center(), dest_pt + spread, flight_down, float(i) * stagger, true)
	_append_history("%s drew %d card%s" % [_controller.get_player_name(player_id), drawn_count, "s" if drawn_count > 1 else ""], tt["text_secondary"])


func _on_skipped_seat_highlighted(skipped_pid: int, _actor_id: int) -> void:
	if skipped_pid == _controller.local_player_id and is_inside_tree():
		_toast.show_toast("You were skipped!", "danger", 1.6)
		return
	if _seat_widgets.has(skipped_pid) and is_inside_tree():
		_skipped_until_msec[skipped_pid] = Time.get_ticks_msec() + 1700
		_refresh_all(false)
		get_tree().create_timer(1.75).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_inside_tree():
				_refresh_all(false)
		)


func _on_direction_changed_event(new_dir: int) -> void:
	var tt := ThemeManager.get_table_theme()
	_append_history("Direction changed to %s" % ("Clockwise" if new_dir == 1 else "Counter-Clockwise"), tt["accent"])


func _on_uno_shouted_event(player_id: int) -> void:
	var tt := ThemeManager.get_table_theme()
	_sfx.play_sfx("uno")
	var pname := _controller.get_player_name(player_id)
	_toast.show_toast("%s called UNO!" % pname, "cyan", 1.8)
	_append_history("%s called UNO!" % pname, tt["accent"])


func _on_uno_caught_event(catcher_id: int, target_id: int, penalty_count: int) -> void:
	var tt := ThemeManager.get_table_theme()
	_sfx.play_sfx("penalty", 14)
	var msg := "%s caught %s! +%d cards" % [_controller.get_player_name(catcher_id), _controller.get_player_name(target_id), penalty_count]
	_toast.show_toast(msg, "danger", 2.2)
	_append_history(msg, tt["error"])


func _on_wild4_resolved_event(challenger_id: int, _offender_id: int, guilty: bool, drawer_id: int, drawn_count: int) -> void:
	var tt := ThemeManager.get_table_theme()
	_sfx.play_sfx("penalty" if guilty else "action", 12)
	var msg := _controller.last_event_text
	if challenger_id != 0:
		msg = "Guilty challenge! %s draws %d" % [_controller.get_player_name(drawer_id), drawn_count] if guilty else "Challenge lost! %s draws %d" % [_controller.get_player_name(drawer_id), drawn_count]
	_toast.show_toast(msg, "success" if guilty else "danger", 2.3)
	_append_history(msg, tt["success"] if guilty else tt["error"])


func _on_liars_play_announced_event(bluffer_id: int, _target_id: int, claim_color: int, claim_value: int, is_last_card: bool) -> void:
	_sfx.play_sfx("play")
	var bname := _controller.get_player_name(bluffer_id)
	var cname := UnoCardData.card_display_name(claim_color, claim_value)
	if bluffer_id != _controller.local_player_id and _seat_widgets.has(bluffer_id):
		var seat_panel: Control = _seat_widgets[bluffer_id]["panel"]
		_spawn_flight_card({"instance_id": 9890, "color": 4, "value": 13}, seat_panel.get_global_rect().get_center(), _discard_top_card.get_body_global_center(), true)
	var msg := "%s claimed %s%s" % [bname, "FINAL CARD " if is_last_card else "", cname]
	_append_history(msg, UnoCardData.color_to_color(claim_color))


func _on_liars_trusted_event(truster_id: int, bluffer_id: int, claim: Dictionary) -> void:
	var tt := ThemeManager.get_table_theme()
	var ctxt := UnoCardData.card_display_name(int(claim.get("color", 0)), int(claim.get("value", 0)))
	_append_history("%s trusted %s (%s)" % [_controller.get_player_name(truster_id), _controller.get_player_name(bluffer_id), ctxt], tt["text_secondary"])


func _on_liars_challenge_resolved_event(challenger_id: int, bluffer_id: int, lied: bool, was_liars_wild: bool, claim: Dictionary, revealed_card: Dictionary, drawer_id: int, drawn_count: int) -> void:
	var tt := ThemeManager.get_table_theme()
	var cname := _controller.get_player_name(challenger_id)
	var bname := _controller.get_player_name(bluffer_id)
	var dname := _controller.get_player_name(drawer_id)
	var cl_txt := UnoCardData.card_display_name(int(claim.get("color", 0)), int(claim.get("value", 0)))
	var rev_col := int(revealed_card.get("color", 0))
	var rev_val := int(revealed_card.get("value", 0))
	var rev_txt := UnoCardData.card_display_name(rev_col, rev_val)

	var banner_msg := ""
	var toast_kind := "info"
	if lied:
		_sfx.play_sfx("penalty", 14)
		banner_msg = "CAUGHT LYING! (+%d to %s)" % [drawn_count, dname]
		toast_kind = "danger" if bluffer_id == _controller.local_player_id else "success"
	else:
		_sfx.play_sfx("wild" if was_liars_wild else "action", 12)
		banner_msg = ("LIAR'S WILD! (+%d to %s)" if was_liars_wild else "TRUTHFUL! (+%d to %s)") % [drawn_count, dname]
		toast_kind = "danger" if challenger_id == _controller.local_player_id else "success"
	_toast.show_toast(banner_msg, toast_kind, 2.2)
	_append_history("%s called Liar on %s (%s -> %s) · %s +%d" % [cname, bname, cl_txt, rev_txt, dname, drawn_count], tt["error"] if lied else tt["success"])

	if _liars_reveal_overlay == null or revealed_card.is_empty():
		return
	if _liars_reveal_tween != null and _liars_reveal_tween.is_valid():
		_liars_reveal_tween.kill()

	_liars_reveal_title_lbl.text = "%s Called Liar!" % cname
	_liars_reveal_sub_lbl.text = "%s claimed %s" % [bname, cl_txt]
	_liars_reveal_verdict_pill.visible = false
	_liars_reveal_card.set_face_up(false)
	Motion.open_modal(_liars_reveal_overlay, _liars_reveal_panel, Motion.DUR_MODAL_ENTER)

	var is_bad_outcome := (lied and bluffer_id == _controller.local_player_id) or ((not lied) and challenger_id == _controller.local_player_id)
	var v_bg: Color = Color("#C82342") if (lied or is_bad_outcome) else (tt["success"] as Color)
	_liars_reveal_verdict_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(v_bg, Color.TRANSPARENT, 999, 0, 4))
	_liars_reveal_verdict_lbl.text = "%s · Revealed %s" % [banner_msg, rev_txt]

	if Motion.reduced_motion:
		_liars_reveal_card.set_face_up(true)
		_liars_reveal_card.set_card_data(int(revealed_card.get("instance_id", 9300)), rev_col, rev_val, UnoCardData.DeckSide.LIGHT)
		_liars_reveal_verdict_pill.visible = true
		return

	_liars_reveal_tween = create_tween()
	_liars_reveal_tween.tween_interval(0.18)
	_liars_reveal_tween.tween_callback(func() -> void:
		if is_instance_valid(_liars_reveal_card):
			_sfx.play_sfx("flip", 8)
			_liars_reveal_card.set_face_up(true)
			_liars_reveal_card.animate_flip_side(UnoCardData.DeckSide.LIGHT, rev_col, rev_val, 0.38, false)
	)
	_liars_reveal_tween.tween_interval(0.42)
	_liars_reveal_tween.tween_callback(func() -> void:
		if is_instance_valid(_liars_reveal_verdict_pill):
			_liars_reveal_verdict_pill.visible = true
	)
	_liars_reveal_tween.tween_interval(1.35)
	_liars_reveal_tween.tween_callback(func() -> void:
		if is_instance_valid(self) and _liars_reveal_overlay != null and _liars_reveal_overlay.visible:
			_close_modal(_liars_reveal_overlay, _liars_reveal_panel)
	)


func _on_match_won_event(winner_id: int, stats_dict: Dictionary) -> void:
	_match_active = false
	_stop_uno_pulse()
	_sfx.play_sfx("win", 18)
	var tt := ThemeManager.get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var txt_p: Color = tt["text_primary"]
	var txt_s: Color = tt["text_secondary"]
	var acc_win: Color = tt["primary_btn"] if is_light else tt["accent"]
	var ko_fg: Color = Color("#B42318") if is_light else tt["error"]
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()
	var is_me := (winner_id == _controller.local_player_id)
	_win_title_lbl.text = "You Win!" if is_me else ("%s Wins!" % _controller.get_player_name(winner_id))
	_win_title_lbl.add_theme_color_override("font_color", acc_win if is_me else txt_p)
	var pts := int(stats_dict.get("round_points", 0))
	_win_pts_lbl.text = "+%d official UNO points" % pts

	for ch in _win_rows_vbox.get_children():
		ch.queue_free()
	var bd: Dictionary = stats_dict.get("score_breakdown", {})
	var pub_end := _controller.get_public_state()
	var elim_end: Array = pub_end.get("eliminated_players", [])
	for pid in _controller.engine.player_order:
		var pname := _controller.get_player_name(pid)
		var row := HBoxContainer.new()
		var n_lbl := _make_label(pname, 13, semi, txt_p)
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n_lbl)
		var right_txt := "Winner (+%d pts)" % pts if pid == winner_id else ("K.O. (+%d pts)" % int(bd.get(pid, 250)) if elim_end.has(pid) else ("%d pts left" % int(bd.get(pid, 0))))
		row.add_child(_make_label(right_txt, 12, bold if pid == winner_id else semi, acc_win if pid == winner_id else (ko_fg if elim_end.has(pid) else txt_s)))
		_win_rows_vbox.add_child(row)

	_win_again_btn.text = "Play Again" if not _controller.is_lan_mode else "Return to Lobby"
	Motion.open_modal(_win_overlay, _win_panel, Motion.DUR_MODAL_ENTER)


func _on_play_again_pressed() -> void:
	_play_tap(12)
	_close_modal(_win_overlay, _win_panel)
	if _controller.is_lan_mode:
		if NetworkManager.is_host:
			NetworkManager.return_to_lobby()
		else:
			get_tree().change_scene_to_file("res://hub/scenes/RoomLobby.tscn")
		return
	_start_match_from_context()


func _exit_to_hub() -> void:
	_play_tap(8)
	if _controller.is_lan_mode and NetworkManager.has_active_peer():
		NetworkManager.leave_room()
	ViewportManager.apply_orientation_for_game("bluff")
	get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")


func _open_leave_modal() -> void:
	_play_tap(8)
	if _controller.is_lan_mode:
		_leave_sub_lbl.text = "Leaving will close the room for all connected players." if NetworkManager.is_host else "A bot will take over your seat in this match."
	else:
		_leave_sub_lbl.text = "Your current UNO match progress will be lost."
	Motion.open_modal(_leave_overlay, _leave_panel, Motion.DUR_MODAL_ENTER)


func _open_history_modal() -> void:
	_play_tap(8)
	for ch in _history_list_vbox.get_children():
		ch.queue_free()
	_history_empty_lbl.visible = _history_entries.is_empty()
	var tt := ThemeManager.get_table_theme()
	var semi := ThemeManager.get_semibold_font()
	for i in range(_history_entries.size() - 1, -1, -1):
		var ent := _history_entries[i]
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(ent["color"], Color.TRANSPARENT, 999, 0, 0))
		hb.add_child(dot)
		var lbl := _make_label(str(ent["text"]), 12, semi, tt["text_primary"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hb.add_child(lbl)
		_history_list_vbox.add_child(hb)
	Motion.open_modal(_history_overlay, _history_panel, Motion.DUR_MODAL_ENTER)


func _append_history(msg: String, col: Color) -> void:
	_history_entries.append({"text": msg, "color": col})
	if _history_entries.size() > MAX_HISTORY_ENTRIES:
		_history_entries.remove_at(0)


func _sync_discard_piles_from_pub(pub: Dictionary, act_col: int, act_side: int, is_flip: bool) -> void:
	var top_disc: Dictionary = pub.get("top_discard", {})
	var top_fd := bool(pub.get("top_discard_face_down", false))
	if not top_disc.is_empty() and not _discard_top_card.is_side_flipping():
		_discard_top_card.set_face_up(not top_fd)
		_discard_top_card.set_card_data(
			int(top_disc.get("instance_id", -1)),
			int(top_disc.get("color", 0)),
			int(top_disc.get("value", 0)),
			act_side
		)
	var d_cnt := int(pub.get("discard_pile_count", 1))
	_discard_back_card.visible = d_cnt >= 2
	if _discard_back_card.visible:
		if is_flip:
			var sec_disc: Dictionary = pub.get("second_discard", {})
			if not sec_disc.is_empty():
				_discard_back_card.setup_from_dict(sec_disc, false, false)
			else:
				_discard_back_card.set_flip_blank_back(act_side)
		else:
			_discard_back_card.setup_from_dict({"instance_id": 9100, "color": act_col, "value": 13, "side": act_side}, false, true)


func _spawn_flight_card(card_d: Dictionary, from_center: Vector2, to_center: Vector2, down: bool, delay_sec: float = 0.0, is_draw: bool = false) -> void:
	if _flight_layer == null or not is_inside_tree():
		return
	var is_headless := DisplayServer.get_name() == "headless"
	var pt := _controller.get_pace_timings() if _controller != null else {}
	var proxy := UnoCardViewScene.new()
	proxy.setup_from_dict(card_d, false, down)
	proxy.set_custom_card_size(Vector2(62, 87), 5)
	var start_origin := from_center - Vector2(31, 43.5)
	var end_origin := to_center - Vector2(31, 43.5)
	proxy.position = start_origin
	proxy.pivot_offset = Vector2(31, 43.5)
	if not is_draw and not Motion.reduced_motion:
		proxy.scale = Vector2(0.80, 0.80)
	_flight_layer.add_child(proxy)
	var fly_dur := 0.10 if (Motion.reduced_motion or is_headless) else (float(pt.get("draw_flight", 0.50)) if is_draw else float(pt.get("play_flight", 0.58)))
	var rot_deg := 0.0 if Motion.reduced_motion else (4.0 if not is_draw else _rng.randf_range(-8.0, 8.0))
	var arc_lift := 0.0 if Motion.reduced_motion else (-26.0 if not is_draw else -14.0)
	var lock_disc := (not is_draw) and (not Motion.reduced_motion) and (not is_headless)
	if lock_disc:
		_discard_flight_locks += 1
	var tw := create_tween()
	if delay_sec > 0.0 and not Motion.reduced_motion and not is_headless:
		tw.tween_interval(delay_sec)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(proxy):
			proxy.position = start_origin.lerp(end_origin, t) + Vector2(0.0, arc_lift * sin(t * PI))
	, 0.0, 1.0, fly_dur)
	tw.tween_property(proxy, "rotation_degrees", rot_deg, fly_dur)
	if not is_draw and not Motion.reduced_motion:
		tw.tween_property(proxy, "scale", Vector2(1.06, 1.06), fly_dur * 0.45)
		tw.tween_property(proxy, "scale", Vector2.ONE, fly_dur * 0.55).set_delay(fly_dur * 0.45)
	elif not Motion.reduced_motion:
		tw.tween_property(proxy, "scale", Vector2(1.02, 1.02), fly_dur * 0.45)
	tw.chain().tween_callback(func() -> void:
		if lock_disc:
			_discard_flight_locks = maxi(0, _discard_flight_locks - 1)
			if _discard_flight_locks == 0 and _controller != null and is_instance_valid(_discard_top_card):
				var p_now := _controller.get_public_state()
				if not p_now.is_empty():
					var pm_id := str(p_now.get("ruleset_mode_id", "uno_classic"))
					_sync_discard_piles_from_pub(p_now, int(p_now.get("active_color", 0)), int(p_now.get("active_side", 0)), pm_id == "uno_flip")
		if not is_draw and not Motion.reduced_motion and is_instance_valid(_discard_top_card):
			_discard_top_card.pivot_offset = _discard_top_card.card_size * 0.5
			_discard_top_card.scale = Vector2(1.08, 1.08)
			var stw := create_tween()
			stw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			stw.tween_property(_discard_top_card, "scale", Vector2.ONE, 0.16)
		if is_instance_valid(proxy):
			proxy.queue_free()
	)


func _on_card_long_press_started(cid: int, _node: UnoCardView) -> void:
	var src: UnoCardView = _hand_views.get(cid, null)
	if src == null:
		return
	_active_preview_id = cid
	if _preview_card == null:
		_preview_card = UnoCardViewScene.new()
		_preview_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_preview_card.set_custom_card_size(PREVIEW_CARD_SIZE, 10)
		_flight_layer.add_child(_preview_card)
	_preview_card.setup_from_dict({"instance_id": cid, "color": src.card_color, "value": src.card_value, "side": src.card_side}, false, false)
	var vp := ViewportManager.logical_size
	var target_pos := Vector2((vp.x - PREVIEW_CARD_SIZE.x) * 0.5, vp.y * 0.44 - PREVIEW_CARD_SIZE.y * 0.5)
	_preview_card.position = target_pos
	_preview_card.visible = true
	_preview_card.modulate.a = 0.0
	_preview_card.scale = Vector2(0.88, 0.88)
	if _preview_tween != null and _preview_tween.is_valid():
		_preview_tween.kill()
	_preview_tween = create_tween()
	_preview_tween.set_parallel(true)
	_preview_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_preview_tween.tween_property(_preview_card, "scale", Vector2.ONE, Motion.fade_duration(0.16, 0.06))
	_preview_tween.tween_property(_preview_card, "modulate:a", 1.0, Motion.fade_duration(0.14, 0.06))


func _on_card_long_press_ended(cid: int) -> void:
	if _active_preview_id != cid or _preview_card == null:
		return
	_active_preview_id = -1
	if _preview_tween != null and _preview_tween.is_valid():
		_preview_tween.kill()
	_preview_card.visible = false


func _sweep_ring_on_reverse() -> void:
	if _arena_ring == null or Motion.reduced_motion:
		if _arena_ring != null:
			_arena_ring.queue_redraw()
		return
	if _ring_tween != null and _ring_tween.is_valid():
		_ring_tween.kill()
	_ring_tween = create_tween()
	_ring_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var delta_deg := 180.0 * float(_arena_ring.direction)
	_ring_tween.tween_property(_arena_ring, "ring_phase_deg", _arena_ring.ring_phase_deg + delta_deg, 0.36)


func _start_stack_pulse() -> void:
	if _stack_badge_pill == null:
		return
	if Motion.reduced_motion:
		_stack_badge_pill.scale = Vector2.ONE
		return
	if _stack_pulse_tw != null and _stack_pulse_tw.is_valid():
		return
	_stack_badge_pill.pivot_offset = _stack_badge_pill.size * 0.5
	_stack_pulse_tw = create_tween()
	_stack_pulse_tw.set_loops()
	_stack_pulse_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_stack_pulse_tw.tween_property(_stack_badge_pill, "scale", Vector2(1.04, 1.04), 0.45)
	_stack_pulse_tw.tween_property(_stack_badge_pill, "scale", Vector2.ONE, 0.45)


func _stop_stack_pulse() -> void:
	if _stack_pulse_tw != null and _stack_pulse_tw.is_valid():
		_stack_pulse_tw.kill()
		_stack_pulse_tw = null
	if _stack_badge_pill != null:
		_stack_badge_pill.scale = Vector2.ONE


func _start_seat_pulse(pid: int, av: Control) -> void:
	if Motion.reduced_motion or av == null or not is_instance_valid(av):
		return
	if _thinking_pulse_pid == pid and _thinking_pulse_tw != null and _thinking_pulse_tw.is_valid():
		return
	_stop_seat_pulse()
	_thinking_pulse_pid = pid
	_thinking_pulse_tw = create_tween()
	_thinking_pulse_tw.set_loops()
	_thinking_pulse_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_thinking_pulse_tw.tween_property(av, "scale", Vector2(1.10, 1.10), 0.48)
	_thinking_pulse_tw.tween_property(av, "scale", Vector2.ONE, 0.48)


func _stop_seat_pulse() -> void:
	if _thinking_pulse_tw != null and _thinking_pulse_tw.is_valid():
		_thinking_pulse_tw.kill()
		_thinking_pulse_tw = null
	if _thinking_pulse_pid != 0 and _seat_widgets.has(_thinking_pulse_pid):
		var av: Control = _seat_widgets[_thinking_pulse_pid].get("av", null)
		if av != null and is_instance_valid(av):
			av.scale = Vector2.ONE
	_thinking_pulse_pid = 0


func _sync_pace_buttons() -> void:
	if _rules_pace_btns.is_empty():
		return
	var tt := ThemeManager.get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var surf_sec: Color = tt["surface_secondary"]
	var bdr: Color = tt["border"]
	var txt_p: Color = tt["text_primary"]
	var prim_bg: Color = tt["primary_btn"]
	var prim_fg: Color = tt["primary_btn_text"]
	if _rules_pace_lbl != null:
		_rules_pace_lbl.add_theme_color_override("font_color", txt_p)
	var cur_pm := _controller.get_pace_mode() if _controller != null else UnoMatchController.PaceMode.RELAXED
	for pm_k in _rules_pace_btns.keys():
		var btn: Button = _rules_pace_btns[pm_k]
		var active := (int(pm_k) == cur_pm)
		_style_pill_btn(
			btn,
			prim_bg if active else surf_sec,
			Color.TRANSPARENT if (active or is_light) else bdr,
			999,
			0 if (active or is_light) else 1,
			prim_fg if active else txt_p
		)


func _start_uno_pulse() -> void:
	if Motion.reduced_motion:
		_uno_btn.scale = Vector2.ONE
		return
	if _uno_pulse_tw != null and _uno_pulse_tw.is_valid():
		return
	_uno_pulse_tw = create_tween()
	_uno_pulse_tw.set_loops()
	_uno_pulse_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_uno_pulse_tw.tween_property(_uno_btn, "scale", Vector2(1.06, 1.06), 0.42)
	_uno_pulse_tw.tween_property(_uno_btn, "scale", Vector2.ONE, 0.42)


func _stop_uno_pulse() -> void:
	if _uno_pulse_tw != null and _uno_pulse_tw.is_valid():
		_uno_pulse_tw.kill()
		_uno_pulse_tw = null
	if _uno_btn != null:
		_uno_btn.scale = Vector2.ONE


func _on_toggle_sound() -> void:
	ThemeManager.set_sound_muted(not ThemeManager.sound_muted)
	if _sfx != null:
		_sfx.set_muted(ThemeManager.sound_muted)
	var tt := ThemeManager.get_table_theme()
	if _mute_icon != null:
		_mute_icon.kind = "sound_off" if ThemeManager.sound_muted else "sound_on"
		_mute_icon.icon_color = tt["error"] if ThemeManager.sound_muted else tt["text_secondary"]
	_play_tap(8)


func _apply_theme(animate: bool) -> void:
	var tt := ThemeManager.get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var surf: Color = tt["surface_elevated"]
	var surf_sec: Color = tt["surface_secondary"]
	var bdr: Color = tt["border"]
	var txt_p: Color = tt["text_primary"]
	var txt_s: Color = tt["text_secondary"]
	var txt_m: Color = tt["text_muted"]
	var prim_bg: Color = tt["primary_btn"]
	var prim_fg: Color = tt["primary_btn_text"]
	var dang_bg: Color = tt["danger_btn"]
	var dang_fg: Color = tt["danger_btn_text"]
	var pass_bg: Color = tt.get("pass_bg", surf_sec)
	var pass_fg: Color = tt.get("pass_text", txt_p)

	ThemeManager.apply_table_backdrop(_background, animate, true, Vector2(0.5, 0.44), 0.036, 0.172, false)

	_style_pill_btn(_back_btn, surf, bdr, 999, 1, txt_p)
	(_back_btn.get_meta("_icon") as UiIcon).icon_color = txt_p
	_style_pill_btn(_history_btn, surf, bdr, 999, 1, txt_s)
	(_history_btn.get_meta("_icon") as UiIcon).icon_color = txt_s
	_style_pill_btn(_mute_btn, surf, bdr, 999, 1, txt_s)
	if _mute_icon != null:
		_mute_icon.kind = "sound_off" if ThemeManager.sound_muted else "sound_on"
		_mute_icon.icon_color = tt["error"] if ThemeManager.sound_muted else txt_s
	_style_pill_btn(_rules_btn, surf, bdr, 999, 1, txt_p)

	_title_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf, bdr, 999, 1, 4))
	_title_lbl.add_theme_color_override("font_color", txt_p)
	if _title_div_dot != null:
		_title_div_dot.add_theme_color_override("font_color", txt_m)
	_active_color_lbl.add_theme_color_override("font_color", txt_p)

	if _arena_panel != null:
		_arena_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(surf.r, surf.g, surf.b, 0.50), bdr, 24, 1, 0))
	if _dir_badge_lbl != null:
		_dir_badge_lbl.add_theme_color_override("font_color", txt_s)
	if _draw_count_lbl != null:
		_draw_count_lbl.add_theme_color_override("font_color", txt_s)
	if _discard_title_lbl != null:
		_discard_title_lbl.add_theme_color_override("font_color", txt_s)
	if _status_pill != null:
		_status_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf, bdr, 999, 1, 4))
	if _status_lbl != null:
		_status_lbl.add_theme_color_override("font_color", txt_p)
	if _stack_badge_pill != null:
		_stack_badge_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(dang_bg, Color.TRANSPARENT if is_light else Color("#FFFDF9"), 999, 0 if is_light else 2, 6))
	if _stack_badge_lbl != null:
		_stack_badge_lbl.add_theme_color_override("font_color", dang_fg)
	if _stack_chain_lbl != null:
		_stack_chain_lbl.add_theme_color_override("font_color", dang_fg)

	_style_pill_btn(_sort_btn, tt.get("sort_bg", surf_sec), bdr, 14, 1, txt_p)
	if _sort_icon != null:
		_sort_icon.icon_color = txt_s
	if _sort_lbl != null:
		_sort_lbl.add_theme_color_override("font_color", txt_p)

	_style_pill_btn(_play_drawn_btn, tt["success"], Color.TRANSPARENT, 999, 0, Color.WHITE)
	if _drawn_bluff_btn != null:
		_style_pill_btn(_drawn_bluff_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	_style_pill_btn(_keep_drawn_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	_style_pill_btn(_take_stack_btn, dang_bg, Color.TRANSPARENT if is_light else Color("#FFFDF9"), 999, 0 if is_light else 2, dang_fg)
	if _liars_play_up_btn != null:
		_style_pill_btn(_liars_play_up_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)
	if _liars_play_down_btn != null:
		_style_pill_btn(_liars_play_down_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	if _liars_trust_btn != null:
		_style_pill_btn(_liars_trust_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	if _liars_call_btn != null:
		_style_pill_btn(_liars_call_btn, Color("#C82342"), Color.TRANSPARENT, 999, 0, Color("#FFFFFF"))

	if _zone5_panel != null:
		_zone5_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(surf.r, surf.g, surf.b, 0.86 if is_light else 0.76), bdr, 20, 1, 0))

	for mpair in _modal_pairs:
		var ov: ColorRect = mpair["overlay"]
		var pnl: PanelContainer = mpair["panel"]
		var tlbl: Label = mpair["title_lbl"]
		ov.color = Motion.get_scrim_color(-1.0)
		pnl.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(surf.r, surf.g, surf.b, 1.0), bdr, 24, 1, 18))
		tlbl.add_theme_color_override("font_color", txt_p)

	if _wild_sub_lbl != null:
		_wild_sub_lbl.add_theme_color_override("font_color", txt_s)
	if _swap_sub_lbl != null:
		_swap_sub_lbl.add_theme_color_override("font_color", txt_s)
	if _roulette_sub_lbl != null:
		_roulette_sub_lbl.add_theme_color_override("font_color", txt_s)
	if _roulette_skip_btn != null:
		_style_pill_btn(_roulette_skip_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)
	if _challenge_sub_lbl != null:
		_challenge_sub_lbl.add_theme_color_override("font_color", txt_p)
	if _challenge_hint_lbl != null:
		_challenge_hint_lbl.add_theme_color_override("font_color", txt_s)
	if _challenge_accept_btn != null:
		_style_pill_btn(_challenge_accept_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	if _challenge_btn != null:
		_style_pill_btn(_challenge_btn, dang_bg, Color.TRANSPARENT, 999, 0, dang_fg)
	if _win_pts_lbl != null:
		_win_pts_lbl.add_theme_color_override("font_color", txt_p)
	if _win_hub_btn != null:
		_style_pill_btn(_win_hub_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	if _win_again_btn != null:
		_style_pill_btn(_win_again_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)
	if _leave_sub_lbl != null:
		_leave_sub_lbl.add_theme_color_override("font_color", txt_s)
	if _leave_stay_btn != null:
		_style_pill_btn(_leave_stay_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	if _leave_confirm_btn != null:
		_style_pill_btn(_leave_confirm_btn, dang_bg, Color.TRANSPARENT, 999, 0, dang_fg)
	if _history_empty_lbl != null:
		_history_empty_lbl.add_theme_color_override("font_color", txt_m)
	if _history_close_btn != null:
		_style_pill_btn(_history_close_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	if _rules_close_btn != null:
		_style_pill_btn(_rules_close_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)
	_sync_pace_buttons()
	if _claim_sub_lbl != null:
		_claim_sub_lbl.add_theme_color_override("font_color", txt_s)
	if _claim_match_val_lbl != null:
		_claim_match_val_lbl.add_theme_color_override("font_color", txt_s)
	if _claim_match_col_lbl != null:
		_claim_match_col_lbl.add_theme_color_override("font_color", txt_s)
	if _claim_cancel_btn != null:
		_style_pill_btn(_claim_cancel_btn, pass_bg, Color.TRANSPARENT if is_light else bdr, 999, 0 if is_light else 1, pass_fg)
	if _liars_reveal_sub_lbl != null:
		_liars_reveal_sub_lbl.add_theme_color_override("font_color", txt_s)
	if _liars_reveal_close_btn != null:
		_style_pill_btn(_liars_reveal_close_btn, prim_bg, Color.TRANSPARENT, 999, 0, prim_fg)

	for pid in _seat_widgets.keys():
		var w: Dictionary = _seat_widgets[pid]
		_style_pill_btn(w["catch_btn"], dang_bg, Color.TRANSPARENT, 999, 0, dang_fg)

	_sync_rules_modal_content()
	if _toast != null:
		_toast.refresh_theme()
	_refresh_all(false)


func _on_layout_mode_changed(is_port: bool, vp_sz: Vector2) -> void:
	_is_portrait = is_port
	var side := 12 if is_port else 16
	ViewportManager.apply_safe_margins(_safe_margin, side, 8, side, 12)
	var insets := ViewportManager.get_logical_safe_insets(get_viewport())
	if _toast != null:
		_toast.set_top_position(float(int(insets["top"])) + 56.0)
	if is_port:
		_current_card_size = Vector2(62, 87) if vp_sz.x < 365.0 else UnoCardViewScene.DEFAULT_CARD_SIZE
	else:
		_current_card_size = Vector2(60, 84)
	ThemeManager.apply_table_backdrop(_background, false, true, Vector2(0.5, 0.44), 0.036, 0.172, false)
	_layout_hand_cards(false)


func _refresh_safe_area() -> void:
	_on_layout_mode_changed(ViewportManager.is_portrait, ViewportManager.logical_size)


func _close_modal(overlay: ColorRect, panel: PanelContainer) -> void:
	if overlay != null and overlay.visible:
		Motion.close_modal(overlay, panel, Callable(), Motion.DUR_MODAL_EXIT)


func _clear_hand_views() -> void:
	for cv in _hand_views.values():
		if is_instance_valid(cv):
			(cv as Node).queue_free()
	_hand_views.clear()


func _make_icon_btn(icon_kind: String, col: Color, dim: int, tip: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(dim, dim)
	btn.text = ""
	btn.tooltip_text = tip
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)
	var ic := UiIconScene.new()
	ic.configure(icon_kind, col, Vector2(18, 18))
	cc.add_child(ic)
	btn.set_meta("_icon", ic)
	Motion.attach_button_feedback(btn, 6)
	return btn


func _make_text_btn(txt: String, sz: int, f: Font, min_h: int) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.add_theme_font_size_override("font_size", sz)
	if f != null:
		btn.add_theme_font_override("font", f)
	Motion.attach_button_feedback(btn, 8)
	return btn


func _make_label(txt: String, sz: int, f: Font, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", sz)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _style_pill_btn(btn: Button, bg: Color, border_col: Color, radius: int, bw: int, fg: Color = Color.WHITE) -> void:
	if btn == null:
		return
	btn.focus_mode = Control.FOCUS_NONE
	ThemeManager.style_button(btn, bg, border_col, fg, radius, bw, 4 if bw > 0 else 6)


func _play_tap(ms: int = 8) -> void:
	ThemeManager.vibrate_tap(ms)
	if _sfx != null and not ThemeManager.sound_muted:
		_sfx.play_sfx("select")
