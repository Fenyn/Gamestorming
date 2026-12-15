extends SceneTree
## Checks the built basin against the map layout in design section 20. Headless:
## G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --headless --path advance-party -s res://scenes/dev/world/check_world.gd
## Prints one line per failure, a summary per check, then SPIKE RESULT: PASS or FAIL.

const Field := preload("res://tools/world/world_field.gd")

const BASIN := "res://scenes/world/basin.tscn"
const LAYOUT_PATH := "res://tools/world/layout.json"

# Expected values, read by hand from designs/advance-party.md section 20 and the world brief.
const FLATS: Array = [
	["crater floor", Vector2(0.0, 0.0), 90.0, 0.0],
	["fluorite pad", Vector2(200.0, 0.0), 20.0, 6.0],
	["ice shelf", Vector2(420.0, -160.0), 45.0, 10.0],
]
const POND_CENTRE := Vector2(-5.0, 62.0)
const POND_RADIUS := 18.0
# The pond is a pan at most 0.3 m deep (round 13 ruling), so the water painted on it is never more
# than that under the full waterline at 0 m, where the pump floats.
const POND_DEPTH := 0.3
const POND_FULL := 0.0
# Spawn as world.tscn overrides it: south-west of the lander, facing 22 degrees north of east.
const SPAWN_AT := Vector3(-4.5, 0.0, 9.0)
const SPAWN_YAW_DEG := -68.0
const WORLD_SCENE := "res://scenes/world/world.tscn"
const DEPOSITS: Array = [
	[&"iron_ore", Vector3(-40.0, 0.0, -20.0), Vector2(12.0, 12.0)],
	[&"copper_ore", Vector3(-30.0, 0.0, 35.0), Vector2(12.0, 12.0)],
	[&"carbonate", Vector3(35.0, 0.0, -35.0), Vector2(14.0, 14.0)],
	[&"basalt", Vector3(45.0, 0.0, 30.0), Vector2(12.0, 12.0)],
	[&"fluorite", Vector3(200.0, 6.0, 0.0), Vector2(10.0, 10.0)],
	[&"ice", Vector3(420.0, 10.0, -160.0), Vector2(20.0, 20.0)],
]
const DRY_ICE: Array = [Vector2(10.0, 30.0), Vector2(-60.0, 10.0), Vector2(20.0, -60.0)]
const MARKERS: Array = [["fluorite_pad", Vector3(200.0, 6.0, 0.0)], ["ice_shelf", Vector3(420.0, 10.0, -160.0)]]
const DEPOSIT_BOX_HEIGHT := 1.0
const FLAT_TOLERANCE := 0.01
const WALK_MAX_DEG := 35.0
const RIM_CREST := 120.0
const GAP_WIDTH := 30.0

const LAYER_TERRAIN := 1
const LAYER_DEPOSITS := 8
# A layer no game body uses, for the dressing hulls this check makes.
const LAYER_CHECK := 1 << 19

const MAP_PATH := "res://data/map.json"
const TERRAIN_MATERIAL := "res://shaders/terrain_material.tres"
const NOISE_FBM := "res://shaders/terrain_noise_fbm.tres"
# The test base: a 2 x 2 drill over the north edge of every deposit beside its middle cluster, and
# a belt run west to east across the iron ore through its west and east middle clusters.
const BELT_FROM := Vector2i(-50, -21)
const BELT_TO := Vector2i(-31, -21)
# Pond levels at which no build cell may be under water; pond cells must be at the last.
const POND_LEVELS: Array[float] = [0.2, 0.5, 0.8, 0.95, 0.99, 1.0]
# Where the shore noise runs straight along the cell edges, the water stops 0.13 m past a pond
# cell's centre (0.06 / 0.46 of the way to a build centre) and a build cell stays dry. Where the noise
# would put the shore a metre or more past the cells, the blend between cell centres lets the water
# cover up to a third of a build cell's corner and leave a pond cell at worst 44% wet, measured on
# the build of 2026-12-12. These bounds hold that, so a change that spreads the water shows.
const BUILD_CELL_WET_MAX := 0.35
const POND_CELL_WET_MIN := 0.4
# Tolerances from the audit (scenes/dev/audit/audit_world.gd): a stone with every corner more than
# FLOAT_TOL above the ground floats; a collider surface more than COLLIDER_TOL off the mesh clips or
# stops the player in the air; a stone, crystal or host rock showing more than SOLID_ABOVE must
# have one (round 13: one line for scatter and deposits), and nothing on an ore patch shows more.
const FLOAT_TOL := 0.02
const COLLIDER_TOL := 0.15
const SOLID_ABOVE := 0.3
# Round 13 bedding: no stone more than 85% buried, a pebble at most half.
const MAX_BURIED := 0.85
const PEBBLE_MAX_BURIED := 0.5
# The audit's line for a piece that gives way too far from anything held.
const GIVE_WAY_FAR := 0.6
# The player's collision layer and the dropped packs' layer, which hold a piece back from regrowing.
const LAYER_PLAYER := 2
const LAYER_PICKUPS := 16
# The audit walks a player capsule round each deposit this far outside its rectangle.
const WALKWAY_OUT := 0.6
const PLAYER_RADIUS := 0.35
# Seconds of one frame handed to the dressing to see it shrink, not pop.
const ONE_FRAME := 0.05
# Height above the ground a piece's part must reach before an overlap counts as visible.
const SEEN_ABOVE := 0.02
# Scatter this far round a deposit rectangle is tested against its dressing.
const SCATTER_NEAR := 8.0
# A player-sized capsule. The player scene belongs to another worker; these are the usual sizes.
const CAPSULE_RADIUS := 0.4
const CAPSULE_HEIGHT := 1.8
const CAPSULE_LIFT := 0.3
const ROUTE_STEP := 0.5

# Walk grid for the flood fills: 2 m cells on the terrain vertices.
const GRID_MIN := Vector2(-170.0, -240.0)
const GRID_MAX := Vector2(480.0, 170.0)
const GRID_STEP := 2.0

var basin: Node3D
var space: PhysicsDirectSpaceState3D
var terrain_rid: RID
var ray := PhysicsRayQueryParameters3D.new()
var failures: int = 0
var fbm: Image
var tri_cache: Dictionary = {}
var dressing_solids: Array[RID] = []
# Worst distance from a hidden piece's corners above the ground to its nearest held cell, as the
# audit measures: among pieces that showed over no held cell, and among all.
var give_way_worst: float = 0.0
var give_way_corners_worst: float = 0.0
var give_way_corners_note: String = ""
# The drawn ground: chunk mesh heights on the build grid.
var ground_h := PackedFloat32Array()
var ground_n := Vector2i.ZERO
var ground_min := Vector2.ZERO
var ground_step: float = 2.0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var t_load: int = Time.get_ticks_usec()
	var packed: PackedScene = load(BASIN) as PackedScene
	var t_inst: int = Time.get_ticks_usec()
	basin = packed.instantiate() as Node3D
	var t_add: int = Time.get_ticks_usec()
	root.add_child(basin)
	var t_done: int = Time.get_ticks_usec()
	var t_phys: int = Time.get_ticks_usec()
	await physics_frame
	var first_physics: int = Time.get_ticks_usec() - t_phys
	print("cost: basin load %.1f ms, instantiate %.1f ms, add with Dressing indexing %.1f ms, first physics frame %.1f ms" % [(t_inst - t_load) / 1000.0, (t_add - t_inst) / 1000.0, (t_done - t_add) / 1000.0, first_physics / 1000.0])
	for i in range(2):
		await physics_frame
	space = basin.get_world_3d().direct_space_state
	terrain_rid = (basin.get_node("Terrain") as StaticBody3D).get_rid()
	ray.collide_with_areas = false
	# Rays down measure the ground alone; rocks, landmarks and solid dressing stand on it.
	var standing: Array[RID] = []
	for n in basin.find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = n as StaticBody3D
		if body.get_rid() != terrain_rid and body.collision_layer & LAYER_TERRAIN != 0:
			standing.append(body.get_rid())
			if body.name == "Solid":
				dressing_solids.append(body.get_rid())
	ray.exclude = standing
	_load_ground()
	var t0: int = Time.get_ticks_msec()
	_check_flats()
	_check_pond()
	_check_collision_matches_field()
	_check_mesh_matches_collision()
	_check_deposits()
	_check_dry_ice()
	_check_markers()
	_check_route()
	_check_rim()
	await _check_dressing_overlaps()
	_check_pond_cells()
	_check_floor_by_pond()
	_check_slabs()
	_check_landmark_bases()
	_check_scatter_ground()
	_check_deposit_tops()
	await _check_solids()
	_check_walkways()
	await _check_dressing()
	await _check_regrow()
	print("checks took %d ms" % (Time.get_ticks_msec() - t0))
	print("SPIKE RESULT: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


func _fail(text: String) -> void:
	failures += 1
	print("  FAIL " + text)


func _summary(name: String, before: int, detail: String) -> void:
	print("%s %s: %s" % ["ok  " if failures == before else "BAD ", name, detail])


func _down(x: float, z: float, mask: int) -> Dictionary:
	ray.from = Vector3(x, 400.0, z)
	ray.to = Vector3(x, -50.0, z)
	ray.collision_mask = mask
	return space.intersect_ray(ray)


# Flat areas hold their height to the centimetre, out to the edge of the disc.
func _check_flats() -> void:
	var before: int = failures
	var worst: float = 0.0
	for f_v in FLATS:
		var f: Array = f_v as Array
		var centre: Vector2 = f[1] as Vector2
		var radius: float = float(f[2])
		var h: float = float(f[3])
		var points: Array[Vector2] = []
		for k in range(4):
			var a: float = PI * 0.25 + k * PI * 0.5
			points.append(centre + Vector2(cos(a), sin(a)) * (radius - 0.1))
		var i: int = 0
		while points.size() < 20:
			var p: Vector2 = centre + Vector2.from_angle(i * 2.39996323) * radius * sqrt((i + 0.5) / 24.0)
			i += 1
			if p.distance_to(POND_CENTRE) < POND_RADIUS + 1.0:
				continue
			points.append(p)
		for p in points:
			var hit: Dictionary = _down(p.x, p.y, LAYER_TERRAIN)
			if hit.is_empty() or hit["rid"] != terrain_rid:
				_fail("%s: no terrain at %s" % [String(f[0]), p])
				continue
			var y: float = (hit["position"] as Vector3).y
			worst = maxf(worst, absf(y - h))
			if absf(y - h) > FLAT_TOLERANCE:
				_fail("%s: height %.4f at %s, want %.2f" % [String(f[0]), y, p, h])
	_summary("flats", before, "60 samples, worst error %.5f m" % worst)


# The pan is POND_DEPTH deep at the middle and meets the floor at its radius. Over the whole disc,
# both the drawn ground and the collision lie between that depth and the full waterline, so the
# painted water is never more than POND_DEPTH under the line the pumps float at and the player
# wades. Samples every half metre; the bug caught is a bowl deeper than the ruling, or a mesh and
# collision that dip under it between vertices.
func _check_pond() -> void:
	var before: int = failures
	var mid: Dictionary = _down(POND_CENTRE.x, POND_CENTRE.y, LAYER_TERRAIN)
	var mid_y: float = (mid["position"] as Vector3).y if not mid.is_empty() else 99.0
	if absf(mid_y + POND_DEPTH) > 0.05:
		_fail("pond middle at %.3f, want %.2f" % [mid_y, -POND_DEPTH])
	for k in range(8):
		var p: Vector2 = POND_CENTRE + Vector2.from_angle(k * TAU / 8.0) * (POND_RADIUS + 1.0)
		var hit: Dictionary = _down(p.x, p.y, LAYER_TERRAIN)
		if hit.is_empty() or absf((hit["position"] as Vector3).y) > FLAT_TOLERANCE:
			_fail("pond edge not at floor height at %s" % p)
	var lowest: float = INF
	var highest: float = -INF
	var samples: int = 0
	var bad: int = 0
	var n: int = int(POND_RADIUS * 2.0)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var p: Vector2 = POND_CENTRE + Vector2(i, j) * 0.5
			if p.distance_to(POND_CENTRE) > POND_RADIUS:
				continue
			var hit: Dictionary = _down(p.x, p.y, LAYER_TERRAIN)
			var drawn: float = _ground(p.x, p.y)
			if hit.is_empty() or is_nan(drawn):
				continue
			samples += 1
			var y: float = (hit["position"] as Vector3).y
			lowest = minf(lowest, minf(y, drawn))
			highest = maxf(highest, maxf(y, drawn))
			if minf(y, drawn) < -POND_DEPTH - 0.005 or maxf(y, drawn) > POND_FULL + 0.005:
				bad += 1
				if bad <= 3:
					_fail("pond pan at (%.1f, %.1f): collision %.3f, drawn %.3f, want %.2f to %.2f" % [p.x, p.y, y, drawn, -POND_DEPTH, POND_FULL])
	_summary("pond", before, "middle %.3f m; %d samples on the pan from %.3f to %.3f m" % [mid_y, samples, lowest, highest])


# The collision heightmap and the generator agree at the grid vertices.
func _check_collision_matches_field() -> void:
	var before: int = failures
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH)) as Dictionary
	var field: Field = Field.new(layout)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var worst: float = 0.0
	for i in range(300):
		var x: float = GRID_STEP * rng.randi_range(-120, 380)
		var z: float = GRID_STEP * rng.randi_range(-250, 250)
		var hit: Dictionary = _down(x, z, LAYER_TERRAIN)
		if hit.is_empty() or hit["rid"] != terrain_rid:
			continue
		var want: float = field.height(x, z)
		var err: float = absf((hit["position"] as Vector3).y - want)
		worst = maxf(worst, err)
		if err > 0.005:
			_fail("collision %.3f vs field %.3f at (%.0f, %.0f)" % [(hit["position"] as Vector3).y, want, x, z])
	_summary("collision vs field", before, "300 vertices, worst %.5f m" % worst)


