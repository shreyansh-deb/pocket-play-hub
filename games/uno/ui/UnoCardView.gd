class_name UnoCardView
extends BaseCardView
## Official Mattel-style UNO & No Mercy card widget extending BaseCardView: inherits shared
## headstock shader, material caching, grounded lift/contact shadows, disabled scrim, and scroll-safe
## touch input while rendering Pantone colors, crisp 1.5-2px printed drop shadows, 6/9 underlines, and UNO backs.

const OVAL_FACE_TEX := preload("res://games/uno/assets/cards/oval_face.svg")
const OVAL_WILD_QUAD_TEX := preload("res://games/uno/assets/cards/oval_wild_quadrant.svg")
const OVAL_DARK_WILD_QUAD_TEX := preload("res://games/uno/assets/cards/oval_dark_wild_quadrant.svg")
const WILD_MINI_TEX := preload("res://games/uno/assets/cards/wild_quadrant_mini.svg")
const WILD_DARK_MINI_TEX := preload("res://games/uno/assets/cards/wild_dark_quadrant_mini.svg")
const ROULETTE_MINI_TEX := preload("res://games/uno/assets/cards/wild_roulette_mini.svg")
const UNO_BACK_EMBLEM_TEX := preload("res://games/uno/assets/cards/uno_back_emblem.svg")
const ACTION_SKIP_TEX := preload("res://games/uno/assets/cards/action_skip.svg")
const ACTION_REVERSE_TEX := preload("res://games/uno/assets/cards/action_reverse.svg")
const ACTION_SKIP_EVERYONE_TEX := preload("res://games/uno/assets/cards/action_skip_everyone.svg")
const ACTION_DISCARD_ALL_TEX := preload("res://games/uno/assets/cards/action_discard_all.svg")
const ACTION_FLIP_TEX := preload("res://games/uno/assets/cards/action_flip.svg")
const DRAW_ONE_BASE_TEX := preload("res://games/uno/assets/cards/action_draw_one_base.svg")
const DRAW_ONE_FILL_TEX := preload("res://games/uno/assets/cards/action_draw_one_fill.svg")
const DRAW_TWO_BASE_TEX := preload("res://games/uno/assets/cards/action_draw_two_base.svg")
const DRAW_TWO_FILL_TEX := preload("res://games/uno/assets/cards/action_draw_two_fill.svg")
const DRAW_FOUR_COL_BASE_TEX := preload("res://games/uno/assets/cards/action_draw_four_col_base.svg")
const DRAW_FOUR_COL_FILL_TEX := preload("res://games/uno/assets/cards/action_draw_four_col_fill.svg")
const DRAW_FIVE_BASE_TEX := preload("res://games/uno/assets/cards/action_draw_five_base.svg")
const DRAW_FIVE_FILL_TEX := preload("res://games/uno/assets/cards/action_draw_five_fill.svg")
const WILD_DRAW_TWO_TEX := preload("res://games/uno/assets/cards/wild_draw_two.svg")
const WILD_DRAW_FOUR_TEX := preload("res://games/uno/assets/cards/wild_draw_four.svg")
const WILD_REV_FOUR_TEX := preload("res://games/uno/assets/cards/wild_reverse_four.svg")
const WILD_DRAW_SIX_TEX := preload("res://games/uno/assets/cards/wild_draw_six_cards.svg")
const WILD_DRAW_TEN_TEX := preload("res://games/uno/assets/cards/wild_draw_ten_cards.svg")
const WILD_ROULETTE_TEX := preload("res://games/uno/assets/cards/wild_roulette.svg")
const WILD_DRAW_COLOR_TEX := preload("res://games/uno/assets/cards/wild_draw_color.svg")
const WILD_LIARS_MASK_TEX := preload("res://games/uno/assets/cards/wild_liars_mask.svg")
const NUM_ZERO_TEX := preload("res://games/uno/assets/cards/num_zero.svg")
const NUM_ONE_TEX := preload("res://games/uno/assets/cards/num_one.svg")
const NUM_TWO_TEX := preload("res://games/uno/assets/cards/num_two.svg")
const NUM_THREE_TEX := preload("res://games/uno/assets/cards/num_three.svg")
const NUM_FOUR_TEX := preload("res://games/uno/assets/cards/num_four.svg")
const NUM_FIVE_TEX := preload("res://games/uno/assets/cards/num_five.svg")
const NUM_SIX_TEX := preload("res://games/uno/assets/cards/num_six.svg")
const NUM_SEVEN_TEX := preload("res://games/uno/assets/cards/num_seven.svg")
const NUM_EIGHT_TEX := preload("res://games/uno/assets/cards/num_eight.svg")
const NUM_NINE_TEX := preload("res://games/uno/assets/cards/num_nine.svg")
const NUM_TEXTURES := [
	NUM_ZERO_TEX, NUM_ONE_TEX, NUM_TWO_TEX, NUM_THREE_TEX, NUM_FOUR_TEX,
	NUM_FIVE_TEX, NUM_SIX_TEX, NUM_SEVEN_TEX, NUM_EIGHT_TEX, NUM_NINE_TEX,
]
const UNDERLINE_BAR_TEX := preload("res://games/uno/assets/cards/underline_bar.svg")

const UNO_DEFAULT_SIZE := Vector2(68.0, 95.0)
const UNO_COMPACT_SIZE := Vector2(65.0, 91.0)
const PLAY_LIFT_PX := 14.0
const TOP_PAD_PX := 6.0

