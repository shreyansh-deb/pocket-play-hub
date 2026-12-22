extends Node
## Fixed-square (412x412) zero-stretch responsive viewport manager for Pocket Play Hub.
## Keeps 1:1 square pixels across Portrait (412x916.7) and Landscape (916.7x412) on phones
## with NO black OrientationCurtain flash; scenes animate layout reflow directly via Motion FLIP.

signal layout_mode_changed(is_portrait: bool, viewport_size: Vector2)
signal auto_rotate_changed(enabled: bool)

const SETTINGS_PATH := "user://settings.cfg"
const PREFS_SECTION := "prefs"
const BASE_CONTENT_SCALE := Vector2i(412, 412)
const PORTRAIT_BASE := Vector2i(412, 915)
const LANDSCAPE_BASE := Vector2i(916, 412)

var is_portrait: bool = true
var logical_size: Vector2 = Vector2(412.0, 915.0)
var prev_logical_size: Vector2 = Vector2(412.0, 915.0)
var auto_rotate_enabled: bool = false
var _last_emitted_size: Vector2 = Vector2.ZERO
var _override_test_size: Vector2 = Vector2.ZERO
var _boot_settled: bool = false
var _curtain_layer: CanvasLayer = null
var _curtain_rect: ColorRect = null
var _curtain_tween: Tween = null
var _curtain_seq: int = 0


func _ready() -> void:
	# Global Android Back safety: never let OS auto-kill the app on a single Back swipe
	if get_tree() != null:
		get_tree().set_auto_accept_quit(false)
		get_tree().set_quit_on_go_back(false)
	_load_auto_rotate_setting()
	_build_orientation_curtain()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	var win_root := get_tree().root if get_tree() != null else null
	if win_root != null and win_root != vp and not win_root.size_changed.is_connected(_on_viewport_size_changed):
		win_root.size_changed.connect(_on_viewport_size_changed)
	_sync_content_scale(true)
	_boot_settled = true
	apply_orientation_for_game("bluff")


func _load_auto_rotate_setting() -> void:
	# Hub, Bluff, and LAN stay cleanly locked to Portrait; clear any legacy toggle safely.
	auto_rotate_enabled = false
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK and cfg.has_section_key(PREFS_SECTION, "auto_rotate"):
		cfg.erase_section_key(PREFS_SECTION, "auto_rotate")
		cfg.save(SETTINGS_PATH)


func _save_auto_rotate_setting() -> void:
	pass


func set_auto_rotate_enabled(_enabled: bool) -> void:
	auto_rotate_enabled = false
	apply_orientation_for_game("bluff")


func toggle_auto_rotate() -> bool:
	auto_rotate_enabled = false
	return false


func _on_viewport_size_changed() -> void:
	_sync_content_scale(false)


func set_test_viewport_override(sz: Vector2) -> void:
	_override_test_size = sz
	_sync_content_scale(true)


func clear_test_viewport_override() -> void:
	_override_test_size = Vector2.ZERO
	_sync_content_scale(true)


func _compute_target_content_scale() -> Vector2i:
	# Phones ALWAYS stay locked at fixed square 412x412 so min(w,h)/412 gives identical 1:1 scale
	# in both Portrait and Landscape with zero pancake/spaghetti stretching.
	var os_name := OS.get_name()
	if os_name != "Android" and os_name != "iOS" and DisplayServer.get_name() != "headless":
		var win_sz := DisplayServer.window_get_size()
		if mini(win_sz.x, win_sz.y) >= 720:
			var clamped_short := clampi(int(round(float(mini(win_sz.x, win_sz.y)) / 1.5)), 412, 640)
			return Vector2i(clamped_short, clamped_short)
	return BASE_CONTENT_SCALE


