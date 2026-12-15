class_name Sim
extends RefCounted
## The whole simulation and the only thing presentation code talks to. Presentation reads state
## through the query methods and changes it only with apply(). step() advances one tick (1/20 s).
## Commands, events, tick order and the save format: docs/contracts.md sections 3, 6, 7 and 8.
## Owner: scaffold.
##
## Invariants: the same GameData, options and command list, applied between the same steps, give
## the same to_dict() and the same events on every run; a refused command changes nothing;
## from_dict(to_dict()) continues exactly as the original would.

const SAVE_VERSION: int = 1
## free_build: placing needs no parts and builds at once. free_power: every consumer runs at
## satisfaction 1. all_unlocked: every machine and recipe counts as researched. Tests and dev tools
## only; the game starts with none.
const OPTION_KEYS: Array[String] = ["free_build", "free_power", "all_unlocked"]
const METERS: Array[StringName] = [&"air", &"water", &"food"]

var data: GameData
## Steps taken. Events from step n carry tick n; events from apply() carry the last step's tick.
var tick: int = 0
var options: Dictionary = {"free_build": false, "free_power": false, "all_unlocked": false}
var events: Events = Events.new()
var backpack: Inventory
var hands: Hands = Hands.new()
var blueprints: Blueprints = Blueprints.new()
var world: WorldGrid = WorldGrid.new()
var machines: Machine = Machine.new()
var belts: BeltNet = BeltNet.new()
var inserters: Inserter = Inserter.new()
var planet: Planet = Planet.new()
var power: PowerNet = PowerNet.new()
var pipes: PipeNet = PipeNet.new()
var research: Research = Research.new()
var survival: Survival = Survival.new()
var goals: GameData.GoalsModule = GameData.GoalsModule.new()

var _entities: Dictionary = {}
## Entity id to its MachineDef, so the per-tick accessors look nothing up by name.
var _defs: Dictionary = {}
var _next_id: int = 1
var _lander_id: int = 0


## A new game: the map from data.map, the lander built at data.map's lander cell holding the
## starting kit and the lander stock, an empty backpack, meters full. Returns null, with one
## logged error, when `data` has errors or `options` names an unknown key.
static func new_game(game_data: GameData, opts: Dictionary = {}) -> Sim:
	if not game_data.is_valid():
		push_error("Sim.new_game: data has %d error(s); first: %s" % [game_data.errors.size(), game_data.errors[0]])
		return null
	var sim: Sim = Sim.new()
	if not sim._set_options(opts):
		return null
	sim.data = game_data
	sim.backpack = Inventory.make(game_data.rules.backpack_slots, game_data.stacks)
	sim.world.setup(game_data.map)
	sim.planet.setup(sim)
	sim.research.setup(sim)
	sim.survival.setup(sim)
	sim.goals.setup(sim)
	var lander: GameData.MachineDef = game_data.machine(game_data.rules.lander)
	var id: int = sim._add_entity(lander.id, game_data.map.lander_cell, game_data.map.lander_rotation, true)
	sim._lander_id = id
	sim.world.occupy(id, lander, game_data.map.lander_cell, game_data.map.lander_rotation)
	sim._notify_built(id)
	for item: Variant in game_data.rules.start_kit:
		sim.machines.insert(sim, id, StringName(item), int(game_data.rules.start_kit[item]), true)
	for fluid: Variant in game_data.rules.lander_stock:
		sim.machines.fluid_insert(id, StringName(fluid), float(game_data.rules.lander_stock[fluid]))
	return sim


## Applies one command (docs/contracts.md section 6) and returns `{ok: bool, error: StringName}`
## plus the command's own result fields. A refused command (ok false) changes nothing.
func apply(cmd: Dictionary) -> Dictionary:
	events.tick = tick
	var type_v: Variant = cmd.get("type")
	if not (type_v is String or type_v is StringName):
		return _fail(Cmd.BAD_COMMAND)
	var result: Dictionary
	match StringName(type_v):
		Cmd.PLACE:
			result = _place(cmd)
		Cmd.REMOVE:
			result = _remove(cmd)
		Cmd.ROTATE:
			result = _rotate(cmd)
		Cmd.SET_RECIPE:
			result = _set_recipe(cmd)
		Cmd.PUT:
			result = _put(cmd)
		Cmd.TAKE:
			result = _take(cmd)
		Cmd.CONTRIBUTE:
			result = _contribute(cmd)
		Cmd.MINE:
			result = _mine(cmd)
		Cmd.MINE_STOP:
			hands.stop_mining(self, &"command")
			result = _ok()
		Cmd.CRAFT:
			result = _craft(cmd)
		Cmd.CANCEL_CRAFT:
			result = _cancel_craft(cmd)
		Cmd.RESEARCH:
			result = _research(cmd)
		Cmd.REFILL:
			result = _refill()
		Cmd.EAT:
			var e: StringName = survival.eat(self)
			result = _ok() if e == Cmd.NO_ERROR else _fail(e)
		Cmd.SET_SURVIVAL:
			result = _set_survival(cmd)
		Cmd.SET_PACK_POSITION:
			result = _set_pack_position(cmd)
		Cmd.RECOVER_PACK:
			result = _recover_pack(cmd)
		_:
			result = _fail(Cmd.UNKNOWN_COMMAND)
	_finish_blueprints()
	return result


## Advances one tick, calling the modules in the fixed order of docs/contracts.md section 3.
func step() -> void:
	tick += 1
	events.tick = tick
	planet.advance_clock(self)
	power.solve(self)
	machines.tick(self)
	research.tick(self)
	inserters.tick(self)
	belts.tick(self)
	machines.push_outputs(self)
	pipes.tick(self)
	planet.tick(self)
	hands.tick(self)
	survival.tick(self)
	_finish_blueprints()
	goals.tick(self)


## Every event since the last drain, oldest first. The list is emptied.
func drain_events() -> Array[Dictionary]:
	return events.drain()


# --- queries ----------------------------------------------------------------------------------

## `{id, def, origin, rotation, built}` for entity `id`, or {} when there is none.
func entity(id: int) -> Dictionary:
	var e: Variant = _entities.get(id)
	if e == null:
		return {}
	var d: Dictionary = e
	return d.duplicate()


## Every entity as entity() gives it, ascending id.
func entities() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in _sorted_ids():
		out.append(entity(id))
	return out


## The def of entity `id`, or null. Like origin_of, rotation_of and is_built it copies nothing, so
## modules use these on per-tick paths; entity() stays the copy for presentation.
func def_of(id: int) -> GameData.MachineDef:
	return _defs.get(id)


## The origin cell of entity `id`, or (0, 0) when there is none.
func origin_of(id: int) -> Vector2i:
	var e: Variant = _entities.get(id)
	if e == null:
		return Vector2i.ZERO
	return (e as Dictionary)["origin"]


## The rotation of entity `id`, or 0 when there is none.
func rotation_of(id: int) -> int:
	var e: Variant = _entities.get(id)
	if e == null:
		return 0
	return (e as Dictionary)["rotation"]


## True when entity `id` exists and is built, not a blueprint.
func is_built(id: int) -> bool:
	return _is_built(id)


## The entity holding `cell`, or 0.
func entity_at(cell: Vector2i) -> int:
	return world.entity_at(cell)


func lander_id() -> int:
	return _lander_id


## The rate entity `id` runs at this tick, 0..1. Every module reads power through this.
func satisfaction(id: int) -> float:
	if options["free_power"]:
		return 1.0
	return power.satisfaction(id)


func is_machine_unlocked(id: StringName) -> bool:
	return options["all_unlocked"] or research.is_machine_unlocked(id)


func is_recipe_unlocked(id: StringName) -> bool:
	return options["all_unlocked"] or research.is_recipe_unlocked(id)


## The error a place command with these fields would give, or &"" when it would be accepted. For
## the build ghost: green on &"", red otherwise. Parts in the backpack do not matter.
func check_place(def_id: StringName, origin: Vector2i, rotation: int) -> StringName:
	var def: GameData.MachineDef = data.machine(def_id)
	if def == null:
		return Cmd.UNKNOWN_DEF
	if def.fixed:
		return Cmd.FIXED
	if rotation < 0 or rotation > 3:
		return Cmd.BAD_ROTATION
	if not is_machine_unlocked(def_id):
		return Cmd.LOCKED
	if def.requires_stage != &"" and not planet.has_stage(def.requires_stage):
		return Cmd.NEEDS_STAGE
	var err: StringName = world.check_place(def, origin, rotation)
	if err != Cmd.NO_ERROR:
		return err
	return pipes.check_place(self, def, origin, rotation)


## Machine.view(id) plus `satisfaction`, and for a lab its `progress` and `working` from Research.
func machine_view(id: int) -> Dictionary:
	var v: Dictionary = machines.view(self, id)
	if v.is_empty():
		return v
	v["satisfaction"] = satisfaction(id)
	var def: GameData.MachineDef = _def_of(id)
	if def != null and def.kind == &"lab":
		v["progress"] = research.lab_progress(id)
		v["working"] = research.lab_working(id)
	return v


## The deposit item at `cell`, or &"". A cell under a machine keeps its deposit.
func deposit_at(cell: Vector2i) -> StringName:
	return world.deposit_at(cell)


## Ground height in metres for placing a model on `cell` (map.json disc heights), 0 off every disc.
func height_at(cell: Vector2i) -> float:
	return world.height_at(cell)


## The power network `id` is on, numbered as power_networks() numbers them, or 0.
func network_of(id: int) -> int:
	return power.network_of(id)


## The power network a machine of `def_id` would be on if it were built at `origin`, `rotation` now,
## numbered as network_of numbers them. 0 when no pole reaches it, for a pole that would start a new
## network, and for an unknown def or one that neither draws, makes nor carries power. Does not check
## whether the placement is legal (check_place does) and changes nothing.
func power_at(def_id: StringName, origin: Vector2i, rotation: int) -> int:
	return power.network_at(data.machine(def_id), origin, rotation)


## Every pair of built poles linked now, as Vector2i(lower id, higher id), each pair once, sorted
## ascending. Blueprints are not built poles. A copy of a list kept since the last pole change.
func pole_links() -> Array[Vector2i]:
	return power.pole_links()


## The ids of the built poles a pole of `def_id` built at `origin`, `rotation` would link to,
## ascending, by the rule PowerNet links poles with. [] for an unknown def, a def that is not a
## pole, or when no pole is in reach. Does not check the placement and changes nothing.
func pole_links_at(def_id: StringName, origin: Vector2i, rotation: int) -> Array[int]:
	return power.links_at(data.machine(def_id), origin, rotation)


