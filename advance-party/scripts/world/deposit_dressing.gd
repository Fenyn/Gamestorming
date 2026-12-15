extends Node
## Deposit dressing and loose stones give way to anything built. Every crystal, host rock and ore
## stone under Deposits, and every Scatter stone near a build or pond disc, whose footprint (the
## outline of the part of its mesh above the ground) crosses a cell that a machine or blueprint
## holds, or whose corners above the ground come within `clearance` of one, shrinks into the
## ground, and grows back once the cell is free. The ore
## patch stays, so the deposit still reads under a drill. A piece's collision hulls (shapes named
## <part>__<slot>__<lump> in a static body beside its MultiMesh) switch off while it is below full
## size. A piece waits to grow back while the player or a dropped pack is inside its bounds grown
## by `regrow_margin`, and sinks again if one comes in while it grows, so it never closes round
## them. Footprints come from Game.sim: the build, blueprint, remove and rotate events mark them
## stale, and a new or loaded sim sets every piece at once with no shrink. Lives in basin.tscn
## beside Terrain, Deposits and Scatter.

const WATCHED: Array[StringName] = [Events.BUILT, Events.BLUEPRINT_PLACED, Events.REMOVED, Events.ROTATED]
const GROUPS: Array[NodePath] = [^"../Deposits", ^"../Scatter"]
const TERRAIN: NodePath = ^"../Terrain"
## A corner this many metres over the ground shows.
const SHOWS: float = 0.01

## Seconds a piece takes to shrink away or grow back.
@export var shrink_seconds: float = 0.25
## Metres past a build or pond disc within which a stone's origin must lie to be tracked.
@export var disc_reach: float = 3.0
## Metres round a held cell that also clear, for parts of a machine that reach past its cells,
## such as a drill's chute or a belt's rail on the cell edge.
@export var clearance: float = 0.3
## Metres round a piece's bounds that must be clear of the player and packs before it grows back.
@export var regrow_margin: float = 0.3
## Physics layers that hold a piece back from growing: the player and dropped packs.
@export_flags_3d_physics var regrow_blockers: int = 2 | 16

var _sim: Sim = null
var _active: bool = true
var _dirty: bool = false
var _indexed: bool = false

# One entry per MultiMeshInstance3D holding a tracked piece. Each gets its own MultiMesh copy,
# because a PackedScene shares its MultiMesh between every instance of the scene.
var _mmis: Array[MultiMeshInstance3D] = []
var _base: Array[PackedFloat32Array] = []
var _stride: PackedInt32Array = PackedInt32Array()
var _bounds: Array[AABB] = []
## Per part, the mesh's distinct corners and its edges as pairs of indices into them.
var _verts: Array[PackedVector3Array] = []
var _edges: Array[PackedInt32Array] = []
## Per part, the pieces drawn below full size: piece -> true.
var _low: Array[Dictionary] = []
var _part_dirty: Dictionary = {}

# One entry per tracked piece.
var _piece_part: PackedInt32Array = PackedInt32Array()
var _piece_slot: PackedInt32Array = PackedInt32Array()
var _piece_pivot: PackedVector3Array = PackedVector3Array()
var _piece_scale: PackedFloat32Array = PackedFloat32Array()
## Per piece, its CollisionShape3D nodes (often none).
var _piece_shapes: Array[Array] = []
## Node holding MultiMeshes -> {"<part>__<slot>": Array of CollisionShape3D}.
var _shape_index: Dictionary = {}
## Piece -> its world xz footprint, made on first use.
var _hull: Dictionary = {}
## Cell -> PackedInt32Array of the pieces whose bounds reach over it.
var _cells: Dictionary = {}
var _hidden: Dictionary = {}
## Piece -> the scale it is moving to.
var _moving: Dictionary = {}
## Pieces free to grow back but held down by the player or a pack: piece -> true.
var _waiting: Dictionary = {}

# The terrain's collision heightmaps, for the footprint: tile -> [corner, step, width, heights].
var _ground_tiles: Dictionary = {}
var _ground_size: float = 0.0

var _box: BoxShape3D = BoxShape3D.new()
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	_query.collide_with_areas = false
	_query.collide_with_bodies = true
	EventBus.sim_event.connect(_on_sim_event)
	Game.sim_replaced.connect(_on_sim_replaced)
	_on_sim_replaced()