# What the player sees is what the player stands on.
func _check_mesh_matches_collision() -> void:
	var before: int = failures
	var terrain: Node = basin.get_node("Terrain")
	var worst: float = 0.0
	var tested: int = 0
	for name in ["Chunk_1_3", "Chunk_2_4", "Chunk_3_2", "Chunk_4_5"]:
		var mi: MeshInstance3D = terrain.get_node_or_null(name) as MeshInstance3D
		if mi == null:
			_fail("missing " + name)
			continue
		var verts: PackedVector3Array = (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]) as PackedVector3Array
		for k in range(0, verts.size(), 97):
			var w: Vector3 = mi.global_transform * verts[k]
			var hit: Dictionary = _down(w.x, w.z, LAYER_TERRAIN)
			if hit.is_empty() or hit["rid"] != terrain_rid:
				continue
			tested += 1
			var err: float = absf((hit["position"] as Vector3).y - w.y)
			worst = maxf(worst, err)
			if err > 0.005:
				_fail("%s vertex %.3f vs collision %.3f at (%.1f, %.1f)" % [name, w.y, (hit["position"] as Vector3).y, w.x, w.z])
	_summary("mesh vs collision", before, "%d vertices, worst %.5f m" % [tested, worst])


# Each deposit is a layer-4 box exactly the size of its rectangle, 1 m tall, tagged with its item.
func _check_deposits() -> void:
	var before: int = failures
	for d_v in DEPOSITS:
		var d: Array = d_v as Array
		var id: StringName = d[0] as StringName
		var c: Vector3 = d[1] as Vector3
		var cells: Vector2 = d[2] as Vector2
		var hit: Dictionary = _down(c.x, c.z, LAYER_DEPOSITS)
		if hit.is_empty():
			_fail("%s: no layer-4 collider at the centre" % id)
			continue
		var body: Object = hit["collider"]
		var meta: Variant = body.get_meta(&"item_id", &"") if body is Node else &""
		if typeof(meta) != TYPE_STRING_NAME or meta != id:
			_fail("%s: collider item_id is %s" % [id, meta])
		var top: float = (hit["position"] as Vector3).y
		if absf(top - (c.y + DEPOSIT_BOX_HEIGHT)) > FLAT_TOLERANCE:
			_fail("%s: box top %.3f, want %.2f" % [id, top, c.y + DEPOSIT_BOX_HEIGHT])
		var half: Vector2 = cells * 0.5
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var inside: Dictionary = _down(c.x + sx * (half.x - 0.1), c.z + sz * (half.y - 0.1), LAYER_DEPOSITS)
				var out_x: Dictionary = _down(c.x + sx * (half.x + 0.1), c.z, LAYER_DEPOSITS)
				var out_z: Dictionary = _down(c.x, c.z + sz * (half.y + 0.1), LAYER_DEPOSITS)
				if inside.is_empty():
					_fail("%s: corner %s,%s not covered" % [id, sx, sz])
				if not out_x.is_empty() or not out_z.is_empty():
					_fail("%s: box reaches past the rectangle on side %s,%s" % [id, sx, sz])
		var ground: Dictionary = _down(c.x, c.z, LAYER_TERRAIN)
		if ground.is_empty() or absf((ground["position"] as Vector3).y - c.y) > FLAT_TOLERANCE:
			_fail("%s: ground under the deposit is not at %.1f m" % [id, c.y])
	_summary("deposits", before, "%d boxes" % DEPOSITS.size())


func _check_dry_ice() -> void:
	var before: int = failures
	var patches: Node = basin.get_node_or_null("DryIcePatches")
	var found: Array[Vector2] = []
	if patches != null:
		for child in patches.get_children():
			var n3: Node3D = child as Node3D
			found.append(Vector2(n3.global_position.x, n3.global_position.z))
			var vents: int = 0
			for v in n3.find_children("vent_*", "Marker3D", true, false):
				vents += 1
			if vents == 0:
				_fail("%s has no vent markers" % n3.name)
	for want in DRY_ICE:
		var ok: bool = false
		for f in found:
			ok = ok or f.distance_to(want as Vector2) < 0.01
		if not ok:
			_fail("no dry ice patch at %s" % want)
	_summary("dry ice", before, "%d patches" % found.size())


func _check_markers() -> void:
	var before: int = failures
	for m_v in MARKERS:
		var m: Array = m_v as Array
		var node: Marker3D = basin.get_node_or_null(String(m[0])) as Marker3D
		if node == null or node.global_position.distance_to(m[1] as Vector3) > 0.01:
			_fail("marker %s missing or misplaced" % String(m[0]))
	var spawn: Marker3D = basin.get_node_or_null("player_spawn") as Marker3D
	if spawn == null:
		_fail("no player_spawn")
	else:
		var p: Vector3 = spawn.global_position
		var on_lander: bool = p.x >= -2.0 and p.x < 3.0 and p.z >= -2.0 and p.z < 3.0
		if on_lander or Vector2(p.x, p.z).length() > 12.0 or absf(p.y) > FLAT_TOLERANCE:
			_fail("player_spawn at %s is not beside the lander cells on the floor" % p)
		# Bug caught: the layout's spawn drifts from the one world.tscn overrides it with, so this
		# check and walk.tscn test a start the game never uses.
		var yaw: float = rad_to_deg(spawn.global_basis.get_euler().y)
		if p.distance_to(SPAWN_AT) > 0.01 or absf(angle_difference(deg_to_rad(yaw), deg_to_rad(SPAWN_YAW_DEG))) > deg_to_rad(0.1):
			_fail("player_spawn at %s facing %.1f deg, want %s facing %.1f deg" % [p, yaw, SPAWN_AT, SPAWN_YAW_DEG])
		var over: Variant = _world_spawn_override()
		if over == null:
			_fail("world.tscn has no transform override on Basin/player_spawn to compare with")
		else:
			var want: Transform3D = over as Transform3D
			var got: Transform3D = spawn.transform
			if got.origin.distance_to(want.origin) > 0.01 or not got.basis.is_equal_approx(want.basis):
				_fail("player_spawn %s is not world.tscn's override %s" % [got, want])
	_summary("markers", before, "spawn matches world.tscn's override, fluorite_pad, ice_shelf")


# The transform world.tscn sets on Basin/player_spawn, or null when it sets none.
func _world_spawn_override() -> Variant:
	var state: SceneState = (load(WORLD_SCENE) as PackedScene).get_state()
	for i in range(state.get_node_count()):
		if state.get_node_name(i) != &"player_spawn" or String(state.get_node_path(i, true)).trim_prefix("./") != "Basin":
			continue
		for k in range(state.get_node_property_count(i)):
			if state.get_node_property_name(i, k) == &"transform":
				return state.get_node_property_value(i, k)
	return null


# Spawn to the gap, the pad and the shelf: every step is walkable and a capsule fits.
func _check_route() -> void:
	var before: int = failures
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH)) as Dictionary
	var spawn: Vector3 = (basin.get_node("player_spawn") as Marker3D).global_position
	var path: Array[Vector2] = [Vector2(spawn.x, spawn.z)]
	var pad_after: int = 4
	var route: Array = layout["route"] as Array
	for i in range(route.size()):
		var n: Dictionary = route[i] as Dictionary
		path.append(Vector2(float(n["x"]), float(n["z"])))
		if i == pad_after:
			path.append(FLATS[1][1] as Vector2)
	path.append(FLATS[2][1] as Vector2)
	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	var shape_q := PhysicsShapeQueryParameters3D.new()
	shape_q.shape = capsule
	shape_q.collision_mask = LAYER_TERRAIN
	# Solid dressing is walked round; _check_walkways keeps a path clear round every deposit.
	shape_q.exclude = dressing_solids
	var steepest: float = 0.0
	var steep_at := Vector2.ZERO
	var samples: int = 0
	var length: float = 0.0
	for s in range(path.size() - 1):
		var a: Vector2 = path[s]
		var b: Vector2 = path[s + 1]
		var seg: float = a.distance_to(b)
		length += seg
		var steps: int = maxi(1, ceili(seg / ROUTE_STEP))
		for k in range(steps):
			var p: Vector2 = a.lerp(b, float(k) / steps)
			var hit: Dictionary = _down(p.x, p.y, LAYER_TERRAIN)
			samples += 1
			if hit.is_empty() or hit["rid"] != terrain_rid:
				_fail("route blocked by %s at %s" % ["nothing" if hit.is_empty() else str(hit["collider"]), p])
				continue
			var nrm: Vector3 = hit["normal"] as Vector3
			var deg: float = rad_to_deg(acos(clampf(nrm.y, -1.0, 1.0)))
			if deg > steepest:
				steepest = deg
				steep_at = p
			var ground: Vector3 = hit["position"] as Vector3
			shape_q.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * (CAPSULE_HEIGHT * 0.5 + CAPSULE_LIFT))
			if not space.intersect_shape(shape_q, 1).is_empty():
				_fail("capsule does not fit at %s" % p)
	if steepest > WALK_MAX_DEG:
		_fail("route slope %.1f deg at %s" % [steepest, steep_at])
	_summary("route", before, "%.0f m, %d samples, steepest %.1f deg at (%.0f, %.0f)" % [length, samples, steepest, steep_at.x, steep_at.y])


# Flood fills over a 2 m grid. With the gap blocked, a generous walker (any walkable triangle,
# eight neighbours, free to slide down steep ground) must stay inside the rim. With the gap
# open, a strict walker (both triangles walkable, four neighbours) must reach the pad and shelf.
func _check_rim() -> void:
	var before: int = failures
	var nx: int = int((GRID_MAX.x - GRID_MIN.x) / GRID_STEP)
	var nz: int = int((GRID_MAX.y - GRID_MIN.y) / GRID_STEP)
	var count: int = nx * nz
	var any_ok := PackedByteArray()
	var all_ok := PackedByteArray()
	var height := PackedFloat32Array()
	any_ok.resize(count)
	all_ok.resize(count)
	height.resize(count)
	var limit: float = cos(deg_to_rad(WALK_MAX_DEG))
	var offsets: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(1.5, 0.5), Vector2(0.5, 1.5), Vector2(1.5, 1.5)]
	for j in range(nz):
		for i in range(nx):
			var x0: float = GRID_MIN.x + i * GRID_STEP
			var z0: float = GRID_MIN.y + j * GRID_STEP
			var good: int = 0
			var blocked: bool = false
			var sum_h: float = 0.0
			for o in offsets:
				var hit: Dictionary = _down(x0 + o.x, z0 + o.y, LAYER_TERRAIN)
				if hit.is_empty() or hit["rid"] != terrain_rid:
					blocked = true
					continue
				sum_h += (hit["position"] as Vector3).y
				if (hit["normal"] as Vector3).y >= limit:
					good += 1
			var k: int = j * nx + i
			height[k] = INF if blocked else sum_h * 0.25
			any_ok[k] = 1 if good > 0 and not blocked else 0
			all_ok[k] = 1 if good == 4 and not blocked else 0
	var start: Vector2 = Vector2((basin.get_node("player_spawn") as Marker3D).global_position.x, (basin.get_node("player_spawn") as Marker3D).global_position.z)
	var start_k: int = _cell(start, nx, nz)
	# Generous walker with the gap closed.
	var gap_r: Vector2 = Vector2(RIM_CREST - 32.0, RIM_CREST + 15.0)
	var gap_half: float = GAP_WIDTH * 0.5 + 10.0
	var closed := any_ok.duplicate()
	for j in range(nz):
		for i in range(nx):
			var cx: float = GRID_MIN.x + i * GRID_STEP + 1.0
			var cz: float = GRID_MIN.y + j * GRID_STEP + 1.0
			if cx > gap_r.x and cx < gap_r.y and absf(cz) < gap_half:
				closed[j * nx + i] = 0
	var reached: PackedByteArray = _fill(closed, height, start_k, nx, nz, true)
	var escaped: int = 0
	var escape_at := Vector2.ZERO
	for k in range(count):
		if reached[k] == 1:
			var c: Vector2 = Vector2(GRID_MIN.x + (k % nx) * GRID_STEP + 1.0, GRID_MIN.y + (k / nx) * GRID_STEP + 1.0)
			if c.length() > RIM_CREST + 15.0:
				escaped += 1
				escape_at = c
	if escaped > 0:
		_fail("with the gap closed a walker leaves the crater, e.g. at %s (%d cells)" % [escape_at, escaped])
	# Strict walker with the gap open.
	var open_fill: PackedByteArray = _fill(all_ok, height, start_k, nx, nz, false)
	for f_i in [1, 2]:
		var target: Vector2 = FLATS[f_i][1] as Vector2
		if open_fill[_cell(target, nx, nz)] != 1:
			_fail("a strict walker cannot reach %s" % String(FLATS[f_i][0]))
	var walkable: int = 0
	for k in range(count):
		walkable += all_ok[k]
	_summary("rim and reach", before, "%d cells, %d strictly walkable, %d escape cells with the gap closed" % [count, walkable, escaped])


func _cell(p: Vector2, nx: int, nz: int) -> int:
	var i: int = clampi(int(floor((p.x - GRID_MIN.x) / GRID_STEP)), 0, nx - 1)
	var j: int = clampi(int(floor((p.y - GRID_MIN.y) / GRID_STEP)), 0, nz - 1)
	return j * nx + i


func _fill(ok: PackedByteArray, height: PackedFloat32Array, start: int, nx: int, nz: int, generous: bool) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(ok.size())
	var queue := PackedInt32Array([start])
	seen[start] = 1
	var head: int = 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if generous:
		dirs.append_array([Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)])
	while head < queue.size():
		var k: int = queue[head]
		head += 1
		var i: int = k % nx
		var j: int = k / nx
		for d in dirs:
			var ni: int = i + d.x
			var nj: int = j + d.y
			if ni < 0 or nj < 0 or ni >= nx or nj >= nz:
				continue
			var nk: int = nj * nx + ni
			if seen[nk] == 1:
				continue
			var can: bool = ok[nk] == 1 or (generous and height[nk] < height[k] - 0.05)
			if not can:
				continue
			seen[nk] = 1
			queue.append(nk)
	return seen


# --- dressing and the pond --------------------------------------------------------------------

static func _slot_xf(buf: PackedFloat32Array, o: int) -> Transform3D:
	return Transform3D(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]), Vector3(buf[o + 2], buf[o + 6], buf[o + 10]), Vector3(buf[o + 3], buf[o + 7], buf[o + 11]))


static func _stride(mm: MultiMesh) -> int:
	return 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)


# Every triangle of `mesh`, three corners each.
func _tris(mesh: Mesh) -> PackedVector3Array:
	if tri_cache.has(mesh):
		return tri_cache[mesh]
	var out := PackedVector3Array()
	for s in range(mesh.get_surface_count()):
		var arr: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			out.append_array(verts)
		else:
			for k in idx:
				out.append(verts[k])
	tri_cache[mesh] = out
	return out


# Rocks and ore stones never pass through crystals, and no scatter stone passes through any
# deposit piece. Each piece's part above the ground becomes a convex hull; crystals and host
# rocks are static bodies on LAYER_CHECK, host rocks, ore stones and nearby scatter query them.
func _check_dressing_overlaps() -> void:
	var before: int = failures
	var holder := Node3D.new()
	basin.add_child(holder)
	var queries: Array = []
	var counts: Dictionary = {"Crystals": 0, "Rocks": 0, "Gravel": 0, "Scatter": 0}
	var rects: Array[Rect2] = []
	var grounds: Array[float] = []
	for dep_n in basin.get_node("Deposits").get_children():
		var dep: Node3D = dep_n as Node3D
		var ground: float = dep.global_position.y
		var col: CollisionShape3D = dep.get_node("Collider") as CollisionShape3D
		var size: Vector3 = (col.shape as BoxShape3D).size
		rects.append(Rect2(dep.global_position.x - size.x * 0.5, dep.global_position.z - size.z * 0.5, size.x, size.z).grow(SCATTER_NEAR))
		grounds.append(ground)
		for part in ["Crystals", "Rocks", "Gravel"]:
			var mmi: MultiMeshInstance3D = dep.get_node_or_null(part) as MultiMeshInstance3D
			if mmi == null:
				continue
			var mm: MultiMesh = mmi.multimesh
			var buf: PackedFloat32Array = mm.buffer
			var tris: PackedVector3Array = _tris(mm.mesh)
			for i in range(mm.instance_count):
				var pts: PackedVector3Array = _above(tris, mmi.global_transform * _slot_xf(buf, i * _stride(mm)), ground + SEEN_ABOVE)
				if pts.size() < 4:
					continue
				counts[part] = int(counts[part]) + 1
				var rid: RID = RID()
				if part != "Gravel":
					rid = _hull_body(holder, pts)
				if part != "Crystals":
					queries.append(["%s/%s #%d" % [dep.name, part, i], pts, rid])
	for n in basin.get_node("Scatter").find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		var mm: MultiMesh = mmi.multimesh
		var buf: PackedFloat32Array = mm.buffer
		for i in range(mm.instance_count):
			var xf: Transform3D = mmi.global_transform * _slot_xf(buf, i * _stride(mm))
			for r in range(rects.size()):
				if rects[r].has_point(Vector2(xf.origin.x, xf.origin.z)):
					var pts: PackedVector3Array = _above(_tris(mm.mesh), xf, grounds[r] + SEEN_ABOVE)
					if pts.size() >= 4:
						counts["Scatter"] = int(counts["Scatter"]) + 1
						queries.append(["Scatter/%s #%d" % [mmi.name, i], pts, RID()])
					break
	await physics_frame
	await physics_frame
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = LAYER_CHECK
	var through: Dictionary = {"Rocks": 0, "Gravel": 0, "Scatter": 0}
	for q_v in queries:
		var entry: Array = q_v as Array
		var label: String = String(entry[0])
		var shape := ConvexPolygonShape3D.new()
		var pts: PackedVector3Array = entry[1] as PackedVector3Array
		var centre: Vector3 = _mean(pts)
		var local := PackedVector3Array()
		for p in pts:
			local.append(p - centre)
		shape.points = local
		shape.margin = 0.001
		q.shape = shape
		q.transform = Transform3D(Basis.IDENTITY, centre)
		var own: RID = entry[2] as RID
		var skip: Array[RID] = []
		if own.is_valid():
			skip.append(own)
		q.exclude = skip
		var hits: Array[Dictionary] = space.intersect_shape(q, 4)
		if hits.is_empty():
			continue
		var kind: String = "Scatter" if label.begins_with("Scatter") else label.get_slice("/", 1).get_slice(" ", 0)
		through[kind] = int(through[kind]) + 1
		if int(through[kind]) <= 4:
			var other: Node = hits[0]["collider"] as Node
			_fail("%s passes through %s" % [label, String(other.get_meta(&"label", other.name))])
	holder.queue_free()
	_summary("dressing overlaps", before, "%d crystals, %d host rocks, %d ore stones, %d scatter stones near deposits; through a crystal or host rock: %d host rocks, %d ore stones, %d scatter" % [int(counts["Crystals"]), int(counts["Rocks"]), int(counts["Gravel"]), int(counts["Scatter"]), int(through["Rocks"]), int(through["Gravel"]), int(through["Scatter"])])


