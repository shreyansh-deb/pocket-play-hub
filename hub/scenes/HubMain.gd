extends Control
## Native phone-first Pocket Play launcher (960x440 baseline): top switcher pills,
## tabletop Hero Showcase + live angled 3-card fan, snug touch setup, and bottom thumb action bar.

const CardViewScene := preload("res://games/bluff/ui/CardView.gd")
const SuitIconScene := preload("res://hub/ui/SuitIcon.gd")

const RULE_OPTIONS := [
	{"id": BluffConfig.RulePreset.INDIAN_FREE_RANK, "label": "Free-Rank", "hint": "Free lead on clear • Anyone calls"},
	{"id": BluffConfig.RulePreset.SEQUENTIAL_A_TO_K, "label": "Sequential", "hint": "Cycles A–K • Strict order"},
	{"id": BluffConfig.RulePreset.CUSTOM, "label": "Custom", "hint": "Tap to customize rules"},
]

const UPCOMING_TILES := [
	{"id": "drift_rush", "title": "Drift Rush", "glyph": "»"},
	{"id": "arena_fps", "title": "Arena FPS", "glyph": "◎"},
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

@onready var _lan_btn: Button = $SafeMargin/MainVBox/BottomActionBarHBox/LanButton
@onready var _online_btn: Button = $SafeMargin/MainVBox/BottomActionBarHBox/OnlineButton
@onready var _bots_btn: Button = $SafeMargin/MainVBox/BottomActionBarHBox/BotsButton

@onready var _floating_toast_pill: PanelContainer = $FloatingToastPill
@onready var _toast_label: Label = $FloatingToastPill/ToastMargin/ToastLabel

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
var _game_tab_refs: Dictionary = {}
var _swatch_buttons: Dictionary = {}
var _card_preview_buttons: Dictionary = {}
var _hero_cards: Array[CardView] = []
var _brand_suit_icon: SuitIconScene = null
var _sfx: BluffSfx = null
var _toast_tween: Tween = null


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

	_apply_fonts()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_refresh_safe_area)

	_populate_game_switcher()
	_populate_setup_pills()
	_build_hero_card_fan()
	_build_custom_modal_controls()
	_build_customize_options()
	_wire_signals()

	ThemeManager.theme_changed.connect(_on_theme_changed)
	ThemeManager.sound_setting_changed.connect(_on_sound_setting_changed)
	ThemeManager.fps_setting_changed.connect(_on_fps_setting_changed)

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


func _process(_delta: float) -> void:
	if _fps_pill.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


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


func _wire_signals() -> void:
	for btn in [
		_sound_btn, _customize_btn, _bots_btn, _lan_btn, _online_btn,
		_modal_close_btn, _modal_sound_toggle, _modal_fps_toggle,
		_custom_apply_btn, _caller_anyone_btn, _caller_next_btn,
		_pass_allow_btn, _pass_block_btn, _seq_free_btn, _seq_strict_btn,
	]:
		ThemeManager.attach_press_feel(btn)

	_sound_btn.pressed.connect(_on_toggle_sound)
	_modal_sound_toggle.pressed.connect(_on_toggle_sound)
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
		var glyph := str(up["glyph"])
		var pill := _create_top_switcher_pill(uid, "%s %s • Soon" % [glyph, title], false, title)
		_game_tab_refs[uid] = pill
		_game_switcher_hbox.add_child(pill["button"])


func _create_top_switcher_pill(gid: String, label_text: String, playable: bool, title_str: String) -> Dictionary:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(98 if playable else 132, 40)
	btn.add_theme_font_size_override("font_size", 14 if playable else 13)
	btn.text = label_text
	var bold := ThemeManager.get_bold_font()
	if bold != null and playable:
		btn.add_theme_font_override("font", bold)
	ThemeManager.attach_press_feel(btn, 8)
	btn.pressed.connect(_on_game_tile_pressed.bind(gid, playable, title_str))
	return {"id": gid, "playable": playable, "button": btn}


