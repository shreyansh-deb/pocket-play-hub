extends Control
## Native phone-first Pocket Play launcher (960x440 baseline): top switcher pills,
## tabletop Hero Showcase + live angled 3-card fan, snug touch setup, and bottom thumb action bar.

const CardViewScene := preload("res://games/bluff/ui/CardView.gd")
const SuitIconScene := preload("res://hub/ui/SuitIcon.gd")
const UiIconScene := preload("res://hub/ui/UiIcon.gd")
const ToastBannerScene := preload("res://hub/ui/ToastBanner.gd")

const RULE_OPTIONS := [
	{"id": BluffConfig.RulePreset.INDIAN_FREE_RANK, "label": "Free-Rank", "hint": "Free lead on clear • Anyone calls"},
	{"id": BluffConfig.RulePreset.SEQUENTIAL_A_TO_K, "label": "Sequential", "hint": "Cycles A–K • Strict order"},
	{"id": BluffConfig.RulePreset.CUSTOM, "label": "Custom", "hint": "Tap to customize rules"},
]

const UPCOMING_TILES := [
	{"id": "drift_rush", "title": "Drift Rush"},
	{"id": "arena_fps", "title": "Arena FPS"},
]

@onready var _background: ColorRect = $Background
@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _brand_dot: PanelContainer = $SafeMargin/MainVBox/TopBarHBox/BrandHBox/BrandDot
@onready var _brand_glyph: Label = $SafeMargin/MainVBox/TopBarHBox/BrandHBox/BrandDot/BrandGlyph
@onready var _app_title_label: Label = $SafeMargin/MainVBox/TopBarHBox/BrandHBox/AppTitleLabel
@onready var _game_switcher_hbox: HBoxContainer = $SafeMargin/MainVBox/TopBarHBox/GameSwitcherHBox
@onready var _fps_pill: PanelContainer = $SafeMargin/MainVBox/TopBarHBox/TopActionsHBox/FpsPill
@onready var _fps_label: Label = $SafeMargin/MainVBox/TopBarHBox/TopActionsHBox/FpsPill/FpsMargin/FpsLabel
@onready var _sound_btn: Button = $SafeMargin/MainVBox/TopBarHBox/TopActionsHBox/SoundButton
@onready var _customize_btn: Button = $SafeMargin/MainVBox/TopBarHBox/TopActionsHBox/CustomizeButton

@onready var _hero_card: PanelContainer = $SafeMargin/MainVBox/ContentHBox/HeroCard
@onready var _hero_bg_clip: Panel = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroBgClip
@onready var _hero_gradient: TextureRect = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroBgClip/HeroGradient
@onready var _selected_game_title: Label = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/SelectedGameTitle
@onready var _selected_game_desc: Label = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/SelectedGameDesc
@onready var _hero_fan_host: Control = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/HeroFanHost
@onready var _hero_summary_pill: PanelContainer = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/HeroSummaryPill
@onready var _hero_summary_label: Label = $SafeMargin/MainVBox/ContentHBox/HeroCard/HeroMargin/HeroVBox/HeroSummaryPill/HeroSummaryMargin/HeroSummaryLabel

@onready var _setup_card: PanelContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard
@onready var _rules_title: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesHeaderHBox/RulesTitle
@onready var _rule_summary_label: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesHeaderHBox/RuleSummaryLabel
@onready var _rules_pill_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/RulesSectionVBox/RulesPillRow
@onready var _decks_title: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/DecksRow/DecksTitle
@onready var _decks_pill_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/DecksRow/DecksPillRow
@onready var _players_title: Label = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/PlayersRow/PlayersTitle
@onready var _players_pill_row: HBoxContainer = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/PlayersRow/PlayersPillRow
@onready var _action_divider: ColorRect = $SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/ActionDivider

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
@onready var _modal_panel: PanelContainer = $CustomizeOverlay/Center/ModalPanel
@onready var _modal_title: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ModalHeader/ModalTitle
@onready var _modal_close_btn: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ModalHeader/CloseButton
@onready var _table_section_label: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/TableSectionLabel
@onready var _table_swatches_hbox: HBoxContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/TableSwatchesHBox
@onready var _card_section_label: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/CardSectionLabel
@onready var _card_previews_hbox: HBoxContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/CardPreviewsHBox
@onready var _modal_sound_toggle: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/PrefsRowHBox/ModalSoundToggle
@onready var _modal_reduced_motion_toggle: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/PrefsRowHBox/ModalReducedMotionToggle
@onready var _modal_fps_toggle: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/PrefsRowHBox/ModalFpsToggle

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

	_apply_fonts()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_refresh_safe_area)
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

	_apply_theme(false)
	_sync_fps_visibility()
	_sync_sound_buttons()
	_refresh_selected_game()
	_refresh_setup_pills()

	var pending := NetworkManager.consume_pending_toast()
	if not pending.is_empty():
		_show_toast(pending, false)


