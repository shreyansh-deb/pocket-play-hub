class_name HandTrayScroller
extends Control
## GPU-transformed horizontal card tray scroller replacing ScrollContainer.
## Swipes move only `hand_strip.position.x` at sub-pixel float precision (zero per-frame Container relayout),
## maintain smooth exponential touch inertia + soft edge rubber-band physics, and cull off-screen cards.

signal scroll_changed(scroll_x: float)

const DRAG_THRESHOLD_PX := 14.0
const VELOCITY_FRICTION := 7.5
const STOP_VELOCITY_PX := 12.0
const RUBBER_BAND_FACTOR := 0.35
const RUBBER_SPRING_SPEED := 15.0
const SHADOW_CULL_PAD_PX := 8.0
const VELOCITY_DECAY_IDLE_USEC := 55000
const RELEASE_TAP_COOLDOWN_MSEC := 120
const MAX_VEL_SAMPLES := 3

enum PanSource {
	NONE = 0,
	TOUCH = 1,
	MOUSE = 2,
}

var hand_strip: Control = null
var content_width: float = 0.0
var card_width_hint: float = 68.0

var scroll_horizontal: float:
	get:
		return -hand_strip.position.x if hand_strip != null else 0.0
	set(v):
		set_scroll_x_immediate(v)

var _pan_source: int = PanSource.NONE
var _active_touch_idx: int = -1
var _pointer_down: bool = false
var _panning_active: bool = false
var _coasting: bool = false
var _braked_coast: bool = false

var _drag_start_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _raw_strip_x: float = 0.0
var _vel_samples: Array[float] = []
var velocity_x: float = 0.0
var _last_move_usec: int = 0
var _last_touch_msec: int = -10000
var _last_pan_end_msec: int = -10000
var _auto_tween: Tween = null


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_hand_strip()
	resized.connect(_on_resized)


func _ensure_hand_strip() -> void:
	if hand_strip != null and is_instance_valid(hand_strip):
		return
	for ch in get_children():
		if ch is Control:
			hand_strip = ch as Control
			break
	if hand_strip == null:
		hand_strip = Control.new()
		hand_strip.name = "HandStrip"
		add_child(hand_strip)
	hand_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_strip.position = Vector2.ZERO


func set_hand_strip(ctrl: Control) -> void:
	if ctrl == null:
		return
	hand_strip = ctrl
	if ctrl.get_parent() != self:
		add_child(ctrl)
	hand_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_strip.position.y = 0.0
	refresh_culling()


func get_hand_strip() -> Control:
	_ensure_hand_strip()
	return hand_strip


func set_content_width(w: float, tray_h: float = -1.0, p_card_w: float = -1.0) -> void:
	_ensure_hand_strip()
	content_width = maxf(0.0, w)
	if p_card_w > 0.0:
		card_width_hint = p_card_w
	var h := tray_h if tray_h > 0.0 else maxf(size.y, hand_strip.custom_minimum_size.y)
	hand_strip.custom_minimum_size = Vector2(content_width, h)
	hand_strip.size = Vector2(content_width, h)
	var max_s := get_max_scroll()
	var clamped_x := clampf(hand_strip.position.x, -max_s, 0.0)
	if absf(clamped_x - hand_strip.position.x) > 0.01:
		hand_strip.position.x = clamped_x
		scroll_changed.emit(-clamped_x)
	refresh_culling()


func get_max_scroll() -> float:
	_ensure_hand_strip()
	var w := maxf(content_width, hand_strip.custom_minimum_size.x)
	return maxf(0.0, w - size.x)


func is_actively_scrolling() -> bool:
	if _panning_active or _coasting or _braked_coast:
		return true
	return (Time.get_ticks_msec() - _last_pan_end_msec) < RELEASE_TAP_COOLDOWN_MSEC


func stop_coasting() -> void:
	_coasting = false
	velocity_x = 0.0
	_vel_samples.clear()
	if _auto_tween != null and _auto_tween.is_valid():
		_auto_tween.kill()
		_auto_tween = null


func set_scroll_x_immediate(target_scroll: float) -> void:
	_ensure_hand_strip()
	stop_coasting()
	var clamped_strip := clampf(-target_scroll, -get_max_scroll(), 0.0)
	hand_strip.position.x = clamped_strip
	_raw_strip_x = clamped_strip
	refresh_culling()
	scroll_changed.emit(-clamped_strip)


