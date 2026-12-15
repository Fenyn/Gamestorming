class_name PipeNet
extends RefCounted
## Pooled fluid networks of pipes, tanks and machine fluid ports. Rules: design section 7 (one
## fluid per network, pipe 10 and tank 1,000 units, push while room, pull while stock, mixing
## refused). Contract: docs/contracts.md 5.7. Owner: wave 2, builder D.
##
## Model: a pipe connects to its four neighbours, a tank on every edge cell; a machine fluid port
## connects to the pipe or tank on its outside cell. Connected pipes and tanks with the ports that
## reach them form one network with one pooled amount and a capacity equal to the sum of their
## capacities. A network's fluid is set by the first fluid that enters and clears when it empties.
## Each tick, in ascending network id: every out port (ascending machine id) pushes
## min(Machine.fluid_amount, room) of its fluid when the fluid matches or the network is empty;
## then the machines with an in port for the network's fluid share its stock. A machine counts
## once however many of its ports reach the network, and its claim is Machine.fluid_room. When the
## claims fit in the stock, each takes its claim. Otherwise the split is max-min fair: in passes
## over the claims in ascending id, a claim no bigger than an equal share of what is left (worked
## out at the start of the pass) is filled, until a pass fills none or one claim is left; the rest
## get an equal share of what is then left. Filled claims are paid first in ascending id, then the
## shares in ascending id, and the last share takes whatever the network still holds, so the
## network ends at exactly 0.
##
## Invariants: a network holds one fluid or none; 0 <= amount <= capacity; fluid moves only
## between machine buffers and networks, and is lost only with a removed pipe or tank. No machine
## with room gets less than another on the same network unless it is full.

## Set true when this file meets its contract. tests/integration/test_pipe_net.gd then runs.
const READY: bool = true

## Pipe or tank id to {cells: Array[Vector2i], cap: float}.
var _nodes: Dictionary = {}
## Cell to the pipe or tank id on it.
var _cell_node: Dictionary = {}
## Pipe or tank id to its network id.
var _net_of: Dictionary = {}
## Network id to {fluid: StringName, amount: float, cap: float, members: Array[int]}.
var _nets: Dictionary = {}
## Machine id to its fluid ports at rotation: Array of {outside: Vector2i, dir: StringName}, in
## def order (the same index as Machine.fluid_ports).
var _ports: Dictionary = {}
## Fluid id to true for each network fluid that reached a lander in port for it on the last tick,
## with more than 0 of it after the out ports pushed. Not saved: tick clears it before anything
## reads it.
var _lander_fed: Dictionary = {}


## &"fluid_mix" when building `def` at `origin`, `rotation` would join networks (or ports) that
## hold or carry different fluids; &"" otherwise. `ignore_id` is the entity being built or rotated.
## Changes nothing.
func check_place(sim: Sim, def: GameData.MachineDef, origin: Vector2i, rotation: int, ignore_id: int = 0) -> StringName:
	return Cmd.FLUID_MIX if not mix_fluids(sim, def, origin, rotation, ignore_id).is_empty() else &""


