extends Control
## Mobile-first Persistent LAN Room Lobby (Portrait stacked + Landscape 2-column).
## Standardized 48px < Back header (returns cleanly to LanBrowser), borderless backdrop,
## prominent Host IP/Copy/QR card, avatar player seat cards, synced Match Settings, and Start/Ready bar.

const BluffConfigScript := preload("res://games/bluff/core/BluffConfig.gd")
const GameRegistryScript := preload("res://hub/autoload/GameRegistry.gd")
const LanDiscoveryScript := preload("res://hub/network/LanDiscovery.gd")
const UiIconScene := preload("res://hub/ui/UiIcon.gd")
const ToastBannerScene := preload("res://hub/ui/ToastBanner.gd")
const QrCodeGeneratorScript := preload("res://hub/ui/QrCodeGenerator.gd")
const ToggleSwitchScene := preload("res://hub/ui/ToggleSwitch.gd")

const BOT_SLOT_NAMES := ["Nova", "Raze", "Koi", "Vex", "Juno", "Zed", "Mira"]

@onready var _bg_rect: ColorRect = $Background
@onready var _safe_margin: MarginContainer = $SafeMargin

var _root_vbox: VBoxContainer = null
var _back_btn: Button = null
var _back_icon: UiIconScene = null
var _room_title_label: Label = null
var _refresh_btn: Button = null
var _refresh_icon: UiIconScene = null

var _body_scroll: ScrollContainer = null
var _columns_box: BoxContainer = null
var _left_col: VBoxContainer = null
var _right_col: VBoxContainer = null

var _addr_card: PanelContainer = null
var _ip_badge_label: Label = null
var _copy_ip_btn: Button = null
var _copy_icon: UiIconScene = null
var _qr_btn: Button = null
var _qr_icon: UiIconScene = null

var _players_panel: PanelContainer = null
var _players_title: Label = null
var _players_list: VBoxContainer = null

var _settings_panel: PanelContainer = null
var _settings_title: Label = null
var _game_label: Label = null
var _game_option: OptionButton = null
var _preset_label: Label = null
var _preset_option: OptionButton = null
var _deck_label: Label = null
var _deck_minus_btn: Button = null
var _deck_value_label: Label = null
var _deck_plus_btn: Button = null
var _target_label: Label = null
var _target_buttons: Dictionary = {}
var _fill_bots_label: Label = null
var _fill_bots_switch: PillToggleSwitch = null
var _settings_hint: Label = null

var _bottom_vbox: VBoxContainer = null
var _status_label: Label = null
var _ready_btn: Button = null
var _start_btn: Button = null
var _toast: ToastBannerScene = null

var _qr_overlay: ColorRect = null
var _qr_panel: PanelContainer = null
var _qr_title: Label = null
var _qr_tex_rect: TextureRect = null
var _qr_addr_lbl: Label = null
var _qr_hint_lbl: Label = null
var _qr_close_btn: Button = null

var _syncing_ui: bool = false
var _is_portrait: bool = false
var _layout_initialized: bool = false
var _last_layout_vp: Vector2 = Vector2(412.0, 915.0)
var _flip_seq: int = 0
var _share_addr: String = "127.0.0.1:7777"


func _ready() -> void:
	ViewportManager.apply_orientation_for_game("bluff")
	_build_ui()
	_build_qr_modal()
	_populate_options()
	_connect_signals()
	_refresh_safe_area()
	get_tree().root.size_changed.connect(_refresh_safe_area)
	ViewportManager.layout_mode_changed.connect(_on_layout_mode_changed)
	_on_layout_mode_changed(ViewportManager.is_portrait, ViewportManager.logical_size)
	_refresh_lobby()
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
	_leave_to_lan_browser()


func _leave_to_lan_browser() -> void:
	NetworkManager.leave_room("res://hub/scenes/LanBrowser.tscn")


