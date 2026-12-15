extends Node3D
## Every item on every belt, one MultiMeshInstance3D per item type. Items slide between slots by
## the sim's `ready` tick and Game.tick_fraction(), follow the arc on corners, and an item that
## comes onto a belt from the side slides in from that side.
##
## Items never pass through a rail or a fitting: one that crosses a belt's side rail is lifted over
## it and set down on the surface past it. An item the sim holds on a belt is drawn whole at its belt
## position, so one a machine puts out first shows with its back in the fitting's mouth, and one
## waiting for a machine sits at the belt's end with its front in the mouth. Once the machine has
## taken it, it goes on into the fitting at belt speed from where it was last drawn and shrinks to
## nothing at the back, since a fitting is shallower than an item is long.
##
## Once per sim tick each item's place at this tick and the next is worked out from
## Sim.belt_items_packed(); each frame only moves it along the line between the two. A corner's arc
## is cut into one chord per tick, which at 10 ticks a corner strays under 2 mm from the arc.
##
## A splitter's front item turns toward the output it will most likely take: BeltNet hands items
## to the left, front and right outputs in turn, so the next one after the output last seen to take
## an item, skipping outputs with nothing there to take it. When the guess is wrong (the output was
## full, or a load reset the turn) the item slides from where it was drawn instead of jumping.

const Placement = preload("res://scripts/views/placement.gd")
const ItemMeshes = preload("res://scripts/views/item_meshes.gd")

## Floats per instance in a MultiMesh buffer: a 3 x 4 transform, row by row.
const STRIDE: int = 12


## An item a machine took from a belt's end, drawn going on into the fitting and shrinking.
class Ghost:
	extends RefCounted
	## Where it was last drawn on the belt, at tick time `t0`.
	var at: Vector3
	var t0: float = 0.0
	## Unit direction into the fitting, and how far past the mouth `at` is along it.
	var way: Vector3
	var u0: float = 0.0
	## Metres a tick, the belt's speed.
	var speed: float = 0.0
	var depth: float = 0.0
	var c: float = 1.0
	var s: float = 0.0

	func inside(t: float) -> float:
		return u0 + speed * (t - t0)


class Layer:
	extends RefCounted
	var node: MultiMeshInstance3D
	## The furthest the item's mesh reaches from its origin across the ground, along x or z.
	var reach: float = 0.0
	var count: int = 0
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var start: PackedVector3Array = PackedVector3Array()
	var delta: PackedVector3Array = PackedVector3Array()
	## Items a machine has taken, drawn after the `count` belt items.
	var ghosts: Array[Ghost] = []


## Cell -> Placement.BeltGeo for every built belt and splitter. Views keeps it current.
var geo: Dictionary = {}

var _items_tick: int = -1
var _fraction: float = 0.0
## Item index (data.item_ids) -> its Layer, or null before it is first drawn.
var _layers: Array[Layer] = []
## The packed arrays of the last tick read.
var _xs: PackedInt32Array = PackedInt32Array()
var _zs: PackedInt32Array = PackedInt32Array()
var _slots: PackedInt32Array = PackedInt32Array()
var _kinds: PackedInt32Array = PackedInt32Array()
## Per item: its place in its type's layer.
var _item_index: PackedInt32Array = PackedInt32Array()
## Cell -> [ready, side, start] for the item in its back slot: the side it came in by, and where
## it starts when that is not the edge (a Vector3, or null).
var _entries: Dictionary = {}
## Cell -> ready of the item in its front slot, this tick and the tick before.
var _front_now: Dictionary = {}
var _front_before: Dictionary = {}
## Cell -> what can feed it, see _sources_of().
var _sources: Dictionary = {}
## Splitter cell -> the output (0 left, 1 front, 2 right) it is thought to use next.
var _split_next: Dictionary = {}
## Splitter cell -> the side its front item was drawn heading for at the last read.
var _split_aim: Dictionary = {}
## Splitter cell -> the outputs that have something to take an item, see _split_outs().
var _split_open: Dictionary = {}
## True when the fittings and side feeds on each cell's edges must be read again, see _link().
var _links_stale: bool = true
## Cells an inserter takes from -> Array of those inserters' ids, read by _link().
var _pick_cells: Dictionary = {}
## Pick cell -> {item index: where its front-most item of that type stood at the end of the
## interval drawn before the last read}.
var _picks_before: Dictionary = {}
## Inserter id -> the item it held at the last read, for each inserter in _pick_cells.
var _held: Dictionary = {}
## Cell whose exit opens into a machine's fitting -> [ready, item index, instance] of its front
## item at the last read.
var _waiting: Dictionary = {}


