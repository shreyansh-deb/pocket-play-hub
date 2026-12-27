extends Control
## Unified dual-orientation Pocket Play launcher (412x915 Portrait / 960x440 Landscape).
## Features clean borderless atmospheric backdrop, global double-back exit guard,
## visible multi-game switcher strip, shrink-to-content Setup card, and full-height Appearance sheet.

const CardViewScene := preload("res://games/bluff/ui/CardView.gd")
const UnoCardViewScene := preload("res://games/uno/ui/UnoCardView.gd")
const UnoRulesetScript := preload("res://games/uno/core/UnoRuleset.gd")
const GameRegistryScript := preload("res://hub/autoload/GameRegistry.gd")
const BrandLogoTex := preload("res://hub/assets/branding/logo_mark.svg")
const SuitIconScene := preload("res://hub/ui/SuitIcon.gd")
const UiIconScene := preload("res://hub/ui/UiIcon.gd")
const ToastBannerScene := preload("res://hub/ui/ToastBanner.gd")
const ToggleSwitchScene := preload("res://hub/ui/ToggleSwitch.gd")
const CARD_EDGE_AA_SHADER := preload("res://shared/cards/cardstock_base.gdshader")
const SUIT_DIAMOND_TEX := preload("res://games/bluff/assets/suits/diamond.svg")
const CARD_CREST_TEX := preload("res://hub/assets/icons/card_crest.svg")

const RULE_OPTIONS := [
	{"id": BluffConfig.RulePreset.INDIAN_FREE_RANK, "label": "Free-Rank", "hint": "Free lead on clear · Anyone calls"},
	{"id": BluffConfig.RulePreset.SEQUENTIAL_A_TO_K, "label": "Sequential", "hint": "Cycles A–K · Strict order"},
	{"id": BluffConfig.RulePreset.CUSTOM, "label": "Custom", "hint": "Tap to customize rules"},
]

const UPCOMING_TILES := [
	{"id": "drift_rush", "title": "Drift Rush"},
	{"id": "arena_fps", "title": "Arena FPS"},
]

const THEME_TILE_H := 102.0
const THEME_FULL_TILE_H := 76.0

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
@onready var _setup_vbox: VBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox
@onready var _rules_section: VBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox
@onready var _rules_header_box: BoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesHeaderHBox
@onready var _rules_title: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesHeaderHBox/RulesTitle
@onready var _rule_summary_label: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesHeaderHBox/RuleSummaryLabel
@onready var _rules_pill_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesPillRow
@onready var _decks_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/DecksRow
@onready var _decks_title: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/DecksRow/DecksTitle
@onready var _decks_pill_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/DecksRow/DecksPillRow
@onready var _players_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/PlayersRow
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
var _selected_uno_mode: String = "uno_classic"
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
var _theme_grid: GridContainer = null
var _button_badges: Dictionary = {}
var _hero_cards: Array[CardView] = []
var _hero_card_specs: Array[Dictionary] = []
var _uno_hero_cards: Array[UnoCardView] = []
var _uno_hero_specs: Array[Dictionary] = []
var _uno_modes_container: VBoxContainer = null
var _uno_modes_title: Label = null
var _uno_modes_hint: Label = null
var _uno_modes_grid: GridContainer = null
var _uno_mode_tiles: Array[Dictionary] = []
var _fan_glow_violet: TextureRect = null
var _fan_glow_cyan: TextureRect = null
var _bob_time: float = 0.0
var _brand_logo_rect: TextureRect = null
var _sfx: BluffSfx = null

# Phase M3 dynamic mobile containers
var _p_switcher_row: CenterContainer = null
var _p_action_cluster: VBoxContainer = null
var _p_action_row1: HBoxContainer = null
var _p_action_row2: HBoxContainer = null
var _sheet_scroll: ScrollContainer = null
var _sheet_theme_scroll: ScrollContainer = null
var _sheet_theme_wrap: MarginContainer = null
var _sheet_theme_fade_right: TextureRect = null
var _theme_press_active: bool = false
var _theme_press_tid: String = ""
var _theme_press_pos: Vector2 = Vector2.ZERO
var _theme_press_scroll_x: int = 0
var _fps_refresh_accum: float = 0.0
var _sheet_prefs_label: Label = null
var _sheet_prefs_box: BoxContainer = null
var _sheet_settings_card: PanelContainer = null
var _sheet_dev_card: PanelContainer = null
var _sheet_row_dividers: Array[ColorRect] = []
var _sheet_setting_rows: Dictionary = {}
var _sheet_switches: Dictionary = {}
var _sheet_dev_divider: ColorRect = null
var _sheet_dev_label: Label = null
var _sheet_handle: ColorRect = null
var _sheet_handle_row: CenterContainer = null
var _sheet_tweener: Tween = null
var _is_portrait: bool = false
var _back_exit_deadline_ms: int = 0
var _layout_initialized: bool = false
var _last_layout_vp: Vector2 = Vector2(412.0, 915.0)
var _flip_seq: int = 0


func _ready() -> void:
	ViewportManager.apply_orientation_for_game(_selected_game_id)
	_sfx = BluffSfx.new()
	add_child(_sfx)
	_sfx.set_muted(ThemeManager.sound_muted)

	_brand_glyph.visible = false
	var brand_center := CenterContainer.new()
	brand_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	brand_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brand_dot.add_child(brand_center)
	_brand_logo_rect = TextureRect.new()
	_brand_logo_rect.name = "BrandLogoMark"
	_brand_logo_rect.texture = BrandLogoTex
	_brand_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_brand_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_brand_logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_brand_logo_rect.custom_minimum_size = Vector2(32, 22)
	_brand_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_center.add_child(_brand_logo_rect)

	_decorate_action_button(_sound_btn, "sound_on", "Sound", 14, false)
	_decorate_action_button(_customize_btn, "palette", "Themes", 14, false)
	_decorate_action_button(_lan_btn, "wifi", "LAN room", 14, false)
	_decorate_action_button(_online_btn, "globe", "Online room", 14, false)
	_decorate_action_button(_bots_btn, "play", "Play solo", 15, true)

	_build_mobile_containers()
	_apply_fonts()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_refresh_safe_area)
	ViewportManager.layout_mode_changed.connect(_on_layout_mode_changed)
	if _floating_toast_pill != null:
		_floating_toast_pill.set_compact(true)

	_populate_game_switcher()
	_populate_setup_pills()
	_build_uno_modes_grid()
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
	var flip_nodes := _get_reflow_nodes()
	var should_flip := _layout_initialized and (is_port != _is_portrait)
	var old_rects: Dictionary = {}
	var old_vp := _last_layout_vp
	if should_flip:
		Motion.cancel_orientation_reflow(flip_nodes)
		old_rects = Motion.capture_rects(flip_nodes)
	_is_portrait = is_port
	_last_layout_vp = vp_sz
	_layout_initialized = true
	_content_hbox.vertical = is_port
	_content_hbox.add_theme_constant_override("separation", 12 if is_port else 14)
	_main_vbox.add_theme_constant_override("separation", 10 if is_port else 8)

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

	_top_bar_hbox.custom_minimum_size = Vector2(0, 48 if is_port else 42)
	_app_title_label.add_theme_font_size_override("font_size", 18 if is_port else 18)
	_brand_dot.custom_minimum_size = Vector2(38, 30) if is_port else Vector2(40, 30)
	if _brand_logo_rect != null:
		_brand_logo_rect.custom_minimum_size = Vector2(28, 20) if is_port else Vector2(30, 21)
	var ultra_narrow := is_port and vp_sz.x < 375.0
	_sound_btn.custom_minimum_size = Vector2(40, 40) if is_port else Vector2(38, 38)
	_customize_btn.custom_minimum_size = Vector2(40 if ultra_narrow else 94, 40) if is_port else Vector2(38, 38)
	_set_badge_label_visible(_sound_btn, false)
	_set_badge_label_visible(_customize_btn, is_port and (not ultra_narrow))
	_sync_switcher_buttons(is_port, vp_sz)
	_fps_pill.visible = ThemeManager.fps_overlay_enabled and (not is_port)

	# Showcase & Setup cards: uniform 16px radius, airy spacing in 916x412 Landscape
	var hero_margin := _hero_card.get_node_or_null("HeroMargin") as MarginContainer
	if hero_margin != null:
		hero_margin.add_theme_constant_override("margin_top", 12 if is_port else 10)
		hero_margin.add_theme_constant_override("margin_bottom", 12 if is_port else 10)
	var setup_margin := _setup_card.get_node_or_null("SetupMargin") as MarginContainer
	if setup_margin != null:
		setup_margin.add_theme_constant_override("margin_top", 14 if is_port else 10)
		setup_margin.add_theme_constant_override("margin_bottom", 14 if is_port else 10)
	_hero_vbox.add_theme_constant_override("separation", 10 if is_port else 7)
	if is_port:
		_hero_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_hero_card.size_flags_stretch_ratio = 1.0
		_hero_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		_selected_game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_selected_game_title.add_theme_font_size_override("font_size", 29)
		_selected_game_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_selected_game_desc.custom_minimum_size = Vector2(minf(300.0, vp_sz.x - 64.0), 0.0)
		_hero_fan_host.custom_minimum_size = Vector2(256.0, 118.0 if vp_sz.y < 700.0 else 154.0)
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
		_selected_game_title.add_theme_font_size_override("font_size", 24)
		_selected_game_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_selected_game_desc.custom_minimum_size = Vector2.ZERO
		_hero_fan_host.custom_minimum_size = Vector2(226.0, 128.0)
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

		_lan_btn.custom_minimum_size = Vector2(0, 44)
		_lan_btn.size_flags_stretch_ratio = 0.32
		_online_btn.custom_minimum_size = Vector2(0, 44)
		_online_btn.size_flags_stretch_ratio = 0.32
		_bots_btn.custom_minimum_size = Vector2(0, 44)
		_bots_btn.size_flags_stretch_ratio = 0.36
		_set_badge_font_size(_lan_btn, 13)
		_set_badge_font_size(_online_btn, 13)

	# Option pill heights (40px Portrait / 38px Landscape for 916x412 breathing room)
	for btn in _deck_buttons.values():
		(btn as Button).custom_minimum_size = Vector2(0, 40 if is_port else 38)
	for btn in _player_buttons.values():
		(btn as Button).custom_minimum_size = Vector2(0, 40 if is_port else 38)

	# Update 3-card fan proportions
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
	if should_flip:
		_flip_seq += 1
		call_deferred("_run_orientation_flip", _flip_seq, old_rects, old_vp, vp_sz)


