extends Control
## Unified dual-orientation Pocket Play launcher (412x915 Portrait / 960x440 Landscape).
## Features clean borderless atmospheric backdrop, global double-back exit guard,
## visible multi-game switcher strip, shrink-to-content Setup card, and full-height Appearance sheet.

const CardViewScene := preload("res://games/bluff/ui/CardView.gd")
const SuitIconScene := preload("res://hub/ui/SuitIcon.gd")
const UiIconScene := preload("res://hub/ui/UiIcon.gd")
const ToastBannerScene := preload("res://hub/ui/ToastBanner.gd")

const RULE_OPTIONS := [
	{"id": BluffConfig.RulePreset.INDIAN_FREE_RANK, "label": "Free-Rank", "hint": "Free lead on clear · Anyone calls"},
	{"id": BluffConfig.RulePreset.SEQUENTIAL_A_TO_K, "label": "Sequential", "hint": "Cycles A–K · Strict order"},
	{"id": BluffConfig.RulePreset.CUSTOM, "label": "Custom", "hint": "Tap to customize rules"},
]

const UPCOMING_TILES := [
	{"id": "drift_rush", "title": "Drift Rush"},
	{"id": "arena_fps", "title": "Arena FPS"},
]

const CARD_STYLE_CAPTIONS := {
	"classic_ivory": "Bright timeless paper",
	"obsidian_matte": "Soft dark matte",
	"high_contrast_neo": "High-visibility neon suits",
}

const CARD_STYLE_FIXED_H_PORTRAIT := 58.0
const CARD_STYLE_FIXED_H_LANDSCAPE := 54.0

@onready var _background: ColorRect = $Background
@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _main_vbox: VBoxContainer = $SafeMargin/MainVBox
@onready var _top_bar_hbox: HBoxContainer = $SafeMargin/MainVBox/TopBarHBox
@onready var _brand_hbox: HBoxContainer = $SafeMargin/MainVBox/TopBarHBox/BrandHBox
@onready var _brand_dot: PanelContainer = $SafeMargin/MainVBox/TopBarHBox/BrandHBox/BrandDot
@onready var _brand_glyph: Label = $SafeMargin/MainVBox/TopBarHBox/BrandHBox/BrandDot/BrandGlyph
@onready var _app_title_label: Label = $SafeMargin/MainVBox/TopBarHBox/BrandHBox/AppTitleLabel
@onready var _game_switcher_hbox: HBoxContainer = $SafeMargin/MainVBox/TopBarHBox/GameSwitcherHBox
@onready var _fps_pill: PanelContainer = $SafeMargin/MainVBox/TopBarHBox/TopActionsHBox/FpsPill
@onready var _fps_label: Label = $SafeMargin/MainVBox/TopBarHBox/TopActionsHBox/FpsPill/FpsMargin/FpsLabel
@onready var _sound_btn: Button = $SafeMargin/MainVBox/TopBarHBox/TopActionsHBox/SoundButton
@onready var _customize_btn: Button = $SafeMargin/MainVBox/TopBarHBox/TopActionsHBox/CustomizeButton

@onready var _content_hbox: BoxContainer = $SafeMargin/MainVBox/ContentHBox
@onready var _hero_card: PanelContainer = $SafeMargin/MainVBox/ContentHBox/HeroCard
@onready var _hero_bg_clip: Panel = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroBgClip
@onready var _hero_gradient: TextureRect = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroBgClip/HeroGradient
@onready var _hero_vbox: VBoxContainer = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox
@onready var _selected_game_title: Label = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/SelectedGameTitle
@onready var _selected_game_desc: Label = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/SelectedGameDesc
@onready var _hero_fan_host: Control = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/HeroFanHost
@onready var _hero_summary_pill: PanelContainer = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/HeroSummaryPill
@onready var _hero_summary_label: Label = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/HeroSummaryPill/HeroSummaryMargin/HeroSummaryLabel

@onready var _setup_card: PanelContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard
@onready var _rules_header_box: BoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesHeaderHBox
@onready var _rules_title: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesHeaderHBox/RulesTitle
@onready var _rule_summary_label: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesHeaderHBox/RuleSummaryLabel
@onready var _rules_pill_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesPillRow
@onready var _decks_title: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/DecksRow/DecksTitle
@onready var _decks_pill_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/DecksRow/DecksPillRow
@onready var _players_title: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/PlayersRow/PlayersTitle
@onready var _players_pill_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/PlayersRow/PlayersPillRow
@onready var _setup_flex_spacer: Control = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/SetupFlexSpacer
@onready var _action_divider: ColorRect = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/ActionDivider
@onready var _bottom_action_bar: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/BottomActionBarHBox

@onready var _lan_btn: Button = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/BottomActionBarHBox/LanButton
@onready var _online_btn: Button = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/BottomActionBarHBox/OnlineButton
@onready var _bots_btn: Button = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/BottomActionBarHBox/BotsButton

@onready var _floating_toast_pill: ToastBannerScene = $FloatingToastPill

@onready var _custom_overlay: ColorRect = $CustomRulesOverlay
@onready var _custom_modal_panel: PanelContainer = $CustomRulesOverlay/Center/CustomModalPanel
@onready var _custom_title: Label = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/CustomHeader/CustomTitle
@onready var _custom_apply_btn: Button = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/CustomHeader/CustomApplyButton
@onready var _caller_anyone_btn: Button = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/CallerRow/CallerAnyoneBtn
@onready var _caller_next_btn: Button = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/CallerRow/CallerNextBtn
@onready var _pass_allow_btn: Button = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/PassRow/PassAllowBtn
@onready var _pass_block_btn: Button = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/PassRow/PassBlockBtn
@onready var _seq_free_btn: Button = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/SeqRow/SeqFreeBtn
@onready var _seq_strict_btn: Button = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/SeqRow/SeqStrictBtn
@onready var _max_btns_hbox: HBoxContainer = $CustomRulesOverlay/Center/CustomModalPanel/CustomModalMargin/CustomVBox/MaxRow/MaxBtnsHBox

@onready var _customize_overlay: ColorRect = $CustomizeOverlay
@onready var _customize_center: CenterContainer = $CustomizeOverlay/Center
@onready var _modal_panel: PanelContainer = $CustomizeOverlay/Center/ModalPanel
@onready var _modal_margin: MarginContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin
@onready var _modal_vbox: VBoxContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox
@onready var _modal_title: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ModalHeader/ModalTitle
@onready var _modal_close_btn: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ModalHeader/CloseButton
@onready var _table_section_label: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/TableSectionLabel
@onready var _table_swatches_hbox: HBoxContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/TableSwatchesHBox
@onready var _card_section_label: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/CardSectionLabel
@onready var _card_previews_hbox: BoxContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/CardPreviewsHBox
@onready var _prefs_row_hbox: BoxContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/PrefsRowHBox
@onready var _modal_sound_toggle: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/PrefsRowHBox/ModalSoundToggle
@onready var _modal_reduced_motion_toggle: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/PrefsRowHBox/ModalReducedMotionToggle
@onready var _modal_fps_toggle: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/PrefsRowHBox/ModalFpsToggle
@onready var _modal_haptics_toggle: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/PrefsRowHBox/ModalHapticsToggle

var _selected_game_id: String = "bluff"
var _selected_rule_preset: int = BluffConfig.RulePreset.INDIAN_FREE_RANK
var _selected_deck_count: int = 1
var _selected_player_count: int = 4

var _custom_caller_mode: int = BluffConfig.BluffCallerMode.ANYONE
var _custom_allow_pass: bool = true
var _custom_max_cards: int = 4
var _custom_sequential: bool = false

var _rule_buttons: Dictionary = {}
var _deck_buttons: Dictionary = {}
var _player_buttons: Dictionary = {}
var _max_card_buttons: Dictionary = {}
var _custom_toggle_btns: Dictionary = {}
var _game_tab_refs: Dictionary = {}
var _swatch_buttons: Dictionary = {}
var _card_preview_buttons: Dictionary = {}
var _button_badges: Dictionary = {}
var _hero_cards: Array[CardView] = []
var _hero_card_specs: Array[Dictionary] = []
var _fan_glow_violet: TextureRect = null
var _fan_glow_cyan: TextureRect = null
var _bob_time: float = 0.0
var _brand_suit_icon: SuitIconScene = null
var _sfx: BluffSfx = null

# Phase M3 dynamic mobile containers
var _p_switcher_row: CenterContainer = null
var _p_action_cluster: VBoxContainer = null
var _p_action_row1: HBoxContainer = null
var _p_action_row2: HBoxContainer = null
var _sheet_scroll: ScrollContainer = null
var _sheet_theme_scroll: ScrollContainer = null
var _sheet_prefs_label: Label = null
var _sheet_prefs_box: BoxContainer = null
var _sheet_dev_divider: ColorRect = null
var _sheet_dev_label: Label = null
var _sheet_handle: ColorRect = null
var _sheet_handle_row: CenterContainer = null
var _sheet_tweener: Tween = null
var _is_portrait: bool = false
var _back_exit_deadline_ms: int = 0


