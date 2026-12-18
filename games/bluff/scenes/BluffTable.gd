extends Control
## Native phone-first Bluff table (960x440 baseline): perimeter arc seating,
## procedural oval tabletop + center drop ring, large tappable cards, and right-hand thumb cluster.

const CardViewScene := preload("res://games/bluff/ui/CardView.gd")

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
@onready var _fps_pill: PanelContainer = $SafeMargin/StageRoot/TopBarHBox/FpsPill
@onready var _fps_label: Label = $SafeMargin/StageRoot/TopBarHBox/FpsPill/FpsMargin/FpsLabel
@onready var _controls_cluster_pill: PanelContainer = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill
@onready var _theme_btn: Button = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill/ControlsMargin/ControlsHBox/ThemeButton
@onready var _mute_btn: Button = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill/ControlsMargin/ControlsHBox/MuteButton
@onready var _hub_btn: Button = $SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill/ControlsMargin/ControlsHBox/HubButton

@onready var _seat_perimeter_layer: Control = $SafeMargin/StageRoot/SeatPerimeterLayer
@onready var _center_focal_vbox: VBoxContainer = $SafeMargin/StageRoot/CenterFocalVBox
@onready var _claim_banner_pill: PanelContainer = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill
@onready var _declared_rank_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/DeclaredRankLabel
@onready var _pile_dot_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/PileDotLabel
@onready var _pile_count_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/PileCountLabel
@onready var _pile_stack_ctrl: Control = $SafeMargin/StageRoot/CenterFocalVBox/PileStackControl
@onready var _event_label: Label = $SafeMargin/StageRoot/CenterFocalVBox/EventLabel

@onready var _reveal_modal_container: CenterContainer = $SafeMargin/StageRoot/RevealModalContainer
@onready var _reveal_strip_panel: PanelContainer = $SafeMargin/StageRoot/RevealModalContainer/RevealStripPanel
@onready var _reveal_banner_label: Label = $SafeMargin/StageRoot/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealBannerLabel
@onready var _reveal_cards_hbox: HBoxContainer = $SafeMargin/StageRoot/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealCardsHBox
@onready var _reveal_outcome_pill: PanelContainer = $SafeMargin/StageRoot/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealOutcomePill
@onready var _reveal_outcome_label: Label = $SafeMargin/StageRoot/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealOutcomePill/RevealOutcomeMargin/RevealOutcomeLabel

@onready var _sort_btn: Button = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/SortButton
@onready var _clear_sel_btn: Button = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/ClearSelectionButton
@onready var _hand_count_pill: PanelContainer = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/HandCountPill
@onready var _hand_count_label: Label = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandToolsHBox/HandCountPill/HandCountMargin/HandCountLabel
@onready var _hand_scroll: ScrollContainer = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandScroll
@onready var _hand_hbox: HBoxContainer = $SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandScroll/HandHBox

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

var _bluff_pulse_tween: Tween = null


func _ready() -> void:
	_controller = BluffMatchController.new()
	_controller.network_manager = NetworkManager
	add_child(_controller)

	_sfx = BluffSfx.new()
	add_child(_sfx)
	_sfx.set_muted(ThemeManager.sound_muted)

	_apply_fonts()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_refresh_safe_area)

	_build_rank_picker()
	_wire_signals()

	ThemeManager.theme_changed.connect(_on_theme_changed)
	ThemeManager.sound_setting_changed.connect(_on_sound_setting_changed)
	ThemeManager.fps_setting_changed.connect(_on_fps_setting_changed)

	_apply_theme(false)
	_sync_fps_visibility()
	_update_mute_label()
	_start_new_match()


func _refresh_safe_area() -> void:
	ThemeManager.apply_safe_margins(_safe_margin, 18, 10, 18, 18)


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
	if semi != null:
		_match_info_label.add_theme_font_override("font", semi)
		_hand_count_label.add_theme_font_override("font", semi)
		_pass_btn.add_theme_font_override("font", semi)
		_event_label.add_theme_font_override("font", semi)


