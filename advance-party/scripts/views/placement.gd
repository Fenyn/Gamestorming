extends RefCounted
## Where a sim entity's scene stands, which belt piece it shows, and the path items take across a
## belt cell. Shared by the views, build mode and the play check.
##
## Machine scenes are built facing rotation 0: origin at the footprint centre on the ground, -Z is
## north and the front (tools/assets/build_machines.gd). Sim rotation r turns a footprint r quarter
## turns clockwise seen from above, which is a yaw of -r * PI / 2 about +Y.

const MACHINE_DIR: String = "res://scenes/machines/"
const BELT_STRAIGHT: StringName = &"belt_straight"
const BELT_PIECES: Array[StringName] = [&"belt_straight", &"belt_corner_left", &"belt_corner_right"]
## Splitter outputs as quarter turns from its facing: left, front, right (docs/contracts.md 5.3).
const SPLIT_TURNS: Array[int] = [3, 0, 1]
## Pipe pieces in the order pipe_piece() tries them. The first is also the piece for a pipe with
## one link or none.
const PIPE_PIECES: Array[StringName] = [&"pipe_straight", &"pipe_elbow", &"pipe_tee", &"pipe_cross"]
## Closes a pipe end that nothing joins.
const PIPE_CAP: StringName = &"pipe_cap"
## Air left between an item's bottom and a rail or sill it passes over.
const ITEM_GAP: float = 0.005
## Metres under a scene's top within which its points count as its top, for info's `top_half`.
const TOP_BAND: float = 0.5
## Rail tops are found by stepping in from an edge this far at a time.
const RAIL_STEP: float = 0.01
## Points along a belt path tried when finding where an inserter's line meets it.
const HAND_SAMPLES: int = 100
## Where the room inside a belt fitting is measured from: (across the mouth, above the sill), in
## metres, spanning the lower part of the opening an item passes through.
const MOUTH_PROBES: Array[Vector2] = [Vector2(0.0, 0.03), Vector2(-0.15, 0.03), Vector2(0.15, 0.03), Vector2(0.0, 0.2)]

static var _scenes: Dictionary = {}
static var _info: Dictionary = {}
static var _mouths: Dictionary = {}


