class_name BeltNet
extends RefCounted
## Every built belt and splitter cell and the items on them. Rules: design section 7 (2 items a
## cell, 2 cells a second, splitters share in turn) and the timing in docs/contracts.md 5.3.
## Owner: wave 1, engineer A (machines and logistics).
##
## Model: a cell has `def.slots` slots, 0 at the back and the last at the front. An item that
## enters a slot on tick t may leave it on tick t + def.slot_ticks at the earliest. Each tick, items
## move forward one slot when the slot ahead is free, the front item of a cell leaving for what the
## cell faces. Cells are handled from the downstream end of each line backwards, so a full line
## moves as one.
##
## Order: a cell is handled after every belt or splitter it feeds. When one cell has several feeders
## ready to go, the one behind it goes first, then its left, then its right, so a straight feed wins
## the back slot over a side feed. A closed loop is cut at one of its cells, found by walking
## downstream from the lowest id not yet placed. The order depends only on the layout, so a loaded
## game handles cells in the same order as the original.
##
## Invariants: no slot holds two items; items are only created by insert_at and only leave by
## take_at, by a machine input port, or by removal; count_items() changes by nothing else.

## Set true when this file meets its contract. tests/integration/test_belt_net.gd then runs.
const READY: bool = true

const _OPEN: int = -1
const _SHUT: int = -2
## Splitter outputs as quarter turns from its facing: left, front, right.
const _SPLIT_TURNS: Array[int] = [3, 0, 1]
## Neighbours that may feed a cell, as quarter turns from its facing, best first: behind, left, right.
const _FEED_TURNS: Array[int] = [2, 3, 1]
## Most outputs a cell has, and most feeders: a splitter's three.
const _WAYS: int = 3


class BeltCell:
	extends RefCounted
	var cell: Vector2i = Vector2i.ZERO
	var dir: int = 0
	var splitter: bool = false
	var slot_ticks: int = 1
	## Slot 0 is the back; &"" is an empty slot.
	var items: Array[StringName] = []
	## The first tick each slot's item may move.
	var due: Array[int] = []
	var n: int = 0
	## The splitter output that gets the next item: 0 left, 1 front, 2 right.
	var turn: int = 0
	## Per output (one for a belt, three for a splitter): the direction items leave by, the cell
	## there, and after a rebuild an index into _order, _OPEN (no belt there) or _SHUT (a belt there
	## faces straight back).
	var out_dirs: Array[int] = []
	var out_cells: Array[Vector2i] = []
	var out_at: Array[int] = []


var _cells: Dictionary = {}
var _by_cell: Dictionary = {}
var _ids: Array[int] = []
var _order: Array[BeltCell] = []
var _dirty: bool = false
## Item id to its index in sim.data.item_ids, filled on the first items_packed call.
var _index_of: Dictionary = {}


## Registers `id` when its def kind is belt or splitter. Reads cell and facing (rotation) from
## sim.entity(id). Emits no event. Also called for every built entity when a save loads.
func on_built(sim: Sim, id: int) -> void:
	var e: Dictionary = sim.entity(id)
	if e.is_empty():
		return
	var def: GameData.MachineDef = sim.data.machine(e["def"])
	if def == null or (def.kind != &"belt" and def.kind != &"splitter") or _cells.has(id):
		return
	var c: BeltCell = BeltCell.new()
	c.cell = e["origin"]
	c.splitter = def.kind == &"splitter"
	c.slot_ticks = def.slot_ticks
	for _i: int in range(def.slots):
		c.items.append(&"")
		c.due.append(0)
	_face(c, int(e["rotation"]))
	_cells[id] = c
	_by_cell[c.cell] = c
	_ids.insert(_ids.bsearch(id), id)
	_dirty = true


## Forgets `id`. The Sim has already moved contents(id) into the backpack.
func on_removed(sim: Sim, id: int) -> void:
	var c: BeltCell = _cells.get(id)
	if c == null:
		return
	_cells.erase(id)
	_by_cell.erase(c.cell)
	_ids.remove_at(_ids.bsearch(id))
	_dirty = true


