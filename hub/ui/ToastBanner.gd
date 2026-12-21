class_name ToastBanner
extends PanelContainer
## Unified semantic notification pill for HubMain and BluffTable.
## Supports info (violet), cyan, danger (crimson), and success (green) accents.

const UiIconScene := preload("res://hub/ui/UiIcon.gd")

var _dot: UiIconScene = null
var _label: Label = null
var _tween: Tween = null
var _compact: bool = false
var _last_kind: String = "info"
var _base_y: float = 0.0
var _base_y_captured: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_ensure_ui()
	_base_y = position.y
	_base_y_captured = true


func set_compact(compact: bool) -> void:
	_compact = compact
	if _label != null:
		_label.add_theme_font_size_override("font_size", 12 if compact else 14)


func _ensure_ui() -> void:
	if _label != null:
		return
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad_x := 12 if _compact else 16
	var pad_y := 4 if _compact else 7
	margin.add_theme_constant_override("margin_left", pad_x)
	margin.add_theme_constant_override("margin_right", pad_x)
	margin.add_theme_constant_override("margin_top", pad_y)
	margin.add_theme_constant_override("margin_bottom", pad_y)
	add_child(margin)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 7)
	margin.add_child(hb)

	_dot = UiIconScene.new()
	_dot.configure("dot", Color(0.455, 0.482, 1.0, 1.0), Vector2(7, 7) if _compact else Vector2(8, 8))
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_dot)

	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 12 if _compact else 14)
	var tm := get_node_or_null("/root/ThemeManager")
	if tm != null:
		var semi: Font = tm.call("get_semibold_font")
		if semi != null:
			_label.add_theme_font_override("font", semi)
	hb.add_child(_label)


func show_toast(msg: String, kind: String = "info", hold_sec: float = 2.0) -> void:
	if msg.is_empty():
		return
	_ensure_ui()
	_last_kind = kind
	_label.text = msg
	_apply_semantic_style(kind)

	if not _base_y_captured:
		_base_y = position.y
		_base_y_captured = true

	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null

	visible = true
	pivot_offset = size * 0.5
	var motion := get_node_or_null("/root/Motion")
	var reduced := bool(motion.get("reduced_motion")) if motion != null else false
	var enter_d := float(motion.call("fade_duration", 0.22, 0.08)) if motion != null else 0.22
	var exit_d := float(motion.call("fade_duration", 0.18, 0.08)) if motion != null else 0.18

	if not is_inside_tree():
		modulate = Color.WHITE
		scale = Vector2.ONE
		return

	if reduced:
		modulate = Color(1.0, 1.0, 1.0, 0.0)
		scale = Vector2.ONE
		position.y = _base_y
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0, enter_d)
		_tween.tween_interval(hold_sec)
		_tween.tween_property(self, "modulate:a", 0.0, exit_d)
		_tween.tween_callback(func() -> void: visible = false)
		return

	modulate = Color(1.0, 1.0, 1.0, 0.0)
	scale = Vector2(0.95, 0.95)
	position.y = _base_y + 8.0
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 1.0, enter_d)
	_tween.parallel().tween_property(self, "scale", Vector2.ONE, enter_d)
	_tween.parallel().tween_property(self, "position:y", _base_y, enter_d)
	_tween.tween_interval(hold_sec)
	_tween.tween_property(self, "modulate:a", 0.0, exit_d).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "position:y", _base_y - 4.0, exit_d).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void:
		visible = false
		position.y = _base_y
		scale = Vector2.ONE
	)


func hide_immediate() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
	visible = false
	modulate = Color.WHITE
	scale = Vector2.ONE
	if _base_y_captured:
		position.y = _base_y


func refresh_theme() -> void:
	if _label != null:
		_apply_semantic_style(_last_kind)


func _apply_semantic_style(kind: String) -> void:
	var tm := get_node_or_null("/root/ThemeManager")
	if tm == null:
		return
	var tt: Dictionary = tm.call("get_table_theme")
	var surface: Color = tt["bg_surface"]
	var text_col: Color = tt["text_primary"]
	var accent_col: Color = tt["accent"]
	match kind:
		"danger", "error":
			accent_col = tt.get("crimson", tt["coral"])
		"success":
			accent_col = tt.get("success", tt["accent"])
		"cyan":
			accent_col = tt.get("cyan", tt["accent"])
		_:
			accent_col = tt["accent"]

	var bg: Color = surface.lerp(accent_col, 0.14)
	bg.a = 0.98
	var border_col := Color(accent_col.r, accent_col.g, accent_col.b, 0.50)
	var sb: StyleBoxFlat = tm.call("make_stylebox", bg, border_col, 999, 1, 6, Vector2(0, 2))
	add_theme_stylebox_override("panel", sb)
	if _dot != null:
		_dot.icon_color = accent_col
	if _label != null:
		_label.add_theme_color_override("font_color", text_col)