## The fluids that make check_place refuse, in ascending id order: those held by, or carried by the
## ports of, the network that would mix (for a pipe or tank, every network it joins and every port
## onto its cells). Empty when check_place would accept.
func mix_fluids(sim: Sim, def: GameData.MachineDef, origin: Vector2i, rotation: int, ignore_id: int = 0) -> Array[StringName]:
	var is_node: bool = def.kind == &"pipe" or def.kind == &"tank"
	if is_node:
		var cells: Array[Vector2i] = Grid.footprint(def.size, origin, rotation)
		var fluids: Dictionary = {}
		var touched: Dictionary = {}
		for cell: Vector2i in cells:
			for d: Vector2i in Grid.DIRS:
				var node: int = int(_cell_node.get(cell + d, 0))
				if node == 0 or node == ignore_id:
					continue
				touched[int(_net_of[node])] = true
		for net: int in _sorted_keys(touched):
			for f: StringName in _carried(sim, net, ignore_id):
				fluids[f] = true
		for mid: int in _sorted_keys(_ports):
			if mid == ignore_id:
				continue
			var plist: Array = _ports[mid]
			var resolved: Array[Dictionary] = sim.machines.fluid_ports(sim, mid)
			for i: int in range(plist.size()):
				var f: StringName = _resolved_fluid(resolved, i)
				if f != &"" and cells.has((plist[i] as Dictionary)["outside"]):
					fluids[f] = true
		if fluids.size() > 1:
			return _sorted_fluids(fluids)
		return []
	if def.fluid_ports.is_empty():
		return []
	var placed: Array[Dictionary] = Grid.place_ports(def.fluid_ports, def.size, origin, rotation)
	var actual: Array[Dictionary] = []
	if ignore_id != 0 and sim.machines.has(ignore_id):
		actual = sim.machines.fluid_ports(sim, ignore_id)
	var outsides: Array[Vector2i] = []
	var fluids: Array[StringName] = []
	for i: int in range(placed.size()):
		var p: Dictionary = placed[i]
		outsides.append(p["outside"])
		fluids.append(_resolved_fluid(actual, i) if not actual.is_empty() else _def_fluid(sim, def, p))
	return _ports_mix(sim, outsides, fluids, ignore_id)


## &"fluid_mix" when built machine `id`, switched to `recipe`, would bring a fluid through one of
## its ports onto a network that holds, or whose other ports carry, another fluid, or two fluids
## onto one network; &"" otherwise. Changes nothing. Sim._set_recipe and an auto crafter's first
## input use it.
func check_recipe(sim: Sim, id: int, recipe: StringName) -> StringName:
	return Cmd.FLUID_MIX if not recipe_mix_fluids(sim, id, recipe).is_empty() else &""


## The fluids that make check_recipe refuse, in ascending id order; empty when it would accept.
func recipe_mix_fluids(sim: Sim, id: int, recipe: StringName) -> Array[StringName]:
	if not _ports.has(id):
		return []
	var def: GameData.MachineDef = sim.def_of(id)
	var r: GameData.RecipeDef = sim.data.recipe(recipe)
	var plist: Array = _ports[id]
	var outsides: Array[Vector2i] = []
	var fluids: Array[StringName] = []
	for i: int in range(plist.size()):
		outsides.append((plist[i] as Dictionary)["outside"])
		fluids.append(_recipe_fluid(sim, def, def.fluid_ports[i], r))
	return _ports_mix(sim, outsides, fluids, id)


## Registers `id` when its def kind is pipe or tank or it has fluid ports, and joins networks.
## Emits no event. Also called for every built entity when a save loads, before load_state.
func on_built(sim: Sim, id: int) -> void:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null:
		return
	if def.kind == &"pipe" or def.kind == &"tank":
		_add_node(sim, id, def)
		_rebuild()
	elif not def.fluid_ports.is_empty():
		_set_ports(sim, id, def)


## Forgets `id`, splitting its network if needed. A removed pipe or tank loses its share, amount *
## its capacity / network capacity; each part of a split keeps amount * part capacity / network
## capacity.
func on_removed(sim: Sim, id: int) -> void:
	_ports.erase(id)
	if not _nodes.has(id):
		return
	_drop_cells(id)
	_nodes.erase(id)
	_rebuild()


func on_rotated(sim: Sim, id: int) -> void:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null:
		return
	if _nodes.has(id):
		_drop_cells(id)
		_add_node(sim, id, def)
		_rebuild()
	elif _ports.has(id):
		_set_ports(sim, id, def)


## True when, on the last tick, a network holding more than 0 of `fluid` reached a lander in port
## for `fluid`, whether or not the lander had room. The amount is read after the out ports pushed
## and before the share, which may empty the network.
func lander_fed(fluid: StringName) -> bool:
	return _lander_fed.has(fluid)


