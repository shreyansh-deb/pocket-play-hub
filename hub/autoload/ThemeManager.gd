extends Node
## Client-side visual theme manager for Table Background & Card Deck presets.
## Persists selections locally in user://settings.cfg without affecting networked game state.

signal theme_changed

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "theme"

const TABLE_THEMES: Array[Dictionary] = [
	{
		"id": "classic_felt",
		"name": "Classic Felt",
		"bg_primary": Color(0.055, 0.255, 0.176, 1.0),
		"bg_surface": Color(0.082, 0.345, 0.243, 1.0),
		"bg_elevated": Color(0.039, 0.184, 0.125, 1.0),
		"border": Color(0.180, 0.561, 0.396, 1.0),
		"accent": Color(0.204, 0.827, 0.600, 1.0),
		"text_primary": Color(0.945, 0.973, 0.957, 1.0),
		"text_muted": Color(0.725, 0.867, 0.796, 1.0),
	},
	{
		"id": "midnight_slate",
		"name": "Midnight Slate",
		"bg_primary": Color(0.059, 0.090, 0.165, 1.0),
		"bg_surface": Color(0.118, 0.161, 0.231, 1.0),
		"bg_elevated": Color(0.086, 0.125, 0.196, 1.0),
		"border": Color(0.220, 0.741, 0.973, 0.65),
		"accent": Color(0.220, 0.741, 0.973, 1.0),
		"text_primary": Color(0.973, 0.980, 0.988, 1.0),
		"text_muted": Color(0.580, 0.639, 0.722, 1.0),
	},
	{
		"id": "deep_crimson",
		"name": "Deep Crimson",
		"bg_primary": Color(0.212, 0.047, 0.090, 1.0),
		"bg_surface": Color(0.310, 0.075, 0.133, 1.0),
		"bg_elevated": Color(0.153, 0.031, 0.063, 1.0),
		"border": Color(0.882, 0.114, 0.282, 0.75),
		"accent": Color(0.984, 0.443, 0.522, 1.0),
		"text_primary": Color(1.000, 0.945, 0.949, 1.0),
		"text_muted": Color(0.910, 0.706, 0.737, 1.0),
	},
	{
		"id": "warm_walnut",
		"name": "Warm Walnut",
		"bg_primary": Color(0.161, 0.106, 0.071, 1.0),
		"bg_surface": Color(0.235, 0.157, 0.106, 1.0),
		"bg_elevated": Color(0.118, 0.075, 0.047, 1.0),
		"border": Color(0.851, 0.467, 0.024, 0.75),
		"accent": Color(0.961, 0.620, 0.043, 1.0),
		"text_primary": Color(0.996, 0.953, 0.780, 1.0),
		"text_muted": Color(0.847, 0.737, 0.580, 1.0),
	},
]

const CARD_THEMES: Array[Dictionary] = [
	{
		"id": "classic_white",
		"name": "Classic White",
		"card_bg": Color(0.980, 0.980, 0.980, 1.0),
		"card_border": Color(0.796, 0.835, 0.882, 1.0),
		"card_text": Color(0.059, 0.090, 0.165, 1.0),
		"suit_red": Color(0.863, 0.149, 0.149, 1.0),
		"suit_black": Color(0.059, 0.090, 0.165, 1.0),
		"card_back": Color(0.114, 0.306, 0.847, 1.0),
		"card_back_accent": Color(0.576, 0.773, 0.992, 1.0),
	},
	{
		"id": "dark_minimal",
		"name": "Dark Minimal",
		"card_bg": Color(0.094, 0.094, 0.106, 1.0),
		"card_border": Color(0.322, 0.322, 0.357, 1.0),
		"card_text": Color(0.957, 0.957, 0.961, 1.0),
		"suit_red": Color(0.973, 0.443, 0.443, 1.0),
		"suit_black": Color(0.894, 0.894, 0.906, 1.0),
		"card_back": Color(0.153, 0.153, 0.165, 1.0),
		"card_back_accent": Color(0.631, 0.631, 0.667, 1.0),
	},
	{
		"id": "high_contrast_neo",
		"name": "High-Contrast Neo",
		"card_bg": Color(0.024, 0.035, 0.075, 1.0),
		"card_border": Color(0.133, 0.827, 0.933, 1.0),
		"card_text": Color(0.992, 0.878, 0.278, 1.0),
		"suit_red": Color(1.000, 0.180, 0.388, 1.0),
		"suit_black": Color(0.133, 0.827, 0.933, 1.0),
		"card_back": Color(0.008, 0.024, 0.090, 1.0),
		"card_back_accent": Color(0.133, 0.827, 0.933, 1.0),
	},
]

var current_table_theme_id: String = "classic_felt"
var current_card_theme_id: String = "classic_white"


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved_table := str(cfg.get_value(SETTINGS_SECTION, "table_theme_id", current_table_theme_id))
		var saved_card := str(cfg.get_value(SETTINGS_SECTION, "card_theme_id", current_card_theme_id))
		if _find_theme(TABLE_THEMES, saved_table) != null:
			current_table_theme_id = saved_table
		if _find_theme(CARD_THEMES, saved_card) != null:
			current_card_theme_id = saved_card


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SETTINGS_SECTION, "table_theme_id", current_table_theme_id)
	cfg.set_value(SETTINGS_SECTION, "card_theme_id", current_card_theme_id)
	cfg.save(SETTINGS_PATH)


func set_table_theme(theme_id: String) -> void:
	if _find_theme(TABLE_THEMES, theme_id) == null:
		return
	if current_table_theme_id == theme_id:
		return
	current_table_theme_id = theme_id
	save_settings()
	theme_changed.emit()


func set_card_theme(theme_id: String) -> void:
	if _find_theme(CARD_THEMES, theme_id) == null:
		return
	if current_card_theme_id == theme_id:
		return
	current_card_theme_id = theme_id
	save_settings()
	theme_changed.emit()


func get_table_theme() -> Dictionary:
	var found = _find_theme(TABLE_THEMES, current_table_theme_id)
	return (found as Dictionary).duplicate() if found != null else TABLE_THEMES[0].duplicate()


func get_card_theme() -> Dictionary:
	var found = _find_theme(CARD_THEMES, current_card_theme_id)
	return (found as Dictionary).duplicate() if found != null else CARD_THEMES[0].duplicate()


func get_table_themes() -> Array[Dictionary]:
	return TABLE_THEMES.duplicate(true)


func get_card_themes() -> Array[Dictionary]:
	return CARD_THEMES.duplicate(true)


func _find_theme(list: Array[Dictionary], theme_id: String):
	for item in list:
		if item["id"] == theme_id:
			return item
	return null


func make_stylebox(bg: Color, border: Color, radius: int, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


func style_button(btn: Control, bg: Color, border: Color, text_col: Color, radius: int, border_w: int = 1) -> void:
	btn.add_theme_stylebox_override("normal", make_stylebox(bg, border, radius, border_w))
	btn.add_theme_stylebox_override("hover", make_stylebox(bg.lightened(0.08), border.lightened(0.1), radius, border_w))
	btn.add_theme_stylebox_override("pressed", make_stylebox(bg.darkened(0.10), border, radius, border_w))
	btn.add_theme_stylebox_override("focus", make_stylebox(bg, border, radius, maxi(2, border_w)))
	btn.add_theme_stylebox_override("disabled", make_stylebox(bg.darkened(0.30), border * Color(1, 1, 1, 0.35), radius, 1))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	btn.add_theme_color_override("font_disabled_color", text_col * Color(1, 1, 1, 0.42))
