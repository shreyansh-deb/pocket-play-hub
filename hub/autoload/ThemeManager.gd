extends Node
## Manages 5 curated Pocket Play editorial theme presets, semantic tokens,
## bundled Plus Jakarta Sans typography, shader backdrops, and local settings.

signal theme_changed
signal sound_setting_changed(muted: bool)
signal fps_setting_changed(enabled: bool)

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "theme"
const AUDIO_SECTION := "audio"
const PREFS_SECTION := "prefs"
const SETTINGS_VERSION := 7
const DEFAULT_THEME_ID := "midnight_spruce"

const TABLE_SHADER_PATH := "res://hub/shaders/table_surface.gdshader"
const VIGNETTE_SHADER_PATH := "res://hub/shaders/table_vignette.gdshader"
const SPECULAR_RIM_SHADER_PATH := "res://hub/shaders/specular_rim.gdshader"
const FONT_REGULAR_PATH := "res://hub/assets/fonts/PlusJakartaSans-Regular.ttf"
const FONT_MEDIUM_PATH := "res://hub/assets/fonts/PlusJakartaSans-Medium.ttf"
const FONT_SEMIBOLD_PATH := "res://hub/assets/fonts/PlusJakartaSans-SemiBold.ttf"
const FONT_BOLD_PATH := "res://hub/assets/fonts/PlusJakartaSans-Bold.ttf"

# Constant playing-card face palette across ALL 5 themes (classic white/warm-cream + traditional suits)
const CLASSIC_CARD_BG := Color("#FFFDF9")
const CLASSIC_CARD_TEXT := Color("#1A1D24")
const CLASSIC_SUIT_RED := Color("#D92D4B")
const CLASSIC_SUIT_BLACK := Color("#1A1D24")
const CLASSIC_CARD_BORDER := Color(0.102, 0.114, 0.141, 0.16)

# Consistent semantic status colors across ALL 5 themes
const SEMANTIC_SUCCESS := Color("#2EC27E")
const SEMANTIC_ERROR := Color("#E03E52")
const SEMANTIC_WARNING := Color("#F5A623")

