class_name CardView
extends BaseCardView
## Bluff Poker playing card extending BaseCardView: inherits shared cardstock shader, batching,
## dual-layer grounded shadows, touch/scroll handling, and flip animations while rendering
## 2-10 Bicycle multi-pips, clean ornate Ace of Spades, editorial double-headed J/Q/K, and LIE badge.

const SUIT_TEXTURES: Array[Texture2D] = [
	preload("res://games/bluff/assets/suits/spade.svg"),
	preload("res://games/bluff/assets/suits/heart.svg"),
	preload("res://games/bluff/assets/suits/diamond.svg"),
	preload("res://games/bluff/assets/suits/club.svg"),
]
const ACE_SPADE_ORNATE_TEX := preload("res://games/bluff/assets/cards/ace_spade_ornate.svg")
const COURT_JACK_TEX := preload("res://games/bluff/assets/cards/court_jack.svg")
const COURT_QUEEN_TEX := preload("res://games/bluff/assets/cards/court_queen.svg")
const COURT_KING_TEX := preload("res://games/bluff/assets/cards/court_king.svg")
const BACK_FILIGREE_TEX := preload("res://games/bluff/assets/cards/back_filigree.svg")
const CARD_CREST_TEX := preload("res://hub/assets/icons/card_crest.svg")

const CORAL_LIE := Color("#E03E52")
const POKER_RED := Color("#C81D25")
const POKER_BLACK := Color("#14161A")
const CARDSTOCK_WHITE := Color("#FFFDF9")
const CARDSTOCK_BORDER := Color("#D8D1C7")

const BICYCLE_PIP_COORDS := {
	2: [Vector2(0.5, 0.14), Vector2(0.5, 0.86)],
	3: [Vector2(0.5, 0.14), Vector2(0.5, 0.50), Vector2(0.5, 0.86)],
	4: [Vector2(0.22, 0.15), Vector2(0.78, 0.15), Vector2(0.22, 0.85), Vector2(0.78, 0.85)],
	5: [Vector2(0.22, 0.15), Vector2(0.78, 0.15), Vector2(0.5, 0.50), Vector2(0.22, 0.85), Vector2(0.78, 0.85)],
	6: [Vector2(0.22, 0.14), Vector2(0.78, 0.14), Vector2(0.22, 0.50), Vector2(0.78, 0.50), Vector2(0.22, 0.86), Vector2(0.78, 0.86)],
	7: [Vector2(0.22, 0.13), Vector2(0.78, 0.13), Vector2(0.5, 0.31), Vector2(0.22, 0.50), Vector2(0.78, 0.50), Vector2(0.22, 0.87), Vector2(0.78, 0.87)],
	8: [Vector2(0.22, 0.13), Vector2(0.78, 0.13), Vector2(0.5, 0.31), Vector2(0.22, 0.50), Vector2(0.78, 0.50), Vector2(0.5, 0.69), Vector2(0.22, 0.87), Vector2(0.78, 0.87)],
	9: [Vector2(0.22, 0.12), Vector2(0.78, 0.12), Vector2(0.22, 0.37), Vector2(0.78, 0.37), Vector2(0.5, 0.50), Vector2(0.22, 0.63), Vector2(0.78, 0.63), Vector2(0.22, 0.88), Vector2(0.78, 0.88)],
	10: [Vector2(0.22, 0.12), Vector2(0.78, 0.12), Vector2(0.5, 0.245), Vector2(0.22, 0.37), Vector2(0.78, 0.37), Vector2(0.22, 0.63), Vector2(0.78, 0.63), Vector2(0.5, 0.755), Vector2(0.22, 0.88), Vector2(0.78, 0.88)],
}

var rank: int = 1
var suit: int = 0
var is_lying: bool = false

