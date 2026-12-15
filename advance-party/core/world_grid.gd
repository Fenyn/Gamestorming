class_name WorldGrid
extends RefCounted
## Which entity holds each cell, the buildable regions, and the deposits, read from
## GameData.map (data/map.json). Geometry helpers live in Grid. Rules: design section 7 (cells,
## buildable area, drills on deposits) and section 20 (map). Contract: docs/contracts.md 5.1.
## Owner: wave 1, engineer A (machines and logistics).
##
## Invariants: a cell is held by at most one entity; cells_of(id) is exactly the footprint passed
## to occupy(); deposits never change.

## Set true when this file meets its contract. tests/integration/test_world_grid.gd then runs.
const READY: bool = true

var _build: Array[Dictionary] = []
var _pond: Array[Dictionary] = []
var _no_build: Array[Dictionary] = []
## Cell to deposit item. Where blocks overlap, the deposit listed first in map.json keeps the cell.
var _deposits: Dictionary = {}
## Cell to the entity holding it.
var _holder: Dictionary = {}
## Entity id to its cells, in reading order.
var _cells: Dictionary = {}


## Reads build discs, pond discs, no-build patches and deposit blocks from `map`. Called once by
## Sim.new_game and once by Sim.from_dict, before any entity is placed.
func setup(map: GameData.MapDef) -> void:
	_build = map.build.duplicate()
	_pond = map.pond.duplicate()
	_no_build = map.no_build.duplicate()
	_deposits = {}
	_holder = {}
	_cells = {}
	for dep: Dictionary in map.deposits:
		var item: StringName = dep["item"]
		var centre: Vector2 = dep["centre"]
		var size: Vector2i = dep["size"]
		for cell: Vector2i in Grid.block(centre, size):
			if not _deposits.has(cell):
				_deposits[cell] = item


## &"" when `def` fits with its rotated footprint's smallest corner at `origin`. Checks, in order:
## &"outside_area" unless every cell is in the def's area (area_at), &"blocked" when any cell is
## held by an entity other than `ignore_id`, &"needs_deposit" for a drill with no deposit cell under
## it. Changes nothing.
func check_place(def: GameData.MachineDef, origin: Vector2i, rotation: int, ignore_id: int = 0) -> StringName:
	var cells: Array[Vector2i] = Grid.footprint(def.size, origin, rotation)
	for cell: Vector2i in cells:
		if area_at(cell) != def.area:
			return Cmd.OUTSIDE_AREA
	for cell: Vector2i in cells:
		var held: int = entity_at(cell)
		if held != 0 and held != ignore_id:
			return Cmd.BLOCKED
	if def.kind == &"drill" and _first_deposit(cells) == &"":
		return Cmd.NEEDS_DEPOSIT
	return Cmd.NO_ERROR


## Marks the footprint of `def` at `origin`, `rotation` as held by `id`, replacing any cells `id`
## held before. The Sim calls it only after check_place passed.
func occupy(id: int, def: GameData.MachineDef, origin: Vector2i, rotation: int) -> void:
	vacate(id)
	if def == null:
		return
	var cells: Array[Vector2i] = Grid.footprint(def.size, origin, rotation)
	for cell: Vector2i in cells:
		_holder[cell] = id
	_cells[id] = cells


## Frees every cell `id` holds. Unknown ids are ignored.
func vacate(id: int) -> void:
	if not _cells.has(id):
		return
	var cells: Array[Vector2i] = _cells[id]
	for cell: Vector2i in cells:
		if int(_holder.get(cell, 0)) == id:
			_holder.erase(cell)
	_cells.erase(id)


## The entity holding `cell`, or 0.
func entity_at(cell: Vector2i) -> int:
	return int(_holder.get(cell, 0))


## The cells `id` holds, in reading order; empty for an unknown id.
func cells_of(id: int) -> Array[Vector2i]:
	if not _cells.has(id):
		return []
	var cells: Array[Vector2i] = _cells[id]
	return cells.duplicate()


## The deposit item at `cell`, or &"". A cell under a machine still has its deposit.
func deposit_at(cell: Vector2i) -> StringName:
	if not _deposits.has(cell):
		return &""
	var item: StringName = _deposits[cell]
	return item


## What a drill would mine there: the item of the first deposit cell, in reading order, under the
## footprint; &"" when there is none.
func deposit_under(def: GameData.MachineDef, origin: Vector2i, rotation: int) -> StringName:
	return _first_deposit(Grid.footprint(def.size, origin, rotation))


## &"pond" for a cell in a pond disc; &"build" for a cell in a build disc and in no pond disc or
## no-build patch; &"" otherwise. A cell is in a disc when its centre (Grid.cell_in_disc) is.
func area_at(cell: Vector2i) -> StringName:
	if _disc_holding(_pond, cell) >= 0:
		return &"pond"
	if _disc_holding(_build, cell) < 0 or _disc_holding(_no_build, cell) >= 0:
		return &""
	return &"build"


## Ground height in metres for placing a model on `cell`: the height of the first pond or build disc
## holding it, 0 when none does.
func height_at(cell: Vector2i) -> float:
	var i: int = _disc_holding(_pond, cell)
	if i >= 0:
		return float(_pond[i].get("height", 0.0))
	i = _disc_holding(_build, cell)
	if i >= 0:
		return float(_build[i].get("height", 0.0))
	return 0.0


## `cells` must be in reading order.
func _first_deposit(cells: Array[Vector2i]) -> StringName:
	for cell: Vector2i in cells:
		if _deposits.has(cell):
			var item: StringName = _deposits[cell]
			return item
	return &""


## The index of the first disc in `discs` holding `cell`, or -1.
static func _disc_holding(discs: Array[Dictionary], cell: Vector2i) -> int:
	for i: int in range(discs.size()):
		var d: Dictionary = discs[i]
		var centre: Vector2 = d["centre"]
		var radius: float = float(d["radius"])
		if Grid.cell_in_disc(cell, centre, radius):
			return i
	return -1