const IVORY_RIM := Color("#FFFDF9")
const DARK_CHARCOAL_RIM := Color("#181A20")
const DARK_INNER_HAIRLINE := Color(1.0, 1.0, 1.0, 0.22)
const LIGHT_INNER_HAIRLINE := Color(0.0, 0.0, 0.0, 0.14)
const UNO_RED := Color("#D72600")
const UNO_BLUE := Color("#0956BF")
const UNO_GREEN := Color("#379711")
const UNO_YELLOW := Color("#ECD407")
const UNO_BLACK := Color("#141416")
const HARD_SHADOW_INK := Color(0.078, 0.078, 0.086, 0.94)
const CARD_BACK_FILL := UNO_BLACK

var card_color: int = UnoCardData.CardColor.RED
var card_value: int = UnoCardData.CardValue.ZERO
var card_side: int = UnoCardData.DeckSide.LIGHT
var flip_blank_side: int = -1
var stack_highlight: bool = false
var _side_flip_tween: Tween = null
var _stack_badge: PanelContainer = null
var _stack_badge_lbl: Label = null

var _oval_rect: TextureRect = null
var _center_label_shadow: Label = null
var _center_label: Label = null
var _center_num_svg_sh: TextureRect = null
var _center_num_svg: TextureRect = null
var _center_underline_shadow: TextureRect = null
var _center_underline: TextureRect = null
var _center_icon_shadow: TextureRect = null
var _center_icon: TextureRect = null
var _tl_corner: Control = null
var _tl_label_shadow: Label = null
var _tl_label: Label = null
var _tl_num_svg_sh: TextureRect = null
var _tl_num_svg: TextureRect = null
var _tl_underline_shadow: TextureRect = null
var _tl_underline: TextureRect = null
var _tl_wild_dot_shadow: TextureRect = null
var _tl_wild_dot: TextureRect = null
var _br_corner: Control = null
var _br_label_shadow: Label = null
var _br_label: Label = null
var _br_num_svg_sh: TextureRect = null
var _br_num_svg: TextureRect = null
var _br_underline_shadow: TextureRect = null
var _br_underline: TextureRect = null
var _br_wild_dot_shadow: TextureRect = null
var _br_wild_dot: TextureRect = null
var _back_oval: TextureRect = null
var _back_logo: Label = null


func _init() -> void:
	card_size = UNO_DEFAULT_SIZE


func _top_lift_y() -> float:
	if selected:
		return 1.0
	return TOP_PAD_PX


func _target_body_y() -> float:
	if not interactive:
		return 0.0
	var base_y := _resting_y() + TOP_PAD_PX
	if selected:
		return 1.0
	if playable:
		return TOP_PAD_PX
	if _hovered:
		return base_y - HOVER_LIFT_PX
	return base_y


func _is_long_press_allowed() -> bool:
	return interactive and not face_down


func _infer_side(p_color: int, p_value: int, explicit_side: int) -> int:
	if explicit_side == UnoCardData.DeckSide.DARK or explicit_side == UnoCardData.DeckSide.LIGHT:
		return explicit_side
	if UnoCardData.is_dark_color(p_color) or p_value == UnoCardData.CardValue.DRAW_FIVE or p_value == UnoCardData.CardValue.WILD_DRAW_COLOR:
		return UnoCardData.DeckSide.DARK
	return UnoCardData.DeckSide.LIGHT


func setup_from_dict(d: Dictionary, p_interactive: bool = true, p_face_down: bool = false) -> void:
	instance_id = int(d.get("instance_id", -1))
	card_color = int(d.get("color", UnoCardData.CardColor.RED))
	card_value = int(d.get("value", UnoCardData.CardValue.ZERO))
	var raw_side := int(d.get("side", -1))
	card_side = _infer_side(card_color, card_value, raw_side)
	flip_blank_side = -1
	interactive = p_interactive
	face_down = p_face_down
	if is_node_ready():
		_apply_layout_geometry()
		_refresh_visuals()


func set_flip_blank_back(opp_side: int) -> void:
	if flip_blank_side == opp_side and not face_down:
		return
	flip_blank_side = opp_side
	face_down = false
	if is_node_ready():
		_refresh_visuals()


func clear_flip_blank_back() -> void:
	if flip_blank_side == -1:
		return
	flip_blank_side = -1
	if is_node_ready():
		_refresh_visuals()


func set_stack_highlight(enabled: bool) -> void:
	if stack_highlight == enabled:
		return
	stack_highlight = enabled
	if is_node_ready():
		_refresh_visuals()


func set_card_data(p_id: int, p_color: int, p_value: int, p_side: int = -1) -> void:
	var next_side := _infer_side(p_color, p_value, p_side)
	var changed_blank := (flip_blank_side != -1)
	flip_blank_side = -1
	if not changed_blank and instance_id == p_id and card_color == p_color and card_value == p_value and card_side == next_side:
		return
	instance_id = p_id
	card_color = p_color
	card_value = p_value
	card_side = next_side
	if is_node_ready():
		_refresh_visuals()


func set_card_side(p_side: int) -> void:
	if card_side == p_side:
		return
	card_side = p_side
	if is_node_ready():
		_refresh_visuals()


func is_side_flipping() -> bool:
	return _side_flip_tween != null and _side_flip_tween.is_valid()