func _build_orientation_curtain() -> void:
	_curtain_layer = CanvasLayer.new()
	_curtain_layer.name = "OrientationCurtainLayer"
	_curtain_layer.layer = 100
	add_child(_curtain_layer)

	_curtain_rect = ColorRect.new()
	_curtain_rect.name = "OrientationCurtain"
	_curtain_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain_rect.visible = false
	_curtain_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_curtain_layer.add_child(_curtain_rect)


func _engage_orientation_curtain() -> void:
	if _curtain_rect == null:
		return
	var tm := get_node_or_null("/root/ThemeManager")
	var bg := Color("#0E2421")
	if tm != null:
		var tt: Dictionary = tm.call("get_table_theme")
		bg = tt.get("bg_main", bg)
	if _curtain_tween != null and _curtain_tween.is_valid():
		_curtain_tween.kill()
		_curtain_tween = null
	_curtain_rect.color = bg
	_curtain_rect.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_curtain_rect.visible = true


func _schedule_curtain_fade() -> void:
	if not is_inside_tree() or _curtain_rect == null:
		return
	_curtain_seq += 1
	_wait_and_fade_curtain(_curtain_seq)


func _wait_and_fade_curtain(seq_id: int) -> void:
	var tree := get_tree()
	if tree == null:
		return
	# Hold opaque for 4 process frames (~65ms) while content_scale_size and containers settle
	for _f in range(4):
		await tree.process_frame
		if seq_id != _curtain_seq or not is_inside_tree():
			return
	if _curtain_rect == null or seq_id != _curtain_seq:
		return
	_sync_content_scale(false)
	var motion := get_node_or_null("/root/Motion")
	var reduced := bool(motion.get("reduced_motion")) if motion != null else false
	if reduced:
		_curtain_rect.visible = false
		_curtain_rect.modulate.a = 0.0
		return
	_curtain_tween = create_tween()
	_curtain_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_curtain_tween.tween_property(_curtain_rect, "modulate:a", 0.0, 0.16)
	_curtain_tween.tween_callback(func() -> void:
		if is_instance_valid(_curtain_rect) and seq_id == _curtain_seq:
			_curtain_rect.visible = false
	)


func _sync_content_scale(force_emit: bool = false) -> void:
	var ref_sz := _get_reference_window_size()
	var next_portrait := (ref_sz.y >= ref_sz.x)
	var orientation_flipped := _boot_settled and (next_portrait != is_portrait) and (_override_test_size == Vector2.ZERO) and DisplayServer.get_name() != "headless"
	if orientation_flipped:
		_engage_orientation_curtain()
	var target_scale := _compute_target_content_scale()
	var win := get_window()
	if win != null and _override_test_size == Vector2.ZERO and win.content_scale_size != target_scale:
		win.content_scale_size = target_scale

	var vp := get_viewport()
	var vis_sz := _override_test_size if _override_test_size != Vector2.ZERO else (vp.get_visible_rect().size if vp != null else Vector2(PORTRAIT_BASE if next_portrait else LANDSCAPE_BASE))
	if vis_sz.x <= 1.0 or vis_sz.y <= 1.0:
		vis_sz = Vector2(PORTRAIT_BASE if next_portrait else LANDSCAPE_BASE)
	# Ensure logical_size matches physical aspect if viewport hasn't settled on frame 0
	if _override_test_size == Vector2.ZERO and ref_sz.x > 10.0 and ref_sz.y > 10.0:
		var scale_f := float(mini(int(ref_sz.x), int(ref_sz.y))) / float(target_scale.x)
		if scale_f > 0.01:
			vis_sz = Vector2(ref_sz.x / scale_f, ref_sz.y / scale_f)

	var changed := force_emit or (next_portrait != is_portrait) or (not vis_sz.is_equal_approx(_last_emitted_size))
	prev_logical_size = logical_size
	is_portrait = next_portrait
	logical_size = vis_sz
	if changed:
		_last_emitted_size = vis_sz
		layout_mode_changed.emit(is_portrait, logical_size)
	if orientation_flipped:
		_schedule_curtain_fade()