func _ready() -> void:
	_sfx = BluffSfx.new()
	add_child(_sfx)
	_sfx.set_muted(ThemeManager.sound_muted)

	_brand_glyph.visible = false
	var brand_center := CenterContainer.new()
	brand_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	brand_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brand_dot.add_child(brand_center)
	_brand_suit_icon = SuitIconScene.new()
	_brand_suit_icon.configure(0, ThemeManager.get_table_theme()["accent"], Vector2(18, 18))
	brand_center.add_child(_brand_suit_icon)

	_decorate_action_button(_sound_btn, "sound_on", "Sound", 14, false)
	_decorate_action_button(_customize_btn, "palette", "Themes", 14, false)
	_decorate_action_button(_lan_btn, "lan", "LAN Room", 14, false)
	_decorate_action_button(_online_btn, "globe", "Online Room", 14, false)
	_decorate_action_button(_bots_btn, "play", "Play Solo", 15, true)

	_build_mobile_containers()
	_apply_fonts()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_refresh_safe_area)
	ViewportManager.layout_mode_changed.connect(_on_layout_mode_changed)
	if _floating_toast_pill != null:
		_floating_toast_pill.set_compact(true)

	_populate_game_switcher()
	_populate_setup_pills()
	_build_hero_card_fan()
	_build_custom_modal_controls()
	_build_customize_options()
	_wire_signals()

	ThemeManager.theme_changed.connect(_on_theme_changed)
	ThemeManager.sound_setting_changed.connect(_on_sound_setting_changed)
	ThemeManager.fps_setting_changed.connect(_on_fps_setting_changed)
	Motion.reduced_motion_changed.connect(_on_reduced_motion_changed)
	Motion.haptics_enabled_changed.connect(_on_haptics_setting_changed)

	_on_layout_mode_changed(ViewportManager.is_portrait, ViewportManager.logical_size)
	_apply_theme(false)
	_sync_fps_visibility()
	_sync_sound_buttons()
	_refresh_selected_game()
	_refresh_setup_pills()

	var pending := NetworkManager.consume_pending_toast()
	if not pending.is_empty():
		_show_toast(pending, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_action()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_handle_back_action()


func _handle_back_action() -> void:
	if _customize_overlay != null and _customize_overlay.visible:
		_close_customize()
		return
	if _custom_overlay != null and _custom_overlay.visible:
		_close_custom_modal()
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms <= _back_exit_deadline_ms:
		get_tree().quit()
		return
	_back_exit_deadline_ms = now_ms + 2000
	_show_toast("Press back again to exit", false)


func _build_mobile_containers() -> void:
	# Portrait Game Switcher Strip directly beneath TopBarHBox (36px tall)
	_p_switcher_row = CenterContainer.new()
	_p_switcher_row.name = "PortraitSwitcherRow"
	_p_switcher_row.custom_minimum_size = Vector2(0, 36)
	_p_switcher_row.visible = false
	_main_vbox.add_child(_p_switcher_row)
	_main_vbox.move_child(_p_switcher_row, _top_bar_hbox.get_index() + 1)

	# Portrait thumb-first action cluster anchored at bottom of MainVBox
	_p_action_cluster = VBoxContainer.new()
	_p_action_cluster.name = "PortraitActionCluster"
	_p_action_cluster.visible = false
	_p_action_cluster.add_theme_constant_override("separation", 10)
	_main_vbox.add_child(_p_action_cluster)

	_p_action_row1 = HBoxContainer.new()
	_p_action_row1.custom_minimum_size = Vector2(0, 50)
	_p_action_cluster.add_child(_p_action_row1)

	_p_action_row2 = HBoxContainer.new()
	_p_action_row2.custom_minimum_size = Vector2(0, 46)
	_p_action_row2.add_theme_constant_override("separation", 10)
	_p_action_cluster.add_child(_p_action_row2)


func _reparent_safe(node: Control, new_parent: Node, idx: int = -1) -> void:
	if node == null or new_parent == null:
		return
	if node.get_parent() != new_parent:
		node.reparent(new_parent, false)
	if idx >= 0 and idx < new_parent.get_child_count():
		new_parent.move_child(node, idx)


func _on_layout_mode_changed(is_port: bool, vp_sz: Vector2) -> void:
	_is_portrait = is_port
	_content_hbox.vertical = is_port
	_content_hbox.add_theme_constant_override("separation", 12 if is_port else 14)
	_main_vbox.add_theme_constant_override("separation", 10 if is_port else 10)

	# Top bar & visible game switcher strip in BOTH orientations
	_p_switcher_row.visible = is_port
	if is_port:
		_reparent_safe(_game_switcher_hbox, _p_switcher_row)
		_brand_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_game_switcher_hbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	else:
		_reparent_safe(_game_switcher_hbox, _top_bar_hbox, 1)
		_brand_hbox.size_flags_horizontal = Control.SIZE_FILL
		_game_switcher_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_app_title_label.add_theme_font_size_override("font_size", 18 if is_port else 20)
	_brand_dot.custom_minimum_size = Vector2(32, 32) if is_port else Vector2(34, 34)
	var ultra_narrow := is_port and vp_sz.x < 375.0
	_sound_btn.custom_minimum_size = Vector2(40, 40) if is_port else Vector2(92, 38)
	_customize_btn.custom_minimum_size = Vector2(40 if ultra_narrow else 94, 40) if is_port else Vector2(98, 38)
	_set_badge_label_visible(_sound_btn, not is_port)
	_set_badge_label_visible(_customize_btn, not ultra_narrow)
	_sync_switcher_buttons(is_port, vp_sz)
	_fps_pill.visible = ThemeManager.fps_overlay_enabled and (not is_port)

	# Showcase & Setup cards: uniform 16px radius, 14px padding; shrink-to-content Setup in Portrait
	if is_port:
		_hero_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_hero_card.size_flags_stretch_ratio = 1.0
		_hero_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		_selected_game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_selected_game_title.add_theme_font_size_override("font_size", 24)
		_selected_game_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_selected_game_desc.custom_minimum_size = Vector2(minf(300.0, vp_sz.x - 64.0), 0.0)
		_hero_fan_host.custom_minimum_size = Vector2(220.0, 134.0)
		_hero_fan_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		_setup_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_setup_card.size_flags_stretch_ratio = 1.0
		_setup_flex_spacer.visible = false
		_action_divider.visible = false
		_bottom_action_bar.visible = false
		_p_action_cluster.visible = true

		_rules_header_box.vertical = vp_sz.x < 380.0
		_rule_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if (vp_sz.x < 380.0) else HORIZONTAL_ALIGNMENT_RIGHT
		_rule_summary_label.clip_text = false

		_reparent_safe(_bots_btn, _p_action_row1, 0)
		_reparent_safe(_lan_btn, _p_action_row2, 0)
		_reparent_safe(_online_btn, _p_action_row2, 1)

		_bots_btn.custom_minimum_size = Vector2(0, 50)
		_bots_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bots_btn.size_flags_stretch_ratio = 1.0
		_lan_btn.custom_minimum_size = Vector2(0, 46)
		_lan_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lan_btn.size_flags_stretch_ratio = 1.0
		_online_btn.custom_minimum_size = Vector2(0, 46)
		_online_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_online_btn.size_flags_stretch_ratio = 1.0
		_set_badge_font_size(_lan_btn, 13 if vp_sz.x < 380.0 else 14)
		_set_badge_font_size(_online_btn, 13 if vp_sz.x < 380.0 else 14)
	else:
		_hero_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_hero_card.size_flags_stretch_ratio = 0.42
		_hero_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		_selected_game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_selected_game_title.add_theme_font_size_override("font_size", 26)
		_selected_game_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_selected_game_desc.custom_minimum_size = Vector2.ZERO
		_hero_fan_host.custom_minimum_size = Vector2(220.0, 146.0)
		_hero_fan_host.size_flags_vertical = Control.SIZE_EXPAND_FILL

		_setup_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_setup_card.size_flags_stretch_ratio = 0.58
		_setup_flex_spacer.visible = true
		_action_divider.visible = true
		_bottom_action_bar.visible = true
		_p_action_cluster.visible = false

		_rules_header_box.vertical = false
		_rule_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rule_summary_label.clip_text = true

		_reparent_safe(_lan_btn, _bottom_action_bar, 0)
		_reparent_safe(_online_btn, _bottom_action_bar, 1)
		_reparent_safe(_bots_btn, _bottom_action_bar, 2)

		_lan_btn.custom_minimum_size = Vector2(0, 46)
		_lan_btn.size_flags_stretch_ratio = 0.30
		_online_btn.custom_minimum_size = Vector2(0, 46)
		_online_btn.size_flags_stretch_ratio = 0.30
		_bots_btn.custom_minimum_size = Vector2(0, 46)
		_bots_btn.size_flags_stretch_ratio = 0.40
		_set_badge_font_size(_lan_btn, 14)
		_set_badge_font_size(_online_btn, 14)

	# Option pill heights (42px Rules, 40px Decks & Players)
	for btn in _deck_buttons.values():
		(btn as Button).custom_minimum_size = Vector2(0, 40 if is_port else 42)
	for btn in _player_buttons.values():
		(btn as Button).custom_minimum_size = Vector2(0, 40 if is_port else 42)

	# Update 3-card fan proportions (76x106 Portrait / 84x118 Landscape)
	_apply_hero_fan_scale(is_port)

	# Custom Rules modal sizing
	if _custom_modal_panel != null:
		var cw := minf(388.0, maxf(308.0, vp_sz.x - 24.0)) if is_port else 540.0
		_custom_modal_panel.custom_minimum_size = Vector2(cw, 0.0)
	for row_name in ["CallerRow", "PassRow", "SeqRow", "MaxRow"]:
		var rbox := _custom_modal_panel.get_node_or_null("CustomModalMargin/CustomVBox/" + row_name) as BoxContainer
		if rbox != null:
			rbox.vertical = is_port and vp_sz.x < 400.0

	# Full-height Appearance bottom sheet (Portrait) vs centered modal (Landscape)
	_layout_appearance_sheet(is_port, vp_sz)

	# Toast clearance below top bar
	_refresh_safe_area()
	_apply_theme(false)
	call_deferred("_layout_hero_cards")


func _sync_switcher_buttons(is_port: bool, vp_sz: Vector2) -> void:
	for gid_var in _game_tab_refs.keys():
		var info: Dictionary = _game_tab_refs[gid_var]
		var btn: Button = info["button"]
		var badge: Dictionary = info["badge"]
		var playable: bool = bool(info["playable"])
		var title_str: String = str(info["title"])
		var lbl: Label = badge["label"]
		if is_port:
			var tight := vp_sz.x < 385.0
			btn.custom_minimum_size = Vector2(72 if playable else (98 if tight else 112), 34)
			lbl.text = title_str
			lbl.add_theme_font_size_override("font_size", 12 if not tight else 11)
		else:
			btn.custom_minimum_size = Vector2(92 if playable else 132, 36)
			lbl.text = title_str if playable else ("%s · Soon" % title_str)
			lbl.add_theme_font_size_override("font_size", 13 if playable else 12)


func _set_badge_label_visible(btn: Button, is_vis: bool) -> void:
	if _button_badges.has(btn):
		var entry: Dictionary = _button_badges[btn]
		(entry["label"] as Label).visible = is_vis


func _set_badge_font_size(btn: Button, sz: int) -> void:
	if _button_badges.has(btn):
		var entry: Dictionary = _button_badges[btn]
		(entry["label"] as Label).add_theme_font_size_override("font_size", sz)


func _layout_appearance_sheet(is_port: bool, vp_sz: Vector2) -> void:
	if _modal_panel == null or _customize_center == null:
		return
	var insets := ViewportManager.get_logical_safe_insets(get_viewport())
	var safe_t := int(insets["top"])
	var safe_b := int(insets["bottom"])

	if _sheet_tweener != null and _sheet_tweener.is_valid():
		_sheet_tweener.kill()
	_modal_panel.scale = Vector2.ONE
	_modal_panel.modulate = Color.WHITE
	if is_port:
		# Detach from CenterContainer layout positioning and anchor flush bottom full-width (~88% height)
		_customize_center.visible = false
		_reparent_safe(_modal_panel, _customize_overlay)
		var sheet_h := clampf(vp_sz.y * 0.88, 480.0, maxf(480.0, vp_sz.y - float(safe_t) - 18.0))
		_modal_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_modal_panel.offset_left = 0.0
		_modal_panel.offset_right = 0.0
		_modal_panel.offset_bottom = 0.0
		_modal_panel.offset_top = -sheet_h
		_modal_panel.custom_minimum_size = Vector2(vp_sz.x, sheet_h)
		_modal_margin.add_theme_constant_override("margin_left", 16)
		_modal_margin.add_theme_constant_override("margin_right", 16)
		_modal_margin.add_theme_constant_override("margin_top", 10)
		_modal_margin.add_theme_constant_override("margin_bottom", safe_b + 14)
		if _sheet_handle_row != null:
			_sheet_handle_row.visible = true
		_modal_title.add_theme_font_size_override("font_size", 18)
		_modal_close_btn.custom_minimum_size = Vector2(74, 36)
	else:
		_customize_center.visible = true
		_reparent_safe(_modal_panel, _customize_center)
		_modal_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		var mw := minf(780.0, maxf(540.0, vp_sz.x - 32.0))
		var mh := minf(396.0, maxf(300.0, vp_sz.y - 24.0))
		_modal_panel.custom_minimum_size = Vector2(mw, mh)
		_modal_margin.add_theme_constant_override("margin_left", 20)
		_modal_margin.add_theme_constant_override("margin_right", 20)
		_modal_margin.add_theme_constant_override("margin_top", 14)
		_modal_margin.add_theme_constant_override("margin_bottom", 14)
		if _sheet_handle_row != null:
			_sheet_handle_row.visible = false
		_modal_title.add_theme_font_size_override("font_size", 19)
		_modal_close_btn.custom_minimum_size = Vector2(82, 36)

	# All 5 theme preview cards stay uniform 132x118 inside horizontal scroll rail
	for tid in _swatch_buttons.keys():
		var sw_btn: Button = _swatch_buttons[tid]["button"]
		sw_btn.custom_minimum_size = Vector2(132.0, 118.0)
		sw_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	# Card Style rows: STRICT fixed height (58px Portrait / 54px Landscape)
	var style_h := CARD_STYLE_FIXED_H_PORTRAIT if is_port else CARD_STYLE_FIXED_H_LANDSCAPE
	if _card_previews_hbox != null:
		_card_previews_hbox.vertical = is_port
		for cid in _card_preview_buttons.keys():
			var cp_btn: Button = _card_preview_buttons[cid]["button"]
			cp_btn.custom_minimum_size = Vector2(0.0, style_h)
			cp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cp_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	if _sheet_prefs_box != null:
		_sheet_prefs_box.vertical = is_port
		for pb in [_modal_sound_toggle, _modal_haptics_toggle, _modal_reduced_motion_toggle]:
			if pb != null:
				pb.custom_minimum_size = Vector2(0.0, 46.0 if is_port else 42.0)


func _refresh_safe_area() -> void:
	var pad_l := 14 if _is_portrait else 16
	var pad_t := 12 if _is_portrait else 10
	var pad_r := 14 if _is_portrait else 16
	var pad_b := 14 if _is_portrait else 12
	ThemeManager.apply_safe_margins(_safe_margin, pad_l, pad_t, pad_r, pad_b)
	if _floating_toast_pill != null:
		var vp_sz := ViewportManager.logical_size
		var insets := ViewportManager.get_logical_safe_insets(get_viewport())
		var tw := minf(380.0 if _is_portrait else 420.0, maxf(240.0, vp_sz.x - 32.0))
		_floating_toast_pill.offset_left = -tw * 0.5
		_floating_toast_pill.offset_right = tw * 0.5
		var top_y := float(int(insets["top"])) + (58.0 if _is_portrait else 12.0)
		_floating_toast_pill.offset_top = top_y
		_floating_toast_pill.offset_bottom = top_y + 32.0


func _process(delta: float) -> void:
	if _fps_pill.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if not _hero_cards.is_empty() and _hero_cards.size() == _hero_card_specs.size():
		if Motion.reduced_motion:
			for i in range(_hero_cards.size()):
				var base_pos: Vector2 = _hero_card_specs[i].get("base_pos", _hero_cards[i].position)
				_hero_cards[i].position.y = base_pos.y
		else:
			_bob_time += delta
			for i in range(_hero_cards.size()):
				var base_pos: Vector2 = _hero_card_specs[i].get("base_pos", _hero_cards[i].position)
				var phase: float = float(_hero_card_specs[i].get("phase", 0.0))
				_hero_cards[i].position.y = base_pos.y + sin(_bob_time * 1.9 + phase) * 3.0


func _apply_fonts() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()
	if bold != null:
		_app_title_label.add_theme_font_override("font", bold)
		_selected_game_title.add_theme_font_override("font", bold)
		_modal_title.add_theme_font_override("font", bold)
		_custom_title.add_theme_font_override("font", bold)
		_bots_btn.add_theme_font_override("font", bold)
	if semi != null:
		_rules_title.add_theme_font_override("font", semi)
		_decks_title.add_theme_font_override("font", semi)
		_players_title.add_theme_font_override("font", semi)
		_table_section_label.add_theme_font_override("font", semi)
		_card_section_label.add_theme_font_override("font", semi)
		_hero_summary_label.add_theme_font_override("font", semi)
		_rule_summary_label.add_theme_font_override("font", semi)


func _wire_signals() -> void:
	for btn in [
		_sound_btn, _customize_btn, _bots_btn, _lan_btn, _online_btn,
		_modal_close_btn, _modal_sound_toggle, _modal_reduced_motion_toggle, _modal_haptics_toggle, _modal_fps_toggle,
		_custom_apply_btn, _caller_anyone_btn, _caller_next_btn,
		_pass_allow_btn, _pass_block_btn, _seq_free_btn, _seq_strict_btn,
	]:
		Motion.attach_button_feedback(btn)

	_sound_btn.pressed.connect(_on_toggle_sound)
	_modal_sound_toggle.pressed.connect(_on_toggle_sound)
	_modal_reduced_motion_toggle.pressed.connect(_on_toggle_reduced_motion)
	_modal_haptics_toggle.pressed.connect(_on_toggle_haptics)
	_modal_fps_toggle.pressed.connect(_on_toggle_fps)
	_customize_btn.pressed.connect(_open_customize)
	_modal_close_btn.pressed.connect(_close_customize)
	_customize_overlay.gui_input.connect(_on_overlay_gui_input)

	_custom_apply_btn.pressed.connect(_close_custom_modal)
	_custom_overlay.gui_input.connect(_on_custom_overlay_gui_input)
	_caller_anyone_btn.pressed.connect(func() -> void: _set_custom_caller(BluffConfig.BluffCallerMode.ANYONE))
	_caller_next_btn.pressed.connect(func() -> void: _set_custom_caller(BluffConfig.BluffCallerMode.NEXT_PLAYER_ONLY))
	_pass_allow_btn.pressed.connect(func() -> void: _set_custom_pass(true))
	_pass_block_btn.pressed.connect(func() -> void: _set_custom_pass(false))
	_seq_free_btn.pressed.connect(func() -> void: _set_custom_seq(false))
	_seq_strict_btn.pressed.connect(func() -> void: _set_custom_seq(true))

	_bots_btn.pressed.connect(_on_play_bots_pressed)
	_lan_btn.pressed.connect(_on_lan_pressed)
	_online_btn.pressed.connect(_on_online_pressed)
	if not _hero_fan_host.resized.is_connected(_layout_hero_cards):
		_hero_fan_host.resized.connect(_layout_hero_cards)


func _populate_game_switcher() -> void:
	for child in _game_switcher_hbox.get_children():
		_game_switcher_hbox.remove_child(child)
		child.queue_free()
	_game_tab_refs.clear()

	for game in GameRegistry.get_games():
		var gid: String = str(game.get("id", ""))
		var title := str(game.get("title", "Bluff"))
		var pill := _create_top_switcher_pill(gid, title, true, title)
		_game_tab_refs[gid] = pill
		_game_switcher_hbox.add_child(pill["button"])

	for up in UPCOMING_TILES:
		var uid: String = str(up["id"])
		var title := str(up["title"])
		var pill := _create_top_switcher_pill(uid, title, false, title)
		_game_tab_refs[uid] = pill
		_game_switcher_hbox.add_child(pill["button"])


func _create_top_switcher_pill(gid: String, label_text: String, playable: bool, title_str: String) -> Dictionary:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(92 if playable else 128, 36)
	btn.text = ""
	btn.tooltip_text = title_str
	var badge := _decorate_action_button(
		btn,
		"dot" if playable else "lock",
		label_text,
		13 if playable else 12,
		playable,
		Vector2(8, 8) if playable else Vector2(11, 11)
	)
	Motion.attach_button_feedback(btn, 8)
	btn.pressed.connect(_on_game_tile_pressed.bind(gid, playable, title_str))
	return {"id": gid, "title": title_str, "playable": playable, "button": btn, "badge": badge}


func _decorate_action_button(
	btn: Button,
	icon_kind: String,
	label_text: String,
	font_sz: int,
	use_bold: bool,
	icon_sz: Vector2 = Vector2(14, 14)
) -> Dictionary:
	btn.text = ""
	btn.tooltip_text = label_text
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	btn.add_child(pad)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	pad.add_child(hb)

	var ic := UiIconScene.new()
	ic.configure(icon_kind, Color.WHITE, icon_sz)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	var font_res := ThemeManager.get_bold_font() if use_bold else ThemeManager.get_semibold_font()
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	hb.add_child(lbl)

	var entry := {"icon": ic, "label": lbl, "hbox": hb, "pad": pad}
	_button_badges[btn] = entry
	return entry


func _build_hero_card_fan() -> void:
	for child in _hero_fan_host.get_children():
		child.queue_free()
	_hero_cards.clear()
	_hero_card_specs.clear()

	_fan_glow_violet = _make_radial_glow_rect()
	_fan_glow_cyan = _make_radial_glow_rect()
	_hero_fan_host.add_child(_fan_glow_violet)
	_hero_fan_host.add_child(_fan_glow_cyan)

	var specs := [
		{"instance_id": 1001, "rank": 1, "suit": 0, "angle": -15.5, "shadow": 10, "phase": 0.0},
		{"instance_id": 1002, "rank": 13, "suit": 1, "angle": -1.5, "shadow": 14, "phase": 1.1},
		{"instance_id": 1003, "rank": 12, "suit": 2, "angle": 14.0, "shadow": 18, "phase": 2.2},
	]
	for spec in specs:
		var cv := CardViewScene.new()
		cv.shadow_size_override = int(spec["shadow"])
		cv.setup_from_dict({"instance_id": spec["instance_id"], "rank": spec["rank"], "suit": spec["suit"]}, false, false)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.rotation_degrees = float(spec["angle"])
		_hero_fan_host.add_child(cv)
		_hero_cards.append(cv)
		var spec_copy: Dictionary = spec.duplicate()
		spec_copy["base_pos"] = Vector2.ZERO
		spec_copy["dx"] = 0.0
		spec_copy["dy"] = 0.0
		_hero_card_specs.append(spec_copy)
	_apply_hero_fan_scale(_is_portrait)
	_layout_hero_cards()


func _apply_hero_fan_scale(is_port: bool) -> void:
	var csz := Vector2(76.0, 106.0) if is_port else Vector2(84.0, 118.0)
	var rad := 13 if is_port else 15
	var dxs := [-98.0, -38.0, 22.0] if is_port else [-110.0, -42.0, 26.0]
	var dys := [-46.0, -56.0, -44.0] if is_port else [-52.0, -63.0, -50.0]
	for i in range(mini(_hero_cards.size(), _hero_card_specs.size())):
		var cv := _hero_cards[i]
		cv.set_custom_card_size(csz, rad)
		cv.pivot_offset = csz * 0.5
		_hero_card_specs[i]["dx"] = dxs[i]
		_hero_card_specs[i]["dy"] = dys[i]


func _make_radial_glow_rect() -> TextureRect:
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	return tr


func _update_fan_glow_colors(tt: Dictionary) -> void:
	if _fan_glow_violet == null or _fan_glow_cyan == null:
		return
	var violet: Color = tt["accent"]
	var cyan: Color = tt.get("cyan", tt.get("accent_soft", violet))
	var glow_alpha_v := 0.14 if bool(tt.get("is_light", false)) else 0.25
	var glow_alpha_c := 0.10 if bool(tt.get("is_light", false)) else 0.17
	_fan_glow_violet.texture = _build_radial_grad(Color(violet.r, violet.g, violet.b, glow_alpha_v))
	_fan_glow_cyan.texture = _build_radial_grad(Color(cyan.r, cyan.g, cyan.b, glow_alpha_c))


func _build_radial_grad(center_col: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, center_col)
	grad.set_color(1, Color(center_col.r, center_col.g, center_col.b, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.98, 0.5)
	return tex


func _layout_hero_cards() -> void:
	var host_sz := _hero_fan_host.size
	if host_sz.x < 10.0:
		host_sz = _hero_fan_host.custom_minimum_size
	var cx := host_sz.x * 0.5
	var cy := host_sz.y * 0.5

	if _fan_glow_violet != null:
		var gw := minf(host_sz.x * 0.90, 248.0)
		var gh := minf(host_sz.y * 1.04, 158.0)
		_fan_glow_violet.size = Vector2(gw, gh)
		_fan_glow_violet.position = Vector2(cx - gw * 0.56, cy - gh * 0.53)
	if _fan_glow_cyan != null:
		var cw := minf(host_sz.x * 0.84, 224.0)
		var ch := minf(host_sz.y * 0.96, 146.0)
		_fan_glow_cyan.size = Vector2(cw, ch)
		_fan_glow_cyan.position = Vector2(cx - cw * 0.42, cy - ch * 0.46)

	for i in range(mini(_hero_cards.size(), _hero_card_specs.size())):
		var spec := _hero_card_specs[i]
		var pos := Vector2(cx + float(spec["dx"]), cy + float(spec["dy"]))
		spec["base_pos"] = pos
		_hero_cards[i].position = pos


func _populate_setup_pills() -> void:
	for child in _rules_pill_row.get_children():
		child.queue_free()
	for child in _decks_pill_row.get_children():
		child.queue_free()
	for child in _players_pill_row.get_children():
		child.queue_free()
	_rule_buttons.clear()
	_deck_buttons.clear()
	_player_buttons.clear()

	for opt in RULE_OPTIONS:
		var preset_id: int = int(opt["id"])
		var btn := _create_segment_pill(str(opt["label"]), 42, "check")
		btn.pressed.connect(func() -> void:
			_selected_rule_preset = preset_id
			_play_tap_feedback(8)
			_refresh_setup_pills()
			if preset_id == BluffConfig.RulePreset.CUSTOM:
				_open_custom_modal()
		)
		_rule_buttons[preset_id] = btn
		_rules_pill_row.add_child(btn)

	for deck_n in [1, 2, 3, 4]:
		var d := int(deck_n)
		var btn := _create_segment_pill(str(d), 40, "check")
		btn.pressed.connect(func() -> void:
			_selected_deck_count = d
			_play_tap_feedback(8)
			_refresh_setup_pills()
		)
		_deck_buttons[d] = btn
		_decks_pill_row.add_child(btn)

	for player_n in [2, 3, 4]:
		var p := int(player_n)
		var btn := _create_segment_pill(str(p), 40, "check")
		btn.pressed.connect(func() -> void:
			_selected_player_count = p
			_play_tap_feedback(8)
			_refresh_setup_pills()
		)
		_player_buttons[p] = btn
		_players_pill_row.add_child(btn)


func _build_custom_modal_controls() -> void:
	_custom_toggle_btns = {
		"caller_anyone": _upgrade_existing_option_pill(_caller_anyone_btn, "check"),
		"caller_next": _upgrade_existing_option_pill(_caller_next_btn, "check"),
		"pass_allow": _upgrade_existing_option_pill(_pass_allow_btn, "check"),
		"pass_block": _upgrade_existing_option_pill(_pass_block_btn, "check"),
		"seq_free": _upgrade_existing_option_pill(_seq_free_btn, "check"),
		"seq_strict": _upgrade_existing_option_pill(_seq_strict_btn, "check"),
	}
	for child in _max_btns_hbox.get_children():
		child.queue_free()
	_max_card_buttons.clear()
	for m in [2, 3, 4, 6]:
		var cnt := int(m)
		var btn := _create_segment_pill(str(cnt), 40, "check")
		btn.custom_minimum_size = Vector2(54, 40)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(func() -> void:
			_custom_max_cards = cnt
			_play_tap_feedback(8)
			_refresh_custom_modal_style()
		)
		_max_card_buttons[cnt] = btn
		_max_btns_hbox.add_child(btn)


func _upgrade_existing_option_pill(btn: Button, indicator_kind: String) -> Button:
	var txt := btn.text
	_attach_option_contents(btn, txt, 14, indicator_kind)
	return btn


func _create_segment_pill(label_text: String, min_h: int, indicator_kind: String = "check") -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attach_option_contents(btn, label_text, 14, indicator_kind)
	Motion.attach_button_feedback(btn, 8)
	return btn


func _attach_option_contents(btn: Button, label_text: String, font_sz: int, indicator_kind: String) -> void:
	btn.text = ""
	btn.tooltip_text = label_text
	var semi := ThemeManager.get_semibold_font()
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 5)
	btn.add_child(hb)

	var chk := UiIconScene.new()
	chk.configure(indicator_kind, Color.WHITE, Vector2(11, 11))
	chk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chk.visible = false
	hb.add_child(chk)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	if semi != null:
		lbl.add_theme_font_override("font", semi)
	hb.add_child(lbl)
	btn.set_meta("_opt_label", lbl)
	btn.set_meta("_opt_ind", chk)


func _build_customize_options() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	# Clear old children inside scene-defined placeholders
	for child in _table_swatches_hbox.get_children():
		_table_swatches_hbox.remove_child(child)
		child.queue_free()
	for child in _card_previews_hbox.get_children():
		_card_previews_hbox.remove_child(child)
		child.queue_free()
	_swatch_buttons.clear()
	_card_preview_buttons.clear()

	# Insert bottom-sheet grab handle above sticky ModalHeader
	_sheet_handle_row = CenterContainer.new()
	_sheet_handle_row.visible = false
	_sheet_handle = ColorRect.new()
	_sheet_handle.custom_minimum_size = Vector2(36, 4)
	_sheet_handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_handle_row.add_child(_sheet_handle)
	_modal_vbox.add_child(_sheet_handle_row)
	_modal_vbox.move_child(_sheet_handle_row, 0)

	# Keep ModalHeader sticky, put all sections inside an internal vertical ScrollContainer
	_sheet_scroll = ScrollContainer.new()
	_sheet_scroll.name = "AppearanceScroll"
	_sheet_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_modal_vbox.add_child(_sheet_scroll)

	var scroll_body := VBoxContainer.new()
	scroll_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.add_theme_constant_override("separation", 12)
	_sheet_scroll.add_child(scroll_body)

	# Section 1: Tabletop themes inside smooth horizontal scroll rail (zero 2-2-1 orphan hole!)
	_reparent_safe(_table_section_label, scroll_body)
	_table_section_label.text = "Tabletop themes"
	_table_section_label.add_theme_font_size_override("font_size", 14)

	_sheet_theme_scroll = ScrollContainer.new()
	_sheet_theme_scroll.name = "ThemeRailScroll"
	_sheet_theme_scroll.custom_minimum_size = Vector2(0, 126)
	_sheet_theme_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_theme_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet_theme_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_body.add_child(_sheet_theme_scroll)

	_reparent_safe(_table_swatches_hbox, _sheet_theme_scroll)
	_table_swatches_hbox.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_table_swatches_hbox.add_theme_constant_override("separation", 10)

	for tt in ThemeManager.get_table_themes():
		var tid: String = str(tt["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(132.0, 118.0)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.clip_contents = true
		Motion.attach_button_feedback(btn, 8)
		btn.pressed.connect(_on_select_table_theme.bind(tid))

		var m := MarginContainer.new()
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 8)
		m.add_theme_constant_override("margin_right", 8)
		m.add_theme_constant_override("margin_top", 8)
		m.add_theme_constant_override("margin_bottom", 8)
		btn.add_child(m)

		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 7)
		m.add_child(vb)

		var preview_clip := Panel.new()
		preview_clip.custom_minimum_size = Vector2(0, 68)
		preview_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		preview_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_clip.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color.WHITE, Color.TRANSPARENT, 10, 0, 0))
		vb.add_child(preview_clip)

		var mini_rect := ColorRect.new()
		mini_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		mini_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ThemeManager.apply_mini_table_preview(mini_rect, tt)
		preview_clip.add_child(mini_rect)

		var mini_cards_center := CenterContainer.new()
		mini_cards_center.set_anchors_preset(Control.PRESET_FULL_RECT)
		mini_cards_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_clip.add_child(mini_cards_center)

		var mini_pair := Control.new()
		mini_pair.custom_minimum_size = Vector2(44, 34)
		mini_pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_cards_center.add_child(mini_pair)

		var mc_face_col := Color(0.985, 0.976, 0.955, 1.0)
		var mc_border := Color(0.10, 0.12, 0.22, 0.35)
		var card_l := Panel.new()
		card_l.size = Vector2(18, 26)
		card_l.position = Vector2(5, 4)
		card_l.pivot_offset = Vector2(9, 13)
		card_l.rotation_degrees = -12.0
		card_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_l.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(mc_face_col, mc_border, 3, 1, 3, Vector2(0, 1)))
		var pip_l := ColorRect.new()
		pip_l.size = Vector2(5, 5)
		pip_l.position = Vector2(6.5, 10.5)
		pip_l.color = Color(0.15, 0.18, 0.28, 0.85)
		pip_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_l.add_child(pip_l)
		mini_pair.add_child(card_l)

		var card_r := Panel.new()
		card_r.size = Vector2(18, 26)
		card_r.position = Vector2(19, 3)
		card_r.pivot_offset = Vector2(9, 13)
		card_r.rotation_degrees = 11.0
		card_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_r.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(mc_face_col, mc_border, 3, 1, 4, Vector2(0, 1)))
		var pip_r := ColorRect.new()
		pip_r.size = Vector2(5, 5)
		pip_r.position = Vector2(6.5, 10.5)
		pip_r.color = tt.get("coral", Color(0.92, 0.20, 0.36, 1.0))
		pip_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_r.add_child(pip_r)
		mini_pair.add_child(card_r)

		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 12)
		if semi != null:
			lbl.add_theme_font_override("font", semi)
		lbl.text = str(tt["name"])
		vb.add_child(lbl)

		var chk_badge := _make_check_badge()
		btn.add_child(chk_badge)

		_swatch_buttons[tid] = {"button": btn, "label": lbl, "check_badge": chk_badge}
		_table_swatches_hbox.add_child(btn)

	# Section 2: Card styles — strictly fixed uniform row height (ZERO height jump on selection!)
	_reparent_safe(_card_section_label, scroll_body)
	_card_section_label.text = "Card styles"
	_card_section_label.add_theme_font_size_override("font_size", 14)

	_reparent_safe(_card_previews_hbox, scroll_body)
	_card_previews_hbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_card_previews_hbox.add_theme_constant_override("separation", 8)

	for ct in ThemeManager.get_card_themes():
		var cid: String = str(ct["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0.0, CARD_STYLE_FIXED_H_PORTRAIT)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.clip_contents = false
		Motion.attach_button_feedback(btn, 8)
		btn.pressed.connect(_on_select_card_theme.bind(cid))

		var m := MarginContainer.new()
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 10)
		m.add_theme_constant_override("margin_right", 12)
		m.add_theme_constant_override("margin_top", 6)
		m.add_theme_constant_override("margin_bottom", 6)
		btn.add_child(m)

		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 10)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		m.add_child(hb)

		# Mini face-up + back pair (28x38 each)
		var pair_hb := HBoxContainer.new()
		pair_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair_hb.add_theme_constant_override("separation", 4)
		pair_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(pair_hb)

		var mini_card := PanelContainer.new()
		mini_card.custom_minimum_size = Vector2(28, 38)
		mini_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_card.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(ct["card_bg"], ct["card_border"], 6, 1, 2, Vector2(0, 1)))
		var mf_vb := VBoxContainer.new()
		mf_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		mf_vb.add_theme_constant_override("separation", -2)
		mf_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mini_lbl := Label.new()
		mini_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mini_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mini_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_lbl.add_theme_font_size_override("font_size", 11)
		if bold != null:
			mini_lbl.add_theme_font_override("font", bold)
		mini_lbl.add_theme_color_override("font_color", ct["suit_black"])
		mini_lbl.text = "A"
		var suit_cc := CenterContainer.new()
		suit_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mini_suit := SuitIconScene.new()
		mini_suit.configure(0, ct["suit_black"], Vector2(10, 10))
		suit_cc.add_child(mini_suit)
		mf_vb.add_child(mini_lbl)
		mf_vb.add_child(suit_cc)
		mini_card.add_child(mf_vb)
		pair_hb.add_child(mini_card)

		var mini_back := PanelContainer.new()
		mini_back.custom_minimum_size = Vector2(28, 38)
		mini_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_back.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(ct["card_back"], ct["card_border"], 6, 1, 2, Vector2(0, 1)))
		var back_dot := Label.new()
		back_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		back_dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		back_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back_dot.add_theme_font_size_override("font_size", 11)
		back_dot.add_theme_color_override("font_color", ct["card_back_accent"])
		back_dot.text = "✦"
		mini_back.add_child(back_dot)
		pair_hb.add_child(mini_back)

		# Middle title + 3-word caption
		var txt_vb := VBoxContainer.new()
		txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		txt_vb.add_theme_constant_override("separation", 1)
		txt_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(txt_vb)

		var info_lbl := Label.new()
		info_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_lbl.add_theme_font_size_override("font_size", 14)
		if semi != null:
			info_lbl.add_theme_font_override("font", semi)
		info_lbl.text = str(ct["name"])
		txt_vb.add_child(info_lbl)

		var cap_lbl := Label.new()
		cap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap_lbl.add_theme_font_size_override("font_size", 11)
		cap_lbl.text = str(CARD_STYLE_CAPTIONS.get(cid, "Clean card finish"))
		txt_vb.add_child(cap_lbl)

		# Right-aligned 22x22 circular checkmark (empty ring when unselected, solid Violet when selected)
		var circle_chk := PanelContainer.new()
		circle_chk.custom_minimum_size = Vector2(22, 22)
		circle_chk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		circle_chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chk_cc := CenterContainer.new()
		chk_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		circle_chk.add_child(chk_cc)
		var chk_ic := UiIconScene.new()
		chk_ic.configure("check", Color.WHITE, Vector2(12, 12))
		chk_cc.add_child(chk_ic)
		hb.add_child(circle_chk)

		_card_preview_buttons[cid] = {
			"button": btn,
			"label": info_lbl,
			"caption": cap_lbl,
			"circle_check": circle_chk,
			"check_icon": chk_ic,
		}
		_card_previews_hbox.add_child(btn)

	# Section 3: Preferences (uniform toggle rows, zero empty hole!) + subtle Developer footer for FPS overlay
	_sheet_prefs_label = Label.new()
	_sheet_prefs_label.text = "Preferences"
	_sheet_prefs_label.add_theme_font_size_override("font_size", 14)
	if semi != null:
		_sheet_prefs_label.add_theme_font_override("font", semi)
	scroll_body.add_child(_sheet_prefs_label)

	_sheet_prefs_box = _prefs_row_hbox
	_reparent_safe(_sheet_prefs_box, scroll_body)
	_sheet_prefs_box.add_theme_constant_override("separation", 8)

	_reparent_safe(_modal_sound_toggle, _sheet_prefs_box)
	_reparent_safe(_modal_haptics_toggle, _sheet_prefs_box)
	_reparent_safe(_modal_reduced_motion_toggle, _sheet_prefs_box)
	for pb in [_modal_sound_toggle, _modal_haptics_toggle, _modal_reduced_motion_toggle]:
		pb.custom_minimum_size = Vector2(0, 46)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if semi != null:
			pb.add_theme_font_override("font", semi)
		pb.add_theme_font_size_override("font_size", 13)

	_sheet_dev_divider = ColorRect.new()
	_sheet_dev_divider.custom_minimum_size = Vector2(0, 1)
	_sheet_dev_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_body.add_child(_sheet_dev_divider)

	_sheet_dev_label = Label.new()
	_sheet_dev_label.text = "Developer"
	_sheet_dev_label.add_theme_font_size_override("font_size", 11)
	if semi != null:
		_sheet_dev_label.add_theme_font_override("font", semi)
	scroll_body.add_child(_sheet_dev_label)

	_reparent_safe(_modal_fps_toggle, scroll_body)
	_modal_fps_toggle.custom_minimum_size = Vector2(0, 42)
	_modal_fps_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_fps_toggle.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if semi != null:
		_modal_fps_toggle.add_theme_font_override("font", semi)
	_modal_fps_toggle.add_theme_font_size_override("font_size", 12)


