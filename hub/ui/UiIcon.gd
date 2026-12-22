class_name UiIcon
extends Control
## Crisp resolution-independent vector UI glyph to avoid platform emoji fallback mismatches.

@export var kind: String = "dot":
	set(v):
		kind = v
		queue_redraw()

@export var icon_color: Color = Color.WHITE:
	set(v):
		icon_color = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(p_kind: String, p_color: Color, p_size: Vector2 = Vector2(14.0, 14.0)) -> void:
	kind = p_kind
	icon_color = p_color
	custom_minimum_size = p_size
	size = p_size
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 1.0:
		return
	var ox := (size.x - s) * 0.5
	var oy := (size.y - s) * 0.5
	var o := Vector2(ox, oy)
	var stroke := maxf(1.5, s * 0.12)

	match kind:
		"dot":
			draw_circle(o + Vector2(0.5, 0.5) * s, s * 0.28, icon_color, true, -1.0, true)
		"check":
			var pts := PackedVector2Array([
				o + Vector2(0.20, 0.54) * s,
				o + Vector2(0.42, 0.75) * s,
				o + Vector2(0.82, 0.28) * s,
			])
			draw_polyline(pts, icon_color, stroke, true)
		"back":
			var bpts := PackedVector2Array([
				o + Vector2(0.66, 0.20) * s,
				o + Vector2(0.32, 0.50) * s,
				o + Vector2(0.66, 0.80) * s,
			])
			draw_polyline(bpts, icon_color, maxf(1.8, stroke * 1.1), true)
		"play":
			var tri := PackedVector2Array([
				o + Vector2(0.26, 0.18) * s,
				o + Vector2(0.82, 0.50) * s,
				o + Vector2(0.26, 0.82) * s,
			])
			draw_colored_polygon(tri, icon_color)
		"lan":
			var c := o + Vector2(0.50, 0.76) * s
			draw_circle(c, s * 0.11, icon_color, true, -1.0, true)
			draw_arc(c, s * 0.34, deg_to_rad(-140.0), deg_to_rad(-40.0), 16, icon_color, stroke, true)
			draw_arc(c, s * 0.58, deg_to_rad(-138.0), deg_to_rad(-42.0), 20, icon_color, stroke, true)
		"globe":
			var c := o + Vector2(0.50, 0.50) * s
			var r := s * 0.38
			draw_arc(c, r, 0.0, TAU, 28, icon_color, stroke, true)
			draw_line(o + Vector2(0.14, 0.50) * s, o + Vector2(0.86, 0.50) * s, icon_color, stroke * 0.85, true)
			draw_line(o + Vector2(0.50, 0.14) * s, o + Vector2(0.50, 0.86) * s, icon_color, stroke * 0.85, true)
			draw_arc(c + Vector2(0.24 * s, 0.0), r * 0.86, deg_to_rad(132.0), deg_to_rad(228.0), 14, icon_color, stroke * 0.8, true)
			draw_arc(c - Vector2(0.24 * s, 0.0), r * 0.86, deg_to_rad(-48.0), deg_to_rad(48.0), 14, icon_color, stroke * 0.8, true)
		"lock":
			var body_rect := Rect2(o + Vector2(0.22, 0.45) * s, Vector2(0.56, 0.42) * s)
			draw_rect(body_rect, icon_color, true)
			draw_arc(o + Vector2(0.50, 0.45) * s, s * 0.19, PI, TAU, 16, icon_color, stroke, true)
		"palette":
			var c := o + Vector2(0.50, 0.50) * s
			draw_arc(c, s * 0.36, 0.0, TAU, 24, icon_color, stroke, true)
			draw_circle(o + Vector2(0.36, 0.42) * s, s * 0.075, icon_color, true, -1.0, true)
			draw_circle(o + Vector2(0.56, 0.34) * s, s * 0.075, icon_color, true, -1.0, true)
			draw_circle(o + Vector2(0.62, 0.56) * s, s * 0.075, icon_color, true, -1.0, true)
		"sound_on":
			var body := PackedVector2Array([
				o + Vector2(0.18, 0.38) * s,
				o + Vector2(0.35, 0.38) * s,
				o + Vector2(0.56, 0.22) * s,
				o + Vector2(0.56, 0.78) * s,
				o + Vector2(0.35, 0.62) * s,
				o + Vector2(0.18, 0.62) * s,
			])
			draw_colored_polygon(body, icon_color)
			draw_arc(o + Vector2(0.56, 0.50) * s, s * 0.20, deg_to_rad(-48.0), deg_to_rad(48.0), 12, icon_color, stroke, true)
			draw_arc(o + Vector2(0.56, 0.50) * s, s * 0.34, deg_to_rad(-48.0), deg_to_rad(48.0), 14, icon_color, stroke, true)
		"sound_off":
			var body := PackedVector2Array([
				o + Vector2(0.18, 0.38) * s,
				o + Vector2(0.35, 0.38) * s,
				o + Vector2(0.56, 0.22) * s,
				o + Vector2(0.56, 0.78) * s,
				o + Vector2(0.35, 0.62) * s,
				o + Vector2(0.18, 0.62) * s,
			])
			draw_colored_polygon(body, icon_color)
			draw_line(o + Vector2(0.66, 0.36) * s, o + Vector2(0.86, 0.64) * s, icon_color, stroke, true)
			draw_line(o + Vector2(0.86, 0.36) * s, o + Vector2(0.66, 0.64) * s, icon_color, stroke, true)
		"history":
			var hc := o + Vector2(0.50, 0.50) * s
			draw_arc(hc, s * 0.37, 0.0, TAU, 24, icon_color, stroke, true)
			draw_line(hc, o + Vector2(0.50, 0.28) * s, icon_color, stroke, true)
			draw_line(hc, o + Vector2(0.68, 0.56) * s, icon_color, stroke, true)
		"refresh":
			var rc := o + Vector2(0.50, 0.50) * s
			draw_arc(rc, s * 0.34, deg_to_rad(30.0), deg_to_rad(320.0), 20, icon_color, stroke, true)
			var tip := rc + Vector2(cos(deg_to_rad(320.0)), sin(deg_to_rad(320.0))) * (s * 0.34)
			var apts := PackedVector2Array([tip + Vector2(-0.18, -0.02) * s, tip + Vector2(0.06, 0.06) * s, tip + Vector2(0.04, -0.20) * s])
			draw_colored_polygon(apts, icon_color)
		"copy":
			draw_rect(Rect2(o + Vector2(0.32, 0.20) * s, Vector2(0.46, 0.50) * s), icon_color, false, stroke)
			draw_line(o + Vector2(0.20, 0.34) * s, o + Vector2(0.20, 0.80) * s, icon_color, stroke, true)
			draw_line(o + Vector2(0.20, 0.80) * s, o + Vector2(0.64, 0.80) * s, icon_color, stroke, true)
		"qr":
			var qm := s * 0.14
			var bs := s * 0.32
			draw_rect(Rect2(o + Vector2(qm, qm), Vector2(bs, bs)), icon_color, false, stroke)
			draw_rect(Rect2(o + Vector2(s - qm - bs, qm), Vector2(bs, bs)), icon_color, false, stroke)
			draw_rect(Rect2(o + Vector2(qm, s - qm - bs), Vector2(bs, bs)), icon_color, false, stroke)
			draw_rect(Rect2(o + Vector2(0.56, 0.56) * s, Vector2(0.12, 0.12) * s), icon_color, true)
			draw_rect(Rect2(o + Vector2(0.72, 0.72) * s, Vector2(0.12, 0.12) * s), icon_color, true)
			draw_rect(Rect2(o + Vector2(0.56, 0.72) * s, Vector2(0.10, 0.10) * s), icon_color, true)