func _get_reflow_nodes() -> Array:
	var action_node: Control = _p_action_cluster if _is_portrait else _bottom_action_bar
	return [_top_bar_hbox, _game_switcher_hbox, _hero_card, _setup_card, action_node]


func _run_orientation_flip(seq_id: int, old_rects: Dictionary, old_vp: Vector2, new_vp: Vector2) -> void:
	if seq_id != _flip_seq or not is_inside_tree():
		return
	var nodes := _get_reflow_nodes()
	Motion.animate_orientation_reflow(nodes, old_rects, Motion.DUR_ORIENTATION_REFLOW, old_vp, new_vp)


func _sync_switcher_buttons(is_port: bool, vp_sz: Vector2) -> void:
	if is_port:
		var ultra_narrow := vp_sz.x < 375.0
		var tight := vp_sz.x < 400.0
		_game_switcher_hbox.add_theme_constant_override("separation", 4 if ultra_narrow else 6)
		for gid_var in _game_tab_refs.keys():
			var info: Dictionary = _game_tab_refs[gid_var]
			var btn: Button = info["button"]
			var badge: Dictionary = info["badge"]
			var playable: bool = bool(info["playable"])
			var title_str: String = str(info["title"])
			var lbl: Label = badge["label"]
			if ultra_narrow:
				var short_t := "Drift" if title_str == "Drift Rush" else ("Arena" if title_str == "Arena FPS" else title_str)
				btn.custom_minimum_size = Vector2(56 if playable else 72, 34)
				lbl.text = short_t
				lbl.add_theme_font_size_override("font_size", 11)
			else:
				btn.custom_minimum_size = Vector2(62 if playable else (88 if tight else 94), 34)
				lbl.text = title_str
				lbl.add_theme_font_size_override("font_size", 11 if tight else 12)
	else:
		_game_switcher_hbox.add_theme_constant_override("separation", 8)
		for gid_var in _game_tab_refs.keys():
			var info: Dictionary = _game_tab_refs[gid_var]
			var btn: Button = info["button"]
			var badge: Dictionary = info["badge"]
			var playable: bool = bool(info["playable"])
			var title_str: String = str(info["title"])
			var lbl: Label = badge["label"]
			btn.custom_minimum_size = Vector2(84 if playable else 122, 36)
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
		# Detach from CenterContainer layout positioning and anchor flush bottom full-width (~80% height)
		_customize_center.visible = false
		_reparent_safe(_modal_panel, _customize_overlay)
		var sheet_h := clampf(778.0, 520.0, maxf(520.0, vp_sz.y - float(safe_t) - 10.0))
		_modal_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_modal_panel.offset_left = 0.0
		_modal_panel.offset_right = 0.0
		_modal_panel.offset_bottom = 0.0
		_modal_panel.offset_top = -sheet_h
		_modal_panel.custom_minimum_size = Vector2(vp_sz.x, sheet_h)
		_modal_margin.add_theme_constant_override("margin_left", 20)
		_modal_margin.add_theme_constant_override("margin_right", 20)
		_modal_margin.add_theme_constant_override("margin_top", 12)
		_modal_margin.add_theme_constant_override("margin_bottom", safe_b + 14)
		if _sheet_handle_row != null:
			_sheet_handle_row.visible = true
		_modal_title.add_theme_font_size_override("font_size", 18)
		_modal_close_btn.custom_minimum_size = Vector2(74, 36)
	else:
		_customize_center.visible = true
		_reparent_safe(_modal_panel, _customize_center)
		_modal_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		var mw := minf(760.0, maxf(540.0, vp_sz.x - 32.0))
		var mh := minf(392.0, maxf(300.0, vp_sz.y - 24.0))
		_modal_panel.custom_minimum_size = Vector2(mw, mh)
		_modal_margin.add_theme_constant_override("margin_left", 20)
		_modal_margin.add_theme_constant_override("margin_right", 20)
		_modal_margin.add_theme_constant_override("margin_top", 14)
		_modal_margin.add_theme_constant_override("margin_bottom", 14)
		if _sheet_handle_row != null:
			_sheet_handle_row.visible = false
		_modal_title.add_theme_font_size_override("font_size", 19)
		_modal_close_btn.custom_minimum_size = Vector2(82, 36)

	if _theme_grid != null:
		_theme_grid.columns = 2
	for tid in _swatch_buttons.keys():
		var item: Dictionary = _swatch_buttons[tid]
		var sw_btn: Button = item["button"]
		var is_full := bool(item.get("full_width", false))
		if is_full:
			sw_btn.custom_minimum_size = Vector2(0.0, THEME_FULL_TILE_H if is_port else 66.0)
		else:
			sw_btn.custom_minimum_size = Vector2(0.0, THEME_TILE_H if is_port else 94.0)
		sw_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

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
	ViewportManager.apply_safe_margins(_safe_margin, pad_l, pad_t, pad_r, pad_b)
	if _floating_toast_pill != null:
		var vp_sz := ViewportManager.logical_size
		var insets := ViewportManager.get_logical_safe_insets(get_viewport())
		var tw := minf(380.0 if _is_portrait else 420.0, maxf(240.0, vp_sz.x - 32.0))
		_floating_toast_pill.offset_left = -tw * 0.5
		_floating_toast_pill.offset_right = tw * 0.5
		var top_y := float(int(insets["top"])) + (108.0 if _is_portrait else 10.0)
		_floating_toast_pill.set_top_position(top_y)


