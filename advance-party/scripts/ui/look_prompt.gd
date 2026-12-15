## Beside the crosshair, on a dark plate: the name of what the crosshair is on and the keys that act
## on it. For a built machine that draws power and got none in the last power solve, No power
## under its name, checked each tick. For a blueprint, each part as delivered over needed, and why
## it waits when it is blocked. For the lander, the fluid it has left for refills.
extends PanelContainer

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const ItemTile = preload("res://scripts/ui/item_tile.gd")
const LanderStock = preload("res://scripts/ui/lander_stock.gd")
const KEY: PackedScene = preload("res://scenes/ui/parts/key_prompt.tscn")
const PART: PackedScene = preload("res://scenes/ui/parts/part_row.tscn")

var kind: String = "none"
var target_id: int = 0
## Grades the lander's rows; the HUD sets it. With none, no row turns to the warning colour.
var stock: LanderStock = null

var _info: Dictionary = {}
var _lander: bool = false
## The sim and tick the power line was last read at.
var _power_sim: Sim = null
var _power_tick: int = -1

@onready var _name: Label = $Box/Name
@onready var _power: Label = $Box/Power
@onready var _keys: HBoxContainer = $Box/Keys
@onready var _parts: VBoxContainer = $Box/Parts
@onready var _blocked: Label = $Box/Blocked


func _ready() -> void:
	_power.text = UiText.NO_POWER


func show_target(info: Dictionary, sim: Sim) -> void:
	_info = info
	kind = str(info.get("kind", "none"))
	target_id = int(info.get("id", 0))
	_rebuild(sim)


func refresh(sim: Sim) -> void:
	if sim != null and kind == "machine":
		_show_power(sim)
	if visible and not size.is_equal_approx(get_combined_minimum_size()):
		reset_size()
	if sim == null:
		return
	if _lander:
		if visible:
			_show_stock(sim)
		return
	if kind != "blueprint":
		return
	var view: Dictionary = sim.blueprint_view(target_id)
	if view.is_empty():
		var e: Dictionary = sim.entity(target_id)
		var info: Dictionary = {"kind": "machine", "id": target_id, "def": e.get("def", &"")} if not e.is_empty() else {"kind": "none"}
		show_target(info, sim)
		return
	_show_parts(sim, view)


## Each row under the keys as [name, value]: a blueprint's parts as "delivered/needed", the
## lander's fluids as amounts.
func part_texts() -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for row: Node in _parts.get_children():
		out.append(PackedStringArray([(row.get_node("Name") as Label).text, (row.get_node("Count") as Label).text]))
	return out


## Names of the rows whose value shows in the warning colour.
func warned_parts() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for row: Node in _parts.get_children():
		if UiKit.is_warned(row.get_node("Count") as Label):
			out.append((row.get_node("Name") as Label).text)
	return out


func key_texts() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for k: Node in _keys.get_children():
		out.append("%s %s" % [(k.get_node("Cap/Key") as Label).text, (k.get_node("Action") as Label).text])
	return out


## The blocked reason shown under a blueprint's parts, or "".
func blocked_text() -> String:
	return _blocked.text if _blocked.visible else ""


## [the line under the name, in the warning colour] while No power shows; [] otherwise.
func power_line() -> Array:
	if not _power.visible:
		return []
	return [_power.text, _power.theme_type_variation == &"WarnLabel"]


func _rebuild(sim: Sim) -> void:
	for c: Node in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	for c: Node in _parts.get_children():
		_parts.remove_child(c)
		c.queue_free()
	_blocked.visible = false
	_power.visible = false
	_power_sim = null
	_lander = false
	var data: GameData = sim.data if sim != null else null
	var def_id: StringName = StringName(str(_info.get("def", "")))
	match kind:
		"machine":
			var def: GameData.MachineDef = data.machine(def_id) if data != null else null
			_name.text = def.name if def != null else ""
			if UiKit.panel_kind(sim, target_id) != &"":
				_add_key(&"interact", UiText.OPEN)
			if def != null and not def.fixed:
				_add_key(&"secondary", UiText.REMOVE)
			_lander = def != null and def.kind == &"lander" and target_id == sim.lander_id()
			if _lander:
				_show_stock(sim)
			if sim != null:
				_show_power(sim)
		"blueprint":
			_name.text = UiText.name_of(data, def_id)
			_add_key(&"interact", UiText.ADD_PARTS)
			_add_key(&"secondary", UiText.REMOVE)
			if sim != null:
				_show_parts(sim, sim.blueprint_view(target_id))
		"deposit":
			_name.text = UiText.name_of(data, StringName(str(_info.get("item", ""))))
			_add_key(&"primary", UiText.MINE)
		"pack":
			_name.text = UiText.PACK
			_add_key(&"interact", UiText.PICK_UP)
		_:
			kind = "none"
	_keys.visible = _keys.get_child_count() > 0
	visible = kind != "none" and _name.text != ""


func _show_power(sim: Sim) -> void:
	if sim == _power_sim and sim.tick == _power_tick:
		return
	_power_sim = sim
	_power_tick = sim.tick
	var off: bool = UiKit.unpowered(sim, target_id)
	if _power.visible != off:
		_power.visible = off


func _add_key(action: StringName, label: String) -> void:
	var k: Control = KEY.instantiate() as Control
	_keys.add_child(k)
	(k.get_node("Cap/Key") as Label).text = UiText.key_label(action)
	(k.get_node("Action") as Label).text = label


func _show_stock(sim: Sim) -> void:
	var now: Dictionary = LanderStock.amounts(sim)
	_size_rows(now.size())
	var i: int = 0
	for f: Variant in now:
		var id: StringName = StringName(f)
		var amount: float = float(now[f])
		var level: int = stock.level(id, amount) if stock != null else LanderStock.OK
		var row: Node = _parts.get_child(i)
		(row.get_node("Tile") as ItemTile).show_item(sim.data, id, 0, "", level == LanderStock.EMPTY)
		(row.get_node("Name") as Label).text = UiText.name_of(sim.data, id)
		var count: Label = row.get_node("Count") as Label
		var text: String = UiText.amount(amount)
		if count.text != text:
			count.text = text
		UiKit.warn(count, level != LanderStock.OK)
		i += 1


func _size_rows(n: int) -> void:
	while _parts.get_child_count() < n:
		_parts.add_child(PART.instantiate())
	while _parts.get_child_count() > n:
		var last: Node = _parts.get_child(_parts.get_child_count() - 1)
		_parts.remove_child(last)
		last.queue_free()


func _show_parts(sim: Sim, view: Dictionary) -> void:
	var needed: Dictionary = view.get("needed", {})
	var delivered: Dictionary = view.get("delivered", {})
	var keys: Array = needed.keys()
	_size_rows(keys.size())
	for i: int in keys.size():
		var item: StringName = StringName(keys[i])
		var need: int = int(needed[keys[i]])
		var have: int = int(delivered.get(keys[i], 0))
		var row: Node = _parts.get_child(i)
		(row.get_node("Tile") as ItemTile).show_item(sim.data, item, 0, "", have < need)
		(row.get_node("Name") as Label).text = UiText.name_of(sim.data, item)
		var text: String = UiText.DELIVERED % [have, need]
		var count: Label = row.get_node("Count") as Label
		if count.text != text:
			count.text = text
	var code: StringName = StringName(str(view.get("blocked", "")))
	var reason: String = UiText.error_label(code, sim.data, &"") if code != &"" else ""
	if _blocked.text != reason or _blocked.visible != (reason != ""):
		_blocked.text = reason
		_blocked.visible = reason != ""