func _make_check_badge() -> PanelContainer:
	var badge := PanelContainer.new()
	badge.visible = false
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -26.0
	badge.offset_top = 6.0
	badge.offset_right = -6.0
	badge.offset_bottom = 26.0
	badge.custom_minimum_size = Vector2(20, 20)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(cc)
	var ic := UiIconScene.new()
	ic.configure("check", Color.WHITE, Vector2(11, 11))
	cc.add_child(ic)
	return badge


func _on_theme_changed() -> void:
	_apply_theme(true)


func _on_sound_setting_changed(_muted: bool) -> void:
	if _sfx != null:
		_sfx.set_muted(ThemeManager.sound_muted)
	_sync_sound_buttons()
	_refresh_customize_toggles_style()


func _on_fps_setting_changed(_enabled: bool) -> void:
	_sync_fps_visibility()
	_refresh_customize_toggles_style()


func _on_reduced_motion_changed(_enabled: bool) -> void:
	_refresh_customize_toggles_style()


func _on_haptics_setting_changed(_enabled: bool) -> void:
	_refresh_customize_toggles_style()


func _make_appearance_sheet_stylebox(bg: Color, border: Color, is_port: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg.r, bg.g, bg.b, 1.0)
	sb.border_color = border
	if is_port:
		sb.border_width_left = 0
		sb.border_width_right = 0
		sb.border_width_top = 1
		sb.border_width_bottom = 0
		sb.corner_radius_top_left = 24
		sb.corner_radius_top_right = 24
		sb.corner_radius_bottom_left = 0
		sb.corner_radius_bottom_right = 0
		sb.shadow_size = 18
		sb.shadow_offset = Vector2(0.0, -4.0)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	else:
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(20)
		sb.shadow_size = 22
		sb.shadow_offset = Vector2(0.0, 8.0)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	return sb


