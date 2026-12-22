extends Node
## Client-side visual & tactile theme engine for Pocket Play Hub.
## Provides 5 tabletop surface themes with procedural rail/trim shaders,
## 3 card styles, Android safe-area helpers, Plus Jakarta Sans fonts, and micro-haptics.

signal theme_changed
signal sound_setting_changed(muted: bool)
signal fps_setting_changed(enabled: bool)

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "theme"
const AUDIO_SECTION := "audio"
const PREFS_SECTION := "prefs"
const SETTINGS_VERSION := 3

const TABLE_SHADER_PATH := "res://hub/shaders/table_surface.gdshader"
const VIGNETTE_SHADER_PATH := "res://hub/shaders/table_vignette.gdshader"
const FONT_SEMIBOLD_PATH := "res://hub/fonts/PlusJakartaSans-SemiBold.ttf"
const FONT_BOLD_PATH := "res://hub/fonts/PlusJakartaSans-Bold.ttf"

const TABLE_THEMES: Array[Dictionary] = [
	{
		"id": "oled_obsidian",
		"name": "OLED Obsidian",
		"is_light": false,
		"rail_color": Color(5.0 / 255.0, 6.0 / 255.0, 11.0 / 255.0, 1.0), # #05060B deeper outer frame
		"trim_color": Color(116.0 / 255.0, 123.0 / 255.0, 255.0 / 255.0, 0.28), # restrained violet hairline trim
		"bg_primary": Color(9.0 / 255.0, 11.0 / 255.0, 18.0 / 255.0, 1.0), # #090B12 Main background
		"bg_secondary": Color(14.0 / 255.0, 18.0 / 255.0, 32.0 / 255.0, 1.0), # #0E1220 Secondary background
		"bg_spotlight": Color(14.0 / 255.0, 18.0 / 255.0, 32.0 / 255.0, 1.0), # #0E1220 table spotlight alias
		"bg_surface": Color(20.0 / 255.0, 24.0 / 255.0, 39.0 / 255.0, 1.0), # #141827 Primary surface
		"bg_elevated": Color(26.0 / 255.0, 32.0 / 255.0, 49.0 / 255.0, 1.0), # #1A2031 Elevated surface
		"bg_pill": Color(26.0 / 255.0, 32.0 / 255.0, 49.0 / 255.0, 1.0), # #1A2031 Pill alias
		"bg_hover": Color(32.0 / 255.0, 38.0 / 255.0, 58.0 / 255.0, 1.0), # #20263A Hover / active-press surface
		"border": Color(1.0, 1.0, 1.0, 0.07), # Standard subtle border
		"border_elevated": Color(1.0, 1.0, 1.0, 0.12), # Elevated border
		"border_violet": Color(116.0 / 255.0, 123.0 / 255.0, 255.0 / 255.0, 0.45), # Violet accent border
		"border_cyan": Color(23.0 / 255.0, 200.0 / 255.0, 232.0 / 255.0, 0.40), # Cyan accent border
		"accent": Color(116.0 / 255.0, 123.0 / 255.0, 255.0 / 255.0, 1.0), # #747BFF Violet primary
		"accent_deep": Color(98.0 / 255.0, 91.0 / 255.0, 238.0 / 255.0, 1.0), # #625BEE Deep Violet
		"text_on_accent": Color(1.0, 1.0, 1.0, 1.0), # #FFFFFF
		"accent_soft": Color(23.0 / 255.0, 200.0 / 255.0, 232.0 / 255.0, 1.0), # #17C8E8 Cyan alias
		"cyan": Color(23.0 / 255.0, 200.0 / 255.0, 232.0 / 255.0, 1.0), # #17C8E8 Cyan secondary interactive
		"text_on_accent_soft": Color(9.0 / 255.0, 11.0 / 255.0, 18.0 / 255.0, 1.0),
		"coral": Color(255.0 / 255.0, 56.0 / 255.0, 103.0 / 255.0, 1.0), # #FF3867 Crimson danger / bluff
		"crimson": Color(255.0 / 255.0, 56.0 / 255.0, 103.0 / 255.0, 1.0), # #FF3867
		"danger": Color(255.0 / 255.0, 56.0 / 255.0, 103.0 / 255.0, 1.0), # #FF3867
		"text_on_coral": Color(1.0, 1.0, 1.0, 1.0), # #FFFFFF high-contrast ink on crimson
		"success": Color(55.0 / 255.0, 217.0 / 255.0, 154.0 / 255.0, 1.0), # #37D99A Success Green
		"text_primary": Color(232.0 / 255.0, 236.0 / 255.0, 245.0 / 255.0, 1.0), # #E8ECF5 Primary text
		"text_secondary": Color(146.0 / 255.0, 154.0 / 255.0, 175.0 / 255.0, 1.0), # #929AAF Secondary text
		"text_muted": Color(98.0 / 255.0, 109.0 / 255.0, 131.0 / 255.0, 1.0), # #626D83 Muted text
		"text_disabled": Color(98.0 / 255.0, 109.0 / 255.0, 131.0 / 255.0, 1.0), # #626D83 Legible disabled text
		"disabled_bg": Color(20.0 / 255.0, 24.0 / 255.0, 39.0 / 255.0, 1.0), # #141827
		"disabled_border": Color(1.0, 1.0, 1.0, 0.08),
		"shadow": Color(0.000, 0.000, 0.000, 0.45),
	},
	{
		"id": "classic_felt",
		"name": "Classic Felt",
		"is_light": false,
		"rail_color": Color(0.118, 0.071, 0.047, 1.0),
		"trim_color": Color(0.831, 0.686, 0.216, 0.70),
		"bg_primary": Color(0.039, 0.133, 0.098, 1.0),
		"bg_secondary": Color(0.055, 0.176, 0.129, 1.0),
		"bg_spotlight": Color(0.075, 0.235, 0.172, 1.0),
		"bg_surface": Color(0.071, 0.176, 0.137, 1.0),
		"bg_elevated": Color(0.106, 0.239, 0.192, 1.0),
		"bg_pill": Color(0.106, 0.239, 0.192, 1.0),
		"bg_hover": Color(0.141, 0.298, 0.239, 1.0),
		"border": Color(1.000, 1.000, 1.000, 0.08),
		"border_elevated": Color(1.000, 1.000, 1.000, 0.14),
		"border_violet": Color(0.204, 0.827, 0.600, 0.45),
		"border_cyan": Color(0.090, 0.784, 0.910, 0.40),
		"accent": Color(0.204, 0.827, 0.600, 1.0),
		"accent_deep": Color(0.133, 0.678, 0.478, 1.0),
		"text_on_accent": Color(0.024, 0.125, 0.086, 1.0),
		"accent_soft": Color(0.831, 0.686, 0.216, 1.0),
		"cyan": Color(0.090, 0.784, 0.910, 1.0),
		"text_on_accent_soft": Color(0.090, 0.060, 0.020, 1.0),
		"coral": Color(1.000, 0.220, 0.404, 1.0),
		"crimson": Color(1.000, 0.220, 0.404, 1.0),
		"danger": Color(1.000, 0.220, 0.404, 1.0),
		"text_on_coral": Color(1.000, 1.000, 1.000, 1.0),
		"success": Color(0.216, 0.851, 0.604, 1.0),
		"text_primary": Color(0.945, 0.976, 0.961, 1.0),
		"text_secondary": Color(189.0 / 255.0, 217.0 / 255.0, 204.0 / 255.0, 1.0), # #BDD9CC bright on green felt
		"text_muted": Color(130.0 / 255.0, 168.0 / 255.0, 150.0 / 255.0, 1.0), # #82A896 readable muted
		"text_disabled": Color(130.0 / 255.0, 168.0 / 255.0, 150.0 / 255.0, 1.0), # #82A896
		"disabled_bg": Color(19.0 / 255.0, 43.0 / 255.0, 33.0 / 255.0, 1.0), # #132B21
		"disabled_border": Color(130.0 / 255.0, 168.0 / 255.0, 150.0 / 255.0, 0.25),
		"shadow": Color(0.000, 0.025, 0.015, 0.44),
	},
	{
		"id": "velvet_crimson",
		"name": "Velvet Crimson",
		"is_light": false,
		"rail_color": Color(0.055, 0.016, 0.027, 1.0),
		"trim_color": Color(0.851, 0.643, 0.255, 0.65),
		"bg_primary": Color(0.094, 0.027, 0.051, 1.0),
		"bg_secondary": Color(0.129, 0.043, 0.075, 1.0),
		"bg_spotlight": Color(0.169, 0.059, 0.098, 1.0),
		"bg_surface": Color(0.145, 0.051, 0.082, 1.0),
		"bg_elevated": Color(0.212, 0.086, 0.133, 1.0),
		"bg_pill": Color(0.212, 0.086, 0.133, 1.0),
		"bg_hover": Color(0.271, 0.114, 0.173, 1.0),
		"border": Color(1.000, 1.000, 1.000, 0.08),
		"border_elevated": Color(1.000, 1.000, 1.000, 0.14),
		"border_violet": Color(1.000, 0.361, 0.467, 0.45),
		"border_cyan": Color(0.090, 0.784, 0.910, 0.40),
		"accent": Color(1.000, 0.361, 0.467, 1.0),
		"accent_deep": Color(0.882, 0.200, 0.349, 1.0),
		"text_on_accent": Color(0.102, 0.024, 0.043, 1.0),
		"accent_soft": Color(1.000, 0.580, 0.651, 1.0),
		"cyan": Color(0.090, 0.784, 0.910, 1.0),
		"text_on_accent_soft": Color(0.102, 0.024, 0.043, 1.0),
		"coral": Color(1.000, 0.220, 0.404, 1.0),
		"crimson": Color(1.000, 0.220, 0.404, 1.0),
		"danger": Color(1.000, 0.220, 0.404, 1.0),
		"text_on_coral": Color(1.000, 1.000, 1.000, 1.0),
		"success": Color(0.216, 0.851, 0.604, 1.0),
		"text_primary": Color(0.992, 0.949, 0.957, 1.0),
		"text_secondary": Color(0.835, 0.667, 0.710, 1.0),
		"text_muted": Color(0.690, 0.514, 0.561, 1.0),
		"text_disabled": Color(158.0 / 255.0, 116.0 / 255.0, 128.0 / 255.0, 1.0), # #9E7480 legible on wine
		"disabled_bg": Color(34.0 / 255.0, 16.0 / 255.0, 23.0 / 255.0, 1.0), # #221017
		"disabled_border": Color(1.0, 1.0, 1.0, 0.10),
		"shadow": Color(0.035, 0.004, 0.016, 0.48),
	},
	{
		"id": "midnight_orion",
		"name": "Midnight Orion",
		"is_light": false,
		"rail_color": Color(0.020, 0.035, 0.078, 1.0),
		"trim_color": Color(0.376, 0.647, 0.980, 0.45),
		"bg_primary": Color(0.039, 0.063, 0.133, 1.0),
		"bg_secondary": Color(0.059, 0.094, 0.188, 1.0),
		"bg_spotlight": Color(0.075, 0.118, 0.235, 1.0),
		"bg_surface": Color(0.075, 0.110, 0.200, 1.0),
		"bg_elevated": Color(0.118, 0.169, 0.290, 1.0),
		"bg_pill": Color(0.118, 0.169, 0.290, 1.0),
		"bg_hover": Color(0.149, 0.212, 0.357, 1.0),
		"border": Color(1.000, 1.000, 1.000, 0.08),
		"border_elevated": Color(1.000, 1.000, 1.000, 0.14),
		"border_violet": Color(0.376, 0.647, 0.980, 0.45),
		"border_cyan": Color(0.090, 0.784, 0.910, 0.40),
		"accent": Color(0.376, 0.647, 0.980, 1.0),
		"accent_deep": Color(0.231, 0.510, 0.965, 1.0),
		"text_on_accent": Color(0.031, 0.086, 0.161, 1.0),
		"accent_soft": Color(0.090, 0.784, 0.910, 1.0),
		"cyan": Color(0.090, 0.784, 0.910, 1.0),
		"text_on_accent_soft": Color(0.031, 0.086, 0.161, 1.0),
		"coral": Color(1.000, 0.220, 0.404, 1.0),
		"crimson": Color(1.000, 0.220, 0.404, 1.0),
		"danger": Color(1.000, 0.220, 0.404, 1.0),
		"text_on_coral": Color(1.000, 1.000, 1.000, 1.0),
		"success": Color(0.216, 0.851, 0.604, 1.0),
		"text_primary": Color(0.945, 0.965, 1.000, 1.0),
		"text_secondary": Color(0.651, 0.733, 0.882, 1.0),
		"text_muted": Color(0.486, 0.576, 0.741, 1.0),
		"text_disabled": Color(107.0 / 255.0, 127.0 / 255.0, 166.0 / 255.0, 1.0), # #6B7FA6 legible on navy
		"disabled_bg": Color(18.0 / 255.0, 27.0 / 255.0, 49.0 / 255.0, 1.0), # #121B31
		"disabled_border": Color(1.0, 1.0, 1.0, 0.10),
		"shadow": Color(0.008, 0.016, 0.055, 0.45),
	},
	{
		"id": "warm_light",
		"name": "Warm Light",
		"is_light": true,
		"rail_color": Color(0.886, 0.898, 0.941, 1.0),
		"trim_color": Color(0.765, 0.784, 0.863, 0.9),
		"bg_primary": Color(0.953, 0.957, 0.976, 1.0),
		"bg_secondary": Color(0.929, 0.937, 0.969, 1.0),
		"bg_spotlight": Color(0.976, 0.980, 0.992, 1.0),
		"bg_surface": Color(1.000, 1.000, 1.000, 1.0),
		"bg_elevated": Color(0.910, 0.918, 0.953, 1.0),
		"bg_pill": Color(0.910, 0.918, 0.953, 1.0),
		"bg_hover": Color(0.855, 0.867, 0.922, 1.0),
		"border": Color(0.094, 0.102, 0.271, 0.09),
		"border_elevated": Color(0.094, 0.102, 0.271, 0.16),
		"border_violet": Color(0.384, 0.357, 0.933, 0.45),
		"border_cyan": Color(0.031, 0.569, 0.698, 0.40),
		"accent": Color(0.384, 0.357, 0.933, 1.0), # #625BEE Deep Violet
		"accent_deep": Color(0.263, 0.278, 0.780, 1.0),
		"text_on_accent": Color(1.000, 1.000, 1.000, 1.0),
		"accent_soft": Color(0.031, 0.569, 0.698, 1.0),
		"cyan": Color(0.031, 0.569, 0.698, 1.0),
		"text_on_accent_soft": Color(1.000, 1.000, 1.000, 1.0),
		"coral": Color(0.882, 0.114, 0.282, 1.0),
		"crimson": Color(0.882, 0.114, 0.282, 1.0),
		"danger": Color(0.882, 0.114, 0.282, 1.0),
		"text_on_coral": Color(1.000, 1.000, 1.000, 1.0),
		"success": Color(0.020, 0.588, 0.412, 1.0),
		"text_primary": Color(21.0 / 255.0, 24.0 / 255.0, 46.0 / 255.0, 1.0), # #15182E
		"text_secondary": Color(0.282, 0.306, 0.427, 1.0),
		"text_muted": Color(0.412, 0.443, 0.561, 1.0),
		"text_disabled": Color(142.0 / 255.0, 149.0 / 255.0, 173.0 / 255.0, 1.0), # #8E95AD
		"disabled_bg": Color(241.0 / 255.0, 242.0 / 255.0, 247.0 / 255.0, 1.0), # #F1F2F7
		"disabled_border": Color(21.0 / 255.0, 24.0 / 255.0, 46.0 / 255.0, 0.14),
		"pass_bg_light": Color(228.0 / 255.0, 231.0 / 255.0, 242.0 / 255.0, 1.0), # #E4E7F2
		"pass_border_light": Color(180.0 / 255.0, 188.0 / 255.0, 212.0 / 255.0, 1.0), # #B4BCD4
		"shadow": Color(0.094, 0.102, 0.271, 0.11),
	},
]