## Forgets everything drawn; the next frame reads the sim afresh.
func clear() -> void:
	geo.clear()
	_xs = PackedInt32Array()
	_zs = PackedInt32Array()
	_slots = PackedInt32Array()
	_kinds = PackedInt32Array()
	_item_index.clear()
	_entries.clear()
	_front_now.clear()
	_front_before.clear()
	_sources.clear()
	_split_next.clear()
	_split_aim.clear()
	_split_open.clear()
	_pick_cells.clear()
	_picks_before.clear()
	_held.clear()
	_waiting.clear()
	_links_stale = true
	_items_tick = -1
	for layer: Layer in _layers:
		if layer != null:
			layer.count = 0
			layer.ghosts.clear()
			layer.node.multimesh.visible_instance_count = 0


## Items drawn on belts across every item type, not counting the ones going into a machine.
func drawn_count() -> int:
	var n: int = 0
	for layer: Layer in _layers:
		if layer != null:
			n += maxi(layer.node.multimesh.visible_instance_count - layer.ghosts.size(), 0)
	return n


## Items drawn going into a machine that has taken them.
func ghost_count() -> int:
	var n: int = 0
	for layer: Layer in _layers:
		if layer != null:
			n += layer.ghosts.size()
	return n


## Items read at the last tick, in Sim.belt_items() order.
func item_count() -> int:
	return _xs.size()


func item_cell(i: int) -> Vector2i:
	return Vector2i(_xs[i], _zs[i])


func item_slot(i: int) -> int:
	return _slots[i]


## Where item `i` was drawn this frame.
func item_position(i: int) -> Vector3:
	var layer: Layer = _layers[_kinds[i]]
	var j: int = _item_index[i]
	return layer.start[j] + layer.delta[j] * _fraction


## Re-reads the items when the sim has moved on, then places them `fraction` past its tick.
func draw(sim: Sim, fraction: float) -> void:
	if sim.tick != _items_tick:
		_read(sim)
	_fraction = fraction
	for layer: Layer in _layers:
		if layer == null:
			continue
		# Taken off the layer while written so the packed array is not copied on the first write.
		var buf: PackedFloat32Array = layer.buffer
		layer.buffer = PackedFloat32Array()
		var start: PackedVector3Array = layer.start
		var delta: PackedVector3Array = layer.delta
		for j: int in range(layer.count):
			var o: Vector3 = start[j] + delta[j] * fraction
			var b: int = j * STRIDE
			buf[b + 3] = o.x
			buf[b + 7] = o.y
			buf[b + 11] = o.z
		var t: float = float(_items_tick) + fraction
		for n: int in range(layer.ghosts.size()):
			var g: Ghost = layer.ghosts[n]
			var u: float = g.inside(t)
			var o: Vector3 = g.at + g.way * (u - g.u0)
			var k: float = _mouth_scale(g.depth, u, layer.reach)
			var b: int = (layer.count + n) * STRIDE
			buf[b] = g.c * k
			buf[b + 2] = g.s * k
			buf[b + 3] = o.x
			buf[b + 5] = k
			buf[b + 7] = o.y
			buf[b + 8] = -g.s * k
			buf[b + 10] = g.c * k
			buf[b + 11] = o.z
		layer.buffer = buf
		layer.node.multimesh.buffer = buf
		layer.node.multimesh.visible_instance_count = layer.count + layer.ghosts.size()


## Called by Views when anything is built, removed or turned: which sides can feed a cell, and
## which outputs a splitter has, may have changed.
func layout_changed() -> void:
	_sources.clear()
	_split_open.clear()
	_links_stale = true


