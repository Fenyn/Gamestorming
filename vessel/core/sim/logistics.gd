class_name Logistics
extends RefCounted
## Belts and pipes: the placed links and their 10 Hz step. Owned by VesselSim, which passes
## itself in so machines can give and take.
##
## Pipes: each pipe holds one fluid in one volume (its pool). Fluid moves between volumes joined
## end to end, toward the lower fill, at most the pipe's rate a second. An output port pushes and
## an input port pulls, each through a one-flask buffer. A volume refuses a second fluid.
## Belts: items move along the belt at rate x spacing metres a second, keep spacing apart, and
## wait at the end until the far anchor takes them.

## One join between two volumes, rebuilt when links change.
class Edge:
	var a: FluidNode
	var b: FluidNode
	## One way runs only a to b. Two way runs toward the lower fill.
	var one_way: bool = false
	## Flasks a tick.
	var rate: float = 0.0
	## A valve on this join: closed stops it.
	var gate: MachineState = null
	## One way into a machine's input buffer: the machine must take the fluid.
	var into: MachineState = null
	## The input is a cooling inlet: only the machine's cooling fluid goes in.
	var cooling: bool = false
	## Pipes whose pools are a or b, and the sign that turns a to b into their a to b.
	var la: LinkState = null
	var sa: float = 0.0
	var lb: LinkState = null
	var sb: float = 0.0

var links: Array[LinkState] = []
var _edges: Array[Edge] = []
var _dirty: bool = true
## Nodes that refused a second fluid this tick, or are full behind one that did.
var _jammed: Dictionary = {}  # FluidNode -> true


func mark_dirty() -> void:
	_dirty = true


func belts() -> Array[LinkState]:
	return links.filter(func(l: LinkState) -> bool: return l.is_belt())


func pipes() -> Array[LinkState]:
	return links.filter(func(l: LinkState) -> bool: return not l.is_belt())


func is_jammed(n: FluidNode) -> bool:
	return _jammed.has(n)


# --- pipes --------------------------------------------------------------------------------------

func tick_pipes(sim: VesselSim) -> void:
	if _dirty:
		_rebuild(sim)
	_jammed.clear()
	for l: LinkState in links:
		l.moved = 0.0
	for m: MachineState in sim.machines:
		m.blocked = false
		if not m.nodes.is_empty():
			_refill_outputs(sim, m)
	for e: Edge in _edges:
		_flow(sim, e)
	_spread_jams()
	for m: MachineState in sim.machines:
		if m.nodes.is_empty():
			continue
		_empty_inputs(sim, m)
		if m.def.kind == MachineDef.Kind.DRAIN and m.tank != null and not m.tank.is_empty():
			m.tank.remove(minf(m.tank.amount, m.def.drain_rate * VesselSim.DT))
		for i: int in m.nodes.size():
			var port: PortDef = m.def.ports[i]
			if port.is_out() and port.is_pipe() and m.nodes[i] != null and is_jammed(_pushed_into(m, i)):
				m.blocked = true
	for l: LinkState in links:
		if not l.is_belt():
			l.flow = l.moved * 0.5 / VesselSim.DT


## An output buffer takes a whole flask from the machine when it has room for one. A supply
## refills to full.
func _refill_outputs(sim: VesselSim, m: MachineState) -> void:
	for i: int in m.nodes.size():
		var node: FluidNode = m.nodes[i]
		var port: PortDef = m.def.ports[i]
		if node == null or port.kind != PortDef.Kind.PIPE_OUT or (m.links[i] as Array).is_empty():
			continue
		if m.def.kind == MachineDef.Kind.SUPPLY:
			if sim.is_fluid(m.def.supply):
				node.fluid = m.def.supply
				node.amount = node.capacity
			continue
		if node.room() < 1.0 - FluidNode.EPS:
			continue
		var f: StringName = sim.first_fluid(m.outputs)
		if f == &"" or not node.takes(f):
			continue
		VesselSim._take(m.outputs, f, 1)
		node.add(f, 1.0)


## Whole flasks in an input buffer go into the machine's inputs.
func _empty_inputs(sim: VesselSim, m: MachineState) -> void:
	if m.def.kind != MachineDef.Kind.BENCH and m.def.kind != MachineDef.Kind.VESSEL:
		return
	for i: int in m.nodes.size():
		var node: FluidNode = m.nodes[i]
		if node == null or m.def.ports[i].kind != PortDef.Kind.PIPE_IN:
			continue
		while node.amount >= 1.0 - FluidNode.EPS and sim.fluid_room(m, node.fluid):
			var f: StringName = node.fluid
			node.remove(minf(1.0, node.amount))
			VesselSim._put(m.inputs, f, 1)


func _flow(sim: VesselSim, e: Edge) -> void:
	if e.gate != null and not e.gate.valve_open:
		return
	var src: FluidNode = e.a
	var dst: FluidNode = e.b
	var x: float = 0.0
	if e.one_way:
		if src.is_empty():
			return
		if e.into != null:
			if e.cooling and src.fluid != e.into.def.cooling_fluid:
				return
			if not e.cooling and not sim.fluid_room(e.into, src.fluid):
				return
		if not dst.takes(src.fluid):
			_jam(src, dst)
			return
		x = minf(e.rate, minf(src.amount, dst.room()))
	else:
		x = (src.amount * dst.capacity - dst.amount * src.capacity) / (src.capacity + dst.capacity)
		x = clampf(x, -e.rate, e.rate)
		if x < 0.0:
			src = e.b
			dst = e.a
		if absf(x) <= FluidNode.EPS:
			return
		if not dst.takes(src.fluid):
			_jam(src, dst)
			return
		x = minf(absf(x), dst.room()) * signf(x)
	var amount: float = absf(x)
	if amount <= FluidNode.EPS:
		return
	var f: StringName = src.fluid
	src.remove(amount)
	dst.add(f, amount)
	if e.la != null:
		e.la.moved += e.sa * x
	if e.lb != null:
		e.lb.moved += e.sb * x


func _jam(src: FluidNode, dst: FluidNode) -> void:
	_jammed[src] = true
	_jammed[dst] = true


## A full volume next to a jammed one is jammed too, so the machine pushing in sees it.
func _spread_jams() -> void:
	if _jammed.is_empty():
		return
	for pass_i: int in 4:
		var grew: bool = false
		for e: Edge in _edges:
			var ja: bool = _jammed.has(e.a)
			var jb: bool = _jammed.has(e.b)
			if ja and not jb and e.b.room() <= FluidNode.EPS * 10.0:
				_jammed[e.b] = true
				grew = true
			elif jb and not ja and e.a.room() <= FluidNode.EPS * 10.0:
				_jammed[e.a] = true
				grew = true
		if not grew:
			return


## The pool an output port pushes into, or null.
func _pushed_into(m: MachineState, i: int) -> FluidNode:
	var on: Array = m.links[i] as Array
	if on.is_empty():
		return m.nodes[i]
	return (on[0] as LinkState).pool


func _rebuild(sim: VesselSim) -> void:
	_dirty = false
	_edges.clear()
	for l: LinkState in links:
		if l.is_belt():
			continue
		var rate: float = l.def.rate * VesselSim.DT
		for e: int in 2:
			var end: Array = l.end(e)
			var m: MachineState = end[0] as MachineState
			var i: int = int(end[1])
			var port: PortDef = m.def.ports[i]
			# Signs: the pool giving at b, or taking at a, is flow from a to b.
			var give: float = 1.0 if e == 1 else -1.0
			var take: float = -give
			match port.kind:
				PortDef.Kind.PIPE_OUT, PortDef.Kind.COOL_OUT:
					_add_edge(m.nodes[i], l.pool, true, rate, null, null, false, null, 0.0, l, take)
				PortDef.Kind.PIPE_IN, PortDef.Kind.COOL_IN:
					var into: MachineState = m if m.def.kind in [MachineDef.Kind.BENCH, MachineDef.Kind.VESSEL,
						MachineDef.Kind.FIREBOX, MachineDef.Kind.BATH] else null
					_add_edge(l.pool, m.nodes[i], true, rate, null, into,
						port.kind == PortDef.Kind.COOL_IN, l, give, null, 0.0)
				PortDef.Kind.PIPE:
					var gate: MachineState = m if m.def.kind == MachineDef.Kind.VALVE else null
					_add_edge(l.pool, m.tank, false, rate, gate, null, false, l, give, null, 0.0)
				PortDef.Kind.JOINT:
					# Each pair of pipes on a joint is joined once, from the earlier link.
					for other: LinkState in m.links[i]:
						if other == l or other.is_belt() or links.find(other) < links.find(l):
							continue
						var oe: int = 0 if other.a == m and other.a_port == i else 1
						var otake: float = 1.0 if oe == 0 else -1.0
						_add_edge(l.pool, other.pool, false, minf(rate, other.def.rate * VesselSim.DT),
							null, null, false, l, give, other, otake)


func _add_edge(a: FluidNode, b: FluidNode, one_way: bool, rate: float, gate: MachineState,
		into: MachineState, cooling: bool, la: LinkState, sa: float, lb: LinkState, sb: float) -> void:
	if a == null or b == null:
		return
	var e: Edge = Edge.new()
	e.a = a
	e.b = b
	e.one_way = one_way
	e.rate = rate
	e.gate = gate
	e.into = into
	e.cooling = cooling
	e.la = la
	e.sa = sa
	e.lb = lb
	e.sb = sb
	_edges.append(e)


# --- belts --------------------------------------------------------------------------------------

func tick_belts(sim: VesselSim) -> void:
	for l: LinkState in links:
		if l.is_belt():
			_tick_belt(sim, l)


func _tick_belt(sim: VesselSim, l: LinkState) -> void:
	var step: float = l.def.rate * l.def.spacing * VesselSim.DT
	var gap: float = l.def.spacing
	l.item_prev = l.item_pos.duplicate()
	l.stalled = false
	var i: int = 0
	while i < l.item_ids.size():
		var target: float = l.item_pos[i] + step
		if i == 0 and target >= l.length - 0.0001:
			if _deliver(sim, l, l.item_ids[0], target - l.length):
				l.item_ids.remove_at(0)
				l.item_pos.remove_at(0)
				l.item_prev.remove_at(0)
				continue
			target = l.length
			l.stalled = true
		elif i > 0:
			target = minf(target, l.item_pos[i - 1] - gap)
		l.item_pos[i] = maxf(l.item_pos[i], target)
		i += 1
	if l.item_ids.is_empty() or l.item_pos[l.item_ids.size() - 1] >= gap - 0.0001:
		var to: MachineState = null if l.b.def.ports[l.b_port].kind == PortDef.Kind.JOINT else l.b
		var id: StringName = sim.item_out(l.a, l.a_port, to)
		if id != &"":
			sim.take_item_out(l.a, id)
			_push_back(l, id, 0.0)


## Hands the front item of l to its far anchor: a machine's belt input, or the belt leaving the
## joint. Returns true when taken.
func _deliver(sim: VesselSim, l: LinkState, id: StringName, over: float) -> bool:
	var port: PortDef = l.b.def.ports[l.b_port]
	if port.kind == PortDef.Kind.JOINT:
		var next: LinkState = belt_leaving(l.b, l.b_port)
		if next == null:
			return false
		var n: int = next.item_ids.size()
		if n > 0 and next.item_pos[n - 1] < next.def.spacing - 0.0001:
			return false
		_push_back(next, id, minf(over, next.length))
		return true
	if not sim.can_accept_item(l.b, id):
		return false
	sim.accept_item(l.b, id)
	return true


func _push_back(l: LinkState, id: StringName, pos: float) -> void:
	l.item_ids.append(id)
	l.item_pos.append(pos)
	l.item_prev.append(pos)


## The belt that starts on joint port i of m, or null.
func belt_leaving(m: MachineState, i: int) -> LinkState:
	for l: LinkState in m.links[i]:
		if l.is_belt() and l.a == m and l.a_port == i:
			return l
	return null


## The belt that ends on joint port i of m, or null.
func belt_arriving(m: MachineState, i: int) -> LinkState:
	for l: LinkState in m.links[i]:
		if l.is_belt() and l.b == m and l.b_port == i:
			return l
	return null
