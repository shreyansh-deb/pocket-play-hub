extends Node
## Shared motion timing, reduced-motion state, and reusable UI micro-interaction helpers.

signal reduced_motion_changed(enabled: bool)
signal haptics_enabled_changed(enabled: bool)

const SETTINGS_PATH := "user://settings.cfg"
const PREFS_SECTION := "prefs"

const DUR_BUTTON_HOVER := 0.12
const DUR_BUTTON_PRESS := 0.10
const DUR_CARD_SELECT := 0.18
const DUR_CARD_MOVE := 0.34
const DUR_TURN_TRANSITION := 0.30
const DUR_MODAL_ENTER := 0.25
const DUR_MODAL_EXIT := 0.18
const DUR_CUSTOM_EXPAND := 0.22
const DUR_BLUFF_REVEAL := 0.60
const DUR_NOTIFICATION_ENTER := 0.22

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


func attach_button_feedback(btn: Control, haptic_ms: int = 8) -> void:
	if btn == null or btn.has_meta("_motion_feedback_bound"):
		return
	btn.set_meta("_motion_feedback_bound", true)
	btn.set_meta("_press_feel_bound", true)
	btn.resized.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
	)
	btn.pivot_offset = btn.size * 0.5

	if not (btn is BaseButton):
		return
	var base := btn as BaseButton
	var is_touch_device := DisplayServer.is_touchscreen_available()

	base.button_down.connect(func() -> void:
		if base.disabled or not btn.is_inside_tree():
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
		if not btn.is_inside_tree():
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
		if base.disabled or is_touch_device or not btn.is_inside_tree():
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
		if not btn.is_inside_tree():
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
	if overlay == null or panel == null:
		return
	overlay.visible = true
	overlay.modulate = Color.WHITE
	panel.pivot_offset = panel.size * 0.5
	var scrim_col := Color.BLACK
	var has_scrim := overlay is ColorRect
	if has_scrim:
		var cr := overlay as ColorRect
		if not cr.has_meta("_base_scrim_a"):
			cr.set_meta("_base_scrim_a", cr.color.a)
		scrim_col = cr.color
		scrim_col.a = float(cr.get_meta("_base_scrim_a"))

	if reduced_motion or not panel.is_inside_tree():
		panel.scale = Vector2.ONE
		panel.modulate = Color.WHITE
		if has_scrim:
			(overlay as ColorRect).color = scrim_col
		return

	_kill_meta_tween(panel, "_modal_tw")
	panel.scale = Vector2(0.95, 0.95)
	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw := panel.create_tween()
	panel.set_meta("_modal_tw", tw)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if has_scrim:
		var cr := overlay as ColorRect
		cr.color = Color(scrim_col.r, scrim_col.g, scrim_col.b, 0.0)
		tw.tween_property(cr, "color:a", scrim_col.a, minf(0.22, enter_dur))
	tw.tween_property(panel, "scale", Vector2.ONE, enter_dur)
	tw.tween_property(panel, "modulate:a", 1.0, minf(0.14, enter_dur))


func close_modal(overlay: CanvasItem, panel: Control, on_closed: Callable = Callable(), exit_dur: float = DUR_MODAL_EXIT) -> void:
	if overlay == null:
		if on_closed.is_valid():
			on_closed.call()
		return
	var has_scrim := overlay is ColorRect
	var base_a := 0.62
	if has_scrim:
		var cr := overlay as ColorRect
		base_a = float(cr.get_meta("_base_scrim_a", cr.color.a))

	if reduced_motion or panel == null or not panel.is_inside_tree() or not overlay.visible:
		overlay.visible = false
		overlay.modulate = Color.WHITE
		if has_scrim:
			var cr := overlay as ColorRect
			cr.color = Color(cr.color.r, cr.color.g, cr.color.b, base_a)
		if panel != null:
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
	if has_scrim:
		tw.tween_property(overlay as ColorRect, "color:a", 0.0, exit_dur)
	tw.tween_property(panel, "scale", Vector2(0.95, 0.95), exit_dur)
	tw.tween_property(panel, "modulate:a", 0.0, minf(0.12, exit_dur))
	tw.chain().tween_callback(func() -> void:
		overlay.visible = false
		overlay.modulate = Color.WHITE
		if has_scrim:
			var cr := overlay as ColorRect
			cr.color = Color(cr.color.r, cr.color.g, cr.color.b, base_a)
		panel.scale = Vector2.ONE
		panel.modulate = Color.WHITE
		if on_closed.is_valid():
			on_closed.call()
	)


func _kill_meta_tween(target: Object, meta_key: String) -> void:
	if target.has_meta(meta_key):
		var old_tw: Variant = target.get_meta(meta_key)
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