func _refresh_safe_area() -> void:
	ThemeManager.apply_safe_margins(_safe_margin, 16, 12, 16, 14)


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


func _wire_signals() -> void:
	for btn in [
		_sound_btn, _customize_btn, _bots_btn, _lan_btn, _online_btn,
		_modal_close_btn, _modal_sound_toggle, _modal_reduced_motion_toggle, _modal_fps_toggle,
		_custom_apply_btn, _caller_anyone_btn, _caller_next_btn,
		_pass_allow_btn, _pass_block_btn, _seq_free_btn, _seq_strict_btn,
	]:
		Motion.attach_button_feedback(btn)

	_sound_btn.pressed.connect(_on_toggle_sound)
	_modal_sound_toggle.pressed.connect(_on_toggle_sound)
	_modal_reduced_motion_toggle.pressed.connect(_on_toggle_reduced_motion)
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
		var pill := _create_top_switcher_pill(uid, "%s • Soon" % title, false, title)
		_game_tab_refs[uid] = pill
		_game_switcher_hbox.add_child(pill["button"])


func _create_top_switcher_pill(gid: String, label_text: String, playable: bool, title_str: String) -> Dictionary:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(96 if playable else 146, 38)
	btn.text = ""
	btn.tooltip_text = title_str
	var badge := _decorate_action_button(
		btn,
		"dot" if playable else "lock",
		label_text,
		14 if playable else 12,
		playable,
		Vector2(8, 8) if playable else Vector2(11, 11)
	)
	Motion.attach_button_feedback(btn, 8)
	btn.pressed.connect(_on_game_tile_pressed.bind(gid, playable, title_str))
	return {"id": gid, "playable": playable, "button": btn, "badge": badge}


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
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	btn.add_child(hb)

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

	var entry := {"icon": ic, "label": lbl, "hbox": hb}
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
		{"instance_id": 1001, "rank": 1, "suit": 0, "angle": -15.5, "dx": -110.0, "dy": -52.0, "shadow": 10, "phase": 0.0},
		{"instance_id": 1002, "rank": 13, "suit": 1, "angle": -1.5, "dx": -42.0, "dy": -63.0, "shadow": 14, "phase": 1.1},
		{"instance_id": 1003, "rank": 12, "suit": 2, "angle": 14.0, "dx": 26.0, "dy": -50.0, "shadow": 18, "phase": 2.2},
	]
	for spec in specs:
		var cv := CardViewScene.new()
		cv.shadow_size_override = int(spec["shadow"])
		cv.setup_from_dict({"instance_id": spec["instance_id"], "rank": spec["rank"], "suit": spec["suit"]}, false, false)
		cv.set_custom_card_size(Vector2(84.0, 118.0), 15)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.pivot_offset = cv.card_size * 0.5
		cv.rotation_degrees = float(spec["angle"])
		_hero_fan_host.add_child(cv)
		_hero_cards.append(cv)
		var spec_copy: Dictionary = spec.duplicate()
		spec_copy["base_pos"] = Vector2.ZERO
		_hero_card_specs.append(spec_copy)
	_layout_hero_cards()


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
		var gw := minf(host_sz.x * 0.90, 256.0)
		var gh := minf(host_sz.y * 1.00, 166.0)
		_fan_glow_violet.size = Vector2(gw, gh)
		_fan_glow_violet.position = Vector2(cx - gw * 0.56, cy - gh * 0.53)
	if _fan_glow_cyan != null:
		var cw := minf(host_sz.x * 0.84, 232.0)
		var ch := minf(host_sz.y * 0.94, 152.0)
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
		var btn := _create_segment_pill(str(d), 42, "check")
		btn.pressed.connect(func() -> void:
			_selected_deck_count = d
			_play_tap_feedback(8)
			_refresh_setup_pills()
		)
		_deck_buttons[d] = btn
		_decks_pill_row.add_child(btn)

	for player_n in [2, 3, 4]:
		var p := int(player_n)
		var btn := _create_segment_pill(str(p), 42, "check")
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