func _process(delta: float) -> void:
	if _fps_pill.visible:
		_fps_refresh_accum += delta
		if _fps_refresh_accum >= 0.25:
			_fps_refresh_accum = 0.0
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	var is_uno := (_selected_game_id == "uno")
	if not is_uno and not _hero_cards.is_empty() and _hero_cards.size() == _hero_card_specs.size():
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
	elif is_uno and not _uno_hero_cards.is_empty() and _uno_hero_cards.size() == _uno_hero_specs.size():
		if Motion.reduced_motion:
			for i in range(_uno_hero_cards.size()):
				var base_pos: Vector2 = _uno_hero_specs[i].get("base_pos", _uno_hero_cards[i].position)
				_uno_hero_cards[i].position.y = base_pos.y
		else:
			_bob_time += delta
			for i in range(_uno_hero_cards.size()):
				var base_pos: Vector2 = _uno_hero_specs[i].get("base_pos", _uno_hero_cards[i].position)
				var phase: float = float(_uno_hero_specs[i].get("phase", 0.0))
				_uno_hero_cards[i].position.y = base_pos.y + sin(_bob_time * 1.9 + phase) * 3.0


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
	_uno_hero_cards.clear()
	_uno_hero_specs.clear()

	_fan_glow_violet = _make_radial_glow_rect()
	_fan_glow_cyan = _make_radial_glow_rect()
	_hero_fan_host.add_child(_fan_glow_violet)
	_hero_fan_host.add_child(_fan_glow_cyan)

	var specs := [
		{"instance_id": 1001, "rank": 1, "suit": 0, "angle": -15.5, "shadow": 10, "phase": 0.0},
		{"instance_id": 1002, "rank": 13, "suit": 1, "angle": -1.5, "shadow": 10, "phase": 1.1},
		{"instance_id": 1003, "rank": 12, "suit": 2, "angle": 14.0, "shadow": 10, "phase": 2.2},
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

	var uno_specs := [
		{"instance_id": 2001, "color": UnoCardData.CardColor.RED, "value": UnoCardData.CardValue.SEVEN, "angle": -18.0, "phase": 0.0},
		{"instance_id": 2002, "color": UnoCardData.CardColor.YELLOW, "value": UnoCardData.CardValue.DRAW_TWO, "angle": -6.0, "phase": 0.9},
		{"instance_id": 2003, "color": UnoCardData.CardColor.GREEN, "value": UnoCardData.CardValue.REVERSE, "angle": 6.0, "phase": 1.8},
		{"instance_id": 2004, "color": UnoCardData.CardColor.WILD, "value": UnoCardData.CardValue.WILD, "angle": 18.0, "phase": 2.7},
	]
	for us in uno_specs:
		var ucv := UnoCardViewScene.new()
		ucv.shadow_size_override = 10
		ucv.setup_from_dict({"instance_id": us["instance_id"], "color": us["color"], "value": us["value"]}, false, false)
		ucv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ucv.rotation_degrees = float(us["angle"])
		ucv.visible = false
		_hero_fan_host.add_child(ucv)
		_uno_hero_cards.append(ucv)
		var u_copy: Dictionary = us.duplicate()
		u_copy["base_pos"] = Vector2.ZERO
		u_copy["dx"] = 0.0
		u_copy["dy"] = 0.0
		_uno_hero_specs.append(u_copy)

	_apply_hero_fan_scale(_is_portrait)
	_layout_hero_cards()


func _apply_hero_fan_scale(_is_port: bool) -> void:
	var csz := Vector2(88.0, 122.0)
	var rad := 8
	var dxs := [-114.0, -44.0, 26.0]
	var dys := [-54.0, -64.0, -52.0]
	for i in range(mini(_hero_cards.size(), _hero_card_specs.size())):
		var cv := _hero_cards[i]
		cv.set_custom_card_size(csz, rad)
		cv.pivot_offset = csz * 0.5
		_hero_card_specs[i]["dx"] = dxs[i]
		_hero_card_specs[i]["dy"] = dys[i]

	var u_csz := Vector2(78.0, 109.0)
	var u_dxs := [-106.0, -61.0, -16.0, 29.0]
	var u_dys := [-46.0, -58.0, -58.0, -46.0]
	for j in range(mini(_uno_hero_cards.size(), _uno_hero_specs.size())):
		var ucv := _uno_hero_cards[j]
		ucv.set_custom_card_size(u_csz, 7)
		ucv.pivot_offset = u_csz * 0.5
		_uno_hero_specs[j]["dx"] = u_dxs[j]
		_uno_hero_specs[j]["dy"] = u_dys[j]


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
	for j in range(mini(_uno_hero_cards.size(), _uno_hero_specs.size())):
		var uspec := _uno_hero_specs[j]
		var upos := Vector2(cx + float(uspec["dx"]), cy + float(uspec["dy"]))
		uspec["base_pos"] = upos
		_uno_hero_cards[j].position = upos


func _build_uno_modes_grid() -> void:
	if _setup_vbox == null:
		return
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()
	var reg := ThemeManager.get_regular_font()

	_uno_modes_container = VBoxContainer.new()
	_uno_modes_container.name = "UnoModesContainer"
	_uno_modes_container.visible = false
	_uno_modes_container.add_theme_constant_override("separation", 8)
	_setup_vbox.add_child(_uno_modes_container)
	_setup_vbox.move_child(_uno_modes_container, 0)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	_uno_modes_container.add_child(hdr)

	_uno_modes_title = Label.new()
	_uno_modes_title.text = "UNO modes"
	_uno_modes_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uno_modes_title.add_theme_font_size_override("font_size", 14)
	if semi != null:
		_uno_modes_title.add_theme_font_override("font", semi)
	hdr.add_child(_uno_modes_title)

	_uno_modes_hint = Label.new()
	_uno_modes_hint.text = "All 4 modes ready"
	_uno_modes_hint.add_theme_font_size_override("font_size", 12)
	if reg != null:
		_uno_modes_hint.add_theme_font_override("font", reg)
	hdr.add_child(_uno_modes_hint)

	_uno_modes_grid = GridContainer.new()
	_uno_modes_grid.name = "UnoModesGrid"
	_uno_modes_grid.columns = 2
	_uno_modes_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uno_modes_grid.add_theme_constant_override("h_separation", 8)
	_uno_modes_grid.add_theme_constant_override("v_separation", 8)
	_uno_modes_container.add_child(_uno_modes_grid)
	_uno_mode_tiles.clear()

	for m_info in UnoRulesetScript.get_catalog_modes():
		var mid := str(m_info["id"])
		var mtitle := str(m_info["title"])
		var msub := str(m_info["subtitle"])
		var maccent: Color = m_info["accent"]
		var mplayable := bool(m_info["playable"])

		var btn := Button.new()
		btn.name = "UnoMode_" + mid
		btn.custom_minimum_size = Vector2(0, 68)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = ""
		btn.focus_mode = Control.FOCUS_NONE
		Motion.attach_button_feedback(btn, 8)
		btn.pressed.connect(func() -> void:
			_play_tap_feedback(8)
			if not mplayable:
				_show_toast("Coming in next update", false)
				return
			_selected_uno_mode = mid
			_refresh_uno_mode_tiles()
			_refresh_selected_game()
		)
		_uno_modes_grid.add_child(btn)

		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 8)
		pad.add_theme_constant_override("margin_top", 8)
		pad.add_theme_constant_override("margin_right", 8)
		pad.add_theme_constant_override("margin_bottom", 8)
		btn.add_child(pad)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 3)
		pad.add_child(vb)

		var top_r := HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_theme_constant_override("separation", 5)
		vb.add_child(top_r)

		var swatch := Panel.new()
		swatch.custom_minimum_size = Vector2(9, 9)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(maccent, Color.TRANSPARENT, 999, 0, 0))
		top_r.add_child(swatch)

		var t_lbl := Label.new()
		t_lbl.text = mtitle
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.clip_text = false
		t_lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_lbl.add_theme_font_size_override("font_size", 12)
		if bold != null:
			t_lbl.add_theme_font_override("font", bold)
		top_r.add_child(t_lbl)

		var badge_pill := PanelContainer.new()
		badge_pill.visible = not mplayable
		badge_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b_pad := MarginContainer.new()
		b_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_pad.add_theme_constant_override("margin_left", 5)
		b_pad.add_theme_constant_override("margin_right", 5)
		b_pad.add_theme_constant_override("margin_top", 1)
		b_pad.add_theme_constant_override("margin_bottom", 1)
		badge_pill.add_child(b_pad)
		var b_lbl := Label.new()
		b_lbl.text = "Soon"
		b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_lbl.add_theme_font_size_override("font_size", 9)
		if semi != null:
			b_lbl.add_theme_font_override("font", semi)
		b_pad.add_child(b_lbl)
		top_r.add_child(badge_pill)

		var sub_lbl := Label.new()
		sub_lbl.text = msub
		sub_lbl.clip_text = true
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.add_theme_font_size_override("font_size", 11)
		if reg != null:
			sub_lbl.add_theme_font_override("font", reg)
		vb.add_child(sub_lbl)

		_uno_mode_tiles.append({
			"id": mid,
			"playable": mplayable,
			"accent": maccent,
			"button": btn,
			"title_lbl": t_lbl,
			"sub_lbl": sub_lbl,
			"badge_pill": badge_pill,
			"badge_lbl": b_lbl,
		})


