class_name Hands
extends RefCounted
## The pioneer's own work: the hand-craft queue and hand mining. Owner: scaffold.
##
## Crafting: queueing a job takes the inputs for every craft in it from the backpack at once. Only
## the first job runs. A craft takes the recipe's ticks; its output goes into the backpack, and a
## finished craft waits while the backpack has no room for it. Cancelling a job returns the inputs
## for its unfinished crafts.
## Mining: one deposit cell at a time; each `hand_mine_ticks` of mining adds one deposit item to the
## backpack. Mining stops when the backpack has no room.
##
## Invariant: backpack items plus held inputs plus crafted outputs change only by recipe amounts.

var _jobs: Array[Dictionary] = []
var _mine_cell: Vector2i = Vector2i.ZERO
var _mine_item: StringName = &""
var _mine_progress: int = 0


## Queues `count` crafts of `recipe_id`. Returns `{error, index}`: error is a Cmd code or &"", index
## the job's place in the queue.
func queue(sim: Sim, recipe_id: StringName, count: int) -> Dictionary:
	var r: GameData.RecipeDef = sim.data.recipe(recipe_id)
	if r == null:
		return {"error": Cmd.UNKNOWN_RECIPE}
	if not r.hand:
		return {"error": Cmd.NOT_HAND_RECIPE}
	if not sim.is_recipe_unlocked(recipe_id):
		return {"error": Cmd.LOCKED}
	if count < 1:
		return {"error": Cmd.BAD_COUNT}
	var need: Dictionary = _times(r.inputs, count)
	if not sim.backpack.remove_all(need):
		return {"error": Cmd.MISSING_ITEMS}
	_jobs.append({"recipe": recipe_id, "count": count, "progress": 0})
	var index: int = _jobs.size() - 1
	sim.events.add(Events.CRAFT_QUEUED, {"index": index, "recipe": recipe_id, "count": count})
	return {"error": Cmd.NO_ERROR, "index": index}


## Cancels job `index` and returns its unfinished inputs to the backpack. Returns `{error,
## returned}`; refused with backpack_full when they do not all fit.
func cancel(sim: Sim, index: int) -> Dictionary:
	if index < 0 or index >= _jobs.size():
		return {"error": Cmd.BAD_INDEX}
	var job: Dictionary = _jobs[index]
	var r: GameData.RecipeDef = sim.data.recipe(job["recipe"])
	var back: Dictionary = _times(r.inputs, int(job["count"]))
	if not sim.backpack.can_fit_all(back):
		return {"error": Cmd.BACKPACK_FULL}
	sim.backpack.add_all(back)
	_jobs.remove_at(index)
	sim.events.add(Events.CRAFT_CANCELLED, {"index": index, "recipe": r.id, "returned": back})
	return {"error": Cmd.NO_ERROR, "returned": back}


## Starts mining the deposit at `cell`, replacing any mining already running.
func start_mining(sim: Sim, cell: Vector2i) -> StringName:
	var item: StringName = sim.world.deposit_at(cell)
	if item == &"":
		return Cmd.NO_DEPOSIT
	if not sim.backpack.can_fit(item, 1):
		return Cmd.BACKPACK_FULL
	_mine_cell = cell
	_mine_item = item
	_mine_progress = 0
	return Cmd.NO_ERROR


## Stops mining, if it is running, with a mining_stopped event giving `reason`.
func stop_mining(sim: Sim, reason: StringName) -> void:
	if _mine_item == &"":
		return
	_mine_item = &""
	_mine_progress = 0
	sim.events.add(Events.MINING_STOPPED, {"reason": reason})


## Advances the first job and the mining by one tick.
func tick(sim: Sim) -> void:
	_tick_craft(sim)
	_tick_mine(sim)


## Clears the queue and stops mining; returns every input the queue held (item id to count). The
## blackout uses it to fill the dropped pack.
func drop_all(sim: Sim) -> Dictionary:
	var out: Dictionary = held_items(sim)
	_jobs.clear()
	stop_mining(sim, &"blackout")
	return out


## Every input the queue holds, item id to count.
func held_items(sim: Sim) -> Dictionary:
	var out: Dictionary = {}
	for job: Dictionary in _jobs:
		var r: GameData.RecipeDef = sim.data.recipe(job["recipe"])
		var need: Dictionary = _times(r.inputs, int(job["count"]))
		for key: Variant in need:
			out[key] = int(out.get(key, 0)) + int(need[key])
	return out


## One `{recipe, count, progress}` per job in queue order; progress is 0..1 for the first job and 0
## for the rest.
func jobs(sim: Sim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(_jobs.size()):
		var job: Dictionary = _jobs[i]
		var r: GameData.RecipeDef = sim.data.recipe(job["recipe"])
		var p: float = float(job["progress"]) / float(r.ticks) if i == 0 else 0.0
		out.append({"recipe": job["recipe"], "count": job["count"], "progress": p})
	return out


## `{cell, item, progress}` while mining, progress 0..1; empty when not mining.
func mining(sim: Sim) -> Dictionary:
	if _mine_item == &"":
		return {}
	return {"cell": _mine_cell, "item": _mine_item, "progress": float(_mine_progress) / float(sim.data.rules.hand_mine_ticks)}


func save_state() -> Dictionary:
	var jl: Array = []
	for job: Dictionary in _jobs:
		jl.append({"recipe": String(job["recipe"]), "count": job["count"], "progress": job["progress"]})
	var out: Dictionary = {"jobs": jl}
	if _mine_item != &"":
		out["mining"] = {"cell": Grid.cell_to_array(_mine_cell), "item": String(_mine_item), "progress": _mine_progress}
	return out


func load_state(d: Dictionary) -> void:
	_jobs = []
	var jl: Array = d.get("jobs", [])
	for j: Variant in jl:
		var jd: Dictionary = j
		_jobs.append({"recipe": StringName(str(jd["recipe"])), "count": int(jd["count"]), "progress": int(jd["progress"])})
	_mine_item = &""
	_mine_progress = 0
	if d.has("mining"):
		var m: Dictionary = d["mining"]
		_mine_cell = Grid.cell_from(m["cell"])
		_mine_item = StringName(str(m["item"]))
		_mine_progress = int(m["progress"])


func _tick_craft(sim: Sim) -> void:
	if _jobs.is_empty():
		return
	var job: Dictionary = _jobs[0]
	var r: GameData.RecipeDef = sim.data.recipe(job["recipe"])
	var p: int = mini(int(job["progress"]) + 1, r.ticks)
	job["progress"] = p
	if p < r.ticks or not sim.backpack.can_fit_all(r.outputs):
		return
	sim.backpack.add_all(r.outputs)
	job["progress"] = 0
	job["count"] = int(job["count"]) - 1
	sim.events.add(Events.CRAFT_DONE, {"recipe": r.id, "items": r.outputs.duplicate()})
	if int(job["count"]) <= 0:
		_jobs.remove_at(0)


func _tick_mine(sim: Sim) -> void:
	if _mine_item == &"":
		return
	_mine_progress += 1
	if _mine_progress < sim.data.rules.hand_mine_ticks:
		return
	_mine_progress = 0
	if sim.backpack.add(_mine_item, 1) == 1:
		sim.events.add(Events.MINED, {"item": _mine_item, "cell": _mine_cell})
	if not sim.backpack.can_fit(_mine_item, 1):
		stop_mining(sim, Cmd.BACKPACK_FULL)


static func _times(amounts: Dictionary, n: int) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in amounts:
		out[key] = int(amounts[key]) * n
	return out