## A belt cell as items cross it: they come in by `entry`, leave by `exit` (the belt's facing),
## and a cell holds `slots` items that each wait `slot_ticks` per slot.
class BeltGeo:
	extends RefCounted
	var cell: Vector2i = Vector2i.ZERO
	## The cell's centre at the height items ride at.
	var centre: Vector3 = Vector3.ZERO
	var entry: int = 2
	var exit: int = 0
	var slots: int = 2
	var slot_ticks: int = 1
	## A splitter's front item leaves by its left, front or right edge (SPLIT_TURNS).
	var splitter: bool = false
	## Lift above the surface that carries an item's bottom clear of this piece's rails.
	var rise: float = 0.0
	## Per side (N, E, S, W): how far in from that edge a rail reaches, 0 where the edge is open.
	var bands: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	## Per side: the depth of a built machine's belt fitting whose mouth opens on that edge (0
	## without one), and the lift above the surface that clears the fitting's sill.
	var mouth_depth: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var mouth_lift: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	## Lift above this cell's surface the front item needs at the exit edge to clear the rail of the
	## belt it feeds from the side; 0 when that belt's edge is open.
	var exit_rise: float = 0.0

	## Set by prepare(), for drawing many items fast: on a straight cell an item `a` of the way
	## along stands at line_start + line_step * a and faces cos_out, sin_out.
	var straight: bool = true
	var line_start: Vector3 = Vector3.ZERO
	var line_step: Vector3 = Vector3.ZERO
	var cos_out: float = 1.0
	var sin_out: float = 0.0
	var inv_slots: float = 0.5
	var inv_slot_ticks: float = 1.0

	var _e: Vector3 = Vector3.ZERO
	var _x: Vector3 = Vector3.ZERO
	var _yaw_in: float = 0.0
	var _yaw_out: float = 0.0

	## Call after setting entry, exit, centre, slots and slot_ticks.
	func prepare() -> void:
		_e = edge(entry)
		_x = edge(exit)
		straight = Grid.opposite(entry) == exit
		_yaw_in = _yaw(Grid.opposite(entry))
		_yaw_out = _yaw(exit)
		line_start = centre + _e
		line_step = _x - _e
		cos_out = cos(_yaw_out)
		sin_out = sin(_yaw_out)
		inv_slots = 1.0 / float(slots)
		inv_slot_ticks = 1.0 / float(slot_ticks)

	## The point `a` of the way along the path, 0 at the entry edge and 1 at the exit edge: a
	## straight line, or a quarter circle round the corner the two edges share.
	func path(a: float) -> Vector3:
		if straight:
			return line_start + line_step * a
		var k: Vector3 = _e + _x
		var t: float = a * PI * 0.5
		return centre + k + (_e - k) * cos(t) + (_x - k) * sin(t)

	## Where an item in `slot` is when it is `p` (0..1) of the way through it. An item that came
	## into slot 0 by another side than `entry` slides in from that side's edge instead.
	func point(slot: int, p: float, side: int) -> Vector3:
		var a1: float = float(slot + 1) / float(slots)
		if slot == 0 and side >= 0 and side != entry:
			return (centre + edge(side)).lerp(path(a1), p)
		var a0: float = float(slot) / float(slots)
		return path(lerpf(a0, a1, p))

	## The yaw an item faces at the same place. It turns with the path, and an item sliding in from
	## a side turns from that side's heading to the path's.
	func heading(slot: int, p: float, side: int) -> float:
		if slot == 0 and side >= 0 and side != entry:
			return lerp_angle(_yaw(Grid.opposite(side)), _path_heading(1.0 / float(slots)), p)
		return _path_heading((float(slot) + p) / float(slots))

	## A back-slot item that starts from `from`, where the cell before last drew it, instead of
	## from an edge.
	func point_from(slot: int, p: float, from: Vector3) -> Vector3:
		return from.lerp(path(float(slot + 1) / float(slots)), p)

	## A splitter's front item heading out by side `aim`: from where its slot starts on the line to
	## the middle of that edge.
	func aim_point(slot: int, p: float, aim: int) -> Vector3:
		return path(float(slot) / float(slots)).lerp(centre + edge(aim), p)

	## It turns to face `aim` over the first half of the slot.
	func aim_heading(p: float, aim: int) -> float:
		return lerp_angle(_yaw_out, _yaw(aim), minf(p * 2.0, 1.0))

	## Copies the rails of a piece with facts `piece_info` (see Placement.info), turned `turns`
	## quarter turns clockwise, onto this cell, whose items ride `surface` above its base.
	func set_rails(piece_info: Dictionary, turns: int, surface: float) -> void:
		var rest: PackedFloat32Array = piece_info["bands"]
		bands = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		for s: int in range(4):
			bands[Grid.turn(s, turns)] = rest[s]
		rise = maxf(float(piece_info["rail_top"]) - surface, 0.0) + ITEM_GAP

	func _path_heading(a: float) -> float:
		return lerp_angle(_yaw_in, _yaw_out, a)

	static func edge(side: int) -> Vector3:
		var d: Vector2i = Grid.dir_vec(side)
		return Vector3(float(d.x) * 0.5, 0.0, float(d.y) * 0.5)

	static func _yaw(quarter_turns: int) -> float:
		return -float(posmod(quarter_turns, 4)) * PI * 0.5


## The yaw that turns a scene built facing north by `quarter_turns` clockwise.
static func yaw(quarter_turns: int) -> float:
	return -float(posmod(quarter_turns, 4)) * PI * 0.5


static func footprint_centre(def: GameData.MachineDef, origin: Vector2i, rotation: int) -> Vector2:
	var rs: Vector2i = Grid.rotated_size(def.size, rotation)
	return Vector2(float(origin.x) + float(rs.x) * 0.5, float(origin.y) + float(rs.y) * 0.5)


## The transform of `def`'s scene at `origin` and `rotation`, turned `turns` quarter turns (the
## rotation for a machine; belt pieces differ, see scene_turns), standing on Sim.height_at of the
## origin cell.
static func entity_transform(sim: Sim, def: GameData.MachineDef, origin: Vector2i, rotation: int, turns: int) -> Transform3D:
	var c: Vector2 = footprint_centre(def, origin, rotation)
	var y: float = sim.height_at(origin)
	return Transform3D(Basis(Vector3.UP, yaw(turns)), Vector3(c.x, y, c.y))


## The origin that puts `def`'s footprint at `rotation` closest round world point `p`.
static func origin_for(def: GameData.MachineDef, rotation: int, p: Vector3) -> Vector2i:
	var rs: Vector2i = Grid.rotated_size(def.size, rotation)
	return Vector2i(floori(p.x - float(rs.x) * 0.5 + 0.5), floori(p.z - float(rs.y) * 0.5 + 0.5))


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