## The cell faces its new rotation; its items stay in their slots.
func on_rotated(sim: Sim, id: int) -> void:
	var c: BeltCell = _cells.get(id)
	if c == null:
		return
	_face(c, int(sim.entity(id)["rotation"]))
	_dirty = true


func has(id: int) -> bool:
	return _cells.has(id)


## Items on belt `id`, item id to count.
func contents(id: int) -> Dictionary:
	var out: Dictionary = {}
	var c: BeltCell = _cells.get(id)
	if c == null:
		return out
	for i: int in range(c.items.size() - 1, -1, -1):
		var item: StringName = c.items[i]
		if item != &"":
			out[item] = int(out.get(item, 0)) + 1
	return out


## Moves items one tick. The front item of a belt goes, when ready, to the back slot of the belt
## or splitter in the cell ahead (unless that cell faces straight back), or into a machine whose
## input port is there (sim.machines.port_accepts, then insert with by_hand false). A splitter's
## front item goes to its outputs in turn (left, front, right of its facing), skipping any that
## cannot take it now.
func tick(sim: Sim) -> void:
	if _dirty:
		_rebuild()
	var now: int = sim.tick
	for c: BeltCell in _order:
		if c.n == 0:
			continue
		var front: int = c.items.size() - 1
		var item: StringName = c.items[front]
		if item != &"" and c.due[front] <= now and _send(sim, c, item, now):
			c.items[front] = &""
			c.n -= 1
		for i: int in range(front - 1, -1, -1):
			item = c.items[i]
			if item != &"" and c.items[i + 1] == &"" and c.due[i] <= now:
				c.items[i + 1] = item
				c.due[i + 1] = now + c.slot_ticks
				c.items[i] = &""


## True when the belt or splitter at `cell` has its back slot free.
func can_insert_at(cell: Vector2i) -> bool:
	var c: BeltCell = _by_cell.get(cell)
	return c != null and c.items[0] == &""


## Puts `item` in the back slot of the belt or splitter at `cell`, ready to move def.slot_ticks
## ticks from now. False, changing nothing, when there is no belt there or the slot is taken.
func insert_at(sim: Sim, cell: Vector2i, item: StringName) -> bool:
	var c: BeltCell = _by_cell.get(cell)
	if c == null or c.items[0] != &"" or item == &"":
		return false
	c.items[0] = item
	c.due[0] = sim.tick + c.slot_ticks
	c.n += 1
	return true


## The items on the belt at `cell`, front slot first.
func items_at(cell: Vector2i) -> Array[StringName]:
	var out: Array[StringName] = []
	var c: BeltCell = _by_cell.get(cell)
	if c == null:
		return out
	for i: int in range(c.items.size() - 1, -1, -1):
		if c.items[i] != &"":
			out.append(c.items[i])
	return out


## Removes the front-most `item` on the belt at `cell`. False when it holds none.
func take_at(cell: Vector2i, item: StringName) -> bool:
	var c: BeltCell = _by_cell.get(cell)
	if c == null or item == &"":
		return false
	for i: int in range(c.items.size() - 1, -1, -1):
		if c.items[i] == item:
			c.items[i] = &""
			c.n -= 1
			return true
	return false


## For drawing: one `{cell: Vector2i, slot: int, item: StringName, ready: int}` per item, by
## ascending entity id then slot. `ready` is the first tick it may move, so a view can place it
## between slots.
func items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in _ids:
		var c: BeltCell = _cells[id]
		if c.n == 0:
			continue
		for i: int in range(c.items.size()):
			if c.items[i] != &"":
				out.append({"cell": c.cell, "slot": i, "item": c.items[i], "ready": c.due[i]})
	return out