const CARD_THEMES: Array[Dictionary] = [
	{
		"id": "classic_ivory",
		"name": "Classic Ivory",
		"card_bg": Color(0.992, 0.984, 0.969, 1.0),
		"card_border": Color(0.875, 0.855, 0.816, 1.0),
		"card_text": Color(0.094, 0.102, 0.271, 1.0),
		"suit_red": Color(0.851, 0.176, 0.275, 1.0),
		"suit_black": Color(0.094, 0.102, 0.271, 1.0),
		"card_back": Color(0.118, 0.227, 0.541, 1.0),
		"card_back_accent": Color(0.984, 0.749, 0.141, 1.0),
	},
	{
		"id": "obsidian_matte",
		"name": "Obsidian",
		"card_bg": Color(0.102, 0.125, 0.192, 1.0), # #1A2031
		"card_border": Color(1.000, 1.000, 1.000, 0.14),
		"card_text": Color(0.910, 0.925, 0.961, 1.0), # #E8ECF5
		"suit_red": Color(1.000, 0.220, 0.404, 1.0), # #FF3867
		"suit_black": Color(0.910, 0.925, 0.961, 1.0), # #E8ECF5
		"card_back": Color(0.078, 0.094, 0.153, 1.0), # #141827
		"card_back_accent": Color(0.090, 0.784, 0.910, 1.0), # #17C8E8
	},
	{
		"id": "high_contrast_neo",
		"name": "Neo Contrast",
		"card_bg": Color(0.035, 0.043, 0.071, 1.0), # #090B12
		"card_border": Color(0.090, 0.784, 0.910, 0.55), # #17C8E8
		"card_text": Color(0.910, 0.925, 0.961, 1.0), # #E8ECF5
		"suit_red": Color(1.000, 0.220, 0.404, 1.0), # #FF3867
		"suit_black": Color(0.090, 0.784, 0.910, 1.0), # #17C8E8
		"card_back": Color(0.055, 0.071, 0.125, 1.0), # #0E1220
		"card_back_accent": Color(0.090, 0.784, 0.910, 1.0), # #17C8E8
	},
]

