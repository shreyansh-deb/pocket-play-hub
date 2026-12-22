extends Control
## Native Godot 4 animated BootSplash: seamless pq controller handoff -> p + p -> pocket play wordmark -> HubMain.
## Uses crisp 4x SVG parts, zero .ogv video, threaded HubMain preloading, reduced-motion fallback, and tap-to-skip.

const HUB_SCENE_PATH := "res://hub/scenes/HubMain.tscn"
const TEX_P_LEFT := preload("res://hub/assets/branding/logo_p_left.svg")
const TEX_BRIDGE := preload("res://hub/assets/branding/logo_bridge.svg")
const TEX_DPAD := preload("res://hub/assets/branding/logo_dpad.svg")
const TEX_BUTTONS := preload("res://hub/assets/branding/logo_buttons.svg")
const FONT_BOLD := preload("res://hub/assets/fonts/PlusJakartaSans-Bold.ttf")

# Canonical SVG proportions matching hub/assets/branding/*.svg
const MARK_W := 1400.0
const MARK_H := 850.0
const BOWL_CY := 312.0
const BOWL_CX_L := 387.5
const BOWL_CX_R := 1012.5
const BOWL_R_OUT := 312.0
const STEM_TILT_DEG := -8.675 # CCW rotation straightens left 'p' stem vertically
const P_SVG_W := 760.0
const P_SVG_H := 910.0
const P_SVG_PAD := 30.0
const BRIDGE_SVG_W := 420.0
const BRIDGE_SVG_H := 520.0
const ICON_SVG_SZ := 260.0

const SPLASH_IMG_SIZE := 1024.0
const SPLASH_MARK_WIDTH_PX := 600.0
const SKIP_ALLOWED_AFTER := 0.25
const X_HEIGHT_RATIO := 0.545 # PlusJakartaSans-Bold x-height / font_size

@onready var _bg: ColorRect = $Background
@onready var _ambient_bloom: TextureRect = $AmbientBloom
@onready var _splash_root: Control = $SplashRoot
@onready var _bridge: TextureRect = $SplashRoot/BridgeWrap
@onready var _left_p: TextureRect = $SplashRoot/LeftP
@onready var _right_q: TextureRect = $SplashRoot/RightQ
@onready var _dpad_glow: TextureRect = $SplashRoot/DpadGlow
@onready var _buttons_glow: TextureRect = $SplashRoot/ButtonsGlow
@onready var _dpad: TextureRect = $SplashRoot/DpadIcon
@onready var _buttons: TextureRect = $SplashRoot/ButtonsIcon
@onready var _ocket_mask: Control = $SplashRoot/OcketMask
@onready var _ocket_label: Label = $SplashRoot/OcketMask/OcketLabel
@onready var _lay_mask: Control = $SplashRoot/LayMask
@onready var _lay_label: Label = $SplashRoot/LayMask/LayLabel

var _sfx: BluffSfx = null
var _elapsed: float = 0.0
var _transitioning: bool = false
var _skip_requested: bool = false
var _sequence_done: bool = false
var _threaded_requested: bool = false
var _chime_played: bool = false
var _active_tween: Tween = null
var _layout: Dictionary = {}


func _ready() -> void:
	ViewportManager.apply_orientation_for_game("bluff")
	_bg.color = Color(0.0353, 0.0431, 0.0706, 1.0)

	_sfx = BluffSfx.new()
	add_child(_sfx)
	_sfx.set_muted(ThemeManager.sound_muted)

	_configure_textures()
	_layout = _compute_layout()
	_apply_initial_fused_pose(_layout)

	# Begin background load of HubMain immediately during splash
	if DisplayServer.get_name() != "headless":
		var err := ResourceLoader.load_threaded_request(HUB_SCENE_PATH)
		_threaded_requested = (err == OK)

	set_process(true)
	if Motion.reduced_motion:
		_play_reduced_motion_sequence()
	else:
		_play_standard_sequence()