func _build_ui() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	_root_vbox = VBoxContainer.new()
	_root_vbox.add_theme_constant_override("separation", 10)
	_safe_margin.add_child(_root_vbox)

	# Standardized 48px Top Nav (< Back | Room Title | Refresh)
	var top_nav := HBoxContainer.new()
	top_nav.custom_minimum_size = Vector2(0, 48)
	top_nav.add_theme_constant_override("separation", 8)
	top_nav.alignment = BoxContainer.ALIGNMENT_CENTER
	_root_vbox.add_child(top_nav)

	_back_btn = _make_icon_nav_btn("back", "Leave room")
	_back_icon = _back_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_back_btn, 8)
	top_nav.add_child(_back_btn)

	_room_title_label = _make_label("Room Lobby", 18, bold)
	_room_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_room_title_label.clip_text = true
	_room_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_nav.add_child(_room_title_label)

	_refresh_btn = _make_icon_nav_btn("refresh", "Refresh lobby")
	_refresh_icon = _refresh_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_refresh_btn, 8)
	top_nav.add_child(_refresh_btn)

	# Keyboard-safe body scroll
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

	# Address / Copy / QR card
	var a_wrap := _make_card()
	_addr_card = a_wrap["panel"]
	var a_row := HBoxContainer.new()
	a_row.add_theme_constant_override("separation", 8)
	(a_wrap["vbox"] as VBoxContainer).add_child(a_row)
	_ip_badge_label = _make_label(_share_addr, 14, bold)
	_ip_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ip_badge_label.clip_text = true
	_ip_badge_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	a_row.add_child(_ip_badge_label)
	_copy_ip_btn = _make_chip_btn("copy", "Copy", 74, 38, semi)
	_copy_icon = _copy_ip_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_copy_ip_btn, 8)
	a_row.add_child(_copy_ip_btn)
	_qr_btn = _make_chip_btn("qr", "QR", 62, 38, semi)
	_qr_icon = _qr_btn.get_meta("_icon") as UiIconScene
	Motion.attach_button_feedback(_qr_btn, 8)
	a_row.add_child(_qr_btn)
	_left_col.add_child(_addr_card)

	# Connected Players Card
	var p_wrap := _make_card()
	_players_panel = p_wrap["panel"]
	var p_vb: VBoxContainer = p_wrap["vbox"]
	_players_title = _make_label("Players", 15, bold)
	p_vb.add_child(_players_title)
	_players_list = VBoxContainer.new()
	_players_list.add_theme_constant_override("separation", 8)
	p_vb.add_child(_players_list)
	_left_col.add_child(_players_panel)

	# Match Settings Card
	var s_wrap := _make_card()
	_settings_panel = s_wrap["panel"]
	var s_vb: VBoxContainer = s_wrap["vbox"]
	_settings_title = _make_label("Match settings", 15, bold)
	s_vb.add_child(_settings_title)

	var sel_row := HBoxContainer.new()
	sel_row.add_theme_constant_override("separation", 10)
	s_vb.add_child(sel_row)

	var g_col := VBoxContainer.new()
	g_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_col.add_theme_constant_override("separation", 4)
	_game_label = _make_label("Game", 12, semi)
	_game_option = OptionButton.new()
	_game_option.custom_minimum_size = Vector2(0, 42)
	_game_option.add_theme_font_size_override("font_size", 14)
	g_col.add_child(_game_label)
	g_col.add_child(_game_option)
	sel_row.add_child(g_col)

	var pr_col := VBoxContainer.new()
	pr_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr_col.add_theme_constant_override("separation", 4)
	_preset_label = _make_label("Rules", 12, semi)
	_preset_option = OptionButton.new()
	_preset_option.custom_minimum_size = Vector2(0, 42)
	_preset_option.add_theme_font_size_override("font_size", 14)
	pr_col.add_child(_preset_label)
	pr_col.add_child(_preset_option)
	sel_row.add_child(pr_col)

	var deck_row := HBoxContainer.new()
	deck_row.add_theme_constant_override("separation", 10)
	s_vb.add_child(deck_row)
	_deck_label = _make_label("Decks", 13, semi)
	_deck_label.custom_minimum_size = Vector2(64, 0)
	_deck_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deck_row.add_child(_deck_label)
	_deck_minus_btn = Button.new()
	_deck_minus_btn.text = "-"
	_deck_minus_btn.custom_minimum_size = Vector2(42, 40)
	_deck_minus_btn.add_theme_font_size_override("font_size", 17)
	Motion.attach_button_feedback(_deck_minus_btn, 8)
	deck_row.add_child(_deck_minus_btn)
	_deck_value_label = _make_label("1 Deck", 14, bold)
	_deck_value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_deck_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deck_row.add_child(_deck_value_label)
	_deck_plus_btn = Button.new()
	_deck_plus_btn.text = "+"
	_deck_plus_btn.custom_minimum_size = Vector2(42, 40)
	_deck_plus_btn.add_theme_font_size_override("font_size", 17)
	Motion.attach_button_feedback(_deck_plus_btn, 8)
	deck_row.add_child(_deck_plus_btn)

	var target_row := HBoxContainer.new()
	target_row.add_theme_constant_override("separation", 4)
	s_vb.add_child(target_row)
	_target_label = _make_label("Players", 13, semi)
	_target_label.custom_minimum_size = Vector2(54, 0)
	_target_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	target_row.add_child(_target_label)
	for cnt in [2, 3, 4, 5, 6, 7, 8]:
		var btn := Button.new()
		btn.text = str(cnt)
		btn.custom_minimum_size = Vector2(0, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 13)
		if semi != null:
			btn.add_theme_font_override("font", semi)
		Motion.attach_button_feedback(btn, 8)
		target_row.add_child(btn)
		_target_buttons[cnt] = btn

	var fill_row := HBoxContainer.new()
	fill_row.custom_minimum_size = Vector2(0, 44)
	fill_row.add_theme_constant_override("separation", 10)
	s_vb.add_child(fill_row)
	_fill_bots_label = _make_label("Fill empty slots with bots", 14, semi)
	_fill_bots_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill_bots_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fill_row.add_child(_fill_bots_label)
	_fill_bots_switch = ToggleSwitchScene.new()
	_fill_bots_switch.set_checked_immediate(true)
	fill_row.add_child(_fill_bots_switch)

	_settings_hint = _make_label("Host edits settings live for everyone.", 12, null)
	_settings_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_vb.add_child(_settings_hint)
	_right_col.add_child(_settings_panel)

	# Bottom thumb-safe action bar pinned safely above safe_bottom
	_bottom_vbox = VBoxContainer.new()
	_bottom_vbox.add_theme_constant_override("separation", 8)
	_root_vbox.add_child(_bottom_vbox)

	_status_label = _make_label("Share your IP with friends or fill empty slots with bots.", 12, semi)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bottom_vbox.add_child(_status_label)

	_ready_btn = Button.new()
	_ready_btn.text = "Ready"
	_ready_btn.custom_minimum_size = Vector2(0, 50)
	_ready_btn.add_theme_font_size_override("font_size", 16)
	if bold != null:
		_ready_btn.add_theme_font_override("font", bold)
	Motion.attach_button_feedback(_ready_btn, 10)
	_bottom_vbox.add_child(_ready_btn)

	_start_btn = Button.new()
	_start_btn.text = "Start match"
	_start_btn.custom_minimum_size = Vector2(0, 50)
	_start_btn.add_theme_font_size_override("font_size", 16)
	if bold != null:
		_start_btn.add_theme_font_override("font", bold)
	Motion.attach_button_feedback(_start_btn, 12)
	_bottom_vbox.add_child(_start_btn)

	_toast = ToastBannerScene.new()
	_toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)
	_toast.set_compact(true)


