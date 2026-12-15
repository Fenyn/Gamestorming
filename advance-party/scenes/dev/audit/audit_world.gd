extends RefCounted
## World half of the audit (audit.gd): buildable ground, scatter, landmarks and their feet, deposit
## dressing and how it gives way to machines and blueprints (scripts/world/deposit_dressing.gd), dry
## ice, the pond and a pump on it, the lander, the walk and the player's body. Measures first, then
## draws the map and the close-ups.

const Runner = preload("res://scenes/dev/audit/audit.gd")
const Geo = preload("res://tools/audit/audit_geo.gd")
const Field = preload("res://tools/world/world_field.gd")
const Placement = preload("res://scripts/views/placement.gd")
const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const LAYOUT_PATH: String = "res://tools/world/layout.json"
const BUILD_SCRIPT: String = "tools/world/build_world.gd"
const DRESSING_SCRIPT: String = "scripts/world/deposit_dressing.gd"

# Audit tolerances, not design numbers.
## A prop whose every vertex is this far above the ground floats.
const FLOAT_TOL: float = 0.02
## Rounding slack on the buried share against layout.json scatter max_buried.
const SINK_SLACK: float = 0.0005
## A prop taller than this with no collider is one the player walks through.
const KNEE: float = 0.3
## Slack over KNEE for the build's own measure of a stone's top, which differs by a few cm.
const KNEE_SLACK: float = 0.02
## Sim height against the drawn ground or the collider.
const GROUND_TOL: float = 0.01
## Collider surface against the mesh surface.
const COLLIDER_TOL: float = 0.15
## Paint samples per cell side for the ore patch edge.
const PAINT_SAMPLES: int = 4
## Two ore colours closer than this (CIE76 delta E) are hard to tell apart.
const COLOUR_DE: float = 20.0
## Share of a prop's visible vertices inside another before the pair counts as passing through.
const OVERLAP_SHARE: float = 0.15
## A piece that gave way although it stands farther than this from every held cell.
const GIVE_WAY_FAR: float = 0.6
## Scale share under which a piece counts as gone, and over which it counts as back.
const GONE: float = 0.01
const BACK: float = 0.99
## A landmark's foot: rock lower than FOOT_TOP over open ground counts as a gap under it; rock less
## than FOOT_THIN over open ground FOOT_DEPTH or more from where it meets the ground is a slit of
## daylight, the rock standing off the ground.
const FOOT_TOP: float = 2.0
const FOOT_DEPTH: float = 0.4
const FOOT_THIN: float = 0.3
const FOOT_STEP: float = 0.25
## Water levels drawn for the pump, as pond_level.
const POND_LEVELS: Array[float] = [0.0, 0.5, 1.0]
## A dropped pack's base this far off the terrain does not rest on it.
const PACK_REST_TOL: float = 0.02

var a: Runner
## Game.new_game swaps the sim, so this always reads the current one.
var sim: Sim:
	get:
		return Game.sim
var terrain: Geo.Terrain
var field: Field
var layout: Dictionary
var terrain_rid: RID
var boulder_body: StaticBody3D
var dressing: Node
var belt_top: float = 0.3
## Close-ups to draw: {label, eye, target, setup (Callable or null), finding}.
var shots: Array[Dictionary] = []
## Deposit item -> {rect, node, ground, groups, ...}.
var deposit_info: Dictionary = {}
var scatter_recs: Array[Dictionary] = []
## Dressing pieces near the build grid (see _index_pieces), and cell -> piece indices.
var pieces: Array[Dictionary] = []
var piece_cells: Dictionary = {}
## Per landmark: {name, at (foot point), centre, finding, text}.
var feet: Array[Dictionary] = []
var rims: Array[Dictionary] = []


func _init(runner: Runner) -> void:
	a = runner


func run() -> void:
	layout =JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH)) as Dictionary
	field = Field.new(layout)
	var b: Dictionary = layout["bounds"] as Dictionary
	var step: float = float(layout["grid_step"])
	terrain = Geo.Terrain.new()
	terrain.setup(float(b["x_min"]), float(b["z_min"]), step, roundi((float(b["x_max"]) - float(b["x_min"])) / step) + 1, roundi((float(b["z_max"]) - float(b["z_min"])) / step) + 1)
	var filled: int = terrain.read(a.basin.get_node("Terrain"))
	a.info("terrain grid %dx%d, %d vertices read from the chunk meshes" % [terrain.nx, terrain.nz, filled])
	terrain_rid = (a.basin.get_node("Terrain") as StaticBody3D).get_rid()
	boulder_body = a.basin.get_node("Scatter/BoulderBodies") as StaticBody3D
	dressing = a.basin.get_node_or_null(^"Dressing")
	var belt_ps: PackedScene = Placement.scene(&"belt_straight")
	if belt_ps != null:
		var belt: Node3D = belt_ps.instantiate() as Node3D
		belt_top = Geo.soup_of(belt, Transform3D.IDENTITY, ["Surface"]).box.end.y
		belt.free()
	a.info("belt body top %.3f m (dressing taller than this shows through a belt)" % belt_top)
	if dressing != null:
		a.info("dressing (%s): gives way within %.2f m of a held cell over %.2f s; %d pieces tracked" % [DRESSING_SCRIPT, float(dressing.get(&"clearance")), float(dressing.get(&"shrink_seconds")), int(dressing.call(&"piece_count"))])
	await a.physics_frames(3)
	_build_ground()
	_scatter()
	_landmarks()
	_deposits()
	_ore_colours()
	_dry_ice()
	_lander()
	_layout_sense()
	_player_body()
	_camera_near_dressing()
	await _pond()
	_index_pieces()
	await _gives_way()
	await _regrow_round_player()
	await _pack_on_cluster()
	await _aim_at_crystal()
	Game.new_game(Runner.FREE)
	await a.frames(3)
	if a.sheets_on:
		await _pictures()


# --- shared -------------------------------------------------------------------------------------

func _area_cells(area: StringName) -> Array[Vector2i]:
	var seen: Dictionary = {}
	var discs: Array[Dictionary] = []
	discs.append_array(Game.data.map.build)
	discs.append_array(Game.data.map.pond)
	for d: Dictionary in discs:
		var c: Vector2 = d["centre"]
		var r: float = float(d["radius"])
		for z: int in range(floori(c.y - r) - 1, ceili(c.y + r) + 1):
			for x: int in range(floori(c.x - r) - 1, ceili(c.x + r) + 1):
				var cell: Vector2i = Vector2i(x, z)
				if not seen.has(cell) and sim.world.area_at(cell) == area:
					seen[cell] = true
	var out: Array[Vector2i] = []
	for k: Variant in seen.keys():
		out.append(k as Vector2i)
	return out


## The terrain's own height at (x, z), under anything that stands on it, and the hits above it.
func _ground_under(x: float, z: float) -> Dictionary:
	var ex: Array[RID] = []
	var above: Array[Dictionary] = []
	for i: int in range(8):
		var hit: Dictionary = a.ray_down(x, z, 1, ex)
		if hit.is_empty():
			break
		if hit["rid"] == terrain_rid:
			return {"y": (hit["position"] as Vector3).y, "above": above}
		above.append(hit)
		ex.append(hit["rid"] as RID)
	return {"y": NAN, "above": above}


## True when `cs` is a dressing piece's shape: a deposit hull or a scatter stone's triangles, named
## <part>__<slot>__<lump>, which the dressing switches off while the piece gives way.
func _is_dressing_shape(cs: CollisionShape3D) -> bool:
	if cs == null or String(cs.name).get_slice_count("__") != 3:
		return false
	var body: Node = cs.get_parent()
	return body == boulder_body or String(body.name) == "Solid"


func _player_shape() -> CollisionShape3D:
	return a.player.get_node(^"CollisionShape3D") as CollisionShape3D


## Puts the player's feet at `foot` with no speed, then lets physics run `count` frames.
func _put_player(foot: Vector3, yaw: float, pitch: float, count: int) -> void:
	var p: CharacterBody3D = a.player
	p.velocity = Vector3.ZERO
	p.global_position = foot
	p.call(&"set_look", yaw, pitch)
	p.reset_physics_interpolation()
	await a.physics_frames(count)


## The player's capsule where the body stands now: what it overlaps, with the deepest overlap.
func _player_overlap() -> Dictionary:
	var cs: CollisionShape3D = _player_shape()
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.transform = cs.global_transform
	q.collision_mask = a.player.collision_mask
	q.exclude = [a.player.get_rid()]
	var res: Array[Dictionary] = a.space().intersect_shape(q, 8)
	var names: Array[String] = []
	var dressing_hit: bool = false
	for r: Dictionary in res:
		var sn: CollisionShape3D = Geo.shape_node(r)
		if _is_dressing_shape(sn):
			dressing_hit = true
		names.append(str(sn.name) if sn != null else str(r["collider"]))
	var depth: float = 0.0
	if not res.is_empty():
		var pts: Array[Vector3] = a.space().collide_shape(q, 16)
		for i: int in range(0, pts.size() - 1, 2):
			depth = maxf(depth, pts[i].distance_to(pts[i + 1]))
	return {"n": res.size(), "names": names, "dressing": dressing_hit, "depth": depth}


# --- buildable ground ---------------------------------------------------------------------------

func _build_ground() -> void:
	var cells: Array[Vector2i] = _area_cells(&"build")
	var corner_cache: Dictionary = {}
	var worst_mesh: float = 0.0
	var worst_mesh_at: Vector2i = Vector2i.ZERO
	var worst_col: float = 0.0
	var worst_col_at: Vector2i = Vector2i.ZERO
	var worst_mc: float = 0.0
	var worst_mc_at: Vector2i = Vector2i.ZERO
	var bad: int = 0
	var others: Dictionary = {}
	var dressing_cells: Dictionary = {}
	var slope_worst: float = 0.0
	var slope_at: Vector2i = Vector2i.ZERO
	for c: Vector2i in cells:
		var hs: float = sim.height_at(c)
		var cell_bad: bool = false
		var lo: float = INF
		var hi: float = -INF
		var pts: Array[Vector2] = [Vector2(c.x + 0.5, c.y + 0.5), Vector2(c.x, c.y), Vector2(c.x + 1, c.y), Vector2(c.x, c.y + 1), Vector2(c.x + 1, c.y + 1)]
		for i: int in range(pts.size()):
			var p: Vector2 = pts[i]
			var rec: Array = []
			if i > 0 and corner_cache.has(p):
				rec = corner_cache[p]
			else:
				var hm: float = terrain.height(p.x, p.y)
				var g: Dictionary = _ground_under(p.x, p.y)
				var whats: Array[String] = []
				for h: Dictionary in g["above"] as Array[Dictionary]:
					var sn: CollisionShape3D = Geo.shape_node(h)
					if _is_dressing_shape(sn):
						whats.append("dressing")
					else:
						whats.append(str((h["collider"] as Node).get_path()) if h["collider"] is Node else "body")
				rec = [hm, float(g["y"]), whats]
				if i > 0:
					corner_cache[p] = rec
			var hm2: float = float(rec[0])
			var hc2: float = float(rec[1])
			for w: String in rec[2] as Array[String]:
				if w == "dressing":
					dressing_cells[c] = true
				else:
					others[w] = int(others.get(w, 0)) + 1
			lo = minf(lo, hm2)
			hi = maxf(hi, hm2)
			var dm: float = absf(hm2 - hs)
			var dc: float = absf(hc2 - hs) if not is_nan(hc2) else 99.0
			var dmc: float = absf(hm2 - hc2) if not is_nan(hc2) else 99.0
			if dm > worst_mesh:
				worst_mesh = dm
				worst_mesh_at = c
			if dc > worst_col:
				worst_col = dc
				worst_col_at = c
			if dmc > worst_mc:
				worst_mc = dmc
				worst_mc_at = c
			if dm > GROUND_TOL or dc > GROUND_TOL:
				cell_bad = true
		if hi - lo > slope_worst:
			slope_worst = hi - lo
			slope_at = c
		if cell_bad:
			bad += 1
	var summary: String = "%d build cells: worst sim-vs-mesh %.3f m at %s, sim-vs-collider %.3f m at %s, mesh-vs-collider %.3f m at %s, steepest cell rise %.3f m at %s" % [cells.size(), worst_mesh, a.fmt_cell(worst_mesh_at), worst_col, a.fmt_cell(worst_col_at), worst_mc, a.fmt_cell(worst_mc_at), slope_worst, a.fmt_cell(slope_at)]
	if bad > 0:
		var at: Vector2i = worst_mesh_at if worst_mesh >= worst_col else worst_col_at
		a.add("ground_height", a.fmt_cell(at), "%d build cells where the ground is off the height the sim stands machines at" % bad, "worst %.3f m; %s" % [maxf(worst_mesh, worst_col), summary], Vector3(at.x + 0.5, 0.0, at.y + 0.5), "tools/world/layout.json, data/map.json", maxf(worst_mesh, worst_col) * 10.0, bad)
	else:
		a.note_clean("buildable ground (terrain collider, under any dressing): " + summary)
	a.info("%d build cells hold dressing hulls or stone colliders; the dressing must switch these off under anything built (measured in gives way)" % dressing_cells.size())
	if not others.is_empty():
		var names: Array[String] = []
		var n: int = 0
		for k: Variant in others.keys():
			names.append("%s x%d" % [str(k), int(others[k])])
			n += int(others[k])
		a.add("ground_blocked", "build cells", "colliders that do not give way stand in build cells", ", ".join(names), Vector3.INF, BUILD_SCRIPT, 5.0, n)
	else:
		a.note_clean("no collider but the terrain and dressing that gives way inside any build cell (rays at every centre and corner)")


# --- the pond -----------------------------------------------------------------------------------

## A water pump on every pond place: its base at the full waterline, every piece that reaches below
## the base down to the bed (water is painted on the bed, so a float that meets the bed meets the
## water at full), and no float wholly under the bed.
func _pond() -> void:
	var cells: Array[Vector2i] = _area_cells(&"pond")
	if cells.is_empty():
		return
	var pond: Dictionary = layout["pond"] as Dictionary
	var full: float = float(pond["full_height"])
	var depth: float = float(pond["depth"])
	var def: GameData.MachineDef = Game.data.machine(&"water_pump")
	var ps: PackedScene = Placement.scene(&"water_pump")
	if def == null or ps == null:
		a.info("pond: no water_pump scene or def")
		return
	var stamp: String = Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time("res://scenes/machines/water_pump.tscn") + int(Time.get_time_zone_from_system()["bias"]) * 60, true)
	var probe: Node3D = ps.instantiate() as Node3D
	var skip: Array[String] = ["Fx"]
	var local: Geo.Soup = Geo.soup_of(probe, Transform3D.IDENTITY, skip)
	probe.free()
	# The pump's separate pieces. Those that reach below its base stand in the water or on the bed;
	# those of them that also rise above the base are the floats, which the water must meet.
	var low_parts: Array[Dictionary] = []
	var part_txt: Array[String] = []
	for part: Dictionary in Geo.islands(local):
		var b: AABB = part["box"]
		if b.position.y >= -FLOAT_TOL:
			continue
		var floater: bool = b.end.y > FLOAT_TOL
		# Only the corners near the piece's bottom and at its top can be its lowest or highest over a bed.
		var pts: PackedVector3Array = PackedVector3Array()
		var seen: Dictionary = {}
		for p: Vector3 in (part["soup"] as Geo.Soup).tris:
			if p.y > b.position.y + 0.12 and p.y < b.end.y - 0.02:
				continue
			var key: Vector3i = Vector3i((p * 1000.0).round())
			if not seen.has(key):
				seen[key] = true
				pts.append(p)
		low_parts.append({"box": b, "float": floater, "pts": pts, "name": "%s %+.2f..%+.2f m at x %+.2f z %+.2f" % ["float" if floater else "part", b.position.y, b.end.y, b.get_center().x, b.get_center().z]})
		part_txt.append(str(low_parts[-1]["name"]))
	a.info("water_pump scene (modified %s): %.2f x %.2f x %.2f m, lowest point %+.2f m below its base; pieces below the base: %s" % [stamp, local.box.size.x, local.box.size.y, local.box.size.z, local.box.position.y, "; ".join(part_txt) if not part_txt.is_empty() else "none"])
	var pond_set: Dictionary = {}
	for c: Vector2i in cells:
		pond_set[c] = true
	var origins: Array[Vector2i] = []
	for c: Vector2i in cells:
		var ok: bool = true
		for fc: Vector2i in Grid.footprint(def.size, c, 0):
			if not pond_set.has(fc):
				ok = false
		if ok:
			origins.append(c)
	var base_err: float = 0.0
	var base_at: Vector2i = Vector2i.ZERO
	var bed_lo: float = INF
	var bed_hi: float = -INF
	var over_bed: float = 0.0
	# Per piece below the base: places where it stands off the bed (for a float, the painted water
	# then misses its side), places where a float is wholly under the bed, the worst of each.
	var hang_n: Array[int] = []
	var hang_max: Array[float] = []
	var hang_at: Array[Vector2i] = []
	var buried_n: Array[int] = []
	var into_bed: float = 0.0
	for i: int in range(low_parts.size()):
		hang_n.append(0)
		hang_max.append(0.0)
		hang_at.append(Vector2i.ZERO)
		buried_n.append(0)
	# Mutation check: --pond_lift=<m> raises every pump, which must then show as hanging.
	var lift: float = float(str(a.opts.get("pond_lift", "0")))
	for o: Vector2i in origins:
		var xf: Transform3D = Placement.entity_transform(sim, def, o, 0, 0)
		xf.origin.y += lift
		var fc: Vector2 = Placement.footprint_centre(def, o, 0)
		var bed: float = terrain.height(fc.x, fc.y)
		bed_lo = minf(bed_lo, bed)
		bed_hi = maxf(bed_hi, bed)
		over_bed = maxf(over_bed, xf.origin.y - bed)
		if absf(xf.origin.y - full) > base_err:
			base_err = absf(xf.origin.y - full)
			base_at = o
		for i: int in range(low_parts.size()):
			var lo_gap: float = INF
			var hi_gap: float = -INF
			for p: Vector3 in low_parts[i]["pts"] as PackedVector3Array:
				var w: Vector3 = xf * p
				var g: float = terrain.height(w.x, w.z)
				if is_nan(g):
					continue
				lo_gap = minf(lo_gap, w.y - g)
				hi_gap = maxf(hi_gap, w.y - g)
			into_bed = maxf(into_bed, -lo_gap)
			if lo_gap > FLOAT_TOL:
				hang_n[i] += 1
				if lo_gap > hang_max[i]:
					hang_max[i] = lo_gap
					hang_at[i] = o
			if bool(low_parts[i]["float"]) and hi_gap < -FLOAT_TOL:
				buried_n[i] += 1
	a.info("pond: pan %.2f m deep; %d pump places on %d pond cells; bed under the pump %+.2f to %+.2f m; base over the bed up to %.2f m; deepest piece goes %.2f m into the bed. The water is painted on the bed (shaders/terrain.gdshader), and at full it covers every pond cell" % [depth, origins.size(), cells.size(), bed_lo, bed_hi, over_bed, into_bed])
	var file: String = "scenes/machines/water_pump.tscn (modified %s)" % stamp
	if base_err > FLOAT_TOL:
		a.add("pond_pump", a.fmt_cell(base_at), "the pump's base is off the waterline height it stands at", "%.2f m off at worst" % base_err, Vector3(base_at.x + 1.0, full, base_at.y + 1.0), file, 4.0 + base_err * 4.0, origins.size())
	else:
		a.note_clean("pond: the pump's base stands at the full waterline (%.2f m) on all %d places" % [full, origins.size()])
	var floats_seen: int = 0
	var hang_finding: int = 0
	for i: int in range(low_parts.size()):
		var part: Dictionary = low_parts[i]
		var is_float: bool = bool(part["float"])
		if is_float:
			floats_seen += 1
		if hang_n[i] > 0:
			var h: Vector2i = hang_at[i]
			var what: String = "with the pond full the painted water does not reach this float: it stands over the water and the bed" if is_float else "this piece hangs in the air over the bed and the water painted on it"
			var f: Runner.Finding = a.add("pond_pump", "%s, %s" % [a.fmt_cell(h), str(part["name"])], what, "%d of %d places; worst %.2f m between its lowest point and the bed" % [hang_n[i], origins.size(), hang_max[i]], Vector3(h.x + 1.0, 0.0, h.y + 1.0), file, 5.0 + hang_max[i] * 3.0, hang_n[i])
			if hang_finding == 0:
				hang_finding = f.number
		elif buried_n[i] > 0:
			a.add("pond_pump", "%s" % str(part["name"]), "the float is wholly under the bed, so no water meets its side", "%d of %d places" % [buried_n[i], origins.size()], Vector3.INF, file, 3.0, buried_n[i])
		else:
			a.note_clean("pond: %s meets the bed on all %d places%s" % [str(part["name"]), origins.size(), ", so the painted water at full meets its side" if is_float else ""])
	if floats_seen == 0:
		a.add("pond_pump", "scenes/machines/water_pump.tscn", "no piece of the pump crosses its base height from below, so it has no float for the water to meet", "%d pieces below the base" % low_parts.size(), Vector3.INF, file, 4.0)
	if not a.sheets_on or origins.is_empty():
		return
	# One pump near the middle and one half way to the rim, at each level.
	var centre: Vector2 = (Game.data.map.pond[0] as Dictionary)["centre"]
	var radius: float = float((Game.data.map.pond[0] as Dictionary)["radius"])
	var best_c: Vector2i = origins[0]
	var best_m: Vector2i = origins[0]
	for o: Vector2i in origins:
		var oc: Vector2 = Vector2(o) + Vector2(1.0, 1.0)
		if oc.distance_to(centre) < (Vector2(best_c) + Vector2.ONE).distance_to(centre):
			best_c = o
		var want: Vector2 = centre + Vector2(radius * 0.6, 0.0)
		if oc.distance_to(want) < (Vector2(best_m) + Vector2.ONE).distance_to(want):
			best_m = o
	var second: String = "half way out"
	for i: int in range(low_parts.size()):
		if hang_n[i] > 0:
			best_m = hang_at[i]
			second = "#%d worst place" % hang_finding
			break
	Game.new_game(Runner.FREE)
	await a.frames(3)
	a.clear_stage()
	for o: Vector2i in [best_c, best_m]:
		var n: Node3D = ps.instantiate() as Node3D
		a.stage.add_child(n)
		n.global_transform = Placement.entity_transform(sim, def, o, 0, 0)
	var fig_at: Vector2 = Vector2(best_m) + Vector2(3.6, 1.0)
	a.figure(Vector3(fig_at.x, terrain.height(fig_at.x, fig_at.y), fig_at.y))
	var tiles: Array[Image] = []
	var look: Vector3 = Vector3((best_c.x + best_m.x) * 0.5 + 1.0, -0.1, (best_c.y + best_m.y) * 0.5 + 1.0)
	for li: int in range(POND_LEVELS.size()):
		AtmoGlobals.set_value(&"pond_level", POND_LEVELS[li])
		a.aim(look + Vector3(3.0, 3.0, 13.0), look, 50.0)
		tiles.append(await a.capture("pond level %.1f: pumps mid and %s" % [POND_LEVELS[li], second], 600, 400))
	for li: int in range(POND_LEVELS.size()):
		AtmoGlobals.set_value(&"pond_level", POND_LEVELS[li])
		var pc: Vector3 = Vector3(best_m.x + 1.0, -0.05, best_m.y + 1.0)
		a.aim(pc + Vector3(1.2, 0.35, 3.2), pc, 50.0)
		tiles.append(await a.capture("pump %s, from low down\npond level %.1f" % [second, POND_LEVELS[li]], 600, 400))
	AtmoGlobals.set_value(&"pond_level", 0.0)
	a.save_sheet("pond.png", tiles, 3)
	a.clear_stage()


# --- scatter ------------------------------------------------------------------------------------

func _zone(p: Vector3) -> String:
	var r: float = Vector2(p.x, p.z).length()
	if r < 135.0:
		return "crater"
	var rd: Vector4 = field.route_distance(p.x, p.z)
	if rd.x < rd.z + rd.w + 10.0:
		return "route"
	return "outer"


