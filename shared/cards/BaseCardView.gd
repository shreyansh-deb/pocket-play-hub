class_name BaseCardView
extends Control
## Shared inheritable playing card base class for Bluff, UNO, and all future Pocket Play card games.
## Owns the batched ShaderMaterial cache, dual-layer grounded drop shadows, standardized card states
## (set_face_up, set_selected, set_playable), smooth perspective flip reveal, and scroll-safe touch input.

signal card_pressed(instance_id: int)
signal card_long_press_started(instance_id: int, card_node: BaseCardView)
signal card_long_press_ended(instance_id: int)

const CARDSTOCK_SHADER := preload("res://shared/cards/cardstock_base.gdshader")

const DEFAULT_CARD_SIZE := Vector2(68.0, 96.0)
const COMPACT_CARD_SIZE := Vector2(66.0, 92.0)
const RAISE_OFFSET_PX := 14.0
const SELECTED_Y_PAD := 4.0
const HOVER_LIFT_PX := 5.0
const SDF_SHADOW_PAD := 15.0

const SHEEN_MATTE_SATIN := 0.025
const SHEEN_SMOOTH_LAMINATE := 0.040
const DISABLED_SCRIM_RGB := Color(0.72, 0.72, 0.72, 1.0)

const DRAG_THRESHOLD_PX := 14.0
const MAX_TAP_TRAVEL_PX := DRAG_THRESHOLD_PX
const MAX_TAP_SCROLL_DELTA_PX := 8
const LONG_PRESS_SEC := 0.36
const LONG_PRESS_MAX_TRAVEL_PX := 10.0
const LONG_PRESS_MAX_SCROLL_DELTA_PX := 6

# Shared cached ShaderMaterials keyed by theme_scope + state + size so all cards
# in the same visual state share ONE ShaderMaterial for batched mobile draw calls.
static var _shared_card_mats: Dictionary = {}
static var _cached_scope_sigs: Dictionary = {}
static var _shared_empty_sb: StyleBoxEmpty = null

var instance_id: int = -1
var face_down: bool = false
var interactive: bool = true
var selected: bool = false
var playable: bool = false
var legal_playable: bool:
	get:
		return playable
	set(v):
		playable = v
var disabled_scrimmed: bool = false
var dimmed_unplayable: bool:
	get:
		return disabled_scrimmed
	set(v):
		disabled_scrimmed = v
var card_size: Vector2 = DEFAULT_CARD_SIZE
var corner_radius: int = 6
var shadow_size_override: int = -1
var _fan_angle_deg: float = 0.0

var _body: PanelContainer = null
var _sdf_holder: Control = null
var _edge_sdf_rect: ColorRect = null
var _face_root: Control = null
var _back_root: Control = null

var _press_active: bool = false
var _is_dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _touch_start_pos: Vector2 = Vector2.ZERO
var _press_scroll_x: float = 0.0
var _initial_scroll_x: float = 0.0
var _hovered: bool = false
var _tween: Tween = null
var _reflow_tween: Tween = null
var _flip_tween: Tween = null
var _lp_timer: Timer = null
var _lp_triggered: bool = false


static func clear_shared_materials(scope: String = "") -> void:
	if scope == "":
		_shared_card_mats.clear()
		_cached_scope_sigs.clear()
		return
	var prefix := scope + "|"
	for k in _shared_card_mats.keys():
		if str(k).begins_with(prefix):
			_shared_card_mats.erase(k)
	_cached_scope_sigs.erase(scope)


static func _get_shared_empty_sb() -> StyleBoxEmpty:
	if _shared_empty_sb == null:
		_shared_empty_sb = StyleBoxEmpty.new()
	return _shared_empty_sb


static func get_or_create_card_material(
	scope: String,
	theme_sig: String,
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
	sheen_str: float = SHEEN_MATTE_SATIN,
	linen_str: float = 0.022,
	bevel_str: float = 0.22,
	disabled_amt: float = 0.0
) -> ShaderMaterial:
	if theme_sig != "" and str(_cached_scope_sigs.get(scope, "")) != theme_sig:
		clear_shared_materials(scope)
		_cached_scope_sigs[scope] = theme_sig
	var key := "%s|%s|%d|%d|%d|%.1f|%.1f|%.2f" % [
		scope, state_key, int(round(sz.x)), int(round(sz.y)), rad, border_w, sh_sz, disabled_amt
	]
	if _shared_card_mats.has(key):
		return _shared_card_mats[key] as ShaderMaterial
	var mat := ShaderMaterial.new()
	mat.shader = CARDSTOCK_SHADER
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
	mat.set_shader_parameter("linen_strength", linen_str)
	mat.set_shader_parameter("bevel_strength", bevel_str)
	mat.set_shader_parameter("disabled_amount", disabled_amt)
	_shared_card_mats[key] = mat
	return mat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_lp_timer = Timer.new()
	_lp_timer.one_shot = true
	_lp_timer.timeout.connect(_on_long_press_timeout)
	add_child(_lp_timer)
	_build_base_ui()
	_build_card_content()
	_apply_layout_geometry()
	_refresh_visuals()