## Where the front-most `item` on belt `cell` stood at the end of the last tick it was on the belt,
## as drawn: an inserter view asks on the tick its hand takes the item, so the item it shows can
## start from there. Vector3.INF when there was none.
func picked_from(sim: Sim, cell: Vector2i, item: StringName) -> Vector3:
	var kind: int = sim.data.item_ids.find(item)
	var ends: Dictionary = _picks_before.get(cell, {}) if _items_tick == sim.tick else _pick_ends(cell)
	var at: Variant = ends.get(kind)
	return at as Vector3 if at != null else Vector3.INF


## {item index: end-of-interval position of the front-most item of that type on `cell`} from the
## items read last.
func _pick_ends(cell: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	var best: Dictionary = {}
	for i: int in range(_xs.size()):
		if _xs[i] != cell.x or _zs[i] != cell.y:
			continue
		var k: int = _kinds[i]
		if int(best.get(k, -1)) >= _slots[i]:
			continue
		best[k] = _slots[i]
		var layer: Layer = _layers[k]
		var j: int = _item_index[i]
		out[k] = layer.start[j] + layer.delta[j]
	return out


func _read(sim: Sim) -> void:
	if _links_stale:
		_link(sim)
	_picks_before.clear()
	if not _pick_cells.is_empty():
		for i: int in range(_xs.size()):
			var at: Vector2i = Vector2i(_xs[i], _zs[i])
			if not _pick_cells.has(at):
				continue
			var ends: Dictionary = _picks_before.get(at, {})
			_picks_before[at] = ends
			var k: int = _kinds[i]
			# Sim order is slot ascending within a cell, so the last seen is the front-most.
			var layer: Layer = _layers[k]
			var j: int = _item_index[i]
			ends[k] = layer.start[j] + layer.delta[j]
	# Where each fitting's waiting item was last drawn, in case its machine took it this tick:
	# [cell, ready, item index, position, cos yaw, sin yaw].
	var last_drawn: float = float(_items_tick) + _fraction
	var left: Array[Array] = []
	for cell: Vector2i in _waiting:
		var w: Array = _waiting[cell]
		var kind: int = w[1]
		var j: int = w[2]
		var layer: Layer = _layers[kind]
		left.append([cell, int(w[0]), kind, layer.start[j] + layer.delta[j] * _fraction, layer.buffer[j * STRIDE], layer.buffer[j * STRIDE + 2]])
	_waiting = {}
	_items_tick = sim.tick
	var packed: Dictionary = sim.belt_items_packed()
	_xs = packed["x"]
	_zs = packed["z"]
	_slots = packed["slot"]
	_kinds = packed["item"]
	var readies: PackedInt64Array = packed["ready"]
	var n: int = _xs.size()
	var kinds_total: int = sim.data.item_ids.size()
	if _layers.size() < kinds_total:
		_layers.resize(kinds_total)
	var per_kind: PackedInt32Array = PackedInt32Array()
	per_kind.resize(kinds_total)
	var sides: PackedInt32Array = PackedInt32Array()
	sides.resize(n)
	var geos: Array[Placement.BeltGeo] = []
	geos.resize(n)
	var fresh: PackedInt32Array = PackedInt32Array()
	## Item index -> the point it starts from instead of an edge.
	var starts: Dictionary = {}
	_front_before = _front_now
	_front_now = {}
	for i: int in range(n):
		var cell: Vector2i = Vector2i(_xs[i], _zs[i])
		var slot: int = _slots[i]
		var ready: int = readies[i]
		per_kind[_kinds[i]] += 1
		var g: Placement.BeltGeo = geo.get(cell)
		geos[i] = g
		sides[i] = -1
		if g == null:
			continue
		if slot == g.slots - 1:
			_front_now[cell] = ready
		if slot == 0:
			var e: Variant = _entries.get(cell)
			if e != null and int((e as Array)[0]) == ready:
				sides[i] = int((e as Array)[1])
				if (e as Array)[2] != null:
					starts[i] = (e as Array)[2]
			else:
				fresh.append(i)
	# A new back-slot item's side is found once the whole tick's front slots are known.
	var handed: Dictionary = {}
	for i: int in fresh:
		var cell: Vector2i = Vector2i(_xs[i], _zs[i])
		var side: int = _entry_side(sim, cell, geos[i])
		sides[i] = side
		var from: Variant = _from_splitter(sim, cell + Grid.dir_vec(side), Grid.opposite(side))
		if from == null and _hand_side(sim, cell, geos[i]) == side:
			# An inserter sets the item down where its hand reaches the belt's centre line.
			from = Placement.hand_point(geos[i], side)
			sides[i] = geos[i].entry
		if from != null:
			starts[i] = from
		handed[cell + Grid.dir_vec(side)] = true
		_entries[cell] = [int(readies[i]), sides[i], from]
	_note_hidden_handoffs(sim, handed)
	var held_now: Dictionary = {}
	for cell: Vector2i in _pick_cells:
		for id: int in _pick_cells[cell]:
			var arm: Dictionary = sim.inserter_view(id)
			var held: StringName = arm.get("held", &"")
			held_now[id] = held
	for w: Array in left:
		_take_in(sim, w, handed, held_now, last_drawn)
	_held = held_now
	_drop_ghosts(float(sim.tick))
	# Items grouped by type without a list per type: kind k's items fill order[first[k]..].
	var first: PackedInt32Array = PackedInt32Array()
	first.resize(kinds_total + 1)
	for k: int in range(kinds_total):
		first[k + 1] = first[k] + per_kind[k]
		var layer: Layer = _layers[k]
		var room: int = per_kind[k]
		if layer != null:
			layer.count = 0
			room += layer.ghosts.size()
		if room > 0:
			_reserve(sim, k, room)
	var order: PackedInt32Array = PackedInt32Array()
	order.resize(n)
	var fill: PackedInt32Array = first.duplicate()
	for i: int in range(n):
		var k: int = _kinds[i]
		order[fill[k]] = i
		fill[k] += 1
	_item_index.resize(n)
	var t0: float = float(sim.tick)
	for k: int in range(kinds_total):
		var count: int = per_kind[k]
		if count == 0:
			continue
		var layer: Layer = _layers[k]
		var buf: PackedFloat32Array = layer.buffer
		var start: PackedVector3Array = layer.start
		var delta: PackedVector3Array = layer.delta
		layer.buffer = PackedFloat32Array()
		layer.start = PackedVector3Array()
		layer.delta = PackedVector3Array()
		for j: int in range(count):
			var i: int = order[first[k] + j]
			_item_index[i] = j
			var g: Placement.BeltGeo = geos[i]
			var a: Vector3
			var b: Vector3
			var c: float = 1.0
			var s: float = 0.0
			if g == null:
				a = Vector3(float(_xs[i]) + 0.5, 0.0, float(_zs[i]) + 0.5)
				b = a
			else:
				var slot: int = _slots[i]
				var side: int = sides[i]
				var entered: float = float(readies[i] - g.slot_ticks)
				var p0: float = clampf((t0 - entered) * g.inv_slot_ticks, 0.0, 1.0)
				var p1: float = clampf((t0 + 1.0 - entered) * g.inv_slot_ticks, 0.0, 1.0)
				var aim: int = g.exit
				if g.splitter and slot == g.slots - 1:
					aim = _aim(sim, g)
				if starts.has(i):
					var from: Vector3 = starts[i]
					a = g.point_from(slot, p0, from)
					b = g.point_from(slot, p1, from)
					var yaw_from: float = g.heading(slot, (p0 + p1) * 0.5, side)
					c = cos(yaw_from)
					s = sin(yaw_from)
				elif aim != g.exit:
					a = g.aim_point(slot, p0, aim)
					b = g.aim_point(slot, p1, aim)
					var yaw_aim: float = g.aim_heading((p0 + p1) * 0.5, aim)
					c = cos(yaw_aim)
					s = sin(yaw_aim)
				elif slot == 0 and side >= 0 and (side != g.entry or g.mouth_depth[side] > 0.0):
					a = _enter_point(g, side, p0, layer.reach)
					b = _enter_point(g, side, p1, layer.reach)
					var yaw_in: float = _enter_heading(g, side, (p0 + p1) * 0.5, layer.reach)
					c = cos(yaw_in)
					s = sin(yaw_in)
				elif slot == g.slots - 1 and (g.exit_rise > 0.0 or g.mouth_depth[g.exit] > 0.0):
					a = _leave_point(g, slot, p0, side, layer.reach)
					b = _leave_point(g, slot, p1, side, layer.reach)
					var yaw_out: float = g.heading(slot, (p0 + p1) * 0.5, side)
					c = cos(yaw_out)
					s = sin(yaw_out)
				elif g.straight and (side < 0 or side == g.entry):
					a = g.line_start + g.line_step * ((float(slot) + p0) * g.inv_slots)
					b = g.line_start + g.line_step * ((float(slot) + p1) * g.inv_slots)
					c = g.cos_out
					s = g.sin_out
				else:
					a = g.point(slot, p0, side)
					b = g.point(slot, p1, side)
					var yaw: float = g.heading(slot, (p0 + p1) * 0.5, side)
					c = cos(yaw)
					s = sin(yaw)
			start[j] = a
			delta[j] = b - a
			var o: int = j * STRIDE
			buf[o] = c
			buf[o + 2] = s
			buf[o + 5] = 1.0
			buf[o + 8] = -s
			buf[o + 10] = c
			if g != null and _slots[i] == g.slots - 1 and g.mouth_depth[g.exit] > 0.0:
				_waiting[Vector2i(_xs[i], _zs[i])] = [int(readies[i]), k, j]
		layer.count = count
		layer.buffer = buf
		layer.start = start
		layer.delta = delta


## Makes sure item type `kind` (its index in data.item_ids) has a layer with room for `count`.
func _reserve(sim: Sim, kind: int, count: int) -> void:
	var layer: Layer = _layers[kind]
	if layer == null:
		var id: StringName = sim.data.item_ids[kind]
		layer = Layer.new()
		layer.node = MultiMeshInstance3D.new()
		layer.node.name = String(id)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ItemMeshes.mesh(id)
		layer.node.multimesh = mm
		var box: AABB = mm.mesh.get_aabb()
		layer.reach = maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))
		add_child(layer.node)
		_layers[kind] = layer
	var mm2: MultiMesh = layer.node.multimesh
	if mm2.instance_count < count:
		var room: int = maxi(count, mm2.instance_count * 2)
		mm2.instance_count = room
		var buf: PackedFloat32Array = layer.buffer
		var start: PackedVector3Array = layer.start
		var delta: PackedVector3Array = layer.delta
		var had: int = start.size()
		buf.resize(room * STRIDE)
		start.resize(room)
		delta.resize(room)
		# Items only turn about y, so the basis's y row and column hold nothing off the diagonal.
		for j: int in range(had, room):
			var k: int = j * STRIDE
			buf[k + 1] = 0.0
			buf[k + 4] = 0.0
			buf[k + 5] = 1.0
			buf[k + 6] = 0.0
			buf[k + 9] = 0.0
		layer.buffer = buf
		layer.start = start
		layer.delta = delta


