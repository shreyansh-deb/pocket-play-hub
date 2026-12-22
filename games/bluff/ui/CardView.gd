class_name CardView
extends Control
## Procedural playing card widget with GPU SDF anti-aliased edges (native-res fwidth AA),
## shared batched ShaderMaterials per theme/state, spring raise, fan tilt, flip reveal, and LIE badge.

signal card_pressed(instance_id: int)
signal card_long_press_started(instance_id: int, card_node: CardView)
signal card_long_press_ended(instance_id: int)

const SUIT_TEXTURES: Array[Texture2D] = [
	preload("res://games/bluff/assets/suits/spade.svg"),
	preload("res://games/bluff/assets/suits/heart.svg"),
	preload("res://games/bluff/assets/suits/diamond.svg"),
	preload("res://games/bluff/assets/suits/club.svg"),
]
const CARD_CREST_TEX := preload("res://hub/assets/icons/card_crest.svg")
const CARD_EDGE_AA_SHADER := preload("res://games/bluff/shaders/card_edge_aa.gdshader")

# Shared cached ShaderMaterials keyed by theme+visual-state so 26 hand cards or 8 pile cards
# share ONE ShaderMaterial instance for batched mobile draw calls at 60-120 FPS.
static var _shared_edge_mats: Dictionary = {}
static var _cached_theme_sig: String = ""
static var _shared_empty_sb: StyleBoxEmpty = null

const DEFAULT_CARD_SIZE := Vector2(68.0, 96.0)
const COMPACT_CARD_SIZE := Vector2(66.0, 92.0)
const RAISE_OFFSET_PX := 14.0
const SELECTED_Y_PAD := 4.0
const HOVER_LIFT_PX := 5.0
const SDF_SHADOW_PAD := 12.0
const CORAL_LIE := Color("#E03E52")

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
var _edge_sdf_rect: ColorRect = null
var _face_root: Control = null
var _back_root: Control = null
var _back_inner: PanelContainer = null
var _tl_rank: Label = null
var _tl_suit: TextureRect = null
var _center_suit: TextureRect = null
var _br_suit: TextureRect = null
var _br_rank: Label = null
var _back_crest_icon: TextureRect = null
var _lie_badge: PanelContainer = null
var _lie_badge_lbl: Label = null
var _sel_top_highlight: ColorRect = null
var _inner_sheen: Panel = null
var _surface_rect: TextureRect = null
var _back_inner_rim: Panel = null

var _lie_badge_sb: StyleBoxFlat = null

var _press_active: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _press_scroll_x: int = 0
var _hovered: bool = false
var _tween: Tween = null
var _reflow_tween: Tween = null
var _flip_tween: Tween = null

const MAX_TAP_TRAVEL_PX := 12.0
const MAX_TAP_SCROLL_DELTA_PX := 8
const LONG_PRESS_SEC := 0.38
const LONG_PRESS_MAX_TRAVEL_PX := 10.0
const LONG_PRESS_MAX_SCROLL_DELTA_PX := 6

var _lp_timer: Timer = null
var _lp_triggered: bool = false


static func clear_shared_materials() -> void:
	_shared_edge_mats.clear()
	_cached_theme_sig = ""


static func _get_shared_empty_sb() -> StyleBoxEmpty:
	if _shared_empty_sb == null:
		_shared_empty_sb = StyleBoxEmpty.new()
	return _shared_empty_sb


