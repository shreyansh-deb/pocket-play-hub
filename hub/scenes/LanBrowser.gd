extends Control
## LAN Browser: editable nickname, Host LAN Room, live UDP auto-discovery list,
## and Direct IP fallback for mobile hotspots that block UDP broadcast.

const LanDiscoveryScript := preload("res://hub/network/LanDiscovery.gd")

@onready var _bg_rect: ColorRect = $Background
@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _top_bar_panel: PanelContainer = $SafeMargin/RootVBox/TopBarPanel
@onready var _back_btn: Button = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/BackButton
@onready var _title_label: Label = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/TitleLabel
@onready var _nick_prompt: Label = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/NicknamePromptLabel
@onready var _nick_input: LineEdit = $SafeMargin/RootVBox/TopBarPanel/TopBarMargin/TopBarHBox/NicknameInput

@onready var _host_panel: PanelContainer = $SafeMargin/RootVBox/ContentHBox/HostPanel
@onready var _host_title: Label = $SafeMargin/RootVBox/ContentHBox/HostPanel/HostMargin/HostVBox/HostSectionTitle
@onready var _local_ip_label: Label = $SafeMargin/RootVBox/ContentHBox/HostPanel/HostMargin/HostVBox/LocalIpLabel
@onready var _room_name_label: Label = $SafeMargin/RootVBox/ContentHBox/HostPanel/HostMargin/HostVBox/RoomNameLabel
@onready var _room_name_input: LineEdit = $SafeMargin/RootVBox/ContentHBox/HostPanel/HostMargin/HostVBox/RoomNameInput
@onready var _host_hint: Label = $SafeMargin/RootVBox/ContentHBox/HostPanel/HostMargin/HostVBox/HostHintLabel
@onready var _host_btn: Button = $SafeMargin/RootVBox/ContentHBox/HostPanel/HostMargin/HostVBox/HostButton

@onready var _join_panel: PanelContainer = $SafeMargin/RootVBox/ContentHBox/JoinPanel
@onready var _join_title: Label = $SafeMargin/RootVBox/ContentHBox/JoinPanel/JoinMargin/JoinVBox/JoinHeaderHBox/JoinSectionTitle
@onready var _scan_label: Label = $SafeMargin/RootVBox/ContentHBox/JoinPanel/JoinMargin/JoinVBox/JoinHeaderHBox/ScanLabel
@onready var _rooms_list: VBoxContainer = $SafeMargin/RootVBox/ContentHBox/JoinPanel/JoinMargin/JoinVBox/RoomsScroll/RoomsListVBox
@onready var _direct_ip_label: Label = $SafeMargin/RootVBox/ContentHBox/JoinPanel/JoinMargin/JoinVBox/DirectIpLabel
@onready var _direct_ip_input: LineEdit = $SafeMargin/RootVBox/ContentHBox/JoinPanel/JoinMargin/JoinVBox/DirectIpHBox/DirectIpInput
@onready var _join_ip_btn: Button = $SafeMargin/RootVBox/ContentHBox/JoinPanel/JoinMargin/JoinVBox/DirectIpHBox/JoinIpButton

@onready var _status_panel: PanelContainer = $SafeMargin/RootVBox/StatusPanel
@onready var _status_label: Label = $SafeMargin/RootVBox/StatusPanel/StatusMargin/StatusLabel

var _joining: bool = false


func _ready() -> void:
	_nick_input.text = NetworkManager.nickname
	_room_name_input.text = "%s's Room" % NetworkManager.nickname
	_local_ip_label.text = "Your IP: %s:7777" % LanDiscoveryScript.get_primary_local_ipv4()

	_connect_signals()
	_attach_button_feel()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_refresh_safe_area)
	_start_discovery()
	_rebuild_rooms_list([])
	_apply_theme()


func _refresh_safe_area() -> void:
	ThemeManager.apply_safe_margins(_safe_margin, 16, 10, 16, 12)


func _attach_button_feel() -> void:
	for btn in [_back_btn, _host_btn, _join_ip_btn]:
		ThemeManager.attach_press_feel(btn)


func _exit_tree() -> void:
	var disc := NetworkManager.get_lan_discovery()
	if disc != null and disc.rooms_updated.is_connected(_rebuild_rooms_list):
		disc.rooms_updated.disconnect(_rebuild_rooms_list)
	if not NetworkManager.has_active_peer() and disc != null:
		disc.stop_listening()


func _connect_signals() -> void:
	ThemeManager.theme_changed.connect(_apply_theme)
	NetworkManager.lobby_updated.connect(_on_lobby_synced)
	NetworkManager.connection_failed.connect(_on_connection_failed)

	_back_btn.pressed.connect(func() -> void:
		var disc := NetworkManager.get_lan_discovery()
		if disc != null:
			disc.stop_listening()
		get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")
	)

	_nick_input.text_changed.connect(func(txt: String) -> void:
		NetworkManager.set_nickname(txt)
	)
	_nick_input.text_submitted.connect(func(txt: String) -> void:
		NetworkManager.set_nickname(txt)
		_nick_input.release_focus()
	)

	_host_btn.pressed.connect(_on_host_pressed)
	_join_ip_btn.pressed.connect(_on_join_ip_pressed)
	_direct_ip_input.text_submitted.connect(func(_t: String) -> void:
		_on_join_ip_pressed()
	)


func _start_discovery() -> void:
	var disc := NetworkManager.get_lan_discovery()
	if disc == null:
		return
	if not disc.rooms_updated.is_connected(_rebuild_rooms_list):
		disc.rooms_updated.connect(_rebuild_rooms_list)
	var err := disc.start_listening()
	if err == OK:
		_scan_label.text = "UDP :%d Live" % LanDiscoveryScript.DISCOVERY_PORT
	else:
		_scan_label.text = "UDP bind err %d (Use Direct IP)" % err