static func scene(id: StringName) -> PackedScene:
	if not _scenes.has(id):
		var path: String = MACHINE_DIR + String(id) + ".tscn"
		_scenes[id] = load(path) as PackedScene if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scenes[id]
	return ps


## Facts read once from scene `id`: `surface_y` (top of its Surface mesh, or -1 without one), the
## sides its belt_in and belt_out markers sit on at rest (-1 without the marker), `pipe_sides`
## (a bit per side, 1 << side, for each pipe_port marker at rest) and `pipe_ports` (per rest side,
## where that marker stands, Vector3.INF for none), `height` (the top of its meshes at rest, Fx
## aside), `top_half` (how far from the origin across x and z any of those meshes' points within
## TOP_BAND of that top reach), and for a piece with a Surface its rails: `bands` (per rest side,
## how far in from the edge the Body stands above the surface, 0 where the edge is open) and
## `rail_top` (the highest Body point in those bands).
static func info(id: StringName) -> Dictionary:
	if _info.has(id):
		var known: Dictionary = _info[id]
		return known
	var out: Dictionary = {"surface_y": -1.0, "in_side": -1, "out_side": -1, "pipe_sides": 0,
		"pipe_ports": PackedVector3Array([Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]),
		"bands": PackedFloat32Array([0.0, 0.0, 0.0, 0.0]), "rail_top": -1.0, "height": 0.0, "top_half": Vector2.ZERO}
	var ps: PackedScene = scene(id)
	if ps != null:
		var root: Node3D = ps.instantiate() as Node3D
		var height: float = 0.0
		var fx: Node = root.get_node_or_null(^"Fx")
		var bodies: Array[MeshInstance3D] = []
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh != null and (fx == null or not fx.is_ancestor_of(mi)):
				height = maxf(height, (_rest_xf(mi, root) * mi.mesh.get_aabb()).end.y)
				bodies.append(mi)
		out["height"] = height
		out["top_half"] = _top_half(bodies, root, height - TOP_BAND)
		var surf: MeshInstance3D = root.get_node_or_null(^"Surface") as MeshInstance3D
		if surf != null and surf.mesh != null:
			var top: float = surf.position.y + surf.mesh.get_aabb().end.y
			out["surface_y"] = top
			out["rail_top"] = top
			var body: MeshInstance3D = root.get_node_or_null(^"Body") as MeshInstance3D
			if body != null and body.mesh != null:
				_read_rails(body, top, out)
		var m_in: Node3D = root.get_node_or_null(^"belt_in") as Node3D
		if m_in != null:
			out["in_side"] = side_of(m_in.position)
		var m_out: Node3D = root.get_node_or_null(^"belt_out") as Node3D
		if m_out != null:
			out["out_side"] = side_of(m_out.position)
		var mask: int = 0
		var ports: PackedVector3Array = out["pipe_ports"]
		for c: Node in root.get_children():
			if String(c.name).begins_with("pipe_port"):
				var at: Vector3 = (c as Node3D).position
				mask |= 1 << side_of(at)
				ports[side_of(at)] = at
		out["pipe_sides"] = mask
		out["pipe_ports"] = ports
		root.free()
	_info[id] = out
	return out


## Fills `out` bands and rail_top by looking straight down on `body` along a line in from the middle
## of each edge.
static func _read_rails(body: MeshInstance3D, surface: float, out: Dictionary) -> void:
	var tm: TriangleMesh = body.mesh.generate_triangle_mesh()
	var to_mesh: Transform3D = body.transform.affine_inverse()
	var bands: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var rail_top: float = surface
	var above: float = body.transform.origin.y + body.mesh.get_aabb().end.y + 1.0
	var steps: int = int(0.5 / RAIL_STEP)
	for side: int in range(4):
		var d: Vector2i = Grid.dir_vec(side)
		var seen: bool = false
		for k: int in range(steps):
			var inset: float = (float(k) + 0.5) * RAIL_STEP
			var from: Vector3 = Vector3(float(d.x) * (0.5 - inset), above, float(d.y) * (0.5 - inset))
			var hit: Dictionary = tm.intersect_ray(to_mesh * from, to_mesh.basis * Vector3.DOWN)
			var top: float = (body.transform * (hit["position"] as Vector3)).y if not hit.is_empty() else -INF
			if top > surface + ITEM_GAP * 2.0:
				seen = true
				bands[side] = inset + RAIL_STEP * 0.5
				rail_top = maxf(rail_top, top)
			elif seen:
				break
	out["bands"] = bands
	out["rail_top"] = rail_top


