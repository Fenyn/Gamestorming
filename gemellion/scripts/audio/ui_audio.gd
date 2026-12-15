extends Node
## Asks the music hub for a track and gives every button under `root_path` its sounds: a quiet one on
## hover, a press (or the back sound for the buttons named in `rules.back_buttons`), and the can't-do
## sound for a click on a button that is shut. A button with a `hovered` signal is a skill button: its
## cast has its own sound, so it gets hover and can't-do only. The sounds go through the hub, which
## outlives the screen, so a press that changes scene is not cut off.

const MusicHub = preload("res://scripts/audio/music_hub.gd")

## The track to play, or empty for none.
@export var track: StringName = &"menu"
@export var root_path: NodePath = ^".."

## How many buttons were wired.
var wired: int = 0

var _hub: MusicHub = null
var _back_names: Array = []


func _ready() -> void:
	_hub = MusicHub.of(get_tree()) as MusicHub
	_back_names = _hub.plan.data["rules"]["back_buttons"]
	if track != &"":
		_hub.play_track(track)
	var root: Node = get_node_or_null(root_path)
	if root != null:
		_wire_tree(root)


func _wire_tree(node: Node) -> void:
	if node is BaseButton:
		_wire(node as BaseButton)
	for c: Node in node.get_children():
		_wire_tree(c)


func _wire(b: BaseButton) -> void:
	wired += 1
	b.mouse_entered.connect(_on_hover.bind(b))
	if not b.has_signal("hovered"):
		b.pressed.connect(_on_pressed.bind(b))
	b.gui_input.connect(_on_gui_input.bind(b))


func _on_hover(b: BaseButton) -> void:
	if not b.disabled or b.has_signal("hovered"):
		_hub.play_sound(&"ui_hover")


func _on_pressed(b: BaseButton) -> void:
	_hub.play_sound(&"ui_back" if _back_names.has(String(b.name)) else &"ui_press")


func _on_gui_input(event: InputEvent, b: BaseButton) -> void:
	if not b.disabled or not event is InputEventMouseButton:
		return
	var click: InputEventMouseButton = event
	if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_hub.play_sound(&"cant")