func _wire_signals() -> void:
	for btn in [
		_theme_btn, _mute_btn, _hub_btn, _sort_btn, _clear_sel_btn,
		_play_btn, _pass_btn, _call_bluff_btn, _rematch_btn, _back_to_hub_btn, _rank_cancel_btn
	]:
		ThemeManager.attach_press_feel(btn)

	_theme_btn.pressed.connect(_on_cycle_theme)
	_mute_btn.pressed.connect(_on_toggle_mute)
	_hub_btn.pressed.connect(_on_back_to_hub)
	_sort_btn.pressed.connect(_on_toggle_sort)
	_clear_sel_btn.pressed.connect(_on_clear_selection)

	_play_btn.pressed.connect(_on_play_pressed)
	_pass_btn.pressed.connect(_on_pass_pressed)
	_call_bluff_btn.pressed.connect(_on_call_bluff_pressed)
	_rank_cancel_btn.pressed.connect(_collapse_rank_picker)
	_rank_picker_anchor.gui_input.connect(_on_rank_picker_backdrop_input)
	_hand_scroll.resized.connect(_recompute_hand_overlap)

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
	_match_over_overlay.visible = false
	_reveal_modal_container.visible = false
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
		pill.custom_minimum_size = Vector2(164, 44)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(pill)

		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 8)
		margin.add_theme_constant_override("margin_top", 6)
		margin.add_theme_constant_override("margin_right", 10)
		margin.add_theme_constant_override("margin_bottom", 6)
		pill.add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 8)
		margin.add_child(hbox)

		var avatar_panel := PanelContainer.new()
		avatar_panel.custom_minimum_size = Vector2(30, 30)
		avatar_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		avatar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		avatar_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(avatar_col.r, avatar_col.g, avatar_col.b, 0.24), Color.TRANSPARENT, 999, 0, 0))
		hbox.add_child(avatar_panel)

		var avatar_lbl := Label.new()
		avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		avatar_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		avatar_lbl.add_theme_font_size_override("font_size", 15)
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
		name_lbl.add_theme_font_size_override("font_size", 15)
		if semi != null:
			name_lbl.add_theme_font_override("font", semi)
		name_lbl.text = pname
		hbox.add_child(name_lbl)

		var count_pill := PanelContainer.new()
		count_pill.custom_minimum_size = Vector2(34, 26)
		count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		count_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(count_pill)

		var count_lbl := Label.new()
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count_lbl.add_theme_font_size_override("font_size", 14)
		if bold != null:
			count_lbl.add_theme_font_override("font", bold)
		count_lbl.text = "0"
		count_pill.add_child(count_lbl)

		var action_chip := PanelContainer.new()
		action_chip.visible = false
		action_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		action_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(action_chip)

		var chip_margin := MarginContainer.new()
		chip_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_margin.add_theme_constant_override("margin_left", 10)
		chip_margin.add_theme_constant_override("margin_top", 2)
		chip_margin.add_theme_constant_override("margin_right", 10)
		chip_margin.add_theme_constant_override("margin_bottom", 2)
		action_chip.add_child(chip_margin)

		var chip_lbl := Label.new()
		chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_lbl.add_theme_font_size_override("font_size", 12)
		if semi != null:
			chip_lbl.add_theme_font_override("font", semi)
		chip_margin.add_child(chip_lbl)

		_opponent_badges[pid] = {
			"slot": slot,
			"pill": pill,
			"avatar_lbl": avatar_lbl,
			"name_lbl": name_lbl,
			"count_pill": count_pill,
			"count_lbl": count_lbl,
			"action_chip": action_chip,
			"chip_lbl": chip_lbl,
			"last_chip_text": "",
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
	const SEAT_W := 172.0
	match kind:
		"top_center":
			slot.anchor_left = 0.5
			slot.anchor_right = 0.5
			slot.anchor_top = 0.0
			slot.offset_left = -SEAT_W * 0.5
			slot.offset_right = SEAT_W * 0.5
			slot.offset_top = 38.0
			slot.offset_bottom = 98.0
		"upper_right":
			slot.anchor_left = 1.0
			slot.anchor_right = 1.0
			slot.anchor_top = 0.0
			slot.offset_left = -SEAT_W
			slot.offset_right = 0.0
			slot.offset_top = 38.0
			slot.offset_bottom = 98.0
		_:
			slot.anchor_left = 0.0
			slot.anchor_right = 0.0
			slot.anchor_top = 0.0
			slot.offset_left = 0.0
			slot.offset_right = SEAT_W
			slot.offset_top = 38.0
			slot.offset_bottom = 98.0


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

	ThemeManager.apply_table_backdrop(_background, animate, true, Vector2(0.5, 0.455), 0.036)

	_info_cluster_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(pill_glass, Color.TRANSPARENT, 999, 0, 8, Vector2(0, 3)))
	_match_info_label.add_theme_color_override("font_color", text_col)

	_fps_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(pill_glass, Color.TRANSPARENT, 999, 0, 6))
	_fps_label.add_theme_color_override("font_color", muted_col)

	_controls_cluster_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(pill_glass, Color.TRANSPARENT, 999, 0, 8, Vector2(0, 3)))
	ThemeManager.style_button(_theme_btn, pill_bg, Color.TRANSPARENT, text_col, 999, 0, 0)
	ThemeManager.style_button(_mute_btn, pill_bg, Color.TRANSPARENT, text_col, 999, 0, 0)
	ThemeManager.style_button(_hub_btn, Color(coral.r, coral.g, coral.b, 0.22), Color.TRANSPARENT, text_col, 999, 0, 0)
	_theme_btn.text = str(tt["name"]).split(" ")[0]

	_claim_banner_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(elevated.r, elevated.g, elevated.b, 0.94), Color(trim.r, trim.g, trim.b, 0.65), 999, 1, 12, Vector2(0, 4)))
	_pile_dot_label.add_theme_color_override("font_color", muted_col)
	_pile_count_label.add_theme_color_override("font_color", text_col)
	_event_label.add_theme_color_override("font_color", text_col)

	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	var dark_pill := Color(0.055, 0.067, 0.102, 1.0)
	_rank_picker_anchor.color = Color(0.0, 0.0, 0.0, 0.62)
	_match_over_overlay.color = Color(0.0, 0.0, 0.0, 0.66)
	_reveal_strip_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(solid_modal, Color(trim.r, trim.g, trim.b, 0.45), 22, 1, 22, Vector2(0, 8)))
	_reveal_outcome_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(dark_pill, Color.TRANSPARENT, 999, 0, 4))
	_reveal_outcome_label.add_theme_color_override("font_color", Color(0.973, 0.980, 0.988, 1.0)) # #F8FAFC
	_rank_picker_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(solid_modal, Color(trim.r, trim.g, trim.b, 0.35), 22, 1, 22, Vector2(0, 8)))
	_rank_title_label.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_rank_cancel_btn, pill_bg, Color.TRANSPARENT, text_col, 999, 0, 0)
	for rb in _rank_picker_buttons:
		ThemeManager.style_button(rb, elevated, Color.TRANSPARENT, text_col, 999, 0, 4)

	_hand_count_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(pill_glass, Color.TRANSPARENT, 999, 0, 4))
	_hand_count_label.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_sort_btn, pill_glass, Color.TRANSPARENT, text_col, 999, 0, 4)
	ThemeManager.style_button(_clear_sel_btn, Color(coral.r, coral.g, coral.b, 0.24), Color.TRANSPARENT, text_col, 999, 0, 4)

	ThemeManager.style_button(_call_bluff_btn, coral, Color.TRANSPARENT, on_coral, 999, 0, 12)
	ThemeManager.style_button(_play_btn, accent, Color.TRANSPARENT, on_accent, 999, 0, 16)
	ThemeManager.style_button(_pass_btn, elevated, Color.TRANSPARENT, text_col, 999, 0, 10)

	_modal_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(solid_modal, Color.TRANSPARENT, 26, 0, 26, Vector2(0, 10)))
	_winner_label.add_theme_color_override("font_color", text_col)
	_stats_label.add_theme_color_override("font_color", muted_col)
	ThemeManager.style_button(_rematch_btn, accent, Color.TRANSPARENT, on_accent, 999, 0, 12)
	ThemeManager.style_button(_back_to_hub_btn, elevated, Color.TRANSPARENT, text_col, 999, 0, 8)

	for view in _hand_views.values():
		(view as CardView).apply_theme_colors()
	for pv in _pile_card_nodes:
		pv.apply_theme_colors()
	for rc in _reveal_cards_hbox.get_children():
		if rc is CardView:
			(rc as CardView).apply_theme_colors()
	_refresh_opponent_badges()


