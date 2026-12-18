extends Control
## Persistent LAN Room Lobby: displays host IP, connected players & bot filler slots,
## host-editable Match Settings synced live to clients, Ready toggle, and Start Match.

const BluffConfigScript := preload("res://games/bluff/core/BluffConfig.gd")
const LanDiscoveryScript := preload("res://hub/network/LanDiscovery.gd")

@onready var _bg_rect: ColorRect = $Background
@onready var _top_bar_panel: PanelContainer = $SafeMargin/RootVBox/TopBarPanel
@onready var _room_title_label: Label = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/RoomTitleLabel
@onready var _ip_badge_panel: PanelContainer = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/IpBadgePanel
@onready var _ip_badge_label: Label = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/IpBadgePanel/IpBadgeMargin/IpBadgeLabel
@onready var _leave_btn: Button = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/LeaveButton

@onready var _players_panel: PanelContainer = $SafeMargin/RootVBox/ContentHBox/PlayersPanel
@onready var _players_title: Label = $SafeMargin/RootVBox/ContentHBox/PlayersPanel/PlayersMargin/PlayersVBox/PlayersTitle
@onready var _players_list: VBoxContainer = $SafeMargin/RootVBox/ContentHBox/PlayersPanel/PlayersMargin/PlayersVBox/PlayersScroll/PlayersListVBox

@onready var _settings_panel: PanelContainer = $SafeMargin/RootVBox/ContentHBox/SettingsPanel
@onready var _settings_title: Label = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/SettingsTitle
@onready var _game_label: Label = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/GameLabel
@onready var _game_option: OptionButton = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/GameOption
@onready var _preset_label: Label = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/PresetLabel
@onready var _preset_option: OptionButton = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/PresetOption
@onready var _deck_label: Label = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/RowHBox/DeckBox/DeckLabel
@onready var _deck_minus_btn: Button = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/RowHBox/DeckBox/DeckHBox/DeckMinusButton
@onready var _deck_value_label: Label = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/RowHBox/DeckBox/DeckHBox/DeckValueLabel
@onready var _deck_plus_btn: Button = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/RowHBox/DeckBox/DeckHBox/DeckPlusButton
@onready var _target_label: Label = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/RowHBox/TargetBox/TargetLabel
@onready var _target_2_btn: Button = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/RowHBox/TargetBox/TargetHBox/Target2Button
@onready var _target_3_btn: Button = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/RowHBox/TargetBox/TargetHBox/Target3Button
@onready var _target_4_btn: Button = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/RowHBox/TargetBox/TargetHBox/Target4Button
@onready var _fill_bots_toggle: CheckButton = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/FillBotsToggle
@onready var _settings_hint: Label = $SafeMargin/RootVBox/ContentHBox/SettingsPanel/SettingsMargin/SettingsVBox/SettingsHintLabel

@onready var _bottom_panel: PanelContainer = $SafeMargin/RootVBox/BottomBarPanel
@onready var _status_label: Label = $SafeMargin/RootVBox/BottomBarPanel/BottomMargin/BottomHBox/LobbyStatusLabel
@onready var _ready_btn: Button = $SafeMargin/RootVBox/BottomBarPanel/BottomMargin/BottomHBox/ReadyButton
@onready var _start_btn: Button = $SafeMargin/RootVBox/BottomBarPanel/BottomMargin/BottomHBox/StartMatchButton

var _target_buttons: Dictionary = {}
var _syncing_ui: bool = false


func _ready() -> void:
	_target_buttons = {
		2: _target_2_btn,
		3: _target_3_btn,
		4: _target_4_btn,
	}
	_populate_options()
	_connect_signals()
	_refresh_lobby()
	_apply_theme()


func _populate_options() -> void:
	_game_option.clear()
	for meta in GameRegistry.get_games():
		var idx := _game_option.item_count
		_game_option.add_item(str(meta["title"]))
		_game_option.set_item_metadata(idx, str(meta["id"]))

	_preset_option.clear()
	_preset_option.add_item("Indian Free-Rank", BluffConfigScript.RulePreset.INDIAN_FREE_RANK)
	_preset_option.add_item("Sequential A-to-K", BluffConfigScript.RulePreset.SEQUENTIAL_A_TO_K)
	_preset_option.add_item("Custom", BluffConfigScript.RulePreset.CUSTOM)