## The side of the footprint a marker at rest position `p` sits on.
static func side_of(p: Vector3) -> int:
	if absf(p.x) > absf(p.z):
		return Grid.E if p.x > 0.0 else Grid.W
	return Grid.S if p.z > 0.0 else Grid.N


## Quarter turns that make belt piece `id`'s belt_out marker face `dir`.
static func scene_turns(id: StringName, dir: int) -> int:
	var out_side: int = info(id)["out_side"]
	if out_side < 0:
		return posmod(dir, 4)
	return posmod(dir - out_side, 4)


## The side items come in by on belt piece `id` turned to face `dir`.
static func entry_side(id: StringName, dir: int) -> int:
	var in_side: int = info(id)["in_side"]
	if in_side < 0:
		return Grid.opposite(dir)
	return Grid.turn(in_side, scene_turns(id, dir))


## The piece a belt at `cell` facing `dir` shows. Straight unless exactly one belt feeds it from a
## side and none from behind, as in Factorio; then the corner piece whose entry faces that side.
static func belt_piece(sim: Sim, cell: Vector2i, dir: int) -> StringName:
	var behind: bool = feeds(sim, cell - Grid.dir_vec(dir), cell)
	var left_side: int = Grid.turn(dir, 3)
	var right_side: int = Grid.turn(dir, 1)
	var left: bool = feeds(sim, cell + Grid.dir_vec(left_side), cell)
	var right: bool = feeds(sim, cell + Grid.dir_vec(right_side), cell)
	if behind or left == right:
		return BELT_STRAIGHT
	var want: int = left_side if left else right_side
	for piece: StringName in BELT_PIECES:
		if entry_side(piece, dir) == want:
			return piece
	return BELT_STRAIGHT


## The sides of `cell` a pipe there joins, a bit per side (1 << side), as PipeNet joins them: a
## pipe or tank next to it, or a machine fluid port whose outside cell it is. Blueprints count, so
## a planned line shows its final shape.
static func pipe_links(sim: Sim, cell: Vector2i) -> int:
	var mask: int = 0
	for side: int in range(4):
		var id: int = sim.entity_at(cell + Grid.dir_vec(side))
		if id == 0:
			continue
		var e: Dictionary = sim.entity(id)
		var def_id: StringName = e["def"]
		var def: GameData.MachineDef = sim.data.machine(def_id)
		if def == null:
			continue
		if def.kind == &"pipe" or def.kind == &"tank":
			mask |= 1 << side
			continue
		var origin: Vector2i = e["origin"]
		var rot: int = e["rotation"]
		for port: Dictionary in Grid.place_ports(def.fluid_ports, def.size, origin, rot):
			var outside: Vector2i = port["outside"]
			if outside == cell:
				mask |= 1 << side
				break
	return mask


## `mask` turned `turns` quarter turns clockwise.
static func turn_mask(mask: int, turns: int) -> int:
	var out: int = 0
	for side: int in range(4):
		if mask & (1 << side):
			out |= 1 << Grid.turn(side, turns)
	return out


## The pipe piece and its quarter turns, {piece, turns}, whose ends face exactly the sides in
## `links`. A pipe with one link runs straight on through it; one with none lies along `rotation`.
static func pipe_shape(links: int, rotation: int) -> Dictionary:
	var want: int = links
	var count: int = 0
	for side: int in range(4):
		if links & (1 << side):
			count += 1
	if count <= 1:
		var along: int = rotation
		for side: int in range(4):
			if links & (1 << side):
				along = side
		want = (1 << posmod(along, 4)) | (1 << Grid.opposite(posmod(along, 4)))
	for piece: StringName in PIPE_PIECES:
		var rest: int = info(piece)["pipe_sides"]
		for t: int in range(4):
			if turn_mask(rest, t) == want:
				return {"piece": piece, "turns": t}
	return {"piece": &"pipe", "turns": posmod(rotation, 4)}


## The piece a pipe at `cell` lying along `rotation` shows, from what it joins.
static func pipe_piece(sim: Sim, cell: Vector2i, rotation: int) -> Dictionary:
	return pipe_shape(pipe_links(sim, cell), rotation)