func _on_state_changed() -> void:
	var pub := _controller.get_public_state()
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

	_refresh_all_ui()


func _on_play_announced(player_id: int, count: int, _declared_rank: int) -> void:
	_sfx.play_sfx("play", 10 if player_id == _controller.local_player_id else 0)
	_spawn_flying_cards(player_id, mini(count, 3))


func _on_player_passed(_player_id: int) -> void:
	_sfx.play_sfx("pass")


func _on_pile_cleared() -> void:
	_clear_selection()
	_last_pile_visual_count = -1
	_sfx.play_sfx("pass")


func _on_bluff_resolved(res: Dictionary) -> void:
	_clear_selection()
	_sfx.play_sfx("bluff", 16)
	_show_reveal_strip(res)


func _on_match_won(winner_id: int, stats: Dictionary) -> void:
	_clear_selection()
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
	var mode_tag := "LAN" if _controller.is_lan_mode else "Solo"
	var deck_str := "1 Deck" if _match_deck_count == 1 else "%d Decks" % _match_deck_count
	_match_info_label.text = "Bluff  •  %s  •  %s  •  %s" % [
		_short_preset_label(_match_rule_preset),
		deck_str,
		mode_tag,
	]

	_refresh_opponent_badges()
	_refresh_center_table(pub)
	_refresh_hand_tray()
	_refresh_action_buttons(pub)

	if not _controller.is_bluff_reveal_active():
		_reveal_modal_container.visible = false
		_center_focal_vbox.visible = true