# --- rails and fittings -----------------------------------------------------------------------

## Reads, for every cell, the built machines' belt fittings that open onto its edges and the lift
## its front item needs to clear the rail of a belt it feeds from the side.
func _link(sim: Sim) -> void:
	_links_stale = false
	_pick_cells.clear()
	for cell: Vector2i in geo:
		var g: Placement.BeltGeo = geo[cell]
		g.mouth_depth = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		g.mouth_lift = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		for side: int in range(4):
			var near: Vector2i = cell + Grid.dir_vec(side)
			var id: int = sim.entity_at(near)
			if id == 0 or not sim.is_built(id):
				continue
			var e: Dictionary = sim.entity(id)
			var def_id: StringName = e["def"]
			var def: GameData.MachineDef = sim.data.machine(def_id)
			if def == null:
				continue
			if def.kind == &"inserter" and near - Grid.dir_vec(int(e["rotation"])) == cell:
				var arms: Array = _pick_cells.get(cell, [])
				arms.append(id)
				_pick_cells[cell] = arms
				continue
			var mouths: Array[Dictionary] = Placement.mouths(def_id)
			if mouths.is_empty():
				continue
			var rot: int = e["rotation"]
			var xf: Transform3D = Placement.entity_transform(sim, def, e["origin"], rot, rot)
			for m: Dictionary in mouths:
				# Items come out of an out fitting on any edge but the exit, and go into an in
				# fitting only at the exit.
				if bool(m["out"]) == (side == g.exit):
					continue
				var at: Vector3 = xf * (m["at"] as Vector3)
				var inward: Vector3 = xf.basis * (m["inward"] as Vector3)
				if Placement.cell_of(at - inward * 0.5) != cell:
					continue
				g.mouth_depth[side] = float(m["depth"])
				g.mouth_lift[side] = maxf(xf.origin.y + float(m["sill"]) + Placement.ITEM_GAP - g.centre.y, 0.0)
		g.exit_rise = 0.0
		var next: Placement.BeltGeo = geo.get(cell + Grid.dir_vec(g.exit))
		var back: int = Grid.opposite(g.exit)
		if next != null and next.entry != back and next.bands[back] > 0.0:
			g.exit_rise = maxf(next.rise + next.centre.y - g.centre.y, 0.0)


