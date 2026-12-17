class_name BugReportPanel
extends CanvasLayer
## The report window. Shows the frozen frame, lets the player circle the problem,
## and takes a note. BugReporter owns the files and the network.

signal send_pressed(note: String, marked: Image)
signal hold_pressed(note: String, marked: Image)
signal send_batch_pressed(note: String, marked: Image)
signal close_pressed()

const MAX_REPLIES: int = 20
const TOAST_SECONDS: float = 8.0

@onready var _root: Control = %Root
@onready var _shot_rect: TextureRect = %Shot
@onready var _sketch: BugSketch = %Sketch
@onready var _note: TextEdit = %Note
@onready var _replies: RichTextLabel = %Replies
@onready var _send_button: Button = %SendButton
@onready var _hold_button: Button = %HoldButton
@onready var _batch_button: Button = %BatchButton
@onready var _clear_button: Button = %ClearButton
@onready var _close_button: Button = %CloseButton
@onready var _toast: Label = %Toast
@onready var _toast_timer: Timer = %ToastTimer

var _shot: Image = null
var _reply_lines: PackedStringArray = []


func _ready() -> void:
	_root.visible = false
	_toast.visible = false
	_replies.visible = false
	_send_button.pressed.connect(func() -> void: send_pressed.emit(_note.text, _sketch.render_marked(_shot)))
	_hold_button.pressed.connect(func() -> void: hold_pressed.emit(_note.text, _sketch.render_marked(_shot)))
	_batch_button.pressed.connect(func() -> void: send_batch_pressed.emit(_note.text, _sketch.render_marked(_shot)))
	_clear_button.pressed.connect(_sketch.clear)
	_close_button.pressed.connect(func() -> void: close_pressed.emit())
	_toast_timer.timeout.connect(func() -> void: _toast.visible = false)


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close_pressed.emit()
	elif key.keycode == KEY_ENTER and key.ctrl_pressed:
		get_viewport().set_input_as_handled()
		send_pressed.emit(_note.text, _sketch.render_marked(_shot))


func is_open() -> bool:
	return _root.visible


func open_with(shot: Image, held_count: int) -> void:
	_shot = shot
	_shot_rect.texture = ImageTexture.create_from_image(shot)
	_sketch.begin(shot.get_size())
	_note.text = ""
	_batch_button.text = "Send held (%d)" % held_count
	_batch_button.disabled = held_count == 0
	_root.visible = true
	_note.grab_focus()


func close_panel() -> void:
	_root.visible = false
	_shot_rect.texture = null
	_shot = null
	_sketch.clear()


func show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_timer.start(TOAST_SECONDS)


func add_reply(text: String) -> void:
	_reply_lines.append("Claude: " + text)
	if _reply_lines.size() > MAX_REPLIES:
		_reply_lines = _reply_lines.slice(_reply_lines.size() - MAX_REPLIES)
	_replies.text = "\n".join(_reply_lines)
	_replies.visible = true
	show_toast("Claude: " + text)
