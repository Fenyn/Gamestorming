## The Settings autoload as buttons and a slider. Every change is written to Settings and saved at
## once; Game turns the survival toggles into a command.
extends PanelContainer

signal back_requested()

const UiText = preload("res://scripts/ui/ui_text.gd")
const TOGGLES: Dictionary = {&"air": "air_enabled", &"water": "water_enabled", &"food": "food_enabled",
	&"goals": "goals_enabled"}
const QUALITIES: Dictionary = {&"fog": "fog_quality", &"ssao": "ssao_quality"}
const QUALITY_BUTTONS: Array[String] = ["Off", "Low", "High"]

@onready var _title: Label = $Box/Title
@onready var _slider: HSlider = $Box/Rows/Sensitivity/Slider
@onready var _sensitivity: Label = $Box/Rows/Sensitivity/Value
@onready var _back: Button = $Box/Back


func _ready() -> void:
	_title.text = UiText.SETTINGS
	_back.text = UiText.BACK
	_back.pressed.connect(func() -> void: back_requested.emit())
	($Box/Rows/SensitivityName as Label).text = UiText.MOUSE_SENSITIVITY
	for id: StringName in TOGGLES:
		var row: String = String(id).capitalize()
		var name_label: Label = get_node("Box/Rows/%sName" % row) as Label
		name_label.text = str(UiText.METER_NAMES.get(id, UiText.GOALS))
		name_label.tooltip_text = str(UiText.SETTING_HOVER[id])
		for b: String in ["On", "Off"]:
			var button: Button = get_node("Box/Rows/%s/%s" % [row, b]) as Button
			button.text = UiText.ON if b == "On" else UiText.OFF
			button.tooltip_text = str(UiText.SETTING_HOVER[id])
			button.set_meta(&"hover_beside", true)
			button.toggled.connect(_on_toggle.bind(id, b == "On"))
	for id: StringName in QUALITIES:
		var row: String = String(id).capitalize()
		var name_label: Label = get_node("Box/Rows/%sName" % row) as Label
		name_label.text = UiText.FOG if id == &"fog" else UiText.SSAO
		name_label.tooltip_text = str(UiText.SETTING_HOVER[id])
		for i: int in QUALITY_BUTTONS.size():
			var button: Button = get_node("Box/Rows/%s/%s" % [row, QUALITY_BUTTONS[i]]) as Button
			button.text = UiText.QUALITY[i]
			button.tooltip_text = str(UiText.SETTING_HOVER[id])
			button.set_meta(&"hover_beside", true)
			button.toggled.connect(_on_quality.bind(id, i))
	_slider.value_changed.connect(_on_sensitivity)
	sync()


func open_screen(_sim: Sim) -> void:
	show()
	sync()


func close_screen() -> void:
	hide()


func refresh(_sim: Sim) -> bool:
	return true


## Shows what Settings holds now, without sending any change.
func sync() -> void:
	for id: StringName in TOGGLES:
		var on: bool = bool(Settings.get(TOGGLES[id]))
		var row: String = String(id).capitalize()
		(get_node("Box/Rows/%s/On" % row) as Button).set_pressed_no_signal(on)
		(get_node("Box/Rows/%s/Off" % row) as Button).set_pressed_no_signal(not on)
	for id: StringName in QUALITIES:
		var level: int = int(Settings.get(QUALITIES[id]))
		var row: String = String(id).capitalize()
		for i: int in QUALITY_BUTTONS.size():
			(get_node("Box/Rows/%s/%s" % [row, QUALITY_BUTTONS[i]]) as Button).set_pressed_no_signal(i == level)
	_slider.set_value_no_signal(Settings.mouse_sensitivity)
	_sensitivity.text = UiText.SENSITIVITY_VALUE % Settings.mouse_sensitivity


func toggle_button(id: StringName, on: bool) -> Button:
	return get_node_or_null("Box/Rows/%s/%s" % [String(id).capitalize(), "On" if on else "Off"]) as Button


func quality_button(id: StringName, level: int) -> Button:
	return get_node_or_null("Box/Rows/%s/%s" % [String(id).capitalize(), QUALITY_BUTTONS[level]]) as Button


func _on_toggle(pressed: bool, id: StringName, on: bool) -> void:
	if not pressed:
		return
	Settings.set(TOGGLES[id], on)
	Settings.save_settings()


func _on_quality(pressed: bool, id: StringName, level: int) -> void:
	if not pressed:
		return
	Settings.set(QUALITIES[id], level)
	Settings.save_settings()


func _on_sensitivity(value: float) -> void:
	Settings.mouse_sensitivity = value
	_sensitivity.text = UiText.SENSITIVITY_VALUE % value
	Settings.save_settings()