## The size a taken item is drawn at, 0 to 1, when its centre is `inside` metres in from the mouth
## of a fitting `depth` deep: whole while its far end is clear of the fitting's back, then as large
## as fits, so it shrinks into the back.
static func _mouth_scale(depth: float, inside: float, reach: float) -> float:
	if depth <= 0.0 or reach <= 0.0:
		return 1.0
	return clampf((depth - Placement.ITEM_GAP - inside) / reach, 0.0, 1.0)


## Starts the ghost of a fitting's waiting item `w` (see _read) when it left its belt this tick
## into the machine: not onto another belt, and not into the hand of an inserter that takes from
## the cell. It goes on from where it was last drawn, at tick time `t0`.
func _take_in(sim: Sim, w: Array, handed: Dictionary, held_now: Dictionary, t0: float) -> void:
	var cell: Vector2i = w[0]
	if int(_front_now.get(cell, -1)) == int(w[1]) or handed.has(cell):
		return
	var g: Placement.BeltGeo = geo.get(cell)
	if g == null or g.mouth_depth[g.exit] <= 0.0:
		return
	if g.splitter and int(_split_aim.get(cell, g.exit)) != g.exit:
		return
	var kind: int = w[2]
	var item: StringName = sim.data.item_ids[kind]
	var arms: Array = _pick_cells.get(cell, [])
	for id: int in arms:
		var now_held: StringName = held_now.get(id, &"")
		var was_held: StringName = _held.get(id, &"")
		if now_held == item and was_held == &"":
			return
	var ghost: Ghost = Ghost.new()
	ghost.at = w[3]
	ghost.t0 = t0
	ghost.way = Placement.BeltGeo.edge(g.exit) * 2.0
	ghost.u0 = (ghost.at - g.centre - Placement.BeltGeo.edge(g.exit)).dot(ghost.way)
	ghost.speed = g.inv_slots * g.inv_slot_ticks
	ghost.depth = g.mouth_depth[g.exit]
	ghost.c = w[4]
	ghost.s = w[5]
	_layers[kind].ghosts.append(ghost)