func _create_segment_pill(label_text: String, min_h: int, indicator_kind: String = "dot") -> Button:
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

	if indicator_kind == "dot":
		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = label_text
		lbl.add_theme_font_size_override("font_size", font_sz)
		if semi != null:
			lbl.add_theme_font_override("font", semi)
		btn.add_child(lbl)

		var dot := UiIconScene.new()
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -13.0
		dot.offset_top = 6.0
		dot.offset_right = -5.0
		dot.offset_bottom = 14.0
		dot.configure("dot", Color.WHITE, Vector2(8, 8))
		dot.visible = false
		btn.add_child(dot)
		btn.set_meta("_opt_label", lbl)
		btn.set_meta("_opt_ind", dot)
	else:
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 6)
		btn.add_child(hb)

		var chk := UiIconScene.new()
		chk.configure("check", Color.WHITE, Vector2(12, 12))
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
	for child in _table_swatches_hbox.get_children():
		child.queue_free()
	for child in _card_previews_hbox.get_children():
		child.queue_free()
	_swatch_buttons.clear()
	_card_preview_buttons.clear()

	for tt in ThemeManager.get_table_themes():
		var tid: String = str(tt["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 108)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_contents = true
		Motion.attach_button_feedback(btn, 8)
		btn.pressed.connect(_on_select_table_theme.bind(tid))

		var m := MarginContainer.new()
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 7)
		m.add_theme_constant_override("margin_right", 7)
		m.add_theme_constant_override("margin_top", 7)
		m.add_theme_constant_override("margin_bottom", 7)
		btn.add_child(m)

		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 6)
		m.add_child(vb)

		var preview_clip := Panel.new()
		preview_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
		preview_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		preview_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_clip.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color.WHITE, Color.TRANSPARENT, 10, 0, 0))
		vb.add_child(preview_clip)

		var mini_rect := ColorRect.new()
		mini_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		mini_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ThemeManager.apply_mini_table_preview(mini_rect, tt)
		preview_clip.add_child(mini_rect)

		# Two tiny overlapping angled playing-card silhouettes centered on the mini tabletop
		var mini_cards_center := CenterContainer.new()
		mini_cards_center.set_anchors_preset(Control.PRESET_FULL_RECT)
		mini_cards_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_clip.add_child(mini_cards_center)

		var mini_pair := Control.new()
		mini_pair.custom_minimum_size = Vector2(40, 32)
		mini_pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_cards_center.add_child(mini_pair)

		var mc_face_col := Color(0.985, 0.976, 0.955, 1.0)
		var mc_border := Color(0.10, 0.12, 0.22, 0.35)
		var card_l := Panel.new()
		card_l.size = Vector2(18, 26)
		card_l.position = Vector2(4, 3)
		card_l.pivot_offset = Vector2(9, 13)
		card_l.rotation_degrees = -13.0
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
		card_r.position = Vector2(17, 2)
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
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.text = str(tt["name"])
		vb.add_child(lbl)

		var chk_badge := _make_check_badge()
		btn.add_child(chk_badge)

		_swatch_buttons[tid] = {"button": btn, "label": lbl, "check_badge": chk_badge}
		_table_swatches_hbox.add_child(btn)

	for ct in ThemeManager.get_card_themes():
		var cid: String = str(ct["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 96)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Motion.attach_button_feedback(btn, 8)
		btn.pressed.connect(_on_select_card_theme.bind(cid))

		var m := MarginContainer.new()
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 12)
		m.add_theme_constant_override("margin_right", 12)
		m.add_theme_constant_override("margin_top", 8)
		m.add_theme_constant_override("margin_bottom", 8)
		btn.add_child(m)

		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 10)
		m.add_child(hb)

		var mini_card := PanelContainer.new()
		mini_card.custom_minimum_size = Vector2(46, 66)
		mini_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_card.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(ct["card_bg"], ct["card_border"], 10, 1, 5, Vector2(0, 2)))
		var mini_face_hb := HBoxContainer.new()
		mini_face_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		mini_face_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_face_hb.add_theme_constant_override("separation", 2)
		var mini_lbl := Label.new()
		mini_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mini_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mini_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_lbl.add_theme_font_size_override("font_size", 18)
		var bold := ThemeManager.get_bold_font()
		if bold != null:
			mini_lbl.add_theme_font_override("font", bold)
		mini_lbl.add_theme_color_override("font_color", ct["suit_black"])
		mini_lbl.text = "A"
		var mini_suit := SuitIconScene.new()
		mini_suit.configure(0, ct["suit_black"], Vector2(15, 15))
		mini_suit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_face_hb.add_child(mini_lbl)
		mini_face_hb.add_child(mini_suit)
		mini_card.add_child(mini_face_hb)
		hb.add_child(mini_card)

		var mini_back := PanelContainer.new()
		mini_back.custom_minimum_size = Vector2(46, 66)
		mini_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_back.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(ct["card_back"], ct["card_border"], 10, 1, 5, Vector2(0, 2)))
		var back_dot := Label.new()
		back_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		back_dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		back_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back_dot.add_theme_font_size_override("font_size", 16)
		back_dot.add_theme_color_override("font_color", ct["card_back_accent"])
		back_dot.text = "✦"
		mini_back.add_child(back_dot)
		hb.add_child(mini_back)

		var info_lbl := Label.new()
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_lbl.add_theme_font_size_override("font_size", 14)
		info_lbl.text = str(ct["name"])
		hb.add_child(info_lbl)

		var chk_badge := _make_check_badge()
		btn.add_child(chk_badge)

		_card_preview_buttons[cid] = {"button": btn, "label": info_lbl, "check_badge": chk_badge}
		_card_previews_hbox.add_child(btn)


