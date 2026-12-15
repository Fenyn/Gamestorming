## Every unlocked machine with icon, name and cost. A click picks it for the hotbar and the hand;
## right mouse pins or unpins it on the tracker. Machines research unlocks carry a New marker until
## the menu has been opened and closed once; machines the current goal asks for carry a Goal tag.
extends PanelContainer

signal chosen(def_id: StringName)

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const BuildEntry = preload("res://scripts/ui/build_entry.gd")
const Tracker = preload("res://scripts/ui/tracker.gd")
const ENTRY: PackedScene = preload("res://scenes/ui/parts/build_entry.tscn")

## Rows of entries in view before the list scrolls.
@export var max_rows: int = 5

## The HUD's tracker, which holds the pins and the goal tags; null leaves both off.
var tracker: Tracker = null

var _ids: Array[StringName] = []
var _counts: Dictionary = {}
## Machine id to true for machines unlocked since the menu was last closed.
var _new: Dictionary = {}
var _drawn_new: Dictionary = {}
var _drawn_marks: Array = []
var _hovered: StringName = &""

@onready var _title: Label = $Box/Head/Title
@onready var _pin_key: Label = $Box/Head/Pin/Cap/Key
@onready var _pin_action: Label = $Box/Head/Pin/Action
@onready var _scroll: ScrollContainer = $Box/Scroll
@onready var _grid: GridContainer = $Box/Scroll/Grid


func _ready() -> void:
	_title.text = UiText.BUILD
	_pin_action.text = UiText.PIN


func open_screen(sim: Sim) -> void:
	_ids.clear()
	_hovered = &""
	show()
	refresh(sim)


func close_screen() -> void:
	hide()
	_new.clear()


## Marks `ids` as just unlocked.
func mark_new(ids: Array) -> void:
	for id: Variant in ids:
		_new[StringName(id)] = true


## Forgets every marker, for a new or loaded game.
func clear_new() -> void:
	_new.clear()


func refresh(sim: Sim) -> bool:
	if sim == null:
		return false
	var ids: Array[StringName] = UiKit.placeable_machines(sim)
	var counts: Dictionary = UiKit.backpack_counts(sim)
	var marks: Array = _marks()
	_show_pin_key()
	if ids == _ids and counts == _counts and _new == _drawn_new and marks == _drawn_marks:
		return true
	_ids = ids
	_counts = counts
	_drawn_new = _new.duplicate()
	_drawn_marks = marks
	var goal: Dictionary = marks[0]
	var pinned: Dictionary = marks[1]
	while _grid.get_child_count() < ids.size():
		var node: Node = ENTRY.instantiate()
		_grid.add_child(node)
		var entry: BuildEntry = node as BuildEntry
		entry.chosen.connect(func(id: StringName) -> void: chosen.emit(id))
		entry.pin_requested.connect(_on_pin)
		entry.hovered.connect(_on_hovered)
	while _grid.get_child_count() > ids.size():
		var last: Node = _grid.get_child(_grid.get_child_count() - 1)
		_grid.remove_child(last)
		last.queue_free()
	for i: int in ids.size():
		(_grid.get_child(i) as BuildEntry).show_machine(sim.data, ids[i], counts, _new.has(ids[i]), goal.has(ids[i]), pinned.has(ids[i]))
	UiKit.fit_rows(_scroll, _grid, max_rows)
	return true


func scroll_box() -> ScrollContainer:
	return _scroll


## The machine ids listed, in order.
func listed() -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Node in _grid.get_children():
		out.append((c as BuildEntry).def_id)
	return out


func entry_for(def_id: StringName) -> Control:
	for c: Node in _grid.get_children():
		if (c as BuildEntry).def_id == def_id:
			return c as Control
	return null


## [key, action] of the pin chip.
func pin_chip() -> PackedStringArray:
	return PackedStringArray([_pin_key.text, _pin_action.text])


## [goal-tagged machine ids, pinned machine ids], as keys.
func _marks() -> Array:
	if tracker == null:
		return [{}, {}]
	var pinned: Dictionary = {}
	for p: Dictionary in tracker.pins():
		if p["kind"] == Tracker.MACHINE:
			pinned[p["id"]] = true
	return [tracker.goal_tags(Tracker.MACHINE).duplicate(), pinned]


func _show_pin_key() -> void:
	var key: String = UiText.key_label(&"secondary")
	if _pin_key.text != key:
		_pin_key.text = key
	var over_pin: bool = tracker != null and _hovered != &"" and tracker.is_pinned(Tracker.MACHINE, _hovered)
	var action: String = UiText.UNPIN if over_pin else UiText.PIN
	if _pin_action.text != action:
		_pin_action.text = action


func _on_pin(def_id: StringName) -> void:
	if tracker != null:
		tracker.toggle_pin(Tracker.MACHINE, def_id)


func _on_hovered(def_id: StringName, on: bool) -> void:
	if on:
		_hovered = def_id
	elif _hovered == def_id:
		_hovered = &""
