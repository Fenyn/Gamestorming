## One tech in the research tree: name, state, each pack as paid over cost, and the icons of what
## it unlocks. Done, locked and not-in-build techs cannot be clicked.
extends Button

signal picked(tech_id: StringName, state: StringName)

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const CostChip = preload("res://scripts/ui/cost_chip.gd")
const CHIP: PackedScene = preload("res://scenes/ui/parts/cost_chip.tscn")
const STYLE: Dictionary = {&"done": &"TechDone", &"current": &"TechCurrent", &"open": &"TechOpen",
	&"locked": &"TechLocked", &"not_in_build": &"TechLocked"}
const CLICKABLE: Array[StringName] = [&"current", &"open"]
const UNLOCK_ICON: Vector2 = Vector2(34, 34)

var tech_id: StringName = &""
var state: StringName = &""

@onready var _name: Label = $Box/Head/Name
@onready var _goal: Control = $Box/Head/Goal
@onready var _state: Label = $Box/State
@onready var _costs: HBoxContainer = $Box/Costs
@onready var _unlocks: HBoxContainer = $Box/Unlocks
@onready var _bar: ProgressBar = $Box/Bar


func _ready() -> void:
	pressed.connect(func() -> void: picked.emit(tech_id, state))
	($Box/Head/Goal/Text as Label).text = UiText.GOAL


## `row` is one Sim.research_view tech row. `status` replaces the state text of the current tech
## when its labs cannot run. `done` holds the ids of finished techs, so a locked tech names only
## the needs still open. `is_goal` shows the Goal tag.
func show_tech(data: GameData, row: Dictionary, status: String, done: Dictionary = {}, is_goal: bool = false) -> void:
	tech_id = StringName(str(row["id"]))
	state = StringName(str(row["state"]))
	var def: GameData.TechDef = data.tech(tech_id)
	theme_type_variation = STYLE.get(state, &"TechLocked")
	disabled = not CLICKABLE.has(state)
	_name.text = str(row["name"])
	_goal.visible = is_goal
	_name.theme_type_variation = &"DimLabel" if state == &"locked" or state == &"not_in_build" else &""
	_state.text = _state_text(data, def, status, done)
	if status != "":
		_state.theme_type_variation = &"WarnLabel"
	else:
		_state.theme_type_variation = &"KeyLabel" if state == &"open" else &"DimLabel"
	var cost: Dictionary = row["cost"]
	var paid: Dictionary = row["paid"]
	var keys: Array = cost.keys()
	while _costs.get_child_count() < keys.size():
		_costs.add_child(CHIP.instantiate())
	while _costs.get_child_count() > keys.size():
		var last: Node = _costs.get_child(_costs.get_child_count() - 1)
		_costs.remove_child(last)
		last.queue_free()
	var paid_sum: int = 0
	var cost_sum: int = 0
	for i: int in keys.size():
		var pack: StringName = StringName(keys[i])
		var c: int = int(cost[keys[i]])
		var p: int = c if state == &"done" else int(paid.get(pack, 0))
		paid_sum += p
		cost_sum += c
		(_costs.get_child(i) as CostChip).show_cost(data, pack, c, c, UiText.DELIVERED % [p, c])
	_bar.visible = state == &"current"
	_bar.value = float(paid_sum) / float(cost_sum) if cost_sum > 0 else 0.0
	if _unlocks.get_child_count() == 0:
		_fill_unlocks(data, def)


## Each pack chip's text, "paid/cost", in cost order.
func paid_texts() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for c: Node in _costs.get_children():
		out.append((c as CostChip).count_text())
	return out


func state_text() -> String:
	return _state.text


func is_goal() -> bool:
	return _goal.visible


func unlock_count() -> int:
	return _unlocks.get_child_count()


func _state_text(data: GameData, def: GameData.TechDef, status: String, done: Dictionary) -> String:
	if status != "":
		return status
	if state == &"locked" and def != null:
		var open: PackedStringArray = PackedStringArray()
		for n: StringName in def.needs:
			if not done.has(n):
				var need: GameData.TechDef = data.tech(n)
				open.append(need.name if need != null else String(n))
		if not open.is_empty():
			return UiText.TECH_NEEDS % UiText.LIST_SEP.join(open)
	return str(UiText.TECH_STATE.get(state, ""))


func _fill_unlocks(data: GameData, def: GameData.TechDef) -> void:
	if def == null:
		return
	for m: StringName in def.machines:
		_add_unlock(UiKit.icon(data, m), UiText.name_of(data, m))
	for r: StringName in def.recipes:
		var rd: GameData.RecipeDef = data.recipe(r)
		_add_unlock(UiKit.recipe_icon(data, r), rd.name if rd != null else String(r))


## The unlock's icon, or its initials while it has none.
func _add_unlock(tex: Texture2D, hover: String) -> void:
	var icon: Control = null
	if tex != null:
		var rect: TextureRect = TextureRect.new()
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon = rect
	else:
		var label: Label = Label.new()
		label.text = UiText.initials(hover)
		label.theme_type_variation = &"DimLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon = label
	icon.custom_minimum_size = UNLOCK_ICON
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	icon.tooltip_text = hover
	_unlocks.add_child(icon)