func _refresh_uno_mode_tiles() -> void:
	var tt := ThemeManager.get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var surf_elev: Color = tt["surface_elevated"]
	var surf_sec: Color = tt["surface_secondary"]
	var surf_neut: Color = tt.get("surface_neutral", surf_sec)
	var border_std: Color = tt["border"]
	var theme_acc: Color = tt["accent"]
	var txt_p: Color = tt["text_primary"]
	var txt_s: Color = tt["text_secondary"]
	var txt_m: Color = tt["text_muted"]
	if _uno_modes_title != null:
		_uno_modes_title.add_theme_color_override("font_color", txt_p)
	if _uno_modes_hint != null:
		_uno_modes_hint.add_theme_color_override("font_color", txt_s)
	for tile in _uno_mode_tiles:
		var btn: Button = tile["button"]
		var m_id := str(tile["id"])
		var m_play := bool(tile["playable"])
		var is_sel := m_play and (m_id == _selected_uno_mode)
		var bg := (surf_elev if is_light else surf_sec).lerp(theme_acc, 0.14) if is_sel else (surf_sec if m_play else Color(surf_sec.r, surf_sec.g, surf_sec.b, 0.62))
		var b_col := theme_acc if is_sel else border_std
		ThemeManager.style_button(btn, bg, b_col, txt_p if m_play else txt_m, 16, 2 if is_sel else 1, 4 if is_sel else 0)
		(tile["title_lbl"] as Label).add_theme_color_override("font_color", txt_p if m_play else txt_s)
		(tile["sub_lbl"] as Label).add_theme_color_override("font_color", txt_s if m_play else txt_m)
		var bp: PanelContainer = tile["badge_pill"]
		bp.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surf_neut, border_std, 999, 1, 0))
		(tile["badge_lbl"] as Label).add_theme_color_override("font_color", txt_s)


func _build_populate_divider_anchor() -> void:
	pass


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

	_players_pill_row.add_theme_constant_override("separation", 5)
	for player_n in [2, 3, 4, 5, 6, 7, 8]:
		var p := int(player_n)
		var btn := _create_segment_pill(str(p), 38, "check")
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
	hb.add_theme_constant_override("separation", 3 if label_text.length() <= 2 else 5)
	btn.add_child(hb)

	if not indicator_kind.is_empty():
		var chk := UiIconScene.new()
		chk.configure(indicator_kind, Color.WHITE, Vector2(9, 9) if label_text.length() <= 2 else Vector2(11, 11))
		chk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chk.visible = false
		hb.add_child(chk)
		btn.set_meta("_opt_ind", chk)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	if semi != null:
		lbl.add_theme_font_override("font", semi)
	hb.add_child(lbl)
	btn.set_meta("_opt_label", lbl)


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
	_sheet_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_modal_vbox.add_child(_sheet_scroll)

	var scroll_body := VBoxContainer.new()
	scroll_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.add_theme_constant_override("separation", 10)
	_sheet_scroll.add_child(scroll_body)

	# Section 1: Unified 2x3 Editorial Themes Bento grid (zero scroll rail, zero card style picker)
	_reparent_safe(_table_section_label, scroll_body)
	_table_section_label.text = "Themes"
	_table_section_label.add_theme_font_size_override("font_size", 14)

	# Hide legacy scene placeholders safely so @onready bindings stay intact
	_table_swatches_hbox.visible = false
	_card_section_label.visible = false
	_card_previews_hbox.visible = false
	_sheet_theme_scroll = null
	_sheet_theme_wrap = null
	_sheet_theme_fade_right = null

	_theme_grid = GridContainer.new()
	_theme_grid.name = "ThemeBentoGrid"
	_theme_grid.columns = 2
	_theme_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_theme_grid.add_theme_constant_override("h_separation", 10)
	_theme_grid.add_theme_constant_override("v_separation", 10)
	scroll_body.add_child(_theme_grid)

	for tt in ThemeManager.get_table_themes():
		var tid: String = str(tt["id"])
		var is_full := bool(tt.get("is_light", false))
		var tile := _make_theme_tile(tt, is_full, semi)
		_swatch_buttons[tid] = tile
		if is_full:
			scroll_body.add_child(tile["button"])
		else:
			_theme_grid.add_child(tile["button"])

	# Section 2: Native mobile grouped Preferences card + pill switches, and Developer row below
	_sheet_prefs_label = Label.new()
	_sheet_prefs_label.text = "Preferences"
	_sheet_prefs_label.add_theme_font_size_override("font_size", 14)
	if semi != null:
		_sheet_prefs_label.add_theme_font_override("font", semi)
	scroll_body.add_child(_sheet_prefs_label)

	# Keep legacy @onready toggle nodes safely parked and hidden for compatibility
	_sheet_prefs_box = _prefs_row_hbox
	_sheet_prefs_box.visible = false
	_sheet_row_dividers.clear()
	_sheet_setting_rows.clear()
	_sheet_switches.clear()

	_sheet_settings_card = PanelContainer.new()
	_sheet_settings_card.name = "GroupedSettingsCard"
	_sheet_settings_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.add_child(_sheet_settings_card)

	var sc_margin := MarginContainer.new()
	sc_margin.add_theme_constant_override("margin_left", 12)
	sc_margin.add_theme_constant_override("margin_right", 12)
	sc_margin.add_theme_constant_override("margin_top", 2)
	sc_margin.add_theme_constant_override("margin_bottom", 2)
	_sheet_settings_card.add_child(sc_margin)

	var sc_vb := VBoxContainer.new()
	sc_vb.add_theme_constant_override("separation", 0)
	sc_margin.add_child(sc_vb)

	var pref_specs := [
		{"id": "sound", "icon": "sound_on", "title": "Sound effects", "cb": Callable(self, "_on_toggle_sound")},
		{"id": "haptics", "icon": "haptics", "title": "Haptics", "cb": Callable(self, "_on_toggle_haptics")},
		{"id": "motion", "icon": "motion", "title": "Reduced motion", "cb": Callable(self, "_on_toggle_reduced_motion")},
	]
	for idx in range(pref_specs.size()):
		var spec: Dictionary = pref_specs[idx]
		var rinfo := _make_settings_row(str(spec["icon"]), str(spec["title"]), spec["cb"], semi, 46.0)
		_sheet_setting_rows[spec["id"]] = rinfo
		_sheet_switches[spec["id"]] = rinfo["switch"]
		sc_vb.add_child(rinfo["button"])
		if idx < pref_specs.size() - 1:
			var div := ColorRect.new()
			div.custom_minimum_size = Vector2(0, 1)
			div.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_sheet_row_dividers.append(div)
			sc_vb.add_child(div)

	_sheet_dev_divider = ColorRect.new()
	_sheet_dev_divider.visible = false
	_sheet_dev_divider.custom_minimum_size = Vector2(0, 1)
	_sheet_dev_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_body.add_child(_sheet_dev_divider)

	_sheet_dev_label = Label.new()
	_sheet_dev_label.text = "Developer"
	_sheet_dev_label.add_theme_font_size_override("font_size", 11)
	if semi != null:
		_sheet_dev_label.add_theme_font_override("font", semi)
	scroll_body.add_child(_sheet_dev_label)

	_sheet_dev_card = PanelContainer.new()
	_sheet_dev_card.name = "DeveloperSettingsCard"
	_sheet_dev_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.add_child(_sheet_dev_card)

	var dc_margin := MarginContainer.new()
	dc_margin.add_theme_constant_override("margin_left", 12)
	dc_margin.add_theme_constant_override("margin_right", 12)
	dc_margin.add_theme_constant_override("margin_top", 2)
	dc_margin.add_theme_constant_override("margin_bottom", 2)
	_sheet_dev_card.add_child(dc_margin)

	var fps_rinfo := _make_settings_row("fps", "FPS overlay", Callable(self, "_on_toggle_fps"), semi, 42.0)
	_sheet_setting_rows["fps"] = fps_rinfo
	_sheet_switches["fps"] = fps_rinfo["switch"]
	dc_margin.add_child(fps_rinfo["button"])