func _short_preset_label(preset: int) -> String:
	match preset:
		BluffConfig.RulePreset.SEQUENTIAL_A_TO_K:
			return "Sequential"
		BluffConfig.RulePreset.CUSTOM:
			return "Custom"
		_:
			return "Free-Rank"


func _refresh_opponent_badges() -> void:
	var tt := ThemeManager.get_table_theme()
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var pill_bg: Color = tt["bg_pill"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var coral: Color = tt["coral"]
	var on_coral: Color = tt.get("text_on_coral", ThemeManager.contrast_ink(coral))
	var text_col: Color = tt["text_primary"]
	var muted_col: Color = tt["text_muted"]

	var pub := _controller.get_public_state()
	var current_pid := int(pub.get("current_player_id", -1))
	var hand_counts: Dictionary = pub.get("hand_counts", {})

	for pid_var in _opponent_badges.keys():
		var pid := int(pid_var)
		var entry: Dictionary = _opponent_badges[pid_var]
		var pill: PanelContainer = entry["pill"]
		var name_lbl: Label = entry["name_lbl"]
		var count_pill: PanelContainer = entry["count_pill"]
		var count_lbl: Label = entry["count_lbl"]
		var action_chip: PanelContainer = entry["action_chip"]
		var chip_lbl: Label = entry["chip_lbl"]

		var cards_left := int(hand_counts.get(pid, hand_counts.get(str(pid), 0)))
		var status := _controller.get_player_status(pid)
		var is_turn := (pid == current_pid and not bool(pub.get("is_finished", false)))

		name_lbl.text = _controller.get_player_name(pid)
		name_lbl.add_theme_color_override("font_color", text_col)
		count_lbl.text = str(cards_left)

		if is_turn:
			var active_fill := elevated.lerp(accent, 0.16)
			pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(active_fill, accent, 999, 2, 14, Vector2(0, 4)))
			count_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(accent, Color.TRANSPARENT, 999, 0, 0))
			count_lbl.add_theme_color_override("font_color", on_accent)
		else:
			var idle_fill := Color(surface.r, surface.g, surface.b, 0.88)
			pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(idle_fill, Color.TRANSPARENT, 999, 0, 10, Vector2(0, 3)))
			count_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(pill_bg, Color.TRANSPARENT, 999, 0, 0))
			count_lbl.add_theme_color_override("font_color", text_col)

		var show_chip := not status.is_empty() and status != "Ready" and status != "Waiting"
		action_chip.visible = show_chip
		if show_chip:
			var is_bluff := status.begins_with("BLUFF") or status.begins_with("Caught") or status.begins_with("False")
			var chip_col := Color(coral.r, coral.g, coral.b, 0.96) if is_bluff else Color(elevated.r, elevated.g, elevated.b, 0.94)
			action_chip.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(chip_col, Color.TRANSPARENT, 999, 0, 6))
			chip_lbl.add_theme_color_override("font_color", on_coral if is_bluff else text_col)
			chip_lbl.text = status
			if str(entry.get("last_chip_text", "")) != status:
				entry["last_chip_text"] = status
				_pop_control(action_chip)
		else:
			entry["last_chip_text"] = ""


