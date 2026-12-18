extends Control
## Main Pocket Play Hub shell: displays registered game cartridges, match options,
## mode selectors, and a persistent client-side ThemeManager customization overlay.

const BluffConfigScript := preload("res://games/bluff/core/BluffConfig.gd")

@onready var _bg_rect: ColorRect = $Background
@onready var _top_bar_panel: PanelContainer = $SafeMargin/MainVBox/TopBarPanel
@onready var _app_title: Label = $SafeMargin/MainVBox/TopBarPanel/TopBarMargin/TopBarHBox/TitleGroup/AppTitle
@onready var _subtitle: Label = $SafeMargin/MainVBox/TopBarPanel/TopBarMargin/TopBarHBox/TitleGroup/Subtitle
@onready var _theme_badge_panel: PanelContainer = $SafeMargin/MainVBox/TopBarPanel/TopBarMargin/TopBarHBox/ThemeBadgePanel
@onready var _theme_indicator: Label = $SafeMargin/MainVBox/TopBarPanel/TopBarMargin/TopBarHBox/ThemeBadgePanel/ThemeBadgeMargin/ThemeIndicatorLabel
@onready var _customize_btn: Button = $SafeMargin/MainVBox/TopBarPanel/TopBarMargin/TopBarHBox/CustomizeButton

@onready var _games_panel: PanelContainer = $SafeMargin/MainVBox/ContentHBox/GamesPanel
@onready var _games_section_label: Label = $SafeMargin/MainVBox/ContentHBox/GamesPanel/GamesMargin/GamesVBox/SectionTitle
@onready var _cartridge_list: VBoxContainer = $SafeMargin/MainVBox/ContentHBox/GamesPanel/GamesMargin/GamesVBox/CartridgeScroll/CartridgeList

@onready var _lobby_panel: PanelContainer = $SafeMargin/MainVBox/ContentHBox/LobbyPanel
@onready var _selected_title: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/HeaderRow/GameHeaderVBox/SelectedGameTitle
@onready var _selected_desc: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/HeaderRow/GameHeaderVBox/SelectedGameDesc
@onready var _selected_badge: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/HeaderRow/SelectedGameBadge
@onready var _options_panel: PanelContainer = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel
@onready var _preset_label: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/PresetBox/PresetLabel
@onready var _rule_preset_option: OptionButton = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/PresetBox/RulePresetOption
@onready var _deck_label: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/DeckBox/DeckLabel
@onready var _deck_minus_btn: Button = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/DeckBox/DeckStepperHBox/DeckMinusButton
@onready var _deck_value_label: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/DeckBox/DeckStepperHBox/DeckValueLabel
@onready var _deck_plus_btn: Button = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/DeckBox/DeckStepperHBox/DeckPlusButton
@onready var _players_label: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/PlayersBox/PlayersLabel
@onready var _players_2_btn: Button = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/PlayersBox/PlayersHBox/Players2Button
@onready var _players_3_btn: Button = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/PlayersBox/PlayersHBox/Players3Button
@onready var _players_4_btn: Button = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/MatchOptionsPanel/OptionsMargin/OptionsHBox/PlayersBox/PlayersHBox/Players4Button

@onready var _mode_section_label: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/ModeSectionLabel
@onready var _bots_btn: Button = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/ModeButtonsHBox/BotsButton
@onready var _lan_btn: Button = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/ModeButtonsHBox/LanButton
@onready var _online_btn: Button = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/ModeButtonsHBox/OnlineButton
@onready var _toast_panel: PanelContainer = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/ToastPanel
@onready var _toast_label: Label = $SafeMargin/MainVBox/ContentHBox/LobbyPanel/LobbyMargin/LobbyVBox/ToastPanel/ToastMargin/ToastLabel

@onready var _customize_overlay: ColorRect = $CustomizeOverlay
@onready var _modal_panel: PanelContainer = $CustomizeOverlay/Center/ModalPanel
@onready var _modal_title: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ModalHeader/ModalTitle
@onready var _close_customize_btn: Button = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/ModalHeader/CloseButton
@onready var _table_section_label: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/TableSectionLabel
@onready var _table_swatches_box: HBoxContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/TableSwatchesHBox
@onready var _card_section_label: Label = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/CardSectionLabel
@onready var _card_previews_box: HBoxContainer = $CustomizeOverlay/Center/ModalPanel/ModalMargin/ModalVBox/CardPreviewsHBox

var _selected_game_id: String = "bluff"
var _selected_preset: int = BluffConfigScript.RulePreset.INDIAN_FREE_RANK
var _deck_count: int = 1
var _player_count: int = 4
var _player_count_buttons: Dictionary = {}
var _table_swatch_buttons: Dictionary = {}
var _card_preview_buttons: Dictionary = {}
var _cartridge_buttons: Dictionary = {}


