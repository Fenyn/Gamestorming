## The backpack, the unlocked hand recipes and the craft queue. A recipe click queues one craft, a
## shift-click queues SHIFT_COUNT, right mouse pins or unpins it on the tracker; each queue row has
## a cancel button. Recipes that make what the current goal asks for carry a Goal tag.
extends PanelContainer

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const ItemTile = preload("res://scripts/ui/item_tile.gd")
const RecipeRow = preload("res://scripts/ui/recipe_row.gd")
const Tracker = preload("res://scripts/ui/tracker.gd")
const TILE: PackedScene = preload("res://scenes/ui/parts/item_tile.tscn")
const RECIPE: PackedScene = preload("res://scenes/ui/parts/recipe_row.tscn")
const QUEUE_ROW: PackedScene = preload("res://scenes/ui/parts/queue_row.tscn")
const SHIFT_COUNT: int = 5

## Recipe rows in view before the list scrolls.
@export var max_recipe_rows: int = 4

## The HUD's tracker, which holds the pins and the goal tags; null leaves both off.
var tracker: Tracker = null

var _recipe_ids: Array[StringName] = []
var _counts: Dictionary = {}
var _slots: Array[Dictionary] = []
var _drawn_marks: Array = []
var _hovered: StringName = &""

@onready var _backpack_title: Label = $Box/Left/Title
@onready var _backpack: GridContainer = $Box/Left/Grid
@onready var _eat: Button = $Box/Left/Actions/Eat
@onready var _craft_title: Label = $Box/Right/Head/Title
@onready var _pin_key: Label = $Box/Right/Head/Pin/Cap/Key
@onready var _pin_action: Label = $Box/Right/Head/Pin/Action
@onready var _scroll: ScrollContainer = $Box/Right/Scroll
@onready var _recipes: VBoxContainer = $Box/Right/Scroll/List
@onready var _queue_title: Label = $Box/Right/QueueTitle
@onready var _queue: VBoxContainer = $Box/Right/Queue


func _ready() -> void:
	_backpack_title.text = UiText.BACKPACK
	_craft_title.text = UiText.CRAFTING
	_queue_title.text = UiText.QUEUE
	_eat.text = UiText.EAT
	_eat.pressed.connect(func() -> void: UiKit.send(Cmd.eat()))
	_pin_action.text = UiText.PIN


func open_screen(sim: Sim) -> void:
	_recipe_ids.clear()
	_counts = {}
	_slots = []
	_hovered = &""
	show()
	refresh(sim)


func close_screen() -> void:
	hide()


func refresh(sim: Sim) -> bool:
	if sim == null:
		return false
	_fill_backpack(sim)
	var counts: Dictionary = UiKit.backpack_counts(sim)
	var ids: Array[StringName] = []
	for r: GameData.RecipeDef in sim.data.hand_recipes():
		if sim.is_recipe_unlocked(r.id):
			ids.append(r.id)
	var marks: Array = _marks()
	_show_pin_key()
	if ids != _recipe_ids or counts != _counts or marks != _drawn_marks:
		_recipe_ids = ids
		_counts = counts
		_drawn_marks = marks
		_fill_recipes(sim, ids, counts, marks)
	UiKit.fit_rows(_scroll, _recipes, max_recipe_rows)
	_fill_queue(sim)
	var food: Variant = sim.meters().get("food")
	_eat.visible = food is Dictionary and bool((food as Dictionary).get("on", false))
	return true


func backpack_tiles() -> Array[ItemTile]:
	var out: Array[ItemTile] = []
	for c: Node in _backpack.get_children():
		out.append(c as ItemTile)
	return out


func recipe_row(recipe_id: StringName) -> Control:
	for c: Node in _recipes.get_children():
		if (c as RecipeRow).recipe_id == recipe_id:
			return c as Control
	return null


func queue_rows() -> Array[Control]:
	var out: Array[Control] = []
	for c: Node in _queue.get_children():
		out.append(c as Control)
	return out