const TABLE_THEMES: Array[Dictionary] = [
	{
		"id": "midnight_spruce",
		"name": "Midnight Spruce",
		"is_light": false,
		# Canonical semantic tokens
		"bg_main": Color("#0E2421"),
		"surface_elevated": Color("#18332E"),
		"surface_secondary": Color("#203D37"),
		"surface_neutral": Color("#2B453F"),
		"border": Color("#35534B"),
		"accent": Color("#FF5A36"),
		"primary_btn": Color("#FF5A36"),
		"primary_btn_text": Color("#17211E"),
		"accent_text": Color("#17211E"),
		"text_primary": Color("#F4F5F0"),
		"text_secondary": Color("#A9BBB3"),
		"text_muted": Color("#7F968D"),
		"toggle_off": Color("#2B453F"),
		"card_back_fill": Color("#D6492C"),
		"card_back_rim": Color("#FFFDF9"),
		"card_back_inner_border": Color(1.0, 0.992, 0.976, 0.35),
		"card_back_emblem": Color("#FFFDF9"),
		"card_back_accent": Color("#FFFDF9"),
		"card_back_border": Color("#FFFDF9"),
		# Button role helpers (Call Bluff crimson stands cleanly apart from Coral Play)
		"danger_btn": Color("#C82342"),
		"danger_btn_text": Color("#FFFFFF"),
		"call_bluff_btn": Color("#C82342"),
		"call_bluff_text": Color("#FFFFFF"),
		"lan_online_bg": Color("#203D37"),
		"lan_online_text": Color("#F4F5F0"),
		"pass_bg": Color("#203D37"),
		"pass_text": Color("#F4F5F0"),
		"sort_bg": Color("#18332E"),
		# Shader & ambient backdrop helpers
		"rail_color": Color("#091917"),
		"trim_color": Color(0.208, 0.325, 0.294, 0.58),
		"bg_primary": Color("#0E2421"),
		"bg_secondary": Color("#142C28"),
		"bg_spotlight": Color("#173631"),
		"bg_surface": Color("#18332E"),
		"bg_sheet": Color("#18332E"),
		"bg_elevated": Color("#203D37"),
		"bg_pill": Color("#203D37"),
		"bg_hover": Color("#294C45"),
		"hero_top": Color("#1B3933"),
		"hero_bottom": Color("#18332E"),
		"border_elevated": Color("#35534B"),
		"border_violet": Color(1.0, 0.353, 0.212, 0.55),
		"border_cyan": Color(1.0, 0.353, 0.212, 0.45),
		"accent_deep": Color("#E04A2A"),
		"text_on_accent": Color("#17211E"),
		"accent_soft": Color("#FF5A36"),
		"cyan": Color("#FF5A36"),
		"text_on_accent_soft": Color("#17211E"),
		"success": SEMANTIC_SUCCESS,
		"error": SEMANTIC_ERROR,
		"danger": SEMANTIC_ERROR,
		"coral": SEMANTIC_ERROR,
		"crimson": SEMANTIC_ERROR,
		"warning": SEMANTIC_WARNING,
		"text_on_coral": Color("#FFFFFF"),
		"text_disabled": Color("#6A8078"),
		"disabled_bg": Color("#132A26"),
		"disabled_border": Color(0.208, 0.325, 0.294, 0.38),
		"shadow": Color(0.02, 0.06, 0.05, 0.48),
		"scrim": Color(0.024, 0.071, 0.063, 0.72),
		# Classic card face tokens + themed back alias
		"card_bg": CLASSIC_CARD_BG,
		"card_border": CLASSIC_CARD_BORDER,
		"card_text": CLASSIC_CARD_TEXT,
		"suit_red": CLASSIC_SUIT_RED,
		"suit_black": CLASSIC_SUIT_BLACK,
		"card_back": Color("#D6492C"),
	},
	{
		"id": "bitter_espresso",
		"name": "Bitter Espresso",
		"is_light": false,
		# Canonical semantic tokens
		"bg_main": Color("#231916"),
		"surface_elevated": Color("#30231F"),
		"surface_secondary": Color("#3B2B26"),
		"surface_neutral": Color("#493630"),
		"border": Color("#59443B"),
		"accent": Color("#8C9EFF"),
		"primary_btn": Color("#8C9EFF"),
		"primary_btn_text": Color("#231916"),
		"accent_text": Color("#231916"),
		"text_primary": Color("#F5EDE5"),
		"text_secondary": Color("#BBA99C"),
		"text_muted": Color("#958275"),
		"toggle_off": Color("#59443B"),
		"card_back_fill": Color("#5562AD"),
		"card_back_rim": Color("#FFFDF9"),
		"card_back_inner_border": Color(0.875, 0.827, 0.765, 0.38),
		"card_back_emblem": Color("#DFD3C3"),
		"card_back_accent": Color("#DFD3C3"),
		"card_back_border": Color("#FFFDF9"),
		# Button role helpers & selective Sandstone callout surface
		"callout_surface": Color("#DFD3C3"),
		"callout_text": Color("#231916"),
		"danger_btn": SEMANTIC_ERROR,
		"danger_btn_text": Color("#FFFFFF"),
		"call_bluff_btn": SEMANTIC_ERROR,
		"call_bluff_text": Color("#FFFFFF"),
		"lan_online_bg": Color("#3B2B26"),
		"lan_online_text": Color("#F5EDE5"),
		"pass_bg": Color("#3B2B26"),
		"pass_text": Color("#F5EDE5"),
		"sort_bg": Color("#30231F"),
		# Shader & ambient backdrop helpers
		"rail_color": Color("#19110F"),
		"trim_color": Color(0.349, 0.267, 0.231, 0.58),
		"bg_primary": Color("#231916"),
		"bg_secondary": Color("#291E1A"),
		"bg_spotlight": Color("#342622"),
		"bg_surface": Color("#30231F"),
		"bg_sheet": Color("#30231F"),
		"bg_elevated": Color("#3B2B26"),
		"bg_pill": Color("#3B2B26"),
		"bg_hover": Color("#493630"),
		"hero_top": Color("#342626"),
		"hero_bottom": Color("#30231F"),
		"border_elevated": Color("#59443B"),
		"border_violet": Color(0.549, 0.620, 1.0, 0.55),
		"border_cyan": Color(0.549, 0.620, 1.0, 0.45),
		"accent_deep": Color("#7487EB"),
		"text_on_accent": Color("#231916"),
		"accent_soft": Color("#8C9EFF"),
		"cyan": Color("#8C9EFF"),
		"text_on_accent_soft": Color("#231916"),
		"success": SEMANTIC_SUCCESS,
		"error": SEMANTIC_ERROR,
		"danger": SEMANTIC_ERROR,
		"coral": SEMANTIC_ERROR,
		"crimson": SEMANTIC_ERROR,
		"warning": SEMANTIC_WARNING,
		"text_on_coral": Color("#FFFFFF"),
		"text_disabled": Color("#857267"),
		"disabled_bg": Color("#281D1A"),
		"disabled_border": Color(0.349, 0.267, 0.231, 0.38),
		"shadow": Color(0.05, 0.025, 0.015, 0.50),
		"scrim": Color(0.067, 0.043, 0.035, 0.72),
		# Classic card face tokens + themed back alias
		"card_bg": CLASSIC_CARD_BG,
		"card_border": CLASSIC_CARD_BORDER,
		"card_text": CLASSIC_CARD_TEXT,
		"suit_red": CLASSIC_SUIT_RED,
		"suit_black": CLASSIC_SUIT_BLACK,
		"card_back": Color("#5562AD"),
	},
	{
		"id": "coral_mid_navy",
		"name": "Coral × Mid Navy",
		"is_light": false,
		# Canonical semantic tokens
		"bg_main": Color("#0A0F29"),
		"surface_elevated": Color("#151C38"),
		"surface_secondary": Color("#202946"),
		"surface_neutral": Color("#343B57"),
		"border": Color("#35415F"),
		"accent": Color("#FF6B6B"),
		"primary_btn": Color("#FF6B6B"),
		"primary_btn_text": Color("#0A0F29"),
		"accent_text": Color("#0A0F29"),
		"text_primary": Color("#F5F6FC"),
		"text_secondary": Color("#ADB6CD"),
		"text_muted": Color("#7985A4"),
		"toggle_off": Color("#343B57"),
		"card_back_fill": Color("#D94B52"),
		"card_back_rim": Color("#FFFDF9"),
		"card_back_inner_border": Color(1.0, 0.992, 0.976, 0.35),
		"card_back_emblem": Color("#FFFDF9"),
		"card_back_accent": Color("#FFFDF9"),
		"card_back_border": Color("#FFFDF9"),
		# Button role helpers (Call Bluff crimson stands cleanly apart from Coral Play)
		"danger_btn": Color("#C82342"),
		"danger_btn_text": Color("#FFFFFF"),
		"call_bluff_btn": Color("#C82342"),
		"call_bluff_text": Color("#FFFFFF"),
		"lan_online_bg": Color("#202946"),
		"lan_online_text": Color("#F5F6FC"),
		"pass_bg": Color("#202946"),
		"pass_text": Color("#F5F6FC"),
		"sort_bg": Color("#151C38"),
		# Shader & ambient backdrop helpers
		"rail_color": Color("#06091B"),
		"trim_color": Color(0.208, 0.255, 0.373, 0.60),
		"bg_primary": Color("#0A0F29"),
		"bg_secondary": Color("#101733"),
		"bg_spotlight": Color("#172042"),
		"bg_surface": Color("#151C38"),
		"bg_sheet": Color("#151C38"),
		"bg_elevated": Color("#202946"),
		"bg_pill": Color("#202946"),
		"bg_hover": Color("#2A3559"),
		"hero_top": Color("#192142"),
		"hero_bottom": Color("#151C38"),
		"border_elevated": Color("#35415F"),
		"border_violet": Color(1.0, 0.420, 0.420, 0.55),
		"border_cyan": Color(1.0, 0.420, 0.420, 0.45),
		"accent_deep": Color("#EB5454"),
		"text_on_accent": Color("#0A0F29"),
		"accent_soft": Color("#FF6B6B"),
		"cyan": Color("#FF6B6B"),
		"text_on_accent_soft": Color("#0A0F29"),
		"success": SEMANTIC_SUCCESS,
		"error": SEMANTIC_ERROR,
		"danger": SEMANTIC_ERROR,
		"coral": SEMANTIC_ERROR,
		"crimson": SEMANTIC_ERROR,
		"warning": SEMANTIC_WARNING,
		"text_on_coral": Color("#FFFFFF"),
		"text_disabled": Color("#67728F"),
		"disabled_bg": Color("#10162E"),
		"disabled_border": Color(0.208, 0.255, 0.373, 0.38),
		"shadow": Color(0.015, 0.025, 0.08, 0.52),
		"scrim": Color(0.020, 0.031, 0.094, 0.74),
		# Classic card face tokens + themed back alias
		"card_bg": CLASSIC_CARD_BG,
		"card_border": CLASSIC_CARD_BORDER,
		"card_text": CLASSIC_CARD_TEXT,
		"suit_red": CLASSIC_SUIT_RED,
		"suit_black": CLASSIC_SUIT_BLACK,
		"card_back": Color("#D94B52"),
	},
	{
		"id": "cyprus_sand",
		"name": "Cyprus × Sand",
		"is_light": false,
		# Canonical semantic tokens
		"bg_main": Color("#004741"),
		"surface_elevated": Color("#07564F"),
		"surface_secondary": Color("#0B6259"),
		"surface_neutral": Color("#186E65"),
		"border": Color("#32766E"),
		"accent": Color("#F0EDE6"),
		"primary_btn": Color("#F0EDE6"),
		"primary_btn_text": Color("#004741"),
		"accent_text": Color("#004741"),
		"accent_muted": Color("#8AA59A"),
		"text_primary": Color("#F5F3ED"),
		"text_secondary": Color("#C1D2CA"),
		"text_muted": Color("#8AA59A"),
		"toggle_off": Color("#32766E"),
		"card_back_fill": Color("#E8E2D5"),
		"card_back_rim": Color("#FFFDF9"),
		"card_back_inner_border": Color(0.0, 0.278, 0.255, 0.28),
		"card_back_emblem": Color("#004741"),
		"card_back_accent": Color("#004741"),
		"card_back_border": Color("#FFFDF9"),
		# Button role helpers
		"danger_btn": SEMANTIC_ERROR,
		"danger_btn_text": Color("#FFFFFF"),
		"call_bluff_btn": SEMANTIC_ERROR,
		"call_bluff_text": Color("#FFFFFF"),
		"lan_online_bg": Color("#07564F"),
		"lan_online_text": Color("#F5F3ED"),
		"pass_bg": Color("#0B6259"),
		"pass_text": Color("#F5F3ED"),
		"sort_bg": Color("#0B6259"),
		# Shader & ambient backdrop helpers
		"rail_color": Color("#003430"),
		"trim_color": Color(0.196, 0.463, 0.431, 0.62),
		"bg_primary": Color("#004741"),
		"bg_secondary": Color("#044F48"),
		"bg_spotlight": Color("#095C54"),
		"bg_surface": Color("#07564F"),
		"bg_sheet": Color("#07564F"),
		"bg_elevated": Color("#0B6259"),
		"bg_pill": Color("#0B6259"),
		"bg_hover": Color("#137167"),
		"hero_top": Color("#0A5B53"),
		"hero_bottom": Color("#07564F"),
		"border_elevated": Color("#32766E"),
		"border_violet": Color(0.941, 0.929, 0.902, 0.60),
		"border_cyan": Color(0.941, 0.929, 0.902, 0.48),
		"accent_deep": Color("#DFDBD2"),
		"text_on_accent": Color("#004741"),
		"accent_soft": Color("#8AA59A"),
		"cyan": Color("#F0EDE6"),
		"text_on_accent_soft": Color("#004741"),
		"success": SEMANTIC_SUCCESS,
		"error": SEMANTIC_ERROR,
		"danger": SEMANTIC_ERROR,
		"coral": SEMANTIC_ERROR,
		"crimson": SEMANTIC_ERROR,
		"warning": SEMANTIC_WARNING,
		"text_on_coral": Color("#FFFFFF"),
		"text_disabled": Color("#759287"),
		"disabled_bg": Color("#044D46"),
		"disabled_border": Color(0.196, 0.463, 0.431, 0.40),
		"shadow": Color(0.0, 0.10, 0.09, 0.42),
		"scrim": Color(0.0, 0.165, 0.149, 0.72),
		# Classic card face tokens + themed back alias
		"card_bg": CLASSIC_CARD_BG,
		"card_border": CLASSIC_CARD_BORDER,
		"card_text": CLASSIC_CARD_TEXT,
		"suit_red": CLASSIC_SUIT_RED,
		"suit_black": CLASSIC_SUIT_BLACK,
		"card_back": Color("#E8E2D5"),
	},
	{
		"id": "caramel_baby_blue",
		"name": "Caramel × Baby Blue",
		"is_light": true,
		# Canonical semantic tokens
		"bg_main": Color("#FCEDD6"),
		"surface_elevated": Color("#FFF7EA"),
		"surface_secondary": Color("#F5DFC0"),
		"surface_neutral": Color("#EBD1AE"),
		"border": Color("#E2C9A7"),
		"accent": Color("#97C6E0"),
		"primary_btn": Color("#C07F45"),
		"primary_btn_text": Color("#FFFFFF"),
		"accent_text": Color("#243A49"),
		"text_primary": Color("#33251B"),
		"text_secondary": Color("#786555"),
		"text_muted": Color("#8D7866"),
		"toggle_off": Color("#D7C8B4"),
		"card_back_fill": Color("#5E94B5"),
		"card_back_rim": Color("#FFFDF9"),
		"card_back_inner_border": Color(1.0, 0.969, 0.918, 0.42),
		"card_back_emblem": Color("#FFF7EA"),
		"card_back_accent": Color("#FFF7EA"),
		"card_back_border": Color("#FFFDF9"),
		# Button role helpers (Online/LAN/Pass Baby Blue with #243A49 ink; Sort/Cancel #F5DFC0)
		"danger_btn": SEMANTIC_ERROR,
		"danger_btn_text": Color("#FFFFFF"),
		"call_bluff_btn": SEMANTIC_ERROR,
		"call_bluff_text": Color("#FFFFFF"),
		"lan_online_bg": Color("#97C6E0"),
		"lan_online_text": Color("#243A49"),
		"pass_bg": Color("#97C6E0"),
		"pass_text": Color("#243A49"),
		"sort_bg": Color("#F5DFC0"),
		# Shader & ambient backdrop helpers
		"rail_color": Color("#F3DEC0"),
		"trim_color": Color(0.886, 0.788, 0.655, 0.85),
		"bg_primary": Color("#FCEDD6"),
		"bg_secondary": Color("#F7E4C8"),
		"bg_spotlight": Color("#FFF7EA"),
		"bg_surface": Color("#FFF7EA"),
		"bg_sheet": Color("#FFF7EA"),
		"bg_elevated": Color("#F5DFC0"),
		"bg_pill": Color("#F5DFC0"),
		"bg_hover": Color("#EAD0AA"),
		"hero_top": Color("#FFFDF8"),
		"hero_bottom": Color("#FFF7EA"),
		"border_elevated": Color("#E2C9A7"),
		"border_violet": Color(0.592, 0.776, 0.878, 0.85),
		"border_cyan": Color(0.753, 0.498, 0.271, 0.75),
		"accent_deep": Color("#C07F45"),
		"text_on_accent": Color("#243A49"),
		"accent_soft": Color("#C07F45"),
		"cyan": Color("#97C6E0"),
		"text_on_accent_soft": Color("#FFFFFF"),
		"success": SEMANTIC_SUCCESS,
		"error": SEMANTIC_ERROR,
		"danger": SEMANTIC_ERROR,
		"coral": SEMANTIC_ERROR,
		"crimson": SEMANTIC_ERROR,
		"warning": SEMANTIC_WARNING,
		"text_on_coral": Color("#FFFFFF"),
		"text_disabled": Color("#A38F7D"),
		"disabled_bg": Color("#EFE0CA"),
		"disabled_border": Color(0.886, 0.788, 0.655, 0.70),
		"shadow": Color(0.20, 0.145, 0.106, 0.12),
		"scrim": Color(0.200, 0.145, 0.106, 0.42),
		# Classic card face tokens + Light-mode cream/caramel back
		"card_bg": CLASSIC_CARD_BG,
		"card_border": CLASSIC_CARD_BORDER,
		"card_text": CLASSIC_CARD_TEXT,
		"suit_red": CLASSIC_SUIT_RED,
		"suit_black": CLASSIC_SUIT_BLACK,
		"card_back": Color("#5E94B5"),
	},
]