func _scatter() -> void:
	var scatter: Node = a.basin.get_node("Scatter")
	var shapes: Dictionary = {}
	var kinds: Dictionary = {}
	for n: Node in boulder_body.get_children():
		var cs: CollisionShape3D = n as CollisionShape3D
		if cs == null:
			continue
		shapes[String(cs.name)] = cs
		var k: String = cs.shape.get_class() if cs.shape != null else "none"
		kinds[k] = int(kinds.get(k, 0)) + 1
	var recs: Array[Dictionary] = []
	var tmp: PackedVector3Array = PackedVector3Array()
	for n: Node in scatter.get_children():
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null:
			continue
		var kind: String = String(mmi.name).get_slice("_", 0)
		var mm: MultiMesh = mmi.multimesh
		var verts: PackedVector3Array = Geo.mesh_verts(mm.mesh)
		tmp.resize(verts.size())
		var base: PackedFloat32Array = _base_of(mmi)
		for i: int in range(mm.instance_count):
			var xf: Transform3D = _base_xf(mmi, base, i)
			var lo: float = INF
			var hi: float = -INF
			var gap: float = INF
			var sum: Vector3 = Vector3.ZERO
			for k: int in range(verts.size()):
				var w: Vector3 = xf * verts[k]
				tmp[k] = w
				lo = minf(lo, w.y)
				hi = maxf(hi, w.y)
				var g: float = terrain.height(w.x, w.z)
				if not is_nan(g):
					gap = minf(gap, w.y - g)
				sum += w
			var c: Vector3 = sum / float(verts.size())
			var g0: float = terrain.height(c.x, c.z)
			if is_nan(g0):
				continue
			var rad: float = 0.0
			var bx: Vector2 = Vector2(INF, INF)
			var by: Vector2 = Vector2(-INF, -INF)
			for k: int in range(verts.size()):
				var w2: Vector3 = tmp[k]
				rad = maxf(rad, Vector2(w2.x - c.x, w2.z - c.z).length())
				if w2.y > g0 + 0.01:
					bx = Vector2(minf(bx.x, w2.x), minf(bx.y, w2.z))
					by = Vector2(maxf(by.x, w2.x), maxf(by.y, w2.z))
			var shape: CollisionShape3D = shapes.get("%s__%d__0" % [mmi.name, i]) as CollisionShape3D
			recs.append({"kind": kind, "xf": xf, "mesh": mm.mesh, "mmi": mmi, "slot": i, "c": Vector3(c.x, g0, c.z), "lo": lo, "hi": hi, "gap": gap,
				"vis": hi - g0, "buried": clampf((g0 - lo) / maxf(hi - lo, 0.001), 0.0, 1.0), "rad": rad, "shape": shape,
				"vis_lo": bx, "vis_hi": by, "zone": _zone(c)})
	var kind_txt: Array[String] = []
	for k: Variant in kinds.keys():
		kind_txt.append("%s %d" % [str(k), int(kinds[k])])
	a.info("scatter: %d instances, %d stone colliders (%s)" % [recs.size(), shapes.size(), ", ".join(kind_txt)])
	scatter_recs = recs
	_scatter_ground(recs)
	_scatter_colliders(recs)
	_scatter_overlaps(recs)
	_scatter_in_build(recs)


func _scatter_ground(recs: Array[Dictionary]) -> void:
	var float_n: Dictionary = {}
	var float_worst: Dictionary = {}
	var sink_n: Dictionary = {}
	var sink_worst: Dictionary = {}
	var full_n: Dictionary = {}
	var total: Dictionary = {}
	var deepest: Dictionary = {}
	# Bedding up to this share of a stone's height is intended (tools/world/layout.json).
	var max_buried: Dictionary = (layout["scatter"] as Dictionary).get("max_buried", {})
	for r: Dictionary in recs:
		var key: String = "%s/%s" % [str(r["kind"]), str(r["zone"])]
		total[key] = int(total.get(key, 0)) + 1
		var limit: float = float(max_buried.get(str(r["kind"]), 1.0 / 3.0))
		var gap: float = float(r["gap"])
		if gap > FLOAT_TOL:
			float_n[key] = int(float_n.get(key, 0)) + 1
			var fw: Dictionary = float_worst.get(key, {})
			if fw.is_empty() or gap > float(fw["gap"]):
				float_worst[key] = r
		var buried: float = float(r["buried"])
		if float(r["vis"]) <= 0.0:
			full_n[key] = int(full_n.get(key, 0)) + 1
		deepest[key] = maxf(float(deepest.get(key, 0.0)), buried)
		if buried > limit + SINK_SLACK:
			sink_n[key] = int(sink_n.get(key, 0)) + 1
			var sw: Dictionary = sink_worst.get(key, {})
			if sw.is_empty() or buried > float(sw["buried"]):
				sink_worst[key] = r
	var keys: Array = total.keys()
	keys.sort()
	for k: Variant in keys:
		var key: String = str(k)
		var zone_w: float = 3.0 if key.ends_with("crater") else (2.0 if key.ends_with("route") else 0.5)
		if float_n.has(key):
			var w: Dictionary = float_worst[key]
			var c: Vector3 = w["c"]
			var f: Runner.Finding = a.add("prop_floating", "Basin/Scatter %s near (%.1f, %.1f)" % [key, c.x, c.z], "%s instances with every vertex above the drawn ground" % key.get_slice("/", 0),
				"%d of %d float; worst gap %.3f m" % [int(float_n[key]), int(total[key]), float(w["gap"])], c, BUILD_SCRIPT + " (_bed, _rock_xf)", float(w["gap"]) * 20.0 * zone_w, int(float_n[key]))
			if key.ends_with("crater") or key.ends_with("route"):
				shots.append({"label": "#%d floating %s, gap %.2f m" % [f.number, key.get_slice("/", 0), float(w["gap"])], "eye": c + Vector3(float(w["rad"]) * 3.0 + 1.5, float(w["vis"]) * 0.6 + 0.4, float(w["rad"]) * 2.0 + 1.0), "target": c + Vector3(0.0, float(w["vis"]) * 0.3, 0.0), "setup": Callable(), "finding": f.number})
		else:
			a.note_clean("%s: %d instances, none floats more than %.0f cm" % [key, int(total[key]), FLOAT_TOL * 100.0])
		var kind_limit: float = float(max_buried.get(key.get_slice("/", 0), 1.0 / 3.0))
		if sink_n.has(key):
			var w2: Dictionary = sink_worst[key]
			var c2: Vector3 = w2["c"]
			var fs: Runner.Finding = a.add("prop_sunk", "Basin/Scatter %s near (%.1f, %.1f)" % [key, c2.x, c2.z], "%s instances buried past the %.0f%% of their height that layout.json scatter max_buried allows" % [key.get_slice("/", 0), kind_limit * 100.0],
				"%d of %d over it, %d wholly under the ground; worst %.1f%% buried" % [int(sink_n[key]), int(total[key]), int(full_n.get(key, 0)), float(w2["buried"]) * 100.0], c2, BUILD_SCRIPT + " (_rock_xf sink, _bed max_buried)", float(int(sink_n[key])) / float(int(total[key])) * zone_w * 0.6, int(sink_n[key]))
			if key.ends_with("crater") or key.ends_with("route"):
				var size: float = maxf(float(w2["rad"]), float(w2["hi"]) - float(w2["lo"]))
				var d: float = size * 2.2 + 1.2
				var fig_at: Vector3 = c2 + Vector3(float(w2["rad"]) + 0.6, 0.0, -0.6)
				shots.append({"label": "#%d %s %.0f%% buried, as drawn" % [fs.number, key, float(w2["buried"]) * 100.0], "eye": c2 + Vector3(d, d * 0.45 + 0.3, d * 0.7), "target": c2 + Vector3(0.0, size * 0.15, 0.0), "setup": _stage_figure.bind(fig_at), "finding": fs.number})
				shots.append({"label": "#%d the same, yellow = whole stone" % fs.number, "eye": c2 + Vector3(d, d * 0.45 + 0.3, d * 0.7), "target": c2 + Vector3(0.0, size * 0.15, 0.0), "setup": _stage_ghost.bind(w2["mesh"] as Mesh, w2["xf"] as Transform3D, fig_at), "finding": fs.number, "order": 1})
		else:
			a.note_clean("%s: %d instances, none buried past %.0f%% of its height (deepest %.1f%%)" % [key, int(total[key]), kind_limit * 100.0, float(deepest.get(key, 0.0)) * 100.0])


## Stones tall enough to walk into need a collider, and the collider must follow the rock: rays
## from eight sides at knee and chest height against the drawn mesh and the shape's own triangles,
## and one physics ray per stone to show the shape is live.
func _scatter_colliders(recs: Array[Dictionary]) -> void:
	var walk: Dictionary = {}
	var walk_worst: Dictionary = {}
	var clip_worst: float = 0.0
	var clip_rec: Dictionary = {}
	var air_worst: float = 0.0
	var air_rec: Dictionary = {}
	var clip_n: int = 0
	var air_n: int = 0
	var clip_near: int = 0
	var air_near: int = 0
	var checked: int = 0
	var live_miss: int = 0
	var live_at: Vector3 = Vector3.ZERO
	var hidden_n: int = 0
	var not_trimesh: int = 0
	var space: PhysicsDirectSpaceState3D = a.space()
	for r: Dictionary in recs:
		var vis: float = float(r["vis"])
		var cs: CollisionShape3D = r["shape"]
		if cs == null:
			if vis > KNEE + KNEE_SLACK:
				var key: String = "%s/%s" % [str(r["kind"]), str(r["zone"])]
				walk[key] = int(walk.get(key, 0)) + 1
				var ww: Dictionary = walk_worst.get(key, {})
				if ww.is_empty() or vis > float(ww["vis"]):
					walk_worst[key] = r
			continue
		var cps: ConcavePolygonShape3D = cs.shape as ConcavePolygonShape3D
		if cps == null:
			not_trimesh += 1
			continue
		checked += 1
		var col: Geo.Soup = Geo.Soup.new()
		col.add(cps.get_faces(), cs.global_transform)
		var soup: Geo.Soup = Geo.Soup.new()
		soup.add(Geo.mesh_tris(r["mesh"] as Mesh), r["xf"] as Transform3D)
		var c: Vector3 = r["c"]
		var rad: float = float(r["rad"])
		var rec_clip: float = 0.0
		var rec_air: float = 0.0
		for hy: float in [0.15, 0.4, 1.0]:
			if hy > vis - 0.05:
				continue
			var y: float = c.y + hy
			for k: int in range(8):
				var dir: Vector3 = Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
				var from: Vector3 = Vector3(c.x, y, c.z) + dir * (rad + 2.0)
				var d_mesh: float = Geo.ray_hit(soup, from, -dir)
				var d_col: float = Geo.ray_hit(col, from, -dir)
				if is_inf(d_mesh) and is_inf(d_col):
					continue
				# On a slope the ray can run under the ground, where neither surface can be met.
				var first: Vector3 = from - dir * minf(d_mesh, d_col)
				var g_first: float = terrain.height(first.x, first.z)
				if is_nan(g_first) or first.y < g_first + 0.02 or from.y < terrain.height(from.x, from.z):
					continue
				if is_inf(d_col):
					rec_clip = maxf(rec_clip, rad + 2.0 - d_mesh)
				elif is_inf(d_mesh):
					rec_air = maxf(rec_air, rad + 2.0 - d_col)
				else:
					rec_clip = maxf(rec_clip, d_col - d_mesh)
					rec_air = maxf(rec_air, d_mesh - d_col)
		# A short physics ray across the shape's own surface shows the shape is live there.
		var ly: float = c.y + minf(vis * 0.5, 1.0)
		var lf: Vector3 = Vector3(c.x + rad + 2.0, ly, c.z)
		var d_own: float = Geo.ray_hit(col, lf, Vector3.LEFT)
		if cs.disabled:
			hidden_n += 1
		elif not is_inf(d_own):
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(lf + Vector3.LEFT * (d_own - 0.05), lf + Vector3.LEFT * (d_own + 0.05), 1)
			q.exclude = [terrain_rid]
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty() or Geo.shape_node(hit) != cs:
				live_miss += 1
				live_at = c
		var near: bool = str(r["zone"]) != "outer"
		if rec_clip > COLLIDER_TOL:
			clip_n += 1
			if near:
				clip_near += 1
		if rec_air > COLLIDER_TOL:
			air_n += 1
			if near:
				air_near += 1
		var rec_is_near: bool = str(clip_rec.get("zone", "outer")) != "outer"
		if rec_clip > COLLIDER_TOL and ((near and not rec_is_near) or (near == rec_is_near and rec_clip > clip_worst)):
			clip_worst = rec_clip
			clip_rec = r
		if rec_air > air_worst:
			air_worst = rec_air
			air_rec = r
	var keys: Array = walk.keys()
	keys.sort()
	for k: Variant in keys:
		var key: String = str(k)
		var w: Dictionary = walk_worst[key]
		var c2: Vector3 = w["c"]
		var zone_w: float = 3.0 if key.ends_with("crater") else (2.0 if key.ends_with("route") else 0.3)
		var f: Runner.Finding = a.add("prop_no_collider", "Basin/Scatter %s near (%.1f, %.1f)" % [key, c2.x, c2.z], "%s taller than %.2f m with no collider: the player walks through them" % [key.get_slice("/", 0), KNEE + KNEE_SLACK],
			"%d instances; tallest %.2f m above the ground" % [int(walk[key]), float(w["vis"])], c2, BUILD_SCRIPT + " (_scatter_one gives triangles only above solid_above)", float(w["vis"]) * zone_w, int(walk[key]))
		if key.ends_with("crater") or key.ends_with("route"):
			shots.append({"label": "#%d %s %.2f m tall, no collider" % [f.number, key.get_slice("/", 0), float(w["vis"])], "eye": c2 + Vector3(float(w["rad"]) + 3.0, 1.4, float(w["rad"]) + 2.0), "target": c2 + Vector3(0.0, float(w["vis"]) * 0.4, 0.0), "setup": _stage_figure.bind(c2 + Vector3(float(w["rad"]) + 0.5, 0.0, 0.0)), "finding": f.number})
	if walk.is_empty():
		a.note_clean("every scatter stone taller than %.2f m has a collider" % (KNEE + KNEE_SLACK))
	a.info("scatter colliders: %d trimesh shapes checked against their rock, %d shapes not trimesh, %d switched off beside the lander" % [checked, not_trimesh, hidden_n])
	if checked > 0:
		var where: Vector3 = clip_rec.get("c", Vector3.ZERO)
		if clip_n > 0:
			var f2: Runner.Finding = a.add("collider_clip", "Basin/Scatter/BoulderBodies near (%.1f, %.1f)" % [where.x, where.z], "stone colliders sit inside the rock, so the player's body enters the rock before it stops",
				"%d of %d stones over %.2f m, %d of them in the crater or on the route; worst shown %.2f m" % [clip_n, checked, COLLIDER_TOL, clip_near, clip_worst], where, BUILD_SCRIPT + " (_scatter_one keeps triangles over the ground)", clip_worst * (2.0 if clip_near > 0 else 0.5), clip_n)
			shots.append({"label": "#%d stone collider %.2f m inside the rock (green)" % [f2.number, clip_worst], "eye": where + Vector3(float(clip_rec["rad"]) + 3.0, 1.6, 2.0), "target": where + Vector3(0.0, 0.5, 0.0), "setup": _stage_shape.bind(clip_rec["shape"] as CollisionShape3D), "finding": f2.number})
		var where2: Vector3 = air_rec.get("c", Vector3.ZERO)
		if air_n > 0:
			a.add("collider_air", "Basin/Scatter/BoulderBodies near (%.1f, %.1f)" % [where2.x, where2.z], "stone colliders reach past the rock, so the player stops in the air",
				"%d of %d stones over %.2f m, %d of them in the crater or on the route; worst %.2f m" % [air_n, checked, COLLIDER_TOL, air_near, air_worst], where2, BUILD_SCRIPT, air_worst * (1.0 if air_near > 0 else 0.3), air_n)
		if clip_n == 0 and air_n == 0:
			a.note_clean("stone colliders within %.2f m of the rock on all %d solid stones (worst inside %.2f m, worst out %.2f m)" % [COLLIDER_TOL, checked, clip_worst, air_worst])
		if live_miss > 0:
			a.add("collider_dead", "Basin/Scatter/BoulderBodies near (%.1f, %.1f)" % [live_at.x, live_at.z], "a physics ray at the stone meets no collider or another stone's, so the shape is not live where its rock is", "%d of %d stones" % [live_miss, checked], live_at, BUILD_SCRIPT, 2.0, live_miss)
		else:
			a.note_clean("a physics ray meets each of the %d solid stones' own shape (%d switched off beside the lander)" % [checked - hidden_n, hidden_n])


func _stage_figure(at: Vector3) -> void:
	var gy: float = terrain.height(at.x, at.z)
	a.figure(Vector3(at.x, gy if not is_nan(gy) else at.y, at.z))


## The whole of a scatter stone drawn see-through over the ground, with a figure beside it.
func _stage_ghost(mesh: Mesh, xf: Transform3D, fig_at: Vector3) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = a.unlit(Color(1.0, 0.85, 0.2, 0.3))
	a.stage.add_child(mi)
	mi.global_transform = xf
	_stage_figure(fig_at)


## A collision shape's triangles drawn in see-through green, hidden where they sit inside the rock.
func _stage_shape(cs: CollisionShape3D) -> void:
	if cs == null:
		return
	var faces: PackedVector3Array = PackedVector3Array()
	var cps: ConcavePolygonShape3D = cs.shape as ConcavePolygonShape3D
	if cps != null:
		faces = cps.get_faces()
	if faces.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.2, 1.0, 0.4, 0.4)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	a.stage.add_child(mi)
	mi.global_transform = cs.global_transform


func _scatter_overlaps(recs: Array[Dictionary]) -> void:
	var near: Array[int] = []
	for i: int in range(recs.size()):
		var r: Dictionary = recs[i]
		if str(r["kind"]) != "pebble" and str(r["zone"]) != "outer":
			near.append(i)
	var grid: Dictionary = {}
	for i: int in near:
		var c: Vector3 = recs[i]["c"]
		var key: Vector2i = Vector2i(floori(c.x / 4.0), floori(c.z / 4.0))
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		var list: PackedInt32Array = grid[key]
		list.append(i)
		grid[key] = list
	var soups: Dictionary = {}
	var pairs: int = 0
	var hidden: int = 0
	var worst: float = 0.0
	var worst_share: float = 0.0
	var worst_rad: float = 1.0
	var worst_at: Vector3 = Vector3.ZERO
	for i: int in near:
		var ri: Dictionary = recs[i]
		var ci: Vector3 = ri["c"]
		var key: Vector2i = Vector2i(floori(ci.x / 4.0), floori(ci.z / 4.0))
		for dz: int in range(-2, 3):
			for dx: int in range(-2, 3):
				var cand: PackedInt32Array = grid.get(key + Vector2i(dx, dz), PackedInt32Array())
				for j: int in cand:
					if j <= i:
						continue
					var rj: Dictionary = recs[j]
					var cj: Vector3 = rj["c"]
					if Vector2(ci.x - cj.x, ci.z - cj.z).length() > float(ri["rad"]) + float(rj["rad"]):
						continue
					var small: Dictionary = ri if float(ri["rad"]) < float(rj["rad"]) else rj
					var big_i: int = j if small == ri else i
					var big: Dictionary = recs[big_i]
					if not soups.has(big_i):
						var s: Geo.Soup = Geo.Soup.new()
						s.add(Geo.mesh_tris(big["mesh"] as Mesh), big["xf"] as Transform3D)
						soups[big_i] = s
					var soup: Geo.Soup = soups[big_i]
					var verts: PackedVector3Array = Geo.mesh_verts(small["mesh"] as Mesh)
					var sx: Transform3D = small["xf"]
					var g: float = (small["c"] as Vector3).y
					var seen: int = 0
					var inn: int = 0
					for v: Vector3 in verts:
						var w: Vector3 = sx * v
						if w.y < g + 0.02 or not soup.box.has_point(w):
							if w.y >= g + 0.02:
								seen += 1
							continue
						seen += 1
						if Geo.inside(soup, w):
							inn += 1
					if seen == 0:
						continue
					var share: float = float(inn) / float(seen)
					if share > 0.9:
						hidden += 1
					elif share > OVERLAP_SHARE:
						pairs += 1
						var vis_small: float = float(small["vis"])
						if vis_small > worst:
							worst = vis_small
							worst_share = share
							worst_at = small["c"]
							worst_rad = float(small["rad"]) + float(big["rad"])
	if pairs > 0:
		var f: Runner.Finding = a.add("prop_overlap", "Basin/Scatter near (%.1f, %.1f)" % [worst_at.x, worst_at.z], "rocks and boulders in the crater and along the route pass part way through one another",
			"%d pairs with %.0f to 90%% of the smaller rock's visible corners inside the larger (%d more wholly hidden); shown pair: a %.2f m rock %.0f%% inside" % [pairs, OVERLAP_SHARE * 100.0, hidden, worst, worst_share * 100.0], worst_at, BUILD_SCRIPT + " (_crowded spacing test)", 1.5 + worst, pairs)
		var d: float = worst_rad * 1.6 + 2.0
		shots.append({"label": "#%d small rock %.0f%% inside a bigger one" % [f.number, worst_share * 100.0], "eye": worst_at + Vector3(d, d * 0.5 + 0.5, d * 0.6), "target": worst_at + Vector3(0.0, worst * 0.4, 0.0), "setup": Callable(), "finding": f.number})
	else:
		a.note_clean("no rock passes through another in the crater or along the route (%d rocks tested, %d wholly hidden in another)" % [near.size(), hidden])


func _scatter_in_build(recs: Array[Dictionary]) -> void:
	var count: int = 0
	var tallest: float = 0.0
	var kinds: Dictionary = {}
	for r: Dictionary in recs:
		var lo: Vector2 = r["vis_lo"]
		var hi: Vector2 = r["vis_hi"]
		if is_inf(lo.x):
			continue
		var in_build: bool = false
		for z: int in range(floori(lo.y), floori(hi.y) + 1):
			for x: int in range(floori(lo.x), floori(hi.x) + 1):
				var area: StringName = sim.world.area_at(Vector2i(x, z))
				if area == &"build" or area == &"pond":
					in_build = true
		if not in_build:
			continue
		count += 1
		kinds[str(r["kind"])] = int(kinds.get(str(r["kind"]), 0)) + 1
		tallest = maxf(tallest, float(r["vis"]))
	var parts: Array[String] = []
	for k: Variant in kinds.keys():
		parts.append("%s %d" % [str(k), int(kinds[k])])
	a.info("scatter on build and pond cells: %d stones (%s), tallest %.2f m; each must give way under anything built (measured in gives way)" % [count, ", ".join(parts), tallest])


# --- landmarks ----------------------------------------------------------------------------------

