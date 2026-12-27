class_name UnoCardData
extends RefCounted
## Pure UNO card value object and color/point/symbol lookup helpers.
## Supports UNO Classic (108), UNO No Mercy (168), and double-sided UNO Flip (112).

enum DeckSide {
	LIGHT = 0,
	DARK = 1,
}

enum CardColor {
	RED = 0,
	YELLOW = 1,
	GREEN = 2,
	BLUE = 3,
	WILD = 4,
	# UNO Flip Dark Side palette
	PINK = 5,
	TEAL = 6,
	ORANGE = 7,
	PURPLE = 8,
}

enum CardValue {
	ZERO = 0,
	ONE = 1,
	TWO = 2,
	THREE = 3,
	FOUR = 4,
	FIVE = 5,
	SIX = 6,
	SEVEN = 7,
	EIGHT = 8,
	NINE = 9,
	SKIP = 10,
	REVERSE = 11,
	DRAW_TWO = 12,
	WILD = 13,
	WILD_DRAW_FOUR = 14,
	# UNO Show 'Em No Mercy additions
	DRAW_FOUR = 15,
	SKIP_EVERYONE = 16,
	DISCARD_ALL = 17,
	WILD_REVERSE_DRAW_FOUR = 18,
	WILD_DRAW_SIX = 19,
	WILD_DRAW_TEN = 20,
	WILD_COLOR_ROULETTE = 21,
	# UNO Flip Light & Dark Side additions
	DRAW_ONE = 22,
	FLIP = 23,
	DRAW_FIVE = 24,
	WILD_DRAW_TWO = 25,
	WILD_DRAW_COLOR = 26,
	# Liar's UNO addition
	LIARS_WILD = 27,
}

const COLOR_HEX := {
	CardColor.RED: "#D72600",
	CardColor.YELLOW: "#ECD407",
	CardColor.GREEN: "#379711",
	CardColor.BLUE: "#0956BF",
	CardColor.WILD: "#141416",
	CardColor.PINK: "#D81B60",
	CardColor.TEAL: "#00897B",
	CardColor.ORANGE: "#EF6C00",
	CardColor.PURPLE: "#6A1B9A",
}

const COLOR_NAMES := {
	CardColor.RED: "Red",
	CardColor.YELLOW: "Yellow",
	CardColor.GREEN: "Green",
	CardColor.BLUE: "Blue",
	CardColor.WILD: "Wild",
	CardColor.PINK: "Pink",
	CardColor.TEAL: "Teal",
	CardColor.ORANGE: "Orange",
	CardColor.PURPLE: "Purple",
}

var instance_id: int = -1
var color: int = CardColor.RED
var value: int = CardValue.ZERO


func _init(p_id: int = -1, p_color: int = CardColor.RED, p_value: int = CardValue.ZERO) -> void:
	instance_id = p_id
	color = p_color
	value = p_value


func to_dict() -> Dictionary:
	return {
		"instance_id": instance_id,
		"color": color,
		"value": value,
	}


static func from_dict(d: Dictionary) -> UnoCardData:
	return UnoCardData.new(
		int(d.get("instance_id", -1)),
		int(d.get("color", CardColor.RED)),
		int(d.get("value", CardValue.ZERO))
	)


static func color_to_color(c: int) -> Color:
	return Color(str(COLOR_HEX.get(c, "#181A20")))


static func color_name(c: int) -> String:
	return str(COLOR_NAMES.get(c, "Wild"))


static func is_dark_color(c: int) -> bool:
	return c >= CardColor.PINK and c <= CardColor.PURPLE


static func side_colors(side: int) -> Array[int]:
	if side == DeckSide.DARK:
		return [CardColor.PINK, CardColor.TEAL, CardColor.ORANGE, CardColor.PURPLE]
	return [CardColor.RED, CardColor.YELLOW, CardColor.GREEN, CardColor.BLUE]


static func is_valid_color_for_side(c: int, side: int) -> bool:
	return side_colors(side).has(c)


static func face_for_side(d: Dictionary, side: int) -> Dictionary:
	if d.has("light") and d.has("dark"):
		var key := "dark" if side == DeckSide.DARK else "light"
		var face: Dictionary = d.get(key, {})
		return {
			"instance_id": int(d.get("instance_id", -1)),
			"side": side,
			"color": int(face.get("color", CardColor.PINK if side == DeckSide.DARK else CardColor.RED)),
			"value": int(face.get("value", CardValue.ONE)),
		}
	var out := d.duplicate()
	if not out.has("side"):
		out["side"] = DeckSide.DARK if is_dark_color(int(out.get("color", 0))) else DeckSide.LIGHT
	return out


static func is_number_value(v: int) -> bool:
	return v >= CardValue.ZERO and v <= CardValue.NINE


static func is_action_value(v: int) -> bool:
	return v in [
		CardValue.SKIP,
		CardValue.REVERSE,
		CardValue.DRAW_TWO,
		CardValue.DRAW_FOUR,
		CardValue.SKIP_EVERYONE,
		CardValue.DISCARD_ALL,
		CardValue.DRAW_ONE,
		CardValue.FLIP,
		CardValue.DRAW_FIVE,
	]


static func is_wild_value(v: int) -> bool:
	return v in [
		CardValue.WILD,
		CardValue.WILD_DRAW_FOUR,
		CardValue.WILD_REVERSE_DRAW_FOUR,
		CardValue.WILD_DRAW_SIX,
		CardValue.WILD_DRAW_TEN,
		CardValue.WILD_COLOR_ROULETTE,
		CardValue.WILD_DRAW_TWO,
		CardValue.WILD_DRAW_COLOR,
		CardValue.LIARS_WILD,
	]