func _ready() -> void:
	_player_count_buttons = {
		2: _players_2_btn,
		3: _players_3_btn,
		4: _players_4_btn,
	}
	_setup_rule_presets()
	_connect_signals()
	_rebuild_cartridge_list()
	_rebuild_customize_choices()
	_select_game(_selected_game_id)
	_update_deck_display()
	_apply_theme()
	var pending_toast := NetworkManager.consume_pending_toast()
	if not pending_toast.is_empty():
		_show_toast(pending_toast)


func _setup_rule_presets() -> void:
	_rule_preset_option.clear()
	_rule_preset_option.add_item("Indian Free-Rank", BluffConfigScript.RulePreset.INDIAN_FREE_RANK)
	_rule_preset_option.add_item("Sequential A-to-K", BluffConfigScript.RulePreset.SEQUENTIAL_A_TO_K)
	_rule_preset_option.add_item("Custom", BluffConfigScript.RulePreset.CUSTOM)
	_rule_preset_option.select(0)


func _connect_signals() -> void:
	ThemeManager.theme_changed.connect(_apply_theme)
	GameRegistry.registry_updated.connect(_rebuild_cartridge_list)

	_customize_btn.pressed.connect(func() -> void:
		_customize_overlay.visible = true
		_refresh_customize_selection_styles()
	)
	_close_customize_btn.pressed.connect(func() -> void:
		_customize_overlay.visible = false
	)
	_customize_overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var modal_rect := _modal_panel.get_global_rect()
			if not modal_rect.has_point(event.global_position):
				_customize_overlay.visible = false
	)

	_rule_preset_option.item_selected.connect(func(index: int) -> void:
		_selected_preset = _rule_preset_option.get_item_id(index)
		_show_toast("Rule preset set to %s (%d %s)." % [
			BluffConfigScript.preset_label(_selected_preset),
			_deck_count,
			"Deck" if _deck_count == 1 else "Decks",
		])
	)

	_deck_minus_btn.pressed.connect(func() -> void:
		_deck_count = maxi(1, _deck_count - 1)
		_update_deck_display()
	)
	_deck_plus_btn.pressed.connect(func() -> void:
		_deck_count = mini(4, _deck_count + 1)
		_update_deck_display()
	)
	for cnt in _player_count_buttons.keys():
		var count_val := int(cnt)
		var btn: Button = _player_count_buttons[cnt]
		btn.pressed.connect(func() -> void:
			_player_count = count_val
			_apply_theme()
			_show_toast("Match size set to %d players (1 You + %d Bots)." % [_player_count, _player_count - 1])
		)

	_bots_btn.pressed.connect(_on_play_bots_pressed)
	_lan_btn.pressed.connect(_on_lan_pressed)
	_online_btn.pressed.connect(_on_online_pressed)


func _rebuild_cartridge_list() -> void:
	for child in _cartridge_list.get_children():
		child.queue_free()
	_cartridge_buttons.clear()

	var games := GameRegistry.get_games()
	for meta in games:
		var gid: String = meta["id"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 78)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "  %s\n  %d–%d Players  •  %s" % [
			meta["title"],
			meta["min_players"],
			meta["max_players"],
			meta["badge"],
		]
		btn.pressed.connect(func() -> void:
			_select_game(gid)
		)
		_cartridge_list.add_child(btn)
		_cartridge_buttons[gid] = btn

	var slot_hint := Label.new()
	slot_hint.text = "+ Cartridge Slot Ready (Racing / TPS / FPS plug in via GameRegistry)"
	slot_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slot_hint.add_theme_font_size_override("font_size", 12)
	_cartridge_list.add_child(slot_hint)
	_apply_theme()


func _select_game(game_id: String) -> void:
	var meta := GameRegistry.get_game(game_id)
	if meta.is_empty():
		return
	_selected_game_id = game_id
	_selected_title.text = str(meta["title"])
	_selected_desc.text = str(meta["tagline"])
	_selected_badge.text = "%d–%d Players" % [int(meta["min_players"]), int(meta["max_players"])]
	_apply_theme()


func _update_deck_display() -> void:
	_deck_value_label.text = "%d %s" % [_deck_count, "Deck" if _deck_count == 1 else "Decks"]
	_deck_minus_btn.disabled = _deck_count <= 1
	_deck_plus_btn.disabled = _deck_count >= 4


func _build_current_match_config() -> Dictionary:
	return {
		"rule_preset": _selected_preset,
		"rule_preset_name": BluffConfigScript.preset_label(_selected_preset),
		"deck_count": _deck_count,
		"player_count": _player_count,
	}


