## The name of a stage that just fired, held large and then faded out.
extends Label

@export var hold_seconds: float = 3.5
@export var fade_seconds: float = 1.5

var _tween: Tween = null


func _ready() -> void:
	hide()


func show_stage(stage_name: String) -> void:
	if _tween != null:
		_tween.kill()
	text = stage_name
	modulate.a = 1.0
	show()
	_tween = create_tween()
	_tween.tween_interval(hold_seconds)
	_tween.tween_property(self, "modulate:a", 0.0, fade_seconds)
	_tween.tween_callback(hide)