func _make_theme_tile(tt: Dictionary, full_width: bool, semi: Font) -> Dictionary:
	var tid: String = str(tt["id"])
	var btn := Button.new()
	btn.name = "ThemeTile_" + tid
	btn.custom_minimum_size = Vector2(0.0, THEME_FULL_TILE_H if full_width else THEME_TILE_H)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	btn.clip_contents = false
	btn.focus_mode = Control.FOCUS_NONE
	Motion.attach_button_feedback(btn, 8)
	btn.pressed.connect(_on_select_table_theme.bind(tid))

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 14 if full_width else 10)
	m.add_theme_constant_override("margin_right", 14 if full_width else 10)
	m.add_theme_constant_override("margin_top", 10 if full_width else 8)
	m.add_theme_constant_override("margin_bottom", 10 if full_width else 8)
	btn.add_child(m)

	var mini_pair := Control.new()
	mini_pair.custom_minimum_size = Vector2(68, 46)
	mini_pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_pair.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var mini_back := _make_sdf_mini_card(
		Vector2(28, 38),
		6.0,
		tt["card_back_fill"],
		tt.get("card_back_rim", Color("#FFFDF9")),
		1.5,
		tt.get("card_back_inner_border", tt["card_back_emblem"]),
		0.85,
		Color(0.0, 0.0, 0.0, 0.26)
	)
	mini_back.position = Vector2(9.0, 4.0)
	mini_back.pivot_offset = Vector2(14.0, 19.0)
	mini_back.rotation_degrees = -12.0
	var mini_crest := TextureRect.new()
	mini_crest.texture = CARD_CREST_TEX
	mini_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mini_crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mini_crest.self_modulate = tt.get("card_back_emblem", tt["card_back_accent"])
	mini_crest.position = Vector2(8.0, 13.0)
	mini_crest.size = Vector2(12.0, 12.0)
	mini_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_back.add_child(mini_crest)
	mini_pair.add_child(mini_back)

	var mini_face := _make_sdf_mini_card(
		Vector2(28, 38),
		6.0,
		tt["card_bg"],
		tt.get("card_border", Color(0.102, 0.114, 0.141, 0.16)),
		0.85,
		Color.TRANSPARENT,
		0.0,
		Color(0.0, 0.0, 0.0, 0.26)
	)
	mini_face.position = Vector2(31.0, 3.0)
	mini_face.pivot_offset = Vector2(14.0, 19.0)
	mini_face.rotation_degrees = 10.0
	var mini_pip := TextureRect.new()
	mini_pip.texture = SUIT_DIAMOND_TEX
	mini_pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mini_pip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mini_pip.self_modulate = tt["suit_red"]
	mini_pip.position = Vector2(8.5, 13.5)
	mini_pip.size = Vector2(11.0, 11.0)
	mini_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_face.add_child(mini_pip)
	mini_pair.add_child(mini_face)

	var lbl := Label.new()
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = false
	lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 13 if full_width else 12)
	if semi != null:
		lbl.add_theme_font_override("font", semi)
	lbl.text = str(tt["name"])
	lbl.add_theme_color_override("font_color", tt["text_primary"])

	# 3 small swatches: [background, surface, accent]
	var dots_hb := HBoxContainer.new()
	dots_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dots_hb.add_theme_constant_override("separation", 4)
	dots_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_col: Color = Color(tt["text_primary"].r, tt["text_primary"].g, tt["text_primary"].b, 0.34)
	for dot_c in [tt["bg_main"], tt["surface_elevated"], tt["accent"]]:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(8, 8) if full_width else Vector2(7, 7)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(dot_c, ring_col, 999, 1, 0))
		dots_hb.add_child(dot)

	if full_width:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(row)
		row.add_child(mini_pair)

		var mid_vb := VBoxContainer.new()
		mid_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mid_vb.add_theme_constant_override("separation", 4)
		mid_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(mid_vb)
		mid_vb.add_child(lbl)

		var tag_row := HBoxContainer.new()
		tag_row.add_theme_constant_override("separation", 8)
		tag_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid_vb.add_child(tag_row)
		var sub_lbl := Label.new()
		sub_lbl.text = "Light theme"
		sub_lbl.add_theme_font_size_override("font_size", 11)
		if semi != null:
			sub_lbl.add_theme_font_override("font", semi)
		sub_lbl.add_theme_color_override("font_color", tt["text_secondary"])
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_row.add_child(sub_lbl)
		tag_row.add_child(dots_hb)

		var chk_spacer := Control.new()
		chk_spacer.custom_minimum_size = Vector2(20, 20)
		chk_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chk_spacer)
	else:
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 6)
		m.add_child(vb)

		var preview_center := CenterContainer.new()
		preview_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		preview_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(preview_center)
		preview_center.add_child(mini_pair)

		var foot_hb := HBoxContainer.new()
		foot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		foot_hb.add_theme_constant_override("separation", 5)
		foot_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(foot_hb)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot_hb.add_child(lbl)
		foot_hb.add_child(dots_hb)

	var chk_badge := _make_check_badge()
	btn.add_child(chk_badge)

	return {
		"button": btn,
		"label": lbl,
		"check_badge": chk_badge,
		"check_icon": chk_badge.get_meta("_check_icon"),
		"preset": tt,
		"full_width": full_width,
	}


func _make_sdf_mini_card(sz: Vector2, rad: float, fill_col: Color, border_col: Color, border_w: float, inner_border_col: Color, inner_w: float, sh_col: Color) -> Control:
	var holder := Control.new()
	holder.size = sz
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := 4.0
	var cr := ColorRect.new()
	cr.position = Vector2(-pad, -pad)
	cr.size = sz + Vector2(pad * 2.0, pad * 2.0)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CARD_EDGE_AA_SHADER
	mat.set_shader_parameter("rect_size", sz)
	mat.set_shader_parameter("shadow_pad", pad)
	mat.set_shader_parameter("corner_radius", rad)
	mat.set_shader_parameter("fill_color", fill_col)
	mat.set_shader_parameter("border_color", border_col)
	mat.set_shader_parameter("border_width", border_w)
	mat.set_shader_parameter("inner_border_color", inner_border_col)
	mat.set_shader_parameter("inner_inset", 4.5)
	mat.set_shader_parameter("inner_width", inner_w)
	mat.set_shader_parameter("rim_alpha", 0.0 if border_w >= 1.2 else 0.14)
	mat.set_shader_parameter("rim_color", Color.WHITE)
	mat.set_shader_parameter("shadow_color", sh_col)
	mat.set_shader_parameter("shadow_size", 3.0)
	mat.set_shader_parameter("shadow_offset", Vector2(0.0, 1.5))
	mat.set_shader_parameter("sheen_strength", 0.03)
	cr.material = mat
	holder.add_child(cr)
	return holder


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
	badge.set_meta("_check_icon", ic)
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


func _on_auto_rotate_changed(_enabled: bool) -> void:
	_refresh_customize_toggles_style()


func _make_appearance_sheet_stylebox(bg: Color, border_col: Color, is_port: bool) -> StyleBoxFlat:
	var tt := ThemeManager.get_table_theme()
	var sh: Color = tt.get("shadow", Color(0.0, 0.0, 0.0, 0.44))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg.r, bg.g, bg.b, 1.0)
	sb.border_color = border_col
	sb.set_border_width_all(1 if border_col != Color.TRANSPARENT else 0)
	if is_port:
		sb.corner_radius_top_left = 26
		sb.corner_radius_top_right = 26
		sb.corner_radius_bottom_left = 0
		sb.corner_radius_bottom_right = 0
		sb.shadow_size = 20
		sb.shadow_offset = Vector2(0.0, -4.0)
		sb.shadow_color = sh
	else:
		sb.set_corner_radius_all(26)
		sb.shadow_size = 24
		sb.shadow_offset = Vector2(0.0, 10.0)
		sb.shadow_color = sh
	return sb