var _back_inner: PanelContainer = null
var _tl_rank: Label = null
var _tl_suit: TextureRect = null
var _center_suit: TextureRect = null
var _pip_layer: Control = null
var _pip_pool: Array[TextureRect] = []
var _court_frame: TextureRect = null
var _court_suit_top: TextureRect = null
var _court_suit_bot: TextureRect = null
var _br_corner: Control = null
var _br_suit: TextureRect = null
var _br_rank: Label = null
var _back_crest_icon: TextureRect = null
var _back_filigree: TextureRect = null
var _lie_badge: PanelContainer = null
var _lie_badge_lbl: Label = null
var _sel_top_highlight: ColorRect = null
var _inner_sheen: Panel = null
var _surface_rect: TextureRect = null
var _back_inner_rim: Panel = null
var _lie_badge_sb: StyleBoxFlat = null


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
	if instance_id == p_instance_id and rank == p_rank and suit == p_suit:
		return
	instance_id = p_instance_id
	rank = p_rank
	suit = p_suit
	if is_node_ready():
		_refresh_visuals()


func set_compact_mode(compact: bool) -> void:
	card_size = COMPACT_CARD_SIZE if compact else DEFAULT_CARD_SIZE
	corner_radius = 6
	if is_node_ready():
		_apply_layout_geometry()
		_refresh_visuals()


func set_lie_highlight(lying: bool) -> void:
	if is_lying == lying:
		return
	is_lying = lying
	if is_node_ready():
		_refresh_visuals()


func _build_card_content() -> void:
	var tm: Node = get_node_or_null("/root/ThemeManager") if is_inside_tree() else null
	var bold_font: Font = tm.get_bold_font() if tm != null else null

	# Compatibility refs preserved for structural tests
	_surface_rect = TextureRect.new()
	_surface_rect.name = "CardSurfaceLinen"
	_surface_rect.visible = false
	_surface_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sdf_holder.add_child(_surface_rect)

	_inner_sheen = Panel.new()
	_inner_sheen.name = "InnerSheen"
	_inner_sheen.visible = false
	_inner_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sdf_holder.add_child(_inner_sheen)

	_pip_layer = Control.new()
	_pip_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(_pip_layer)
	_pip_pool.clear()
	for _i in range(10):
		var pip := _make_suit_rect(Vector2(10, 10))
		pip.visible = false
		_pip_layer.add_child(pip)
		_pip_pool.append(pip)

	_court_frame = _make_suit_rect(Vector2(36, 56))
	_court_frame.visible = false
	_face_root.add_child(_court_frame)

	_court_suit_top = _make_suit_rect(Vector2(8, 8))
	_court_suit_top.visible = false
	_face_root.add_child(_court_suit_top)

	_court_suit_bot = _make_suit_rect(Vector2(8, 8))
	_court_suit_bot.visible = false
	_face_root.add_child(_court_suit_bot)

	_center_suit = _make_suit_rect(Vector2(28, 28))
	_face_root.add_child(_center_suit)

	_tl_rank = _make_label(13, HORIZONTAL_ALIGNMENT_CENTER, bold_font)
	_tl_rank.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_face_root.add_child(_tl_rank)

	_tl_suit = _make_suit_rect(Vector2(10, 10))
	_face_root.add_child(_tl_suit)

	_br_corner = Control.new()
	_br_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_corner.rotation_degrees = 180.0
	_face_root.add_child(_br_corner)

	_br_rank = _make_label(13, HORIZONTAL_ALIGNMENT_CENTER, bold_font)
	_br_rank.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_br_corner.add_child(_br_rank)

	_br_suit = _make_suit_rect(Vector2(10, 10))
	_br_corner.add_child(_br_suit)

	_lie_badge = PanelContainer.new()
	_lie_badge.visible = false
	_lie_badge.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_lie_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lie_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lie_badge_sb = StyleBoxFlat.new()
	_lie_badge_sb.bg_color = CORAL_LIE
	_lie_badge_sb.set_corner_radius_all(999)
	_lie_badge_sb.shadow_size = 2
	_lie_badge_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	_lie_badge_sb.shadow_offset = Vector2(0.0, 2.0)
	_lie_badge.add_theme_stylebox_override("panel", _lie_badge_sb)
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
	_face_root.add_child(_sel_top_highlight)

	_back_inner = PanelContainer.new()
	_back_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_inner.add_theme_stylebox_override("panel", _get_shared_empty_sb())
	_back_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_root.add_child(_back_inner)

	_back_inner_rim = Panel.new()
	_back_inner_rim.visible = false
	_back_inner_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_inner.add_child(_back_inner_rim)

	_back_filigree = TextureRect.new()
	_back_filigree.name = "CardBackFiligree"
	_back_filigree.texture = BACK_FILIGREE_TEX
	_back_filigree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_back_filigree.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back_filigree.stretch_mode = TextureRect.STRETCH_SCALE
	_back_filigree.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_root.add_child(_back_filigree)

	_back_crest_icon = TextureRect.new()
	_back_crest_icon.name = "CardBackCrest"
	_back_crest_icon.texture = CARD_CREST_TEX
	_back_crest_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_back_crest_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back_crest_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_back_crest_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_root.add_child(_back_crest_icon)