## Forgets the ghosts that are wholly in at tick time `t`.
func _drop_ghosts(t: float) -> void:
	for layer: Layer in _layers:
		if layer == null or layer.ghosts.is_empty():
			continue
		var keep: Array[Ghost] = []
		for g: Ghost in layer.ghosts:
			if g.inside(t) < g.depth - Placement.ITEM_GAP:
				keep.append(g)
		layer.ghosts = keep


## How far `flat` is past edge `side`, into the cell; negative outside it.
func _past_edge(g: Placement.BeltGeo, side: int, flat: Vector3) -> float:
	return (g.centre + Placement.BeltGeo.edge(side) - flat).dot(Placement.BeltGeo.edge(side) * 2.0)


## The lift over the surface for an item `d` past edge `side`: held clear of the fitting's sill
## and the rail while any part of it is over them, then eased down onto the surface by the end of
## the slot.
func _enter_lift(g: Placement.BeltGeo, side: int, d: float, reach: float) -> float:
	var railed: bool = side != g.entry and g.bands[side] > 0.0
	var hold: float = g.mouth_lift[side] if g.mouth_depth[side] > 0.0 else 0.0
	var clear: float = reach
	if railed:
		hold = maxf(hold, g.rise)
		clear += g.bands[side]
	if hold <= 0.0 or d <= clear:
		return hold
	var land: float = _past_edge(g, side, g.point(0, 1.0, side))
	if land <= clear:
		return 0.0
	return hold * (1.0 - smoothstep(clear, land, d))