const LEGACY_TABLE_MAP: Dictionary = {
	"midnight_slate": "midnight_orion",
	"deep_crimson": "velvet_crimson",
	"warm_walnut": "oled_obsidian",
}

const LEGACY_CARD_MAP: Dictionary = {
	"classic_white": "classic_ivory",
	"dark_minimal": "obsidian_matte",
}

var current_table_theme_id: String = "oled_obsidian"
var current_card_theme_id: String = "classic_ivory"
var sound_muted: bool = false
var fps_overlay_enabled: bool = false

var _font_semibold: Font = null
var _font_bold: Font = null
var _table_shader: Shader = null


func _ready() -> void:
	_load_font_resources()
	load_settings()


func _load_font_resources() -> void:
	if ResourceLoader.exists(FONT_SEMIBOLD_PATH):
		var raw_sb := load(FONT_SEMIBOLD_PATH)
		if raw_sb is Font:
			var fv := FontVariation.new()
			fv.base_font = raw_sb
			fv.opentype_features = {"tnum": 1}
			_font_semibold = fv
	if ResourceLoader.exists(FONT_BOLD_PATH):
		var raw_b := load(FONT_BOLD_PATH)
		if raw_b is Font:
			var fvb := FontVariation.new()
			fvb.base_font = raw_b
			fvb.opentype_features = {"tnum": 1}
			_font_bold = fvb
	if ResourceLoader.exists(TABLE_SHADER_PATH):
		_table_shader = load(TABLE_SHADER_PATH)
	elif ResourceLoader.exists(VIGNETTE_SHADER_PATH):
		_table_shader = load(VIGNETTE_SHADER_PATH)


