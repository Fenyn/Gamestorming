class_name VesselSim
extends RefCounted
## The workshop simulation. Plain objects only, stepped at a fixed 10 Hz by tick().
## Scenes read this state and call the action methods; nothing here touches a node.

signal machine_added(m: MachineState)
signal machine_removed(m: MachineState)
signal link_added(l: LinkState)
signal link_removed(l: LinkState)
signal upgraded(u: UpgradeDef)
## The turning hatch or a selling crate sold one id for coin (fractional).
signal sold(id: StringName, coin: float)
signal letter_arrived(l: Letter)
signal commission_filled(l: Letter)
signal town_bought(t: TownDef)
## An order's crates reached the delivery hatch (some or all of them).
signal delivered(items: Dictionary)

const TICK_HZ: int = 10
const DT: float = 1.0 / TICK_HZ
const BURN_EPSILON: float = 0.000001
## MachineDef.id of the crate that removal drops contents into.
const CRATE_ID: StringName = &"crate"
## Output port buffers hold two flasks so a pipe can be fed without a gap; input buffers one.
const OUT_BUFFER: float = 2.0
const IN_BUFFER: float = 1.0
## Belts and pipes may run this far above the top cell layer (the ceiling is higher than 3 m).
const CEILING_MARGIN: float = 0.4
## Path samples this close to an anchor skip the machine check, since ports sit on a face.
const END_CLEARANCE: float = 0.2
## A path may pass through its own end machine's cells this close to the anchor.
const OWN_CELL_REACH: float = 1.0

enum Fit { OK, OUT_OF_BOUNDS, OCCUPIED, NO_SUPPORT, CANT_AFFORD, NOT_PLACEABLE, NOTHING_THERE, HOLDS_UP, NOT_EMPTY, WRONG_FIREBOX,
	PORT_TAKEN, WRONG_PORT, WRONG_WAY, TOO_STEEP, TOO_TIGHT, TOO_LONG, BLOCKED, LOCKED, OWNED }

var data: GameData
var room_temp: float
var size: Vector3i
var coin: int = 0
var machines: Array[MachineState] = []
var hands: Hands
var tick_count: int = 0
var logistics: Logistics = Logistics.new()
## Running totals for goals: "made:<substance>", "delivered:<substance>" (into crates by belt),
## "band:<machine id>" (ticks a heated recipe ran in its band).
var stats: Dictionary = {}
## Bought upgrades: id -> true.
var upgrades: Dictionary = {}
## The goal list, or null when nothing tracks goals (most tests).
var goals: Goals = null
## Gold, paid by commissions and spent on town unlocks.
var gold: int = 0
## Bought town unlocks: id -> true.
var town: Dictionary = {}
## Current hatch price of each sellable substance (coin, fractional).
var prices: Dictionary = {}
## Posted orders on their way: {"due": tick, "items": {substance: count}}. Items leave as they
## fit into the delivery hatch.
var deliveries: Array[Dictionary] = []
## Open commissions, oldest first.
var letters: Array[Letter] = []
## The letter pinned to the turning hatch, or null.
var pinned: Letter = null
var _letter_due: int = 0
var _letter_next: int = 0
## Coin below one from sales, kept until it adds up.
var _coin_part: float = 0.0
var _cells: Dictionary = {}  # Vector3i -> MachineState
var _link_cells: Dictionary = {}  # Vector3i -> number of links through it
var _blocked: Dictionary = {}  # Vector3i -> true


func _init(game_data: GameData) -> void:
	data = game_data
	room_temp = data.workshop.room_temp
	size = data.workshop.size
	coin = data.workshop.start_coin
	hands = Hands.new(data)
	for box: AABB in data.workshop.blocked:
		var lo: Vector3i = Vector3i(box.position.floor())
		var hi: Vector3i = Vector3i(box.end.ceil())
		for x: int in range(lo.x, hi.x):
			for y: int in range(lo.y, hi.y):
				for z: int in range(lo.z, hi.z):
					_blocked[Vector3i(x, y, z)] = true
	for k: StringName in data.substances:
		var p: float = data.price_of(k)
		if p > 0.0:
			prices[k] = p
	_letter_due = roundi(data.workshop.first_letter_seconds * TICK_HZ)
	for f: Dictionary in data.workshop.fixtures:
		var def: MachineDef = data.machines[f["machine"]] as MachineDef
		var m: MachineState = _add(def, f["cell"] as Vector3i, int(f.get("rot", 0)))
		var contents: Dictionary = f.get("contents", {}) as Dictionary
		for k: StringName in contents:
			_put(m.stock, k, int(contents[k]))


# --- grid ---------------------------------------------------------------------------------------

static func footprint_cells(def: MachineDef, cell: Vector3i, rot: int) -> Array[Vector3i]:
	var fp: Vector3i = rotated_footprint(def, rot)
	var out: Array[Vector3i] = []
	for x: int in fp.x:
		for y: int in fp.y:
			for z: int in fp.z:
				out.append(cell + Vector3i(x, y, z))
	return out


