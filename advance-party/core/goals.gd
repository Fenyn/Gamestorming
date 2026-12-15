extends RefCounted
## The goal chain of design 12.1. One goal is current; at the end of each step its steps that are
## not yet done are checked against the state the step left. Contract: docs/contracts.md 5.13,
## rulings 41 and 42. No class_name: Sim makes it from GameData.GoalsModule. Owner: core engineer
## (orchestrator, 2026-12-13).
##
## Invariants: a done step stays done while its goal is current; at most one goal is done a tick;
## the current goal's place only grows; only tick, setup and load_state change the view.

## The current goal's place from 0, or the number of goals once every goal is done.
var _index: int = 0
## One flag per step of the current goal.
var _done: Array[bool] = []
## Machine def id to the ids of its built entities, ascending.
var _built: Dictionary = {}
## Packed machine item ids, as keys, for kit_taken.
var _packed: Dictionary = {}
## Packed machine units in the starting kit: kit_taken's target.
var _kit_units: int = 0
## Ids of the techs with in_build true, in file order.
var _build_techs: Array[StringName] = []
var _view: Dictionary = {}
var _none: Array[int] = []


## A new game: the first goal current with no step done, every view value 0.
func setup(sim: Sim) -> void:
	_built = {}
	_packed = {}
	_kit_units = 0
	for id: StringName in sim.data.item_ids:
		if sim.data.is_packed_machine(id):
			_packed[id] = true
	for key: Variant in sim.data.rules.start_kit:
		if _packed.has(StringName(key)):
			_kit_units += int(sim.data.rules.start_kit[key])
	_build_techs = []
	for key: StringName in sim.data.techs:
		var t: GameData.TechDef = sim.data.techs[key]
		if t.in_build:
			_build_techs.append(t.id)
	_start(sim, 0)


## Counts `id` as built. Also called for every built entity when a save loads, before load_state.
func on_built(sim: Sim, id: int) -> void:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null:
		return
	if not _built.has(def.id):
		var fresh: Array[int] = []
		_built[def.id] = fresh
	var ids: Array[int] = _built[def.id]
	if not ids.has(id):
		ids.insert(ids.bsearch(id), id)


func on_removed(sim: Sim, id: int) -> void:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null or not _built.has(def.id):
		return
	var ids: Array[int] = _built[def.id]
	ids.erase(id)


## Checks the current goal's steps that are not done, in step order. A step whose value reaches its
## target is done and adds goal_step_done {goal, step, step_index}; when every step is done the goal
## adds goal_done {goal, index, total} and the next goal becomes current, to be checked next tick.
func tick(sim: Sim) -> void:
	var defs: Array[GameData.GoalDef] = sim.data.goals
	if _index >= defs.size():
		return
	var g: GameData.GoalDef = defs[_index]
	var rows: Array = _view["steps"]
	var all: bool = true
	for i: int in range(g.steps.size()):
		if _done[i]:
			continue
		var st: GameData.StepDef = g.steps[i]
		var row: Dictionary = rows[i]
		var v: int = _value(sim, st)
		row["value"] = v
		if v < int(row["target"]):
			all = false
			continue
		_done[i] = true
		row["done"] = true
		sim.events.add(Events.GOAL_STEP_DONE, {"goal": g.id, "step": st.id, "step_index": i})
	if not all:
		return
	sim.events.add(Events.GOAL_DONE, {"goal": g.id, "index": _index, "total": defs.size()})
	_start(sim, _index + 1)


## A copy of `{index, total, done, id, name, steps}` (docs/contracts.md 5.13).
func view() -> Dictionary:
	return _view.duplicate(true)


## True when step `st` of any goal holds in the state now. Changes nothing; for balance tools that
## look ahead of the current goal.
func holds(sim: Sim, st: GameData.StepDef) -> bool:
	return _value(sim, st) >= _target(st)


