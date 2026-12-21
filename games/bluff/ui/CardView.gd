class_name CardView
extends Control
## Procedural playing card widget with spring selection raise, fan tilt, flip reveal, and LIE highlight.

signal card_pressed(instance_id: int)

const SuitIconScene := preload("res://hub/ui/SuitIcon.gd")

const DEFAULT_CARD_SIZE := Vector2(68.0, 96.0)
const COMPACT_CARD_SIZE := Vector2(66.0, 92.0)
const RAISE_OFFSET_PX := 14.0
const SELECTED_Y_PAD := 4.0
const HOVER_LIFT_PX := 5.0
const CORAL_LIE := Color(1.0, 0.361, 0.467, 1.0) # #FF5C77
const INK_ON_CORAL := Color(0.102, 0.024, 0.043, 1.0) # #1A060B

var instance_id: int = -1
var rank: int = 1
var suit: int = 0
var selected: bool = false
var face_down: bool = false
var interactive: bool = true
var is_lying: bool = false
var card_size: Vector2 = DEFAULT_CARD_SIZE
var corner_radius: int = 14
var shadow_size_override: int = -1
var _fan_angle_deg: float = 0.0

var _body: PanelContainer = null
var _face_root: Control = null
var _back_root: Control = null
var _back_inner: PanelContainer = null
var _tl_rank: Label = null
var _tl_suit: SuitIconScene = null
var _center_suit: SuitIconScene = null
var _br_suit: SuitIconScene = null
var _br_rank: Label = null
var _back_crest: Label = null
var _lie_badge: PanelContainer = null
var _lie_badge_lbl: Label = null
var _sel_top_highlight: ColorRect = null

var _press_active: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _hovered: bool = false
var _tween: Tween = null
var _reflow_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_ui()
	_apply_layout_geometry()
	_refresh_visuals()


func setup_from_dict(card_dict: Dictionary, is_interactive: bool = true, is_face_down: bool = false) -> void:
	instance_id = int(card_dict.get("instance_id", -1))
	rank = int(card_dict.get("rank", 1))
	suit = int(card_dict.get("suit", 0))
	interactive = is_interactive
	face_down = is_face_down
	if is_node_ready():
		_apply_layout_geometry()
		_refresh_visuals()


func set_card_data(p_instance_id: int, p_rank: int, p_suit: int) -> void:
	instance_id = p_instance_id
	rank = p_rank
	suit = p_suit
	if is_node_ready():
		_refresh_visuals()


func set_compact_mode(compact: bool) -> void:
	card_size = COMPACT_CARD_SIZE if compact else DEFAULT_CARD_SIZE
	corner_radius = 12 if compact else 13
	if is_node_ready():
		_update_font_scales(compact)
		_apply_layout_geometry()
		_refresh_visuals()


func set_custom_card_size(sz: Vector2, rad: int = 12) -> void:
	card_size = sz
	corner_radius = rad
	if is_node_ready():
		_update_font_scales(sz.y < 94.0)
		_apply_layout_geometry()
		_refresh_visuals()


func set_fan_angle(deg: float) -> void:
	_fan_angle_deg = deg
	if is_node_ready() and _body != null:
		_body.pivot_offset = card_size * 0.5
		_body.rotation_degrees = 0.0 if (selected and interactive) else deg


func set_selected(is_selected: bool, animate: bool = true) -> void:
	if selected == is_selected and animate:
		return
	selected = is_selected
	if not is_node_ready():
		return
	_sync_z_layer()
	_refresh_visuals()
	_apply_body_pose(animate, 0.18, selected)


func set_hovered(is_hov: bool) -> void:
	if not interactive or DisplayServer.is_touchscreen_available():
		return
	if _hovered == is_hov:
		return
	_hovered = is_hov
	if not is_node_ready():
		return
	_sync_z_layer()
	_refresh_visuals()
	if not selected:
		_apply_body_pose(true, 0.12, false)


func _sync_z_layer() -> void:
	# Always keep strict left-to-right sibling order inside HandHBox and never poke over scrims
	z_index = 0
	z_as_relative = true


