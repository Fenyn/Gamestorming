## One slot: the icon, or the name's initials when no icon exists, a count, and the name on hover.
## Emits `chosen` when clicked with an item in it.
extends Button

signal chosen(item: StringName, count: int)

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")

var item: StringName = &""
var count: int = 0

@onready var _icon: TextureRect = $Icon
@onready var _initials: Label = $Initials
@onready var _count: Label = $Count


func _ready() -> void:
	pressed.connect(_on_pressed)


## Shows `n` of `id`; an empty id shows an empty slot. `count_text` replaces the plain count, and
## `faded` greys the icon for a part that is not there.
func show_item(data: GameData, id: StringName, n: int, count_text: String = "", faded: bool = false) -> void:
	item = id
	count = n
	var tex: Texture2D = UiKit.icon(data, id)
	_icon.texture = tex
	_icon.modulate = get_theme_color(&"dim_icon", &"Hud") if faded else Color.WHITE
	var name_text: String = UiText.name_of(data, id) if id != &"" else ""
	_initials.text = UiText.initials(name_text) if tex == null else ""
	if count_text != "":
		_count.text = count_text
	elif id != &"" and n > 0:
		_count.text = str(n)
	else:
		_count.text = ""
	tooltip_text = name_text


func _on_pressed() -> void:
	if item != &"":
		chosen.emit(item, count)
