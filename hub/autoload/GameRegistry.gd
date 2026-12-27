extends Node
## Central registry of playable game cartridges for Pocket Play Hub.
## Future games (Racing, TPS, FPS, etc.) register here as self-contained modules.

signal registry_updated

var _games: Array[Dictionary] = []
var _games_by_id: Dictionary = {}


func _ready() -> void:
	_configure_display_refresh_rate()
	_register_default_cartridges()


func _configure_display_refresh_rate() -> void:
	var screen_hz := DisplayServer.screen_get_refresh_rate()
	Engine.max_fps = 120 if screen_hz <= 0.0 else maxi(120, int(round(screen_hz)))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)


func _register_default_cartridges() -> void:
	register_game({
		"id": "bluff",
		"title": "Bluff",
		"tagline": "Classic social deception card game — Indian Free-Rank, Sequential A-K, or Custom rules.",
		"min_players": 2,
		"max_players": 6,
		"entry_scene": "res://games/bluff/scenes/BluffTable.tscn",
		"badge": "2–6 Players • Card",
		"is_playable_phase": true,
		"preferred_orientation": DisplayServer.SCREEN_SENSOR_PORTRAIT,
	})
	register_game({
		"id": "uno",
		"title": "UNO",
		"tagline": "All 4 UNO modes playable — Classic, No Mercy, Flip & Liar's UNO.",
		"min_players": 2,
		"max_players": 8,
		"entry_scene": "res://games/uno/scenes/UnoTable.tscn",
		"badge": "2–8 Players • Card",
		"is_playable_phase": true,
		"preferred_orientation": DisplayServer.SCREEN_SENSOR_PORTRAIT,
	})


static func get_mode_max_players(game_id: String, uno_mode: String = "") -> int:
	if game_id == "bluff":
		return 6
	if game_id == "uno":
		if uno_mode == "uno_no_mercy" or uno_mode == "uno_liars" or uno_mode == "liars_uno":
			return 6
		return 8
	return 4


func register_game(meta: Dictionary) -> void:
	var game_id := str(meta.get("id", "")).strip_edges()
	if game_id.is_empty():
		push_warning("GameRegistry.register_game: empty id ignored")
		return
	var normalized := {
		"id": game_id,
		"title": str(meta.get("title", game_id.capitalize())),
		"tagline": str(meta.get("tagline", "")),
		"min_players": int(meta.get("min_players", 2)),
		"max_players": int(meta.get("max_players", 4)),
		"entry_scene": str(meta.get("entry_scene", "")),
		"badge": str(meta.get("badge", "")),
		"is_playable_phase": bool(meta.get("is_playable_phase", false)),
		"preferred_orientation": int(meta.get("preferred_orientation", DisplayServer.SCREEN_SENSOR)),
	}
	if _games_by_id.has(game_id):
		for i in range(_games.size()):
			if _games[i]["id"] == game_id:
				_games[i] = normalized
				break
	else:
		_games.append(normalized)
	_games_by_id[game_id] = normalized
	registry_updated.emit()


func get_games() -> Array[Dictionary]:
	return _games.duplicate(true)


func get_game(game_id: String) -> Dictionary:
	if _games_by_id.has(game_id):
		return (_games_by_id[game_id] as Dictionary).duplicate(true)
	return {}


func has_game(game_id: String) -> bool:
	return _games_by_id.has(game_id)


func get_preferred_orientation(game_id: String) -> int:
	if _games_by_id.has(game_id):
		return int((_games_by_id[game_id] as Dictionary).get("preferred_orientation", DisplayServer.SCREEN_SENSOR_PORTRAIT))
	if game_id == "drift_rush" or game_id == "arena_fps":
		return DisplayServer.SCREEN_SENSOR_LANDSCAPE
	return DisplayServer.SCREEN_SENSOR_PORTRAIT