func _apply_theme(animate: bool) -> void:
	var tt := ThemeManager.get_table_theme()
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])
	var muted_col: Color = tt["text_muted"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))
	var border_elev: Color = tt.get("border_elevated", Color(1, 1, 1, 0.12))
	var is_light := bool(tt.get("is_light", false))

	# Clean edge-to-edge atmospheric gradient — NO stray oval table rail border on HubMain!
	ThemeManager.apply_table_backdrop(_background, animate, false, Vector2(0.5, 0.2), 0.0, 0.16, false)

	_brand_dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(accent.r, accent.g, accent.b, 0.16), tt.get("border_violet", border_std), 999, 1, 0))
	if _brand_suit_icon != null:
		_brand_suit_icon.suit_color = accent
	_brand_glyph.add_theme_color_override("font_color", accent)
	_app_title_label.add_theme_color_override("font_color", text_col)

	_fps_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_std, 999, 1, 4, Vector2(0, 2)))
	_fps_label.add_theme_color_override("font_color", sec_col)

	ThemeManager.style_button(_sound_btn, elevated, border_std, text_col, 999, 1, 4)
	ThemeManager.style_button(_customize_btn, elevated, border_std, text_col, 999, 1, 4)
	_set_badge_color(_sound_btn, text_col, tt["coral"] if ThemeManager.sound_muted else sec_col)
	_set_badge_color(_customize_btn, text_col, tt.get("cyan", accent))

	# Unified 16px card radius across Showcase & Setup
	ThemeManager.morph_panel_style(_hero_card, surface, border_std, 16, 1, 8, Vector2(0, 3), animate, 0.22)
	ThemeManager.morph_panel_style(_hero_bg_clip, surface, Color.TRANSPARENT, 16, 0, 0, Vector2.ZERO, animate, 0.22)
	_update_hero_gradient(tt)
	_update_fan_glow_colors(tt)
	_selected_game_title.add_theme_color_override("font_color", text_col)
	_selected_game_desc.add_theme_color_override("font_color", sec_col)
	ThemeManager.morph_panel_style(_hero_summary_pill, tt.get("bg_secondary", elevated), border_std, 999, 1, 0, Vector2.ZERO, animate, 0.22)
	_hero_summary_label.add_theme_color_override("font_color", sec_col)

	for cv in _hero_cards:
		cv.apply_theme_colors()

	ThemeManager.morph_panel_style(_setup_card, surface, border_std, 16, 1, 8, Vector2(0, 3), animate, 0.22)
	_rules_title.add_theme_color_override("font_color", text_col)
	_rule_summary_label.add_theme_color_override("font_color", muted_col if not is_light else sec_col)
	_decks_title.add_theme_color_override("font_color", text_col)
	_players_title.add_theme_color_override("font_color", text_col)
	_action_divider.color = border_std

	ThemeManager.style_button(_lan_btn, elevated, border_elev, text_col, 14, 1, 4)
	ThemeManager.style_button(_online_btn, elevated, border_elev, text_col, 14, 1, 4)
	ThemeManager.style_button(_bots_btn, accent, tt.get("border_violet", accent), on_accent, 14, 1, 10)
	_set_badge_color(_lan_btn, text_col, tt.get("cyan", accent))
	_set_badge_color(_online_btn, text_col, sec_col)
	_set_badge_color(_bots_btn, on_accent, on_accent)

	# 100% solid opaque modals (#101422 dark sheet or theme surface on light themes)
	var sheet_bg := surface if is_light else Color("#101422")
	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	_customize_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
	_custom_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
	_modal_panel.add_theme_stylebox_override("panel", _make_appearance_sheet_stylebox(sheet_bg, border_elev, _is_portrait))
	if _sheet_handle != null:
		_sheet_handle.color = Color(muted_col.r, muted_col.g, muted_col.b, 0.55)
	_modal_title.add_theme_color_override("font_color", text_col)
	_table_section_label.add_theme_color_override("font_color", sec_col)
	_card_section_label.add_theme_color_override("font_color", sec_col)
	if _sheet_prefs_label != null:
		_sheet_prefs_label.add_theme_color_override("font_color", sec_col)
	if _sheet_dev_divider != null:
		_sheet_dev_divider.color = border_std
	if _sheet_dev_label != null:
		_sheet_dev_label.add_theme_color_override("font_color", muted_col)
	ThemeManager.style_button(_modal_close_btn, accent, Color.TRANSPARENT, on_accent, 999, 0, 6)

	ThemeManager.morph_panel_style(_custom_modal_panel, solid_modal, border_elev, 20, 1, 22, Vector2(0, 8), animate, 0.22)
	_custom_title.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_custom_apply_btn, accent, Color.TRANSPARENT, on_accent, 999, 0, 6)
	for child in _custom_modal_panel.find_children("*Lbl", "Label", true, false):
		(child as Label).add_theme_color_override("font_color", sec_col)

	_refresh_game_tabs_style()
	_refresh_setup_pills()
	_refresh_customize_highlights()
	_refresh_customize_toggles_style()
	_refresh_custom_modal_style()
	if _floating_toast_pill != null:
		_floating_toast_pill.refresh_theme()