func get_bold_font() -> Font:
	return _font_bold if _font_bold != null else ThemeDB.fallback_font


func get_semibold_font() -> Font:
	return _font_semibold if _font_semibold != null else ThemeDB.fallback_font


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var ver := int(cfg.get_value(SETTINGS_SECTION, "version", 1))
		if ver >= 2:
			var saved_table := str(cfg.get_value(SETTINGS_SECTION, "table_theme_id", current_table_theme_id))
			saved_table = str(LEGACY_TABLE_MAP.get(saved_table, saved_table))
			if _find_theme(TABLE_THEMES, saved_table) != null:
				current_table_theme_id = saved_table
		else:
			current_table_theme_id = "oled_obsidian"
		var saved_card := str(cfg.get_value(SETTINGS_SECTION, "card_theme_id", current_card_theme_id))
		saved_card = str(LEGACY_CARD_MAP.get(saved_card, saved_card))
		if _find_theme(CARD_THEMES, saved_card) != null:
			current_card_theme_id = saved_card
		sound_muted = bool(cfg.get_value(AUDIO_SECTION, "muted", false))
		if ver >= SETTINGS_VERSION:
			fps_overlay_enabled = bool(cfg.get_value(PREFS_SECTION, "fps_overlay", false))
		else:
			fps_overlay_enabled = false
			save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SETTINGS_SECTION, "version", SETTINGS_VERSION)
	cfg.set_value(SETTINGS_SECTION, "table_theme_id", current_table_theme_id)
	cfg.set_value(SETTINGS_SECTION, "card_theme_id", current_card_theme_id)
	cfg.set_value(AUDIO_SECTION, "muted", sound_muted)
	cfg.set_value(PREFS_SECTION, "fps_overlay", fps_overlay_enabled)
	cfg.save(SETTINGS_PATH)