# The corners of every triangle at or above height `floor_y`, and the points where its edges cross
# that height, in world space.
func _above(tris: PackedVector3Array, xf: Transform3D, floor_y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for t in range(0, tris.size(), 3):
		var w: Array[Vector3] = [xf * tris[t], xf * tris[t + 1], xf * tris[t + 2]]
		for k in range(3):
			var a: Vector3 = w[k]
			var b: Vector3 = w[(k + 1) % 3]
			if a.y >= floor_y:
				out.append(a)
			if (a.y - floor_y) * (b.y - floor_y) < 0.0:
				out.append(a.lerp(b, (floor_y - a.y) / (b.y - a.y)))
	return out


func _mean(pts: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in pts:
		sum += p
	return sum / float(maxi(pts.size(), 1))


func _hull_body(holder: Node3D, pts: PackedVector3Array) -> RID:
	var centre: Vector3 = _mean(pts)
	var local := PackedVector3Array()
	for p in pts:
		local.append(p - centre)
	var shape := ConvexPolygonShape3D.new()
	shape.points = local
	shape.margin = 0.001
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_CHECK
	body.collision_mask = 0
	body.position = centre
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	holder.add_child(body)
	body.set_meta(&"label", "a piece at (%.1f, %.1f, %.1f)" % [centre.x, centre.y, centre.z])
	return body.get_rid()


# The water the terrain shader draws against the sim's pond disc. The shader's waterline
# (pond_edge in shaders/terrain.gdshader) is worked out here from the same noise at its top mip.
# At every level no build cell's centre is under water; full, every pond cell's centre is, each by
# at least the soft edge's half width, so the mask there is fully water or fully dry.
func _check_pond_cells() -> void:
	var before: int = failures
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH)) as Dictionary
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH)) as Dictionary
	var lp: Dictionary = layout["pond"] as Dictionary
	var mp: Dictionary = (map["pond"] as Array)[0] as Dictionary
	var pc: Vector2 = Field.v2(mp["centre"])
	var pr: float = float(mp["radius"])
	if Field.v2(lp["centre"]) != pc or float(lp["radius"]) != pr:
		_fail("layout pond %s r %s is not the sim's pond %s r %s" % [lp["centre"], lp["radius"], mp["centre"], mp["radius"]])
	var tex: NoiseTexture2D = load(NOISE_FBM) as NoiseTexture2D
	fbm = tex.noise.get_seamless_image(tex.width, tex.height, tex.invert, tex.in_3d_space, tex.seamless_blend_skirt, tex.normalize)
	var mat: ShaderMaterial = load(TERRAIN_MATERIAL) as ShaderMaterial
	var w: Dictionary = {}
	for key in ["pond", "pond_full_height", "shore_wobble", "shore_ripple", "shore_pinned", "pond_wet_margin", "pond_dry_margin", "pond_aa"]:
		var v: Variant = mat.get_shader_parameter(key)
		if v == null:
			_fail("terrain material has no %s" % key)
			return
		w[key] = v
	var pond: Vector4 = w["pond"] as Vector4
	if Vector2(pond.x, pond.y) != pc or pond.z != pr:
		_fail("material pond %s is not the sim's pond" % pond)
	var aa: float = float(w["pond_aa"])
	var wet_m: float = float(w["pond_wet_margin"])
	var dry_m: float = float(w["pond_dry_margin"])
	if aa >= wet_m or aa >= dry_m:
		_fail("the waterline's soft edge %.3f m is not narrower than its margins %.3f and %.3f m" % [aa, wet_m, dry_m])
	var game: Node = root.get_node(^"Game")
	var sim: Sim = game.get(&"sim") as Sim
	var lo: Vector2i = Vector2i(floori(pc.x - pr - 4.0), floori(pc.y - pr - 4.0))
	var hi: Vector2i = Vector2i(ceili(pc.x + pr + 4.0), ceili(pc.y + pr + 4.0))
	var pond_cells: int = 0
	var build_cells: int = 0
	var wet_worst: float = -INF
	var dry_worst: float = INF
	var min_cover: float = 1.0
	var max_spill: float = 0.0
	for lvl in POND_LEVELS:
		for z in range(lo.y, hi.y):
			for x in range(lo.x, hi.x):
				var cell := Vector2i(x, z)
				var area: StringName = sim.world.area_at(cell)
				var c: Vector2 = Vector2(x + 0.5, z + 0.5)
				var e: float = _pond_edge(c, lvl, w)
				if area == &"build":
					build_cells += 1 if lvl == 1.0 else 0
					dry_worst = minf(dry_worst, e)
					if e < dry_m - 0.001:
						_fail("pond %.2f: the water comes within %.3f m of build cell %s's centre" % [lvl, e, cell])
					if lvl == 1.0 and e < 1.5:
						max_spill = maxf(max_spill, _cover(cell, lvl, w))
				elif area == &"pond" and lvl == 1.0:
					pond_cells += 1
					wet_worst = maxf(wet_worst, e)
					if e > -(wet_m - 0.001):
						_fail("pond full: pond cell %s's centre is not under water (edge %.3f m)" % [cell, e])
					if e > -1.5:
						min_cover = minf(min_cover, _cover(cell, lvl, w))
	if max_spill > BUILD_CELL_WET_MAX:
		_fail("full pond covers %.0f%% of a build cell, over %.0f%%" % [max_spill * 100.0, BUILD_CELL_WET_MAX * 100.0])
	if min_cover < POND_CELL_WET_MIN:
		_fail("full pond covers only %.0f%% of a pond cell, under %.0f%%" % [min_cover * 100.0, POND_CELL_WET_MIN * 100.0])
	_summary("pond cells", before, "%d pond cells all under water at full (edge at most %.3f m), %d build cells dry at %d levels (edge at least %.3f m); a rim pond cell is at least %.0f%% water, a build cell at most %.0f%%" % [pond_cells, wet_worst, build_cells, POND_LEVELS.size(), dry_worst, min_cover * 100.0, max_spill * 100.0])


# Share of `cell` under water, from 6 x 6 points.
func _cover(cell: Vector2i, lvl: float, w: Dictionary) -> float:
	var wet: int = 0
	for j in range(6):
		for i in range(6):
			if _pond_edge(Vector2(cell.x + (i + 0.5) / 6.0, cell.y + (j + 0.5) / 6.0), lvl, w) < 0.0:
				wet += 1
	return float(wet) / 36.0


func _pond_raw(xz: Vector2, shore_r: float, amp: float, w: Dictionary) -> float:
	var pond: Vector4 = w["pond"] as Vector4
	var n: float = (_fbm(xz / 37.0 + Vector2(0.13, 0.71)) - 0.5) * 2.0 * float(w["shore_wobble"]) + (_fbm(xz / 6.0 + Vector2(0.4, 0.4)) - 0.5) * 2.0 * float(w["shore_ripple"])
	return xz.distance_to(Vector2(pond.x, pond.y)) - shore_r + n * amp


func _pond_pull(c: Vector2, shore_r: float, amp: float, full: float, w: Dictionary) -> float:
	var pond: Vector4 = w["pond"] as Vector4
	var g: float = _pond_raw(c, shore_r, amp, w)
	if c.distance_to(Vector2(pond.x, pond.y)) <= pond.z:
		return maxf(g + float(w["pond_wet_margin"]), 0.0) * full
	return minf(g - float(w["pond_dry_margin"]), 0.0)


func _pond_edge(xz: Vector2, lvl: float, w: Dictionary) -> float:
	var pond: Vector4 = w["pond"] as Vector4
	var water_line: float = -pond.w + lvl * (float(w["pond_full_height"]) + pond.w)
	var shore_r: float = pond.z * sqrt(maxf(1.0 - sqrt(clampf(-water_line / pond.w, 0.0, 1.0)), 0.0))
	var amp: float = lerpf(1.0, float(w["shore_pinned"]), smoothstep(pond.z - 3.0, pond.z, shore_r))
	var d: float = _pond_raw(xz, shore_r, amp, w)
	if absf(xz.distance_to(Vector2(pond.x, pond.y)) - pond.z) > 3.0:
		return d
	var full: float = smoothstep(0.98, 1.0, lvl)
	var q: Vector2 = xz - Vector2(0.5, 0.5)
	var i: Vector2 = q.floor()
	var f: Vector2 = q - i
	var e00: float = _pond_pull(i + Vector2(0.5, 0.5), shore_r, amp, full, w)
	var e10: float = _pond_pull(i + Vector2(1.5, 0.5), shore_r, amp, full, w)
	var e01: float = _pond_pull(i + Vector2(0.5, 1.5), shore_r, amp, full, w)
	var e11: float = _pond_pull(i + Vector2(1.5, 1.5), shore_r, amp, full, w)
	return d - lerpf(lerpf(e00, e10, f.x), lerpf(e01, e11, f.x), f.y)


# Bilinear and repeating, like the shader's sampler at the top mip.
func _fbm(uv: Vector2) -> float:
	var wd: int = fbm.get_width()
	var ht: int = fbm.get_height()
	var x: float = uv.x * wd - 0.5
	var y: float = uv.y * ht - 0.5
	var x0: int = floori(x)
	var y0: int = floori(y)
	var fx: float = x - x0
	var fy: float = y - y0
	var a: float = fbm.get_pixel(posmod(x0, wd), posmod(y0, ht)).r
	var b: float = fbm.get_pixel(posmod(x0 + 1, wd), posmod(y0, ht)).r
	var c: float = fbm.get_pixel(posmod(x0, wd), posmod(y0 + 1, ht)).r
	var d: float = fbm.get_pixel(posmod(x0 + 1, wd), posmod(y0 + 1, ht)).r
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


# The test base through Game: built drills and belts, a save and load, removal, then a blueprint.
# After each step no Deposits or Scatter piece drawn at any size reaches over a held cell, and after
# removal every tracked piece is back where the build put it.
func _check_dressing() -> void:
	var before: int = failures
	var dressing: Node = basin.get_node_or_null("Dressing")
	if dressing == null:
		_fail("basin has no Dressing node")
		return
	# The dressing reads the ground from the terrain's collision heightmaps. Bug caught: a chunk
	# looked up off by one, so a piece's footprint is cut at the wrong height.
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var ground_err: float = 0.0
	for k in range(2000):
		var x: float = rng.randf_range(ground_min.x + 1.0, ground_min.x + ground_step * (ground_n.x - 2))
		var z: float = rng.randf_range(ground_min.y + 1.0, ground_min.y + ground_step * (ground_n.y - 2))
		var err: float = absf(float(dressing.call(&"_ground", x, z)) - _ground(x, z))
		if err > ground_err:
			ground_err = err
			if err > 0.001:
				_fail("the dressing's ground at (%.2f, %.2f) is %.3f m off the drawn ground" % [x, z, err])
	var game: Node = root.get_node(^"Game")
	game.set(&"paused", true)
	game.call(&"new_game", {"free_build": true, "all_unlocked": true})
	var ids: Array[int] = []
	for d_v in DEPOSITS:
		var d: Array = d_v as Array
		var c: Vector3 = d[1] as Vector3
		var cells: Vector2 = d[2] as Vector2
		var origin := Vector2i(roundi(c.x) - 1, floori(c.z - cells.y * 0.5) - 1)
		ids.append(_place(game, &"drill", origin))
	for x in range(BELT_FROM.x, BELT_TO.x + 1):
		ids.append(_place(game, &"belt", Vector2i(x, BELT_FROM.y)))
	dressing.call(&"_process", ONE_FRAME)
	var moving: int = int(dressing.call(&"moving_count"))
	if moving == 0:
		_fail("nothing was shrinking one frame after the base went down; pieces pop")
	dressing.call(&"settle")
	var held_n: int = _held(game).size()
	var built: Vector2i = _dressing_clear(game, "built base")
	var sim: Sim = game.get(&"sim") as Sim
	var loaded: Sim = Sim.from_bytes(sim.to_bytes(), sim.data)
	game.call(&"replace_sim", loaded)
	await process_frame
	var after_load: Vector2i = _dressing_clear(game, "after a load")
	if after_load != built:
		_fail("after a load %d pieces hide, before it %d" % [after_load.y, built.y])
	for id in ids:
		if id == 0:
			continue
		var r: Dictionary = game.call(&"send", Cmd.remove(id))
		if not bool(r.get("ok", false)):
			_fail("remove %d refused: %s" % [id, r])
	await process_frame
	dressing.call(&"settle")
	var restored: int = _dressing_restored(dressing)
	game.call(&"new_game", {"all_unlocked": true})
	var bp: int = _place(game, &"drill", Vector2i(-41, -27))
	var bp_built: bool = bool((game.get(&"sim") as Sim).entity(bp).get("built", true))
	await process_frame
	dressing.call(&"settle")
	var blueprint: Vector2i = _dressing_clear(game, "blueprint")
	if bp_built:
		_fail("the drill went down built, not as a blueprint")
	if blueprint.y == 0:
		_fail("a blueprint over the iron ore's north cluster hid nothing")
	game.call(&"send", Cmd.remove(bp))
	await process_frame
	dressing.call(&"settle")
	var restored_bp: int = _dressing_restored(dressing)
	# The audit's layouts: per deposit a drill by the east edge facing east and a belt run north to
	# south past it, built; then a drill by the west edge facing west and a belt run past the north
	# edge, as blueprints.
	var edges: Array[Vector2i] = []
	for pass_i in range(2):
		game.call(&"new_game", {"all_unlocked": true} if pass_i == 1 else {"free_build": true, "all_unlocked": true})
		for d_v in DEPOSITS:
			var d: Array = d_v as Array
			var c: Vector3 = d[1] as Vector3
			var half: Vector2 = (d[2] as Vector2) * 0.5
			var x0: int = int(c.x - half.x)
			var z0: int = int(c.z - half.y)
			var ex: int = int(c.x + half.x)
			var ez: int = int(c.z + half.y)
			var cz: int = int(c.z)
			if pass_i == 0:
				game.call(&"send", Cmd.place(&"drill", Vector2i(ex - 3, cz - 1), Grid.E))
				for z in range(z0 - 3, ez + 3):
					game.call(&"send", Cmd.place(&"belt", Vector2i(ex + 1, z), Grid.S))
			else:
				game.call(&"send", Cmd.place(&"drill", Vector2i(x0 + 1, cz - 1), Grid.W))
				for x in range(x0 - 3, ex + 3):
					game.call(&"send", Cmd.place(&"belt", Vector2i(x, z0 - 2), Grid.E))
		await process_frame
		dressing.call(&"settle")
		edges.append(_dressing_clear(game, "east edge, built" if pass_i == 0 else "north edge, blueprints"))
	# A carpet of belts over every build cell within three cells of each deposit, past every edge
	# cluster: whatever stands on build cells there goes, with its collision hulls.
	game.call(&"new_game", {"free_build": true, "all_unlocked": true})
	var csim: Sim = game.get(&"sim") as Sim
	var laid: int = 0
	for d_v in DEPOSITS:
		var d: Array = d_v as Array
		var c: Vector3 = d[1] as Vector3
		var half: Vector2 = (d[2] as Vector2) * 0.5
		for z in range(floori(c.z - half.y) - 3, ceili(c.z + half.y) + 3):
			for x in range(floori(c.x - half.x) - 3, ceili(c.x + half.x) + 3):
				var cell := Vector2i(x, z)
				if csim.world.area_at(cell) != &"build" or csim.entity_at(cell) != 0:
					continue
				var r: Dictionary = game.call(&"send", Cmd.place(&"belt", cell, 1))
				laid += 1 if bool(r.get("ok", false)) else 0
	await process_frame
	dressing.call(&"settle")
	var carpet: Vector2i = _dressing_clear(game, "carpet")
	var off_solid: Vector2i = _solids_follow_dressing()
	if off_solid.y == 0:
		_fail("the carpet switched off no collision hull")
	game.call(&"new_game", {})
	await process_frame
	var restored_carpet: int = _dressing_restored(dressing)
	var on_solid: Vector2i = _solids_follow_dressing()
	if on_solid.y != 0:
		_fail("%d collision hulls still off with nothing built" % on_solid.y)
	_summary("dressing", before, "%d tracked pieces; built base: %d pieces tested over %d held cells, %d hidden; after a load %d hidden; %d shrinking one frame in; removal restored %d parts; a blueprint hid %d and its removal restored %d parts; the audit's east edge layout hid %d, its north edge blueprints %d; a carpet of %d belts hid %d pieces and switched off %d of %d hulls, and a new game restored %d parts and every hull; a hidden piece that showed over no held cell had its corners at most %.3f m from one; the furthest corners of any hidden piece %.3f m (%s)" % [int(dressing.call(&"piece_count")), built.x, held_n, built.y, after_load.y, moving, restored, blueprint.y, restored_bp, edges[0].y, edges[1].y, laid, carpet.y, off_solid.y, off_solid.x, restored_carpet, give_way_worst, give_way_corners_worst, give_way_corners_note])


# Every dressing collision hull is off exactly while its piece is drawn below full size. x: hulls
# seen; y: hulls off.
func _solids_follow_dressing() -> Vector2i:
	var seen: int = 0
	var off: int = 0
	var wrong: int = 0
	for n in basin.find_children("*", "CollisionShape3D", true, false):
		var cs: CollisionShape3D = n as CollisionShape3D
		var shape_name: String = String(cs.name)
		if shape_name.get_slice_count("__") != 3:
			continue
		var mmi: MultiMeshInstance3D = cs.get_parent().get_parent().get_node_or_null(NodePath(shape_name.get_slice("__", 0))) as MultiMeshInstance3D
		if mmi == null:
			_fail("hull %s has no MultiMesh beside its body" % basin.get_path_to(cs))
			continue
		var slot: int = int(shape_name.get_slice("__", 1))
		var full: Basis = _slot_xf(mmi.multimesh.buffer, slot * _stride(mmi.multimesh)).basis
		var shrunk: bool = absf(full.determinant()) < 1e-6
		seen += 1
		off += 1 if cs.disabled else 0
		if cs.disabled != shrunk:
			wrong += 1
			if wrong <= 4:
				_fail("hull %s is %s while its piece is %s" % [basin.get_path_to(cs), "off" if cs.disabled else "on", "hidden" if shrunk else "shown"])
	return Vector2i(seen, off)


func _place(game: Node, def: StringName, origin: Vector2i) -> int:
	var r: Dictionary = game.call(&"send", Cmd.place(def, origin, 0 if def != &"belt" else 1))
	if not bool(r.get("ok", false)):
		_fail("place %s at %s refused: %s" % [def, origin, r])
		return 0
	return int(r["id"])


func _held(game: Node) -> Dictionary:
	var sim: Sim = game.get(&"sim") as Sim
	var held: Dictionary = {}
	for e in sim.entities():
		var def: GameData.MachineDef = sim.data.machine(e["def"])
		var origin: Vector2i = e["origin"]
		var rotation: int = e["rotation"]
		for cell in Grid.footprint(def.size, origin, rotation):
			held[cell] = true
	return held


# x: visible pieces whose bounds reach a held cell, tested by their part above the ground; y: pieces
# drawn at zero size there. Fails for any visible piece whose part above the ground, seen from
# above, crosses a held cell or whose corners above the ground come within the dressing's
# clearance of one (bug caught: a crystal left standing in a drill's chute); and for any hidden
# piece that showed over no held cell and whose corners had none within the clearance (bug caught:
# a piece giving way for a cell its box reaches but its rock does not). Notes the hidden piece whose
# corners stood furthest from a held cell, which the audit measures against GIVE_WAY_FAR.
func _dressing_clear(game: Node, tag: String) -> Vector2i:
	var held: Dictionary = _held(game)
	var dressing: Node = basin.get_node("Dressing")
	var clearance: float = float(dressing.get(&"clearance"))
	var tested: int = 0
	var hidden: int = 0
	var bad: int = 0
	var far: int = 0
	for group in ["Deposits", "Scatter"]:
		for n in basin.get_node(group).find_children("*", "MultiMeshInstance3D", true, false):
			var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
			var mm: MultiMesh = mmi.multimesh
			var buf: PackedFloat32Array = mm.buffer
			var base: PackedFloat32Array = dressing.call(&"base_buffer", mmi)
			if base.is_empty():
				base = buf
			var bounds: AABB = mm.mesh.get_aabb()
			var tris: PackedVector3Array = _tris(mm.mesh)
			for i in range(mm.instance_count):
				var xf: Transform3D = mmi.global_transform * _slot_xf(base, i * _stride(mm))
				var box: AABB = (xf * bounds).grow(1.0)
				var cells: Array[Vector2i] = []
				for z in range(floori(box.position.z), floori(box.end.z - 0.0001) + 1):
					for x in range(floori(box.position.x), floori(box.end.x - 0.0001) + 1):
						if held.has(Vector2i(x, z)):
							cells.append(Vector2i(x, z))
				if cells.is_empty():
					continue
				var shown: Transform3D = mmi.global_transform * _slot_xf(buf, i * _stride(mm))
				var foot: PackedVector2Array = _visible_foot(tris, xf, true)
				var corners: PackedVector2Array = _visible_foot(tris, xf, false)
				var gap: float = INF
				var gap_corners: float = INF
				for cell in cells:
					gap = minf(gap, _gap_to_cell(foot, cell))
					gap_corners = minf(gap_corners, _gap_to_cell(corners, cell))
				if absf(shown.basis.determinant()) < 1e-9:
					hidden += 1
					give_way_worst = maxf(give_way_worst, 0.0 if gap <= 0.0 else gap_corners)
					if gap_corners > give_way_corners_worst:
						give_way_corners_worst = gap_corners
						var at: Vector3 = xf.origin
						give_way_corners_note = "%s: %s #%d at (%.1f, %.1f), %.2f m tall, what shows of it %.2f m from a held cell%s" % [tag, basin.get_path_to(mmi), i, at.x, at.z, (xf * bounds).end.y - _ground(at.x, at.z), gap, ", past the audit's %.1f m line" % GIVE_WAY_FAR if gap_corners >= GIVE_WAY_FAR else ""]
					if gap > 0.0 and gap_corners > clearance + 0.01:
						far += 1
						if far <= 5:
							var own: PackedVector2Array = dressing.call(&"footprint", mmi, i)
							var own_gap: float = INF
							for cell in cells:
								own_gap = minf(own_gap, _gap_to_cell(own, cell))
							_fail("%s: %s #%d gave way with the nearest held cell %.2f m from what showed of it and %.2f m from its corners above the ground (%.2f m from the dressing's own outline)" % [tag, basin.get_path_to(mmi), i, gap, gap_corners, own_gap])
					continue
				tested += 1
				if gap_corners < clearance - 0.01:
					bad += 1
					if bad <= 5:
						_fail("%s: %s #%d stands %.2f m from a held cell, inside the %.2f m clearance" % [tag, basin.get_path_to(mmi), i, gap_corners, clearance])
					continue
				for cell in cells:
					if _gap_to_cell(foot, cell) <= 0.0 and _foot_cover(foot, cell) > 1e-4:
						bad += 1
						if bad <= 5:
							_fail("%s: %s #%d shows over held cell %s" % [tag, basin.get_path_to(mmi), i, cell])
						break
	return Vector2i(tested, hidden)


# The xz outline of the part of a piece above the drawn ground: its corners more than 0.01 m up
# (the outline the audit measures) and, when `crossings`, the points where its edges go into the
# ground (what shows of it from above).
func _visible_foot(tris: PackedVector3Array, xf: Transform3D, crossings: bool) -> PackedVector2Array:
	var above: float = 0.01
	var pts := PackedVector2Array()
	for t in range(0, tris.size(), 3):
		var w: Array[Vector3] = [xf * tris[t], xf * tris[t + 1], xf * tris[t + 2]]
		var d: Array[float] = []
		for k in range(3):
			d.append(w[k].y - _ground(w[k].x, w[k].z) - above)
		for k in range(3):
			if d[k] > 0.0:
				pts.append(Vector2(w[k].x, w[k].z))
			var j: int = (k + 1) % 3
			if crossings and (d[k] > 0.0) != (d[j] > 0.0):
				var q: Vector3 = w[k].lerp(w[j], d[k] / (d[k] - d[j]))
				pts.append(Vector2(q.x, q.z))
	if pts.size() < 3:
		return pts
	return Geometry2D.convex_hull(pts)


