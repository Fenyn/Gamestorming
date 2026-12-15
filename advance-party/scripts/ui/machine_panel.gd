## One machine: recipe, input, progress, output or storage, fluids and power from Sim.machine_view,
## with the backpack beside it; or, for generators, batteries and poles, their output, charge and
## network; or, for pipes and tanks, their network's fluid. Clicking a machine stack takes it;
## clicking a backpack stack puts it. The panel is as large as what it shows.
extends PanelContainer

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const ItemTile = preload("res://scripts/ui/item_tile.gd")
const LanderStock = preload("res://scripts/ui/lander_stock.gd")
const TILE: PackedScene = preload("res://scenes/ui/parts/item_tile.tscn")
const PICK: PackedScene = preload("res://scenes/ui/parts/recipe_pick.tscn")
const STAT_ROW: PackedScene = preload("res://scenes/ui/parts/stat_row.tscn")
const CYCLE_KINDS: Array[StringName] = [&"drill", &"crafter", &"terraformer", &"lab", &"sampler"]
const STORE_KINDS: Array[StringName] = [&"lander", &"storage"]

var machine_id: int = 0
## Grades the lander's stock rows; the HUD sets it. With none, no row turns to the warning colour.
var stock: LanderStock = null

var _drawn: Array = []
## What the panel shows for machine_id: &"machine", &"power" or &"fluid".
var _kind: StringName = &""

@onready var _title: Label = $Box/Left/Title
@onready var _recipe_box: Control = $Box/Left/Recipe
@onready var _recipe_caption: Label = $Box/Left/Recipe/Caption
@onready var _picks: HFlowContainer = $Box/Left/Recipe/Picks
@onready var _recipe_value: Label = $Box/Left/Recipe/Value
@onready var _input_box: Control = $Box/Left/Input
@onready var _input_caption: Label = $Box/Left/Input/Caption
@onready var _inputs: GridContainer = $Box/Left/Input/Tiles
@onready var _progress: ProgressBar = $Box/Left/Progress
@onready var _output_box: Control = $Box/Left/Output
@onready var _output_caption: Label = $Box/Left/Output/Caption
@onready var _outputs: GridContainer = $Box/Left/Output/Tiles
@onready var _fluid_box: Control = $Box/Left/Fluids
@onready var _fluid_caption: Label = $Box/Left/Fluids/Caption
@onready var _fluids: GridContainer = $Box/Left/Fluids/Tiles
@onready var _stats: Control = $Box/Left/Stats
@onready var _out_row: Control = $Box/Left/Stats/Output
@onready var _out_value: Label = $Box/Left/Stats/Output/Value
@onready var _stock_rows: VBoxContainer = $Box/Left/Stats/Stock
@onready var _stored_row: Control = $Box/Left/Stats/Stored
@onready var _stored_value: Label = $Box/Left/Stats/Stored/Row/Value
@onready var _stored_bar: ProgressBar = $Box/Left/Stats/Stored/Bar
@onready var _supply_row: Control = $Box/Left/Stats/Supply
@onready var _supply_value: Label = $Box/Left/Stats/Supply/Value
@onready var _demand_row: Control = $Box/Left/Stats/Demand
@onready var _demand_value: Label = $Box/Left/Stats/Demand/Value
@onready var _no_network: Label = $Box/Left/Stats/NoNetwork
@onready var _fluid_row: Control = $Box/Left/Stats/Fluid
@onready var _fluid_icon: TextureRect = $Box/Left/Stats/Fluid/Icon
@onready var _fluid_value: Label = $Box/Left/Stats/Fluid/Value
@onready var _amount_row: Control = $Box/Left/Stats/Amount
@onready var _amount_value: Label = $Box/Left/Stats/Amount/Row/Value
@onready var _amount_bar: ProgressBar = $Box/Left/Stats/Amount/Bar
@onready var _power_row: Control = $Box/Left/Power
@onready var _power_caption: Label = $Box/Left/Power/Caption
@onready var _power_value: Label = $Box/Left/Power/Value
@onready var _refill: Button = $Box/Left/Actions/Refill
@onready var _right: Control = $Box/Right
@onready var _backpack_title: Label = $Box/Right/Title
@onready var _backpack: GridContainer = $Box/Right/Grid