func _fill_backpack(sim: Sim) -> void:
	var slots: Array[Dictionary] = sim.backpack_slots()
	if slots == _slots:
		return
	_slots = slots
	while _backpack.get_child_count() < slots.size():
		_backpack.add_child(TILE.instantiate())
	while _backpack.get_child_count() > slots.size():
		var last: Node = _backpack.get_child(_backpack.get_child_count() - 1)
		_backpack.remove_child(last)
		last.queue_free()
	for i: int in slots.size():
		(_backpack.get_child(i) as ItemTile).show_item(sim.data, slots[i]["item"], int(slots[i]["count"]))


func _fill_recipes(sim: Sim, ids: Array[StringName], counts: Dictionary, marks: Array) -> void:
	while _recipes.get_child_count() < ids.size():
		var node: Node = RECIPE.instantiate()
		_recipes.add_child(node)
		var row: RecipeRow = node as RecipeRow
		row.shift_count = SHIFT_COUNT
		row.chosen.connect(func(id: StringName, n: int) -> void: UiKit.send(Cmd.craft(id, n)))
		row.pin_requested.connect(_on_pin)
		row.hovered.connect(_on_hovered)
	while _recipes.get_child_count() > ids.size():
		var last: Node = _recipes.get_child(_recipes.get_child_count() - 1)
		_recipes.remove_child(last)
		last.queue_free()
	var goal: Dictionary = marks[0]
	var pinned: Dictionary = marks[1]
	for i: int in ids.size():
		(_recipes.get_child(i) as RecipeRow).show_recipe(sim.data, ids[i], counts, goal.has(ids[i]), pinned.has(ids[i]))


func recipe_scroll() -> ScrollContainer:
	return _scroll


## [key, action] of the pin chip.
func pin_chip() -> PackedStringArray:
	return PackedStringArray([_pin_key.text, _pin_action.text])


## [goal-tagged recipe ids, pinned recipe ids], as keys.
func _marks() -> Array:
	if tracker == null:
		return [{}, {}]
	var pinned: Dictionary = {}
	for p: Dictionary in tracker.pins():
		if p["kind"] == Tracker.RECIPE:
			pinned[p["id"]] = true
	return [tracker.goal_tags(Tracker.RECIPE).duplicate(), pinned]


func _show_pin_key() -> void:
	var key: String = UiText.key_label(&"secondary")
	if _pin_key.text != key:
		_pin_key.text = key
	var over_pin: bool = tracker != null and _hovered != &"" and tracker.is_pinned(Tracker.RECIPE, _hovered)
	var action: String = UiText.UNPIN if over_pin else UiText.PIN
	if _pin_action.text != action:
		_pin_action.text = action


func _on_pin(recipe_id: StringName) -> void:
	if tracker != null:
		tracker.toggle_pin(Tracker.RECIPE, recipe_id)


func _on_hovered(recipe_id: StringName, on: bool) -> void:
	if on:
		_hovered = recipe_id
	elif _hovered == recipe_id:
		_hovered = &""


func _fill_queue(sim: Sim) -> void:
	var jobs: Array[Dictionary] = sim.craft_queue()
	while _queue.get_child_count() < jobs.size():
		var row: Node = QUEUE_ROW.instantiate()
		_queue.add_child(row)
		var cancel: Button = row.get_node("Cancel") as Button
		cancel.text = UiText.CANCEL
		cancel.pressed.connect(func() -> void: UiKit.send(Cmd.cancel_craft(row.get_index())))
	while _queue.get_child_count() > jobs.size():
		var last: Node = _queue.get_child(_queue.get_child_count() - 1)
		_queue.remove_child(last)
		last.queue_free()
	for i: int in jobs.size():
		var job: Dictionary = jobs[i]
		var row: Node = _queue.get_child(i)
		var r: GameData.RecipeDef = sim.data.recipe(job["recipe"])
		var out_id: StringName = &""
		for key: Variant in r.outputs:
			out_id = StringName(key)
			break
		var tile: ItemTile = row.get_node("Tile") as ItemTile
		tile.show_item(sim.data, out_id, 0)
		tile.tooltip_text = ""
		(row.get_node("Name") as Label).text = r.name
		(row.get_node("Count") as Label).text = UiText.COUNT % int(job["count"])
		(row.get_node("Bar") as ProgressBar).value = float(job["progress"])
