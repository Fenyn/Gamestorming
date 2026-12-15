class_name PowerNet
extends RefCounted
## Power networks: poles linked by distance, generators, batteries and consumers on each, and the
## satisfaction ratio every consumer runs at. Rules: design sections 7 and 8 (lander, solar, wind,
## battery) and 4.3 (the solar drop at Clouds). Contract: docs/contracts.md 5.6.
## Owner: wave 1, engineer C (power).
##
## Model: two poles link when the squared distance between their cells is at most
## def.link_radius squared; linked poles form one network, whose id is its lowest pole id. An
## entity joins the network of the lowest-id pole that has one of its cells within that pole's
## supply_radius (squared centre distance at most supply_radius squared). Each tick, per network:
## generation = sum of generator output (solar: supply_kw * sun_factor * modifier("solar_factor", 1);
## wind: min(kw_per_kpa * Pressure, max_kw); constant and lander: supply_kw); demand = sum over
## the built consumers on it of power_kw when working, power_kw * rules.idle_power_share when idle.
## Working is read at the start of the tick from Machine.wants_power, Inserter.wants_power or
## Research.wants_power; a consumer kind none of them answers for always counts as working.
## Surplus charges batteries and shortfall drains them, each up to rate_kw and its capacity;
## satisfaction = min(1, (generation + discharge) / demand), or 1 when demand is 0.
##
## Invariants: 0 <= satisfaction <= 1; 0 <= stored_kj <= capacity_kj; a battery never moves more
## than rate_kw / 20 kJ in one tick; an entity is on at most one network.

## Set true when this file meets its contract. tests/integration/test_power_net.gd then runs.
const READY: bool = true

## Pole id to its footprint cells.
var _pole_cells: Dictionary = {}
## Pole id to the id of its network (the lowest pole id in its component).
var _pole_net: Dictionary = {}
## Every linked pair of poles as (lower id, higher id), ascending; rebuilt with _pole_net.
var _links: Array[Vector2i] = []
## Pole id to its squared link radius and squared supply radius. Two poles link within the smaller.
var _link_r2: Dictionary = {}
var _supply_r2: Dictionary = {}
## Registered non-pole entity id to its footprint cells.
var _cells: Dictionary = {}
## Registered non-pole entity id to the lowest-id pole that reaches it, or 0.
var _pole_of: Dictionary = {}
## Battery id to kJ stored.
var _stored: Dictionary = {}
## Entity id to kW given (negative while a battery charges), from the last solve.
var _supply: Dictionary = {}
## Network id to {supply, demand, satisfaction}, from the last solve.
var _solved: Dictionary = {}

## The members on a network, ascending id, with their defs, the index of their network in
## _net_ids and which module says whether they work (Q_*). Rebuilt by solve after any change.
var _dirty: bool = true
var _net_ids: Array[int] = []
var _m_ids: Array[int] = []
var _m_defs: Array[GameData.MachineDef] = []
var _m_net: PackedInt32Array = PackedInt32Array()
var _m_query: PackedInt32Array = PackedInt32Array()
## Per index of _net_ids: battery ids ascending.
var _net_batteries: Array[Array] = []
var _gen: PackedFloat64Array = PackedFloat64Array()
var _demand: PackedFloat64Array = PackedFloat64Array()

const Q_NONE: int = 0
const Q_ALWAYS: int = 1
const Q_MACHINE: int = 2
const Q_INSERTER: int = 3
const Q_LAB: int = 4


## Registers `id` when its def is a pole, a generator, a battery, the lander, or has power_kw > 0,
## and relinks the networks it touches. Emits no event. Also called for every built entity when a
## save loads, before load_state.
func on_built(sim: Sim, id: int) -> void:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null:
		return
	var cells: Array[Vector2i] = _cells_of(sim, id, def)
	_dirty = true
	if def.kind == &"pole":
		_pole_cells[id] = cells
		_link_r2[id] = def.link_radius * def.link_radius
		_supply_r2[id] = def.supply_radius * def.supply_radius
		_relink_poles()
		for member: Variant in _cells:
			var current: int = int(_pole_of[member])
			if (current == 0 or id < current) and float(_nearest_d2(cells, _cells[member])) <= float(_supply_r2[id]):
				_pole_of[member] = id
		return
	if not _is_member(def):
		return
	_cells[id] = cells
	_pole_of[id] = 0
	_assign(sim, id)
	if def.kind == &"battery":
		_stored[id] = 0.0


## Forgets `id` and relinks. A removed battery's charge is lost.
func on_removed(sim: Sim, id: int) -> void:
	_stored.erase(id)
	_supply.erase(id)
	_dirty = true
	if _cells.has(id):
		_cells.erase(id)
		_pole_of.erase(id)
		return
	if not _pole_cells.has(id):
		return
	_pole_cells.erase(id)
	_link_r2.erase(id)
	_supply_r2.erase(id)
	_relink_poles()
	for member: int in _sorted_keys(_cells):
		if int(_pole_of[member]) == id:
			_assign(sim, member)


func on_rotated(sim: Sim, id: int) -> void:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null:
		return
	_dirty = true
	if _pole_cells.has(id):
		_pole_cells[id] = _cells_of(sim, id, def)
		_relink_poles()
		for member: int in _sorted_keys(_cells):
			_assign(sim, member)
	elif _cells.has(id):
		_cells[id] = _cells_of(sim, id, def)
		_assign(sim, id)


## Works out generation, demand, battery flow and satisfaction for every network, for this tick.
func solve(sim: Sim) -> void:
	var tps: float = float(GameData.TICKS_PER_SECOND)
	var fresh: bool = _dirty
	if _dirty:
		_rebuild(sim)
		_supply.clear()
		_solved.clear()
	var share: float = sim.data.rules.idle_power_share
	var machines: Machine = sim.machines
	var inserters: Inserter = sim.inserters
	var research: Research = sim.research
	_gen.fill(0.0)
	_demand.fill(0.0)
	for i: int in range(_m_ids.size()):
		var id: int = _m_ids[i]
		var def: GameData.MachineDef = _m_defs[i]
		var ix: int = _m_net[i]
		var kw: float = 0.0
		var q: int = _m_query[i]
		if def.kind == &"lander" or def.kind == &"generator":
			kw = _generation(sim, def)
			_gen[ix] += kw
		_supply[id] = kw
		if q == Q_NONE:
			continue
		var works: bool = true
		if share < 1.0:
			if q == Q_MACHINE:
				works = machines.wants_power(sim, id)
			elif q == Q_INSERTER:
				works = inserters.wants_power(id)
			elif q == Q_LAB:
				works = research.wants_power(sim, id)
		_demand[ix] += def.power_kw if works else def.power_kw * share
	for ix: int in range(_net_ids.size()):
		var net: int = _net_ids[ix]
		var g: float = _gen[ix]
		var d: float = _demand[ix]
		var given: float = 0.0
		var surplus: float = g - d
		for b: int in _net_batteries[ix]:
			var def: GameData.MachineDef = sim.def_of(b)
			var stored: float = _stored[b]
			if surplus > 0.0:
				var kw: float = minf(minf(def.rate_kw, surplus), (def.capacity_kj - stored) * tps)
				kw = maxf(kw, 0.0)
				_stored[b] = minf(stored + kw / tps, def.capacity_kj)
				_supply[b] = -kw
				surplus -= kw
			elif surplus < 0.0:
				var kw: float = minf(minf(def.rate_kw, -surplus), stored * tps)
				kw = maxf(kw, 0.0)
				_stored[b] = maxf(stored - kw / tps, 0.0)
				_supply[b] = kw
				surplus += kw
				given += kw
			else:
				_supply[b] = 0.0
		var sat: float = 1.0
		if d > 0.0:
			sat = minf(1.0, (g + given) / d)
		if fresh:
			_solved[net] = {"supply": g, "demand": d, "satisfaction": sat}
		else:
			var row: Dictionary = _solved[net]
			row["supply"] = g
			row["demand"] = d
			row["satisfaction"] = sat


## The satisfaction of the network `id` is on, from the last solve; 0 when it is on none. Modules
## call Sim.satisfaction(id), which also honours the free_power option.
func satisfaction(id: int) -> float:
	var net: int = network_of(id)
	if net == 0 or not _solved.has(net):
		return 0.0
	return float((_solved[net] as Dictionary)["satisfaction"])


## The network id of `id`, or 0.
func network_of(id: int) -> int:
	if _pole_cells.has(id):
		return int(_pole_net[id])
	var pole: int = int(_pole_of.get(id, 0))
	if pole == 0:
		return 0
	return int(_pole_net[pole])


## The network a machine of `def` would be on if it were built at `origin`, `rotation` now, by the
## rule in the header, numbered as network_of numbers them, or 0. A member joins the network of the
## lowest-id pole with one of its cells in supply reach. A pole gives the lowest network id among
## the poles it would link to, which is the id the joined network keeps, or 0 when it would start a
## new network. 0 for a null def or one with no power role. Reads state only and does not check the
## placement.
func network_at(def: GameData.MachineDef, origin: Vector2i, rotation: int) -> int:
	if def == null:
		return 0
	if def.kind == &"pole":
		var best: int = 0
		for pole: int in links_at(def, origin, rotation):
			var net: int = int(_pole_net[pole])
			if best == 0 or net < best:
				best = net
		return best
	if not _is_member(def):
		return 0
	var cells: Array[Vector2i] = Grid.footprint(def.size, origin, rotation)
	for pole: int in _sorted_keys(_pole_cells):
		if float(_nearest_d2(_pole_cells[pole], cells)) <= float(_supply_r2[pole]):
			return int(_pole_net[pole])
	return 0