func _make_check_badge() -> PanelContainer:
	var badge := PanelContainer.new()
	badge.visible = false
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -24.0
	badge.offset_top = 6.0
	badge.offset_right = -6.0
	badge.offset_bottom = 24.0
	badge.custom_minimum_size = Vector2(18, 18)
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

	ThemeManager.apply_table_backdrop(_background, animate, false, Vector2(0.5, 0.47), 0.022)

	_brand_dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(accent.r, accent.g, accent.b, 0.16), tt.get("border_violet", border_std), 999, 1, 0))
	if _brand_suit_icon != null:
		_brand_suit_icon.suit_color = accent
	_brand_glyph.add_theme_color_override("font_color", accent)
	_app_title_label.add_theme_color_override("font_color", text_col)

	_fps_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_std, 999, 1, 4, Vector2(0, 2)))
	_fps_label.add_theme_color_override("font_color", sec_col)

	ThemeManager.style_button(_sound_btn, elevated, border_std, text_col, 999, 1, 4)
	ThemeManager.style_button(_customize_btn, elevated, border_std, text_col, 999, 1, 4)
	_set_badge_color(_sound_btn, text_col, accent if ThemeManager.sound_muted else sec_col)
	_set_badge_color(_customize_btn, text_col, tt.get("cyan", accent))

	ThemeManager.morph_panel_style(_hero_card, surface, border_std, 20, 1, 10, Vector2(0, 4), animate, 0.22)
	ThemeManager.morph_panel_style(_hero_bg_clip, surface, Color.TRANSPARENT, 20, 0, 0, Vector2.ZERO, animate, 0.22)
	_update_hero_gradient(tt)
	_update_fan_glow_colors(tt)
	_selected_game_title.add_theme_color_override("font_color", text_col)
	_selected_game_desc.add_theme_color_override("font_color", sec_col)
	ThemeManager.morph_panel_style(_hero_summary_pill, tt.get("bg_secondary", elevated), border_std, 999, 1, 0, Vector2.ZERO, animate, 0.22)
	_hero_summary_label.add_theme_color_override("font_color", sec_col)

	for cv in _hero_cards:
		cv.apply_theme_colors()

	ThemeManager.morph_panel_style(_setup_card, surface, border_std, 20, 1, 10, Vector2(0, 4), animate, 0.22)
	_rules_title.add_theme_color_override("font_color", text_col)
	_rule_summary_label.add_theme_color_override("font_color", sec_col)
	_decks_title.add_theme_color_override("font_color", text_col)
	_players_title.add_theme_color_override("font_color", text_col)
	_action_divider.color = border_std

	ThemeManager.style_button(_lan_btn, elevated, border_elev, text_col, 14, 1, 4)
	ThemeManager.style_button(_online_btn, elevated, border_elev, text_col, 14, 1, 4)
	ThemeManager.style_button(_bots_btn, accent, tt.get("border_violet", accent), on_accent, 14, 1, 10)
	_set_badge_color(_lan_btn, text_col, tt.get("cyan", accent))
	_set_badge_color(_online_btn, text_col, sec_col)
	_set_badge_color(_bots_btn, on_accent, on_accent)

	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	_customize_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
	_custom_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
	ThemeManager.morph_panel_style(_modal_panel, solid_modal, border_elev, 20, 1, 22, Vector2(0, 8), animate, 0.22)
	_modal_title.add_theme_color_override("font_color", text_col)
	_table_section_label.add_theme_color_override("font_color", sec_col)
	_card_section_label.add_theme_color_override("font_color", sec_col)
	ThemeManager.style_button(_modal_close_btn, accent, Color.TRANSPARENT, on_accent, 12, 0, 6)

	ThemeManager.morph_panel_style(_custom_modal_panel, solid_modal, border_elev, 20, 1, 22, Vector2(0, 8), animate, 0.22)
	_custom_title.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_custom_apply_btn, accent, Color.TRANSPARENT, on_accent, 12, 0, 6)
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
				_rule_summary_label.text = "%s • %s • Max %d" % [caller_txt, pass_txt, _custom_max_cards]
			else:
				_rule_summary_label.text = str(opt["hint"])

	for d in _deck_buttons.keys():
		var btn: Button = _deck_buttons[d]
		_style_option_pill(btn, int(d) == _selected_deck_count, tt)

	for p in _player_buttons.keys():
		var btn: Button = _player_buttons[p]
		_style_option_pill(btn, int(p) == _selected_player_count, tt)

	var deck_word := "1 Deck" if _selected_deck_count == 1 else "%d Decks" % _selected_deck_count
	_hero_summary_label.text = "%s  •  %s  •  %d Players" % [preset_name, deck_word, _selected_player_count]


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
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))

	var badge_violet := Color(0.455, 0.482, 1.0, 1.0) # #747BFF consistent violet selection
	var badge_sb := ThemeManager.make_stylebox(badge_violet, Color.TRANSPARENT, 999, 0, 2, Vector2(0, 1))
	for tid in _swatch_buttons.keys():
		var item: Dictionary = _swatch_buttons[tid]
		var btn: Button = item["button"]
		var lbl: Label = item["label"]
		var chk_badge: PanelContainer = item["check_badge"]
		var is_cur := str(tid) == ThemeManager.current_table_theme_id
		var fill := elevated if is_cur else pill_bg
		ThemeManager.style_button(btn, fill, accent if is_cur else border_std, text_col if is_cur else sec_col, 14, 2 if is_cur else 1, 6 if is_cur else 0)
		lbl.add_theme_color_override("font_color", text_col if is_cur else sec_col)
		chk_badge.visible = is_cur
		chk_badge.add_theme_stylebox_override("panel", badge_sb)

	for cid in _card_preview_buttons.keys():
		var item: Dictionary = _card_preview_buttons[cid]
		var btn: Button = item["button"]
		var lbl: Label = item["label"]
		var chk_badge: PanelContainer = item["check_badge"]
		var is_cur := str(cid) == ThemeManager.current_card_theme_id
		var fill := elevated if is_cur else pill_bg
		ThemeManager.style_button(btn, fill, accent if is_cur else border_std, text_col if is_cur else sec_col, 14, 2 if is_cur else 1, 6 if is_cur else 0)
		lbl.add_theme_color_override("font_color", text_col if is_cur else sec_col)
		chk_badge.visible = is_cur
		chk_badge.add_theme_stylebox_override("panel", badge_sb)