## A back-slot item that came in by `side`, `p` of the way through its slot.
func _enter_point(g: Placement.BeltGeo, side: int, p: float, reach: float) -> Vector3:
	var flat: Vector3 = g.point(0, p, side)
	return flat + Vector3.UP * _enter_lift(g, side, _past_edge(g, side, flat), reach)


## An item lifted over a rail keeps facing the way it came until it is past the fitting, turns
## while it is over the rail, and is square to the belt before it comes down.
func _enter_heading(g: Placement.BeltGeo, side: int, p: float, reach: float) -> float:
	if side == g.entry or g.bands[side] <= 0.0:
		return g.heading(0, p, side)
	var d: float = _past_edge(g, side, g.point(0, p, side))
	var t: float = clampf(d / (g.bands[side] + reach), 0.0, 1.0)
	return lerp_angle(Placement.yaw(Grid.opposite(side)), g.heading(0, 1.0, g.entry), t)


## The front item of a cell whose exit opens into a machine's fitting rises to clear the sill
## before any part of it is over it, and waits on the belt's end with its front in the mouth; one
## fed onto another belt's side rises to clear the rail before any part of it is over that rail.
func _leave_point(g: Placement.BeltGeo, slot: int, p: float, side: int, reach: float) -> Vector3:
	var flat: Vector3 = g.point(slot, p, side)
	var out: Vector3 = Placement.BeltGeo.edge(g.exit) * 2.0
	var hold: float = g.mouth_lift[g.exit] if g.mouth_depth[g.exit] > 0.0 else g.exit_rise
	if hold <= 0.0:
		return flat
	var edge_at: Vector3 = g.centre + Placement.BeltGeo.edge(g.exit)
	var d: float = (flat - edge_at).dot(out)
	var from: float = minf((g.path(float(slot) / float(g.slots)) - edge_at).dot(out), -reach - Placement.ITEM_GAP)
	return flat + Vector3.UP * (hold * smoothstep(from, -reach, d))


# --- splitters --------------------------------------------------------------------------------

## When `cell` is a splitter that just handed an item out by side `out`: notes that output as the
## last used, and returns where the item was drawn last when the splitter was drawing it heading
## for another side, else null.
func _from_splitter(sim: Sim, cell: Vector2i, out: int) -> Variant:
	var g: Placement.BeltGeo = geo.get(cell)
	if g == null or not g.splitter:
		return null
	var k: int = Placement.SPLIT_TURNS.find(posmod(out - g.exit, 4))
	if k < 0:
		return null
	_split_next[cell] = (k + 1) % Placement.SPLIT_TURNS.size()
	var aimed: int = int(_split_aim.get(cell, g.exit))
	if aimed == out:
		return null
	return g.centre + Placement.BeltGeo.edge(aimed)


## A splitter whose front item left with no belt taking it gave it to a machine. Its turn moves
## past the first machine output from where it was.
func _note_hidden_handoffs(sim: Sim, handed: Dictionary) -> void:
	for cell: Vector2i in _front_before:
		if handed.has(cell) or int(_front_before[cell]) == int(_front_now.get(cell, -1)):
			continue
		var g: Placement.BeltGeo = geo.get(cell)
		if g == null or not g.splitter:
			continue
		var open: PackedInt32Array = _split_outs(sim, g)
		var ways: int = Placement.SPLIT_TURNS.size()
		var next: int = int(_split_next.get(cell, 0))
		for step: int in range(ways):
			var k: int = (next + step) % ways
			if open.has(k) and not geo.has(cell + Grid.dir_vec(Grid.turn(g.exit, Placement.SPLIT_TURNS[k]))):
				_split_next[cell] = (k + 1) % ways
				break


## The side splitter `g`'s front item is drawn heading for: the first open output from the one it
## is thought to use next, or its front when none is open.
func _aim(sim: Sim, g: Placement.BeltGeo) -> int:
	var open: PackedInt32Array = _split_outs(sim, g)
	var ways: int = Placement.SPLIT_TURNS.size()
	var next: int = int(_split_next.get(g.cell, 0))
	var aim: int = g.exit
	for step: int in range(ways):
		var k: int = (next + step) % ways
		if open.has(k):
			aim = Grid.turn(g.exit, Placement.SPLIT_TURNS[k])
			break
	_split_aim[g.cell] = aim
	return aim


