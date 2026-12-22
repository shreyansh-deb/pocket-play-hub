extends Node
## Dual-orientation responsive viewport manager for Pocket Play Hub.
## Prevents Godot 4's expand-aspect shrink bug on Android rotation by dynamically
## swapping window.content_scale_size between Portrait (412x915) and Landscape (960x440).

signal layout_mode_changed(is_portrait: bool, viewport_size: Vector2)

const PORTRAIT_BASE := Vector2i(412, 915)
const LANDSCAPE_BASE := Vector2i(960, 440)

var is_portrait: bool = true
var logical_size: Vector2 = Vector2(412.0, 915.0)
var _last_emitted_size: Vector2 = Vector2.ZERO
var _override_test_size: Vector2 = Vector2.ZERO


func _ready() -> void:
	# Global Android Back safety: never let OS auto-kill the app on a single Back swipe
	if get_tree() != null:
		get_tree().set_auto_accept_quit(false)
		get_tree().set_quit_on_go_back(false)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	_sync_content_scale(true)


func _on_viewport_size_changed() -> void:
	_sync_content_scale(false)


func set_test_viewport_override(sz: Vector2) -> void:
	_override_test_size = sz
	_sync_content_scale(true)


func clear_test_viewport_override() -> void:
	_override_test_size = Vector2.ZERO
	_sync_content_scale(true)


func _sync_content_scale(force_emit: bool = false) -> void:
	var ref_sz := _get_reference_window_size()
	var next_portrait := (ref_sz.y >= ref_sz.x)
	var target_scale := PORTRAIT_BASE if next_portrait else LANDSCAPE_BASE

	var win := get_window()
	if win != null and _override_test_size == Vector2.ZERO and win.content_scale_size != target_scale:
		win.content_scale_size = target_scale

	var vp := get_viewport()
	var vis_sz := _override_test_size if _override_test_size != Vector2.ZERO else (vp.get_visible_rect().size if vp != null else Vector2(target_scale))
	if vis_sz.x <= 1.0 or vis_sz.y <= 1.0:
		vis_sz = Vector2(target_scale)

	var changed := force_emit or (next_portrait != is_portrait) or (not vis_sz.is_equal_approx(_last_emitted_size))
	is_portrait = next_portrait
	logical_size = vis_sz
	if changed:
		_last_emitted_size = vis_sz
		layout_mode_changed.emit(is_portrait, logical_size)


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
			inset_b = maxi(16, clampi(raw_b, 0, 48))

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


func apply_orientation_for_game(game_id: String) -> void:
	if not (OS.has_feature("mobile") or OS.get_name() == "Android"):
		return
	var reg := get_node_or_null("/root/GameRegistry")
	var orient := DisplayServer.SCREEN_SENSOR
	if reg != null and reg.has_method("get_preferred_orientation"):
		orient = int(reg.call("get_preferred_orientation", game_id))
	DisplayServer.screen_set_orientation(orient)