func _apply_body_pose(animate: bool, base_dur: float, use_back_ease: bool) -> void:
	if _body == null:
		return
	_body.pivot_offset = card_size * 0.5
	var target_y := 0.0
	var target_scale := Vector2.ONE
	var target_rot := _fan_angle_deg
	if interactive:
		if selected:
			target_y = SELECTED_Y_PAD
			target_scale = Vector2.ONE
			target_rot = 0.0
		elif _hovered:
			target_y = _resting_y() + SELECTED_Y_PAD - HOVER_LIFT_PX
			target_scale = Vector2.ONE
			target_rot = _fan_angle_deg * 0.4
		else:
			target_y = _resting_y() + SELECTED_Y_PAD
			target_scale = Vector2.ONE
			target_rot = _fan_angle_deg
	if animate and is_inside_tree():
		var motion := get_node_or_null("/root/Motion")
		var dur := float(motion.call("duration", base_dur)) if motion != null else base_dur
		if _tween != null and _tween.is_valid():
			_tween.kill()
		if dur <= 0.0:
			_body.position.y = target_y
			_body.scale = target_scale
			_body.rotation_degrees = target_rot
			return
		_tween = create_tween()
		_tween.set_parallel(true)
		_tween.set_trans(Tween.TRANS_BACK if use_back_ease else Tween.TRANS_CUBIC)
		_tween.set_ease(Tween.EASE_OUT)
		_tween.tween_property(_body, "position:y", target_y, dur)
		_tween.tween_property(_body, "scale", target_scale, dur)
		_tween.tween_property(_body, "rotation_degrees", target_rot, dur)
	else:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_body.position.y = target_y
		_body.scale = target_scale
		_body.rotation_degrees = target_rot


func animate_to_layout(target_pos: Vector2, target_angle: float, dur: float) -> void:
	_fan_angle_deg = target_angle
	var motion := get_node_or_null("/root/Motion")
	var eff_dur := float(motion.call("duration", dur)) if motion != null else dur
	if _reflow_tween != null and _reflow_tween.is_valid():
		_reflow_tween.kill()
		_reflow_tween = null
	if eff_dur <= 0.0 or not is_inside_tree():
		position = target_pos
		if _body != null:
			_body.pivot_offset = card_size * 0.5
			_body.rotation_degrees = 0.0 if (selected and interactive) else (_fan_angle_deg * 0.4 if _hovered else _fan_angle_deg)
		return
	_reflow_tween = create_tween()
	_reflow_tween.set_parallel(true)
	_reflow_tween.set_trans(Tween.TRANS_CUBIC)
	_reflow_tween.set_ease(Tween.EASE_OUT)
	_reflow_tween.tween_property(self, "position", target_pos, eff_dur)
	if _body != null and not (selected and interactive):
		_body.pivot_offset = card_size * 0.5
		var target_rot := (_fan_angle_deg * 0.4) if _hovered else _fan_angle_deg
		_reflow_tween.tween_property(_body, "rotation_degrees", target_rot, eff_dur)


func get_body_global_center() -> Vector2:
	if _body != null and is_inside_tree():
		return _body.get_global_rect().get_center()
	return get_global_rect().get_center()


func get_body_rotation_degrees() -> float:
	if _body != null:
		return _body.rotation_degrees
	return _fan_angle_deg


func set_face_down(is_down: bool) -> void:
	face_down = is_down
	if is_node_ready():
		_refresh_visuals()


func set_lie_highlight(lying: bool) -> void:
	is_lying = lying
	if is_node_ready():
		_refresh_visuals()