static func draw_penalty_amount(v: int) -> int:
	match v:
		CardValue.DRAW_ONE:
			return 1
		CardValue.DRAW_TWO, CardValue.WILD_DRAW_TWO:
			return 2
		CardValue.DRAW_FOUR, CardValue.WILD_DRAW_FOUR, CardValue.WILD_REVERSE_DRAW_FOUR:
			return 4
		CardValue.DRAW_FIVE:
			return 5
		CardValue.WILD_DRAW_SIX:
			return 6
		CardValue.WILD_DRAW_TEN:
			return 10
	return 0


static func card_points(v: int) -> int:
	if is_number_value(v):
		return v
	if is_action_value(v):
		return 20
	if is_wild_value(v):
		return 50
	return 0


static func flip_card_points(v: int) -> int:
	if is_number_value(v):
		return v
	match v:
		CardValue.DRAW_ONE:
			return 10
		CardValue.SKIP, CardValue.REVERSE, CardValue.FLIP, CardValue.DRAW_FIVE:
			return 20
		CardValue.SKIP_EVERYONE:
			return 30
		CardValue.WILD:
			return 40
		CardValue.WILD_DRAW_TWO:
			return 50
		CardValue.WILD_DRAW_COLOR:
			return 60
	return card_points(v)


static func value_short_label(v: int) -> String:
	if is_number_value(v):
		return str(v)
	match v:
		CardValue.SKIP:
			return "Skip"
		CardValue.REVERSE:
			return "Reverse"
		CardValue.DRAW_ONE:
			return "+1"
		CardValue.DRAW_TWO:
			return "+2"
		CardValue.DRAW_FOUR:
			return "+4"
		CardValue.DRAW_FIVE:
			return "+5"
		CardValue.SKIP_EVERYONE:
			return "Skip All"
		CardValue.DISCARD_ALL:
			return "Discard All"
		CardValue.FLIP:
			return "Flip"
		CardValue.WILD:
			return "W"
		CardValue.WILD_DRAW_TWO:
			return "+2"
		CardValue.WILD_DRAW_FOUR:
			return "+4"
		CardValue.WILD_REVERSE_DRAW_FOUR:
			return "Rev +4"
		CardValue.WILD_DRAW_SIX:
			return "+6"
		CardValue.WILD_DRAW_TEN:
			return "+10"
		CardValue.WILD_COLOR_ROULETTE:
			return "Roulette"
		CardValue.WILD_DRAW_COLOR:
			return "Draw Color"
		CardValue.LIARS_WILD:
			return "LIAR"
	return "?"


static func value_corner_label(v: int) -> String:
	if is_number_value(v):
		return str(v)
	match v:
		CardValue.SKIP:
			return "Ø"
		CardValue.REVERSE:
			return "⇄"
		CardValue.DRAW_ONE:
			return "+1"
		CardValue.DRAW_TWO:
			return "+2"
		CardValue.DRAW_FOUR:
			return "+4"
		CardValue.DRAW_FIVE:
			return "+5"
		CardValue.SKIP_EVERYONE:
			return "ØØ"
		CardValue.DISCARD_ALL:
			return "ALL"
		CardValue.FLIP:
			return "⇅"
		CardValue.WILD:
			return "W"
		CardValue.WILD_DRAW_TWO:
			return "+2"
		CardValue.WILD_DRAW_FOUR:
			return "+4"
		CardValue.WILD_REVERSE_DRAW_FOUR:
			return "⇄+4"
		CardValue.WILD_DRAW_SIX:
			return "+6"
		CardValue.WILD_DRAW_TEN:
			return "+10"
		CardValue.WILD_COLOR_ROULETTE:
			return "✦"
		CardValue.WILD_DRAW_COLOR:
			return "+C"
		CardValue.LIARS_WILD:
			return "LIAR"
	return "?"


static func value_display_name(v: int) -> String:
	if is_number_value(v):
		return str(v)
	match v:
		CardValue.SKIP:
			return "Skip"
		CardValue.REVERSE:
			return "Reverse"
		CardValue.DRAW_ONE:
			return "Draw One"
		CardValue.DRAW_TWO:
			return "Draw Two"
		CardValue.DRAW_FOUR:
			return "Draw Four"
		CardValue.DRAW_FIVE:
			return "Draw Five"
		CardValue.SKIP_EVERYONE:
			return "Skip Everyone"
		CardValue.DISCARD_ALL:
			return "Discard All"
		CardValue.FLIP:
			return "Flip"
		CardValue.WILD:
			return "Wild"
		CardValue.WILD_DRAW_TWO:
			return "Wild Draw Two"
		CardValue.WILD_DRAW_FOUR:
			return "Wild Draw Four"
		CardValue.WILD_REVERSE_DRAW_FOUR:
			return "Wild Reverse +4"
		CardValue.WILD_DRAW_SIX:
			return "Wild Draw 6"
		CardValue.WILD_DRAW_TEN:
			return "Wild Draw 10"
		CardValue.WILD_COLOR_ROULETTE:
			return "Wild Color Roulette"
		CardValue.WILD_DRAW_COLOR:
			return "Wild Draw Color"
		CardValue.LIARS_WILD:
			return "Liar's Wild"
	return "Card"


static func card_display_name(c: int, v: int) -> String:
	if is_wild_value(v) or c == CardColor.WILD:
		return value_display_name(v)
	return "%s %s" % [color_name(c), value_display_name(v)]


static func sort_key(d: Dictionary) -> int:
	return int(d.get("color", 0)) * 100 + int(d.get("value", 0)) * 4 + (int(d.get("instance_id", 0)) % 4)
