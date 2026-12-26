extends "edges.gd"
## The ward's last set: dirt on the paving and the walls, junk piles, awnings and a ladder. It leaves the rest of the kit as it is.
##   python draw_dirt.py, then Godot --headless --path <project> -s <this file>
## The flat pieces lie a few millimetres over the paving. Each kind has its own height and its own turn in the drawing order, so where they overlap the upper one always wins.
const GAP := 0.007
const TRACK := 0.015
const GRIME := 0.018
const PUDDLE := 0.021

var mine := {}
var paint: SurfaceTool
var painted := 0
## Kind of dirt: its material. "solid" has holes, the others let the ground show through.
var skins := {}
var skin := "solid"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	regions = JSON.parse_string(FileAccess.get_file_as_string(here + "regions.json"))
	mine = JSON.parse_string(FileAccess.get_file_as_string(here + "regions_dirt.json"))
	regions.merge(mine)
	lit = ResourceLoader.load(out + "street.tres")
	shining = ResourceLoader.load(out + "street_glow.tres")
	ResourceSaver.save(ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(here + "atlas_dirt.png"))), out + "atlas_dirt.res", ResourceSaver.FLAG_COMPRESS)
	for kind in ["solid", "gap", "track", "grime", "puddle", "soot"]:
		var m: StandardMaterial3D = lit.duplicate()
		m.albedo_texture = ResourceLoader.load(out + "atlas_dirt.res")
		m.resource_name = "dirt_" + kind
		if kind != "solid":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.render_priority = ["gap", "track", "grime", "puddle", "soot"].find(kind) - 5
		# From behind, when its wall is cut away, soot must not hang in the air.
		if kind == "soot": m.cull_mode = BaseMaterial3D.CULL_BACK
		ResourceSaver.save(m, out + "dirt_%s.tres" % kind)
		skins[kind] = ResourceLoader.load(out + "dirt_%s.tres" % kind)
	flat("grime_edge", "grime", GRIME, "grime", Vector2(0, 0.5))
	flat("grime_edge_corner", "grime_in", GRIME, "grime", Vector2(0.5, 0.5))
	flat("grime_edge_corner_out", "grime_out", GRIME, "grime", Vector2(0.5, 0.5))
	for k in "abc": flat("puddle_" + k, "puddle_" + k, PUDDLE, "puddle")
	flat("mud_track", "track", TRACK, "track")
	for k in "ab": flat("paving_gap_" + k, "gap_" + k, GAP, "gap")
	skin = "soot"
	save("soot_streak_a", soot_streak.bind("soot_a"))
	save("soot_streak_b", soot_streak.bind("soot_b"))
	skin = "solid"
	save("junk_pile_a", junk_pile_a)
	save("junk_pile_b", junk_pile_b)
	save("awning_a", awning_a)
	save("awning_b", awning_b)
	save("ladder", ladder)
	quit()


func poly(p: Array, n: Vector3, region: String, uv: Array, shines := false) -> void:
	if not mine.has(region):
		super(p, n, region, uv, shines)
		return
	var held := st
	st = paint
	super(p, n, region, uv, false)
	st = held
	painted += 1


func save(name: String, build: Callable) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	paint = SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	tris = 0
	painted = 0
	xf = Transform3D.IDENTITY
	rnd.seed = hash(name)
	build.call()
	var mesh := ArrayMesh.new()
	for q in [[st, lit], [paint, skins[skin]]]:
		if q[0] == paint and painted == 0: continue
		q[0].index()
		var before := mesh.get_surface_count()
		q[0].commit(mesh)
		if mesh.get_surface_count() > before: mesh.surface_set_material(before, q[1])
	finish(mesh)
	mesh.resource_name = name
	ResourceSaver.save(mesh, out + name + ".res", ResourceSaver.FLAG_COMPRESS)
	if OS.get_cmdline_user_args().has("bundle"):
		for i in mesh.get_surface_count():
			var loose: StandardMaterial3D = mesh.surface_get_material(i).duplicate()
			loose.albedo_texture = null
			mesh.surface_set_material(i, loose)
		ResourceSaver.save(mesh, "res://out/bundle/" + name + ".res")
	var box := mesh.get_aabb()
	print("%-22s %4d tris  %.2f x %.2f x %.2f  from %.3f %.3f %.3f" % [name, tris, box.size.x, box.size.y, box.size.z, box.position.x, box.position.y, box.position.z])