func _build_hero_card_fan() -> void:
	for child in _hero_fan_host.get_children():
		child.queue_free()
	_hero_cards.clear()

	var showcase := [
		{"instance_id": 1001, "rank": 1, "suit": 0, "angle": -14.0, "offset": Vector2(12.0, 14.0)},
		{"instance_id": 1002, "rank": 13, "suit": 1, "angle": 0.0, "offset": Vector2(74.0, 4.0)},
		{"instance_id": 1003, "rank": 12, "suit": 2, "angle": 14.0, "offset": Vector2(136.0, 14.0)},
	]
	for spec in showcase:
		var cv := CardViewScene.new()
		cv.setup_from_dict({"instance_id": spec["instance_id"], "rank": spec["rank"], "suit": spec["suit"]}, false, false)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.position = spec["offset"]
		cv.pivot_offset = cv.card_size * 0.5
		cv.rotation_degrees = float(spec["angle"])
		_hero_fan_host.add_child(cv)
		_hero_cards.append(cv)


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
		var btn := _create_segment_pill(str(opt["label"]), 44)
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
		var btn := _create_segment_pill(str(d), 44)
		btn.pressed.connect(func() -> void:
			_selected_deck_count = d
			_play_tap_feedback(8)
			_refresh_setup_pills()
		)
		_deck_buttons[d] = btn
		_decks_pill_row.add_child(btn)

	for player_n in [2, 3, 4]:
		var p := int(player_n)
		var btn := _create_segment_pill(str(p), 44)
		btn.pressed.connect(func() -> void:
			_selected_player_count = p
			_play_tap_feedback(8)
			_refresh_setup_pills()
		)
		_player_buttons[p] = btn
		_players_pill_row.add_child(btn)


func _build_custom_modal_controls() -> void:
	for child in _max_btns_hbox.get_children():
		child.queue_free()
	_max_card_buttons.clear()
	for m in [2, 3, 4, 6]:
		var cnt := int(m)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(54, 42)
		btn.add_theme_font_size_override("font_size", 15)
		btn.text = str(cnt)
		ThemeManager.attach_press_feel(btn, 8)
		btn.pressed.connect(func() -> void:
			_custom_max_cards = cnt
			_play_tap_feedback(8)
			_refresh_custom_modal_style()
		)
		_max_card_buttons[cnt] = btn
		_max_btns_hbox.add_child(btn)


func _create_segment_pill(label_text: String, min_h: int) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 15)
	btn.text = label_text
	ThemeManager.attach_press_feel(btn, 8)
	return btn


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
		btn.custom_minimum_size = Vector2(0, 92)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_contents = true
		ThemeManager.attach_press_feel(btn, 8)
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
		vb.add_theme_constant_override("separation", 6)
		m.add_child(vb)

		var preview_clip := Panel.new()
		preview_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
		preview_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		preview_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_clip.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color.WHITE, Color.TRANSPARENT, 12, 0, 0))
		vb.add_child(preview_clip)

		var mini_rect := ColorRect.new()
		mini_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		mini_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ThemeManager.apply_mini_table_preview(mini_rect, tt)
		preview_clip.add_child(mini_rect)

		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.text = str(tt["name"])
		vb.add_child(lbl)

		_swatch_buttons[tid] = {"button": btn, "label": lbl}
		_table_swatches_hbox.add_child(btn)

	for ct in ThemeManager.get_card_themes():
		var cid: String = str(ct["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 102)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeManager.attach_press_feel(btn, 8)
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
		mini_card.custom_minimum_size = Vector2(48, 68)
		mini_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_card.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(ct["card_bg"], ct["card_border"], 10, 1, 6, Vector2(0, 2)))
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
		mini_back.custom_minimum_size = Vector2(48, 68)
		mini_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_back.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(ct["card_back"], ct["card_border"], 10, 1, 6, Vector2(0, 2)))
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
		info_lbl.add_theme_font_size_override("font_size", 15)
		info_lbl.text = str(ct["name"])
		hb.add_child(info_lbl)

		_card_preview_buttons[cid] = {"button": btn, "label": info_lbl}
		_card_previews_hbox.add_child(btn)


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


