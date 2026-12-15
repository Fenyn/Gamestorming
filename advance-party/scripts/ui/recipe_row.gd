## One hand recipe: output, inputs and time. A click asks for one craft, a shift-click for
## `shift_count`, right mouse to pin or unpin it. An input the backpack holds too few of shows its
## count in the warning colour.
extends Button

signal chosen(recipe_id: StringName, count: int)
signal pin_requested(recipe_id: StringName)
## The mouse came onto the row (true) or left it (false).
signal hovered(recipe_id: StringName, on: bool)

const UiText = preload("res://scripts/ui/ui_text.gd")
const ItemTile = preload("res://scripts/ui/item_tile.gd")
const CostChip = preload("res://scripts/ui/cost_chip.gd")
const CHIP: PackedScene = preload("res://scenes/ui/parts/cost_chip.tscn")

var recipe_id: StringName = &""
var shift_count: int = 5

var _shift: bool = false

@onready var _tile: ItemTile = $Row/Tile
@onready var _name: Label = $Row/Text/Head/Name
@onready var _pin: Control = $Row/Text/Head/Pin
@onready var _goal: Control = $Row/Text/Goal
@onready var _inputs: HBoxContainer = $Row/Inputs
@onready var _time: Label = $Row/Time


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	pressed.connect(func() -> void: chosen.emit(recipe_id, shift_count if _shift else 1))
	mouse_entered.connect(func() -> void: hovered.emit(recipe_id, true))
	mouse_exited.connect(func() -> void: hovered.emit(recipe_id, false))
	($Row/Text/Goal/Text as Label).text = UiText.GOAL


## `is_goal` shows the Goal tag, `pinned` the pin mark.
func show_recipe(data: GameData, id: StringName, counts: Dictionary, is_goal: bool = false, pinned: bool = false) -> void:
	recipe_id = id
	var r: GameData.RecipeDef = data.recipe(id)
	var out_id: StringName = &""
	var out_n: int = 0
	for key: Variant in r.outputs:
		out_id = StringName(key)
		out_n = int(r.outputs[key])
		break
	_tile.show_item(data, out_id, out_n if out_n > 1 else 0)
	_tile.tooltip_text = ""
	_name.text = r.name
	_time.text = UiText.seconds(r.ticks)
	tooltip_text = UiText.shift_hover(shift_count)
	_goal.visible = is_goal
	_pin.visible = pinned
	var keys: Array = r.inputs.keys()
	while _inputs.get_child_count() < keys.size():
		_inputs.add_child(CHIP.instantiate())
	while _inputs.get_child_count() > keys.size():
		var last: Node = _inputs.get_child(_inputs.get_child_count() - 1)
		_inputs.remove_child(last)
		last.queue_free()
	for i: int in keys.size():
		var item: StringName = StringName(keys[i])
		(_inputs.get_child(i) as CostChip).show_cost(data, item, int(r.inputs[keys[i]]), int(counts.get(item, 0)))


func chips() -> Array[CostChip]:
	var out: Array[CostChip] = []
	for c: Node in _inputs.get_children():
		out.append(c as CostChip)
	return out


func is_goal() -> bool:
	return _goal.visible


func is_pinned() -> bool:
	return _pin.visible


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_shift = mb.shift_pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			pin_requested.emit(recipe_id)
			accept_event()
