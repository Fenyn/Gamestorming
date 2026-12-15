class_name Blueprints
extends RefCounted
## Parts delivered to machines that are placed but not yet built. A blueprint holds its cells
## (through WorldGrid) and does nothing else. The Sim builds the machine when the last part
## arrives. Owner: scaffold.
##
## Invariants: a blueprint never holds more of a part than its cost lists, and never holds an item
## its cost does not list.

var _cost: Dictionary = {}
var _got: Dictionary = {}


## Starts a blueprint for entity `id` that needs `cost` (part id to count).
func create(id: int, cost: Dictionary) -> void:
	var c: Dictionary = {}
	var g: Dictionary = {}
	for key: Variant in cost:
		c[StringName(key)] = int(cost[key])
		g[StringName(key)] = 0
	_cost[id] = c
	_got[id] = g


func has(id: int) -> bool:
	return _cost.has(id)


## Every blueprint id, ascending.
func ids() -> Array[int]:
	var out: Array[int] = []
	for k: Variant in _cost:
		out.append(int(k))
	out.sort()
	return out


## The full cost, part id to count.
func cost(id: int) -> Dictionary:
	var c: Dictionary = _cost.get(id, {})
	return c.duplicate()


## The parts delivered so far, part id to count, zeros left out.
func delivered(id: int) -> Dictionary:
	var out: Dictionary = {}
	var g: Dictionary = _got.get(id, {})
	for key: Variant in g:
		if int(g[key]) > 0:
			out[key] = g[key]
	return out


## The parts still needed, part id to count, in cost order, zeros left out.
func missing(id: int) -> Dictionary:
	var out: Dictionary = {}
	var c: Dictionary = _cost.get(id, {})
	var g: Dictionary = _got.get(id, {})
	for key: Variant in c:
		var left: int = int(c[key]) - int(g.get(key, 0))
		if left > 0:
			out[key] = left
	return out


## How many more of `item` the blueprint takes: 0 for an item it does not need.
func accepts(id: int, item: StringName) -> int:
	var c: Dictionary = _cost.get(id, {})
	if not c.has(item):
		return 0
	var g: Dictionary = _got[id]
	return int(c[item]) - int(g[item])


## Adds up to `count` of `item` and returns how many it took.
func deliver(id: int, item: StringName, count: int) -> int:
	var k: int = mini(count, accepts(id, item))
	if k <= 0:
		return 0
	var g: Dictionary = _got[id]
	g[item] = int(g[item]) + k
	return k


func is_complete(id: int) -> bool:
	return has(id) and missing(id).is_empty()


## Forgets the blueprint and returns the parts it held.
func remove(id: int) -> Dictionary:
	var out: Dictionary = delivered(id)
	_cost.erase(id)
	_got.erase(id)
	return out


## `{count, missing}`: how many blueprints there are, and the parts they all still need, part id to
## count, keys in order of first need (ascending blueprint id, then cost order).
func missing_total() -> Dictionary:
	var out: Dictionary = {}
	for id: int in ids():
		var c: Dictionary = _cost[id]
		var g: Dictionary = _got[id]
		for key: Variant in c:
			var left: int = int(c[key]) - int(g.get(key, 0))
			if left > 0:
				out[key] = int(out.get(key, 0)) + left
	return {"count": _cost.size(), "missing": out}


## `{needed: Dictionary, delivered: Dictionary}`, both part id to count, for the blueprint panel.
func view(id: int) -> Dictionary:
	return {"needed": cost(id), "delivered": delivered(id)}


func save_state() -> Dictionary:
	var out: Dictionary = {}
	for id: int in ids():
		var c: Dictionary = {}
		var g: Dictionary = {}
		var cost_d: Dictionary = _cost[id]
		var got_d: Dictionary = _got[id]
		for key: Variant in cost_d:
			c[String(key)] = cost_d[key]
			g[String(key)] = got_d[key]
		out[str(id)] = {"cost": c, "delivered": g}
	return out


func load_state(d: Dictionary) -> void:
	_cost = {}
	_got = {}
	for key: Variant in d:
		var row: Dictionary = d[key]
		var id: int = int(str(key))
		var c: Dictionary = row.get("cost", {})
		var g: Dictionary = row.get("delivered", {})
		create(id, c)
		for item: Variant in g:
			deliver(id, StringName(item), int(g[item]))