func _refresh_center_table(pub: Dictionary) -> void:
	var tt := ThemeManager.get_table_theme()
	var accent: Color = tt["accent"]
	var coral: Color = tt["coral"]
	var text_col: Color = tt["text_primary"]
	var muted_col: Color = tt["text_muted"]

	var pile_count := int(pub.get("center_pile_count", 0))
	var declared_rank := int(pub.get("current_declared_rank", 0))
	var seq_next := int(pub.get("sequential_next_rank", 1))
	var pending_win := int(pub.get("pending_winner_id", -1))

	if _controller.config != null and _controller.config.uses_sequential_ranks():
		_declared_rank_label.text = "DECLARED: %s" % CardData.rank_name(declared_rank if declared_rank > 0 else seq_next)
		_declared_rank_label.add_theme_color_override("font_color", accent)
	elif declared_rank > 0:
		_declared_rank_label.text = "DECLARED: %s" % CardData.rank_name(declared_rank)
		_declared_rank_label.add_theme_color_override("font_color", accent)
	else:
		_declared_rank_label.text = "FREE LEAD"
		_declared_rank_label.add_theme_color_override("font_color", text_col)

	_pile_count_label.text = "PILE: %d" % pile_count
	_event_label.text = _controller.last_event_text
	var is_light := bool(tt.get("is_light", false))
	var caption_col := Color(0.082, 0.094, 0.180, 1.0) if is_light else Color(0.886, 0.910, 0.941, 1.0)
	if pending_win != -1 and _controller.can_player_call_bluff(_controller.local_player_id):
		_event_label.add_theme_color_override("font_color", coral)
	else:
		_event_label.add_theme_color_override("font_color", caption_col)

	_sync_center_pile_stack(pile_count)


