class_name SuitIcon
extends Control
## Crisp procedural vector playing-card suit pip (0=Spade, 1=Heart, 2=Diamond, 3=Club).
## Avoids Android NotoColorEmoji glyph substitution so custom theme colors always apply cleanly.

@export_range(0, 3) var suit: int = 0:
	set(v):
		suit = clampi(v, 0, 3)
		queue_redraw()

@export var suit_color: Color = Color.WHITE:
	set(v):
		suit_color = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(p_suit: int, p_color: Color, p_min_size: Vector2 = Vector2(14.0, 14.0)) -> void:
	suit = p_suit
	suit_color = p_color
	custom_minimum_size = p_min_size
	size = p_min_size
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 1.0:
		return
	var ox := (size.x - s) * 0.5
	var oy := (size.y - s) * 0.5
	var o := Vector2(ox, oy)

	match suit:
		0: # Spade
			var r := 0.205 * s
			draw_circle(o + Vector2(0.30 * s, 0.56 * s), r, suit_color, true, -1.0, true)
			draw_circle(o + Vector2(0.70 * s, 0.56 * s), r, suit_color, true, -1.0, true)
			var crown := PackedVector2Array([
				o + Vector2(0.50 * s, 0.06 * s),
				o + Vector2(0.895 * s, 0.49 * s),
				o + Vector2(0.85 * s, 0.65 * s),
				o + Vector2(0.50 * s, 0.62 * s),
				o + Vector2(0.15 * s, 0.65 * s),
				o + Vector2(0.105 * s, 0.49 * s),
			])
			draw_colored_polygon(crown, suit_color)
			var stem := PackedVector2Array([
				o + Vector2(0.45 * s, 0.58 * s),
				o + Vector2(0.55 * s, 0.58 * s),
				o + Vector2(0.67 * s, 0.94 * s),
				o + Vector2(0.33 * s, 0.94 * s),
			])
			draw_colored_polygon(stem, suit_color)
		1: # Heart
			var r := 0.22 * s
			draw_circle(o + Vector2(0.30 * s, 0.34 * s), r, suit_color, true, -1.0, true)
			draw_circle(o + Vector2(0.70 * s, 0.34 * s), r, suit_color, true, -1.0, true)
			var body := PackedVector2Array([
				o + Vector2(0.092 * s, 0.41 * s),
				o + Vector2(0.50 * s, 0.26 * s),
				o + Vector2(0.908 * s, 0.41 * s),
				o + Vector2(0.75 * s, 0.67 * s),
				o + Vector2(0.50 * s, 0.93 * s),
				o + Vector2(0.25 * s, 0.67 * s),
			])
			draw_colored_polygon(body, suit_color)
		2: # Diamond
			var pts := PackedVector2Array([
				o + Vector2(0.50 * s, 0.06 * s),
				o + Vector2(0.88 * s, 0.50 * s),
				o + Vector2(0.50 * s, 0.94 * s),
				o + Vector2(0.12 * s, 0.50 * s),
			])
			draw_colored_polygon(pts, suit_color)
		3: # Club
			var r := 0.205 * s
			draw_circle(o + Vector2(0.50 * s, 0.28 * s), r, suit_color, true, -1.0, true)
			draw_circle(o + Vector2(0.28 * s, 0.56 * s), r, suit_color, true, -1.0, true)
			draw_circle(o + Vector2(0.72 * s, 0.56 * s), r, suit_color, true, -1.0, true)
			var hub := PackedVector2Array([
				o + Vector2(0.35 * s, 0.36 * s),
				o + Vector2(0.65 * s, 0.36 * s),
				o + Vector2(0.68 * s, 0.62 * s),
				o + Vector2(0.32 * s, 0.62 * s),
			])
			draw_colored_polygon(hub, suit_color)
			var stem := PackedVector2Array([
				o + Vector2(0.45 * s, 0.58 * s),
				o + Vector2(0.55 * s, 0.58 * s),
				o + Vector2(0.67 * s, 0.94 * s),
				o + Vector2(0.33 * s, 0.94 * s),
			])
			draw_colored_polygon(stem, suit_color)