func _ready() -> void:
	_recipe_caption.text = UiText.RECIPE
	_input_caption.text = UiText.INPUT
	_fluid_caption.text = UiText.FLUIDS
	_power_caption.text = UiText.POWER
	_power_row.tooltip_text = UiText.POWER_HOVER
	($Box/Left/Stats/Output/Caption as Label).text = UiText.OUTPUT_POWER
	($Box/Left/Stats/Stored/Row/Caption as Label).text = UiText.STORED
	($Box/Left/Stats/Supply/Caption as Label).text = UiText.SUPPLY
	($Box/Left/Stats/Demand/Caption as Label).text = UiText.DEMAND
	($Box/Left/Stats/Fluid/Caption as Label).text = UiText.FLUID
	($Box/Left/Stats/Amount/Row/Caption as Label).text = UiText.AMOUNT
	_supply_row.tooltip_text = UiText.POWER_HOVER
	_no_network.text = UiText.NO_NETWORK
	_refill.text = UiText.REFILL
	_backpack_title.text = UiText.BACKPACK
	_refill.pressed.connect(func() -> void: UiKit.send(Cmd.refill()))


func set_machine(id: int) -> void:
	machine_id = id
	invalidate()


func open_screen(sim: Sim) -> void:
	invalidate()
	show()
	refresh(sim)


func close_screen() -> void:
	hide()


## Forces a full redraw on the next refresh, for changes the machine view does not show, such as
## a newly researched recipe.
func invalidate() -> void:
	_drawn = []


## True when the panel shows its own power network rows, so the HUD's power readout can hide.
func shows_network() -> bool:
	return visible and _kind == &"power"


## Redraws from the sim. False when the machine no longer exists or has nothing to show, so the
## HUD closes the panel.
func refresh(sim: Sim) -> bool:
	if sim == null:
		return false
	_kind = UiKit.panel_kind(sim, machine_id)
	if _kind == &"":
		return false
	var data: GameData = sim.data
	var def: GameData.MachineDef = data.machine(sim.entity(machine_id)["def"])
	if _kind == &"power":
		_show_power(sim, def)
		return true
	if _kind == &"fluid":
		_show_fluid(sim, def)
		return true
	var view: Dictionary = sim.machine_view(machine_id)
	var slots: Array[Dictionary] = sim.backpack_slots()
	_progress.value = float(view.get("progress", 0.0))
	var pv: Dictionary = sim.power_view(machine_id)
	var state: Array = [machine_id, view.get("recipe"), view.get("inputs"), view.get("outputs"), view.get("fluids"),
		view.get("satisfaction"), sim.satisfaction(machine_id), slots, pv]
	if state == _drawn:
		return true
	_drawn = state
	_show_head(data, def)
	_right.visible = true
	_show_recipe(sim, def, view)
	_show_inputs(data, def, view)
	_progress.visible = CYCLE_KINDS.has(def.kind) and not (def.kind == &"terraformer" and data.is_fluid(def.input))
	var outs: Array = view.get("outputs", [])
	_output_box.visible = not outs.is_empty()
	_output_caption.text = UiText.STORAGE if STORE_KINDS.has(def.kind) else UiText.OUTPUT
	var out_entries: Array[Dictionary] = []
	for slot: Variant in outs:
		var sd: Dictionary = slot
		out_entries.append({"item": sd["item"], "count": int(sd["count"])})
	_fill(_outputs, out_entries, true, data)
	var fluids: Dictionary = view.get("fluids", {})
	var fluid_entries: Array[Dictionary] = []
	for key: Variant in fluids:
		fluid_entries.append({"item": StringName(key), "count": 0, "text": UiText.amount(float(fluids[key]))})
	_fluid_box.visible = not fluid_entries.is_empty() and def.kind != &"lander"
	_fill(_fluids, fluid_entries, false, data)
	_hide_stats()
	_show_output(pv)
	if def.kind == &"lander":
		_show_stock(data, fluids)
	_power_row.visible = def.power_kw > 0.0
	_power_value.text = UiText.percent(float(view.get("satisfaction", sim.satisfaction(machine_id))))
	_refill.visible = def.kind == &"lander"
	var pack: Array[Dictionary] = []
	for slot: Dictionary in slots:
		pack.append({"item": slot["item"], "count": int(slot["count"])})
	_fill(_backpack, pack, true, data)
	return true


func input_tiles() -> Array[ItemTile]:
	return _tiles(_inputs)


func output_tiles() -> Array[ItemTile]:
	return _tiles(_outputs)


func fluid_tiles() -> Array[ItemTile]:
	return _tiles(_fluids)


func backpack_tiles() -> Array[ItemTile]:
	return _tiles(_backpack)


func pick_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for c: Node in _picks.get_children():
		out.append(c as Button)
	return out


## Caption to value text of every stat row showing: Output, the lander's fluids, Stored, Supply,
## Demand, Fluid, Amount.
func stat_texts() -> Dictionary:
	var out: Dictionary = {}
	var rows: Array[Node] = [_out_row]
	if _stock_rows.visible:
		rows.append_array(_stock_rows.get_children())
	rows.append_array([_supply_row, _demand_row, _fluid_row])
	for row: Node in rows:
		if (row as Control).visible:
			out[(row.get_node("Caption") as Label).text] = (row.get_node("Value") as Label).text
	for box: Control in [_stored_row, _amount_row]:
		if box.visible:
			out[(box.get_node("Row/Caption") as Label).text] = (box.get_node("Row/Value") as Label).text
	if _no_network.visible:
		out[UiText.NO_NETWORK] = ""
	return out