func animate_flip_side(target_side: int, target_color: int, target_value: int, dur: float = 0.35, reduced: bool = false) -> void:
	if _side_flip_tween != null and _side_flip_tween.is_valid():
		_side_flip_tween.kill()
	if reduced or dur <= 0.01 or _body == null or not is_inside_tree():
		if _body != null:
			_body.scale.x = 1.0
		set_card_data(instance_id, target_color, target_value, target_side)
		return
	_body.pivot_offset = card_size * 0.5
	_body.scale.x = 1.0
	var half := dur * 0.5
	_side_flip_tween = create_tween()
	_side_flip_tween.tween_property(_body, "scale:x", 0.0, half).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_side_flip_tween.tween_callback(func() -> void:
		if is_instance_valid(self):
			set_card_data(instance_id, target_color, target_value, target_side)
	)
	_side_flip_tween.tween_property(_body, "scale:x", 1.0, half).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_legal_state(is_legal: bool, should_dim: bool, animate: bool = true) -> void:
	set_playable(is_legal, should_dim, animate)


func _build_card_content() -> void:
	var tm := get_node_or_null("/root/ThemeManager")
	var bold: Font = tm.call("get_bold_font") if tm != null else null

	_oval_rect = TextureRect.new()
	_oval_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_oval_rect.texture = OVAL_FACE_TEX
	_oval_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_oval_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_oval_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face_root.add_child(_oval_rect)

	_center_icon_shadow = TextureRect.new()
	_center_icon_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_icon_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_icon_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_center_icon_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_center_icon_shadow.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_face_root.add_child(_center_icon_shadow)

	_center_icon = TextureRect.new()
	_center_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_center_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face_root.add_child(_center_icon)

	_center_num_svg_sh = TextureRect.new()
	_center_num_svg_sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_num_svg_sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_num_svg_sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_center_num_svg_sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_center_num_svg_sh.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_center_num_svg_sh.visible = false
	_face_root.add_child(_center_num_svg_sh)

	_center_label_shadow = Label.new()
	_center_label_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_label_shadow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label_shadow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if bold != null:
		_center_label_shadow.add_theme_font_override("font", bold)
	_center_label_shadow.add_theme_color_override("font_color", Color(0.08, 0.08, 0.09, 0.88))
	_center_label_shadow.add_theme_constant_override("outline_size", 0)
	_face_root.add_child(_center_label_shadow)

	_center_underline_shadow = TextureRect.new()
	_center_underline_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_underline_shadow.texture = UNDERLINE_BAR_TEX
	_center_underline_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_underline_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_center_underline_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_center_underline_shadow.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_center_underline_shadow.visible = false
	_face_root.add_child(_center_underline_shadow)

	_center_num_svg = TextureRect.new()
	_center_num_svg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_num_svg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_num_svg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_center_num_svg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_center_num_svg.visible = false
	_face_root.add_child(_center_num_svg)

	_center_label = Label.new()
	_center_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if bold != null:
		_center_label.add_theme_font_override("font", bold)
	_center_label.add_theme_constant_override("outline_size", 0)
	_face_root.add_child(_center_label)

	_center_underline = TextureRect.new()
	_center_underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_underline.texture = UNDERLINE_BAR_TEX
	_center_underline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_underline.stretch_mode = TextureRect.STRETCH_SCALE
	_center_underline.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_center_underline.visible = false
	_face_root.add_child(_center_underline)

	_tl_corner = Control.new()
	_tl_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(_tl_corner)

	_tl_num_svg_sh = TextureRect.new()
	_tl_num_svg_sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_num_svg_sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tl_num_svg_sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tl_num_svg_sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tl_num_svg_sh.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_tl_num_svg_sh.visible = false
	_tl_corner.add_child(_tl_num_svg_sh)

	_tl_label_shadow = Label.new()
	_tl_label_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_label_shadow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tl_label_shadow.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if bold != null:
		_tl_label_shadow.add_theme_font_override("font", bold)
	_tl_label_shadow.add_theme_color_override("font_color", Color(0.08, 0.08, 0.09, 0.88))
	_tl_label_shadow.add_theme_constant_override("outline_size", 0)
	_tl_corner.add_child(_tl_label_shadow)

	_tl_underline_shadow = TextureRect.new()
	_tl_underline_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_underline_shadow.texture = UNDERLINE_BAR_TEX
	_tl_underline_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tl_underline_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_tl_underline_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tl_underline_shadow.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_tl_underline_shadow.visible = false
	_tl_corner.add_child(_tl_underline_shadow)

	_tl_num_svg = TextureRect.new()
	_tl_num_svg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_num_svg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tl_num_svg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tl_num_svg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tl_num_svg.modulate = IVORY_RIM
	_tl_num_svg.visible = false
	_tl_corner.add_child(_tl_num_svg)

	_tl_label = Label.new()
	_tl_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tl_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if bold != null:
		_tl_label.add_theme_font_override("font", bold)
	_tl_label.add_theme_color_override("font_color", IVORY_RIM)
	_tl_label.add_theme_constant_override("outline_size", 0)
	_tl_corner.add_child(_tl_label)

	_tl_underline = TextureRect.new()
	_tl_underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_underline.texture = UNDERLINE_BAR_TEX
	_tl_underline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tl_underline.stretch_mode = TextureRect.STRETCH_SCALE
	_tl_underline.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tl_underline.modulate = IVORY_RIM
	_tl_underline.visible = false
	_tl_corner.add_child(_tl_underline)

	_tl_wild_dot_shadow = TextureRect.new()
	_tl_wild_dot_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_wild_dot_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tl_wild_dot_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tl_wild_dot_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tl_wild_dot_shadow.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_tl_wild_dot_shadow.visible = false
	_tl_corner.add_child(_tl_wild_dot_shadow)

	_tl_wild_dot = TextureRect.new()
	_tl_wild_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_wild_dot.texture = WILD_MINI_TEX
	_tl_wild_dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tl_wild_dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tl_wild_dot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tl_wild_dot.visible = false
	_tl_corner.add_child(_tl_wild_dot)

	_br_corner = Control.new()
	_br_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_corner.rotation_degrees = 180.0
	_face_root.add_child(_br_corner)

	_br_num_svg_sh = TextureRect.new()
	_br_num_svg_sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_num_svg_sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_br_num_svg_sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_br_num_svg_sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_br_num_svg_sh.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_br_num_svg_sh.visible = false
	_br_corner.add_child(_br_num_svg_sh)

	_br_label_shadow = Label.new()
	_br_label_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_label_shadow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_br_label_shadow.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if bold != null:
		_br_label_shadow.add_theme_font_override("font", bold)
	_br_label_shadow.add_theme_color_override("font_color", Color(0.08, 0.08, 0.09, 0.88))
	_br_label_shadow.add_theme_constant_override("outline_size", 0)
	_br_corner.add_child(_br_label_shadow)

	_br_underline_shadow = TextureRect.new()
	_br_underline_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_underline_shadow.texture = UNDERLINE_BAR_TEX
	_br_underline_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_br_underline_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_br_underline_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_br_underline_shadow.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_br_underline_shadow.visible = false
	_br_corner.add_child(_br_underline_shadow)

	_br_num_svg = TextureRect.new()
	_br_num_svg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_num_svg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_br_num_svg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_br_num_svg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_br_num_svg.modulate = IVORY_RIM
	_br_num_svg.visible = false
	_br_corner.add_child(_br_num_svg)

	_br_label = Label.new()
	_br_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_br_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if bold != null:
		_br_label.add_theme_font_override("font", bold)
	_br_label.add_theme_color_override("font_color", IVORY_RIM)
	_br_label.add_theme_constant_override("outline_size", 0)
	_br_corner.add_child(_br_label)

	_br_underline = TextureRect.new()
	_br_underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_underline.texture = UNDERLINE_BAR_TEX
	_br_underline.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_br_underline.stretch_mode = TextureRect.STRETCH_SCALE
	_br_underline.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_br_underline.modulate = IVORY_RIM
	_br_underline.visible = false
	_br_corner.add_child(_br_underline)

	_br_wild_dot_shadow = TextureRect.new()
	_br_wild_dot_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_wild_dot_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_br_wild_dot_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_br_wild_dot_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_br_wild_dot_shadow.modulate = Color(0.08, 0.08, 0.09, 0.88)
	_br_wild_dot_shadow.visible = false
	_br_corner.add_child(_br_wild_dot_shadow)

	_br_wild_dot = TextureRect.new()
	_br_wild_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_wild_dot.texture = WILD_MINI_TEX
	_br_wild_dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_br_wild_dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_br_wild_dot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_br_wild_dot.visible = false
	_br_corner.add_child(_br_wild_dot)

	_back_oval = TextureRect.new()
	_back_oval.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_oval.texture = UNO_BACK_EMBLEM_TEX
	_back_oval.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back_oval.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_back_oval.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_back_root.add_child(_back_oval)

	_back_logo = Label.new()
	_back_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_logo.visible = false
	_back_root.add_child(_back_logo)

	_stack_badge = PanelContainer.new()
	_stack_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack_badge.visible = false
	var st_sb := StyleBoxFlat.new()
	st_sb.bg_color = Color("#FF5A36")
	st_sb.border_color = Color("#FFFDF9")
	st_sb.set_border_width_all(1)
	st_sb.set_corner_radius_all(999)
	st_sb.content_margin_left = 4
	st_sb.content_margin_right = 4
	st_sb.content_margin_top = 1
	st_sb.content_margin_bottom = 1
	_stack_badge.add_theme_stylebox_override("panel", st_sb)
	_stack_badge_lbl = Label.new()
	_stack_badge_lbl.text = "+STACK"
	_stack_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stack_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if bold != null:
		_stack_badge_lbl.add_theme_font_override("font", bold)
	_stack_badge_lbl.add_theme_color_override("font_color", Color("#FFFDF9"))
	_stack_badge_lbl.add_theme_font_size_override("font_size", 7)
	_stack_badge.add_child(_stack_badge_lbl)
	_face_root.add_child(_stack_badge)