func _landmarks() -> void:
	var group: Node = a.basin.get_node("Landmarks")
	var space: PhysicsDirectSpaceState3D = a.space()
	# Mutation check for the foot measure: --lift=<landmark>:<metres> raises one rock before measuring.
	var lift: PackedStringArray = str(a.opts.get("lift", "")).split(":")
	if lift.size() == 2 and group.has_node(NodePath(lift[0])):
		var lifted: Node3D = group.get_node(NodePath(lift[0])) as Node3D
		lifted.global_position.y += lift[1].to_float()
		a.info("mutation: %s raised %.2f m" % [lift[0], lift[1].to_float()])
	for n: Node in group.get_children():
		var body: StaticBody3D = n as StaticBody3D
		if body == null:
			continue
		var mesh_node: MeshInstance3D = body.get_node_or_null(^"Mesh") as MeshInstance3D
		if mesh_node == null:
			continue
		var soup: Geo.Soup = Geo.soup_of(mesh_node, mesh_node.global_transform)
		var shape_kinds: Array[String] = []
		var legs: Array[Vector3] = []
		for c: Node in body.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs != null:
				shape_kinds.append(cs.shape.get_class() if cs.shape != null else "none")
				legs.append(cs.global_position)
		# Collider against mesh at the player's height, from every side, toward each base.
		var bases: Array[Vector3] = []
		if String(body.name) == "arch":
			for p: Vector3 in legs:
				bases.append(Vector3(p.x, terrain.height(p.x, p.z), p.z))
		else:
			var bp: Vector3 = body.global_position
			bases.append(Vector3(bp.x, terrain.height(bp.x, bp.z), bp.z))
		var lim: float = maxf(soup.box.size.x, soup.box.size.z)
		var worst_clip: float = 0.0
		var worst_air: float = 0.0
		var clip_at: Vector3 = Vector3.ZERO
		var air_at: Vector3 = Vector3.ZERO
		var rays: int = 0
		for base: Vector3 in bases:
			var reach: float = lim + 10.0
			for hy: float in [0.5, 1.0, 1.6]:
				var y: float = base.y + hy
				var slab: AABB = AABB(Vector3(base.x - reach, y - 0.3, base.z - reach), Vector3(reach * 2.0, 0.6, reach * 2.0))
				var cand: PackedInt32Array = soup.within(slab)
				for k: int in range(24):
					var dir: Vector3 = Vector3(cos(TAU * k / 24.0), 0.0, sin(TAU * k / 24.0))
					var from: Vector3 = Vector3(base.x, y, base.z) + dir * reach
					var d_mesh: float = Geo.ray_hit(soup, from, -dir, cand)
					var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from - dir * reach * 2.0, 1)
					q.exclude = [terrain_rid, boulder_body.get_rid()]
					var hit: Dictionary = space.intersect_ray(q)
					var d_col: float = INF
					if not hit.is_empty() and hit["collider"] == body:
						d_col = from.distance_to(hit["position"] as Vector3)
					if is_inf(d_mesh) or is_inf(d_col):
						continue
					rays += 1
					if d_col - d_mesh > worst_clip:
						worst_clip = d_col - d_mesh
						clip_at = from - dir * d_mesh
					if d_mesh - d_col > worst_air:
						worst_air = d_mesh - d_col
						air_at = from - dir * d_col
		var near_w: float = 2.0 if clip_at.length() < 200.0 else 0.8
		if worst_clip > COLLIDER_TOL:
			a.add("collider_clip", "Basin/Landmarks/%s" % body.name, "the collider sits inside the rock face, so the player walks into the rock", "worst %.2f m at (%.1f, %.1f, %.1f) over %d rays" % [worst_clip, clip_at.x, clip_at.y, clip_at.z, rays], clip_at, BUILD_SCRIPT + " (_build_landmark_meshes)", worst_clip * near_w)
		if worst_air > COLLIDER_TOL:
			a.add("collider_air", "Basin/Landmarks/%s" % body.name, "the collider reaches past the rock face, so the player stops in the air", "worst %.2f m at (%.1f, %.1f, %.1f) over %d rays" % [worst_air, air_at.x, air_at.y, air_at.z, rays], air_at, BUILD_SCRIPT + " (_build_landmark_meshes)", worst_air * 1.5)
		if worst_clip <= COLLIDER_TOL and worst_air <= COLLIDER_TOL:
			a.note_clean("landmark %s: collider (%s) within %.2f m of the rock on %d rays (inside %.3f m, out %.3f m)" % [body.name, ", ".join(shape_kinds), COLLIDER_TOL, rays, worst_clip, worst_air])
		_foot(body, soup)


## Looks under a landmark's foot on a 0.25 m grid: where rock stands low over open ground, how far in
## under the rock that gap reaches from open air.
## The open bottom edge of a rock shell: edges used by one triangle only, sampled every 0.1 m against
## the ground. Above the ground, the player sees into the hollow rock.
func _open_rim(body: StaticBody3D, soup: Geo.Soup) -> void:
	var uses: Dictionary = {}
	var ends: Dictionary = {}
	for t: int in range(soup.count()):
		for e: int in range(3):
			var p: Vector3 = soup.tris[t * 3 + e]
			var q: Vector3 = soup.tris[t * 3 + (e + 1) % 3]
			var ka: Vector3 = p.snapped(Vector3.ONE * 0.001)
			var kb: Vector3 = q.snapped(Vector3.ONE * 0.001)
			var key: String = ("%s|%s" % [ka, kb]) if str(ka) < str(kb) else ("%s|%s" % [kb, ka])
			uses[key] = int(uses.get(key, 0)) + 1
			ends[key] = PackedVector3Array([p, q])
	var rim_len: float = 0.0
	var above_len: float = 0.0
	var worst: float = -INF
	var worst_at: Vector3 = Vector3.ZERO
	var deep: float = INF
	for key: String in uses:
		if int(uses[key]) != 1:
			continue
		var pq: PackedVector3Array = ends[key]
		var length: float = pq[0].distance_to(pq[1])
		rim_len += length
		var n: int = maxi(1, ceili(length / 0.1))
		for s: int in range(n + 1):
			var p: Vector3 = pq[0].lerp(pq[1], float(s) / float(n))
			var g: float = terrain.height(p.x, p.z)
			if is_nan(g):
				continue
			var over: float = p.y - g
			deep = minf(deep, over)
			if over > worst:
				worst = over
				worst_at = Vector3(p.x, g, p.z)
			if over > FLOAT_TOL and s < n:
				above_len += length / float(n)
	if rim_len <= 0.0:
		a.info("landmark %s: the mesh is closed, no open edge" % body.name)
		return
	a.info("landmark %s open bottom edge: %.1f m long, from %.2f m under the ground to %.2f m over it" % [body.name, rim_len, -deep, worst])
	if worst > FLOAT_TOL:
		var f: Runner.Finding = a.add("prop_floating", "Basin/Landmarks/%s" % body.name, "the rock is an open shell and its bottom edge shows above the ground, so the player can see into it", "%.1f m of the %.1f m edge over the ground by more than %.2f m; worst %.2f m at (%.1f, %.1f)" % [above_len, rim_len, FLOAT_TOL, worst, worst_at.x, worst_at.z], worst_at, BUILD_SCRIPT + " (_build_landmark_meshes sink)", 2.0 + above_len, 1)
		rims.append({"name": String(body.name), "at": worst_at, "gap": worst, "finding": f.number})
	else:
		a.note_clean("landmark %s: the open bottom edge stays under the ground all round (%.1f m of edge, shallowest %.2f m under)" % [body.name, rim_len, -worst])


func _foot(body: StaticBody3D, soup: Geo.Soup) -> void:
	_open_rim(body, soup)
	soup.bucket(1.0)
	var box: AABB = soup.box
	var x0: float = box.position.x - 1.0
	var z0: float = box.position.z - 1.0
	var nx: int = ceili((box.size.x + 2.0) / FOOT_STEP)
	var nz: int = ceili((box.size.z + 2.0) / FOOT_STEP)
	# 0 open, 1 rock down to the ground, 2 rock low over open ground.
	var state: PackedByteArray = PackedByteArray()
	state.resize(nx * nz)
	var gap_h: PackedFloat32Array = PackedFloat32Array()
	gap_h.resize(nx * nz)
	var ground: PackedFloat32Array = PackedFloat32Array()
	ground.resize(nx * nz)
	var low_contact: Vector3 = Vector3(0.0, INF, 0.0)
	var contacts: int = 0
	for j: int in range(nz):
		for i: int in range(nx):
			var k: int = j * nx + i
			var x: float = x0 + (float(i) + 0.5) * FOOT_STEP
			var z: float = z0 + (float(j) + 0.5) * FOOT_STEP
			var g: float = terrain.height(x, z)
			ground[k] = g
			if is_nan(g) or g > box.end.y:
				continue
			var col: Vector2 = soup.column(x, z, g + 0.03)
			if col.y > 0.5:
				state[k] = 1
				contacts += 1
				if g < low_contact.y:
					low_contact = Vector3(x, g, z)
			elif col.x - g < FOOT_TOP:
				state[k] = 2
				gap_h[k] = col.x - g
	# Steps in from open air and out from where the rock meets the ground, through gap samples only.
	# Air enters a gap only where the open ground beside it lies below the rock's underside and is no
	# steeper than 45 degrees; otherwise the gap is a crack between the rock and a bank, not a mouth
	# under the foot.
	var air_state: PackedByteArray = state.duplicate()
	for k: int in range(nx * nz):
		if state[k] != 0 or is_nan(ground[k]):
			continue
		var i: int = k % nx
		var j: int = k / nx
		var beside: bool = false
		var mouth: bool = false
		var steep: bool = false
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni: int = i + d.x
			var nj: int = j + d.y
			if ni < 0 or nj < 0 or ni >= nx or nj >= nz:
				continue
			var nk: int = nj * nx + ni
			if state[nk] == 0 and not is_nan(ground[nk]) and absf(ground[nk] - ground[k]) > FOOT_STEP:
				steep = true
			if state[nk] != 2:
				continue
			beside = true
			if ground[k] < ground[nk] + gap_h[nk]:
				mouth = true
		if beside and (steep or not mouth):
			air_state[k] = 3
	# Nor does it climb a cliff: past 45 degrees the gap is a ledge under an overhang.
	var from_air: PackedInt32Array = _spread(air_state, nx, nz, 0, ground, FOOT_STEP)
	var from_contact: PackedInt32Array = _spread(state, nx, nz, 1)
	# An undercut rises as it goes in from the contact line; a foot that stands off the ground keeps
	# a thin slit far in from it.
	var gaps: int = 0
	var slit: int = 0
	var slit_in: float = 0.0
	var slit_h: float = 0.0
	var slit_k: int = -1
	var over_in: float = 0.0
	var over_h: float = 0.0
	for k: int in range(nx * nz):
		if state[k] != 2:
			continue
		gaps += 1
		var air_in: float = float(maxi(from_air[k], 0)) * FOOT_STEP
		if air_in > over_in:
			over_in = air_in
			over_h = gap_h[k]
		var off_contact: float = float(from_contact[k]) * FOOT_STEP if from_contact[k] >= 0 else INF
		if from_air[k] >= 0 and gap_h[k] < FOOT_THIN and off_contact >= FOOT_DEPTH:
			slit += 1
			if off_contact > slit_in or (is_inf(off_contact) and slit_k < 0):
				slit_in = off_contact
				slit_h = gap_h[k]
				slit_k = k
	if contacts == 0:
		a.add("prop_floating", "Basin/Landmarks/%s" % body.name, "no part of the rock reaches the ground", "%d samples under low rock" % gaps, body.global_position, BUILD_SCRIPT, 8.0)
		return
	# The downhill edge of the foot: the lowest contact sample beside open ground or a gap.
	var edge: Vector3 = Vector3(0.0, INF, 0.0)
	for k: int in range(nx * nz):
		if state[k] != 1 or ground[k] >= edge.y:
			continue
		var i: int = k % nx
		var j: int = k / nx
		var open: bool = false
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni: int = i + d.x
			var nj: int = j + d.y
			if ni >= 0 and nj >= 0 and ni < nx and nj < nz and state[nj * nx + ni] != 1:
				open = true
		if open:
			edge = Vector3(x0 + (float(i) + 0.5) * FOOT_STEP, ground[k], z0 + (float(j) + 0.5) * FOOT_STEP)
	var centre: Vector3 = Vector3(body.global_position.x, 0.0, body.global_position.z)
	if String(body.name) == "arch":
		centre = Vector3(box.get_center().x, 0.0, box.get_center().z)
	var text: String = "foot: %d contact samples; rock under %.1f m over open ground on %.1f m2; deepest undercut %.2f m in from open air with %.2f m of headroom there; %.2f m2 of slit under %.2f m tall and %.2f m or more from the contact line" % [contacts, FOOT_TOP, float(gaps) * FOOT_STEP * FOOT_STEP, over_in, over_h, float(slit) * FOOT_STEP * FOOT_STEP, FOOT_THIN, FOOT_DEPTH]
	a.info("landmark %s %s" % [body.name, text])
	var entry: Dictionary = {"name": String(body.name), "centre": centre, "finding": 0, "gap": 0.0, "text": "undercut %.2f m in, no slit" % over_in}
	if slit_k >= 0:
		var at: Vector3 = Vector3(x0 + (float(slit_k % nx) + 0.5) * FOOT_STEP, ground[slit_k], z0 + (float(slit_k / nx) + 0.5) * FOOT_STEP)
		var near: bool = Vector2(at.x, at.z).length() < 260.0
		var f: Runner.Finding = a.add("prop_floating", "Basin/Landmarks/%s" % body.name, "the rock stands off the ground at its foot: a thin slit of open air runs in under it", "%.2f m2 of rock less than %.2f m over open ground and %.2f m or more from where it meets the ground; worst %.2f m gap %.2f m from the contact line at (%.1f, %.1f)" % [float(slit) * FOOT_STEP * FOOT_STEP, FOOT_THIN, FOOT_DEPTH, slit_h, slit_in, at.x, at.z], at, BUILD_SCRIPT + " (_build_landmark_meshes sink) or tools/world/world_meshes.gd (spire)", (1.0 + float(slit) * 0.05) * (2.0 if near else 0.8), slit)
		entry["at"] = at
		entry["gap"] = slit_h
		entry["finding"] = f.number
		entry["text"] = "#%d slit %.2f m tall, %.2f m in (red)" % [f.number, slit_h, slit_in]
		# For the pictures: back along the steps air took to reach the worst sample, to the mouth.
		var walk: int = slit_k
		var guard: int = 0
		while from_air[walk] > 0 and guard < nx * nz:
			guard += 1
			var wi: int = walk % nx
			var wj: int = walk / nx
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ni: int = wi + d.x
				var nj: int = wj + d.y
				if ni < 0 or nj < 0 or ni >= nx or nj >= nz:
					continue
				var nk: int = nj * nx + ni
				if from_air[nk] >= 0 and from_air[nk] < from_air[walk]:
					walk = nk
					break
		var mouth_at: Vector3 = Vector3(x0 + (float(walk % nx) + 0.5) * FOOT_STEP, ground[walk], z0 + (float(walk / nx) + 0.5) * FOOT_STEP)
		var to_slit: Vector3 = Vector3(at.x - mouth_at.x, 0.0, at.z - mouth_at.z)
		var run: float = maxf(to_slit.length(), FOOT_STEP)
		var cut_dir: Vector3 = to_slit.normalized() if to_slit.length() > 0.001 else Vector3.RIGHT
		entry["mouth"] = mouth_at
		entry["profile"] = _cut_picture(soup, at, cut_dir, -run - 1.0, 1.0)
		a.info("landmark %s slit: air reaches the worst sample in %d steps from the mouth at (%.2f, %.2f), %.2f m away in a line; ground there %.2f m, at the slit %.2f m" % [body.name, from_air[slit_k], mouth_at.x, mouth_at.z, run, mouth_at.y, at.y])
		var marks: Array[Vector4] = []
		for k: int in range(nx * nz):
			var x: float = x0 + (float(k % nx) + 0.5) * FOOT_STEP
			var z: float = z0 + (float(k / nx) + 0.5) * FOOT_STEP
			if Vector2(x - at.x, z - at.z).length() > 5.0:
				continue
			var kind: int = -1
			var off_contact: float = float(from_contact[k]) * FOOT_STEP if from_contact[k] >= 0 else INF
			if state[k] == 2 and from_air[k] >= 0 and gap_h[k] < FOOT_THIN and off_contact >= FOOT_DEPTH:
				kind = 0
			elif state[k] == 2:
				kind = 1
			elif state[k] == 1:
				kind = 2
			if kind >= 0:
				marks.append(Vector4(x, ground[k], z, float(kind)))
		entry["marks"] = marks
	else:
		entry["at"] = edge if not is_inf(edge.y) else low_contact
		a.note_clean("landmark %s: the foot meets the ground all round (no slit under %.2f m tall running %.2f m in from the contact line; undercut up to %.2f m in with %.2f m headroom)" % [body.name, FOOT_THIN, FOOT_DEPTH, over_in, over_h])
	if not rims.is_empty() and str(rims[-1]["name"]) == String(body.name) and int(entry["finding"]) == 0:
		var rim: Dictionary = rims[-1]
		entry["at"] = rim["at"]
		entry["gap"] = rim["gap"]
		entry["finding"] = rim["finding"]
		entry["text"] = "#%d open edge %.2f m over the ground (red)" % [int(rim["finding"]), float(rim["gap"])]
	feet.append(entry)


## A vertical cut through `soup` and the ground along `dir` from `at` + dir * t0 to `at` + dir * t1,
## drawn to scale: brown ground, grey rock, pale air, red at `at` where air lies between the two,
## faint lines every 0.25 m.
func _cut_picture(soup: Geo.Soup, at: Vector3, dir: Vector3, t0: float, t1: float, above: float = 0.8, lines_t: PackedFloat32Array = PackedFloat32Array()) -> Image:
	var w: int = 600
	var h: int = 400
	var bottom: float = at.y - 0.3
	for n: int in range(61):
		var pg: Vector3 = at + dir * lerpf(t0, t1, float(n) / 60.0)
		var gg: float = terrain.height(pg.x, pg.z)
		if not is_nan(gg):
			bottom = minf(bottom, gg - 0.3)
	# One scale both ways; widen the run to fill the picture if the heights need the room.
	var s: float = minf(float(w) / (t1 - t0), float(h) / (at.y + above - bottom))
	var extra: float = (float(w) / s - (t1 - t0)) * 0.5
	t0 -= extra
	t1 += extra
	var top_y: float = bottom + float(h) / s
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	var px_at: int = roundi(-t0 * s)
	for px: int in range(w):
		var t: float = t0 + (float(px) + 0.5) / s
		var p: Vector3 = at + dir * t
		var g: float = terrain.height(p.x, p.z)
		var spans: PackedVector2Array = PackedVector2Array()
		# From the ground up: a rock or crystal may be open underneath, which spoils the inside count
		# below the ground.
		var y: float = g if not is_nan(g) else bottom - 0.01
		for _n: int in range(64):
			if y >= top_y:
				break
			var c: Vector2 = soup.column(p.x, p.z, y + 0.0005)
			var next_y: float = top_y if is_inf(c.x) else c.x
			if c.y > 0.5:
				spans.append(Vector2(y, next_y))
			y = next_y
		for py: int in range(h):
			var yy: float = top_y - (float(py) + 0.5) / s
			var col: Color = Color(0.86, 0.9, 0.95)
			if not is_nan(g) and yy < g:
				col = Color(0.5, 0.33, 0.22)
			else:
				for sp: Vector2 in spans:
					if yy >= sp.x and yy < sp.y:
						col = Color(0.55, 0.52, 0.5)
						break
				if col == Color(0.86, 0.9, 0.95) and absi(px - px_at) <= 1:
					var under_rock: bool = false
					for sp: Vector2 in spans:
						if sp.x > yy:
							under_rock = true
					if under_rock:
						col = Color(0.95, 0.1, 0.1)
			if fposmod(yy - at.y, 0.25) < 1.0 / s or fposmod(t, 0.25) < 1.0 / s:
				col = col.darkened(0.25)
			for lt: float in lines_t:
				if absf(t - lt) < 1.5 / s:
					col = Color(0.15, 0.4, 1.0)
			img.set_pixel(px, py, col)
	return img


## Steps from every sample in `state` equal to `start` through samples in state 2; -1 where unreached.
## With `ground`, a step whose ground rises or drops more than `max_rise` is not taken.
static func _spread(state: PackedByteArray, nx: int, nz: int, start: int, ground: PackedFloat32Array = PackedFloat32Array(), max_rise: float = INF) -> PackedInt32Array:
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(nx * nz)
	dist.fill(-1)
	var queue: PackedInt32Array = PackedInt32Array()
	for k: int in range(nx * nz):
		if state[k] == start:
			dist[k] = 0
			queue.append(k)
	var head: int = 0
	while head < queue.size():
		var k: int = queue[head]
		head += 1
		var i: int = k % nx
		var j: int = k / nx
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni: int = i + d.x
			var nj: int = j + d.y
			if ni < 0 or nj < 0 or ni >= nx or nj >= nz:
				continue
			var nk: int = nj * nx + ni
			if state[nk] != 2 or dist[nk] >= 0:
				continue
			if not ground.is_empty() and absf(ground[nk] - ground[k]) > max_rise:
				continue
			dist[nk] = dist[k] + 1
			queue.append(nk)
	return dist


# --- deposits -----------------------------------------------------------------------------------

func _deposit_def(item: StringName) -> Dictionary:
	for d: Dictionary in Game.data.map.deposits:
		if d["item"] == item:
			return d
	return {}


func _deposits() -> void:
	var solid_above: float = float(layout.get("deposit_solid_above", KNEE))
	for n: Node in a.basin.get_node("Deposits").get_children():
		var node: Node3D = n as Node3D
		if node == null:
			continue
		var item: StringName = StringName(str(node.get_meta(&"item_id", "")))
		var d: Dictionary = _deposit_def(item)
		if d.is_empty():
			a.add("deposit_data", "Basin/Deposits/%s" % node.name, "a deposit in the scene has no row in data/map.json", str(item), node.global_position, "data/map.json", 5.0)
			continue
		var size: Vector2i = d["size"]
		var cells: Array[Vector2i] = Grid.block(d["centre"] as Vector2, size)
		var rect: Rect2 = Rect2(Vector2(cells[0]), Vector2(size))
		var ground: float = node.global_position.y
		var centre_scene: Vector2 = Vector2(node.global_position.x, node.global_position.z)
		if centre_scene.distance_to(rect.get_center()) > 0.01:
			a.add("deposit_data", "Basin/Deposits/%s" % node.name, "the deposit scene is not centred on the data rectangle", "scene (%.2f, %.2f), data (%.2f, %.2f)" % [centre_scene.x, centre_scene.y, rect.get_center().x, rect.get_center().y], node.global_position, "data/map.json, tools/world/layout.json", 5.0)
		var info: Dictionary = {"rect": rect, "node": node, "ground": ground, "groups": []}
		deposit_info[item] = info
		var hull_names: Dictionary = {}
		var solid: Node = node.get_node_or_null(^"Solid")
		if solid != null:
			for c: Node in solid.get_children():
				var nm: String = String(c.name)
				if nm.get_slice_count("__") == 3:
					hull_names["%s__%s" % [nm.get_slice("__", 0), nm.get_slice("__", 1)]] = true
		var touched: Dictionary = {}
		var tops: Dictionary = {}
		var gravel_out: int = 0
		var rocks: Array[Dictionary] = []
		var crystals: Array[Dictionary] = []
		var walk_through: int = 0
		var walk_above: int = 0
		var walk_top: float = 0.0
		var walk_rec: Dictionary = {}
		for part: Node in node.get_children():
			var mmi: MultiMeshInstance3D = part as MultiMeshInstance3D
			if mmi == null or mmi.multimesh == null:
				continue
			var kind: String = String(mmi.name)
			var mm: MultiMesh = mmi.multimesh
			var verts: PackedVector3Array = Geo.mesh_verts(mm.mesh)
			var base: PackedFloat32Array = _base_of(mmi)
			for i: int in range(mm.instance_count):
				var xf: Transform3D = _base_xf(mmi, base, i)
				var lo: Vector2 = Vector2(INF, INF)
				var hi: Vector2 = Vector2(-INF, -INF)
				var top: float = 0.0
				var sum: Vector3 = Vector3.ZERO
				var n_up: int = 0
				for v: Vector3 in verts:
					var w: Vector3 = xf * v
					var h: float = w.y - ground
					if h <= 0.01:
						continue
					n_up += 1
					sum += w
					lo = Vector2(minf(lo.x, w.x), minf(lo.y, w.z))
					hi = Vector2(maxf(hi.x, w.x), maxf(hi.y, w.z))
					top = maxf(top, h)
					var vc: Vector2i = Vector2i(floori(w.x), floori(w.z))
					tops[vc] = maxf(float(tops.get(vc, 0.0)), h)
				if n_up == 0:
					continue
				var rec: Dictionary = {"kind": kind, "xf": xf, "mesh": mm.mesh, "top": top, "lo": lo, "hi": hi, "c": sum / float(n_up), "slot": i}
				if kind == "Rocks":
					rocks.append(rec)
				elif kind == "Crystals":
					crystals.append(rec)
				if kind != "Gravel" and top > KNEE + KNEE_SLACK and not hull_names.has("%s__%d" % [kind, i]):
					walk_through += 1
					if top > walk_top:
						walk_rec = rec
					walk_top = maxf(walk_top, top)
					if top > solid_above + KNEE_SLACK:
						walk_above += 1
				var off_build: bool = false
				for z: int in range(floori(lo.y), floori(hi.y - 0.0001) + 1):
					for x: int in range(floori(lo.x), floori(hi.x - 0.0001) + 1):
						var cell: Vector2i = Vector2i(x, z)
						if sim.deposit_at(cell) == &"" and sim.world.area_at(cell) == &"build":
							off_build = true
							if kind != "Gravel" and top > 0.05:
								touched[cell] = maxf(float(touched.get(cell, 0.0)), top)
				if off_build and kind == "Gravel":
					gravel_out += 1
		_dressing_off_ore(item, node, touched, info)
		a.info("%s: %d ore stones past the deposit edge on build cells (they give way like the rest)" % [item, gravel_out])
		_dressing_in_ore(item, cells, tops)
		_rocks_in_crystals(item, node, rocks, crystals)
		_ore_paint(item, node, rect, ground)
		_deposit_hulls(item, node, crystals, rocks, info)
		if walk_through > 0:
			var wc: Vector3 = walk_rec["c"]
			var fw: Runner.Finding = a.add("prop_no_collider", "Basin/Deposits/%s" % node.name, "crystals and host rocks taller than %.2f m with no hull: the player walks through them" % (KNEE + KNEE_SLACK), "%d pieces up to %.2f m tall, tallest at (%.1f, %.1f) (%d of them over the build's %.2f m solid_above)" % [walk_through, walk_top, wc.x, wc.z, walk_above, solid_above], Vector3(wc.x, ground, wc.z), BUILD_SCRIPT + " (_build_deposit_scenes solid_above, layout.json deposit_solid_above)", 0.8 + walk_top + float(walk_above), walk_through)
			shots.append({"label": "#%d %s %s %.2f m tall, no hull; figure stands in it" % [fw.number, item, str(walk_rec["kind"]).to_lower().trim_suffix("s"), walk_top], "eye": Vector3(wc.x + 2.0, ground + 1.3, wc.z + 1.6), "target": Vector3(wc.x, ground + 0.3, wc.z), "setup": _stage_figure.bind(Vector3(wc.x - 0.25, ground, wc.z - 0.1)), "finding": fw.number})
		else:
			a.note_clean("%s: every crystal and host rock taller than %.2f m has a hull" % [item, KNEE + KNEE_SLACK])


