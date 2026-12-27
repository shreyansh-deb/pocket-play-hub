class_name HandScrollContainer
extends ScrollContainer
## Horizontal mobile card-tray ScrollContainer with unified touch/mouse drag panning,
## 14px tap-vs-drag disambiguation, and smooth 60-120 FPS exponential touch inertia.

const DRAG_THRESHOLD_PX := 14.0
const VELOCITY_DECAY_IDLE_USEC := 55000
const RELEASE_TAP_COOLDOWN_MSEC := 120

enum PanSource {
	NONE = 0,
	TOUCH = 1,
	MOUSE = 2,
}

var _pan_source: int = PanSource.NONE
var _active_touch_idx: int = -1
var _pointer_down: bool = false
var _panning_active: bool = false
var _coasting: bool = false
var _braked_coast: bool = false

var _drag_start_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _scroll_accum: float = 0.0
var _vel_x: float = 0.0
var _last_written_scroll: int = 0
var _last_move_usec: int = 0
var _last_touch_msec: int = -10000
var _last_pan_end_msec: int = -10000


func _ready() -> void:
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# Disable ScrollContainer's internal C++ ScreenDrag recognizer so touch & mouse
	# share one deterministic pan + inertia pipeline without double-scrolling.
	scroll_deadzone = 9999
	mouse_filter = Control.MOUSE_FILTER_STOP
	follow_focus = false


func get_max_scroll() -> float:
	var hbar := get_h_scroll_bar()
	if hbar == null:
		return 0.0
	return maxf(0.0, hbar.max_value - hbar.page)


func is_actively_scrolling() -> bool:
	if _panning_active or _coasting or _braked_coast:
		return true
	return (Time.get_ticks_msec() - _last_pan_end_msec) < RELEASE_TAP_COOLDOWN_MSEC


func stop_coasting() -> void:
	_coasting = false
	_vel_x = 0.0
	_scroll_accum = float(scroll_horizontal)
	_last_written_scroll = scroll_horizontal


func _to_local_pos(canvas_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * canvas_pos


func _begin_pan(source: int, touch_idx: int, canvas_pos: Vector2) -> void:
	var local_pos := _to_local_pos(canvas_pos)
	if not Rect2(Vector2.ZERO, size).has_point(local_pos):
		return
	_pan_source = source
	_active_touch_idx = touch_idx
	_pointer_down = true
	_braked_coast = _coasting and absf(_vel_x) > 35.0
	_panning_active = false
	_coasting = false
	_vel_x = 0.0
	_drag_start_pos = local_pos
	_last_pos = local_pos
	_scroll_accum = float(scroll_horizontal)
	_last_written_scroll = scroll_horizontal
	_last_move_usec = Time.get_ticks_usec()


func _update_pan(canvas_pos: Vector2) -> void:
	if not _pointer_down:
		return
	var local_pos := _to_local_pos(canvas_pos)
	var total_dx := local_pos.x - _drag_start_pos.x
	var total_dy := local_pos.y - _drag_start_pos.y
	var max_s := get_max_scroll()

	if not _panning_active:
		if max_s > 1.0 and absf(total_dx) > DRAG_THRESHOLD_PX and absf(total_dx) >= absf(total_dy) * 0.75:
			_panning_active = true
			_last_move_usec = Time.get_ticks_usec()
		else:
			_last_pos = local_pos
			return

	var dx_move := local_pos.x - _last_pos.x
	_last_pos = local_pos
	var now_usec := Time.get_ticks_usec()
	var dt := clampf(float(now_usec - _last_move_usec) / 1_000_000.0, 0.004, 0.08)
	_last_move_usec = now_usec

	if absf(dx_move) > 0.001:
		var dscroll := -dx_move
		_scroll_accum = clampf(_scroll_accum + dscroll, 0.0, max_s)
		var next_i := int(round(_scroll_accum))
		scroll_horizontal = next_i
		_last_written_scroll = next_i
		var inst_v := clampf(dscroll / dt, -4200.0, 4200.0)
		_vel_x = lerpf(_vel_x, inst_v, 0.45)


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
	if was_panning:
		if Time.get_ticks_usec() - _last_move_usec > VELOCITY_DECAY_IDLE_USEC:
			_vel_x *= 0.2
		if absf(_vel_x) > 45.0 and get_max_scroll() > 1.0:
			_coasting = true
			_scroll_accum = float(scroll_horizontal)
			_last_written_scroll = scroll_horizontal
		else:
			_vel_x = 0.0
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
		# Ignore Android's touch-emulated mouse stream when touch is active
		if mb.device == -1 and (_pan_source == PanSource.TOUCH or (Time.get_ticks_msec() - _last_touch_msec) < 120):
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
		if mm.device == -1 and (_pan_source == PanSource.TOUCH or (Time.get_ticks_msec() - _last_touch_msec) < 120):
			return
		if _pan_source == PanSource.MOUSE:
			_update_pan(mm.global_position)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var cur := scroll_horizontal
	if _pointer_down:
		if (Time.get_ticks_usec() - _last_move_usec) > VELOCITY_DECAY_IDLE_USEC:
			_vel_x *= exp(-16.0 * delta)
		return

	if not _coasting:
		return

	var max_s := get_max_scroll()
	if max_s <= 1.0:
		_coasting = false
		_vel_x = 0.0
		return

	# Yield cleanly if another system (e.g., auto-scroll tween) moved scroll_horizontal
	if absi(cur - _last_written_scroll) >= 2:
		_scroll_accum = float(cur)
		_last_written_scroll = cur
		_vel_x = 0.0
		_coasting = false
		return

	_scroll_accum = clampf(_scroll_accum + _vel_x * delta, 0.0, max_s)
	var next_i := int(round(_scroll_accum))
	scroll_horizontal = next_i
	_last_written_scroll = next_i
	if (_scroll_accum <= 0.5 and _vel_x < 0.0) or (_scroll_accum >= max_s - 0.5 and _vel_x > 0.0):
		_coasting = false
		_vel_x = 0.0
		return
	_vel_x *= exp(-7.5 * delta)
	if absf(_vel_x) < 14.0:
		_coasting = false
		_vel_x = 0.0