func _layout_card_content() -> void:
	var s := card_size.x / 68.0
	var bw := clampf(card_size.x * 0.070, 4.0, 9.0)
	var is_yellow := (card_color == UnoCardData.CardColor.YELLOW)

	# Tilted white oval ring sized cleanly inside the ~7% printed outer margin
	var oval_w := card_size.x - bw * 2.0 - 1.5 * s
	var oval_h := card_size.y * 0.80
	_oval_rect.size = Vector2(oval_w, oval_h)
	_oval_rect.position = (card_size - _oval_rect.size) * 0.5

	# Tight hard black Mattel drop shadow (~2px normal, ~2.5px on Yellow)
	var sh_off := Vector2(2.4 * s, 2.6 * s) if is_yellow else Vector2(1.9 * s, 2.1 * s)
	_center_label.size = card_size
	_center_label.position = Vector2.ZERO
	_center_label_shadow.size = card_size
	_center_label_shadow.position = sh_off

	var num_dim := 44.0 * s
	_center_num_svg.size = Vector2(num_dim, num_dim)
	_center_num_svg.position = Vector2((card_size.x - num_dim) * 0.5, (card_size.y - num_dim) * 0.5 - 2.2 * s)
	_center_num_svg_sh.size = _center_num_svg.size
	_center_num_svg_sh.position = _center_num_svg.position + sh_off

	# ~75% of curvy digit width with clear >=3.5px vertical gap below glyph baseline
	var u_w := 17.5 * s
	var u_h := maxf(2.6, 3.2 * s)
	_center_underline.size = Vector2(u_w, u_h)
	_center_underline.position = Vector2((card_size.x - u_w) * 0.5, card_size.y * 0.5 + 14.0 * s)
	_center_underline_shadow.size = _center_underline.size
	_center_underline_shadow.position = _center_underline.position + Vector2(1.6 * s, 1.8 * s)

	var c_box := Vector2(24.0 * s, 22.0 * s)
	var c_sh := Vector2(1.4 * s, 1.5 * s) if is_yellow else Vector2(1.1 * s, 1.3 * s)
	_tl_corner.size = c_box
	_tl_corner.position = Vector2(bw + 1.8 * s, bw + 0.8 * s)

	_br_corner.size = c_box
	_br_corner.pivot_offset = c_box * 0.5
	_br_corner.position = Vector2(card_size.x - bw - 1.8 * s - c_box.x, card_size.y - bw - 0.8 * s - c_box.y)

	for pair in [
		[_tl_label, _tl_label_shadow, _tl_underline, _tl_underline_shadow, _tl_wild_dot, _tl_wild_dot_shadow, _tl_num_svg, _tl_num_svg_sh],
		[_br_label, _br_label_shadow, _br_underline, _br_underline_shadow, _br_wild_dot, _br_wild_dot_shadow, _br_num_svg, _br_num_svg_sh]
	]:
		var lbl: Label = pair[0]
		var lbl_sh: Label = pair[1]
		var ul: TextureRect = pair[2]
		var ul_sh: TextureRect = pair[3]
		var ic: TextureRect = pair[4]
		var ic_sh: TextureRect = pair[5]
		var nsvg: TextureRect = pair[6]
		var nsvg_sh: TextureRect = pair[7]
		lbl.size = c_box
		lbl.position = Vector2.ZERO
		lbl_sh.size = c_box
		lbl_sh.position = c_sh
		var cn_dim := 14.5 * s
		nsvg.size = Vector2(cn_dim, cn_dim)
		nsvg.position = Vector2(0.5 * s, -0.2 * s)
		nsvg_sh.size = nsvg.size
		nsvg_sh.position = nsvg.position + c_sh
		var cu_w := 6.6 * s
		var cu_h := maxf(1.8, 2.2 * s)
		ul.size = Vector2(cu_w, cu_h)
		ul.position = Vector2(0.5 * s + (cn_dim - cu_w) * 0.5, 14.0 * s)
		ul_sh.size = ul.size
		ul_sh.position = ul.position + Vector2(0.9 * s, 1.1 * s)
		var mini_dim := clampf(12.2 * s, 9.0, 21.0)
		ic.size = Vector2(mini_dim, mini_dim)
		ic.position = Vector2(1.0 * s, 1.5 * s)
		ic_sh.size = ic.size
		ic_sh.position = ic.position + c_sh

	var back_inset := maxf(bw - 0.5 * s, 3.2 * s)
	_back_oval.size = card_size - Vector2(back_inset * 2.0, back_inset * 2.0)
	_back_oval.position = Vector2(back_inset, back_inset)

	if _stack_badge != null:
		var bdg_w := clampf(32.0 * s, 26.0, 48.0)
		var bdg_h := clampf(13.0 * s, 11.0, 20.0)
		_stack_badge.custom_minimum_size = Vector2(bdg_w, bdg_h)
		_stack_badge.size = Vector2(bdg_w, bdg_h)
		_stack_badge.position = Vector2(clampf(2.0 * s, 1.5, 4.0), card_size.y - bdg_h - clampf(3.0 * s, 2.0, 5.0))
		if _stack_badge_lbl != null:
			_stack_badge_lbl.add_theme_font_size_override("font_size", clampi(roundi(7.0 * s), 6, 11))