## The bottom layer of a footprint.
static func base_cells(def: MachineDef, cell: Vector3i, rot: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for c: Vector3i in footprint_cells(def, cell, rot):
		if c.y == cell.y:
			out.append(c)
	return out


static func rotated_footprint(def: MachineDef, rot: int) -> Vector3i:
	var fp: Vector3i = def.footprint
	if posmod(rot, 2) == 1:
		fp = Vector3i(fp.z, fp.y, fp.x)
	return fp


func at(cell: Vector3i) -> MachineState:
	return _cells.get(cell) as MachineState


func in_bounds(cell: Vector3i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.z >= 0 \
		and cell.x < size.x and cell.y < size.y and cell.z < size.z


## A pillar or beam of the building fills the cell.
func is_blocked(cell: Vector3i) -> bool:
	return _blocked.has(cell)


## A cell is supported when it is on the floor or a machine fills the cell below it.
func is_supported(cell: Vector3i) -> bool:
	return cell.y == 0 or _cells.has(cell + Vector3i.DOWN)


func can_place(id: StringName, cell: Vector3i, rot: int) -> Fit:
	var def: MachineDef = data.machines.get(id) as MachineDef
	if def == null or not def.placeable:
		return Fit.NOT_PLACEABLE
	if not is_unlocked(def):
		return Fit.LOCKED
	for c: Vector3i in footprint_cells(def, cell, rot):
		if not in_bounds(c):
			return Fit.OUT_OF_BOUNDS
		if _cells.has(c) or _link_cells.has(c) or _blocked.has(c):
			return Fit.OCCUPIED
	if def.kind == MachineDef.Kind.VESSEL or def.kind == MachineDef.Kind.BATH:
		var under: Array[MachineState] = _machines_under(def, cell, rot)
		var heat: Array[MachineDef.Kind] = [MachineDef.Kind.FIREBOX]
		if def.kind == MachineDef.Kind.VESSEL:
			heat.append(MachineDef.Kind.BATH)
		var on_heat: bool = under.any(func(u: MachineState) -> bool: return heat.has(u.def.kind))
		var fits: bool = heat.any(func(k: MachineDef.Kind) -> bool: return _matching_under(def, cell, rot, k) != null)
		if on_heat and not fits:
			return Fit.WRONG_FIREBOX
	for c: Vector3i in base_cells(def, cell, rot):
		if not is_supported(c):
			return Fit.NO_SUPPORT
	if coin < def.price:
		return Fit.CANT_AFFORD
	return Fit.OK


func place(id: StringName, cell: Vector3i, rot: int) -> MachineState:
	if can_place(id, cell, rot) != Fit.OK:
		return null
	var def: MachineDef = data.machines[id] as MachineDef
	coin -= def.price
	var m: MachineState = _add(def, cell, posmod(rot, 4))
	m.paid = def.price
	return m


func is_unlocked(def: MachineDef) -> bool:
	return def.requires_upgrade == &"" or upgrades.has(def.requires_upgrade)


func can_buy_upgrade(id: StringName) -> Fit:
	var u: UpgradeDef = data.upgrades.get(id) as UpgradeDef
	if u == null:
		return Fit.NOT_PLACEABLE
	if upgrades.has(id):
		return Fit.OWNED
	if not u.requires.all(func(r: StringName) -> bool: return upgrades.has(r)):
		return Fit.LOCKED
	if coin < u.price:
		return Fit.CANT_AFFORD
	return Fit.OK


## Pays for upgrade id and applies it. Returns false if can_buy_upgrade refuses.
func buy_upgrade(id: StringName) -> bool:
	if can_buy_upgrade(id) != Fit.OK:
		return false
	var u: UpgradeDef = data.upgrades[id] as UpgradeDef
	coin -= u.price
	upgrades[id] = true
	if u.room_height > size.y:
		size.y = u.room_height
	upgraded.emit(u)
	return true


func can_remove(cell: Vector3i) -> Fit:
	var m: MachineState = at(cell)
	if m == null:
		return Fit.NOTHING_THERE
	if not m.def.placeable:
		return Fit.NOT_PLACEABLE
	if m.def.kind == MachineDef.Kind.CRATE and not m.stock.is_empty():
		return Fit.NOT_EMPTY
	var top: int = m.cell.y + rotated_footprint(m.def, m.rot).y - 1
	for c: Vector3i in footprint_cells(m.def, m.cell, m.rot):
		if c.y == top and _cells.has(c + Vector3i.UP):
			return Fit.HOLDS_UP
	return Fit.OK


## Refunds what was paid. Anything the machine held is dropped in a crate where it stood.
func remove(cell: Vector3i) -> bool:
	if can_remove(cell) != Fit.OK:
		return false
	var m: MachineState = at(cell)
	coin += m.paid
	var contents: Dictionary = {}
	for on: Array in m.links:
		for l: LinkState in on.duplicate():
			for k: StringName in l.item_ids:
				_put(contents, k, 1)
			l.item_ids.clear()
			_drop_link(l)
	for d: Dictionary in [m.inputs, m.outputs, m.stock]:
		for k: StringName in d:
			_put(contents, k, int(d[k]))
	if m.fuel_count > 0:
		_put(contents, m.fuel, m.fuel_count)
	for k: StringName in contents.keys():
		if is_fluid(k):
			contents.erase(k)
	var drop_at: Vector3i = m.cell
	for c: Vector3i in base_cells(m.def, m.cell, m.rot):
		if is_supported(c):
			drop_at = c
			break
	for c: Vector3i in footprint_cells(m.def, m.cell, m.rot):
		_cells.erase(c)
	machines.erase(m)
	logistics.mark_dirty()
	machine_removed.emit(m)
	if not contents.is_empty() and data.machines.has(CRATE_ID):
		var crate: MachineState = _add(data.machines[CRATE_ID] as MachineDef, drop_at, m.rot)
		crate.stock = contents
	return true


func _add(def: MachineDef, cell: Vector3i, rot: int) -> MachineState:
	var m: MachineState = MachineState.new(def, cell, rot, room_temp)
	if def.kind == MachineDef.Kind.FIREBOX:
		m.state = MachineState.State.OUT
	elif def.kind == MachineDef.Kind.CRATE or def.kind == MachineDef.Kind.SUPPLY:
		m.state = MachineState.State.STOCKED
	elif def.kind == MachineDef.Kind.GARDEN:
		m.state = MachineState.State.STOCKED
		_put(m.stock, def.supply, def.grow_amount)
	if def.fluid_capacity > 0.0:
		m.tank = FluidNode.new(def.fluid_capacity)
	for p: PortDef in def.ports:
		m.links.append([])
		var node: FluidNode = null
		if p.kind == PortDef.Kind.PIPE or (m.tank != null and p.is_pipe()):
			node = m.tank
		elif p.kind == PortDef.Kind.PIPE_OUT or p.kind == PortDef.Kind.COOL_OUT:
			node = FluidNode.new(OUT_BUFFER)
		elif p.kind == PortDef.Kind.PIPE_IN or p.kind == PortDef.Kind.COOL_IN:
			node = FluidNode.new(IN_BUFFER)
		m.nodes.append(node)
	for c: Vector3i in footprint_cells(def, cell, rot):
		_cells[c] = m
	machines.append(m)
	logistics.mark_dirty()
	machine_added.emit(m)
	return m


# --- tick ---------------------------------------------------------------------------------------

func tick() -> void:
	tick_count += 1
	for m: MachineState in machines:
		if m.def.kind == MachineDef.Kind.FIREBOX:
			_tick_firebox(m)
	logistics.tick_pipes(self)
	logistics.tick_belts(self)
	for m: MachineState in machines:
		match m.def.kind:
			MachineDef.Kind.VESSEL:
				_tick_heat(m)
				_tick_recipe(m)
			MachineDef.Kind.BENCH:
				_tick_recipe(m)
			MachineDef.Kind.GARDEN:
				_tick_garden(m)
			MachineDef.Kind.BATH:
				_tick_bath(m)
			MachineDef.Kind.CRATE:
				if m.def.sell_every > 0.0:
					_tick_selling_crate(m)
	_tick_trade()
	if goals != null:
		goals.tick(self)


func bump(key: String, n: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + n


func run_seconds(seconds: float) -> void:
	for i: int in roundi(seconds * TICK_HZ):
		tick()


static func ticks_for(r: RecipeDef) -> int:
	return maxi(1, roundi(r.seconds * TICK_HZ))


## The temperature a vessel is pushed toward: the fire of the matching firebox under it, or room
## temperature if there is none. A bath between them that holds its fluid caps it.
func target_temp(m: MachineState) -> float:
	var bath: MachineState = bath_under(m)
	var fb: MachineState = firebox_under(m)
	var t: float = fb.fire_temp if fb != null else room_temp
	if bath != null and not bath.tank.is_empty():
		t = minf(t, bath.def.bath_cap)
	return t


## The firebox heating m: right under it, or under the bath it stands on.
func firebox_under(m: MachineState) -> MachineState:
	var bath: MachineState = bath_under(m)
	if bath != null:
		return _matching_under(bath.def, bath.cell, bath.rot, MachineDef.Kind.FIREBOX)
	return _matching_under(m.def, m.cell, m.rot, MachineDef.Kind.FIREBOX)


func bath_under(m: MachineState) -> MachineState:
	return _matching_under(m.def, m.cell, m.rot, MachineDef.Kind.BATH)


## The fireboxes a bellows blows on: those with a cell beside one of its cells.
func fireboxes_beside(m: MachineState) -> Array[MachineState]:
	var out: Array[MachineState] = []
	for c: Vector3i in footprint_cells(m.def, m.cell, m.rot):
		for d: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			var n: MachineState = at(c + d)
			if n != null and n.def.kind == MachineDef.Kind.FIREBOX and not out.has(n):
				out.append(n)
	return out


## The machine of kind that sits under a piece at cell and fills exactly the cells under its base.
func _matching_under(def: MachineDef, cell: Vector3i, rot: int, kind: MachineDef.Kind) -> MachineState:
	var below: MachineState = at(cell + Vector3i.DOWN)
	if below == null or below.def.kind != kind:
		return null
	var fp: Vector3i = rotated_footprint(def, rot)
	var bfp: Vector3i = rotated_footprint(below.def, below.rot)
	var top: int = below.cell.y + bfp.y - 1
	if below.cell.x != cell.x or below.cell.z != cell.z or top != cell.y - 1 \
			or bfp.x != fp.x or bfp.z != fp.z:
		return null
	return below


func _machines_under(def: MachineDef, cell: Vector3i, rot: int) -> Array[MachineState]:
	var out: Array[MachineState] = []
	for c: Vector3i in base_cells(def, cell, rot):
		var below: MachineState = at(c + Vector3i.DOWN)
		if below != null and not out.has(below):
			out.append(below)
	return out


## The fire temperature of source at m's damper, with any bellows boost.
func _fire(m: MachineState) -> float:
	var top: float = m.source.max_temp * (1.0 + m.boost if m.boost_left > 0.0 else 1.0)
	return room_temp + (top - room_temp) * m.damper()


func _tick_firebox(m: MachineState) -> void:
	m.boost_left = maxf(0.0, m.boost_left - DT)
	if m.tank != null:
		_tick_lamp(m)
		return
	if m.burn_left <= 0.0 and m.fuel_count > 0 and m.damper_pct > 0:
		m.source = data.heat_sources[m.fuel] as HeatSourceDef
		m.burn_left = m.source.burn_seconds
		m.fuel_count -= 1
		if m.fuel_count == 0:
			m.fuel = &""
	if m.burn_left > 0.0:
		m.fire_temp = _fire(m)
		m.burn_left -= DT * m.damper()
		if m.burn_left < BURN_EPSILON:
			m.burn_left = 0.0
		m.state = MachineState.State.BURNING
	else:
		m.fire_temp = room_temp
		m.source = null
		m.state = MachineState.State.OUT


## A spirit lamp burns its fluid fuel straight from its reservoir, in proportion to the damper.
func _tick_lamp(m: MachineState) -> void:
	var hs: HeatSourceDef = data.heat_sources.get(m.tank.fluid) as HeatSourceDef
	var burn: float = hs.flask_rate * m.damper() * DT if hs != null else 0.0
	if burn > 0.0 and m.tank.amount >= burn - FluidNode.EPS:
		m.tank.remove(minf(burn, m.tank.amount))
		m.source = hs
		m.fire_temp = _fire(m)
		m.state = MachineState.State.BURNING
	else:
		m.source = null
		m.fire_temp = room_temp
		m.state = MachineState.State.OUT


func _tick_heat(m: MachineState) -> void:
	var lag: float = m.def.lag
	var bath: MachineState = bath_under(m)
	if bath != null:
		lag *= bath.def.lag_factor
	m.temp += (target_temp(m) - m.temp) * DT / lag


func _tick_bath(m: MachineState) -> void:
	var fb: MachineState = _matching_under(m.def, m.cell, m.rot, MachineDef.Kind.FIREBOX)
	if fb != null and fb.fire_temp > m.def.bath_cap and not m.tank.is_empty():
		m.tank.remove(minf(m.tank.amount, m.def.evaporate * DT))


func _tick_garden(m: MachineState) -> void:
	if int(m.stock.get(m.def.supply, 0)) >= m.def.grow_amount:
		m.progress_ticks = 0
		m.state = MachineState.State.STOCKED
		return
	m.state = MachineState.State.WORKING
	m.progress_ticks += 1
	if m.progress_ticks >= roundi(m.def.grow_seconds * TICK_HZ):
		m.progress_ticks = 0
		m.stock[m.def.supply] = m.def.grow_amount
		m.state = MachineState.State.STOCKED


## An open selling crate sells one item every sell_every seconds at sell_factor of the price.
func _tick_selling_crate(m: MachineState) -> void:
	var item: StringName = _first_solid(m.stock)
	if not is_open(m) or item == &"":
		m.progress_ticks = 0
		return
	m.progress_ticks += 1
	if m.progress_ticks >= roundi(m.def.sell_every * TICK_HZ):
		m.progress_ticks = 0
		_take(m.stock, item, 1)
		sell(item, m.def.sell_factor)


func _tick_recipe(m: MachineState) -> void:
	var r: RecipeDef = _match_recipe(m)
	if r != m.recipe:
		m.recipe = r
		m.progress_ticks = 0
		m.work = 0.0
	if r == null:
		m.state = MachineState.State.IDLE
		return
	if not _outputs_fit(m, r):
		m.state = MachineState.State.BLOCKED_PIPE if m.blocked else MachineState.State.OUTPUT_FULL
		return
	if r.heated:
		if m.temp < r.min_temp:
			m.state = MachineState.State.TOO_COLD
			return
		if m.temp > r.max_temp:
			m.state = MachineState.State.TOO_HOT
			return
		bump("band:" + String(m.def.id))
	if m.def.manual:
		m.state = MachineState.State.WORKING if m.working else MachineState.State.READY
		return
	if m.def.cooling > 0.0 and not _cool(m):
		m.state = MachineState.State.NO_COOLING
		return
	m.state = MachineState.State.WORKING
	m.progress_ticks += 1
	if m.progress_ticks >= ticks_for(r):
		m.progress_ticks = 0
		_finish_batch(m, r)


func _finish_batch(m: MachineState, r: RecipeDef) -> void:
	for k: StringName in r.inputs:
		_take(m.inputs, k, int(r.inputs[k]))
	for k: StringName in r.outputs:
		_put(m.outputs, k, int(r.outputs[k]))
		bump("made:" + String(k), int(r.outputs[k]))


func _match_recipe(m: MachineState) -> RecipeDef:
	for r: RecipeDef in data.recipes_for(m.def.id):
		var ok: bool = true
		for k: StringName in r.inputs:
			if int(m.inputs.get(k, 0)) < int(r.inputs[k]):
				ok = false
				break
		if ok:
			return r
	return null


func _outputs_fit(m: MachineState, r: RecipeDef) -> bool:
	for k: StringName in r.outputs:
		if int(m.outputs.get(k, 0)) + int(r.outputs[k]) > m.def.slot_capacity:
			return false
	return true


## One tick of cooling: def.cooling flasks a second from the cooling inlet's buffer to the
## outlet's. False when the inlet is short or the outlet has no room.
func _cool(m: MachineState) -> bool:
	var need: float = m.def.cooling * DT
	var cin: FluidNode = null
	var cout: FluidNode = null
	for i: int in m.def.ports.size():
		match m.def.ports[i].kind:
			PortDef.Kind.COOL_IN:
				cin = m.nodes[i]
			PortDef.Kind.COOL_OUT:
				cout = m.nodes[i]
	if cin == null or cin.amount < need - FluidNode.EPS or cin.fluid != m.def.cooling_fluid:
		return false
	if cout != null and (cout.room() < need - FluidNode.EPS or not cout.takes(cin.fluid)):
		return false
	var f: StringName = cin.fluid
	cin.remove(minf(need, cin.amount))
	if cout != null:
		cout.add(f, need)
	return true


# --- fluids and items ---------------------------------------------------------------------------

func is_fluid(substance: StringName) -> bool:
	var s: SubstanceDef = data.substances.get(substance) as SubstanceDef
	return s != null and s.fluid


## The first fluid among d's keys in sorted order, or "".
func first_fluid(d: Dictionary) -> StringName:
	var keys: Array = d.keys()
	keys.sort()
	for k: StringName in keys:
		if is_fluid(k):
			return k
	return &""


func _first_solid(d: Dictionary) -> StringName:
	var keys: Array = d.keys()
	keys.sort()
	for k: StringName in keys:
		if not is_fluid(k):
			return k
	return &""


## True when m takes fluid f through a pipe: a bench or vessel that uses f and has room for one
## more flask, a spirit lamp's fuel, a bath's fluid.
func fluid_room(m: MachineState, f: StringName) -> bool:
	match m.def.kind:
		MachineDef.Kind.BENCH, MachineDef.Kind.VESSEL:
			return data.is_input(m.def.id, f) and int(m.inputs.get(f, 0)) < m.def.slot_capacity
		MachineDef.Kind.FIREBOX:
			return m.tank != null and fuel_fits(m, f)
		MachineDef.Kind.BATH:
			return f == m.def.supply
	return false


## True when substance id is fuel this firebox burns: a solid fuel in a firebox, a fluid fuel in a
## spirit lamp.
func fuel_fits(m: MachineState, id: StringName) -> bool:
	return data.heat_sources.has(id) and is_fluid(id) == (m.tank != null)


## A machine behind a town unlock takes nothing until it is bought.
func is_open(m: MachineState) -> bool:
	return m.def.requires_town == &"" or town.has(m.def.requires_town)


## True when m would take one item id: fuel into a firebox, an input into a bench or vessel, a
## solid into a crate with room, goods the turning hatch buys or the pinned letter asks for.
func can_accept_item(m: MachineState, id: StringName) -> bool:
	if not is_open(m):
		return false
	match m.def.kind:
		MachineDef.Kind.FIREBOX:
			return m.tank == null and fuel_fits(m, id) and (m.fuel == &"" or m.fuel == id) \
				and m.fuel_count < m.def.slot_capacity
		MachineDef.Kind.BENCH, MachineDef.Kind.VESSEL:
			return data.is_input(m.def.id, id) and int(m.inputs.get(id, 0)) < m.def.slot_capacity
		MachineDef.Kind.CRATE:
			return not is_fluid(id) and crate_total(m) < m.def.slot_capacity
		MachineDef.Kind.HATCH:
			return hatch_takes(id)
	return false


func accept_item(m: MachineState, id: StringName) -> bool:
	if not can_accept_item(m, id):
		return false
	match m.def.kind:
		MachineDef.Kind.FIREBOX:
			m.fuel = id
			m.fuel_count += 1
		MachineDef.Kind.CRATE:
			_put(m.stock, id, 1)
			bump("delivered:" + String(id))
		MachineDef.Kind.HATCH:
			_hatch_take(id)
		_:
			_put(m.inputs, id, 1)
	return true


## The item m would put on the belt leaving port i, or "": a supply's solid, a crate's selected
## solid, or a bench's or vessel's first solid output. A crate sends only what `to`, the machine
## at the belt's far end, would take (the selected item first), so a mixed crate never jams it.
func item_out(m: MachineState, i: int, to: MachineState = null) -> StringName:
	if m.def.ports[i].kind != PortDef.Kind.BELT_OUT:
		return &""
	match m.def.kind:
		MachineDef.Kind.SUPPLY:
			return &"" if is_fluid(m.def.supply) else m.def.supply
		MachineDef.Kind.CRATE:
			var keys: Array = m.stock.keys()
			keys.sort()
			if m.stock.has(m.selected):
				keys.erase(m.selected)
				keys.push_front(m.selected)
			for k: StringName in keys:
				if not is_fluid(k) and (to == null or can_accept_item(to, k)):
					return k
			return &""
		MachineDef.Kind.BENCH, MachineDef.Kind.VESSEL:
			return _first_solid(m.outputs)
	return &""


func take_item_out(m: MachineState, id: StringName) -> void:
	match m.def.kind:
		MachineDef.Kind.SUPPLY:
			pass
		MachineDef.Kind.CRATE:
			_take(m.stock, id, 1)
		_:
			_take(m.outputs, id, 1)


# --- belts and pipes ----------------------------------------------------------------------------

## World position of a machine's base centre.
static func machine_origin(def: MachineDef, cell: Vector3i, rot: int) -> Vector3:
	var fp: Vector3i = rotated_footprint(def, rot)
	return Vector3(cell.x + fp.x * 0.5, cell.y, cell.z + fp.z * 0.5)


static func rot_basis(rot: int) -> Basis:
	return Basis(Vector3.UP, -rot * PI / 2.0)


func port_world(m: MachineState, i: int) -> Vector3:
	return machine_origin(m.def, m.cell, m.rot) + rot_basis(m.rot) * (m.def.ports[i].pos)


## The way a link leaves anchor (m, i). A joint with a link on it continues that link's line.
func port_dir(m: MachineState, i: int) -> Vector3:
	var port: PortDef = m.def.ports[i]
	if port.kind != PortDef.Kind.JOINT:
		return rot_basis(m.rot) * port.dir
	var on: Array = m.links[i] as Array
	if on.is_empty():
		return Vector3.ZERO
	var other: LinkState = on[0] as LinkState
	if other.a == m and other.a_port == i:
		return -LinkPath.tangent(other.curve, 0.0)
	return LinkPath.tangent(other.curve, other.length)


## The nearest anchor to world point p within radius that a link of kind could use:
## {"m": MachineState, "port": int}, or empty.
func anchor_near(p: Vector3, radius: float, kind: LinkDef.Kind) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = radius
	for m: MachineState in machines:
		for i: int in m.def.ports.size():
			var port: PortDef = m.def.ports[i]
			var fits: bool = port.kind == PortDef.Kind.JOINT \
				or (port.is_belt() if kind == LinkDef.Kind.BELT else port.is_pipe())
			if not fits:
				continue
			var d: float = port_world(m, i).distance_to(p)
			if d < best_d:
				best_d = d
				best = {"m": m, "port": i}
	return best


## The anchor a link of kind could use that lies nearest the ray from `from` along unit `dir`,
## within radius of it and no further along than max_t: {"m", "port"}, or empty. Ports stick out
## of their machines, so a ray can pass right by one and land on something behind it.
func anchor_on_ray(from: Vector3, dir: Vector3, max_t: float, radius: float, kind: LinkDef.Kind) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = radius
	for m: MachineState in machines:
		for i: int in m.def.ports.size():
			var port: PortDef = m.def.ports[i]
			var fits: bool = port.kind == PortDef.Kind.JOINT \
				or (port.is_belt() if kind == LinkDef.Kind.BELT else port.is_pipe())
			if not fits:
				continue
			var p: Vector3 = port_world(m, i)
			var t: float = (p - from).dot(dir)
			if t < 0.0 or t > max_t:
				continue
			var d: float = (from + dir * t).distance_to(p)
			if d < best_d:
				best_d = d
				best = {"m": m, "port": i}
	return best


## Works out a link of def id from anchor (a, ai) through bends to (b, bi). Belts run from an
## output to an input, so the ends swap when picked the other way round. Returns
## {"fit": Fit, "a", "ai", "b", "bi", "bends", "curve", "price"}; curve is null when the anchors
## themselves don't fit.
func plan_link(id: StringName, a: MachineState, ai: int, b: MachineState, bi: int,
		bends: PackedVector3Array = PackedVector3Array()) -> Dictionary:
	var out: Dictionary = {"fit": Fit.OK, "a": a, "ai": ai, "b": b, "bi": bi, "bends": bends,
		"curve": null, "price": 0}
	var def: LinkDef = data.links.get(id) as LinkDef
	if def == null or a == null or b == null:
		out["fit"] = Fit.NOT_PLACEABLE
		return out
	var pa: PortDef = a.def.ports[ai]
	var pb: PortDef = b.def.ports[bi]
	var belt: bool = def.kind == LinkDef.Kind.BELT
	for p: PortDef in [pa, pb]:
		if p.kind != PortDef.Kind.JOINT and (p.is_belt() != belt or p.is_pipe() == belt):
			out["fit"] = Fit.WRONG_PORT
			return out
	if a == b and ai == bi:
		out["fit"] = Fit.WRONG_PORT
		return out
	if pa.is_in() or pb.is_out():
		var t: MachineState = a
		a = b
		b = t
		var ti: int = ai
		ai = bi
		bi = ti
		var tp: PortDef = pa
		pa = pb
		pb = tp
		var rev: PackedVector3Array = bends.duplicate()
		rev.reverse()
		bends = rev
		out.merge({"a": a, "ai": ai, "b": b, "bi": bi, "bends": bends}, true)
	if pa.is_in() or pb.is_out():
		out["fit"] = Fit.WRONG_WAY
		return out
	if not _anchor_free(a, ai, belt, true) or not _anchor_free(b, bi, belt, false):
		out["fit"] = Fit.PORT_TAKEN
		return out
	var c: Curve3D = LinkPath.make(port_world(a, ai), port_dir(a, ai), bends, port_world(b, bi), port_dir(b, bi))
	out["curve"] = c
	var length: float = c.get_baked_length()
	out["price"] = ceili(length) * def.price_per_m
	out["fit"] = _check_path(def, c, a, b)
	if out["fit"] == Fit.OK and coin < int(out["price"]):
		out["fit"] = Fit.CANT_AFFORD
	return out


## A joint holds two links, and a belt may arrive on it once and leave it once. Any other port
## holds one link.
func _anchor_free(m: MachineState, i: int, belt: bool, leaving: bool) -> bool:
	var on: Array = m.links[i] as Array
	if m.def.ports[i].kind != PortDef.Kind.JOINT:
		return on.is_empty()
	if on.size() >= 2:
		return false
	if belt:
		return (logistics.belt_leaving(m, i) if leaving else logistics.belt_arriving(m, i)) == null
	return true


func _check_path(def: LinkDef, c: Curve3D, a: MachineState, b: MachineState) -> Fit:
	var length: float = c.get_baked_length()
	if length > def.max_length:
		return Fit.TOO_LONG
	var pts: PackedVector3Array = LinkPath.samples(c)
	var top: float = size.y + CEILING_MARGIN
	for k: int in pts.size():
		var p: Vector3 = pts[k]
		if p.x < 0.0 or p.z < 0.0 or p.x > size.x or p.z > size.z or p.y < 0.0 or p.y > top:
			return Fit.OUT_OF_BOUNDS
		if _blocked.has(Vector3i(p.floor())):
			return Fit.BLOCKED
		var along: float = length * k / maxf(1.0, pts.size() - 1)
		if along < END_CLEARANCE or along > length - END_CLEARANCE:
			continue
		var hit: MachineState = at(Vector3i(p.floor()))
		if hit == null:
			continue
		# A post's or drain's anchor sits inside its own cell, so the path may enter that cell
		# near the anchor.
		var near_a: bool = hit == a and p.distance_to(pts[0]) <= OWN_CELL_REACH
		var near_b: bool = hit == b and p.distance_to(pts[pts.size() - 1]) <= OWN_CELL_REACH
		if not near_a and not near_b:
			return Fit.BLOCKED
	if def.max_slope < 90.0 and LinkPath.max_slope(c) > def.max_slope + LinkPath.SLOPE_TOLERANCE:
		return Fit.TOO_STEEP
	if LinkPath.min_radius(c) < def.min_radius:
		return Fit.TOO_TIGHT
	return Fit.OK


func can_link(id: StringName, a: MachineState, ai: int, b: MachineState, bi: int,
		bends: PackedVector3Array = PackedVector3Array()) -> Fit:
	return plan_link(id, a, ai, b, bi, bends)["fit"]


func add_link(id: StringName, a: MachineState, ai: int, b: MachineState, bi: int,
		bends: PackedVector3Array = PackedVector3Array()) -> LinkState:
	var plan: Dictionary = plan_link(id, a, ai, b, bi, bends)
	if plan["fit"] != Fit.OK:
		return null
	var l: LinkState = LinkState.new()
	l.def = data.links[id] as LinkDef
	l.a = plan["a"]
	l.a_port = plan["ai"]
	l.b = plan["b"]
	l.b_port = plan["bi"]
	l.bends = plan["bends"]
	l.curve = plan["curve"]
	l.length = l.curve.get_baked_length()
	l.paid = plan["price"]
	coin -= l.paid
	if not l.is_belt():
		l.pool = FluidNode.new(maxf(0.1, l.length * l.def.flasks_per_m))
	for p: Vector3 in LinkPath.samples(l.curve, 0.25):
		l.cells[Vector3i(p.floor())] = true
	for c: Vector3i in l.cells:
		_link_cells[c] = int(_link_cells.get(c, 0)) + 1
	(l.a.links[l.a_port] as Array).append(l)
	(l.b.links[l.b_port] as Array).append(l)
	logistics.links.append(l)
	logistics.mark_dirty()
	link_added.emit(l)
	return l


## Removes l and refunds it. Items on a belt drop in a crate on the floor under its middle when
## that cell is free; fluid in a pipe is lost.
func remove_link(l: LinkState) -> bool:
	if not logistics.links.has(l):
		return false
	var items: Dictionary = {}
	for k: StringName in l.item_ids:
		_put(items, k, 1)
	_drop_link(l)
	if items.is_empty() or not data.machines.has(CRATE_ID):
		return true
	var mid: Vector3 = l.curve.sample_baked(l.length * 0.5)
	var cell: Vector3i = Vector3i(floori(mid.x), 0, floori(mid.z))
	if in_bounds(cell) and not _cells.has(cell) and not _link_cells.has(cell):
		var crate: MachineState = _add(data.machines[CRATE_ID] as MachineDef, cell, 0)
		crate.stock = items
	return true


func _drop_link(l: LinkState) -> void:
	coin += l.paid
	(l.a.links[l.a_port] as Array).erase(l)
	(l.b.links[l.b_port] as Array).erase(l)
	for c: Vector3i in l.cells:
		var n: int = int(_link_cells.get(c, 0)) - 1
		if n > 0:
			_link_cells[c] = n
		else:
			_link_cells.erase(c)
	logistics.links.erase(l)
	logistics.mark_dirty()
	link_removed.emit(l)


func set_valve(m: MachineState, open: bool) -> void:
	m.valve_open = open


# --- player actions -----------------------------------------------------------------------------

## What one interaction moves: PUT puts the hand's item into the machine, TAKE takes one into the hand.
enum Act { NONE, PUT, TAKE }
## Which part of a machine the hand reaches. BODY takes inputs. OUTPUT, a bench's or vessel's
## tray, gives up outputs. WORK is a part worked by hand (the mortar's bowl, a firebox door): a
## press there moves nothing, because the view's MachineWork does that part's moves itself.
enum Port { BODY, OUTPUT, WORK }


## Interact with part port of m using hand h. Returns true when anything moved.
func interact(m: MachineState, h: int, port: Port = Port.BODY) -> bool:
	return _move(m, h, port, true)["act"] != Act.NONE


## What interact(m, h, port) would do, without doing it: {"act": Act, "item": StringName}.
func plan(m: MachineState, h: int, port: Port = Port.BODY) -> Dictionary:
	return _move(m, h, port, false)


## Plans one interaction of hand h with m and carries it out when apply is true.
func _move(m: MachineState, h: int, port: Port, apply: bool) -> Dictionary:
	if port == Port.WORK:
		return _mv(Act.NONE, &"")
	match m.def.kind:
		MachineDef.Kind.FIREBOX:
			if m.tank != null:
				return _move_pour(m, h, apply)
			return _move_firebox(m, h, apply)
		MachineDef.Kind.SUPPLY:
			return _move_supply(m, h, apply)
		MachineDef.Kind.CRATE:
			if not is_open(m):
				return _mv(Act.NONE, &"")
			return _move_crate(m, h, apply)
		MachineDef.Kind.TANK:
			return _move_tank(m, h, apply)
		MachineDef.Kind.BATH:
			return _move_pour(m, h, apply)
		MachineDef.Kind.HATCH:
			return _move_hatch(m, h, apply)
		MachineDef.Kind.JUNCTION, MachineDef.Kind.VALVE, MachineDef.Kind.DRAIN, MachineDef.Kind.SUPPORT, \
				MachineDef.Kind.GARDEN, MachineDef.Kind.DESK, MachineDef.Kind.BOARD, MachineDef.Kind.BELLOWS:
			return _mv(Act.NONE, &"")
		_:
			if port == Port.OUTPUT:
				return _move_output(m, h, apply)
			return _move_body(m, h, apply)


static func _mv(act: Act, item: StringName) -> Dictionary:
	return {"act": act, "item": item}


## Output tray: an empty hand takes the first output, a hand holding an output tops it up.
func _move_output(m: MachineState, h: int, apply: bool) -> Dictionary:
	var held: StringName = hands.ids[h]
	var k: StringName = held
	if held == &"":
		if m.outputs.is_empty():
			return _mv(Act.NONE, &"")
		k = m.outputs.keys()[0] as StringName
	if not m.outputs.has(k) or hands.room_for(h, k) <= 0:
		return _mv(Act.NONE, &"")
	if apply:
		_take_into_hand(m.outputs, k, h)
	return _mv(Act.TAKE, k)


## Body: a held input goes in. An empty hand takes inputs back out of a vessel; at a manual
## machine an empty hand works it instead (set_working), so a press moves nothing.
func _move_body(m: MachineState, h: int, apply: bool) -> Dictionary:
	var held: StringName = hands.ids[h]
	if held != &"" and data.is_input(m.def.id, held):
		var n: int = mini(hands.counts[h], m.def.slot_capacity - int(m.inputs.get(held, 0)))
		if n <= 0:
			return _mv(Act.NONE, &"")
		if apply:
			hands.take(h, n)
			_put(m.inputs, held, n)
		return _mv(Act.PUT, held)
	if held == &"" and not m.def.manual and not m.inputs.is_empty():
		var k: StringName = m.inputs.keys()[0] as StringName
		if apply:
			_take_into_hand(m.inputs, k, h)
		return _mv(Act.TAKE, k)
	return _mv(Act.NONE, &"")


func _move_firebox(m: MachineState, h: int, apply: bool) -> Dictionary:
	var held: StringName = hands.ids[h]
	if held != &"" and fuel_fits(m, held) and (m.fuel == &"" or m.fuel == held):
		var n: int = mini(hands.counts[h], m.def.slot_capacity - m.fuel_count)
		if n <= 0:
			return _mv(Act.NONE, &"")
		if apply:
			hands.take(h, n)
			m.fuel = held
			m.fuel_count += n
		return _mv(Act.PUT, held)
	if m.fuel_count > 0 and hands.room_for(h, m.fuel) > 0:
		var fuel: StringName = m.fuel
		if apply:
			m.fuel_count -= hands.add(h, m.fuel, m.fuel_count)
			if m.fuel_count == 0:
				m.fuel = &""
		return _mv(Act.TAKE, fuel)
	return _mv(Act.NONE, &"")


## Same item in hand: top it up, or put it all back when the stack is full. Empty hand: take a stack.
func _move_supply(m: MachineState, h: int, apply: bool) -> Dictionary:
	var held: StringName = hands.ids[h]
	var item: StringName = m.def.supply
	if held == &"" or (held == item and hands.room_for(h, item) > 0):
		if apply:
			hands.add(h, item, data.stack_size(item))
		return _mv(Act.TAKE, item)
	if held == item:
		if apply:
			hands.take(h, hands.counts[h])
		return _mv(Act.PUT, item)
	return _mv(Act.NONE, &"")


## A flask of the tank's fluid goes in while it has room; an empty hand fills a flask.
func _move_tank(m: MachineState, h: int, apply: bool) -> Dictionary:
	var held: StringName = hands.ids[h]
	if held != &"":
		if not is_fluid(held) or not m.tank.takes(held) or m.tank.room() < 1.0 - FluidNode.EPS:
			return _mv(Act.NONE, &"")
		if apply:
			hands.take(h, 1)
			m.tank.add(held, 1.0)
		return _mv(Act.PUT, held)
	if m.tank.amount < 1.0 - FluidNode.EPS:
		return _mv(Act.NONE, &"")
	var f: StringName = m.tank.fluid
	if apply:
		hands.add(h, f, 1)
		m.tank.remove(minf(1.0, m.tank.amount))
	return _mv(Act.TAKE, f)


## A flask the machine takes by pipe (a lamp's fuel, a bath's water) can be poured in by hand.
func _move_pour(m: MachineState, h: int, apply: bool) -> Dictionary:
	var held: StringName = hands.ids[h]
	if held == &"" or not fluid_room(m, held) or not m.tank.takes(held) \
			or m.tank.room() < 1.0 - FluidNode.EPS:
		return _mv(Act.NONE, &"")
	if apply:
		hands.take(h, 1)
		m.tank.add(held, 1.0)
	return _mv(Act.PUT, held)


## The whole held stack goes in, as long as the hatch keeps taking it.
func _move_hatch(m: MachineState, h: int, apply: bool) -> Dictionary:
	var held: StringName = hands.ids[h]
	if held == &"" or not can_accept_item(m, held):
		return _mv(Act.NONE, &"")
	if apply:
		while hands.ids[h] == held and can_accept_item(m, held):
			hands.take(h, 1)
			_hatch_take(held)
	return _mv(Act.PUT, held)


func _move_crate(m: MachineState, h: int, apply: bool) -> Dictionary:
	var held: StringName = hands.ids[h]
	if held != &"" and is_fluid(held):
		return _mv(Act.NONE, &"")
	if held != &"":
		var n: int = mini(hands.counts[h], m.def.slot_capacity - crate_total(m))
		if n > 0:
			if apply:
				_put(m.stock, held, hands.take(h, n))
				m.selected = held
			return _mv(Act.PUT, held)
		return _mv(Act.NONE, &"")
	var pick: StringName = m.selected
	if not m.stock.has(pick):
		var keys: Array = m.stock.keys()
		keys.sort()
		if keys.is_empty():
			return _mv(Act.NONE, &"")
		pick = keys[0] as StringName
	if apply:
		m.selected = pick
		_take_into_hand(m.stock, pick, h)
	return _mv(Act.TAKE, pick)


static func crate_total(m: MachineState) -> int:
	var total: int = 0
	for k: StringName in m.stock:
		total += int(m.stock[k])
	return total


## Step the crate's selected substance. dir 0 picks the first if the selection is gone.
func cycle_crate(m: MachineState, dir: int) -> void:
	var keys: Array = m.stock.keys()
	keys.sort()
	if keys.is_empty():
		m.selected = &""
		return
	var i: int = keys.find(m.selected)
	if i < 0:
		m.selected = keys[0] as StringName
		return
	m.selected = keys[posmod(i + dir, keys.size())] as StringName


func set_damper(m: MachineState, pct: int) -> void:
	m.damper_pct = clampi(pct, 0, 100)


func set_working(m: MachineState, on: bool) -> void:
	m.working = on


## True when hand h can start work at part port of m: the part is a work part and the hand is empty.
func can_work(m: MachineState, h: int, port: Port) -> bool:
	return m != null and port == Port.WORK and hands.is_empty(h)


## True when hand h holds something put_one(m, h) would take: fuel for a firebox, an input for a
## bench or vessel, with room for one more.
func can_put_one(m: MachineState, h: int) -> bool:
	var held: StringName = hands.ids[h]
	if held == &"" or m.def.kind == MachineDef.Kind.CRATE:
		return false
	return can_accept_item(m, held)


## Moves one item from hand h into m (a log into a firebox, a herb into a bowl). Returns true if moved.
func put_one(m: MachineState, h: int) -> bool:
	if not can_put_one(m, h):
		return false
	var held: StringName = hands.ids[h]
	hands.take(h, 1)
	return accept_item(m, held)


## The first hand that can put_one into m, or -1.
func hand_to_put(m: MachineState) -> int:
	for h: int in Hands.COUNT:
		if can_put_one(m, h):
			return h
	return -1


## The first hand that can take m's outputs (empty, or holding the same with room), or -1.
func hand_to_take(m: MachineState) -> int:
	for h: int in Hands.COUNT:
		if _move_output(m, h, false)["act"] == Act.TAKE:
			return h
	return -1


## Takes m's outputs into hand h, as a press at the output tray would.
func take_output(m: MachineState, h: int) -> bool:
	return _move_output(m, h, true)["act"] == Act.TAKE


## Turns a manual machine by `turns` (pestle or crank turns). Each recipe.turns finishes a batch;
## the rest carries over. No turns count while nothing can be made. Returns batches finished.
func turn(m: MachineState, turns: float) -> int:
	if not m.def.manual or turns <= 0.0:
		return 0
	var done: int = 0
	m.work += turns
	while true:
		var r: RecipeDef = _match_recipe(m)
		if r != m.recipe:
			m.recipe = r
		if r == null or not _outputs_fit(m, r) or r.turns <= 0.0:
			m.work = 0.0
			break
		if m.work < r.turns:
			break
		m.work -= r.turns
		_finish_batch(m, r)
		done += 1
	return done


## Picks one of a garden bed's crop into hand h. Returns true if picked.
func harvest(m: MachineState, h: int) -> bool:
	if m.def.kind != MachineDef.Kind.GARDEN:
		return false
	var k: StringName = m.def.supply
	if int(m.stock.get(k, 0)) <= 0 or hands.room_for(h, k) <= 0:
		return false
	hands.add(h, k, 1)
	_take(m.stock, k, 1)
	bump("harvested:" + String(k))
	return true


## One stroke of a bellows: each firebox beside it gets boost_seconds more boost, up to boost_max.
## Returns how many fireboxes it reached.
func pump(m: MachineState) -> int:
	if m.def.kind != MachineDef.Kind.BELLOWS:
		return 0
	var boxes: Array[MachineState] = fireboxes_beside(m)
	for fb: MachineState in boxes:
		fb.boost = m.def.boost
		fb.boost_left = minf(fb.boost_left + m.def.boost_seconds, m.def.boost_max)
	return boxes.size()


# --- trade --------------------------------------------------------------------------------------

func _tick_trade() -> void:
	for k: StringName in prices:
		var base: float = data.price_of(k)
		prices[k] = minf(base, float(prices[k]) + base * data.workshop.price_recover * DT)
	_tick_deliveries()
	if letters.size() >= data.workshop.max_letters:
		_letter_due = tick_count + roundi(data.workshop.letter_seconds * TICK_HZ)
	elif tick_count >= _letter_due and not data.commissions.is_empty():
		_letter_due = tick_count + roundi(data.workshop.letter_seconds * TICK_HZ)
		_post_letter()


## Adds the next commission in order that is not already open. The list repeats.
func _post_letter() -> void:
	var n: int = data.commissions.size()
	for i: int in n:
		var c: CommissionDef = data.commissions[(_letter_next + i) % n]
		if letters.any(func(l: Letter) -> bool: return l.def == c):
			continue
		_letter_next = (_letter_next + i + 1) % n
		var l: Letter = Letter.new(c)
		letters.append(l)
		letter_arrived.emit(l)
		return


## Seconds until the next letter, or -1 while the board is full.
func letter_due_in() -> float:
	if letters.size() >= data.workshop.max_letters:
		return -1.0
	return maxf(0.0, (_letter_due - tick_count) * DT)


## Seconds until the first order on its way reaches the hatch, or -1 when none is.
func delivery_due_in() -> float:
	var best: int = -1
	for d: Dictionary in deliveries:
		var due: int = int(d["due"])
		if best < 0 or due < best:
			best = due
	return -1.0 if best < 0 else maxf(0.0, (best - tick_count) * DT)


## Pins letter l to the turning hatch, or unpins with null.
func pin(l: Letter) -> void:
	pinned = l if letters.has(l) else null


## Pays coin into the till; fractions wait until they add up to a whole coin.
func pay(amount: float) -> void:
	_coin_part += amount
	var whole: int = floori(_coin_part + 0.000001)
	coin += whole
	_coin_part -= whole


func price(id: StringName) -> float:
	return float(prices.get(id, 0.0))


## True when the turning hatch takes id: the pinned letter still asks for it, or it has a price.
func hatch_takes(id: StringName) -> bool:
	return (pinned != null and pinned.needs(id) > 0) or prices.has(id)


func _hatch_take(id: StringName) -> void:
	if pinned != null and pinned.needs(id) > 0:
		pinned.got[id] = int(pinned.got.get(id, 0)) + 1
		if pinned.is_filled():
			_fill(pinned)
		return
	sell(id)


## Sells one id at its current price x factor, and drops the price.
func sell(id: StringName, factor: float = 1.0) -> bool:
	if not prices.has(id):
		return false
	var p: float = price(id)
	pay(p * factor)
	prices[id] = p * (1.0 - data.workshop.price_drop)
	bump("sold:" + String(id))
	sold.emit(id, p * factor)
	return true


func _fill(l: Letter) -> void:
	coin += l.def.coin
	gold += l.def.gold
	letters.erase(l)
	if pinned == l:
		pinned = null
	bump("commissions")
	commission_filled.emit(l)


## The catalogue pages open now.
func catalogue() -> Array[CatalogPageDef]:
	var out: Array[CatalogPageDef] = []
	for p: CatalogPageDef in data.pages:
		if p.requires_town == &"" or town.has(p.requires_town):
			out.append(p)
	return out


## Coin for one id from an open page, or -1.
func catalogue_price(id: StringName) -> int:
	for p: CatalogPageDef in catalogue():
		if p.items.has(id):
			return int(p.items[id])
	return -1


## The best bulk deal bought: {"size": int, "discount": float}, size 0 when none.
func bulk_deal() -> Dictionary:
	var best: Dictionary = {"size": 0, "discount": 0.0}
	for k: StringName in town:
		var t: TownDef = data.town_def(k)
		if t != null and t.bulk_size > 0 and t.bulk_discount > float(best["discount"]):
			best = {"size": t.bulk_size, "discount": t.bulk_discount}
	return best


## Coin for n of id: each full bulk lot at the bulk discount, the rest at the page price. -1 when
## id is on no open page.
func order_cost(id: StringName, n: int) -> int:
	var unit: int = catalogue_price(id)
	if unit < 0:
		return -1
	var deal: Dictionary = bulk_deal()
	var lot: int = int(deal["size"])
	if lot <= 0:
		return unit * n
	var lot_price: int = roundi(lot * unit * (1.0 - float(deal["discount"])))
	return (n / lot) * lot_price + (n % lot) * unit


func order_total(lines: Dictionary) -> int:
	var total: int = 0
	for k: StringName in lines:
		var c: int = order_cost(k, int(lines[k]))
		if c < 0:
			return -1
		total += c
	return total


func can_order(lines: Dictionary) -> Fit:
	var any: bool = false
	for k: StringName in lines:
		if int(lines[k]) > 0:
			any = true
	if not any:
		return Fit.NOTHING_THERE
	var total: int = order_total(lines)
	if total < 0:
		return Fit.LOCKED
	if coin < total:
		return Fit.CANT_AFFORD
	return Fit.OK


## Pays for lines (substance -> count) and posts the order. The crates reach the delivery hatch
## after delivery_seconds().
func order(lines: Dictionary) -> bool:
	if can_order(lines) != Fit.OK:
		return false
	coin -= order_total(lines)
	var items: Dictionary = {}
	for k: StringName in lines:
		if int(lines[k]) > 0:
			items[k] = int(lines[k])
			bump("ordered:" + String(k), int(lines[k]))
	deliveries.append({"due": tick_count + roundi(delivery_seconds() * TICK_HZ), "items": items})
	return true


func delivery_seconds() -> float:
	var s: float = data.workshop.delivery_seconds
	for k: StringName in town:
		var t: TownDef = data.town_def(k)
		if t != null and t.delivery_seconds > 0.0:
			s = minf(s, t.delivery_seconds)
	return s


func delivery_hatch() -> MachineState:
	for m: MachineState in machines:
		if m.def.id == data.workshop.delivery_machine:
			return m
	return null


## Due orders go into the delivery hatch as far as it has room; the rest waits there.
func _tick_deliveries() -> void:
	if deliveries.is_empty():
		return
	var hatch: MachineState = delivery_hatch()
	if hatch == null:
		return
	var done: Array[Dictionary] = []
	for d: Dictionary in deliveries:
		if tick_count < int(d["due"]):
			continue
		var items: Dictionary = d["items"]
		var landed: Dictionary = {}
		for k: StringName in items.keys():
			var n: int = mini(int(items[k]), hatch.def.slot_capacity - crate_total(hatch))
			if n <= 0:
				continue
			_put(hatch.stock, k, n)
			_put(landed, k, n)
			_take(items, k, n)
		if not landed.is_empty():
			delivered.emit(landed)
		if items.is_empty():
			done.append(d)
	for d: Dictionary in done:
		deliveries.erase(d)


func can_buy_town(id: StringName) -> Fit:
	var t: TownDef = data.town_def(id)
	if t == null:
		return Fit.NOT_PLACEABLE
	if town.has(id):
		return Fit.OWNED
	if gold < t.gold:
		return Fit.CANT_AFFORD
	return Fit.OK


func buy_town(id: StringName) -> bool:
	if can_buy_town(id) != Fit.OK:
		return false
	var t: TownDef = data.town_def(id)
	gold -= t.gold
	town[id] = true
	town_bought.emit(t)
	return true


func _take_into_hand(from: Dictionary, k: StringName, h: int) -> int:
	var got: int = hands.add(h, k, int(from.get(k, 0)))
	_take(from, k, got)
	return got


static func _put(d: Dictionary, k: StringName, n: int) -> void:
	if n <= 0:
		return
	d[k] = int(d.get(k, 0)) + n


static func _take(d: Dictionary, k: StringName, n: int) -> void:
	var left: int = int(d.get(k, 0)) - n
	if left > 0:
		d[k] = left
	else:
		d.erase(k)