func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		_refresh(false)
	_hold_back()
	if _moving.is_empty():
		return
	var step: float = delta / maxf(shrink_seconds, 0.001)
	var done: Array[int] = []
	for p: int in _moving:
		var target: float = _moving[p]
		var s: float = move_toward(_piece_scale[p], target, step)
		_set_scale(p, s)
		if s == target:
			done.append(p)
	for p: int in done:
		_moving.erase(p)
	_flush()


## Off puts every piece back at full size and stops following the sim; on follows it again.
func set_active(on: bool) -> void:
	_active = on
	if on:
		_refresh(true)
		return
	_dirty = false
	_moving.clear()
	_hidden.clear()
	_waiting.clear()
	for p: int in range(_piece_scale.size()):
		_set_scale(p, 1.0)
	_flush()


## Ends every shrink and regrowth now, after reading any footprints still stale. A piece held
## down by the player or a pack stays down.
func settle() -> void:
	if _dirty:
		_dirty = false
		_refresh(false)
	_hold_back()
	for p: int in _moving:
		var target: float = _moving[p]
		_set_scale(p, target)
	_moving.clear()
	_flush()


func piece_count() -> int:
	return _piece_scale.size()


func hidden_count() -> int:
	return _hidden.size()


func moving_count() -> int:
	return _moving.size()


func waiting_count() -> int:
	return _waiting.size()


## The instance buffer `mmi` had before any piece moved, or an empty array when it is not tracked.
func base_buffer(mmi: MultiMeshInstance3D) -> PackedFloat32Array:
	var part: int = _mmis.find(mmi)
	if part < 0:
		return PackedFloat32Array()
	return _base[part]


## The xz outline of what shows of piece `slot` of `mmi` above the ground, or an empty array when
## it is not tracked.
func footprint(mmi: MultiMeshInstance3D, slot: int) -> PackedVector2Array:
	var part: int = _mmis.find(mmi)
	if part < 0:
		return PackedVector2Array()
	for p: int in range(_piece_part.size()):
		if _piece_part[p] == part and _piece_slot[p] == slot:
			return _outline(p)[1]
	return PackedVector2Array()


func _on_sim_replaced() -> void:
	_sim = Game.sim
	if _sim == null:
		return
	if not _indexed:
		_index()
	_dirty = false
	for p: int in _moving:
		var target: float = _moving[p]
		_set_scale(p, target)
	_moving.clear()
	_refresh(true)


func _on_sim_event(e: Dictionary) -> void:
	var type: StringName = e.get("type", &"")
	if WATCHED.has(type):
		_dirty = true


func _index() -> void:
	_indexed = true
	_index_ground()
	var discs: Array[Vector3] = []
	for d: Dictionary in _sim.data.map.build + _sim.data.map.pond:
		var c: Vector2 = d["centre"]
		discs.append(Vector3(c.x, c.y, float(d["radius"]) + disc_reach))
	for path: NodePath in GROUPS:
		var group: Node = get_node_or_null(path)
		if group == null:
			continue
		for n: Node in group.find_children("*", "MultiMeshInstance3D", true, false):
			_add_part(n as MultiMeshInstance3D, discs)


func _index_ground() -> void:
	var terrain: Node = get_node_or_null(TERRAIN)
	if terrain == null:
		return
	for n: Node in terrain.get_children():
		var cs: CollisionShape3D = n as CollisionShape3D
		if cs == null or not cs.shape is HeightMapShape3D:
			continue
		var hm: HeightMapShape3D = cs.shape as HeightMapShape3D
		var xf: Transform3D = cs.global_transform
		var s: float = xf.basis.x.length()
		var size: float = float(hm.map_width - 1) * s
		var corner: Vector2 = Vector2(xf.origin.x, xf.origin.z) - Vector2(float(hm.map_width - 1), float(hm.map_depth - 1)) * s * 0.5
		_ground_size = size
		_ground_tiles[Vector2i(roundi(corner.x / size), roundi(corner.y / size))] = [corner, s, hm.map_width, hm.map_data, xf.origin.y]