func _layout_card_content() -> void:
	var s := card_size.x / 68.0
	var cw := 16.0 * s
	var ch := 28.0 * s
	var pad_x := 2.0 * s
	var pad_y := 2.0 * s
	var tl_s := 9.8 * s

	if _tl_rank != null:
		_tl_rank.size = Vector2(cw, 14.0 * s)
		_tl_rank.position = Vector2(pad_x, pad_y)
	if _tl_suit != null:
		_tl_suit.size = Vector2(tl_s, tl_s)
		_tl_suit.position = Vector2(pad_x + (cw - tl_s) * 0.5, pad_y + 13.0 * s)

	if _br_corner != null:
		_br_corner.size = Vector2(cw, ch)
		_br_corner.pivot_offset = _br_corner.size * 0.5
		_br_corner.position = Vector2(card_size.x - pad_x - cw, card_size.y - 3.0 * s - ch)
		_br_rank.size = Vector2(cw, 14.0 * s)
		_br_rank.position = Vector2.ZERO
		_br_suit.size = Vector2(tl_s, tl_s)
		_br_suit.position = Vector2((cw - tl_s) * 0.5, 13.0 * s)

	if _pip_layer != null:
		var px := 17.5 * s
		var py := 12.0 * s
		_pip_layer.position = Vector2(px, py)
		_pip_layer.size = Vector2(maxf(20.0, card_size.x - px * 2.0), maxf(30.0, card_size.y - py * 2.0))

	if _court_frame != null:
		var fx := 15.0 * s
		var fy := 11.0 * s
		_court_frame.position = Vector2(fx, fy)
		_court_frame.size = Vector2(card_size.x - fx * 2.0, card_size.y - fy * 2.0)
		var cs_dim := 8.5 * s
		if _court_suit_top != null:
			_court_suit_top.size = Vector2(cs_dim, cs_dim)
			_court_suit_top.position = Vector2(_court_frame.position.x + _court_frame.size.x - cs_dim - 5.2 * s, _court_frame.position.y + 5.2 * s)
		if _court_suit_bot != null:
			_court_suit_bot.size = Vector2(cs_dim, cs_dim)
			_court_suit_bot.pivot_offset = _court_suit_bot.size * 0.5
			_court_suit_bot.rotation_degrees = 180.0
			_court_suit_bot.position = Vector2(_court_frame.position.x + 5.2 * s, _court_frame.position.y + _court_frame.size.y - cs_dim - 5.2 * s)

	if _back_filigree != null:
		var bi := 2.5 * s
		_back_filigree.position = Vector2(bi, bi)
		_back_filigree.size = card_size - Vector2(bi * 2.0, bi * 2.0)

	if _back_crest_icon != null:
		var c_dim := minf(card_size.x, card_size.y) * 0.42
		_back_crest_icon.size = Vector2(c_dim, c_dim)
		_back_crest_icon.position = (card_size - _back_crest_icon.size) * 0.5

	if _lie_badge != null:
		_lie_badge.offset_left = 5.0 * s
		_lie_badge.offset_bottom = -5.0 * s
		_lie_badge.offset_top = -22.0 * s
		_lie_badge.offset_right = 40.0 * s