## A picture that lies on the ground. shift moves its middle, in shares of its size.
func flat(name: String, region: String, y: float, kind: String, shift := Vector2.ZERO) -> void:
	skin = kind
	var s := Vector2(mine[region][2], mine[region][3]) / PPM
	var o := s * (shift - Vector2(0.5, 0.5))
	save(name, picture.bind(Vector3(o.x, y, o.y), Vector3(s.x, 0, 0), Vector3(0, 0, s.y), region))


## Hangs from the origin, the foot of the vent or chimney.
func soot_streak(region: String) -> void:
	var s := Vector2(mine[region][2], mine[region][3]) / PPM
	picture(Vector3(-s.x / 2, 0, 0.015), Vector3(s.x, 0, 0), Vector3(0, -s.y, 0), region)


## A flat ring of the wheel's rim, from spoke `from` on, with a stretch missing.
func broken_wheel(r: float, parts: int, whole: int) -> void:
	for k in whole:
		var a := spoke(k, whole + parts)
		var b := spoke(k + 1, whole + parts)
		var t := 0.045
		var i := r - 0.1
		for side in [-1, 1]: lay([a * r + Vector3(0, side * t, 0), b * r + Vector3(0, side * t, 0), b * i + Vector3(0, side * t, 0), a * i + Vector3(0, side * t, 0)], Vector3(0, side, 0), "timber_edge" if side > 0 else "timber_b", (b - a).normalized())
		lay([a * r + Vector3(0, -t, 0), b * r + Vector3(0, -t, 0), b * r + Vector3(0, t, 0), a * r + Vector3(0, t, 0)], a + b, "iron_edge", (b - a).normalized())
		lay([a * i + Vector3(0, -t, 0), b * i + Vector3(0, -t, 0), b * i + Vector3(0, t, 0), a * i + Vector3(0, t, 0)], -a - b, "timber_b", (b - a).normalized())
	turned([[-0.1, 0.08], [0.1, 0.09]], "timber_b", "iron", 6, true)
	for k in 5:
		var d := spoke(k * 2, whole + parts)
		plank(d * 0.07, d * (r - 0.08 if k * 2 <= whole else r * 0.5), 0.055, 0.05, "timber_a", Vector3.UP)


## A cartwheel with a piece out of its rim leans on a smashed crate, with boards and a rag.
func junk_pile_a() -> void:
	lump([[0.0, 0.7, 0.34], [0.1, 0.52, 0.24], [0.17, 0.2, 0.1]], "refuse", 8, 0.03)
	at(Vector3(-0.3, 0.47, -0.17), broken_wheel.bind(0.47, 2, 8), Vector3(PI / 2 - 0.35, 0, 0.1))
	at(Vector3(0.36, 0.23, -0.08), func() -> void:
		block(Vector3(-0.27, -0.2, -0.23), Vector3(0.27, 0.12, 0.2), "timber_b", 0.0, 0.012)
		for y in [-0.12, 0.09]: plank(Vector3(-0.31, y, 0.215), Vector3(0.31, y + 0.01, 0.215), 0.035, 0.12, "timber_a")
		plank(Vector3(-0.24, 0.13, -0.2), Vector3(-0.18, 0.4, -0.22), 0.06, 0.09, "timber_a", Vector3.BACK), Vector3(-0.1, -0.3, 0.12))
	plank(Vector3(0.72, 0.03, 0.32), Vector3(0.18, 0.72, -0.3), 0.15, 0.04, "timber_a")
	plank(Vector3(-0.7, 0.04, 0.34), Vector3(0.24, 0.1, 0.36), 0.14, 0.04, "timber_b")
	cloth([[Vector3(0.12, 0.38, -0.05), Vector3(0.44, 0.42, -0.02)], [Vector3(0.1, 0.33, 0.2), Vector3(0.42, 0.33, 0.2)], [Vector3(0.0, 0.06, 0.36), Vector3(0.36, 0.05, 0.39)]], "wash_rag", Vector3(0, 1, 1))


