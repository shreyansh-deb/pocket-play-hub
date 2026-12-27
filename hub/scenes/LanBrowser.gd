extends Control
## Mobile-first LAN Multiplayer browser (Portrait stacked + Landscape 2-column).
## Standardized 48px top nav, borderless atmospheric backdrop, Copy IP + pure-GDScript QR sharing,
## live UDP discovery, validated Join by IP, and keyboard-safe ScrollContainer.

const LanDiscoveryScript := preload("res://hub/network/LanDiscovery.gd")
const GameRegistryScript := preload("res://hub/autoload/GameRegistry.gd")
const UiIconScene := preload("res://hub/ui/UiIcon.gd")
const ToastBannerScene := preload("res://hub/ui/ToastBanner.gd")
const QrCodeGeneratorScript := preload("res://hub/ui/QrCodeGenerator.gd")

@onready var _bg_rect: ColorRect = $Background
@onready var _safe_margin: MarginContainer = $SafeMargin

var _root_vbox: VBoxContainer = null
var _back_btn: Button = null
var _back_icon: UiIconScene = null
var _title_label: Label = null
var _refresh_btn: Button = null
var _refresh_icon: UiIconScene = null

var _body_scroll: ScrollContainer = null
var _columns_box: BoxContainer = null
var _left_col: VBoxContainer = null
var _right_col: VBoxContainer = null

var _profile_card: PanelContainer = null
var _profile_title: Label = null
var _nick_input: LineEdit = null

var _host_card: PanelContainer = null
var _host_title: Label = null
var _room_name_lbl: Label = null
var _room_name_input: LineEdit = null
var _addr_pill: PanelContainer = null
var _local_ip_label: Label = null
var _copy_ip_btn: Button = null
var _copy_icon: UiIconScene = null
var _qr_btn: Button = null
var _qr_icon: UiIconScene = null
var _host_btn: Button = null

var _rooms_card: PanelContainer = null
var _rooms_title: Label = null
var _scan_dot: UiIconScene = null
var _scan_label: Label = null
var _rooms_refresh_btn: Button = null
var _rooms_refresh_icon: UiIconScene = null
var _rooms_list: VBoxContainer = null

var _join_card: PanelContainer = null
var _join_title: Label = null
var _direct_ip_input: LineEdit = null
var _ip_error_label: Label = null
var _join_ip_btn: Button = null

var _status_label: Label = null
var _toast: ToastBannerScene = null

var _qr_overlay: ColorRect = null
var _qr_panel: PanelContainer = null
var _qr_title: Label = null
var _qr_tex_rect: TextureRect = null
var _qr_addr_lbl: Label = null
var _qr_hint_lbl: Label = null
var _qr_close_btn: Button = null

var _joining: bool = false
var _is_portrait: bool = false
var _layout_initialized: bool = false
var _last_layout_vp: Vector2 = Vector2(412.0, 915.0)
var _flip_seq: int = 0
var _scan_pulse_t: float = 0.0
var _local_addr: String = "127.0.0.1:7777"


static func validate_ip_port(raw: String) -> Dictionary:
	var trimmed := raw.strip_edges()
	if trimmed.is_empty():
		return {"ok": false, "ip": "", "port": 7777, "error": "Enter the host's IPv4 address (e.g. 192.168.43.1)."}
	var host_ip := trimmed
	var port := 7777
	if trimmed.contains(":"):
		var parts := trimmed.split(":")
		if parts.size() != 2:
			return {"ok": false, "ip": "", "port": 0, "error": "Use format ip or ip:port (e.g. 192.168.43.1:7777)."}
		host_ip = parts[0].strip_edges()
		var port_str := parts[1].strip_edges()
		if port_str.is_empty() or not port_str.is_valid_int():
			return {"ok": false, "ip": "", "port": 0, "error": "Port must be a number between 1 and 65535."}
		port = int(port_str)
		if port < 1 or port > 65535:
			return {"ok": false, "ip": "", "port": 0, "error": "Port must be between 1 and 65535."}
	var octets := host_ip.split(".")
	if octets.size() != 4:
		return {"ok": false, "ip": "", "port": 0, "error": "Enter a valid IPv4 address (4 numbers separated by dots)."}
	for oct_s in octets:
		if oct_s.is_empty() or not oct_s.is_valid_int():
			return {"ok": false, "ip": "", "port": 0, "error": "IPv4 octets must be numbers from 0 to 255."}
		var val := int(oct_s)
		if val < 0 or val > 255:
			return {"ok": false, "ip": "", "port": 0, "error": "Each IPv4 number must be between 0 and 255."}
	return {"ok": true, "ip": host_ip, "port": port, "error": ""}