const LEGACY_TABLE_MAP: Dictionary = {
	"espresso": DEFAULT_THEME_ID,
	"spruce": DEFAULT_THEME_ID,
	"cyprus": DEFAULT_THEME_ID,
	"plum": DEFAULT_THEME_ID,
	"mid_navy": DEFAULT_THEME_ID,
	"papaya": DEFAULT_THEME_ID,
	"oled_obsidian": DEFAULT_THEME_ID,
	"classic_felt": DEFAULT_THEME_ID,
	"velvet_crimson": DEFAULT_THEME_ID,
	"midnight_orion": DEFAULT_THEME_ID,
	"warm_light": DEFAULT_THEME_ID,
	"classic_felt_legacy": DEFAULT_THEME_ID,
	"midnight_slate": DEFAULT_THEME_ID,
	"deep_crimson": DEFAULT_THEME_ID,
	"warm_walnut": DEFAULT_THEME_ID,
}

var current_table_theme_id: String = DEFAULT_THEME_ID
var sound_muted: bool = false
var fps_overlay_enabled: bool = false

var _font_regular: Font = null
var _font_medium: Font = null
var _font_semibold: Font = null
var _font_bold: Font = null
var _table_shader: Shader = null
var _specular_shader: Shader = null


func _ready() -> void:
	_load_font_resources()
	load_settings()


