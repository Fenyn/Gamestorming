extends Node

signal changed()

const SAVE_PATH: String = "user://settings.json"

var air_enabled: bool = true
var water_enabled: bool = true
var food_enabled: bool = true
var mouse_sensitivity: float = 1.0
var fog_quality: int = 2
var ssao_quality: int = 2
var goals_enabled: bool = true

var _handler: SaveFileHandler = SaveFileHandler.new(SAVE_PATH, 1)


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var data: Dictionary = _handler.load_dict()
	if data.is_empty():
		return
	air_enabled = bool(data.get("air_enabled", air_enabled))
	water_enabled = bool(data.get("water_enabled", water_enabled))
	food_enabled = bool(data.get("food_enabled", food_enabled))
	mouse_sensitivity = float(data.get("mouse_sensitivity", mouse_sensitivity))
	fog_quality = clampi(int(data.get("fog_quality", fog_quality)), 0, 2)
	ssao_quality = clampi(int(data.get("ssao_quality", ssao_quality)), 0, 2)
	goals_enabled = bool(data.get("goals_enabled", goals_enabled))
	changed.emit()


func save_settings() -> void:
	var data: Dictionary = {
		"air_enabled": air_enabled,
		"water_enabled": water_enabled,
		"food_enabled": food_enabled,
		"mouse_sensitivity": mouse_sensitivity,
		"fog_quality": fog_quality,
		"ssao_quality": ssao_quality,
		"goals_enabled": goals_enabled,
	}
	_handler.save_dict(data)
	changed.emit()