func _on_play_bots_pressed() -> void:
	NetworkManager.configure_offline_bots(_player_count - 1)
	NetworkManager.request_match_start(_selected_game_id, _build_current_match_config())
	var meta := GameRegistry.get_game(_selected_game_id)
	var entry_scene := str(meta.get("entry_scene", ""))
	if bool(meta.get("is_playable_phase", false)) and not entry_scene.is_empty():
		get_tree().change_scene_to_file(entry_scene)
		return
	_show_toast("Launching %s (%d players, %s, %d decks)..." % [
		str(meta.get("title", _selected_game_id)),
		_player_count,
		BluffConfigScript.preset_label(_selected_preset),
		_deck_count,
	])


func _on_lan_pressed() -> void:
	NetworkManager.room_config["game_id"] = _selected_game_id
	NetworkManager.room_config["rule_preset"] = _selected_preset
	NetworkManager.room_config["deck_count"] = _deck_count
	NetworkManager.room_config["target_players"] = _player_count
	get_tree().change_scene_to_file("res://hub/scenes/LanBrowser.tscn")


func _on_online_pressed() -> void:
	var res := NetworkManager.prepare_online_room()
	NetworkManager.request_match_start(_selected_game_id, _build_current_match_config())
	_show_toast("%s • Preset: %s (%d decks)" % [
		str(res["message"]),
		BluffConfigScript.preset_label(_selected_preset),
		_deck_count,
	])


func _show_toast(message: String) -> void:
	_toast_label.text = message


func _rebuild_customize_choices() -> void:
	for child in _table_swatches_box.get_children():
		child.queue_free()
	for child in _card_previews_box.get_children():
		child.queue_free()
	_table_swatch_buttons.clear()
	_card_preview_buttons.clear()

	for t in ThemeManager.get_table_themes():
		var tid: String = t["id"]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 96)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void:
			ThemeManager.set_table_theme(tid)
			_show_toast("Table theme switched to %s (saved)." % t["name"])
		)

		var vbox := VBoxContainer.new()
		vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		vbox.offset_left = 10
		vbox.offset_top = 10
		vbox.offset_right = -10
		vbox.offset_bottom = -10
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 8)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(0, 44)
		swatch.color = t["bg_primary"]
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var lbl := Label.new()
		lbl.text = t["name"]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

		vbox.add_child(swatch)
		vbox.add_child(lbl)
		btn.add_child(vbox)
		_table_swatches_box.add_child(btn)
		_table_swatch_buttons[tid] = {"button": btn, "label": lbl, "theme": t}

	for c in ThemeManager.get_card_themes():
		var cid: String = c["id"]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 175)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void:
			ThemeManager.set_card_theme(cid)
			_show_toast("Card theme switched to %s (saved)." % c["name"])
		)

		var root_box := VBoxContainer.new()
		root_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		root_box.offset_left = 14
		root_box.offset_top = 12
		root_box.offset_right = -14
		root_box.offset_bottom = -12
		root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root_box.alignment = BoxContainer.ALIGNMENT_CENTER
		root_box.add_theme_constant_override("separation", 10)

		var cards_row := HBoxContainer.new()
		cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
		cards_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cards_row.add_theme_constant_override("separation", 10)

		var face_spade := _create_mini_card_face("A", "♠", c["card_bg"], c["card_border"], c["suit_black"])
		var face_heart := _create_mini_card_face("K", "♥", c["card_bg"], c["card_border"], c["suit_red"])
		var back_card := _create_mini_card_back(c["card_back"], c["card_back_accent"])
		cards_row.add_child(face_spade)
		cards_row.add_child(face_heart)
		cards_row.add_child(back_card)

		var title_lbl := Label.new()
		title_lbl.text = c["name"]
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.add_theme_font_size_override("font_size", 15)
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

		root_box.add_child(cards_row)
		root_box.add_child(title_lbl)
		btn.add_child(root_box)
		_card_previews_box.add_child(btn)
		_card_preview_buttons[cid] = {"button": btn, "label": title_lbl, "theme": c}


func _create_mini_card_face(rank_txt: String, suit_txt: String, bg: Color, border: Color, ink: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(62, 88)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _make_box(bg, border, 8, 2))

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var r_lbl := Label.new()
	r_lbl.text = rank_txt
	r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_lbl.add_theme_color_override("font_color", ink)
	r_lbl.add_theme_font_size_override("font_size", 20)
	r_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var s_lbl := Label.new()
	s_lbl.text = suit_txt
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.add_theme_color_override("font_color", ink)
	s_lbl.add_theme_font_size_override("font_size", 22)
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	box.add_child(r_lbl)
	box.add_child(s_lbl)
	card.add_child(box)
	return card