func scroll_to_x(target_scroll: float, dur: float = 0.18) -> void:
	_ensure_hand_strip()
	stop_coasting()
	var target_strip := clampf(-target_scroll, -get_max_scroll(), 0.0)
	var cur_strip := hand_strip.position.x
	if dur <= 0.0 or not is_inside_tree() or absf(target_strip - cur_strip) < 1.0:
		_apply_strip_x(target_strip)
		return
	_auto_tween = create_tween()
	_auto_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_auto_tween.tween_method(_apply_strip_x, cur_strip, target_strip, dur)


func refresh_culling() -> void:
	update_culling()


func update_culling() -> void:
	if hand_strip == null or not is_instance_valid(hand_strip):
		return
	var vp_w := size.x
	if vp_w < 32.0:
		for ch in hand_strip.get_children():
			if ch is CanvasItem and not (ch as CanvasItem).visible:
				(ch as CanvasItem).visible = true
		return
	var strip_x := hand_strip.position.x
	var max_s := get_max_scroll()
	var min_screen_x := -SHADOW_CULL_PAD_PX
	var max_screen_x := vp_w + SHADOW_CULL_PAD_PX
	for ch in hand_strip.get_children():
		var c := ch as Control
		if c == null:
			continue
		if max_s <= 1.0:
			if not c.visible:
				c.visible = true
			continue
		var cw := card_width_hint
		var is_reflow := false
		if c is BaseCardView:
			var bcv := c as BaseCardView
			cw = bcv.card_size.x
			is_reflow = bcv.is_reflowing()
		elif c.size.x > 1.0:
			cw = c.size.x
		var sx := strip_x + c.position.x
		var is_in_view := is_reflow or ((sx + cw >= min_screen_x) and (sx <= max_screen_x))
		if c.visible != is_in_view:
			c.visible = is_in_view


func _apply_strip_x(new_strip_x: float) -> void:
	if hand_strip == null:
		return
	hand_strip.position.x = new_strip_x
	update_culling()
	scroll_changed.emit(-new_strip_x)


func _on_resized() -> void:
	if hand_strip != null:
		var clamped := clampf(hand_strip.position.x, -get_max_scroll(), 0.0)
		hand_strip.position.x = clamped
		_raw_strip_x = clamped
	update_culling()