func _configure_textures() -> void:
	_ambient_bloom.texture = _make_radial_glow_tex(Color(0.569, 0.231, 1.0, 1.0), 128)
	var cyan_glow := _make_radial_glow_tex(Color(0.098, 0.961, 1.0, 1.0), 64)
	_dpad_glow.texture = cyan_glow
	_buttons_glow.texture = cyan_glow

	for tr in [_bridge, _left_p, _right_q, _dpad, _buttons]:
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	_bridge.texture = TEX_BRIDGE
	_left_p.texture = TEX_P_LEFT
	_right_q.texture = TEX_P_LEFT
	_dpad.texture = TEX_DPAD
	_buttons.texture = TEX_BUTTONS

	for lbl in [_ocket_label, _lay_label]:
		lbl.add_theme_font_override("font", FONT_BOLD)
		lbl.add_theme_color_override("font_color", Color("#F4F7FF"))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func _make_radial_glow_tex(tint: Color, size_px: int) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(tint.r, tint.g, tint.b, 1.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(tint.r, tint.g, tint.b, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = size_px
	tex.height = size_px
	return tex


func _compute_layout() -> Dictionary:
	var vp_sz := get_viewport_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		vp_sz = ViewportManager.logical_size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		vp_sz = Vector2(412.0, 915.0)

	# 1. Exact physical-pixel match against Godot's static boot_splash_static.png (fullsize=false)
	var fused_w := minf(vp_sz.x * 0.50, 220.0)
	if DisplayServer.get_name() != "headless":
		var win_sz := Vector2(DisplayServer.window_get_size())
		if win_sz.x > 64.0 and win_sz.y > 64.0:
			var splash_img_phys := minf(SPLASH_IMG_SIZE, minf(win_sz.x, win_sz.y))
			var mark_phys_w := SPLASH_MARK_WIDTH_PX * (splash_img_phys / SPLASH_IMG_SIZE)
			fused_w = mark_phys_w * (vp_sz.x / win_sz.x)
	var s0 := fused_w / MARK_W
	var fused_center := vp_sz * 0.5

	# 2. Safe-area target center for the revealed 'pocket play' wordmark
	var insets: Dictionary = ViewportManager.get_logical_safe_insets(get_viewport())
	var safe_left := float(insets.get("left", 16))
	var safe_right := float(insets.get("right", 16))
	var safe_top := float(insets.get("top", 12))
	var safe_bot := float(insets.get("bottom", 14))
	var safe_w := maxf(240.0, vp_sz.x - safe_left - safe_right - 24.0)
	var safe_center := Vector2(
		safe_left + (vp_sz.x - safe_left - safe_right) * 0.5,
		safe_top + (vp_sz.y - safe_top - safe_bot) * 0.5
	)

	# 3. Auto-scaled wordmark metrics matching exact x-height & baseline of the two violet 'p's
	var is_port := vp_sz.y >= vp_sz.x
	var base_font_px := 54.0 if is_port else 62.0
	var tmp_font_px := int(round(base_font_px))
	var ocket_w_base := FONT_BOLD.get_string_size("ocket", HORIZONTAL_ALIGNMENT_LEFT, -1, tmp_font_px).x
	var lay_w_base := FONT_BOLD.get_string_size("lay", HORIZONTAL_ALIGNMENT_LEFT, -1, tmp_font_px).x
	var ws_base := (base_font_px * X_HEIGHT_RATIO) / (BOWL_R_OUT * 2.0)
	var p_outer_d_base := BOWL_R_OUT * 2.0 * ws_base
	var po_gap_base := maxf(2.0, base_font_px * 0.045)
	var space_gap_base := maxf(14.0, base_font_px * 0.28)
	var total_base_w := p_outer_d_base + po_gap_base + ocket_w_base + space_gap_base + p_outer_d_base + po_gap_base + lay_w_base
	var fit_scale := minf(1.0, safe_w / maxf(1.0, total_base_w))

	var font_px := maxi(28, int(round(base_font_px * fit_scale)))
	var ws := (float(font_px) * X_HEIGHT_RATIO) / (BOWL_R_OUT * 2.0)
	var p_d := BOWL_R_OUT * 2.0 * ws
	# Generous gap past each violet 'p' bowl so 'o' and 'l' never clip during wipe or settle
	var po_gap := maxf(3.0, float(font_px) * 0.065)
	var space_gap := maxf(13.0, float(font_px) * 0.28)
	var ocket_sz := FONT_BOLD.get_string_size("ocket", HORIZONTAL_ALIGNMENT_LEFT, -1, font_px)
	var lay_sz := FONT_BOLD.get_string_size("lay", HORIZONTAL_ALIGNMENT_LEFT, -1, font_px)
	var ascent := FONT_BOLD.get_ascent(font_px)
	var descent := FONT_BOLD.get_descent(font_px)
	var label_h := ceilf(ascent + descent + 10.0)

	var total_w := p_d + po_gap + ocket_sz.x + space_gap + p_d + po_gap + lay_sz.x
	var start_x := safe_center.x - total_w * 0.5
	# Shift bowl center slightly above dead-center so the stem descender balances visually
	var target_bowl_y := safe_center.y - p_d * 0.14
	var left_target_cx := start_x + p_d * 0.5
	var ocket_x := start_x + p_d + po_gap
	var right_target_cx := ocket_x + ocket_sz.x + space_gap + p_d * 0.5
	var lay_x := right_target_cx + p_d * 0.5 + po_gap
	var baseline_y := target_bowl_y + BOWL_R_OUT * ws
	var label_y := baseline_y - ascent

	return {
		"vp_sz": vp_sz,
		"fused_w": fused_w,
		"s0": s0,
		"fused_center": fused_center,
		"safe_center": safe_center,
		"ws": ws,
		"font_px": font_px,
		"left_fused_cx": fused_center.x - (700.0 - BOWL_CX_L) * s0,
		"right_fused_cx": fused_center.x + (BOWL_CX_R - 700.0) * s0,
		"fused_cy": fused_center.y - (MARK_H * 0.5 - BOWL_CY) * s0,
		"left_target_cx": left_target_cx,
		"right_target_cx": right_target_cx,
		"target_bowl_y": target_bowl_y,
		"ocket_x": ocket_x,
		"ocket_w": ceilf(ocket_sz.x + 12.0),
		"lay_x": lay_x,
		"lay_w": ceilf(lay_sz.x + 12.0),
		"label_y": label_y,
		"label_h": label_h,
		"total_wordmark_w": total_w,
		"baseline_y": baseline_y,
	}


func _place_p_for_bowl(node: TextureRect, bowl_center: Vector2, unit_scale: float) -> void:
	var sz := Vector2(P_SVG_W, P_SVG_H) * unit_scale
	var pivot := Vector2(BOWL_CX_L + P_SVG_PAD, BOWL_CY + P_SVG_PAD) * unit_scale
	node.size = sz
	node.pivot_offset = pivot
	node.position = bowl_center - pivot


func _apply_initial_fused_pose(lay: Dictionary) -> void:
	var s0 := float(lay["s0"])
	var f_cy := float(lay["fused_cy"])
	var l_cx := float(lay["left_fused_cx"])
	var r_cx := float(lay["right_fused_cx"])
	var fc: Vector2 = lay["fused_center"]

	# Ambient bloom centered behind logo
	var bloom_d := maxf(float(lay["fused_w"]) * 2.5, 420.0)
	_ambient_bloom.size = Vector2(bloom_d, bloom_d)
	_ambient_bloom.position = fc - _ambient_bloom.size * 0.5
	_ambient_bloom.modulate.a = 0.0

	# Bridge (behind p and q)
	_bridge.size = Vector2(BRIDGE_SVG_W, BRIDGE_SVG_H) * s0
	_bridge.pivot_offset = _bridge.size * 0.5
	_bridge.position = Vector2(fc.x, f_cy) - _bridge.pivot_offset
	_bridge.scale = Vector2.ONE
	_bridge.modulate.a = 1.0

	# Left 'p' & Right mirrored 'q'
	_place_p_for_bowl(_left_p, Vector2(l_cx, f_cy), s0)
	_left_p.rotation_degrees = 0.0
	_left_p.scale = Vector2.ONE
	_left_p.modulate.a = 1.0

	_place_p_for_bowl(_right_q, Vector2(r_cx, f_cy), s0)
	_right_q.rotation_degrees = 0.0
	_right_q.scale = Vector2(-1.0, 1.0)
	_right_q.modulate.a = 1.0

	# Cyan D-pad & 4-dot diamond + subtle radial glow
	var icon_sz := Vector2(ICON_SVG_SZ, ICON_SVG_SZ) * s0
	var glow_sz := icon_sz * 1.9
	_dpad.size = icon_sz
	_dpad.pivot_offset = icon_sz * 0.5
	_dpad.position = Vector2(l_cx, f_cy) - _dpad.pivot_offset
	_dpad.scale = Vector2.ONE
	_dpad.modulate.a = 1.0

	_buttons.size = icon_sz
	_buttons.pivot_offset = icon_sz * 0.5
	_buttons.position = Vector2(r_cx, f_cy) - _buttons.pivot_offset
	_buttons.scale = Vector2.ONE
	_buttons.modulate.a = 1.0

	for g_pair in [[_dpad_glow, l_cx], [_buttons_glow, r_cx]]:
		var gn: TextureRect = g_pair[0]
		gn.size = glow_sz
		gn.pivot_offset = glow_sz * 0.5
		gn.position = Vector2(float(g_pair[1]), f_cy) - gn.pivot_offset
		gn.scale = Vector2.ONE
		gn.modulate.a = 0.0

	# Wordmark left-to-right clip-width masks (labels anchored at x=0 so 'o' and 'l' appear FIRST, never clipped!)
	var font_px := int(lay["font_px"])
	_ocket_label.add_theme_font_size_override("font_size", font_px)
	_lay_label.add_theme_font_size_override("font_size", font_px)

	_ocket_mask.position = Vector2(round(float(lay["ocket_x"])), round(float(lay["label_y"])))
	_ocket_mask.size = Vector2(0.0, float(lay["label_h"]))
	_ocket_label.size = Vector2(float(lay["ocket_w"]), float(lay["label_h"]))
	_ocket_label.position = Vector2.ZERO
	_ocket_mask.modulate.a = 1.0

	_lay_mask.position = Vector2(round(float(lay["lay_x"])), round(float(lay["label_y"])))
	_lay_mask.size = Vector2(0.0, float(lay["label_h"]))
	_lay_label.size = Vector2(float(lay["lay_w"]), float(lay["label_h"]))
	_lay_label.position = Vector2.ZERO
	_lay_mask.modulate.a = 1.0


func _play_reduced_motion_sequence() -> void:
	_ambient_bloom.modulate.a = 0.10
	var tw := create_tween()
	_active_tween = tw
	# Hold static pq 0.30s
	tw.tween_interval(0.30)
	# Cross-fade cleanly to settled wordmark
	tw.tween_callback(_snap_to_wordmark_hidden)
	tw.set_parallel(true)
	tw.tween_property(_ocket_mask, "modulate:a", 1.0, 0.16)
	tw.tween_property(_lay_mask, "modulate:a", 1.0, 0.16)
	tw.tween_property(_left_p, "modulate:a", 1.0, 0.16)
	tw.tween_property(_right_q, "modulate:a", 1.0, 0.16)
	tw.chain().set_parallel(false)
	tw.tween_callback(_play_reveal_feedback)
	tw.tween_interval(0.50)
	tw.tween_callback(func() -> void: _sequence_done = true)


func _snap_to_wordmark_hidden() -> void:
	var ws := float(_layout["ws"])
	var ty := float(_layout["target_bowl_y"])
	_bridge.modulate.a = 0.0
	_dpad.modulate.a = 0.0
	_buttons.modulate.a = 0.0
	_dpad_glow.modulate.a = 0.0
	_buttons_glow.modulate.a = 0.0
	_place_p_for_bowl(_left_p, Vector2(float(_layout["left_target_cx"]), ty), ws)
	_place_p_for_bowl(_right_q, Vector2(float(_layout["right_target_cx"]), ty), ws)
	_left_p.rotation_degrees = STEM_TILT_DEG
	_right_q.rotation_degrees = STEM_TILT_DEG
	_left_p.scale = Vector2.ONE
	_right_q.scale = Vector2.ONE
	_left_p.modulate.a = 0.0
	_right_q.modulate.a = 0.0
	_ocket_label.position = Vector2.ZERO
	_lay_label.position = Vector2.ZERO
	_ocket_mask.size.x = float(_layout["ocket_w"])
	_lay_mask.size.x = float(_layout["lay_w"])
	_ocket_mask.modulate.a = 0.0
	_lay_mask.modulate.a = 0.0


func _play_standard_sequence() -> void:
	var s0 := float(_layout["s0"])
	var ws := float(_layout["ws"])
	var ratio := ws / maxf(0.0001, s0)
	var l_target_cx := float(_layout["left_target_cx"])
	var r_target_cx := float(_layout["right_target_cx"])
	var t_cy := float(_layout["target_bowl_y"])
	var l_pivot := Vector2(BOWL_CX_L + P_SVG_PAD, BOWL_CY + P_SVG_PAD) * s0
	var l_target_pos := Vector2(l_target_cx, t_cy) - l_pivot
	var r_target_pos := Vector2(r_target_cx, t_cy) - l_pivot

	var tw := create_tween()
	_active_tween = tw

	# Stage 1 (0.00-0.20s): Seamless handoff + ambient bloom + subtle cyan pulse
	tw.set_parallel(true)
	tw.tween_property(_ambient_bloom, "modulate:a", 0.14, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_dpad, "scale", Vector2(1.08, 1.08), 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_buttons, "scale", Vector2(1.08, 1.08), 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_dpad_glow, "modulate:a", 0.24, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_buttons_glow, "modulate:a", 0.24, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	tw.chain().set_parallel(true)
	tw.tween_property(_dpad, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_buttons, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_dpad_glow, "modulate:a", 0.08, 0.10)
	tw.tween_property(_buttons_glow, "modulate:a", 0.08, 0.10)

	# Stage 2 (0.20-0.46s): Bridge shrinks, cyan icons fade/shrink, p & q glide toward wordmark slots
	tw.chain().set_parallel(true)
	tw.tween_property(_bridge, "scale:x", 0.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_bridge, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_dpad, "scale", Vector2.ZERO, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_dpad, "modulate:a", 0.0, 0.18)
	tw.tween_property(_buttons, "scale", Vector2.ZERO, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_buttons, "modulate:a", 0.0, 0.18)
	tw.tween_property(_dpad_glow, "modulate:a", 0.0, 0.16)
	tw.tween_property(_buttons_glow, "modulate:a", 0.0, 0.16)
	tw.tween_property(_left_p, "position", l_target_pos, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_right_q, "position", r_target_pos, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_left_p, "scale", Vector2(ratio, ratio), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_right_q, "scale", Vector2(-ratio, ratio), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_left_p, "rotation_degrees", STEM_TILT_DEG, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# Stage 3 (0.46-0.76s): Mirror flip right 'q' -> upright 'p' with subtle 0.06 squash/bounce
	tw.chain().set_parallel(true)
	tw.tween_property(_right_q, "scale:x", ratio, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_right_q, "rotation_degrees", STEM_TILT_DEG, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_right_q, "scale:y", ratio * 1.06, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_right_q, "scale:y", ratio, 0.13).set_delay(0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(0.30)

	# Stage 4 (0.76-1.24s): Left-to-right clip-width wipe reveals 'po..cket' and 'pl..ay' cleanly!
	var ocket_w := float(_layout["ocket_w"])
	var lay_w := float(_layout["lay_w"])
	tw.chain().tween_callback(_play_reveal_feedback)
	tw.set_parallel(true)
	tw.tween_property(_ocket_mask, "size:x", ocket_w, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_lay_mask, "size:x", lay_w, 0.32).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ambient_bloom, "modulate:a", 0.12, 0.40)
	tw.tween_interval(0.48)

	# Stage 5 (1.24-1.58s): Crisp hold of full 'pocket play' wordmark, then immediate Hub handoff
	tw.chain().set_parallel(false)
	tw.tween_interval(0.34)
	tw.tween_callback(func() -> void: _sequence_done = true)


func _play_reveal_feedback() -> void:
	if _chime_played or _skip_requested:
		return
	_chime_played = true
	if _sfx != null:
		_sfx.play_sfx("startup", 0)
	Motion.haptic(16, 0.45)


func _gui_input(event: InputEvent) -> void:
	if _transitioning or _skip_requested or _elapsed < SKIP_ALLOWED_AFTER:
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		request_skip()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		request_skip()


func request_skip() -> void:
	if _transitioning or _skip_requested:
		return
	_skip_requested = true
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null
	_sequence_done = true


func _process(delta: float) -> void:
	_elapsed += delta
	if not _sequence_done or _transitioning:
		return
	if _threaded_requested:
		var status := ResourceLoader.load_threaded_get_status(HUB_SCENE_PATH)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var packed := ResourceLoader.load_threaded_get(HUB_SCENE_PATH) as PackedScene
		_begin_exit_to_hub(packed)
	else:
		_begin_exit_to_hub(load(HUB_SCENE_PATH) as PackedScene)


func _begin_exit_to_hub(packed: PackedScene) -> void:
	if _transitioning:
		return
	_transitioning = true
	set_process(false)
	var fade_dur := 0.10 if _skip_requested else (0.08 if Motion.reduced_motion else 0.16)
	var tree := get_tree()
	if DisplayServer.get_name() == "headless" or packed == null or tree == null:
		_change_to_hub(packed)
		return
	# Keep BootSplash painted on top inside a handoff CanvasLayer while HubMain instantiates
	# and renders its first frame underneath — eliminating any blank dark flash between scenes.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var overlay_layer := CanvasLayer.new()
	overlay_layer.name = "BootSplashHandoffLayer"
	overlay_layer.layer = 95
	tree.root.add_child(overlay_layer)
	var old_parent := get_parent()
	if old_parent != null:
		old_parent.remove_child(self)
	overlay_layer.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var hub := packed.instantiate()
	tree.root.add_child(hub)
	tree.current_scene = hub

	await tree.process_frame
	if not is_instance_valid(self) or not is_instance_valid(overlay_layer):
		return
	await tree.process_frame
	if not is_instance_valid(self) or not is_instance_valid(overlay_layer):
		return

	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, fade_dur)
	tw.tween_callback(func() -> void:
		if is_instance_valid(overlay_layer):
			overlay_layer.queue_free()
	)


func _change_to_hub(packed: PackedScene) -> void:
	if packed != null and get_tree() != null:
		get_tree().change_scene_to_packed(packed)
	elif get_tree() != null:
		get_tree().change_scene_to_file(HUB_SCENE_PATH)


func get_layout_metrics() -> Dictionary:
	return _layout