func _dressing_off_ore(item: StringName, node: Node3D, touched: Dictionary, info: Dictionary) -> void:
	if touched.is_empty():
		a.info("%s: no crystal or host rock on a build cell outside the deposit" % item)
		return
	var left: Dictionary = touched.duplicate()
	var groups: Array[Dictionary] = []
	while not left.is_empty():
		var start: Vector2i = left.keys()[0]
		var queue: Array[Vector2i] = [start]
		left.erase(start)
		var members: Array[Vector2i] = []
		var top: float = 0.0
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			members.append(c)
			top = maxf(top, float(touched[c]))
			for dz: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var nb: Vector2i = c + Vector2i(dx, dz)
					if left.has(nb):
						left.erase(nb)
						queue.append(nb)
		var sum: Vector2 = Vector2.ZERO
		for m: Vector2i in members:
			sum += Vector2(m) + Vector2(0.5, 0.5)
		groups.append({"cells": members, "top": top, "c": sum / float(members.size())})
	info["groups"] = groups
	var tallest: float = 0.0
	for g: Dictionary in groups:
		tallest = maxf(tallest, float(g["top"]))
	a.info("%s: %d clusters stand on %d build cells outside the ore, up to %.2f m (allowed until something is built there; measured in gives way)" % [item, groups.size(), touched.size(), tallest])


func _dressing_in_ore(item: StringName, cells: Array[Vector2i], tops: Dictionary) -> void:
	var over_belt: int = 0
	var over_base: int = 0
	var worst: float = 0.0
	for c: Vector2i in cells:
		var t: float = float(tops.get(c, 0.0))
		if t > belt_top:
			over_belt += 1
		if t > 0.05:
			over_base += 1
		worst = maxf(worst, t)
	a.info("%s: with nothing built, %d of %d ore cells hold dressing over 5 cm, %d over the belt top; tallest %.2f m" % [item, over_base, cells.size(), over_belt, worst])


func _rocks_in_crystals(item: StringName, node: Node3D, rocks: Array[Dictionary], crystals: Array[Dictionary]) -> void:
	var through: int = 0
	var worst: float = 0.0
	var worst_at: Vector3 = Vector3.ZERO
	for r: Dictionary in rocks:
		var rc: Vector3 = r["c"]
		var verts: PackedVector3Array = Geo.mesh_verts(r["mesh"] as Mesh)
		var rx: Transform3D = r["xf"]
		var hit_any: int = 0
		var seen: int = 0
		for cr: Dictionary in crystals:
			var cc: Vector3 = cr["c"]
			if Vector2(cc.x - rc.x, cc.z - rc.z).length() > 3.5:
				continue
			var soup: Geo.Soup = Geo.Soup.new()
			soup.add(Geo.mesh_tris(cr["mesh"] as Mesh), cr["xf"] as Transform3D)
			for v: Vector3 in verts:
				var w: Vector3 = rx * v
				if w.y < node.global_position.y + 0.02:
					continue
				seen += 1
				if soup.box.has_point(w) and Geo.inside(soup, w):
					hit_any += 1
		if hit_any > 0:
			through += 1
			var share: float = float(hit_any) / float(maxi(seen, 1))
			if share > worst:
				worst = share
				worst_at = rc
	if through > 0:
		var f: Runner.Finding = a.add("prop_overlap", "Basin/Deposits/%s/Rocks" % node.name, "host rocks pass through the crystals of their cluster; the dark rock shows inside the crystal", "%d of %d host rocks; worst has %.0f%% of its corner checks inside a crystal" % [through, rocks.size(), worst * 100.0], worst_at, BUILD_SCRIPT + " (_host_spot)", 3.0 + worst * 4.0, through)
		shots.append({"label": "#%d %s host rock through a crystal" % [f.number, item], "eye": worst_at + Vector3(2.6, 1.3, 2.2), "target": worst_at + Vector3(0.0, 0.3, 0.0), "setup": Callable(), "finding": f.number})
	else:
		a.note_clean("%s: no host rock passes through a crystal (%d host rocks)" % [item, rocks.size()])


## The deposit's hulls against its crystals and rocks: rays from twelve sides at three heights
## toward each cluster, the physics hit on the hull body against the drawn mesh.
func _deposit_hulls(item: StringName, node: Node3D, crystals: Array[Dictionary], rocks: Array[Dictionary], info: Dictionary) -> void:
	var solid: StaticBody3D = node.get_node_or_null(^"Solid") as StaticBody3D
	if solid == null:
		a.add("prop_no_collider", "Basin/Deposits/%s" % node.name, "the deposit has no Solid body of hulls", "", node.global_position, BUILD_SCRIPT, 6.0)
		return
	var with_hull: Dictionary = {}
	for c: Node in solid.get_children():
		var nm: String = String(c.name)
		if nm.get_slice_count("__") == 3:
			with_hull["%s__%s" % [nm.get_slice("__", 0), nm.get_slice("__", 1)]] = true
	var soup: Geo.Soup = Geo.Soup.new()
	var all: Array[Dictionary] = []
	all.append_array(crystals)
	all.append_array(rocks)
	var local: PackedVector3Array = PackedVector3Array()
	for r: Dictionary in all:
		if not with_hull.has("%s__%d" % [str(r["kind"]), int(r["slot"])]):
			continue
		var xf: Transform3D = r["xf"]
		for p: Vector3 in Geo.mesh_tris(r["mesh"] as Mesh):
			local.append(xf * p)
	soup.add(local, Transform3D.IDENTITY)
	var space: PhysicsDirectSpaceState3D = a.space()
	var ground: float = node.global_position.y
	var worst_clip: float = 0.0
	var worst_air: float = 0.0
	var clip_at: Vector3 = Vector3.ZERO
	var air_at: Vector3 = Vector3.ZERO
	var clip_dir: Vector3 = Vector3.ZERO
	var air_dir: Vector3 = Vector3.ZERO
	var air_shape: CollisionShape3D = null
	var clip_n: int = 0
	var air_n: int = 0
	var rays: int = 0
	var skipped: int = 0
	for g: Dictionary in info["groups"] as Array:
		var c: Vector2 = g["c"]
		for hy: float in [0.3, 0.8, 1.4]:
			if hy > float(g["top"]) - 0.05:
				continue
			var y: float = ground + hy
			var slab: AABB = AABB(Vector3(c.x - 5.0, y - 0.2, c.y - 5.0), Vector3(10.0, 0.4, 10.0))
			var cand: PackedInt32Array = soup.within(slab)
			for k: int in range(12):
				var dir: Vector3 = Vector3(cos(TAU * k / 12.0), 0.0, sin(TAU * k / 12.0))
				var from: Vector3 = Vector3(c.x, y, c.y) + dir * 4.0
				# A ray that starts inside a crystal or a hull measures nothing: physics skips the
				# hull it starts in.
				var pq: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
				pq.position = from
				pq.collision_mask = 1
				pq.exclude = [terrain_rid]
				if Geo.inside(soup, from) or not space.intersect_point(pq, 1).is_empty():
					skipped += 1
					continue
				var d_mesh: float = Geo.ray_hit(soup, from, -dir, cand)
				if d_mesh > 8.0:
					d_mesh = INF
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from - dir * 8.0, 1)
				q.exclude = [terrain_rid, boulder_body.get_rid()]
				var hit: Dictionary = space.intersect_ray(q)
				var d_col: float = INF
				if not hit.is_empty() and hit["collider"] == solid:
					d_col = from.distance_to(hit["position"] as Vector3)
				if is_inf(d_mesh) and is_inf(d_col):
					continue
				rays += 1
				var dm: float = d_mesh if not is_inf(d_mesh) else 8.0
				var dc: float = d_col if not is_inf(d_col) else 8.0
				if dc - dm > COLLIDER_TOL:
					clip_n += 1
				if dm - dc > COLLIDER_TOL:
					air_n += 1
				if dc - dm > worst_clip:
					worst_clip = dc - dm
					clip_at = from - dir * dm
					clip_dir = dir
				if dm - dc > worst_air:
					worst_air = dm - dc
					air_at = from - dir * dc
					air_dir = dir
					air_shape = Geo.shape_node(hit)
	var info_txt: String = "%d rays, %d skipped for starting inside a crystal or hull" % [rays, skipped]
	if worst_clip > COLLIDER_TOL:
		var f: Runner.Finding = a.add("collider_clip", "Basin/Deposits/%s/Solid" % node.name, "the physics ray passes a crystal it should stop at, so the player walks into the crystal there", "%d of %d rays over %.2f m; worst %.2f m at (%.1f, %.1f, %.1f)" % [clip_n, rays, COLLIDER_TOL, worst_clip, clip_at.x, clip_at.y, clip_at.z], clip_at, BUILD_SCRIPT + " (_lump_hulls)", 2.0 + minf(worst_clip, 2.0) * 3.0, clip_n)
		shots.append({"label": "#%d crystal the hulls (green) miss, %.2f m" % [f.number, worst_clip], "eye": clip_at + clip_dir * 3.0 + Vector3(0.6, 0.8, 0.6), "target": clip_at, "setup": _stage_hulls.bind(solid, clip_at), "finding": f.number})
	if worst_air > COLLIDER_TOL:
		var where: String = str(air_shape.name) if air_shape != null else "?"
		var f2: Runner.Finding = a.add("collider_air", "Basin/Deposits/%s/Solid/%s" % [node.name, where], "a hull stands out from its crystal, so the player stops in the air", "%d of %d rays over %.2f m; worst %.2f m at (%.1f, %.1f, %.1f)" % [air_n, rays, COLLIDER_TOL, worst_air, air_at.x, air_at.y, air_at.z], air_at, BUILD_SCRIPT + " (_lump_hulls)", 1.0 + worst_air, air_n)
		shots.append({"label": "#%d hull (green) %.2f m clear of the crystal" % [f2.number, worst_air], "eye": air_at + air_dir * 3.0 + Vector3(0.6, 0.8, 0.6), "target": air_at, "setup": _stage_hulls.bind(solid, air_at), "finding": f2.number})
	if worst_clip <= COLLIDER_TOL and worst_air <= COLLIDER_TOL:
		a.note_clean("%s: cluster hulls within %.2f m of the crystals (%s; inside %.3f m, out %.3f m)" % [item, COLLIDER_TOL, info_txt, worst_clip, worst_air])
	else:
		a.info("%s hulls: %s" % [item, info_txt])


## Draws the hulls of `solid` within 3 m of `at` as green lines over everything.
func _stage_hulls(solid: StaticBody3D, at: Vector3) -> void:
	for n: Node in solid.get_children():
		var cs: CollisionShape3D = n as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled or cs.global_position.distance_to(at) > 3.0:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = cs.shape.get_debug_mesh()
		mi.material_override = a.unlit(Color(0.2, 1.0, 0.4, 0.35))
		a.stage.add_child(mi)
		mi.global_transform = cs.global_transform


## Evaluates the ore patch shader's cut edge (shaders/terrain_patch.gdshader) on the CPU.
func _ore_paint(item: StringName, node: Node3D, rect: Rect2, ground: float) -> void:
	var patch: MeshInstance3D = node.get_node_or_null(^"Patch") as MeshInstance3D
	if patch == null:
		return
	var mat: ShaderMaterial = patch.material_override as ShaderMaterial
	if mat == null:
		return
	var cell_tex: Texture2D = mat.get_shader_parameter(&"noise_cell") as Texture2D
	var fbm_tex: Texture2D = mat.get_shader_parameter(&"noise_fbm") as Texture2D
	if cell_tex == null or fbm_tex == null:
		a.info("%s: patch noise textures not readable" % item)
		return
	var cell_img: Image = cell_tex.get_image()
	var fbm_img: Image = fbm_tex.get_image()
	if cell_img == null or fbm_img == null:
		a.info("%s: patch noise images not ready" % item)
		return
	if cell_img.is_compressed():
		cell_img.decompress()
	if fbm_img.is_compressed():
		fbm_img.decompress()
	var half: Vector2 = mat.get_shader_parameter(&"half_size")
	var soft: float = float(mat.get_shader_parameter(&"edge_soft"))
	var pc: Vector3 = patch.global_position
	var bare: int = 0
	var bare_depth: float = 0.0
	var painted: int = 0
	var painted_reach: float = 0.0
	var reach_at: Vector2 = Vector2.ZERO
	var x0: int = int(rect.position.x) - 2
	var z0: int = int(rect.position.y) - 2
	var x1: int = int(rect.end.x) + 2
	var z1: int = int(rect.end.y) + 2
	for z: int in range(z0, z1):
		for x: int in range(x0, x1):
			var cell: Vector2i = Vector2i(x, z)
			var on: int = 0
			for sz: int in range(PAINT_SAMPLES):
				for sx: int in range(PAINT_SAMPLES):
					var p: Vector2 = Vector2(x + (sx + 0.5) / PAINT_SAMPLES, z + (sz + 0.5) / PAINT_SAMPLES)
					var local: Vector2 = p - Vector2(pc.x, pc.z)
					var q: Vector2 = Vector2(absf(local.x), absf(local.y)) - half
					var sd: float = Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)
					var cn: float = _sample(cell_img, p / 1.4)
					var bn: float = _sample(fbm_img, p / 5.0)
					var edge_n: float = (cn - 0.5) * 0.9 + (bn - 0.5) * 1.1
					var inside: float = 1.0 - smoothstep(-soft, soft, sd + edge_n)
					if inside > 0.5:
						on += 1
						if sd > painted_reach:
							painted_reach = sd
							reach_at = p
					elif sd < 0.0:
						bare_depth = maxf(bare_depth, -sd)
			var share: float = float(on) / float(PAINT_SAMPLES * PAINT_SAMPLES)
			var is_ore: bool = sim.deposit_at(cell) == item
			if is_ore and share < 0.5:
				bare += 1
			elif not is_ore and share >= 0.5 and sim.world.area_at(cell) == &"build":
				painted += 1
	a.info("%s paint: half size %s, soft %.2f; paint reaches %.2f m past the data edge, bare spots reach %.2f m inside it" % [item, str(half), soft, painted_reach, bare_depth])
	if bare > 0 or painted > 0:
		a.add("ore_paint", "Basin/Deposits/%s/Patch" % node.name, "the ore paint edge does not follow the deposit cells: some ore cells read bare and some plain cells read as ore",
			"%d ore cells under half painted (paint stops up to %.2f m inside the edge); %d build cells outside over half painted (paint reaches %.2f m out)" % [bare, bare_depth, painted, painted_reach], Vector3(reach_at.x, ground, reach_at.y), "shaders/terrain_patch.gdshader and " + BUILD_SCRIPT, 2.0 + float(bare + painted) * 0.05, bare + painted)
	else:
		a.note_clean("%s: ore paint covers every ore cell and no plain cell" % item)


static func _sample(img: Image, uv: Vector2) -> float:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var fx: float = (uv.x - floorf(uv.x)) * float(w) - 0.5
	var fy: float = (uv.y - floorf(uv.y)) * float(h) - 0.5
	var ix: int = floori(fx)
	var iy: int = floori(fy)
	var tx: float = fx - float(ix)
	var ty: float = fy - float(iy)
	var c00: float = img.get_pixel(posmod(ix, w), posmod(iy, h)).r
	var c10: float = img.get_pixel(posmod(ix + 1, w), posmod(iy, h)).r
	var c01: float = img.get_pixel(posmod(ix, w), posmod(iy + 1, h)).r
	var c11: float = img.get_pixel(posmod(ix + 1, w), posmod(iy + 1, h)).r
	return lerpf(lerpf(c00, c10, tx), lerpf(c01, c11, tx), ty)


# --- ore colours --------------------------------------------------------------------------------

func _ore_colours() -> void:
	var looks: Array[Dictionary] = []
	for item: Variant in deposit_info.keys():
		var info: Dictionary = deposit_info[item]
		var node: Node3D = info["node"]
		var crystal: Color = Color.BLACK
		var cm: ShaderMaterial = (node.get_node(^"Crystals") as GeometryInstance3D).material_override as ShaderMaterial
		if cm != null:
			var tip: Variant = cm.get_shader_parameter(&"tip_color")
			var base: Variant = cm.get_shader_parameter(&"base_color")
			var tint: Variant = cm.get_shader_parameter(&"tint")
			if tip is Color and base is Color:
				crystal = (tip as Color).lerp(base as Color, 0.5)
			elif tint is Color:
				crystal = tint as Color
		var ground: Color = Color.BLACK
		var pm: ShaderMaterial = (node.get_node(^"Patch") as GeometryInstance3D).material_override as ShaderMaterial
		if pm != null:
			ground = (pm.get_shader_parameter(&"ore_a") as Color).lerp(pm.get_shader_parameter(&"ore_b") as Color, 0.5)
		var item_col: Color = _item_colour(StringName(str(item)))
		looks.append({"item": str(item), "crystal": crystal, "ground": ground, "carried": item_col})
	for part: String in ["crystal", "ground", "carried"]:
		var close: Array[String] = []
		for i: int in range(looks.size()):
			for j: int in range(i + 1, looks.size()):
				var de: float = _delta_e(looks[i][part] as Color, looks[j][part] as Color)
				if de < COLOUR_DE:
					close.append("%s/%s dE %.0f" % [looks[i]["item"], looks[j]["item"], de])
		if close.is_empty():
			a.note_clean("ore %s colours: every pair of the %d ores over dE %.0f apart" % [part, looks.size(), COLOUR_DE])
		elif part == "ground":
			a.info("ore ground colours close: %s (the crystals tell these apart)" % ", ".join(close))
		else:
			a.add("ore_colours", "ore %s colours" % part, "two ores look alike in their %s colour" % part, ", ".join(close), Vector3.INF, "scenes/items or " + BUILD_SCRIPT + " DEPOSIT_LOOK", 2.0, close.size())


func _item_colour(item: StringName) -> Color:
	var path: String = "res://scenes/items/%s.tscn" % item
	if not ResourceLoader.exists(path):
		return Color.BLACK
	var n: Node = (load(path) as PackedScene).instantiate()
	var total: Color = Color(0, 0, 0, 0)
	var count: int = 0
	var parts: Array[Node] = [n]
	parts.append_array(n.find_children("*", "MeshInstance3D", true, false))
	for p: Node in parts:
		var mi: MeshInstance3D = p as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_active_material(s)
			var sm: StandardMaterial3D = m as StandardMaterial3D
			if sm != null:
				total += sm.albedo_color
				count += 1
	n.free()
	if count == 0:
		return Color.BLACK
	return Color(total.r / count, total.g / count, total.b / count)


static func _lab(c: Color) -> Vector3:
	var rgb: Array[float] = [c.r, c.g, c.b]
	for i: int in range(3):
		var v: float = rgb[i]
		rgb[i] = pow((v + 0.055) / 1.055, 2.4) if v > 0.04045 else v / 12.92
	var x: float = (rgb[0] * 0.4124 + rgb[1] * 0.3576 + rgb[2] * 0.1805) / 0.95047
	var y: float = rgb[0] * 0.2126 + rgb[1] * 0.7152 + rgb[2] * 0.0722
	var z: float = (rgb[0] * 0.0193 + rgb[1] * 0.1192 + rgb[2] * 0.9505) / 1.08883
	var f: Array[float] = [x, y, z]
	for i: int in range(3):
		f[i] = pow(f[i], 1.0 / 3.0) if f[i] > 0.008856 else 7.787 * f[i] + 16.0 / 116.0
	return Vector3(116.0 * f[1] - 16.0, 500.0 * (f[0] - f[1]), 200.0 * (f[1] - f[2]))


static func _delta_e(p: Color, q: Color) -> float:
	return _lab(p).distance_to(_lab(q))


# --- dry ice ------------------------------------------------------------------------------------

func _dry_ice() -> void:
	for n: Node in a.basin.get_node("DryIcePatches").get_children():
		var node: Node3D = n as Node3D
		var slab: MeshInstance3D = node.get_node_or_null(^"Slab") as MeshInstance3D
		if slab == null:
			continue
		var verts: PackedVector3Array = Geo.mesh_verts(slab.mesh)
		var xf: Transform3D = slab.global_transform
		var c: Vector3 = node.global_position
		var rim: Array[Vector3] = []
		for v: Vector3 in verts:
			if v.y < -0.05:
				rim.append(xf * v)
		rim.sort_custom(func(p: Vector3, q: Vector3) -> bool: return atan2(p.z - c.z, p.x - c.x) < atan2(q.z - c.z, q.x - c.x))
		var poly: PackedVector2Array = PackedVector2Array()
		var reach: float = 0.0
		for p: Vector3 in rim:
			poly.append(Vector2(p.x, p.z))
			reach = maxf(reach, Vector2(p.x - c.x, p.z - c.z).length())
		var radius: float = 0.0
		for nb: Dictionary in Game.data.map.no_build:
			if (nb["centre"] as Vector2).distance_to(Vector2(c.x, c.z)) < 0.5:
				radius = float(nb["radius"])
		var covered: int = 0
		var full: int = 0
		for z: int in range(floori(c.z - reach) - 1, ceili(c.z + reach) + 1):
			for x: int in range(floori(c.x - reach) - 1, ceili(c.x + reach) + 1):
				var cell: Vector2i = Vector2i(x, z)
				if sim.world.area_at(cell) != &"build":
					continue
				var on: int = 0
				for sz: int in range(3):
					for sx: int in range(3):
						if Geometry2D.is_point_in_polygon(Vector2(x + (sx + 0.5) / 3.0, z + (sz + 0.5) / 3.0), poly):
							on += 1
				if on > 0:
					covered += 1
				if on >= 5:
					full += 1
		if covered > 0:
			var f: Runner.Finding = a.add("dry_ice_on_build", "Basin/DryIcePatches/%s" % node.name, "the dry ice slab reaches past its no-build disc onto build cells; a machine there stands in the slab",
				"%d build cells reached, %d over half covered; slab reaches %.2f m from the centre, the no-build disc is %.1f m" % [covered, full, reach, radius], c, BUILD_SCRIPT + " (_build_dry_ice_scene) or data/map.json no_build radius", 3.0 + float(full) * 0.2, covered)
			if String(node.name) == "DryIce1":
				shots.append({"label": "#%d dry ice slab past the no-build disc" % f.number, "eye": c + Vector3(0.0, 11.0, 9.0), "target": c, "setup": _stage_dry_ice.bind(c, radius), "finding": f.number})
		else:
			a.note_clean("%s: slab inside its no-build disc (reaches %.2f m, disc %.1f m)" % [node.name, reach, radius])


func _stage_dry_ice(c: Vector3, radius: float) -> void:
	a.ring(c + Vector3(0.0, 0.05, 0.0), radius, Color(1.0, 0.85, 0.1), 0.12)
	for z: int in range(floori(c.z - 6.0), ceili(c.z + 6.0)):
		for x: int in range(floori(c.x - 6.0), ceili(c.x + 6.0)):
			var cell: Vector2i = Vector2i(x, z)
			if sim.world.area_at(cell) != &"build":
				continue
			var d: float = Vector2(x + 0.5 - c.x, z + 0.5 - c.z).length()
			if d < radius + 1.0:
				a.place(&"belt", cell, Grid.E)


# --- lander -------------------------------------------------------------------------------------

func _lander() -> void:
	var id: int = sim.lander_id()
	var v: Node3D = a.view(id)
	if v == null:
		a.add("lander", "Views", "the lander has no view", "", Vector3.ZERO, "scripts/views/views.gd", 10.0)
		return
	var model: Node3D = v.get(&"model") as Node3D
	var soup: Geo.Soup = Geo.soup_of(model, model.global_transform)
	var e: Dictionary = sim.entity(id)
	var def: GameData.MachineDef = Game.data.machine(e["def"] as StringName)
	var rs: Vector2i = Grid.rotated_size(def.size, int(e["rotation"]))
	var origin: Vector2i = e["origin"]
	var rect: Rect2 = Rect2(Vector2(origin), Vector2(rs))
	var oh: PackedFloat32Array = Geo.overhang(soup.box, rect)
	var sides: Array[String] = []
	var worst: float = 0.0
	for i: int in range(4):
		sides.append("%s %+.0f cm" % [Geo.side_name(i), oh[i] * 100.0])
		worst = maxf(worst, oh[i])
	var stamp: String = Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time("res://scenes/machines/lander.tscn") + int(Time.get_time_zone_from_system()["bias"]) * 60, true)
	a.info("lander (scene modified %s): footprint %s, mesh %.2f x %.2f x %.2f m (overhang %s), lowest point %.3f m" % [stamp, str(rect), soup.box.size.x, soup.box.size.y, soup.box.size.z, ", ".join(sides), soup.box.position.y])
	if worst > 0.01:
		a.add("lander_footprint", "lander view (scenes/machines/lander.tscn, %s)" % stamp, "the lander model reaches past its 5 x 5 cells", ", ".join(sides), Vector3(0.5, 0.0, 0.5), "scenes/machines/lander.tscn", worst * 4.0)
	else:
		a.note_clean("lander model inside its 5 x 5 cells (%s)" % ", ".join(sides))
	var spawn: Marker3D = a.basin.get_node_or_null(^"player_spawn") as Marker3D
	if spawn != null:
		var fwd: Vector3 = -spawn.global_basis.z
		var to_lander: Vector3 = Vector3(rect.get_center().x, 0.0, rect.get_center().y) - spawn.global_position
		to_lander.y = 0.0
		var ang: float = rad_to_deg(Vector2(fwd.x, fwd.z).angle_to(Vector2(to_lander.x, to_lander.z)))
		a.info("spawn at (%.1f, %.1f) faces (%.2f, %.2f); the lander centre is %.1f m away at %.0f deg from the view line" % [spawn.global_position.x, spawn.global_position.z, fwd.x, fwd.z, to_lander.length(), ang])


# --- layout -------------------------------------------------------------------------------------

func _layout_sense() -> void:
	var spawn: Marker3D = a.basin.get_node_or_null(^"player_spawn") as Marker3D
	var sp: Vector2 = Vector2(spawn.global_position.x, spawn.global_position.z) if spawn != null else Vector2.ZERO
	var walk: float = Game.data.rules.walk_speed
	var sprint: float = Game.data.rules.sprint_speed
	var air: float = float(Game.data.rules.air_ticks) / float(GameData.TICKS_PER_SECOND)
	var air2: float = air
	for s: GameData.StageDef in Game.data.planet.stages:
		for eff: Dictionary in s.effects:
			if eff["key"] == &"air_seconds" and eff["op"] == &"set":
				air2 = float(eff["value"])
	var route: Array[Vector2] = []
	for node_v: Variant in layout["route"] as Array:
		var node: Dictionary = node_v as Dictionary
		route.append(Vector2(float(node["x"]), float(node["z"])))
	for d: Dictionary in Game.data.map.deposits:
		var size: Vector2i = d["size"]
		var cells: Array[Vector2i] = Grid.block(d["centre"] as Vector2, size)
		var best: float = INF
		var best_cell: Vector2 = Vector2.ZERO
		for c: Vector2i in cells:
			var cc: Vector2 = Vector2(c) + Vector2(0.5, 0.5)
			if cc.distance_to(sp) < best:
				best = cc.distance_to(sp)
				best_cell = cc
		var path: float = best
		var via: String = "straight"
		if Vector2(best_cell).length() > 100.0:
			path = 0.0
			var at: Vector2 = sp
			for r: Vector2 in route:
				if r.x > best_cell.x + 10.0:
					break
				path += at.distance_to(r)
				at = r
			path += at.distance_to(best_cell)
			via = "along the route"
		var walk_rt: float = path * 2.0 / walk
		var sprint_rt: float = path * 2.0 / sprint
		a.info("walk to %s %.0f m %s: %.0f s walk, %.0f s sprint one way; round trip %.0f s walk, %.0f s sprint (air %.0f s, %.0f s after Soft suit)" % [str(d["item"]), path, via, path / walk, path / sprint, walk_rt, sprint_rt, air, air2])
		if str(d["item"]) == "ice":
			_ice_trip_against_design(path, sprint_rt, walk_rt, air, best_cell)
	var pond: Dictionary = Game.data.map.pond[0]
	var pd: float = (pond["centre"] as Vector2).distance_to(sp) - float(pond["radius"])
	a.info("walk to the pond edge %.0f m: %.0f s walk, %.0f s sprint" % [pd, pd / walk, pd / sprint])
	var lander_rect: Rect2 = Rect2(Vector2(Game.data.map.lander_cell), Vector2(5, 5))
	var odd: Array[String] = []
	for d: Dictionary in Game.data.map.deposits:
		var size: Vector2i = d["size"]
		var cells: Array[Vector2i] = Grid.block(d["centre"] as Vector2, size)
		var r: Rect2 = Rect2(Vector2(cells[0]), Vector2(size))
		if r.intersects(lander_rect):
			odd.append("%s under the lander" % str(d["item"]))
		for nb: Dictionary in Game.data.map.no_build:
			var c: Vector2 = nb["centre"]
			var nearest: Vector2 = Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
			if nearest.distance_to(c) < float(nb["radius"]) + 2.0:
				odd.append("%s within 2 m of the dry ice at %s" % [str(d["item"]), str(c)])
		for c: Vector2i in cells:
			if sim.world.area_at(c) != &"build":
				odd.append("%s cell %s is not buildable" % [str(d["item"]), str(c)])
				break
	for s_v: Variant in layout["spires"] as Array:
		var s: Dictionary = s_v as Dictionary
		var base: Array = s["base"] as Array
		var bc: Vector2 = Vector2(float(base[0]), float(base[1]))
		for disc: Dictionary in Game.data.map.build:
			if (disc["centre"] as Vector2).distance_to(bc) < float(disc["radius"]) + float(s["radius"]) + 2.0:
				odd.append("spire %s within 2 m of a build disc" % str(s["name"]))
	if odd.is_empty():
		a.note_clean("no deposit under the lander, beside dry ice or off the build floor; no spire inside a build disc")
	else:
		a.add("layout", "map", "features in odd places", "; ".join(odd), Vector3.INF, "data/map.json, tools/world/layout.json", 3.0, odd.size())


## Design section 11 states the ice field's distance and how much of the tank a sprint there and back
## takes. Both are read from the text and held against the measured route.
func _ice_trip_against_design(path: float, sprint_rt: float, walk_rt: float, air: float, at: Vector2) -> void:
	var doc_path: String = ProjectSettings.globalize_path("res://").path_join("../designs/advance-party.md").simplify_path()
	var text: String = FileAccess.get_file_as_string(doc_path)
	var measured: String = "%.0f m each way; round trip %.0f s sprinting, %.0f s walking, %.0f s of air" % [path, sprint_rt, walk_rt, air]
	var where: String = "ice field (%.0f, %.0f)" % [at.x, at.y]
	var file: String = "designs/advance-party.md section 11 or data/rules.json sprint_speed"
	if text.is_empty():
		a.info("layout: could not read %s; ice trip %s" % [doc_path, measured])
		return
	var words: Dictionary = {"one": 1.0, "two": 2.0, "three": 3.0, "four": 4.0, "five": 5.0, "six": 6.0, "seven": 7.0, "eight": 8.0, "nine": 9.0, "ten": 10.0}
	var re_dist: RegEx = RegEx.create_from_string("ice field is (\\d+) m from the lander")
	var re_trip: RegEx = RegEx.create_from_string("there and back takes about (\\w+) minutes? of an? (\\w+)-minute tank")
	var m_dist: RegExMatch = re_dist.search(text)
	var m_trip: RegExMatch = re_trip.search(text)
	if m_dist == null or m_trip == null:
		a.add("layout", where, "design section 11 no longer states the ice field's distance and the sprint there and back in the form this check reads", measured, Vector3(at.x, 10.0, at.y), file, 1.0)
		return
	var doc_m: float = m_dist.get_string(1).to_float()
	var doc_trip: float = float(words.get(m_trip.get_string(1), m_trip.get_string(1).to_float())) * 60.0
	var doc_tank: float = float(words.get(m_trip.get_string(2), m_trip.get_string(2).to_float())) * 60.0
	var off: Array[String] = []
	if absf(path - doc_m) > doc_m * 0.02:
		off.append("the design says %.0f m, the route measures %.0f m" % [doc_m, path])
	if absf(sprint_rt - doc_trip) > 30.0:
		off.append("the design says about %.0f s for the sprint there and back, it takes %.0f s" % [doc_trip, sprint_rt])
	if absf(air - doc_tank) > 0.5:
		off.append("the design says a %.0f s tank, rules give %.0f s" % [doc_tank, air])
	if off.is_empty():
		a.note_clean("layout: design section 11 matches the ice trip (%s; the design says %.0f m and about %.0f of %.0f minutes)" % [measured, doc_m, doc_trip / 60.0, doc_tank / 60.0])
	else:
		a.add("layout", where, "design section 11 and the measured ice trip disagree", "; ".join(off) + " (" + measured + ")", Vector3(at.x, 10.0, at.y), file, 1.5)


# --- the player's body --------------------------------------------------------------------------

func _player_body() -> void:
	var cs: CollisionShape3D = _player_shape()
	var cap: CapsuleShape3D = cs.shape as CapsuleShape3D
	var shape_q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	shape_q.shape = cap
	shape_q.collision_mask = a.player.collision_mask
	shape_q.exclude = [a.player.get_rid()]
	var pts: Array[Vector2] = []
	var spawn: Marker3D = a.basin.get_node_or_null(^"player_spawn") as Marker3D
	if spawn != null:
		pts.append(Vector2(spawn.global_position.x, spawn.global_position.z))
	var lander_rect: Rect2 = Rect2(Vector2(Game.data.map.lander_cell), Vector2(5, 5)).grow(cap.radius + 0.05)
	for k: int in range(40):
		pts.append(_on_rect(lander_rect, float(k) / 40.0))
	# The walkway round each deposit that the build keeps clear of crystals.
	var walk: float = float(layout.get("deposit_edge_walk", 0.0))
	var ring: float = maxf(walk - cap.radius - 0.05, 0.0)
	for item: Variant in deposit_info.keys():
		var info: Dictionary = deposit_info[item]
		var r: Rect2 = (info["rect"] as Rect2).grow(ring)
		for k: int in range(48):
			pts.append(_on_rect(r, float(k) / 48.0))
	var route: Array = layout["route"] as Array
	var prev: Vector2 = pts[0]
	for node_v: Variant in route:
		var node: Dictionary = node_v as Dictionary
		var nxt: Vector2 = Vector2(float(node["x"]), float(node["z"]))
		var steps: int = maxi(1, ceili(prev.distance_to(nxt) / 2.0))
		for s: int in range(steps):
			pts.append(prev.lerp(nxt, float(s) / float(steps)))
		prev = nxt
	var stuck: Array[String] = []
	for p: Vector2 in pts:
		var g: Dictionary = _ground_under(p.x, p.y)
		var gy: float = float(g["y"])
		if is_nan(gy):
			continue
		shape_q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, gy + cs.position.y + 0.03, p.y))
		var res: Array[Dictionary] = a.space().intersect_shape(shape_q, 4)
		if not res.is_empty():
			var names: Array[String] = []
			for r: Dictionary in res:
				var sn: CollisionShape3D = Geo.shape_node(r)
				names.append("%s/%s" % [str((r["collider"] as Node).name) if r["collider"] is Node else "body", str(sn.name) if sn != null else "?"])
			stuck.append("(%.1f, %.1f) %s" % [p.x, p.y, ", ".join(names)])
	if stuck.is_empty():
		a.note_clean("the player's capsule fits on the ground at %d points: spawn, round the lander, along each deposit's %.1f m walkway (capsule centre %.2f m out), along the route" % [pts.size(), walk, ring])
	else:
		a.add("player_stuck", "player capsule", "the player's capsule standing on the ground overlaps a collider", "%d of %d points: %s" % [stuck.size(), pts.size(), "; ".join(stuck.slice(0, 6))], Vector3.INF, BUILD_SCRIPT, 4.0, stuck.size())


static func _on_rect(r: Rect2, t: float) -> Vector2:
	var per: float = (r.size.x + r.size.y) * 2.0
	var d: float = t * per
	if d < r.size.x:
		return r.position + Vector2(d, 0.0)
	d -= r.size.x
	if d < r.size.y:
		return Vector2(r.end.x, r.position.y + d)
	d -= r.size.y
	if d < r.size.x:
		return Vector2(r.end.x - d, r.end.y)
	d -= r.size.x
	return Vector2(r.position.x, r.end.y - d)


## Walks the player's capsule into every cluster on build cells from twelve sides and checks where
## the camera ends up: inside a crystal or rock, or within the near plane of one.
func _camera_near_dressing() -> void:
	var cs: CollisionShape3D = _player_shape()
	var head: float = (a.player.get_node(^"Head") as Node3D).position.y
	var near: float = (a.player.get_node(^"Head/Camera3D") as Camera3D).near
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.collision_mask = a.player.collision_mask
	q.exclude = [a.player.get_rid(), terrain_rid]
	var tries: int = 0
	var inside: int = 0
	var inside_at: Vector3 = Vector3.ZERO
	var closest: float = INF
	for item: Variant in deposit_info.keys():
		var info: Dictionary = deposit_info[item]
		var node: Node3D = info["node"]
		var soups: Array[Geo.Soup] = []
		for part: String in ["Crystals", "Rocks"]:
			var mmi: MultiMeshInstance3D = node.get_node_or_null(NodePath(part)) as MultiMeshInstance3D
			if mmi == null:
				continue
			var mm: MultiMesh = mmi.multimesh
			for i: int in range(mm.instance_count):
				var s: Geo.Soup = Geo.Soup.new()
				s.add(Geo.mesh_tris(mm.mesh), mmi.global_transform * mm.get_instance_transform(i))
				soups.append(s)
		var ground: float = float(info["ground"])
		for g: Dictionary in info["groups"] as Array:
			var c: Vector2 = g["c"]
			for k: int in range(12):
				var dir: Vector2 = Vector2(cos(TAU * k / 12.0), sin(TAU * k / 12.0))
				var start: Vector2 = c + dir * 4.0
				var gy: float = terrain.height(start.x, start.y)
				if is_nan(gy):
					continue
				var from: Vector3 = Vector3(start.x, maxf(gy, ground) + cs.position.y + 0.05, start.y)
				q.transform = Transform3D(Basis.IDENTITY, from)
				q.motion = Vector3(c.x - start.x, 0.0, c.y - start.y)
				var frac: PackedFloat32Array = a.space().cast_motion(q)
				if frac[0] >= 1.0:
					continue
				tries += 1
				var stop: Vector3 = from + q.motion * frac[0]
				var cam: Vector3 = stop + Vector3(0.0, head - cs.position.y, 0.0)
				var ahead: Vector3 = cam + q.motion.normalized() * near
				for s: Geo.Soup in soups:
					if not s.box.grow(1.0).has_point(cam):
						continue
					closest = minf(closest, Geo.ray_hit(s, cam, q.motion.normalized()))
					if not s.box.grow(near).has_point(cam) and not s.box.grow(near).has_point(ahead):
						continue
					if Geo.inside(s, cam) or Geo.inside(s, ahead):
						inside += 1
						inside_at = cam
						break
	if inside > 0:
		var f: Runner.Finding = a.add("camera_clip", "deposit crystal clusters", "walking into a cluster puts the camera inside a crystal or rock", "%d of %d walks; one at (%.1f, %.1f, %.1f)" % [inside, tries, inside_at.x, inside_at.y, inside_at.z], inside_at, BUILD_SCRIPT + " (_build_deposit_scenes hulls)", 6.0, inside)
		shots.append({"label": "#%d camera inside a crystal" % f.number, "eye": inside_at, "target": inside_at + Vector3(1.0, -0.1, 0.4), "setup": Callable(), "finding": f.number, "fov": 75.0})
	else:
		a.note_clean("camera: %d walks into the clusters stop with the camera outside every crystal and rock (closest surface ahead %.2f m, near plane %.2f m)" % [tries, closest, near])


# --- dressing gives way -------------------------------------------------------------------------

## Every dressing piece the build grid can reach: deposit crystals, host rocks and ore stones, and
## scatter stones on or next to build and pond cells, each with the outline of its visible mesh.
func _index_pieces() -> void:
	pieces.clear()
	piece_cells.clear()
	var hull_index: Dictionary = {}
	for item: Variant in deposit_info.keys():
		var node: Node3D = (deposit_info[item] as Dictionary)["node"]
		var solid: Node = node.get_node_or_null(^"Solid")
		if solid == null:
			continue
		for c: Node in solid.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs == null or String(cs.name).get_slice_count("__") != 3:
				continue
			var key: String = "%s/%s__%s" % [node.name, String(cs.name).get_slice("__", 0), String(cs.name).get_slice("__", 1)]
			var list: Array = hull_index.get(key, [])
			list.append(cs)
			hull_index[key] = list
		for part: String in ["Crystals", "Rocks", "Gravel"]:
			var mmi: MultiMeshInstance3D = node.get_node_or_null(NodePath(part)) as MultiMeshInstance3D
			if mmi == null:
				continue
			var base: PackedFloat32Array = _base_of(mmi)
			for i: int in range(mmi.multimesh.instance_count):
				var xf: Transform3D = _base_xf(mmi, base, i)
				var shapes: Array = hull_index.get("%s/%s__%d" % [node.name, part, i], [])
				_add_piece(mmi, i, xf, String(item), part, shapes, base)
	for r: Dictionary in scatter_recs:
		var lo: Vector2 = r["vis_lo"]
		var hi: Vector2 = r["vis_hi"]
		if is_inf(lo.x):
			continue
		var reach: bool = false
		for z: int in range(floori(lo.y) - 1, floori(hi.y) + 2):
			for x: int in range(floori(lo.x) - 1, floori(hi.x) + 2):
				var area: StringName = sim.world.area_at(Vector2i(x, z))
				if area == &"build" or area == &"pond":
					reach = true
		if not reach:
			continue
		var mmi2: MultiMeshInstance3D = r["mmi"]
		var base2: PackedFloat32Array = _base_of(mmi2)
		var shapes2: Array = []
		if r["shape"] != null:
			shapes2.append(r["shape"])
		_add_piece(mmi2, int(r["slot"]), r["xf"] as Transform3D, "scatter", str(r["kind"]), shapes2, base2)
	a.info("dressing pieces within reach of the build grid: %d" % pieces.size())


## The instance buffer before the dressing moved any piece, or empty for a part it does not track.
func _base_of(mmi: MultiMeshInstance3D) -> PackedFloat32Array:
	if dressing == null:
		return PackedFloat32Array()
	return dressing.call(&"base_buffer", mmi) as PackedFloat32Array


static func _base_xf(mmi: MultiMeshInstance3D, base: PackedFloat32Array, i: int) -> Transform3D:
	if base.is_empty():
		return mmi.global_transform * mmi.multimesh.get_instance_transform(i)
	var mm: MultiMesh = mmi.multimesh
	var stride: int = 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var o: int = i * stride
	var local: Transform3D = Transform3D(Vector3(base[o], base[o + 4], base[o + 8]), Vector3(base[o + 1], base[o + 5], base[o + 9]), Vector3(base[o + 2], base[o + 6], base[o + 10]), Vector3(base[o + 3], base[o + 7], base[o + 11]))
	return mmi.global_transform * local


func _add_piece(mmi: MultiMeshInstance3D, slot: int, xf: Transform3D, group: String, kind: String, shapes: Array, base: PackedFloat32Array) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var top: float = 0.0
	for v: Vector3 in Geo.mesh_verts(mmi.multimesh.mesh):
		var w: Vector3 = xf * v
		var g: float = terrain.height(w.x, w.z)
		if is_nan(g) or w.y <= g + 0.01:
			continue
		pts.append(Vector2(w.x, w.z))
		top = maxf(top, w.y - g)
	if pts.is_empty():
		return
	var hull_v: PackedVector2Array = _closed_hull(pts)
	# A side that runs from a buried corner to one in the air meets the ground between them, and that
	# point is part of what the player sees standing on a cell.
	var tris: PackedVector3Array = Geo.mesh_tris(mmi.multimesh.mesh)
	var world_c: PackedVector3Array = PackedVector3Array()
	var over: PackedFloat32Array = PackedFloat32Array()
	world_c.resize(tris.size())
	over.resize(tris.size())
	for k: int in range(tris.size()):
		var w: Vector3 = xf * tris[k]
		world_c[k] = w
		over[k] = w.y - terrain.height(w.x, w.z) - 0.01
	var foot_pts: PackedVector2Array = PackedVector2Array()
	for t: int in range(0, tris.size(), 3):
		for k: int in range(3):
			var i0: int = t + k
			var i1: int = t + (k + 1) % 3
			if is_nan(over[i0]) or is_nan(over[i1]) or (over[i0] > 0.0) == (over[i1] > 0.0):
				continue
			var c: Vector3 = world_c[i0].lerp(world_c[i1], over[i0] / (over[i0] - over[i1]))
			foot_pts.append(Vector2(c.x, c.z))
	pts.append_array(foot_pts)
	var hull: PackedVector2Array = _closed_hull(pts)
	if hull.size() < 3:
		return
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for p: Vector2 in hull:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var idx: int = pieces.size()
	var full_scale: float = _local_xf(mmi, base, slot).basis.get_scale().x
	pieces.append({"mmi": mmi, "slot": slot, "xf": xf, "group": group, "kind": kind, "shapes": shapes, "hull": hull, "hull_v": hull_v, "foot": _closed_hull(foot_pts), "top": top, "scale": full_scale, "c": (lo + hi) * 0.5})
	for z: int in range(floori(lo.y), floori(hi.y) + 1):
		for x: int in range(floori(lo.x), floori(hi.x) + 1):
			var cell: Vector2i = Vector2i(x, z)
			var list: PackedInt32Array = piece_cells.get(cell, PackedInt32Array())
			list.append(idx)
			piece_cells[cell] = list


## Convex hull of `pts` without the repeated first point; the points themselves when fewer than three.
static func _closed_hull(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.remove_at(hull.size() - 1)
	return hull


static func _local_xf(mmi: MultiMeshInstance3D, base: PackedFloat32Array, i: int) -> Transform3D:
	if base.is_empty():
		return mmi.multimesh.get_instance_transform(i)
	return mmi.global_transform.affine_inverse() * _base_xf(mmi, base, i)


## How much of its full size piece `p` is drawn at now, 0 to 1.
func _shown(p: Dictionary) -> float:
	var mmi: MultiMeshInstance3D = p["mmi"]
	var now: float = mmi.multimesh.get_instance_transform(int(p["slot"])).basis.get_scale().x
	return now / maxf(float(p["scale"]), 0.0001)


func _hulls_on(p: Dictionary) -> int:
	var n: int = 0
	for s: Variant in p["shapes"] as Array:
		var cs: CollisionShape3D = s as CollisionShape3D
		if cs != null and not cs.disabled:
			n += 1
	return n


## The dressing's rule (scripts/world/deposit_dressing.gd _touches): a piece gives way when what it
## shows over the ground meets a held cell, or its corners above the ground come within `reach` of it.
func _must_give(p: Dictionary, cell: Vector2i, reach: float) -> bool:
	return _gap_hull(p["hull"] as PackedVector2Array, cell) <= 0.001 or _gap_hull(p["hull_v"] as PackedVector2Array, cell) <= reach + 0.001


## Distance from piece `p`'s visible outline to the cell square `cell`, 0 when they overlap.
func _gap_to_cell(p: Dictionary, cell: Vector2i) -> float:
	return _gap_hull(p["hull"] as PackedVector2Array, cell)


## Distance from the outline `hull` (a polygon, or one or two points when little of a piece shows)
## to the cell square `cell`, 0 when they overlap, INF for no outline.
static func _gap_hull(hull: PackedVector2Array, cell: Vector2i) -> float:
	if hull.is_empty():
		return INF
	var sq: PackedVector2Array = PackedVector2Array([Vector2(cell), Vector2(cell.x + 1, cell.y), Vector2(cell.x + 1, cell.y + 1), Vector2(cell.x, cell.y + 1)])
	if hull.size() >= 3 and not Geometry2D.intersect_polygons(hull, sq).is_empty():
		return 0.0
	if hull.size() == 2 and not Geometry2D.intersect_polyline_with_polygon(hull, sq).is_empty():
		return 0.0
	var best: float = INF
	for v: Vector2 in hull:
		var cx: float = clampf(v.x, float(cell.x), float(cell.x + 1))
		var cz: float = clampf(v.y, float(cell.y), float(cell.y + 1))
		best = minf(best, v.distance_to(Vector2(cx, cz)))
	if hull.size() >= 2:
		for v: Vector2 in sq:
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(v, hull[hull.size() - 1], hull[0])
			best = minf(best, v.distance_to(cp))
			for k: int in range(hull.size() - 1):
				best = minf(best, v.distance_to(Geometry2D.get_closest_point_to_segment(v, hull[k], hull[k + 1])))
	return best


## Distance from piece `p`'s visible outline to the nearest cell in `held`, INF past 3 cells.
func _near_held(p: Dictionary, held: Dictionary, outline: String = "hull") -> float:
	var near: float = INF
	var hull: PackedVector2Array = p[outline]
	if hull.is_empty():
		return INF
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for v: Vector2 in hull:
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	for z: int in range(floori(lo.y) - 3, floori(hi.y) + 4):
		for x: int in range(floori(lo.x) - 3, floori(hi.x) + 4):
			var cell: Vector2i = Vector2i(x, z)
			if held.has(cell):
				near = minf(near, _gap_hull(hull, cell))
	return near


## Cells held by entities, the lander too: cell -> entity id.
func _held_cells() -> Dictionary:
	var held: Dictionary = {}
	for e: Dictionary in sim.entities():
		var id: int = int(e["id"])
		var def: GameData.MachineDef = sim.data.machine(e["def"] as StringName)
		for cell: Vector2i in Grid.footprint(def.size, e["origin"] as Vector2i, int(e["rotation"])):
			held[cell] = id
	return held


## One machine and one belt run per deposit, built in one game and as blueprints in another. After
## the dressing settles every piece that meets a held cell, or whose corners above the ground come
## within reach of one, must be gone with its hulls off; a piece left because only its foot comes
## near must not pass through the machine; after the entities go every piece must be back at full
## size with its hulls on.
func _gives_way() -> void:
	if dressing == null:
		a.add("dressing_missing", "Basin/Dressing", "the basin has no dressing node, so nothing gives way", "", Vector3.INF, DRESSING_SCRIPT, 9.0)
		return
	var reach: float = float(dressing.get(&"clearance"))
	var tiles: Array[Image] = []
	var back_tiles: Array[Image] = []
	var foot_tiles: Array[Image] = []
	for pass_i: int in range(2):
		var blueprint: bool = pass_i == 1
		var label: String = "blueprints" if blueprint else "built"
		Game.new_game({"all_unlocked": true} if blueprint else Runner.FREE)
		await a.settle_dressing()
		var lander_held: Dictionary = _held_cells()
		var drills: Array[int] = []
		var placed: Array[int] = []
		for item: Variant in deposit_info.keys():
			var r: Rect2 = (deposit_info[item] as Dictionary)["rect"]
			var x0: int = int(r.position.x)
			var z0: int = int(r.position.y)
			var ex: int = int(r.end.x)
			var ez: int = int(r.end.y)
			var cz: int = int(r.get_center().y)
			if not blueprint:
				drills.append(a.place(&"drill", Vector2i(ex - 3, cz - 1), Grid.E))
				for z: int in range(z0 - 3, ez + 3):
					placed.append(a.place(&"belt", Vector2i(ex + 1, z), Grid.S))
			else:
				drills.append(a.place(&"drill", Vector2i(x0 + 1, cz - 1), Grid.W))
				for x: int in range(x0 - 3, ex + 3):
					placed.append(a.place(&"belt", Vector2i(x, z0 - 2), Grid.E))
		placed.append_array(drills)
		# The mesh test must see a machine in dressing before the dressing has moved.
		var control: Array[String] = []
		var d0: Node3D = a.view(drills[0]) if not drills.is_empty() else null
		if d0 != null:
			control = _pieces_through(a.view_soup(drills[0]), Vector2(d0.global_position.x, d0.global_position.z), 3.0)
		a.info("gives way (%s): before the dressing moves, the first drill's mesh passes through %d pieces (a check that the mesh test sees crossings)" % [label, control.size()])
		var waited: float = await a.settle_dressing()
		var held: Dictionary = _held_cells()
		var stays: Dictionary = {}
		var hull_on: Array[String] = []
		var half: int = 0
		var far: int = 0
		var far_worst: float = 0.0
		var far_at: Vector2 = Vector2.ZERO
		var far_v: int = 0
		# The piece that gave way farthest from every held cell by its corners above the ground.
		var far_v_pick: Dictionary = {}
		# Pieces whose foot comes within reach of a held cell while their standing corners stay
		# farther, which the dressing leaves: "piece:entity" -> [piece, entity, gap].
		var edge_left: Dictionary = {}
		var checked: Dictionary = {}
		for cell_v: Variant in held.keys():
			var cell: Vector2i = cell_v
			for dz: int in range(-1, 2):
				for dx: int in range(-1, 2):
					for pi: int in piece_cells.get(cell + Vector2i(dx, dz), PackedInt32Array()):
						var p: Dictionary = pieces[pi]
						if _gap_to_cell(p, cell) > reach + 0.001:
							continue
						checked[pi] = true
						var s: float = _shown(p)
						if not _must_give(p, cell, reach):
							if s > GONE:
								edge_left["%d:%d" % [pi, int(held[cell])]] = [pi, int(held[cell]), _gap_to_cell(p, cell)]
							continue
						if s > GONE:
							var id: int = int(held[cell])
							var what: String = "%s on %s" % [str(sim.def_of(id).id), str(p["group"])]
							var rec: Dictionary = stays.get(what, {"n": 0, "top": 0.0, "at": Vector2.ZERO, "ids": {}})
							if not (rec["ids"] as Dictionary).has(pi):
								(rec["ids"] as Dictionary)[pi] = true
								rec["n"] = int(rec["n"]) + 1
								if float(p["top"]) > float(rec["top"]):
									rec["top"] = float(p["top"])
									rec["at"] = p["c"]
							stays[what] = rec
						if s > GONE and s < BACK:
							half += 1
		for pi: int in range(pieces.size()):
			var p: Dictionary = pieces[pi]
			var s: float = _shown(p)
			if s <= GONE and _hulls_on(p) > 0:
				hull_on.append("%s %s slot %d" % [str(p["group"]), str(p["kind"]), int(p["slot"])])
			if s >= BACK:
				continue
			var near: float = _near_held(p, held)
			if not checked.has(pi) and near > GIVE_WAY_FAR:
				far += 1
				if near > far_worst and not is_inf(near):
					far_worst = near
					far_at = p["c"]
			# The same with only the corners above the ground, as the first rounds measured it.
			var near_v: float = _near_held(p, held, "hull_v")
			if near_v > GIVE_WAY_FAR:
				far_v += 1
			if not is_inf(near_v) and near_v > float(far_v_pick.get("near_v", -1.0)):
				far_v_pick = {"pi": pi, "near_v": near_v, "near": near, "cell": _nearest_cell(p["foot"] as PackedVector2Array, held)}
		a.info("gives way (%s): %d entities placed, dressing settled %.2f s later; %d pieces within %.2f m of a held cell" % [label, placed.size(), waited, checked.size(), reach])
		for what: Variant in stays.keys():
			var rec: Dictionary = stays[what]
			var at: Vector2 = rec["at"]
			var cls: String = "dressing_on_build" if str(what).begins_with("belt") else "dressing_through_machine"
			var f: Runner.Finding = a.add(cls, "%s (%s) near (%.1f, %.1f)" % [str(what), label, at.x, at.y], "dressing that meets a held cell, or whose corners above the ground come within %.2f m of one, is still drawn after the dressing settled, so the machine stands in it" % reach, "%d pieces, tallest %.2f m" % [int(rec["n"]), float(rec["top"])], Vector3(at.x, 0.0, at.y), DRESSING_SCRIPT, 6.0 + float(rec["top"]) * 2.0, int(rec["n"]))
			shots.append({"label": "#%d dressing left under a %s" % [f.number, str(what)], "eye": Vector3(at.x + 3.0, 2.2, at.y + 3.0), "target": Vector3(at.x, 0.3, at.y), "setup": _restage.bind(blueprint), "finding": f.number})
		if stays.is_empty():
			a.note_clean("gives way (%s): every piece that meets a held cell, or whose corners above the ground come within %.2f m of one, is gone %.2f s after placing" % [label, reach, waited])
		# Pieces the dressing keeps because only their foot comes near: does the machine's mesh pass
		# through them?
		var edge_cross: Array[String] = []
		var edge_close: float = INF
		var edge_at: Vector2 = Vector2.ZERO
		for k: Variant in edge_left.keys():
			var row: Array = edge_left[k]
			var p: Dictionary = pieces[int(row[0])]
			edge_close = minf(edge_close, float(row[2]))
			var ps: Geo.Soup = _piece_soup(p)
			var ms: Geo.Soup = a.view_soup(int(row[1]))
			if ms.count() == 0 or not ps.box.intersects(ms.box):
				continue
			var n: int = Geo.crossings(ps, ms, ps.box.intersection(ms.box).grow(0.01), 50)
			if n > 0:
				edge_cross.append("%s %s #%d (%d crossings with the %s)" % [str(p["group"]), str(p["kind"]), int(p["slot"]), n, str(sim.def_of(int(row[1])).id)])
				edge_at = p["c"]
		a.info("gives way (%s): %d pieces stay because only their foot comes within %.2f m of a held cell (closest %.2f m); %d of them pass through the machine's mesh" % [label, edge_left.size(), reach, edge_close if not is_inf(edge_close) else 0.0, edge_cross.size()])
		if not edge_cross.is_empty():
			a.add("dressing_through_machine", "dressing (%s) near (%.1f, %.1f)" % [label, edge_at.x, edge_at.y], "a piece the dressing keeps, because only its foot comes near the cell, passes through the machine there", ", ".join(edge_cross.slice(0, 4)), Vector3(edge_at.x, 0.0, edge_at.y), DRESSING_SCRIPT + " (_touches: clearance on the corners above the ground only)", 4.0, edge_cross.size())
		if half > 0:
			a.add("dressing_stuck", "dressing (%s)" % label, "pieces stop part way through shrinking", "%d pieces" % half, Vector3.INF, DRESSING_SCRIPT, 3.0, half)
		if not hull_on.is_empty():
			a.add("dressing_hull", "dressing hulls (%s)" % label, "a piece that gave way keeps its hull, so the player bumps into nothing there", "%d pieces: %s" % [hull_on.size(), ", ".join(hull_on.slice(0, 4))], Vector3.INF, DRESSING_SCRIPT + " (_set_scale)", 5.0, hull_on.size())
		else:
			a.note_clean("gives way (%s): every piece that is gone has its hulls off" % label)
		a.info("gives way (%s): with outlines from the corners above the ground only, %d pieces would count as giving way from more than %.2f m; with the points where their sides enter the ground, %d" % [label, far_v, GIVE_WAY_FAR, far])
		if far > 0:
			a.add("dressing_far", "dressing (%s) near (%.1f, %.1f)" % [label, far_at.x, far_at.y], "pieces give way though no held cell is within %.2f m of them" % GIVE_WAY_FAR, "%d pieces; farthest %.2f m from the nearest held cell" % [far, far_worst], Vector3(far_at.x, 0.0, far_at.y), DRESSING_SCRIPT + " (_touches uses the mesh bounds)", 1.0 + far_worst, far)
		else:
			a.note_clean("gives way (%s): no piece farther than %.2f m from a held cell gave way (outline includes where each side enters the ground)" % [label, GIVE_WAY_FAR])
		if blueprint:
			_hologram_check()
		if a.sheets_on:
			# Let the machines' build animation finish before the pictures.
			await a.get_tree().create_timer(1.5).timeout
			for item: Variant in deposit_info.keys():
				var info: Dictionary = deposit_info[item]
				var r: Rect2 = info["rect"]
				var y: float = float(info["ground"])
				if not blueprint:
					a.aim(Vector3(r.end.x + 7.0, y + 4.0, r.get_center().y + 7.0), Vector3(r.end.x - 0.5, y + 0.3, r.get_center().y - 0.5), 55.0)
				else:
					a.aim(Vector3(r.position.x - 6.0, y + 4.0, r.position.y - 8.0), Vector3(r.position.x + 1.5, y + 0.3, r.position.y - 1.0), 55.0)
				tiles.append(await a.capture("%s: drill and belt run %s, dressing settled" % [str(item), label], 600, 400))
		for id: int in placed:
			if id != 0:
				Game.send(Cmd.remove(id))
		var back_wait: float = await a.settle_dressing()
		var not_back: int = 0
		var not_back_at: Vector2 = Vector2.ZERO
		var hull_off: int = 0
		var by_lander: int = 0
		for p: Dictionary in pieces:
			if _near_held(p, lander_held) <= 0.001 or _near_held(p, lander_held, "hull_v") <= reach + 0.001:
				by_lander += 1
				continue
			if _shown(p) < BACK:
				not_back += 1
				not_back_at = p["c"]
			if _hulls_on(p) < (p["shapes"] as Array).size():
				hull_off += 1
		a.info("gives way (%s): %d pieces stay hidden beside the lander" % [label, by_lander])
		if a.sheets_on and not blueprint:
			for item: Variant in deposit_info.keys():
				var info: Dictionary = deposit_info[item]
				var r: Rect2 = info["rect"]
				var y: float = float(info["ground"])
				a.aim(Vector3(r.end.x + 7.0, y + 4.0, r.get_center().y + 7.0), Vector3(r.end.x - 0.5, y + 0.3, r.get_center().y - 0.5), 55.0)
				back_tiles.append(await a.capture("%s: drill and belts removed, dressing back" % str(item), 600, 400))
		var pick: Dictionary = far_v_pick
		if not pick.is_empty():
			var pp: Dictionary = pieces[int(pick["pi"])]
			a.info("gives way (%s): footprint picture of %s %s #%d at (%.2f, %.2f), %.2f m tall: %.2f m from %s with corners above the ground only, %.2f m with the points where its sides enter the ground, which reach %.3f m into the cell" % [label, str(pp["group"]), str(pp["kind"]), int(pp["slot"]), (pp["c"] as Vector2).x, (pp["c"] as Vector2).y, float(pp["top"]), float(pick["near_v"]), a.fmt_cell(pick["cell"] as Vector2i), float(pick["near"]), _into_cell(pp["foot"] as PackedVector2Array, pick["cell"] as Vector2i)])
		if a.sheets_on and not pick.is_empty():
			foot_tiles.append_array(await _foot_claim_tiles(pick, held, label))
		if not_back > 0 or hull_off > 0:
			a.add("dressing_return","dressing (%s) near (%.1f, %.1f)" % [label, not_back_at.x, not_back_at.y], "after the machines are removed some dressing does not come back", "%d pieces below full size, %d with hulls still off, %.2f s after removal" % [not_back, hull_off, back_wait], Vector3(not_back_at.x, 0.0, not_back_at.y), DRESSING_SCRIPT, 4.0, not_back + hull_off)
		else:
			a.note_clean("gives way (%s): %.2f s after the entities were removed every piece is back at full size with its hulls on" % [label, back_wait])
	if a.sheets_on and not tiles.is_empty():
		a.save_sheet("deposits.png", tiles, 3)
		a.save_sheet("deposits_back.png", back_tiles, 3)
	if a.sheets_on and not foot_tiles.is_empty():
		a.save_sheet("dressing_foot.png", foot_tiles, 2)


## Two pictures of piece `pick` beside its nearest held cell, the piece back at full size: from above
## with its outlines (yellow from the corners above the ground, red where its sides enter the
## ground, blue the held cell), and a cut through its foot toward that cell to scale.
func _foot_claim_tiles(pick: Dictionary, held: Dictionary, label: String) -> Array[Image]:
	var out: Array[Image] = []
	var p: Dictionary = pieces[int(pick["pi"])]
	var cell: Vector2i = pick["cell"]
	var foot: PackedVector2Array = p["foot"]
	var fc: Vector2 = p["c"]
	if not foot.is_empty():
		fc = Vector2.ZERO
		for v: Vector2 in foot:
			fc += v
		fc /= float(foot.size())
	var gy: float = terrain.height(fc.x, fc.y)
	a.clear_marks()
	_loop(p["hull_v"] as PackedVector2Array, gy + 0.03, Color(1.0, 0.85, 0.1))
	_loop(foot, gy + 0.04, Color(1.0, 0.15, 0.1))
	for c_v: Variant in held.keys():
		var c: Vector2i = c_v
		if absi(c.x - cell.x) <= 2 and absi(c.y - cell.y) <= 2:
			a.outline(Rect2(Vector2(c), Vector2.ONE), gy + 0.05, Color(0.2, 0.5, 1.0), 0.03)
	# Frame the whole outline and the cell, with room under the caption.
	var frame: Rect2 = Rect2(Vector2(cell), Vector2.ONE)
	for v: Vector2 in p["hull"] as PackedVector2Array:
		frame = frame.expand(v)
	var span: float = maxf(frame.size.y, frame.size.x / 1.5) * 1.3 + 0.8
	a.top(Vector3(frame.get_center().x, gy, frame.get_center().y - span * 0.06), span)
	var what: String = "%s %s #%d" % [str(p["group"]), str(p["kind"]).to_lower(), int(p["slot"])]
	out.append(await a.capture("%s (%s) from above\nyellow corners %.2f m, red foot %.2f m off" % [what, label, float(pick["near_v"]), float(pick["near"])], 600, 400))
	a.clear_marks()
	var d: Vector2 = Vector2(cell) + Vector2(0.5, 0.5) - fc
	var dir: Vector3 = Vector3(signf(d.x), 0.0, 0.0) if absf(d.x) >= absf(d.y) else Vector3(0.0, 0.0, signf(d.y))
	var near_t: float = 0.0
	var far_t: float = 0.0
	if dir.x != 0.0:
		near_t = (float(cell.x) - fc.x) if dir.x > 0.0 else (fc.x - float(cell.x + 1))
		far_t = near_t + 1.0
	else:
		near_t = (float(cell.y) - fc.y) if dir.z > 0.0 else (fc.y - float(cell.y + 1))
		far_t = near_t + 1.0
	var soup: Geo.Soup = Geo.Soup.new()
	soup.add(Geo.mesh_tris((p["mmi"] as MultiMeshInstance3D).multimesh.mesh), p["xf"] as Transform3D)
	soup.bucket(0.25)
	var img: Image = _cut_picture(soup, Vector3(fc.x, gy, fc.y), dir, -1.2, far_t + 0.3, float(p["top"]) + 0.6, PackedFloat32Array([near_t, far_t]))
	var pic: TextureRect = TextureRect.new()
	pic.texture = ImageTexture.create_from_image(img)
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	a.shot.add_child(pic)
	a.shot.move_child(pic, a.caption.get_index())
	out.append(await a.capture("cut through its foot toward the cell\nblue lines cell edges, grid 0.25 m", 600, 400))
	pic.queue_free()
	return out


## Piece `p`'s triangles as drawn now.
func _piece_soup(p: Dictionary) -> Geo.Soup:
	var ps: Geo.Soup = Geo.Soup.new()
	var mmi: MultiMeshInstance3D = p["mmi"]
	ps.add(Geo.mesh_tris(mmi.multimesh.mesh), mmi.global_transform * mmi.multimesh.get_instance_transform(int(p["slot"])))
	return ps


## Shown dressing pieces within `radius` of `at` whose mesh passes through `soup`.
func _pieces_through(soup: Geo.Soup, at: Vector2, radius: float) -> Array[String]:
	var out: Array[String] = []
	if soup.count() == 0:
		return out
	for p: Dictionary in pieces:
		if (p["c"] as Vector2).distance_to(at) > radius or _shown(p) <= GONE:
			continue
		var ps: Geo.Soup = _piece_soup(p)
		if not ps.box.intersects(soup.box):
			continue
		var n: int = Geo.crossings(ps, soup, ps.box.intersection(soup.box).grow(0.01), 50)
		if n > 0:
			out.append("%s %s #%d (%d crossings)" % [str(p["group"]), str(p["kind"]).to_lower(), int(p["slot"]), n])
	return out


## How far the deepest of `pts` lies inside the cell square `cell`; 0 when none is inside.
static func _into_cell(pts: PackedVector2Array, cell: Vector2i) -> float:
	var deepest: float = 0.0
	for v: Vector2 in pts:
		var d: float = minf(minf(v.x - float(cell.x), float(cell.x + 1) - v.x), minf(v.y - float(cell.y), float(cell.y + 1) - v.y))
		deepest = maxf(deepest, d)
	return deepest


## Nearest cell of `held` to the outline `hull`.
func _nearest_cell(hull: PackedVector2Array, held: Dictionary) -> Vector2i:
	var best: float = INF
	var best_c: Vector2i = Vector2i.ZERO
	for c_v: Variant in held.keys():
		var c: Vector2i = c_v
		var g: float = _gap_hull(hull, c)
		if g < best:
			best = g
			best_c = c
	return best_c


## A closed outline on the ground drawn as thin bars over everything.
func _loop(pts: PackedVector2Array, y: float, color: Color) -> void:
	var mat: StandardMaterial3D = a.unlit(color)
	for i: int in range(pts.size()):
		var p0: Vector3 = Vector3(pts[i].x, y, pts[i].y)
		var p1: Vector3 = Vector3(pts[(i + 1) % pts.size()].x, y, pts[(i + 1) % pts.size()].y)
		if p0.distance_to(p1) < 0.001:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.025, 0.01, p0.distance_to(p1) + 0.025)
		mi.mesh = box
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.marks.add_child(mi)
		mi.global_position = (p0 + p1) * 0.5
		mi.look_at(p1, Vector3.UP)


## Rebuilds the gives-way layout for a close-up.
func _restage(blueprint: bool) -> void:
	Game.new_game({"all_unlocked": true} if blueprint else Runner.FREE)
	for item: Variant in deposit_info.keys():
		var r: Rect2 = (deposit_info[item] as Dictionary)["rect"]
		var cz: int = int(r.get_center().y)
		if not blueprint:
			a.place(&"drill", Vector2i(int(r.end.x) - 3, cz - 1), Grid.E)
			for z: int in range(int(r.position.y) - 3, int(r.end.y) + 3):
				a.place(&"belt", Vector2i(int(r.end.x) + 1, z), Grid.S)
		else:
			a.place(&"drill", Vector2i(int(r.position.x) + 1, cz - 1), Grid.W)
			for x: int in range(int(r.position.x) - 3, int(r.end.x) + 3):
				a.place(&"belt", Vector2i(x, int(r.position.y) - 2), Grid.E)


## Blueprint holograms against the dressing still drawn round them.
func _hologram_check() -> void:
	var hits: Array[String] = []
	var deepest: float = 0.0
	var at: Vector3 = Vector3.ZERO
	var tested: int = 0
	for e: Dictionary in sim.entities():
		var id: int = int(e["id"])
		if id == sim.lander_id() or bool(e["built"]):
			continue
		var soup: Geo.Soup = a.view_soup(id, ["Held", "Lamp"])
		if soup.count() == 0:
			continue
		tested += 1
		var box: AABB = soup.box
		var n_hit: int = 0
		var seen: Dictionary = {}
		for z: int in range(floori(box.position.z) - 1, floori(box.end.z) + 2):
			for x: int in range(floori(box.position.x) - 1, floori(box.end.x) + 2):
				for pi: int in piece_cells.get(Vector2i(x, z), PackedInt32Array()):
					if seen.has(pi):
						continue
					seen[pi] = true
					var p: Dictionary = pieces[pi]
					if _shown(p) <= GONE:
						continue
					var mmi: MultiMeshInstance3D = p["mmi"]
					var ds: Geo.Soup = Geo.Soup.new()
					ds.add(Geo.mesh_tris(mmi.multimesh.mesh), mmi.global_transform * mmi.multimesh.get_instance_transform(int(p["slot"])))
					if not ds.box.intersects(box):
						continue
					var cross: int = Geo.crossings(soup, ds, box.intersection(ds.box).grow(0.01), 1)
					if cross > 0:
						n_hit += 1
						var d: float = minf(ds.box.end.y, box.end.y) - maxf(ds.box.position.y, box.position.y)
						if d > deepest:
							deepest = d
							at = ds.box.get_center()
		if n_hit > 0:
			hits.append("%s at %s: %d pieces" % [str(e["def"]), a.fmt_cell(e["origin"] as Vector2i), n_hit])
	if not hits.is_empty():
		a.add("hologram_clip", "blueprints on the deposits", "blueprint holograms pass through dressing still drawn after it settled", "%d of %d blueprints: %s; overlap up to %.2f m tall" % [hits.size(), tested, "; ".join(hits.slice(0, 4)), deepest], at, DRESSING_SCRIPT, 4.0 + deepest * 2.0, hits.size())
	else:
		a.note_clean("holograms: %d blueprints, none passes through dressing after it settled" % tested)


## A crystal that gave way to a belt grows back while the player stands where it was.
func _regrow_round_player() -> void:
	Game.new_game(Runner.FREE)
	await a.frames(3)
	var cs: CollisionShape3D = _player_shape()
	var radius: float = (cs.shape as CapsuleShape3D).radius
	# The tallest crystal with a hull on a build cell outside an ore patch in the crater.
	var pick: int = -1
	for pi: int in range(pieces.size()):
		var p: Dictionary = pieces[pi]
		if str(p["kind"]) != "Crystals" or (p["shapes"] as Array).is_empty() or str(p["group"]) == "scatter":
			continue
		var pc: Vector2 = p["c"]
		var cell: Vector2i = Vector2i(floori(pc.x), floori(pc.y))
		if sim.world.area_at(cell) != &"build" or sim.deposit_at(cell) != &"" or pc.length() > 100.0:
			continue
		if pick < 0 or float(p["top"]) > float(pieces[pick]["top"]):
			pick = pi
	if pick < 0:
		a.info("regrow: no crystal with a hull on a build cell")
		return
	# Case 1: the player stands on the belt over the crystal's middle and takes the belt away.
	# Case 2: the player stands beside the belt, inside the crystal's outline.
	var cases: Array[Dictionary] = []
	var p: Dictionary = pieces[pick]
	var pc: Vector2 = p["c"]
	var gy: float = terrain.height(pc.x, pc.y)
	cases.append({"p": p, "cell": Vector2i(floori(pc.x), floori(pc.y)), "foot": Vector3(pc.x, gy + belt_top + 0.02, pc.y), "label": "on the belt"})
	var side: Dictionary = {}
	for pi: int in range(pieces.size()):
		var q: Dictionary = pieces[pi]
		if str(q["kind"]) != "Crystals" or (q["shapes"] as Array).is_empty() or str(q["group"]) == "scatter" or float(q["top"]) < 1.0:
			continue
		var qc: Vector2 = q["c"]
		var cell: Vector2i = Vector2i(floori(qc.x), floori(qc.y))
		if sim.world.area_at(cell) != &"build" or sim.deposit_at(cell) != &"" or qc.length() > 100.0:
			continue
		var belt_rect: Rect2 = Rect2(Vector2(cell), Vector2.ONE).grow(radius + 0.05)
		for k: int in range(64):
			var ang: float = TAU * float(k) / 16.0
			var s: Vector2 = qc + Vector2(cos(ang), sin(ang)) * 0.15 * float(k / 16 + 1)
			if not belt_rect.has_point(s) and Geometry2D.is_point_in_polygon(s, q["hull"] as PackedVector2Array):
				side = {"p": q, "cell": cell, "foot": Vector3(s.x, terrain.height(s.x, s.y) + 0.02, s.y), "label": "beside the belt"}
				break
		if not side.is_empty():
			break
	if not side.is_empty():
		cases.append(side)
	else:
		a.info("regrow: no crystal over 1 m has room to stand inside its outline and off its cell")
	var tiles: Array[Image] = []
	for c: Dictionary in cases:
		Game.new_game(Runner.FREE)
		await a.frames(3)
		var r: Dictionary = await _regrow_case(c["p"] as Dictionary, c["cell"] as Vector2i, c["foot"] as Vector3)
		var cp: Dictionary = c["p"]
		var cc: Vector2 = cp["c"]
		var came: String = "the hull stayed off for all 120 physics frames after the belt went, with the player there"
		if int(r["on"]) >= 0:
			came = "the hull came back %d physics frames after the belt went, with the player at (%.2f, %.2f, %.2f)" % [int(r["on"]), (r["at_on"] as Vector3).x, (r["at_on"] as Vector3).y, (r["at_on"] as Vector3).z]
		var txt: String = "player %s at (%.2f, %.2f) where a %.2f m %s crystal stood; %s; overlap with dressing hulls up to %.2f m (%s); camera inside the crystal on %d frames, body centre on %d; pushed %.2f m sideways after the hull came on" % [str(c["label"]), (c["foot"] as Vector3).x, (c["foot"] as Vector3).z, float(cp["top"]), str(cp["group"]), came, float(r["depth"]), ", ".join(r["names"] as Array[String]), int(r["cam"]), int(r["body"]), float(r["pushed"])]
		a.info("regrow: " + txt)
		var bad: bool = float(r["depth"]) > 0.01 or int(r["cam"]) > 0 or int(r["body"]) > 0 or float(r["pushed"]) > 0.1
		if bad:
			var f: Runner.Finding = a.add("regrow_inside", "%s crystal near (%.1f, %.1f), player %s" % [str(cp["group"]), cc.x, cc.y, str(c["label"])], "a crystal grows back round the player standing where it was: it grows through the player's body and its hull comes back with the player inside", txt, Vector3(cc.x, gy, cc.y), DRESSING_SCRIPT + " (_refresh grows pieces back with no check for the player)", 7.0 + float(r["pushed"]), 1)
			if a.sheets_on:
				var at_on: Vector3 = r["at_on"]
				var fig: MeshInstance3D = a.figure(at_on)
				fig.material_override = a.unlit(Color(0.2, 0.75, 1.0, 0.5))
				var cgy: float = terrain.height(cc.x, cc.y)
				a.aim(Vector3(cc.x + 3.2, cgy + 2.0, cc.y + 3.2), Vector3(cc.x, cgy + 0.8, cc.y), 50.0)
				tiles.append(await a.capture("#%d %s: blue = player as the hull came on" % [f.number, str(c["label"])], 600, 400))
				a.clear_stage()
				var head: Vector3 = at_on + Vector3(0.0, (a.player.get_node(^"Head") as Node3D).position.y, 0.0)
				var look: Vector3 = Vector3(cc.x, cgy + 0.8, cc.y)
				a.aim(head, look + Vector3(0.0, 0.0, 0.001), 75.0)
				tiles.append(await a.capture("#%d %s: the player's eye then" % [f.number, str(c["label"])], 600, 400))
		else:
			a.note_clean("regrow: " + txt)
	if not tiles.is_empty():
		a.save_sheet("regrow.png", tiles, 2)
	Game.new_game(Runner.FREE)
	await a.frames(3)


## Builds a belt on `cell`, stands the player at `foot` once the crystal has given way, removes the
## belt and follows the player frame by frame while piece `p` grows back.
func _regrow_case(p: Dictionary, cell: Vector2i, foot: Vector3) -> Dictionary:
	var belt: int = a.place(&"belt", cell, Grid.E)
	await a.settle_dressing()
	var pc: Vector2 = p["c"]
	await _put_player(foot, atan2(-(pc.x - foot.x), -(pc.y - foot.z)), -0.2, 10)
	Game.send(Cmd.remove(belt))
	var mmi: MultiMeshInstance3D = p["mmi"]
	var on: int = -1
	var at_on: Vector3 = a.player.global_position
	var depth: float = 0.0
	var names: Array[String] = []
	var cam: int = 0
	var body: int = 0
	for f: int in range(120):
		await a.physics_frames(1)
		if on < 0 and _hulls_on(p) > 0:
			on = f
			at_on = a.player.global_position
		var o: Dictionary = _player_overlap()
		if bool(o["dressing"]):
			depth = maxf(depth, float(o["depth"]))
			for nm: String in o["names"] as Array[String]:
				if not names.has(nm):
					names.append(nm)
		if _shown(p) > GONE:
			var cr: Geo.Soup = Geo.Soup.new()
			cr.add(Geo.mesh_tris(mmi.multimesh.mesh), mmi.global_transform * mmi.multimesh.get_instance_transform(int(p["slot"])))
			if Geo.inside(cr, (a.player.get_node(^"Head") as Node3D).global_position):
				cam += 1
			if Geo.inside(cr, a.player.global_position + Vector3(0.0, 0.9, 0.0)):
				body += 1
		if on >= 0 and f > on + 60:
			break
	var end: Vector3 = a.player.global_position
	var pushed: float = Vector2(end.x - at_on.x, end.z - at_on.z).length() if on >= 0 else 0.0
	return {"on": on, "at_on": at_on, "depth": depth, "names": names, "cam": cam, "body": body, "pushed": pushed}


## The player on top of a cluster, a pack dropped there, then the cluster gives way to a belt.
func _pack_on_cluster() -> void:
	Game.new_game(Runner.FREE)
	await a.frames(3)
	var survival: Node = a.world.get_node_or_null(^"SurvivalView")
	var max_slope: float = a.player.floor_max_angle
	var jump: float = float(a.player.get(&"jump_height"))
	var cs: CollisionShape3D = _player_shape()
	var radius: float = (cs.shape as CapsuleShape3D).radius
	# Flat enough hull tops, by deposit.
	var tops: Array[Dictionary] = []
	for pi: int in range(pieces.size()):
		var p: Dictionary = pieces[pi]
		if (p["shapes"] as Array).is_empty() or str(p["group"]) == "scatter":
			continue
		var hull: PackedVector2Array = p["hull"]
		var lo: Vector2 = Vector2(INF, INF)
		var hi: Vector2 = Vector2(-INF, -INF)
		for v: Vector2 in hull:
			lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
			hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
		var best: Dictionary = {}
		var x: float = lo.x
		while x <= hi.x:
			var z: float = lo.y
			while z <= hi.y:
				var g: Dictionary = a.ray_down(x, z, 1)
				if not g.is_empty() and (p["shapes"] as Array).has(Geo.shape_node(g)):
					var n: Vector3 = g["normal"]
					var h: float = (g["position"] as Vector3).y - terrain.height(x, z)
					if n.angle_to(Vector3.UP) <= max_slope and h > 0.3 and (best.is_empty() or h < float(best["h"])):
						best = {"pi": pi, "at": g["position"], "h": h}
				z += 0.1
			x += 0.1
		if not best.is_empty():
			best["group"] = "%s/%s" % [str(p["group"]), str(p["kind"])]
			tops.append(best)
	# Drop the player on the two lowest crystal tops and the two lowest rock tops of each deposit.
	tops.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["h"]) < float(q["h"]))
	var per: Dictionary = {}
	var tried: Array[Dictionary] = []
	for t: Dictionary in tops:
		var gname: String = str(t["group"])
		if int(per.get(gname, 0)) < 2:
			per[gname] = int(per.get(gname, 0)) + 1
			tried.append(t)
	var stood: Array[Dictionary] = []
	for t: Dictionary in tried:
		var at: Vector3 = t["at"]
		await _put_player(at + Vector3(0.0, 0.05, 0.0), 0.0, 0.0, 30)
		var gy: float = terrain.height(a.player.global_position.x, a.player.global_position.z)
		if a.player.is_on_floor() and a.player.global_position.y > gy + 0.2:
			stood.append({"pi": int(t["pi"]), "at": a.player.global_position, "h": a.player.global_position.y - gy})
	var reachable: int = 0
	var low: float = INF
	for s: Dictionary in stood:
		low = minf(low, float(s["h"]))
		if float(s["h"]) <= jump:
			reachable += 1
	a.info("pack: %d crystals or rocks with a hull top flatter than the floor limit; the player dropped on the lowest %d stays up on %d, %d of those within a %.2f m jump of the ground (lowest %.2f m)" % [tops.size(), tried.size(), stood.size(), reachable, jump, low])
	var tiles: Array[Image] = []
	stood.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["h"]) < float(q["h"]))
	# The lowest crystal the player stays on, ahead of any host rock.
	for k: int in range(stood.size()):
		if str(pieces[int(stood[k]["pi"])]["kind"]).to_lower().begins_with("crystal"):
			var s_c: Dictionary = stood[k]
			stood.remove_at(k)
			stood.insert(0, s_c)
			break
	if stood.is_empty():
		a.note_clean("pack: no crystal or host rock has a top the player can stand on, so no pack can be dropped on one")
	else:
		var s0: Dictionary = stood[0]
		var piece: Dictionary = pieces[int(s0["pi"])]
		var spot: Vector3 = s0["at"]
		await _put_player(spot + Vector3(0.0, 0.05, 0.0), 0.0, 0.0, 30)
		var what: String = "%s %s #%d" % [str(piece["group"]), str(piece["kind"]).to_lower(), int(piece["slot"])]
		tiles.append_array(await _blackout_pack(survival, "on %s, %.2f m up at (%.2f, %.2f)" % [what, a.player.global_position.y - terrain.height(spot.x, spot.z), spot.x, spot.z]))
		Game.new_game(Runner.FREE)
		await a.frames(3)
		# And the highest crystal top the player stays on.
		var high: Dictionary = {}
		for s: Dictionary in stood:
			if str(pieces[int(s["pi"])]["kind"]).to_lower().begins_with("crystal") and float(s["h"]) > float(high.get("h", float(s0["h"]) + 0.2)):
				high = s
		if not high.is_empty():
			var hp: Dictionary = pieces[int(high["pi"])]
			var hs: Vector3 = high["at"]
			await _put_player(hs + Vector3(0.0, 0.05, 0.0), 0.0, 0.0, 30)
			var hw: String = "%s %s #%d" % [str(hp["group"]), str(hp["kind"]).to_lower(), int(hp["slot"])]
			tiles.append_array(await _blackout_pack(survival, "on %s, %.2f m up at (%.2f, %.2f)" % [hw, a.player.global_position.y - terrain.height(hs.x, hs.z), hs.x, hs.z]))
			Game.new_game(Runner.FREE)
			await a.frames(3)
	# A crate on open build ground near the spawn, the player on its lid.
	var spawn: Node3D = a.world.get(&"spawn") as Node3D
	var sc: Vector2i = Vector2i(floori(spawn.global_position.x), floori(spawn.global_position.z)) if spawn != null else Vector2i.ZERO
	var crate_cell: Vector2i = Vector2i(9999, 9999)
	for r: int in range(2, 24):
		for dz: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if crate_cell.x != 9999 or maxi(absi(dx), absi(dz)) != r:
					continue
				var c: Vector2i = sc + Vector2i(dx, dz)
				var open: bool = true
				for oz: int in range(-2, 3):
					for ox: int in range(-2, 3):
						var n: Vector2i = c + Vector2i(ox, oz)
						if sim.world.area_at(n) != &"build" or sim.entity_at(n) != 0:
							open = false
				if open and _near_any_piece(c) > 2.0:
					crate_cell = c
	var crate: int = a.place(&"crate", crate_cell, 0) if crate_cell.x != 9999 else 0
	if crate == 0:
		a.info("pack: no open build cell near the spawn for a crate")
	else:
		await a.frames(3)
		await a.physics_frames(2)
		var lid: Dictionary = a.ray_down(crate_cell.x + 0.5, crate_cell.y + 0.5, 4)
		var lid_y: float = (lid["position"] as Vector3).y if not lid.is_empty() else terrain.height(crate_cell.x + 0.5, crate_cell.y + 0.5) + 1.0
		await _put_player(Vector3(crate_cell.x + 0.5, lid_y + 0.05, crate_cell.y + 0.5), 0.0, 0.0, 30)
		var g_c: float = terrain.height(crate_cell.x + 0.5, crate_cell.y + 0.5)
		if a.player.is_on_floor() and a.player.global_position.y > g_c + 0.2:
			tiles.append_array(await _blackout_pack(survival, "on a crate, %.2f m up at %s" % [a.player.global_position.y - g_c, a.fmt_cell(crate_cell)]))
		else:
			a.info("pack: the player did not stay on the crate at %s (%.2f m over the ground)" % [a.fmt_cell(crate_cell), a.player.global_position.y - g_c])
		Game.new_game(Runner.FREE)
		await a.frames(3)
	if stood.is_empty():
		if a.sheets_on and not tiles.is_empty():
			a.save_sheet("pack.png", tiles, 2)
		return
	# The player on the same crystal when a belt beside it makes it give way.
	var s1: Dictionary = stood[0]
	var piece1: Dictionary = pieces[int(s1["pi"])]
	var spot1: Vector3 = s1["at"]
	await _put_player(spot1 + Vector3(0.0, 0.05, 0.0), 0.0, 0.0, 30)
	var reach: float = float(dressing.get(&"clearance")) if dressing != null else 0.0
	var here: Vector2i = Vector2i(floori(spot1.x), floori(spot1.z))
	var belt_cell: Vector2i = Vector2i(9999, 9999)
	var belt_gap: float = INF
	for dz: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var c: Vector2i = here + Vector2i(dx, dz)
			if c == here or sim.world.area_at(c) != &"build" or sim.entity_at(c) != 0:
				continue
			if Rect2(Vector2(c), Vector2.ONE).grow(radius).has_point(Vector2(spot1.x, spot1.z)):
				continue
			var gap: float = _gap_to_cell(piece1, c)
			if _must_give(piece1, c, reach) and gap < belt_gap:
				belt_gap = gap
				belt_cell = c
	if belt_cell.x == 9999:
		a.info("pack: no free build cell within two cells of the crystal and within %.2f m of it" % reach)
	else:
		var belt_id: int = a.place(&"belt", belt_cell, Grid.E)
		var waited: float = await a.settle_dressing()
		await a.physics_frames(40)
		var pg: float = terrain.height(a.player.global_position.x, a.player.global_position.z)
		var p_over: float = a.player.global_position.y - pg
		var over: Dictionary = _player_overlap()
		var gone: bool = _shown(piece1) <= GONE
		var through: Array[String] = _pieces_through(a.view_soup(belt_id), Vector2(belt_cell) + Vector2(0.5, 0.5), 3.0)
		var txt: String = "player stood %.2f m up at (%.2f, %.2f); %.2f s after a belt at %s the crystal is %s; the player is %.2f m over the ground with %d overlaps; the belt passes through %s" % [float(s1["h"]), spot1.x, spot1.z, waited, a.fmt_cell(belt_cell), "gone" if gone else "still there", p_over, int(over["n"]), ", ".join(through) if not through.is_empty() else "no dressing"]
		a.info("pack: " + txt)
		if not through.is_empty():
			a.add("dressing_through_machine", "belt at %s" % a.fmt_cell(belt_cell), "dressing left beside a belt passes through it", ", ".join(through), Vector3(belt_cell.x + 0.5, 0.0, belt_cell.y + 0.5), DRESSING_SCRIPT + " (_touches)", 4.0, through.size())
		if not gone:
			a.info("pack: the crystal did not give way to the belt, so the landing test is void")
		elif int(over["n"]) > 0 or not a.player.is_on_floor():
			a.add("player_stuck", "player on a crystal near (%.1f, %.1f)" % [spot1.x, spot1.z], "the player standing on a crystal that gives way ends up inside something or never lands", txt, spot1, DRESSING_SCRIPT, 5.0, 1)
		else:
			a.note_clean("player on a crystal that gives way lands on the ground with nothing inside the capsule (%.2f m over the terrain)" % p_over)
		if a.sheets_on:
			var gy1: float = terrain.height(spot1.x, spot1.z)
			a.aim(spot1 + Vector3(3.0, 1.0, 3.0), Vector3(spot1.x, gy1 + 0.6, spot1.z), 50.0)
			var fig: MeshInstance3D = a.figure(a.player.global_position)
			fig.material_override = a.unlit(Color(0.2, 0.75, 1.0, 0.6))
			tiles.append(await a.capture("belt beside the piece: piece %s\nplayer (blue) %.2f m over the ground" % ["gone" if gone else "still there", p_over], 600, 400))
			fig.queue_free()
	if a.sheets_on and not tiles.is_empty():
		a.save_sheet("pack.png", tiles, 2)
	a.clear_stage()
	Game.new_game(Runner.FREE)
	await a.frames(3)


## Distance from cell `c`'s square to the nearest dressing piece's outline.
func _near_any_piece(c: Vector2i) -> float:
	var near: float = INF
	var centre: Vector2 = Vector2(c) + Vector2(0.5, 0.5)
	for p: Dictionary in pieces:
		var pc: Vector2 = p["c"]
		if pc.distance_to(centre) < 8.0:
			near = minf(near, _gap_to_cell(p, c))
	return near


## Blacks the player out where they stand, through a loaded save with air at 0, one tick short of
## the blackout, and a stack in the backpack so a pack is made. Then measures the new pack's view:
## its base against the terrain under it, its lowest point, and what its collider overlaps besides
## the terrain. Returns the pictures.
func _blackout_pack(survival: Node, label: String) -> Array[Image]:
	var out: Array[Image] = []
	if survival == null:
		a.info("pack: no SurvivalView")
		return out
	var stand: Vector3 = a.player.global_position
	var d: Dictionary = sim.to_dict()
	var bp: Dictionary = d["backpack"]
	var slots: Array = bp["slots"]
	var item: String = String(Game.data.items.keys()[0] as StringName)
	if slots.is_empty():
		slots.append([item, 1])
	else:
		slots[0] = [item, 1]
	var sv: Dictionary = d["survival"]
	(sv["left"] as Dictionary)["air"] = 0
	sv["blackout"] = Game.data.rules.blackout_ticks - 1
	var next: Sim = Sim.from_dict(d, Game.data)
	if next == null:
		a.info("pack: the save with air at 0 did not load")
		return out
	var before: Array[int] = []
	before.assign(survival.call(&"pack_ids"))
	Game.replace_sim(next)
	await a.frames(2)
	await a.physics_frames(2)
	await _put_player(stand, 0.0, 0.0, 2)
	Game.step(1)
	var now_ids: Array[int] = []
	now_ids.assign(survival.call(&"pack_ids"))
	var id: int = 0
	for n: int in now_ids:
		if not before.has(n):
			id = n
	var pack: Node3D = survival.call(&"pack_view", id) as Node3D if id != 0 else null
	if pack == null:
		a.add("pack_rest", "blackout %s" % label, "a blackout with an item in the backpack made no pack view", "pack ids before %s, after %s" % [str(before), str(now_ids)], stand, "scripts/world/survival_view.gd (_on_sim_event)", 3.0, 1)
		return out
	# Mutation checks, each of which must then show: --pack_under=1 puts the pack on the terrain
	# straight under where the player stood; --pack_shift=<x>,<y>,<z> moves it.
	if str(a.opts.get("pack_under", "0")) == "1":
		pack.global_position = Vector3(stand.x, terrain.height(stand.x, stand.z), stand.z)
	var shift: PackedStringArray = str(a.opts.get("pack_shift", "")).split(",")
	if shift.size() == 3:
		pack.global_position += Vector3(shift[0].to_float(), shift[1].to_float(), shift[2].to_float())
	await a.physics_frames(2)
	var xf: Transform3D = pack.global_transform
	var base_g: float = terrain.height(xf.origin.x, xf.origin.z)
	var base_gap: float = xf.origin.y - base_g
	var model: Node3D = pack.get_node_or_null(^"Model") as Node3D
	var soup: Geo.Soup = Geo.soup_of(model if model != null else pack, (model if model != null else pack).global_transform)
	var lowest: float = INF
	var deepest: float = 0.0
	for p: Vector3 in soup.tris:
		var g: float = terrain.height(p.x, p.z)
		if is_nan(g):
			continue
		lowest = minf(lowest, p.y - g)
		deepest = maxf(deepest, g - p.y)
	var hits: Array[String] = []
	var cs: CollisionShape3D = pack.get_node_or_null(^"Body/Shape") as CollisionShape3D
	var body: CollisionObject3D = pack.get_node_or_null(^"Body") as CollisionObject3D
	var depth: float = 0.0
	if cs != null and body != null:
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		q.shape = cs.shape
		q.transform = cs.global_transform
		q.collision_mask = a.player.collision_mask | body.collision_layer
		q.exclude = [terrain_rid, a.player.get_rid(), body.get_rid()]
		for r: Dictionary in a.space().intersect_shape(q, 8):
			var sn: CollisionShape3D = Geo.shape_node(r)
			var host: Node = (r["collider"] as Node) if r["collider"] is Node else null
			hits.append("%s/%s" % [str(host.name) if host != null else "?", str(sn.name) if sn != null else "?"])
		if not hits.is_empty():
			var pts: Array[Vector3] = a.space().collide_shape(q, 16)
			for i: int in range(0, pts.size() - 1, 2):
				depth = maxf(depth, pts[i].distance_to(pts[i + 1]))
	var moved: float = Vector2(xf.origin.x - stand.x, xf.origin.z - stand.z).length()
	# The collider is a box round the case; the mast and beacon stand above it.
	var mesh_hits: Array[String] = _pieces_through(soup, Vector2(xf.origin.x, xf.origin.z), 3.0)
	var txt: String = "pack %d at (%.2f, %.2f), %.2f m from where the player stood; base %+.3f m against the terrain; lowest point %+.3f m; deepest corner %.3f m under; collider overlaps %s; mesh passes through %s" % [id, xf.origin.x, xf.origin.z, moved, base_gap, lowest, deepest, ", ".join(hits) if not hits.is_empty() else "nothing", ", ".join(mesh_hits) if not mesh_hits.is_empty() else "no dressing"]
	a.info("pack after a blackout %s: %s" % [label, txt])
	var f: Runner.Finding = null
	if absf(base_gap) > PACK_REST_TOL or lowest > PACK_REST_TOL or not hits.is_empty() or not mesh_hits.is_empty():
		var why: Array[String] = []
		if absf(base_gap) > PACK_REST_TOL or lowest > PACK_REST_TOL:
			why.append("does not rest on the terrain")
		if not hits.is_empty():
			why.append("has its collider in %s by up to %.2f m" % [", ".join(hits), depth])
		if not mesh_hits.is_empty():
			why.append("has its model through %s" % ", ".join(mesh_hits))
		f = a.add("pack_rest", "dropped pack near (%.1f, %.1f)" % [xf.origin.x, xf.origin.z], "after a blackout %s the pack %s" % [label, " and ".join(why)], txt, xf.origin, "scripts/world/survival_view.gd (fall_point, _clear, _add_view)", 3.0 + maxf(absf(base_gap), depth) * 4.0, 1)
	else:
		a.note_clean("pack after a blackout %s rests on the terrain within %.2f m, its collider overlaps nothing and its model passes through no dressing (%s)" % [label, PACK_REST_TOL, txt])
	if a.sheets_on:
		var fig: MeshInstance3D = a.figure(stand)
		fig.material_override = a.unlit(Color(0.2, 0.75, 1.0, 0.45))
		var mid: Vector3 = (stand + xf.origin) * 0.5
		var away: Vector3 = Vector3(xf.origin.x - stand.x, 0.0, xf.origin.z - stand.z)
		away = away.normalized() if away.length() > 0.05 else Vector3(1.0, 0.0, 0.0)
		var side: Vector3 = away.cross(Vector3.UP)
		a.aim(mid + side * 3.2 + Vector3(0.0, 1.6, 0.0), Vector3(mid.x, base_g + 0.4, mid.z), 50.0)
		out.append(await a.capture("%sblackout %s\nplayer stood at blue; pack %.2f m away" % ["#%d " % f.number if f != null else "", label.get_slice(",", 0), moved], 600, 400))
		fig.queue_free()
		var low_eye: Vector3 = Vector3(xf.origin.x, base_g + 0.12, xf.origin.z) + side * 1.4 + away * 0.6
		a.aim(low_eye, Vector3(xf.origin.x, base_g + 0.15, xf.origin.z), 50.0)
		out.append(await a.capture("the pack from low down\nbase %+.3f m, lowest point %+.3f m over the ground" % [base_gap, lowest], 600, 400))
	return out


## With a belt and then a drill in hand, the crosshair on a crystal must put the ghost on the cell
## under the point it meets.
func _aim_at_crystal() -> void:
	var bm: Node = a.world.get_node_or_null(^"BuildMode")
	if bm == null:
		a.info("aim: no BuildMode node")
		return
	Game.new_game(Runner.FREE)
	await a.frames(3)
	var ray: RayCast3D = a.player.get_node(^"Head/GroundRay") as RayCast3D
	var head_y: float = (a.player.get_node(^"Head") as Node3D).position.y
	var cs: CollisionShape3D = _player_shape()
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.collision_mask = a.player.collision_mask
	q.exclude = [a.player.get_rid()]
	var tried: int = 0
	var wrong: Array[String] = []
	var off_crystal: int = 0
	var lines: Array[String] = []
	for item: Variant in deposit_info.keys():
		var r: Rect2 = (deposit_info[item] as Dictionary)["rect"]
		var pick: int = -1
		for pi: int in range(pieces.size()):
			var p: Dictionary = pieces[pi]
			if str(p["group"]) != str(item) or str(p["kind"]) != "Crystals" or (p["shapes"] as Array).is_empty():
				continue
			var pc: Vector2 = p["c"]
			if r.has_point(pc):
				continue
			if pick < 0 or float(p["top"]) > float(pieces[pick]["top"]):
				pick = pi
		if pick < 0:
			continue
		var p2: Dictionary = pieces[pick]
		var pc2: Vector2 = p2["c"]
		var gy: float = terrain.height(pc2.x, pc2.y)
		var target: Vector3 = Vector3(pc2.x, gy + float(p2["top"]) * 0.6, pc2.y)
		var out: Vector2 = (pc2 - r.get_center()).normalized()
		var stand: Vector2 = Vector2.INF
		for k: int in range(9):
			var ang: float = (float(k) - 4.0) * 0.25
			var s: Vector2 = pc2 + out.rotated(ang) * 3.5
			var sg: float = terrain.height(s.x, s.y)
			q.transform = Transform3D(Basis.IDENTITY, Vector3(s.x, sg + cs.position.y + 0.05, s.y))
			if a.space().intersect_shape(q, 1).is_empty():
				stand = s
				break
		if is_inf(stand.x):
			continue
		var sgy: float = terrain.height(stand.x, stand.y)
		var eye: Vector3 = Vector3(stand.x, sgy + head_y, stand.y)
		var d: Vector3 = target - eye
		var yaw: float = atan2(-d.x, -d.z)
		var pitch: float = atan2(d.y, Vector2(d.x, d.z).length())
		for hand: StringName in [&"belt", &"drill"]:
			bm.call(&"select", hand)
			await _put_player(Vector3(stand.x, sgy + 0.02, stand.y), yaw, pitch, 4)
			tried += 1
			var hit_shape: CollisionShape3D = null
			if ray.is_colliding():
				var body: CollisionObject3D = ray.get_collider() as CollisionObject3D
				if body != null:
					hit_shape = body.shape_owner_get_owner(body.shape_find_owner(ray.get_collider_shape())) as CollisionShape3D
			var on_dressing: bool = _is_dressing_shape(hit_shape)
			if not on_dressing:
				off_crystal += 1
			var point: Vector3 = ray.get_collision_point() if ray.is_colliding() else Vector3.INF
			var under: Vector2i = Placement.cell_of(point) if not is_inf(point.x) else Vector2i.ZERO
			var origin: Vector2i = bm.get(&"ghost_origin")
			var def: GameData.MachineDef = sim.data.machine(hand)
			var foot: Array[Vector2i] = Grid.footprint(def.size, origin, int(bm.get(&"hand_rotation")))
			var ghost: Node3D = bm.get(&"ghost") as Node3D
			var shown: bool = ghost != null and ghost.visible
			var line: String = "%s %s: ray meets %s at %s, %.2f m up; ghost %s at %s" % [str(item), hand, "a crystal" if on_dressing else (str(hit_shape.name) if hit_shape != null else "nothing"), a.fmt_cell(under), point.y - terrain.height(point.x, point.z) if not is_inf(point.x) else 0.0, "shown" if shown else "hidden", a.fmt_cell(origin)]
			lines.append(line)
			if on_dressing and (not shown or not foot.has(under)):
				wrong.append(line)
	bm.call(&"select", &"")
	a.info("aim: " + "; ".join(lines))
	if not wrong.is_empty():
		a.add("aim_cell", "build ghost aimed at a crystal", "with the crosshair on a crystal the ghost does not cover the cell under the point aimed at", "%d of %d: %s" % [wrong.size(), tried, "; ".join(wrong.slice(0, 3))], Vector3.INF, "scripts/build/build_mode.gd (_update_ghost) or scripts/player/player.gd (GroundRay)", 4.0, wrong.size())
	elif tried > 0:
		a.note_clean("aim: on %d aims at crystals (%d of them met a crystal hull) the ghost covers the cell under the point aimed at" % [tried, tried - off_crystal])
	Game.new_game(Runner.FREE)
	await a.frames(3)


# --- pictures -----------------------------------------------------------------------------------

func _pictures() -> void:
	await _map()
	await _deposit_tops()
	await _feet_sheet()
	await _closeups()
	await _lander_sheet()


func _map() -> void:
	a.clear_marks()
	for item: Variant in deposit_info.keys():
		var info: Dictionary = deposit_info[item]
		var r: Rect2 = info["rect"]
		a.outline(r, float(info["ground"]) + 0.3, Color(1.0, 0.9, 0.1), 0.6)
	a.ring(Vector3(0.0, 0.3, 0.0), float((Game.data.map.build[0] as Dictionary)["radius"]), Color(0.3, 0.9, 1.0), 0.8)
	for nb: Dictionary in Game.data.map.no_build:
		var c: Vector2 = nb["centre"]
		a.ring(Vector3(c.x, 0.3, c.y), float(nb["radius"]), Color(1.0, 0.4, 0.2), 0.6)
	for p: Dictionary in Game.data.map.pond:
		var c2: Vector2 = p["centre"]
		a.ring(Vector3(c2.x, 0.3, c2.y), float(p["radius"]), Color(0.3, 0.5, 1.0), 0.6)
	var placed: Dictionary = {}
	for f: Runner.Finding in a.findings:
		if is_inf(f.pos.x) or Vector2(f.pos.x, f.pos.z).length() > 105.0:
			continue
		var key: Vector2i = Vector2i(roundi(f.pos.x / 6.0), roundi(f.pos.z / 6.0))
		var off: int = int(placed.get(key, 0))
		placed[key] = off + 1
		a.tag(f.pos + Vector3(float(off) * 5.0, 0.0, 0.0), str(f.number), Color(1.0, 0.95, 0.3), 150)
	a.top(Vector3(0.0, 0.0, 0.0), 212.0)
	var img: Image = await a.capture("Crater floor from above. Cyan: build disc. Yellow: deposits. Orange: no-build. Blue: pond. Numbers: world findings.", 1800, 1800)
	a.save_sheet("map.png", [img], 1)
	a.top(Vector3(200.0, 6.0, 0.0), 60.0)
	var pad: Image = await a.capture("Fluorite pad", 900, 900)
	a.top(Vector3(420.0, 10.0, -160.0), 110.0)
	var shelf: Image = await a.capture("Ice shelf", 900, 900)
	a.save_sheet("map_far.png", [pad, shelf], 2)
	a.clear_marks()


func _deposit_tops() -> void:
	var tops: Array[Image] = []
	for item: Variant in deposit_info.keys():
		var info: Dictionary = deposit_info[item]
		var r: Rect2 = info["rect"]
		var y: float = float(info["ground"])
		a.outline(r, y + 0.04, Color(1.0, 0.9, 0.1), 0.08)
		a.top(Vector3(r.get_center().x, y, r.get_center().y), r.size.y + 8.0)
		tops.append(await a.capture("%s from above, data cells outlined" % str(item), 600, 600))
		a.clear_marks()
	a.save_sheet("deposits_top.png", tops, 3)


## Each landmark's foot from outside, at the gap when there is one, else at its lowest ground.
func _feet_sheet() -> void:
	var tiles: Array[Image] = []
	var wide: Array[Image] = []
	var slits: Array[Image] = []
	for e: Dictionary in feet:
		var at: Vector3 = e["at"]
		var centre: Vector3 = e["centre"]
		var gap: float = float(e["gap"])
		var out: Vector3 = Vector3(at.x - centre.x, 0.0, at.z - centre.z)
		out = out.normalized() if out.length() > 0.1 else Vector3.RIGHT
		# The red bar fills the slit from the ground to the rock; depth-tested, so only open air shows it.
		var look: Vector3 = at + Vector3(0.0, gap * 0.5 if gap > 0.0 else 0.4, 0.0)
		var near_enough: float = 0.15 if gap > 0.0 else 0.6
		if gap > 0.0:
			var mi: MeshInstance3D = MeshInstance3D.new()
			var bar: BoxMesh = BoxMesh.new()
			bar.size = Vector3(0.12, gap, 0.12)
			mi.mesh = bar
			var m: StandardMaterial3D = StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.0, 0.1, 0.1)
			mi.material_override = m
			a.stage.add_child(mi)
			mi.global_position = at + Vector3(0.0, gap * 0.5, 0.0)
		# The nearest eye, closest to straight out from the rock, with a clear view of the spot.
		var eye: Vector3 = Vector3.INF
		for dist: float in [3.0, 4.5, 6.0]:
			for k: int in range(16):
				var turn: float = (float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)) * TAU / 16.0
				var dir: Vector3 = out.rotated(Vector3.UP, turn)
				var cand: Vector3 = at + dir * dist
				var cg: float = terrain.height(cand.x, cand.z)
				if is_nan(cg):
					continue
				cand.y = cg + 0.6
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cand, look, 1)
				q.exclude = [boulder_body.get_rid()]
				var hit: Dictionary = a.space().intersect_ray(q)
				if hit.is_empty() or (hit["position"] as Vector3).distance_to(look) < near_enough:
					eye = cand
					break
			if not is_inf(eye.x):
				break
		if is_inf(eye.x):
			eye = at + out * 6.0 + Vector3(0.0, 1.4, 0.0)
		var side: Vector3 = (look - eye).cross(Vector3.UP).normalized()
		var fig: Vector3 = at + side * 1.2 + (eye - at).normalized() * 0.5
		var fg: float = terrain.height(fig.x, fig.z)
		a.figure(Vector3(fig.x, fg if not is_nan(fg) else at.y, fig.z))
		a.aim(eye, look + Vector3(0.0, 0.5, 0.0), 60.0)
		tiles.append(await a.capture("%s foot: %s" % [str(e["name"]), str(e["text"])], 600, 400))
		var far_look: Vector3 = at + Vector3(0.0, 1.0, 0.0)
		var far_eye: Vector3 = Vector3.INF
		var far_d: float = 0.0
		for dist: float in [16.0, 12.0, 8.0]:
			for k: int in range(16):
				var turn: float = (float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)) * TAU / 16.0
				var cand: Vector3 = at + out.rotated(Vector3.UP, turn) * dist
				var cg: float = terrain.height(cand.x, cand.z)
				if is_nan(cg):
					continue
				cand.y = maxf(cg + 1.7, at.y + 2.0)
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cand, far_look, 1)
				q.exclude = [boulder_body.get_rid()]
				var hit: Dictionary = a.space().intersect_ray(q)
				if hit.is_empty() or (hit["position"] as Vector3).distance_to(far_look) < 1.0:
					far_eye = cand
					far_d = dist
					break
			if not is_inf(far_eye.x):
				break
		if is_inf(far_eye.x):
			far_d = 16.0
			far_eye = at + out * far_d + Vector3(0.0, 3.0, 0.0)
		a.aim(far_eye, far_look + Vector3(0.0, 1.0, 0.0), 55.0)
		wide.append(await a.capture("%s foot from %.0f m" % [str(e["name"]), far_d], 600, 400))
		if e.has("marks"):
			# A cut along the slit out to open air, to scale, then the samples from above.
			var pic: TextureRect = TextureRect.new()
			pic.texture = ImageTexture.create_from_image(e["profile"] as Image)
			pic.set_anchors_preset(Control.PRESET_FULL_RECT)
			a.shot.add_child(pic)
			a.shot.move_child(pic, a.caption.get_index())
			slits.append(await a.capture("#%d %s: cut from the mouth (left) to the slit (red), grid 0.25 m" % [int(e["finding"]), str(e["name"])], 600, 400))
			pic.queue_free()
			var mats: Array[StandardMaterial3D] = [a.unlit(Color(1.0, 0.1, 0.1)), a.unlit(Color(1.0, 0.6, 0.1)), a.unlit(Color(0.55, 0.55, 0.6))]
			var cell_box: BoxMesh = BoxMesh.new()
			cell_box.size = Vector3(FOOT_STEP * 0.8, 0.02, FOOT_STEP * 0.8)
			for m4: Vector4 in e["marks"] as Array[Vector4]:
				var mi2: MeshInstance3D = MeshInstance3D.new()
				mi2.mesh = cell_box
				mi2.material_override = mats[int(m4.w)]
				mi2.position = Vector3(m4.x, m4.y + 0.02, m4.z)
				a.marks.add_child(mi2)
			var mouth_mark: MeshInstance3D = MeshInstance3D.new()
			var ball: SphereMesh = SphereMesh.new()
			ball.radius = 0.15
			ball.height = 0.3
			mouth_mark.mesh = ball
			mouth_mark.material_override = a.unlit(Color(0.2, 0.6, 1.0))
			mouth_mark.position = (e["mouth"] as Vector3) + Vector3(0.0, 0.05, 0.0)
			a.marks.add_child(mouth_mark)
			a.top(at, 10.0)
			slits.append(await a.capture("#%d %s from above: red slit, orange higher gap, grey rock on the ground, blue mouth" % [int(e["finding"]), str(e["name"])], 600, 400))
			a.clear_marks()
		a.clear_stage()
	if not tiles.is_empty():
		a.save_sheet("landmarks.png", tiles, 3)
		a.save_sheet("landmarks_wide.png", wide, 3)
		a.save_sheet("landmark_slits.png", slits, 2)


func _closeups() -> void:
	shots.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return int(p["finding"]) * 10 + int(p.get("order", 0)) < int(q["finding"]) * 10 + int(q.get("order", 0)))
	var tiles: Array[Image] = []
	for s: Dictionary in shots:
		Game.new_game(Runner.FREE)
		await a.frames(2)
		a.clear_stage()
		a.clear_marks()
		var setup: Callable = s["setup"]
		if setup.is_valid():
			setup.call()
		await a.settle_dressing()
		var eye: Vector3 = s["eye"]
		var under: float = terrain.height(eye.x, eye.z)
		if not is_nan(under):
			eye.y = maxf(eye.y, under + 1.0)
		a.aim(eye, s["target"] as Vector3, float(s.get("fov", 50.0)))
		tiles.append(await a.capture(str(s["label"]), 600, 400))
		a.clear_stage()
	if not tiles.is_empty():
		var per: int = 9
		var k: int = 0
		while k < tiles.size():
			a.save_sheet("world_%d.png" % (k / per + 1), tiles.slice(k, k + per), 3)
			k += per
	Game.new_game(Runner.FREE)
	await a.frames(3)


func _lander_sheet() -> void:
	a.clear_stage()
	var tiles: Array[Image] = []
	var c: Vector3 = Vector3(0.5, 0.0, 0.5)
	var views: Array[Array] = [["north side", Vector3(0.5, 2.5, -9.0)], ["east side", Vector3(10.0, 2.5, 0.5)], ["south side", Vector3(0.5, 2.5, 10.0)], ["west side", Vector3(-9.0, 2.5, 0.5)]]
	a.figure(Vector3(-3.4, 0.0, 3.4))
	a.outline(Rect2(-2.0, -2.0, 5.0, 5.0), 0.03, Color(1.0, 0.9, 0.1), 0.06)
	for v: Array in views:
		a.aim(v[1] as Vector3, c + Vector3(0.0, 1.6, 0.0), 55.0)
		tiles.append(await a.capture("lander, %s, 5 x 5 cells outlined, 1.7 m figure" % str(v[0]), 600, 400))
	var spawn: Marker3D = a.basin.get_node_or_null(^"player_spawn") as Marker3D
	if spawn != null:
		var eye: Vector3 = spawn.global_position + Vector3(0.0, 1.65, 0.0)
		a.aim(eye, eye - spawn.global_basis.z * 10.0, 80.0)
		tiles.append(await a.capture("what the player sees at spawn", 600, 400))
	a.top(c, 9.0)
	tiles.append(await a.capture("lander from above", 600, 400))
	a.save_sheet("lander.png", tiles, 3)
	a.clear_stage()
	a.clear_marks()
