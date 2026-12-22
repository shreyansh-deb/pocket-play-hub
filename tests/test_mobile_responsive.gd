extends SceneTree
## Phase M4 automated multi-viewport responsive audit across 9 target viewports:
## Portrait: 320x640, 360x800, 375x812, 390x844, 412x915, 430x932
## Landscape phone: 960x440
## Tablet portrait & desktop/tablet landscape: 768x1024, 1280x720

const VIEWPORTS: Array[Vector2] = [
	Vector2(320, 640),
	Vector2(360, 800),
	Vector2(375, 812),
	Vector2(390, 844),
	Vector2(412, 915),
	Vector2(430, 932),
	Vector2(960, 440),
	Vector2(768, 1024),
	Vector2(1280, 720),
]

var _passed: int = 0
var _failed: int = 0
var _phase: int = 0
var _vm: Node = null
var _tm: Node = null
var _net: Node = null
var _hub: Control = null
var _table: Control = null
var _lan: Control = null
var _lobby: Control = null
var _frames_wait: int = 0


func _process(_delta: float) -> bool:
	match _phase:
		0:
			_vm = root.get_node_or_null("ViewportManager")
			_tm = root.get_node_or_null("ThemeManager")
			_net = root.get_node_or_null("NetworkManager")
			_assert(_vm != null and _tm != null and _net != null, "Autoloads ready for responsive audit")
			_phase = 1
		1:
			_audit_hub_all_viewports()
			_phase = 2
			_frames_wait = 2
		2:
			_frames_wait -= 1
			if _frames_wait <= 0:
				_audit_bluff_table_all_viewports()
				_phase = 3
		3:
			_audit_lan_and_lobby_all_viewports()
			_finish()
			return true
	return false


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("RESPONSIVE ASSERT FAILED: %s" % msg)
		print("FAIL: ", msg)


func _mount_scene(path: String) -> Control:
	var packed := load(path) as PackedScene
	_assert(packed != null, "Load %s" % path)
	var inst := packed.instantiate() as Control
	_assert(inst != null, "Instantiate %s" % path)
	root.add_child(inst)
	current_scene = inst
	return inst


func _apply_vp(node: Control, vp: Vector2) -> void:
	root.size = Vector2i(int(vp.x), int(vp.y))
	_vm.call("set_test_viewport_override", vp)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _audit_hub_all_viewports() -> void:
	print("-- Auditing HubMain + Appearance across 9 viewports --")
	_hub = _mount_scene("res://hub/scenes/HubMain.tscn")
	var bots_btn := _hub.get("_bots_btn") as Button
	var lan_btn := _hub.get("_lan_btn") as Button
	var online_btn := _hub.get("_online_btn") as Button
	var main_vbox := _hub.get_node_or_null("SafeMargin/MainVBox") as Control
	var done_btn := _hub.get("_modal_close_btn") as Button

	for vp in VIEWPORTS:
		var is_p := vp.y >= vp.x
		var tag := "HubMain %dx%d" % [int(vp.x), int(vp.y)]
		_apply_vp(_hub, vp)
		if main_vbox != null:
			var min_x := main_vbox.get_combined_minimum_size().x
			_assert(min_x <= vp.x + 1.0, "%s: zero horizontal overflow (min_x=%.1f <= %.1f)" % [tag, min_x, vp.x])
		for btn in [bots_btn, lan_btn, online_btn]:
			_assert(btn != null and btn.is_visible_in_tree(), "%s: mode button visible" % tag)
			if is_p and btn != null:
				_assert(btn.custom_minimum_size.y >= 44.0, "%s: portrait button touch target >= 44px (%.0f)" % [tag, btn.custom_minimum_size.y])
		_hub.call("_open_customize")
		var modal := _hub.get("_modal_panel") as Control
		_assert(modal != null and modal.custom_minimum_size.x <= vp.x + 1.0, "%s: Appearance fits width (%.1f <= %.1f)" % [tag, modal.custom_minimum_size.x if modal != null else 0.0, vp.x])
		_assert(done_btn != null and done_btn.custom_minimum_size.y >= 36.0, "%s: Appearance Done button present" % tag)
		_hub.call("_close_customize")
		(_hub.get("_customize_overlay") as CanvasItem).visible = false

	_hub.queue_free()
	_hub = null