func _refresh_visuals() -> void:
	if _body == null:
		return
	var tm: Node = get_node_or_null("/root/ThemeManager") if is_inside_tree() else null
	var tt: Dictionary = tm.get_table_theme() if tm != null else {
		"id": "midnight_spruce",
		"is_light": false,
		"accent": Color("#FF5A36"),
		"error": Color("#E03E52"),
		"danger": Color("#E03E52"),
	}
	var ct: Dictionary = tm.get_card_theme() if tm != null else {
		"card_back": Color("#D6492C"),
		"card_back_fill": Color("#D6492C"),
		"card_back_rim": CARDSTOCK_WHITE,
		"card_back_inner_border": Color(1.0, 0.992, 0.976, 0.35),
		"card_back_emblem": CARDSTOCK_WHITE,
	}
	var theme_id := str(tt.get("id", "midnight_spruce"))
	var is_light := bool(tt.get("is_light", false))
	var highlight_col: Color = tt["accent"]
	var lie_col: Color = tt.get("error", tt.get("danger", CORAL_LIE))
	var s := card_size.x / 68.0
	var eff_rad := _effective_corner_radius()
	var sh := _compute_shadow_params()

	_face_root.visible = not face_down
	_back_root.visible = face_down
	if _lie_badge != null:
		_lie_badge.visible = (not face_down) and is_lying
		if _lie_badge_sb != null:
			_lie_badge_sb.bg_color = lie_col
	if _sel_top_highlight != null:
		_sel_top_highlight.visible = false
	if _inner_sheen != null:
		_inner_sheen.visible = false
	if _surface_rect != null:
		_surface_rect.visible = false

	if face_down:
		var back_fill: Color = ct.get("card_back_fill", ct["card_back"])
		var back_rim: Color = ct.get("card_back_rim", CARDSTOCK_WHITE)
		var back_inner_bd: Color = ct.get("card_back_inner_border", Color(1.0, 0.992, 0.976, 0.35))
		var back_emblem: Color = ct.get("card_back_emblem", ct.get("card_back_accent", CARDSTOCK_WHITE))
		var back_sh_col := Color(0.16, 0.11, 0.08, 0.26) if is_light else Color(0.0, 0.0, 0.0, float(sh["alpha"]))
		_edge_sdf_rect.material = get_or_create_card_material(
			"bluff", theme_id, "back", card_size, eff_rad,
			back_fill, back_rim, 2.0, back_inner_bd, 5.0 * s, 1.0,
			0.0, Color.WHITE, back_sh_col, float(sh["size"]), sh["offset"] as Vector2,
			SHEEN_MATTE_SATIN, 0.022, 0.22, 0.0
		)
		if _back_crest_icon != null:
			_back_crest_icon.self_modulate = Color(back_emblem.r, back_emblem.g, back_emblem.b, 0.96)
		if _back_filigree != null:
			_back_filigree.self_modulate = Color(back_emblem.r, back_emblem.g, back_emblem.b, 0.85)
		return

	var bg_col: Color = CARDSTOCK_WHITE
	var state_key := "hero" if not interactive else "hand"
	var border_col: Color = CARDSTOCK_BORDER
	var border_w := 1.0
	var rim_a := 0.10 if not interactive else 0.04
	var rim_col := Color.WHITE
	var sh_sz := float(sh["size"])
	var sh_off: Vector2 = sh["offset"] as Vector2
	var sh_col := Color(0.20, 0.145, 0.106, 0.24) if is_light else Color(0.0, 0.0, 0.0, float(sh["alpha"]))
	var disabled_amt := 1.0 if (interactive and disabled_scrimmed and not playable) else 0.0

	if is_lying:
		state_key = "lie"
		bg_col = bg_col.lerp(lie_col, 0.11)
		border_col = lie_col
		border_w = 2.2
		rim_a = 0.25
		rim_col = lie_col.lightened(0.35)
		sh_sz = 9.5
		sh_off = Vector2(0.0, 5.0)
		sh_col = Color(lie_col.r, lie_col.g, lie_col.b, 0.32)
	elif selected and interactive:
		state_key = "sel"
		border_col = highlight_col
		border_w = 2.2
		rim_a = 0.45
		rim_col = highlight_col.lightened(0.25)
	elif _hovered and interactive:
		state_key = "hov"
		border_col = Color(highlight_col.r, highlight_col.g, highlight_col.b, 0.55)
		border_w = 1.2

	_edge_sdf_rect.material = get_or_create_card_material(
		"bluff", theme_id, state_key, card_size, eff_rad,
		bg_col, border_col, border_w, Color.TRANSPARENT, 0.0, 0.0,
		rim_a, rim_col, sh_col, clampf(sh_sz, 1.0, SDF_SHADOW_PAD - 1.0), sh_off,
		SHEEN_MATTE_SATIN, 0.022, 0.22, disabled_amt
	)
	_face_root.modulate = DISABLED_SCRIM_RGB if disabled_amt > 0.5 else Color.WHITE

	var is_red := (suit == 1 or suit == 2)
	var suit_col: Color = POKER_RED if is_red else POKER_BLACK
	var rank_str := CardData.rank_name(rank)
	var suit_tex: Texture2D = SUIT_TEXTURES[clampi(suit, 0, 3)]

	_tl_rank.text = rank_str
	_br_rank.text = rank_str
	_tl_suit.texture = suit_tex
	_tl_suit.self_modulate = suit_col
	_br_suit.texture = suit_tex
	_br_suit.self_modulate = suit_col
	_tl_rank.add_theme_color_override("font_color", suit_col)
	_br_rank.add_theme_color_override("font_color", suit_col)

	var rank_fsz := clampi(roundi((10.5 if rank == 10 else 12.5) * s), 9, 24)
	_tl_rank.add_theme_font_size_override("font_size", rank_fsz)
	_br_rank.add_theme_font_size_override("font_size", rank_fsz)

	_center_suit.texture = suit_tex
	_center_suit.self_modulate = suit_col
	_pip_layer.visible = false
	_court_frame.visible = false
	_court_suit_top.visible = false
	_court_suit_bot.visible = false

	if rank == 1:
		_center_suit.visible = true
		if suit == 0:
			_center_suit.texture = ACE_SPADE_ORNATE_TEX
			_center_suit.self_modulate = Color.WHITE
			var a_w := card_size.x - 18.0 * s
			var a_h := card_size.y - 20.0 * s
			_center_suit.size = Vector2(a_w, a_h)
			_center_suit.position = (card_size - _center_suit.size) * 0.5
		else:
			var d := minf(card_size.x, card_size.y) * 0.40
			_center_suit.size = Vector2(d, d)
			_center_suit.position = (card_size - _center_suit.size) * 0.5
	elif rank >= 11:
		_center_suit.visible = false
		_court_frame.visible = true
		match rank:
			11:
				_court_frame.texture = COURT_JACK_TEX
			12:
				_court_frame.texture = COURT_QUEEN_TEX
			_:
				_court_frame.texture = COURT_KING_TEX
		_court_frame.self_modulate = Color.WHITE
		_court_suit_top.visible = true
		_court_suit_top.texture = suit_tex
		_court_suit_top.self_modulate = suit_col
		_court_suit_bot.visible = true
		_court_suit_bot.texture = suit_tex
		_court_suit_bot.self_modulate = suit_col
	else:
		_center_suit.visible = false
		if BICYCLE_PIP_COORDS.has(rank):
			_pip_layer.visible = true
			var coords: Array = BICYCLE_PIP_COORDS[rank]
			var pip_dim := clampf((11.2 if rank <= 6 else 9.8) * s, 8.0, 20.0)
			var lw := _pip_layer.size.x
			var lh := _pip_layer.size.y
			for i in range(_pip_pool.size()):
				var pip := _pip_pool[i]
				if i < coords.size():
					pip.visible = true
					pip.texture = suit_tex
					pip.self_modulate = suit_col
					pip.size = Vector2(pip_dim, pip_dim)
					pip.pivot_offset = pip.size * 0.5
					var uv: Vector2 = coords[i]
					pip.position = Vector2(uv.x * lw - pip_dim * 0.5, uv.y * lh - pip_dim * 0.5)
					pip.rotation_degrees = 180.0 if uv.y > 0.52 else 0.0
				else:
					pip.visible = false


func _make_suit_rect(min_sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = min_sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _make_label(font_sz: int, align: HorizontalAlignment, font_override: Font = null) -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_sz)
	if font_override != null:
		lbl.add_theme_font_override("font", font_override)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl
