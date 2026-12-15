class_name Machine
extends RefCounted
## Item and fluid state of every built machine whose kind holds items or runs cycles: lander,
## drill, crafter, terraformer, lab, sampler, storage, pump. Belts, splitters, inserters, pipes,
## tanks, poles, generators and batteries are not machines here. Labs keep their packs here, and
## Research runs their cycles. Rules: design sections 7, 8, 9 and 4.2 (terraformer effects).
## Contract: docs/contracts.md 5.2. Owner: wave 1, engineer A (machines and logistics).
##
## Invariants: items and fluids are conserved (every unit is in a buffer, consumed by a cycle the
## contract names, or handed to a caller that asked for it); a buffer never holds more than its
## def allows; progress only advances on ticks the machine has power (Sim.satisfaction > 0).

## Set true when this file meets its contract. tests/integration/test_machine.gd then runs.
const READY: bool = true

const KINDS: Array[StringName] = [&"lander", &"drill", &"crafter", &"terraformer", &"lab", &"sampler", &"storage", &"pump"]
## Float slack on cycle progress, so a cycle run at a fraction such as 0.1 ends on the tick the
## fractions add up to its length instead of one tick later.
const EPS: float = 1e-9

const K_OTHER: int = 0
const K_DRILL: int = 1
const K_CRAFTER: int = 2
const K_SAMPLER: int = 3
const K_ITEM_TERRAFORMER: int = 4
const K_FLUID_TERRAFORMER: int = 5
const K_PUMP: int = 6


## The state of one machine.
class Box:
	extends RefCounted
	var id: int
	var def: GameData.MachineDef
	## World belt ports as Grid.place_ports gives them.
	var in_ports: Array[Dictionary] = []
	var out_ports: Array[Dictionary] = []
	var fluid_ports: Array[Dictionary] = []
	## Crafter, lab and item terraformer. Unbounded; the limits live in Machine.accepts.
	var inputs: Inventory = null
	## Drill, crafter and sampler output, or the slots of a storage or the lander.
	var outputs: Inventory = null
	## Fluid id to amount. Every fluid in `uses` has an entry, and so does any other fluid still held.
	var fluids: Dictionary = {}
	## Fluids that may come in, each up to def.fluid_capacity.
	var uses: Array[StringName] = []
	var recipe: StringName = &""
	var rdef: GameData.RecipeDef = null
	## The recipe split into solids and fluids, item id to amount, in recipe order.
	var solid_in: Dictionary = {}
	var fluid_in: Dictionary = {}
	var solid_out: Dictionary = {}
	var fluid_out: Dictionary = {}
	var running: bool = false
	var progress: float = 0.0
	## Solid inputs the running cycle took, item id to count.
	var held: Dictionary = {}
	## What a drill mines; &"" for every other kind.
	var deposit: StringName = &""
	## True when the machine made progress, pumped or used fluid on the last tick.
	var working: bool = false
	## One of the K_ codes, and the cycle length in ticks for the current recipe, so wants_power
	## matches on ints.
	var kc: int = 0
	var cycle: float = 0.0


var _boxes: Dictionary = {}
## Registered ids, ascending.
var _order: Array[int] = []


## Registers `id` if its def's kind is one this module keeps (see the header). Reads def, origin and
## rotation from the Sim. Emits no event. Also called for every built entity when a save loads,
## before load_state.
func on_built(sim: Sim, id: int) -> void:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null or not KINDS.has(def.kind):
		return
	var m: Box = Box.new()
	m.id = id
	m.def = def
	var stacks: Dictionary = sim.data.stacks
	match def.kind:
		&"lander", &"storage":
			m.outputs = Inventory.make(def.slots, stacks)
		&"drill", &"sampler":
			m.outputs = Inventory.make(def.output_slots, stacks)
		&"crafter":
			m.inputs = Inventory.make(0, stacks)
			m.outputs = Inventory.make(def.output_slots, stacks)
		&"lab":
			m.inputs = Inventory.make(0, stacks)
		&"terraformer":
			if not sim.data.is_fluid(def.input):
				m.inputs = Inventory.make(0, stacks)
	match def.kind:
		&"drill":
			m.kc = K_DRILL
		&"crafter":
			m.kc = K_CRAFTER
		&"sampler":
			m.kc = K_SAMPLER
		&"terraformer":
			m.kc = K_ITEM_TERRAFORMER if m.inputs != null else K_FLUID_TERRAFORMER
		&"pump":
			m.kc = K_PUMP
	if not _boxes.has(id):
		_order.insert(_order.bsearch(id), id)
	_boxes[id] = m
	_place(sim, m)
	var start_recipe: StringName = def.recipe if def.kind == &"crafter" and def.recipe_mode == &"fixed" else &""
	_apply_recipe(sim, m, start_recipe)


## Forgets `id`. The Sim has already moved contents(id) into the backpack.
func on_removed(sim: Sim, id: int) -> void:
	if not _boxes.has(id):
		return
	_boxes.erase(id)
	_order.erase(id)


## Ports follow the new rotation. Buffers and progress stay.
func on_rotated(sim: Sim, id: int) -> void:
	var m: Box = _boxes.get(id)
	if m != null:
		_place(sim, m)


## True when `id` is registered here.
func has(id: int) -> bool:
	return _boxes.has(id)


## Every item `id` holds, item id to count: input buffer, output buffer, storage, and the inputs of
## a running cycle. Fluids are left out. Removal and recipe changes return exactly this.
func contents(id: int) -> Dictionary:
	var m: Box = _boxes.get(id)
	if m == null:
		return {}
	var out: Dictionary = {}
	if m.outputs != null:
		_add_counts(out, m.outputs.counts())
	if m.inputs != null:
		_add_counts(out, m.inputs.counts())
	_add_counts(out, m.held)
	return out


## One tick of every registered machine, ascending id, with s = Sim.satisfaction(id); nothing
## moves at s 0. Labs are skipped (Research.tick runs them). The cycle rule (docs/contracts.md 5.2):
## a machine with no cycle running starts one when its inputs are there, taking them, and adds s to
## progress on that same tick; at the cycle's ticks the outputs go to the output buffer if they all
## fit, otherwise the cycle holds at full progress until they do; the next cycle starts on the next
## tick. Drill: no inputs, one deposit_under item out. Sampler: progress grows by
## s * min(Pressure / base_kpa, ticks / min_ticks) while Pressure >= base_kpa, and not at all below
## it (design 5.2). Item terraformer: one input unit, and at the end
## sim.planet.add_terraform(def.effect, def.per_unit). Fluid terraformer: no cycle; each tick it
## uses up to s * per_tick units and adds per_unit for each unit used. Pump: s * per_tick units into
## its buffer up to fluid_capacity. Each finished cycle adds machine_done {id, items}.
func tick(sim: Sim) -> void:
	for id: int in _order:
		var m: Box = _boxes[id]
		var kind: StringName = m.def.kind
		if kind == &"lab" or kind == &"lander" or kind == &"storage":
			continue
		m.working = false
		var s: float = sim.satisfaction(id)
		if s <= 0.0:
			continue
		if kind == &"pump":
			_tick_pump(m, s)
		elif kind == &"terraformer" and m.inputs == null:
			_tick_fluid_terraformer(sim, m, s)
		else:
			_tick_cycle(sim, m, s)


## True when `id` works this tick, read by PowerNet before any module steps (contracts 5.6): a cycle
## runs and is not waiting for output room, or none runs and one could start now with room for its
## output. A sampler also needs Pressure at or above base_kpa. Pump: room in its buffer. Fluid
## terraformer: fluid to use. Lander, storage and lab: false (Research answers for labs).
## Allocates nothing.
func wants_power(sim: Sim, id: int) -> bool:
	var m: Box = _boxes.get(id)
	if m == null:
		return false
	match m.kc:
		K_DRILL, K_CRAFTER, K_SAMPLER:
			if m.kc == K_SAMPLER and _sampler_rate(sim, m.def) <= 0.0:
				return false
			if m.running:
				if m.progress < m.cycle - EPS:
					return true
			elif not _could_start(m):
				return false
			return _outputs_fit(m)
		K_ITEM_TERRAFORMER:
			return m.running or m.inputs.count(m.def.input) >= 1
		K_FLUID_TERRAFORMER:
			return float(m.fluids.get(m.def.input, 0.0)) > 0.0
		K_PUMP:
			return _room(m, m.def.output) > 0.0
	return false


