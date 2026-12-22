extends SceneTree
## Headless E2E smoke & UI contract test for HubMain -> Play Solo -> BluffTable launch flow.

const TIMEOUT_SEC := 10.0

var _passed: int = 0
var _failed: int = 0
var _phase: int = 0
var _elapsed: float = 0.0
var _wait_frames: int = 0
var _hub: Control = null


func _process(delta: float) -> bool:
	_elapsed += delta
	if _elapsed > TIMEOUT_SEC:
		_assert(false, "Hub launch test timed out at phase %d" % _phase)
		_finish_and_quit()
		return true

	match _phase:
		0:
			_run_theme_and_autoload_checks()
			_mount_hub()
			_phase = 1
			_wait_frames = 2
		1:
			_wait_frames -= 1
			if _wait_frames <= 0:
				_trigger_play_solo()
				_phase = 2
				_wait_frames = 4
		2:
			_wait_frames -= 1
			if _wait_frames <= 0:
				if _verify_bluff_table_active():
					_phase = 3
					_wait_frames = 2
				elif _elapsed > 3.0:
					_assert(false, "BluffTable did not become current_scene after Play Solo")
					_finish_and_quit()
					return true
		3:
			_verify_lan_browser_loads()
			_finish_and_quit()
			return true

	return false


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("ASSERT FAILED: %s" % msg)
		print("FAIL: ", msg)


func _run_theme_and_autoload_checks() -> void:
	print("-- Phase 0: Autoloads & Theme Contrast Checks --")
	var tm := root.get_node_or_null("ThemeManager")
	var motion := root.get_node_or_null("Motion")
	var reg := root.get_node_or_null("GameRegistry")
	var net := root.get_node_or_null("NetworkManager")
	_assert(tm != null, "ThemeManager autoload present")
	_assert(motion != null, "Motion autoload present")
	_assert(reg != null, "GameRegistry autoload present")
	_assert(net != null, "NetworkManager autoload present")
	if tm == null:
		return

	if motion != null:
		_assert(not bool(motion.get("reduced_motion")), "Motion.reduced_motion defaults to false")
		_assert(bool(motion.get("haptics_enabled")), "Motion.haptics_enabled defaults to true")
		motion.call("haptic", 12, 0.35) # must safely no-op in headless
		var prev_hap := bool(motion.get("haptics_enabled"))
		motion.call("set_haptics_enabled", not prev_hap)
		_assert(bool(motion.get("haptics_enabled")) == (not prev_hap), "Motion.haptics_enabled toggles cleanly")
		motion.call("set_haptics_enabled", prev_hap)
		_assert(is_equal_approx(float(motion.get("DUR_BUTTON_HOVER")), 0.12), "Motion button hover timing 0.12s")
		_assert(is_equal_approx(float(motion.get("DUR_CARD_SELECT")), 0.18), "Motion card select timing 0.18s")
		_assert(is_equal_approx(float(motion.get("DUR_MODAL_ENTER")), 0.25), "Motion modal enter timing 0.25s")
		_assert(is_equal_approx(float(motion.get("DUR_CUSTOM_EXPAND")), 0.22), "Motion custom expand timing 0.22s")

	var themes: Array = tm.call("get_table_themes")
	_assert(themes.size() == 5, "5 table themes registered")
	var oled_found := false
	for tt in themes:
		var accent: Color = tt["accent"]
		var on_accent: Color = tt["text_on_accent"]
		var lum_diff := absf(accent.get_luminance() - on_accent.get_luminance())
		_assert(lum_diff >= 0.28, "Theme '%s' maintains strong accent/ink contrast (diff=%.2f)" % [tt["name"], lum_diff])
		_assert(tt.has("rail_color") and tt.has("trim_color"), "Theme '%s' includes rail & trim tabletop colors" % tt["name"])
		if str(tt["id"]) == "oled_obsidian":
			oled_found = true
			_assert(tt["bg_primary"].is_equal_approx(Color("#090B12")), "OLED main background == #090B12")
			_assert(tt["bg_surface"].is_equal_approx(Color("#141827")), "OLED surface == #141827")
			_assert(tt["bg_elevated"].is_equal_approx(Color("#1A2031")), "OLED elevated == #1A2031")
			_assert(tt["bg_hover"].is_equal_approx(Color("#20263A")), "OLED hover == #20263A")
			_assert(tt["accent"].is_equal_approx(Color("#747BFF")), "OLED violet accent == #747BFF")
			_assert(tt["cyan"].is_equal_approx(Color("#17C8E8")), "OLED cyan == #17C8E8")
			_assert(tt["coral"].is_equal_approx(Color("#FF3867")), "OLED crimson == #FF3867")
			_assert(tt["success"].is_equal_approx(Color("#37D99A")), "OLED success green == #37D99A")
			_assert(tt["text_primary"].is_equal_approx(Color("#E8ECF5")), "OLED text primary == #E8ECF5")
	_assert(oled_found, "OLED Obsidian theme present")

	_assert(not is_quit_on_go_back(), "Global Android Back auto-quit disabled (is_quit_on_go_back == false)")
	_assert(not is_auto_accept_quit(), "Global auto_accept_quit disabled")
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) == 412, "Portrait-first viewport_width == 412")
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) == 915, "Portrait-first viewport_height == 915")
	_assert(int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) == DisplayServer.SCREEN_SENSOR, "Android orientation == SCREEN_SENSOR (%d)" % DisplayServer.SCREEN_SENSOR)
	_assert(ResourceLoader.exists("res://games/bluff/shaders/card_flip.gdshader"), "card_flip.gdshader exists")
	_assert(ResourceLoader.exists("res://hub/ui/ToastBanner.gd"), "ToastBanner.gd exists")

	var vm := root.get_node_or_null("ViewportManager")
	_assert(vm != null, "ViewportManager autoload present")
	if vm != null:
		var insets: Dictionary = vm.call("get_logical_safe_insets", root)
		_assert(int(insets["top"]) >= 12 and int(insets["bottom"]) >= 16 and int(insets["left"]) >= 10 and int(insets["right"]) >= 10, "Safe insets satisfy mobile minimums (%s)" % str(insets))
	_assert(int(reg.call("get_preferred_orientation", "bluff")) == DisplayServer.SCREEN_SENSOR, "Bluff prefers SCREEN_SENSOR")
	_assert(int(reg.call("get_preferred_orientation", "drift_rush")) == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "Future Drift Rush prefers SCREEN_SENSOR_LANDSCAPE")
	_assert(int(reg.call("get_preferred_orientation", "arena_fps")) == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "Future Arena FPS prefers SCREEN_SENSOR_LANDSCAPE")

	# Phase M1: Classic Felt & Warm Light contrast token audit
	for tt_var in themes:
		var td: Dictionary = tt_var
		var tid := str(td["id"])
		if tid == "classic_felt":
			_assert((td["text_secondary"] as Color).is_equal_approx(Color("#BDD9CC")), "Classic Felt text_secondary == #BDD9CC")
			_assert((td["disabled_bg"] as Color).is_equal_approx(Color("#132B21")), "Classic Felt disabled_bg == #132B21")
			_assert((td["text_disabled"] as Color).is_equal_approx(Color("#82A896")), "Classic Felt text_disabled == #82A896")
			_assert((td["disabled_border"] as Color).a >= 0.25, "Classic Felt disabled_border alpha >= 0.25")
		elif tid == "warm_light":
			_assert((td["pass_bg_light"] as Color).is_equal_approx(Color("#E4E7F2")), "Warm Light pass_bg_light == #E4E7F2")
			_assert((td["pass_border_light"] as Color).is_equal_approx(Color("#B4BCD4")), "Warm Light pass_border_light == #B4BCD4")
			_assert((td["text_primary"] as Color).is_equal_approx(Color("#15182E")), "Warm Light text_primary == #15182E")
			_assert(not (td["pass_bg_light"] as Color).is_equal_approx(td["disabled_bg"]), "Warm Light enabled PASS differs from disabled_bg")
		_assert(td.has("disabled_bg") and td.has("disabled_border"), "Theme '%s' defines disabled_bg & disabled_border" % str(td["name"]))

	var bluff_meta: Dictionary = reg.call("get_game", "bluff")
	_assert(str(bluff_meta.get("entry_scene", "")) == "res://games/bluff/scenes/BluffTable.tscn", "Bluff entry_scene valid")
	_assert(not bool(tm.get("fps_overlay_enabled")), "FPS overlay defaults to false")

	var card_themes: Array = tm.call("get_card_themes")
	for ct in card_themes:
		if str(ct["id"]) == "obsidian_matte":
			var face: Color = ct["card_bg"]
			var blk: Color = ct["suit_black"]
			var red: Color = ct["suit_red"]
			_assert(absf(blk.get_luminance() - face.get_luminance()) >= 0.55, "Obsidian card Spades/Clubs bright on dark face")
			_assert(absf(red.get_luminance() - face.get_luminance()) >= 0.18, "Obsidian card Hearts/Diamonds vivid on dark face")
	_assert(CardView.DEFAULT_CARD_SIZE == Vector2(68.0, 96.0), "Hand CardView sized 68x96 unclipped")
	_assert(CardView.COMPACT_CARD_SIZE == Vector2(66.0, 92.0), "Reveal CardView sized 66x92 unclipped")


