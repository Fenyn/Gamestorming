extends Control
## The settings screen: Fullscreen, Window size, Animation, Music and Sound. A change is applied at
## once and saved to `path`. Window size is shut while Fullscreen is on. Music and Sound are 0 to 10,
## stepped by their - and + buttons; 0 mutes. With `dev` set (or `-- --dev-shot=<png>`) nothing is
## loaded, applied or saved.

const MenuLook = preload("res://scripts/menu/menu_look.gd")
const SettingsStore = preload("res://scripts/menu/settings_store.gd")

var dev: bool = false
var path: String = SettingsStore.PATH

var _music: int = int(SettingsStore.defaults()["music"])
var _sound: int = int(SettingsStore.defaults()["sound"])

@onready var _fullscreen: CheckBox = $Fullscreen
@onready var _size: OptionButton = $Size
@onready var _animation: OptionButton = $Animation
@onready var _music_down: Button = $MusicDown
@onready var _music_up: Button = $MusicUp
@onready var _music_value: Label = $MusicValue
@onready var _sound_down: Button = $SoundDown
@onready var _sound_up: Button = $SoundUp
@onready var _sound_value: Label = $SoundValue
@onready var _back: Button = $Back


func _ready() -> void:
	var shot: String = MenuLook.dev_arg("--dev-shot=")
	if shot != "":
		dev = true
	var focusable: Array[Control] = [_fullscreen, _size, _animation, _music_down, _music_up, _sound_down, _sound_up, _back]
	for c: Control in focusable:
		MenuLook.focus_look(c)
	if not dev:
		var data: Dictionary = SettingsStore.load_from(path)
		_fullscreen.button_pressed = bool(data["fullscreen"])
		_size.select(SettingsStore.SCALES.find(int(data["scale"])))
		_animation.select(SettingsStore.ANIMATIONS.find(str(data["animation"])))
		_music = int(data["music"])
		_sound = int(data["sound"])
	_show_volumes()
	_size.disabled = _fullscreen.button_pressed
	_fullscreen.toggled.connect(func(_on: bool) -> void: _changed())
	_size.item_selected.connect(func(_i: int) -> void: _changed())
	_animation.item_selected.connect(func(_i: int) -> void: _changed())
	_music_down.pressed.connect(func() -> void: step_music(-1))
	_music_up.pressed.connect(func() -> void: step_music(1))
	_sound_down.pressed.connect(func() -> void: step_sound(-1))
	_sound_up.pressed.connect(func() -> void: step_sound(1))
	_back.pressed.connect(func() -> void: Session.goto(Session.TITLE_SCENE))
	_fullscreen.grab_focus()
	if shot != "":
		MenuLook.shoot(self, shot)


func current() -> Dictionary:
	return {
		"fullscreen": _fullscreen.button_pressed,
		"scale": SettingsStore.SCALES[_size.selected],
		"animation": SettingsStore.ANIMATIONS[_animation.selected],
		"music": _music,
		"sound": _sound,
	}


## Moves Music by `delta` steps, held between 0 and 10.
func step_music(delta: int) -> void:
	_music = clampi(_music + delta, 0, SettingsStore.VOLUME_MAX)
	_changed()


## Moves Sound by `delta` steps, held between 0 and 10.
func step_sound(delta: int) -> void:
	_sound = clampi(_sound + delta, 0, SettingsStore.VOLUME_MAX)
	_changed()


func _show_volumes() -> void:
	_music_value.text = str(_music)
	_sound_value.text = str(_sound)


func _changed() -> void:
	_size.disabled = _fullscreen.button_pressed
	_show_volumes()
	if dev:
		return
	var data: Dictionary = current()
	SettingsStore.apply(data)
	SettingsStore.save_to(path, data)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Session.goto(Session.TITLE_SCENE)