func contrast_ink(bg: Color) -> Color:
	return Color(0.067, 0.075, 0.133, 1.0) if bg.get_luminance() > 0.36 else Color(1.0, 1.0, 1.0, 1.0)


func set_table_theme(theme_id: String) -> void:
	var resolved := str(LEGACY_TABLE_MAP.get(theme_id, theme_id))
	if _find_theme(TABLE_THEMES, resolved) == null or current_table_theme_id == resolved:
		return
	current_table_theme_id = resolved
	save_settings()
	theme_changed.emit()


func set_card_theme(theme_id: String) -> void:
	var resolved := str(LEGACY_CARD_MAP.get(theme_id, theme_id))
	if _find_theme(CARD_THEMES, resolved) == null or current_card_theme_id == resolved:
		return
	current_card_theme_id = resolved
	save_settings()
	theme_changed.emit()


func set_sound_muted(is_muted: bool) -> void:
	if sound_muted == is_muted:
		return
	sound_muted = is_muted
	save_settings()
	sound_setting_changed.emit(sound_muted)


func set_fps_overlay_enabled(enabled: bool) -> void:
	if fps_overlay_enabled == enabled:
		return
	fps_overlay_enabled = enabled
	save_settings()
	fps_setting_changed.emit(fps_overlay_enabled)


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