func _ready() -> void:
	ViewportManager.apply_orientation_for_game("bluff")
	_local_addr = "%s:7777" % LanDiscoveryScript.get_primary_local_ipv4()
	_build_ui()
	_build_qr_modal()
	_nick_input.text = NetworkManager.nickname
	_room_name_input.text = "%s's Room" % NetworkManager.nickname
	_local_ip_label.text = _local_addr

	_connect_signals()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_refresh_safe_area)
	ViewportManager.layout_mode_changed.connect(_on_layout_mode_changed)
	_on_layout_mode_changed(ViewportManager.is_portrait, ViewportManager.logical_size)
	_start_discovery()
	_rebuild_rooms_list([])
	_apply_theme(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_action()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_handle_back_action()


func _handle_back_action() -> void:
	if _qr_overlay != null and _qr_overlay.visible:
		_close_qr_modal()
		return
	_go_back_to_hub()


func _go_back_to_hub() -> void:
	var disc := NetworkManager.get_lan_discovery()
	if disc != null:
		disc.stop_listening()
	get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")


func _process(delta: float) -> void:
	if _scan_dot == null:
		return
	if Motion.reduced_motion:
		_scan_dot.modulate.a = 1.0
	else:
		_scan_pulse_t += delta * 2.6
		_scan_dot.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(_scan_pulse_t))