## Pushes and pulls fluid for this tick.
func tick(sim: Sim) -> void:
	if not _lander_fed.is_empty():
		_lander_fed.clear()
	var by_net: Dictionary = {}
	for mid: int in _sorted_keys(_ports):
		var plist: Array = _ports[mid]
		var resolved: Array[Dictionary] = sim.machines.fluid_ports(sim, mid)
		for i: int in range(plist.size()):
			var f: StringName = _resolved_fluid(resolved, i)
			if f == &"":
				continue
			var p: Dictionary = plist[i]
			var net: int = _attached(p["outside"])
			if net == 0:
				continue
			if not by_net.has(net):
				by_net[net] = []
			(by_net[net] as Array).append({"id": mid, "fluid": f, "dir": p["dir"]})
	for net: int in _sorted_keys(_nets):
		if not by_net.has(net):
			continue
		var n: Dictionary = _nets[net]
		var rows: Array = by_net[net]
		for r: Dictionary in rows:
			if r["dir"] != &"out":
				continue
			var f: StringName = r["fluid"]
			var held: StringName = n["fluid"]
			if held != &"" and held != f:
				continue
			var room: float = float(n["cap"]) - float(n["amount"])
			if room <= 0.0:
				continue
			var want: float = minf(sim.machines.fluid_amount(r["id"], f), room)
			var k: float = sim.machines.fluid_take(r["id"], f, want)
			if k <= 0.0:
				continue
			n["amount"] = minf(float(n["amount"]) + k, float(n["cap"]))
			n["fluid"] = f
		_share_out(sim, n, rows)


## The in-port half of tick, for one network; `rows` are its ports in ascending machine id.
func _share_out(sim: Sim, n: Dictionary, rows: Array) -> void:
	var f: StringName = n["fluid"]
	var stock: float = n["amount"]
	if f == &"" or stock <= 0.0:
		return
	var ids: Array[int] = []
	var rooms: Array[float] = []
	var claimed: float = 0.0
	var lander: int = sim.lander_id()
	for r: Dictionary in rows:
		if r["dir"] != &"in" or r["fluid"] != f:
			continue
		var id: int = r["id"]
		if id == lander:
			_lander_fed[f] = true
		if not ids.is_empty() and ids[ids.size() - 1] == id:
			continue
		var room: float = sim.machines.fluid_room(id, f)
		if room <= 0.0:
			continue
		ids.append(id)
		rooms.append(room)
		claimed += room
	if claimed <= stock:
		for i: int in range(ids.size()):
			stock -= sim.machines.fluid_insert(ids[i], f, rooms[i])
	else:
		var filled: Array[bool] = []
		filled.resize(ids.size())
		var left: float = stock
		var sharing: int = ids.size()
		var more: bool = true
		while more and sharing > 1:
			more = false
			var even: float = left / float(sharing)
			for i: int in range(ids.size()):
				if not filled[i] and rooms[i] <= even and sharing > 1:
					filled[i] = true
					left -= rooms[i]
					sharing -= 1
					more = true
		var level: float = left / float(sharing)
		var last: int = -1
		for i: int in range(ids.size()):
			if filled[i]:
				stock -= sim.machines.fluid_insert(ids[i], f, rooms[i])
			else:
				last = i
		for i: int in range(ids.size()):
			if not filled[i]:
				stock -= sim.machines.fluid_insert(ids[i], f, stock if i == last else minf(level, stock))
	if stock <= 0.0:
		n["amount"] = 0.0
		n["fluid"] = &""
	else:
		n["amount"] = stock


## The network id `id` belongs to (its lowest member id), or 0.
func network_of(id: int) -> int:
	if _net_of.has(id):
		return int(_net_of[id])
	if _ports.has(id):
		for p: Dictionary in (_ports[id] as Array):
			var net: int = _attached(p["outside"])
			if net != 0:
				return net
	return 0


## `{fluid, amount, capacity}` of network `net`, as networks() gives them; {} for no such network.
func network_view(net: int) -> Dictionary:
	var n: Variant = _nets.get(net)
	if n == null:
		return {}
	var row: Dictionary = n
	return {"fluid": row["fluid"], "amount": float(row["amount"]), "capacity": float(row["cap"])}