func _connect_signals() -> void:
	ThemeManager.theme_changed.connect(_apply_theme)
	NetworkManager.lobby_updated.connect(_refresh_lobby)

	_leave_btn.pressed.connect(func() -> void:
		NetworkManager.leave_room()
	)
	_ready_btn.pressed.connect(_on_ready_pressed)
	_start_btn.pressed.connect(_on_start_pressed)

	_game_option.item_selected.connect(func(index: int) -> void:
		if _syncing_ui or not NetworkManager.is_host:
			return
		var gid := str(_game_option.get_item_metadata(index))
		NetworkManager.update_room_config({"game_id": gid})
	)
	_preset_option.item_selected.connect(func(index: int) -> void:
		if _syncing_ui or not NetworkManager.is_host:
			return
		var preset := _preset_option.get_item_id(index)
		NetworkManager.update_room_config({"rule_preset": preset})
	)
	_deck_minus_btn.pressed.connect(func() -> void:
		if not NetworkManager.is_host:
			return
		var d := maxi(1, int(NetworkManager.room_config.get("deck_count", 1)) - 1)
		NetworkManager.update_room_config({"deck_count": d})
	)
	_deck_plus_btn.pressed.connect(func() -> void:
		if not NetworkManager.is_host:
			return
		var d := mini(4, int(NetworkManager.room_config.get("deck_count", 1)) + 1)
		NetworkManager.update_room_config({"deck_count": d})
	)
	_fill_bots_toggle.toggled.connect(func(pressed: bool) -> void:
		if _syncing_ui or not NetworkManager.is_host:
			return
		NetworkManager.update_room_config({"fill_with_bots": pressed})
	)
	for cnt in _target_buttons.keys():
		var count_val := int(cnt)
		var btn: Button = _target_buttons[cnt]
		btn.pressed.connect(func() -> void:
			if not NetworkManager.is_host:
				return
			NetworkManager.update_room_config({"target_players": count_val})
		)


func _on_ready_pressed() -> void:
	var local_info: Dictionary = NetworkManager.players.get(NetworkManager.local_player_id, {})
	var next_ready := not bool(local_info.get("ready", false))
	NetworkManager.set_local_ready(next_ready)


func _on_start_pressed() -> void:
	var res := NetworkManager.request_start_match()
	if not res.get("ok", false):
		_status_label.text = str(res.get("error", "Cannot start match"))


func _refresh_lobby() -> void:
	var rc := NetworkManager.room_config
	var is_host := NetworkManager.is_host
	_room_title_label.text = str(rc.get("room_name", "Pocket Room"))
	if is_host:
		_ip_badge_label.text = "IP: %s:%d" % [LanDiscoveryScript.get_primary_local_ipv4(), int(rc.get("port", 7777))]
	else:
		_ip_badge_label.text = "Connected: %s" % NetworkManager.room_code

	_syncing_ui = true
	var game_id := str(rc.get("game_id", "bluff"))
	for i in range(_game_option.item_count):
		if str(_game_option.get_item_metadata(i)) == game_id:
			_game_option.select(i)
			break

	var preset := int(rc.get("rule_preset", 0))
	for i in range(_preset_option.item_count):
		if _preset_option.get_item_id(i) == preset:
			_preset_option.select(i)
			break

	var decks := clampi(int(rc.get("deck_count", 1)), 1, 4)
	_deck_value_label.text = "%d %s" % [decks, "Deck" if decks == 1 else "Decks"]
	_fill_bots_toggle.button_pressed = bool(rc.get("fill_with_bots", true))
	_syncing_ui = false

	_game_option.disabled = not is_host
	_preset_option.disabled = not is_host
	_deck_minus_btn.disabled = (not is_host) or (decks <= 1)
	_deck_plus_btn.disabled = (not is_host) or (decks >= 4)
	_fill_bots_toggle.disabled = not is_host
	for cnt in _target_buttons.keys():
		(_target_buttons[cnt] as Button).disabled = not is_host

	_settings_hint.text = "You are Host — changes sync live to all connected players." if is_host else "Read-only — Host controls match settings."

	_ready_btn.visible = not is_host
	_start_btn.visible = is_host
	if not is_host:
		var local_info: Dictionary = NetworkManager.players.get(NetworkManager.local_player_id, {})
		var is_ready := bool(local_info.get("ready", false))
		_ready_btn.text = "Unready" if is_ready else "Ready"
	else:
		var total_participants := NetworkManager.get_effective_participant_count()
		_start_btn.disabled = total_participants < 2
		_status_label.text = "%d/%d participants ready — tap Start Match when ready." % [
			total_participants,
			int(rc.get("target_players", 4)),
		]
	if not is_host:
		_status_label.text = "Connected (%d humans) — waiting for Host to start." % NetworkManager.players.size()

	_rebuild_players_list()
	_apply_theme()