## Every pair of built poles linked now, as Vector2i(lower id, higher id), each pair once,
## ascending. A copy of the list the last relink made.
func pole_links() -> Array[Vector2i]:
	return _links.duplicate()


## The ids of the built poles a pole of `def` built at `origin`, `rotation` would link to,
## ascending: those whose nearest cells are within the smaller of the two link radii (squared
## distance between cell centres). [] for a null def or one that is not a pole. Reads state only and
## does not check the placement.
func links_at(def: GameData.MachineDef, origin: Vector2i, rotation: int) -> Array[int]:
	var out: Array[int] = []
	if def == null or def.kind != &"pole":
		return out
	var cells: Array[Vector2i] = Grid.footprint(def.size, origin, rotation)
	var own: float = def.link_radius * def.link_radius
	for pole: int in _sorted_keys(_pole_cells):
		if float(_nearest_d2(cells, _pole_cells[pole])) <= minf(own, float(_link_r2[pole])):
			out.append(pole)
	return out


## kW a generator gave (or a battery discharged, negative while charging) in the last solve.
func supply_kw(id: int) -> float:
	return float(_supply.get(id, 0.0))


## kW generator or lander `id` makes now, by the generation rule in the header, on a network or not.
## 0 for anything else.
func output_kw(sim: Sim, id: int) -> float:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null:
		return 0.0
	return _generation(sim, def)


## kJ stored in battery `id`.
func stored_kj(id: int) -> float:
	return float(_stored.get(id, 0.0))


## One row per network, ascending id: `{id, poles (Array[int]), members (Array[int]), supply_kw,
## demand_kw, satisfaction, stored_kj, capacity_kj}`. supply_kw is generation before batteries.
func networks(sim: Sim) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var by_net: Dictionary = {}
	for net: int in _network_ids():
		by_net[net] = {"id": net, "poles": [] as Array[int], "members": [] as Array[int], "supply_kw": 0.0,
			"demand_kw": 0.0, "satisfaction": 0.0, "stored_kj": 0.0, "capacity_kj": 0.0}
	for pole: int in _sorted_keys(_pole_cells):
		var poles: Array[int] = (by_net[int(_pole_net[pole])] as Dictionary)["poles"]
		poles.append(pole)
	for id: int in _sorted_keys(_cells):
		var pole: int = int(_pole_of[id])
		if pole == 0:
			continue
		var row: Dictionary = by_net[int(_pole_net[pole])]
		var members: Array[int] = row["members"]
		members.append(id)
		var def: GameData.MachineDef = sim.def_of(id)
		if def != null and def.kind == &"battery":
			row["stored_kj"] = float(row["stored_kj"]) + float(_stored[id])
			row["capacity_kj"] = float(row["capacity_kj"]) + def.capacity_kj
	for net: int in _network_ids():
		var row: Dictionary = by_net[net]
		if _solved.has(net):
			var s: Dictionary = _solved[net]
			row["supply_kw"] = s["supply"]
			row["demand_kw"] = s["demand"]
			row["satisfaction"] = s["satisfaction"]
		rows.append(row)
	return rows


## JSON-safe state. load_state(sim, save_state()) after the same on_built calls restores it exactly.
func save_state() -> Dictionary:
	var stored: Dictionary = {}
	for id: int in _sorted_keys(_stored):
		stored[str(id)] = _stored[id]
	var supply: Dictionary = {}
	for id: int in _sorted_keys(_supply):
		supply[str(id)] = _supply[id]
	var solved: Dictionary = {}
	for net: int in _sorted_keys(_solved):
		solved[str(net)] = (_solved[net] as Dictionary).duplicate()
	return {"stored": stored, "supply": supply, "solved": solved}


func load_state(sim: Sim, d: Dictionary) -> void:
	_dirty = true
	_stored.clear()
	_supply.clear()
	_solved.clear()
	var stored: Dictionary = d.get("stored", {})
	for key: Variant in stored:
		if _cells.has(int(str(key))):
			_stored[int(str(key))] = float(stored[key])
	var supply: Dictionary = d.get("supply", {})
	for key: Variant in supply:
		_supply[int(str(key))] = float(supply[key])
	var solved: Dictionary = d.get("solved", {})
	for key: Variant in solved:
		var s: Dictionary = solved[key]
		_solved[int(str(key))] = {"supply": float(s["supply"]), "demand": float(s["demand"]), "satisfaction": float(s["satisfaction"])}


