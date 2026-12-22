class_name Goals
extends RefCounted
## The player's goal list. While any tutorial goal is left, only tutorial goals open, and since
## each requires the one before, one at a time. After that up to MAX_OPEN other goals are open at
## once, in order. Steps latch: once done they stay done. A goal
## is done when all its steps are, and pays its reward then.

signal completed(goal: GoalDef)

const MAX_OPEN: int = 3

var data: GameData
var open: Array[GoalDef] = []
var done: Dictionary = {}  # goal id -> true
var _latched: Dictionary = {}  # goal id -> Array[bool], one per step


func _init(game_data: GameData) -> void:
	data = game_data
	_refresh()


func tutorial_left() -> bool:
	for g: GoalDef in data.goals:
		if g.tutorial and not done.has(g.id):
			return true
	return false


## Checks the open goals against sim. Call once per tick.
func tick(sim: VesselSim) -> void:
	var finished: Array[GoalDef] = []
	for g: GoalDef in open:
		var latched: Array = _latched[g.id] as Array
		var all: bool = true
		for i: int in g.steps.size():
			if not latched[i] and value(sim, g.steps[i]) >= g.steps[i].count - 0.0001:
				latched[i] = true
			all = all and latched[i]
		if all:
			finished.append(g)
	for g: GoalDef in finished:
		open.erase(g)
		done[g.id] = true
		sim.coin += g.reward_coin
		completed.emit(g)
	if not finished.is_empty():
		_refresh()


func step_done(g: GoalDef, i: int) -> bool:
	return done.has(g.id) or (_latched.has(g.id) and bool((_latched[g.id] as Array)[i]))


## The first step of g that is not done, or null.
func next_step(g: GoalDef) -> GoalStepDef:
	for i: int in g.steps.size():
		if not step_done(g, i):
			return g.steps[i]
	return null


## Where the guide markers go: one per mark of each open goal's next step, on machines that exist.
## Each is {"pos": Vector3, "dir": Vector3}; dir is the port's facing, or zero above a machine.
func guide_points(sim: VesselSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: GoalDef in open:
		var s: GoalStepDef = next_step(g)
		if s == null:
			continue
		for mark: String in s.marks:
			var parts: PackedStringArray = mark.split(":")
			var id: StringName = StringName(parts[0])
			for m: MachineState in sim.machines:
				if m.def.id != id:
					continue
				if parts.size() > 1:
					var port: int = int(parts[1])
					if port < m.def.ports.size():
						out.append({"pos": sim.port_world(m, port), "dir": sim.port_dir(m, port)})
				else:
					var top: Vector3 = VesselSim.machine_origin(m.def, m.cell, m.rot)
					top.y += VesselSim.rotated_footprint(m.def, m.rot).y
					out.append({"pos": top, "dir": Vector3.ZERO})
	return out


## How far step s has got, in the units of its count.
func value(sim: VesselSim, s: GoalStepDef) -> float:
	match s.kind:
		GoalStepDef.Kind.PLACE:
			return float(_machines(sim, s.ids).size())
		GoalStepDef.Kind.FIRED:
			var n: int = 0
			for m: MachineState in _machines(sim, s.ids):
				if m.def.kind == MachineDef.Kind.VESSEL and sim.firebox_under(m) != null:
					n += 1
			return float(n)
		GoalStepDef.Kind.MAKE:
			return _stat(sim, "made:", s.ids)
		GoalStepDef.Kind.HOLD:
			for h: int in Hands.COUNT:
				if sim.hands.ids[h] != &"" and (s.ids.is_empty() or s.ids.has(sim.hands.ids[h])):
					return 1.0
			return 0.0
		GoalStepDef.Kind.REACH:
			var hottest: float = sim.room_temp
			for m: MachineState in _machines(sim, s.ids):
				hottest = maxf(hottest, m.temp)
			return hottest
		GoalStepDef.Kind.LINK:
			var n: int = 0
			for l: LinkState in sim.logistics.links:
				if l.def.kind == s.link_kind and (_end_fits(l.a, l.a_port, s) or _end_fits(l.b, l.b_port, s)):
					n += 1
			return float(n)
		GoalStepDef.Kind.STORE:
			var total: float = 0.0
			for m: MachineState in sim.machines:
				if m.def.kind == MachineDef.Kind.CRATE:
					for k: StringName in m.stock:
						if s.ids.has(k):
							total += float(m.stock[k])
				elif m.def.kind == MachineDef.Kind.TANK and m.tank != null and s.ids.has(m.tank.fluid):
					total += m.tank.amount
			return total
		GoalStepDef.Kind.DELIVER:
			return _stat(sim, "delivered:", s.ids)
		GoalStepDef.Kind.BAND:
			return _stat(sim, "band:", s.ids) / VesselSim.TICK_HZ
		GoalStepDef.Kind.UPGRADE:
			return float(s.ids.filter(func(k: StringName) -> bool: return sim.upgrades.has(k)).size())
		GoalStepDef.Kind.HARVEST:
			return _stat(sim, "harvested:", s.ids)
		GoalStepDef.Kind.ORDER:
			return _stat(sim, "ordered:", s.ids)
		GoalStepDef.Kind.SELL:
			return _stat(sim, "sold:", s.ids)
		GoalStepDef.Kind.COMMISSION:
			return float(sim.stats.get("commissions", 0))
		GoalStepDef.Kind.TOWN:
			if s.ids.is_empty():
				return float(sim.town.size())
			return float(s.ids.filter(func(k: StringName) -> bool: return sim.town.has(k)).size())
	return 0.0


func _refresh() -> void:
	var tutorial: bool = tutorial_left()
	for g: GoalDef in data.goals:
		if open.size() >= MAX_OPEN:
			break
		if done.has(g.id) or open.has(g) or g.tutorial != tutorial:
			continue
		if g.requires.all(func(r: StringName) -> bool: return done.has(r)):
			open.append(g)
			if not _latched.has(g.id):
				var l: Array = []
				l.resize(g.steps.size())
				l.fill(false)
				_latched[g.id] = l


static func _machines(sim: VesselSim, ids: Array[StringName]) -> Array[MachineState]:
	var out: Array[MachineState] = []
	for m: MachineState in sim.machines:
		if ids.is_empty() or ids.has(m.def.id):
			out.append(m)
	return out


static func _stat(sim: VesselSim, prefix: String, ids: Array[StringName]) -> float:
	var total: float = 0.0
	for k: StringName in ids:
		total += float(sim.stats.get(prefix + String(k), 0))
	return total


static func _end_fits(m: MachineState, port: int, s: GoalStepDef) -> bool:
	if m == null or (not s.ids.is_empty() and not s.ids.has(m.def.id)):
		return false
	return s.port_kind < 0 or m.def.ports[port].kind == s.port_kind
