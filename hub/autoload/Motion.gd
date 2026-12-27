extends Node
## Shared motion timing, reduced-motion state, lightweight dark atmospheric scrims,
## reusable FLIP orientation reflow, and snappy UI micro-interaction helpers.

signal reduced_motion_changed(enabled: bool)
signal haptics_enabled_changed(enabled: bool)

const SETTINGS_PATH := "user://settings.cfg"
const PREFS_SECTION := "prefs"
const SCRIM_COLOR := Color(0.024, 0.071, 0.063, 0.72)

const DUR_BUTTON_HOVER := 0.14
const DUR_BUTTON_PRESS := 0.07
const DUR_CARD_SELECT := 0.13
const DUR_HAND_REFLOW := 0.18
const DUR_CARD_MOVE := 0.42
const DUR_CARD_DRAW := 0.38
const DUR_TURN_TRANSITION := 0.24
const DUR_MODAL_ENTER := 0.20
const DUR_MODAL_EXIT := 0.15
const DUR_CUSTOM_EXPAND := 0.18
const DUR_ORIENTATION_REFLOW := 0.26
const DUR_BLUFF_REVEAL := 0.56
const DUR_NOTIFICATION_ENTER := 0.20
const DUR_SCRIM_BLUR := 0.15
const MAX_BLUR_PX := 0.0

var reduced_motion: bool = false
var haptics_enabled: bool = true


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		reduced_motion = bool(cfg.get_value(PREFS_SECTION, "reduced_motion", false))
		haptics_enabled = bool(cfg.get_value(PREFS_SECTION, "haptics_enabled", true))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(PREFS_SECTION, "reduced_motion", reduced_motion)
	cfg.set_value(PREFS_SECTION, "haptics_enabled", haptics_enabled)
	cfg.save(SETTINGS_PATH)


func set_reduced_motion(enabled: bool) -> void:
	if reduced_motion == enabled:
		return
	reduced_motion = enabled
	save_settings()
	reduced_motion_changed.emit(reduced_motion)


func toggle_reduced_motion() -> bool:
	set_reduced_motion(not reduced_motion)
	return reduced_motion


func set_haptics_enabled(enabled: bool) -> void:
	if haptics_enabled == enabled:
		return
	haptics_enabled = enabled
	save_settings()
	haptics_enabled_changed.emit(haptics_enabled)


func toggle_haptics() -> bool:
	set_haptics_enabled(not haptics_enabled)
	return haptics_enabled


func haptic(duration_ms: int, amplitude: float = -1.0) -> void:
	if not haptics_enabled:
		return
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		Input.vibrate_handheld(duration_ms, amplitude)


func duration(base_sec: float) -> float:
	return 0.0 if reduced_motion else maxf(0.0, base_sec)


func fade_duration(base_sec: float, reduced_sec: float = 0.08) -> float:
	return minf(base_sec, reduced_sec) if reduced_motion else maxf(0.0, base_sec)


func get_scrim_color(dim_alpha: float = -1.0) -> Color:
	var tm := get_node_or_null("/root/ThemeManager") if is_inside_tree() else null
	if tm != null:
		var tt: Dictionary = tm.call("get_table_theme")
		var is_light := bool(tt.get("is_light", false))
		var base_c: Color = tt.get("scrim", SCRIM_COLOR)
		if dim_alpha >= 0.0:
			base_c.a = minf(dim_alpha, 0.50) if is_light else clampf(dim_alpha, 0.0, 0.90)
		return base_c
	return Color(SCRIM_COLOR.r, SCRIM_COLOR.g, SCRIM_COLOR.b, dim_alpha if dim_alpha >= 0.0 else SCRIM_COLOR.a)


func ensure_frosted_backdrop(overlay: ColorRect, dim_alpha: float = 0.72) -> Dictionary:
	# Live BackBufferCopy blur passes are permanently disabled on mobile to maintain
	# locked 60-120 FPS without full-resolution screen reads.
	if overlay == null:
		return {}
	var sc := get_scrim_color(dim_alpha)
	overlay.set_meta("_base_scrim_a", sc.a)
	overlay.color = sc
	return {}