## Where caps go on pipe piece `piece` turned `turns` that joins `links`: one transform in the
## piece's own frame for each of its ends with nothing joined there, on that end's pipe_port marker
## and facing out along -Z. Only a pipe with one link or none has such an end.
static func pipe_caps(piece: StringName, turns: int, links: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var p: Dictionary = info(piece)
	var ports: PackedVector3Array = p["pipe_ports"]
	var free: int = turn_mask(int(p["pipe_sides"]), turns) & ~links
	for side: int in range(4):
		if free & (1 << side):
			var rest: int = posmod(side - turns, 4)
			out.append(Transform3D(Basis(Vector3.UP, yaw(rest)), ports[rest]))
	return out


## Keeps a child named Caps under `holder` (a pipe view or the pipe ghost, standing as piece `piece`
## turned `turns`) with a pipe_cap scene on each place pipe_caps gives. Returns the Caps node when
## it was made afresh and needs painting, or null when the caps were already right.
static func fit_caps(holder: Node3D, piece: StringName, turns: int, links: int) -> Node3D:
	var xfs: Array[Transform3D] = pipe_caps(piece, turns, links)
	var key: String = "%s %d %s" % [piece, turns, str(xfs)]
	var caps: Node3D = holder.get_node_or_null(^"Caps") as Node3D
	if caps != null and str(caps.get_meta(&"key", "")) == key:
		return null
	if caps != null:
		holder.remove_child(caps)
		caps.queue_free()
	caps = Node3D.new()
	caps.name = "Caps"
	caps.set_meta(&"key", key)
	var ps: PackedScene = scene(PIPE_CAP)
	if ps != null:
		for xf: Transform3D in xfs:
			var cap: Node3D = ps.instantiate() as Node3D
			cap.transform = xf
			caps.add_child(cap)
	holder.add_child(caps)
	return caps


## The belt fittings in machine scene `id`, read once: for each, `at` (the middle of its mouth at
## ground height, rest position), `inward` (the way into the machine, rest), `depth` (how far the
## fitting reaches in), `sill` (the highest point of its floor, above the scene's ground) and
## `out` (true when items come out of it).
static func mouths(id: StringName) -> Array[Dictionary]:
	if _mouths.has(id):
		var known: Array[Dictionary] = _mouths[id]
		return known
	var out: Array[Dictionary] = []
	var ps: PackedScene = scene(id)
	if ps != null:
		var root: Node3D = ps.instantiate() as Node3D
		var meshes: Array[MeshInstance3D] = []
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh != null:
				meshes.append(mi)
		for mi: MeshInstance3D in meshes:
			if mi.get_meta(&"port_kind", &"") != &"belt":
				continue
			var xf: Transform3D = _rest_xf(mi, root)
			var inward: Vector3 = (xf.basis * Vector3.BACK).normalized()
			var sill: float = xf.origin.y + _sill(mi.mesh)
			out.append({"at": xf.origin, "inward": inward, "depth": _room(meshes, root, xf.origin, inward, sill, mi.mesh.get_aabb().end.z),
				"sill": sill, "out": mi.get_meta(&"port_dir", &"") == &"out"})
		root.free()
	_mouths[id] = out
	return out


## The largest |x| and |z| at rest of any vertex of `meshes` at or above height `from`.
static func _top_half(meshes: Array[MeshInstance3D], root: Node, from: float) -> Vector2:
	var half: Vector2 = Vector2.ZERO
	for mi: MeshInstance3D in meshes:
		var xf: Transform3D = _rest_xf(mi, root)
		if (xf * mi.mesh.get_aabb()).end.y < from:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				var p: Vector3 = xf * v
				if p.y >= from:
					half = Vector2(maxf(half.x, absf(p.x)), maxf(half.y, absf(p.z)))
	return half


static func _rest_xf(n: Node, root: Node) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var at: Node = n
	while at != null and at != root:
		xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return xf


## How far in from mouth `at` an item can go before it meets any mesh of the machine (the fitting's
## back or the body behind it), at most `limit`: rays in along `inward` from points across the
## lower part of the opening.
static func _room(meshes: Array[MeshInstance3D], root: Node, at: Vector3, inward: Vector3, sill: float, limit: float) -> float:
	var across: Vector3 = inward.cross(Vector3.UP).normalized()
	var best: float = limit
	for mi: MeshInstance3D in meshes:
		var to_mesh: Transform3D = _rest_xf(mi, root).affine_inverse()
		var tm: TriangleMesh = mi.mesh.generate_triangle_mesh()
		for probe: Vector2 in MOUTH_PROBES:
			var from: Vector3 = Vector3(at.x, sill + probe.y, at.z) + across * probe.x
			var hit: Dictionary = tm.intersect_ray(to_mesh * from, to_mesh.basis * inward)
			if not hit.is_empty():
				var d: float = (to_mesh.affine_inverse() * (hit["position"] as Vector3) - from).dot(inward)
				if d > 0.0:
					best = minf(best, d)
	return best


## The highest floor point inside a fitting mesh built mouth at z = 0, reaching in along +z and
## centred on x = 0: straight down from the middle of the mouth's height at steps across its depth.
static func _sill(mesh: Mesh) -> float:
	var box: AABB = mesh.get_aabb()
	var tm: TriangleMesh = mesh.generate_triangle_mesh()
	var mid: float = box.position.y + box.size.y * 0.5
	var best: float = box.position.y
	var steps: int = maxi(int(box.end.z / RAIL_STEP), 1)
	for k: int in range(steps):
		var z: float = (float(k) + 0.5) * box.end.z / float(steps)
		var hit: Dictionary = tm.intersect_ray(Vector3(0.0, mid, z), Vector3.DOWN)
		if not hit.is_empty():
			best = maxf(best, (hit["position"] as Vector3).y)
	return best


## Where an inserter on edge `side` of belt cell `g` reaches the belt's centre line: the point of
## the path where it meets the inserter's line through the cell centre, the cell centre itself
## when the two lines run together. Items sit there at the surface height.
static func hand_point(g: BeltGeo, side: int) -> Vector3:
	var axis: Vector2i = Grid.dir_vec(side)
	var best: Vector3 = g.centre
	var best_off: float = INF
	var best_mid: float = INF
	for k: int in range(HAND_SAMPLES + 1):
		var p: Vector3 = g.path(float(k) / float(HAND_SAMPLES))
		var rel: Vector3 = p - g.centre
		var off: float = snappedf(absf(rel.x * float(axis.y) - rel.z * float(axis.x)), 0.0001)
		var mid: float = Vector2(rel.x, rel.z).length()
		if off < best_off or (off == best_off and mid < best_mid):
			best = p
			best_off = off
			best_mid = mid
	return best


## hand_point for the belt or splitter at `cell` as the sim has it, for an inserter on edge `side`:
## what an inserter arm reaches for.
static func belt_hand_point(sim: Sim, cell: Vector2i, side: int) -> Vector3:
	var id: int = sim.entity_at(cell)
	if id == 0:
		return Vector3.INF
	var e: Dictionary = sim.entity(id)
	var def_id: StringName = e["def"]
	var def: GameData.MachineDef = sim.data.machine(def_id)
	if def == null or (def.kind != &"belt" and def.kind != &"splitter"):
		return Vector3.INF
	var facing: int = e["rotation"]
	var piece: StringName = belt_piece(sim, cell, facing) if def.kind == &"belt" else def_id
	var top: float = float(info(piece)["surface_y"])
	if top < 0.0:
		top = float(info(BELT_STRAIGHT)["surface_y"])
	var g: BeltGeo = BeltGeo.new()
	g.cell = cell
	g.exit = facing
	g.entry = entry_side(piece, facing) if def.kind == &"belt" else Grid.opposite(facing)
	g.slots = maxi(def.slots, 1)
	g.slot_ticks = maxi(def.slot_ticks, 1)
	g.centre = Vector3(float(cell.x) + 0.5, sim.height_at(cell) + top, float(cell.y) + 0.5)
	g.prepare()
	return hand_point(g, side)


## True when a belt or splitter (built or blueprint) at `from` sends items into `to`.
static func feeds(sim: Sim, from: Vector2i, to: Vector2i) -> bool:
	var id: int = sim.entity_at(from)
	if id == 0:
		return false
	var e: Dictionary = sim.entity(id)
	var def_id: StringName = e["def"]
	var def: GameData.MachineDef = sim.data.machine(def_id)
	if def == null:
		return false
	var rot: int = e["rotation"]
	if def.kind == &"belt":
		return from + Grid.dir_vec(rot) == to
	if def.kind == &"splitter":
		for t: int in SPLIT_TURNS:
			if from + Grid.dir_vec(Grid.turn(rot, t)) == to:
				return true
	return false