func _apply_theme(animate: bool) -> void:
	var tt := ThemeManager.get_table_theme()
	var text_col: Color = tt["text_primary"]
	var muted_col: Color = tt["text_muted"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var surface: Color = tt["bg_surface"]
	var pill_bg: Color = tt["bg_pill"]

	ThemeManager.apply_table_backdrop(_background, animate, false, Vector2(0.5, 0.47), 0.022)

	_brand_dot.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color(accent.r, accent.g, accent.b, 0.20), Color.TRANSPARENT, 999, 0, 0))
	if _brand_suit_icon != null:
		_brand_suit_icon.suit_color = accent
	_brand_glyph.add_theme_color_override("font_color", accent)
	_app_title_label.add_theme_color_override("font_color", text_col)

	_fps_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(pill_bg, Color.TRANSPARENT, 999, 0, 4, Vector2(0, 2)))
	_fps_label.add_theme_color_override("font_color", muted_col)

	ThemeManager.style_button(_sound_btn, pill_bg, Color.TRANSPARENT, text_col, 999, 0, 6)
	ThemeManager.style_button(_customize_btn, pill_bg, Color.TRANSPARENT, text_col, 999, 0, 6)

	_hero_card.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surface, Color.TRANSPARENT, 24, 0, 16, Vector2(0, 5)))
	_hero_bg_clip.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surface, Color.TRANSPARENT, 24, 0, 0))
	_update_hero_gradient(tt)
	_selected_game_title.add_theme_color_override("font_color", text_col)
	_selected_game_desc.add_theme_color_override("font_color", muted_col)
	_hero_summary_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(pill_bg, Color.TRANSPARENT, 999, 0, 0))
	_hero_summary_label.add_theme_color_override("font_color", text_col)

	for cv in _hero_cards:
		cv.apply_theme_colors()

	_setup_card.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surface, Color.TRANSPARENT, 24, 0, 14, Vector2(0, 5)))
	_rules_title.add_theme_color_override("font_color", text_col)
	_rule_summary_label.add_theme_color_override("font_color", muted_col)
	_decks_title.add_theme_color_override("font_color", text_col)
	_players_title.add_theme_color_override("font_color", text_col)

	ThemeManager.style_button(_bots_btn, accent, Color.TRANSPARENT, on_accent, 999, 0, 16)
	ThemeManager.style_button(_lan_btn, pill_bg, Color.TRANSPARENT, text_col, 999, 0, 8)
	ThemeManager.style_button(_online_btn, pill_bg, Color.TRANSPARENT, text_col, 999, 0, 8)

	var solid_modal := Color(surface.r, surface.g, surface.b, 1.0)
	_customize_overlay.color = Color(0.0, 0.0, 0.0, 0.62)
	_custom_overlay.color = Color(0.0, 0.0, 0.0, 0.62)
	_modal_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(solid_modal, Color.TRANSPARENT, 26, 0, 26, Vector2(0, 10)))
	_modal_title.add_theme_color_override("font_color", text_col)
	_table_section_label.add_theme_color_override("font_color", muted_col)
	_card_section_label.add_theme_color_override("font_color", muted_col)
	ThemeManager.style_button(_modal_close_btn, accent, Color.TRANSPARENT, on_accent, 999, 0, 10)

	_custom_modal_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(solid_modal, Color.TRANSPARENT, 26, 0, 24, Vector2(0, 10)))
	_custom_title.add_theme_color_override("font_color", text_col)
	ThemeManager.style_button(_custom_apply_btn, accent, Color.TRANSPARENT, on_accent, 999, 0, 10)
	for child in _custom_modal_panel.find_children("*Lbl", "Label", true, false):
		(child as Label).add_theme_color_override("font_color", muted_col)

	_refresh_game_tabs_style()
	_refresh_setup_pills()
	_refresh_customize_highlights()
	_refresh_customize_toggles_style()
	_refresh_custom_modal_style()


func _update_hero_gradient(tt: Dictionary) -> void:
	var surface: Color = tt["bg_surface"]
	var accent: Color = tt["accent"]
	var trim: Color = tt.get("trim_color", accent)
	var sheened := surface.lerp(trim if bool(tt.get("is_light", false)) else accent, 0.12 if bool(tt.get("is_light", false)) else 0.18)
	var grad := Gradient.new()
	grad.set_color(0, surface)
	grad.set_color(1, sheened)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.0, 0.1)
	tex.fill_to = Vector2(1.0, 0.95)
	_hero_gradient.texture = tex


