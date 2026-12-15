extends Control
## The turn label between two fade dividers. Place the control with its top edge at the label's
## top and its horizontal centre at the page centre; it is 260 px wide. A divider is at most 70 px,
## ends 10 px from the text and is cut short where it would pass SIDE_LIMIT px in from either edge
## of the control, which keeps it clear of the seat panels that flank the centre column.

const FONT: Font = preload("res://assets/fonts/alagard.ttf")
const WIDTH: int = 260
const CENTRE: int = 130
const DIVIDER_WIDTH: int = 70
const GAP: int = 10
const SIDE_LIMIT: int = 26

@onready var _label: Label = $Label
@onready var _left: TextureRect = $Left
@onready var _right: TextureRect = $Right
@onready var _left_full: Texture2D = $Left.texture
@onready var _right_full: Texture2D = $Right.texture


func _ready() -> void:
	_layout()


func set_turn(turn: int) -> void:
	set_text("Turn %d" % turn)


func set_text(s: String) -> void:
	_label.text = s
	_layout()


func _layout() -> void:
	if _label == null:
		return
	var width: int = int(FONT.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	var left: int = CENTRE - (width >> 1)
	_label.position = Vector2(left, 0)
	var room: int = maxi(mini(DIVIDER_WIDTH, left - GAP - SIDE_LIMIT), 0)
	var room_right: int = maxi(mini(DIVIDER_WIDTH, WIDTH - SIDE_LIMIT - (left + width + GAP)), 0)
	_fit(_left, _left_full, room, left - GAP - room, true)
	_fit(_right, _right_full, room_right, left + width + GAP, false)


## Shows the `room` px of the divider nearest the text, from `x`. The left divider fades out
## toward the panel, so its right end stays; the right one keeps its left end.
func _fit(node: TextureRect, full: Texture2D, room: int, x: int, keep_right: bool) -> void:
	node.visible = room > 0
	var w: int = int(full.get_width())
	var h: int = int(full.get_height())
	if room >= w:
		node.texture = full
	else:
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = full
		atlas.region = Rect2(w - room if keep_right else 0, 0, room, h)
		node.texture = atlas
	node.position = Vector2(x, 5)
	node.size = Vector2(room, 10)