func _apply_theme(animate: bool) -> void:
	var tt := ThemeManager.get_table_theme()
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var muted_col: Color = tt["text_muted"]
	var accent: Color = tt["accent"]
	var accent_fg: Color = tt["accent_text"]
	var primary_btn: Color = tt["primary_btn"]
	var primary_fg: Color = tt["primary_btn_text"]
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var border_std: Color = tt["border"]
	var is_light := bool(tt.get("is_light", false))
	var icon_accent: Color = primary_btn if is_light else accent

	# Clean edge-to-edge atmospheric gradient across ALL tabs (Bluff & UNO)
	ThemeManager.apply_table_backdrop(_background, animate, false, Vector2(0.5, 0.2), 0.0, 0.16, false)

	_brand_dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_std, 10, 1, 0))
	_brand_glyph.add_theme_color_override("font_color", icon_accent)
	_app_title_label.add_theme_color_override("font_color", text_col)

	_fps_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_std, 999, 1, 6, Vector2(0, 2)))
	_fps_label.add_theme_color_override("font_color", sec_col)

	ThemeManager.style_button(_sound_btn, surface, border_std, text_col, 999, 1, 4)
	ThemeManager.style_button(_customize_btn, surface, border_std, text_col, 999, 1, 4)
	_set_badge_color(_sound_btn, text_col, tt["error"] if ThemeManager.sound_muted else sec_col)
	_set_badge_color(_customize_btn, text_col, icon_accent)

	# Elevated Bento Hero card with restrained subtle depth and themed border
	ThemeManager.morph_panel_style(_hero_card, surface, border_std, 24, 1, 14, Vector2(0, 6), animate, 0.22)
	ThemeManager.morph_panel_style(_hero_bg_clip, surface, Color.TRANSPARENT, 24, 0, 0, Vector2.ZERO, animate, 0.22)
	ThemeManager.attach_specular_rim(_hero_card, 24, 0.14, 0.03)
	_update_hero_gradient(tt)
	_update_fan_glow_colors(tt)
	_selected_game_title.add_theme_color_override("font_color", text_col)
	_selected_game_desc.add_theme_color_override("font_color", sec_col)
	ThemeManager.morph_panel_style(_hero_summary_pill, elevated, border_std, 999, 1, 0, Vector2.ZERO, animate, 0.22)
	ThemeManager.attach_specular_rim(_hero_summary_pill, 999, 0.12, 0.02)
	_hero_summary_label.add_theme_color_override("font_color", sec_col)

	for cv in _hero_cards:
		cv.apply_theme_colors()

	ThemeManager.morph_panel_style(_setup_card, surface, border_std, 24, 1, 12, Vector2(0, 4), animate, 0.22)
	_rules_title.add_theme_color_override("font_color", text_col)
	_rule_summary_label.add_theme_color_override("font_color", sec_col)
	_decks_title.add_theme_color_override("font_color", text_col)
	_players_title.add_theme_color_override("font_color", text_col)
	_action_divider.color = border_std

	var sec_action_bg: Color = tt.get("lan_online_bg", elevated)
	var sec_action_fg: Color = tt.get("lan_online_text", text_col)
	var sec_action_border := Color.TRANSPARENT if is_light else border_std
	var sec_action_bw := 0 if is_light else 1
	ThemeManager.style_button(_sound_btn, surface, border_std, text_col, 999, 1, 4)
	ThemeManager.style_button(_customize_btn, surface, border_std, text_col, 999, 1, 4)
	ThemeManager.style_button(_lan_btn, sec_action_bg, sec_action_border, sec_action_fg, 999, sec_action_bw, 6)
	ThemeManager.style_button(_online_btn, sec_action_bg, sec_action_border, sec_action_fg, 999, sec_action_bw, 6)
	ThemeManager.style_button(_bots_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 12)
	_set_badge_color(_lan_btn, sec_action_fg, sec_action_fg if is_light else accent)
	_set_badge_color(_online_btn, sec_action_fg, sec_action_fg if is_light else sec_col)
	_set_badge_color(_bots_btn, primary_fg, primary_fg)

	# 100% solid opaque elevated sheets
	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	var scrim_col := Motion.get_scrim_color(-1.0)
	_customize_overlay.color = scrim_col
	_custom_overlay.color = scrim_col
	_modal_panel.add_theme_stylebox_override("panel", _make_appearance_sheet_stylebox(solid_modal, border_std, _is_portrait))
	if _sheet_handle != null:
		_sheet_handle.color = Color(muted_col.r, muted_col.g, muted_col.b, 0.55)
	_modal_title.add_theme_color_override("font_color", text_col)
	_table_section_label.add_theme_color_override("font_color", sec_col)
	_card_section_label.add_theme_color_override("font_color", sec_col)
	if _sheet_prefs_label != null:
		_sheet_prefs_label.add_theme_color_override("font_color", sec_col)
	if _sheet_settings_card != null:
		_sheet_settings_card.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_std, 18, 1, 0))
	if _sheet_dev_card != null:
		_sheet_dev_card.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_std, 18, 1, 0))
	var hairline := border_std
	for div_c in _sheet_row_dividers:
		div_c.color = hairline
	if _sheet_dev_divider != null:
		_sheet_dev_divider.color = hairline
	if _sheet_dev_label != null:
		_sheet_dev_label.add_theme_color_override("font_color", muted_col)
	ThemeManager.style_button(_modal_close_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 6)

	ThemeManager.morph_panel_style(_custom_modal_panel, solid_modal, border_std, 26, 1, 26, Vector2(0, 10), animate, 0.22)
	_custom_title.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_custom_apply_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 6)
	for child in _custom_modal_panel.find_children("*Lbl", "Label", true, false):
		(child as Label).add_theme_color_override("font_color", sec_col)

	_refresh_game_tabs_style()
	_refresh_setup_pills()
	_refresh_uno_mode_tiles()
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
	var pill_bg: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var accent_fg: Color = tt["accent_text"]
	var primary_btn: Color = tt["primary_btn"]
	var sec_col: Color = tt["text_secondary"]
	var border_std: Color = tt["border"]
	var is_light := bool(tt.get("is_light", false))

	var sel_border: Color = primary_btn if is_light else Color.TRANSPARENT
	var sel_bw := 2 if is_light else 0
	ThemeManager.style_button(
		btn,
		accent if active else pill_bg,
		sel_border if active else border_std,
		accent_fg if active else sec_col,
		14,
		sel_bw if active else 1,
		6 if active else 0
	)
	if btn.has_meta("_opt_label"):
		var lbl := btn.get_meta("_opt_label") as Label
		if lbl != null:
			lbl.add_theme_color_override("font_color", accent_fg if active else sec_col)
	if btn.has_meta("_opt_ind"):
		var ind := btn.get_meta("_opt_ind") as UiIconScene
		if ind != null:
			ind.visible = active
			ind.icon_color = accent_fg


func _update_hero_gradient(tt: Dictionary) -> void:
	var surface: Color = tt["surface_elevated"]
	var top_col: Color = tt.get("hero_top", surface.lerp(tt["accent"], 0.10))
	var bot_col: Color = tt.get("hero_bottom", surface)
	var grad := Gradient.new()
	grad.set_color(0, top_col)
	grad.set_color(1, bot_col)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.15, 0.0)
	tex.fill_to = Vector2(0.85, 1.0)
	_hero_gradient.texture = tex


func _refresh_game_tabs_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var surface_sec: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var accent_fg: Color = tt["accent_text"]
	var primary_btn: Color = tt["primary_btn"]
	var muted_col: Color = tt["text_muted"]
	var border_std: Color = tt["border"]
	var is_light := bool(tt.get("is_light", false))

	for gid_var in _game_tab_refs.keys():
		var info: Dictionary = _game_tab_refs[gid_var]
		var btn: Button = info["button"]
		var badge: Dictionary = info["badge"]
		var playable: bool = bool(info["playable"])
		var is_active := playable and (str(gid_var) == _selected_game_id)
		var lbl: Label = badge["label"]
		var ic: UiIconScene = badge["icon"]
		if is_active:
			var active_border: Color = primary_btn if is_light else Color.TRANSPARENT
			ThemeManager.style_button(btn, accent, active_border, accent_fg, 999, 2 if is_light else 0, 6)
			lbl.add_theme_color_override("font_color", accent_fg)
			ic.icon_color = accent_fg
		else:
			ThemeManager.style_button(btn, Color(surface_sec.r, surface_sec.g, surface_sec.b, 0.72), border_std, muted_col, 999, 1, 0)
			lbl.add_theme_color_override("font_color", muted_col)
			ic.icon_color = muted_col