func vibrate_tap(duration_ms: int = 10, amplitude: float = -1.0) -> void:
	var motion := get_node_or_null("/root/Motion")
	if motion != null:
		motion.call("haptic", duration_ms, amplitude)
		return
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		Input.vibrate_handheld(duration_ms, amplitude)


func apply_safe_margins(
	margin_ctrl: MarginContainer,
	base_left: int = 16,
	base_top: int = 10,
	base_right: int = 16,
	base_bottom: int = 12
) -> void:
	if margin_ctrl == null:
		return
	var vm := get_node_or_null("/root/ViewportManager")
	if vm != null:
		var insets: Dictionary = vm.call("get_logical_safe_insets", margin_ctrl.get_viewport())
		margin_ctrl.add_theme_constant_override("margin_left", maxi(base_left, int(insets["left"])))
		margin_ctrl.add_theme_constant_override("margin_top", maxi(base_top, int(insets["top"])))
		margin_ctrl.add_theme_constant_override("margin_right", maxi(base_right, int(insets["right"])))
		margin_ctrl.add_theme_constant_override("margin_bottom", maxi(base_bottom, int(insets["bottom"])))
		return
	margin_ctrl.add_theme_constant_override("margin_left", base_left)
	margin_ctrl.add_theme_constant_override("margin_top", base_top)
	margin_ctrl.add_theme_constant_override("margin_right", base_right)
	margin_ctrl.add_theme_constant_override("margin_bottom", base_bottom)