## Half a table on its edge, a chair on its back, a stove-in bucket and a heap of rags.
func junk_pile_b() -> void:
	lump([[0.0, 0.68, 0.33], [0.12, 0.5, 0.22], [0.2, 0.18, 0.08]], "refuse", 8, 0.03)
	# The table top leans on the wall behind, with one leg left.
	for k in 3: plank(Vector3(-0.68 + k * 0.03, 0.12 + k * 0.23, -0.12 - k * 0.075), Vector3(0.3 - (k % 2) * 0.14, 0.15 + k * 0.23, -0.12 - k * 0.075), 0.045, 0.22, "timber_a" if k != 1 else "timber_b", Vector3(0, 0.95, -0.31))
	plank(Vector3(-0.5, 0.06, -0.06), Vector3(-0.5, 0.76, -0.27), 0.09, 0.05, "timber_b", Vector3.BACK)
	plank(Vector3(-0.5, 0.6, -0.2), Vector3(-0.47, 0.68, 0.34), 0.07, 0.07, "timber_edge")
	# The chair.
	at(Vector3(0.36, 0.3, 0.02), func() -> void:
		plank(Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), 0.4, 0.05, "timber_b")
		for q in [Vector3(-0.17, 0, 0.17), Vector3(0.17, 0, 0.17), Vector3(0.17, 0, -0.17)]: plank(q, q + Vector3(0, -0.4 if q.x > 0 else -0.22, 0.0), 0.05, 0.05, "timber_a", Vector3.BACK)
		for x in [-0.17, 0.17]: plank(Vector3(x, 0, -0.18), Vector3(x, 0.5, -0.24), 0.05, 0.05, "timber_a", Vector3.BACK)
		for y in [0.24, 0.42]: plank(Vector3(-0.2, y, -0.22), Vector3(0.2, y, -0.22), 0.03, 0.09, "timber_edge"), Vector3(-1.95, 0.5, 0.1))
	at(Vector3(0.02, 0.13, 0.12), turned.bind([[-0.02, 0.14], [0.24, 0.1]], "staves", "lid", 8), Vector3(1.4, 0.5, 0))
	cloth([[Vector3(-0.66, 0.5, -0.17), Vector3(-0.46, 0.53, -0.12), Vector3(-0.2, 0.47, -0.16)], [Vector3(-0.72, 0.3, 0.02), Vector3(-0.44, 0.22, 0.17), Vector3(-0.14, 0.27, 0.05)], [Vector3(-0.78, 0.03, 0.2), Vector3(-0.5, 0.04, 0.42), Vector3(-0.2, 0.05, 0.3)]], "tarp", Vector3(0, 1, 1))


## A tarpaulin over a door: a rail on the wall, two arms and a pole. Its lowest edge is 2.2 m over the street.
func awning_a() -> void:
	beam(Vector3(-0.8, 2.84, 0.05), Vector3(0.8, 2.86, 0.05), 0.1, 0.12, "timber_b")
	beam(Vector3(-0.86, 2.4, 0.92), Vector3(0.84, 2.34, 0.95), 0.085, 0.085, "timber_a")
	for x in [-0.7, 0.7]:
		beam(Vector3(x, 2.3, 0.0), Vector3(x, 2.35 - x * 0.03, 1.02), 0.09, 0.09, "timber_b")
		block(Vector3(x - 0.09, 2.2, 0.0), Vector3(x + 0.09, 2.44, 0.05), "timber_a", 0.0, 0.006)
	var rows := []
	for i in 4:
		var t := i / 3.0
		var row := []
		for k in 5:
			var u := k / 4.0
			var sag := 0.13 * sin(t * PI) * (0.35 + sin(u * PI)) + 0.02 * sin(k * 2.1 + i)
			row.append(Vector3(lerpf(-0.78, 0.8, u), lerpf(2.92, 2.46 - u * 0.06, t) - sag, lerpf(0.02, 0.98, t)))
		rows.append(row)
	# The hem hangs over the pole.
	rows.append(range(5).map(func(k: int) -> Vector3: return Vector3(-0.78 + k * 0.395, 2.21 + 0.02 * (k % 2), 1.0 + 0.03 * (k % 2))))
	cloth(rows, "tarp")
	for x in [-0.5, 0.42]: tube([Vector3(x, 2.45, 0.98), Vector3(x + 0.01, 2.33, 1.0), Vector3(x + 0.02, 2.3, 0.88)], 0.02, "rope", 4)