## Captions of the lander's stock rows whose value shows in the warning colour.
func warned_stats() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not _stock_rows.visible:
		return out
	for row: Node in _stock_rows.get_children():
		if UiKit.is_warned(row.get_node("Value") as Label):
			out.append((row.get_node("Caption") as Label).text)
	return out


func _show_head(data: GameData, def: GameData.MachineDef) -> void:
	_title.text = def.name
	_title.tooltip_text = UiText.machine_hover(data, def.id)


## Generators, batteries and poles: output now, charge, and the network's supply and demand.
func _show_power(sim: Sim, def: GameData.MachineDef) -> void:
	var pv: Dictionary = sim.power_view(machine_id)
	var net: Dictionary = UiKit.power_network_of(sim, machine_id)
	var state: Array = [machine_id, pv, net]
	if state == _drawn:
		return
	_drawn = state
	_hide_machine_rows()
	_show_head(sim.data, def)
	_stats.visible = true
	_show_output(pv)
	_stored_row.visible = pv.has("stored")
	if _stored_row.visible:
		var stored: float = float(pv["stored"])
		var cap: float = float(pv.get("capacity", 0.0))
		_stored_value.text = UiText.OVER % [UiText.amount(stored), UiText.KJ % UiText.num(cap)]
		_stored_bar.value = stored / cap if cap > 0.0 else 0.0
	var on_net: bool = not net.is_empty()
	_supply_row.visible = on_net
	_demand_row.visible = on_net
	_no_network.visible = not on_net
	if on_net:
		_supply_value.text = UiText.kw(float(net["supply_kw"]))
		_demand_value.text = UiText.kw(float(net["demand_kw"]))


## The Output row from a power_view: a generator's output, or a battery's flow, which reads
## Charging while it takes power in.
func _show_output(pv: Dictionary) -> void:
	var kw: float = 0.0
	var caption: String = UiText.OUTPUT_POWER
	if pv.has("output"):
		kw = float(pv["output"])
	elif pv.has("flow"):
		kw = float(pv["flow"])
		if kw < 0.0:
			caption = UiText.CHARGING
			kw = -kw
	else:
		return
	_stats.visible = true
	_out_row.visible = true
	(_out_row.get_node("Caption") as Label).text = caption
	_out_value.text = UiText.kw(kw)


## Pipes and tanks: the fluid their network holds, and how full it is.
func _show_fluid(sim: Sim, def: GameData.MachineDef) -> void:
	var fv: Dictionary = sim.fluid_view(machine_id)
	var state: Array = [machine_id, fv]
	if state == _drawn:
		return
	_drawn = state
	_hide_machine_rows()
	_show_head(sim.data, def)
	_stats.visible = true
	var fluid: StringName = StringName(str(fv.get("fluid", "")))
	_fluid_row.visible = true
	_fluid_icon.texture = UiKit.icon(sim.data, fluid) if fluid != &"" else null
	_fluid_icon.visible = _fluid_icon.texture != null
	_fluid_value.text = UiText.name_of(sim.data, fluid) if fluid != &"" else UiText.EMPTY
	var cap: float = float(fv.get("capacity", 0.0))
	var amount: float = float(fv.get("amount", 0.0))
	_amount_row.visible = true
	_amount_value.text = UiText.OVER % [UiText.amount(amount), UiText.amount(cap)]
	_amount_bar.value = amount / cap if cap > 0.0 else 0.0


func _hide_machine_rows() -> void:
	for c: Control in [_recipe_box, _input_box, _progress, _output_box, _fluid_box, _power_row, _refill, _right]:
		c.visible = false
	_hide_stats()


func _hide_stats() -> void:
	_stats.visible = false
	for c: Control in [_out_row, _stock_rows, _stored_row, _supply_row, _demand_row, _no_network, _fluid_row, _amount_row]:
		c.visible = false


## One row per fluid the lander starts with, in rules order, the value in the warning colour once
## it is low.
func _show_stock(data: GameData, fluids: Dictionary) -> void:
	var ids: Array = data.rules.lander_stock.keys()
	while _stock_rows.get_child_count() < ids.size():
		_stock_rows.add_child(STAT_ROW.instantiate())
	while _stock_rows.get_child_count() > ids.size():
		var last: Node = _stock_rows.get_child(_stock_rows.get_child_count() - 1)
		_stock_rows.remove_child(last)
		last.queue_free()
	for i: int in ids.size():
		var id: StringName = StringName(ids[i])
		var amount: float = float(fluids.get(id, 0.0))
		var row: Node = _stock_rows.get_child(i)
		(row.get_node("Caption") as Label).text = UiText.name_of(data, id)
		var value: Label = row.get_node("Value") as Label
		value.text = UiText.amount(amount)
		UiKit.warn(value, stock != null and stock.level(id, amount) != LanderStock.OK)
	_stats.visible = true
	_stock_rows.visible = true


