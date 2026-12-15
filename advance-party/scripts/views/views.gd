extends Node3D
## One entity view per sim entity, made on built and blueprint_placed, moved on rotated, freed on
## removed, and all rebuilt when Game swaps in a new sim. Also picks belt and pipe pieces to match
## their neighbours, caps the pipe ends nothing joins, scrolls the belt surfaces, draws the items
## on belts, marks a blueprint that has every part but that the sim will not build, and stands the
## no-power sign over each machine whose view asks for it.

const Placement = preload("res://scripts/views/placement.gd")
const EntityView = preload("res://scripts/views/entity_view.gd")
const BeltItems = preload("res://scripts/views/belt_items.gd")
const Looks = preload("res://scripts/views/looks.gd")

var belt_items: BeltItems

var _views: Dictionary = {}
## Views that read machine state each tick or animate each frame: everything but belts.
var _active: Dictionary = {}
var _last_tick: int = -1
var _belt_metres_per_tick: float = 0.0
## Ids of pipes just built whose caps keep the blueprint look until the build line has risen.
var _caps_rising: Dictionary = {}
## Ids of blueprints with every part in. The sim builds such a blueprint at its next step unless
## fluids would mix (Sim.blueprint_view `blocked`); each tick its view shows which.
var _full: Dictionary = {}
## Ids of the machines the signs node shows a no-power sign over, and that node, or null for none.
var _signed: Dictionary = {}
var _signs: MultiMeshInstance3D


func _ready() -> void:
	belt_items = get_node_or_null(^"BeltItems") as BeltItems
	EventBus.sim_event.connect(_on_sim_event)
	Game.sim_replaced.connect(rebuild)
	rebuild()


## The view of entity `id`, or null.
func view(id: int) -> EntityView:
	var v: EntityView = _views.get(id)
	return v


func view_count() -> int:
	return _views.size()


func ids() -> Array[int]:
	var out: Array[int] = []
	for id: int in _views:
		out.append(id)
	out.sort()
	return out


## The node drawing the no-power signs, or null while none shows.
func signs() -> MultiMeshInstance3D:
	return _signs


## Ids of the machines with a no-power sign over them, ascending.
func signed_ids() -> Array[int]:
	var out: Array[int] = []
	for id: int in _signed:
		out.append(id)
	out.sort()
	return out


## Drops every view and makes them again from Game.sim.
func rebuild() -> void:
	for v: EntityView in _views.values():
		remove_child(v)
		v.queue_free()
	_views.clear()
	_active.clear()
	_caps_rising.clear()
	_full.clear()
	_signed.clear()
	_draw_signs()
	if belt_items != null:
		belt_items.clear()
	_last_tick = -1
	var sim: Sim = Game.sim
	if sim == null:
		return
	var belt: GameData.MachineDef = sim.data.machine(&"belt")
	if belt != null and belt.slots > 0 and belt.slot_ticks > 0:
		_belt_metres_per_tick = 1.0 / float(belt.slots * belt.slot_ticks)
	for e: Dictionary in sim.entities():
		_add(sim, e)
		if not bool(e["built"]) and _is_full(sim, int(e["id"])):
			_full[int(e["id"])] = true
	for v: EntityView in _views.values():
		if v.kind == &"belt" or v.kind == &"pipe":
			_repick(sim, v.origin)


func _process(delta: float) -> void:
	var sim: Sim = Game.sim
	if sim == null:
		return
	var fraction: float = Game.tick_fraction()
	if sim.tick != _last_tick:
		_last_tick = sim.tick
		var signs_moved: bool = false
		for v: EntityView in _active.values():
			v.refresh(sim)
			if v.no_power != _signed.has(v.entity_id):
				signs_moved = true
		if signs_moved:
			_draw_signs()
		for id: int in _full:
			var full: EntityView = _views.get(id)
			if full != null:
				var blocked: StringName = sim.blueprint_view(id).get("blocked", &"")
				full.set_stuck(blocked != &"")
	var step: float = 0.0 if Game.paused else delta
	for v: EntityView in _active.values():
		v.animate(sim, sim.tick, fraction, step)
	for id: int in _caps_rising.keys():
		var pipe: EntityView = _views.get(id)
		if pipe != null and pipe.is_building():
			continue
		_caps_rising.erase(id)
		if pipe != null:
			_paint_caps(pipe)
	var metres: float = (float(sim.tick) + fraction) * _belt_metres_per_tick
	Looks.belt().set_shader_parameter(&"scroll", fposmod(metres, 1.0))
	if belt_items != null:
		belt_items.draw(sim, fraction)