func _build_ui() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	_root_vbox = VBoxContainer.new()
	_root_vbox.add_theme_constant_override("separation", 10)
	_safe_margin.add_child(_root_vbox)

	# Standardized 48px Top Navigation Bar (< Back | Centered Title | Refresh)
	var top_nav := HBoxContainer.new()
	top_nav.name = "TopNavBar"
	top_nav.custom_minimum_size = Vector2(0, 48)
	top_nav.add_theme_constant_override("separation", 8)
	top_nav.alignment = BoxContainer.ALIGNMENT_CENTER
	_root_vbox.add_child(top_nav)

	_back_btn = _make_icon_nav_btn("back", "Back to Hub")
	_back_icon = _back_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_back_btn, 8)
	top_nav.add_child(_back_btn)

	_title_label = Label.new()
	_title_label.text = "LAN multiplayer"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 18)
	if bold != null:
		_title_label.add_theme_font_override("font", bold)
	top_nav.add_child(_title_label)

	_refresh_btn = _make_icon_nav_btn("refresh", "Refresh rooms")
	_refresh_icon = _refresh_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_refresh_btn, 8)
	top_nav.add_child(_refresh_btn)

	# Keyboard-safe ScrollContainer wrapping cards
	_body_scroll = ScrollContainer.new()
	_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_body_scroll.follow_focus = true
	_root_vbox.add_child(_body_scroll)

	_columns_box = BoxContainer.new()
	_columns_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns_box.add_theme_constant_override("separation", 12)
	_body_scroll.add_child(_columns_box)

	_left_col = VBoxContainer.new()
	_left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_col.size_flags_stretch_ratio = 0.48
	_left_col.add_theme_constant_override("separation", 12)
	_columns_box.add_child(_left_col)

	_right_col = VBoxContainer.new()
	_right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_col.size_flags_stretch_ratio = 0.52
	_right_col.add_theme_constant_override("separation", 12)
	_columns_box.add_child(_right_col)

	# Card 1: Player Profile
	var p_wrap := _make_card()
	_profile_card = p_wrap["panel"]
	var p_vb: VBoxContainer = p_wrap["vbox"]
	_profile_title = _make_label("Your name", 14, semi)
	p_vb.add_child(_profile_title)
	_nick_input = LineEdit.new()
	_nick_input.custom_minimum_size = Vector2(0, 44)
	_nick_input.placeholder_text = "Player_0001"
	_nick_input.max_length = 20
	_nick_input.add_theme_font_size_override("font_size", 15)
	p_vb.add_child(_nick_input)
	_left_col.add_child(_profile_card)

	# Card 2: Host Room
	var h_wrap := _make_card()
	_host_card = h_wrap["panel"]
	var h_vb: VBoxContainer = h_wrap["vbox"]
	_host_title = _make_label("Host room", 16, bold)
	h_vb.add_child(_host_title)

	_room_name_lbl = _make_label("Room name", 12, semi)
	h_vb.add_child(_room_name_lbl)
	_room_name_input = LineEdit.new()
	_room_name_input.custom_minimum_size = Vector2(0, 44)
	_room_name_input.placeholder_text = "Pocket Table"
	_room_name_input.max_length = 28
	_room_name_input.add_theme_font_size_override("font_size", 15)
	h_vb.add_child(_room_name_input)

	# Local IP pill + Copy IP + QR Code
	var addr_row := HBoxContainer.new()
	addr_row.add_theme_constant_override("separation", 8)
	h_vb.add_child(addr_row)

	_addr_pill = PanelContainer.new()
	_addr_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_addr_pill.custom_minimum_size = Vector2(0, 40)
	var ap_pad := MarginContainer.new()
	ap_pad.add_theme_constant_override("margin_left", 12)
	ap_pad.add_theme_constant_override("margin_right", 12)
	ap_pad.add_theme_constant_override("margin_top", 4)
	ap_pad.add_theme_constant_override("margin_bottom", 4)
	_addr_pill.add_child(ap_pad)
	_local_ip_label = _make_label(_local_addr, 13, semi)
	_local_ip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_local_ip_label.clip_text = true
	_local_ip_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ap_pad.add_child(_local_ip_label)
	addr_row.add_child(_addr_pill)

	_copy_ip_btn = _make_chip_btn("copy", "Copy", 74, 40, semi)
	_copy_icon = _copy_ip_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_copy_ip_btn, 8)
	addr_row.add_child(_copy_ip_btn)

	_qr_btn = _make_chip_btn("qr", "QR", 62, 40, semi)
	_qr_icon = _qr_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_qr_btn, 8)
	addr_row.add_child(_qr_btn)

	_host_btn = Button.new()
	_host_btn.text = "Host LAN room"
	_host_btn.custom_minimum_size = Vector2(0, 48)
	_host_btn.add_theme_font_size_override("font_size", 15)
	if bold != null:
		_host_btn.add_theme_font_override("font", bold)
	Motion.attach_button_feedback(_host_btn, 10)
	h_vb.add_child(_host_btn)
	_left_col.add_child(_host_card)

	# Card 3: Discovered Rooms
	var r_wrap := _make_card()
	_rooms_card = r_wrap["panel"]
	var r_vb: VBoxContainer = r_wrap["vbox"]
	var r_hdr := HBoxContainer.new()
	r_hdr.add_theme_constant_override("separation", 8)
	r_vb.add_child(r_hdr)

	_rooms_title = _make_label("Discovered rooms", 16, bold)
	_rooms_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_hdr.add_child(_rooms_title)

	var scan_hb := HBoxContainer.new()
	scan_hb.add_theme_constant_override("separation", 5)
	scan_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r_hdr.add_child(scan_hb)
	_scan_dot = UiIconScene.new()
	_scan_dot.configure("dot", ThemeManager.get_table_theme()["accent"], Vector2(8, 8))
	_scan_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scan_hb.add_child(_scan_dot)
	_scan_label = _make_label("Searching", 11, semi)
	_scan_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scan_hb.add_child(_scan_label)

	_rooms_refresh_btn = _make_icon_nav_btn("refresh", "Rescan Wi-Fi")
	_rooms_refresh_btn.custom_minimum_size = Vector2(36, 36)
	_rooms_refresh_icon = _rooms_refresh_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_rooms_refresh_btn, 8)
	r_hdr.add_child(_rooms_refresh_btn)

	_rooms_list = VBoxContainer.new()
	_rooms_list.add_theme_constant_override("separation", 8)
	r_vb.add_child(_rooms_list)
	_right_col.add_child(_rooms_card)

	# Card 4: Join by IP
	var j_wrap := _make_card()
	_join_card = j_wrap["panel"]
	var j_vb: VBoxContainer = j_wrap["vbox"]
	_join_title = _make_label("Join by IP", 16, bold)
	j_vb.add_child(_join_title)

	_direct_ip_input = LineEdit.new()
	_direct_ip_input.custom_minimum_size = Vector2(0, 44)
	_direct_ip_input.placeholder_text = "192.168.43.1 (or ip:port)"
	_direct_ip_input.add_theme_font_size_override("font_size", 15)
	j_vb.add_child(_direct_ip_input)

	_ip_error_label = _make_label("", 12, semi)
	_ip_error_label.visible = false
	_ip_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	j_vb.add_child(_ip_error_label)

	_join_ip_btn = Button.new()
	_join_ip_btn.text = "Join IP"
	_join_ip_btn.custom_minimum_size = Vector2(0, 46)
	_join_ip_btn.add_theme_font_size_override("font_size", 15)
	if semi != null:
		_join_ip_btn.add_theme_font_override("font", semi)
	Motion.attach_button_feedback(_join_ip_btn, 10)
	j_vb.add_child(_join_ip_btn)
	_right_col.add_child(_join_card)

	# Subtle bottom status line inside scroll (clears gesture bar safely)
	_status_label = _make_label("Host a room on Wi-Fi/hotspot or tap a room to join.", 12, semi)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_root_vbox.add_child(_status_label)

	_toast = ToastBannerScene.new()
	_toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)
	_toast.set_compact(true)