## Height of the terrain at (x, z), split on the same diagonal as the chunk meshes; -INF off it.
func _ground(x: float, z: float) -> float:
	if _ground_size <= 0.0:
		return -INF
	var t: Array = _ground_tiles.get(Vector2i(floori(x / _ground_size), floori(z / _ground_size)), [])
	if t.is_empty():
		return -INF
	var corner: Vector2 = t[0]
	var s: float = t[1]
	var w: int = t[2]
	var data: PackedFloat32Array = t[3]
	var fx: float = (x - corner.x) / s
	var fz: float = (z - corner.y) / s
	var i: int = clampi(floori(fx), 0, w - 2)
	var j: int = clampi(floori(fz), 0, w - 2)
	var tx: float = fx - float(i)
	var tz: float = fz - float(j)
	var h00: float = data[j * w + i]
	var h10: float = data[j * w + i + 1]
	var h01: float = data[(j + 1) * w + i]
	var h11: float = data[(j + 1) * w + i + 1]
	var h: float = h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)
	if tx + tz <= 1.0:
		h = h00 + (h10 - h00) * tx + (h01 - h00) * tz
	var base_y: float = t[4]
	return base_y + h * s


func _add_part(mmi: MultiMeshInstance3D, discs: Array[Vector3]) -> void:
	var mm: MultiMesh = mmi.multimesh
	if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
		return
	var stride: int = 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var buf: PackedFloat32Array = mm.buffer
	if mm.instance_count == 0 or buf.size() < stride * mm.instance_count:
		return
	var bounds: AABB = mm.mesh.get_aabb()
	var foot: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var to_world: Transform3D = mmi.global_transform
	var part: int = -1
	for i: int in range(mm.instance_count):
		var xf: Transform3D = _slot_xf(buf, i * stride)
		var w: Transform3D = to_world * xf
		if not _near(w.origin, discs):
			continue
		if part < 0:
			part = _mmis.size()
			_mmis.append(mmi)
			_base.append(buf)
			_stride.append(stride)
			_bounds.append(bounds)
			_add_mesh_edges(mm.mesh)
			_low.append({})
			mmi.multimesh = mm.duplicate() as MultiMesh
		var p: int = _piece_part.size()
		_piece_part.append(part)
		_piece_slot.append(i)
		_piece_pivot.append(xf * foot)
		_piece_scale.append(1.0)
		_piece_shapes.append(_shapes_beside(mmi).get("%s__%d" % [mmi.name, i], []) as Array)
		var box: AABB = w * bounds
		for z: int in range(floori(box.position.z), floori(box.end.z - 0.0001) + 1):
			for x: int in range(floori(box.position.x), floori(box.end.x - 0.0001) + 1):
				var cell: Vector2i = Vector2i(x, z)
				var list: PackedInt32Array = _cells.get(cell, PackedInt32Array())
				list.append(p)
				_cells[cell] = list


func _add_mesh_edges(mesh: Mesh) -> void:
	var index: Dictionary = {}
	var verts: PackedVector3Array = PackedVector3Array()
	var faces: PackedVector3Array = mesh.get_faces()
	var at: PackedInt32Array = PackedInt32Array()
	for v: Vector3 in faces:
		var key: Vector3 = v.snapped(Vector3.ONE * 0.0001)
		var got: Variant = index.get(key)
		if got == null:
			index[key] = verts.size()
			at.append(verts.size())
			verts.append(v)
		else:
			at.append(int(got))
	var seen: Dictionary = {}
	var edges: PackedInt32Array = PackedInt32Array()
	for t: int in range(0, at.size() - 2, 3):
		for k: int in range(3):
			var a: int = at[t + k]
			var b: int = at[t + (k + 1) % 3]
			var pair: Vector2i = Vector2i(mini(a, b), maxi(a, b))
			if a != b and not seen.has(pair):
				seen[pair] = true
				edges.append(pair.x)
				edges.append(pair.y)
	_verts.append(verts)
	_edges.append(edges)


func _shapes_beside(mmi: MultiMeshInstance3D) -> Dictionary:
	var holder: Node = mmi.get_parent()
	if _shape_index.has(holder):
		return _shape_index[holder]
	var index: Dictionary = {}
	for body: Node in holder.get_children():
		if not body is StaticBody3D:
			continue
		for n: Node in body.get_children():
			var cs: CollisionShape3D = n as CollisionShape3D
			var shape_name: String = String(n.name)
			if cs == null or shape_name.get_slice_count("__") != 3:
				continue
			var key: String = "%s__%s" % [shape_name.get_slice("__", 0), shape_name.get_slice("__", 1)]
			var list: Array = index.get(key, [])
			list.append(cs)
			index[key] = list
	_shape_index[holder] = index
	return index


