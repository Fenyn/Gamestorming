## The world marker for the current goal step, drawn as a pack marker with the target's icon beside
## its distance: the lander, the nearest cell of a deposit of an item, the nearest built machine of
## a kind that is not working, or the cell outside the lander's port for a fluid. One at most. The
## port marker stays at every distance, since the player lays the last pipe beside it; the others go
## within reach like a pack's. Over a machine the marker sits above the top of its model as drawn:
## the screen bounds of the convex hull of the model's meshes, Fx aside, read once per machine.
extends "res://scripts/ui/pack_markers.gd"

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Placement = preload("res://scripts/views/placement.gd")

## Seconds between searches for the nearest idle machine.
@export var machine_search_seconds: float = 0.5
## Height of the box the marker sits over for the cell outside a port, and for a deposit cell,
## whose dressing stands taller.
@export var cell_top: float = 0.4
@export var deposit_top: float = 1.5
@export var icon_size: float = 26.0
@export var icon_gap: float = 6.0

## {world: Vector3, half: float, top: float, icon: Texture2D, near: bool} for the target, or {}.
## `near` keeps the marker within reach. A machine's also has `points`, its hull turned as built.
var _target: Dictionary = {}
## Machine def id to the corners of its model's convex hull at rest, in metres from its base. An
## instance cache, since a static var in this script keeps it and the scripts it uses alive at exit.
var _hulls: Dictionary = {}
var _marker: Dictionary = {}
var _icon: Texture2D = null
var _drawn_icon: Texture2D = null
var _sim: Sim = null
## Machine def id to the ids of its built entities, kept from built and removed events.
var _built: Dictionary = {}
## Deposit item to its cells, from data.map, each still holding that item.
var _deposit_cells: Dictionary = {}
var _from: Vector2i = Vector2i(2147483647, 0)
var _since_search: float = INF
var _searches: int = 0
var _power_def: StringName = &""
var _power_id: int = 0
var _since_power_search: float = INF


func _ready() -> void:
	EventBus.sim_event.connect(_on_sim_event)


func reset(sim: Sim) -> void:
	_sim = sim
	_built.clear()
	_deposit_cells.clear()
	_target = {}
	_marker = {}
	_from = Vector2i(2147483647, 0)
	_since_search = INF
	_power_def = &""
	_power_id = 0
	_since_power_search = INF
	if sim == null:
		return
	for e: Dictionary in sim.entities():
		if bool(e["built"]):
			_add_built(StringName(str(e["def"])), int(e["id"]))


## Places the marker for `marker` (a goals_view step marker, {} for none) as seen from the camera.
## `power_def` is the machine of a working step with one built (Tracker.power_def), or &"".
func update_goal(sim: Sim, marker: Dictionary, delta: float, power_def: StringName = &"") -> void:
	if sim != _sim:
		reset(sim)
	_since_search += delta
	_since_power_search += delta
	var cam: Camera3D = get_viewport().get_camera_3d()
	if marker != _marker:
		_marker = marker
		_since_search = INF
		_from = Vector2i(2147483647, 0)
		_target = {}
	if sim != null and cam != null and not marker.is_empty():
		_find(sim, cam.global_position)
	if sim != null and cam != null:
		_find_power(sim, cam.global_position, power_def)
	else:
		_power_id = 0
	var marks: Array[Dictionary] = []
	var icon: Texture2D = _icon
	if cam != null and not _target.is_empty():
		pack_half_width = float(_target["half"])
		pack_top = float(_target["top"])
		icon = _target["icon"]
		_icon = icon
		var m: Dictionary = place(cam, _target["world"])
		if not bool(m["hidden"]):
			marks.append(m)
	if marks != _marks or icon != _drawn_icon:
		_marks = marks
		_drawn_icon = icon
		queue_redraw()


## The target as last found: {world, half, top, icon, near} and the machine's `id` or the ground
## `cell`, or {}.
func target() -> Dictionary:
	return _target


## How many idle machine searches have run.
func searches() -> int:
	return _searches


## The built machine of update_goal's `power_def`: the marker's target when it is one, else the
## idle one nearest the camera as last searched; 0 for none.
func power_target() -> int:
	return _power_id