func _set_badge_color(btn: Button, txt_col: Color, icon_col: Color) -> void:
	if not _button_badges.has(btn):
		return
	var entry: Dictionary = _button_badges[btn]
	var lbl: Label = entry["label"]
	var ic: UiIconScene = entry["icon"]
	lbl.add_theme_color_override("font_color", txt_col)
	ic.icon_color = icon_col


func _style_option_pill(btn: Button, active: bool, tt: Dictionary) -> void:
	var surface: Color = tt["bg_surface"]
	var pill_bg: Color = tt["bg_elevated"]
	var accent: Color = tt["accent"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))
	var border_sel: Color = tt.get("border_violet", accent)

	var sel_fill := surface.lerp(accent, 0.22)
	# Constant 2px border width on active & normal avoids any subtle jump
	ThemeManager.style_button(
		btn,
		sel_fill if active else pill_bg,
		border_sel if active else border_std,
		text_col if active else sec_col,
		12,
		2 if active else 1,
		4 if active else 0
	)
	if btn.has_meta("_opt_label"):
		var lbl := btn.get_meta("_opt_label") as Label
		if lbl != null:
			lbl.add_theme_color_override("font_color", text_col if active else sec_col)
	if btn.has_meta("_opt_ind"):
		var ind := btn.get_meta("_opt_ind") as UiIconScene
		if ind != null:
			ind.visible = active
			ind.icon_color = accent.lerp(text_col, 0.35)