static func _get_or_create_edge_material(
	theme_id: String,
	state_key: String,
	sz: Vector2,
	rad: int,
	fill_col: Color,
	border_col: Color,
	border_w: float,
	inner_border_col: Color,
	inner_inset: float,
	inner_w: float,
	rim_a: float,
	rim_col: Color,
	sh_col: Color,
	sh_sz: float,
	sh_off: Vector2,
	sheen_str: float
) -> ShaderMaterial:
	if _cached_theme_sig != theme_id:
		_shared_edge_mats.clear()
		_cached_theme_sig = theme_id
	var key := "%s|%d|%d|%d|%.1f" % [state_key, int(round(sz.x)), int(round(sz.y)), rad, sh_sz]
	if _shared_edge_mats.has(key):
		return _shared_edge_mats[key] as ShaderMaterial
	var mat := ShaderMaterial.new()
	mat.shader = CARD_EDGE_AA_SHADER
	mat.set_shader_parameter("rect_size", sz)
	mat.set_shader_parameter("shadow_pad", SDF_SHADOW_PAD)
	mat.set_shader_parameter("corner_radius", float(rad))
	mat.set_shader_parameter("fill_color", fill_col)
	mat.set_shader_parameter("border_color", border_col)
	mat.set_shader_parameter("border_width", border_w)
	mat.set_shader_parameter("inner_border_color", inner_border_col)
	mat.set_shader_parameter("inner_inset", inner_inset)
	mat.set_shader_parameter("inner_width", inner_w)
	mat.set_shader_parameter("rim_alpha", rim_a)
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("shadow_color", sh_col)
	mat.set_shader_parameter("shadow_size", sh_sz)
	mat.set_shader_parameter("shadow_offset", sh_off)
	mat.set_shader_parameter("sheen_strength", sheen_str)
	_shared_edge_mats[key] = mat
	return mat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_lp_timer = Timer.new()
	_lp_timer.one_shot = true
	_lp_timer.timeout.connect(_on_long_press_timeout)
	add_child(_lp_timer)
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
	if instance_id == p_instance_id and rank == p_rank and suit == p_suit:
		return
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
		if sz.x >= 100.0:
			_update_preview_font_scales()
		else:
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
	_apply_body_pose(animate, 0.13, selected)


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
		_tween.set_trans(Tween.TRANS_QUINT if use_back_ease else Tween.TRANS_CUBIC)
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
	var motion: Node = get_node_or_null("/root/Motion") if is_inside_tree() else null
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
	_reflow_tween.set_trans(Tween.TRANS_QUINT)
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
	if face_down == is_down:
		return
	face_down = is_down
	if is_node_ready():
		_refresh_visuals()


func set_lie_highlight(lying: bool) -> void:
	if is_lying == lying:
		return
	is_lying = lying
	if is_node_ready():
		_refresh_visuals()