func _refresh_visuals() -> void:
	if _body == null:
		return
	var s := card_size.x / 68.0
	var bw := clampf(card_size.x * 0.070, 4.0, 9.0)
	var is_lifted := (interactive and playable)
	var eff_rad := _effective_corner_radius()
	var sh := _compute_shadow_params()
	var disabled_amt := 1.0 if (interactive and disabled_scrimmed and not is_lifted and not face_down) else 0.0

	if flip_blank_side != -1 and not face_down:
		_face_root.visible = false
		_back_root.visible = false
		if _stack_badge != null:
			_stack_badge.visible = false
		var is_dark_b := (flip_blank_side == UnoCardData.DeckSide.DARK)
		var b_fill := Color("#1C1E24") if is_dark_b else Color("#E8E6DF")
		var b_rim := DARK_CHARCOAL_RIM if is_dark_b else IVORY_RIM
		var b_inner := Color(1.0, 1.0, 1.0, 0.14) if is_dark_b else Color(0.0, 0.0, 0.0, 0.10)
		_edge_sdf_rect.material = get_or_create_card_material(
			"uno", "uno", "flip_blank_%d" % flip_blank_side, card_size, eff_rad,
			b_fill, b_rim, bw, b_inner, bw + 0.8, 0.8,
			0.08, IVORY_RIM, Color(0.0, 0.0, 0.0, float(sh["alpha"])), float(sh["size"]), sh["offset"] as Vector2,
			SHEEN_SMOOTH_LAMINATE, 0.020, 0.22, 0.0
		)
		_face_root.modulate = Color.WHITE
		return

	_face_root.visible = not face_down
	_back_root.visible = face_down
	if _stack_badge != null:
		_stack_badge.visible = stack_highlight and not face_down and not disabled_scrimmed

	if face_down:
		_edge_sdf_rect.material = get_or_create_card_material(
			"uno", "uno", "uno_back", card_size, eff_rad,
			CARD_BACK_FILL, IVORY_RIM, bw, Color(1.0, 1.0, 1.0, 0.10), bw + 0.8, 0.9,
			0.10, IVORY_RIM, Color(0.0, 0.0, 0.0, float(sh["alpha"])), float(sh["size"]), sh["offset"] as Vector2,
			SHEEN_SMOOTH_LAMINATE, 0.020, 0.22, 0.0
		)
		_face_root.modulate = Color.WHITE
		return

	_layout_card_content()

	var base_fill := UnoCardData.color_to_color(card_color)
	var center_ink := IVORY_RIM
	var is_yellow := (card_color == UnoCardData.CardColor.YELLOW)
	var sh_col := HARD_SHADOW_INK

	var is_dark_side := (card_side == UnoCardData.DeckSide.DARK) or UnoCardData.is_dark_color(card_color) or (card_value == UnoCardData.CardValue.DRAW_FIVE) or (card_value == UnoCardData.CardValue.WILD_DRAW_COLOR)
	var rim_col := DARK_CHARCOAL_RIM if is_dark_side else IVORY_RIM
	var inner_col := DARK_INNER_HAIRLINE if is_dark_side else LIGHT_INNER_HAIRLINE

	if selected:
		rim_col = Color("#17C8E8")
	elif stack_highlight:
		rim_col = Color("#FF5A36")
	var state_tag := "face_s%d_%d_%s" % [1 if is_dark_side else 0, card_color, "stk" if stack_highlight else ("sel" if selected else ("play" if is_lifted else ("dim" if disabled_amt > 0.5 else "rest")))]
	_edge_sdf_rect.material = get_or_create_card_material(
		"uno", "uno", state_tag, card_size, eff_rad,
		base_fill, rim_col, bw, inner_col, bw + 0.8, 0.9 if is_dark_side else 0.7,
		0.18 if (is_lifted or selected) else 0.06, IVORY_RIM if not is_dark_side else DARK_INNER_HAIRLINE, Color(0.0, 0.0, 0.0, float(sh["alpha"])), float(sh["size"]), sh["offset"] as Vector2,
		SHEEN_SMOOTH_LAMINATE, 0.020, 0.22, disabled_amt
	)
	_face_root.modulate = DISABLED_SCRIM_RGB if disabled_amt > 0.5 else Color.WHITE

	_center_num_svg_sh.modulate = sh_col
	_center_label_shadow.add_theme_color_override("font_color", sh_col)
	_center_underline_shadow.modulate = sh_col
	_tl_num_svg_sh.modulate = sh_col
	_br_num_svg_sh.modulate = sh_col
	_tl_label_shadow.add_theme_color_override("font_color", sh_col)
	_br_label_shadow.add_theme_color_override("font_color", sh_col)
	_tl_underline_shadow.modulate = sh_col
	_br_underline_shadow.modulate = sh_col
	_tl_wild_dot_shadow.modulate = sh_col
	_br_wild_dot_shadow.modulate = sh_col

	var c_txt := UnoCardData.value_corner_label(card_value)
	var corner_tex: Texture2D = null
	var corner_tint := IVORY_RIM
	var corner_has_shadow := true
	match card_value:
		UnoCardData.CardValue.SKIP:
			corner_tex = ACTION_SKIP_TEX
		UnoCardData.CardValue.SKIP_EVERYONE:
			corner_tex = ACTION_SKIP_EVERYONE_TEX
		UnoCardData.CardValue.REVERSE:
			corner_tex = ACTION_REVERSE_TEX
		UnoCardData.CardValue.DISCARD_ALL:
			corner_tex = ACTION_DISCARD_ALL_TEX
		UnoCardData.CardValue.FLIP:
			corner_tex = ACTION_FLIP_TEX
		UnoCardData.CardValue.WILD:
			corner_tex = WILD_DARK_MINI_TEX if is_dark_side else WILD_MINI_TEX
			corner_tint = Color.WHITE
			corner_has_shadow = false
		UnoCardData.CardValue.WILD_COLOR_ROULETTE:
			corner_tex = ROULETTE_MINI_TEX
			corner_tint = Color.WHITE
			corner_has_shadow = false

	var show_corner_icon := (corner_tex != null)
	var is_num := UnoCardData.is_number_value(card_value)
	var is_curvy_6_or_9 := (card_value == UnoCardData.CardValue.SIX or card_value == UnoCardData.CardValue.NINE)
	var show_corner_underline := (not show_corner_icon) and is_curvy_6_or_9
	var num_tex: Texture2D = NUM_TEXTURES[clampi(card_value, 0, 9)] if is_num else null
	var corner_fsz := clampi(int(round((7.8 if c_txt.length() >= 4 else (9.2 if c_txt.length() == 3 else (11.2 if c_txt.length() == 2 else 13.0))) * s)), 6, 20)
	for pair in [
		[_tl_label, _tl_label_shadow, _tl_underline, _tl_underline_shadow, _tl_wild_dot, _tl_wild_dot_shadow, _tl_num_svg, _tl_num_svg_sh],
		[_br_label, _br_label_shadow, _br_underline, _br_underline_shadow, _br_wild_dot, _br_wild_dot_shadow, _br_num_svg, _br_num_svg_sh]
	]:
		var lbl: Label = pair[0]
		var lbl_sh: Label = pair[1]
		var ul: TextureRect = pair[2]
		var ul_sh: TextureRect = pair[3]
		var ic: TextureRect = pair[4]
		var ic_sh: TextureRect = pair[5]
		var nsvg: TextureRect = pair[6]
		var nsvg_sh: TextureRect = pair[7]
		lbl.visible = (not show_corner_icon) and (not is_num)
		lbl_sh.visible = lbl.visible
		nsvg.visible = (not show_corner_icon) and is_num
		nsvg_sh.visible = nsvg.visible
		if is_num:
			nsvg.texture = num_tex
			nsvg_sh.texture = num_tex
		lbl.text = c_txt
		lbl_sh.text = c_txt
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl_sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl.clip_text = false
		lbl_sh.clip_text = false
		lbl.add_theme_font_size_override("font_size", corner_fsz)
		lbl_sh.add_theme_font_size_override("font_size", corner_fsz)
		lbl.add_theme_constant_override("outline_size", 0)
		lbl_sh.add_theme_constant_override("outline_size", 0)
		ul.visible = show_corner_underline
		ul_sh.visible = show_corner_underline
		ic.visible = show_corner_icon
		ic_sh.visible = show_corner_icon and corner_has_shadow
		if show_corner_icon:
			ic.texture = corner_tex
			ic.modulate = corner_tint
			ic_sh.texture = corner_tex

	_center_underline.visible = false
	_center_underline_shadow.visible = false
	_center_num_svg.visible = false
	_center_num_svg_sh.visible = false

	if is_num:
		_oval_rect.visible = true
		_oval_rect.texture = OVAL_FACE_TEX
		_oval_rect.self_modulate = Color.WHITE
		_center_icon.visible = false
		_center_icon_shadow.visible = false
		_center_label.visible = false
		_center_label_shadow.visible = false
		_center_num_svg.visible = true
		_center_num_svg_sh.visible = true
		_center_num_svg.texture = num_tex
		_center_num_svg_sh.texture = num_tex
		_center_num_svg.modulate = center_ink
		if is_curvy_6_or_9:
			_center_underline.visible = true
			_center_underline_shadow.visible = true
			_center_underline.modulate = center_ink
	elif card_value == UnoCardData.CardValue.WILD:
		_oval_rect.visible = true
		_oval_rect.texture = OVAL_DARK_WILD_QUAD_TEX if is_dark_side else OVAL_WILD_QUAD_TEX
		_oval_rect.self_modulate = Color.WHITE
		_center_icon.visible = false
		_center_icon_shadow.visible = false
		_center_label.visible = false
		_center_label_shadow.visible = false
	elif card_value == UnoCardData.CardValue.LIARS_WILD:
		_oval_rect.visible = true
		_oval_rect.texture = OVAL_FACE_TEX
		_oval_rect.self_modulate = Color.WHITE
		_center_label.visible = false
		_center_label_shadow.visible = false
		_center_icon_shadow.visible = false
		_center_icon.visible = true
		var l_dim := minf(card_size.x, card_size.y) * 0.54
		_center_icon.size = Vector2(l_dim, l_dim)
		_center_icon.position = (card_size - _center_icon.size) * 0.5
		_center_icon.texture = WILD_LIARS_MASK_TEX
		_center_icon.modulate = Color.WHITE
	elif card_value == UnoCardData.CardValue.WILD_DRAW_SIX or card_value == UnoCardData.CardValue.WILD_DRAW_TEN:
		_oval_rect.visible = true
		_oval_rect.texture = OVAL_FACE_TEX
		_oval_rect.self_modulate = Color.WHITE
		var art_dim := card_size.x * 0.66
		_center_icon_shadow.visible = false
		_center_icon.visible = true
		_center_icon.size = Vector2(art_dim, art_dim)
		_center_icon.position = (card_size - _center_icon.size) * 0.5
		_center_icon.texture = WILD_DRAW_SIX_TEX if card_value == UnoCardData.CardValue.WILD_DRAW_SIX else WILD_DRAW_TEN_TEX
		_center_icon.modulate = Color.WHITE
		_center_label.visible = true
		_center_label_shadow.visible = true
		var badge_txt := "+6" if card_value == UnoCardData.CardValue.WILD_DRAW_SIX else "+10"
		var bfsz := clampi(int(round((15.0 if card_value == UnoCardData.CardValue.WILD_DRAW_TEN else 18.0) * s)), 11, 30)
		_center_label.text = badge_txt
		_center_label_shadow.text = badge_txt
		_center_label.add_theme_font_size_override("font_size", bfsz)
		_center_label_shadow.add_theme_font_size_override("font_size", bfsz)
		_center_label.add_theme_color_override("font_color", IVORY_RIM)
		_center_label.add_theme_constant_override("outline_size", 0)
		_center_label_shadow.add_theme_constant_override("outline_size", 0)
	elif card_value == UnoCardData.CardValue.DRAW_ONE or card_value == UnoCardData.CardValue.DRAW_TWO or card_value == UnoCardData.CardValue.DRAW_FOUR or card_value == UnoCardData.CardValue.DRAW_FIVE:
		_oval_rect.visible = true
		_oval_rect.texture = OVAL_FACE_TEX
		_oval_rect.self_modulate = Color.WHITE
		_center_label.visible = false
		_center_label_shadow.visible = false
		var icon_dim := minf(card_size.x, card_size.y) * 0.54
		_center_icon_shadow.visible = true
		_center_icon.visible = true
		_center_icon_shadow.size = Vector2(icon_dim, icon_dim)
		_center_icon_shadow.position = (card_size - _center_icon_shadow.size) * 0.5
		_center_icon.size = _center_icon_shadow.size
		_center_icon.position = _center_icon_shadow.position
		if card_value == UnoCardData.CardValue.DRAW_ONE:
			_center_icon_shadow.texture = DRAW_ONE_BASE_TEX
			_center_icon.texture = DRAW_ONE_FILL_TEX
		elif card_value == UnoCardData.CardValue.DRAW_TWO:
			_center_icon_shadow.texture = DRAW_TWO_BASE_TEX
			_center_icon.texture = DRAW_TWO_FILL_TEX
		elif card_value == UnoCardData.CardValue.DRAW_FIVE:
			_center_icon_shadow.texture = DRAW_FIVE_BASE_TEX
			_center_icon.texture = DRAW_FIVE_FILL_TEX
		else:
			_center_icon_shadow.texture = DRAW_FOUR_COL_BASE_TEX
			_center_icon.texture = DRAW_FOUR_COL_FILL_TEX
		_center_icon_shadow.modulate = Color.WHITE
		_center_icon.modulate = base_fill
	elif card_value == UnoCardData.CardValue.WILD_DRAW_TWO or card_value == UnoCardData.CardValue.WILD_DRAW_FOUR or card_value == UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR or card_value == UnoCardData.CardValue.WILD_COLOR_ROULETTE or card_value == UnoCardData.CardValue.WILD_DRAW_COLOR:
		_oval_rect.visible = true
		_oval_rect.texture = OVAL_FACE_TEX
		_oval_rect.self_modulate = Color.WHITE
		_center_label.visible = false
		_center_label_shadow.visible = false
		_center_icon_shadow.visible = false
		_center_icon.visible = true
		if card_value == UnoCardData.CardValue.WILD_DRAW_TWO or card_value == UnoCardData.CardValue.WILD_DRAW_FOUR:
			var d_dim := minf(card_size.x, card_size.y) * 0.52
			_center_icon.size = Vector2(d_dim, d_dim)
			_center_icon.position = (card_size - _center_icon.size) * 0.5
			_center_icon.texture = WILD_DRAW_TWO_TEX if card_value == UnoCardData.CardValue.WILD_DRAW_TWO else WILD_DRAW_FOUR_TEX
		elif card_value == UnoCardData.CardValue.WILD_REVERSE_DRAW_FOUR:
			var r_dim := card_size.x * 0.64
			_center_icon.size = Vector2(r_dim, r_dim)
			_center_icon.position = (card_size - _center_icon.size) * 0.5
			_center_icon.texture = WILD_REV_FOUR_TEX
		elif card_value == UnoCardData.CardValue.WILD_DRAW_COLOR:
			var wc_dim := card_size.x * 0.62
			_center_icon.size = Vector2(wc_dim, wc_dim)
			_center_icon.position = (card_size - _center_icon.size) * 0.5
			_center_icon.texture = WILD_DRAW_COLOR_TEX
		else:
			var w_dim := card_size.x * 0.60
			_center_icon.size = Vector2(w_dim, w_dim)
			_center_icon.position = (card_size - _center_icon.size) * 0.5
			_center_icon.texture = WILD_ROULETTE_TEX
		_center_icon.modulate = Color.WHITE
	else:
		_oval_rect.visible = true
		_oval_rect.texture = OVAL_FACE_TEX
		_oval_rect.self_modulate = Color.WHITE
		_center_label.visible = false
		_center_label_shadow.visible = false
		var act_dim := minf(card_size.x, card_size.y) * 0.46
		_center_icon.visible = true
		_center_icon_shadow.visible = true
		_center_icon.size = Vector2(act_dim, act_dim)
		_center_icon.position = (card_size - _center_icon.size) * 0.5
		_center_icon_shadow.size = _center_icon.size
		_center_icon_shadow.position = _center_icon.position + (Vector2(2.4 * s, 2.6 * s) if is_yellow else Vector2(1.9 * s, 2.1 * s))
		var mask_tex: Texture2D = ACTION_SKIP_TEX
		match card_value:
			UnoCardData.CardValue.SKIP:
				mask_tex = ACTION_SKIP_TEX
			UnoCardData.CardValue.SKIP_EVERYONE:
				mask_tex = ACTION_SKIP_EVERYONE_TEX
			UnoCardData.CardValue.REVERSE:
				mask_tex = ACTION_REVERSE_TEX
			UnoCardData.CardValue.DISCARD_ALL:
				mask_tex = ACTION_DISCARD_ALL_TEX
			UnoCardData.CardValue.FLIP:
				mask_tex = ACTION_FLIP_TEX
		_center_icon_shadow.texture = mask_tex
		_center_icon_shadow.modulate = sh_col
		_center_icon.texture = mask_tex
		_center_icon.modulate = center_ink
