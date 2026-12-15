extends Control
## The small hover for a mark or a status, in the skill card's style: a header row of the icon and
## the bold title (the name and its count), then the one-line rule. 206 px wide unless `panel_width`
## says otherwise. The height follows the text: 24 px above the first line, 10 px per line, 5 below.

const Pal = preload("res://scripts/ui/pal.gd")

const FONT: Font = preload("res://assets/fonts/PixeloidSans.ttf")
const PAD: int = 6
const TITLE_X: int = 26
const BODY_TOP: int = 24
const LINE: int = 10
const BOTTOM: int = 5
const MIN_LINES: int = 1

@export var panel_width: int = 206

@onready var _icon: TextureRect = $Icon
@onready var _title: Label = $Title
@onready var _body: Label = $Body


func _ready() -> void:
	_body.add_theme_constant_override("line_spacing", LINE - int(FONT.get_height(9)))


## `body` lines are separated by "\n"; an empty line is a gap. With no icon the title starts at the
## left padding.
func set_content(title: String, body: String, icon: Texture2D = null) -> void:
	Pal.place_icon(_icon, icon, Vector2(PAD, 5))
	_icon.visible = icon != null
	_title.text = title
	_title.position = Vector2(TITLE_X if icon != null else PAD, 7)
	_body.text = body
	var width: int = panel_width - 2 * PAD
	var lines: int = maxi(MIN_LINES, ceili(FONT.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, width, 9).y / FONT.get_height(9)))
	_body.position = Vector2(PAD, BODY_TOP)
	_body.size = Vector2(width, lines * LINE)
	custom_minimum_size = Vector2(panel_width, BODY_TOP + lines * LINE + BOTTOM)
	size = custom_minimum_size