## True when any of `ids` made cycle progress, pumped or used fluid on the last tick: the view's
## `working`, without the copy. False for the lander, storage and labs (Research answers for labs).
func any_working(ids: Array[int]) -> bool:
	for id: int in ids:
		var m: Box = _boxes.get(id)
		if m != null and m.working:
			return true
	return false


## Pushes output onto belts: for each machine with an output port, ascending id and port order,
## the first item its takeable(id, false) lists goes onto the belt at the port's outside cell when
## that belt does not face into the machine and sim.belts.insert_at accepts it. One item per port
## per tick.
func push_outputs(sim: Sim) -> void:
	for id: int in _order:
		var m: Box = _boxes[id]
		if m.out_ports.is_empty() or m.outputs == null:
			continue
		for port: Dictionary in m.out_ports:
			var cell: Vector2i = port["outside"]
			var belt: int = sim.world.entity_at(cell)
			if belt == 0 or not sim.belts.has(belt):
				continue
			if sim.rotation_of(belt) == Grid.opposite(int(port["side"])):
				continue
			var item: StringName = m.outputs.first_item()
			if item == &"":
				break
			if sim.belts.insert_at(sim, cell, item):
				m.outputs.remove(item, 1)


## How many of `item` `id` would take now. by_hand true for the backpack (put command, setup),
## false for inserters and belts; a storage's `accepts` filter applies only when by_hand is false.
## A crafter takes its recipe's solid inputs up to input_batches times the recipe amount, counting
## what it holds. An auto crafter with no recipe takes any input of a recipe it crafts, and the first
## input it takes sets its recipe; the recipe clears when no input and no cycle are left. A lab
## takes the packs it accepts up to input_limit each; an item terraformer its input up to
## input_limit; a storage or lander up to its free room.
func accepts(sim: Sim, id: int, item: StringName, by_hand: bool) -> int:
	var m: Box = _boxes.get(id)
	if m == null:
		return 0
	match m.def.kind:
		&"lander", &"storage":
			if not by_hand and not m.def.accepts.is_empty() and not m.def.accepts.has(item):
				return 0
			return m.outputs.room_for(item)
		&"crafter":
			var amounts: Dictionary = m.solid_in
			if m.rdef == null:
				var r: GameData.RecipeDef = _auto_recipe(sim, m, item)
				if r == null:
					return 0
				amounts = r.inputs
			var per: int = int(amounts.get(item, 0))
			if per <= 0 or sim.data.is_fluid(item):
				return 0
			return maxi(per * m.def.input_batches - m.inputs.count(item), 0)
		&"lab":
			if not m.def.accepts.has(item):
				return 0
			return maxi(m.def.input_limit - m.inputs.count(item), 0)
		&"terraformer":
			if m.inputs == null or item != m.def.input:
				return 0
			return maxi(m.def.input_limit - m.inputs.count(item), 0)
	return 0


## Adds up to `count` of `item` and returns how many went in (never more than accepts()).
func insert(sim: Sim, id: int, item: StringName, count: int, by_hand: bool) -> int:
	var k: int = mini(count, accepts(sim, id, item, by_hand))
	if k <= 0:
		return 0
	var m: Box = _boxes[id]
	if m.def.kind == &"crafter" and m.rdef == null:
		_apply_recipe(sim, m, _auto_recipe(sim, m, item).id)
	var inv: Inventory = m.inputs if m.inputs != null else m.outputs
	return inv.add(item, k)


## Items that may be taken from `id`, item id to count, in slot order. by_hand false (inserters,
## output ports): the output buffer, or a storage's slots. by_hand true: the output buffer, then
## the input buffer, or a storage's slots.
func takeable(id: int, by_hand: bool) -> Dictionary:
	var m: Box = _boxes.get(id)
	if m == null:
		return {}
	var out: Dictionary = {}
	if m.outputs != null:
		out = m.outputs.counts()
	if by_hand and m.inputs != null:
		_add_counts(out, m.inputs.counts())
	return out


## Removes up to `count` of `item` from what takeable(id, by_hand) lists and returns how many.
func take(sim: Sim, id: int, item: StringName, count: int, by_hand: bool) -> int:
	var m: Box = _boxes.get(id)
	if m == null or count <= 0:
		return 0
	var got: int = 0
	if m.outputs != null:
		got = m.outputs.remove(item, count)
	if by_hand and got < count and m.inputs != null:
		got += m.inputs.remove(item, count - got)
		_clear_auto_recipe(sim, m)
	return got