func _on_sim_event(e: Dictionary) -> void:
	var sim: Sim = Game.sim
	var type: StringName = e["type"]
	match type:
		Events.BLUEPRINT_PROGRESS:
			var missing: Dictionary = e.get("missing", {})
			if missing.is_empty():
				_full[int(e["id"])] = true
			return
		Events.BUILT, Events.BLUEPRINT_PLACED:
			var id: int = e["id"]
			var def: GameData.MachineDef = sim.def_of(id)
			_full.erase(id)
			if type == Events.BUILT and def != null and def.kind == &"pipe":
				_caps_rising[id] = true
			var v: EntityView = _views.get(id)
			if v == null:
				v = _add(sim, sim.entity(id))
			else:
				v.set_built(true)
				v.refresh(sim)
			if v != null:
				_repick_around(sim, v)
		Events.REMOVED:
			var id: int = e["id"]
			var v: EntityView = _views.get(id)
			if v == null:
				return
			_views.erase(id)
			_active.erase(id)
			_caps_rising.erase(id)
			_full.erase(id)
			if _is_belt_like(v) and belt_items != null:
				belt_items.geo.erase(v.origin)
			remove_child(v)
			v.queue_free()
			if _signed.has(id):
				_draw_signs()
			_repick_around(sim, v)
		Events.ROTATED:
			var id: int = e["id"]
			var v: EntityView = _views.get(id)
			if v == null:
				return
			v.place(sim, sim.entity(id))
			if _signed.has(id):
				_draw_signs()
			_repick_around(sim, v)
		_:
			return
	if belt_items != null:
		belt_items.layout_changed()


func _add(sim: Sim, e: Dictionary) -> EntityView:
	if e.is_empty():
		return null
	var v: EntityView = EntityView.new()
	var def_id: StringName = e["def"]
	var def: GameData.MachineDef = sim.data.machine(def_id)
	var piece: StringName = def_id
	var pipe_turns: int = -1
	var links: int = 0
	if def != null and def.kind == &"belt":
		piece = Placement.belt_piece(sim, e["origin"], e["rotation"])
	elif def != null and def.kind == &"pipe":
		links = Placement.pipe_links(sim, e["origin"])
		var shape: Dictionary = Placement.pipe_shape(links, e["rotation"])
		piece = shape["piece"]
		pipe_turns = shape["turns"]
	v.setup(sim, e, piece)
	if pipe_turns >= 0:
		_turn_pipe(sim, v, pipe_turns)
		_cap_pipe(v, pipe_turns, links)
	add_child(v)
	var id: int = e["id"]
	_views[id] = v
	if not _is_belt_like(v):
		_active[id] = v
		v.refresh(sim)
	else:
		_update_geo(sim, v)
	return v


## Re-picks the belt and pipe pieces on and around the footprint `v` covers (or covered, for a
## removed view): a pipe's piece follows what it joins, and a belt's path follows its feeders and
## the machine fittings beside it.
func _repick_around(sim: Sim, v: EntityView) -> void:
	var def: GameData.MachineDef = sim.data.machine(v.def_id)
	var size: Vector2i = Vector2i.ONE
	if def != null:
		var rs: Vector2i = Grid.rotated_size(def.size, v.facing)
		# A turned footprint may have covered the other way round before.
		size = Vector2i.ONE * maxi(rs.x, rs.y)
	for z: int in range(v.origin.y - 1, v.origin.y + size.y + 1):
		for x: int in range(v.origin.x - 1, v.origin.x + size.x + 1):
			_repick(sim, Vector2i(x, z))


