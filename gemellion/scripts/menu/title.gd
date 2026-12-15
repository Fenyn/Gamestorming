extends Control
## The title screen: Duel, Settings, Quit. The saved settings are applied the first time it opens.
## With `-- --dev-shot=<png>` it saves a screenshot and quits, and settings are neither loaded nor saved.

const MenuLook = preload("res://scripts/menu/menu_look.gd")
const SettingsStore = preload("res://scripts/menu/settings_store.gd")

static var _settings_applied: bool = false

@onready var _duel: Button = $Duel
@onready var _settings: Button = $Settings
@onready var _quit: Button = $Quit


func _ready() -> void:
	var shot: String = MenuLook.dev_arg("--dev-shot=")
	if shot == "" and not _settings_applied:
		_settings_applied = true
		SettingsStore.apply(SettingsStore.load_from(SettingsStore.PATH))
	for b: Button in [_duel, _settings, _quit]:
		MenuLook.focus_look(b)
	_duel.pressed.connect(func() -> void: Session.goto(Session.SETUP_SCENE))
	_settings.pressed.connect(func() -> void: Session.goto(Session.SETTINGS_SCENE))
	_quit.pressed.connect(func() -> void: get_tree().quit())
	_duel.grab_focus()
	if shot != "":
		MenuLook.shoot(self, shot)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