## The items() list as packed arrays, one entry per item in the same order: `{x, z, slot, item,
## ready}`. x, z (cell), slot and item (the index into sim.data.item_ids) are PackedInt32Array,
## ready is PackedInt64Array. Every call makes new arrays, so the caller may keep them; nothing is
## made per item.
func items_packed(sim: Sim) -> Dictionary:
	if _index_of.is_empty():
		var ids: Array[StringName] = sim.data.item_ids
		for i: int in range(ids.size()):
			_index_of[ids[i]] = i
	var n: int = count_items()
	var xs: PackedInt32Array = PackedInt32Array()
	var zs: PackedInt32Array = PackedInt32Array()
	var slots: PackedInt32Array = PackedInt32Array()
	var kinds: PackedInt32Array = PackedInt32Array()
	var ready: PackedInt64Array = PackedInt64Array()
	xs.resize(n)
	zs.resize(n)
	slots.resize(n)
	kinds.resize(n)
	ready.resize(n)
	var k: int = 0
	var last: StringName = &""
	var last_index: int = 0
	for id: int in _ids:
		var c: BeltCell = _cells[id]
		if c.n == 0:
			continue
		var its: Array[StringName] = c.items
		var due: Array[int] = c.due
		var x: int = c.cell.x
		var z: int = c.cell.y
		for i: int in range(its.size()):
			var item: StringName = its[i]
			if item == &"":
				continue
			if item != last:
				last = item
				last_index = _index_of[item]
			xs[k] = x
			zs[k] = z
			slots[k] = i
			kinds[k] = last_index
			ready[k] = due[i]
			k += 1
	return {"x": xs, "z": zs, "slot": slots, "item": kinds, "ready": ready}


## Items on every belt and splitter.
func count_items() -> int:
	var total: int = 0
	for id: int in _ids:
		var c: BeltCell = _cells[id]
		total += c.n
	return total


## JSON-safe state. load_state(sim, save_state()) after the same on_built calls restores it exactly.
func save_state() -> Dictionary:
	var list: Array = []
	for id: int in _ids:
		var c: BeltCell = _cells[id]
		if c.n == 0 and c.turn == 0:
			continue
		var names: Array = []
		var due: Array = []
		for i: int in range(c.items.size()):
			names.append(String(c.items[i]))
			due.append(c.due[i] if c.items[i] != &"" else 0)
		list.append({"id": id, "items": names, "ready": due, "turn": c.turn})
	return {"cells": list}


func load_state(sim: Sim, d: Dictionary) -> void:
	for id: int in _ids:
		var c: BeltCell = _cells[id]
		for i: int in range(c.items.size()):
			c.items[i] = &""
			c.due[i] = 0
		c.n = 0
		c.turn = 0
	var list: Array = d.get("cells", [])
	for v: Variant in list:
		var cd: Dictionary = v
		var c: BeltCell = _cells.get(int(cd["id"]))
		if c == null:
			continue
		var names: Array = cd.get("items", [])
		var due: Array = cd.get("ready", [])
		for i: int in range(mini(names.size(), c.items.size())):
			var item: StringName = StringName(str(names[i]))
			if item == &"":
				continue
			c.items[i] = item
			c.due[i] = int(due[i])
			c.n += 1
		c.turn = int(cd.get("turn", 0))
	_dirty = true


# --- moving -----------------------------------------------------------------------------------

## Hands `item` to the first output of `c` that takes it, starting at the splitter's turn.
func _send(sim: Sim, c: BeltCell, item: StringName, now: int) -> bool:
	var outs: int = c.out_at.size()
	for step: int in range(outs):
		var k: int = (c.turn + step) % outs
		if _offer(sim, c, k, item, now):
			if c.splitter:
				c.turn = (k + 1) % outs
			return true
	return false


func _offer(sim: Sim, c: BeltCell, k: int, item: StringName, now: int) -> bool:
	var at: int = c.out_at[k]
	if at >= 0:
		var t: BeltCell = _order[at]
		if t.items[0] != &"":
			return false
		t.items[0] = item
		t.due[0] = now + t.slot_ticks
		t.n += 1
		return true
	if at == _SHUT:
		return false
	var id: int = sim.world.entity_at(c.out_cells[k])
	if id == 0 or not sim.machines.has(id) or not sim.machines.port_accepts(sim, id, c.cell, item):
		return false
	return sim.machines.insert(sim, id, item, 1, false) == 1


