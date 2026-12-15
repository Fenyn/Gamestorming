extends RefCounted
## Machine half of the audit (audit.gd): every machine scene at four rotations against its
## footprint, the ground and its collider; belt and pipe ports against the data; neighbours side by
## side; the inserter arm, belt items and turbine rotor while they move; blueprint holograms.

const Runner = preload("res://scenes/dev/audit/audit.gd")
const Geo = preload("res://tools/audit/audit_geo.gd")
const Placement = preload("res://scripts/views/placement.gd")
const EntityView = preload("res://scripts/views/entity_view.gd")
const ItemMeshes = preload("res://scripts/views/item_meshes.gd")

const MACHINE_DIR: String = "res://scenes/machines/"
## Scenes the views draw for belts, and the pipe pieces they pick by a pipe's links.
const BELT_PIECES: Array[StringName] = [&"belt_straight", &"belt_corner_left", &"belt_corner_right"]
const PIPE_PIECES: Array[StringName] = [&"pipe_straight", &"pipe_elbow", &"pipe_tee", &"pipe_cross"]

# Audit tolerances, not design numbers.
const OVERHANG_TOL: float = 0.02
const FLOAT_TOL: float = 0.02
const CLIP_TOL: float = 0.15
const AIR_TOL: float = 0.3
const MARKER_TOL: float = 0.05
## Poses per item through one swing.
const SWING_SAMPLES: int = 120
## A moving part this far into a neighbour or less only touches it.
const MOVE_TOL: float = 0.01
## The coordinator's ruling on belt items: lifted only over a rail, and for at most this much
## travel after the item leaves it.
const SETTLE_MAX: float = 0.15
const SETTLE_TOL: float = 0.01
## Frames drawn per tick in the live belt run, as at 60 frames a second.
const LIVE_FRAMES: int = 3
const FX_TOL: float = 0.02
const ROTOR_STEPS: int = 24
## Ticks the belt test runs, inside the brief's cap of 2,000.
const BELT_TICKS: int = 900
## Ticks the life support set runs before its pictures.
const LIFE_TICKS: int = 200

## Clear flat build floor for staging, east of the lander, inside the 90 m disc.
const STAGE_ORIGIN: Vector2i = Vector2i(64, -11)

var a: Runner
var stamps: Dictionary = {}
var rows: Array[Dictionary] = []
## Def id -> soup box at rotation 0 for the hologram comparison.
var built_boxes: Dictionary = {}
var join_tiles: Array[Image] = []
var move_tiles: Array[Image] = []
var swing_tiles: Array[Image] = []
var life_tiles: Array[Image] = []
## Mesh -> its triangles, for parts posed many times.
var _tri_cache: Dictionary = {}


func _init(runner: Runner) -> void:
	a = runner


func run() -> void:
	_read_stamps()
	await _each_scene()
	_belt_piece_edges()
	_pipe_piece_edges()
	print("")
	print("PORT FINDINGS")
	await _ports()
	print("END PORT FINDINGS")
	print("")
	await _neighbours()
	await _moving()
	await _holograms()
	await _life_support()
	if a.sheets_on:
		a.save_sheet("joins.png", join_tiles.slice(0, 12), 3)
		a.save_sheet("joins_2.png", join_tiles.slice(12), 3)
		a.save_sheet("moving.png", move_tiles, 3)
		a.save_sheet("swing.png", swing_tiles, 3)
		a.save_sheet("life_support.png", life_tiles, 3)
		await _scale_shots()
		await _tank_shots()
		await _rows_sheets()


func _read_stamps() -> void:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	for f: String in DirAccess.get_files_at(MACHINE_DIR):
		if not f.ends_with(".tscn"):
			continue
		var t: int = FileAccess.get_modified_time(MACHINE_DIR + f) + bias
		stamps[f.get_basename()] = Time.get_datetime_string_from_unix_time(t, true)
	var dir: String = ProjectSettings.globalize_path(MACHINE_DIR)
	a.info("machine scenes read from %s at %s" % [dir, Time.get_datetime_string_from_system(false, true)])


func _where(scene_id: StringName) -> String:
	return "scenes/machines/%s.tscn (modified %s)" % [scene_id, str(stamps.get(String(scene_id), "?"))]


func _def_for(scene_id: StringName) -> GameData.MachineDef:
	if BELT_PIECES.has(scene_id) or scene_id == &"belt":
		return Game.data.machine(&"belt")
	if PIPE_PIECES.has(scene_id):
		return Game.data.machine(&"pipe")
	return Game.data.machine(scene_id)


func _scene_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in Game.data.machines.keys():
		if id == &"belt":
			out.append_array(BELT_PIECES)
		else:
			out.append(id)
	out.append_array(PIPE_PIECES)
	return out


func _turns(scene_id: StringName, rotation: int) -> int:
	if BELT_PIECES.has(scene_id):
		return Placement.scene_turns(scene_id, rotation)
	return rotation


func _stage(scene_id: StringName, origin: Vector2i, rotation: int) -> Node3D:
	var ps: PackedScene = Placement.scene(scene_id)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate() as Node3D
	var def: GameData.MachineDef = _def_for(scene_id)
	n.transform = Placement.entity_transform(Game.sim, def, origin, rotation, _turns(scene_id, rotation))
	a.stage.add_child(n)
	return n


func _rect(def: GameData.MachineDef, origin: Vector2i, rotation: int) -> Rect2:
	return Rect2(Vector2(origin), Vector2(Grid.rotated_size(def.size, rotation)))


# --- 7. each scene at four rotations ------------------------------------------------------------

func _each_scene() -> void:
	var sim: Sim = Game.sim
	for scene_id: StringName in _scene_ids():
		var def: GameData.MachineDef = _def_for(scene_id)
		if def == null or Placement.scene(scene_id) == null:
			a.add("machine_scene", String(scene_id), "no scene for a machine in data", "", Vector3.INF, MACHINE_DIR, 5.0)
			continue
		var worst: PackedFloat32Array = PackedFloat32Array([-INF, -INF, -INF, -INF])
		var low: float = INF
		var high: float = -INF
		var clip: float = 0.0
		var clip_note: String = ""
		var air: float = 0.0
		var air_share: float = 0.0
		var open_share: float = 0.0
		var bare_share: float = 0.0
		var col_top: float = 0.0
		var size3: Vector3 = Vector3.ZERO
		for r: int in range(4):
			a.clear_stage()
			var n: Node3D = _stage(scene_id, STAGE_ORIGIN, r)
			await a.physics_frames(2)
			var soup: Geo.Soup = Geo.soup_of(n, n.global_transform)
			var rect: Rect2 = _rect(def, STAGE_ORIGIN, r)
			var ground: float = sim.height_at(STAGE_ORIGIN)
			var oh: PackedFloat32Array = Geo.overhang(soup.box, rect)
			for i: int in range(4):
				worst[i] = maxf(worst[i], oh[i])
			low = minf(low, soup.box.position.y - ground)
			high = maxf(high, soup.box.end.y - ground)
			if r == 0:
				size3 = soup.box.size
				built_boxes[scene_id] = soup.box
				var cb: AABB = Geo.union(Geo.collider_boxes(n, n.global_transform))
				col_top = cb.end.y - ground
			var c: Dictionary = _collider_rays(n, soup, rect, ground)
			if float(c["clip"]) > clip:
				clip = float(c["clip"])
				clip_note = "r%d %s" % [r, str(c["clip_at"])]
			air = maxf(air, float(c["air"]))
			air_share = maxf(air_share, float(c["air_share"]))
			open_share = maxf(open_share, float(c["open_share"]))
			bare_share = maxf(bare_share, float(c["bare_share"]))
		a.clear_stage()
		var sides: Array[String] = []
		var over: float = 0.0
		for i: int in range(4):
			sides.append("%s %+.0f" % [Geo.side_name(i), worst[i] * 100.0])
			over = maxf(over, worst[i])
		var unused: String = ""
		rows.append({"id": scene_id, "def": def, "size": size3, "top": high, "low": low, "col_top": col_top})
		a.info("machine %-18s %dx%d mesh %.2f x %.2f x %.2f m, worst overhang over 4 rotations (cm) %s, lowest %+.3f m, top %.2f m, collider top %.2f m, collider inside mesh %.2f m, collider proud of mesh %.2f m on %.0f%% of rays, rays through gaps %.0f%%, mesh with no collider behind %.0f%%%s" % [scene_id, def.size.x, def.size.y, size3.x, size3.y, size3.z, ", ".join(sides), low, high, col_top, clip, air, air_share * 100.0, open_share * 100.0, bare_share * 100.0, unused])
		var w: float = 0.3 if PIPE_PIECES.has(scene_id) else 1.0
		if over > OVERHANG_TOL:
			a.add("machine_overhang", _where(scene_id), "%s reaches past its %d x %d footprint, so it passes into a neighbour placed against it%s" % [scene_id, def.size.x, def.size.y, unused], "worst over 4 rotations (cm): %s" % ", ".join(sides), Vector3.INF, "scenes/machines/%s.tscn" % scene_id, (2.0 + over * 10.0) * w)
		if low > FLOAT_TOL:
			a.add("machine_floating", _where(scene_id), "%s has no part touching the ground%s" % [scene_id, unused], "lowest point %.3f m above the ground" % low, Vector3.INF, "scenes/machines/%s.tscn" % scene_id, (2.0 + low * 20.0) * w)
		if clip > CLIP_TOL or bare_share > 0.05:
			a.add("machine_collider", _where(scene_id), "%s's collider sits inside its mesh, so the player's body goes into the model" % scene_id, "collider up to %.2f m inside the mesh face (%s); %.0f%% of side rays meet the mesh with no collider behind it" % [clip, clip_note, bare_share * 100.0], Vector3.INF, "scenes/machines/%s.tscn" % scene_id, (1.5 + clip * 4.0 + bare_share * 4.0) * w)
		if air > AIR_TOL and air_share > 0.25:
			a.add("machine_collider", _where(scene_id), "%s's box collider stands well out from the model, so the player stops in the air beside it" % scene_id, "up to %.2f m of air on %.0f%% of side rays; %.0f%% of rays pass through gaps in the model but hit the box" % [air, air_share * 100.0, open_share * 100.0], Vector3.INF, "scenes/machines/%s.tscn" % scene_id, (0.8 + air) * w)
		if over <= OVERHANG_TOL and low <= FLOAT_TOL and clip <= CLIP_TOL and bare_share <= 0.05 and (air <= AIR_TOL or air_share <= 0.25):
			a.note_clean("%s: inside its footprint at 4 rotations, on the ground, collider never inside the model, air between collider and model on at most 25%% of side rays (worst %.2f m on %.0f%%)" % [scene_id, air, air_share * 100.0])


## Horizontal rays from each side at several heights against the model and the collider.
func _collider_rays(n: Node3D, soup: Geo.Soup, rect: Rect2, ground: float) -> Dictionary:
	var out: Dictionary = {"clip": 0.0, "clip_at": "", "air": 0.0, "air_share": 0.0, "open_share": 0.0, "bare_share": 0.0}
	var body: CollisionObject3D = null
	for c: Node in n.find_children("*", "CollisionObject3D", true, false):
		body = c as CollisionObject3D
	if body == null:
		return out
	var col: AABB = Geo.union(Geo.collider_boxes(n, n.global_transform))
	var space: PhysicsDirectSpaceState3D = a.space()
	var rays: int = 0
	var air_n: int = 0
	var open_n: int = 0
	var bare_n: int = 0
	for hy: float in [0.12, 0.5, 1.0, 1.6, 2.4]:
		var y: float = ground + hy
		if y > minf(col.end.y, soup.box.end.y) - 0.05:
			continue
		var slab: AABB = AABB(Vector3(soup.box.position.x - 1.0, y - 0.02, soup.box.position.z - 1.0), Vector3(soup.box.size.x + 2.0, 0.04, soup.box.size.z + 2.0))
		var cand: PackedInt32Array = soup.within(slab)
		for side: int in range(4):
			var d2: Vector2i = Grid.dir_vec(side)
			var inward: Vector3 = Vector3(-d2.x, 0.0, -d2.y)
			for k: int in range(7):
				var t: float = (float(k) + 0.5) / 7.0
				var from: Vector3
				if side == Grid.N or side == Grid.S:
					var x: float = lerpf(rect.position.x + 0.05, rect.end.x - 0.05, t)
					from = Vector3(x, y, rect.position.y - 1.5 if side == Grid.N else rect.end.y + 1.5)
				else:
					var z: float = lerpf(rect.position.y + 0.05, rect.end.y - 0.05, t)
					from = Vector3(rect.end.x + 1.5 if side == Grid.E else rect.position.x - 1.5, y, z)
				var d_mesh: float = INF if cand.is_empty() else Geo.ray_hit(soup, from, inward, cand)
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + inward * 14.0, 4)
				var hit: Dictionary = space.intersect_ray(q)
				var d_col: float = INF
				if not hit.is_empty() and hit["collider"] == body:
					d_col = from.distance_to(hit["position"] as Vector3)
				if is_inf(d_mesh) and is_inf(d_col):
					continue
				rays += 1
				if is_inf(d_mesh):
					open_n += 1
					continue
				if is_inf(d_col):
					bare_n += 1
					continue
				if d_col - d_mesh > float(out["clip"]):
					out["clip"] = d_col - d_mesh
					out["clip_at"] = "%s side at %.1f m up" % [Geo.side_name(side), hy]
				if d_mesh - d_col > AIR_TOL:
					air_n += 1
					out["air"] = maxf(float(out["air"]), d_mesh - d_col)
	if rays > 0:
		out["air_share"] = float(air_n) / float(rays)
		out["open_share"] = float(open_n) / float(rays)
		out["bare_share"] = float(bare_n) / float(rays)
	return out


## Belt surface and rails against the cell edges they join at.
func _belt_piece_edges() -> void:
	var tops: Array[String] = []
	var top_lo: float = INF
	var top_hi: float = -INF
	var gaps: Array[String] = []
	var worst: float = 0.0
	for piece: StringName in BELT_PIECES:
		var n: Node3D = (Placement.scene(piece) as PackedScene).instantiate() as Node3D
		var info: Dictionary = Placement.info(piece)
		var surf: Geo.Soup = Geo.soup_of(n.get_node(^"Surface"), Geo.rel_xf(n.get_node(^"Surface"), n)) if n.has_node(^"Surface") else Geo.Soup.new()
		var body: Geo.Soup = Geo.soup_of(n, Transform3D.IDENTITY, ["Surface"])
		var top: float = float(info["surface_y"])
		tops.append("%s %.3f" % [piece, top])
		top_lo = minf(top_lo, top)
		top_hi = maxf(top_hi, top)
		for which: String in ["in_side", "out_side"]:
			var side: int = int(info[which])
			if side < 0:
				continue
			var s_short: float = _edge_short(surf.box, side)
			var b_short: float = _edge_short(body.box, side)
			gaps.append("%s %s (%s): surface %+.1f cm, rails %+.1f cm" % [piece, which.get_slice("_", 0), Geo.side_name(side), s_short * 100.0, b_short * 100.0])
			worst = maxf(worst, maxf(absf(s_short), absf(b_short)))
		n.free()
	a.info("belt surface tops: %s" % ", ".join(tops))
	a.info("belt piece shortfall from the joining edge (+ stops short, - pokes past): %s" % "; ".join(gaps))
	if top_hi - top_lo > 0.005:
		a.add("join_step", _where(&"belt_straight"), "belt pieces have different surface heights, so items step at a corner join", "tops %s" % ", ".join(tops), Vector3.INF, "scenes/machines/belt_*.tscn", 2.0 + (top_hi - top_lo) * 40.0)
	if worst > 0.01:
		a.add("join_gap", "belt pieces", "belt surfaces or rails stop short of, or poke past, the edge they join at", "worst %.1f cm; %s" % [worst * 100.0, "; ".join(gaps)], Vector3.INF, "scenes/machines/belt_*.tscn", 1.5 + worst * 20.0)
	else:
		a.note_clean("belt pieces meet their in and out edges within 1 cm; surface tops %s" % ", ".join(tops))


## Distance from `box` to the cell edge on `side`, in a 1 m cell centred on the origin.
static func _edge_short(box: AABB, side: int) -> float:
	match side:
		Grid.N:
			return box.position.z + 0.5
		Grid.S:
			return 0.5 - box.end.z
		Grid.E:
			return 0.5 - box.end.x
		_:
			return box.position.x + 0.5


func _pipe_piece_edges() -> void:
	var notes: Array[String] = []
	var worst: float = 0.0
	var pieces: Array[StringName] = [&"pipe"]
	pieces.append_array(PIPE_PIECES)
	for piece: StringName in pieces:
		var ps: PackedScene = Placement.scene(piece)
		if ps == null:
			continue
		var n: Node3D = ps.instantiate() as Node3D
		var body: Geo.Soup = Geo.soup_of(n, Transform3D.IDENTITY)
		var marks: Array[String] = []
		for m: Node in n.get_children():
			if not String(m.name).begins_with("pipe_port"):
				continue
			var p: Vector3 = (m as Node3D).position
			var side: int = Placement.side_of(p)
			var short: float = _edge_short(body.box, side)
			marks.append("%s %+.1f cm" % [Geo.side_name(side), short * 100.0])
			worst = maxf(worst, absf(short))
		notes.append("%s [%s]" % [piece, ", ".join(marks)])
		n.free()
	a.info("pipe body shortfall from each port edge: %s" % "; ".join(notes))
	if worst > 0.01:
		a.add("join_gap", "pipe pieces", "pipe bodies stop short of, or poke past, the edge at a port marker", "worst %.1f cm; %s" % [worst * 100.0, "; ".join(notes)], Vector3.INF, "scenes/machines/pipe*.tscn", 1.0 + worst * 10.0)


# --- ports --------------------------------------------------------------------------------------

func _ports() -> void:
	var sim: Sim = Game.sim
	for id: StringName in Game.data.machines.keys():
		var def: GameData.MachineDef = Game.data.machine(id)
		var scene_id: StringName = &"belt_straight" if id == &"belt" else id
		if def.ports.is_empty() and def.fluid_ports.is_empty() and id != &"tank":
			continue
		var belt_err: Array[String] = []
		var fluid_err: Array[String] = []
		var stray: Array[String] = []
		for r: int in range(4):
			a.clear_stage()
			var n: Node3D = _stage(scene_id, STAGE_ORIGIN, r)
			var placed: Array[Dictionary] = Grid.place_ports(def.ports, def.size, STAGE_ORIGIN, r)
			for port: Dictionary in placed:
				var is_out: bool = port["dir"] == &"out"
				var m: Node3D = n.get_node_or_null(NodePath("belt_out" if is_out else "belt_in")) as Node3D
				if m == null:
					belt_err.append("r%d %s: no marker" % [r, port["dir"]])
					continue
				var d: Vector3 = _vec(int(port["side"]))
				var scene_dir: Vector3 = (n.global_basis * (Vector3.FORWARD if is_out else Vector3.BACK)).normalized()
				var mp: Vector3 = m.global_position
				var inside: Vector2i = Placement.cell_of(mp - d * 0.25)
				var beyond: Vector2i = Placement.cell_of(mp + d * 0.75)
				if scene_dir.dot(d) < 0.99 or inside != port["cell"] or beyond != port["outside"]:
					belt_err.append("r%d %s: marker in %s serving %s, data %s serving %s" % [r, port["dir"], str(inside), str(beyond), str(port["cell"]), str(port["outside"])])
			var markers: Array[Node3D] = []
			for c: Node in n.get_children():
				if String(c.name).begins_with("pipe_port"):
					markers.append(c as Node3D)
			var used: Dictionary = {}
			for port: Dictionary in Grid.place_ports(def.fluid_ports, def.size, STAGE_ORIGIN, r):
				var d: Vector3 = _vec(int(port["side"]))
				var found: bool = false
				for m: Node3D in markers:
					var mp: Vector3 = m.global_position
					if Placement.cell_of(mp - d * 0.25) == port["cell"] and Placement.cell_of(mp + d * 0.75) == port["outside"]:
						found = true
						used[m.name] = true
				if not found:
					var at: Array[String] = []
					for m: Node3D in markers:
						var lp: Vector3 = m.position
						at.append("%s (%.1f, %.1f)" % [m.name, lp.x, lp.z])
					fluid_err.append("r%d %s %s at %s side %s has no marker; markers at %s" % [r, str(port["fluid"]), port["dir"], str(port["cell"]), Geo.side_name(int(port["side"])), ", ".join(at)])
			if r == 0:
				var seen: Dictionary = {}
				for m: Node3D in markers:
					var key: Vector3 = m.position.snapped(Vector3.ONE * 0.01)
					if seen.has(key):
						stray.append("%s sits on %s at %s" % [m.name, str(seen[key]), str(m.position)])
					seen[key] = m.name
					if not used.has(m.name) and not def.fluid_ports.is_empty():
						stray.append("%s at (%.2f, %.2f) matches no data port" % [m.name, m.position.x, m.position.z])
					var lp: Vector3 = m.position
					var half: Vector2 = Vector2(def.size) * 0.5
					var edge_x: bool = absf(absf(lp.x) - half.x) < MARKER_TOL
					var edge_z: bool = absf(absf(lp.z) - half.y) < MARKER_TOL
					if def.size.x > 1 and not edge_x and not edge_z:
						stray.append("%s at (%.2f, %.2f) sits inside the footprint, %.2f m from the edge" % [m.name, lp.x, lp.z, minf(half.x - absf(lp.x), half.y - absf(lp.z))])
		a.clear_stage()
		if not belt_err.is_empty():
			a.add("port_belt", _where(scene_id), "belt port markers disagree with data/machines.json", "; ".join(belt_err), Vector3.INF, "scenes/machines/%s.tscn" % scene_id, 6.0, belt_err.size())
		if not fluid_err.is_empty():
			a.add("port_fluid", _where(scene_id), "pipe port markers disagree with data/machines.json fluid_ports", "; ".join(fluid_err.slice(0, 4)) + (" (+%d more)" % (fluid_err.size() - 4) if fluid_err.size() > 4 else ""), Vector3.INF, "scenes/machines/%s.tscn or data/machines.json" % scene_id, 6.0, fluid_err.size())
		if not stray.is_empty():
			a.add("port_marker", _where(scene_id), "pipe port markers doubled, unused or off the edge", "; ".join(stray), Vector3.INF, "scenes/machines/%s.tscn" % scene_id, 2.0, stray.size())
		if belt_err.is_empty() and fluid_err.is_empty() and stray.is_empty():
			a.note_clean("%s: belt and pipe port markers agree with data at 4 rotations" % id)


static func _vec(side: int) -> Vector3:
	var d: Vector2i = Grid.dir_vec(side)
	return Vector3(float(d.x), 0.0, float(d.y))


# --- 8. neighbours ------------------------------------------------------------------------------

## [def, origin, rotation] laid out east of the lander. Pairs of the same machine touch.
func _layout() -> Array[Array]:
	var L: Array[Array] = [
		# Belt: straight, right corner down, right corner west... (each corner fed from the side)
		[&"belt", Vector2i(56, -22), Grid.E], [&"belt", Vector2i(57, -22), Grid.E], [&"belt", Vector2i(58, -22), Grid.E],
		[&"belt", Vector2i(59, -22), Grid.S], [&"belt", Vector2i(59, -21), Grid.S], [&"belt", Vector2i(59, -20), Grid.E],
		[&"belt", Vector2i(60, -20), Grid.E], [&"belt", Vector2i(61, -20), Grid.N], [&"belt", Vector2i(61, -21), Grid.N],
		# Splitter with one belt in and three out.
		[&"belt", Vector2i(55, -16), Grid.E], [&"splitter", Vector2i(56, -16), Grid.E], [&"belt", Vector2i(56, -17), Grid.N],
		[&"belt", Vector2i(57, -16), Grid.E], [&"belt", Vector2i(56, -15), Grid.S],
		# Crate, inserter, smelter, inserter, crate.
		[&"crate", Vector2i(55, -10), Grid.N], [&"inserter", Vector2i(56, -10), Grid.E], [&"smelter", Vector2i(57, -11), Grid.N],
		[&"inserter", Vector2i(59, -10), Grid.E], [&"crate", Vector2i(60, -10), Grid.N],
		# Belt, inserter, crate.
		[&"belt", Vector2i(55, -6), Grid.E], [&"belt", Vector2i(56, -6), Grid.E], [&"inserter", Vector2i(56, -5), Grid.S], [&"crate", Vector2i(56, -4), Grid.N],
		# Pipes: straight, an L, a T and a cross.
		[&"pipe", Vector2i(55, 1), Grid.E], [&"pipe", Vector2i(56, 1), Grid.E], [&"pipe", Vector2i(57, 1), Grid.E],
		[&"pipe", Vector2i(58, 1), Grid.E], [&"pipe", Vector2i(58, 2), Grid.N], [&"pipe", Vector2i(58, 3), Grid.N],
		[&"pipe", Vector2i(55, 7), Grid.E], [&"pipe", Vector2i(56, 7), Grid.E], [&"pipe", Vector2i(57, 7), Grid.E], [&"pipe", Vector2i(56, 8), Grid.N],
		[&"pipe", Vector2i(55, 12), Grid.E], [&"pipe", Vector2i(56, 12), Grid.E], [&"pipe", Vector2i(57, 12), Grid.E], [&"pipe", Vector2i(56, 11), Grid.N], [&"pipe", Vector2i(56, 13), Grid.N],
		# Pipe into a tank, pipes on a chemical plant's two ports.
		[&"pipe", Vector2i(60, 7), Grid.E], [&"tank", Vector2i(61, 7), Grid.N],
		[&"pipe", Vector2i(62, 2), Grid.E], [&"chemical_plant", Vector2i(63, 1), Grid.N], [&"pipe", Vector2i(66, 2), Grid.E],
		# Same machines side by side.
		[&"smelter", Vector2i(63, -11), Grid.N], [&"smelter", Vector2i(65, -11), Grid.N], [&"power_pole", Vector2i(67, -11), Grid.N],
		[&"assembler", Vector2i(63, -7), Grid.N], [&"assembler", Vector2i(66, -7), Grid.N],
		[&"solar_panel", Vector2i(70, -22), Grid.N], [&"solar_panel", Vector2i(72, -22), Grid.N],
		[&"battery", Vector2i(70, -19), Grid.N], [&"battery", Vector2i(72, -19), Grid.N],
		[&"tank", Vector2i(70, -16), Grid.N], [&"tank", Vector2i(72, -16), Grid.N],
		[&"lab", Vector2i(70, -13), Grid.N], [&"lab", Vector2i(73, -13), Grid.N],
		[&"air_sampler", Vector2i(70, -9), Grid.N], [&"air_sampler", Vector2i(72, -9), Grid.N],
		[&"wind_turbine", Vector2i(77, -22), Grid.N], [&"wind_turbine", Vector2i(79, -22), Grid.N], [&"power_pole", Vector2i(81, -22), Grid.N],
		[&"regolith_oven", Vector2i(77, -19), Grid.N], [&"regolith_oven", Vector2i(80, -19), Grid.N],
		[&"dust_spreader", Vector2i(77, -15), Grid.N], [&"dust_spreader", Vector2i(79, -15), Grid.N],
		[&"ice_vaporiser", Vector2i(77, -12), Grid.N], [&"ice_vaporiser", Vector2i(79, -12), Grid.N],
		[&"pfc_emitter", Vector2i(77, -9), Grid.N], [&"pfc_emitter", Vector2i(79, -9), Grid.N],
		[&"electrolyser", Vector2i(77, -6), Grid.N], [&"electrolyser", Vector2i(79, -6), Grid.N],
		[&"grow_box", Vector2i(77, -3), Grid.N], [&"grow_box", Vector2i(79, -3), Grid.N],
		[&"chemical_plant", Vector2i(70, 1), Grid.N], [&"chemical_plant", Vector2i(73, 1), Grid.N],
		# Water extractors side by side, a pipe on the first one's port.
		[&"water_extractor", Vector2i(77, 1), Grid.N], [&"water_extractor", Vector2i(79, 1), Grid.N], [&"pipe", Vector2i(77, 0), Grid.N],
	]
	return L


func _neighbours() -> void:
	Game.new_game(Runner.FREE)
	await a.frames(3)
	var sim: Sim = Game.sim
	var ids: Array[int] = []
	for row: Array in _layout():
		var id: int = a.place(row[0] as StringName, row[1] as Vector2i, int(row[2]))
		if id != 0:
			ids.append(id)
	# Pipes on the lander's two data ports.
	var lander: Dictionary = sim.entity(sim.lander_id())
	var ldef: GameData.MachineDef = Game.data.machine(lander["def"] as StringName)
	for p: Dictionary in Grid.place_ports(ldef.fluid_ports, ldef.size, lander["origin"] as Vector2i, int(lander["rotation"])):
		var side: int = p["side"]
		var o: Vector2i = p["outside"]
		ids.append(a.place(&"pipe", o, side))
		ids.append(a.place(&"pipe", o + Grid.dir_vec(side), side))
	await a.frames(3)
	var built_s: float = await _await_built()
	a.info("join layout: build lines finished %.1f s after placing" % built_s)
	var soups: Dictionary = {}
	for id: int in sim.entities().map(func(e: Dictionary) -> int: return int(e["id"])):
		soups[id] = a.view_soup(id, ["Arm", "Rotor", "Held", "Lamp"])
	# Every touching pair.
	var by_pair: Dictionary = {}
	var all_ids: Array = soups.keys()
	for i: int in range(all_ids.size()):
		for j: int in range(i + 1, all_ids.size()):
			var ia: int = all_ids[i]
			var ib: int = all_ids[j]
			var ra: Rect2 = _rect(sim.def_of(ia), sim.origin_of(ia), sim.rotation_of(ia))
			var rb: Rect2 = _rect(sim.def_of(ib), sim.origin_of(ib), sim.rotation_of(ib))
			if not ra.grow(0.01).intersects(rb):
				continue
			var sa: Geo.Soup = soups[ia]
			var sb: Geo.Soup = soups[ib]
			var res: Dictionary = _pair(sa, sb)
			var va: Node3D = a.view(ia)
			var vb: Node3D = a.view(ib)
			var na: String = str(va.get(&"piece"))
			var nb: String = str(vb.get(&"piece"))
			var key: String = "%s/%s" % [na, nb] if na <= nb else "%s/%s" % [nb, na]
			var prev: Dictionary = by_pair.get(key, {})
			res["at"] = (Vector3(ra.get_center().x, 0.0, ra.get_center().y) + Vector3(rb.get_center().x, 0.0, rb.get_center().y)) * 0.5
			res["count"] = int(prev.get("count", 0)) + 1
			if prev.is_empty() or _pair_score(res) > _pair_score(prev):
				by_pair[key] = res
			else:
				prev["count"] = res["count"]
	var keys: Array = by_pair.keys()
	keys.sort()
	var clean_pairs: Array[String] = []
	for k: Variant in keys:
		var key: String = str(k)
		var r: Dictionary = by_pair[key]
		var at: Vector3 = r["at"]
		var desc: String = "%d edge crossings, %d inside points up to %.3f m deep, %d coplanar triangle pairs, box gap %.3f m" % [int(r["cross"]), int(r["inside"]), float(r["depth"]), int(r["coplanar"]), float(r["gap"])]
		var first: String = key.get_slice("/", 0)
		if int(r["cross"]) > 0 and float(r["depth"]) > 0.01:
			a.add("join_clip", "%s at (%.1f, %.1f)" % [key, at.x, at.z], "%s side by side pass through each other" % key.replace("/", " and "), desc, at, "scenes/machines/%s.tscn (modified %s)" % [first, str(stamps.get(first, "?"))], 2.0 + float(r["depth"]) * 20.0, int(r["count"]))
		elif int(r["coplanar"]) > 0:
			a.add("join_flicker", "%s at (%.1f, %.1f)" % [key, at.x, at.z], "%s share a face where they meet, which flickers" % key.replace("/", " and "), desc, at, "scenes/machines/%s.tscn (modified %s)" % [first, str(stamps.get(first, "?"))], 1.5 + float(int(r["coplanar"])) * 0.02, int(r["count"]))
		else:
			clean_pairs.append(key)
		a.info("pair %s: %s" % [key, desc])
	if not clean_pairs.is_empty():
		a.note_clean("neighbours with no mesh through the other and no shared face: %s" % ", ".join(clean_pairs))
	var here: String = "join layout (55..81, -22..13) and the lander's ports"
	_pipe_links(here)
	_pipe_caps(here)
	_port_joins(here)
	_fx_rest(here)
	if a.sheets_on:
		await _join_shots()


func _pair(sa: Geo.Soup, sb: Geo.Soup) -> Dictionary:
	var out: Dictionary = {"cross": 0, "inside": 0, "depth": 0.0, "coplanar": 0, "gap": 0.0}
	var ia: AABB = sa.box.intersection(sb.box)
	var gx: float = maxf(sa.box.position.x - sb.box.end.x, sb.box.position.x - sa.box.end.x)
	var gz: float = maxf(sa.box.position.z - sb.box.end.z, sb.box.position.z - sa.box.end.z)
	out["gap"] = maxf(gx, gz)
	if not sa.box.grow(0.002).intersects(sb.box):
		return out
	var region: AABB = ia.grow(0.01)
	out["cross"] = Geo.crossings(sa, sb, region, 4000)
	out["coplanar"] = Geo.coplanar_overlaps(sa, sb, region, 400)
	if int(out["cross"]) > 0:
		var p1: Vector2 = _penetration(sa, sb, region)
		var p2: Vector2 = _penetration(sb, sa, region)
		out["inside"] = int(p1.x + p2.x)
		out["depth"] = maxf(p1.y, p2.y)
	return out


static func _pair_score(r: Dictionary) -> float:
	return float(r["depth"]) * 1000.0 + float(int(r["cross"])) + float(int(r["coplanar"])) * 0.1


## Corners of `a` inside `b` within `region`: [count, deepest], depth the shortest of six axis
## rays out of `b`.
func _penetration(sa: Geo.Soup, sb: Geo.Soup, region: AABB) -> Vector2:
	var seen: Dictionary = {}
	var count: int = 0
	var deepest: float = 0.0
	var checked: int = 0
	var dirs: Array[Vector3] = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	for p: Vector3 in sa.tris:
		if not region.has_point(p):
			continue
		var key: Vector3 = p.snapped(Vector3.ONE * 0.001)
		if seen.has(key):
			continue
		seen[key] = true
		checked += 1
		if checked > 600:
			break
		if not Geo.inside(sb, p):
			continue
		count += 1
		var best: float = INF
		# Rays start a little behind the point so a surface the point sits on counts as depth 0.
		for d: Vector3 in dirs:
			best = minf(best, Geo.ray_hit(sb, p - d * 0.004, d) - 0.004)
		if not is_inf(best):
			deepest = maxf(deepest, best)
	return Vector2(float(count), deepest)


## The sides of pipe `cell` the sim joins: a pipe or tank beside it, or a machine port serving it.
static func _sim_links(sim: Sim, cell: Vector2i) -> int:
	var mask: int = 0
	for side: int in range(4):
		var nb: int = sim.entity_at(cell + Grid.dir_vec(side))
		if nb == 0:
			continue
		var nd: GameData.MachineDef = sim.def_of(nb)
		if nd.kind == &"pipe" or nd.kind == &"tank":
			mask |= 1 << side
			continue
		for p: Dictionary in Grid.place_ports(nd.fluid_ports, nd.size, sim.origin_of(nb), sim.rotation_of(nb)):
			if p["outside"] == cell:
				mask |= 1 << side
	return mask


## The sides of pipe view `v` its drawn piece has an end on: a pipe_port marker on that edge.
func _drawn_ends(v: Node3D, cell: Vector2i) -> int:
	var model: Node3D = v.get(&"model") as Node3D
	var mask: int = 0
	for side: int in range(4):
		var edge: Vector3 = Vector3(cell.x + 0.5, 0.0, cell.y + 0.5) + _vec(side) * 0.5
		for m: Node in model.get_children():
			if String(m.name).begins_with("pipe_port"):
				var mp: Vector3 = (m as Node3D).global_position
				if Vector2(mp.x - edge.x, mp.z - edge.z).length() < MARKER_TOL:
					mask |= 1 << side
	return mask


## Every pipe the sim links to a neighbour should show a pipe end on the shared edge.
func _pipe_links(label: String) -> void:
	var sim: Sim = Game.sim
	var missing: Array[String] = []
	var links: int = 0
	var at: Vector3 = Vector3.INF
	for e: Dictionary in sim.entities():
		var def: GameData.MachineDef = Game.data.machine(e["def"] as StringName)
		if def.kind != &"pipe":
			continue
		var cell: Vector2i = e["origin"]
		var linked: int = _sim_links(sim, cell)
		var drawn: int = _drawn_ends(a.view(int(e["id"])), cell)
		for side: int in range(4):
			if not (linked & (1 << side)):
				continue
			links += 1
			if not (drawn & (1 << side)):
				var nd: GameData.MachineDef = sim.def_of(sim.entity_at(cell + Grid.dir_vec(side)))
				missing.append("%s %s to %s" % [a.fmt_cell(cell), Geo.side_name(side), nd.id])
				if not at.is_finite():
					at = Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)
	if not missing.is_empty():
		a.add("pipe_join", "pipes in the %s" % label, "a pipe the sim joins to a neighbour shows no pipe end on the shared edge",
			"%d of %d sim links: %s" % [missing.size(), links, "; ".join(missing.slice(0, 6))], at, "scripts/views/placement.gd pipe_shape (modified %s) or views.gd _repick (modified %s)" % [_stamp("res://scripts/views/placement.gd"), _stamp("res://scripts/views/views.gd")], 7.0, missing.size())
	else:
		a.note_clean("%s: every sim pipe link shows a pipe end on the shared edge (%d links)" % [label, links])


func _stamp(path: String) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(path) + bias, true).get_slice(" ", 1)


## Waits until no view is still raising its build line, at most `limit` seconds, so pictures show
## finished machines.
func _await_built(limit: float = 6.0) -> float:
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) < limit * 1000.0:
		var busy: bool = false
		for c: Node in a.views.get_children():
			if c.has_method(&"is_building") and bool(c.call(&"is_building")):
				busy = true
				break
		if not busy:
			break
		await a.frames(1)
	return float(Time.get_ticks_msec() - t0) / 1000.0


## The visible meshes under `n` in world space, with their triangles cached per mesh.
func _node_soup(n: Node, skip: Array[String] = []) -> Geo.Soup:
	var s: Geo.Soup = Geo.Soup.new()
	var all: PackedVector3Array = PackedVector3Array()
	var list: Array[Node] = [n]
	list.append_array(n.find_children("*", "MeshInstance3D", true, false))
	for c: Node in list:
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree() or Geo._skipped(mi, n, skip):
			continue
		var tris: PackedVector3Array = _tris(mi.mesh)
		var xf: Transform3D = mi.global_transform
		for p: Vector3 in tris:
			all.append(xf * p)
	s.add(all, Transform3D.IDENTITY)
	return s


func _tris(mesh: Mesh) -> PackedVector3Array:
	if not _tri_cache.has(mesh):
		_tri_cache[mesh] = Geo.mesh_tris(mesh)
	var t: PackedVector3Array = _tri_cache[mesh]
	return t


## Each free pipe end (a drawn end the sim joins to nothing) should carry a pipe_cap over the end,
## and no cap should sit on a joined end or reach into the next cell.
func _pipe_caps(label: String) -> void:
	var sim: Sim = Game.sim
	var free_n: int = 0
	var capped: int = 0
	var bare: Array[String] = []
	var wrong: Array[String] = []
	var short: Array[String] = []
	var poke: Array[String] = []
	var poke_max: float = 0.0
	var cover_min: float = INF
	var flicker: Array[String] = []
	var ring_note: String = ""
	var at: Vector3 = Vector3.INF
	for e: Dictionary in sim.entities():
		if sim.def_of(int(e["id"])).kind != &"pipe":
			continue
		var cell: Vector2i = e["origin"]
		var v: Node3D = a.view(int(e["id"]))
		var linked: int = _sim_links(sim, cell)
		var drawn: int = _drawn_ends(v, cell)
		var caps: Node3D = v.get_node_or_null(^"Caps") as Node3D
		var cap_nodes: Array[Node3D] = []
		# Mutation check: --hide_caps=1 must give a bare-end finding.
		if caps != null and str(a.opts.get("hide_caps", "0")) != "1":
			for c: Node in caps.get_children():
				if c is Node3D and (c as Node3D).is_visible_in_tree():
					cap_nodes.append(c as Node3D)
		var used: Dictionary = {}
		var pipe: Geo.Soup = a.view_soup(int(e["id"]))
		for side: int in range(4):
			var edge: Vector3 = Vector3(cell.x + 0.5, 0.0, cell.y + 0.5) + _vec(side) * 0.5
			var cap: Node3D = null
			for c: Node3D in cap_nodes:
				if Vector2(c.global_position.x - edge.x, c.global_position.z - edge.z).length() < MARKER_TOL:
					cap = c
			var is_free: bool = (drawn & (1 << side)) != 0 and (linked & (1 << side)) == 0
			if cap != null:
				used[cap] = true
			if not is_free:
				if cap != null:
					wrong.append("%s %s" % [a.fmt_cell(cell), Geo.side_name(side)])
				continue
			free_n += 1
			if cap == null:
				bare.append("%s %s" % [a.fmt_cell(cell), Geo.side_name(side)])
				if not at.is_finite():
					at = edge
				continue
			capped += 1
			var cs: Geo.Soup = _node_soup(cap)
			var d: Vector3 = _vec(side)
			var axis_y: float = _marker_y(v.get(&"model") as Node3D, edge)
			var centre: Vector3 = Vector3(edge.x, axis_y if not is_inf(axis_y) else cs.box.get_center().y, edge.z)
			# The pipe's end face: its outer rim, and the inner ring (the bore) when the face has one.
			var ring: Vector2 = _ring_radii(pipe, centre, d)
			var cap_r: float = _axis_radius(cs, centre, d)
			cover_min = minf(cover_min, cap_r / maxf(ring.y, 0.001))
			ring_note = "pipe end rim %.3f m, bore %.3f m, cap %.3f m radius" % [ring.x, ring.y, cap_r]
			if cap_r < ring.y - 0.005:
				short.append("%s %s cap radius %.3f m on a %.3f m bore" % [a.fmt_cell(cell), Geo.side_name(side), cap_r, ring.y])
			var region: AABB = cs.box.grow(0.01)
			if Geo.coplanar_overlaps(cs, pipe, region, 50) > 0:
				flicker.append("%s %s" % [a.fmt_cell(cell), Geo.side_name(side)])
			var past: float = _past_edge(cs.box, edge, d)
			poke_max = maxf(poke_max, past)
			if past > OVERHANG_TOL:
				var nb: int = sim.entity_at(cell + Grid.dir_vec(side))
				var into: String = ""
				if nb != 0:
					var r: Dictionary = _pair(cs, a.view_soup(nb, ["Arm", "Rotor", "Held", "Lamp"]))
					if int(r["cross"]) > 0:
						into = ", through the %s beside it by %.3f m" % [sim.def_of(nb).id, float(r["depth"])]
				poke.append("%s %s %.3f m past the edge%s" % [a.fmt_cell(cell), Geo.side_name(side), past, into])
		for c: Node3D in cap_nodes:
			if not used.has(c):
				wrong.append("%s cap at (%.2f, %.2f) on no end" % [a.fmt_cell(cell), c.global_position.x, c.global_position.z])
	var run_at: String = Time.get_datetime_string_from_system(false, true).get_slice(" ", 1)
	a.info("pipe caps in the %s: %d free ends, %d capped; caps reach up to %.3f m past the cell edge; smallest cap radius over bore radius %.2f (%s); %d caps share a face with their pipe" % [label, free_n, capped, poke_max, cover_min if not is_inf(cover_min) else 0.0, ring_note, flicker.size()])
	if not bare.is_empty():
		a.add("pipe_cap", "pipes in the %s" % label, "a pipe end the sim joins to nothing shows the open pipe with no cap", "%d of %d free ends bare, run at %s: %s" % [bare.size(), free_n, run_at, ", ".join(bare.slice(0, 8))], at, "scripts/views/views.gd _cap_pipe (modified %s) or placement.gd pipe_caps (modified %s)" % [_stamp("res://scripts/views/views.gd"), _stamp("res://scripts/views/placement.gd")], 4.0, bare.size())
	if not wrong.is_empty():
		a.add("pipe_cap", "pipes in the %s" % label, "a cap sits on a pipe end that is joined, or on no end", ", ".join(wrong.slice(0, 8)), Vector3.INF, "scripts/views/placement.gd pipe_caps", 4.0, wrong.size())
	if not short.is_empty():
		a.add("pipe_cap", "pipes in the %s" % label, "a cap is narrower than the bore of the pipe end it closes, so the bore shows round it", "; ".join(short.slice(0, 4)), Vector3.INF, "scenes/machines/pipe_cap.tscn (modified %s)" % str(stamps.get("pipe_cap", "?")), 2.0, short.size())
	if not flicker.is_empty():
		a.add("join_flicker", "pipe caps in the %s" % label, "a cap shares a face with the pipe end it sits on, which flickers", ", ".join(flicker.slice(0, 6)), Vector3.INF, "scenes/machines/pipe_cap.tscn (modified %s)" % str(stamps.get("pipe_cap", "?")), 1.5, flicker.size())
	if not poke.is_empty():
		a.add("pipe_cap", "pipes in the %s" % label, "a cap reaches past the pipe's cell edge into the next cell", "; ".join(poke.slice(0, 6)), Vector3.INF, "scenes/machines/pipe_cap.tscn (modified %s)" % str(stamps.get("pipe_cap", "?")), 1.5 + poke_max * 20.0, poke.size())
	if bare.is_empty() and wrong.is_empty() and short.is_empty() and poke.is_empty() and flicker.is_empty():
		a.note_clean("%s: every free pipe end (%d) carries a cap that covers its bore, shares no face with it and stays within %.2f m of the cell edge (up to %.3f m past)" % [label, free_n, OVERHANG_TOL, poke_max])


## Spans of the pipe's end at `edge` facing `d`: the vertices within 1 cm of the edge plane, as
## (width across, height).
static func _end_ring(pipe: Geo.Soup, edge: Vector3, d: Vector3) -> Vector2:
	var across: Vector3 = Vector3(d.z, 0.0, -d.x)
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for p: Vector3 in pipe.tris:
		if absf((p - edge).dot(d)) > 0.01:
			continue
		var q: Vector2 = Vector2((p - edge).dot(across), p.y)
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	if is_inf(lo.x):
		return Vector2.ZERO
	return hi - lo


## The end face of `soup` in the plane through `centre` facing `d`: (outer radius, bore radius)
## from the axis, the bore being the largest inner ring; the outer radius when there is none.
static func _ring_radii(soup: Geo.Soup, centre: Vector3, d: Vector3) -> Vector2:
	var rs: Array[float] = []
	for p: Vector3 in soup.tris:
		var off: float = (p - centre).dot(d)
		if absf(off) > 0.005:
			continue
		rs.append((p - centre - d * off).length())
	if rs.is_empty():
		return Vector2.ZERO
	var outer: float = 0.0
	for r: float in rs:
		outer = maxf(outer, r)
	var bore: float = 0.0
	for r: float in rs:
		if r < outer - 0.01:
			bore = maxf(bore, r)
	return Vector2(outer, bore if bore > 0.0 else outer)


## The furthest point of `soup` from the axis through `centre` along `d`.
static func _axis_radius(soup: Geo.Soup, centre: Vector3, d: Vector3) -> float:
	var r: float = 0.0
	for p: Vector3 in soup.tris:
		var rel: Vector3 = p - centre
		r = maxf(r, (rel - d * rel.dot(d)).length())
	return r


## How far `box` reaches past the edge point `edge` along `d`.
static func _past_edge(box: AABB, edge: Vector3, d: Vector3) -> float:
	var far: Vector3 = Vector3(box.end.x if d.x > 0.0 else box.position.x, 0.0, box.end.z if d.z > 0.0 else box.position.z)
	return (far - edge).dot(d)


## Where a pipe meets a machine or tank port: the machine's port marker at the pipe's height, the
## machine's fitting reaching the edge with no gap, and no mesh of one through the other.
func _port_joins(label: String) -> void:
	var sim: Sim = Game.sim
	var joins: Array[String] = []
	var gaps: Array[String] = []
	var steps: Array[String] = []
	var clips: Array[String] = []
	var gap_max: float = 0.0
	var step_max: float = 0.0
	var clip_max: float = 0.0
	var gap_at: Vector3 = Vector3.INF
	var n: int = 0
	for e: Dictionary in sim.entities():
		var pid: int = e["id"]
		if sim.def_of(pid).kind != &"pipe":
			continue
		var cell: Vector2i = e["origin"]
		var linked: int = _sim_links(sim, cell)
		var pv: Node3D = a.view(pid)
		var pipe: Geo.Soup = a.view_soup(pid)
		for side: int in range(4):
			if not (linked & (1 << side)):
				continue
			var nb: int = sim.entity_at(cell + Grid.dir_vec(side))
			var nd: GameData.MachineDef = sim.def_of(nb)
			if nd.kind == &"pipe":
				continue
			n += 1
			var d: Vector3 = _vec(side)
			var edge: Vector3 = Vector3(cell.x + 0.5, 0.0, cell.y + 0.5) + d * 0.5
			var where: String = "%s %s to the %s" % [a.fmt_cell(cell), Geo.side_name(side), nd.id]
			var pipe_y: float = _marker_y(pv.get(&"model") as Node3D, edge)
			var mach_y: float = _marker_y(a.view(nb).get(&"model") as Node3D, edge)
			var ms: Geo.Soup = a.view_soup(nb, ["Arm", "Rotor", "Held", "Lamp", "Fx"])
			var ring: Vector2 = _end_ring(pipe, edge, d)
			var r: float = ring.x * 0.5
			var gap: float = INF
			if not is_inf(pipe_y) and r > 0.0:
				var across: Vector3 = Vector3(d.z, 0.0, -d.x)
				var cand: PackedInt32Array = ms.within(AABB(Vector3(edge.x - 0.6, pipe_y - 0.6, edge.z - 0.6), Vector3(1.2, 1.2, 1.2)))
				for off: Vector3 in [across * r * 0.7, -across * r * 0.7, Vector3.UP * r * 0.7, Vector3.DOWN * r * 0.7]:
					var from: Vector3 = Vector3(edge.x, pipe_y, edge.z) + off - d * 0.05
					gap = minf(gap, Geo.ray_hit(ms, from, d, cand) - 0.05)
			var step: float = absf(mach_y - pipe_y) if not is_inf(mach_y) and not is_inf(pipe_y) else INF
			var pr: Dictionary = _pair(pipe, ms)
			var depth: float = float(pr["depth"]) if int(pr["cross"]) > 0 else 0.0
			joins.append("%s: gap %.3f m, marker step %.3f m, through %.3f m" % [where, gap, step, depth])
			if is_inf(step):
				steps.append("%s: no %s marker on the edge" % [where, "pipe" if is_inf(pipe_y) else "machine"])
			elif step > 0.01:
				steps.append("%s %.3f m" % [where, step])
				step_max = maxf(step_max, step)
			if not is_inf(gap) and gap > 0.01:
				gaps.append("%s %.3f m" % [where, gap])
				if gap > gap_max:
					gap_max = gap
					gap_at = edge
			if is_inf(gap):
				gaps.append("%s: no fitting within 1 m" % where)
			if depth > 0.01:
				clips.append("%s %.3f m" % [where, depth])
				clip_max = maxf(clip_max, depth)
	for j: String in joins:
		a.info("port join (%s) %s" % [label, j])
	if not gaps.is_empty():
		a.add("join_gap", "pipe ports in the %s" % label, "a pipe stops short of the machine fitting it joins, so air shows between them", "; ".join(gaps.slice(0, 6)), gap_at, "the machine scene's fitting (Ports node) or scripts/views/placement.gd", 2.0 + gap_max * 20.0, gaps.size())
	if not steps.is_empty():
		a.add("join_step", "pipe ports in the %s" % label, "a pipe and the machine port it joins sit at different heights", "; ".join(steps.slice(0, 6)), Vector3.INF, "the machine scene's pipe_port markers or the pipe pieces", 2.0 + minf(step_max, 1.0) * 20.0, steps.size())
	if not clips.is_empty():
		a.add("join_clip", "pipe ports in the %s" % label, "a pipe passes into the machine it joins", "; ".join(clips.slice(0, 6)), Vector3.INF, "the machine scene's fitting or the pipe pieces", 2.0 + clip_max * 20.0, clips.size())
	if gaps.is_empty() and steps.is_empty() and clips.is_empty():
		a.note_clean("%s: %d pipe joins to machines and tanks meet their fitting with no gap over 1 cm, no height step and nothing through" % [label, n])


## Height of the pipe_port marker of `model` on the edge point `edge`, INF when it has none there.
static func _marker_y(model: Node3D, edge: Vector3) -> float:
	for m: Node in model.find_children("pipe_port*", "Node3D", true, false):
		var mp: Vector3 = (m as Node3D).global_position
		if Vector2(mp.x - edge.x, mp.z - edge.z).length() < MARKER_TOL:
			return mp.y
	return INF


## Effect nodes at rest: none under the ground or outside its own machine's footprint, where it
## would sit inside a neighbour.
func _fx_rest(label: String) -> void:
	var sim: Sim = Game.sim
	var below: Array[String] = []
	var into: Array[String] = []
	var out: Array[String] = []
	var nodes: int = 0
	var machines: int = 0
	var worst_out: float = 0.0
	var worst_below: float = 0.0
	for e: Dictionary in sim.entities():
		var id: int = e["id"]
		var v: Node3D = a.view(id)
		if v == null:
			continue
		var model: Node3D = v.get(&"model") as Node3D
		var fx: Node3D = model.get_node_or_null(^"Fx") as Node3D
		if fx == null:
			continue
		machines += 1
		var def: GameData.MachineDef = sim.def_of(id)
		var rect: Rect2 = _rect(def, sim.origin_of(id), sim.rotation_of(id))
		var ground: float = sim.height_at(sim.origin_of(id))
		for c: Node in fx.find_children("*", "Node3D", true, false):
			var role: String = str(c.get_meta(&"fx_role", ""))
			if role == "":
				continue
			nodes += 1
			var pts: Array[Vector3] = [(c as Node3D).global_position]
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				var gb: AABB = (c as MeshInstance3D).global_transform * (c as MeshInstance3D).mesh.get_aabb()
				for k: int in range(8):
					pts.append(gb.get_endpoint(k))
			var what: String = "%s %s %s" % [def.id, a.fmt_cell(sim.origin_of(id)), c.name]
			var low: float = INF
			var far: float = 0.0
			var other: int = 0
			for p: Vector3 in pts:
				low = minf(low, p.y - ground)
				var dx: float = maxf(rect.position.x - p.x, p.x - rect.end.x)
				var dz: float = maxf(rect.position.y - p.z, p.z - rect.end.y)
				var o: float = maxf(dx, dz)
				if o > FX_TOL:
					far = maxf(far, o)
					var oc: int = sim.entity_at(Placement.cell_of(p))
					if oc != 0 and oc != id:
						other = oc
			if low < -FX_TOL:
				below.append("%s (%s) %.2f m under" % [what, role, -low])
				worst_below = maxf(worst_below, -low)
			if other != 0:
				into.append("%s (%s) %.2f m into the %s" % [what, role, far, sim.def_of(other).id])
			elif far > 0.0:
				out.append("%s (%s) %.2f m outside" % [what, role, far])
			worst_out = maxf(worst_out, far)
	a.info("effects at rest in the %s: %d nodes on %d machines; %d under the ground, %d inside a neighbour, %d outside their own footprint (up to %.2f m)" % [label, nodes, machines, below.size(), into.size(), out.size(), worst_out])
	if not into.is_empty():
		a.add("fx_place", "effects in the %s" % label, "an effect node sits inside a neighbouring machine's footprint", "; ".join(into.slice(0, 6)), Vector3.INF, "the machine scene's Fx node or scenes/fx/machines/", 3.0 + worst_out * 5.0, into.size())
	if not out.is_empty():
		a.add("fx_place", "effects in the %s" % label, "an effect node sits outside its machine's footprint, where a neighbour can stand", "; ".join(out.slice(0, 6)), Vector3.INF, "the machine scene's Fx node or scenes/fx/machines/", 1.5 + worst_out * 5.0, out.size())
	if not below.is_empty():
		a.add("fx_place", "effects in the %s" % label, "an effect node sits under the ground", "; ".join(below.slice(0, 6)), Vector3.INF, "the machine scene's Fx node or scenes/fx/machines/", 2.0 + worst_below * 10.0, below.size())
	if into.is_empty() and out.is_empty() and below.is_empty():
		a.note_clean("%s: %d effect nodes on %d machines sit inside their own footprint and above the ground at rest" % [label, nodes, machines])


## Drawn effects on blueprint views: particles emitting, lights or lit meshes showing.
func _fx_blueprints(label: String) -> void:
	var sim: Sim = Game.sim
	var shown: Array[String] = []
	var blueprints: int = 0
	for e: Dictionary in sim.entities():
		var id: int = e["id"]
		if sim.is_built(id):
			continue
		var v: Node3D = a.view(id)
		if v == null:
			continue
		blueprints += 1
		var fx: Node3D = (v.get(&"model") as Node3D).get_node_or_null(^"Fx") as Node3D
		if fx == null:
			continue
		for c: Node in fx.find_children("*", "Node3D", true, false):
			if not (c as Node3D).is_visible_in_tree():
				continue
			var on: bool = false
			if c is GPUParticles3D:
				on = (c as GPUParticles3D).emitting
			elif c is Light3D:
				on = (c as Light3D).light_energy > 0.0
			elif c is MeshInstance3D:
				on = str(c.get_meta(&"fx_role", "")) != ""
			if on:
				shown.append("%s %s %s" % [sim.def_of(id).id, a.fmt_cell(sim.origin_of(id)), c.name])
	a.info("blueprint effects in the %s: %d blueprints, %d effect parts showing" % [label, blueprints, shown.size()])
	if not shown.is_empty():
		a.add("fx_place", "blueprints in the %s" % label, "a blueprint shows a machine effect", ", ".join(shown.slice(0, 8)), Vector3.INF, "scripts/views/entity_view.gd (modified %s)" % _stamp("res://scripts/views/entity_view.gd"), 3.0, shown.size())
	else:
		a.note_clean("%s: %d blueprints show no effect" % [label, blueprints])


func _join_shots() -> void:
	# [label, look-at point, eye]. Eyes sit on the side with nothing in between.
	var spots: Array[Array] = [
		["belt run: straight, corners", Vector3(58.5, 0.0, -21.0), Vector3(61.0, 3.2, -16.5)],
		["splitter, one in and three out", Vector3(56.5, 0.0, -15.5), Vector3(58.5, 2.4, -13.0)],
		["crate, inserter, smelter, inserter, crate", Vector3(58.0, 0.5, -9.5), Vector3(58.0, 2.6, -5.8)],
		["belt, inserter, crate", Vector3(56.0, 0.3, -5.0), Vector3(58.3, 1.8, -3.0)],
		["pipe L corner from above", Vector3(58.5, 0.0, 1.8), Vector3.INF],
		["pipe T from above", Vector3(56.5, 0.0, 7.5), Vector3.INF],
		["pipe cross from above", Vector3(56.5, 0.0, 12.5), Vector3.INF],
		["cap on the L's free west end, eye level", Vector3(55.0, 0.2, 1.5), Vector3(53.9, 0.8, 2.5)],
		["cap on the T's free south end", Vector3(56.5, 0.2, 9.0), Vector3(57.4, 0.9, 10.1)],
		["pipe into a tank", Vector3(61.5, 0.5, 8.0), Vector3(61.0, 2.6, 11.5)],
		["pipes on the chemical plant ports", Vector3(64.5, 0.8, 2.5), Vector3(64.5, 3.5, 8.0)],
		["smelters side by side, power pole", Vector3(65.5, 0.8, -10.0), Vector3(65.5, 3.5, -15.5)],
		["assemblers side by side", Vector3(66.0, 1.0, -5.5), Vector3(66.0, 4.5, 0.5)],
		["solar panels and batteries", Vector3(72.0, 0.4, -20.0), Vector3(75.5, 3.5, -24.5)],
		["tanks, labs, samplers", Vector3(72.5, 0.8, -11.5), Vector3(68.0, 4.0, -10.0)],
		["regolith ovens", Vector3(80.0, 1.0, -18.0), Vector3(84.5, 4.0, -14.5)],
		["spreaders, vaporisers, emitters", Vector3(79.0, 1.0, -11.0), Vector3(84.5, 4.5, -11.0)],
		["electrolysers, grow boxes", Vector3(79.0, 0.6, -4.0), Vector3(84.0, 3.5, -1.0)],
		["chemical plants side by side", Vector3(73.0, 1.0, 2.5), Vector3(73.0, 4.5, 8.5)],
		["water extractors side by side, pipe on the port", Vector3(79.0, 0.5, 1.5), Vector3(81.5, 2.6, -2.5)],
		["lander ports from above:\noxygen south, water east", Vector3(1.5, 0.0, 2.5), Vector3.INF],
	]
	for s: Array in spots:
		var c: Vector3 = s[1]
		var eye: Vector3 = s[2]
		if is_inf(eye.x):
			a.top(c, 4.0 if not String(s[0]).begins_with("lander ports") else 8.0)
		else:
			a.aim(eye, c, 50.0)
		join_tiles.append(await a.capture(str(s[0]), 600, 400))


# --- 9. moving parts ----------------------------------------------------------------------------

func _moving() -> void:
	await _swing()
	await _rotor()
	await _belt_items()


## The inserter as the view draws it: EntityView.pose_swing through the whole swing with each item
## the pair can pass, and the empty hand at rest. Each link, the hand with its fingers and the held
## item are measured against the neighbours' meshes and the inserter's own base.
func _swing() -> void:
	var sim: Sim = Game.sim
	a.views.set_process(false)
	var smelter: GameData.MachineDef = Game.data.machine(&"smelter")
	var ins: Array[StringName] = []
	var outs: Array[StringName] = []
	for r: GameData.RecipeDef in Game.data.recipes_in(smelter.crafts):
		for k: Variant in r.inputs.keys():
			_add_solid(ins, StringName(str(k)))
		for k: Variant in r.outputs.keys():
			_add_solid(outs, StringName(str(k)))
	# A belt can carry anything into a crate: the ore, and the widest and the tallest item.
	var any: Array[StringName] = []
	_add_solid(any, &"iron_ore")
	_add_solid(any, _extreme_item(true))
	_add_solid(any, _extreme_item(false))
	var cases: Array[Array] = [[Vector2i(56, -10), "crate to smelter", ins], [Vector2i(59, -10), "smelter to crate", outs], [Vector2i(56, -5), "belt to crate", any]]
	for cs: Array in cases:
		var cell: Vector2i = cs[0]
		var label: String = cs[1]
		var items: Array[StringName] = []
		items.assign(cs[2] as Array)
		var id: int = sim.entity_at(cell)
		var v: Node3D = a.view(id) if id != 0 else null
		var parts: Dictionary = _arm_parts(v) if v != null else {}
		if parts.is_empty():
			a.info("inserter swing %s: no jointed inserter at %s" % [label, a.fmt_cell(cell)])
			continue
		# Mutation check: --crate_shift=<m> moves the crates toward the inserter, which the swing must
		# then be found to pass into.
		var shift: float = float(str(a.opts.get("crate_shift", "0")))
		var moved: Array[Array] = []
		if shift != 0.0:
			for side: int in range(4):
				var nb: int = sim.entity_at(cell + Grid.dir_vec(side))
				if nb != 0 and sim.def_of(nb).id == &"crate":
					var cv: Node3D = a.view(nb)
					moved.append([cv, cv.global_position])
					cv.global_position -= _vec(side) * shift
		var nbs: Dictionary = _near_soups(id)
		var own: Geo.Soup = a.view_soup(id, ["Arm", "Fx"])
		own.bucket(0.1)
		var hits: Dictionary = {}
		var worst: Dictionary = {"depth": 0.0, "q": 0.0, "item": &"", "key": ""}
		var poses: int = 0
		var ends: Array[String] = []
		for item: StringName in items:
			for k: int in range(SWING_SAMPLES + 1):
				var q: float = float(k) / float(SWING_SAMPLES)
				v.call(&"pose_swing", q, item)
				poses += 1
				_measure_pose(v, parts, nbs, own, q, item, hits, worst)
			ends.append(_end_gaps(v, id, item, nbs))
		v.call(&"pose_swing", 0.0, &"")
		poses += 1
		_measure_pose(v, parts, nbs, own, -1.0, &"", hits, worst, "at rest")
		var hit_txt: Array[String] = []
		for key: Variant in hits.keys():
			var h: Dictionary = hits[key]
			hit_txt.append("%s on %d poses, deepest %.3f m (%s)" % [str(key), int(h["n"]), float(h["depth"]), str(h["at"])])
		a.info("inserter swing %s, %d poses with %s: %s; ends: %s" % [label, poses, ", ".join(items), "clear" if hits.is_empty() else "; ".join(hit_txt), "; ".join(ends)])
		var at: Vector3 = Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)
		var f: Runner.Finding = null
		if not hits.is_empty():
			f = a.add("moving_clip", "inserter %s, %s" % [a.fmt_cell(cell), label], "the inserter's arm, hand or held item passes into a neighbour or its own base in the swing the view draws", "; ".join(hit_txt), at, "scripts/views/entity_view.gd (modified %s) _tip_path or _face_reach, or %s" % [_stamp("res://scripts/views/entity_view.gd"), _where(&"inserter")], 3.0 + float(worst["depth"]) * 10.0, hits.size())
		else:
			a.note_clean("inserter %s: turret, upper arm, forearm, gripper and held item (%s) stay within %.2f m of touching the neighbours and its own base through %d poses; %s" % [label, ", ".join(items), MOVE_TOL, poses, "; ".join(ends)])
		if a.sheets_on:
			var first: StringName = items[0] if not items.is_empty() else &""
			var shots: Array[Array] = [[0.0, first, "pick"], [0.5, first, "mid swing"], [1.0, first, "drop"]]
			if not hits.is_empty():
				shots.append([float(worst["q"]), worst["item"] as StringName, "worst: %s %.3f m" % [str(worst["key"]), float(worst["depth"])]])
			for sh: Array in shots:
				var qq: float = sh[0]
				var it: StringName = sh[1]
				if qq < 0.0:
					v.call(&"pose_swing", 0.0, &"")
				else:
					v.call(&"pose_swing", qq, it)
				_swing_camera(sim, id)
				var tag: String = "#%d " % f.number if f != null else ""
				swing_tiles.append(await a.capture("%sinserter %s, %s\n%s q %.2f, turret %.0f deg" % [tag, label, str(sh[2]), it, qq, rad_to_deg(_turret_yaw(parts))], 600, 400))
		for mv: Array in moved:
			(mv[0] as Node3D).global_position = mv[1] as Vector3
	a.views.set_process(true)


## Measures one pose: each part against each target (neighbours by entity id, the inserter's own
## base as 0, items on the belt as -1). The turret is not measured against its own base, which it
## turns on.
func _measure_pose(v: Node3D, parts: Dictionary, nbs: Dictionary, own: Geo.Soup, q: float, item: StringName, hits: Dictionary, worst: Dictionary, when: String = "") -> void:
	var soups: Dictionary = {}
	for key: Variant in parts.keys():
		soups[key] = _list_soup(parts[key] as Array)
	var held: MeshInstance3D = v.call(&"held_node") as MeshInstance3D
	if held != null and held.is_visible_in_tree():
		soups["held item"] = _list_soup([held])
	var yaw: float = _turret_yaw(parts)
	var targets: Dictionary = nbs.duplicate()
	if own != null:
		targets[0] = own
	for key: Variant in soups.keys():
		var ps: Geo.Soup = soups[key]
		for nb: Variant in targets.keys():
			if int(nb) == 0 and str(key) == "turret":
				continue
			var d: float = _clip_depth(ps, targets[nb] as Geo.Soup)
			if d <= MOVE_TOL:
				continue
			var into: String = "its own base"
			if int(nb) < 0:
				into = "an item on the belt"
			elif int(nb) > 0:
				into = "the " + str(a.view(int(nb)).get(&"piece"))
			var k2: String = "%s into %s" % [str(key), into]
			var h: Dictionary = hits.get(k2, {"n": 0, "depth": 0.0, "at": ""})
			h["n"] = int(h["n"]) + 1
			if d > float(h["depth"]):
				h["depth"] = d
				var at_txt: String = when if when != "" else "q %.2f" % q
				h["at"] = "%s, %s, turret %.0f deg" % [String(item) if item != &"" else "empty hand", at_txt, rad_to_deg(yaw)]
			hits[k2] = h
			if d > float(worst["depth"]):
				worst["depth"] = d
				worst["q"] = q
				worst["item"] = item
				worst["key"] = k2


## The jointed arm's parts as lists of meshes: turret, upper arm, forearm, and the hand with its
## fingers. Empty when the inserter has no such arm.
static func _arm_parts(v: Node3D) -> Dictionary:
	var model: Node3D = v.get(&"model") as Node3D
	if model == null:
		return {}
	var arm: MeshInstance3D = model.get_node_or_null(^"Arm") as MeshInstance3D
	var upper: MeshInstance3D = model.get_node_or_null(^"Arm/Upper") as MeshInstance3D
	var fore: MeshInstance3D = model.get_node_or_null(^"Arm/Upper/Fore") as MeshInstance3D
	var hand: MeshInstance3D = model.get_node_or_null(^"Arm/Upper/Fore/Hand") as MeshInstance3D
	if arm == null or upper == null or fore == null or hand == null:
		return {}
	var grip: Array = [hand]
	for c: Node in hand.get_children():
		if c is MeshInstance3D:
			grip.append(c)
	return {"turret": [arm], "upper arm": [upper], "forearm": [fore], "gripper": grip}


static func _turret_yaw(parts: Dictionary) -> float:
	var list: Array = parts["turret"]
	return (list[0] as Node3D).rotation.y


## The given meshes alone (not their children) in world space.
func _list_soup(list: Array) -> Geo.Soup:
	var s: Geo.Soup = Geo.Soup.new()
	var all: PackedVector3Array = PackedVector3Array()
	for n: Variant in list:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = mi.global_transform
		for p: Vector3 in _tris(mi.mesh):
			all.append(xf * p)
	s.add(all, Transform3D.IDENTITY)
	return s


## Bucketed soups of the machines in the eight cells round entity `id`, keyed by entity id.
func _near_soups(id: int) -> Dictionary:
	var sim: Sim = Game.sim
	var o: Vector2i = sim.origin_of(id)
	var out: Dictionary = {}
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var nb: int = sim.entity_at(o + Vector2i(dx, dz))
			if nb == 0 or nb == id or out.has(nb):
				continue
			var s: Geo.Soup = a.view_soup(nb, ["Arm", "Rotor", "Held", "Lamp"])
			s.bucket(0.1)
			out[nb] = s
	return out


## How far moving part `sa` reaches into `sb` (bucketed): 0 unless an edge of one crosses the
## other. Points spread over `sa`'s triangles near the crossing are tested for being inside `sb`;
## the depth of one is the shortest of six axis rays out of `sb`.
func _clip_depth(sa: Geo.Soup, sb: Geo.Soup) -> float:
	if sa.count() == 0 or sb.count() == 0 or not sa.box.intersects(sb.box):
		return 0.0
	var region: AABB = sa.box.intersection(sb.box).grow(0.01)
	if Geo.crossings(sa, sb, region, 1) == 0:
		return 0.0
	var cand: PackedInt32Array = sb.within(region.grow(0.4))
	var dirs: Array[Vector3] = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	var deepest: float = 0.0
	var tested: int = 0
	for t: int in sa.within(region):
		var p0: Vector3 = sa.tris[t * 3]
		var e1: Vector3 = sa.tris[t * 3 + 1] - p0
		var e2: Vector3 = sa.tris[t * 3 + 2] - p0
		for i: int in range(4):
			for j: int in range(4 - i):
				var p: Vector3 = p0 + e1 * (float(i) / 3.0) + e2 * (float(j) / 3.0)
				if not region.has_point(p) or sb.column(p.x, p.z, p.y).y < 0.5:
					continue
				tested += 1
				var best: float = INF
				for d: Vector3 in dirs:
					best = minf(best, Geo.ray_hit(sb, p - d * 0.002, d, cand) - 0.002)
				if not is_inf(best):
					deepest = maxf(deepest, best)
				if tested >= 120:
					return deepest
	return deepest


## The two ends of the swing with `item`: at a belt how far the held item's base sits over the
## belt's surface, at a machine how far its front and the arm tip stop short of the face ahead.
func _end_gaps(v: Node3D, id: int, item: StringName, nbs: Dictionary) -> String:
	var sim: Sim = Game.sim
	var o: Vector2i = sim.origin_of(id)
	var fwd: Vector2i = Grid.dir_vec(sim.rotation_of(id))
	var notes: Array[String] = []
	for which: int in [0, 1]:
		var cell: Vector2i = o - fwd if which == 0 else o + fwd
		var nb: int = sim.entity_at(cell)
		v.call(&"pose_swing", float(which), item)
		var held: MeshInstance3D = v.call(&"held_node") as MeshInstance3D
		if nb == 0 or held == null or not held.is_visible_in_tree() or not nbs.has(nb):
			continue
		var hs: Geo.Soup = _list_soup([held])
		var nv: Node3D = a.view(nb)
		var piece: StringName = StringName(str(nv.get(&"piece")))
		var end_name: String = "%s %s" % ["pick" if which == 0 else "drop", item]
		if sim.def_of(nb).kind == &"belt":
			var surf: float = nv.global_position.y + float(Placement.info(piece)["surface_y"])
			notes.append("%s on the %s: item base %+.3f m over the surface" % [end_name, piece, hs.box.position.y - surf])
			continue
		var ns: Geo.Soup = nbs[nb]
		var dir: Vector3 = Vector3(float(cell.x - o.x), 0.0, float(cell.y - o.y))
		var cand: PackedInt32Array = ns.within(hs.box.grow(1.0))
		var gap: float = INF
		for i: int in range(0, hs.tris.size(), 3):
			gap = minf(gap, Geo.ray_hit(ns, hs.tris[i], dir, cand))
		var tip: Vector3 = v.call(&"arm_tip")
		var tip_gap: float = Geo.ray_hit(ns, tip + Vector3.UP * 0.01, dir, cand)
		notes.append("%s at the %s: item %.3f m short of its face, tip %.3f m" % [end_name, piece, gap, tip_gap])
	return "; ".join(notes)


func _swing_camera(sim: Sim, id: int) -> void:
	var o: Vector2i = sim.origin_of(id)
	var at: Vector3 = Vector3(o.x + 0.5, sim.height_at(o), o.y + 0.5)
	var fwd: Vector3 = _vec(sim.rotation_of(id))
	var side_v: Vector3 = fwd.cross(Vector3.UP)
	a.aim(at + side_v * 2.4 + Vector3(0.0, 1.1, 0.0), at + Vector3(0.0, 0.45, 0.0), 50.0)


static func _add_solid(list: Array[StringName], item: StringName) -> void:
	if item != &"" and not list.has(item) and not Game.data.is_fluid(item):
		list.append(item)


## The solid item whose mesh reaches furthest from its centre (`wide`), or stands tallest.
static func _extreme_item(wide: bool) -> StringName:
	var best: StringName = &""
	var best_v: float = -INF
	for id: StringName in Game.data.item_ids:
		if Game.data.is_fluid(id):
			continue
		var box: AABB = ItemMeshes.mesh(id).get_aabb()
		var val: float = box.size.y
		if wide:
			val = maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
		if val > best_v:
			best_v = val
			best = id
	return best


static func _thin(list: Array[String]) -> Array[String]:
	if list.size() <= 5:
		return list
	var out: Array[String] = [list[0], list[1], "...", list[list.size() - 2], list[list.size() - 1]]
	return out


## The turbine rotor through a full turn against its own mast, the ground and the next turbine.
func _rotor() -> void:
	var sim: Sim = Game.sim
	var id: int = sim.entity_at(Vector2i(77, -22))
	var id2: int = sim.entity_at(Vector2i(79, -22))
	if id == 0:
		return
	var v: Node3D = a.view(id)
	var model: Node3D = v.get(&"model") as Node3D
	var rotor: MeshInstance3D = model.get_node_or_null(^"Rotor") as MeshInstance3D
	if rotor == null:
		a.info("wind turbine has no Rotor node")
		return
	var rotor2: MeshInstance3D = null
	if id2 != 0:
		rotor2 = (a.view(id2).get(&"model") as Node3D).get_node_or_null(^"Rotor") as MeshInstance3D
	var pole_id: int = sim.entity_at(Vector2i(81, -22))
	var pole: Geo.Soup = a.view_soup(pole_id, ["Lamp"]) if pole_id != 0 else null
	var pole_hits: int = 0
	var pole_depth: float = 0.0
	a.views.set_process(false)
	var axis: Vector3 = EntityView._thinnest_axis(rotor.mesh.get_aabb())
	var mast: Geo.Soup = a.view_soup(id, ["Rotor", "Lamp"])
	var ground: float = sim.height_at(Vector2i(77, -22))
	var low: float = INF
	var mast_hits: int = 0
	var mast_depth: float = 0.0
	var pair_hits: int = 0
	var reach: float = 0.0
	var centre: Vector3 = rotor.global_position
	for k: int in range(ROTOR_STEPS):
		var ang: float = TAU * float(k) / float(ROTOR_STEPS)
		rotor.basis = Basis(axis, ang)
		if rotor2 != null:
			rotor2.basis = Basis(axis, ang)
		var rs: Geo.Soup = Geo.soup_of(rotor, rotor.global_transform)
		low = minf(low, rs.box.position.y - ground)
		for p: Vector3 in rs.tris:
			reach = maxf(reach, Vector2(p.x - centre.x, p.z - centre.z).length())
		var pm: Dictionary = _pair(rs, mast)
		if int(pm["cross"]) > 0:
			mast_hits += 1
			mast_depth = maxf(mast_depth, float(pm["depth"]))
		if rotor2 != null:
			var r2: Geo.Soup = Geo.soup_of(rotor2, rotor2.global_transform)
			if int(_pair(rs, r2)["cross"]) > 0:
				pair_hits += 1
			if pole != null:
				var pp: Dictionary = _pair(r2, pole)
				if int(pp["cross"]) > 0:
					pole_hits += 1
					pole_depth = maxf(pole_depth, float(pp["depth"]))
	var desc: String = "rotor lowest %.2f m above the ground, reaches %.2f m from the hub (footprint half width 1.0 m, so %.2f m into the next cell); crosses its own mast at %d of %d angles (deepest %.2f m); crosses the next turbine's rotor at %d angles; crosses a power pole in the next cell at %d angles (deepest %.2f m)" % [low, reach, reach - 1.0, mast_hits, ROTOR_STEPS, mast_depth, pair_hits, pole_hits, pole_depth]
	a.info("turbine rotor: " + desc)
	var f: Runner.Finding = null
	if mast_hits > 0 or pair_hits > 0 or pole_hits > 0 or low < 0.3 or reach > 1.02:
		f = a.add("moving_clip", "wind turbine rotor at (78, -21) and (80, -21)", "the turbine rotor sweeps past its footprint into the next cell and touches its own mast", desc, Vector3(78.0, 0.0, -21.0), _where(&"wind_turbine"), 3.0 + float(pair_hits + pole_hits) * 0.3 + mast_depth * 10.0 + (reach - 1.0) * 5.0, mast_hits + pair_hits + pole_hits)
	else:
		a.note_clean("turbine rotor clear of its mast, the ground and the next turbine through a full turn")
	if a.sheets_on:
		rotor.basis = Basis(axis, 0.3)
		if rotor2 != null:
			rotor2.basis = Basis(axis, 0.3)
		a.aim(Vector3(79.5, 3.2, -29.0), Vector3(79.5, 2.2, -21.0), 50.0)
		move_tiles.append(await a.capture("%sturbines side by side, pole in the next cell" % ("#%d " % f.number if f != null else ""), 600, 400))
		a.outline(Rect2(77.0, -22.0, 2.0, 2.0), 3.0, Color(1.0, 0.9, 0.1), 0.04)
		a.outline(Rect2(79.0, -22.0, 2.0, 2.0), 3.0, Color(1.0, 0.9, 0.1), 0.04)
		a.outline(Rect2(81.0, -22.0, 1.0, 1.0), 3.0, Color(1.0, 0.9, 0.1), 0.04)
		a.top(Vector3(79.5, 0.0, -21.0), 4.5)
		move_tiles.append(await a.capture("from above: rotors and their\n2 x 2 cells (yellow)", 600, 400))
		a.clear_marks()
	a.views.set_process(true)


## A drill on the iron feeds a belt with two corners into a smelter; items checked every frame
## against the belt rails, the surface they ride on and the machines they enter.
func _belt_items() -> void:
	Game.new_game(Runner.FREE)
	await a.frames(3)
	var sim: Sim = Game.sim
	var iron: Dictionary = {}
	for d: Dictionary in Game.data.map.deposits:
		if d["item"] == &"iron_ore":
			iron = d
	var cells: Array[Vector2i] = Grid.block(iron["centre"] as Vector2, iron["size"] as Vector2i)
	var o: Vector2i = cells[0] + Vector2i(3, 5)
	a.place(&"drill", o, Grid.N)
	var path: Array[Array] = [[o + Vector2i(0, -1), Grid.E], [o + Vector2i(1, -1), Grid.E], [o + Vector2i(2, -1), Grid.E], [o + Vector2i(3, -1), Grid.S],
		[o + Vector2i(3, 0), Grid.S], [o + Vector2i(3, 1), Grid.S], [o + Vector2i(3, 2), Grid.E], [o + Vector2i(4, 2), Grid.E]]
	for p: Array in path:
		a.place(&"belt", p[0] as Vector2i, int(p[1]))
	# Turned east, the smelter's input is on the west side of its origin cell, where the last belt
	# runs in.
	var smelter_origin: Vector2i = o + Vector2i(5, 2)
	a.place(&"smelter", smelter_origin, Grid.E)
	# A second drill feeds a belt west; an inserter takes ore off its middle cell into a crate.
	var o2: Vector2i = o + Vector2i(-2, 0)
	var live_id: int = 0
	if a.place(&"drill", o2, Grid.N) != 0:
		for k: int in range(3):
			a.place(&"belt", o2 + Vector2i(-k, -1), Grid.W)
		live_id = a.place(&"inserter", o2 + Vector2i(-1, -2), Grid.N)
		a.place(&"crate", o2 + Vector2i(-1, -3), Grid.N)
	await a.frames(2)
	await _await_built()
	var belts: Dictionary = {}
	for e: Dictionary in sim.entities():
		var def: GameData.MachineDef = sim.def_of(int(e["id"]))
		if def.kind == &"belt" or def.kind == &"smelter" or def.kind == &"crafter":
			belts[e["origin"]] = int(e["id"])
	var rails: Dictionary = {}
	var surf_top: Dictionary = {}
	var surf_lo: float = INF
	var surf_hi: float = -INF
	for c: Variant in belts.keys():
		var id: int = belts[c]
		var rail: Geo.Soup = a.view_soup(id, ["Surface", "Held", "Lamp"])
		rail.bucket(0.1)
		rails[id] = rail
		var v: Node3D = a.view(id)
		var info: Dictionary = Placement.info(StringName(str(v.get(&"piece"))))
		surf_top[id] = v.global_position.y + float(info["surface_y"])
		if sim.def_of(id).kind == &"belt":
			surf_lo = minf(surf_lo, float(surf_top[id]))
			surf_hi = maxf(surf_hi, float(surf_top[id]))
	var tops: Dictionary = {}
	for id: Variant in rails.keys():
		tops[id] = _top_faces(rails[id] as Geo.Soup, surf_lo + 0.003, surf_hi + 0.3)
	var drill_id: int = sim.entity_at(o)
	var smelter_id: int = sim.entity_at(smelter_origin)
	var item_holder: Node3D = a.views.get_node(^"BeltItems") as Node3D
	# Lift off the surface: allowed while part of the item is over a rail (or a machine's sill), up
	# to that rail's top, and for a settle of SETTLE_MAX after it leaves the rail.
	var st: Dictionary = {"belts": belts, "rails": rails, "tops": tops, "surf": surf_top, "machines": [smelter_id, drill_id],
		"samples": 0, "crossings": 0, "cross_cells": {}, "into_machine": [], "deepest": 0.0, "deepest_at": Vector3.ZERO,
		"sink_max": -INF, "over_rail_n": 0, "rail_lift_max": 0.0, "settle_n": 0, "settle_far": 0.0, "settle_lift": 0.0,
		"off_n": 0, "float_max": -INF, "float_at": Vector3.ZERO, "off_plan": INF}
	var live_v: Node3D = a.view(live_id) if live_id != 0 else null
	var live_parts: Dictionary = _arm_parts(live_v) if live_v != null else {}
	var live_nbs: Dictionary = {}
	if not live_parts.is_empty():
		live_nbs = _near_soups(live_id)
		var own: Geo.Soup = a.view_soup(live_id, ["Arm", "Fx"])
		own.bucket(0.1)
		live_nbs[0] = own
	else:
		a.info("live inserter: not placed beside the second drill's belt (id %d)" % live_id)
	var lv: Dictionary = {"hits": {}, "worst": {"depth": 0.0, "q": 0.0, "item": &"", "key": ""}, "frames": 0, "reach_n": 0, "reach_max": 0.0, "reach_sum": 0.0, "picks": 0, "shot": false, "hit_shot": false}
	var ticks: int = 0
	var dt: float = 1.0 / float(GameData.TICKS_PER_SECOND * LIVE_FRAMES)
	var held_before: StringName = &""
	a.views.set_process(false)
	while ticks < BELT_TICKS:
		Game.step(1)
		ticks += 1
		if live_v != null:
			live_v.call(&"refresh", sim)
		for fi: int in range(LIVE_FRAMES):
			var frac: float = float(fi) / float(LIVE_FRAMES)
			if live_v != null:
				live_v.call(&"animate", sim, sim.tick, frac, dt)
			item_holder.call(&"draw", sim, frac)
			if ticks < 120:
				continue
			if not live_parts.is_empty():
				var held_now: StringName = live_v.call(&"held_item")
				if held_now != &"" and held_before == &"":
					lv["picks"] = int(lv["picks"]) + 1
				held_before = held_now
				await _live_frame(live_v, live_id, live_parts, live_nbs, item_holder, ticks, frac, lv)
			if ticks % 5 == 0:
				_sample_items(st, item_holder)
		if ticks % 60 == 0:
			await a.frames(1)
	a.views.set_process(true)
	var samples: int = st["samples"]
	var crossings: int = st["crossings"]
	var deepest: float = st["deepest"]
	var deepest_at: Vector3 = st["deepest_at"]
	var sink_max: float = st["sink_max"]
	var off_n: int = st["off_n"]
	var float_max: float = st["float_max"]
	var float_at: Vector3 = st["float_at"]
	var into_machine: Array[String] = []
	into_machine.assign(st["into_machine"] as Array)
	var cross_cells: Dictionary = st["cross_cells"]
	var mv: Dictionary = sim.machine_view(smelter_id)
	a.info("belt items: %d item samples over %d ticks; sunk up to %.3f m under the belt surface; %d samples over a rail or sill, lifted up to %.3f m there; %d samples settling within %.2f m of the rail they left (furthest %.3f m, lift up to %.3f m); %d samples lifted elsewhere, worst %.3f m over the surface or rail top, %.3f m from the nearest rail tall enough; %d samples pass through rails or machines, deepest %.3f m at (%.2f, %.2f); smelter working %s" % [samples, ticks, sink_max, int(st["over_rail_n"]), float(st["rail_lift_max"]), int(st["settle_n"]), SETTLE_MAX, float(st["settle_far"]), float(st["settle_lift"]), off_n, maxf(float_max, 0.0), float(st["off_plan"]), crossings, deepest, deepest_at.x, deepest_at.z, str(mv.get("working", false))])
	var f: Runner.Finding = null
	if crossings > 0:
		var cells_txt: Array[String] = []
		var side_only: bool = true
		for c: Variant in cross_cells.keys():
			cells_txt.append(str(c))
			if c != o and c != o + Vector2i(0, -1):
				side_only = false
		var what: String = "ore the drill hands onto a belt from the side passes through that belt's side rail" if side_only else "items on belts pass through the rails or the machine they enter"
		f = a.add("moving_clip", "belt items, iron belt layout at %s" % a.fmt_cell(o), what, "%d of %d samples, deepest %.3f m at (%.2f, %.2f); cells %s; %s" % [crossings, samples, deepest, deepest_at.x, deepest_at.z, ", ".join(cells_txt.slice(0, 6)), ", ".join(_thin_s(into_machine))], deepest_at, "scripts/views/belt_items.gd (modified %s) or scenes/machines/belt_*.tscn" % _stamp("res://scripts/views/belt_items.gd"), 2.0 + deepest * 20.0, crossings)
	else:
		a.note_clean("belt items clear of the rails and machines over %d samples" % samples)
	if sink_max > 0.01:
		a.add("moving_float", "belt items", "items sink into the belt surface", "bottoms up to %.3f m below the surface" % sink_max, deepest_at, "scripts/views/belt_items.gd", 1.0 + sink_max * 10.0, 1)
	if off_n > 0:
		a.add("moving_float", "belt items near (%.2f, %.2f)" % [float_at.x, float_at.z], "items ride above the belt surface with no rail under them and more than %.2f m of travel from the rail they left, or higher than the rail" % SETTLE_MAX, "%d of %d samples; worst %.3f m over the surface or rail top, %.3f m in plan from the nearest rail that tall" % [off_n, samples, float_max, float(st["off_plan"])], float_at, "scripts/views/belt_items.gd (modified %s) _enter_lift or _leave_point" % _stamp("res://scripts/views/belt_items.gd"), 1.0 + float_max * 10.0, off_n)
	else:
		a.note_clean("belt items sit on the surface, lifted only over a rail or sill (%d samples, up to %.3f m) and within %.2f m of travel after it (%d samples, furthest %.3f m), over %d samples" % [int(st["over_rail_n"]), float(st["rail_lift_max"]), SETTLE_MAX, int(st["settle_n"]), float(st["settle_far"]), samples])
	_live_report(live_id, lv)
	if a.sheets_on:
		var corner: Vector2i = o + Vector2i(3, -1)
		a.views.set_process(false)
		item_holder.call(&"draw", sim, 0.5)
		a.aim(Vector3(corner.x + 2.5, 1.3, corner.y - 1.2), Vector3(corner.x + 0.5, 0.15, corner.y + 0.5), 50.0)
		move_tiles.append(await a.capture("%sbelt corner with ore, drill behind" % ("#%d " % f.number if f != null else ""), 600, 400))
		var sc: Vector2i = smelter_origin
		a.aim(Vector3(sc.x - 1.0, 1.4, sc.y + 3.6), Vector3(sc.x, 0.3, sc.y + 1.0), 50.0)
		move_tiles.append(await a.capture("ore entering the smelter", 600, 400))
		# Wait for an ore crossing the side rail where the drill hands it to the first belt.
		var edge: Vector3 = Vector3(o.x + 0.5, 0.0, o.y)
		var waited: int = 0
		var caught: bool = false
		for t: int in range(300):
			Game.step(1)
			waited += 1
			var hit: bool = false
			for frac: float in [0.25, 0.5, 0.75]:
				item_holder.call(&"draw", sim, frac)
				for mm_node: Node in item_holder.get_children():
					var mmi: MultiMeshInstance3D = mm_node as MultiMeshInstance3D
					if mmi == null:
						continue
					for i: int in range(maxi(mmi.multimesh.visible_instance_count, 0)):
						var p: Vector3 = (mmi.global_transform * mmi.multimesh.get_instance_transform(i)).origin
						if absf(p.z - edge.z) < 0.08 and absf(p.x - edge.x) < 0.3:
							hit = true
				if hit:
					break
			if hit:
				caught = true
				break
		a.info("belt side-entry shot: ore on the rail %s after %d more ticks" % ["caught" if caught else "not caught", waited])
		var drill_view: Node3D = a.view(drill_id)
		drill_view.visible = false
		a.aim(Vector3(o.x + 1.2, 0.9, o.y + 1.3), Vector3(o.x + 0.5, 0.2, o.y - 0.1), 40.0)
		move_tiles.append(await a.capture("%sore crossing the belt's south rail (drill hidden)" % ("#%d " % f.number if f != null else ""), 600, 400))
		drill_view.visible = true
		a.views.set_process(true)


## Measures every item drawn on the belts now: its bottom against the surface and the rails under
## it, and its mesh against the rails and machines round its cell.
func _sample_items(st: Dictionary, holder: Node3D) -> void:
	var sim: Sim = Game.sim
	var belts: Dictionary = st["belts"]
	var rails: Dictionary = st["rails"]
	var surf_top: Dictionary = st["surf"]
	var machines: Array = st["machines"]
	for mm_node: Node in holder.get_children():
		var mmi: MultiMeshInstance3D = mm_node as MultiMeshInstance3D
		if mmi == null:
			continue
		var mm: MultiMesh = mmi.multimesh
		var verts: PackedVector3Array = _verts(mm.mesh)
		for i: int in range(maxi(mm.visible_instance_count, 0)):
			var xf: Transform3D = mmi.global_transform * mm.get_instance_transform(i)
			st["samples"] = int(st["samples"]) + 1
			var c3: Vector3 = xf.origin
			var cell: Vector2i = Placement.cell_of(c3)
			var bottom: float = INF
			for vv: Vector3 in verts:
				bottom = minf(bottom, (xf * vv).y)
			var bid: int = belts.get(cell, 0)
			if bid != 0 and surf_top.has(bid) and sim.def_of(bid).kind == &"belt":
				_lift_sample(st, xf, verts, cell, float(surf_top[bid]), bottom, c3)
			var item: Geo.Soup = Geo.Soup.new()
			item.add(_tris(mm.mesh), xf)
			for dz: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var nid: int = belts.get(cell + Vector2i(dx, dz), 0)
					if nid == 0:
						continue
					var r: Dictionary = _pair(item, rails[nid])
					if int(r["cross"]) > 0 and float(r["depth"]) > 0.005:
						st["crossings"] = int(st["crossings"]) + 1
						var cc: Dictionary = st["cross_cells"]
						cc[cell] = true
						if float(r["depth"]) > float(st["deepest"]):
							st["deepest"] = float(r["depth"])
							st["deepest_at"] = c3
						if machines.has(nid):
							var im: Array = st["into_machine"]
							im.append("%.2f m into the %s" % [float(r["depth"]), sim.def_of(nid).id])


func _verts(mesh: Mesh) -> PackedVector3Array:
	var key: String = "v%d" % mesh.get_instance_id()
	if not _tri_cache.has(key):
		_tri_cache[key] = Geo.mesh_verts(mesh)
	var v: PackedVector3Array = _tri_cache[key]
	return v


## One item on a belt cell with surface height `surf`: lifted only over a rail or sill, no higher
## than its top, or settling within SETTLE_MAX of a rail at least as tall as the lift.
func _lift_sample(st: Dictionary, xf: Transform3D, verts: PackedVector3Array, cell: Vector2i, surf: float, bottom: float, c3: Vector3) -> void:
	var belts: Dictionary = st["belts"]
	var rails: Dictionary = st["rails"]
	var gap: float = bottom - surf
	st["sink_max"] = maxf(float(st["sink_max"]), -gap)
	var rail_top: float = -INF
	for vv: Vector3 in verts:
		var w: Vector3 = xf * vv
		for dz: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var nid: int = belts.get(cell + Vector2i(dx, dz), 0)
				if nid == 0:
					continue
				var rs: Geo.Soup = rails[nid]
				if w.x < rs.box.position.x or w.x > rs.box.end.x or w.z < rs.box.position.z or w.z > rs.box.end.z:
					continue
				var y: float = surf + 0.001
				for _k: int in range(8):
					var col: Vector2 = rs.column(w.x, w.z, y)
					if is_inf(col.x) or col.x > bottom + FLOAT_TOL:
						break
					rail_top = maxf(rail_top, col.x)
					y = col.x + 0.0005
	var allowed: float = 0.0
	if not is_inf(rail_top):
		st["over_rail_n"] = int(st["over_rail_n"]) + 1
		allowed = rail_top - surf
		st["rail_lift_max"] = maxf(float(st["rail_lift_max"]), gap)
	if gap - allowed <= FLOAT_TOL:
		return
	var flat: PackedVector2Array = PackedVector2Array()
	for vv: Vector3 in verts:
		var w: Vector3 = xf * vv
		flat.append(Vector2(w.x, w.z))
	var plan: float = _rail_plan_gap(st, cell, Geometry2D.convex_hull(flat), surf, gap - FLOAT_TOL)
	if plan <= SETTLE_MAX + SETTLE_TOL:
		st["settle_n"] = int(st["settle_n"]) + 1
		st["settle_far"] = maxf(float(st["settle_far"]), plan)
		st["settle_lift"] = maxf(float(st["settle_lift"]), gap)
		return
	st["off_n"] = int(st["off_n"]) + 1
	if gap - allowed > float(st["float_max"]):
		st["float_max"] = gap - allowed
		st["float_at"] = c3
		st["off_plan"] = plan


## Upward faces of `s` whose top lies between `lo` and `hi`: [xz corners, three per face; top
## heights, one per face].
static func _top_faces(s: Geo.Soup, lo: float, hi: float) -> Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var ys: PackedFloat32Array = PackedFloat32Array()
	for t: int in range(s.count()):
		var p0: Vector3 = s.tris[t * 3]
		var p1: Vector3 = s.tris[t * 3 + 1]
		var p2: Vector3 = s.tris[t * 3 + 2]
		var n: Vector3 = (p1 - p0).cross(p2 - p0)
		if n.length_squared() < 1e-12 or absf(n.normalized().y) < 0.5:
			continue
		var top: float = maxf(p0.y, maxf(p1.y, p2.y))
		if top < lo or top > hi:
			continue
		pts.append(Vector2(p0.x, p0.z))
		pts.append(Vector2(p1.x, p1.z))
		pts.append(Vector2(p2.x, p2.z))
		ys.append(top)
	return [pts, ys]


## Plan distance from the outline `hull` to the nearest rail or sill top round `cell` that stands
## at least `need` over `surf`; INF for none.
func _rail_plan_gap(st: Dictionary, cell: Vector2i, hull: PackedVector2Array, surf: float, need: float) -> float:
	var belts: Dictionary = st["belts"]
	var tops: Dictionary = st["tops"]
	var best: float = INF
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var nid: int = belts.get(cell + Vector2i(dx, dz), 0)
			if nid == 0 or not tops.has(nid):
				continue
			var tf: Array = tops[nid]
			var pts: PackedVector2Array = tf[0]
			var ys: PackedFloat32Array = tf[1]
			for t: int in range(ys.size()):
				if ys[t] - surf < need:
					continue
				for p: Vector2 in hull:
					best = minf(best, _tri_dist2d(p, pts[t * 3], pts[t * 3 + 1], pts[t * 3 + 2]))
	return best


static func _tri_dist2d(p: Vector2, a0: Vector2, a1: Vector2, a2: Vector2) -> float:
	if Geometry2D.point_is_inside_triangle(p, a0, a1, a2):
		return 0.0
	var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, a0, a1))
	d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a1, a2)))
	return minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a2, a0)))


## Items drawn within `r` of `at`, as one soup.
func _items_near(holder: Node3D, at: Vector3, r: float) -> Geo.Soup:
	var s: Geo.Soup = Geo.Soup.new()
	var all: PackedVector3Array = PackedVector3Array()
	for mm_node: Node in holder.get_children():
		var mmi: MultiMeshInstance3D = mm_node as MultiMeshInstance3D
		if mmi == null:
			continue
		var mm: MultiMesh = mmi.multimesh
		for i: int in range(maxi(mm.visible_instance_count, 0)):
			var xf: Transform3D = mmi.global_transform * mm.get_instance_transform(i)
			if xf.origin.distance_to(at) > r:
				continue
			for p: Vector3 in _tris(mm.mesh):
				all.append(xf * p)
	s.add(all, Transform3D.IDENTITY)
	return s


## The drawn box of the front-most item on belt `cell` (the one an inserter reaches for), or an
## empty box.
func _front_item_box(holder: Node3D, cell: Vector2i) -> AABB:
	var best: int = -1
	var slot: int = -1
	for i: int in range(int(holder.call(&"item_count"))):
		var c: Vector2i = holder.call(&"item_cell", i)
		var s: int = holder.call(&"item_slot", i)
		if c == cell and s > slot:
			slot = s
			best = i
	if best < 0:
		return AABB()
	var local: Vector3 = holder.call(&"item_position", best)
	var p: Vector3 = holder.to_global(local)
	var box: AABB = AABB()
	var bd: float = INF
	for mm_node: Node in holder.get_children():
		var mmi: MultiMeshInstance3D = mm_node as MultiMeshInstance3D
		if mmi == null:
			continue
		var mm: MultiMesh = mmi.multimesh
		for i: int in range(maxi(mm.visible_instance_count, 0)):
			var xf: Transform3D = mmi.global_transform * mm.get_instance_transform(i)
			var d: float = xf.origin.distance_to(p)
			if d < bd:
				bd = d
				box = xf * mm.mesh.get_aabb()
	return box if bd < 0.2 else AABB()


## One drawn frame of the live inserter: its parts against the belts, the crate, its own base and
## the items on the belt near the hand; and while the empty hand has fully reached for an item, how
## far its tip is from that item as drawn in the same frame.
func _live_frame(v: Node3D, id: int, parts: Dictionary, nbs: Dictionary, holder: Node3D, tick: int, frac: float, lv: Dictionary) -> void:
	var sim: Sim = Game.sim
	lv["frames"] = int(lv["frames"]) + 1
	var tip: Vector3 = v.call(&"arm_tip")
	var held: StringName = v.call(&"held_item")
	var targets: Dictionary = nbs.duplicate()
	var near: Geo.Soup = _items_near(holder, tip, 0.5)
	if near.count() > 0:
		near.bucket(0.1)
		targets[-1] = near
	var worst: Dictionary = lv["worst"]
	var before: float = float(worst["depth"])
	_measure_pose(v, parts, targets, null, float(tick) + frac, held, lv["hits"] as Dictionary, worst, "tick %d + %.2f" % [tick, frac])
	var reach_item: StringName = v.get(&"_reach_item")
	var reached: bool = held == &"" and reach_item != &"" and frac >= EntityView.REACH_SHARE
	if reached:
		var pick: Vector2i = sim.origin_of(id) - Grid.dir_vec(sim.rotation_of(id))
		var box: AABB = _front_item_box(holder, pick)
		if box.size != Vector3.ZERO:
			var c: Vector3 = box.get_center()
			var plan: float = Vector2(tip.x - c.x, tip.z - c.z).length()
			var up: float = tip.y - box.position.y
			lv["reach_n"] = int(lv["reach_n"]) + 1
			lv["reach_max"] = maxf(float(lv["reach_max"]), plan)
			lv["reach_sum"] = float(lv["reach_sum"]) + plan
			lv["up_lo"] = minf(float(lv.get("up_lo", INF)), up)
			lv["up_hi"] = maxf(float(lv.get("up_hi", -INF)), up)
			if a.sheets_on and not bool(lv["shot"]) and tick >= 300:
				lv["shot"] = true
				_swing_camera(sim, id)
				swing_tiles.append(await a.capture("live inserter reaching for ore on a moving belt\ntip %.3f m from the item centre in plan, %+.3f m over its base" % [plan, up], 600, 400))
	if a.sheets_on and not bool(lv["hit_shot"]) and float(worst["depth"]) > maxf(before, MOVE_TOL):
		lv["hit_shot"] = true
		_swing_camera(sim, id)
		swing_tiles.append(await a.capture("live inserter: %s %.3f m\ntick %d + %.2f" % [str(worst["key"]), float(worst["depth"]), tick, frac], 600, 400))


func _live_report(id: int, lv: Dictionary) -> void:
	if id == 0:
		return
	var hits: Dictionary = lv["hits"]
	var hit_txt: Array[String] = []
	for key: Variant in hits.keys():
		var h: Dictionary = hits[key]
		hit_txt.append("%s on %d frames, deepest %.3f m (%s)" % [str(key), int(h["n"]), float(h["depth"]), str(h["at"])])
	var n: int = int(lv["reach_n"])
	var reach_txt: String = "the empty hand fully reached for an item on %d frames: tip up to %.3f m (mean %.3f m) from the item's centre in plan, %+.3f to %+.3f m over its base" % [n, float(lv["reach_max"]), float(lv["reach_sum"]) / maxf(float(n), 1.0), float(lv.get("up_lo", 0.0)), float(lv.get("up_hi", 0.0))]
	a.info("live inserter at %s taking ore off a moving belt into a crate: %d frames, %d picks; %s; %s" % [a.fmt_cell(Game.sim.origin_of(id)), int(lv["frames"]), int(lv["picks"]), reach_txt, "clear" if hits.is_empty() else "; ".join(hit_txt)])
	var worst: Dictionary = lv["worst"]
	var o: Vector2i = Game.sim.origin_of(id)
	if not hits.is_empty():
		a.add("moving_clip", "live inserter at %s, belt to crate" % a.fmt_cell(o), "the inserter's arm, hand or held item passes into the belt, the crate, its own base or an item on the belt while it works", "; ".join(hit_txt), Vector3(o.x + 0.5, 0.0, o.y + 0.5), "scripts/views/entity_view.gd (modified %s) _animate_arm or _idle_pose" % _stamp("res://scripts/views/entity_view.gd"), 3.0 + float(worst["depth"]) * 10.0, hits.size())
	else:
		a.note_clean("live inserter taking ore off a moving belt: arm, gripper and held item within %.2f m of touching the belt, crate, own base and belt items over %d frames and %d picks; %s" % [MOVE_TOL, int(lv["frames"]), int(lv["picks"]), reach_txt])


static func _thin_s(list: Array[String]) -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for s: String in list:
		if not seen.has(s) and out.size() < 4:
			seen[s] = true
			out.append(s)
	return out


# --- 10. holograms ------------------------------------------------------------------------------

func _holograms() -> void:
	Game.new_game({"all_unlocked": true})
	await a.frames(3)
	var sim: Sim = Game.sim
	var iron: Dictionary = {}
	for d: Dictionary in Game.data.map.deposits:
		if d["item"] == &"iron_ore":
			iron = d
	var cells: Array[Vector2i] = Grid.block(iron["centre"] as Vector2, iron["size"] as Vector2i)
	var lo: Vector2i = cells[0]
	var size: Vector2i = iron["size"]
	var mid_x: int = lo.x + size.x / 2 - 1
	# A drill on the north edge and a belt north out of it through the edge cluster.
	var ids: Array[int] = []
	ids.append(a.place(&"drill", Vector2i(mid_x, lo.y), Grid.N))
	for k: int in range(1, 4):
		ids.append(a.place(&"belt", Vector2i(mid_x, lo.y - k), Grid.N))
	ids.append(a.place(&"belt", Vector2i(lo.x - 2, lo.y - 2), Grid.E))
	ids.append(a.place(&"belt", Vector2i(lo.x - 1, lo.y - 2), Grid.E))
	# One blueprint of every other machine, in rows east of the lander, for the effects check.
	var bx: int = 55
	var bz: int = -22
	for mid: StringName in Game.data.machines.keys():
		var md: GameData.MachineDef = Game.data.machine(mid)
		if md.fixed or md.kind == &"belt" or md.kind == &"pipe" or mid == &"drill":
			continue
		if bx + md.size.x > 84:
			bx = 55
			bz += 4
		a.place(mid, Vector2i(bx, bz), Grid.N)
		bx += md.size.x + 1
	# Dressing gives way over about a quarter second (scripts/world/deposit_dressing.gd).
	var waited: float = await a.settle_dressing()
	_fx_blueprints("blueprint game (all unlocked, nothing built)")
	a.info("holograms: dressing settled %.2f s after placing" % waited)
	var built: int = 0
	for id: int in ids:
		if id != 0 and sim.is_built(id):
			built += 1
	var deposit: Node3D = null
	for n: Node in a.basin.get_node("Deposits").get_children():
		if StringName(str(n.get_meta(&"item_id", ""))) == &"iron_ore":
			deposit = n as Node3D
	var dressing: Array[Geo.Soup] = []
	if deposit != null:
		for part: String in ["Crystals", "Rocks"]:
			var mmi: MultiMeshInstance3D = deposit.get_node_or_null(NodePath(part)) as MultiMeshInstance3D
			if mmi == null:
				continue
			var mm: MultiMesh = mmi.multimesh
			for i: int in range(mm.instance_count):
				var ixf: Transform3D = mm.get_instance_transform(i)
				if ixf.basis.get_scale().x < 0.01:
					continue
				var s: Geo.Soup = Geo.Soup.new()
				s.add(Geo.mesh_tris(mm.mesh), mmi.global_transform * ixf)
				dressing.append(s)
	var hits: Array[String] = []
	var deepest: float = 0.0
	var at: Vector3 = Vector3.ZERO
	var box_diff: float = 0.0
	for id: int in ids:
		if id == 0:
			continue
		var soup: Geo.Soup = a.view_soup(id, ["Held", "Lamp"])
		var v: Node3D = a.view(id)
		var piece: StringName = StringName(str(v.get(&"piece")))
		if built_boxes.has(piece) and _turns(piece, sim.rotation_of(id)) == 0:
			var bb: AABB = built_boxes[piece]
			var here: AABB = soup.box
			var def: GameData.MachineDef = sim.def_of(id)
			var off_built: Vector2 = Vector2(bb.get_center().x, bb.get_center().z) - _rect(def, STAGE_ORIGIN, 0).get_center()
			var off_here: Vector2 = Vector2(here.get_center().x, here.get_center().z) - _rect(def, sim.origin_of(id), 0).get_center()
			box_diff = maxf(box_diff, Vector2(here.size.x - bb.size.x, here.size.z - bb.size.z).length())
			box_diff = maxf(box_diff, off_built.distance_to(off_here))
		var n_hit: int = 0
		for ds: Geo.Soup in dressing:
			if not ds.box.intersects(soup.box):
				continue
			var r: Dictionary = _pair(soup, ds)
			if int(r["cross"]) > 0:
				n_hit += 1
				if float(r["depth"]) > deepest:
					deepest = float(r["depth"])
					at = ds.box.get_center()
		if n_hit > 0:
			hits.append("%s at %s: %d crystals or rocks" % [piece, a.fmt_cell(sim.origin_of(id)), n_hit])
	a.info("holograms: %d of %d placed as blueprints; blueprint size against the built scene differs by %.3f m" % [ids.size() - built, ids.size(), box_diff])
	var f: Runner.Finding = null
	if not hits.is_empty():
		f = a.add("hologram_clip", "iron deposit north edge", "blueprint holograms on and beside the deposit pass through its crystals and host rocks, so the player cannot read the hologram", "; ".join(hits) + "; deepest %.2f m" % deepest, at, "tools/world/build_world.gd (dressing on build cells) or scripts/views (hide dressing under a hologram)", 4.0 + deepest * 2.0, hits.size())
	else:
		a.note_clean("holograms clear of deposit dressing")
	if a.sheets_on:
		var c: Vector3 = Vector3(mid_x + 1.0, 0.0, lo.y - 1.0)
		a.aim(c + Vector3(4.5, 2.6, -3.5), c + Vector3(0.0, 0.5, 0.5), 55.0)
		move_tiles.append(await a.capture("%sblueprint drill and belt\nthrough the edge crystals" % ("#%d " % f.number if f != null else ""), 600, 400))
	Game.new_game(Runner.FREE)
	await a.frames(3)


# --- life support set ---------------------------------------------------------------------------

## The life support set a player builds first: a water extractor, an electrolyser and a grow box;
## water piped to the lander's east port and to both machines, oxygen piped from the electrolyser
## to the lander's south port. Cells are given for the lander at (-2, -2) and shift with it. The
## two runs pass with one empty cell between them at the lander's south-east corner.
func _life_support() -> void:
	Game.new_game(Runner.FREE)
	await a.frames(3)
	var sim: Sim = Game.sim
	var lander: Dictionary = sim.entity(sim.lander_id())
	var shift: Vector2i = (lander["origin"] as Vector2i) - Vector2i(-2, -2)
	var label: String = "life support set by the lander"
	var machines: Array[Array] = [[&"water_extractor", Vector2i(5, 7), Grid.N], [&"electrolyser", Vector2i(1, 5), Grid.W], [&"grow_box", Vector2i(7, 3), Grid.N]]
	var water: Array[Vector2i] = [Vector2i(5, 6), Vector2i(4, 6), Vector2i(3, 6), Vector2i(3, 5), Vector2i(3, 4), Vector2i(3, 3), Vector2i(3, 2), Vector2i(3, 1), Vector2i(3, 0),
		Vector2i(3, 7), Vector2i(2, 7), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4)]
	var oxygen: Array[Vector2i] = [Vector2i(1, 4), Vector2i(1, 3), Vector2i(0, 3)]
	var placed: Array[String] = []
	for m: Array in machines:
		var id: int = a.place(m[0] as StringName, (m[1] as Vector2i) + shift, int(m[2]))
		placed.append("%s %s" % [str(m[0]), "placed" if id != 0 else "REFUSED"])
	var water_ids: Array[int] = []
	var oxygen_ids: Array[int] = []
	for c: Vector2i in water:
		var id: int = a.place(&"pipe", c + shift, Grid.N)
		if id != 0:
			water_ids.append(id)
	for c: Vector2i in oxygen:
		var id: int = a.place(&"pipe", c + shift, Grid.N)
		if id != 0:
			oxygen_ids.append(id)
	a.info("%s: %s; water pipes %d of %d, oxygen pipes %d of %d placed" % [label, ", ".join(placed), water_ids.size(), water.size(), oxygen_ids.size(), oxygen.size()])
	await a.frames(2)
	await _await_built()
	var t: int = 0
	while t < LIFE_TICKS:
		Game.step(10)
		t += 10
		await a.frames(1)
	await a.frames(3)
	var pieces: Array[String] = []
	for id: int in water_ids + oxygen_ids:
		pieces.append("%s %s" % [a.fmt_cell(sim.origin_of(id) - shift), str(a.view(id).get(&"piece"))])
	a.info("%s pieces (cells for the lander at (-2, -2)): %s" % [label, ", ".join(pieces)])
	for id: int in [sim.entity_at(Vector2i(5, 7) + shift), sim.entity_at(Vector2i(1, 5) + shift), sim.entity_at(Vector2i(7, 3) + shift)]:
		if id != 0:
			a.info("%s %s after %d ticks: %s" % [label, sim.def_of(id).id, LIFE_TICKS, str(sim.machine_view(id))])
	_pipe_links(label)
	_pipe_caps(label)
	_port_joins(label)
	_fx_rest(label)
	_set_ground(label)
	# Closest approach of the two runs: water and oxygen pipes, caps included.
	var close: float = INF
	var close_at: String = ""
	for wi: int in water_ids:
		var ws: Geo.Soup = _node_soup(a.view(wi))
		for oi: int in oxygen_ids:
			var os: Geo.Soup = _node_soup(a.view(oi))
			var gx: float = maxf(ws.box.position.x - os.box.end.x, os.box.position.x - ws.box.end.x)
			var gz: float = maxf(ws.box.position.z - os.box.end.z, os.box.position.z - ws.box.end.z)
			var g: float = maxf(gx, gz)
			if g < close:
				close = g
				close_at = "%s and %s" % [a.fmt_cell(sim.origin_of(wi) - shift), a.fmt_cell(sim.origin_of(oi) - shift)]
	a.info("%s: the water and oxygen runs come within %.3f m of each other, between %s" % [label, close, close_at])
	if close < 0.05:
		a.add("join_clip", label, "the water and oxygen pipe runs touch where they pass", "%.3f m apart between %s" % [close, close_at], Vector3.INF, "scripts/views/placement.gd or the pipe pieces", 3.0)
	if not a.sheets_on:
		return
	var s: Vector3 = Vector3(float(shift.x), sim.height_at(Vector2i(3, 3) + shift), float(shift.y))
	var spots: Array[Array] = [
		["life support set from the south-east", Vector3(4.0, 0.5, 4.5), Vector3(13.0, 7.0, 14.0)],
		["from above: water on x 3, oxygen on x 0..1", Vector3(3.5, 0.0, 3.5), Vector3.INF],
		["lander water port, east side", Vector3(3.0, 0.4, 0.5), Vector3(5.2, 1.6, 2.6)],
		["lander oxygen port, south side", Vector3(0.5, 0.4, 3.0), Vector3(-1.5, 1.6, 5.2)],
		["runs passing at the lander's south-east corner", Vector3(2.0, 0.2, 3.5), Vector3(5.5, 2.5, 2.0)],
		["extractor port and elbow", Vector3(5.5, 0.4, 7.0), Vector3(7.5, 1.8, 4.5)],
		["electrolyser oxygen out (north)", Vector3(1.5, 0.4, 5.0), Vector3(-0.5, 1.8, 3.5)],
		["electrolyser water in (south)", Vector3(2.5, 0.4, 7.0), Vector3(4.0, 1.8, 9.5)],
		["grow box water in (west)", Vector3(7.0, 0.4, 4.5), Vector3(5.5, 1.8, 2.0)],
		["tees at (3, 4) and (3, 6)", Vector3(3.5, 0.3, 5.0), Vector3(6.0, 2.2, 5.5)],
	]
	for sp: Array in spots:
		var c: Vector3 = (sp[1] as Vector3) + s
		var eye: Vector3 = sp[2]
		if is_inf(eye.x):
			a.top(c, 11.0)
		else:
			a.aim(eye + s, c, 50.0)
		life_tiles.append(await a.capture(str(sp[0]), 600, 400))
	# A pipe between the runs, beside an oxygen pipe and a water tee, to see what the sim and views do.
	var r: Dictionary = Game.send(Cmd.place(&"pipe", Vector2i(2, 4) + shift, Grid.N))
	var probe: int = int(r.get("id", 0))
	if probe == 0:
		a.info("%s: a pipe at (2, 4) between the runs is refused with %s" % [label, str(r.get("error", ""))])
	else:
		await a.frames(2)
		var drawn: Array[String] = []
		for c: Vector2i in [Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]:
			drawn.append("%s %s" % [a.fmt_cell(c), str(a.view(sim.entity_at(c + shift)).get(&"piece"))])
		a.info("%s: a pipe at (2, 4) between the runs is accepted and joins them: %s" % [label, ", ".join(drawn)])
		await _await_built()
		a.top(Vector3(2.0, 0.0, 3.8) + s, 5.0)
		life_tiles.append(await a.capture("probe from above: a pipe at (2, 4) between the runs", 600, 400))
		Game.send(Cmd.remove(probe))


## Each entity's lowest point against the terrain under its footprint.
func _set_ground(label: String) -> void:
	var sim: Sim = Game.sim
	var worst: float = 0.0
	var worst_at: String = ""
	var deep: float = 0.0
	var deep_at: String = ""
	var floating: Array[String] = []
	var n: int = 0
	for e: Dictionary in sim.entities():
		var id: int = e["id"]
		var def: GameData.MachineDef = sim.def_of(id)
		if def.fixed:
			continue
		var soup: Geo.Soup = a.view_soup(id, ["Arm", "Rotor", "Held", "Lamp", "Fx"])
		if soup.count() == 0:
			continue
		n += 1
		var rect: Rect2 = _rect(def, sim.origin_of(id), sim.rotation_of(id))
		var hi: float = -INF
		var lo: float = INF
		for k: int in range(9):
			var px: float = lerpf(rect.position.x + 0.05, rect.end.x - 0.05, float(k % 3) * 0.5)
			var pz: float = lerpf(rect.position.y + 0.05, rect.end.y - 0.05, float(k / 3) * 0.5)
			var hit: Dictionary = a.ray_down(px, pz, 1)
			if not hit.is_empty():
				var y: float = (hit["position"] as Vector3).y
				hi = maxf(hi, y)
				lo = minf(lo, y)
		if is_inf(hi):
			continue
		var gap: float = soup.box.position.y - hi
		var where: String = "%s %s" % [def.id, a.fmt_cell(sim.origin_of(id))]
		if gap > worst:
			worst = gap
			worst_at = where
		if lo - soup.box.position.y > deep:
			deep = lo - soup.box.position.y
			deep_at = where
		if gap > FLOAT_TOL:
			floating.append("%s %.3f m" % [where, gap])
	a.info("%s ground: %d entities; lowest point up to %.3f m over the highest ground under the footprint (%s); base down to %.3f m under the lowest ground (%s)" % [label, n, worst, worst_at, deep, deep_at])
	if not floating.is_empty():
		a.add("machine_floating", label, "a machine or pipe has no part touching the ground under it", "; ".join(floating.slice(0, 6)), Vector3.INF, "scripts/views/placement.gd entity_transform or the scene", 2.0 + worst * 20.0, floating.size())
	else:
		a.note_clean("%s: every machine and pipe touches the ground under its footprint (worst %.3f m)" % [label, worst])


## The three life support machines beside the 1.7 m figure, at eye height.
func _scale_shots() -> void:
	var tiles: Array[Image] = []
	var ground: float = Game.sim.height_at(STAGE_ORIGIN)
	for mid: StringName in [&"water_extractor", &"electrolyser", &"grow_box"]:
		a.clear_stage()
		a.clear_marks()
		var def: GameData.MachineDef = Game.data.machine(mid)
		var n: Node3D = _stage(mid, STAGE_ORIGIN, 0)
		if n == null:
			continue
		var rect: Rect2 = _rect(def, STAGE_ORIGIN, 0)
		a.figure(Vector3(rect.end.x + 0.45, ground, rect.get_center().y))
		await a.frames(2)
		var soup: Geo.Soup = Geo.soup_of(n, n.global_transform, ["Fx"])
		var c: Vector3 = Vector3(rect.get_center().x + 0.4, ground, rect.get_center().y)
		a.aim(c + Vector3(-1.2, 1.0, -4.6), c + Vector3(0.0, 0.75, 0.0), 45.0)
		tiles.append(await a.capture("%s %.2f m, figure 1.7 m" % [mid, soup.box.end.y - ground], 600, 400))
	a.save_sheet("scale.png", tiles, 3)
	a.clear_stage()
	a.clear_marks()


## The tank alone from 3 m and 10 m at eye height, for how its footing reads.
func _tank_shots() -> void:
	a.clear_stage()
	a.clear_marks()
	var def: GameData.MachineDef = Game.data.machine(&"tank")
	var n: Node3D = _stage(&"tank", STAGE_ORIGIN, 0)
	if n == null:
		return
	var rect: Rect2 = _rect(def, STAGE_ORIGIN, 0)
	var ground: float = Game.sim.height_at(STAGE_ORIGIN)
	var c: Vector3 = Vector3(rect.get_center().x, ground, rect.get_center().y)
	a.figure(Vector3(rect.position.x - 0.6, ground, rect.get_center().y))
	await a.frames(2)
	var tiles: Array[Image] = []
	for spot: Array in [[3.0, 0.0, "north"], [3.0, 45.0, "north-east"], [10.0, 0.0, "north"], [10.0, 45.0, "north-east"]]:
		var dist: float = spot[0]
		var yaw: float = deg_to_rad(float(spot[1]))
		var eye: Vector3 = c + Vector3(sin(yaw), 0.0, -cos(yaw)) * dist + Vector3(0.0, 1.6, 0.0)
		a.aim(eye, c + Vector3(0.0, 0.9, 0.0), 60.0 if dist < 5.0 else 50.0)
		tiles.append(await a.capture("tank from %.0f m, eye at 1.6 m, %s" % [dist, str(spot[2])], 600, 400))
	a.save_sheet("tank.png", tiles, 2)
	a.clear_stage()
	a.clear_marks()


# --- machine rows -------------------------------------------------------------------------------

func _rows_sheets() -> void:
	Game.new_game(Runner.FREE)
	await a.frames(3)
	var per_sheet: int = 6
	var tiles: Array[Image] = []
	var sheet_n: int = 1
	var count: int = 0
	for row: Dictionary in rows:
		var scene_id: StringName = row["id"]
		var def: GameData.MachineDef = row["def"]
		a.clear_stage()
		a.clear_marks()
		var n: Node3D = _stage(scene_id, STAGE_ORIGIN, 0)
		var rect: Rect2 = _rect(def, STAGE_ORIGIN, 0)
		a.outline(rect, 0.02, Color(1.0, 0.9, 0.1), 0.05)
		_port_arrows(def, rect)
		var c: Vector3 = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
		a.figure(Vector3(rect.position.x - 0.6, 0.0, rect.end.y - 0.3))
		var top: float = float(row["top"])
		var reach: float = maxf(maxf(rect.size.x, rect.size.y), top) * 1.25 + 2.2
		var focus: Vector3 = c + Vector3(0.0, minf(top, 2.0) * 0.45, 0.0)
		var label: String = "%s %dx%d, %.2f m tall, scene %s" % [scene_id, def.size.x, def.size.y, top, str(stamps.get(String(scene_id), "?")).get_slice(" ", 1)]
		await a.frames(2)
		a.aim(c + Vector3(-reach * 0.75, reach * 0.55, -reach * 0.75), focus, 50.0)
		tiles.append(await a.capture(label + ", front (north)", 520, 340))
		a.aim(c + Vector3(reach * 0.8, reach * 0.45, reach * 0.7), focus, 50.0)
		tiles.append(await a.capture("back (south east)", 520, 340))
		a.aim(c + Vector3(reach * 1.05, 1.0, 0.0), focus, 50.0)
		tiles.append(await a.capture("east side at eye height", 520, 340))
		count += 1
		if count % per_sheet == 0:
			a.save_sheet("machines_%d.png" % sheet_n, tiles, 3)
			tiles.clear()
			sheet_n += 1
	if not tiles.is_empty():
		a.save_sheet("machines_%d.png" % sheet_n, tiles, 3)
	a.clear_stage()
	a.clear_marks()


## Data ports as short arrows on the ground: green belt in, orange belt out, blue pipe.
func _port_arrows(def: GameData.MachineDef, rect: Rect2) -> void:
	var origin: Vector2i = Vector2i(roundi(rect.position.x), roundi(rect.position.y))
	var all: Array[Array] = []
	for p: Dictionary in Grid.place_ports(def.ports, def.size, origin, 0):
		all.append([p, Color(0.2, 1.0, 0.3) if p["dir"] == &"in" else Color(1.0, 0.5, 0.1)])
	for p: Dictionary in Grid.place_ports(def.fluid_ports, def.size, origin, 0):
		all.append([p, Color(0.3, 0.6, 1.0)])
	for pair: Array in all:
		var p: Dictionary = pair[0]
		var cell: Vector2i = p["cell"]
		var d: Vector3 = _vec(int(p["side"]))
		var edge: Vector3 = Vector3(cell.x + 0.5, 0.03, cell.y + 0.5) + d * 0.5
		var mi: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.12, 0.03, 0.7) if absf(d.z) > 0.5 else Vector3(0.7, 0.03, 0.12)
		mi.mesh = box
		mi.material_override = a.unlit(pair[1] as Color)
		mi.position = edge + d * 0.35
		a.marks.add_child(mi)