func _make_tnum_font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var raw := load(path)
	if raw is Font:
		var fv := FontVariation.new()
		fv.base_font = raw
		fv.opentype_features = {"tnum": 1}
		return fv
	return null


func _load_font_resources() -> void:
	_font_regular = _make_tnum_font(FONT_REGULAR_PATH)
	_font_medium = _make_tnum_font(FONT_MEDIUM_PATH)
	_font_semibold = _make_tnum_font(FONT_SEMIBOLD_PATH)
	_font_bold = _make_tnum_font(FONT_BOLD_PATH)
	if _font_regular == null:
		_font_regular = _font_medium if _font_medium != null else _font_semibold
	if _font_medium == null:
		_font_medium = _font_semibold
	if ResourceLoader.exists(TABLE_SHADER_PATH):
		_table_shader = load(TABLE_SHADER_PATH)
	elif ResourceLoader.exists(VIGNETTE_SHADER_PATH):
		_table_shader = load(VIGNETTE_SHADER_PATH)
	if ResourceLoader.exists(SPECULAR_RIM_SHADER_PATH):
		_specular_shader = load(SPECULAR_RIM_SHADER_PATH)


func get_regular_font() -> Font:
	return _font_regular if _font_regular != null else get_semibold_font()


func get_medium_font() -> Font:
	return _font_medium if _font_medium != null else get_semibold_font()


