class_name Research
extends RefCounted
## The tech tree, the current tech, lab cycles and what is unlocked. Rules: design section 5.
## Contract: docs/contracts.md 5.8. Owner: wave 2, builder D.
##
## Lab cycle, per built lab in ascending id with s = Sim.satisfaction(lab): when a tech is chosen,
## s > 0 and the lab's input_inventory holds one of each pack the tech still needs, its progress
## += s; when progress is within Machine.EPS of def.ticks the lab takes one of each still-needed
## pack, the tech's paid count for each goes up by one, and progress returns to 0. Progress holds
## while packs are missing or the lab has no power. When every pack count is paid the tech is done,
## its machines and recipes unlock, a research_done event {tech, machines, recipes} fires, and no
## tech is chosen.
##
## Invariants: paid never exceeds cost; a done tech stays done; unlocks only grow.

## Set true when this file meets its contract. tests/integration/test_research.gd then runs.
const READY: bool = true

var _current: StringName = &""
## Tech id to {pack id: count paid}, keys in cost order.
var _paid: Dictionary = {}
var _done: Array[StringName] = []
var _machines: Dictionary = {}
var _recipes: Dictionary = {}
## Lab entity id to its progress in ticks.
var _progress: Dictionary = {}
## Built lab ids ascending, kept by on_built and on_removed, and each lab's cycle length.
var _labs: Array[int] = []
var _lab_ticks: Dictionary = {}
## Lab id to true for each lab whose round advanced on the last tick.
var _working: Dictionary = {}


## Unlocks data.start_machines and data.start_recipes. No tech chosen, none done, no labs.
func setup(sim: Sim) -> void:
	_labs = []
	_lab_ticks = {}
	_reset(sim)


## Registers `id` when its def kind is lab. Also called for every built entity when a save loads,
## before load_state.
func on_built(sim: Sim, id: int) -> void:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null or def.kind != &"lab" or _lab_ticks.has(id):
		return
	_labs.insert(_labs.bsearch(id), id)
	_lab_ticks[id] = def.ticks


## Forgets lab `id` and its progress.
func on_removed(sim: Sim, id: int) -> void:
	if not _lab_ticks.has(id):
		return
	_labs.erase(id)
	_lab_ticks.erase(id)
	_progress.erase(id)
	_working.erase(id)


## Chooses `tech` (&"" chooses none). Errors: &"not_in_build" (in_build false), &"already_done",
## &"needs_prereq" (a tech in its needs is not done). The Sim has checked the id exists. Packs paid
## toward a tech stay paid when another is chosen; every lab's progress returns to 0 when the
## choice changes. Adds a research_started event {tech}. Choosing the current tech again changes
## nothing and adds no event.
func pick(sim: Sim, tech: StringName) -> StringName:
	if tech == _current:
		return &""
	if tech != &"":
		var def: GameData.TechDef = sim.data.tech(tech)
		if not def.in_build:
			return Cmd.NOT_IN_BUILD
		if is_done(tech):
			return Cmd.ALREADY_DONE
		for n: StringName in def.needs:
			if not is_done(n):
				return Cmd.NEEDS_PREREQ
	_current = tech
	_progress = {}
	if tech != &"":
		sim.events.add(Events.RESEARCH_STARTED, {"tech": tech})
	return &""


## Lab cycles for this tick, as in the header.
func tick(sim: Sim) -> void:
	if not _working.is_empty():
		_working.clear()
	if _current == &"":
		return
	var need: Array[StringName] = _still_needed(sim, _current)
	for lab: int in _labs:
		var inv: Inventory = sim.machines.input_inventory(lab)
		if inv == null or not _holds_one_of_each(inv, need):
			continue
		var s: float = sim.satisfaction(lab)
		if s <= 0.0:
			continue
		_working[lab] = true
		var p: float = float(_progress.get(lab, 0.0)) + s
		if p < float(_lab_ticks[lab]) - Machine.EPS:
			_progress[lab] = p
			continue
		_progress[lab] = 0.0
		var t: StringName = _current
		var paid_now: Dictionary = _paid.get(t, {})
		for pack: StringName in need:
			inv.remove(pack, 1)
			paid_now[pack] = int(paid_now.get(pack, 0)) + 1
		_paid[t] = paid_now
		need = _still_needed(sim, t)
		if need.is_empty():
			_finish(sim, t)
			return


## True when lab `lab` works this tick, read before any module steps: a tech is chosen and the lab
## holds one of each pack the tech still needs, so a round runs or starts. PowerNet sets its demand
## from this. Allocates nothing.
func wants_power(sim: Sim, lab: int) -> bool:
	if _current == &"":
		return false
	var inv: Inventory = sim.machines.input_inventory(lab)
	if inv == null:
		return false
	var cost: Dictionary = sim.data.tech(_current).cost
	var have: Dictionary = _paid.get(_current, {})
	for pack: Variant in cost:
		if int(have.get(pack, 0)) < int(cost[pack]) and inv.count(pack) < 1:
			return false
	return true


## True when lab `lab`'s round advanced on the last tick.
func lab_working(lab: int) -> bool:
	return _working.has(lab)


func is_machine_unlocked(id: StringName) -> bool:
	return _machines.has(id)