func _refresh_game_tabs_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["bg_pill"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var muted_col: Color = tt["text_muted"]

	for gid_var in _game_tab_refs.keys():
		var info: Dictionary = _game_tab_refs[gid_var]
		var btn: Button = info["button"]
		var playable: bool = bool(info["playable"])
		var is_active := playable and (str(gid_var) == _selected_game_id)
		if is_active:
			ThemeManager.style_button(btn, accent, Color.TRANSPARENT, on_accent, 999, 0, 10)
		else:
			ThemeManager.style_button(btn, Color(pill_bg.r, pill_bg.g, pill_bg.b, 0.72), Color.TRANSPARENT, muted_col, 999, 0, 2)


func _refresh_selected_game() -> void:
	var game := GameRegistry.get_game(_selected_game_id)
	if game.is_empty():
		return
	_selected_game_title.text = str(game.get("title", "Bluff"))
	_selected_game_desc.text = "Play face-down claims, catch lies, empty your hand."
	_refresh_game_tabs_style()


func _refresh_setup_pills() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["bg_pill"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var text_col: Color = tt["text_primary"]

	var preset_name := "Free-Rank"
	for opt in RULE_OPTIONS:
		var pid: int = int(opt["id"])
		var btn: Button = _rule_buttons.get(pid, null)
		if btn != null:
			var active := pid == _selected_rule_preset
			ThemeManager.style_button(btn, accent if active else pill_bg, Color.TRANSPARENT, on_accent if active else text_col, 999, 0, 8 if active else 0)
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
		var active := int(d) == _selected_deck_count
		ThemeManager.style_button(btn, accent if active else pill_bg, Color.TRANSPARENT, on_accent if active else text_col, 999, 0, 8 if active else 0)

	for p in _player_buttons.keys():
		var btn: Button = _player_buttons[p]
		var active := int(p) == _selected_player_count
		ThemeManager.style_button(btn, accent if active else pill_bg, Color.TRANSPARENT, on_accent if active else text_col, 999, 0, 8 if active else 0)

	var deck_word := "1 Deck" if _selected_deck_count == 1 else "%d Decks" % _selected_deck_count
	_hero_summary_label.text = "%s  •  %s  •  %d Players" % [preset_name, deck_word, _selected_player_count]


func _refresh_custom_modal_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["bg_pill"]
	var accent: Color = tt["accent"]
	var on_accent: Color = tt.get("text_on_accent", ThemeManager.contrast_ink(accent))
	var text_col: Color = tt["text_primary"]

	var is_anyone := _custom_caller_mode == BluffConfig.BluffCallerMode.ANYONE
	ThemeManager.style_button(_caller_anyone_btn, accent if is_anyone else pill_bg, Color.TRANSPARENT, on_accent if is_anyone else text_col, 999, 0, 6 if is_anyone else 0)
	ThemeManager.style_button(_caller_next_btn, accent if not is_anyone else pill_bg, Color.TRANSPARENT, on_accent if not is_anyone else text_col, 999, 0, 6 if not is_anyone else 0)

	ThemeManager.style_button(_pass_allow_btn, accent if _custom_allow_pass else pill_bg, Color.TRANSPARENT, on_accent if _custom_allow_pass else text_col, 999, 0, 6 if _custom_allow_pass else 0)
	ThemeManager.style_button(_pass_block_btn, accent if not _custom_allow_pass else pill_bg, Color.TRANSPARENT, on_accent if not _custom_allow_pass else text_col, 999, 0, 6 if not _custom_allow_pass else 0)

	ThemeManager.style_button(_seq_free_btn, accent if not _custom_sequential else pill_bg, Color.TRANSPARENT, on_accent if not _custom_sequential else text_col, 999, 0, 6 if not _custom_sequential else 0)
	ThemeManager.style_button(_seq_strict_btn, accent if _custom_sequential else pill_bg, Color.TRANSPARENT, on_accent if _custom_sequential else text_col, 999, 0, 6 if _custom_sequential else 0)

	for m in _max_card_buttons.keys():
		var b: Button = _max_card_buttons[m]
		var act := int(m) == _custom_max_cards
		ThemeManager.style_button(b, accent if act else pill_bg, Color.TRANSPARENT, on_accent if act else text_col, 999, 0, 6 if act else 0)


func _refresh_customize_highlights() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["bg_pill"]
	var elevated: Color = tt["bg_elevated"]
	var accent: Color = tt["accent"]
	var text_col: Color = tt["text_primary"]

	for tid in _swatch_buttons.keys():
		var item: Dictionary = _swatch_buttons[tid]
		var btn: Button = item["button"]
		var lbl: Label = item["label"]
		var is_cur := str(tid) == ThemeManager.current_table_theme_id
		var fill := elevated if is_cur else pill_bg
		ThemeManager.style_button(btn, fill, accent if is_cur else Color.TRANSPARENT, text_col, 18, 2 if is_cur else 0, 10 if is_cur else 2)
		lbl.add_theme_color_override("font_color", text_col)

	for cid in _card_preview_buttons.keys():
		var item: Dictionary = _card_preview_buttons[cid]
		var btn: Button = item["button"]
		var lbl: Label = item["label"]
		var is_cur := str(cid) == ThemeManager.current_card_theme_id
		var fill := elevated if is_cur else pill_bg
		ThemeManager.style_button(btn, fill, accent if is_cur else Color.TRANSPARENT, text_col, 18, 2 if is_cur else 0, 10 if is_cur else 2)
		lbl.add_theme_color_override("font_color", text_col)


func _refresh_customize_toggles_style() -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_bg: Color = tt["bg_pill"]
	var accent: Color = tt["accent"]
	var text_col: Color = tt["text_primary"]

	_modal_sound_toggle.text = "Sound effects: %s" % ("Off" if ThemeManager.sound_muted else "On")
	_modal_fps_toggle.text = "FPS overlay: %s" % ("On" if ThemeManager.fps_overlay_enabled else "Off")

	var sound_on := not ThemeManager.sound_muted
	var fps_on := ThemeManager.fps_overlay_enabled
	ThemeManager.style_button(_modal_sound_toggle, Color(accent.r, accent.g, accent.b, 0.20) if sound_on else pill_bg, Color.TRANSPARENT, text_col, 999, 0, 0)
	ThemeManager.style_button(_modal_fps_toggle, Color(accent.r, accent.g, accent.b, 0.20) if fps_on else pill_bg, Color.TRANSPARENT, text_col, 999, 0, 0)


func _sync_sound_buttons() -> void:
	_sound_btn.text = "Muted" if ThemeManager.sound_muted else "Sound"


func _sync_fps_visibility() -> void:
	_fps_pill.visible = ThemeManager.fps_overlay_enabled


func _on_toggle_sound() -> void:
	ThemeManager.set_sound_muted(not ThemeManager.sound_muted)
	ThemeManager.vibrate_tap(8)
	if not ThemeManager.sound_muted and _sfx != null:
		_sfx.play_sfx("select")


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
	_custom_overlay.visible = true
	_custom_overlay.modulate = Color(1, 1, 1, 0)
	_custom_modal_panel.scale = Vector2(0.95, 0.95)
	_custom_modal_panel.pivot_offset = _custom_modal_panel.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_custom_overlay, "modulate:a", 1.0, 0.14)
	tw.tween_property(_custom_modal_panel, "scale", Vector2.ONE, 0.16)


func _close_custom_modal() -> void:
	_play_tap_feedback(6)
	_custom_overlay.visible = false
	_refresh_setup_pills()


func _on_custom_overlay_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _custom_modal_panel.get_global_rect().has_point(event.global_position):
			_close_custom_modal()


func _open_customize() -> void:
	_play_tap_feedback(8)
	_refresh_customize_highlights()
	_refresh_customize_toggles_style()
	_customize_overlay.visible = true
	_customize_overlay.modulate = Color(1, 1, 1, 0)
	_modal_panel.scale = Vector2(0.95, 0.95)
	_modal_panel.pivot_offset = _modal_panel.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_customize_overlay, "modulate:a", 1.0, 0.16)
	tw.tween_property(_modal_panel, "scale", Vector2.ONE, 0.18)