func _near(at: Vector3, discs: Array[Vector3]) -> bool:
	for d: Vector3 in discs:
		if Vector2(at.x - d.x, at.z - d.y).length_squared() < d.z * d.z:
			return true
	return false


static func _slot_xf(buf: PackedFloat32Array, o: int) -> Transform3D:
	return Transform3D(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]), Vector3(buf[o + 2], buf[o + 6], buf[o + 10]), Vector3(buf[o + 3], buf[o + 7], buf[o + 11]))


func _piece_xf(p: int) -> Transform3D:
	var part: int = _piece_part[p]
	return _mmis[part].global_transform * _slot_xf(_base[part], _piece_slot[p] * _stride[part])


func _refresh(snap: bool) -> void:
	if _sim == null or not _active:
		return
	var covered: Dictionary = {}
	for e: Dictionary in _sim.entities():
		var def: GameData.MachineDef = _sim.data.machine(e["def"])
		if def == null:
			continue
		var origin: Vector2i = e["origin"]
		var rotation: int = e["rotation"]
		for cell: Vector2i in Grid.footprint(def.size, origin, rotation):
			covered[cell] = true
	var hide: Dictionary = {}
	for cell: Vector2i in covered:
		for dz: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var list: PackedInt32Array = _cells.get(cell + Vector2i(dx, dz), PackedInt32Array())
				for p: int in list:
					if not hide.has(p) and _touches(p, cell):
						hide[p] = true
	var freed: Array[int] = []
	for p: int in _hidden:
		if not hide.has(p):
			freed.append(p)
	for p: int in hide:
		_waiting.erase(p)
		if not _hidden.has(p):
			_aim(p, 0.0, snap)
	_hidden = hide
	var held: Dictionary = _blocked(freed)
	for p: int in freed:
		if held.has(p):
			_waiting[p] = true
			if snap:
				_aim(p, 0.0, true)
		else:
			_aim(p, 1.0, snap)
	_flush()


## Lets each waiting piece grow once nothing holds it down, and sends a growing piece back down
## when the player or a pack comes into its bounds.
func _hold_back() -> void:
	var check: Array[int] = []
	for p: int in _waiting:
		check.append(p)
	for p: int in _moving:
		var target: float = _moving[p]
		if target == 1.0:
			check.append(p)
	if check.is_empty():
		return
	var held: Dictionary = _blocked(check)
	for p: int in check:
		if held.has(p):
			_waiting[p] = true
			_aim(p, 0.0, false)
		elif _waiting.has(p):
			_waiting.erase(p)
			_aim(p, 1.0, false)


## The pieces in `pieces` whose bounds, grown by regrow_margin, hold the player or a pack: one query
## over all of them first, then one per piece only when that finds something.
func _blocked(pieces: Array[int]) -> Dictionary:
	var held: Dictionary = {}
	if pieces.is_empty() or regrow_blockers == 0 or not is_inside_tree():
		return held
	var world: World3D = get_viewport().find_world_3d()
	if world == null:
		return held
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	_query.collision_mask = regrow_blockers
	var boxes: Array[AABB] = []
	var all: AABB = AABB()
	for k: int in range(pieces.size()):
		var p: int = pieces[k]
		var box: AABB = (_piece_xf(p) * _bounds[_piece_part[p]]).grow(regrow_margin)
		boxes.append(box)
		all = box if k == 0 else all.merge(box)
	if not _hits(space, all):
		return held
	for k: int in range(pieces.size()):
		if pieces.size() == 1 or _hits(space, boxes[k]):
			held[pieces[k]] = true
	return held


func _hits(space: PhysicsDirectSpaceState3D, box: AABB) -> bool:
	_box.size = box.size
	_query.shape = _box
	_query.transform = Transform3D(Basis.IDENTITY, box.get_center())
	return not space.intersect_shape(_query, 1).is_empty()


func _aim(p: int, target: float, snap: bool) -> void:
	if snap:
		_moving.erase(p)
		_set_scale(p, target)
	elif _piece_scale[p] != target:
		_moving[p] = target
	else:
		_moving.erase(p)