## For a generator, the lander, a battery or a pole: `{network, kind}`, plus `output` (kW it makes
## now: solar at this hour, wind at this pressure) for a generator or the lander, and `stored` and
## `capacity` (kJ) and `flow` (kW it gave in the last solve, negative while charging) for a battery.
## {} for anything else or a blueprint.
func power_view(id: int) -> Dictionary:
	if not _is_built(id):
		return {}
	var def: GameData.MachineDef = _def_of(id)
	match def.kind:
		&"generator", &"lander":
			return {"network": power.network_of(id), "kind": def.kind, "output": power.output_kw(self, id)}
		&"battery":
			return {"network": power.network_of(id), "kind": def.kind, "stored": power.stored_kj(id), "capacity": def.capacity_kj, "flow": power.supply_kw(id)}
		&"pole":
			return {"network": power.network_of(id), "kind": def.kind}
	return {}


## For a built pipe or tank: `{network, fluid, amount, capacity}` of its pipe network, numbered as
## pipe_networks() numbers them; `fluid` is &"" when it is empty. {} for anything else.
func fluid_view(id: int) -> Dictionary:
	if not _is_built(id):
		return {}
	var def: GameData.MachineDef = _def_of(id)
	if def.kind != &"pipe" and def.kind != &"tank":
		return {}
	var net: int = pipes.network_of(id)
	var v: Dictionary = pipes.network_view(net)
	v["network"] = net
	return v


## `{needed, delivered, blocked}` for blueprint `id`, or {}. `blocked` is &"" or the error that
## keeps the blueprint from being built once every part is in (now only fluid_mix).
func blueprint_view(id: int) -> Dictionary:
	if not blueprints.has(id):
		return {}
	var v: Dictionary = blueprints.view(id)
	v["blocked"] = _blueprint_block(id)
	return v


## `{count, missing}`: the number of blueprints and, part id to count, the parts they still need in
## all. Reads only the blueprint list.
func blueprints_missing() -> Dictionary:
	return blueprints.missing_total()


## The goal tracker as the last step left it (docs/contracts.md 5.13), a copy:
## `{index, total, done, id, name, steps: [{id, type, done, value, target, marker, item | def |
## tech | stage | fluid}]}`.
func goals_view() -> Dictionary:
	return goals.view()


func belt_items() -> Array[Dictionary]:
	return belts.items()


## The items belt_items() lists, in the same order, as packed arrays `{x, z, slot, item, ready}`
## with no Dictionary per item. `item` holds indices into data.item_ids. The arrays are new on each
## call, so the caller may keep them.
func belt_items_packed() -> Dictionary:
	return belts.items_packed(self)


func inserter_view(id: int) -> Dictionary:
	return inserters.view(id)


func readings() -> Array[Dictionary]:
	return planet.readings_view(self)


func stages() -> Array[Dictionary]:
	return planet.stages_view(self)


func next_stage() -> Dictionary:
	return planet.next_stage(self)


func time_of_day() -> Dictionary:
	return planet.clock_view(self)


## `{left, start}` in kPa of Pressure: the dry ice still frozen and the amount the planet began
## with (planet.json start.dry_ice_kpa). `left` falls only on ticks Heat is at or above the release
## heat, and is 0 once the release is spent.
func dry_ice_left() -> Dictionary:
	return {"left": planet.dry_ice_left(), "start": data.planet.start_dry_ice}


func power_networks() -> Array[Dictionary]:
	return power.networks(self)


func pipe_networks() -> Array[Dictionary]:
	return pipes.networks(self)


func research_view() -> Dictionary:
	return research.view(self)


func meters() -> Dictionary:
	return survival.meters(self)


func move_factor() -> float:
	return survival.move_factor()


func can_sprint() -> bool:
	return survival.can_sprint()


func dropped_packs() -> Array[Dictionary]:
	return survival.packs()


## How far the blackout count has got, 0 to 1: the count over rules blackout_ticks while air is on
## and at 0, so 0 on the tick air runs out and (blackout_ticks - 1) / blackout_ticks on the tick
## before the blackout. 0 while air is above 0 or switched off, and again once the blackout has
## filled the tank. (orchestrator, 2026-12-12)
func blackout_share() -> float:
	if not survival.is_enabled(&"air") or int(survival._left[&"air"]) > 0:
		return 0.0
	return float(survival._blackout_count) / float(maxi(data.rules.blackout_ticks, 1))


func backpack_slots() -> Array[Dictionary]:
	return backpack.slots()


func craft_queue() -> Array[Dictionary]:
	return hands.jobs(self)


func mining() -> Dictionary:
	return hands.mining(self)


# --- the cell router used by inserters --------------------------------------------------------

## Items an inserter could take from whatever stands at `cell`, best first: a belt's items front
## slot first, a machine's takeable(id, false). Blueprints and everything else give none.
func cell_items(cell: Vector2i) -> Array[StringName]:
	var out: Array[StringName] = []
	var id: int = world.entity_at(cell)
	if id == 0 or not _is_built(id):
		return out
	if belts.has(id):
		return belts.items_at(cell)
	if machines.has(id):
		for key: Variant in machines.takeable(id, false):
			out.append(StringName(key))
	return out