func play_flip_reveal(delay_sec: float = 0.0) -> void:
	if not is_node_ready() or _body == null or not is_inside_tree():
		set_face_down(false)
		return
	_body.pivot_offset = card_size * 0.5
	set_face_down(true)
	_body.scale = Vector2.ONE
	var tw := create_tween()
	if delay_sec > 0.0:
		tw.tween_interval(delay_sec)
	tw.tween_property(_body, "scale:x", 0.02, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: set_face_down(false))
	tw.tween_property(_body, "scale:x", 1.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func apply_theme_colors() -> void:
	if is_node_ready():
		_refresh_visuals()


func _refresh_visuals() -> void:
	var tm := get_node_or_null("/root/ThemeManager")
	var ct: Dictionary = tm.get_card_theme() if tm != null else {
		"card_bg": Color(0.985, 0.982, 0.965, 1.0),
		"card_border": Color(0.84, 0.84, 0.88, 1.0),
		"card_text": Color(0.11, 0.13, 0.18, 1.0),
		"suit_red": Color(0.84, 0.15, 0.21, 1.0),
		"suit_black": Color(0.11, 0.13, 0.18, 1.0),
		"card_back": Color(0.15, 0.24, 0.44, 1.0),
		"card_back_accent": Color(0.45, 0.72, 0.96, 1.0),
	}
	var tt: Dictionary = tm.get_table_theme() if tm != null else {"accent": Color(0.455, 0.482, 1.0, 1.0), "cyan": Color(0.090, 0.784, 0.910, 1.0)}
	var highlight_col: Color = tt.get("cyan", tt["accent"])

	_face_root.visible = not face_down
	_back_root.visible = face_down
	if _lie_badge != null:
		_lie_badge.visible = (not face_down) and is_lying
	if _sel_top_highlight != null:
		_sel_top_highlight.visible = (not face_down) and selected and interactive
		_sel_top_highlight.color = Color(highlight_col.r, highlight_col.g, highlight_col.b, 0.72)

	if face_down:
		_body.add_theme_stylebox_override("panel", _make_card_box(ct["card_back"], ct["card_border"], 1, corner_radius, 8))
		var back_accent: Color = ct["card_back_accent"]
		_back_inner.add_theme_stylebox_override("panel", _make_card_box(Color(back_accent.r, back_accent.g, back_accent.b, 0.14), Color.TRANSPARENT, 0, max(6, corner_radius - 4), 0))
		_back_crest.add_theme_color_override("font_color", back_accent)
		return

	var bg_col: Color = ct["card_bg"]
	var border_col: Color = ct["card_border"]
	var border_w := 1
	var shadow_sz := shadow_size_override if shadow_size_override >= 0 else 10
	if is_lying:
		bg_col = bg_col.lerp(CORAL_LIE, 0.10)
		border_col = CORAL_LIE
		border_w = 2
		shadow_sz = 12
	elif selected and interactive:
		border_col = highlight_col
		border_w = 2
		shadow_sz = 12
	elif _hovered and interactive:
		border_col = border_col.lerp(highlight_col, 0.40)
		border_w = 1
		shadow_sz = 11

	_body.add_theme_stylebox_override("panel", _make_card_box(bg_col, border_col, border_w, corner_radius, shadow_sz))

	var is_red := (suit == 1 or suit == 2)
	var suit_col: Color = ct["suit_red"] if is_red else ct["suit_black"]
	var rank_str := CardData.rank_name(rank)

	_tl_rank.text = rank_str
	_br_rank.text = rank_str
	_tl_suit.suit = suit
	_tl_suit.suit_color = suit_col
	_center_suit.suit = suit
	_center_suit.suit_color = suit_col
	_br_suit.suit = suit
	_br_suit.suit_color = suit_col

	_tl_rank.add_theme_color_override("font_color", suit_col)
	_br_rank.add_theme_color_override("font_color", suit_col)


func _on_body_gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_press_active = true
			_press_pos = mb.global_position
		elif _press_active:
			_press_active = false
			if mb.global_position.distance_to(_press_pos) <= 18.0:
				card_pressed.emit(instance_id)


func _build_ui() -> void:
	var tm := get_node_or_null("/root/ThemeManager")
	var bold_font: Font = tm.get_bold_font() if tm != null else null
	var semi_font: Font = tm.get_semibold_font() if tm != null else null

	_body = PanelContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_body.gui_input.connect(_on_body_gui_input)
	_body.mouse_entered.connect(func() -> void: set_hovered(true))
	_body.mouse_exited.connect(func() -> void: set_hovered(false))
	add_child(_body)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_bottom", 4)
	_body.add_child(margin)

	_face_root = Control.new()
	_face_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_face_root)

	var tl_box := VBoxContainer.new()
	tl_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl_box.add_theme_constant_override("separation", 0)
	tl_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(tl_box)

	_tl_rank = _make_label(16, HORIZONTAL_ALIGNMENT_CENTER, bold_font)
	_tl_suit = SuitIconScene.new()
	_tl_suit.custom_minimum_size = Vector2(12, 12)
	_tl_suit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tl_box.add_child(_tl_rank)
	tl_box.add_child(_tl_suit)

	var center_holder := CenterContainer.new()
	center_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(center_holder)
	_center_suit = SuitIconScene.new()
	_center_suit.custom_minimum_size = Vector2(26, 26)
	center_holder.add_child(_center_suit)

	var br_box := VBoxContainer.new()
	br_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	br_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br_box.add_theme_constant_override("separation", 0)
	br_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(br_box)

	_br_suit = SuitIconScene.new()
	_br_suit.custom_minimum_size = Vector2(10, 10)
	_br_suit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_br_rank = _make_label(13, HORIZONTAL_ALIGNMENT_CENTER, bold_font)
	br_box.add_child(_br_suit)
	br_box.add_child(_br_rank)

	_lie_badge = PanelContainer.new()
	_lie_badge.visible = false
	_lie_badge.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_lie_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lie_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lie_badge.add_theme_stylebox_override("panel", _make_card_box(Color(1.0, 0.220, 0.404, 1.0), Color.TRANSPARENT, 0, 999, 2))
	var lie_pad := MarginContainer.new()
	lie_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lie_pad.add_theme_constant_override("margin_left", 5)
	lie_pad.add_theme_constant_override("margin_right", 5)
	lie_pad.add_theme_constant_override("margin_top", 1)
	lie_pad.add_theme_constant_override("margin_bottom", 1)
	_lie_badge.add_child(lie_pad)
	_lie_badge_lbl = _make_label(9, HORIZONTAL_ALIGNMENT_CENTER, bold_font)
	_lie_badge_lbl.text = "LIE"
	_lie_badge_lbl.add_theme_color_override("font_color", Color.WHITE)
	lie_pad.add_child(_lie_badge_lbl)
	_face_root.add_child(_lie_badge)

	_sel_top_highlight = ColorRect.new()
	_sel_top_highlight.visible = false
	_sel_top_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sel_top_highlight.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_sel_top_highlight.offset_left = 8.0
	_sel_top_highlight.offset_right = -8.0
	_sel_top_highlight.offset_top = 0.0
	_sel_top_highlight.offset_bottom = 2.0
	_face_root.add_child(_sel_top_highlight)

	_back_root = Control.new()
	_back_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_back_root)

	_back_inner = PanelContainer.new()
	_back_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_root.add_child(_back_inner)

	_back_crest = _make_label(26, HORIZONTAL_ALIGNMENT_CENTER, bold_font)
	_back_crest.text = "✦"
	_back_crest.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_crest.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_back_inner.add_child(_back_crest)