func _sync_center_pile_stack(pile_count: int) -> void:
	var visual_n := 0 if pile_count <= 0 else clampi(mini(pile_count, 10), 1, 10)
	if visual_n == _last_pile_visual_count:
		return
	_last_pile_visual_count = visual_n

	for child in _pile_stack_ctrl.get_children():
		child.queue_free()
	_pile_card_nodes.clear()

	if visual_n == 0:
		var tt := ThemeManager.get_table_theme()
		var empty_slot := PanelContainer.new()
		empty_slot.set_anchors_preset(Control.PRESET_CENTER)
		empty_slot.custom_minimum_size = Vector2(70, 96)
		empty_slot.offset_left = -35
		empty_slot.offset_top = -48
		empty_slot.offset_right = 35
		empty_slot.offset_bottom = 48
		empty_slot.add_theme_stylebox_override(
			"panel",
			ThemeManager.make_stylebox(Color(tt["bg_pill"].r, tt["bg_pill"].g, tt["bg_pill"].b, 0.28), Color(tt["trim_color"].r, tt["trim_color"].g, tt["trim_color"].b, 0.40), 12, 1, 0)
		)
		_pile_stack_ctrl.add_child(empty_slot)
		return

	var base_center := _pile_stack_ctrl.custom_minimum_size * 0.5
	for i in range(visual_n):
		var c := CardViewScene.new()
		c.interactive = false
		c.set_custom_card_size(Vector2(70.0, 96.0), 12)
		c.set_face_down(true)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9001 + i * 173 + pile_count * 7
		var angle := rng.randf_range(-12.0, 12.0)
		var jitter := Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-2.0, 2.0) - float(i) * 0.5)
		c.position = base_center - (c.card_size * 0.5) + jitter
		c.pivot_offset = c.card_size * 0.5
		c.rotation_degrees = angle
		_pile_stack_ctrl.add_child(c)
		_pile_card_nodes.append(c)


func _spawn_flying_cards(from_pid: int, visual_count: int) -> void:
	if not is_inside_tree() or visual_count <= 0:
		return
	var start_pos := _get_seat_origin_global(from_pid)
	var dest_pos := _pile_stack_ctrl.get_global_rect().get_center() - Vector2(35.0, 48.0)

	for i in range(visual_count):
		var proxy := CardViewScene.new()
		proxy.interactive = false
		proxy.set_custom_card_size(Vector2(70.0, 96.0), 12)
		proxy.set_face_down(true)
		proxy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		proxy.global_position = start_pos + Vector2(float(i - 1) * 9.0, 0.0)
		proxy.pivot_offset = proxy.card_size * 0.5
		proxy.rotation_degrees = randf_range(-10.0, 10.0)
		proxy.modulate = Color(1, 1, 1, 0.96)
		_fx_layer.add_child(proxy)

		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if i > 0:
			tw.tween_interval(float(i) * 0.04)
		tw.tween_property(proxy, "global_position", dest_pos + Vector2(randf_range(-6.0, 6.0), randf_range(-5.0, 5.0)), 0.25)
		tw.tween_property(proxy, "rotation_degrees", randf_range(-15.0, 15.0), 0.25)
		tw.chain().tween_callback(proxy.queue_free)


func _get_seat_origin_global(pid: int) -> Vector2:
	if pid == _controller.local_player_id:
		var hr := _hand_scroll.get_global_rect()
		return Vector2(hr.get_center().x - 31.0, hr.position.y + 8.0)
	if _opponent_badges.has(pid):
		var pill: Control = _opponent_badges[pid]["pill"]
		return pill.get_global_rect().get_center() - Vector2(31.0, 44.0)
	return Vector2(size.x * 0.5 - 31.0, 64.0)


