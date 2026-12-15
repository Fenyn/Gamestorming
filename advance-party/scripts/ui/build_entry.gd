## One machine in the build menu: icon, name and cost. The hover says what it does. Right mouse
## asks to pin or unpin it.
extends Button

signal chosen(def_id: StringName)
signal pin_requested(def_id: StringName)
## The mouse came onto the entry (true) or left it (false).
signal hovered(def_id: StringName, on: bool)

const UiText = preload("res://scripts/ui/ui_text.gd")
const ItemTile = preload("res://scripts/ui/item_tile.gd")
const CostChip = preload("res://scripts/ui/cost_chip.gd")
const CHIP: PackedScene = preload("res://scenes/ui/parts/cost_chip.tscn")

var def_id: StringName = &""

@onready var _tile: ItemTile = $Row/Tile
@onready var _name: Label = $Row/Text/Head/Name
@onready var _pin: Control = $Row/Text/Head/Pin
@onready var _costs: HBoxContainer = $Row/Text/Costs
@onready var _new: Control = $New
@onready var _goal: Control = $Goal


func _ready() -> void:
	pressed.connect(func() -> void: chosen.emit(def_id))
	mouse_entered.connect(func() -> void: hovered.emit(def_id, true))
	mouse_exited.connect(func() -> void: hovered.emit(def_id, false))
	($New/Text as Label).text = UiText.NEW
	($Goal/Text as Label).text = UiText.GOAL


func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		pin_requested.emit(def_id)
		accept_event()


## `counts` is the backpack, item id to total; a part it holds too few of shows its count in the
## warning colour. While it holds the machine packed, one chip shows the packed count in place of
## the parts. `is_new` shows the marker for a machine research just unlocked, `is_goal` the Goal
## tag in its place, `pinned` the pin mark.
func show_machine(data: GameData, id: StringName, counts: Dictionary, is_new: bool = false, is_goal: bool = false, pinned: bool = false) -> void:
	def_id = id
	var def: GameData.MachineDef = data.machine(id)
	_tile.show_item(data, id, 0)
	_tile.tooltip_text = ""
	_name.text = def.name
	tooltip_text = UiText.machine_hover(data, id)
	_goal.visible = is_goal
	_new.visible = is_new and not is_goal
	_pin.visible = pinned
	var packed: int = int(counts.get(id, 0))
	var keys: Array = [id] if packed > 0 else def.cost.keys()
	while _costs.get_child_count() < keys.size():
		_costs.add_child(CHIP.instantiate())
	while _costs.get_child_count() > keys.size():
		var last: Node = _costs.get_child(_costs.get_child_count() - 1)
		_costs.remove_child(last)
		last.queue_free()
	if packed > 0:
		(_costs.get_child(0) as CostChip).show_cost(data, id, packed, packed, UiText.COUNT % packed)
		return
	for i: int in keys.size():
		var item: StringName = StringName(keys[i])
		(_costs.get_child(i) as CostChip).show_cost(data, item, int(def.cost[keys[i]]), int(counts.get(item, 0)))


func is_marked_new() -> bool:
	return _new.visible


func is_goal() -> bool:
	return _goal.visible


func is_pinned() -> bool:
	return _pin.visible


func chips() -> Array[CostChip]:
	var out: Array[CostChip] = []
	for c: Node in _costs.get_children():
		out.append(c as CostChip)
	return out