## `{goal, steps}`: the current goal's id ("" once every goal is done) and its done step ids.
func save_state() -> Dictionary:
	var steps: Array = []
	var rows: Array = _view["steps"]
	for i: int in range(_done.size()):
		if _done[i]:
			steps.append(String((rows[i] as Dictionary)["id"]))
	return {"goal": String(_view["id"]), "steps": steps}


## Restores save_state() output. Without a `goal` key the first goal is current with no step done.
## Sim.from_dict has already refused a goal or step id the data does not hold. Done steps show their
## target and the others 0 until the next tick.
func load_state(sim: Sim, d: Dictionary) -> void:
	var defs: Array[GameData.GoalDef] = sim.data.goals
	if not d.has("goal"):
		_start(sim, 0)
		return
	var gid: StringName = StringName(str(d["goal"]))
	var at: int = defs.size()
	if gid != &"":
		var found: GameData.GoalDef = sim.data.goal(gid)
		at = found.index if found != null else 0
	_start(sim, at)
	if _index >= defs.size():
		return
	var g: GameData.GoalDef = defs[_index]
	var rows: Array = _view["steps"]
	var listed: Array = d.get("steps", [])
	for sv: Variant in listed:
		var i: int = g.step_index(StringName(str(sv)))
		if i < 0:
			continue
		_done[i] = true
		var row: Dictionary = rows[i]
		row["done"] = true
		row["value"] = row["target"]


func _start(sim: Sim, index: int) -> void:
	var defs: Array[GameData.GoalDef] = sim.data.goals
	_index = mini(index, defs.size())
	_done = []
	if _index >= defs.size():
		_view = {"index": defs.size(), "total": defs.size(), "done": true, "id": &"", "name": "", "steps": []}
		return
	var g: GameData.GoalDef = defs[_index]
	_done.resize(g.steps.size())
	_done.fill(false)
	var rows: Array[Dictionary] = []
	for st: GameData.StepDef in g.steps:
		var row: Dictionary = {"id": st.id, "type": st.type, "done": false, "value": 0, "target": _target(st),
			"marker": st.marker.duplicate()}
		if st.field != &"":
			row[String(st.field)] = st.ref
		rows.append(row)
	_view = {"index": _index, "total": defs.size(), "done": false, "id": g.id, "name": g.name, "steps": rows}


func _target(st: GameData.StepDef) -> int:
	match st.type:
		&"kit_taken":
			return _kit_units
		&"have", &"built":
			return st.count
	return 1


## The step's progress now, 0 to its target; the step is done when it reaches the target.
func _value(sim: Sim, st: GameData.StepDef) -> int:
	match st.type:
		&"kit_taken":
			var inv: Inventory = sim.machines.output_inventory(sim.lander_id())
			var held: int = inv.count_any(_packed) if inv != null else 0
			return _kit_units - mini(held, _kit_units)
		&"have":
			return mini(sim.backpack.count(st.ref), st.count)
		&"built":
			return mini(_ids(st.ref).size(), st.count)
		&"working":
			return 1 if _any_working(sim, st.ref) else 0
		&"researched":
			return 1 if sim.research.is_done(st.ref) else 0
		&"stage":
			return 1 if sim.planet.has_stage(st.ref) else 0
		&"lander_piped":
			return 1 if sim.pipes.lander_fed(st.ref) else 0
	return 0


func _ids(def_id: StringName) -> Array[int]:
	if not _built.has(def_id):
		return _none
	var ids: Array[int] = _built[def_id]
	return ids


## For a lab, also true once every tech in the build is done, so a lab step cannot stick with
## nothing left to research.
func _any_working(sim: Sim, def_id: StringName) -> bool:
	var ids: Array[int] = _ids(def_id)
	if sim.data.machine(def_id).kind == &"lab":
		for id: int in ids:
			if sim.research.lab_working(id):
				return true
		for t: StringName in _build_techs:
			if not sim.research.is_done(t):
				return false
		return true
	return not ids.is_empty() and sim.machines.any_working(ids)