func apply_table_backdrop(
	bg_rect: ColorRect,
	animate: bool = true,
	show_drop_ring: bool = false,
	drop_ring_center: Vector2 = Vector2(0.5, 0.44),
	rail_inset: float = 0.036,
	drop_ring_radius: float = 0.165,
	show_table_markings: bool = true
) -> void:
	if bg_rect == null:
		return
	var tt := get_table_theme()
	bg_rect.color = tt["bg_primary"]
	if _table_shader == null:
		return

	var mat: ShaderMaterial
	if bg_rect.material is ShaderMaterial:
		mat = bg_rect.material as ShaderMaterial
	else:
		mat = ShaderMaterial.new()
		mat.shader = _table_shader
		bg_rect.material = mat
		animate = false

	if not bg_rect.has_meta("_aspect_hooked"):
		bg_rect.set_meta("_aspect_hooked", true)
		bg_rect.resized.connect(func() -> void:
			if bg_rect.size.y > 1.0 and bg_rect.material is ShaderMaterial:
				(bg_rect.material as ShaderMaterial).set_shader_parameter("aspect_ratio", bg_rect.size.x / bg_rect.size.y)
		)

	var aspect := bg_rect.size.x / maxf(1.0, bg_rect.size.y) if bg_rect.size.y > 1.0 else (960.0 / 440.0)
	mat.set_shader_parameter("aspect_ratio", aspect)
	mat.set_shader_parameter("rail_inset", rail_inset)
	mat.set_shader_parameter("show_table_markings", 1.0 if show_table_markings else 0.0)
	mat.set_shader_parameter("grain_amount", 0.004 if (show_table_markings and show_drop_ring and not bool(tt.get("is_light", false))) else 0.0)
	mat.set_shader_parameter("show_drop_ring", 1.0 if (show_table_markings and show_drop_ring) else 0.0)
	mat.set_shader_parameter("drop_ring_center", drop_ring_center)
	mat.set_shader_parameter("drop_ring_radius", drop_ring_radius)

	var t_rail: Color = tt["rail_color"]
	var t_trim: Color = tt["trim_color"]
	var t_edge: Color = tt["bg_primary"]
	var t_center: Color = tt["bg_spotlight"] if show_drop_ring else (tt["bg_secondary"] if not show_table_markings else tt["bg_primary"].lerp(tt["bg_spotlight"], 0.65))

	var c_rail: Variant = mat.get_shader_parameter("rail_color")
	var c_trim: Variant = mat.get_shader_parameter("trim_color")
	var c_edge: Variant = mat.get_shader_parameter("felt_edge")
	var c_center: Variant = mat.get_shader_parameter("felt_center")

	var motion := get_node_or_null("/root/Motion")
	var anim_dur := 0.22
	if motion != null:
		anim_dur = float(motion.call("duration", 0.22))

	if animate and anim_dur > 0.0 and bg_rect.is_inside_tree() and c_rail is Color and c_trim is Color and c_edge is Color and c_center is Color:
		var tw := bg_rect.create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(c: Color) -> void: mat.set_shader_parameter("rail_color", c), c_rail, t_rail, anim_dur)
		tw.tween_method(func(c: Color) -> void: mat.set_shader_parameter("trim_color", c), c_trim, t_trim, anim_dur)
		tw.tween_method(func(c: Color) -> void: mat.set_shader_parameter("felt_edge", c), c_edge, t_edge, anim_dur)
		tw.tween_method(func(c: Color) -> void: mat.set_shader_parameter("felt_center", c), c_center, t_center, anim_dur)
	else:
		mat.set_shader_parameter("rail_color", t_rail)
		mat.set_shader_parameter("trim_color", t_trim)
		mat.set_shader_parameter("felt_edge", t_edge)
		mat.set_shader_parameter("felt_center", t_center)


func apply_mini_table_preview(rect: ColorRect, tt: Dictionary) -> void:
	if rect == null or _table_shader == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = _table_shader
	mat.set_shader_parameter("rail_color", tt["rail_color"])
	mat.set_shader_parameter("trim_color", tt["trim_color"])
	mat.set_shader_parameter("felt_edge", tt["bg_primary"])
	mat.set_shader_parameter("felt_center", tt["bg_spotlight"])
	mat.set_shader_parameter("aspect_ratio", 1.7)
	mat.set_shader_parameter("rail_inset", 0.08)
	mat.set_shader_parameter("show_table_markings", 1.0)
	mat.set_shader_parameter("grain_amount", 0.0)
	mat.set_shader_parameter("show_drop_ring", 1.0)
	mat.set_shader_parameter("drop_ring_center", Vector2(0.5, 0.5))
	mat.set_shader_parameter("drop_ring_radius", 0.20)
	rect.material = mat


func morph_panel_style(
	panel: Control,
	target_bg: Color,
	target_border: Color = Color.TRANSPARENT,
	radius: int = 20,
	border_w: int = 1,
	shadow_sz: int = 10,
	shadow_off: Vector2 = Vector2(0.0, 4.0),
	animate: bool = true,
	dur_base: float = 0.22
) -> void:
	if panel == null:
		return
	var tt := get_table_theme()
	var motion := get_node_or_null("/root/Motion")
	var anim_dur := 0.0
	if animate and motion != null:
		anim_dur = float(motion.call("duration", dur_base))
	elif animate:
		anim_dur = dur_base

	var cur_sb := panel.get_theme_stylebox("panel") as StyleBoxFlat
	var can_morph := anim_dur > 0.0 and panel.is_inside_tree() and cur_sb != null
	if not can_morph:
		panel.add_theme_stylebox_override("panel", make_stylebox(target_bg, target_border, radius, border_w, shadow_sz, shadow_off))
		return

	var sb := cur_sb.duplicate() as StyleBoxFlat
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_size = shadow_sz
	sb.shadow_offset = shadow_off
	panel.add_theme_stylebox_override("panel", sb)

	var from_bg := sb.bg_color
	var from_border := sb.border_color
	var from_shadow := sb.shadow_color
	var to_shadow: Color = tt["shadow"] if shadow_sz > 0 else Color.TRANSPARENT
	if panel.has_meta("_morph_tw"):
		var old_tw: Variant = panel.get_meta("_morph_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	var tw := panel.create_tween()
	panel.set_meta("_morph_tw", tw)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(t: float) -> void:
		sb.bg_color = from_bg.lerp(target_bg, t)
		sb.border_color = from_border.lerp(target_border, t)
		sb.shadow_color = from_shadow.lerp(to_shadow, t)
	, 0.0, 1.0, anim_dur)