func _refresh_customize_toggles_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["bg_pill"]
	var accent: Color = tt["accent"]
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt.get("text_secondary", tt["text_muted"])
	var border_std: Color = tt.get("border", Color(1, 1, 1, 0.07))
	var border_sel: Color = tt.get("border_violet", accent)

	_modal_sound_toggle.text = "Sound effects: %s" % ("Off" if ThemeManager.sound_muted else "On")
	_modal_reduced_motion_toggle.text = "Reduced motion: %s" % ("On" if Motion.reduced_motion else "Off")
	_modal_fps_toggle.text = "FPS overlay: %s" % ("On" if ThemeManager.fps_overlay_enabled else "Off")

	var sound_on := not ThemeManager.sound_muted
	var rm_on := Motion.reduced_motion
	var fps_on := ThemeManager.fps_overlay_enabled
	var surface: Color = tt["bg_surface"]
	var act_bg: Color = surface.lerp(accent, 0.22)
	ThemeManager.style_button(_modal_sound_toggle, act_bg if sound_on else pill_bg, border_sel if sound_on else border_std, text_col if sound_on else sec_col, 12, 1, 0)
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
	_fps_pill.visible = ThemeManager.fps_overlay_enabled


func _on_toggle_sound() -> void:
	ThemeManager.set_sound_muted(not ThemeManager.sound_muted)
	ThemeManager.vibrate_tap(8)
	if not ThemeManager.sound_muted and _sfx != null:
		_sfx.play_sfx("select")


func _on_toggle_reduced_motion() -> void:
	Motion.toggle_reduced_motion()
	_play_tap_feedback(8)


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
	_refresh_customize_highlights()
	_refresh_customize_toggles_style()
	Motion.open_modal(_customize_overlay, _modal_panel, Motion.DUR_MODAL_ENTER)


func _close_customize() -> void:
	_play_tap_feedback(6)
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
