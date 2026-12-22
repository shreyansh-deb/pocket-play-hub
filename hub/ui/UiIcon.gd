class_name UiIcon
extends TextureRect
## Crisp rounded SVG icon loader backed by bundled icons at svg/scale = 4.0 with mipmaps.

const ICON_DIR := "res://hub/assets/icons/"
const ALIASES := {
	"sound_on": "volume_on",
	"sound_off": "volume_off",
	"lan": "wifi",
}

static var _tex_cache: Dictionary = {}

@export var kind: String = "dot":
	set(v):
		kind = v
		_sync_texture()

@export var icon_color: Color = Color.WHITE:
	set(v):
		icon_color = v
		self_modulate = v


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	self_modulate = icon_color
	_sync_texture()


func configure(p_kind: String, p_color: Color, p_size: Vector2 = Vector2(16.0, 16.0)) -> void:
	custom_minimum_size = p_size
	size = p_size
	kind = p_kind
	icon_color = p_color
	_sync_texture()


static func load_icon_texture(icon_name: String) -> Texture2D:
	var key := str(ALIASES.get(icon_name, icon_name))
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var path := "%s%s.svg" % [ICON_DIR, key]
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_tex_cache[key] = tex
			return tex
	var fallback := "%sdot.svg" % ICON_DIR
	if ResourceLoader.exists(fallback):
		var ftex := load(fallback) as Texture2D
		_tex_cache[key] = ftex
		return ftex
	return null


func _sync_texture() -> void:
	texture = load_icon_texture(kind)
	self_modulate = icon_color