func animate_frosted_in(overlay: ColorRect, dim_alpha: float = 0.72, dur: float = DUR_SCRIM_BLUR) -> void:
	if overlay == null or not is_instance_valid(overlay):
		return
	var sc := get_scrim_color(dim_alpha)
	var target_a := sc.a
	overlay.set_meta("_base_scrim_a", target_a)
	overlay.color = sc
	_kill_meta_tween(overlay, "_blur_tw")
	if reduced_motion or dur <= 0.0 or not overlay.is_inside_tree():
		overlay.self_modulate.a = 1.0
		return
	overlay.self_modulate.a = 0.0
	var tw := overlay.create_tween()
	overlay.set_meta("_blur_tw", tw)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(overlay, "self_modulate:a", 1.0, dur)


func animate_frosted_out(overlay: ColorRect, on_done: Callable = Callable(), dur: float = DUR_MODAL_EXIT) -> void:
	if overlay == null or not is_instance_valid(overlay):
		if on_done.is_valid():
			on_done.call()
		return
	var sc := get_scrim_color()
	var base_a := float(overlay.get_meta("_base_scrim_a", sc.a))
	overlay.color = Color(sc.r, sc.g, sc.b, base_a)
	_kill_meta_tween(overlay, "_blur_tw")
	if reduced_motion or dur <= 0.0 or not overlay.is_inside_tree():
		overlay.self_modulate.a = 1.0
		if on_done.is_valid():
			on_done.call()
		return
	var tw := overlay.create_tween()
	overlay.set_meta("_blur_tw", tw)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(overlay, "self_modulate:a", 0.0, dur)
	tw.tween_callback(func() -> void:
		if is_instance_valid(overlay):
			overlay.self_modulate.a = 1.0
			overlay.color = Color(sc.r, sc.g, sc.b, base_a)
		if on_done.is_valid():
			on_done.call()
	)


func cancel_orientation_reflow(nodes: Array) -> void:
	for item in nodes:
		if not is_instance_valid(item) or not (item is Control):
			continue
		var ctrl := item as Control
		_kill_meta_tween(ctrl, "_reflow_tw")
		ctrl.scale = Vector2.ONE
		if ctrl.has_meta("_reflow_target_pos"):
			ctrl.position = ctrl.get_meta("_reflow_target_pos")
			ctrl.remove_meta("_reflow_target_pos")
		var parent_c := ctrl.get_parent()
		if parent_c is Container:
			(parent_c as Container).queue_sort()


func capture_rects(nodes: Array) -> Dictionary:
	var out: Dictionary = {}
	for item in nodes:
		if not is_instance_valid(item) or not (item is Control):
			continue
		var ctrl := item as Control
		if not ctrl.is_inside_tree() or not ctrl.is_visible_in_tree():
			continue
		var gr := ctrl.get_global_rect()
		if gr.size.x > 1.0 and gr.size.y > 1.0:
			out[ctrl.get_instance_id()] = gr
	return out