## True when a belt end standing on `from_cell` and facing into `id` reaches one of its input
## ports (the port's outside cell is `from_cell` and the port faces back toward it) and `id`
## accepts one `item` from a belt now.
func port_accepts(sim: Sim, id: int, from_cell: Vector2i, item: StringName) -> bool:
	var m: Box = _boxes.get(id)
	if m == null:
		return false
	for port: Dictionary in m.in_ports:
		var outside: Vector2i = port["outside"]
		if outside == from_cell:
			return accepts(sim, id, item, false) > 0
	return false


## The recipe a crafter runs, or &"" (no recipe, or not a crafter).
func recipe_of(id: int) -> StringName:
	var m: Box = _boxes.get(id)
	if m == null:
		return &""
	return m.recipe


## Sets a pick-mode crafter's recipe. The Sim has validated it and moved contents(id) to the
## backpack; this empties every buffer, cancels the cycle, and sets the input limits.
func set_recipe(sim: Sim, id: int, recipe: StringName) -> void:
	var m: Box = _boxes.get(id)
	if m == null:
		return
	if m.inputs != null:
		m.inputs.clear()
	if m.outputs != null:
		m.outputs.clear()
	m.held = {}
	m.running = false
	m.progress = 0.0
	m.working = false
	m.fluids = {}
	_apply_recipe(sim, m, recipe)


## The input buffer of `id` (crafter, lab, item terraformer), or null. Research takes lab packs
## from it.
func input_inventory(id: int) -> Inventory:
	var m: Box = _boxes.get(id)
	if m == null:
		return null
	return m.inputs


## The output buffer of `id` (drill, crafter, sampler) or the slots of a storage or lander, or null.
func output_inventory(id: int) -> Inventory:
	var m: Box = _boxes.get(id)
	if m == null:
		return null
	return m.outputs