func _show_recipe(sim: Sim, def: GameData.MachineDef, view: Dictionary) -> void:
	_recipe_box.visible = def.kind == &"crafter"
	if def.kind != &"crafter":
		return
	var current: StringName = StringName(str(view.get("recipe", "")))
	var pick: bool = def.recipe_mode == &"pick"
	_picks.visible = pick
	_recipe_value.visible = not pick
	if not pick:
		var r: GameData.RecipeDef = sim.data.recipe(current)
		_recipe_value.text = r.name if r != null else UiText.NO_RECIPE
		return
	var ids: Array[StringName] = []
	for r: GameData.RecipeDef in sim.data.recipes_in(def.crafts):
		if sim.is_recipe_unlocked(r.id):
			ids.append(r.id)
	while _picks.get_child_count() < ids.size():
		var node: Node = PICK.instantiate()
		_picks.add_child(node)
		(node as Button).pressed.connect(_on_pick.bind(node))
	while _picks.get_child_count() > ids.size():
		var last: Node = _picks.get_child(_picks.get_child_count() - 1)
		_picks.remove_child(last)
		last.queue_free()
	for i: int in ids.size():
		var b: Button = _picks.get_child(i) as Button
		var r: GameData.RecipeDef = sim.data.recipe(ids[i])
		b.set_meta(&"recipe", ids[i])
		b.text = r.name
		b.icon = UiKit.recipe_icon(sim.data, ids[i])
		b.set_pressed_no_signal(ids[i] == current)


## Recipe inputs, a terraformer's item or a lab's packs, each with the count held; then anything
## else held.
func _show_inputs(data: GameData, def: GameData.MachineDef, view: Dictionary) -> void:
	var expected: Array[StringName] = []
	match def.kind:
		&"crafter":
			var r: GameData.RecipeDef = data.recipe(StringName(str(view.get("recipe", ""))))
			if r != null:
				for key: Variant in r.inputs:
					if not data.is_fluid(StringName(key)):
						expected.append(StringName(key))
		&"terraformer":
			if not data.is_fluid(def.input):
				expected.append(def.input)
		&"lab":
			expected.assign(def.accepts)
	var held: Dictionary = {}
	var order: Array[StringName] = []
	for slot: Variant in view.get("inputs", []):
		var sd: Dictionary = slot
		var item: StringName = StringName(str(sd["item"]))
		if item == &"":
			continue
		if not held.has(item):
			order.append(item)
		held[item] = int(held.get(item, 0)) + int(sd["count"])
	var entries: Array[Dictionary] = []
	for item: StringName in expected:
		var n: int = int(held.get(item, 0))
		entries.append({"item": item, "count": n, "text": str(n), "faded": n == 0})
	for item: StringName in order:
		if not expected.has(item):
			entries.append({"item": item, "count": int(held[item])})
	_input_box.visible = not entries.is_empty()
	_fill(_inputs, entries, true, data)


## Makes `box` hold one tile per entry {item, count, text?, faded?}, reusing tiles it has.
## Tiles in a clickable box take (machine side) or put (backpack) their stack.
func _fill(box: Container, entries: Array[Dictionary], clickable: bool, data: GameData) -> void:
	while box.get_child_count() < entries.size():
		var node: Node = TILE.instantiate()
		box.add_child(node)
		var t: ItemTile = node as ItemTile
		if clickable:
			t.chosen.connect(_on_tile.bind(box))
		else:
			t.mouse_filter = Control.MOUSE_FILTER_PASS
	while box.get_child_count() > entries.size():
		var last: Node = box.get_child(box.get_child_count() - 1)
		box.remove_child(last)
		last.queue_free()
	for i: int in entries.size():
		var en: Dictionary = entries[i]
		(box.get_child(i) as ItemTile).show_item(data, StringName(str(en["item"])), int(en["count"]),
			str(en.get("text", "")), bool(en.get("faded", false)))


func _tiles(box: Container) -> Array[ItemTile]:
	var out: Array[ItemTile] = []
	for c: Node in box.get_children():
		out.append(c as ItemTile)
	return out


func _on_tile(item: StringName, count: int, box: Container) -> void:
	if count <= 0:
		return
	if box == _backpack:
		UiKit.send(Cmd.put(machine_id, item, count))
	else:
		UiKit.send(Cmd.take(machine_id, item, count))


func _on_pick(b: Button) -> void:
	var id: StringName = b.get_meta(&"recipe", &"")
	UiKit.send(Cmd.set_recipe(machine_id, id))
	invalidate()
