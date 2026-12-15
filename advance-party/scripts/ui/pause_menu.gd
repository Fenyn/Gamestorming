## Resume, Settings, Controls, Save, Load, New game and Quit. Load stays disabled until there is a
## save. New game and Quit ask once before acting.
extends PanelContainer

signal resume_requested()
signal settings_requested()
signal controls_requested()
## A short message for the HUD toast, such as after saving.
signal notice(text: String)

const UiText = preload("res://scripts/ui/ui_text.gd")

## What the pending Yes does: &"new_game", &"quit" or &"".
var asking: StringName = &""

@onready var _title: Label = $Box/Title
@onready var _resume: Button = $Box/Resume
@onready var _settings: Button = $Box/Settings
@onready var _controls: Button = $Box/Controls
@onready var _save: Button = $Box/Save
@onready var _load: Button = $Box/Load
@onready var _new_game: Button = $Box/NewGame
@onready var _quit: Button = $Box/Quit
@onready var _confirm: Control = $Box/Confirm
@onready var _question: Label = $Box/Confirm/Question
@onready var _yes: Button = $Box/Confirm/Row/Yes
@onready var _no: Button = $Box/Confirm/Row/No


func _ready() -> void:
	_title.text = UiText.PAUSED
	_resume.text = UiText.RESUME
	_settings.text = UiText.SETTINGS
	_controls.text = UiText.CONTROLS
	_save.text = UiText.SAVE
	_load.text = UiText.LOAD
	_new_game.text = UiText.NEW_GAME
	_quit.text = UiText.QUIT
	_yes.text = UiText.YES
	_no.text = UiText.NO
	_new_game.tooltip_text = UiText.LOST_HOVER
	_quit.tooltip_text = UiText.LOST_HOVER
	_load.tooltip_text = UiText.LOST_HOVER
	for b: Button in [_new_game, _quit, _load]:
		b.set_meta(&"hover_beside", true)
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_settings.pressed.connect(func() -> void: settings_requested.emit())
	_controls.pressed.connect(func() -> void: controls_requested.emit())
	_save.pressed.connect(_on_save)
	_load.pressed.connect(_on_load)
	_new_game.pressed.connect(_ask.bind(&"new_game"))
	_quit.pressed.connect(_ask.bind(&"quit"))
	_yes.pressed.connect(_on_yes)
	_no.pressed.connect(_ask.bind(&""))


func open_screen(_sim: Sim) -> void:
	_ask(&"")
	show()
	_sync()


func close_screen() -> void:
	_ask(&"")
	hide()


func refresh(_sim: Sim) -> bool:
	return true


func _sync() -> void:
	_load.disabled = not Game.has_save()


func button(name_of: String) -> Button:
	return get_node_or_null("Box/" + name_of) as Button


func _ask(what: StringName) -> void:
	asking = what
	_confirm.visible = what != &""
	_question.text = UiText.CONFIRM_NEW if what == &"new_game" else UiText.CONFIRM_QUIT
	for b: Button in [_resume, _settings, _controls, _save, _load, _new_game, _quit]:
		b.visible = what == &""


func _on_yes() -> void:
	var what: StringName = asking
	_ask(&"")
	match what:
		&"new_game":
			if Game.new_game():
				resume_requested.emit()
		&"quit":
			get_tree().quit()


func _on_save() -> void:
	notice.emit(UiText.SAVED if Game.save_game() else UiText.SAVE_FAILED)
	_sync()


func _on_load() -> void:
	if Game.load_game():
		resume_requested.emit()
	else:
		notice.emit(UiText.LOAD_FAILED)