func _repick(sim: Sim, cell: Vector2i) -> void:
	var v: EntityView = _views.get(sim.entity_at(cell))
	if v == null:
		return
	if v.kind == &"pipe":
		var links: int = Placement.pipe_links(sim, v.origin)
		var shape: Dictionary = Placement.pipe_shape(links, v.facing)
		v.set_piece(sim, shape["piece"])
		_turn_pipe(sim, v, int(shape["turns"]))
		_cap_pipe(v, int(shape["turns"]), links)
		return
	if not _is_belt_like(v):
		return
	if v.kind == &"belt":
		v.set_piece(sim, Placement.belt_piece(sim, v.origin, v.facing))
	_update_geo(sim, v)


## Stands pipe view `v` turned `turns` quarter turns. EntityView.place turns a scene by the sim
## rotation, but a pipe piece's turn comes from what it joins.
func _turn_pipe(sim: Sim, v: EntityView, turns: int) -> void:
	var def: GameData.MachineDef = sim.data.machine(v.def_id)
	if def != null:
		v.transform = Placement.entity_transform(sim, def, v.origin, v.facing, turns)


## Caps the ends of pipe view `v` that join nothing.
func _cap_pipe(v: EntityView, turns: int, links: int) -> void:
	Placement.fit_caps(v, v.piece, turns, links)
	_paint_caps(v)


## Paints pipe view `v`'s caps in the blueprint hologram while the pipe is a blueprint or its build
## line is rising, and in the cap's own material once it is built.
func _paint_caps(v: EntityView) -> void:
	var caps: Node3D = v.get_node_or_null(^"Caps") as Node3D
	var solid: bool = v.built and not _caps_rising.has(v.entity_id)
	if caps != null and int(caps.get_meta(&"built", -1)) != int(solid):
		Looks.paint(caps, null if solid else Looks.ghost(Looks.BLUEPRINT))
		caps.set_meta(&"built", int(solid))


## Tells the item drawer the path through a built belt or splitter cell.
func _update_geo(sim: Sim, v: EntityView) -> void:
	if belt_items == null:
		return
	if not v.built:
		belt_items.geo.erase(v.origin)
		return
	var def: GameData.MachineDef = sim.data.machine(v.def_id)
	var g: Placement.BeltGeo = Placement.BeltGeo.new()
	g.cell = v.origin
	g.exit = v.facing
	g.splitter = v.kind == &"splitter"
	g.entry = Placement.entry_side(v.piece, v.facing) if v.kind == &"belt" else Grid.opposite(v.facing)
	g.slots = maxi(def.slots, 1)
	g.slot_ticks = maxi(def.slot_ticks, 1)
	var piece_info: Dictionary = Placement.info(v.piece)
	var top: float = float(piece_info["surface_y"])
	if top < 0.0:
		top = float(Placement.info(Placement.BELT_STRAIGHT)["surface_y"])
	g.centre = Vector3(float(v.origin.x) + 0.5, v.position.y + top, float(v.origin.y) + 0.5)
	g.set_rails(piece_info, Placement.scene_turns(v.piece, v.facing) if v.kind == &"belt" else v.facing, top)
	g.prepare()
	belt_items.geo[v.origin] = g


## Stands a sign over every active view that asks for one, and frees the signs node when none does.
func _draw_signs() -> void:
	_signed.clear()
	var points: PackedVector3Array = PackedVector3Array()
	var shapes: PackedVector3Array = PackedVector3Array()
	for id: int in _active:
		var v: EntityView = _active[id]
		if v.no_power:
			_signed[id] = true
			points.append(v.sign_point())
			shapes.append(v.sign_shape())
	if points.is_empty():
		if _signs != null:
			remove_child(_signs)
			_signs.queue_free()
			_signs = null
		return
	if _signs == null:
		_signs = Looks.make_signs()
		add_child(_signs)
	Looks.set_signs(_signs, points, shapes)


static func _is_belt_like(v: EntityView) -> bool:
	return v.kind == &"belt" or v.kind == &"splitter"


## True for a blueprint with every part it needs delivered.
static func _is_full(sim: Sim, id: int) -> bool:
	var bv: Dictionary = sim.blueprint_view(id)
	if bv.is_empty():
		return false
	var needed: Dictionary = bv["needed"]
	var delivered: Dictionary = bv["delivered"]
	for item: Variant in needed:
		if int(delivered.get(item, 0)) < int(needed[item]):
			return false
	return true