func _mount_hub() -> void:
	print("-- Phase 1: Instantiate HubMain & verify layout structure --")
	var packed := load("res://hub/scenes/HubMain.tscn") as PackedScene
	_assert(packed != null, "HubMain.tscn loads cleanly")
	_hub = packed.instantiate() as Control
	_assert(_hub != null, "HubMain instantiates cleanly")
	root.add_child(_hub)
	current_scene = _hub


func _trigger_play_solo() -> void:
	_assert(_hub != null and is_instance_valid(_hub), "HubMain still valid before tapping Play Solo")
	if _hub == null:
		return
	var hero_card := _hub.get_node_or_null("SafeMargin/MainVBox/ContentHBox/HeroCard") as Control
	var setup_card := _hub.get_node_or_null("SafeMargin/MainVBox/ContentHBox/SetupCard") as Control
	var hero_cards: Array = _hub.get("_hero_cards")
	var lan_btn := _hub.get("_lan_btn") as Button
	var online_btn := _hub.get("_online_btn") as Button
	var bots_btn := _hub.get("_bots_btn") as Button
	_assert(hero_card != null and setup_card != null, "2-panel HeroCard & SetupCard exist")
	var vm_hub := root.get_node_or_null("ViewportManager")
	var is_port_hub := bool(vm_hub.get("is_portrait")) if vm_hub != null else false
	if hero_card != null and setup_card != null and not is_port_hub:
		_assert(absf(hero_card.size.y - setup_card.size.y) <= 1.0, "Left and right panels share aligned height (%.1f vs %.1f)" % [hero_card.size.y, setup_card.size.y])
	_assert(hero_cards.size() == 3, "Hero Banner renders 3 procedural fan CardViews")
	if hero_cards.size() == 3:
		var exp_fan := Vector2(76.0, 106.0) if is_port_hub else Vector2(84.0, 118.0)
		_assert((hero_cards[0] as CardView).card_size == exp_fan, "Hero centerpiece fan scaled to %s" % str(exp_fan))
	var deck_btns: Dictionary = _hub.get("_deck_buttons")
	var rule_btns: Dictionary = _hub.get("_rule_buttons")
	var player_btns: Dictionary = _hub.get("_player_buttons")
	if not deck_btns.is_empty() and not rule_btns.is_empty() and not player_btns.is_empty():
		var rb := rule_btns[0] as Button
		var db := deck_btns[1] as Button
		var pb_hub := player_btns[4] as Button
		var ri: Variant = rb.get_meta("_opt_ind")
		var di: Variant = db.get_meta("_opt_ind")
		var pi: Variant = pb_hub.get_meta("_opt_ind")
		_assert(ri != null and di != null and pi != null and str(ri.get("kind")) == "check" and str(di.get("kind")) == "check" and str(pi.get("kind")) == "check", "Rules/Decks/Players share unified check indicator styling")
	_assert(hero_card != null and hero_card.find_children("*", "ScrollContainer", true, false).is_empty(), "HeroCard contains zero ScrollContainers")
	_assert(setup_card != null and setup_card.find_children("*", "ScrollContainer", true, false).is_empty(), "SetupCard contains zero ScrollContainers")
	_assert(lan_btn != null and online_btn != null and bots_btn != null, "All 3 game mode action buttons exist")
	if lan_btn != null and online_btn != null and bots_btn != null:
		var exp_bots_h := 50 if is_port_hub else 46
		_assert(int(lan_btn.custom_minimum_size.y) == 46 and int(online_btn.custom_minimum_size.y) == 46 and int(bots_btn.custom_minimum_size.y) == exp_bots_h, "Mode action button heights match M3 spec (LAN=46, Online=46, Solo=%d)" % exp_bots_h)

	# Phase M3: HubMain dual-orientation bounds & game switcher visibility checks (412x915 and 960x440)
	if vm_hub != null:
		var saved_hub_sz := root.size
		var switcher := _hub.get("_game_switcher_hbox") as Control
		for vp_var_h in [Vector2(412, 915), Vector2(960, 440)]:
			var vp_h: Vector2 = vp_var_h
			root.size = Vector2i(int(vp_h.x), int(vp_h.y))
			vm_hub.call("set_test_viewport_override", vp_h)
			_hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_hub.size = vp_h
			_assert(switcher != null and switcher.is_visible_in_tree(), "Hub %dx%d: game switcher strip visible" % [int(vp_h.x), int(vp_h.y)])
			var main_v := _hub.get_node_or_null("SafeMargin/MainVBox") as Control
			if main_v != null:
				_assert(main_v.get_combined_minimum_size().x <= vp_h.x + 1.0, "Hub %dx%d: min width %.1f <= %.1f (zero clip)" % [int(vp_h.x), int(vp_h.y), main_v.get_combined_minimum_size().x, vp_h.x])
			if lan_btn != null and online_btn != null and bots_btn != null:
				_assert(lan_btn.is_visible_in_tree() and online_btn.is_visible_in_tree() and bots_btn.is_visible_in_tree(), "Hub %dx%d: all 3 mode buttons visible" % [int(vp_h.x), int(vp_h.y)])
		root.size = saved_hub_sz
		vm_hub.call("clear_test_viewport_override")

	# Phase M3: Appearance Card Style rows have STRICT identical height before and after selection
	var tm_hub := root.get_node_or_null("ThemeManager")
	var card_prev_btns: Dictionary = _hub.get("_card_preview_buttons")
	_assert(card_prev_btns.size() == 3, "Appearance sheet builds 3 Card Style rows")
	if tm_hub != null and card_prev_btns.size() == 3:
		var saved_cid := str(tm_hub.get("current_card_theme_id"))
		var heights_before: Dictionary = {}
		for cid_k in card_prev_btns.keys():
			heights_before[cid_k] = (card_prev_btns[cid_k]["button"] as Button).custom_minimum_size.y
		for target_cid in ["classic_ivory", "obsidian_matte", "high_contrast_neo"]:
			tm_hub.call("set_card_theme", target_cid)
			_hub.call("_refresh_customize_highlights")
			for cid_k in card_prev_btns.keys():
				var cur_h := (card_prev_btns[cid_k]["button"] as Button).custom_minimum_size.y
				_assert(is_equal_approx(cur_h, float(heights_before[cid_k])), "Card Style '%s' height unchanged when '%s' selected (%.1f vs %.1f)" % [str(cid_k), target_cid, cur_h, float(heights_before[cid_k])])
		tm_hub.call("set_card_theme", saved_cid)
		_hub.call("_refresh_customize_highlights")

	# Phase M3: HubMain single Back shows exit toast without quitting
	_hub.call("_handle_back_action")
	var hub_toast_back := _hub.get_node_or_null("FloatingToastPill")
	_assert(hub_toast_back != null and hub_toast_back.visible, "Single Back on HubMain shows toast instead of quitting")
	if hub_toast_back != null:
		hub_toast_back.call("hide_immediate")
	_hub.set("_back_exit_deadline_ms", 0)

	# Pass 4: Appearance modal 5 miniature theme previews + checkmark badges + reduced_motion toggle
	var swatches: Dictionary = _hub.get("_swatch_buttons")
	_assert(swatches.size() == 5, "Appearance modal builds 5 miniature theme previews (got %d)" % swatches.size())
	for sw_id in swatches.keys():
		var sw_item: Dictionary = swatches[sw_id]
		_assert(sw_item.has("check_badge") and sw_item["check_badge"] != null, "Theme preview '%s' has checkmark badge" % str(sw_id))
	var motion_ref := root.get_node_or_null("Motion")
	if motion_ref != null:
		var rm_before := bool(motion_ref.get("reduced_motion"))
		_hub.call("_on_toggle_reduced_motion")
		_assert(bool(motion_ref.get("reduced_motion")) == (not rm_before), "Reduced motion toggle flips Motion.reduced_motion")
		motion_ref.call("set_reduced_motion", rm_before)
	var hub_toast := _hub.get_node_or_null("FloatingToastPill")
	_assert(hub_toast != null and hub_toast.has_method("show_toast"), "HubMain uses unified ToastBanner")
	if hub_toast != null:
		hub_toast.call("show_toast", "Test notification", "cyan", 1.0)
		_assert(hub_toast.visible, "Hub ToastBanner becomes visible on show_toast")
		hub_toast.call("hide_immediate")
		_assert(not hub_toast.visible, "Hub ToastBanner hides cleanly via hide_immediate")

	if bots_btn != null:
		print("-- Phase 2: Simulate tapping Play Solo --")
		bots_btn.pressed.emit()


