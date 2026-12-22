class_name ToastBanner
extends PanelContainer
## Sleek floating notification pill with tinted circular SVG icon badge & specular top rim.
## Supports info (violet), cyan, danger (crimson), and success (green) accents.

const UiIconScene := preload("res://hub/ui/UiIcon.gd")

var _icon_badge: PanelContainer = null
var _icon: UiIconScene = null
var _label: Label = null
var _rim_overlay: ColorRect = null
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
		_label.add_theme_font_size_override("font_size", 12 if compact else 13)
	if _icon_badge != null:
		var bsz := 20 if compact else 22
		_icon_badge.custom_minimum_size = Vector2(bsz, bsz)


func set_top_position(top_px: float) -> void:
	offset_top = top_px
	offset_bottom = top_px + (34.0 if _compact else 38.0)
	_base_y = top_px
	_base_y_captured = true
	if _tween == null or not _tween.is_valid():
		position.y = top_px


func _ensure_ui() -> void:
	if _label != null:
		return
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad_l := 8 if _compact else 10
	var pad_r := 14 if _compact else 16
	var pad_y := 6 if _compact else 7
	margin.add_theme_constant_override("margin_left", pad_l)
	margin.add_theme_constant_override("margin_right", pad_r)
	margin.add_theme_constant_override("margin_top", pad_y)
	margin.add_theme_constant_override("margin_bottom", pad_y)
	add_child(margin)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	margin.add_child(hb)

	var bsz := 20 if _compact else 22
	_icon_badge = PanelContainer.new()
	_icon_badge.custom_minimum_size = Vector2(bsz, bsz)
	_icon_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_badge.add_child(cc)
	_icon = UiIconScene.new()
	_icon.configure("dot", Color("#FF5A36"), Vector2(11, 11))
	cc.add_child(_icon)
	hb.add_child(_icon_badge)

	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 12 if _compact else 13)
	var tm := get_node_or_null("/root/ThemeManager")
	if tm != null:
		var semi: Font = tm.call("get_semibold_font")
		if semi != null:
			_label.add_theme_font_override("font", semi)
		_rim_overlay = tm.call("attach_specular_rim", self, 999, 0.18, 0.03)
	hb.add_child(_label)


func show_toast(msg: String, kind: String = "info", hold_sec: float = 2.0) -> void:
	if msg.is_empty():
		return
	_ensure_ui()
	_last_kind = kind
	_label.text = msg
	_apply_semantic_style(kind, msg)

	if not _base_y_captured:
		_base_y = offset_top if anchor_top < 0.1 else position.y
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
	scale = Vector2(0.94, 0.94)
	position.y = _base_y - 6.0
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 1.0, enter_d)
	_tween.parallel().tween_property(self, "scale", Vector2.ONE, enter_d)
	_tween.parallel().tween_property(self, "position:y", _base_y, enter_d)
	_tween.tween_interval(hold_sec)
	_tween.tween_property(self, "modulate:a", 0.0, exit_d).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "position:y", _base_y - 6.0, exit_d).set_ease(Tween.EASE_IN)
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
		_apply_semantic_style(_last_kind, _label.text)


func _apply_semantic_style(kind: String, msg: String = "") -> void:
	var tm := get_node_or_null("/root/ThemeManager")
	if tm == null:
		return
	var tt: Dictionary = tm.call("get_table_theme")
	var is_light := bool(tt.get("is_light", false))
	var surface: Color = tt.get("surface_elevated", tt["bg_surface"])
	var border_col: Color = tt.get("border", Color.TRANSPARENT)
	var text_col: Color = tt["text_primary"]
	var accent_col: Color = tt["accent"]
	var glyph := "dot"
	match kind:
		"danger", "error":
			accent_col = tt.get("error", Color("#E03E52"))
			glyph = "close"
		"warning":
			accent_col = tt.get("warning", Color("#F5A623"))
			glyph = "dot"
		"success":
			accent_col = tt.get("success", Color("#2EC27E"))
			glyph = "check"
		"cyan":
			accent_col = tt.get("accent", tt["primary_btn"])
			glyph = "copy" if msg.to_lower().begins_with("copied") else "lock"
		_:
			accent_col = tt.get("primary_btn", tt["accent"]) if is_light else tt["accent"]
			glyph = "cards" if msg.to_lower().contains("coming") else "wifi" if msg.to_lower().contains("room") else "check"

	# Borderless elevated floating pill on dark themes; subtle border on Light Theme for clear edge separation
	var bg: Color = surface.lerp(accent_col, 0.10 if is_light else 0.12)
	bg.a = 0.98
	var sb_border := border_col if is_light else Color.TRANSPARENT
	var sb_bw := 1 if is_light else 0
	var sb: StyleBoxFlat = tm.call("make_stylebox", bg, sb_border, 999, sb_bw, 12, Vector2(0, 4))
	add_theme_stylebox_override("panel", sb)
	if _icon_badge != null:
		var badge_fill := Color(accent_col.r, accent_col.g, accent_col.b, 0.20)
		var badge_sb: StyleBoxFlat = tm.call("make_stylebox", badge_fill, Color.TRANSPARENT, 999, 0, 0)
		_icon_badge.add_theme_stylebox_override("panel", badge_sb)
	if _icon != null:
		var icon_col := accent_col.darkened(0.25) if (is_light and accent_col.get_luminance() > 0.50) else accent_col
		_icon.configure(glyph, icon_col, Vector2(11, 11))
	if _label != null:
		_label.add_theme_color_override("font_color", text_col)