func _refresh_selected_game() -> void:
	var game := GameRegistry.get_game(_selected_game_id)
	if game.is_empty():
		return
	var is_uno := (_selected_game_id == "uno")
	_selected_game_title.text = str(game.get("title", "Bluff"))
	if is_uno:
		var is_mercy := (_selected_uno_mode == "uno_no_mercy")
		var is_flip := (_selected_uno_mode == "uno_flip")
		var is_liars := (_selected_uno_mode == "uno_liars" or _selected_uno_mode == "liars_uno")
		if is_liars:
			_selected_game_desc.text = "Bluff face-down claims, catch lies — LIAR'S WILD always passes!"
			_hero_summary_label.text = "Liar's UNO  ·  112 Cards  ·  4 Players"
		elif is_flip:
			_selected_game_desc.text = "Double-sided Light & Dark decks — FLIP transforms every hand!"
			_hero_summary_label.text = "UNO Flip  ·  112 Cards  ·  4 Players"
		elif is_mercy:
			_selected_game_desc.text = "Stacking penalties, 25-card Mercy KO & 7-swaps."
			_hero_summary_label.text = "UNO No Mercy  ·  168 Cards  ·  4 Players"
		else:
			_selected_game_desc.text = "Match colors & numbers fast — shout UNO! at 1 card."
			_hero_summary_label.text = "UNO Classic  ·  108 Cards  ·  4 Players"

		var hero_cards_data := []
		if is_liars:
			hero_cards_data = [
				[UnoCardData.CardColor.RED, UnoCardData.CardValue.SEVEN, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.WILD, UnoCardData.CardValue.WILD_DRAW_FOUR, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.WILD, UnoCardData.CardValue.LIARS_WILD, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.BLUE, UnoCardData.CardValue.REVERSE, UnoCardData.DeckSide.LIGHT],
			]
		elif is_flip:
			hero_cards_data = [
				[UnoCardData.CardColor.RED, UnoCardData.CardValue.FLIP, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.YELLOW, UnoCardData.CardValue.DRAW_ONE, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.TEAL, UnoCardData.CardValue.DRAW_FIVE, UnoCardData.DeckSide.DARK],
				[UnoCardData.CardColor.WILD, UnoCardData.CardValue.WILD_DRAW_COLOR, UnoCardData.DeckSide.DARK],
			]
		elif is_mercy:
			hero_cards_data = [
				[UnoCardData.CardColor.RED, UnoCardData.CardValue.DRAW_FOUR, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.WILD, UnoCardData.CardValue.WILD_COLOR_ROULETTE, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.GREEN, UnoCardData.CardValue.SKIP_EVERYONE, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.WILD, UnoCardData.CardValue.WILD_DRAW_TEN, UnoCardData.DeckSide.LIGHT],
			]
		else:
			hero_cards_data = [
				[UnoCardData.CardColor.RED, UnoCardData.CardValue.SEVEN, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.YELLOW, UnoCardData.CardValue.DRAW_TWO, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.GREEN, UnoCardData.CardValue.REVERSE, UnoCardData.DeckSide.LIGHT],
				[UnoCardData.CardColor.WILD, UnoCardData.CardValue.WILD, UnoCardData.DeckSide.LIGHT],
			]
		for k in range(mini(_uno_hero_cards.size(), hero_cards_data.size())):
			var triple: Array = hero_cards_data[k]
			_uno_hero_cards[k].set_card_data(2001 + k, int(triple[0]), int(triple[1]), int(triple[2]))
	else:
		_selected_game_desc.text = "Play face-down claims, catch lies, empty your hand."

	for cv in _hero_cards:
		cv.visible = not is_uno
	for ucv in _uno_hero_cards:
		ucv.visible = is_uno

	var max_p := GameRegistryScript.get_mode_max_players(_selected_game_id, _selected_uno_mode)
	_selected_player_count = clampi(_selected_player_count, 2, max_p)

	if _rules_section != null:
		_rules_section.visible = not is_uno
	if _decks_row != null:
		_decks_row.visible = not is_uno
	if _players_row != null:
		_players_row.visible = true
	if _uno_modes_container != null:
		_uno_modes_container.visible = is_uno
	if _online_btn != null:
		_online_btn.visible = not is_uno

	for p in _player_buttons.keys():
		(_player_buttons[p] as Button).visible = (int(p) <= max_p)

	_apply_theme(true)
	_layout_hero_cards()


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

	var max_p := GameRegistryScript.get_mode_max_players(_selected_game_id, _selected_uno_mode)
	_selected_player_count = clampi(_selected_player_count, 2, max_p)
	for p in _player_buttons.keys():
		var btn: Button = _player_buttons[p]
		btn.visible = (int(p) <= max_p)
		_style_option_pill(btn, int(p) == _selected_player_count, tt)

	var deck_word := "1 Deck" if _selected_deck_count == 1 else "%d Decks" % _selected_deck_count
	if _selected_game_id == "uno":
		if _selected_uno_mode == "uno_liars" or _selected_uno_mode == "liars_uno":
			_hero_summary_label.text = "Liar's UNO  ·  112 Cards  ·  %d Players" % _selected_player_count
		elif _selected_uno_mode == "uno_flip":
			_hero_summary_label.text = "UNO Flip  ·  112 Cards  ·  %d Players" % _selected_player_count
		elif _selected_uno_mode == "uno_no_mercy":
			_hero_summary_label.text = "UNO No Mercy  ·  168 Cards  ·  %d Players" % _selected_player_count
		else:
			_hero_summary_label.text = "UNO Classic  ·  108 Cards  ·  %d Players" % _selected_player_count
	else:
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
	for tid in _swatch_buttons.keys():
		var item: Dictionary = _swatch_buttons[tid]
		var btn: Button = item["button"]
		var lbl: Label = item["label"]
		var chk_badge: PanelContainer = item["check_badge"]
		var chk_ic: UiIconScene = item["check_icon"]
		var preset: Dictionary = item["preset"]
		var tile_bg: Color = preset["bg_main"]
		var tile_ink: Color = preset["text_primary"]
		var tile_accent: Color = preset["accent"]
		var tile_on_accent: Color = preset["accent_text"]
		var tile_border: Color = preset["border"]
		var is_cur := str(tid) == ThemeManager.current_table_theme_id
		var border_col := tile_accent if is_cur else tile_border
		var border_w := 2 if is_cur else 1
		ThemeManager.style_button(btn, tile_bg, border_col, tile_ink, 20, border_w, 6 if is_cur else 2)
		lbl.add_theme_color_override("font_color", tile_ink)
		chk_badge.visible = is_cur
		if is_cur:
			chk_badge.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tile_accent, Color.TRANSPARENT, 999, 0, 2, Vector2(0, 1)))
			if chk_ic != null:
				chk_ic.icon_color = tile_on_accent


func _refresh_customize_toggles_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var accent_fg: Color = tt["accent_text"]
	var primary_btn: Color = tt["primary_btn"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var muted_col: Color = tt["text_muted"]
	var border_std: Color = tt["border"]
	var is_light := bool(tt.get("is_light", false))

	var sound_on := not ThemeManager.sound_muted
	var hap_on := Motion.haptics_enabled
	var rm_on := Motion.reduced_motion
	var fps_on := ThemeManager.fps_overlay_enabled

	_modal_sound_toggle.text = "Sound effects: %s" % ("On" if sound_on else "Off")
	_modal_haptics_toggle.text = "Haptics: %s" % ("On" if hap_on else "Off")
	_modal_reduced_motion_toggle.text = "Reduced motion: %s" % ("On" if rm_on else "Off")
	_modal_fps_toggle.text = "FPS overlay: %s" % ("On" if fps_on else "Off")

	var state_map := {
		"sound": sound_on,
		"haptics": hap_on,
		"motion": rm_on,
		"fps": fps_on,
	}
	var off_track: Color = tt["toggle_off"]
	var thumb_col := Color.WHITE
	for rid in _sheet_setting_rows.keys():
		var rinfo: Dictionary = _sheet_setting_rows[rid]
		var rbtn: Button = rinfo["button"]
		var r_icon: UiIconScene = rinfo["icon"]
		var r_lbl: Label = rinfo["label"]
		var r_sw: PillToggleSwitch = rinfo["switch"]
		var is_on := bool(state_map.get(rid, false))
		var is_dev := str(rid) == "fps"
		var hov_col := Color(text_col.r, text_col.g, text_col.b, 0.06)
		ThemeManager.style_button(rbtn, Color.TRANSPARENT, Color.TRANSPARENT, text_col, 10, 0, 0)
		rbtn.add_theme_stylebox_override("hover", ThemeManager.make_stylebox(hov_col, Color.TRANSPARENT, 10, 0, 0))
		rbtn.add_theme_stylebox_override("pressed", ThemeManager.make_stylebox(hov_col, Color.TRANSPARENT, 10, 0, 0))
		r_lbl.add_theme_color_override("font_color", muted_col if (is_dev and not is_on) else text_col)
		if str(rid) == "sound":
			r_icon.kind = "sound_on" if is_on else "sound_off"
		var active_ic_col: Color = primary_btn if is_light else accent
		r_icon.icon_color = active_ic_col if is_on else (muted_col if is_dev else sec_col)
		r_sw.apply_theme_colors(accent, off_track, border_std, thumb_col, accent_fg, sec_col, tt["bg_main"])
		r_sw.set_checked_immediate(is_on)

	ThemeManager.style_button(_modal_sound_toggle, accent if sound_on else pill_bg, border_std, accent_fg if sound_on else sec_col, 12, 1, 0)
	ThemeManager.style_button(_modal_haptics_toggle, accent if hap_on else pill_bg, border_std, accent_fg if hap_on else sec_col, 12, 1, 0)
	ThemeManager.style_button(_modal_reduced_motion_toggle, accent if rm_on else pill_bg, border_std, accent_fg if rm_on else sec_col, 12, 1, 0)
	ThemeManager.style_button(_modal_fps_toggle, accent if fps_on else pill_bg, border_std, accent_fg if fps_on else sec_col, 12, 1, 0)


func _make_settings_row(icon_kind: String, title_text: String, cb: Callable, font_res: Font, row_h: float) -> Dictionary:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, row_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(cb)

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 4)
	m.add_theme_constant_override("margin_right", 4)
	btn.add_child(m)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(hb)

	var ic := UiIconScene.new()
	ic.configure(icon_kind, Color.WHITE, Vector2(18, 18))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ic)

	var lbl := Label.new()
	lbl.text = title_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14 if row_h >= 46.0 else 13)
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)

	var sw := ToggleSwitchScene.new()
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(sw)

	return {"button": btn, "icon": ic, "label": lbl, "switch": sw}