func _build_qr_modal() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	_qr_overlay = ColorRect.new()
	_qr_overlay.name = "QRModalOverlay"
	_qr_overlay.visible = false
	_qr_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_qr_overlay.color = Motion.get_scrim_color(0.68)
	_qr_overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not _qr_panel.get_global_rect().has_point(ev.global_position):
				_close_qr_modal()
	)
	add_child(_qr_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_qr_overlay.add_child(cc)

	_qr_panel = PanelContainer.new()
	_qr_panel.custom_minimum_size = Vector2(300, 0)
	cc.add_child(_qr_panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_bottom", 18)
	_qr_panel.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	pad.add_child(vb)

	_qr_title = _make_label("Share room address", 17, bold)
	_qr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_qr_title)

	var qr_frame := PanelContainer.new()
	qr_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	qr_frame.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(Color.WHITE, Color.TRANSPARENT, 14, 0, 4))
	var qpad := MarginContainer.new()
	qpad.add_theme_constant_override("margin_left", 10)
	qpad.add_theme_constant_override("margin_top", 10)
	qpad.add_theme_constant_override("margin_right", 10)
	qpad.add_theme_constant_override("margin_bottom", 10)
	qr_frame.add_child(qpad)
	_qr_tex_rect = TextureRect.new()
	_qr_tex_rect.custom_minimum_size = Vector2(186, 186)
	_qr_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	qpad.add_child(_qr_tex_rect)
	vb.add_child(qr_frame)

	_qr_addr_lbl = _make_label(_local_addr, 15, bold)
	_qr_addr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_qr_addr_lbl)

	_qr_hint_lbl = _make_label("Scan with a phone camera or type into Join by IP.", 12, semi)
	_qr_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qr_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_qr_hint_lbl)

	_qr_close_btn = Button.new()
	_qr_close_btn.text = "Close"
	_qr_close_btn.custom_minimum_size = Vector2(0, 44)
	_qr_close_btn.add_theme_font_size_override("font_size", 14)
	if semi != null:
		_qr_close_btn.add_theme_font_override("font", semi)
	Motion.attach_button_feedback(_qr_close_btn, 8)
	_qr_close_btn.pressed.connect(_close_qr_modal)
	vb.add_child(_qr_close_btn)