func _refresh_hand_tray() -> void:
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
	for c in hand:
		valid_ids[int(c["instance_id"])] = true
	var pruned: Array[int] = []
	for sid in _selected_ids:
		if valid_ids.has(sid):
			pruned.append(sid)
	_selected_ids = pruned

	for child in _hand_hbox.get_children():
		child.queue_free()
	_hand_views.clear()

	var n := hand.size()
	_recompute_hand_overlap(n)

	var use_fan := n >= 3 and n <= 16
	for i in range(n):
		var c_dict := hand[i]
		var card_view := CardViewScene.new()
		var iid := int(c_dict["instance_id"])
		card_view.setup_from_dict(c_dict, true, false)
		if use_fan:
			var t := float(i) / float(maxi(1, n - 1))
			card_view.set_fan_angle(lerpf(-4.0, 4.0, t))
		else:
			card_view.set_fan_angle(0.0)
		card_view.set_selected(_selected_ids.has(iid), false)
		card_view.card_pressed.connect(_on_card_tapped)
		_hand_hbox.add_child(card_view)
		_hand_views[iid] = card_view

	var card_word := "card" if n == 1 else "cards"
	_hand_count_label.text = "%d %s" % [n, card_word]
	_clear_sel_btn.visible = not _selected_ids.is_empty()
	call_deferred("_recompute_hand_overlap")


func _recompute_hand_overlap(override_n: int = -1) -> void:
	if _controller == null or _hand_scroll == null or _hand_hbox == null:
		return
	var n := override_n if override_n >= 0 else _hand_views.size()
	if n <= 0:
		n = _controller.get_human_hand().size()
	var tray_w := _hand_scroll.size.x
	if tray_w < 100.0:
		tray_w = 720.0
	var overlap := -12
	if n > 1:
		var fit_sep := floori((tray_w - 18.0 - 68.0 * float(n)) / float(n - 1))
		if n <= 15:
			overlap = clampi(fit_sep, -26, -8)
		else:
			overlap = clampi(fit_sep, -34, -22)
	_hand_hbox.add_theme_constant_override("separation", overlap)
	if n <= 15:
		_hand_scroll.scroll_horizontal = 0


func _refresh_action_buttons(pub: Dictionary) -> void:
	var is_my_turn := _controller.is_human_turn()
	var max_cards := _controller.config.max_cards_per_turn if _controller.config != null else 4
	var sel_count := _selected_ids.size()
	var can_play := is_my_turn and sel_count > 0 and sel_count <= max_cards and int(pub.get("pending_winner_id", -1)) == -1

	_play_btn.disabled = not can_play
	if _controller.is_free_rank_lead():
		_play_btn.text = "PLAY (%d)" % sel_count if sel_count > 0 else "PLAY"
	else:
		var target_rank := int(pub.get("current_declared_rank", 0))
		if target_rank == 0 and _controller.config != null and _controller.config.uses_sequential_ranks():
			target_rank = int(pub.get("sequential_next_rank", 1))
		var rname := CardData.rank_name(target_rank) if target_rank > 0 else "?"
		_play_btn.text = "PLAY %d× %s" % [sel_count, rname] if sel_count > 0 else "PLAY %s" % rname

	_pass_btn.disabled = not _controller.can_player_pass(_controller.local_player_id)
	var can_call := _controller.can_player_call_bluff(_controller.local_player_id)
	_call_bluff_btn.disabled = not can_call
	_update_bluff_pulse(can_call)
	_clear_sel_btn.visible = not _selected_ids.is_empty()


func _update_bluff_pulse(active: bool) -> void:
	if _bluff_pulse_tween != null and _bluff_pulse_tween.is_valid():
		_bluff_pulse_tween.kill()
		_bluff_pulse_tween = null
	_call_bluff_btn.pivot_offset = _call_bluff_btn.size * 0.5
	_call_bluff_btn.scale = Vector2.ONE
	if active and is_inside_tree():
		_bluff_pulse_tween = create_tween().set_loops()
		_bluff_pulse_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_bluff_pulse_tween.tween_property(_call_bluff_btn, "scale", Vector2(1.045, 1.045), 0.55)
		_bluff_pulse_tween.tween_property(_call_bluff_btn, "scale", Vector2.ONE, 0.55)


func _on_card_tapped(instance_id: int) -> void:
	if _controller.is_bluff_reveal_active() or _rank_picker_anchor.visible:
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
			_event_label.text = "Select up to %d cards per turn." % max_cards
			_sfx.play_sfx("pass")
			return
		_selected_ids.append(instance_id)

	_sfx.play_sfx("select", 10)
	if _hand_views.has(instance_id):
		(_hand_views[instance_id] as CardView).set_selected(_selected_ids.has(instance_id), true)
	_refresh_action_buttons(pub)