func _on_theme_rail_scrolled(_val: float) -> void:
	if _theme_press_active and _sheet_theme_scroll != null:
		if absi(_sheet_theme_scroll.scroll_horizontal - _theme_press_scroll_x) >= 8:
			_theme_press_active = false
	_update_theme_rail_fade()


func _on_theme_tile_gui_input(event: InputEvent, tid: String, _btn: Button) -> void:
	if _sheet_theme_scroll == null:
		return
	if event is InputEventMouseMotion and _theme_press_active and _theme_press_tid == tid:
		var mm := event as InputEventMouseMotion
		var dist := mm.global_position.distance_to(_theme_press_pos)
		var scroll_d := absi(_sheet_theme_scroll.scroll_horizontal - _theme_press_scroll_x)
		if dist >= 12.0 or scroll_d >= 8:
			_theme_press_active = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var cur_scroll := _sheet_theme_scroll.scroll_horizontal
		if mb.pressed:
			_theme_press_active = true
			_theme_press_tid = tid
			_theme_press_pos = mb.global_position
			_theme_press_scroll_x = cur_scroll
		elif _theme_press_active and _theme_press_tid == tid:
			_theme_press_active = false
			if mb.global_position.distance_to(_theme_press_pos) < 12.0 and absi(cur_scroll - _theme_press_scroll_x) < 8:
				_on_select_table_theme(tid)


func _update_theme_rail_fade() -> void:
	if _sheet_theme_fade_right == null or _sheet_theme_scroll == null:
		return
	var hbar := _sheet_theme_scroll.get_h_scroll_bar()
	var bar_max := (hbar.max_value - hbar.page) if hbar != null else 0.0
	var content_w := _sheet_theme_wrap.get_combined_minimum_size().x if _sheet_theme_wrap != null else (_table_swatches_hbox.get_combined_minimum_size().x if _table_swatches_hbox != null else 0.0)
	var layout_max := content_w - _sheet_theme_scroll.size.x
	var max_s := maxf(0.0, maxf(bar_max, layout_max))
	var cur := float(_sheet_theme_scroll.scroll_horizontal)
	_sheet_theme_fade_right.visible = max_s > 4.0 and cur < max_s - 2.0


func _on_toggle_auto_rotate() -> void:
	var nxt := ViewportManager.toggle_auto_rotate()
	if _sfx != null and not ThemeManager.sound_muted:
		_sfx.play_sfx("toggle_on" if nxt else "toggle_off", 8)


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
		_sfx.play_sfx("toggle_on")


func _on_toggle_reduced_motion() -> void:
	var nxt := Motion.toggle_reduced_motion()
	if _sfx != null and not ThemeManager.sound_muted:
		_sfx.play_sfx("toggle_on" if nxt else "toggle_off", 8)


func _on_toggle_haptics() -> void:
	var nxt := Motion.toggle_haptics()
	if _sfx != null and not ThemeManager.sound_muted:
		_sfx.play_sfx("toggle_on" if nxt else "toggle_off", 12)


func _on_toggle_fps() -> void:
	ThemeManager.set_fps_overlay_enabled(not ThemeManager.fps_overlay_enabled)
	if _sfx != null and not ThemeManager.sound_muted:
		_sfx.play_sfx("toggle_on" if ThemeManager.fps_overlay_enabled else "toggle_off", 8)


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
		var target_y := roundf(vp_h - sheet_h)
		_modal_panel.scale = Vector2.ONE
		Motion.animate_frosted_in(_customize_overlay, 0.74, Motion.DUR_SCRIM_BLUR)
		if Motion.reduced_motion or not is_inside_tree():
			_modal_panel.position = Vector2(0.0, target_y)
			return
		_modal_panel.position = Vector2(0.0, roundf(vp_h))
		_sheet_tweener = create_tween()
		_sheet_tweener.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_sheet_tweener.tween_property(_modal_panel, "position:y", target_y, Motion.DUR_MODAL_ENTER)
		_sheet_tweener.tween_callback(func() -> void:
			if is_instance_valid(_modal_panel):
				_modal_panel.position = Vector2(0.0, target_y)
				_modal_panel.scale = Vector2.ONE
		)
	else:
		Motion.open_modal(_customize_overlay, _modal_panel, Motion.DUR_MODAL_ENTER)


func _close_customize() -> void:
	_play_tap_feedback(6)
	if _is_portrait:
		if _sheet_tweener != null and _sheet_tweener.is_valid():
			_sheet_tweener.kill()
		Motion.animate_frosted_out(_customize_overlay, Callable(), Motion.DUR_MODAL_EXIT)
		if Motion.reduced_motion or not is_inside_tree():
			_customize_overlay.visible = false
			return
		var vp_h := ViewportManager.logical_size.y
		if vp_h < 100.0:
			vp_h = 915.0
		_sheet_tweener = create_tween()
		_sheet_tweener.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_sheet_tweener.tween_property(_modal_panel, "position:y", vp_h, Motion.DUR_MODAL_EXIT)
		_sheet_tweener.tween_callback(func() -> void:
			if is_instance_valid(_customize_overlay):
				_customize_overlay.visible = false
			if is_instance_valid(_modal_panel):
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


func _on_game_tile_pressed(gid: String, playable: bool, title_str: String) -> void:
	_play_tap_feedback(8)
	if not playable:
		_show_toast("%s is coming soon." % title_str, false)
		return
	_selected_game_id = gid
	_refresh_selected_game()


func _build_match_payload() -> Dictionary:
	var max_p := GameRegistryScript.get_mode_max_players(_selected_game_id, _selected_uno_mode)
	var eff_players := clampi(_selected_player_count, 2, max_p)
	if _selected_game_id == "uno":
		return {
			"game_id": "uno",
			"uno_mode": _selected_uno_mode,
			"player_count": eff_players,
		}
	return {
		"rule_preset": _selected_rule_preset,
		"deck_count": _selected_deck_count,
		"player_count": eff_players,
		"custom_caller_mode": _custom_caller_mode,
		"custom_allow_pass": _custom_allow_pass,
		"custom_max_cards": _custom_max_cards,
		"custom_sequential": _custom_sequential,
	}


func _on_play_bots_pressed() -> void:
	_play_tap_feedback(12)
	var max_p := GameRegistryScript.get_mode_max_players(_selected_game_id, _selected_uno_mode)
	var eff_players := clampi(_selected_player_count, 2, max_p)
	var bot_count := clampi(eff_players - 1, 1, 7)
	NetworkManager.configure_offline_bots(bot_count)
	var res := NetworkManager.request_match_start(_selected_game_id, _build_match_payload())
	if res.get("ok", false):
		var scene_path := str(res.get("entry_scene", ""))
		if not scene_path.is_empty():
			ViewportManager.apply_orientation_for_game(_selected_game_id)
			get_tree().change_scene_to_file(scene_path)
			return
	_show_toast(str(res.get("error", "Unable to start match.")), true)


func _on_lan_pressed() -> void:
	_play_tap_feedback(10)
	NetworkManager.configure_offline_bots(0)
	var max_p := GameRegistryScript.get_mode_max_players(_selected_game_id, _selected_uno_mode)
	var eff_players := clampi(_selected_player_count, 2, max_p)
	NetworkManager.apply_hub_preferences({
		"game_id": _selected_game_id,
		"uno_mode": _selected_uno_mode,
		"rule_preset": _selected_rule_preset,
		"deck_count": _selected_deck_count,
		"target_players": eff_players,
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
	var lower := msg.to_lower()
	if lower.contains("coming soon") or lower.contains("arrive soon") or lower.contains("coming in next update"):
		kind = "cyan"
	if _floating_toast_pill != null:
		_floating_toast_pill.show_toast(msg, kind, 2.3)


func _play_tap_feedback(ms: int = 8) -> void:
	ThemeManager.vibrate_tap(ms)
	if _sfx != null and not ThemeManager.sound_muted:
		_sfx.play_sfx("select")