func _make_card() -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)
	return {"panel": panel, "vbox": vb}


func _make_label(txt: String, sz: int, font_res: Font) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", sz)
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	return lbl


func _make_icon_nav_btn(icon_kind: String, tip: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(44, 44)
	btn.text = ""
	btn.tooltip_text = tip
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)
	var ic := UiIconScene.new()
	ic.configure(icon_kind, Color.WHITE, Vector2(18, 18))
	cc.add_child(ic)
	btn.set_meta("_icon", ic)
	return btn


func _make_chip_btn(icon_kind: String, label_txt: String, min_w: int, min_h: int, font_res: Font) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(min_w, min_h)
	btn.text = ""
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)
	var ic := UiIconScene.new()
	ic.configure(icon_kind, Color.WHITE, Vector2(14, 14))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var lbl := _make_label(label_txt, 12, font_res)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)
	btn.set_meta("_icon", ic)
	btn.set_meta("_label", lbl)
	return btn


func _on_layout_mode_changed(is_port: bool, vp_sz: Vector2) -> void:
	var flip_nodes: Array = [_profile_card, _host_card, _rooms_card, _join_card]
	var should_flip := _layout_initialized and (is_port != _is_portrait)
	var old_rects: Dictionary = {}
	var old_vp := _last_layout_vp
	if should_flip:
		Motion.cancel_orientation_reflow(flip_nodes)
		old_rects = Motion.capture_rects(flip_nodes)
	_is_portrait = is_port
	_last_layout_vp = vp_sz
	_layout_initialized = true
	_columns_box.vertical = is_port
	_columns_box.add_theme_constant_override("separation", 12)
	_refresh_safe_area()
	if _toast != null:
		var tw := minf(360.0 if is_port else 420.0, maxf(240.0, vp_sz.x - 32.0))
		var insets := ViewportManager.get_logical_safe_insets(get_viewport())
		_toast.anchor_left = 0.5
		_toast.anchor_right = 0.5
		_toast.anchor_top = 0.0
		_toast.anchor_bottom = 0.0
		_toast.offset_left = -tw * 0.5
		_toast.offset_right = tw * 0.5
		_toast.set_top_position(float(int(insets["top"])) + 58.0)
	if should_flip:
		_flip_seq += 1
		call_deferred("_run_orientation_flip", _flip_seq, old_rects, old_vp, vp_sz)


func _run_orientation_flip(seq_id: int, old_rects: Dictionary, old_vp: Vector2, new_vp: Vector2) -> void:
	if seq_id != _flip_seq or not is_inside_tree():
		return
	var flip_nodes: Array = [_profile_card, _host_card, _rooms_card, _join_card]
	Motion.animate_orientation_reflow(flip_nodes, old_rects, Motion.DUR_ORIENTATION_REFLOW, old_vp, new_vp)


func _refresh_safe_area() -> void:
	var side := 12 if _is_portrait else 16
	ViewportManager.apply_safe_margins(_safe_margin, side, 8, side, 14)
	if _toast != null:
		var insets := ViewportManager.get_logical_safe_insets(get_viewport())
		_toast.set_top_position(float(int(insets["top"])) + 58.0)


func _exit_tree() -> void:
	var disc := NetworkManager.get_lan_discovery()
	if disc != null and disc.rooms_updated.is_connected(_rebuild_rooms_list):
		disc.rooms_updated.disconnect(_rebuild_rooms_list)
	if not NetworkManager.has_active_peer() and disc != null:
		disc.stop_listening()