## True when whatever stands at `cell` takes one `item` from an inserter now.
func cell_accepts(cell: Vector2i, item: StringName) -> bool:
	var id: int = world.entity_at(cell)
	if id == 0 or not _entities.has(id):
		return false
	if not _is_built(id):
		return blueprints.accepts(id, item) > 0
	if belts.has(id):
		return belts.can_insert_at(cell)
	if machines.has(id):
		return machines.accepts(self, id, item, false) > 0
	return false


## Puts one `item` into whatever stands at `cell`. False, changing nothing, when it refuses. A
## blueprint that gets its last part becomes its machine at the end of the tick.
func cell_insert(cell: Vector2i, item: StringName) -> bool:
	if not cell_accepts(cell, item):
		return false
	var id: int = world.entity_at(cell)
	if not _is_built(id):
		return _deliver(id, item, 1) == 1
	if belts.has(id):
		return belts.insert_at(self, cell, item)
	return machines.insert(self, id, item, 1, false) == 1


## Takes one `item` from whatever stands at `cell`. False when it has none to give.
func cell_take(cell: Vector2i, item: StringName) -> bool:
	if not cell_items(cell).has(item):
		return false
	var id: int = world.entity_at(cell)
	if belts.has(id):
		return belts.take_at(cell, item)
	return machines.take(self, id, item, 1, false) == 1


# --- save and load ----------------------------------------------------------------------------

## The whole state as JSON-safe values (docs/contracts.md section 8). Undrained events are not
## saved. Store it with to_bytes(); JSON text does not keep every float exactly.
func to_dict() -> Dictionary:
	var ents: Array = []
	for id: int in _sorted_ids():
		var e: Dictionary = _entities[id]
		ents.append({"id": id, "def": String(e["def"]), "origin": Grid.cell_to_array(e["origin"]),
			"rotation": e["rotation"], "built": e["built"]})
	return {
		"version": SAVE_VERSION,
		"tick": tick,
		"next_id": _next_id,
		"lander": _lander_id,
		"options": options.duplicate(),
		"entities": ents,
		"backpack": backpack.to_dict(),
		"hands": hands.save_state(),
		"blueprints": blueprints.save_state(),
		"machines": machines.save_state(),
		"belts": belts.save_state(),
		"inserters": inserters.save_state(),
		"planet": planet.save_state(),
		"power": power.save_state(),
		"pipes": pipes.save_state(),
		"research": research.save_state(),
		"survival": survival.save_state(),
		"goals": goals.save_state(),
	}


## The save: to_dict() in Godot's binary variant encoding, which keeps every float exactly.
func to_bytes() -> PackedByteArray:
	return var_to_bytes(to_dict())


## A sim from to_bytes() output. Returns null, with one logged error, for bytes that do not decode
## to a Dictionary, and as from_dict does for another version or invalid data.
static func from_bytes(bytes: PackedByteArray, game_data: GameData) -> Sim:
	var v: Variant = bytes_to_var(bytes) if not bytes.is_empty() else null
	if not v is Dictionary:
		push_error("Sim.from_bytes: the bytes do not hold a save")
		return null
	var d: Dictionary = v
	return from_dict(d, game_data)


## A sim from to_dict() output. Returns null, with one logged error, for another save version,
## invalid data, or a save that names a machine, item, fluid, recipe, tech or stage the data does
## not hold.
static func from_dict(d: Dictionary, game_data: GameData) -> Sim:
	if int(d.get("version", 0)) != SAVE_VERSION:
		push_error("Sim.from_dict: save version %s, expected %d" % [d.get("version"), SAVE_VERSION])
		return null
	if not game_data.is_valid():
		push_error("Sim.from_dict: data has %d error(s)" % game_data.errors.size())
		return null
	var unknown: String = _unknown_id(d, game_data)
	if unknown != "":
		push_error("Sim.from_dict: the save names %s, which the data does not hold" % unknown)
		return null
	var sim: Sim = Sim.new()
	if not sim._set_options(d.get("options", {})):
		return null
	sim.data = game_data
	sim.tick = int(d.get("tick", 0))
	sim.events.tick = sim.tick
	sim._next_id = int(d.get("next_id", 1))
	sim._lander_id = int(d.get("lander", 0))
	sim.backpack = Inventory.from_dict(d.get("backpack", {}), game_data.stacks)
	sim.world.setup(game_data.map)
	sim.planet.setup(sim)
	sim.research.setup(sim)
	sim.survival.setup(sim)
	sim.goals.setup(sim)
	var ents: Array = d.get("entities", [])
	for ev: Variant in ents:
		var ed: Dictionary = ev
		var id: int = int(ed["id"])
		var def_id: StringName = StringName(str(ed["def"]))
		var origin: Vector2i = Grid.cell_from(ed["origin"])
		var rot: int = int(ed["rotation"])
		sim._entities[id] = {"id": id, "def": def_id, "origin": origin, "rotation": rot, "built": bool(ed["built"])}
		sim._defs[id] = game_data.machine(def_id)
		sim.world.occupy(id, game_data.machine(def_id), origin, rot)
	sim.blueprints.load_state(d.get("blueprints", {}))
	for id: int in sim._sorted_ids():
		if sim._is_built(id):
			sim._notify_built(id)
	sim.hands.load_state(d.get("hands", {}))
	sim.machines.load_state(sim, d.get("machines", {}))
	sim.belts.load_state(sim, d.get("belts", {}))
	sim.inserters.load_state(sim, d.get("inserters", {}))
	sim.planet.load_state(sim, d.get("planet", {}))
	sim.power.load_state(sim, d.get("power", {}))
	sim.pipes.load_state(sim, d.get("pipes", {}))
	sim.research.load_state(sim, d.get("research", {}))
	sim.survival.load_state(sim, d.get("survival", {}))
	sim.goals.load_state(sim, _dict_of(d.get("goals")))
	return sim