func animate_orientation_reflow(nodes: Array, old_rects: Dictionary, duration_sec: float = DUR_ORIENTATION_REFLOW, old_vp: Vector2 = Vector2.ZERO, new_vp: Vector2 = Vector2.ZERO) -> void:
	cancel_orientation_reflow(nodes)
	if reduced_motion or duration_sec <= 0.0 or DisplayServer.get_name() == "headless":
		return
	var eff_old_vp := old_vp
	var eff_new_vp := new_vp
	if eff_new_vp.x <= 1.0 or eff_new_vp.y <= 1.0:
		var vm := get_node_or_null("/root/ViewportManager")
		if vm != null:
			eff_new_vp = vm.get("logical_size")
	if eff_old_vp.x <= 1.0 or eff_old_vp.y <= 1.0:
		eff_old_vp = eff_new_vp

	var idx := 0
	for item in nodes:
		if not is_instance_valid(item) or not (item is Control):
			continue
		var ctrl := item as Control
		if not ctrl.is_inside_tree() or not ctrl.is_visible_in_tree():
			continue
		var nid := ctrl.get_instance_id()
		var target_pos := ctrl.position
		var cur_rect := ctrl.get_global_rect()
		if cur_rect.size.x <= 1.0 or cur_rect.size.y <= 1.0:
			continue
		var delta := Vector2.ZERO
		if old_rects.has(nid):
			var prev_rect: Rect2 = old_rects[nid]
			# Map previous center from old viewport ratio into new viewport space for natural glides
			var prev_c := prev_rect.get_center()
			var mapped_c := prev_c
			if eff_old_vp.x > 1.0 and eff_old_vp.y > 1.0 and eff_new_vp.x > 1.0 and eff_new_vp.y > 1.0:
				mapped_c = Vector2(
					(prev_c.x / eff_old_vp.x) * eff_new_vp.x,
					(prev_c.y / eff_old_vp.y) * eff_new_vp.y
				)
			delta = mapped_c - cur_rect.get_center()
			delta.x = clampf(delta.x, -160.0, 160.0)
			delta.y = clampf(delta.y, -160.0, 160.0)
		else:
			delta = Vector2(0.0, 14.0)

		ctrl.pivot_offset = ctrl.size * 0.5
		ctrl.set_meta("_reflow_target_pos", target_pos)
		ctrl.position = target_pos + delta
		ctrl.scale = Vector2(0.94, 0.94)

		var delay := float(idx) * 0.018
		idx += 1
		var tw := ctrl.create_tween()
		ctrl.set_meta("_reflow_tw", tw)
		if delay > 0.0:
			tw.tween_interval(delay)
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		tw.tween_property(ctrl, "position", target_pos, duration_sec)
		tw.tween_property(ctrl, "scale", Vector2.ONE, duration_sec)
		tw.chain().set_parallel(false)
		tw.tween_callback(func() -> void:
			if not is_instance_valid(ctrl):
				return
			ctrl.scale = Vector2.ONE
			if ctrl.has_meta("_reflow_target_pos"):
				ctrl.position = ctrl.get_meta("_reflow_target_pos")
				ctrl.remove_meta("_reflow_target_pos")
			if ctrl.has_meta("_reflow_tw"):
				ctrl.remove_meta("_reflow_tw")
			var parent_c := ctrl.get_parent()
			if parent_c is Container:
				(parent_c as Container).queue_sort()
		)


func attach_button_feedback(btn: Control, haptic_ms: int = 8) -> void:
	if btn == null or btn.has_meta("_motion_feedback_bound"):
		return
	btn.set_meta("_motion_feedback_bound", true)
	btn.set_meta("_press_feel_bound", true)
	btn.resized.connect(func() -> void:
		if is_instance_valid(btn):
			btn.pivot_offset = btn.size * 0.5
	)
	btn.pivot_offset = btn.size * 0.5

	if not (btn is BaseButton):
		return
	var base := btn as BaseButton
	var is_touch_device := DisplayServer.is_touchscreen_available()

	base.button_down.connect(func() -> void:
		if not is_instance_valid(btn) or base.disabled or not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		var tm := get_node_or_null("/root/ThemeManager")
		if tm != null:
			tm.call("vibrate_tap", haptic_ms, 0.35)
		_kill_meta_tween(btn, "_scale_tw")
		if reduced_motion:
			btn.scale = Vector2(0.985, 0.985)
			return
		var tw := btn.create_tween()
		btn.set_meta("_scale_tw", tw)
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "scale", Vector2(0.97, 0.97), DUR_BUTTON_PRESS)
	)

	base.button_up.connect(func() -> void:
		if not is_instance_valid(btn) or not btn.is_inside_tree():
			return
		_kill_meta_tween(btn, "_scale_tw")
		if reduced_motion:
			btn.scale = Vector2.ONE
			return
		var tw := btn.create_tween()
		btn.set_meta("_scale_tw", tw)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "scale", Vector2.ONE, DUR_BUTTON_HOVER)
	)

	base.mouse_entered.connect(func() -> void:
		if not is_instance_valid(btn) or base.disabled or is_touch_device or not btn.is_inside_tree():
			return
		_kill_meta_tween(btn, "_hover_tw")
		if reduced_motion:
			btn.modulate = Color(1.04, 1.04, 1.04, 1.0)
			return
		var tw := btn.create_tween()
		btn.set_meta("_hover_tw", tw)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color(1.05, 1.05, 1.05, 1.0), DUR_BUTTON_HOVER)
	)

	base.mouse_exited.connect(func() -> void:
		if not is_instance_valid(btn) or not btn.is_inside_tree():
			return
		_kill_meta_tween(btn, "_hover_tw")
		_kill_meta_tween(btn, "_scale_tw")
		if reduced_motion:
			btn.modulate = Color.WHITE
			btn.scale = Vector2.ONE
			return
		var tw := btn.create_tween()
		btn.set_meta("_hover_tw", tw)
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate", Color.WHITE, DUR_BUTTON_HOVER)
		tw.tween_property(btn, "scale", Vector2.ONE, DUR_BUTTON_HOVER)
	)