## One row per network, ascending id: `{id, fluid (StringName, &"" when empty), amount, capacity,
## members (Array[int])}`.
func networks(sim: Sim) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for net: int in _sorted_keys(_nets):
		var n: Dictionary = _nets[net]
		var members: Array[int] = []
		members.assign(n["members"])
		rows.append({"id": net, "fluid": n["fluid"], "amount": float(n["amount"]), "capacity": float(n["cap"]), "members": members})
	return rows


## JSON-safe state. load_state(sim, save_state()) after the same on_built calls restores it exactly.
func save_state() -> Dictionary:
	var nets: Dictionary = {}
	for net: int in _sorted_keys(_nets):
		var n: Dictionary = _nets[net]
		nets[str(net)] = {"fluid": String(n["fluid"]), "amount": float(n["amount"])}
	return {"nets": nets}


func load_state(sim: Sim, d: Dictionary) -> void:
	for net: int in _sorted_keys(_nets):
		var n: Dictionary = _nets[net]
		n["fluid"] = &""
		n["amount"] = 0.0
	var nets: Dictionary = d.get("nets", {})
	for key: Variant in nets:
		var net: int = int(str(key))
		if not _nets.has(net):
			continue
		var row: Dictionary = nets[key]
		var n: Dictionary = _nets[net]
		var amount: float = minf(float(row["amount"]), float(n["cap"]))
		if amount > 0.0:
			n["amount"] = amount
			n["fluid"] = StringName(str(row["fluid"]))


func _add_node(sim: Sim, id: int, def: GameData.MachineDef) -> void:
	var cells: Array[Vector2i] = Grid.footprint(def.size, sim.origin_of(id), sim.rotation_of(id))
	_nodes[id] = {"cells": cells, "cap": def.capacity}
	for cell: Vector2i in cells:
		_cell_node[cell] = id


func _drop_cells(id: int) -> void:
	for cell: Vector2i in (_nodes[id] as Dictionary)["cells"]:
		if int(_cell_node.get(cell, 0)) == id:
			_cell_node.erase(cell)


func _set_ports(sim: Sim, id: int, def: GameData.MachineDef) -> void:
	var list: Array = []
	for p: Dictionary in Grid.place_ports(def.fluid_ports, def.size, sim.origin_of(id), sim.rotation_of(id)):
		list.append({"outside": p["outside"], "dir": p["dir"]})
	_ports[id] = list


func _attached(cell: Vector2i) -> int:
	var node: int = int(_cell_node.get(cell, 0))
	if node == 0:
		return 0
	return int(_net_of[node])


static func _resolved_fluid(resolved: Array[Dictionary], i: int) -> StringName:
	if i >= resolved.size():
		return &""
	return resolved[i]["fluid"]


## The fluid a port of an unbuilt `def` will carry: the same rule as Machine.fluid_ports.
func _def_fluid(sim: Sim, def: GameData.MachineDef, port: Dictionary) -> StringName:
	var r: GameData.RecipeDef = null
	if def.kind == &"crafter" and def.recipe_mode == &"fixed":
		r = sim.data.recipe(def.recipe)
	return _recipe_fluid(sim, def, port, r)


## The fluid a port of `def` carries while it runs `r` (null for none), by the rule of
## Machine.fluid_ports.
static func _recipe_fluid(sim: Sim, def: GameData.MachineDef, port: Dictionary, r: GameData.RecipeDef) -> StringName:
	var fixed: StringName = port.get("fluid", &"")
	if fixed != &"":
		return fixed
	var dir_in: bool = port["dir"] == &"in"
	match def.kind:
		&"crafter":
			if r != null:
				var src: Dictionary = r.inputs if dir_in else r.outputs
				for key: Variant in src:
					if sim.data.is_fluid(StringName(key)):
						return StringName(key)
		&"terraformer":
			if dir_in and sim.data.is_fluid(def.input):
				return def.input
		&"pump":
			if not dir_in:
				return def.output
	return &""