func make_stylebox(
	bg: Color,
	border: Color = Color.TRANSPARENT,
	radius: int = 22,
	border_w: int = 0,
	shadow_sz: int = 10,
	shadow_off: Vector2 = Vector2(0.0, 3.0)
) -> StyleBoxFlat:
	var tt := get_table_theme()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	if shadow_sz > 0:
		sb.shadow_size = shadow_sz
		sb.shadow_offset = shadow_off
		sb.shadow_color = tt["shadow"]
	return sb


func style_button(
	btn: Control,
	bg: Color,
	border: Color = Color.TRANSPARENT,
	text_col: Color = Color.WHITE,
	radius: int = 14,
	border_w: int = 0,
	shadow_sz: int = 6
) -> void:
	var tt := get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var hover_target: Color = tt.get("bg_hover", bg.lightened(0.08))
	var hover_bg := bg.darkened(0.05) if is_light and bg.get_luminance() > 0.7 else bg.lerp(hover_target, 0.70)
	var press_bg := bg.darkened(0.10)
	var dis_bg: Color = tt.get("disabled_bg", bg.lerp(tt["bg_primary"], 0.48))
	var dis_border: Color = tt.get("disabled_border", tt.get("border", Color.TRANSPARENT))

	var hover_border: Color = border.lightened(0.15) if border != Color.TRANSPARENT else tt.get("border_elevated", Color(1, 1, 1, 0.12))
	var hover_border_w := maxi(border_w, 1) if hover_border != Color.TRANSPARENT else border_w
	var focus_border: Color = tt.get("border_violet", tt["accent"])
	var focus_border_w := maxi(border_w, 2)

	var normal_sb := make_stylebox(bg, border, radius, border_w, shadow_sz)
	var hover_sb := make_stylebox(hover_bg, hover_border, radius, hover_border_w, shadow_sz + 1)
	var press_sb := make_stylebox(press_bg, border, radius, border_w, maxi(0, shadow_sz - 3), Vector2(0.0, 1.0))
	var focus_sb := make_stylebox(bg, focus_border, radius, focus_border_w, shadow_sz)
	var dis_sb := make_stylebox(dis_bg, dis_border, radius, 1, 0)
	if btn.custom_minimum_size.y > 0.0 and btn.custom_minimum_size.y <= 38.0:
		for sb in [normal_sb, hover_sb, press_sb, focus_sb, dis_sb]:
			sb.content_margin_left = 10.0
			sb.content_margin_right = 10.0
			sb.content_margin_top = 2.0
			sb.content_margin_bottom = 2.0
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", press_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_stylebox_override("disabled", dis_sb)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	var dis_token: Color = tt.get("text_disabled", contrast_ink(dis_bg))
	var dis_col := dis_token if absf(dis_token.get_luminance() - dis_bg.get_luminance()) >= 0.14 else Color(contrast_ink(dis_bg).r, contrast_ink(dis_bg).g, contrast_ink(dis_bg).b, 0.50)
	btn.add_theme_color_override("font_disabled_color", dis_col)


func attach_press_feel(btn: Control, haptic_ms: int = 8) -> void:
	var motion := get_node_or_null("/root/Motion")
	if motion != null:
		motion.call("attach_button_feedback", btn, haptic_ms)
		return
	if btn == null or btn.has_meta("_press_feel_bound"):
		return
	btn.set_meta("_press_feel_bound", true)
	btn.resized.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
	)
	btn.pivot_offset = btn.size * 0.5
	if btn is BaseButton:
		var base := btn as BaseButton
		base.button_down.connect(func() -> void:
			if base.disabled:
				return
			btn.pivot_offset = btn.size * 0.5
			vibrate_tap(haptic_ms)
			var tw := btn.create_tween()
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "scale", Vector2(0.97, 0.97), 0.10)
		)
		base.button_up.connect(func() -> void:
			var tw := btn.create_tween()
			tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "scale", Vector2.ONE, 0.12)
		)
		base.mouse_exited.connect(func() -> void:
			if btn.scale != Vector2.ONE:
				var tw := btn.create_tween()
				tw.tween_property(btn, "scale", Vector2.ONE, 0.12)
		)