func _build_qr_modal() -> void:
	var bold := ThemeManager.get_bold_font()
	var semi := ThemeManager.get_semibold_font()

	_qr_overlay = ColorRect.new()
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

	_qr_title = _make_label("Room QR code", 17, bold)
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

	_qr_addr_lbl = _make_label(_share_addr, 15, bold)
	_qr_addr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_qr_addr_lbl)

	_qr_hint_lbl = _make_label("Scan or type into Join by IP on the same Wi-Fi.", 12, semi)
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
	var flip_nodes: Array = [_addr_card, _players_panel, _settings_panel, _bottom_vbox]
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
	var flip_nodes: Array = [_addr_card, _players_panel, _settings_panel, _bottom_vbox]
	Motion.animate_orientation_reflow(flip_nodes, old_rects, Motion.DUR_ORIENTATION_REFLOW, old_vp, new_vp)


func _refresh_safe_area() -> void:
	var side := 12 if _is_portrait else 16
	ViewportManager.apply_safe_margins(_safe_margin, side, 8, side, 14)
	if _toast != null:
		var insets := ViewportManager.get_logical_safe_insets(get_viewport())
		_toast.set_top_position(float(int(insets["top"])) + 58.0)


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
	ThemeManager.theme_changed.connect(func() -> void: _apply_theme(true))
	NetworkManager.lobby_updated.connect(_refresh_lobby)

	_back_btn.pressed.connect(_leave_to_lan_browser)
	_refresh_btn.pressed.connect(func() -> void:
		_refresh_lobby()
		_toast.show_toast("Lobby refreshed", "info", 1.5)
	)
	_copy_ip_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_share_addr)
		_toast.show_toast("Copied %s" % _share_addr, "cyan", 2.0)
	)
	_qr_btn.pressed.connect(_open_qr_modal)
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
		var gid := str(NetworkManager.room_config.get("game_id", "bluff"))
		if gid == "uno":
			var u_mode := str(_preset_option.get_item_metadata(index))
			NetworkManager.update_room_config({"uno_mode": u_mode})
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
	_fill_bots_switch.toggled.connect(func(pressed: bool) -> void:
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


func _open_qr_modal() -> void:
	_qr_addr_lbl.text = _share_addr
	_qr_tex_rect.texture = QrCodeGeneratorScript.make_texture(_share_addr, 8, 3)
	Motion.open_modal(_qr_overlay, _qr_panel, Motion.DUR_MODAL_ENTER)


func _close_qr_modal() -> void:
	if _qr_overlay != null and _qr_overlay.visible:
		Motion.close_modal(_qr_overlay, _qr_panel, Callable(), Motion.DUR_MODAL_EXIT)


func _on_ready_pressed() -> void:
	var local_info: Dictionary = NetworkManager.players.get(NetworkManager.local_player_id, {})
	var next_ready := not bool(local_info.get("ready", false))
	NetworkManager.set_local_ready(next_ready)


func _on_start_pressed() -> void:
	var res := NetworkManager.request_start_match()
	if not res.get("ok", false):
		_status_label.text = str(res.get("error", "Cannot start match"))
		_toast.show_toast(_status_label.text, "danger", 2.2)


func _refresh_lobby() -> void:
	var rc := NetworkManager.room_config
	var is_host := NetworkManager.is_host
	_room_title_label.text = str(rc.get("room_name", "Room Lobby"))
	_share_addr = "%s:%d" % [LanDiscoveryScript.get_primary_local_ipv4(), int(rc.get("port", 7777))]
	_ip_badge_label.text = _share_addr if is_host else ("Host: %s" % NetworkManager.room_code)
	_copy_ip_btn.visible = is_host
	_qr_btn.visible = is_host

	_syncing_ui = true
	var game_id := str(rc.get("game_id", "bluff"))
	var is_uno := (game_id == "uno")
	for i in range(_game_option.item_count):
		if str(_game_option.get_item_metadata(i)) == game_id:
			_game_option.select(i)
			break

	_preset_option.clear()
	if is_uno:
		_preset_label.text = "UNO mode"
		_preset_option.add_item("UNO Classic (108)", 0)
		_preset_option.set_item_metadata(0, "uno_classic")
		_preset_option.add_item("UNO No Mercy (168)", 1)
		_preset_option.set_item_metadata(1, "uno_no_mercy")
		_preset_option.add_item("UNO Flip (112)", 2)
		_preset_option.set_item_metadata(2, "uno_flip")
		_preset_option.add_item("Liar's UNO (112)", 3)
		_preset_option.set_item_metadata(3, "uno_liars")
		var umode := str(rc.get("uno_mode", "uno_classic"))
		_preset_option.select(1 if umode == "uno_no_mercy" else (2 if umode == "uno_flip" else (3 if (umode == "uno_liars" or umode == "liars_uno") else 0)))
	else:
		_preset_label.text = "Rules"
		_preset_option.add_item("Indian Free-Rank", BluffConfigScript.RulePreset.INDIAN_FREE_RANK)
		_preset_option.add_item("Sequential A-to-K", BluffConfigScript.RulePreset.SEQUENTIAL_A_TO_K)
		_preset_option.add_item("Custom", BluffConfigScript.RulePreset.CUSTOM)
		var preset := int(rc.get("rule_preset", 0))
		for i in range(_preset_option.item_count):
			if _preset_option.get_item_id(i) == preset:
				_preset_option.select(i)
				break

	var decks := clampi(int(rc.get("deck_count", 1)), 1, 4)
	_deck_value_label.text = "%d %s" % [decks, "Deck" if decks == 1 else "Decks"]
	_fill_bots_switch.set_checked_immediate(bool(rc.get("fill_with_bots", true)))
	_syncing_ui = false

	_game_option.disabled = not is_host
	_preset_option.disabled = not is_host
	_deck_minus_btn.disabled = (not is_host) or (decks <= 1)
	_deck_plus_btn.disabled = (not is_host) or (decks >= 4)
	_fill_bots_switch.disabled = not is_host
	var max_mode_p := GameRegistryScript.get_mode_max_players(game_id, str(rc.get("uno_mode", "uno_classic")))
	for cnt in _target_buttons.keys():
		var b := _target_buttons[cnt] as Button
		b.visible = int(cnt) <= max_mode_p
		b.disabled = not is_host

	if _deck_minus_btn.get_parent() is Control:
		(_deck_minus_btn.get_parent() as Control).visible = not is_uno

	if is_uno:
		var um := str(rc.get("uno_mode", "uno_classic"))
		var m_title := "UNO No Mercy (168 cards)" if um == "uno_no_mercy" else ("UNO Flip (112 cards)" if um == "uno_flip" else ("Liar's UNO (112 cards)" if (um == "uno_liars" or um == "liars_uno") else "UNO Classic (108 cards)"))
		_settings_hint.text = ("%s — Host edits settings live." % m_title) if is_host else ("%s — Host controls match settings." % m_title)
	else:
		_settings_hint.text = "You are Host — changes sync live to all players." if is_host else "Read-only — Host controls match settings."

	_ready_btn.visible = not is_host
	_start_btn.visible = is_host
	if not is_host:
		var local_info: Dictionary = NetworkManager.players.get(NetworkManager.local_player_id, {})
		var is_ready := bool(local_info.get("ready", false))
		_ready_btn.text = "Unready" if is_ready else "Ready"
		_status_label.text = "Connected (%d humans) — waiting for Host to start." % NetworkManager.players.size()
	else:
		var total_participants := NetworkManager.get_effective_participant_count()
		_start_btn.disabled = total_participants < 2
		_status_label.text = "%d/%d participants ready — tap Start Match when ready." % [
			total_participants,
			int(rc.get("target_players", 4)),
		]

	_rebuild_players_list()
	_apply_theme(false)


func _rebuild_players_list() -> void:
	for child in _players_list.get_children():
		_players_list.remove_child(child)
		child.queue_free()

	var tt := ThemeManager.get_table_theme()
	var pids := NetworkManager.players.keys()
	pids.sort()
	var seat_idx := 0

	for pid_var in pids:
		var pid := int(pid_var)
		var p: Dictionary = NetworkManager.players[pid_var]
		var is_me := (pid == NetworkManager.local_player_id)
		var is_host_p := bool(p.get("is_host", pid == 1))
		var is_ready := bool(p.get("ready", false))
		var name_str := str(p.get("name", "Player %d" % pid))
		if is_me:
			name_str += " (You)"
		var role_tag := "Host" if is_host_p else ("Ready" if is_ready else "Waiting")
		var role_col: Color = tt["primary_btn"] if is_host_p else (tt["success"] if is_ready else tt["text_secondary"])
		var av_col: Color = tt["accent"] if (is_host_p or is_me) else tt["surface_secondary"]
		var av_ink: Color = tt["accent_text"] if (is_host_p or is_me) else tt["text_primary"]
		_add_player_row(name_str, role_tag, role_col, av_col, av_ink, tt)
		seat_idx += 1

	var rc := NetworkManager.room_config
	var max_mode_p := GameRegistryScript.get_mode_max_players(str(rc.get("game_id", "bluff")), str(rc.get("uno_mode", "uno_classic")))
	if bool(rc.get("fill_with_bots", true)):
		var target := clampi(int(rc.get("target_players", 4)), 2, max_mode_p)
		var bot_slots := maxi(0, target - pids.size())
		for b in range(bot_slots):
			_add_player_row(BOT_SLOT_NAMES[b % BOT_SLOT_NAMES.size()], "AI Fill", tt["text_secondary"], tt["surface_secondary"], tt["text_primary"], tt)
			seat_idx += 1


func _add_player_row(name_txt: String, badge_txt: String, badge_col: Color, avatar_col: Color, avatar_ink: Color, tt: Dictionary) -> void:
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var border_col: Color = tt["border"]
	var semi := ThemeManager.get_semibold_font()
	var bold := ThemeManager.get_bold_font()
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 48)
	panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(elevated, border_col, 14, 1, 0))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)

	var av := PanelContainer.new()
	av.custom_minimum_size = Vector2(28, 28)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	av.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(avatar_col, border_col, 999, 1, 0))
	var av_lbl := _make_label(name_txt.substr(0, 1).to_upper() if not name_txt.is_empty() else "P", 12, bold)
	av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_lbl.add_theme_color_override("font_color", avatar_ink)
	av.add_child(av_lbl)
	row.add_child(av)

	var n_lbl := _make_label(name_txt, 14, semi)
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n_lbl.clip_text = true
	n_lbl.add_theme_color_override("font_color", tt["text_primary"])
	row.add_child(n_lbl)

	var b_pill := PanelContainer.new()
	b_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b_pill.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(surface.lerp(badge_col, 0.16), Color.TRANSPARENT, 999, 0, 0))
	var b_pad := MarginContainer.new()
	b_pad.add_theme_constant_override("margin_left", 10)
	b_pad.add_theme_constant_override("margin_right", 10)
	b_pad.add_theme_constant_override("margin_top", 2)
	b_pad.add_theme_constant_override("margin_bottom", 2)
	b_pill.add_child(b_pad)
	var b_lbl := _make_label(badge_txt, 11, semi)
	b_lbl.add_theme_color_override("font_color", tt["text_primary"])
	b_pad.add_child(b_lbl)
	row.add_child(b_pill)
	_players_list.add_child(panel)