# Metres from an outline to the square of `cell`; 0 when they meet.
func _gap_to_cell(foot: PackedVector2Array, cell: Vector2i) -> float:
	if foot.is_empty():
		return INF
	var sq := PackedVector2Array([Vector2(cell), Vector2(cell.x + 1, cell.y), Vector2(cell.x + 1, cell.y + 1), Vector2(cell.x, cell.y + 1)])
	if foot.size() >= 3 and not Geometry2D.intersect_polygons(foot, sq).is_empty():
		return 0.0
	if Geometry2D.is_point_in_polygon(foot[0], sq):
		return 0.0
	if foot.size() == 2 and not Geometry2D.intersect_polyline_with_polygon(foot, sq).is_empty():
		return 0.0
	var best: float = INF
	for k in range(sq.size()):
		var a: Vector2 = sq[k]
		var b: Vector2 = sq[(k + 1) % sq.size()]
		for p in foot:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	for k in range(foot.size()):
		var a: Vector2 = foot[k]
		var b: Vector2 = foot[(k + 1) % foot.size()]
		for p in sq:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


# Square metres of `cell` under the outline.
func _foot_cover(foot: PackedVector2Array, cell: Vector2i) -> float:
	var sq := PackedVector2Array([Vector2(cell), Vector2(cell.x + 1, cell.y), Vector2(cell.x + 1, cell.y + 1), Vector2(cell.x, cell.y + 1)])
	var area: float = 0.0
	for poly in Geometry2D.intersect_polygons(foot, sq):
		var pts: PackedVector2Array = poly
		for k in range(pts.size()):
			area += pts[k].cross(pts[(k + 1) % pts.size()]) * 0.5
	return absf(area)


# Parts whose buffer is back to the base, byte for byte; fails for any that is not.
func _dressing_restored(dressing: Node) -> int:
	var ok: int = 0
	for group in ["Deposits", "Scatter"]:
		for n in basin.get_node(group).find_children("*", "MultiMeshInstance3D", true, false):
			var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
			var base: PackedFloat32Array = dressing.call(&"base_buffer", mmi)
			if base.is_empty():
				continue
			if mmi.multimesh.buffer != base:
				_fail("%s is not back as built after removal" % basin.get_path_to(mmi))
			else:
				ok += 1
	if int(dressing.call(&"hidden_count")) != 0:
		_fail("%d pieces still hidden with nothing built" % int(dressing.call(&"hidden_count")))
	return ok


# Regrowth waits for the player and for dropped packs. A belt over a crystal with a hull goes while
# a stand-in body on the player's layer (then one on the packs' layer) is inside the crystal's
# bounds: the crystal stays down with its hull off. The body steps away and it grows; the body
# steps back in while it grows and it sinks again; the body leaves and it comes back whole. A body
# just inside the regrow margin holds it down and one just outside does not. Bug caught: a piece
# that grows back round the player, pushes them or puts the camera inside it.
func _check_regrow() -> void:
	var before: int = failures
	var dressing: Node = basin.get_node("Dressing")
	var game: Node = root.get_node(^"Game")
	game.call(&"new_game", {"free_build": true, "all_unlocked": true})
	await process_frame
	dressing.call(&"settle")
	var sim: Sim = game.get(&"sim") as Sim
	var margin: float = float(dressing.get(&"regrow_margin"))
	# The tallest crystal with a hull whose middle is on a free build cell off the ore, inside what
	# shows of it.
	var pick: Dictionary = {}
	for dep in basin.get_node("Deposits").get_children():
		var mmi: MultiMeshInstance3D = dep.get_node_or_null("Crystals") as MultiMeshInstance3D
		var solid: Node = dep.get_node_or_null("Solid")
		if mmi == null or solid == null:
			continue
		var shapes: Dictionary = {}
		for cs_n in solid.get_children():
			var nm: String = String(cs_n.name)
			if nm.begins_with("Crystals__"):
				var list: Array = shapes.get(int(nm.get_slice("__", 1)), [])
				list.append(cs_n)
				shapes[int(nm.get_slice("__", 1))] = list
		var mm: MultiMesh = mmi.multimesh
		for slot_v in shapes:
			var slot: int = int(slot_v)
			var xf: Transform3D = mmi.global_transform * _slot_xf(mm.buffer, slot * _stride(mm))
			var box: AABB = xf * mm.mesh.get_aabb()
			var c: Vector3 = box.get_center()
			var cell := Vector2i(floori(c.x), floori(c.z))
			if sim.world.area_at(cell) != &"build" or sim.deposit_at(cell) != &"" or sim.entity_at(cell) != 0:
				continue
			if not Geometry2D.is_point_in_polygon(Vector2(c.x, c.z), _visible_foot(_tris(mm.mesh), xf, true)):
				continue
			if pick.is_empty() or box.end.y > float(pick["top"]):
				pick = {"mmi": mmi, "slot": slot, "box": box, "cell": cell, "top": box.end.y, "shapes": shapes[slot_v]}
	if pick.is_empty():
		_fail("regrow: no crystal with a hull stands over a free build cell")
		return
	var mmi_p: MultiMeshInstance3D = pick["mmi"]
	var slot_p: int = int(pick["slot"])
	var box_p: AABB = pick["box"]
	var cell_p: Vector2i = pick["cell"]
	var hulls: Array = pick["shapes"]
	var c_p: Vector3 = box_p.get_center()
	var gy: float = _ground(c_p.x, c_p.z)
	var shrink: float = float(dressing.get(&"shrink_seconds"))
	# Slow the dressing's own frames to nothing, so only the steps this check hands it move pieces.
	dressing.set(&"shrink_seconds", 1.0e6)
	var half_step: float = 0.5e6
	var cap := CapsuleShape3D.new()
	cap.radius = PLAYER_RADIUS
	cap.height = CAPSULE_HEIGHT
	var player: StaticBody3D = _stand_in(LAYER_PLAYER, cap)
	var crate := BoxShape3D.new()
	crate.size = Vector3(0.4, 0.3, 0.4)
	var pack: StaticBody3D = _stand_in(LAYER_PICKUPS, crate)
	var away := Vector3(c_p.x, gy - 50.0, c_p.z)
	player.global_position = away
	pack.global_position = away
	var states: Array[String] = []
	for case_v in [[player, Vector3(c_p.x, gy + CAPSULE_HEIGHT * 0.5, c_p.z), "the player"], [pack, Vector3(c_p.x, gy + 0.15, c_p.z), "a dropped pack"]]:
		var body: StaticBody3D = (case_v as Array)[0] as StaticBody3D
		var inside: Vector3 = (case_v as Array)[1] as Vector3
		var who: String = String((case_v as Array)[2])
		var belt: int = _place(game, &"belt", cell_p)
		await process_frame
		dressing.call(&"settle")
		if _piece_size(mmi_p, slot_p) > 0.0:
			_fail("regrow: a belt on %s did not hide the crystal" % cell_p)
		body.global_position = inside
		await _physics(2)
		game.call(&"send", Cmd.remove(belt))
		await process_frame
		dressing.call(&"_process", half_step)
		dressing.call(&"settle")
		var held: float = _piece_size(mmi_p, slot_p)
		var waiting: int = int(dressing.call(&"waiting_count"))
		if held > 0.0 or waiting == 0 or not _hulls_off(hulls, true):
			_fail("regrow: with %s inside its bounds the crystal came back to %.2f (waiting %d)" % [who, held, waiting])
		body.global_position = away
		await _physics(2)
		dressing.call(&"_process", half_step)
		var growing: float = _piece_size(mmi_p, slot_p)
		if growing < 0.4 or growing > 0.6:
			_fail("regrow: with %s gone the crystal is at %.2f after half its growing time" % [who, growing])
		body.global_position = inside
		await _physics(2)
		dressing.call(&"_process", half_step)
		dressing.call(&"settle")
		var sunk: float = _piece_size(mmi_p, slot_p)
		if sunk > 0.0 or int(dressing.call(&"waiting_count")) == 0 or not _hulls_off(hulls, true):
			_fail("regrow: %s stepped in while the crystal grew and it stood at %.2f" % [who, sunk])
		body.global_position = away
		await _physics(2)
		dressing.call(&"settle")
		var back: float = _piece_size(mmi_p, slot_p)
		if back < 1.0 or int(dressing.call(&"waiting_count")) != 0 or not _hulls_off(hulls, false):
			_fail("regrow: with %s gone for good the crystal is at %.2f with %d waiting" % [who, back, int(dressing.call(&"waiting_count"))])
		states.append("%s: down %.2f, growing %.2f, back down %.2f, whole %.2f" % [who, held, growing, sunk, back])
	# The margin: the player's side just inside the grown bounds, then just outside.
	var side_in := Vector3(box_p.end.x + margin + PLAYER_RADIUS - 0.1, gy + CAPSULE_HEIGHT * 0.5, c_p.z)
	var side_out := Vector3(box_p.end.x + margin + PLAYER_RADIUS + 0.05, gy + CAPSULE_HEIGHT * 0.5, c_p.z)
	var belt_m: int = _place(game, &"belt", cell_p)
	await process_frame
	dressing.call(&"settle")
	player.global_position = side_in
	await _physics(2)
	game.call(&"send", Cmd.remove(belt_m))
	await process_frame
	dressing.call(&"settle")
	var near: float = _piece_size(mmi_p, slot_p)
	if near > 0.0:
		_fail("regrow: the player 0.1 m inside the %.1f m margin did not hold the crystal down" % margin)
	player.global_position = side_out
	await _physics(2)
	dressing.call(&"settle")
	var clear: float = _piece_size(mmi_p, slot_p)
	if clear < 1.0:
		_fail("regrow: the player 0.05 m outside the %.1f m margin still held the crystal down (%.2f)" % [margin, clear])
	dressing.set(&"shrink_seconds", shrink)
	player.queue_free()
	pack.queue_free()
	game.call(&"new_game", {})
	await process_frame
	_summary("regrow waits", before, "a %.2f m crystal at (%.1f, %.1f): %s; margin %.1f m: inside %.2f, outside %.2f" % [box_p.size.y, c_p.x, c_p.z, "; ".join(states), margin, near, clear])