func _verify_bluff_table_active() -> bool:
	if current_scene == null or current_scene == _hub:
		return false
	var table := current_scene
	_assert(table.scene_file_path == "res://games/bluff/scenes/BluffTable.tscn", "Transitioned to BluffTable.tscn")
	var ctrl: Node = table.get("_controller")
	_assert(ctrl != null, "BluffMatchController initialized")
	if ctrl == null:
		return true

	var pub: Dictionary = ctrl.call("get_public_state")
	var hand: Array = ctrl.call("get_human_hand")
	var opp_badges: Dictionary = table.get("_opponent_badges")
	var hand_views: Dictionary = table.get("_hand_views")

	_assert(not pub.is_empty(), "Public match state populated")
	_assert(hand.size() == 13, "Default 4-player 1-deck deals 13 cards to human (got %d)" % hand.size())
	_assert(hand_views.size() == 13, "13 CardViews rendered in hand tray")
	_assert(opp_badges.size() == 3, "3 opponent seat badges rendered")
	_assert(bool(ctrl.call("is_human_turn")), "Match reaches active human turn on start")
	var cb := table.get("_call_bluff_btn") as Button
	var pb := table.get("_play_btn") as Button
	var psb := table.get("_pass_btn") as Button
	var is_port_tbl := bool(table.get("_is_portrait"))
	if is_port_tbl:
		_assert(cb != null and int(cb.custom_minimum_size.y) == 50, "Portrait CallBluffButton 50px tall")
		_assert(pb != null and int(pb.custom_minimum_size.y) == 50, "Portrait PlayButton 50px tall")
		_assert(psb != null and int(psb.custom_minimum_size.y) == 44, "Portrait PassButton 44px tall")
	else:
		_assert(cb != null and int(cb.custom_minimum_size.y) == 38, "Landscape CallBluffButton 38px tall")
		_assert(pb != null and int(pb.custom_minimum_size.y) == 46, "Landscape PlayButton 46px tall")
		_assert(psb != null and int(psb.custom_minimum_size.y) == 34, "Landscape PassButton 34px tall")
	var rank_anchor := table.get_node_or_null("RankPickerAnchor") as ColorRect
	_assert(rank_anchor != null and rank_anchor.color.a >= 0.60, "RankPickerAnchor uses >=0.60 dimmed scrim")
	var pile_nodes: Array = table.get("_pile_card_nodes")
	_assert(pile_nodes.is_empty(), "Discard pile has 0 card backs on Free Lead start")
	var ev_lbl := table.get_node_or_null("SafeMargin/StageRoot/CenterFocalVBox/EventLabel") as Label
	_assert(ev_lbl != null and ev_lbl.text.begins_with("Your turn"), "Phase status shows crisp 'Your turn' line (got: %s)" % (ev_lbl.text if ev_lbl != null else ""))
	_assert(pb != null and pb.text == "PLAY", "Initial Free Lead PlayButton text is plain 'PLAY' (got: %s)" % (pb.text if pb != null else ""))
	if cb != null:
		_assert(cb.disabled, "CallBluffButton disabled at Free Lead start")
		var cb_dis_sb := cb.get_theme_stylebox("disabled") as StyleBoxFlat
		var tm_ref := root.get_node_or_null("ThemeManager")
		var tt_cur: Dictionary = tm_ref.call("get_table_theme") if tm_ref != null else {}
		var expected_dis: Color = tt_cur.get("disabled_bg", Color("#141827"))
		_assert(cb_dis_sb != null and cb_dis_sb.bg_color.is_equal_approx(expected_dis), "Disabled CallBluffButton uses theme disabled_bg (got %s vs %s)" % [str(cb_dis_sb.bg_color if cb_dis_sb != null else Color.BLACK), str(expected_dis)])

	# Phase M1: Scroll-safe CardView drag vs tap cancellation check
	if not hand_views.is_empty():
		var test_cv: CardView = hand_views[hand_views.keys()[0]]
		var fired := {"count": 0}
		var cb_tap := func(_iid: int) -> void: fired["count"] = int(fired["count"]) + 1
		test_cv.card_pressed.connect(cb_tap)
		var down_ev := InputEventMouseButton.new()
		down_ev.button_index = MOUSE_BUTTON_LEFT
		down_ev.pressed = true
		down_ev.global_position = Vector2(10, 10)
		var drag_ev := InputEventMouseMotion.new()
		drag_ev.global_position = Vector2(26, 10) # 16px >= 12px threshold
		var up_drag := InputEventMouseButton.new()
		up_drag.button_index = MOUSE_BUTTON_LEFT
		up_drag.pressed = false
		up_drag.global_position = Vector2(26, 10)
		test_cv.call("_on_body_gui_input", down_ev)
		test_cv.call("_on_body_gui_input", drag_ev)
		test_cv.call("_on_body_gui_input", up_drag)
		_assert(int(fired["count"]) == 0, "CardView drag >= 14px cancels card_pressed tap")

		var up_tap := InputEventMouseButton.new()
		up_tap.button_index = MOUSE_BUTTON_LEFT
		up_tap.pressed = false
		up_tap.global_position = Vector2(14, 10) # 4px < 12px
		test_cv.call("_on_body_gui_input", down_ev)
		test_cv.call("_on_body_gui_input", up_tap)
		_assert(int(fired["count"]) == 1, "CardView crisp tap < 12px emits card_pressed")
		test_cv.card_pressed.disconnect(cb_tap)
		table.call("_clear_selection")
		table.call("_refresh_action_buttons", pub)

	# Pass 3: Hand layout math (centering + scroll threshold)
	var hand_hbox: Variant = table.get("_hand_hbox")
	_assert(hand_hbox != null and not (hand_hbox is HBoxContainer), "HandHBox converted to plain Control for smooth reflow")
	var lay13: Dictionary = table.call("compute_hand_layout", 742.0, 13)
	var lay9: Dictionary = table.call("compute_hand_layout", 742.0, 9)
	var lay26: Dictionary = table.call("compute_hand_layout", 742.0, 26)
	_assert(not bool(lay13["needs_scroll"]) and float(lay13["step"]) >= 50.0, "13-card hand fits without scroll (step=%.1f)" % float(lay13["step"]))
	_assert(not bool(lay9["needs_scroll"]) and float(lay9["start_x"]) > 100.0, "9-card hand is centered horizontally (start_x=%.1f)" % float(lay9["start_x"]))
	_assert(bool(lay26["needs_scroll"]) and float(lay26["step"]) >= 34.0, "26-card hand enables scroll at readable >=34px step (step=%.1f)" % float(lay26["step"]))

	# Phase M1 & M3: 4-tier Portrait hand geometry + exact centering (abs(left_gap - right_gap) <= 2.0px)
	for vp_var in [Vector2(360, 800), Vector2(390, 844), Vector2(412, 915), Vector2(430, 932)]:
		var vp_sz: Vector2 = vp_var
		var tw_p: float = vp_sz.x - 20.0
		var t5: Dictionary = table.call("compute_hand_layout_for_mode", tw_p, 5, true)
		var t13: Dictionary = table.call("compute_hand_layout_for_mode", tw_p, 13, true)
		var t18: Dictionary = table.call("compute_hand_layout_for_mode", tw_p, 18, true)
		var t26: Dictionary = table.call("compute_hand_layout_for_mode", tw_p, 26, true)
		var span13 := float((t13["card_size"] as Vector2).x) + float(t13["step"]) * 12.0
		var left_gap13 := float(t13["start_x"])
		var right_gap13 := tw_p - (left_gap13 + span13)
		if vp_sz.x >= 412.0:
			_assert(not bool(t13["needs_scroll"]), "%dx%d: 13-card hand fits with zero scroll" % [int(vp_sz.x), int(vp_sz.y)])
			_assert(absf(left_gap13 - right_gap13) <= 2.0, "%dx%d: 13-card hand centered (L=%.1f R=%.1f)" % [int(vp_sz.x), int(vp_sz.y), left_gap13, right_gap13])
		else:
			_assert(bool(t13["needs_scroll"]) and float(t13["step"]) >= 25.0, "%dx%d: narrow 13-card hand scrolls cleanly at step>=25 (step=%.1f)" % [int(vp_sz.x), int(vp_sz.y), float(t13["step"])])
		_assert((t5["card_size"] as Vector2) == Vector2(74, 106), "%dx%d: 1-7 tier uses 74x106" % [int(vp_sz.x), int(vp_sz.y)])
		_assert((t13["card_size"] as Vector2) == Vector2(66, 96) and float(t13["step"]) >= 25.0, "%dx%d: 8-13 tier uses 66x96 step>=25" % [int(vp_sz.x), int(vp_sz.y)])
		_assert((t18["card_size"] as Vector2) == Vector2(66, 94) and float(t18["step"]) >= 28.0 and bool(t18["needs_scroll"]), "%dx%d: 14-20 tier scrolls step>=28" % [int(vp_sz.x), int(vp_sz.y)])
		_assert((t26["card_size"] as Vector2) == Vector2(66, 94) and float(t26["step"]) >= 32.0 and float(t26["pad_x"]) >= 14.0 and bool(t26["needs_scroll"]), "%dx%d: 21-30+ tier scrolls step>=32 pad>=14" % [int(vp_sz.x), int(vp_sz.y)])

	# Pass 3: Visible multi-card pile layering (widened angles & 4px shadow)
	table.call("_sync_center_pile_stack", 4)
	var stacked4: Array = table.get("_pile_card_nodes")
	_assert(stacked4.size() == 4, "Discard pile renders 4 nodes for Pile: 4 (got %d)" % stacked4.size())
	if stacked4.size() >= 4:
		var p0 := (stacked4[0] as Control).position
		var p1 := (stacked4[1] as Control).position
		var dist := p0.distance_to(p1)
		_assert(dist >= 12.0, "Pile: 4 layers are visibly offset (dist=%.1fpx)" % dist)
		_assert((stacked4[0] as CardView).shadow_size_override == 4, "Pile cards use lightweight 4px shadow")
		var min_adj_ang := 999.0
		for ai in range(stacked4.size() - 1):
			var da := absf((stacked4[ai] as Control).rotation_degrees - (stacked4[ai + 1] as Control).rotation_degrees)
			min_adj_ang = minf(min_adj_ang, da)
		_assert(min_adj_ang >= 15.0, "Pile: 4 adjacent cards avoid similar angles (min_diff=%.1f°)" % min_adj_ang)
	table.call("_sync_center_pile_stack", 12)
	var stacked: Array = table.get("_pile_card_nodes")
	_assert(stacked.size() == 8, "Discard pile caps stacked visual card backs at 8 (got %d)" % stacked.size())
	table.call("_sync_center_pile_stack", 0)

	# Phase M2: Explicit selection guidance replaces cryptic disabled 'SELECT 3' label
	var eng: RefCounted = ctrl.get("engine")
	if eng != null:
		var saved_decl := int(eng.get("current_declared_rank"))
		eng.set("current_declared_rank", 0)
		table.call("_refresh_action_buttons", ctrl.call("get_public_state"))
		_assert(str(table.get("_guidance_last_text")).contains("start the round"), "Free Lead guidance explains starting the round (got: %s)" % str(table.get("_guidance_last_text")))
		eng.set("current_declared_rank", 3)
		var follow_pub: Dictionary = ctrl.call("get_public_state")
		table.call("_refresh_action_buttons", follow_pub)
		_assert(pb != null and pb.text == "PLAY", "Follow 0-selected PlayButton stays plain 'PLAY' (got: %s)" % (pb.text if pb != null else ""))
		_assert(str(table.get("_guidance_last_text")).contains("Rank 3"), "Follow guidance names Rank 3 (got: %s)" % str(table.get("_guidance_last_text")))
		eng.set("current_declared_rank", saved_decl)
		table.call("_refresh_action_buttons", pub)

	# Phase M2: Selection valid guidance + max-card cap + 3-mode Sort preserving selection & engine hand order
	if hand.size() >= 5 and eng != null:
		var eng_hand_before: Array = ctrl.call("get_human_hand").duplicate(true)
		var iid0 := int(hand[0]["instance_id"])
		var iid1 := int(hand[1]["instance_id"])
		table.call("_on_card_tapped", iid0)
		table.call("_on_card_tapped", iid1)
		_assert(str(table.get("_guidance_last_text")).contains("2 selected") and str(table.get("_guidance_last_text")).contains("Ready"), "2 selected guidance shows ready state (got: %s)" % str(table.get("_guidance_last_text")))
		var sort_btn := table.get("_sort_btn") as Button
		table.call("_on_toggle_sort") # Suit
		_assert(sort_btn != null and sort_btn.text == "Sort: Suit", "Sort cycles Rank -> Suit (got: %s)" % (sort_btn.text if sort_btn != null else ""))
		_assert((table.get("_selected_ids") as Array).has(iid0) and (table.get("_selected_ids") as Array).has(iid1), "Sort: Suit preserves selected card IDs")
		table.call("_on_toggle_sort") # Deal
		_assert(sort_btn != null and sort_btn.text == "Sort: Deal", "Sort cycles Suit -> Deal (got: %s)" % (sort_btn.text if sort_btn != null else ""))
		_assert((table.get("_selected_ids") as Array).has(iid0) and (table.get("_selected_ids") as Array).has(iid1), "Sort: Deal preserves selected card IDs")
		table.call("_on_toggle_sort") # back to Rank
		_assert(sort_btn != null and sort_btn.text == "Sort: Rank", "Sort cycles Deal -> Rank")
		var eng_hand_after: Array = ctrl.call("get_human_hand")
		var engine_unchanged := eng_hand_before.size() == eng_hand_after.size()
		for ei in range(mini(eng_hand_before.size(), eng_hand_after.size())):
			if int(eng_hand_before[ei]["instance_id"]) != int(eng_hand_after[ei]["instance_id"]):
				engine_unchanged = false
				break
		_assert(engine_unchanged, "Presentation sorting never mutates BluffEngine hand order")
		# Trigger max-cards hint (4 max -> tap 3rd, 4th, then 5th)
		table.call("_on_card_tapped", int(hand[2]["instance_id"]))
		table.call("_on_card_tapped", int(hand[3]["instance_id"]))
		table.call("_on_card_tapped", int(hand[4]["instance_id"]))
		_assert(str(table.get("_guidance_last_text")).contains("Max 4"), "Exceeding max cards shows 'Max 4' guidance (got: %s)" % str(table.get("_guidance_last_text")))
		table.set("_guidance_override_text", "")
		table.call("_clear_selection")
		table.call("_refresh_action_buttons", pub)

	# Phase M2: Long-press preview opens without toggling selection, clamps in viewport, dismisses cleanly
	if not hand_views.is_empty():
		var lp_iid := int(hand_views.keys()[0])
		var lp_cv: CardView = hand_views[lp_iid]
		var prev_cv := table.get("_card_preview_cv") as CardView
		_assert(prev_cv != null and prev_cv.card_size == Vector2(116, 164), "Long-press preview CardView sized 116x164")
		var lp_down := InputEventMouseButton.new()
		lp_down.button_index = MOUSE_BUTTON_LEFT
		lp_down.pressed = true
		lp_down.global_position = Vector2(20, 20)
		lp_cv.call("_on_body_gui_input", lp_down)
		lp_cv.call("_on_long_press_timeout")
		_assert(prev_cv != null and prev_cv.visible, "Long-press opens enlarged preview card")
		if prev_cv != null:
			var vp_cur: Vector2 = root.get_node("ViewportManager").get("logical_size")
			_assert(prev_cv.position.x >= 0.0 and prev_cv.position.x + 116.0 <= vp_cur.x + 1.0, "Preview card clamped horizontally inside viewport (x=%.1f, vp=%.1f)" % [prev_cv.position.x, vp_cur.x])
		var lp_up := InputEventMouseButton.new()
		lp_up.button_index = MOUSE_BUTTON_LEFT
		lp_up.pressed = false
		lp_up.global_position = Vector2(20, 20)
		lp_cv.call("_on_body_gui_input", lp_up)
		_assert(not (table.get("_selected_ids") as Array).has(lp_iid), "Releasing after long-press does NOT toggle card selection")
		table.call("_hide_card_preview", true)
		_assert(prev_cv != null and not prev_cv.visible, "Preview card hides cleanly")

	# Phase M2: Match History drawer records plain-English events & caps at 25
	table.set("_match_history", [])
	for hi in range(30):
		table.call("_record_history", "Test move %d" % hi, "play")
	var hist_arr: Array = table.get("_match_history")
	_assert(hist_arr.size() == 25, "Match History caps cleanly at 25 entries (got %d)" % hist_arr.size())
	_assert(str((hist_arr[0] as Dictionary)["text"]) == "Test move 29", "Match History orders newest entry first")
	table.call("_on_play_announced", 2, 2, 7)
	var latest_h: String = str(((table.get("_match_history") as Array)[0] as Dictionary)["text"])
	_assert(latest_h.contains("played 2 cards") and latest_h.contains("Rank 7"), "History records readable play entry (got: %s)" % latest_h)
	table.call("_open_history_drawer")
	var hist_ov := table.get("_history_overlay") as ColorRect
	_assert(hist_ov != null and hist_ov.visible, "History drawer opens cleanly")
	table.call("_close_history_drawer")
	hist_ov.visible = false

	# Phase M2: Portrait Declare Rank bottom sheet >= 48px buttons & zero clipping at 360x800 and 412x915
	var p_sheet := table.get("_p_rank_sheet") as PanelContainer
	var p_btns: Array = table.get("_p_rank_buttons")
	_assert(p_sheet != null and p_btns.size() == 13, "PortraitRankSheet has all 13 rank buttons")
	if not p_btns.is_empty():
		var all_48 := true
		for b_var in p_btns:
			var b := b_var as Button
			if b.custom_minimum_size.y < 48.0:
				all_48 = false
		_assert(all_48, "All 13 PortraitRankSheet buttons >= 48px tall")
	if p_sheet != null:
		var sheet_min_x := p_sheet.get_combined_minimum_size().x
		_assert(sheet_min_x <= 360.0, "PortraitRankSheet fits cleanly inside 360px portrait width (min=%.1f)" % sheet_min_x)

	# Phase M2: 5-card Custom reveal wraps cleanly into 2 centered rows in Portrait
	if hand.size() >= 5 and bool(table.get("_is_portrait")):
		var five_cards: Array = hand.slice(0, 5)
		table.call("_show_reveal_strip", {
			"was_bluff": true,
			"caller_id": 2,
			"accused_id": 1,
			"loser_id": 1,
			"declared_rank": 1,
			"pile_picked_up_count": 5,
			"revealed_cards": five_cards,
		})
		var rev_hbox := table.get("_reveal_cards_hbox") as HBoxContainer
		_assert(rev_hbox != null and rev_hbox.get_child_count() == 1 and rev_hbox.get_child(0) is VBoxContainer, "5-card Portrait reveal wraps into 2-row VBoxContainer")
		var alloc_before_reuse := int(table.get("_reveal_alloc_count"))
		table.call("_release_active_reveal_slots")
		_assert((table.get("_reveal_pool") as Array).size() == 6, "Reveal pool retains all 6 SubViewport slots after release")
		var r_ov := table.get("_reveal_backdrop_overlay") as ColorRect
		r_ov.visible = false
		r_ov.color = Color(0.0, 0.0, 0.0, 0.56)
		(table.get("_p_center_stack") as CanvasItem).visible = true
		table.call("_show_reveal_strip", {
			"was_bluff": false,
			"caller_id": 2,
			"accused_id": 1,
			"loser_id": 2,
			"declared_rank": 1,
			"pile_picked_up_count": 3,
			"revealed_cards": hand.slice(0, 3),
		})
		_assert(int(table.get("_reveal_alloc_count")) == alloc_before_reuse, "Second reveal allocates ZERO new SubViewports (pooled reuse)")
		table.call("_release_active_reveal_slots")
		r_ov.visible = false
		(table.get("_p_center_stack") as CanvasItem).visible = true

	# Pass 3: Pooled proxy acquire & recycle (zero alloc churn)
	var px: CardView = table.call("_acquire_flight_proxy", Vector2(66.0, 92.0))
	_assert(px != null and px.shadow_size_override == 4, "Flight proxy uses lightweight 4px shadow")
	table.call("_release_flight_proxy", px)
	var pool: Array = table.get("_flight_proxy_pool")
	_assert(pool.size() >= 1 and not (pool[0] as CanvasItem).visible, "Released flight proxy returns hidden to pool")

	# Pass 3: Anti-double-submit clears cleanly after invalid/error play
	table.call("_submit_human_play", 1)
	_assert(not bool(table.get("_is_action_pending")), "_is_action_pending clears cleanly after failed/empty play")
	_assert(pb != null and pb.disabled, "PlayButton stays disabled with 0 cards selected")
	_assert(pb != null and pb.text == "PLAY", "PlayButton text stays plain 'PLAY' on Free Lead")
	# Pass 4: Selected hand card keeps z_index == 0 and scale == Vector2.ONE
	if not hand_views.is_empty():
		var sample_cv: CardView = hand_views[hand_views.keys()[0]]
		sample_cv.set_selected(true, false)
		_assert(sample_cv.z_index == 0, "Selected hand card keeps z_index == 0 (got %d)" % sample_cv.z_index)
		var sample_body := sample_cv.get("_body") as Control
		_assert(sample_body != null and sample_body.scale.is_equal_approx(Vector2.ONE), "Selected hand card keeps scale == Vector2.ONE (got %s)" % str(sample_body.scale if sample_body != null else Vector2.ZERO))
		var lie_badge := sample_cv.get("_lie_badge") as Control
		_assert(lie_badge != null and lie_badge.anchor_top >= 0.9, "LIE badge inset at bottom-left clear of top-left indices")
		sample_cv.set_selected(false, false)

	# Pass 4: Bluff Reveal overlay & Truthful vs Caught state helpers
	var tbl_toast: Variant = table.get("_table_toast_banner")
	_assert(tbl_toast != null and tbl_toast.has_method("show_toast"), "BluffTable hosts unified ToastBanner")
	var rev_bg := table.get_node_or_null("RevealBackdropOverlay") as ColorRect
	_assert(rev_bg != null and rev_bg.color.a >= 0.50, "RevealBackdropOverlay uses dimmed scrim")
	var rev_panel := table.get_node_or_null("RevealBackdropOverlay/RevealModalContainer/RevealStripPanel") as PanelContainer
	if rev_panel != null and not hand.is_empty():
		table.call("_show_reveal_strip", {
			"was_bluff": false,
			"caller_id": 2,
			"accused_id": 1,
			"loser_id": 2,
			"declared_rank": int(hand[0]["rank"]),
			"pile_picked_up_count": 2,
			"revealed_cards": [hand[0]],
		})
		var rev_banner := table.get_node_or_null("RevealBackdropOverlay/RevealModalContainer/RevealStripPanel/RevealMargin/RevealVBox/RevealBannerLabel") as Label
		var rev_col: Color = rev_banner.get_theme_color("font_color")
		var tm_ok := root.get_node_or_null("ThemeManager")
		var ok_green: Color = tm_ok.call("get_table_theme")["success"]
		_assert(rev_banner.text == "TRUTHFUL PLAY!" and rev_col.is_equal_approx(ok_green), "Truthful play reveal uses green TRUTHFUL PLAY! styling")
		table.call("_show_reveal_strip", {
			"was_bluff": true,
			"caller_id": 2,
			"accused_id": 1,
			"loser_id": 1,
			"declared_rank": (int(hand[0]["rank"]) % 13) + 1,
			"pile_picked_up_count": 2,
			"revealed_cards": [hand[0]],
		})
		var rev_col_bad: Color = rev_banner.get_theme_color("font_color")
		var bad_red: Color = tm_ok.call("get_table_theme")["crimson"]
		_assert(rev_banner.text == "CAUGHT LYING!" and rev_col_bad.is_equal_approx(bad_red), "Caught lying reveal uses crimson CAUGHT LYING! styling")
		table.call("_release_active_reveal_slots")
		rev_bg.visible = false
		(table.get("_center_focal_vbox") as CanvasItem).visible = true

	# Pass 5: Declare Rank opens with zero pre-filled solid violet buttons
	table.call("_open_rank_picker")
	var rk_btns: Array = table.get("_rank_picker_buttons")
	_assert(rk_btns.size() == 13, "Declare Rank has all 13 rank buttons")
	if rk_btns.size() == 13:
		var first_sb := (rk_btns[0] as Button).get_theme_stylebox("normal") as StyleBoxFlat
		var second_sb := (rk_btns[1] as Button).get_theme_stylebox("normal") as StyleBoxFlat
		var foc_sb := (rk_btns[0] as Button).get_theme_stylebox("focus") as StyleBoxFlat
		var tm_rk := root.get_node_or_null("ThemeManager")
		var rk_accent: Color = tm_rk.call("get_table_theme")["accent"]
		_assert(first_sb != null and second_sb != null and first_sb.bg_color.is_equal_approx(second_sb.bg_color), "Declare Rank buttons share neutral fill on open (no stale solid violet)")
		_assert(first_sb != null and not first_sb.bg_color.is_equal_approx(rk_accent), "Declare Rank 'A' is NOT pre-filled solid violet")
		_assert(foc_sb != null and foc_sb.border_width_left == 2 and not foc_sb.bg_color.is_equal_approx(rk_accent), "Declare Rank focus uses restrained 2px violet ring, not solid fill")
	var motion_s2 := root.get_node_or_null("Motion")
	var prev_rm_s2 := bool(motion_s2.get("reduced_motion")) if motion_s2 != null else false
	if motion_s2 != null:
		motion_s2.call("set_reduced_motion", true)
	table.call("_collapse_rank_picker")
	if motion_s2 != null:
		motion_s2.call("set_reduced_motion", prev_rm_s2)

	# Pass 5: Penalty sweep proxy lifecycle & zero leaks
	table.set("_pending_penalty_sweep", {"loser_id": 2, "count": 4})
	table.call("_begin_reveal_exit_and_sweep")
	table.call("_destroy_flight_proxies")
	_assert((table.get("_active_flight_proxies") as Array).is_empty(), "Active flight proxies empty after cleanup")
	_assert((table.get("_flight_proxy_pool") as Array).is_empty(), "Flight proxy pool empty after destroy")

	# Pass 5.1: Mid-game Exit & Android Back opens LeaveMatchModal; Stay dismisses cleanly
	var leave_ov := table.get_node_or_null("LeaveMatchOverlay") as ColorRect
	var hub_top_btn := table.get("_hub_btn") as Button
	var stay_btn := table.get_node_or_null("LeaveMatchOverlay/Center/LeaveMatchPanel/LeaveMargin/LeaveVBox/LeaveButtonsRow/StayButton") as Button
	_assert(leave_ov != null and hub_top_btn != null and stay_btn != null, "LeaveMatchOverlay, HubButton, and StayButton exist")
	if leave_ov != null and hub_top_btn != null and stay_btn != null:
		_assert(not leave_ov.visible, "LeaveMatchOverlay starts hidden")
		hub_top_btn.pressed.emit()
		_assert(leave_ov.visible and current_scene == table, "Tapping Exit mid-match opens LeaveMatchModal without unloading BluffTable")
		var leave_desc := table.get_node_or_null("LeaveMatchOverlay/Center/LeaveMatchPanel/LeaveMargin/LeaveVBox/LeaveDescLabel") as Label
		_assert(leave_desc != null and leave_desc.text == "Your current game progress will be lost.", "Solo LeaveMatchModal shows exact subtitle")
		var motion_m := root.get_node_or_null("Motion")
		var prev_rm := bool(motion_m.get("reduced_motion")) if motion_m != null else false
		if motion_m != null:
			motion_m.call("set_reduced_motion", true)
		stay_btn.pressed.emit()
		_assert(not leave_ov.visible, "Tapping Stay dismisses LeaveMatchModal cleanly")
		if motion_m != null:
			motion_m.call("set_reduced_motion", prev_rm)

	# Phase M4: Scenario 2 (multi-select, deselect, Clear), Scenario 5 & 6 (20+ & 26+ card adaptive spacing + scroll-safe selection preservation)
	if hand.size() >= 3:
		table.call("_clear_selection")
		var c0 := int(hand[0]["instance_id"])
		var c1 := int(hand[1]["instance_id"])
		table.call("_on_card_tapped", c0)
		table.call("_on_card_tapped", c1)
		_assert((table.get("_selected_ids") as Array).size() == 2, "Scenario 2: multi-select holds 2 cards")
		table.call("_on_card_tapped", c0)
		_assert((table.get("_selected_ids") as Array).size() == 1, "Scenario 2: tapping selected card deselects it")
		table.call("_on_clear_selection")
		_assert((table.get("_selected_ids") as Array).is_empty(), "Scenario 2: Clear empties selection")

	var lay20_p: Dictionary = table.call("compute_hand_layout_for_mode", 392.0, 20, true)
	var lay26_p: Dictionary = table.call("compute_hand_layout_for_mode", 392.0, 26, true)
	_assert(bool(lay20_p["needs_scroll"]) and float(lay20_p["step"]) >= 28.0, "Scenario 5: 20-card hand uses scroll at step>=28")
	_assert(bool(lay26_p["needs_scroll"]) and float(lay26_p["step"]) >= 32.0 and float(lay26_p["content_w"]) > 392.0, "Scenario 6: 26-card hand enables horizontal scroll")

	# Phase M4: Scenario 9 (turn handoffs across Nova, Raze, Koi names present & badge refresh clean)
	var names_seen: Array[String] = []
	for oid_v in opp_badges.keys():
		names_seen.append(str(ctrl.call("get_player_name", int(oid_v))))
	_assert(names_seen.has("Nova") and names_seen.has("Raze") and names_seen.has("Koi"), "Scenario 9: opponents include Nova, Raze, Koi (%s)" % str(names_seen))

	# Phase M4: Scenario 10 (Live switching across ALL 5 themes + Classic Felt & Warm Light contrast)
	var tm_all := root.get_node_or_null("ThemeManager")
	var saved_all_tid := str(tm_all.get("current_table_theme_id"))
	for t_item in tm_all.call("get_table_themes"):
		var t_id := str(t_item["id"])
		tm_all.call("set_table_theme", t_id)
		table.call("_apply_theme", false)
		var fg_c: Color = t_item["text_primary"]
		var bg_c: Color = t_item["bg_primary"]
		_assert(absf(fg_c.get_luminance() - bg_c.get_luminance()) >= 0.55, "Scenario 10: live switch '%s' contrast >= 0.55" % t_id)
	tm_all.call("set_table_theme", saved_all_tid)
	table.call("_apply_theme", false)

	# Phase M4: Scenario 15 (match restart resets selection, history, and pool cleanly)
	table.call("_start_new_match")
	_assert((table.get("_selected_ids") as Array).is_empty(), "Scenario 15: rematch clears selection")
	_assert((table.get("_match_history") as Array).is_empty(), "Scenario 15: rematch resets history")
	_assert(int(table.get("_reveal_alloc_count")) <= 6, "Scenario 15: reveal pool never grows beyond 6 across rematch (alloc=%d)" % int(table.get("_reveal_alloc_count")))

	# Phase M4: Scenario 4 (card play, staggered flight proxy & idle _process disabled when FPS off)
	_assert(not table.is_processing(), "BluffTable disables _process() when FPS overlay is off")

	# Phase M4: Verify all 9 target viewports in dedicated suite; quick portrait check here
	# Pass 5: Live switch to Warm Light updates Declared/Free Lead label contrast & strong PASS button contrast
	var tm_wl := root.get_node_or_null("ThemeManager")
	var orig_t := str(tm_wl.get("current_table_theme_id"))
	tm_wl.call("set_table_theme", "warm_light")
	table.call("_apply_theme", false)
	var decl_lbl := table.get_node_or_null("SafeMargin/StageRoot/CenterFocalVBox/ClaimBannerPill/ClaimMargin/ClaimHBox/DeclaredGroupHBox/DeclaredRankLabel") as Label
	var wl_tt: Dictionary = tm_wl.call("get_table_theme")
	_assert(decl_lbl != null and absf(decl_lbl.get_theme_color("font_color").get_luminance() - (wl_tt["bg_surface"] as Color).get_luminance()) >= 0.50, "Warm Light Free Lead text maintains high contrast on white pill")
	if psb != null:
		var pass_norm := psb.get_theme_stylebox("normal") as StyleBoxFlat
		var pass_dis := psb.get_theme_stylebox("disabled") as StyleBoxFlat
		_assert(pass_norm != null and pass_dis != null and not pass_norm.bg_color.is_equal_approx(pass_dis.bg_color) and pass_norm.border_color.a >= 0.30, "Warm Light enabled PASS stands apart from disabled state")
	tm_wl.call("set_table_theme", orig_t)
	table.call("_apply_theme", false)

	# Pass 5: Responsive hand math across 960x440, 1280x720, and 1024x768 trays
	for res_case in [{"label": "960x440", "tray": 742.0}, {"label": "1280x720", "tray": 1062.0}, {"label": "1024x768", "tray": 806.0}]:
		var tw_val := float(res_case["tray"])
		var l10: Dictionary = table.call("compute_hand_layout", tw_val, 10)
		var l26: Dictionary = table.call("compute_hand_layout", tw_val, 26)
		_assert(not bool(l10["needs_scroll"]) and float(l10["start_x"]) > 40.0, "%s: 10-card hand centered (start_x=%.1f)" % [res_case["label"], float(l10["start_x"])])
		_assert(float(l26["step"]) >= 34.0, "%s: 26-card hand keeps >=34px readable step (step=%.1f)" % [res_case["label"], float(l26["step"])])

	# Phase M1: Multi-viewport BluffTable Zone non-overlap & bounds check (360x800, 390x844, 412x915, 430x932, 960x440)
	var vm_mv := root.get_node_or_null("ViewportManager")
	if vm_mv != null:
		var saved_size := root.size
		for vp_var2 in [Vector2(360, 800), Vector2(390, 844), Vector2(412, 915), Vector2(430, 932), Vector2(960, 440)]:
			var vp_sz: Vector2 = vp_var2
			var is_p: bool = (vp_sz.y >= vp_sz.x)
			root.size = Vector2i(int(vp_sz.x), int(vp_sz.y))
			vm_mv.call("set_test_viewport_override", vp_sz)
			table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			table.size = vp_sz
			table.call("_layout_hand_cards", false)
			var p_shell := table.get("_portrait_shell") as Control
			if is_p and p_shell != null:
				var z1 := p_shell.get_node_or_null("Zone1TopNav") as Control
				var z2 := p_shell.get_node_or_null("Zone2Opponents") as Control
				var z3 := p_shell.get_node_or_null("Zone3Arena") as Control
				var z4 := p_shell.get_node_or_null("Zone4Hand") as Control
				var z5 := p_shell.get_node_or_null("Zone5Dock") as Control
				_assert(z1 != null and z2 != null and z3 != null and z4 != null and z5 != null, "%dx%d: all 5 portrait zones exist" % [int(vp_sz.x), int(vp_sz.y)])
				var min_req_h := 48 + 94 + 210 + 180 + 102 + 34 + 32 # 700px minimum vertical budget
				_assert(vp_sz.y >= min_req_h, "%dx%d: portrait height >= %dpx (zero overlap budget)" % [int(vp_sz.x), int(vp_sz.y), min_req_h])
				_assert(p_shell.get_combined_minimum_size().x <= vp_sz.x + 1.0, "%dx%d: PortraitShell min width %.1f <= %.1f" % [int(vp_sz.x), int(vp_sz.y), p_shell.get_combined_minimum_size().x, vp_sz.x])
			else:
				_assert(not bool(table.get("_is_portrait")), "960x440: switches cleanly to Landscape mode")
				_assert((table.get("_bottom_area") as Control).visible, "960x440: Landscape BottomArea visible")
				_assert((table.get("_hub_btn") as Button).text == "Exit", "960x440: Landscape Exit button label restored after rotation")
		root.size = saved_size
		vm_mv.call("clear_test_viewport_override")

	# Pass 3: Stale-status suppression helper hides prior-round Caught! badge
	var opp_ids: Array = opp_badges.keys()
	if not opp_ids.is_empty():
		var sample_pid := int(opp_ids[0])
		var sample_tt: Dictionary = root.get_node("ThemeManager").call("get_table_theme")
		var res_caught: Dictionary = table.call("_resolve_badge_status", sample_pid, 10, "Caught! +4", false, false, -1, -1, sample_tt)
		_assert(str(res_caught.get("text", "")) == "Caught! +4", "Caught! +4 renders when unsuppressed")
		var sup: Dictionary = table.get("_suppressed_statuses")
		sup[sample_pid] = "Caught! +4"
		table.call("_refresh_opponent_badges", true)
		var cur_badges: Dictionary = table.get("_opponent_badges")
		var chip_var: Variant = cur_badges[sample_pid].get("action_chip", null)
		var raw_s: String = ctrl.call("get_player_status", sample_pid)
		if raw_s == "Caught! +4" and chip_var is PanelContainer:
			_assert(not (chip_var as PanelContainer).visible, "Suppressed Caught! +4 chip is hidden")
		sup.erase(sample_pid)
	return true