func _build_base_ui() -> void:
	_body = PanelContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_body.add_theme_stylebox_override("panel", _get_shared_empty_sb())
	_body.gui_input.connect(_on_body_gui_input)
	_body.mouse_entered.connect(func() -> void: set_hovered(true))
	_body.mouse_exited.connect(func() -> void: set_hovered(false))
	add_child(_body)

	_sdf_holder = Control.new()
	_sdf_holder.name = "CardEdgeSdfHolder"
	_sdf_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_sdf_holder)

	_edge_sdf_rect = ColorRect.new()
	_edge_sdf_rect.name = "CardEdgeSdf"
	_edge_sdf_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_sdf_rect.color = Color.WHITE
	_edge_sdf_rect.position = Vector2(-SDF_SHADOW_PAD, -SDF_SHADOW_PAD)
	_edge_sdf_rect.size = card_size + Vector2(SDF_SHADOW_PAD * 2.0, SDF_SHADOW_PAD * 2.0)
	_sdf_holder.add_child(_edge_sdf_rect)

	_face_root = Control.new()
	_face_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sdf_holder.add_child(_face_root)

	_back_root = Control.new()
	_back_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sdf_holder.add_child(_back_root)


func _build_card_content() -> void:
	pass


func _layout_card_content() -> void:
	pass


func _refresh_visuals() -> void:
	pass


func _sync_z_layer() -> void:
	z_index = 0
	z_as_relative = true


func _resting_y() -> float:
	return RAISE_OFFSET_PX if interactive else 0.0


func _top_lift_y() -> float:
	return SELECTED_Y_PAD


func _target_body_y() -> float:
	if not interactive:
		return 0.0
	var base_y := _resting_y() + _top_lift_y()
	if selected or playable:
		return _top_lift_y()
	if _hovered:
		return base_y - HOVER_LIFT_PX
	return base_y


func _target_body_angle() -> float:
	if interactive and selected:
		return 0.0
	if interactive and _hovered:
		return _fan_angle_deg * 0.4
	return _fan_angle_deg


func _effective_corner_radius() -> int:
	var prop := clampi(roundi(card_size.x * 0.088), 5, 11)
	if corner_radius > 0 and corner_radius <= int(round(card_size.x * 0.13)):
		return corner_radius
	return prop


func _compute_shadow_params() -> Dictionary:
	var lifted := interactive and (selected or playable)
	var resting_dim := interactive and disabled_scrimmed and not lifted
	var sh_sz := float(shadow_size_override) if shadow_size_override >= 0 else (9.5 if lifted else (4.2 if resting_dim else (5.5 if interactive else 8.0)))
	var sh_off := Vector2(0.0, 6.0 if lifted else (1.5 if resting_dim else (2.5 if interactive else 3.5)))
	var sh_alpha := 0.42 if lifted else (0.24 if resting_dim else (0.28 if interactive else 0.36))
	return {
		"size": clampf(sh_sz, 1.0, SDF_SHADOW_PAD - 1.0),
		"offset": sh_off,
		"alpha": sh_alpha,
	}


func set_face_up(is_up: bool) -> void:
	var want_down := not is_up
	if face_down == want_down:
		return
	face_down = want_down
	if is_node_ready():
		_refresh_visuals()


func set_face_down(is_down: bool) -> void:
	set_face_up(not is_down)


func is_reflowing() -> bool:
	return _reflow_tween != null and _reflow_tween.is_valid()


func set_selected(is_selected: bool, animate: bool = true) -> void:
	if selected == is_selected:
		return
	selected = is_selected
	if not is_node_ready():
		return
	_sync_z_layer()
	_refresh_visuals()
	_apply_body_pose(animate, 0.13, selected)


func set_playable(is_playable: bool, apply_disabled_scrim: bool = true, animate: bool = true) -> void:
	var want_scrim := false if is_playable else apply_disabled_scrim
	var changed := (playable != is_playable or disabled_scrimmed != want_scrim)
	playable = is_playable
	disabled_scrimmed = want_scrim
	if not is_node_ready():
		return
	if changed:
		_refresh_visuals()
	_apply_body_pose(animate, 0.14, is_playable)


func set_custom_card_size(sz: Vector2, rad: int = -1) -> void:
	card_size = sz
	corner_radius = clampi(roundi(sz.x * 0.088), 5, 11) if rad <= 0 else rad
	if is_node_ready():
		_apply_layout_geometry()
		_refresh_visuals()