## Corners of the convex hull of machine scene `id`'s meshes at rest, Fx aside, in metres from its
## base; empty when it has no scene.
func model_hull(id: StringName) -> PackedVector3Array:
	if _hulls.has(id):
		var known: PackedVector3Array = _hulls[id]
		return known
	var pts: PackedVector3Array = PackedVector3Array()
	var ps: PackedScene = Placement.scene(id)
	if ps != null:
		var root: Node3D = ps.instantiate() as Node3D
		var fx: Node = root.get_node_or_null(^"Fx")
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh == null or (fx != null and fx.is_ancestor_of(mi)):
				continue
			var shape: ConvexPolygonShape3D = mi.mesh.create_convex_shape(true, false)
			if shape == null:
				continue
			var xf: Transform3D = _rest_xf(mi, root)
			for p: Vector3 in shape.points:
				pts.append(xf * p)
		root.free()
	var hull: PackedVector3Array = _hull_of(pts)
	_hulls[id] = hull
	return hull


## The cell of a deposit of `item` nearest to `from`, by centre distance; the first in reading
## order of the first deposit listed wins a tie. (2147483647, 0) when there is none.
func nearest_deposit_cell(sim: Sim, item: StringName, from: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(2147483647, 0)
	var best_d: int = -1
	for c: Vector2i in _cells_of(sim, item):
		var d: int = Grid.dist2(c, from)
		if best_d < 0 or d < best_d:
			best_d = d
			best = c
	return best


## The cell outside the lander's port for `fluid`, where its pipe joins. (2147483647, 0) for none.
static func lander_port_cell(sim: Sim, fluid: StringName) -> Vector2i:
	var id: int = sim.lander_id()
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null:
		return Vector2i(2147483647, 0)
	for p: Dictionary in Grid.place_ports(def.fluid_ports, def.size, sim.origin_of(id), sim.rotation_of(id)):
		if StringName(str(p.get("fluid", ""))) == fluid:
			return p["outside"]
	return Vector2i(2147483647, 0)


## The built machine of `def_id` that is not working and stands nearest `from`, or 0.
func idle_machine(sim: Sim, def_id: StringName, from: Vector3) -> int:
	var best: int = 0
	var best_d: float = INF
	var ids: Array = _built.get(def_id, [])
	for v: Variant in ids:
		var id: int = int(v)
		if bool(sim.machine_view(id).get("working", false)):
			continue
		var def: GameData.MachineDef = sim.def_of(id)
		var c: Vector2 = Placement.footprint_centre(def, sim.origin_of(id), sim.rotation_of(id))
		var d: float = Vector2(from.x, from.z).distance_squared_to(c)
		if d < best_d:
			best_d = d
			best = id
	return best


func _find(sim: Sim, from: Vector3) -> void:
	var kind: StringName = StringName(str(_marker.get("kind", "")))
	match kind:
		&"lander":
			if _target.is_empty():
				_target = _machine_target(sim, sim.lander_id())
		&"lander_port":
			if _target.is_empty():
				var fluid: StringName = StringName(str(_marker.get("fluid", "")))
				var cell: Vector2i = lander_port_cell(sim, fluid)
				_target = _cell_target(sim, cell, fluid, cell_top, true) if cell.x != 2147483647 else {}
		&"deposit":
			var at: Vector2i = Vector2i(floori(from.x), floori(from.z))
			if at == _from:
				return
			_from = at
			var item: StringName = StringName(str(_marker.get("item", "")))
			var cell: Vector2i = nearest_deposit_cell(sim, item, at)
			_target = _cell_target(sim, cell, item, deposit_top, false) if cell.x != 2147483647 else {}
		&"machine":
			if _since_search < machine_search_seconds:
				return
			_since_search = 0.0
			_searches += 1
			var id: int = idle_machine(sim, StringName(str(_marker.get("def", ""))), from)
			_target = _machine_target(sim, id) if id != 0 else {}


## The built machine of `power_def` the tracker reads for No power, searched at most every
## machine_search_seconds when the marker points elsewhere.
func _find_power(sim: Sim, from: Vector3, power_def: StringName) -> void:
	if power_def != _power_def:
		_power_def = power_def
		_power_id = 0
		_since_power_search = INF
	if power_def == &"":
		return
	var aimed: int = int(_target.get("id", 0))
	var def: GameData.MachineDef = sim.def_of(aimed) if aimed > 0 else null
	if def != null and def.id == power_def:
		_power_id = aimed
		return
	if _since_power_search < machine_search_seconds:
		return
	_since_power_search = 0.0
	_power_id = idle_machine(sim, power_def, from)


func _machine_target(sim: Sim, id: int) -> Dictionary:
	var def: GameData.MachineDef = sim.def_of(id)
	if def == null:
		return {}
	var origin: Vector2i = sim.origin_of(id)
	var rot: int = sim.rotation_of(id)
	var c: Vector2 = Placement.footprint_centre(def, origin, rot)
	var rs: Vector2i = Grid.rotated_size(def.size, rot)
	var turn: Basis = Basis(Vector3.UP, Placement.yaw(rot))
	var points: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in model_hull(def.id):
		points.append(turn * p)
	return {"world": Vector3(c.x, sim.height_at(origin), c.y), "half": float(maxi(rs.x, rs.y)) * 0.5,
		"top": float(Placement.info(def.id)["height"]), "icon": UiKit.icon(sim.data, def.id), "near": false, "id": id,
		"points": points}


func _cell_target(sim: Sim, cell: Vector2i, icon_id: StringName, top: float, near: bool) -> Dictionary:
	return {"world": Vector3(float(cell.x) + 0.5, sim.height_at(cell), float(cell.y) + 0.5), "half": 0.5,
		"top": top, "icon": UiKit.icon(sim.data, icon_id), "near": near, "cell": cell}


func _hides_in_reach() -> bool:
	return not bool(_target.get("near", false))


## For a machine target, the screen bounds of its model's hull standing at `world`; empty when any
## corner is behind the camera.
func pack_box(cam: Camera3D, world: Vector3) -> Rect2:
	var points: PackedVector3Array = _target.get("points", PackedVector3Array())
	if points.is_empty():
		return super.pack_box(cam, world)
	var origin: Vector2 = get_global_rect().position
	var box: Rect2 = Rect2()
	for i: int in points.size():
		var p: Vector3 = world + points[i]
		if cam.is_position_behind(p):
			return Rect2()
		var s: Vector2 = cam.unproject_position(p) - origin
		box = Rect2(s, Vector2.ZERO) if i == 0 else box.expand(s)
	return box


static func _rest_xf(n: Node, root: Node) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var at: Node = n
	while at != null and at != root:
		xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return xf


static func _hull_of(pts: PackedVector3Array) -> PackedVector3Array:
	if pts.size() < 4:
		return pts
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	var shape: ConvexPolygonShape3D = mesh.create_convex_shape(true, false)
	return shape.points if shape != null else pts


func _cells_of(sim: Sim, item: StringName) -> Array:
	if _deposit_cells.has(item) and sim == _sim:
		var known: Array = _deposit_cells[item]
		return known
	var cells: Array = []
	for d: Dictionary in sim.data.map.deposits:
		if StringName(str(d["item"])) != item:
			continue
		for c: Vector2i in Grid.block(d["centre"], d["size"]):
			if sim.deposit_at(c) == item and not cells.has(c):
				cells.append(c)
	if sim == _sim:
		_deposit_cells[item] = cells
	return cells


func _add_built(def_id: StringName, id: int) -> void:
	if not _built.has(def_id):
		_built[def_id] = []
	var ids: Array = _built[def_id]
	if not ids.has(id):
		ids.append(id)


func _on_sim_event(e: Dictionary) -> void:
	match StringName(str(e.get("type", ""))):
		Events.BUILT:
			_add_built(StringName(str(e.get("def", ""))), int(e.get("id", 0)))
			_since_search = INF
			_since_power_search = INF
		Events.REMOVED:
			var ids: Array = _built.get(StringName(str(e.get("def", ""))), [])
			ids.erase(int(e.get("id", 0)))
			_since_search = INF
			_since_power_search = INF


func mark_rect(m: Dictionary) -> Rect2:
	var r: Rect2 = super.mark_rect(m)
	return r.merge(_icon_rect(m).grow(3.0)) if _icon != null else r


## The distance text starts after the icon; icon and text are centred on the diamond together.
func _label_at(m: Dictionary, w: float, font: Font, font_size: int) -> Vector2:
	var at: Vector2 = super._label_at(m, w, font, font_size)
	if _icon == null:
		return at
	return Vector2(at.x + (icon_size + icon_gap) * 0.5, at.y)


func _icon_rect(m: Dictionary) -> Rect2:
	var font: Font = get_theme_font(&"font", &"Label")
	var font_size: int = get_theme_font_size(&"font_size", &"Label")
	var w: float = font.get_string_size(str(m["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var base: Vector2 = _label_at(m, w, font, font_size)
	var mid: float = base.y - font.get_ascent(font_size) + font.get_height(font_size) * 0.5
	return Rect2(Vector2(base.x - icon_gap - icon_size, mid - icon_size * 0.5).round(), Vector2(icon_size, icon_size))


func _draw() -> void:
	super._draw()
	if _icon == null:
		return
	var outline: Color = get_theme_color(&"marker_outline", &"Hud")
	for m: Dictionary in _marks:
		var r: Rect2 = _icon_rect(m)
		draw_rect(r.grow(2.0), outline)
		draw_texture_rect(_icon, r, false)