## World fluid ports of `id`: `{cell, side, outside, dir, fluid}` as Grid.place_ports gives them,
## with `fluid` resolved: the port's fixed fluid, else the recipe's first fluid input (dir in) or
## output (dir out), else &"" (the port is idle).
func fluid_ports(sim: Sim, id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var m: Box = _boxes.get(id)
	if m == null:
		return out
	for p: Dictionary in m.fluid_ports:
		var q: Dictionary = p.duplicate()
		q["fluid"] = _port_fluid(m, p)
		out.append(q)
	return out


## Units of `fluid` in `id`'s buffer for it.
func fluid_amount(id: int, fluid: StringName) -> float:
	var m: Box = _boxes.get(id)
	if m == null:
		return 0.0
	return float(m.fluids.get(fluid, 0.0))


## Units of `fluid` that still fit in `id`'s buffer for it (def.fluid_capacity minus the amount).
func fluid_room(id: int, fluid: StringName) -> float:
	var m: Box = _boxes.get(id)
	if m == null:
		return 0.0
	return _room(m, fluid)


## Adds up to `amount` of `fluid`; returns the units added.
func fluid_insert(id: int, fluid: StringName, amount: float) -> float:
	var m: Box = _boxes.get(id)
	if m == null or amount <= 0.0:
		return 0.0
	var k: float = minf(amount, _room(m, fluid))
	if k <= 0.0:
		return 0.0
	m.fluids[fluid] = float(m.fluids.get(fluid, 0.0)) + k
	return k


## Removes up to `amount` of `fluid`; returns the units removed.
func fluid_take(id: int, fluid: StringName, amount: float) -> float:
	var m: Box = _boxes.get(id)
	if m == null or amount <= 0.0:
		return 0.0
	var have: float = float(m.fluids.get(fluid, 0.0))
	var k: float = minf(amount, have)
	if k <= 0.0:
		return 0.0
	m.fluids[fluid] = have - k
	return k


## For the machine panel: `{recipe, progress (0..1), working (bool), inputs (Inventory.slots()),
## outputs (Inventory.slots()), fluids (fluid id to amount)}`. Empty for an unknown id.
func view(sim: Sim, id: int) -> Dictionary:
	var m: Box = _boxes.get(id)
	if m == null:
		return {}
	var cycle: int = _cycle_ticks(m)
	var p: float = m.progress / float(cycle) if m.running and cycle > 0 else 0.0
	var ins: Array[Dictionary] = []
	if m.inputs != null:
		ins = m.inputs.slots()
	var outs: Array[Dictionary] = []
	if m.outputs != null:
		outs = m.outputs.slots()
	return {"recipe": m.recipe, "progress": p, "working": m.working, "inputs": ins, "outputs": outs, "fluids": m.fluids.duplicate()}


## JSON-safe state. load_state(sim, save_state()) after the same on_built calls restores it exactly.
func save_state() -> Dictionary:
	var out: Dictionary = {}
	for id: int in _order:
		var m: Box = _boxes[id]
		var held: Dictionary = {}
		for key: Variant in m.held:
			held[String(key)] = int(m.held[key])
		var fl: Dictionary = {}
		for key: Variant in m.fluids:
			fl[String(key)] = float(m.fluids[key])
		var d: Dictionary = {"recipe": String(m.recipe), "running": m.running, "progress": m.progress,
			"held": held, "fluids": fl, "working": m.working}
		if m.inputs != null:
			d["inputs"] = m.inputs.to_dict()
		if m.outputs != null:
			d["outputs"] = m.outputs.to_dict()
		out[str(id)] = d
	return out


func load_state(sim: Sim, d: Dictionary) -> void:
	for key: Variant in d:
		var id: int = int(str(key))
		var m: Box = _boxes.get(id)
		if m == null:
			continue
		var md: Dictionary = d[key]
		_apply_recipe(sim, m, StringName(str(md.get("recipe", ""))))
		m.running = bool(md.get("running", false))
		m.progress = float(md.get("progress", 0.0))
		m.working = bool(md.get("working", false))
		m.held = {}
		var hd: Dictionary = md.get("held", {})
		for k: Variant in hd:
			m.held[StringName(str(k))] = int(hd[k])
		if m.inputs != null and md.has("inputs"):
			m.inputs = Inventory.from_dict(md["inputs"], sim.data.stacks)
		if m.outputs != null and md.has("outputs"):
			m.outputs = Inventory.from_dict(md["outputs"], sim.data.stacks)
		var saved: Dictionary = {}
		var fd: Dictionary = md.get("fluids", {})
		for k: Variant in fd:
			saved[StringName(str(k))] = float(fd[k])
		var fresh: Dictionary = {}
		for f: StringName in m.uses:
			fresh[f] = float(saved.get(f, 0.0))
		for k: Variant in saved:
			if not fresh.has(k):
				fresh[k] = saved[k]
		m.fluids = fresh


# --- cycles -----------------------------------------------------------------------------------

func _tick_cycle(sim: Sim, m: Box, s: float) -> void:
	if not m.running and not _try_start(m):
		return
	var cycle: float = float(_cycle_ticks(m))
	if m.progress < cycle:
		var rate: float = s
		if m.def.kind == &"sampler":
			rate = s * _sampler_rate(sim, m.def)
		if rate > 0.0:
			m.progress = minf(m.progress + rate, cycle)
			m.working = true
	if m.progress >= cycle - EPS:
		m.progress = cycle
		_try_finish(sim, m)


## Takes the inputs and starts a cycle; false when they are not all there.
func _try_start(m: Box) -> bool:
	match m.def.kind:
		&"drill":
			if m.deposit == &"":
				return false
		&"terraformer":
			if m.inputs.count(m.def.input) < 1:
				return false
			m.inputs.remove(m.def.input, 1)
			m.held = {m.def.input: 1}
		&"crafter":
			if m.rdef == null:
				return false
			for key: Variant in m.solid_in:
				if m.inputs.count(key) < int(m.solid_in[key]):
					return false
			for key: Variant in m.fluid_in:
				if float(m.fluids.get(key, 0.0)) < float(m.fluid_in[key]):
					return false
			m.held = {}
			for key: Variant in m.solid_in:
				m.inputs.remove(key, int(m.solid_in[key]))
				m.held[key] = int(m.solid_in[key])
			for key: Variant in m.fluid_in:
				m.fluids[key] = float(m.fluids[key]) - float(m.fluid_in[key])
	m.running = true
	m.progress = 0.0
	return true


## _try_start's test, taking nothing.
func _could_start(m: Box) -> bool:
	match m.kc:
		K_DRILL:
			return m.deposit != &""
		K_CRAFTER:
			if m.rdef == null:
				return false
			for key: Variant in m.solid_in:
				if m.inputs.count(key) < int(m.solid_in[key]):
					return false
			for key: Variant in m.fluid_in:
				if float(m.fluids.get(key, 0.0)) < float(m.fluid_in[key]):
					return false
	return true


## _try_finish's room test for a drill, sampler or crafter cycle.
func _outputs_fit(m: Box) -> bool:
	match m.kc:
		K_DRILL:
			return m.outputs.room_for(m.deposit) >= 1
		K_SAMPLER:
			return m.outputs.room_for(m.def.output) >= 1
	if not m.outputs.can_fit_all(m.solid_out):
		return false
	for key: Variant in m.fluid_out:
		if _room(m, key) < float(m.fluid_out[key]):
			return false
	return true


## Delivers a full cycle's outputs when they all fit; otherwise the cycle keeps waiting.
func _try_finish(sim: Sim, m: Box) -> void:
	var solid: Dictionary = {}
	var fluid: Dictionary = {}
	match m.def.kind:
		&"drill":
			solid = {m.deposit: 1}
		&"sampler":
			solid = {m.def.output: 1}
		&"crafter":
			solid = m.solid_out
			fluid = m.fluid_out
	if not solid.is_empty() and not m.outputs.can_fit_all(solid):
		return
	for key: Variant in fluid:
		if _room(m, key) < float(fluid[key]):
			return
	if not solid.is_empty():
		m.outputs.add_all(solid)
	for key: Variant in fluid:
		m.fluids[key] = float(m.fluids.get(key, 0.0)) + float(fluid[key])
	if m.def.kind == &"terraformer":
		sim.planet.add_terraform(m.def.effect, m.def.per_unit)
	var made: Dictionary = solid.duplicate()
	made.merge(fluid)
	m.running = false
	m.progress = 0.0
	m.held = {}
	sim.events.add(Events.MACHINE_DONE, {"id": m.id, "items": made})
	_clear_auto_recipe(sim, m)


func _tick_pump(m: Box, s: float) -> void:
	var f: StringName = m.def.output
	var k: float = minf(s * m.def.per_tick, _room(m, f))
	if k <= 0.0:
		return
	m.fluids[f] = float(m.fluids.get(f, 0.0)) + k
	m.working = true


func _tick_fluid_terraformer(sim: Sim, m: Box, s: float) -> void:
	var f: StringName = m.def.input
	var have: float = float(m.fluids.get(f, 0.0))
	var k: float = minf(have, s * m.def.per_tick)
	if k <= 0.0:
		return
	m.fluids[f] = have - k
	sim.planet.add_terraform(m.def.effect, m.def.per_unit * k)
	m.working = true


## Progress a sampler makes per tick at full power: 0 below base_kpa, then Pressure / base_kpa,
## capped so a cycle never takes fewer than min_ticks.
func _sampler_rate(sim: Sim, def: GameData.MachineDef) -> float:
	var p: float = sim.planet.pressure()
	if p < def.base_kpa:
		return 0.0
	return minf(p / def.base_kpa, float(def.ticks) / float(def.min_ticks))


func _cycle_ticks(m: Box) -> int:
	match m.def.kind:
		&"crafter":
			return m.rdef.ticks if m.rdef != null else 0
		&"drill", &"sampler", &"lab":
			return m.def.ticks
		&"terraformer":
			return m.def.ticks if m.inputs != null else 0
	return 0


# --- recipes and buffers ----------------------------------------------------------------------

## Sets the recipe (&"" for none) and the fluid buffers it needs. Buffers keep what they hold.
func _apply_recipe(sim: Sim, m: Box, recipe: StringName) -> void:
	m.recipe = recipe
	m.rdef = sim.data.recipe(recipe) if recipe != &"" else null
	m.solid_in = {}
	m.fluid_in = {}
	m.solid_out = {}
	m.fluid_out = {}
	if m.rdef != null:
		_split(sim, m.rdef.inputs, m.solid_in, m.fluid_in)
		_split(sim, m.rdef.outputs, m.solid_out, m.fluid_out)
	var uses: Array[StringName] = []
	for p: Dictionary in m.def.fluid_ports:
		_add_use(uses, p.get("fluid", &""))
	match m.def.kind:
		&"lander":
			for key: Variant in sim.data.rules.lander_stock:
				_add_use(uses, StringName(key))
		&"terraformer":
			if m.inputs == null:
				_add_use(uses, m.def.input)
		&"pump":
			_add_use(uses, m.def.output)
		&"crafter":
			for key: Variant in m.fluid_in:
				_add_use(uses, StringName(key))
			for key: Variant in m.fluid_out:
				_add_use(uses, StringName(key))
	var fresh: Dictionary = {}
	for f: StringName in uses:
		fresh[f] = float(m.fluids.get(f, 0.0))
	for key: Variant in m.fluids:
		if not fresh.has(key) and float(m.fluids[key]) > 0.0:
			fresh[key] = m.fluids[key]
	m.fluids = fresh
	m.uses = uses
	m.cycle = float(_cycle_ticks(m))


## An auto crafter with no input and no cycle forgets its recipe.
func _clear_auto_recipe(sim: Sim, m: Box) -> void:
	if m.def.kind != &"crafter" or m.def.recipe_mode != &"auto" or m.recipe == &"" or m.running:
		return
	if not m.inputs.is_empty():
		return
	for key: Variant in m.fluid_in:
		if float(m.fluids.get(key, 0.0)) > 0.0:
			return
	_apply_recipe(sim, m, &"")


## The first unlocked recipe, in file order, among those `m` crafts that takes `item` as a solid
## input; null when none does, or when that recipe's fluid ports would mix fluids in a pipe
## network (PipeNet.check_recipe), so the item is refused as set_recipe would be.
func _auto_recipe(sim: Sim, m: Box, item: StringName) -> GameData.RecipeDef:
	if sim.data.is_fluid(item):
		return null
	for r: GameData.RecipeDef in sim.data.recipes_in(m.def.crafts):
		if r.inputs.has(item) and sim.is_recipe_unlocked(r.id):
			if not m.fluid_ports.is_empty() and sim.pipes.check_recipe(sim, m.id, r.id) != Cmd.NO_ERROR:
				return null
			return r
	return null


func _port_fluid(m: Box, p: Dictionary) -> StringName:
	var fixed: StringName = p.get("fluid", &"")
	if fixed != &"":
		return fixed
	var dir_in: bool = p["dir"] == &"in"
	match m.def.kind:
		&"crafter":
			var src: Dictionary = m.fluid_in if dir_in else m.fluid_out
			for key: Variant in src:
				return StringName(key)
		&"terraformer":
			if dir_in and m.inputs == null:
				return m.def.input
		&"pump":
			if not dir_in:
				return m.def.output
	return &""


func _room(m: Box, fluid: StringName) -> float:
	if not m.uses.has(fluid):
		return 0.0
	return maxf(m.def.fluid_capacity - float(m.fluids.get(fluid, 0.0)), 0.0)


## Belt and fluid ports and, for a drill, the deposit, from the entity's origin and rotation.
func _place(sim: Sim, m: Box) -> void:
	var origin: Vector2i = sim.origin_of(m.id)
	var rot: int = sim.rotation_of(m.id)
	m.in_ports = []
	m.out_ports = []
	for p: Dictionary in Grid.place_ports(m.def.ports, m.def.size, origin, rot):
		if p["dir"] == &"in":
			m.in_ports.append(p)
		else:
			m.out_ports.append(p)
	m.fluid_ports = Grid.place_ports(m.def.fluid_ports, m.def.size, origin, rot)
	if m.def.kind == &"drill":
		m.deposit = sim.world.deposit_under(m.def, origin, rot)


static func _split(sim: Sim, amounts: Dictionary, solid: Dictionary, fluid: Dictionary) -> void:
	for key: Variant in amounts:
		var item: StringName = StringName(key)
		if sim.data.is_fluid(item):
			fluid[item] = int(amounts[key])
		else:
			solid[item] = int(amounts[key])


static func _add_use(uses: Array[StringName], fluid: StringName) -> void:
	if fluid != &"" and not uses.has(fluid):
		uses.append(fluid)


static func _add_counts(into: Dictionary, add: Dictionary) -> void:
	for key: Variant in add:
		var item: StringName = StringName(key)
		into[item] = int(into.get(item, 0)) + int(add[key])