func set_fan_angle(deg: float) -> void:
	_fan_angle_deg = deg
	if is_node_ready() and _body != null:
		_body.pivot_offset = card_size * 0.5
		_body.rotation_degrees = _target_body_angle()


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


func apply_theme_colors() -> void:
	if is_node_ready():
		_refresh_visuals()


func _apply_layout_geometry() -> void:
	if _body == null:
		return
	var pad_h := (_resting_y() + _top_lift_y()) if interactive else 0.0
	custom_minimum_size = Vector2(card_size.x, card_size.y + pad_h)
	size = custom_minimum_size
	pivot_offset = card_size * 0.5

	_body.custom_minimum_size = card_size
	_body.size = card_size
	_body.pivot_offset = card_size * 0.5
	_body.position = Vector2(0.0, _target_body_y())
	_body.scale = Vector2.ONE
	_body.rotation_degrees = _target_body_angle()

	if _edge_sdf_rect != null:
		_edge_sdf_rect.position = Vector2(-SDF_SHADOW_PAD, -SDF_SHADOW_PAD)
		_edge_sdf_rect.size = card_size + Vector2(SDF_SHADOW_PAD * 2.0, SDF_SHADOW_PAD * 2.0)
	if _face_root != null:
		_face_root.position = Vector2.ZERO
		_face_root.size = card_size
	if _back_root != null:
		_back_root.position = Vector2.ZERO
		_back_root.size = card_size

	_layout_card_content()
	_sync_z_layer()


func _apply_body_pose(animate: bool, base_dur: float, use_quint: bool) -> void:
	if _body == null:
		return
	_body.pivot_offset = card_size * 0.5
	var ty := _target_body_y()
	var trot := _target_body_angle()
	var face_mod := DISABLED_SCRIM_RGB if (interactive and disabled_scrimmed and not playable) else Color.WHITE
	if animate and is_inside_tree():
		var motion := get_node_or_null("/root/Motion")
		var dur := float(motion.call("duration", base_dur)) if motion != null else base_dur
		if _tween != null and _tween.is_valid():
			_tween.kill()
		if dur <= 0.0:
			_body.position.y = ty
			_body.scale = Vector2.ONE
			_body.rotation_degrees = trot
			_body.modulate = Color.WHITE
			if _face_root != null:
				_face_root.modulate = face_mod
			return
		_tween = create_tween()
		_tween.set_parallel(true)
		_tween.set_trans(Tween.TRANS_QUINT if use_quint else Tween.TRANS_CUBIC)
		_tween.set_ease(Tween.EASE_OUT)
		_tween.tween_property(_body, "position:y", ty, dur)
		_tween.tween_property(_body, "scale", Vector2.ONE, dur)
		_tween.tween_property(_body, "rotation_degrees", trot, dur)
		if _face_root != null:
			_tween.tween_property(_face_root, "modulate", face_mod, dur)
	else:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_body.position.y = ty
		_body.scale = Vector2.ONE
		_body.rotation_degrees = trot
		_body.modulate = Color.WHITE
		if _face_root != null:
			_face_root.modulate = face_mod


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
			_body.rotation_degrees = _target_body_angle()
		return
	_reflow_tween = create_tween()
	_reflow_tween.set_parallel(true)
	_reflow_tween.set_trans(Tween.TRANS_QUINT)
	_reflow_tween.set_ease(Tween.EASE_OUT)
	_reflow_tween.tween_property(self, "position", target_pos, eff_dur)
	if _body != null and not (selected and interactive):
		_body.pivot_offset = card_size * 0.5
		_reflow_tween.tween_property(_body, "rotation_degrees", _target_body_angle(), eff_dur)
	_reflow_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(self):
			var sc := _find_hand_scroller()
			if sc is HandTrayScroller:
				(sc as HandTrayScroller).refresh_culling()
	)


func play_flip_reveal(delay_sec: float = 0.0) -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
		_flip_tween = null
	if not is_node_ready() or _body == null or not is_inside_tree():
		set_face_up(true)
		return
	var motion: Node = get_node_or_null("/root/Motion")
	var d_in := float(motion.call("duration", 0.10)) if motion != null else 0.10
	var d_out := float(motion.call("duration", 0.12)) if motion != null else 0.12
	if d_in <= 0.0:
		set_face_up(true)
		_body.scale = Vector2.ONE
		return
	_body.pivot_offset = card_size * 0.5
	set_face_up(false)
	_body.scale = Vector2.ONE
	_flip_tween = create_tween()
	if delay_sec > 0.0:
		_flip_tween.tween_interval(delay_sec)
	_flip_tween.set_parallel(true)
	_flip_tween.tween_property(_body, "scale:x", 0.02, d_in).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_flip_tween.tween_property(_body, "scale:y", 1.05, d_in).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_flip_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(self):
			set_face_up(true)
	)
	_flip_tween.tween_property(_body, "scale:x", 1.0, d_out).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_flip_tween.parallel().tween_property(_body, "scale:y", 1.0, d_out).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func get_body_global_center() -> Vector2:
	if _body != null and is_inside_tree():
		return _body.get_global_rect().get_center()
	return get_global_rect().get_center()


