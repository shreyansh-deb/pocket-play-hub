class_name PillToggleSwitch
extends BaseButton
## Material 3 Expressive 48x28 animated pill switch with sliding 22x22 thumb
## displaying crisp rounded check (ON) and close (OFF) SVG icons inside the thumb.

const UiIconScene := preload("res://hub/ui/UiIcon.gd")

var track_on_color: Color = Color("#FF5A36")
var track_off_color: Color = Color("#2B453F")
var border_off_color: Color = Color("#35534B")
var thumb_color: Color = Color("#F4F5F0")
var thumb_off_color: Color = Color("#A9BBB3")
var glyph_on_color: Color = Color("#17211E")
var glyph_off_color: Color = Color("#0E2421")

var _thumb_t: float = 0.0
var _anim_tween: Tween = null
var _check_tex: Texture2D = null
var _close_tex: Texture2D = null


func _init() -> void:
	toggle_mode = true
	custom_minimum_size = Vector2(48.0, 28.0)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_check_tex = UiIconScene.load_icon_texture("check")
	_close_tex = UiIconScene.load_icon_texture("close")
	_thumb_t = 1.0 if button_pressed else 0.0
	toggled.connect(_on_toggled)
	queue_redraw()


func set_checked_immediate(is_on: bool) -> void:
	set_pressed_no_signal(is_on)
	_thumb_t = 1.0 if is_on else 0.0
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
		_anim_tween = null
	queue_redraw()


func apply_theme_colors(
	on_col: Color,
	off_col: Color,
	off_border: Color = Color(1, 1, 1, 0.14),
	thumb_col: Color = Color.WHITE,
	glyph_on_col: Color = Color.TRANSPARENT,
	thumb_off_col: Color = Color.TRANSPARENT,
	glyph_off_col: Color = Color.TRANSPARENT
) -> void:
	track_on_color = on_col
	track_off_color = off_col
	border_off_color = off_border
	thumb_color = thumb_col
	var lum := off_col.get_luminance()
	if thumb_off_col != Color.TRANSPARENT:
		thumb_off_color = thumb_off_col
	elif lum > 0.45:
		thumb_off_color = off_col.lightened(0.28)
	else:
		thumb_off_color = Color(0.86, 0.88, 0.90, 1.0)
	if glyph_off_col != Color.TRANSPARENT:
		glyph_off_color = glyph_off_col
	elif lum > 0.45:
		glyph_off_color = Color("#33251B")
	else:
		glyph_off_color = off_col.darkened(0.35)
	if glyph_on_col != Color.TRANSPARENT:
		glyph_on_color = glyph_on_col
	else:
		glyph_on_color = Color("#004741") if on_col.get_luminance() > 0.70 else (on_col.darkened(0.30) if on_col.get_luminance() > 0.25 else on_col)
	queue_redraw()


func _on_toggled(is_on: bool) -> void:
	var target := 1.0 if is_on else 0.0
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	var motion := get_node_or_null("/root/Motion") if is_inside_tree() else null
	var reduced := bool(motion.get("reduced_motion")) if motion != null else false
	if reduced or not is_inside_tree():
		_thumb_t = target
		queue_redraw()
		return
	_anim_tween = create_tween()
	_anim_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_method(func(v: float) -> void:
		_thumb_t = clampf(v, -0.05, 1.05)
		queue_redraw()
	, _thumb_t, target, 0.18)


func _draw() -> void:
	var w := size.x if size.x >= 24.0 else 48.0
	var h := size.y if size.y >= 18.0 else 28.0
	var r := h * 0.5
	var t_clamped := clampf(_thumb_t, 0.0, 1.0)
	var alpha_mul := 0.45 if disabled else 1.0

	var bg := track_off_color.lerp(track_on_color, t_clamped)
	bg.a *= alpha_mul
	draw_circle(Vector2(r, r), r, bg, true, -1.0, true)
	draw_circle(Vector2(w - r, r), r, bg, true, -1.0, true)
	draw_rect(Rect2(Vector2(r, 0.0), Vector2(maxf(0.0, w - h), h)), bg, true)

	if t_clamped < 0.6 and border_off_color.a > 0.01:
		var bc := border_off_color
		bc.a *= (1.0 - t_clamped / 0.6) * alpha_mul
		draw_arc(Vector2(r, r), r - 0.7, PI * 0.5, PI * 1.5, 18, bc, 1.2, true)
		draw_arc(Vector2(w - r, r), r - 0.7, -PI * 0.5, PI * 0.5, 18, bc, 1.2, true)
		draw_line(Vector2(r, 0.7), Vector2(w - r, 0.7), bc, 1.2, true)
		draw_line(Vector2(r, h - 0.7), Vector2(w - r, h - 0.7), bc, 1.2, true)

	var thumb_d := h - 6.0 # 22px when h=28
	var thumb_r := thumb_d * 0.5
	var min_x := 3.0 + thumb_r
	var max_x := w - 3.0 - thumb_r
	var tx := lerpf(min_x, max_x, _thumb_t)
	var tc := thumb_off_color.lerp(thumb_color, t_clamped)
	tc.a *= alpha_mul

	draw_circle(Vector2(tx, r + 1.0), thumb_r, Color(0.0, 0.0, 0.0, 0.24 * alpha_mul), true, -1.0, true)
	draw_circle(Vector2(tx, r), thumb_r, tc, true, -1.0, true)

	# Render crisp check (ON) or close (OFF) SVG inside the 22x22 thumb
	var ic_sz := thumb_d * 0.60
	var ic_rect := Rect2(Vector2(tx - ic_sz * 0.5, r - ic_sz * 0.5), Vector2(ic_sz, ic_sz))
	if t_clamped < 0.55 and _close_tex != null:
		var c_off := glyph_off_color
		c_off.a *= clampf((0.55 - t_clamped) / 0.55, 0.0, 1.0) * alpha_mul
		draw_texture_rect(_close_tex, ic_rect, false, c_off)
	if t_clamped > 0.45 and _check_tex != null:
		var c_on := glyph_on_color
		c_on.a *= clampf((t_clamped - 0.45) / 0.55, 0.0, 1.0) * alpha_mul
		draw_texture_rect(_check_tex, ic_rect, false, c_on)