func open_modal(overlay: CanvasItem, panel: Control, enter_dur: float = DUR_MODAL_ENTER) -> void:
	if overlay == null or panel == null or not is_instance_valid(overlay) or not is_instance_valid(panel):
		return
	overlay.visible = true
	overlay.modulate = Color.WHITE
	panel.pivot_offset = panel.size * 0.5
	var base_a := 0.72
	if overlay is ColorRect:
		var cr := overlay as ColorRect
		var themed_sc := get_scrim_color(-1.0)
		base_a = themed_sc.a
		cr.set_meta("_base_scrim_a", base_a)
		animate_frosted_in(cr, base_a, minf(DUR_SCRIM_BLUR, enter_dur))

	if reduced_motion or not panel.is_inside_tree():
		panel.scale = Vector2.ONE
		panel.modulate = Color.WHITE
		return

	_kill_meta_tween(panel, "_modal_tw")
	panel.scale = Vector2(0.95, 0.95)
	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw := panel.create_tween()
	panel.set_meta("_modal_tw", tw)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "scale", Vector2.ONE, enter_dur)
	tw.tween_property(panel, "modulate:a", 1.0, minf(0.13, enter_dur))


func close_modal(overlay: CanvasItem, panel: Control, on_closed: Callable = Callable(), exit_dur: float = DUR_MODAL_EXIT) -> void:
	if overlay == null or not is_instance_valid(overlay):
		if on_closed.is_valid():
			on_closed.call()
		return
	if overlay is ColorRect:
		animate_frosted_out(overlay as ColorRect, Callable(), exit_dur)

	if reduced_motion or panel == null or not is_instance_valid(panel) or not panel.is_inside_tree() or not overlay.visible:
		overlay.visible = false
		overlay.modulate = Color.WHITE
		if overlay is ColorRect:
			(overlay as ColorRect).self_modulate.a = 1.0
		if is_instance_valid(panel):
			panel.scale = Vector2.ONE
			panel.modulate = Color.WHITE
		if on_closed.is_valid():
			on_closed.call()
		return

	panel.pivot_offset = panel.size * 0.5
	_kill_meta_tween(panel, "_modal_tw")
	var tw := panel.create_tween()
	panel.set_meta("_modal_tw", tw)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(panel, "scale", Vector2(0.95, 0.95), exit_dur)
	tw.tween_property(panel, "modulate:a", 0.0, minf(0.11, exit_dur))
	tw.chain().set_parallel(false)
	tw.tween_callback(func() -> void:
		if is_instance_valid(overlay):
			overlay.visible = false
			overlay.modulate = Color.WHITE
			if overlay is ColorRect:
				(overlay as ColorRect).self_modulate.a = 1.0
		if is_instance_valid(panel):
			panel.scale = Vector2.ONE
			panel.modulate = Color.WHITE
		if on_closed.is_valid():
			on_closed.call()
	)


func _kill_meta_tween(target: Object, meta_key: String) -> void:
	if target != null and is_instance_valid(target) and target.has_meta(meta_key):
		var old_tw: Variant = target.get_meta(meta_key)
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
		target.remove_meta(meta_key)