## The clearance is for machine parts that reach past their cells above the ground, so it applies
## to what stands up (the corners above the ground) and not to the thin edge where a piece meets it.
func _touches(p: int, cell: Vector2i) -> bool:
	var outlines: Array[PackedVector2Array] = _outline(p)
	if _meets(outlines[1], cell, 0.0):
		return true
	return _meets(outlines[0], cell, clearance)


## Whether an outline (a polygon, or one or two points when little of a piece shows) comes within
## `grow` metres of the cell's square.
static func _meets(outline: PackedVector2Array, cell: Vector2i, grow: float) -> bool:
	if outline.is_empty():
		return false
	var lo: Vector2 = Vector2(cell)
	var square: PackedVector2Array = PackedVector2Array([lo, lo + Vector2(1.0, 0.0), lo + Vector2.ONE, lo + Vector2(0.0, 1.0)])
	if Geometry2D.is_point_in_polygon(outline[0], square):
		return true
	if outline.size() == 2 and not Geometry2D.intersect_polyline_with_polygon(outline, square).is_empty():
		return true
	if outline.size() >= 3 and not Geometry2D.intersect_polygons(outline, square).is_empty():
		return true
	if grow <= 0.0:
		return false
	var n: int = outline.size()
	for k: int in range(4):
		var a: Vector2 = square[k]
		var b: Vector2 = square[(k + 1) % 4]
		for q: Vector2 in outline:
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) <= grow:
				return true
		for j: int in range(n if n > 1 else 0):
			if a.distance_to(Geometry2D.get_closest_point_to_segment(a, outline[j], outline[(j + 1) % n])) <= grow:
				return true
	return false


## Two convex outlines in xz of the part of the piece that stands over the ground at full size: of
## its corners above the ground, and of those with the points where its edges go into the ground.
func _outline(p: int) -> Array[PackedVector2Array]:
	var got: Variant = _hull.get(p)
	if got != null:
		return got
	var w: Transform3D = _piece_xf(p)
	var part: int = _piece_part[p]
	var verts: PackedVector3Array = _verts[part]
	var world: PackedVector3Array = PackedVector3Array()
	var over: PackedFloat32Array = PackedFloat32Array()
	var corners: PackedVector2Array = PackedVector2Array()
	for v: Vector3 in verts:
		var q: Vector3 = w * v
		var d: float = q.y - _ground(q.x, q.z) - SHOWS
		world.append(q)
		over.append(d)
		if d > 0.0:
			corners.append(Vector2(q.x, q.z))
	var shown: PackedVector2Array = corners.duplicate()
	var edges: PackedInt32Array = _edges[part]
	for e: int in range(0, edges.size(), 2):
		var da: float = over[edges[e]]
		var db: float = over[edges[e + 1]]
		if (da > 0.0) != (db > 0.0):
			var q: Vector3 = world[edges[e]].lerp(world[edges[e + 1]], da / (da - db))
			shown.append(Vector2(q.x, q.z))
	var both: Array[PackedVector2Array] = [_convex(corners), _convex(shown)]
	_hull[p] = both
	return both


static func _convex(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.remove_at(hull.size() - 1)
	return hull


func _set_scale(p: int, s: float) -> void:
	_piece_scale[p] = s
	var part: int = _piece_part[p]
	_part_dirty[part] = true
	if s < 1.0:
		_low[part][p] = true
	else:
		_low[part].erase(p)
	for n: Variant in _piece_shapes[p]:
		var cs: CollisionShape3D = n as CollisionShape3D
		if cs.disabled != (s < 1.0):
			cs.disabled = s < 1.0


## Rewrites each changed part's buffer from its base, with every low piece scaled about its foot.
func _flush() -> void:
	for part: int in _part_dirty:
		var buf: PackedFloat32Array = _base[part].duplicate()
		var stride: int = _stride[part]
		for p: int in _low[part]:
			var k: float = smoothstep(0.0, 1.0, _piece_scale[p])
			var o: int = _piece_slot[p] * stride
			var pivot: Vector3 = _piece_pivot[p]
			for r: int in range(3):
				for c: int in range(3):
					buf[o + r * 4 + c] *= k
				buf[o + r * 4 + 3] = pivot[r] + (buf[o + r * 4 + 3] - pivot[r]) * k
		_mmis[part].multimesh.buffer = buf
	_part_dirty.clear()
