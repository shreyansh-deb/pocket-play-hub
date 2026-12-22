class_name SuitIcon
extends TextureRect
## Crisp 4x vector SVG playing-card suit pip (0=Spade, 1=Heart, 2=Diamond, 3=Club).
## Zero Unicode fallback glyphs and zero per-frame CanvasItem redraws.

const SUIT_TEXTURES: Array[Texture2D] = [
	preload("res://games/bluff/assets/suits/spade.svg"),
	preload("res://games/bluff/assets/suits/heart.svg"),
	preload("res://games/bluff/assets/suits/diamond.svg"),
	preload("res://games/bluff/assets/suits/club.svg"),
]

@export_range(0, 3) var suit: int = 0:
	set(v):
		suit = clampi(v, 0, 3)
		_sync_texture()

@export var suit_color: Color = Color.WHITE:
	set(v):
		suit_color = v
		self_modulate = v


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	self_modulate = suit_color
	_sync_texture()


func configure(p_suit: int, p_color: Color, p_min_size: Vector2 = Vector2(14.0, 14.0)) -> void:
	custom_minimum_size = p_min_size
	size = p_min_size
	suit = p_suit
	suit_color = p_color
	_sync_texture()


func _sync_texture() -> void:
	if suit >= 0 and suit < SUIT_TEXTURES.size():
		texture = SUIT_TEXTURES[suit]
	self_modulate = suit_color