func _connect_signals() -> void:
	ThemeManager.theme_changed.connect(func() -> void: _apply_theme(true))
	NetworkManager.lobby_updated.connect(_on_lobby_synced)
	NetworkManager.connection_failed.connect(_on_connection_failed)

	_back_btn.pressed.connect(_go_back_to_hub)
	_refresh_btn.pressed.connect(_on_refresh_pressed)
	_rooms_refresh_btn.pressed.connect(_on_refresh_pressed)
	_copy_ip_btn.pressed.connect(_on_copy_ip_pressed)
	_qr_btn.pressed.connect(_open_qr_modal)

	_nick_input.text_changed.connect(func(txt: String) -> void:
		NetworkManager.set_nickname(txt)
	)
	_nick_input.text_submitted.connect(func(txt: String) -> void:
		NetworkManager.set_nickname(txt)
		_nick_input.release_focus()
	)
	_direct_ip_input.text_changed.connect(func(_t: String) -> void:
		if _ip_error_label != null and _ip_error_label.visible:
			_ip_error_label.visible = false
	)
	_host_btn.pressed.connect(_on_host_pressed)
	_join_ip_btn.pressed.connect(_on_join_ip_pressed)
	_direct_ip_input.text_submitted.connect(func(_t: String) -> void:
		_on_join_ip_pressed()
	)


func _on_refresh_pressed() -> void:
	_local_addr = "%s:7777" % LanDiscoveryScript.get_primary_local_ipv4()
	_local_ip_label.text = _local_addr
	var disc := NetworkManager.get_lan_discovery()
	if disc != null:
		disc.stop_listening()
	_start_discovery()
	_show_toast("Refreshing local rooms...", "info")


func _on_copy_ip_pressed() -> void:
	DisplayServer.clipboard_set(_local_addr)
	_show_toast("Copied %s" % _local_addr, "cyan")


func _open_qr_modal() -> void:
	_local_addr = "%s:7777" % LanDiscoveryScript.get_primary_local_ipv4()
	_qr_addr_lbl.text = _local_addr
	_qr_tex_rect.texture = QrCodeGeneratorScript.make_texture(_local_addr, 8, 3)
	Motion.open_modal(_qr_overlay, _qr_panel, Motion.DUR_MODAL_ENTER)


func _close_qr_modal() -> void:
	if _qr_overlay != null and _qr_overlay.visible:
		Motion.close_modal(_qr_overlay, _qr_panel, Callable(), Motion.DUR_MODAL_EXIT)


func _start_discovery() -> void:
	var disc := NetworkManager.get_lan_discovery()
	if disc == null:
		return
	if not disc.rooms_updated.is_connected(_rebuild_rooms_list):
		disc.rooms_updated.connect(_rebuild_rooms_list)
	var err := disc.start_listening()
	if err == OK:
		_scan_label.text = "Searching"
	else:
		_scan_label.text = "Use IP"


func _on_host_pressed() -> void:
	NetworkManager.set_nickname(_nick_input.text)
	var disc := NetworkManager.get_lan_discovery()
	if disc != null:
		disc.stop_listening()

	var max_mode_p := GameRegistryScript.get_mode_max_players(str(NetworkManager.room_config.get("game_id", "bluff")), str(NetworkManager.room_config.get("uno_mode", "uno_classic")))
	var target_players := clampi(int(NetworkManager.room_config.get("target_players", 4)), 2, max_mode_p)
	var err := NetworkManager.host_lan_room(_room_name_input.text, 7777, target_players)
	if err != OK:
		_status_label.text = NetworkManager.last_status_message
		_show_toast(NetworkManager.last_status_message, "danger")
		_start_discovery()
		return
	get_tree().change_scene_to_file("res://hub/scenes/RoomLobby.tscn")


func _on_join_ip_pressed() -> void:
	var check := validate_ip_port(_direct_ip_input.text)
	if not bool(check["ok"]):
		_ip_error_label.text = str(check["error"])
		_ip_error_label.visible = true
		_status_label.text = str(check["error"])
		return
	_ip_error_label.visible = false
	_attempt_join(str(check["ip"]), int(check["port"]))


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
		_show_toast(NetworkManager.last_status_message, "danger")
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
	_show_toast(reason, "danger")
	_start_discovery()