func _get_reference_window_size() -> Vector2:
	if _override_test_size != Vector2.ZERO:
		return _override_test_size
	if DisplayServer.get_name() != "headless":
		var win_sz := Vector2(DisplayServer.window_get_size())
		if win_sz.x > 10.0 and win_sz.y > 10.0:
			return win_sz
	var vp := get_viewport()
	if vp != null:
		var vis := vp.get_visible_rect().size
		if vis.x > 10.0 and vis.y > 10.0:
			return vis
	return Vector2(PORTRAIT_BASE)


func get_logical_safe_insets(vp: Viewport = null) -> Dictionary:
	var target_vp := vp if vp != null else get_viewport()
	var vis := _override_test_size if _override_test_size != Vector2.ZERO else (target_vp.get_visible_rect().size if target_vp != null else logical_size)
	if vis.x <= 1.0 or vis.y <= 1.0:
		vis = Vector2(PORTRAIT_BASE if is_portrait else LANDSCAPE_BASE)

	var inset_l := 10
	var inset_t := 12
	var inset_r := 10
	var inset_b := 16

	if DisplayServer.get_name() != "headless" and _override_test_size == Vector2.ZERO:
		var win := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		if win.x > 10.0 and win.y > 10.0 and safe.size.x > 0 and safe.size.y > 0:
			var sx := vis.x / win.x
			var sy := vis.y / win.y
			var raw_l := int(round(float(safe.position.x) * sx))
			var raw_t := int(round(float(safe.position.y) * sy))
			var raw_r := int(round(float(int(win.x) - (safe.position.x + safe.size.x)) * sx))
			var raw_b := int(round(float(int(win.y) - (safe.position.y + safe.size.y)) * sy))
			inset_l = maxi(10, clampi(raw_l, 0, 44))
			inset_t = maxi(12, clampi(raw_t, 0, 56))
			inset_r = maxi(10, clampi(raw_r, 0, 44))
			inset_b = maxi(14, clampi(raw_b, 0, 48))

	return {
		"top": inset_t,
		"bottom": inset_b,
		"left": inset_l,
		"right": inset_r,
	}


func apply_safe_margins(margin_ctrl: MarginContainer, extra_l: int = 0, extra_t: int = 0, extra_r: int = 0, extra_b: int = 0) -> void:
	if margin_ctrl == null:
		return
	var insets := get_logical_safe_insets(margin_ctrl.get_viewport())
	margin_ctrl.add_theme_constant_override("margin_left", int(insets["left"]) + extra_l)
	margin_ctrl.add_theme_constant_override("margin_top", int(insets["top"]) + extra_t)
	margin_ctrl.add_theme_constant_override("margin_right", int(insets["right"]) + extra_r)
	margin_ctrl.add_theme_constant_override("margin_bottom", int(insets["bottom"]) + extra_b)


func get_resolved_orientation_for_game(game_id: String) -> int:
	if game_id == "drift_rush" or game_id == "arena_fps":
		return DisplayServer.SCREEN_SENSOR_LANDSCAPE
	var reg := get_node_or_null("/root/GameRegistry")
	var reg_orient := DisplayServer.SCREEN_SENSOR_PORTRAIT
	if reg != null and reg.has_method("get_preferred_orientation"):
		reg_orient = int(reg.call("get_preferred_orientation", game_id))
	if reg_orient == DisplayServer.SCREEN_SENSOR_LANDSCAPE:
		return DisplayServer.SCREEN_SENSOR_LANDSCAPE
	return DisplayServer.SCREEN_SENSOR_PORTRAIT


func apply_orientation_for_game(game_id: String) -> void:
	if not (OS.has_feature("mobile") or OS.get_name() == "Android"):
		return
	var target_orient := get_resolved_orientation_for_game(game_id)
	print("[ViewportManager] set_orientation=%d auto_rotate=%s game=%s" % [target_orient, str(auto_rotate_enabled), game_id])
	DisplayServer.screen_set_orientation(target_orient)
