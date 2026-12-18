class_name CardView
extends PanelContainer
## Crisp procedural StyleBox/Vector playing card widget driven by ThemeManager Card Themes.

signal card_pressed(instance_id: int)

const SUIT_GLYPHS: Dictionary = {
	0: "♠",
	1: "♥",
	2: "♦",
	3: "♣",
}

const RAISE_OFFSET_PX := 16.0
const TAP_DRAG_THRESHOLD_PX := 16.0

var instance_id: int = -1
var rank: int = 1
var suit: int = 0
var face_up: bool = true
var selected: bool = false
var interactive: bool = true
var card_size: Vector2 = Vector2(82, 118)

var _body: PanelContainer
var _face_root: Control
var _back_root: Control
var _tl_rank: Label
var _tl_suit: Label
var _center_suit: Label
var _br_suit: Label
var _br_rank: Label
var _back_inner: PanelContainer
var _back_crest: Label
var _tween: Tween
var _press_pos: Vector2 = Vector2.ZERO
var _is_pressing: bool = false
var _built: bool = false


func _ready() -> void:
	_ensure_built()
	mouse_filter = Control.MOUSE_FILTER_PASS
	_apply_layout_geometry()
	refresh_visuals()


func setup(
	p_instance_id: int,
	p_rank: int,
	p_suit: int,
	p_face_up: bool = true,
	p_interactive: bool = true,
	p_card_size: Vector2 = Vector2(82, 118)
) -> void:
	instance_id = p_instance_id
	rank = p_rank
	suit = p_suit
	face_up = p_face_up
	interactive = p_interactive
	card_size = p_card_size
	_ensure_built()
	_apply_layout_geometry()
	refresh_visuals()


func set_selected(is_selected: bool, animate: bool = true) -> void:
	if selected == is_selected:
		return
	selected = is_selected
	_ensure_built()
	refresh_visuals()
	var target_y := 0.0 if (selected and interactive) else _resting_y()
	if animate and is_inside_tree():
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_body, "position:y", target_y, 0.11)
	else:
		_body.position.y = target_y


func refresh_visuals() -> void:
	if not _built:
		return
	var card_theme := ThemeManager.get_card_theme()
	var table_theme := ThemeManager.get_table_theme()

	_face_root.visible = face_up
	_back_root.visible = not face_up

	if face_up:
		var r_txt := CardData.rank_name(rank)
		var s_txt := str(SUIT_GLYPHS.get(suit, "♠"))
		var is_red := (suit == 1 or suit == 2)
		var ink: Color = card_theme["suit_red"] if is_red else card_theme["suit_black"]

		_tl_rank.text = r_txt
		_tl_suit.text = s_txt
		_center_suit.text = s_txt
		_br_suit.text = s_txt
		_br_rank.text = r_txt

		for lbl in [_tl_rank, _tl_suit, _center_suit, _br_suit, _br_rank]:
			lbl.add_theme_color_override("font_color", ink)

		var border_col: Color = table_theme["accent"] if selected else card_theme["card_border"]
		var border_w := 3 if selected else 2
		_body.add_theme_stylebox_override("panel", _make_card_box(card_theme["card_bg"], border_col, border_w))
	else:
		var back_col: Color = card_theme["card_back"]
		var accent_col: Color = card_theme["card_back_accent"]
		_body.add_theme_stylebox_override("panel", _make_card_box(back_col, accent_col, 2))
		_back_inner.add_theme_stylebox_override("panel", _make_card_box(back_col.darkened(0.14), accent_col, 1, 7))
		_back_crest.add_theme_color_override("font_color", accent_col)


func _gui_input(event: InputEvent) -> void:
	if not interactive or not face_up:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_is_pressing = true
			_press_pos = event.global_position
		elif _is_pressing:
			_is_pressing = false
			if event.global_position.distance_to(_press_pos) <= TAP_DRAG_THRESHOLD_PX:
				card_pressed.emit(instance_id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_SORT_CHILDREN:
		if _built and _body != null:
			_body.size = card_size
			_body.position.x = 0.0
			if _tween == null or not _tween.is_valid():
				_body.position.y = 0.0 if (selected and interactive) else _resting_y()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	_body = PanelContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_bottom", 5)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(margin)

	_face_root = Control.new()
	_face_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_face_root)

	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", -3)
	tl_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(tl_box)

	_tl_rank = _make_label(16, HORIZONTAL_ALIGNMENT_LEFT)
	_tl_suit = _make_label(14, HORIZONTAL_ALIGNMENT_LEFT)
	tl_box.add_child(_tl_rank)
	tl_box.add_child(_tl_suit)

	_center_suit = _make_label(34, HORIZONTAL_ALIGNMENT_CENTER)
	_center_suit.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_suit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_face_root.add_child(_center_suit)

	var br_box := VBoxContainer.new()
	br_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	br_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br_box.add_theme_constant_override("separation", -3)
	br_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(br_box)

	_br_suit = _make_label(13, HORIZONTAL_ALIGNMENT_RIGHT)
	_br_rank = _make_label(15, HORIZONTAL_ALIGNMENT_RIGHT)
	br_box.add_child(_br_suit)
	br_box.add_child(_br_rank)

	_back_root = Control.new()
	_back_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_back_root)

	_back_inner = PanelContainer.new()
	_back_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_root.add_child(_back_inner)

	_back_crest = _make_label(26, HORIZONTAL_ALIGNMENT_CENTER)
	_back_crest.text = "✦"
	_back_crest.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_crest.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_back_inner.add_child(_back_crest)


func _apply_layout_geometry() -> void:
	var total_h := card_size.y + (_resting_y())
	custom_minimum_size = Vector2(card_size.x, total_h)
	if _body != null:
		_body.custom_minimum_size = card_size
		_body.size = card_size
		_body.position = Vector2(0.0, 0.0 if (selected and interactive) else _resting_y())


func _resting_y() -> float:
	return RAISE_OFFSET_PX if interactive else 0.0


func _make_label(font_sz: int, align: HorizontalAlignment) -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_card_box(bg: Color, border: Color, border_w: int, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_size = 4
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb
