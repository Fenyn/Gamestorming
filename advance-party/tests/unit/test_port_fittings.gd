extends "res://tests/support/test_case.gd"
## Machine scenes agree with data/machines.json: every belt and fluid port has a fitting of its kind
## and direction on the edge the sim serves, at the height a belt or pipe meets it, facing out, at
## every rotation; no scene has a fitting the data does not list; and the fittings meet a belt end
## or a pipe flange with no gap and no overlap. Runs on data/ and scenes/machines/.

const Placement = preload("res://scripts/views/placement.gd")

## How far a fitting may stand from the point the sim serves.
const TOL: float = 0.05
## Vertices closer than this to the cell edge count as lying on it.
const ON_EDGE: float = 0.002
const SEED: int = 41027
const ORIGINS_PER_MACHINE: int = 3


func test_every_port_has_its_fitting_where_the_sim_serves_it() -> void:
	# Bugs caught: a fitting on the wrong edge or cell (the smelter's mouth in the middle of a face
	# whose port is on the west column), at the wrong height, turned the wrong way, an input fitting
	# where data says output, a port with no fitting, or a fitting that leaves its port when the
	# machine turns. Seeded origins put the machines on uneven ground.
	var g: GameData = GameData.load_dir()
	var sim: Sim = Sim.new_game(g, {"free_build": true, "all_unlocked": true})
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var belt_y: float = _marker_y(&"belt_straight", "belt_in")
	var pipe_y: float = _marker_y(&"pipe", "pipe_port_1")
	var errors: Array[String] = []
	var ports_seen: int = 0
	var ids: Array = g.machines.keys()
	ids.sort()
	for id: StringName in ids:
		var def: GameData.MachineDef = g.machine(id)
		if def.ports.is_empty() and def.fluid_ports.is_empty():
			continue
		var root: Node3D = Placement.scene(id).instantiate() as Node3D
		var fittings: Array[MeshInstance3D] = _fittings(root)
		for k: int in range(ORIGINS_PER_MACHINE):
			var origin: Vector2i = Vector2i(rng.randi_range(-60, 60), rng.randi_range(-60, 60))
			for r: int in range(4):
				var xf: Transform3D = Placement.entity_transform(sim, def, origin, r, r)
				var ground: float = sim.height_at(origin)
				var wanted: Array[Dictionary] = []
				for p: Dictionary in Grid.place_ports(def.ports, def.size, origin, r):
					wanted.append({"port": p, "kind": &"belt", "y": ground + belt_y})
				for p: Dictionary in Grid.place_ports(def.fluid_ports, def.size, origin, r):
					wanted.append({"port": p, "kind": &"fluid", "y": ground + pipe_y})
				ports_seen += wanted.size()
				var used: Array[MeshInstance3D] = []
				for w: Dictionary in wanted:
					var p: Dictionary = w["port"]
					var cell: Vector2i = p["cell"]
					var side: int = p["side"]
					var sv: Vector2i = Grid.dir_vec(side)
					var want: Vector3 = Vector3(float(cell.x) + 0.5 + float(sv.x) * 0.5, float(w["y"]), float(cell.y) + 0.5 + float(sv.y) * 0.5)
					var out_dir: Vector3 = Vector3(float(sv.x), 0.0, float(sv.y))
					var hit: MeshInstance3D = null
					for f: MeshInstance3D in fittings:
						if used.has(f) or f.get_meta(&"port_kind") != w["kind"] or f.get_meta(&"port_dir") != p["dir"]:
							continue
						var fx: Transform3D = xf * _rel_xf(f, root)
						if fx.origin.distance_to(want) <= TOL and (fx.basis * Vector3.FORWARD).normalized().dot(out_dir) > 0.99:
							hit = f
							break
					if hit == null:
						errors.append("%s r%d at %s: no %s %s fitting at %s facing %s" % [id, r, origin, w["kind"], p["dir"], want, out_dir])
					else:
						used.append(hit)
				if used.size() != fittings.size():
					errors.append("%s r%d: %d fittings, %d ports" % [id, r, fittings.size(), wanted.size()])
		root.free()
	eq(errors, [] as Array[String], "fittings that disagree with the ports in data")
	check(ports_seen > 0, "the data lists ports to check")


func test_machines_without_ports_have_no_fittings() -> void:
	# Bug caught: a fitting left on a machine that takes items only by inserter (assembler, lab),
	# which tells the player a belt can feed it.
	var g: GameData = GameData.load_dir()
	var stray: Array[String] = []
	var ids: Array = g.machines.keys()
	ids.sort()
	for id: StringName in ids:
		var def: GameData.MachineDef = g.machine(id)
		if not (def.ports.is_empty() and def.fluid_ports.is_empty()):
			continue
		var ps: PackedScene = Placement.scene(id)
		if ps == null:
			continue
		var root: Node3D = ps.instantiate() as Node3D
		if not _fittings(root).is_empty():
			stray.append(String(id))
		root.free()
	eq(stray, [] as Array[String], "machines with no ports in data that show a fitting")


func test_belt_fittings_meet_the_belt_end() -> void:
	# Bugs caught: a fitting that stops short of the cell edge (a gap the ground shows through), one
	# that pokes past it into the belt (faces fighting where they overlap), a floor that is not at
	# the belt bed's height (a step items would drop off), or a mouth narrower than the belt.
	var bed_top: float = _top_at_edge(_mesh_of(&"belt_straight", "Body"), 0.5, 0.3, 0.5)
	for key: String in ["BeltIn", "BeltOut"]:
		var mesh: Mesh = _fitting_mesh(&"smelter", key)
		if mesh == null:
			check(false, "smelter has no %s fitting to measure" % key)
			continue
		var box: AABB = mesh.get_aabb()
		near(box.position.z, 0.0, ON_EDGE, "%s starts on the cell edge, not short of it or past it" % key)
		near(_top_at_edge(mesh, 0.0, 0.3, bed_top + 0.05), bed_top, 0.01, "%s floor at the belt bed's height" % key)
		check(_half_width_at_edge(mesh, 0.0) >= 0.45, "%s mouth spans the belt's width (half width %.3f)" % [key, _half_width_at_edge(mesh, 0.0)])


func test_pipe_fittings_meet_the_pipe_flange() -> void:
	# Bugs caught: a pipe fitting short of the edge or past it, or a flange of another size or height
	# than the pipe's own, which leaves a step or a gap where the two meet.
	var pipe: Mesh = _mesh_of(&"pipe", "Body")
	var pipe_half: float = _half_width_at_edge(pipe, 0.5)
	var pipe_top: float = _top_at_edge(pipe, 0.5, 1.0, 1.0)
	for id_key: Array in [[&"chemical_plant", "PipeIn1"], [&"chemical_plant", "PipeOut2"]]:
		var root: Node3D = Placement.scene(id_key[0]).instantiate() as Node3D
		var mi: MeshInstance3D = root.get_node_or_null(NodePath("Ports/" + str(id_key[1]))) as MeshInstance3D
		if mi == null or mi.mesh == null:
			check(false, "%s has no %s fitting to measure" % id_key)
			root.free()
			continue
		var mesh: Mesh = mi.mesh
		near(mesh.get_aabb().position.z, 0.0, ON_EDGE, "%s starts on the cell edge" % id_key[1])
		near(_half_width_at_edge(mesh, 0.0), pipe_half, 0.005, "%s flange as wide as the pipe's" % id_key[1])
		near(mi.position.y + _top_at_edge(mesh, 0.0, 1.0, 1.0), pipe_top, 0.005, "%s flange top as high as the pipe's" % id_key[1])
		root.free()


# --- helpers ----------------------------------------------------------------------------------

func _fittings(root: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		if n.has_meta(&"port_kind"):
			out.append(n as MeshInstance3D)
	return out


func _rel_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != root and cur != null:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _marker_y(piece: StringName, marker: String) -> float:
	var root: Node3D = Placement.scene(piece).instantiate() as Node3D
	var m: Node3D = root.get_node_or_null(NodePath(marker)) as Node3D
	var y: float = m.position.y if m != null else NAN
	root.free()
	return y


func _mesh_of(piece: StringName, node: String) -> Mesh:
	var root: Node3D = Placement.scene(piece).instantiate() as Node3D
	var mi: MeshInstance3D = root.get_node_or_null(NodePath(node)) as MeshInstance3D
	var mesh: Mesh = mi.mesh if mi != null else null
	root.free()
	return mesh


func _fitting_mesh(id: StringName, node: String) -> Mesh:
	return _mesh_of(id, "Ports/" + node)


## Vertices of `mesh` that lie on the plane z = `z` (either sign).
func _edge_points(mesh: Mesh, z: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for s: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			if absf(absf(v.z) - absf(z)) <= ON_EDGE and (z == 0.0 or signf(v.z) == signf(z) or absf(v.z) <= ON_EDGE):
				out.append(v)
	return out


## The highest vertex on edge z = `z` within `half_x` of the middle and below `below`.
func _top_at_edge(mesh: Mesh, z: float, half_x: float, below: float) -> float:
	var top: float = -INF
	for v: Vector3 in _edge_points(mesh, z):
		if absf(v.x) <= half_x and v.y <= below:
			top = maxf(top, v.y)
	return top


func _half_width_at_edge(mesh: Mesh, z: float) -> float:
	var w: float = 0.0
	for v: Vector3 in _edge_points(mesh, z):
		w = maxf(w, absf(v.x))
	return w