func _close_customize() -> void:
	_play_tap_feedback(6)
	_customize_overlay.visible = false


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
	_show_toast("Online Rooms arrive in Phase 4 — use PLAY SOLO or LAN Room.", false)


func _show_toast(msg: String, is_alert: bool) -> void:
	var tt := ThemeManager.get_table_theme()
	var pill_fill: Color = tt["coral"] if is_alert else tt["bg_elevated"]
	var text_ink: Color = tt.get("text_on_coral", ThemeManager.contrast_ink(pill_fill)) if is_alert else tt["text_primary"]

	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", text_ink)
	_floating_toast_pill.add_theme_stylebox_override(
		"panel",
		ThemeManager.make_stylebox(pill_fill, tt["trim_color"] if not is_alert else Color.TRANSPARENT, 999, 1 if not is_alert else 0, 16, Vector2(0, 6))
	)
	_floating_toast_pill.visible = true
	_floating_toast_pill.modulate = Color(1, 1, 1, 0)

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if is_inside_tree():
		_toast_tween = create_tween()
		_toast_tween.tween_property(_floating_toast_pill, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_toast_tween.tween_interval(2.5)
		_toast_tween.tween_property(_floating_toast_pill, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_toast_tween.tween_callback(func() -> void: _floating_toast_pill.visible = false)


func _play_tap_feedback(ms: int = 8) -> void:
	ThemeManager.vibrate_tap(ms)
	if _sfx != null and not ThemeManager.sound_muted:
		_sfx.play_sfx("select")