func _audit_bluff_table_all_viewports() -> void:
	print("-- Auditing BluffTable (13 & 26 cards) + Declare Rank across 9 viewports --")
	_net.call("configure_offline_bots", 3)
	_net.set("pending_match_config", {"rule_preset": 0, "deck_count": 2, "player_count": 4})
	_table = _mount_scene("res://games/bluff/scenes/BluffTable.tscn")

	var play_btn := _table.get("_play_btn") as Button
	var bluff_btn := _table.get("_call_bluff_btn") as Button
	var pass_btn := _table.get("_pass_btn") as Button
	var hub_btn := _table.get("_hub_btn") as Button
	var p_shell := _table.get("_portrait_shell") as Control
	var p_sheet := _table.get("_p_rank_sheet") as Control
	var r_panel := _table.get("_rank_picker_panel") as Control

	# Confirm zero page-level vertical ScrollContainer wrapping BluffTable
	var outer_scrolls: Array = []
	for ch in _table.get_children():
		if ch is ScrollContainer:
			outer_scrolls.append(ch)
	_assert(outer_scrolls.is_empty(), "BluffTable has zero page-level ScrollContainers")
	_assert((_table.get("_hand_views") as Dictionary).size() == 26, "2-deck 4-player deals 26 cards for large-hand audit")

	for vp in VIEWPORTS:
		var is_p := vp.y >= vp.x
		var tag := "BluffTable %dx%d" % [int(vp.x), int(vp.y)]
		_apply_vp(_table, vp)
		_table.call("_layout_hand_cards", false)

		if is_p:
			var z1 := p_shell.get_node_or_null("Zone1TopNav") as Control
			var z2 := p_shell.get_node_or_null("Zone2Opponents") as Control
			var z3 := p_shell.get_node_or_null("Zone3Arena") as Control
			var z4 := p_shell.get_node_or_null("Zone4Hand") as Control
			var z5 := p_shell.get_node_or_null("Zone5Dock") as Control
			_assert(z1 != null and z2 != null and z3 != null and z4 != null and z5 != null, "%s: all 5 portrait zones present" % tag)
			var min_h := p_shell.get_combined_minimum_size().y
			var min_x := p_shell.get_combined_minimum_size().x
			var avail_w := vp.x - 20.0
			var avail_h := vp.y - 34.0
			_assert(min_x <= vp.x + 1.0, "%s: PortraitShell zero horizontal overflow (%.1f <= %.1f)" % [tag, min_x, vp.x])
			_assert(min_h <= avail_h + 1.0, "%s: PortraitShell vertical zones fit without overlap (min_h=%.1f <= %.1f)" % [tag, min_h, avail_h])
			_assert(play_btn.custom_minimum_size.y >= 44.0 and bluff_btn.custom_minimum_size.y >= 44.0 and pass_btn.custom_minimum_size.y >= 44.0, "%s: mobile dock buttons >= 44px" % tag)
			_assert(hub_btn.custom_minimum_size.x >= 44.0 and hub_btn.custom_minimum_size.y >= 44.0, "%s: Back button >= 44x44" % tag)
			# Verify 13-card & 26-card hand math
			var lay13: Dictionary = _table.call("compute_hand_layout_for_mode", avail_w, 13, true)
			var lay26: Dictionary = _table.call("compute_hand_layout_for_mode", avail_w, 26, true)
			_assert(float(lay13["step"]) >= 25.0, "%s: 13-card hand step >= 25 (%.1f)" % [tag, float(lay13["step"])])
			_assert(bool(lay26["needs_scroll"]) and float(lay26["step"]) >= 32.0, "%s: 26-card hand scrolls cleanly (step=%.1f)" % [tag, float(lay26["step"])])
			if int(vp.x) == 412:
				_table.call("_update_scroll_fades")
				var p_strack := _table.get("_p_scroll_track") as Control
				_assert(p_strack != null and p_strack.visible, "%s: 3px Zone 4 scroll indicator visible on 26-card hand" % tag)
			# Declare Rank bottom sheet fits width
			_assert(p_sheet != null and p_sheet.get_combined_minimum_size().x <= vp.x + 1.0, "%s: Declare Rank bottom sheet fits width (%.1f <= %.1f)" % [tag, p_sheet.get_combined_minimum_size().x if p_sheet != null else 0.0, vp.x])
		else:
			_assert(not bool(_table.get("_is_portrait")), "%s: switches to Landscape mode" % tag)
			_assert(r_panel != null and r_panel.custom_minimum_size.x <= vp.x + 1.0, "%s: Declare Rank modal fits width" % tag)
			var lay26_l: Dictionary = _table.call("compute_hand_layout_for_mode", vp.x - 218.0, 26, false)
			_assert(float(lay26_l["step"]) >= 34.0, "%s: 26-card landscape hand readable step >= 34 (%.1f)" % [tag, float(lay26_l["step"])])

	_table.queue_free()
	_table = null