func get_bold_font() -> Font:
	return _font_bold if _font_bold != null else ThemeDB.fallback_font


func get_semibold_font() -> Font:
	return _font_semibold if _font_semibold != null else ThemeDB.fallback_font


func resolve_theme_id(raw_id: String) -> String:
	var candidate := str(LEGACY_TABLE_MAP.get(raw_id, raw_id))
	return candidate if _find_theme(TABLE_THEMES, candidate) != null else DEFAULT_THEME_ID


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var ver := int(cfg.get_value(SETTINGS_SECTION, "version", 1))
		var saved_table := str(cfg.get_value(SETTINGS_SECTION, "table_theme_id", DEFAULT_THEME_ID))
		var had_legacy_card := cfg.has_section_key(SETTINGS_SECTION, "card_theme_id")
		var resolved := resolve_theme_id(saved_table)
		current_table_theme_id = resolved
		sound_muted = bool(cfg.get_value(AUDIO_SECTION, "muted", false))
		if ver >= SETTINGS_VERSION:
			fps_overlay_enabled = bool(cfg.get_value(PREFS_SECTION, "fps_overlay", false))
		else:
			fps_overlay_enabled = false
		if ver < SETTINGS_VERSION or had_legacy_card or saved_table != resolved:
			save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SETTINGS_SECTION, "version", SETTINGS_VERSION)
	cfg.set_value(SETTINGS_SECTION, "table_theme_id", current_table_theme_id)
	if cfg.has_section_key(SETTINGS_SECTION, "card_theme_id"):
		cfg.erase_section_key(SETTINGS_SECTION, "card_theme_id")
	cfg.set_value(AUDIO_SECTION, "muted", sound_muted)
	cfg.set_value(PREFS_SECTION, "fps_overlay", fps_overlay_enabled)
	cfg.save(SETTINGS_PATH)