func _show_toast(msg: String, kind: String = "info") -> void:
	if _toast != null:
		_toast.show_toast(msg, kind, 2.1)


func _rebuild_rooms_list(rooms: Array[Dictionary]) -> void:
	for child in _rooms_list.get_children():
		_rooms_list.remove_child(child)
		child.queue_free()

	var tt := ThemeManager.get_table_theme()
	var semi := ThemeManager.get_semibold_font()
	var bold := ThemeManager.get_bold_font()
	if rooms.is_empty():
		var empty_box := VBoxContainer.new()
		empty_box.add_theme_constant_override("separation", 4)
		empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
		var empty_main := _make_label("Searching local Wi-Fi / hotspot...", 13, semi)
		empty_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_main.add_theme_color_override("font_color", tt.get("text_secondary", tt["text_muted"]))
		var empty_sub := _make_label("Connect both devices to the same network or use Join by IP below.", 11, null)
		empty_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_sub.add_theme_color_override("font_color", tt["text_muted"])
		empty_box.add_child(empty_main)
		empty_box.add_child(empty_sub)
		_rooms_list.add_child(empty_box)
		return

	for r in rooms:
		var ip := str(r["ip"])
		var port := int(r["port"])
		var game_meta := GameRegistry.get_game(str(r.get("game_id", "bluff")))
		var game_title := str(game_meta.get("title", "Bluff"))
		var host_name := str(r.get("host_name", "Host"))
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(tt["surface_secondary"], tt["border"], 16, 1, 0))
		var rpad := MarginContainer.new()
		rpad.add_theme_constant_override("margin_left", 12)
		rpad.add_theme_constant_override("margin_right", 10)
		rpad.add_theme_constant_override("margin_top", 8)
		rpad.add_theme_constant_override("margin_bottom", 8)
		row_panel.add_child(rpad)
		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		rpad.add_child(rh)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 2)
		var r_name := _make_label(str(r["room_name"]), 14, semi)
		r_name.add_theme_color_override("font_color", tt["text_primary"])
		r_name.clip_text = true
		var r_meta := _make_label("%s · %d/%d · %s" % [host_name, int(r["players"]), int(r["max_players"]), game_title], 11, null)
		r_meta.add_theme_color_override("font_color", tt["text_secondary"])
		info_vb.add_child(r_name)
		info_vb.add_child(r_meta)
		rh.add_child(info_vb)

		var join_btn := Button.new()
		join_btn.text = "Join"
		join_btn.custom_minimum_size = Vector2(68, 38)
		join_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		join_btn.add_theme_font_size_override("font_size", 13)
		if bold != null:
			join_btn.add_theme_font_override("font", bold)
		ThemeManager.style_button(join_btn, tt["primary_btn"], Color.TRANSPARENT, tt["primary_btn_text"], 999, 0, 6)
		Motion.attach_button_feedback(join_btn, 8)
		join_btn.pressed.connect(func() -> void:
			_attempt_join(ip, port)
		)
		rh.add_child(join_btn)
		_rooms_list.add_child(row_panel)