func _update_hero_gradient(tt: Dictionary) -> void:
	var surface: Color = tt["bg_surface"]
	var accent: Color = tt.get("accent_deep", tt["accent"])
	var trim: Color = tt.get("trim_color", accent)
	var sheened := surface.lerp(trim if bool(tt.get("is_light", false)) else accent, 0.08 if bool(tt.get("is_light", false)) else 0.14)
	var grad := Gradient.new()
	grad.set_color(0, surface)
	grad.set_color(1, sheened)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.0, 0.05)
	tex.fill_to = Vector2(1.0, 0.95)
	_hero_gradient.texture = tex


func _refresh_game_tabs_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var surface: Color = tt["bg_surface"]
	var elevated: Color = tt["bg_elevated"]
	var accent: Color = tt["accent"]
	var text_col: Color = tt["text_primary"]
	var muted_col: Color = tt["text_muted"]
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))
	var border_sel: Color = tt.get("border_violet", accent)

	for gid_var in _game_tab_refs.keys():
		var info: Dictionary = _game_tab_refs[gid_var]
		var btn: Button = info["button"]
		var badge: Dictionary = info["badge"]
		var playable: bool = bool(info["playable"])
		var is_active := playable and (str(gid_var) == _selected_game_id)
		var lbl: Label = badge["label"]
		var ic: UiIconScene = badge["icon"]
		if is_active:
			var active_fill := surface.lerp(accent, 0.24)
			ThemeManager.style_button(btn, active_fill, border_sel, text_col, 999, 1, 4)
			lbl.add_theme_color_override("font_color", text_col)
			ic.icon_color = tt.get("cyan", accent)
		else:
			ThemeManager.style_button(btn, Color(elevated.r, elevated.g, elevated.b, 0.55), border_std, muted_col, 999, 1, 0)
			lbl.add_theme_color_override("font_color", muted_col)
			ic.icon_color = muted_col