func _audit_lan_and_lobby_all_viewports() -> void:
	print("-- Auditing LanBrowser & RoomLobby across 9 viewports --")
	_lan = _mount_scene("res://hub/scenes/LanBrowser.tscn")
	var lan_back := _lan.get("_back_btn") as Button
	var lan_host := _lan.get("_host_btn") as Button
	var lan_join := _lan.get("_join_ip_btn") as Button
	for vp in VIEWPORTS:
		_apply_vp(_lan, vp)
		var tag := "LanBrowser %dx%d" % [int(vp.x), int(vp.y)]
		var min_x := _lan.get_combined_minimum_size().x
		_assert(min_x <= vp.x + 1.0, "%s: zero horizontal overflow (%.1f <= %.1f)" % [tag, min_x, vp.x])
		_assert(lan_back != null and lan_back.custom_minimum_size.y >= 44.0, "%s: Back >= 44px" % tag)
		_assert(lan_host != null and lan_host.custom_minimum_size.y >= 44.0, "%s: Host >= 44px" % tag)
		_assert(lan_join != null and lan_join.custom_minimum_size.y >= 44.0, "%s: Join >= 44px" % tag)
	# Also verify QR generation works cleanly on LanBrowser
	_lan.call("_open_qr_modal")
	var qr_tex := (_lan.get("_qr_tex_rect") as TextureRect).texture
	_assert(qr_tex != null and qr_tex.get_width() > 100, "LanBrowser QR modal produces crisp texture")
	_lan.call("_close_qr_modal")
	_lan.queue_free()
	_lan = null

	_lobby = _mount_scene("res://hub/scenes/RoomLobby.tscn")
	var lob_back := _lobby.get("_back_btn") as Button
	var lob_start := _lobby.get("_start_btn") as Button
	for vp in VIEWPORTS:
		_apply_vp(_lobby, vp)
		var tag := "RoomLobby %dx%d" % [int(vp.x), int(vp.y)]
		var min_x := _lobby.get_combined_minimum_size().x
		_assert(min_x <= vp.x + 1.0, "%s: zero horizontal overflow (%.1f <= %.1f)" % [tag, min_x, vp.x])
		_assert(lob_back != null and lob_back.custom_minimum_size.y >= 44.0, "%s: Back >= 44px" % tag)
		_assert(lob_start != null and lob_start.custom_minimum_size.y >= 44.0, "%s: Start >= 44px" % tag)
	_lobby.queue_free()
	_lobby = null


func _finish() -> void:
	_vm.call("clear_test_viewport_override")
	print("[RESPONSIVE AUDIT SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