func _to_local_pos(canvas_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * canvas_pos


func _begin_pan(source: int, touch_idx: int, canvas_pos: Vector2) -> void:
	_ensure_hand_strip()
	var local_pos := _to_local_pos(canvas_pos)
	if not Rect2(Vector2.ZERO, size).has_point(local_pos):
		return
	if _auto_tween != null and _auto_tween.is_valid():
		_auto_tween.kill()
		_auto_tween = null
	_pan_source = source
	_active_touch_idx = touch_idx
	_pointer_down = true
	_braked_coast = _coasting and absf(velocity_x) > 35.0
	_panning_active = false
	_coasting = false
	_vel_samples.clear()
	velocity_x = 0.0
	_drag_start_pos = local_pos
	_last_pos = local_pos
	_raw_strip_x = hand_strip.position.x
	_last_move_usec = Time.get_ticks_usec()


func _update_pan(canvas_pos: Vector2) -> void:
	if not _pointer_down or hand_strip == null:
		return
	var local_pos := _to_local_pos(canvas_pos)
	var total_dx := local_pos.x - _drag_start_pos.x
	var total_dy := local_pos.y - _drag_start_pos.y
	var max_s := get_max_scroll()

	if not _panning_active:
		if max_s > 1.0 and absf(total_dx) > DRAG_THRESHOLD_PX and absf(total_dx) >= absf(total_dy) * 0.75:
			_panning_active = true
			_last_pos = local_pos
			_raw_strip_x = hand_strip.position.x
			_last_move_usec = Time.get_ticks_usec()
		else:
			_last_pos = local_pos
			return

	var dx_move := local_pos.x - _last_pos.x
	_last_pos = local_pos
	var now_usec := Time.get_ticks_usec()
	var dt := clampf(float(now_usec - _last_move_usec) / 1_000_000.0, 0.004, 0.08)
	_last_move_usec = now_usec

	if absf(dx_move) <= 0.001:
		return

	_raw_strip_x += dx_move
	var next_strip_x := _raw_strip_x
	if next_strip_x > 0.0:
		next_strip_x = next_strip_x * RUBBER_BAND_FACTOR
	elif next_strip_x < -max_s:
		next_strip_x = -max_s + (next_strip_x + max_s) * RUBBER_BAND_FACTOR
	_apply_strip_x(next_strip_x)

	var inst_v := clampf(dx_move / dt, -4500.0, 4500.0)
	_vel_samples.append(inst_v)
	if _vel_samples.size() > MAX_VEL_SAMPLES:
		_vel_samples.pop_front()
	var sum_v := 0.0
	for s_v in _vel_samples:
		sum_v += s_v
	velocity_x = sum_v / float(_vel_samples.size())


func _end_pan() -> void:
	if not _pointer_down:
		return
	var was_panning := _panning_active
	var was_braking := _braked_coast
	_pointer_down = false
	_pan_source = PanSource.NONE
	_active_touch_idx = -1
	_panning_active = false
	_braked_coast = false
	if was_panning or was_braking:
		_last_pan_end_msec = Time.get_ticks_msec()
	if was_panning and hand_strip != null:
		var max_s := get_max_scroll()
		var sx := hand_strip.position.x
		if sx > 0.0 or sx < -max_s:
			_coasting = false
			velocity_x = 0.0
			_vel_samples.clear()
			return
		if Time.get_ticks_usec() - _last_move_usec > VELOCITY_DECAY_IDLE_USEC:
			velocity_x *= 0.25
		if absf(velocity_x) >= STOP_VELOCITY_PX and max_s > 1.0:
			_coasting = true
		else:
			velocity_x = 0.0
			_coasting = false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		if _pointer_down:
			_end_pan()
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_last_touch_msec = Time.get_ticks_msec()
		if st.pressed:
			if _pan_source == PanSource.NONE:
				_begin_pan(PanSource.TOUCH, st.index, st.position)
		else:
			if _pan_source == PanSource.TOUCH and st.index == _active_touch_idx:
				_end_pan()
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_last_touch_msec = Time.get_ticks_msec()
		if _pan_source == PanSource.TOUCH and sd.index == _active_touch_idx:
			_update_pan(sd.position)
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		# Always ignore Godot's emulated-mouse-from-touch stream (DEVICE_ID_EMULATION == -1),
		# which arrives on Android ~3ms BEFORE InputEventScreenTouch and would otherwise hijack _pan_source.
		if mb.device == -1 or _pan_source == PanSource.TOUCH or (Time.get_ticks_msec() - _last_touch_msec) < 120:
			return
		if mb.pressed:
			if _pan_source == PanSource.NONE:
				_begin_pan(PanSource.MOUSE, -1, mb.global_position)
		else:
			if _pan_source == PanSource.MOUSE:
				_end_pan()
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == -1 or _pan_source == PanSource.TOUCH or (Time.get_ticks_msec() - _last_touch_msec) < 120:
			return
		if _pan_source == PanSource.MOUSE:
			_update_pan(mm.global_position)


func _process(delta: float) -> void:
	if delta <= 0.0 or hand_strip == null:
		return
	if _pointer_down:
		if (Time.get_ticks_usec() - _last_move_usec) > VELOCITY_DECAY_IDLE_USEC:
			velocity_x *= exp(-16.0 * delta)
			_vel_samples.clear()
		return

	var max_s := get_max_scroll()
	var sx := hand_strip.position.x

	if not _coasting:
		if sx > 0.0 or sx < -max_s:
			var target_x := clampf(sx, -max_s, 0.0)
			var next_x := lerpf(sx, target_x, 1.0 - exp(-RUBBER_SPRING_SPEED * delta))
			if absf(target_x - next_x) < 0.45:
				next_x = target_x
			_raw_strip_x = next_x
			_apply_strip_x(next_x)
		return

	if max_s <= 1.0:
		_coasting = false
		velocity_x = 0.0
		_apply_strip_x(0.0)
		return

	var next_sx := sx + velocity_x * delta
	velocity_x *= exp(-VELOCITY_FRICTION * delta)

	if next_sx > 0.0:
		next_sx = clampf(next_sx * RUBBER_BAND_FACTOR, 0.0, 36.0)
		velocity_x = 0.0
		_coasting = false
		_raw_strip_x = next_sx
		_apply_strip_x(next_sx)
		return
	if next_sx < -max_s:
		var over := next_sx + max_s
		next_sx = -max_s + clampf(over * RUBBER_BAND_FACTOR, -36.0, 0.0)
		velocity_x = 0.0
		_coasting = false
		_raw_strip_x = next_sx
		_apply_strip_x(next_sx)
		return

	_raw_strip_x = next_sx
	_apply_strip_x(next_sx)
	if absf(velocity_x) < STOP_VELOCITY_PX:
		velocity_x = 0.0
		_coasting = false