func _update_font_scales(compact: bool) -> void:
	if _tl_rank == null:
		return
	_tl_rank.add_theme_font_size_override("font_size", 15 if compact else 16)
	_br_rank.add_theme_font_size_override("font_size", 12 if compact else 13)
	if _tl_suit != null:
		_tl_suit.custom_minimum_size = Vector2(11, 11) if compact else Vector2(12, 12)
	if _br_suit != null:
		_br_suit.custom_minimum_size = Vector2(9, 9) if compact else Vector2(10, 10)
	if _center_suit != null:
		_center_suit.custom_minimum_size = Vector2(23, 23) if compact else Vector2(26, 26)


func _apply_layout_geometry() -> void:
	var pad_h := (_resting_y() + SELECTED_Y_PAD) if interactive else 0.0
	var total_h := card_size.y + pad_h
	custom_minimum_size = Vector2(card_size.x, total_h)
	size = custom_minimum_size
	if _body != null:
		_body.custom_minimum_size = card_size
		_body.size = card_size
		_body.pivot_offset = card_size * 0.5
		_body.position = Vector2(0.0, (SELECTED_Y_PAD if selected else (_resting_y() + SELECTED_Y_PAD - (HOVER_LIFT_PX if _hovered else 0.0))) if interactive else 0.0)
		_body.scale = Vector2.ONE
		_body.rotation_degrees = 0.0 if (selected and interactive) else (_fan_angle_deg * 0.4 if (_hovered and interactive) else _fan_angle_deg)
	_sync_z_layer()


func _resting_y() -> float:
	return RAISE_OFFSET_PX if interactive else 0.0


func _make_label(font_sz: int, align: HorizontalAlignment, font_override: Font = null) -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_sz)
	if font_override != null:
		lbl.add_theme_font_override("font", font_override)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_card_box(bg: Color, border: Color, border_w: int, radius: int = 14, shadow_sz: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	if shadow_sz > 0:
		sb.shadow_size = shadow_sz
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
		sb.shadow_offset = Vector2(0.0, 3.0)
	return sb