## The fluids of the lowest-id network that ports at `outsides` carrying `fluids` (&"" for an idle
## port) would leave with two or more, counting what each network holds and the ports of every
## machine but `ignore_id`; empty when none would.
func _ports_mix(sim: Sim, outsides: Array[Vector2i], fluids: Array[StringName], ignore_id: int) -> Array[StringName]:
	var per_net: Dictionary = {}
	for i: int in range(outsides.size()):
		var f: StringName = fluids[i]
		if f == &"":
			continue
		var node: int = int(_cell_node.get(outsides[i], 0))
		if node == 0:
			continue
		var net: int = int(_net_of[node])
		if not per_net.has(net):
			var seen: Dictionary = {}
			for held: StringName in _carried(sim, net, ignore_id):
				seen[held] = true
			per_net[net] = seen
		(per_net[net] as Dictionary)[f] = true
	for net: int in _sorted_keys(per_net):
		if (per_net[net] as Dictionary).size() > 1:
			return _sorted_fluids(per_net[net])
	return []


static func _sorted_fluids(found: Dictionary) -> Array[StringName]:
	var names: Array[String] = []
	for f: Variant in found:
		names.append(String(f))
	names.sort()
	var out: Array[StringName] = []
	for s: String in names:
		out.append(StringName(s))
	return out


## Every fluid network `net` holds or whose ports carry, other than the ports of `ignore_id`.
func _carried(sim: Sim, net: int, ignore_id: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var held: StringName = (_nets[net] as Dictionary)["fluid"]
	if held != &"":
		out.append(held)
	for mid: int in _sorted_keys(_ports):
		if mid == ignore_id:
			continue
		var plist: Array = _ports[mid]
		var resolved: Array[Dictionary] = sim.machines.fluid_ports(sim, mid)
		for i: int in range(plist.size()):
			var f: StringName = _resolved_fluid(resolved, i)
			if f != &"" and not out.has(f) and _attached((plist[i] as Dictionary)["outside"]) == net:
				out.append(f)
	return out


## Recomputes the networks from the pipes and tanks, handing each new network its share of the
## fluid of the old networks its members came from.
func _rebuild() -> void:
	var old_nets: Dictionary = _nets
	var old_net_of: Dictionary = _net_of
	var new_nets: Dictionary = {}
	var new_net_of: Dictionary = {}
	for start: int in _sorted_keys(_nodes):
		if new_net_of.has(start):
			continue
		var comp: Array[int] = [start]
		new_net_of[start] = start
		var at: int = 0
		while at < comp.size():
			for cell: Vector2i in (_nodes[comp[at]] as Dictionary)["cells"]:
				for d: Vector2i in Grid.DIRS:
					var other: int = int(_cell_node.get(cell + d, 0))
					if other != 0 and not new_net_of.has(other):
						new_net_of[other] = start
						comp.append(other)
			at += 1
		comp.sort()
		var nid: int = comp[0]
		var part: Dictionary = {}
		var cap: float = 0.0
		for m: int in comp:
			new_net_of[m] = nid
			var c: float = (_nodes[m] as Dictionary)["cap"]
			cap += c
			var o: int = int(old_net_of.get(m, 0))
			if o != 0:
				part[o] = float(part.get(o, 0.0)) + c
		var amount: float = 0.0
		var fluid: StringName = &""
		for o: int in _sorted_keys(part):
			var on: Dictionary = old_nets[o]
			var oa: float = on["amount"]
			var share: float = oa if float(part[o]) == float(on["cap"]) else oa * float(part[o]) / float(on["cap"])
			if share > 0.0:
				amount += share
				if fluid == &"":
					fluid = on["fluid"]
		new_nets[nid] = {"fluid": fluid, "amount": minf(amount, cap), "cap": cap, "members": comp}
	_nets = new_nets
	_net_of = new_net_of


static func _sorted_keys(d: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for k: Variant in d:
		out.append(int(k))
	out.sort()
	return out