## The outputs of splitter `g` with something there to take an item: a built belt or splitter
## that does not face straight back, or a machine with an input port on the splitter's cell. Kept
## until the layout changes.
func _split_outs(sim: Sim, g: Placement.BeltGeo) -> PackedInt32Array:
	var known: Variant = _split_open.get(g.cell)
	if known != null:
		return known as PackedInt32Array
	var open: PackedInt32Array = PackedInt32Array()
	for k: int in range(Placement.SPLIT_TURNS.size()):
		var dir: int = Grid.turn(g.exit, Placement.SPLIT_TURNS[k])
		var to: Vector2i = g.cell + Grid.dir_vec(dir)
		var there: Placement.BeltGeo = geo.get(to)
		if there != null:
			if there.exit != Grid.opposite(dir):
				open.append(k)
			continue
		var id: int = sim.entity_at(to)
		if id == 0 or not sim.is_built(id):
			continue
		var e: Dictionary = sim.entity(id)
		var def: GameData.MachineDef = sim.data.machine(e["def"])
		if def == null:
			continue
		for port: Dictionary in Grid.place_ports(def.ports, def.size, e["origin"], e["rotation"]):
			var outside: Vector2i = port["outside"]
			if port["dir"] == &"in" and outside == g.cell:
				open.append(k)
				break
	_split_open[g.cell] = open
	return open


# --- where items come in from -----------------------------------------------------------------

## The side an item new to a back slot came in by: a feeding belt whose front item just left,
## else an inserter or machine port pointed at the cell, else the first feeding belt, else the
## belt's own entry.
func _entry_side(sim: Sim, cell: Vector2i, g: Placement.BeltGeo) -> int:
	var src: Array = _sources_of(sim, cell, g)
	var feeders: PackedInt32Array = src[0]
	var fixed: int = src[1]
	if feeders.size() > 1 or (feeders.size() == 1 and fixed >= 0):
		for side: int in feeders:
			var from: Vector2i = cell + Grid.dir_vec(side)
			if _front_before.has(from) and int(_front_before[from]) != int(_front_now.get(from, -1)):
				return side
	if fixed >= 0:
		return fixed
	if not feeders.is_empty():
		return feeders[0]
	return g.entry


## The side of an inserter that drops into `cell`, or -1.
func _hand_side(sim: Sim, cell: Vector2i, g: Placement.BeltGeo) -> int:
	var src: Array = _sources_of(sim, cell, g)
	return int(src[1]) if bool(src[2]) else -1


## [feeding belt sides in BeltNet's order (behind, left, right), side of an inserter or out port
## pointed at the cell or -1, true when that side is an inserter's], kept until the layout changes.
func _sources_of(sim: Sim, cell: Vector2i, g: Placement.BeltGeo) -> Array:
	var known: Variant = _sources.get(cell)
	if known != null:
		return known as Array
	var feeders: PackedInt32Array = PackedInt32Array()
	var sides: Array[int] = [Grid.opposite(g.exit), Grid.turn(g.exit, 3), Grid.turn(g.exit, 1)]
	for side: int in sides:
		var from: Vector2i = cell + Grid.dir_vec(side)
		if Placement.feeds(sim, from, cell) and geo.has(from):
			feeders.append(side)
	var fixed: int = -1
	var by_hand: bool = false
	for side: int in range(4):
		var from: Vector2i = cell + Grid.dir_vec(side)
		var id: int = sim.entity_at(from)
		if id == 0:
			continue
		var e: Dictionary = sim.entity(id)
		var def: GameData.MachineDef = sim.data.machine(e["def"])
		if def == null:
			continue
		if def.kind == &"inserter":
			if from + Grid.dir_vec(int(e["rotation"])) == cell:
				fixed = side
				by_hand = true
				break
			continue
		for port: Dictionary in Grid.place_ports(def.ports, def.size, e["origin"], e["rotation"]):
			var outside: Vector2i = port["outside"]
			if port["dir"] == &"out" and outside == cell:
				fixed = side
				break
		if fixed >= 0:
			break
	var src: Array = [feeders, fixed, by_hand]
	_sources[cell] = src
	return src