func contrast_ink(bg: Color) -> Color:
	return Color(0.200, 0.145, 0.106, 1.0) if bg.get_luminance() > 0.34 else Color(0.96, 0.96, 0.95, 1.0)


func is_light_theme() -> bool:
	var tt := get_table_theme()
	return bool(tt.get("is_light", false))


func set_table_theme(theme_id: String) -> void:
	var resolved := resolve_theme_id(theme_id)
	if current_table_theme_id == resolved:
		return
	current_table_theme_id = resolved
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
	var tt := get_table_theme()
	return {
		"id": str(tt["id"]),
		"name": str(tt["name"]),
		"card_bg": CLASSIC_CARD_BG,
		"card_border": CLASSIC_CARD_BORDER,
		"card_text": CLASSIC_CARD_TEXT,
		"suit_red": CLASSIC_SUIT_RED,
		"suit_black": CLASSIC_SUIT_BLACK,
		"card_back": tt["card_back_fill"],
		"card_back_fill": tt["card_back_fill"],
		"card_back_rim": tt["card_back_rim"],
		"card_back_inner_border": tt["card_back_inner_border"],
		"card_back_emblem": tt["card_back_emblem"],
		"card_back_accent": tt["card_back_emblem"],
		"card_back_border": tt["card_back_rim"],
		"selection_accent": tt["accent"],
		"danger": SEMANTIC_ERROR,
	}