func _cells_of(sim: Sim, id: int, def: GameData.MachineDef) -> Array[Vector2i]:
	return Grid.footprint(def.size, sim.origin_of(id), sim.rotation_of(id))


func _rebuild(sim: Sim) -> void:
	_dirty = false
	_net_ids = _network_ids()
	var index: Dictionary = {}
	for ix: int in range(_net_ids.size()):
		index[_net_ids[ix]] = ix
	_m_ids = []
	_m_defs = []
	_m_net = PackedInt32Array()
	_m_query = PackedInt32Array()
	_net_batteries = []
	for ix: int in range(_net_ids.size()):
		_net_batteries.append([])
	for id: int in _sorted_keys(_cells):
		var pole: int = int(_pole_of[id])
		if pole == 0:
			continue
		var def: GameData.MachineDef = sim.def_of(id)
		var ix: int = int(index[int(_pole_net[pole])])
		_m_ids.append(id)
		_m_defs.append(def)
		_m_net.append(ix)
		_m_query.append(_query_of(def))
		if def.kind == &"battery":
			_net_batteries[ix].append(id)
	_gen.resize(_net_ids.size())
	_demand.resize(_net_ids.size())


## Q_NONE for an entity that draws nothing (generator, battery, lander), else the module that says
## whether it works, or Q_ALWAYS when none does.
static func _query_of(def: GameData.MachineDef) -> int:
	if def.power_kw <= 0.0:
		return Q_NONE
	match def.kind:
		&"lab":
			return Q_LAB
		&"inserter":
			return Q_INSERTER
		&"drill", &"crafter", &"terraformer", &"sampler", &"pump":
			return Q_MACHINE
	return Q_ALWAYS


static func _is_member(def: GameData.MachineDef) -> bool:
	return def.kind == &"generator" or def.kind == &"battery" or def.kind == &"lander" or def.power_kw > 0.0


func _generation(sim: Sim, def: GameData.MachineDef) -> float:
	match def.kind:
		&"lander":
			return def.supply_kw
		&"generator":
			match def.source:
				&"solar":
					return def.supply_kw * sim.planet.sun_factor() * sim.planet.modifier(&"solar_factor", 1.0)
				&"wind":
					return minf(def.kw_per_kpa * sim.planet.pressure(), def.max_kw)
				_:
					return def.supply_kw
	return 0.0


func _assign(sim: Sim, id: int) -> void:
	var cells: Array[Vector2i] = _cells[id]
	_pole_of[id] = 0
	for pole: int in _sorted_keys(_pole_cells):
		if float(_nearest_d2(_pole_cells[pole], cells)) <= float(_supply_r2[pole]):
			_pole_of[id] = pole
			return


## The linked pairs and the components of the pole graph; each pole's net id is the lowest pole id
## in its component.
func _relink_poles() -> void:
	_pole_net.clear()
	_links = []
	var poles: Array[int] = _sorted_keys(_pole_cells)
	var near: Dictionary = {}
	for i: int in range(poles.size()):
		var a: int = poles[i]
		for j: int in range(i + 1, poles.size()):
			var b: int = poles[j]
			if float(_nearest_d2(_pole_cells[a], _pole_cells[b])) <= _link_d2(a, b):
				_links.append(Vector2i(a, b))
				if not near.has(a):
					near[a] = []
				if not near.has(b):
					near[b] = []
				(near[a] as Array).append(b)
				(near[b] as Array).append(a)
	for start: int in poles:
		if _pole_net.has(start):
			continue
		_pole_net[start] = start
		var queue: Array[int] = [start]
		while not queue.is_empty():
			var at: int = queue.pop_back()
			for other: Variant in near.get(at, []):
				if not _pole_net.has(other):
					_pole_net[other] = start
					queue.append(int(other))


func _link_d2(a: int, b: int) -> float:
	return minf(float(_link_r2[a]), float(_link_r2[b]))


func _network_ids() -> Array[int]:
	var out: Array[int] = []
	for pole: int in _sorted_keys(_pole_net):
		var net: int = _pole_net[pole]
		if not out.has(net):
			out.append(net)
	out.sort()
	return out


static func _nearest_d2(a: Array[Vector2i], b: Array[Vector2i]) -> int:
	var best: int = -1
	for cell: Vector2i in a:
		var d: int = Grid.nearest_dist2(b, cell)
		if best < 0 or d < best:
			best = d
	return best


static func _sorted_keys(d: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for k: Variant in d:
		out.append(int(k))
	out.sort()
	return out