func _on_host_pressed() -> void:
	NetworkManager.set_nickname(_nick_input.text)
	var disc := NetworkManager.get_lan_discovery()
	if disc != null:
		disc.stop_listening()

	var target_players := clampi(int(NetworkManager.room_config.get("target_players", 4)), 2, 4)
	var err := NetworkManager.host_lan_room(_room_name_input.text, 7777, target_players)
	if err != OK:
		_status_label.text = NetworkManager.last_status_message
		_start_discovery()
		return
	get_tree().change_scene_to_file("res://hub/scenes/RoomLobby.tscn")


func _on_join_ip_pressed() -> void:
	var raw := _direct_ip_input.text.strip_edges()
	if raw.is_empty():
		_status_label.text = "Enter the Host's IPv4 address (e.g. 192.168.43.1)."
		return
	var host_ip := raw
	var port := 7777
	if raw.contains(":"):
		var parts := raw.split(":", false, 1)
		host_ip = parts[0].strip_edges()
		if parts.size() > 1 and parts[1].strip_edges().is_valid_int():
			port = int(parts[1].strip_edges())
	_attempt_join(host_ip, port)


func _attempt_join(ip: String, port: int) -> void:
	if _joining:
		return
	NetworkManager.set_nickname(_nick_input.text)
	var disc := NetworkManager.get_lan_discovery()
	if disc != null:
		disc.stop_listening()

	_joining = true
	_join_ip_btn.disabled = true
	_host_btn.disabled = true
	_status_label.text = "Connecting to %s:%d..." % [ip, port]

	var err := NetworkManager.join_lan_room(ip, port)
	if err != OK:
		_joining = false
		_join_ip_btn.disabled = false
		_host_btn.disabled = false
		_status_label.text = NetworkManager.last_status_message
		_start_discovery()


func _on_lobby_synced() -> void:
	if NetworkManager.session_mode == NetworkManager.SessionMode.LAN and not NetworkManager.is_host:
		_joining = false
		get_tree().change_scene_to_file("res://hub/scenes/RoomLobby.tscn")


func _on_connection_failed(reason: String) -> void:
	_joining = false
	_join_ip_btn.disabled = false
	_host_btn.disabled = false
	_status_label.text = reason
	_start_discovery()


func _rebuild_rooms_list(rooms: Array[Dictionary]) -> void:
	for child in _rooms_list.get_children():
		child.queue_free()

	var tt := ThemeManager.get_table_theme()
	if rooms.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No LAN rooms discovered yet. Make sure both devices are on the same Wi-Fi/hotspot or enter Direct IP below."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 14)
		empty_lbl.add_theme_color_override("font_color", tt["text_muted"])
		_rooms_list.add_child(empty_lbl)
		return

	for r in rooms:
		var ip := str(r["ip"])
		var port := int(r["port"])
		var game_meta := GameRegistry.get_game(str(r.get("game_id", "bluff")))
		var game_title := str(game_meta.get("title", "Bluff"))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 62)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "  %s  |  %s  |  %d/%d Players  |  Tap to Join (%s:%d)" % [
			str(r["room_name"]),
			game_title,
			int(r["players"]),
			int(r["max_players"]),
			ip,
			port,
		]
		btn.add_theme_font_size_override("font_size", 15)
		ThemeManager.style_button(btn, tt["bg_elevated"], Color.TRANSPARENT, tt["text_primary"], 18, 0, 8)
		ThemeManager.attach_press_feel(btn, 8)
		btn.pressed.connect(func() -> void:
			ThemeManager.vibrate_tap(8)
			_attempt_join(ip, port)
		)
		_rooms_list.add_child(btn)


func _apply_theme() -> void:
	var tt := ThemeManager.get_table_theme()
	ThemeManager.apply_table_backdrop(_bg_rect, false)

	_top_bar_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_surface"], Color.TRANSPARENT, 22, 0, 12))
	_host_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_surface"], Color.TRANSPARENT, 26, 0, 14))
	_join_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_surface"], Color.TRANSPARENT, 26, 0, 14))
	_status_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["bg_pill"], Color.TRANSPARENT, 999, 0, 4))

	for lbl in [_title_label, _host_title, _join_title, _status_label]:
		lbl.add_theme_color_override("font_color", tt["text_primary"])
	for lbl in [_nick_prompt, _room_name_label, _host_hint, _scan_label, _direct_ip_label]:
		lbl.add_theme_color_override("font_color", tt["text_muted"])
	_local_ip_label.add_theme_color_override("font_color", tt["accent"])

	ThemeManager.style_button(_back_btn, tt["bg_pill"], Color.TRANSPARENT, tt["text_primary"], 999, 0, 6)
	ThemeManager.style_button(_host_btn, tt["accent"], Color.TRANSPARENT, tt.get("text_on_accent", ThemeManager.contrast_ink(tt["accent"])), 999, 0, 14)
	ThemeManager.style_button(_join_ip_btn, tt["bg_elevated"], Color.TRANSPARENT, tt["text_primary"], 999, 0, 8)

	for le in [_nick_input, _room_name_input, _direct_ip_input]:
		le.add_theme_stylebox_override("normal", ThemeManager.make_stylebox(tt["bg_pill"], Color.TRANSPARENT, 14, 0, 0))
		le.add_theme_stylebox_override("focus", ThemeManager.make_stylebox(tt["bg_elevated"], tt["accent"], 14, 2, 6))
		le.add_theme_color_override("font_color", tt["text_primary"])
		le.add_theme_color_override("font_placeholder_color", tt["text_muted"])