func _stand_in(layer: int, shape: Shape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	basin.add_child(body)
	return body


func _physics(frames: int) -> void:
	for k in range(frames):
		await physics_frame


# How large piece `slot` of `mmi` is drawn against its built size, from the cube root of the
# determinant of its transform.
func _piece_size(mmi: MultiMeshInstance3D, slot: int) -> float:
	var dressing: Node = basin.get_node("Dressing")
	var base: PackedFloat32Array = dressing.call(&"base_buffer", mmi)
	var mm: MultiMesh = mmi.multimesh
	var full: float = absf(_slot_xf(base, slot * _stride(mm)).basis.determinant())
	var now: float = absf(_slot_xf(mm.buffer, slot * _stride(mm)).basis.determinant())
	if full <= 0.0:
		return 1.0
	return snappedf(pow(now / full, 1.0 / 3.0), 0.0001)


func _hulls_off(hulls: Array, off: bool) -> bool:
	for cs_v in hulls:
		if (cs_v as CollisionShape3D).disabled != off:
			return false
	return not hulls.is_empty()


# One line, SOLID_ABOVE, for what the player walks through. Every crystal and host rock showing
# more than it has a hull of its own (bug caught: a 0.45 m crystal the player walks through); no
# ore stone reaches it; and nothing whose shown part lies over an ore patch reaches it (bug caught:
# a patch stone that blocks the player mining or building there).
func _check_deposit_tops() -> void:
	var before: int = failures
	var tall: int = 0
	var bare: int = 0
	var on_patch: int = 0
	var patch_worst: float = 0.0
	var gravel_worst: float = 0.0
	for dep_n in basin.get_node("Deposits").get_children():
		var dep: Node3D = dep_n as Node3D
		var size: Vector3 = ((dep.get_node("Collider") as CollisionShape3D).shape as BoxShape3D).size
		var lo := Vector2(dep.global_position.x - size.x * 0.5, dep.global_position.z - size.z * 0.5)
		var rect := PackedVector2Array([lo, lo + Vector2(size.x, 0.0), lo + Vector2(size.x, size.z), lo + Vector2(0.0, size.z)])
		var shapes: Dictionary = {}
		var solid: Node = dep.get_node_or_null("Solid")
		if solid != null:
			for cs_n in solid.get_children():
				var nm: String = String(cs_n.name)
				if nm.get_slice_count("__") == 3:
					shapes["%s__%s" % [nm.get_slice("__", 0), nm.get_slice("__", 1)]] = true
		for part in ["Crystals", "Rocks", "Gravel"]:
			var mmi: MultiMeshInstance3D = dep.get_node_or_null(part) as MultiMeshInstance3D
			if mmi == null:
				continue
			var mm: MultiMesh = mmi.multimesh
			var corners: PackedVector3Array = _corners_of(mm.mesh)
			var tris: PackedVector3Array = _tris(mm.mesh)
			for i in range(mm.instance_count):
				var xf: Transform3D = mmi.global_transform * _slot_xf(mm.buffer, i * _stride(mm))
				if absf(xf.basis.determinant()) < 1e-9:
					continue
				var top: float = -INF
				for v in corners:
					var w: Vector3 = xf * v
					top = maxf(top, w.y - _ground(w.x, w.z))
				if part == "Gravel":
					gravel_worst = maxf(gravel_worst, top)
					if top > SOLID_ABOVE:
						_fail("%s/Gravel #%d stands %.2f m, over %.1f m" % [dep.name, i, top, SOLID_ABOVE])
				elif top > SOLID_ABOVE + 0.005:
					tall += 1
					if not shapes.has("%s__%d" % [part, i]):
						bare += 1
						if bare <= 5:
							_fail("%s/%s #%d stands %.2f m with no hull" % [dep.name, part, i, top])
				var foot: PackedVector2Array = _visible_foot(tris, xf, true)
				if foot.size() >= 3 and not Geometry2D.intersect_polygons(foot, rect).is_empty():
					on_patch += 1
					patch_worst = maxf(patch_worst, top)
					if top > SOLID_ABOVE:
						_fail("%s/%s #%d stands %.2f m over the ore patch" % [dep.name, part, i, top])
	_summary("deposit tops", before, "%d crystals and host rocks over %.1f m, each with a hull; %d pieces show over an ore patch, the tallest %.2f m; ore stones at most %.2f m" % [tall, SOLID_ABOVE, on_patch, patch_worst, gravel_worst])


# --- the drawn ground, scatter, slabs, landmarks and colliders --------------------------------

func _load_ground() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH)) as Dictionary
	var b: Dictionary = layout["bounds"] as Dictionary
	ground_step = float(layout["grid_step"])
	ground_min = Vector2(float(b["x_min"]), float(b["z_min"]))
	ground_n = Vector2i(roundi((float(b["x_max"]) - ground_min.x) / ground_step) + 1, roundi((float(b["z_max"]) - ground_min.y) / ground_step) + 1)
	ground_h.resize(ground_n.x * ground_n.y)
	ground_h.fill(NAN)
	for n in basin.get_node("Terrain").get_children():
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or not String(mi.name).begins_with("Chunk"):
			continue
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var w: Vector3 = mi.global_transform * v
			var gi: int = roundi((w.x - ground_min.x) / ground_step)
			var gj: int = roundi((w.z - ground_min.y) / ground_step)
			ground_h[gj * ground_n.x + gi] = w.y


# The chunk meshes split each square on the diagonal from (i + 1, j) to (i, j + 1). NAN off the grid.
func _ground(x: float, z: float) -> float:
	var fx: float = (x - ground_min.x) / ground_step
	var fz: float = (z - ground_min.y) / ground_step
	if fx < 0.0 or fz < 0.0 or fx >= ground_n.x - 1 or fz >= ground_n.y - 1:
		return NAN
	var i: int = int(fx)
	var j: int = int(fz)
	var tx: float = fx - i
	var tz: float = fz - j
	var h00: float = ground_h[j * ground_n.x + i]
	var h10: float = ground_h[j * ground_n.x + i + 1]
	var h01: float = ground_h[(j + 1) * ground_n.x + i]
	var h11: float = ground_h[(j + 1) * ground_n.x + i + 1]
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


# Every build cell round the pond is drawn flat at the height the sim stands machines at, at its
# centre and corners, so the bowl never dips under a machine beside the water.
func _check_floor_by_pond() -> void:
	var before: int = failures
	var sim: Sim = root.get_node(^"Game").get(&"sim") as Sim
	var tested: int = 0
	var worst: float = 0.0
	for z in range(floori(POND_CENTRE.y - POND_RADIUS) - 4, ceili(POND_CENTRE.y + POND_RADIUS) + 4):
		for x in range(floori(POND_CENTRE.x - POND_RADIUS) - 4, ceili(POND_CENTRE.x + POND_RADIUS) + 4):
			var cell := Vector2i(x, z)
			if sim.world.area_at(cell) != &"build":
				continue
			tested += 1
			var want: float = sim.height_at(cell)
			for p in [Vector2(x + 0.5, z + 0.5), Vector2(x, z), Vector2(x + 1, z), Vector2(x, z + 1), Vector2(x + 1, z + 1)]:
				var pv: Vector2 = p as Vector2
				var err: float = absf(_ground(pv.x, pv.y) - want)
				worst = maxf(worst, err)
				if err > FLAT_TOLERANCE:
					_fail("build cell %s by the pond drawn %.3f m off its sim height at %s" % [cell, err, pv])
					break
	_summary("floor by the pond", before, "%d build cells, worst %.4f m off the sim height" % [tested, worst])


# Each dry ice slab, buried skirt included, stays inside the cells its no-build disc holds.
func _check_slabs() -> void:
	var before: int = failures
	var sim: Sim = root.get_node(^"Game").get(&"sim") as Sim
	var reach: float = 0.0
	for n in basin.get_node("DryIcePatches").get_children():
		var patch: Node3D = n as Node3D
		var slab: MeshInstance3D = patch.get_node("Slab") as MeshInstance3D
		var verts: PackedVector3Array = slab.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var c: Vector3 = patch.global_position
		var rim: Array[Vector3] = []
		for v in verts:
			var w: Vector3 = slab.global_transform * v
			reach = maxf(reach, Vector2(w.x - c.x, w.z - c.z).length())
			rim.append(w)
		rim.sort_custom(func(p: Vector3, q: Vector3) -> bool: return atan2(p.z - c.z, p.x - c.x) < atan2(q.z - c.z, q.x - c.x))
		var bad: int = 0
		for k in range(rim.size()):
			var a: Vector3 = rim[k]
			var b: Vector3 = rim[(k + 1) % rim.size()]
			for s in range(9):
				var p: Vector3 = a.lerp(b, s / 8.0)
				var cell := Vector2i(floori(p.x), floori(p.z))
				if sim.world.area_at(cell) == &"build":
					bad += 1
					if bad <= 2:
						_fail("%s slab reaches build cell %s at (%.2f, %.2f)" % [patch.name, cell, p.x, p.z])
	_summary("dry ice slabs", before, "each inside its no-build cells; furthest reach %.2f m" % reach)


# The lowest ring of every landmark is under the ground all round, so no base hangs over a slope.
func _check_landmark_bases() -> void:
	var before: int = failures
	var worst: float = -INF
	for n in basin.get_node("Landmarks").get_children():
		var mesh_node: MeshInstance3D = n.get_node_or_null("Mesh") as MeshInstance3D
		if mesh_node == null:
			continue
		var faces: PackedVector3Array = mesh_node.mesh.get_faces()
		var lo: float = INF
		for v in faces:
			lo = minf(lo, (mesh_node.global_transform * v).y)
		var gap: float = -INF
		for v in faces:
			var w: Vector3 = mesh_node.global_transform * v
			if w.y > lo + 0.6:
				continue
			var g: float = _ground(w.x, w.z)
			if not is_nan(g):
				gap = maxf(gap, w.y - g)
		worst = maxf(worst, gap)
		if gap > 0.0:
			_fail("landmark %s: its base stands %.2f m above the ground" % [n.name, gap])
	_summary("landmark bases", before, "every lowest ring under the ground; nearest to the surface %.2f m under" % -worst)


static func _corners_of(mesh: Mesh) -> PackedVector3Array:
	var seen: Dictionary = {}
	var out := PackedVector3Array()
	for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		var key: Vector3i = Vector3i((v * 10000.0).round())
		if not seen.has(key):
			seen[key] = true
			out.append(v)
	return out


# No scatter stone lies wholly under the drawn ground or floats over it, no rock or boulder's
# footprint overlaps another's, and no stone is buried past MAX_BURIED (a pebble past
# PEBBLE_MAX_BURIED) of its height, measured as the audit does: the ground under the middle of its
# corners against its lowest and highest corner. Bug caught: stones built so deep they show
# nothing and still cost draw time.
func _check_scatter_ground() -> void:
	var before: int = failures
	var under: int = 0
	var floating: int = 0
	var float_worst: float = 0.0
	var stones: int = 0
	var feet: Dictionary = {}
	var overlaps: int = 0
	var deep: int = 0
	var share_worst: Dictionary = {}
	var kinds: Dictionary = {}
	var pebble_feet: Array = []
	for n in basin.get_node("Scatter").get_children():
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi == null:
			continue
		var mm: MultiMesh = mmi.multimesh
		var corners: PackedVector3Array = _corners_of(mm.mesh)
		var buf: PackedFloat32Array = mm.buffer
		var kind: String = String(mmi.name).get_slice("_", 0)
		var spaced: bool = kind != "pebble"
		var cap: float = PEBBLE_MAX_BURIED if kind == "pebble" else MAX_BURIED
		for i in range(mm.instance_count):
			var xf: Transform3D = mmi.global_transform * _slot_xf(buf, i * _stride(mm))
			if absf(xf.basis.determinant()) < 1e-9:
				continue
			stones += 1
			kinds[kind] = int(kinds.get(kind, 0)) + 1
			var low: float = INF
			var top: float = -INF
			var sum := Vector2.ZERO
			var seen: Array[Vector2] = []
			var lo_y: float = INF
			var hi_y: float = -INF
			var mid := Vector3.ZERO
			for v in corners:
				var w: Vector3 = xf * v
				lo_y = minf(lo_y, w.y)
				hi_y = maxf(hi_y, w.y)
				mid += w
				var g: float = _ground(w.x, w.z)
				if is_nan(g):
					continue
				low = minf(low, w.y - g)
				top = maxf(top, w.y - g)
				if w.y > g:
					sum += Vector2(w.x, w.z)
					seen.append(Vector2(w.x, w.z))
			if is_inf(top):
				continue
			mid /= float(corners.size())
			var share: float = (_ground(mid.x, mid.z) - lo_y) / maxf(hi_y - lo_y, 0.0001)
			share_worst[kind] = maxf(float(share_worst.get(kind, -INF)), share)
			if share > cap + 0.001:
				deep += 1
				if deep <= 3:
					_fail("%s #%d is %.0f%% under the ground, over %.0f%%" % [mmi.name, i, share * 100.0, cap * 100.0])
			if top <= 0.0:
				under += 1
				if under <= 3:
					_fail("%s #%d lies wholly under the ground" % [mmi.name, i])
				continue
			if low > FLOAT_TOL:
				floating += 1
				float_worst = maxf(float_worst, low)
				if floating <= 3:
					_fail("%s #%d floats %.3f m over the ground" % [mmi.name, i, low])
			var c: Vector2 = sum / float(seen.size())
			var reach: float = 0.0
			for p in seen:
				reach = maxf(reach, p.distance_to(c))
			if not spaced:
				pebble_feet.append(["%s #%d" % [mmi.name, i], Vector3(c.x, c.y, reach)])
				continue
			var key := Vector2i(floori(c.x / 8.0), floori(c.y / 8.0))
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					for o_v in feet.get(key + Vector2i(dx, dz), []) as Array:
						var o: Vector3 = o_v as Vector3
						if Vector2(o.x, o.y).distance_to(c) < o.z + reach - 0.01:
							overlaps += 1
							if overlaps <= 3:
								_fail("%s #%d overlaps another stone at (%.1f, %.1f)" % [mmi.name, i, c.x, c.y])
			var list: Array = feet.get(key, [])
			list.append(Vector3(c.x, c.y, reach))
			feet[key] = list
	# A pebble that shows must not pass through a rock or boulder.
	for pf_v in pebble_feet:
		var pf: Array = pf_v as Array
		var f: Vector3 = pf[1] as Vector3
		var key := Vector2i(floori(f.x / 8.0), floori(f.y / 8.0))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for o_v in feet.get(key + Vector2i(dx, dz), []) as Array:
					var o: Vector3 = o_v as Vector3
					if Vector2(o.x, o.y).distance_to(Vector2(f.x, f.y)) < o.z + f.z - 0.01:
						overlaps += 1
						if overlaps <= 3:
							_fail("%s overlaps a rock or boulder at (%.1f, %.1f)" % [String(pf[0]), f.x, f.y])
	if under > 3 or floating > 3 or overlaps > 3 or deep > 3:
		_fail("in all %d under, %d floating (worst %.3f m), %d overlapping, %d buried too deep" % [under, floating, float_worst, overlaps, deep])
	var shares: Array[String] = []
	for k in ["boulder", "rock", "pebble"]:
		shares.append("%s %d, worst %.0f%% buried" % [k, int(kinds.get(k, 0)), float(share_worst.get(k, 0.0)) * 100.0])
	_summary("scatter on the ground", before, "%d stones (%s): %d wholly under, %d floating, %d footprints overlapping" % [stones, ", ".join(shares), under, floating, overlaps])


