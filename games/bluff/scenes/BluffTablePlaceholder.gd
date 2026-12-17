extends Control
## Phase 1 cartridge entry placeholder so GameRegistry points to a valid scene.

@onready var _back_btn: Button = $Center/Card/VBox/BackButton


func _ready() -> void:
	_back_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://hub/scenes/HubMain.tscn")
	)