## Three bent sheets of tin on two brackets, held down with stones. The middle one has slipped.
func awning_b() -> void:
	for x in [-0.66, 0.66]:
		beam(Vector3(x, 2.62, 0.0), Vector3(x + 0.02, 2.32, 0.84), 0.1, 0.1, "timber_a")
		beam(Vector3(x, 2.24, 0.02), Vector3(x + 0.01, 2.42, 0.5), 0.085, 0.085, "timber_b")
		block(Vector3(x - 0.07, 2.2, 0.0), Vector3(x + 0.07, 2.74, 0.06), "timber_b", 0.0, 0.006)
	beam(Vector3(-0.78, 2.4, 0.78), Vector3(0.8, 2.38, 0.77), 0.08, 0.07, "timber_b")
	for k in 3:
		var x: float = [-0.82, 0.24, -0.29][k]
		var slip: float = [0.0, 0.02, 0.11][k]
		var lift: float = [0.0, 0.01, 0.028][k]
		var curl: float = [-0.05, 0.02, 0.07][k]
		var rows := []
		for q in [[0.03, 2.72], [0.5, 2.545], [0.95, 2.39]]:
			var row := []
			for s in 2: row.append(Vector3(x + s * 0.58, q[1] + lift - slip * 0.36 + (curl * (1 if s else -1) if q[0] > 0.9 else 0.0), q[0] + slip))
			rows.append(row)
		cloth(rows, "sheet_tin")
	for q in [[-0.5, 2.6, 0.4], [0.5, 2.62, 0.38], [0.02, 2.55, 0.62]]: at(Vector3(q[0], q[1], q[2]), block.bind(Vector3(-0.1, -0.04, -0.07), Vector3(0.09, 0.06, 0.07), "stone_b", 0.0, 0.018), Vector3(0.36, q[0], 0))


## Leans on the wall behind it. One rung has gone, and another is lashed on askew.
func ladder() -> void:
	var foot := Vector3(0, 0, 0.82)
	var top := Vector3(0, 2.86, 0.07)
	var out_of := (top - foot).normalized().cross(Vector3.LEFT)
	for side in [-1, 1]: beam(foot + Vector3(side * 0.27, 0.02, 0), top + Vector3(side * 0.21, 0.04 * side, 0), 0.075, 0.09, "timber_a" if side > 0 else "timber_b", out_of, 0.012, 0.006)
	for k in 9:
		if k == 5: continue
		var t := (k + 0.8) / 9.4
		var c := foot.lerp(top, t)
		var w := lerpf(0.3, 0.24, t)
		plank(c + Vector3(-w, -0.05 if k == 3 else 0.0, 0), c + Vector3(w, 0.04 if k == 3 else 0.0, 0), 0.05, 0.05, "timber_edge" if k % 3 else "timber_b", out_of)
	for side in [-1, 1]:
		var c := foot.lerp(top, 3.8 / 9.4) + Vector3(side * 0.25, side * 0.04, 0)
		tube(arc(c, Vector3(0.066, 0, 0), Vector3(0, 0.02, 0.08), 0, TAU, 4), 0.034, "rope", 4, Vector3.UP, false)


## Room for what a later set adds to a model.
func finish(_mesh: ArrayMesh) -> void:
	pass