func _refresh_selected_game() -> void:
	var game := GameRegistry.get_game(_selected_game_id)
	if game.is_empty():
		return
	_selected_game_title.text = str(game.get("title", "Bluff"))
	_selected_game_desc.text = "Play face-down claims, catch lies, empty your hand."
	_refresh_game_tabs_style()


func _refresh_setup_pills() -> void:
	var tt := ThemeManager.get_table_theme()

	var preset_name := "Free-Rank"
	for opt in RULE_OPTIONS:
		var pid: int = int(opt["id"])
		var btn: Button = _rule_buttons.get(pid, null)
		if btn != null:
			_style_option_pill(btn, pid == _selected_rule_preset, tt)
		if pid == _selected_rule_preset:
			preset_name = str(opt["label"])
			if pid == BluffConfig.RulePreset.CUSTOM:
				var caller_txt := "Anyone" if _custom_caller_mode == BluffConfig.BluffCallerMode.ANYONE else "Next Only"
				var pass_txt := "Pass On" if _custom_allow_pass else "No Pass"
				_rule_summary_label.text = "%s · %s · Max %d" % [caller_txt, pass_txt, _custom_max_cards]
			else:
				_rule_summary_label.text = str(opt["hint"])

	for d in _deck_buttons.keys():
		var btn: Button = _deck_buttons[d]
		_style_option_pill(btn, int(d) == _selected_deck_count, tt)

	for p in _player_buttons.keys():
		var btn: Button = _player_buttons[p]
		_style_option_pill(btn, int(p) == _selected_player_count, tt)

	var deck_word := "1 Deck" if _selected_deck_count == 1 else "%d Decks" % _selected_deck_count
	_hero_summary_label.text = "%s  ·  %s  ·  %d Players" % [preset_name, deck_word, _selected_player_count]


func _refresh_custom_modal_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var is_anyone := _custom_caller_mode == BluffConfig.BluffCallerMode.ANYONE
	_style_option_pill(_caller_anyone_btn, is_anyone, tt)
	_style_option_pill(_caller_next_btn, not is_anyone, tt)

	_style_option_pill(_pass_allow_btn, _custom_allow_pass, tt)
	_style_option_pill(_pass_block_btn, not _custom_allow_pass, tt)

	_style_option_pill(_seq_free_btn, not _custom_sequential, tt)
	_style_option_pill(_seq_strict_btn, _custom_sequential, tt)

	for m in _max_card_buttons.keys():
		var b: Button = _max_card_buttons[m]
		_style_option_pill(b, int(m) == _custom_max_cards, tt)


func _refresh_customize_highlights() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["bg_pill"]
	var elevated: Color = tt["bg_surface"].lerp(tt["accent"], 0.16)
	var accent: Color = tt["accent"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])
	var muted_col: Color = tt["text_muted"]
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))
	var border_elev: Color = tt.get("border_elevated", Color(1, 1, 1, 0.14))

	var badge_violet := Color(0.455, 0.482, 1.0, 1.0) # #747BFF consistent violet selection
	var badge_sb := ThemeManager.make_stylebox(badge_violet, Color.TRANSPARENT, 999, 0, 2, Vector2(0, 1))
	for tid in _swatch_buttons.keys():
		var item: Dictionary = _swatch_buttons[tid]
		var btn: Button = item["button"]
		var lbl: Label = item["label"]
		var chk_badge: PanelContainer = item["check_badge"]
		var is_cur := str(tid) == ThemeManager.current_table_theme_id
		var fill := elevated if is_cur else pill_bg
		# Constant border_w=2 keeps every theme preview card identically sized
		ThemeManager.style_button(btn, fill, accent if is_cur else border_std, text_col if is_cur else sec_col, 14, 2, 4 if is_cur else 0)
		lbl.add_theme_color_override("font_color", text_col if is_cur else sec_col)
		chk_badge.visible = is_cur
		chk_badge.add_theme_stylebox_override("panel", badge_sb)

	var ring_empty_sb := ThemeManager.make_stylebox(Color.TRANSPARENT, border_elev, 999, 2, 0)
	for cid in _card_preview_buttons.keys():
		var item: Dictionary = _card_preview_buttons[cid]
		var btn: Button = item["button"]
		var lbl: Label = item["label"]
		var cap_lbl: Label = item["caption"]
		var circle_chk: PanelContainer = item["circle_check"]
		var chk_ic: UiIconScene = item["check_icon"]
		var is_cur := str(cid) == ThemeManager.current_card_theme_id
		var fill := elevated if is_cur else pill_bg
		# STRICT identical border width (2px) & shadow so height/content rect NEVER shifts on selection!
		ThemeManager.style_button(btn, fill, accent if is_cur else border_std, text_col if is_cur else sec_col, 14, 2, 0)
		lbl.add_theme_color_override("font_color", text_col if is_cur else sec_col)
		cap_lbl.add_theme_color_override("font_color", sec_col if is_cur else muted_col)
		circle_chk.add_theme_stylebox_override("panel", badge_sb if is_cur else ring_empty_sb)
		chk_ic.visible = is_cur


