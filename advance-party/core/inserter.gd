class_name Inserter
extends RefCounted
## Every built inserter: it takes from the cell behind it and puts into the cell in front, one item
## at a time. Rules: design section 7 and the timing in docs/contracts.md 5.4.
## Owner: wave 1, engineer A (machines and logistics).
##
## Model, per tick in ascending id, with s = Sim.satisfaction(id); nothing happens when s is 0:
## 1. Empty hand: take the first item in sim.cell_items(behind) for which sim.cell_accepts(front,
##    item) is true, with sim.cell_take(behind, item).
## 2. Holding an item (also on the tick it was taken): progress += s. When progress reaches
##    def.swing_ticks, sim.cell_insert(front, item); on success the hand empties and progress is 0,
##    otherwise it keeps the item and tries again each tick.
## At full power an item taken on tick t lands on tick t + swing_ticks - 1, and the next is taken
## on tick t + swing_ticks.
##
## Progress stops at swing_ticks while a drop is refused, so view() shows a full swing.
##
## Invariant: an inserter holds at most one item, and every item it takes is either held or put.

## Set true when this file meets its contract. tests/integration/test_inserter.gd then runs.
const READY: bool = true

## Progress adds a float each tick; at a power such as 1/3 the sum can fall just short of a whole tick.
const _EPSILON: float = 1e-9


class Arm:
	extends RefCounted
	var back: Vector2i = Vector2i.ZERO
	var front: Vector2i = Vector2i.ZERO
	var swing: int = 1
	var held: StringName = &""
	var progress: float = 0.0


var _arms: Dictionary = {}
var _ids: Array[int] = []


## Registers `id` when its def kind is inserter. Facing is sim.entity(id).rotation: the front cell is
## cell + Grid.dir_vec(rotation), the cell behind is cell - Grid.dir_vec(rotation).
func on_built(sim: Sim, id: int) -> void:
	var e: Dictionary = sim.entity(id)
	if e.is_empty():
		return
	var def: GameData.MachineDef = sim.data.machine(e["def"])
	if def == null or def.kind != &"inserter" or _arms.has(id):
		return
	var a: Arm = Arm.new()
	a.swing = def.swing_ticks
	_face(a, e)
	_arms[id] = a
	_ids.insert(_ids.bsearch(id), id)


## Forgets `id`. The Sim has already moved contents(id) into the backpack.
func on_removed(sim: Sim, id: int) -> void:
	if not _arms.has(id):
		return
	_arms.erase(id)
	_ids.remove_at(_ids.bsearch(id))


## Front and back follow the new rotation; a held item stays held.
func on_rotated(sim: Sim, id: int) -> void:
	var a: Arm = _arms.get(id)
	if a != null:
		_face(a, sim.entity(id))


func has(id: int) -> bool:
	return _arms.has(id)


## The held item, item id to count (0 or 1 entries).
func contents(id: int) -> Dictionary:
	var a: Arm = _arms.get(id)
	if a == null or a.held == &"":
		return {}
	return {a.held: 1}


func tick(sim: Sim) -> void:
	for id: int in _ids:
		var s: float = sim.satisfaction(id)
		if s <= 0.0:
			continue
		var a: Arm = _arms[id]
		if a.held == &"":
			a.held = _pick(sim, a)
			if a.held == &"":
				continue
		var full: float = float(a.swing)
		a.progress = minf(a.progress + s, full)
		if a.progress + _EPSILON >= full and sim.cell_insert(a.front, a.held):
			a.held = &""
			a.progress = 0.0


## True while `id` holds an item, read by PowerNet before any module steps (contracts 5.6). An
## inserter that picks an item up during the tick has drawn standby for that tick. Allocates nothing.
func wants_power(id: int) -> bool:
	var a: Arm = _arms.get(id)
	return a != null and a.held != &""


## `{held: StringName, progress: float}` with progress 0..1 of the swing; empty for an unknown id.
func view(id: int) -> Dictionary:
	var a: Arm = _arms.get(id)
	if a == null:
		return {}
	return {"held": a.held, "progress": a.progress / float(a.swing)}


## JSON-safe state. load_state(sim, save_state()) after the same on_built calls restores it exactly.
func save_state() -> Dictionary:
	var list: Array = []
	for id: int in _ids:
		var a: Arm = _arms[id]
		if a.held != &"":
			list.append({"id": id, "held": String(a.held), "progress": a.progress})
	return {"held": list}


func load_state(sim: Sim, d: Dictionary) -> void:
	for id: int in _ids:
		var a: Arm = _arms[id]
		a.held = &""
		a.progress = 0.0
	var list: Array = d.get("held", [])
	for v: Variant in list:
		var hd: Dictionary = v
		var a: Arm = _arms.get(int(hd["id"]))
		if a == null:
			continue
		a.held = StringName(str(hd["held"]))
		a.progress = float(hd["progress"])


## The first item behind that the front takes now, lifted; &"" when there is none.
func _pick(sim: Sim, a: Arm) -> StringName:
	var tried: Array[StringName] = []
	for item: StringName in sim.cell_items(a.back):
		if tried.has(item):
			continue
		tried.append(item)
		if sim.cell_accepts(a.front, item) and sim.cell_take(a.back, item):
			return item
	return &""


static func _face(a: Arm, e: Dictionary) -> void:
	var origin: Vector2i = e["origin"]
	var step: Vector2i = Grid.dir_vec(int(e["rotation"]))
	a.front = origin + step
	a.back = origin - step
