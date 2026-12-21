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

	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) == 960, "Phone viewport_width == 960")
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) == 440, "Phone viewport_height == 440")
	_assert(ResourceLoader.exists("res://games/bluff/shaders/card_flip.gdshader"), "card_flip.gdshader exists")
	_assert(ResourceLoader.exists("res://hub/ui/ToastBanner.gd"), "ToastBanner.gd exists")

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
	var lan_btn := _hub.get_node_or_null("SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/BottomActionBarHBox/LanButton") as Button
	var online_btn := _hub.get_node_or_null("SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/BottomActionBarHBox/OnlineButton") as Button
	var bots_btn := _hub.get_node_or_null("SafeMargin/MainVBox/ContentHBox/SetupCard/SetupMargin/SetupVBox/BottomActionBarHBox/BotsButton") as Button
	_assert(hero_card != null and setup_card != null, "2-panel HeroCard & SetupCard exist")
	if hero_card != null and setup_card != null:
		_assert(absf(hero_card.size.y - setup_card.size.y) <= 1.0, "Left and right panels share aligned height (%.1f vs %.1f)" % [hero_card.size.y, setup_card.size.y])
	_assert(hero_cards.size() == 3, "Hero Banner renders 3 procedural fan CardViews")
	if hero_cards.size() == 3:
		_assert((hero_cards[0] as CardView).card_size == Vector2(84.0, 118.0), "Hero centerpiece fan scaled to 84x118")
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
	_assert(_hub.find_children("*", "ScrollContainer", true, false).is_empty(), "HubMain contains zero ScrollContainers")
	_assert(lan_btn != null and online_btn != null and bots_btn != null, "All 3 game mode action buttons exist in SetupCard")
	if lan_btn != null and online_btn != null and bots_btn != null:
		_assert(int(lan_btn.custom_minimum_size.y) == 46 and int(online_btn.custom_minimum_size.y) == 46 and int(bots_btn.custom_minimum_size.y) == 46, "Mode action buttons share equal 46px height")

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
	var cb := table.get_node_or_null("SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/CallBluffButton") as Button
	var pb := table.get_node_or_null("SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/PlayButton") as Button
	var psb := table.get_node_or_null("SafeMargin/StageRoot/BottomArea/ThumbClusterVBox/PassButton") as Button
	_assert(cb != null and int(cb.custom_minimum_size.y) == 38, "CallBluffButton 38px tall")
	_assert(pb != null and int(pb.custom_minimum_size.y) == 46, "PlayButton 46px tall")
	_assert(psb != null and int(psb.custom_minimum_size.y) == 34, "PassButton 34px tall")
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
		var expected_dis: Color = tt_cur.get("bg_secondary", Color("#141827")) if bool(tt_cur.get("is_light", false)) else tt_cur.get("bg_surface", Color("#141827"))
		_assert(cb_dis_sb != null and cb_dis_sb.bg_color.is_equal_approx(expected_dis), "Disabled CallBluffButton uses exact muted surface (got %s vs %s)" % [str(cb_dis_sb.bg_color if cb_dis_sb != null else Color.BLACK), str(expected_dis)])

	# Pass 3: Hand layout math (centering + scroll threshold)
	var hand_hbox := table.get_node_or_null("SafeMargin/StageRoot/BottomArea/HandZoneVBox/HandScroll/HandHBox")
	_assert(hand_hbox != null and not (hand_hbox is HBoxContainer), "HandHBox converted to plain Control for smooth reflow")
	var lay13: Dictionary = table.call("compute_hand_layout", 742.0, 13)
	var lay9: Dictionary = table.call("compute_hand_layout", 742.0, 9)
	var lay26: Dictionary = table.call("compute_hand_layout", 742.0, 26)
	_assert(not bool(lay13["needs_scroll"]) and float(lay13["step"]) >= 50.0, "13-card hand fits without scroll (step=%.1f)" % float(lay13["step"]))
	_assert(not bool(lay9["needs_scroll"]) and float(lay9["start_x"]) > 100.0, "9-card hand is centered horizontally (start_x=%.1f)" % float(lay9["start_x"]))
	_assert(bool(lay26["needs_scroll"]) and float(lay26["step"]) >= 34.0, "26-card hand enables scroll at readable >=34px step (step=%.1f)" % float(lay26["step"]))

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

	# Pass 3: Unambiguous follow label when 0 cards selected (vs PLAY (N))
	var eng: RefCounted = ctrl.get("engine")
	if eng != null:
		var saved_decl := int(eng.get("current_declared_rank"))
		eng.set("current_declared_rank", 3)
		var follow_pub: Dictionary = ctrl.call("get_public_state")
		table.call("_refresh_action_buttons", follow_pub)
		_assert(pb != null and pb.text == "SELECT 3", "Follow 0-selected label is 'SELECT 3' (got: %s)" % (pb.text if pb != null else ""))
		eng.set("current_declared_rank", saved_decl)
		table.call("_refresh_action_buttons", pub)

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
	var tbl_toast := table.get_node_or_null("SafeMargin/StageRoot/TopBarHBox/TopCenterToastSlot/TableToastBanner")
	_assert(tbl_toast != null and tbl_toast.has_method("show_toast"), "BluffTable top bar hosts unified ToastBanner")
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
		table.call("_kill_reveal_flip_tweens")
		for rc_ch in (table.get("_reveal_cards_hbox") as Node).get_children():
			rc_ch.free()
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
	table.call("_collapse_rank_picker")

	# Pass 5: Penalty sweep proxy lifecycle & zero leaks
	table.set("_pending_penalty_sweep", {"loser_id": 2, "count": 4})
	table.call("_begin_reveal_exit_and_sweep")
	table.call("_destroy_flight_proxies")
	_assert((table.get("_active_flight_proxies") as Array).is_empty(), "Active flight proxies empty after cleanup")
	_assert((table.get("_flight_proxy_pool") as Array).is_empty(), "Flight proxy pool empty after destroy")

	# Pass 5.1: Mid-game Exit & Android Back opens LeaveMatchModal; Stay dismisses cleanly
	var leave_ov := table.get_node_or_null("LeaveMatchOverlay") as ColorRect
	var hub_top_btn := table.get_node_or_null("SafeMargin/StageRoot/TopBarHBox/ControlsClusterPill/ControlsMargin/ControlsHBox/HubButton") as Button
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
		var chip_node: PanelContainer = opp_badges[sample_pid]["action_chip"]
		var raw_s: String = ctrl.call("get_player_status", sample_pid)
		if raw_s == "Caught! +4":
			_assert(not chip_node.visible, "Suppressed Caught! +4 chip is hidden")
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
	var viewports := [Vector2(960, 440), Vector2(1280, 720), Vector2(1024, 768)]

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