## The first id in save `d` that `g` does not hold, as "<kind> '<id>'", or "" when all are known.
## Walks every place to_dict() writes an id; a part missing from `d` counts as empty.
static func _unknown_id(d: Dictionary, g: GameData) -> String:
	var want: Array = []
	for ev: Variant in _list_of(d.get("entities")):
		want.append([&"machine", _dict_of(ev).get("def", "")])
	_want_inventory(want, d.get("backpack"))
	var hands_d: Dictionary = _dict_of(d.get("hands"))
	for jv: Variant in _list_of(hands_d.get("jobs")):
		want.append([&"recipe", _dict_of(jv).get("recipe", "")])
	if hands_d.has("mining"):
		want.append([&"item", _dict_of(hands_d["mining"]).get("item", "")])
	var bp: Dictionary = _dict_of(d.get("blueprints"))
	for key: Variant in bp:
		var row: Dictionary = _dict_of(bp[key])
		for part: String in ["cost", "delivered"]:
			for item: Variant in _dict_of(row.get(part)):
				want.append([&"solid", item])
	var mach: Dictionary = _dict_of(d.get("machines"))
	for key: Variant in mach:
		var md: Dictionary = _dict_of(mach[key])
		if str(md.get("recipe", "")) != "":
			want.append([&"recipe", md["recipe"]])
		for item: Variant in _dict_of(md.get("held")):
			want.append([&"item", item])
		for fl: Variant in _dict_of(md.get("fluids")):
			want.append([&"fluid", fl])
		_want_inventory(want, md.get("inputs"))
		_want_inventory(want, md.get("outputs"))
	for cv: Variant in _list_of(_dict_of(d.get("belts")).get("cells")):
		for item: Variant in _list_of(_dict_of(cv).get("items")):
			if str(item) != "":
				want.append([&"solid", item])
	for hv: Variant in _list_of(_dict_of(d.get("inserters")).get("held")):
		want.append([&"solid", _dict_of(hv).get("held", "")])
	var nets: Dictionary = _dict_of(_dict_of(d.get("pipes")).get("nets"))
	for key: Variant in nets:
		var fl: Variant = _dict_of(nets[key]).get("fluid", "")
		if str(fl) != "":
			want.append([&"fluid", fl])
	var rs: Dictionary = _dict_of(d.get("research"))
	if str(rs.get("current", "")) != "":
		want.append([&"tech", rs["current"]])
	var paid: Dictionary = _dict_of(rs.get("paid"))
	for t: Variant in paid:
		want.append([&"tech", t])
		for item: Variant in _dict_of(paid[t]):
			want.append([&"solid", item])
	for t: Variant in _list_of(rs.get("done")):
		want.append([&"tech", t])
	for pv: Variant in _list_of(_dict_of(d.get("survival")).get("packs")):
		_want_inventory(want, _dict_of(pv).get("items"))
	for fv: Variant in _list_of(_dict_of(d.get("planet")).get("fired")):
		want.append([&"stage", _dict_of(fv).get("id", "")])
	var gs: Dictionary = _dict_of(d.get("goals"))
	var gid: StringName = StringName(str(gs.get("goal", "")))
	var gdef: GameData.GoalDef = g.goal(gid)
	if gid != &"" and gdef == null:
		return "goal '%s'" % gid
	for sv: Variant in _list_of(gs.get("steps")):
		if gdef == null or gdef.step_index(StringName(str(sv))) < 0:
			return "goal step '%s' in goal '%s'" % [sv, gid]
	for pair: Array in want:
		var kind: StringName = pair[0]
		var id: StringName = StringName(str(pair[1]))
		var known: bool = false
		match kind:
			&"machine":
				known = g.machine(id) != null
			&"recipe":
				known = g.recipe(id) != null
			&"tech":
				known = g.tech(id) != null
			&"stage":
				known = g.stage(id) != null
			&"fluid":
				known = g.is_fluid(id)
			&"solid":
				known = g.stacks.has(id)
			_:
				known = g.item(id) != null
		if not known:
			return "%s '%s'" % [kind, id]
	return ""


static func _want_inventory(want: Array, v: Variant) -> void:
	var inv: Dictionary = _dict_of(v)
	for s: Variant in _list_of(inv.get("slots")):
		if s is Array and not (s as Array).is_empty():
			want.append([&"solid", (s as Array)[0]])
	for item: Variant in _dict_of(inv.get("limits")):
		want.append([&"item", item])