func get_body_rotation_degrees() -> float:
	if _body != null:
		return _body.rotation_degrees
	return _fan_angle_deg


func _find_hand_scroller() -> Control:
	var p := get_parent()
	while p != null:
		if p is HandTrayScroller or p is ScrollContainer:
			return p as Control
		p = p.get_parent()
	return null


func _is_long_press_allowed() -> bool:
	return interactive


func cancel_long_press() -> void:
	if _lp_timer != null and not _lp_timer.is_stopped():
		_lp_timer.stop()
	if _lp_triggered:
		_lp_triggered = false
		card_long_press_ended.emit(instance_id)


func _is_parent_actively_scrolling(sc: Control) -> bool:
	return sc != null and sc.has_method("is_actively_scrolling") and bool(sc.call("is_actively_scrolling"))


func _read_scroll_x(sc: Control) -> float:
	if sc == null:
		return 0.0
	if sc is HandTrayScroller:
		return (sc as HandTrayScroller).scroll_horizontal
	if sc is ScrollContainer:
		return float((sc as ScrollContainer).scroll_horizontal)
	return 0.0


func _on_long_press_timeout() -> void:
	if not _press_active or not _is_long_press_allowed():
		return
	var sc := _find_hand_scroller()
	var cur_scroll := _read_scroll_x(sc)
	if _is_parent_actively_scrolling(sc) or absf(cur_scroll - _press_scroll_x) >= float(LONG_PRESS_MAX_SCROLL_DELTA_PX):
		_press_active = false
		_is_dragging = true
		return
	_lp_triggered = true
	card_long_press_started.emit(instance_id, self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_press_active = false
		_is_dragging = false
		cancel_long_press()


func _on_body_gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseMotion and _press_active:
		var mm := event as InputEventMouseMotion
		var sc := _find_hand_scroller()
		var cur_scroll := _read_scroll_x(sc)
		var dist := mm.global_position.distance_to(_touch_start_pos)
		var horiz := absf(mm.global_position.x - _touch_start_pos.x)
		var scroll_d := absf(cur_scroll - _initial_scroll_x)
		var sc_scrolling := _is_parent_actively_scrolling(sc)
		if sc_scrolling or dist >= LONG_PRESS_MAX_TRAVEL_PX or scroll_d >= float(LONG_PRESS_MAX_SCROLL_DELTA_PX):
			if _lp_timer != null and not _lp_timer.is_stopped():
				_lp_timer.stop()
			if _lp_triggered:
				_lp_triggered = false
				card_long_press_ended.emit(instance_id)
		if sc_scrolling or horiz > DRAG_THRESHOLD_PX or dist >= DRAG_THRESHOLD_PX or scroll_d > float(MAX_TAP_SCROLL_DELTA_PX):
			_is_dragging = true
			_press_active = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var sc := _find_hand_scroller()
		var cur_scroll := _read_scroll_x(sc)
		if mb.pressed:
			if _is_parent_actively_scrolling(sc):
				_press_active = false
				_is_dragging = true
				cancel_long_press()
				return
			_press_active = true
			_is_dragging = false
			_lp_triggered = false
			_touch_start_pos = mb.global_position
			_press_pos = mb.global_position
			_initial_scroll_x = cur_scroll
			_press_scroll_x = cur_scroll
			if _lp_timer != null and _is_long_press_allowed():
				_lp_timer.start(LONG_PRESS_SEC)
		else:
			if _lp_timer != null and not _lp_timer.is_stopped():
				_lp_timer.stop()
			if _lp_triggered:
				_lp_triggered = false
				_press_active = false
				_is_dragging = false
				card_long_press_ended.emit(instance_id)
				accept_event()
				return
			var was_press := _press_active
			var was_drag := _is_dragging
			_press_active = false
			_is_dragging = false
			if was_press and not was_drag and not _is_parent_actively_scrolling(sc):
				if mb.global_position.distance_to(_touch_start_pos) < DRAG_THRESHOLD_PX and absf(cur_scroll - _initial_scroll_x) <= float(MAX_TAP_SCROLL_DELTA_PX):
					card_pressed.emit(instance_id)
					accept_event()