func _apply_theme(animate: bool = false) -> void:
	var tt := ThemeManager.get_table_theme()
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var primary_btn: Color = tt["primary_btn"]
	var primary_fg: Color = tt["primary_btn_text"]
	var is_light := bool(tt.get("is_light", false))
	var icon_accent: Color = primary_btn if is_light else accent
	var crimson: Color = tt.get("error", Color("#E03E52"))
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var border_std: Color = tt["border"]
	var dis_bg: Color = tt.get("disabled_bg", surface)
	var dis_fg: Color = tt.get("text_disabled", sec_col)

	# Clean edge-to-edge atmospheric gradient — NO oval table border!
	ThemeManager.apply_table_backdrop(_bg_rect, animate, false, Vector2(0.5, 0.2), 0.0, 0.16, false)

	for card in [_profile_card, _host_card, _rooms_card, _join_card]:
		ThemeManager.morph_panel_style(card, surface, border_std, 22, 1, 12, Vector2(0, 4), animate, 0.22)
	ThemeManager.morph_panel_style(_addr_pill, elevated, border_std, 14, 1, 0, Vector2.ZERO, animate, 0.22)
	ThemeManager.morph_panel_style(_qr_panel, surface, border_std, 26, 1, 24, Vector2(0, 10), animate, 0.22)
	if _qr_overlay != null:
		_qr_overlay.color = Motion.get_scrim_color(0.68)

	for lbl in [_title_label, _profile_title, _host_title, _rooms_title, _join_title, _qr_title, _qr_addr_lbl]:
		if lbl != null:
			lbl.add_theme_color_override("font_color", text_col)
	for lbl in [_room_name_lbl, _scan_label, _status_label, _qr_hint_lbl]:
		if lbl != null:
			lbl.add_theme_color_override("font_color", sec_col)
	_local_ip_label.add_theme_color_override("font_color", icon_accent)
	_ip_error_label.add_theme_color_override("font_color", crimson)
	_scan_dot.icon_color = icon_accent

	for btn in [_back_btn, _refresh_btn, _rooms_refresh_btn]:
		ThemeManager.style_button(btn, elevated, border_std, text_col, 999, 1, 4)
	_back_icon.icon_color = text_col
	_refresh_icon.icon_color = sec_col
	_rooms_refresh_icon.icon_color = sec_col

	ThemeManager.style_button(_copy_ip_btn, elevated, border_std, text_col, 999, 1, 0)
	ThemeManager.style_button(_qr_btn, elevated, border_std, text_col, 999, 1, 0)
	_copy_icon.icon_color = icon_accent
	_qr_icon.icon_color = icon_accent
	(_copy_ip_btn.get_meta("_label") as Label).add_theme_color_override("font_color", text_col)
	(_qr_btn.get_meta("_label") as Label).add_theme_color_override("font_color", text_col)

	ThemeManager.style_button(_host_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 10)
	ThemeManager.style_button(_join_ip_btn, tt.get("lan_online_bg", elevated), Color.TRANSPARENT if is_light else border_std, tt.get("lan_online_text", text_col), 999, 0 if is_light else 1, 4)
	ThemeManager.style_button(_qr_close_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 6)
	var dis_sb := ThemeManager.make_stylebox(dis_bg, tt.get("disabled_border", border_std), 999, 1, 0)
	_host_btn.add_theme_stylebox_override("disabled", dis_sb)
	_host_btn.add_theme_color_override("font_disabled_color", dis_fg)
	_join_ip_btn.add_theme_stylebox_override("disabled", dis_sb)
	_join_ip_btn.add_theme_color_override("font_disabled_color", dis_fg)

	for le in [_nick_input, _room_name_input, _direct_ip_input]:
		var le_norm := ThemeManager.make_stylebox(elevated, border_std, 14, 1, 0)
		le_norm.content_margin_left = 14.0
		le_norm.content_margin_right = 14.0
		le_norm.content_margin_top = 8.0
		le_norm.content_margin_bottom = 8.0
		var le_foc := ThemeManager.make_stylebox(elevated, icon_accent, 14, 2, 4)
		le_foc.content_margin_left = 14.0
		le_foc.content_margin_right = 14.0
		le_foc.content_margin_top = 8.0
		le_foc.content_margin_bottom = 8.0
		le.add_theme_stylebox_override("normal", le_norm)
		le.add_theme_stylebox_override("focus", le_foc)
		le.add_theme_color_override("font_color", text_col)
		le.add_theme_color_override("font_placeholder_color", tt["text_muted"])

	if _qr_panel != null:
		var solid_bg := Color(surface.r, surface.g, surface.b, 1.0)
		_qr_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(solid_bg, border_std, 26, 1, 22, Vector2(0, 8)))
		ThemeManager.style_button(_qr_close_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 6)
	if _toast != null:
		_toast.refresh_theme()
