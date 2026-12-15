## One part of a cost: the item's icon on a light chip and the count needed. The count turns the
## warning colour when the backpack holds fewer; the hover names the item.
extends PanelContainer

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")

var item: StringName = &""
var need: int = 0
## True when the backpack holds fewer than `need`.
var short: bool = false

@onready var _icon: TextureRect = $Row/Icon
@onready var _initials: Label = $Row/Initials
@onready var _count: Label = $Row/Count


## `count_text` replaces the plain count, for paid-over-cost.
func show_cost(data: GameData, id: StringName, n: int, have: int, count_text: String = "") -> void:
	item = id
	need = n
	short = have < n
	var tex: Texture2D = UiKit.icon(data, id)
	_icon.texture = tex
	_icon.visible = tex != null
	var item_name: String = UiText.name_of(data, id)
	_initials.visible = tex == null
	_initials.text = UiText.initials(item_name)
	_count.text = count_text if count_text != "" else str(n)
	if short:
		_count.add_theme_color_override(&"font_color", get_theme_color(&"warn_text", &"Hud"))
	else:
		_count.remove_theme_color_override(&"font_color")
	tooltip_text = item_name


func count_text() -> String:
	return _count.text