func _rebuild_players_list() -> void:
	for child in _players_list.get_children():
		child.queue_free()

	var tt := ThemeManager.get_table_theme()
	var pids := NetworkManager.players.keys()
	pids.sort()

	for pid_var in pids:
		var pid := int(pid_var)
		var p: Dictionary = NetworkManager.players[pid_var]
		var is_me := (pid == NetworkManager.local_player_id)
		var is_host_p := bool(p.get("is_host", pid == 1))
		var is_ready := bool(p.get("ready", false))
		var name_str := str(p.get("name", "Player %d" % pid))
		if is_me:
			name_str += " (You)"
		var role_tag := "HOST" if is_host_p else ("READY" if is_ready else "WAITING")
		_add_player_row(name_str, role_tag, tt["accent"] if (is_host_p or is_ready) else tt["text_muted"], tt)

	var rc := NetworkManager.room_config
	if bool(rc.get("fill_with_bots", true)):
		var target := clampi(int(rc.get("target_players", 4)), 2, 4)
		var bot_slots := maxi(0, target - pids.size())
		for b in range(bot_slots):
			_add_player_row("Bot %d" % (b + 1), "BOT FILL", tt["text_muted"], tt)


func _add_player_row(name_txt: String, badge_txt: String, badge_col: Color, tt: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 52)
	panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_primary"], tt["border"], 10, 1))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var row := HBoxContainer.new()
	margin.add_child(row)

	var n_lbl := Label.new()
	n_lbl.text = name_txt
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n_lbl.add_theme_font_size_override("font_size", 16)
	n_lbl.add_theme_color_override("font_color", tt["text_primary"])

	var b_lbl := Label.new()
	b_lbl.text = badge_txt
	b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b_lbl.add_theme_font_size_override("font_size", 14)
	b_lbl.add_theme_color_override("font_color", badge_col)

	row.add_child(n_lbl)
	row.add_child(b_lbl)
	_players_list.add_child(panel)


func _apply_theme() -> void:
	var tt := ThemeManager.get_table_theme()
	_bg_rect.color = tt["bg_primary"]

	_top_bar_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_elevated"], tt["border"], 14, 1))
	_ip_badge_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_surface"], tt["accent"], 10, 1))
	_players_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_elevated"], tt["border"], 16, 1))
	_settings_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_surface"], tt["border"], 16, 1))
	_bottom_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_elevated"], tt["border"], 14, 1))

	for lbl in [_room_title_label, _ip_badge_label, _players_title, _settings_title, _deck_value_label, _status_label]:
		lbl.add_theme_color_override("font_color", tt["text_primary"])
	for lbl in [_game_label, _preset_label, _deck_label, _target_label, _settings_hint]:
		lbl.add_theme_color_override("font_color", tt["text_muted"])
	_fill_bots_toggle.add_theme_color_override("font_color", tt["text_primary"])

	ThemeManager.style_button(_leave_btn, tt["bg_surface"], tt["border"], tt["text_primary"], 10)
	ThemeManager.style_button(_game_option, tt["bg_elevated"], tt["border"], tt["text_primary"], 10)
	ThemeManager.style_button(_preset_option, tt["bg_elevated"], tt["border"], tt["text_primary"], 10)
	ThemeManager.style_button(_deck_minus_btn, tt["bg_elevated"], tt["border"], tt["text_primary"], 10)
	ThemeManager.style_button(_deck_plus_btn, tt["bg_elevated"], tt["border"], tt["text_primary"], 10)
	ThemeManager.style_button(_start_btn, tt["accent"], tt["accent"], tt["bg_elevated"], 12, 2)

	var local_info: Dictionary = NetworkManager.players.get(NetworkManager.local_player_id, {})
	var is_ready := bool(local_info.get("ready", false))
	ThemeManager.style_button(
		_ready_btn,
		tt["accent"] if is_ready else tt["bg_surface"],
		tt["accent"],
		tt["bg_elevated"] if is_ready else tt["text_primary"],
		12,
		2
	)

	var target_players := clampi(int(NetworkManager.room_config.get("target_players", 4)), 2, 4)
	for cnt in _target_buttons.keys():
		var btn: Button = _target_buttons[cnt]
		var is_sel: bool = (int(cnt) == target_players)
		ThemeManager.style_button(
			btn,
			tt["accent"] if is_sel else tt["bg_elevated"],
			tt["accent"] if is_sel else tt["border"],
			tt["bg_elevated"] if is_sel else tt["text_primary"],
			10,
			2 if is_sel else 1
		)