# The key of the dressing piece or landmark a collider hit belongs to.
func _key_of_hit(hit: Dictionary) -> String:
	var body: CollisionObject3D = hit["collider"] as CollisionObject3D
	if body == null:
		return ""
	if body.get_parent() != null and body.get_parent().name == "Landmarks":
		return "lm:%d" % body.get_instance_id()
	var owner_id: int = body.shape_find_owner(int(hit["shape"]))
	var cs: Node = body.shape_owner_get_owner(owner_id) as Node
	if cs == null or String(cs.name).get_slice_count("__") != 3:
		return ""
	var mmi: Node = body.get_parent().get_node_or_null(NodePath(String(cs.name).get_slice("__", 0)))
	if mmi == null:
		return ""
	return "%d:%s" % [mmi.get_instance_id(), String(cs.name).get_slice("__", 1)]


# Every scatter stone, crystal and host rock taller than SOLID_ABOVE and every landmark has a
# collider that follows its mesh: rays from eight sides at
# knee and chest height (24 sides at three heights for landmarks) meet the collider within
# COLLIDER_TOL of where they meet the mesh. The meshes become trimesh bodies on LAYER_CHECK.
func _check_solids() -> void:
	var before: int = failures
	var holder := Node3D.new()
	basin.add_child(holder)
	var pieces: Array = []
	var groups: Array = []
	for n in basin.get_node("Scatter").get_children():
		if n is MultiMeshInstance3D and not String(n.name).begins_with("pebble"):
			groups.append([n, SOLID_ABOVE])
	for dep in basin.get_node("Deposits").get_children():
		for part in ["Crystals", "Rocks"]:
			var mmi_d: Node = dep.get_node_or_null(part)
			if mmi_d != null:
				groups.append([mmi_d, SOLID_ABOVE])
	for g_v in groups:
		var mmi: MultiMeshInstance3D = (g_v as Array)[0] as MultiMeshInstance3D
		var tall: float = float((g_v as Array)[1])
		var mm: MultiMesh = mmi.multimesh
		var tris: PackedVector3Array = _tris(mm.mesh)
		var corners: PackedVector3Array = _corners_of(mm.mesh)
		var buf: PackedFloat32Array = mm.buffer
		for i in range(mm.instance_count):
			var xf: Transform3D = mmi.global_transform * _slot_xf(buf, i * _stride(mm))
			if absf(xf.basis.determinant()) < 1e-9:
				continue
			var top: float = -INF
			var sum := Vector2.ZERO
			var seen: Array[Vector2] = []
			for v in corners:
				var w: Vector3 = xf * v
				var g: float = _ground(w.x, w.z)
				if is_nan(g):
					continue
				top = maxf(top, w.y - g)
				if w.y > g:
					sum += Vector2(w.x, w.z)
					seen.append(Vector2(w.x, w.z))
			if top <= tall or seen.is_empty():
				continue
			var c: Vector2 = sum / float(seen.size())
			var rad: float = 0.0
			for p in seen:
				rad = maxf(rad, p.distance_to(c))
			var faces := PackedVector3Array()
			for t in tris:
				faces.append(xf * t)
			var key: String = "%d:%d" % [mmi.get_instance_id(), i]
			_trimesh_body(holder, faces, key)
			var heights: Array[float] = []
			for hy in [0.4, 1.0]:
				if float(hy) < top - 0.1:
					heights.append(float(hy))
			pieces.append(["%s #%d" % [basin.get_path_to(mmi), i], key, Vector3(c.x, _ground(c.x, c.y), c.y), rad, heights, 8])
	for n in basin.get_node("Landmarks").get_children():
		var body: StaticBody3D = n as StaticBody3D
		var mesh_node: MeshInstance3D = body.get_node_or_null("Mesh") as MeshInstance3D
		if mesh_node == null:
			continue
		var faces := PackedVector3Array()
		for v in mesh_node.mesh.get_faces():
			faces.append(mesh_node.global_transform * v)
		var key: String = "lm:%d" % body.get_instance_id()
		_trimesh_body(holder, faces, key)
		var box: AABB = mesh_node.global_transform * mesh_node.mesh.get_aabb()
		for cs_n in body.get_children():
			if cs_n is CollisionShape3D:
				var at: Vector3 = (cs_n as CollisionShape3D).global_position
				var lm_heights: Array[float] = [0.5, 1.0, 1.6]
				pieces.append(["Landmarks/%s" % body.name, key, Vector3(at.x, _ground(at.x, at.z), at.z), maxf(box.size.x, box.size.z), lm_heights, 24])
	await physics_frame
	await physics_frame
	var mesh_q := PhysicsRayQueryParameters3D.new()
	mesh_q.collision_mask = LAYER_CHECK
	var col_q := PhysicsRayQueryParameters3D.new()
	col_q.collision_mask = LAYER_TERRAIN
	col_q.exclude = [terrain_rid]
	var bad: Dictionary = {}
	var clip_worst: float = 0.0
	var air_worst: float = 0.0
	var rays: int = 0
	for p_v in pieces:
		var piece: Array = p_v as Array
		var label: String = String(piece[0])
		var key: String = String(piece[1])
		var base: Vector3 = piece[2] as Vector3
		var reach: float = float(piece[3]) + 3.0
		var sides: int = int(piece[5])
		var clip: float = 0.0
		var air: float = 0.0
		for hy in piece[4] as Array[float]:
			for k in range(sides):
				var dir := Vector3(cos(TAU * k / sides), 0.0, sin(TAU * k / sides))
				var from: Vector3 = Vector3(base.x, base.y + hy, base.z) + dir * reach
				mesh_q.from = from
				mesh_q.to = from - dir * reach * 2.0
				col_q.from = mesh_q.from
				col_q.to = mesh_q.to
				var hm: Dictionary = space.intersect_ray(mesh_q)
				if hm.is_empty() or (hm["collider"] as Node).get_meta(&"key", "") != key:
					continue
				# On a slope the ray can run under the ground and meet a buried face no one can touch.
				var at_mesh: Vector3 = hm["position"] as Vector3
				if at_mesh.y < _ground(at_mesh.x, at_mesh.z):
					continue
				rays += 1
				var d_mesh: float = from.distance_to(hm["position"] as Vector3)
				var hc: Dictionary = space.intersect_ray(col_q)
				if hc.is_empty():
					clip = maxf(clip, reach - d_mesh)
					continue
				var d_col: float = from.distance_to(hc["position"] as Vector3)
				if _key_of_hit(hc) != key:
					if d_col > d_mesh + COLLIDER_TOL:
						# Something further than this piece's face: nothing stops the player at it.
						clip = maxf(clip, d_col - d_mesh)
					continue
				clip = maxf(clip, d_col - d_mesh)
				air = maxf(air, d_mesh - d_col)
		clip_worst = maxf(clip_worst, clip)
		air_worst = maxf(air_worst, air)
		if clip > COLLIDER_TOL or air > COLLIDER_TOL:
			var kind: String = label.get_slice(" ", 0).get_slice("/", 0)
			bad[kind] = int(bad.get(kind, 0)) + 1
			if int(bad[kind]) <= 3:
				_fail("%s: collider %.2f m inside the mesh, %.2f m past it" % [label, clip, air])
	holder.queue_free()
	_summary("colliders", before, "%d pieces, %d rays; deepest a collider sits inside its mesh %.3f m, furthest past it %.3f m; failing by group %s" % [pieces.size(), rays, clip_worst, air_worst, bad])


func _trimesh_body(holder: Node3D, faces: PackedVector3Array, key: String) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_CHECK
	body.collision_mask = 0
	body.set_meta(&"key", key)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	holder.add_child(body)


# A player's capsule fits all the way round every deposit just outside its edge, past the solid
# crystals and host rocks, as the audit walks it.
func _check_walkways() -> void:
	var before: int = failures
	var capsule := CapsuleShape3D.new()
	capsule.radius = PLAYER_RADIUS
	capsule.height = CAPSULE_HEIGHT
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = LAYER_TERRAIN
	var tested: int = 0
	for d_v in DEPOSITS:
		var d: Array = d_v as Array
		var c: Vector3 = d[1] as Vector3
		var size: Vector2 = d[2] as Vector2
		var r := Rect2(c.x - size.x * 0.5, c.z - size.y * 0.5, size.x, size.y).grow(WALKWAY_OUT)
		var per: float = 2.0 * (r.size.x + r.size.y)
		for k in range(64):
			var t: float = per * k / 64.0
			var p: Vector2
			if t < r.size.x:
				p = r.position + Vector2(t, 0.0)
			elif t < r.size.x + r.size.y:
				p = Vector2(r.end.x, r.position.y + t - r.size.x)
			elif t < 2.0 * r.size.x + r.size.y:
				p = Vector2(r.end.x - (t - r.size.x - r.size.y), r.end.y)
			else:
				p = Vector2(r.position.x, r.end.y - (t - 2.0 * r.size.x - r.size.y))
			tested += 1
			q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, _ground(p.x, p.y) + CAPSULE_HEIGHT * 0.5 + 0.03, p.y))
			var hits: Array[Dictionary] = space.intersect_shape(q, 2)
			if not hits.is_empty():
				_fail("%s: a player's capsule meets %s at (%.1f, %.1f), %.1f m outside the edge" % [d[0], (hits[0]["collider"] as Node).name, p.x, p.y, WALKWAY_OUT])
	_summary("walkways", before, "%d capsule spots round the deposits clear" % tested)