func get_table_themes() -> Array[Dictionary]:
	return TABLE_THEMES.duplicate(true)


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


func attach_specular_rim(target: Control, radius: int = 24, top_alpha: float = 0.16, bottom_alpha: float = 0.03) -> ColorRect:
	if target == null:
		return null
	var tt := get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var eff_top := minf(top_alpha, 0.28) if is_light else minf(top_alpha, 0.09)
	var eff_bot := minf(bottom_alpha, 0.04) if is_light else minf(bottom_alpha, 0.02)
	var rim_col := Color(1.0, 1.0, 1.0, 1.0) if is_light else Color(tt["border"].r, tt["border"].g, tt["border"].b, 1.0)
	if is_light:
		rim_col = Color(1.0, 0.99, 0.96, 1.0)
	if target.has_meta("_specular_rim_node"):
		var existing = target.get_meta("_specular_rim_node")
		if is_instance_valid(existing) and existing.material is ShaderMaterial:
			var sm := existing.material as ShaderMaterial
			sm.set_shader_parameter("corner_radius", float(radius))
			sm.set_shader_parameter("top_alpha", eff_top)
			sm.set_shader_parameter("bottom_alpha", eff_bot)
			sm.set_shader_parameter("rim_color", rim_col)
			return existing
	if _specular_shader == null and ResourceLoader.exists(SPECULAR_RIM_SHADER_PATH):
		_specular_shader = load(SPECULAR_RIM_SHADER_PATH)
	if _specular_shader == null:
		return null

	var rim := ColorRect.new()
	rim.name = "SpecularRimOverlay"
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	rim.z_index = 0
	var mat := ShaderMaterial.new()
	mat.shader = _specular_shader
	mat.set_shader_parameter("rect_size", target.size if target.size.x > 4.0 else Vector2(200.0, 48.0))
	mat.set_shader_parameter("corner_radius", float(radius))
	mat.set_shader_parameter("rim_width", 1.0)
	mat.set_shader_parameter("top_alpha", eff_top)
	mat.set_shader_parameter("bottom_alpha", eff_bot)
	mat.set_shader_parameter("rim_color", rim_col)
	rim.material = mat
	target.add_child(rim)
	target.set_meta("_specular_rim_node", rim)
	target.resized.connect(func() -> void:
		if is_instance_valid(rim) and rim.material is ShaderMaterial and target.size.x > 1.0 and target.size.y > 1.0:
			(rim.material as ShaderMaterial).set_shader_parameter("rect_size", target.size)
	)
	return rim