func _on_play_pressed() -> void:
	if _selected_ids.is_empty() or not _controller.is_human_turn():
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
	_rank_picker_anchor.visible = true
	_rank_picker_panel.modulate = Color(1, 1, 1, 0)
	_rank_picker_panel.pivot_offset = _rank_picker_panel.size * 0.5
	_rank_picker_panel.scale = Vector2(0.94, 0.94)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_rank_picker_panel, "modulate:a", 1.0, 0.14)
	tw.tween_property(_rank_picker_panel, "scale", Vector2.ONE, 0.16)
	_sfx.play_sfx("select", 8)


func _collapse_rank_picker() -> void:
	if _rank_picker_anchor != null:
		_rank_picker_anchor.visible = false


func _on_rank_picker_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _rank_picker_panel.get_global_rect().has_point(event.global_position):
			_collapse_rank_picker()


func _on_rank_chosen(rank: int) -> void:
	_collapse_rank_picker()
	_submit_human_play(rank)


func _submit_human_play(declared_rank: int) -> void:
	var ids_copy: Array[int] = _selected_ids.duplicate()
	var res := _controller.request_play(_controller.local_player_id, ids_copy, declared_rank)
	if not res.get("ok", false):
		_event_label.text = str(res.get("error", "Illegal play"))
		_sfx.play_sfx("pass")
		return
	_clear_selection()
	_refresh_action_buttons(_controller.get_public_state())


func _on_pass_pressed() -> void:
	_clear_selection()
	var res := _controller.request_pass(_controller.local_player_id)
	if not res.get("ok", false):
		_event_label.text = str(res.get("error", "Cannot pass"))


func _on_call_bluff_pressed() -> void:
	_clear_selection()
	var res := _controller.request_call_bluff(_controller.local_player_id)
	if not res.get("ok", false):
		_event_label.text = str(res.get("error", "Cannot call bluff"))


func _show_reveal_strip(res: Dictionary) -> void:
	for child in _reveal_cards_hbox.get_children():
		child.queue_free()

	var cards: Array = res.get("revealed_cards", [])
	var declared := int(res.get("declared_rank", 1))
	var was_bluff := bool(res.get("was_bluff", false))
	var outcome := _controller.format_bluff_outcome(res)
	var tt := ThemeManager.get_table_theme()

	_reveal_banner_label.text = "CAUGHT LYING!" if was_bluff else "TRUTHFUL PLAY!"
	_reveal_banner_label.add_theme_color_override("font_color", tt["coral"] if was_bluff else tt["accent"])
	_reveal_outcome_label.text = str(outcome["event_text"])
	_center_focal_vbox.visible = false

	for i in range(cards.size()):
		var c: Dictionary = cards[i]
		var card_view := CardViewScene.new()
		card_view.setup_from_dict(c, false, true)
		card_view.set_compact_mode(true)
		card_view.set_lie_highlight(int(c.get("rank", -1)) != declared)
		var fan_offset := lerpf(-4.0, 4.0, float(i) / float(maxi(1, cards.size() - 1))) if cards.size() > 1 else 0.0
		card_view.set_fan_angle(fan_offset)
		_reveal_cards_hbox.add_child(card_view)
		card_view.play_flip_reveal(float(i) * 0.05)

	_reveal_modal_container.visible = true
	_pop_control(_reveal_strip_panel)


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

	_match_over_overlay.visible = true
	_pop_control(_modal_panel)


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
	_refresh_hand_tray()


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


func _on_back_to_hub() -> void:
	_sfx.play_sfx("pass", 8)
	if NetworkManager.session_mode != NetworkManager.SessionMode.OFFLINE_BOTS:
		NetworkManager.leave_room()
	get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")