func _refresh_customize_toggles_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["bg_pill"]
	var accent: Color = tt["accent"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))
	var border_sel: Color = tt.get("border_violet", accent)

	_modal_sound_toggle.text = "Sound effects: %s" % ("Off" if ThemeManager.sound_muted else "On")
	_modal_haptics_toggle.text = "Haptics: %s" % ("On" if Motion.haptics_enabled else "Off")
	_modal_reduced_motion_toggle.text = "Reduced motion: %s" % ("On" if Motion.reduced_motion else "Off")
	_modal_fps_toggle.text = "FPS overlay: %s" % ("On" if ThemeManager.fps_overlay_enabled else "Off")

	var sound_on := not ThemeManager.sound_muted
	var hap_on := Motion.haptics_enabled
	var rm_on := Motion.reduced_motion
	var fps_on := ThemeManager.fps_overlay_enabled
	var surface: Color = tt["bg_surface"]
	var act_bg: Color = surface.lerp(accent, 0.22)
	ThemeManager.style_button(_modal_sound_toggle, act_bg if sound_on else pill_bg, border_sel if sound_on else border_std, text_col if sound_on else sec_col, 12, 1, 0)
	ThemeManager.style_button(_modal_haptics_toggle, act_bg if hap_on else pill_bg, border_sel if hap_on else border_std, text_col if hap_on else sec_col, 12, 1, 0)
	ThemeManager.style_button(_modal_reduced_motion_toggle, act_bg if rm_on else pill_bg, border_sel if rm_on else border_std, text_col if rm_on else sec_col, 12, 1, 0)
	ThemeManager.style_button(_modal_fps_toggle, act_bg if fps_on else pill_bg, border_sel if fps_on else border_std, text_col if fps_on else sec_col, 12, 1, 0)


func _sync_sound_buttons() -> void:
	var muted := ThemeManager.sound_muted
	if _button_badges.has(_sound_btn):
		var entry: Dictionary = _button_badges[_sound_btn]
		var lbl: Label = entry["label"]
		var ic: UiIconScene = entry["icon"]
		lbl.text = "Muted" if muted else "Sound"
		ic.kind = "sound_off" if muted else "sound_on"
	var tt := ThemeManager.get_table_theme()
	_set_badge_color(_sound_btn, tt["text_primary"], tt["coral"] if muted else tt.get("text_secondary", tt["text_muted"]))


func _sync_fps_visibility() -> void:
	_fps_pill.visible = ThemeManager.fps_overlay_enabled and (not ViewportManager.is_portrait)


func _on_toggle_sound() -> void:
	ThemeManager.set_sound_muted(not ThemeManager.sound_muted)
	ThemeManager.vibrate_tap(8)
	if not ThemeManager.sound_muted and _sfx != null:
		_sfx.play_sfx("select")


func _on_toggle_reduced_motion() -> void:
	Motion.toggle_reduced_motion()
	_play_tap_feedback(8)


func _on_toggle_haptics() -> void:
	Motion.toggle_haptics()
	_play_tap_feedback(12)


func _on_toggle_fps() -> void:
	ThemeManager.set_fps_overlay_enabled(not ThemeManager.fps_overlay_enabled)
	_play_tap_feedback(8)


func _set_custom_caller(mode: int) -> void:
	_custom_caller_mode = mode
	_play_tap_feedback(8)
	_refresh_custom_modal_style()


func _set_custom_pass(allowed: bool) -> void:
	_custom_allow_pass = allowed
	_play_tap_feedback(8)
	_refresh_custom_modal_style()


func _set_custom_seq(seq: bool) -> void:
	_custom_sequential = seq
	_play_tap_feedback(8)
	_refresh_custom_modal_style()


func _open_custom_modal() -> void:
	_refresh_custom_modal_style()
	Motion.open_modal(_custom_overlay, _custom_modal_panel, Motion.DUR_CUSTOM_EXPAND)


func _close_custom_modal() -> void:
	_play_tap_feedback(6)
	Motion.close_modal(_custom_overlay, _custom_modal_panel, func() -> void:
		_refresh_setup_pills()
	, Motion.DUR_MODAL_EXIT)


func _on_custom_overlay_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _custom_modal_panel.get_global_rect().has_point(event.global_position):
			_close_custom_modal()


func _open_customize() -> void:
	_play_tap_feedback(8)
	_layout_appearance_sheet(ViewportManager.is_portrait, ViewportManager.logical_size)
	_refresh_customize_highlights()
	_refresh_customize_toggles_style()
	if _is_portrait:
		_customize_overlay.visible = true
		if _sheet_tweener != null and _sheet_tweener.is_valid():
			_sheet_tweener.kill()
		var vp_h := ViewportManager.logical_size.y
		if vp_h < 100.0:
			vp_h = 915.0
		var sheet_h := absf(_modal_panel.offset_top)
		if Motion.reduced_motion or not is_inside_tree():
			_customize_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
			_modal_panel.position.y = vp_h - sheet_h
			return
		_customize_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
		_modal_panel.position.y = vp_h
		_sheet_tweener = create_tween()
		_sheet_tweener.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_sheet_tweener.tween_property(_customize_overlay, "color:a", 0.65, Motion.DUR_MODAL_ENTER)
		_sheet_tweener.parallel().tween_property(_modal_panel, "position:y", vp_h - sheet_h, Motion.DUR_MODAL_ENTER)
	else:
		Motion.open_modal(_customize_overlay, _modal_panel, Motion.DUR_MODAL_ENTER)


func _close_customize() -> void:
	_play_tap_feedback(6)
	if _is_portrait:
		if _sheet_tweener != null and _sheet_tweener.is_valid():
			_sheet_tweener.kill()
		if Motion.reduced_motion or not is_inside_tree():
			_customize_overlay.visible = false
			_customize_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
			return
		var vp_h := ViewportManager.logical_size.y
		if vp_h < 100.0:
			vp_h = 915.0
		_sheet_tweener = create_tween()
		_sheet_tweener.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_sheet_tweener.tween_property(_customize_overlay, "color:a", 0.0, Motion.DUR_MODAL_EXIT)
		_sheet_tweener.parallel().tween_property(_modal_panel, "position:y", vp_h, Motion.DUR_MODAL_EXIT)
		_sheet_tweener.tween_callback(func() -> void:
			_customize_overlay.visible = false
			_customize_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
			var sh := absf(_modal_panel.offset_top)
			_modal_panel.offset_bottom = 0.0
			_modal_panel.offset_top = -sh
		)
	else:
		Motion.close_modal(_customize_overlay, _modal_panel, Callable(), Motion.DUR_MODAL_EXIT)


func _on_overlay_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _modal_panel.get_global_rect().has_point(event.global_position):
			_close_customize()


func _on_select_table_theme(theme_id: String) -> void:
	ThemeManager.set_table_theme(theme_id)
	_play_tap_feedback(10)


func _on_select_card_theme(theme_id: String) -> void:
	ThemeManager.set_card_theme(theme_id)
	_play_tap_feedback(10)


func _on_game_tile_pressed(gid: String, playable: bool, title_str: String) -> void:
	_play_tap_feedback(8)
	if not playable:
		_show_toast("%s is coming soon." % title_str, false)
		return
	_selected_game_id = gid
	_refresh_selected_game()


func _build_match_payload() -> Dictionary:
	return {
		"rule_preset": _selected_rule_preset,
		"deck_count": _selected_deck_count,
		"player_count": _selected_player_count,
		"custom_caller_mode": _custom_caller_mode,
		"custom_allow_pass": _custom_allow_pass,
		"custom_max_cards": _custom_max_cards,
		"custom_sequential": _custom_sequential,
	}


func _on_play_bots_pressed() -> void:
	_play_tap_feedback(12)
	var bot_count := clampi(_selected_player_count - 1, 1, 3)
	NetworkManager.configure_offline_bots(bot_count)
	var res := NetworkManager.request_match_start(_selected_game_id, _build_match_payload())
	if res.get("ok", false):
		var scene_path := str(res.get("entry_scene", ""))
		if not scene_path.is_empty():
			ViewportManager.apply_orientation_for_game(_selected_game_id)
			get_tree().change_scene_to_file(scene_path)
			return
	_show_toast(str(res.get("error", "Unable to start Bluff match.")), true)


func _on_lan_pressed() -> void:
	_play_tap_feedback(10)
	NetworkManager.configure_offline_bots(0)
	NetworkManager.apply_hub_preferences({
		"game_id": _selected_game_id,
		"rule_preset": _selected_rule_preset,
		"deck_count": _selected_deck_count,
		"target_players": _selected_player_count,
		"fill_with_bots": true,
		"custom_caller_mode": _custom_caller_mode,
		"custom_allow_pass": _custom_allow_pass,
		"custom_max_cards": _custom_max_cards,
		"custom_sequential": _custom_sequential,
	})
	get_tree().change_scene_to_file("res://hub/scenes/LanBrowser.tscn")


func _on_online_pressed() -> void:
	_play_tap_feedback(8)
	NetworkManager.prepare_online_room("")
	_show_toast("Online rooms arrive soon — use Play Solo or LAN Room.", false)


func _show_toast(msg: String, is_alert: bool) -> void:
	var kind := "danger" if is_alert else "info"
	if msg.to_lower().contains("coming soon") or msg.to_lower().contains("arrive soon"):
		kind = "cyan"
	if _floating_toast_pill != null:
		_floating_toast_pill.show_toast(msg, kind, 2.3)


func _play_tap_feedback(ms: int = 8) -> void:
	ThemeManager.vibrate_tap(ms)
	if _sfx != null and not ThemeManager.sound_muted:
		_sfx.play_sfx("select")