func apply_table_backdrop(
	bg_rect: ColorRect,
	animate: bool = true,
	show_drop_ring: bool = false,
	drop_ring_center: Vector2 = Vector2(0.5, 0.44),
	rail_inset: float = 0.036,
	drop_ring_radius: float = 0.172,
	show_table_markings: bool = true
) -> void:
	if bg_rect == null:
		return
	var tt := get_table_theme()
	bg_rect.color = tt["bg_main"]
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

	var is_light := bool(tt.get("is_light", false))
	var aspect := bg_rect.size.x / maxf(1.0, bg_rect.size.y) if bg_rect.size.y > 1.0 else (412.0 / 915.0)
	mat.set_shader_parameter("aspect_ratio", aspect)
	mat.set_shader_parameter("rail_inset", rail_inset)
	mat.set_shader_parameter("show_table_markings", 1.0 if show_table_markings else 0.0)
	mat.set_shader_parameter("grain_amount", 0.008 if (show_table_markings and show_drop_ring) else 0.0)
	mat.set_shader_parameter("show_drop_ring", 1.0 if (show_table_markings and show_drop_ring) else 0.0)
	mat.set_shader_parameter("drop_ring_center", drop_ring_center)
	mat.set_shader_parameter("drop_ring_radius", drop_ring_radius)
	mat.set_shader_parameter("is_light_mode", 1.0 if is_light else 0.0)

	var t_rail: Color = tt["rail_color"]
	var t_trim: Color = tt["trim_color"]
	var t_edge: Color = tt["bg_main"]
	var t_center: Color = tt["bg_spotlight"] if show_drop_ring else (tt["bg_secondary"] if not show_table_markings else tt["bg_main"].lerp(tt["bg_spotlight"], 0.72))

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


func morph_panel_style(
	panel: Control,
	target_bg: Color,
	target_border: Color = Color.TRANSPARENT,
	radius: int = 24,
	border_w: int = 0,
	shadow_sz: int = 12,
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
	radius: int = 24,
	border_w: int = 0,
	shadow_sz: int = 10,
	shadow_off: Vector2 = Vector2(0.0, 4.0)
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
	radius: int = 16,
	border_w: int = 0,
	shadow_sz: int = 6
) -> void:
	var tt := get_table_theme()
	var is_light := bool(tt.get("is_light", false))
	var hover_target: Color = tt.get("bg_hover", bg.lightened(0.08))
	var hover_bg := bg.darkened(0.06) if (is_light or bg.get_luminance() > 0.5) else bg.lerp(hover_target, 0.65)
	var press_bg := bg.darkened(0.11)
	var dis_bg: Color = tt.get("disabled_bg", bg.lerp(tt["bg_main"], 0.48))
	var dis_border: Color = tt.get("disabled_border", Color.TRANSPARENT)

	var hover_border: Color = border.lightened(0.14) if (border != Color.TRANSPARENT and border_w > 0) else Color.TRANSPARENT
	var focus_border: Color = tt["primary_btn"] if is_light else tt["accent"]

	var normal_sb := make_stylebox(bg, border, radius, border_w, shadow_sz)
	var hover_sb := make_stylebox(hover_bg, hover_border, radius, border_w, shadow_sz + 1)
	var press_sb := make_stylebox(press_bg, border, radius, border_w, maxi(0, shadow_sz - 3), Vector2(0.0, 1.0))
	var focus_sb := make_stylebox(bg, focus_border, radius, maxi(border_w, 2), shadow_sz)
	var dis_sb := make_stylebox(dis_bg, dis_border, radius, 1 if dis_border != Color.TRANSPARENT else 0, 0)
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
	btn.add_theme_color_override("font_disabled_color", dis_token)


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