static func _dict_of(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _list_of(v: Variant) -> Array:
	return v if v is Array else []


# --- commands ---------------------------------------------------------------------------------

func _place(cmd: Dictionary) -> Dictionary:
	var def_v: Variant = _f_name(cmd, "def")
	if def_v == null:
		return _bad("def")
	var origin_v: Variant = Grid.cell_from(cmd.get("origin"))
	if origin_v == null:
		return _bad("origin")
	var rot_v: Variant = _f_int(cmd, "rotation")
	if rot_v == null:
		return _bad("rotation")
	var def_id: StringName = def_v
	var origin: Vector2i = origin_v
	var rotation: int = rot_v
	var err: StringName = check_place(def_id, origin, rotation)
	if err == Cmd.NEEDS_STAGE:
		var refused: Dictionary = _fail(err)
		refused["stage"] = data.machine(def_id).requires_stage
		return refused
	if err == Cmd.FLUID_MIX:
		return _mix_fail(pipes.mix_fluids(self, data.machine(def_id), origin, rotation))
	if err != Cmd.NO_ERROR:
		return _fail(err)
	var def: GameData.MachineDef = data.machine(def_id)
	var id: int = _add_entity(def_id, origin, rotation, false)
	world.occupy(id, def, origin, rotation)
	var packed: bool = data.is_packed_machine(def_id) and backpack.count(def_id) > 0
	if options["free_build"] or packed:
		if not options["free_build"]:
			backpack.remove(def_id, 1)
		_build(id)
		return _ok({"id": id, "built": true, "moved": {}})
	blueprints.create(id, def.cost)
	events.add(Events.BLUEPRINT_PLACED, {"id": id, "def": def_id, "origin": origin, "rotation": rotation, "needed": def.cost.duplicate()})
	var moved: Dictionary = _fill_from_backpack(id)
	_finish_blueprints()
	return _ok({"id": id, "built": _is_built(id), "moved": moved})


func _remove(cmd: Dictionary) -> Dictionary:
	var id_v: Variant = _f_int(cmd, "id")
	if id_v == null:
		return _bad("id")
	var id: int = id_v
	if not _entities.has(id):
		return _fail(Cmd.UNKNOWN_ENTITY)
	var def: GameData.MachineDef = _def_of(id)
	if def.fixed:
		return _fail(Cmd.FIXED)
	var back: Dictionary
	if not _is_built(id):
		back = blueprints.delivered(id)
	else:
		back = _sum([def.cost, machines.contents(id), belts.contents(id), inserters.contents(id)])
	if not backpack.can_fit_all(back):
		return _fail(Cmd.BACKPACK_FULL)
	if _is_built(id):
		goals.on_removed(self, id)
		research.on_removed(self, id)
		power.on_removed(self, id)
		pipes.on_removed(self, id)
		inserters.on_removed(self, id)
		belts.on_removed(self, id)
		machines.on_removed(self, id)
	else:
		blueprints.remove(id)
	world.vacate(id)
	_entities.erase(id)
	_defs.erase(id)
	backpack.add_all(back)
	events.add(Events.REMOVED, {"id": id, "def": def.id, "returned": back})
	return _ok({"returned": back})


func _rotate(cmd: Dictionary) -> Dictionary:
	var id_v: Variant = _f_int(cmd, "id")
	if id_v == null:
		return _bad("id")
	var id: int = id_v
	if not _entities.has(id):
		return _fail(Cmd.UNKNOWN_ENTITY)
	var def: GameData.MachineDef = _def_of(id)
	if def.fixed:
		return _fail(Cmd.FIXED)
	var e: Dictionary = _entities[id]
	var origin: Vector2i = e["origin"]
	var rotation: int = (int(e["rotation"]) + 1) % 4
	var err: StringName = world.check_place(def, origin, rotation, id)
	if err == Cmd.NO_ERROR and _is_built(id):
		var mix: Array[StringName] = pipes.mix_fluids(self, def, origin, rotation, id)
		if not mix.is_empty():
			return _mix_fail(mix)
	if err != Cmd.NO_ERROR:
		return _fail(err)
	world.vacate(id)
	world.occupy(id, def, origin, rotation)
	e["rotation"] = rotation
	if _is_built(id):
		machines.on_rotated(self, id)
		belts.on_rotated(self, id)
		inserters.on_rotated(self, id)
		pipes.on_rotated(self, id)
		power.on_rotated(self, id)
	events.add(Events.ROTATED, {"id": id, "rotation": rotation})
	return _ok({"rotation": rotation})


func _set_recipe(cmd: Dictionary) -> Dictionary:
	var id_v: Variant = _f_int(cmd, "id")
	if id_v == null:
		return _bad("id")
	var rec_v: Variant = _f_name(cmd, "recipe")
	if rec_v == null:
		return _bad("recipe")
	var id: int = id_v
	var recipe_id: StringName = rec_v
	if not _entities.has(id):
		return _fail(Cmd.UNKNOWN_ENTITY)
	if not _is_built(id):
		return _fail(Cmd.NOT_BUILT)
	var def: GameData.MachineDef = _def_of(id)
	if def.kind != &"crafter" or def.recipe_mode != &"pick":
		return _fail(Cmd.NO_RECIPE_CHOICE)
	var r: GameData.RecipeDef = data.recipe(recipe_id)
	if r == null:
		return _fail(Cmd.UNKNOWN_RECIPE)
	if not def.crafts.has(r.category):
		return _fail(Cmd.WRONG_MACHINE)
	if not is_recipe_unlocked(recipe_id):
		return _fail(Cmd.LOCKED)
	if machines.recipe_of(id) == recipe_id:
		return _ok({"returned": {}})
	var mix: Array[StringName] = pipes.recipe_mix_fluids(self, id, recipe_id)
	if not mix.is_empty():
		return _mix_fail(mix)
	var back: Dictionary = machines.contents(id)
	if not backpack.can_fit_all(back):
		return _fail(Cmd.BACKPACK_FULL)
	machines.set_recipe(self, id, recipe_id)
	backpack.add_all(back)
	events.add(Events.RECIPE_SET, {"id": id, "recipe": recipe_id, "returned": back})
	return _ok({"returned": back})


func _put(cmd: Dictionary) -> Dictionary:
	var fields: Variant = _id_item_count(cmd)
	if fields is Dictionary and (fields as Dictionary).has("ok"):
		return fields
	var f: Array = fields
	var id: int = f[0]
	var item: StringName = f[1]
	var count: int = f[2]
	var have: int = backpack.count(item)
	if have == 0:
		return _fail(Cmd.MISSING_ITEMS)
	var n: int = mini(count, have)
	var k: int = 0
	if not _is_built(id):
		k = mini(n, blueprints.accepts(id, item))
		if k <= 0:
			return _fail(Cmd.NOT_ACCEPTED)
		backpack.remove(item, k)
		_deliver(id, item, k)
	else:
		k = mini(n, machines.accepts(self, id, item, true))
		if k <= 0:
			return _fail(Cmd.NOT_ACCEPTED)
		k = machines.insert(self, id, item, k, true)
		backpack.remove(item, k)
	return _ok({"moved": k})


func _take(cmd: Dictionary) -> Dictionary:
	var fields: Variant = _id_item_count(cmd)
	if fields is Dictionary and (fields as Dictionary).has("ok"):
		return fields
	var f: Array = fields
	var id: int = f[0]
	var item: StringName = f[1]
	var count: int = f[2]
	var have: int = 0
	if _is_built(id):
		have = int(machines.takeable(id, true).get(item, 0))
	if have == 0:
		return _fail(Cmd.NOTHING_TO_TAKE)
	var k: int = mini(mini(count, have), backpack.room_for(item))
	if k <= 0:
		return _fail(Cmd.BACKPACK_FULL)
	k = machines.take(self, id, item, k, true)
	backpack.add(item, k)
	return _ok({"moved": k})


func _contribute(cmd: Dictionary) -> Dictionary:
	var id_v: Variant = _f_int(cmd, "id")
	if id_v == null:
		return _bad("id")
	var id: int = id_v
	if not _entities.has(id):
		return _fail(Cmd.UNKNOWN_ENTITY)
	if _is_built(id):
		return _fail(Cmd.NOT_BLUEPRINT)
	var moved: Dictionary = _fill_from_backpack(id)
	if moved.is_empty():
		return _fail(Cmd.NOTHING_NEEDED)
	_finish_blueprints()
	return _ok({"moved": moved, "built": _is_built(id)})


func _mine(cmd: Dictionary) -> Dictionary:
	var cell_v: Variant = Grid.cell_from(cmd.get("cell"))
	if cell_v == null:
		return _bad("cell")
	var err: StringName = hands.start_mining(self, cell_v)
	return _ok() if err == Cmd.NO_ERROR else _fail(err)


func _craft(cmd: Dictionary) -> Dictionary:
	var rec_v: Variant = _f_name(cmd, "recipe")
	if rec_v == null:
		return _bad("recipe")
	var count_v: Variant = _f_int(cmd, "count")
	if count_v == null:
		return _bad("count")
	var r: Dictionary = hands.queue(self, rec_v, count_v)
	if r["error"] != Cmd.NO_ERROR:
		return _fail(r["error"])
	return _ok({"index": r["index"]})


func _cancel_craft(cmd: Dictionary) -> Dictionary:
	var index_v: Variant = _f_int(cmd, "index")
	if index_v == null:
		return _bad("index")
	var r: Dictionary = hands.cancel(self, index_v)
	if r["error"] != Cmd.NO_ERROR:
		return _fail(r["error"])
	return _ok({"returned": r["returned"]})


func _research(cmd: Dictionary) -> Dictionary:
	var t: Variant = cmd.get("tech")
	if not (t is String or t is StringName):
		return _bad("tech")
	var tech: StringName = StringName(str(t))
	if tech != &"" and data.tech(tech) == null:
		return _fail(Cmd.UNKNOWN_TECH)
	var err: StringName = research.pick(self, tech)
	return _ok() if err == Cmd.NO_ERROR else _fail(err)


func _refill() -> Dictionary:
	var r: Dictionary = survival.refill(self)
	if r["error"] != Cmd.NO_ERROR:
		return _fail(r["error"])
	return _ok({"air_s": r["air_s"], "water_s": r["water_s"]})


func _set_survival(cmd: Dictionary) -> Dictionary:
	var any: bool = false
	for m: StringName in METERS:
		if cmd.has(m):
			if not cmd[m] is bool:
				return _bad(String(m))
			any = true
	if not any:
		return _bad("air")
	for m: StringName in METERS:
		if cmd.has(m):
			survival.set_enabled(self, m, cmd[m])
	events.add(Events.SURVIVAL_SET, {"air": survival.is_enabled(&"air"), "water": survival.is_enabled(&"water"), "food": survival.is_enabled(&"food")})
	return _ok()


func _set_pack_position(cmd: Dictionary) -> Dictionary:
	var pack_v: Variant = _f_int(cmd, "pack")
	if pack_v == null:
		return _bad("pack")
	var pos: Variant = cmd.get("position")
	if not pos is Array:
		return _bad("position")
	var err: StringName = survival.set_pack_position(pack_v, pos)
	return _ok() if err == Cmd.NO_ERROR else _fail(err)


func _recover_pack(cmd: Dictionary) -> Dictionary:
	var pack_v: Variant = _f_int(cmd, "pack")
	if pack_v == null:
		return _bad("pack")
	var r: Dictionary = survival.recover(self, pack_v)
	if r["error"] != Cmd.NO_ERROR:
		return _fail(r["error"])
	return _ok({"moved": r["moved"], "emptied": r["emptied"]})


# --- helpers ----------------------------------------------------------------------------------

func _set_options(opts: Dictionary) -> bool:
	for key: Variant in opts:
		if not OPTION_KEYS.has(str(key)) or not opts[key] is bool:
			push_error("Sim: unknown option or non-bool value: %s" % key)
			return false
		options[str(key)] = opts[key]
	return true


func _add_entity(def_id: StringName, origin: Vector2i, rotation: int, built: bool) -> int:
	var id: int = _next_id
	_next_id += 1
	_entities[id] = {"id": id, "def": def_id, "origin": origin, "rotation": rotation, "built": built}
	_defs[id] = data.machine(def_id)
	return id


func _sorted_ids() -> Array[int]:
	var out: Array[int] = []
	for k: Variant in _entities:
		out.append(int(k))
	out.sort()
	return out


func _is_built(id: int) -> bool:
	var e: Variant = _entities.get(id)
	return e != null and bool((e as Dictionary)["built"])


func _def_of(id: int) -> GameData.MachineDef:
	return _defs.get(id)


func _notify_built(id: int) -> void:
	machines.on_built(self, id)
	belts.on_built(self, id)
	inserters.on_built(self, id)
	pipes.on_built(self, id)
	power.on_built(self, id)
	research.on_built(self, id)
	goals.on_built(self, id)


func _build(id: int) -> void:
	if blueprints.has(id):
		blueprints.remove(id)
	var e: Dictionary = _entities[id]
	e["built"] = true
	_notify_built(id)
	events.add(Events.BUILT, {"id": id, "def": e["def"], "origin": e["origin"], "rotation": e["rotation"]})


## Builds every complete blueprint, ascending id, unless the pipe check refuses it now; such a
## blueprint waits, full, and is tried again at the next call.
func _finish_blueprints() -> void:
	for id: int in blueprints.ids():
		if not blueprints.is_complete(id):
			continue
		if _blueprint_block(id) != Cmd.NO_ERROR:
			continue
		_build(id)


## The error that keeps blueprint `id` from being built once complete, or &"".
func _blueprint_block(id: int) -> StringName:
	var e: Dictionary = _entities[id]
	return pipes.check_place(self, _def_of(id), e["origin"], e["rotation"], id)


func _deliver(id: int, item: StringName, count: int) -> int:
	var k: int = blueprints.deliver(id, item, count)
	if k > 0:
		events.add(Events.BLUEPRINT_PROGRESS, {"id": id, "item": item, "count": k,
			"delivered": blueprints.delivered(id), "missing": blueprints.missing(id)})
	return k


## Moves every missing part the backpack holds into blueprint `id`, in cost order. Returns what
## moved, part id to count.
func _fill_from_backpack(id: int) -> Dictionary:
	var moved: Dictionary = {}
	var need: Dictionary = blueprints.missing(id)
	for key: Variant in need:
		var item: StringName = StringName(key)
		var k: int = mini(int(need[key]), backpack.count(item))
		if k <= 0:
			continue
		backpack.remove(item, k)
		_deliver(id, item, k)
		moved[item] = k
	return moved


static func _sum(parts: Array) -> Dictionary:
	var out: Dictionary = {}
	for p: Variant in parts:
		var pd: Dictionary = p
		for key: Variant in pd:
			var k: StringName = StringName(key)
			out[k] = int(out.get(k, 0)) + int(pd[key])
	return out


## [id, item, count] for put and take, or a failed result.
func _id_item_count(cmd: Dictionary) -> Variant:
	var id_v: Variant = _f_int(cmd, "id")
	if id_v == null:
		return _bad("id")
	var item_v: Variant = _f_name(cmd, "item")
	if item_v == null:
		return _bad("item")
	var count_v: Variant = _f_int(cmd, "count")
	if count_v == null:
		return _bad("count")
	if not _entities.has(int(id_v)):
		return _fail(Cmd.UNKNOWN_ENTITY)
	if data.item(item_v) == null:
		return _fail(Cmd.UNKNOWN_ITEM)
	if int(count_v) < 1:
		return _fail(Cmd.BAD_COUNT)
	return [int(id_v), item_v, int(count_v)]


static func _f_int(cmd: Dictionary, key: String) -> Variant:
	var v: Variant = cmd.get(key)
	if Grid.is_whole(v):
		return int(v)
	return null


static func _f_name(cmd: Dictionary, key: String) -> Variant:
	var v: Variant = cmd.get(key)
	if (v is String or v is StringName) and str(v) != "":
		return StringName(str(v))
	return null


static func _ok(extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"ok": true, "error": Cmd.NO_ERROR}
	r.merge(extra)
	return r


static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "error": code}


## A fluid_mix refusal naming the fluids that would meet, ascending.
static func _mix_fail(fluids: Array[StringName]) -> Dictionary:
	return {"ok": false, "error": Cmd.FLUID_MIX, "fluids": fluids}


static func _bad(field: String) -> Dictionary:
	return {"ok": false, "error": Cmd.BAD_FIELD, "field": field}