func play_flip_reveal(delay_sec: float = 0.0) -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
		_flip_tween = null
	if not is_node_ready() or _body == null or not is_inside_tree():
		set_face_down(false)
		return
	_body.pivot_offset = card_size * 0.5
	set_face_down(true)
	_body.scale = Vector2.ONE
	_flip_tween = create_tween()
	if delay_sec > 0.0:
		_flip_tween.tween_interval(delay_sec)
	_flip_tween.tween_property(_body, "scale:x", 0.02, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(func() -> void:
		if is_instance_valid(self):
			set_face_down(false)
	)
	_flip_tween.tween_property(_body, "scale:x", 1.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func apply_theme_colors() -> void:
	if is_node_ready():
		_refresh_visuals()


func _refresh_visuals() -> void:
	var tm: Node = get_node_or_null("/root/ThemeManager") if is_inside_tree() else null
	var tt: Dictionary = tm.get_table_theme() if tm != null else {
		"id": "midnight_spruce",
		"is_light": false,
		"accent": Color("#FF5A36"),
		"border": Color("#35534B"),
		"error": Color("#E03E52"),
		"danger": Color("#E03E52"),
		"shadow": Color(0.02, 0.06, 0.05, 0.48),
	}
	var ct: Dictionary = tm.get_card_theme() if tm != null else {
		"card_bg": Color("#FFFDF9"),
		"card_border": Color(0.102, 0.114, 0.141, 0.16),
		"card_text": Color("#1A1D24"),
		"suit_red": Color("#D92D4B"),
		"suit_black": Color("#1A1D24"),
		"card_back": Color("#18332E"),
		"card_back_fill": Color("#18332E"),
		"card_back_accent": Color("#FF5A36"),
		"card_back_border": Color("#35534B"),
	}
	var theme_id := str(tt.get("id", "midnight_spruce"))
	var is_light := bool(tt.get("is_light", false))
	var highlight_col: Color = tt["accent"]
	var lie_col: Color = tt.get("error", tt.get("danger", CORAL_LIE))
	var base_sh_col := Color(0.20, 0.145, 0.106, 0.22) if is_light else Color(0.0, 0.0, 0.0, 0.34)

	_face_root.visible = not face_down
	_back_root.visible = face_down
	if _lie_badge != null:
		_lie_badge.visible = (not face_down) and is_lying
		if _lie_badge_sb != null:
			_lie_badge_sb.bg_color = lie_col
	# Selection highlight & satin sheen are rendered natively inside card_edge_aa.gdshader
	# so rotated/tilted silhouettes never show aliased inner quads.
	if _sel_top_highlight != null:
		_sel_top_highlight.visible = false
	if _inner_sheen != null:
		_inner_sheen.visible = false
	if _surface_rect != null:
		_surface_rect.visible = false

	if face_down:
		var back_fill: Color = ct.get("card_back_fill", ct["card_back"])
		var back_accent: Color = ct["card_back_accent"]
		var back_border: Color = ct.get("card_back_border", tt.get("border", Color(1.0, 1.0, 1.0, 0.16)))
		var back_sh_sz := float(shadow_size_override if shadow_size_override >= 0 else 6)
		var back_sh_col := Color(base_sh_col.r, base_sh_col.g, base_sh_col.b, 0.18 if is_light else 0.32)
		var back_mat := _get_or_create_edge_material(
			theme_id,
			"back",
			card_size,
			corner_radius,
			back_fill,
			back_border,
			1.0,
			Color(back_accent.r, back_accent.g, back_accent.b, 0.36),
			8.0,
			1.1,
			0.14 if is_light else 0.18,
			Color.WHITE,
			back_sh_col,
			clampf(back_sh_sz, 2.0, SDF_SHADOW_PAD - 1.0),
			Vector2(0.0, 2.0),
			0.035
		)
		if _edge_sdf_rect != null:
			_edge_sdf_rect.material = back_mat
		if _back_crest_icon != null:
			_back_crest_icon.self_modulate = Color(back_accent.r, back_accent.g, back_accent.b, 0.94)
		return

	var bg_col: Color = ct["card_bg"]
	var is_dark_card := bg_col.get_luminance() < 0.35
	var state_key := "hero" if not interactive else "hand"
	var border_col: Color = ct.get("card_border", Color(0.102, 0.114, 0.141, 0.14)) if is_light else Color(0.102, 0.114, 0.141, 0.12)
	var border_w := 0.85 if is_light else 0.65
	var rim_a := 0.18 if not interactive else 0.08
	var rim_col := Color.WHITE
	var sh_sz := float(shadow_size_override if shadow_size_override >= 0 else (5 if interactive else 8))
	var sh_off := Vector2(0.0, 2.0 if interactive else 3.0)
	var sh_col := Color(base_sh_col.r, base_sh_col.g, base_sh_col.b, 0.18 if interactive else (0.18 if is_light else 0.34))

	if is_lying:
		state_key = "lie"
		bg_col = bg_col.lerp(lie_col, 0.12)
		border_col = lie_col
		border_w = 2.0
		rim_a = 0.25
		rim_col = lie_col.lightened(0.35)
		sh_sz = 9.0
		sh_col = Color(lie_col.r, lie_col.g, lie_col.b, 0.28)
	elif selected and interactive:
		state_key = "sel"
		border_col = highlight_col
		border_w = 2.0
		rim_a = 0.50
		rim_col = highlight_col.lightened(0.25)
		sh_sz = 9.5
		sh_off = Vector2(0.0, 3.0)
		sh_col = Color(highlight_col.r, highlight_col.g, highlight_col.b, 0.28)
	elif _hovered and interactive:
		state_key = "hov"
		border_col = Color(highlight_col.r, highlight_col.g, highlight_col.b, 0.48)
		border_w = 1.0
		sh_sz = 7.0

	var face_mat := _get_or_create_edge_material(
		theme_id,
		state_key,
		card_size,
		corner_radius,
		bg_col,
		border_col,
		border_w,
		Color.TRANSPARENT,
		0.0,
		0.0,
		rim_a,
		rim_col,
		sh_col,
		clampf(sh_sz, 1.0, SDF_SHADOW_PAD - 1.0),
		sh_off,
		0.065 if is_dark_card else 0.048
	)
	if _edge_sdf_rect != null:
		_edge_sdf_rect.material = face_mat

	var is_red := (suit == 1 or suit == 2)
	var suit_col: Color = ct["suit_red"] if is_red else ct["suit_black"]
	var rank_str := CardData.rank_name(rank)
	var suit_tex: Texture2D = SUIT_TEXTURES[clampi(suit, 0, 3)]

	_tl_rank.text = rank_str
	_br_rank.text = rank_str
	_tl_suit.texture = suit_tex
	_tl_suit.self_modulate = suit_col
	_center_suit.texture = suit_tex
	_center_suit.self_modulate = suit_col
	_br_suit.texture = suit_tex
	_br_suit.self_modulate = suit_col

	_tl_rank.add_theme_color_override("font_color", suit_col)
	_br_rank.add_theme_color_override("font_color", suit_col)


func _find_scroll_container() -> ScrollContainer:
	var p := get_parent()
	while p != null:
		if p is ScrollContainer:
			return p as ScrollContainer
		p = p.get_parent()
	return null


func cancel_long_press() -> void:
	if _lp_timer != null and not _lp_timer.is_stopped():
		_lp_timer.stop()
	if _lp_triggered:
		_lp_triggered = false
		card_long_press_ended.emit(instance_id)


func _on_long_press_timeout() -> void:
	if not interactive or not _press_active:
		return
	var sc := _find_scroll_container()
	var cur_scroll := sc.scroll_horizontal if sc != null else 0
	if absi(cur_scroll - _press_scroll_x) >= LONG_PRESS_MAX_SCROLL_DELTA_PX:
		_press_active = false
		return
	_lp_triggered = true
	card_long_press_started.emit(instance_id, self)


func _on_body_gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseMotion and _press_active:
		var mm := event as InputEventMouseMotion
		var sc := _find_scroll_container()
		var cur_scroll := sc.scroll_horizontal if sc != null else 0
		var dist := mm.global_position.distance_to(_press_pos)
		var scroll_d := absi(cur_scroll - _press_scroll_x)
		if dist >= LONG_PRESS_MAX_TRAVEL_PX or scroll_d >= LONG_PRESS_MAX_SCROLL_DELTA_PX:
			if _lp_timer != null and not _lp_timer.is_stopped():
				_lp_timer.stop()
			if _lp_triggered:
				_lp_triggered = false
				card_long_press_ended.emit(instance_id)
		if dist >= MAX_TAP_TRAVEL_PX or scroll_d >= MAX_TAP_SCROLL_DELTA_PX:
			_press_active = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var sc := _find_scroll_container()
		var cur_scroll := sc.scroll_horizontal if sc != null else 0
		if mb.pressed:
			_press_active = true
			_lp_triggered = false
			_press_pos = mb.global_position
			_press_scroll_x = cur_scroll
			if _lp_timer != null:
				_lp_timer.start(LONG_PRESS_SEC)
		else:
			if _lp_timer != null and not _lp_timer.is_stopped():
				_lp_timer.stop()
			if _lp_triggered:
				_lp_triggered = false
				_press_active = false
				card_long_press_ended.emit(instance_id)
				return
			if _press_active:
				_press_active = false
				if mb.global_position.distance_to(_press_pos) < MAX_TAP_TRAVEL_PX and absi(cur_scroll - _press_scroll_x) < MAX_TAP_SCROLL_DELTA_PX:
					card_pressed.emit(instance_id)


func _build_ui() -> void:
	var tm: Node = get_node_or_null("/root/ThemeManager") if is_inside_tree() else null
	var bold_font: Font = tm.get_bold_font() if tm != null else null

	_body = PanelContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_body.add_theme_stylebox_override("panel", _get_shared_empty_sb())
	_body.gui_input.connect(_on_body_gui_input)
	_body.mouse_entered.connect(func() -> void: set_hovered(true))
	_body.mouse_exited.connect(func() -> void: set_hovered(false))
	add_child(_body)

	# Direct child node (positioned explicitly outside PanelContainer margin) for SDF AA card body + shadow
	var sdf_holder := Control.new()
	sdf_holder.name = "CardEdgeSdfHolder"
	sdf_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(sdf_holder)

	_edge_sdf_rect = ColorRect.new()
	_edge_sdf_rect.name = "CardEdgeSdf"
	_edge_sdf_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_sdf_rect.color = Color.WHITE
	_edge_sdf_rect.position = Vector2(-SDF_SHADOW_PAD, -SDF_SHADOW_PAD)
	_edge_sdf_rect.size = card_size + Vector2(SDF_SHADOW_PAD * 2.0, SDF_SHADOW_PAD * 2.0)
	sdf_holder.add_child(_edge_sdf_rect)

	# Kept as hidden compatibility references (sheen + rim now rendered natively in card_edge_aa.gdshader)
	_surface_rect = TextureRect.new()
	_surface_rect.name = "CardSurfaceLinen"
	_surface_rect.visible = false
	_surface_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sdf_holder.add_child(_surface_rect)

	_inner_sheen = Panel.new()
	_inner_sheen.name = "InnerSheen"
	_inner_sheen.visible = false
	_inner_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sdf_holder.add_child(_inner_sheen)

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
	_tl_suit = _make_suit_rect(Vector2(12, 12))
	_tl_suit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tl_box.add_child(_tl_rank)
	tl_box.add_child(_tl_suit)

	var center_holder := CenterContainer.new()
	center_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(center_holder)
	_center_suit = _make_suit_rect(Vector2(24, 24))
	center_holder.add_child(_center_suit)

	var br_box := VBoxContainer.new()
	br_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	br_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br_box.add_theme_constant_override("separation", 0)
	br_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_root.add_child(br_box)

	_br_suit = _make_suit_rect(Vector2(10, 10))
	_br_suit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_br_rank = _make_label(13, HORIZONTAL_ALIGNMENT_CENTER, bold_font)
	br_box.add_child(_br_suit)
	br_box.add_child(_br_rank)

	_lie_badge = PanelContainer.new()
	_lie_badge.visible = false
	_lie_badge.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_lie_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lie_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lie_badge_sb = _make_card_box(CORAL_LIE, Color.TRANSPARENT, 0, 999, 2)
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

	_back_root = Control.new()
	_back_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_back_root)

	_back_inner = PanelContainer.new()
	_back_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_inner.add_theme_stylebox_override("panel", _get_shared_empty_sb())
	_back_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_root.add_child(_back_inner)

	_back_inner_rim = Panel.new()
	_back_inner_rim.visible = false
	_back_inner_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_inner.add_child(_back_inner_rim)

	var crest_cc := CenterContainer.new()
	crest_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	crest_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_inner.add_child(crest_cc)

	_back_crest_icon = TextureRect.new()
	_back_crest_icon.name = "CardBackCrest"
	_back_crest_icon.texture = CARD_CREST_TEX
	_back_crest_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_back_crest_icon.custom_minimum_size = Vector2(36, 36)
	_back_crest_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back_crest_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_back_crest_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest_cc.add_child(_back_crest_icon)


func _make_suit_rect(min_sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = min_sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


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
		_center_suit.custom_minimum_size = Vector2(19, 19) if compact else Vector2(24, 24)


func _update_preview_font_scales() -> void:
	if _tl_rank == null:
		return
	_tl_rank.add_theme_font_size_override("font_size", 24)
	_br_rank.add_theme_font_size_override("font_size", 18)
	if _tl_suit != null:
		_tl_suit.custom_minimum_size = Vector2(18, 18)
	if _br_suit != null:
		_br_suit.custom_minimum_size = Vector2(15, 15)
	if _center_suit != null:
		_center_suit.custom_minimum_size = Vector2(46, 46)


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
	if _edge_sdf_rect != null:
		_edge_sdf_rect.position = Vector2(-SDF_SHADOW_PAD, -SDF_SHADOW_PAD)
		_edge_sdf_rect.size = card_size + Vector2(SDF_SHADOW_PAD * 2.0, SDF_SHADOW_PAD * 2.0)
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
