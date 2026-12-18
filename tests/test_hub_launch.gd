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
	var reg := root.get_node_or_null("GameRegistry")
	var net := root.get_node_or_null("NetworkManager")
	_assert(tm != null, "ThemeManager autoload present")
	_assert(reg != null, "GameRegistry autoload present")
	_assert(net != null, "NetworkManager autoload present")
	if tm == null:
		return

	var themes: Array = tm.call("get_table_themes")
	_assert(themes.size() == 5, "5 table themes registered")
	for tt in themes:
		var accent: Color = tt["accent"]
		var on_accent: Color = tt["text_on_accent"]
		var lum_diff := absf(accent.get_luminance() - on_accent.get_luminance())
		_assert(lum_diff >= 0.28, "Theme '%s' maintains strong accent/ink contrast (diff=%.2f)" % [tt["name"], lum_diff])
		_assert(tt.has("rail_color") and tt.has("trim_color"), "Theme '%s' includes rail & trim tabletop colors" % tt["name"])

	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) == 960, "Phone viewport_width == 960")
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) == 440, "Phone viewport_height == 440")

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
	var setup_card := _hub.get_node_or_null("SafeMargin/MainVBox/ContentHBox/SetupCard")
	var hero_cards: Array = _hub.get("_hero_cards")
	var bots_btn := _hub.get_node_or_null("SafeMargin/MainVBox/BottomActionBarHBox/BotsButton") as Button
	_assert(setup_card != null, "SetupCard exists")
	_assert(_hub.find_children("*", "ScrollContainer", true, false).is_empty(), "HubMain contains zero ScrollContainers")
	_assert(hero_cards.size() == 3, "Hero Banner renders 3 procedural fan CardViews")
	_assert(bots_btn != null, "PLAY SOLO button exists")
	if bots_btn != null:
		print("-- Phase 2: Simulate tapping PLAY SOLO --")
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

	var lan_packed := load("res://hub/scenes/LanBrowser.tscn") as PackedScene
	_assert(lan_packed != null, "LanBrowser.tscn loads cleanly")
	var lan_inst := lan_packed.instantiate()
	_assert(lan_inst != null, "LanBrowser.tscn instantiates cleanly")
	if lan_inst != null:
		lan_inst.free()


func _finish_and_quit() -> void:
	print("[HUB LAUNCH TEST SUMMARY] passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
