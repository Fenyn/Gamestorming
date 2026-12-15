## One hotbar slot: the machine's icon, the key that selects it and, while held, an arrow for the
## way the machine will face.
extends PanelContainer

enum State { IDLE, CHOSEN, HAND }

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const STYLES: Array[StringName] = [&"SlotIdle", &"SlotChosen", &"SlotHand"]

## Arrow size and its inset from the slot's bottom-right corner.
@export var arrow_length: float = 9.0
@export var arrow_inset: float = 13.0

var def_id: StringName = &""
var state: State = State.IDLE
var faded: bool = false
## Screen direction of the arrow; zero draws none.
var facing: Vector2 = Vector2.ZERO

@onready var _icon: TextureRect = $Icon
@onready var _initials: Label = $Initials
@onready var _key: Label = $Key
@onready var _facing: Control = $Facing


func _ready() -> void:
	_facing.draw.connect(_draw_facing)


func show_machine(data: GameData, id: StringName, key: String) -> void:
	def_id = id
	var tex: Texture2D = UiKit.icon(data, id)
	_icon.texture = tex
	_initials.text = UiText.initials(UiText.name_of(data, id)) if tex == null and id != &"" else ""
	_key.text = key


func set_state(s: State) -> void:
	state = s
	theme_type_variation = STYLES[s]


func set_faded(on: bool) -> void:
	faded = on
	var c: Color = get_theme_color(&"dim_icon", &"Hud") if on else Color.WHITE
	_icon.modulate = c
	_initials.modulate = c


func set_facing(dir: Vector2) -> void:
	var d: Vector2 = dir.normalized() if dir.length_squared() > 1e-6 else Vector2.ZERO
	if d.is_equal_approx(facing):
		return
	facing = d
	_facing.queue_redraw()


func _draw_facing() -> void:
	if facing == Vector2.ZERO:
		return
	var c: Vector2 = _facing.size - Vector2(arrow_inset, arrow_inset)
	var tip: Vector2 = c + facing * arrow_length
	var back: Vector2 = c - facing * arrow_length * 0.6
	var side: Vector2 = facing.orthogonal() * arrow_length * 0.75
	var outline: Color = get_theme_color(&"marker_outline", &"Hud")
	var fill: Color = get_theme_color(&"accent", &"Hud")
	var grow: float = 2.0
	var out_tip: Vector2 = tip + facing * grow * 1.6
	var out_back: Vector2 = back - facing * grow
	var out_side: Vector2 = side + side.normalized() * grow * 1.4
	_facing.draw_colored_polygon(PackedVector2Array([out_tip, out_back + out_side, out_back - out_side]), outline)
	_facing.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), fill)