func is_recipe_unlocked(id: StringName) -> bool:
	return _recipes.has(id)


## The chosen tech, or &"".
func current() -> StringName:
	return _current


func is_done(tech: StringName) -> bool:
	return _done.has(tech)


## Packs paid toward `tech`, pack id to count, in cost order, zeros left out.
func paid(tech: StringName) -> Dictionary:
	var out: Dictionary = {}
	var have: Dictionary = _paid.get(tech, {})
	for key: Variant in have:
		if int(have[key]) > 0:
			out[StringName(key)] = int(have[key])
	return out


## 0..1 progress of lab `lab` through its cycle.
func lab_progress(lab: int) -> float:
	var ticks: int = int(_lab_ticks.get(lab, 0))
	if ticks <= 0:
		return 0.0
	return float(_progress.get(lab, 0.0)) / float(ticks)


## `{current, techs}`; techs has one row per tech in file order: `{id, name, cost, paid, needs,
## state}` with state &"done", &"current", &"open" (all needs done), &"locked" or &"not_in_build".
func view(sim: Sim) -> Dictionary:
	var rows: Array[Dictionary] = []
	for key: StringName in sim.data.techs:
		var t: GameData.TechDef = sim.data.techs[key]
		var state: StringName = &"locked"
		if is_done(t.id):
			state = &"done"
		elif t.id == _current:
			state = &"current"
		elif not t.in_build:
			state = &"not_in_build"
		elif _needs_done(t):
			state = &"open"
		rows.append({"id": t.id, "name": t.name, "cost": t.cost.duplicate(), "paid": paid(t.id),
			"needs": t.needs.duplicate(), "state": state})
	return {"current": _current, "techs": rows}


## JSON-safe state. load_state(sim, save_state()) after setup restores it exactly.
func save_state() -> Dictionary:
	var paid_out: Dictionary = {}
	for t: Variant in _paid:
		var row: Dictionary = {}
		var have: Dictionary = _paid[t]
		for pack: Variant in have:
			row[String(pack)] = int(have[pack])
		paid_out[String(t)] = row
	var done_out: Array = []
	for t: StringName in _done:
		done_out.append(String(t))
	var prog: Dictionary = {}
	var ids: Array[int] = []
	for k: Variant in _progress:
		ids.append(int(k))
	ids.sort()
	for lab: int in ids:
		prog[str(lab)] = float(_progress[lab])
	var working: Array = []
	for lab: int in _labs:
		if _working.has(lab):
			working.append(lab)
	return {"current": String(_current), "paid": paid_out, "done": done_out, "progress": prog, "working": working}


## Restores the tree, the choice and lab progress. The lab list comes from the on_built calls that
## run before it.
func load_state(sim: Sim, d: Dictionary) -> void:
	_reset(sim)
	_current = StringName(str(d.get("current", "")))
	var paid_in: Dictionary = d.get("paid", {})
	for t: Variant in paid_in:
		var row: Dictionary = {}
		var have: Dictionary = paid_in[t]
		for pack: Variant in have:
			row[StringName(str(pack))] = int(have[pack])
		_paid[StringName(str(t))] = row
	var done_in: Array = d.get("done", [])
	for t: Variant in done_in:
		var id: StringName = StringName(str(t))
		_done.append(id)
		_unlock(sim.data.tech(id))
	var prog: Dictionary = d.get("progress", {})
	for k: Variant in prog:
		var lab: int = int(str(k))
		if _lab_ticks.has(lab):
			_progress[lab] = float(prog[k])
	var working: Array = d.get("working", [])
	for v: Variant in working:
		if _lab_ticks.has(int(v)):
			_working[int(v)] = true


func _reset(sim: Sim) -> void:
	_current = &""
	_paid = {}
	_done = []
	_machines = {}
	_recipes = {}
	_progress = {}
	_working = {}
	for m: StringName in sim.data.start_machines:
		_machines[m] = true
	for r: StringName in sim.data.start_recipes:
		_recipes[r] = true


static func _holds_one_of_each(inv: Inventory, packs: Array[StringName]) -> bool:
	for pack: StringName in packs:
		if inv.count(pack) < 1:
			return false
	return true


## Packs of `tech` whose paid count is below cost, in cost order.
func _still_needed(sim: Sim, tech: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var def: GameData.TechDef = sim.data.tech(tech)
	var have: Dictionary = _paid.get(tech, {})
	for key: Variant in def.cost:
		if int(have.get(key, 0)) < int(def.cost[key]):
			out.append(StringName(key))
	return out


func _needs_done(t: GameData.TechDef) -> bool:
	for n: StringName in t.needs:
		if not is_done(n):
			return false
	return true


func _unlock(t: GameData.TechDef) -> void:
	for m: StringName in t.machines:
		_machines[m] = true
	for r: StringName in t.recipes:
		_recipes[r] = true


func _finish(sim: Sim, tech: StringName) -> void:
	var def: GameData.TechDef = sim.data.tech(tech)
	_done.append(tech)
	_unlock(def)
	_current = &""
	_progress = {}
	sim.events.add(Events.RESEARCH_DONE, {"tech": tech, "machines": def.machines.duplicate(), "recipes": def.recipes.duplicate()})