func _create_mini_card_back(bg: Color, accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(62, 88)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _make_box(bg, accent, 8, 2))

	var lbl := Label.new()
	lbl.text = "✦"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", accent)
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(lbl)
	return card


func _apply_theme() -> void:
	var tt := ThemeManager.get_table_theme()
	var ct := ThemeManager.get_card_theme()

	_bg_rect.color = tt["bg_primary"]
	_theme_indicator.text = "Table: %s  •  Deck: %s" % [tt["name"], ct["name"]]

	_top_bar_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["border"], 14, 1))
	_theme_badge_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_surface"], tt["accent"], 10, 1))
	_games_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["border"], 16, 1))
	_lobby_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_surface"], tt["border"], 16, 1))
	_options_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["border"], 12, 1))
	_toast_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["accent"], 10, 1))
	_modal_panel.add_theme_stylebox_override("panel", _make_box(tt["bg_elevated"], tt["accent"], 18, 2))

	for lbl in [_app_title, _selected_title, _deck_value_label, _modal_title]:
		lbl.add_theme_color_override("font_color", tt["text_primary"])
	for lbl in [_subtitle, _selected_desc, _games_section_label, _preset_label, _deck_label, _players_label, _mode_section_label, _table_section_label, _card_section_label]:
		lbl.add_theme_color_override("font_color", tt["text_muted"])
	_theme_indicator.add_theme_color_override("font_color", tt["text_primary"])
	_selected_badge.add_theme_color_override("font_color", tt["accent"])
	_toast_label.add_theme_color_override("font_color", tt["text_primary"])

	_style_button(_customize_btn, tt["bg_surface"], tt["accent"], tt["text_primary"], 10)
	_style_button(_close_customize_btn, tt["accent"], tt["accent"], tt["bg_elevated"], 10)
	_style_button(_bots_btn, tt["accent"], tt["accent"], tt["bg_elevated"], 12)
	_style_button(_lan_btn, tt["bg_elevated"], tt["border"], tt["text_primary"], 12)
	_style_button(_online_btn, tt["bg_elevated"], tt["border"], tt["text_primary"], 12)
	_style_button(_deck_minus_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 10)
	_style_button(_deck_plus_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 10)
	_style_button(_rule_preset_option, tt["bg_surface"], tt["border"], tt["text_primary"], 10)
	for cnt in _player_count_buttons.keys():
		var btn: Button = _player_count_buttons[cnt]
		var is_sel: bool = (int(cnt) == _player_count)
		_style_button(
			btn,
			tt["accent"] if is_sel else tt["bg_surface"],
			tt["accent"] if is_sel else tt["border"],
			tt["bg_elevated"] if is_sel else tt["text_primary"],
			10,
			2 if is_sel else 1
		)

	for gid in _cartridge_buttons.keys():
		var btn: Button = _cartridge_buttons[gid]
		var selected: bool = (str(gid) == _selected_game_id)
		var border_col: Color = tt["accent"] if selected else tt["border"]
		var bg_col: Color = tt["bg_surface"] if selected else tt["bg_primary"]
		_style_button(btn, bg_col, border_col, tt["text_primary"], 12, 2 if selected else 1)

	_refresh_customize_selection_styles()


func _refresh_customize_selection_styles() -> void:
	var tt := ThemeManager.get_table_theme()
	_apply_choice_group_styles(_table_swatch_buttons, ThemeManager.current_table_theme_id, tt)
	_apply_choice_group_styles(_card_preview_buttons, ThemeManager.current_card_theme_id, tt)


func _apply_choice_group_styles(group: Dictionary, active_id: String, tt: Dictionary) -> void:
	for item_id in group.keys():
		var entry: Dictionary = group[item_id]
		var btn: Button = entry["button"]
		var lbl: Label = entry["label"]
		var selected: bool = (str(item_id) == active_id)
		_style_button(
			btn,
			tt["bg_surface"] if selected else tt["bg_primary"],
			tt["accent"] if selected else tt["border"],
			tt["text_primary"],
			12,
			3 if selected else 1
		)
		lbl.add_theme_color_override("font_color", tt["accent"] if selected else tt["text_primary"])


func _style_button(btn: Control, bg: Color, border: Color, text_col: Color, radius: int, border_w: int = 1) -> void:
	ThemeManager.style_button(btn, bg, border, text_col, radius, border_w)


func _make_box(bg: Color, border: Color, radius: int, border_w: int = 1) -> StyleBoxFlat:
	return ThemeManager.make_stylebox(bg, border, radius, border_w)