# --- layout -----------------------------------------------------------------------------------

func _face(c: BeltCell, rotation: int) -> void:
	c.dir = posmod(rotation, 4)
	c.out_dirs.clear()
	c.out_cells.clear()
	c.out_at.clear()
	if c.splitter:
		for t: int in _SPLIT_TURNS:
			c.out_dirs.append(Grid.turn(c.dir, t))
	else:
		c.out_dirs.append(c.dir)
	for d: int in c.out_dirs:
		c.out_cells.append(c.cell + Grid.dir_vec(d))
		c.out_at.append(_OPEN)


## Links every cell to the belts it feeds and sorts _order downstream first (see the header).
## Cells are numbered by ascending id; `outs` and `feeders` hold _WAYS entries a cell.
func _rebuild() -> void:
	_dirty = false
	var count: int = _ids.size()
	var list: Array[BeltCell] = []
	list.resize(count)
	var index_of: Dictionary = {}
	for i: int in range(count):
		var c: BeltCell = _cells[_ids[i]]
		list[i] = c
		index_of[c.cell] = i
	var outs: PackedInt32Array = PackedInt32Array()
	outs.resize(count * _WAYS)
	var feeders: PackedInt32Array = PackedInt32Array()
	feeders.resize(count * _WAYS)
	feeders.fill(-1)
	var waiting: PackedInt32Array = PackedInt32Array()
	waiting.resize(count)
	for i: int in range(count):
		var c: BeltCell = list[i]
		for k: int in range(c.out_dirs.size()):
			var d: int = c.out_dirs[k]
			var at: Variant = index_of.get(c.out_cells[k])
			var code: int = _OPEN
			if at != null:
				var j: int = at
				var t: BeltCell = list[j]
				if t.dir == Grid.opposite(d):
					code = _SHUT
				else:
					code = j
					waiting[i] += 1
					feeders[j * _WAYS + _FEED_TURNS.find(posmod(Grid.opposite(d) - t.dir, 4))] = i
			outs[i * _WAYS + k] = code

	var placed: PackedByteArray = PackedByteArray()
	placed.resize(count)
	var stack: Array[int] = []
	for i: int in range(count - 1, -1, -1):
		if waiting[i] == 0:
			stack.append(i)
	var perm: PackedInt32Array = PackedInt32Array()
	var lowest: int = 0
	while perm.size() < count:
		if stack.is_empty():
			while placed[lowest] == 1:
				lowest += 1
			stack.append(_cycle_cell(lowest, list, outs, placed))
		var i: int = stack.pop_back()
		if placed[i] == 1:
			continue
		placed[i] = 1
		perm.append(i)
		for p: int in range(_WAYS - 1, -1, -1):
			var j: int = feeders[i * _WAYS + p]
			if j < 0 or placed[j] == 1:
				continue
			waiting[j] -= 1
			if waiting[j] == 0:
				stack.append(j)

	var pos: PackedInt32Array = PackedInt32Array()
	pos.resize(count)
	for p: int in range(count):
		pos[perm[p]] = p
	_order.resize(count)
	for p: int in range(count):
		var i: int = perm[p]
		var c: BeltCell = list[i]
		for k: int in range(c.out_dirs.size()):
			var code: int = outs[i * _WAYS + k]
			c.out_at[k] = pos[code] if code >= 0 else code
		_order[p] = c


## A cell on a closed loop: walks downstream from `start` through cells not yet placed until one
## repeats. Every unplaced cell still feeds an unplaced cell, so the walk always ends on a loop.
func _cycle_cell(start: int, list: Array[BeltCell], outs: PackedInt32Array, placed: PackedByteArray) -> int:
	var seen: Dictionary = {}
	var at: int = start
	while not seen.has(at):
		seen[at] = true
		for k: int in range(list[at].out_dirs.size()):
			var t: int = outs[at * _WAYS + k]
			if t >= 0 and placed[t] == 0:
				at = t
				break
	return at