func _apply_theme(animate: bool = false) -> void:
	var tt := ThemeManager.get_table_theme()
	var surface: Color = tt["surface_elevated"]
	var elevated: Color = tt["surface_secondary"]
	var accent: Color = tt["accent"]
	var accent_fg: Color = tt["accent_text"]
	var primary_btn: Color = tt["primary_btn"]
	var primary_fg: Color = tt["primary_btn_text"]
	var is_light := bool(tt.get("is_light", false))
	var icon_accent: Color = primary_btn if is_light else accent
	var text_col: Color = tt["text_primary"]
	var sec_col: Color = tt["text_secondary"]
	var border_std: Color = tt["border"]
	var dis_bg: Color = tt.get("disabled_bg", surface)
	var dis_fg: Color = tt.get("text_disabled", sec_col)

	# Clean edge-to-edge atmospheric gradient — NO oval table border!
	ThemeManager.apply_table_backdrop(_bg_rect, animate, false, Vector2(0.5, 0.2), 0.0, 0.16, false)

	for card in [_addr_card, _players_panel, _settings_panel]:
		ThemeManager.morph_panel_style(card, surface, border_std, 22, 1, 12, Vector2(0, 4), animate, 0.22)
	ThemeManager.morph_panel_style(_qr_panel, surface, border_std, 26, 1, 24, Vector2(0, 10), animate, 0.22)
	if _qr_overlay != null:
		_qr_overlay.color = Motion.get_scrim_color(0.68)

	for lbl in [_room_title_label, _players_title, _settings_title, _deck_value_label, _qr_title, _qr_addr_lbl]:
		if lbl != null:
			lbl.add_theme_color_override("font_color", text_col)
	for lbl in [_game_label, _preset_label, _deck_label, _target_label, _settings_hint, _status_label, _qr_hint_lbl]:
		if lbl != null:
			lbl.add_theme_color_override("font_color", sec_col)
	_ip_badge_label.add_theme_color_override("font_color", icon_accent)

	_fill_bots_label.add_theme_color_override("font_color", text_col if NetworkManager.is_host else sec_col)
	var off_track: Color = tt["toggle_off"]
	_fill_bots_switch.apply_theme_colors(accent, off_track, border_std, Color.WHITE, accent_fg, sec_col, tt["bg_main"])

	ThemeManager.style_button(_back_btn, elevated, border_std, text_col, 999, 1, 4)
	ThemeManager.style_button(_refresh_btn, elevated, border_std, text_col, 999, 1, 4)
	_back_icon.icon_color = text_col
	_refresh_icon.icon_color = sec_col

	ThemeManager.style_button(_copy_ip_btn, elevated, border_std, text_col, 999, 1, 0)
	ThemeManager.style_button(_qr_btn, elevated, border_std, text_col, 999, 1, 0)
	_copy_icon.icon_color = icon_accent
	_qr_icon.icon_color = icon_accent
	(_copy_ip_btn.get_meta("_label") as Label).add_theme_color_override("font_color", text_col)
	(_qr_btn.get_meta("_label") as Label).add_theme_color_override("font_color", text_col)

	ThemeManager.style_button(_game_option, elevated, border_std, text_col, 14, 1, 0)
	ThemeManager.style_button(_preset_option, elevated, border_std, text_col, 14, 1, 0)
	ThemeManager.style_button(_deck_minus_btn, elevated, border_std, text_col, 999, 1, 0)
	ThemeManager.style_button(_deck_plus_btn, elevated, border_std, text_col, 999, 1, 0)
	ThemeManager.style_button(_start_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 10)
	ThemeManager.style_button(_qr_close_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 6)
	var dis_sb := ThemeManager.make_stylebox(dis_bg, tt.get("disabled_border", border_std), 999, 1, 0)
	_start_btn.add_theme_stylebox_override("disabled", dis_sb)
	_start_btn.add_theme_color_override("font_disabled_color", dis_fg)

	var local_info: Dictionary = NetworkManager.players.get(NetworkManager.local_player_id, {})
	var is_ready := bool(local_info.get("ready", false))
	ThemeManager.style_button(
		_ready_btn,
		tt["success"] if is_ready else tt.get("lan_online_bg", elevated),
		Color.TRANSPARENT if (is_ready or is_light) else border_std,
		ThemeManager.contrast_ink(tt["success"]) if is_ready else tt.get("lan_online_text", text_col),
		999,
		0 if (is_ready or is_light) else 1,
		6 if is_ready else 0
	)

	var max_mode_p := GameRegistryScript.get_mode_max_players(str(NetworkManager.room_config.get("game_id", "bluff")), str(NetworkManager.room_config.get("uno_mode", "uno_classic")))
	var target_players := clampi(int(NetworkManager.room_config.get("target_players", 4)), 2, max_mode_p)
	for cnt in _target_buttons.keys():
		var btn: Button = _target_buttons[cnt]
		var is_sel: bool = (int(cnt) == target_players)
		var sel_border: Color = primary_btn if is_light else Color.TRANSPARENT
		ThemeManager.style_button(
			btn,
			accent if is_sel else elevated,
			sel_border if is_sel else border_std,
			accent_fg if is_sel else sec_col,
			12,
			2 if (is_sel and is_light) else (0 if is_sel else 1),
			4 if is_sel else 0
		)

	if _qr_panel != null:
		var solid_bg := Color(surface.r, surface.g, surface.b, 1.0)
		_qr_panel.add_theme_stylebox_override("panel", ThemeManager.make_stylebox(solid_bg, border_std, 26, 1, 22, Vector2(0, 8)))
		ThemeManager.style_button(_qr_close_btn, primary_btn, Color.TRANSPARENT, primary_fg, 999, 0, 6)
	if _toast != null:
		_toast.refresh_theme()