func _verify_lan_browser_loads() -> void:
	print("-- Phase 3: Verify LAN preference handoff & LanBrowser load --")
	var net := root.get_node_or_null("NetworkManager")
	net.call("configure_offline_bots", 0)
	net.call("apply_hub_preferences", {
		"game_id": "bluff",
		"rule_preset": 1,
		"deck_count": 2,
		"target_players": 3,
		"fill_with_bots": true,
	})
	_assert(int(net.room_config.get("rule_preset", -1)) == 1, "Hub preferences carried into NetworkManager.room_config")
	_assert(int(net.room_config.get("deck_count", -1)) == 2, "Hub deck_count carried into room_config")
	_assert(int(net.room_config.get("target_players", -1)) == 3, "Hub target_players carried into room_config")

	var tm := root.get_node_or_null("ThemeManager")
	var saved_tid := str(tm.get("current_table_theme_id"))
	var viewports := [Vector2(412, 915), Vector2(960, 440), Vector2(1280, 720), Vector2(1024, 768)]

	# Phase M3: Pure-GDScript QR code texture generation check
	var qr_script := load("res://hub/ui/QrCodeGenerator.gd")
	_assert(qr_script != null, "QrCodeGenerator.gd loads cleanly")
	if qr_script != null:
		var qr_tex: ImageTexture = qr_script.call("make_texture", "192.168.43.1:7777", 6, 3)
		_assert(qr_tex != null and qr_tex.get_width() > 100 and qr_tex.get_height() == qr_tex.get_width(), "QR texture generated cleanly (%dx%d)" % [qr_tex.get_width() if qr_tex != null else 0, qr_tex.get_height() if qr_tex != null else 0])

	for scene_path in ["res://hub/scenes/LanBrowser.tscn", "res://hub/scenes/RoomLobby.tscn"]:
		var packed := load(scene_path) as PackedScene
		_assert(packed != null, "%s loads cleanly" % scene_path)
		if packed == null:
			continue
		var inst := packed.instantiate() as Control
		_assert(inst != null, "%s instantiates cleanly" % scene_path)
		if inst == null:
			continue
		root.add_child(inst)
		if scene_path.ends_with("LanBrowser.tscn"):
			var v_ok: Dictionary = inst.call("validate_ip_port", "192.168.43.1:7777")
			var v_ok_no_port: Dictionary = inst.call("validate_ip_port", "10.0.0.5")
			var v_bad1: Dictionary = inst.call("validate_ip_port", "999.1.2.3")
			var v_bad2: Dictionary = inst.call("validate_ip_port", "not_an_ip")
			var v_bad3: Dictionary = inst.call("validate_ip_port", "192.168.1.1:99999")
			var v_bad4: Dictionary = inst.call("validate_ip_port", "")
			_assert(bool(v_ok["ok"]) and str(v_ok["ip"]) == "192.168.43.1" and int(v_ok["port"]) == 7777, "LanBrowser accepts valid ip:port")
			_assert(bool(v_ok_no_port["ok"]) and int(v_ok_no_port["port"]) == 7777, "LanBrowser accepts bare IPv4 with default :7777")
			_assert(not bool(v_bad1["ok"]) and not bool(v_bad2["ok"]) and not bool(v_bad3["ok"]) and not bool(v_bad4["ok"]), "LanBrowser rejects malformed IPs cleanly")
			_assert(not is_quit_on_go_back(), "LanBrowser keeps quit_on_go_back disabled")
		for tid in ["oled_obsidian", "warm_light"]:
			tm.call("set_table_theme", tid)
			inst.call("_apply_theme", false)
			var tt: Dictionary = tm.call("get_table_theme")
			var bg_lum := (tt["bg_surface"] as Color).get_luminance()
			var fg_lum := (tt["text_primary"] as Color).get_luminance()
			_assert(absf(fg_lum - bg_lum) >= 0.45, "%s '%s' surface/ink contrast strong (diff=%.2f)" % [scene_path.get_file(), tid, absf(fg_lum - bg_lum)])
		for vp in viewports:
			var min_sz := inst.get_combined_minimum_size()
			_assert(min_sz.x <= vp.x and min_sz.y <= vp.y, "%s fits inside %dx%d (min=%s)" % [scene_path.get_file(), int(vp.x), int(vp.y), str(min_sz)])
		inst.queue_free()

	# Accessibility: confirm all 5 themes have strong primary text contrast & default FPS off
	for tt_var in tm.call("get_table_themes"):
		var t_dict: Dictionary = tt_var
		var diff := absf((t_dict["text_primary"] as Color).get_luminance() - (t_dict["bg_primary"] as Color).get_luminance())
		_assert(diff >= 0.55, "Theme '%s' primary text/canvas contrast >= 0.55 (got %.2f)" % [str(t_dict["name"]), diff])
	tm.call("set_table_theme", saved_tid)


func _finish_and_quit() -> void:
	print("[HUB LAUNCH TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
