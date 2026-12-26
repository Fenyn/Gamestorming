extends "res://tools/art/lower_ward/household/kit.gd"
## Builds the detail models of rooms S3 to S9 into assets/models/scenery/sewer/, with their atlas and two materials: deep.tres
## for solid things and film.tres for thin marks that let the stone show.
##   python tools/art/sewer_details/draw_deep_atlas.py
##   Godot --headless --path . -s tools/art/sewer_details/build_deep.gd
## Origin at the centre of the base and front to +Z. What belongs to a wall has its origin at the wall's foot.

const SEWER := "res://assets/models/scenery/sewer/"
const MINE := "res://tools/art/sewer_details/"
const SOLID := ["weed", "depth_post", "rail_stumps", "silt_heap", "silt_bar", "brick_fall", "shoring", "shovel", "punt", "scoops", "stop_boards", "old_barrow",
	"old_wall", "old_wall_b", "loose_bricks", "brick_stack", "lime_tub", "drag_shreds", "nest", "vault_roots", "root_strand", "pier_chunk", "drift_branch"]
const FILM := ["tally", "foam", "foam_line", "web_corner", "web_strand", "grease", "worn_path"]


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(MINE + "deep_regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(MINE + "deep_atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), SEWER + "deep_atlas.res", ResourceSaver.FLAG_COMPRESS)
	material("deep", "detail_prop")
	material("film", "detail_film")
	# Scum lies on the standing water, which draws at 2 (FieldSegment.Water.cs).
	material("film_afloat", "detail_film", SEWER + "deep_atlas.res", Color.WHITE, 0.0, 3)
	# The ward's herbs, dried brown.
	material("ward_dried", "detail_prop", "res://assets/models/scenery/ward/atlas_household.res", Color(0.95, 0.68, 0.45), 0.55)
	for name: String in SOLID: save_as(name, "deep")
	for name: String in FILM: save_as(name, "film")
	quit()


func material(name: String, shader: String, atlas := SEWER + "deep_atlas.res", tint_by := Color.WHITE, grey := 0.0, order := 0) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	m.set_shader_parameter("albedo_tex", ResourceLoader.load(atlas, "", ResourceLoader.CACHE_MODE_REPLACE))
	m.set_shader_parameter("tint", tint_by)
	m.set_shader_parameter("grey", grey)
	m.render_priority = order
	ResourceSaver.save(m, SEWER + name + ".tres")


func save_as(name: String, paint: String) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tris = 0
	xf = Transform3D.IDENTITY
	tint = 1.0
	rnd.seed = hash(name)
	Callable(self, name).call()
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, load(SEWER + paint + ".tres"))
	mesh.resource_name = name
	ResourceSaver.save(mesh, SEWER + name + ".res", ResourceSaver.FLAG_COMPRESS)
	var b := mesh.get_aabb()
	print("%-14s %4d tris  size %.2f x %.2f x %.2f" % [name, tris, b.size.x, b.size.y, b.size.z])


# Shared shapes

## A flat mark of the region's own size, its top left corner at at. On the wall it faces +Z, on the floor +Y with its top to -Z.
func mark(region: String, at: Vector3, floor_mark := false, size := 1.0) -> void:
	var r: Array = regions[region]
	var w: float = r[2] / PPM * size
	var d: Vector3 = (Vector3.BACK if floor_mark else Vector3.DOWN) * (r[3] / PPM * size)
	poly([at, at + Vector3.RIGHT * w, at + Vector3.RIGHT * w + d, at + d], Vector3.UP if floor_mark else Vector3.BACK, region, Vector2.ZERO,
		[Vector2(0, 0), Vector2(r[2], 0), Vector2(r[2], r[3]), Vector2(0, r[3])])


func brick(at: Vector3, turn: float, lean := 0.0, long := 0.21) -> void:
	put(at, turn, lean)
	tint = rnd.randf_range(0.75, 1.0)
	box(Vector3(-long / 2, 0, -0.05), Vector3(long / 2, 0.065, 0.05), "brick", "", 0.004)
	if rnd.randf() < 0.4: box(Vector3(-long / 2 + 0.02, 0.063, -0.04), Vector3(long / 2 - 0.05, 0.072, 0.035), "mortar", "", 0.008)
	tint = 1.0


## A round heap wide by deep, as high as top says at each place (u and v from -1 to 1). Its foot is at y.
## One that lies on a wall keeps its back edge straight.
func heap(wide: float, deep: float, region: String, top: Callable, y := 0.0, on_wall := false) -> void:
	put(Vector3.ZERO)
	var cols := 9
	var rows := 6
	var bumps := []
	for i in (cols + 1) * (rows + 1): bumps.append(rnd.randf_range(0.82, 1.15))
	cloth(cols, rows, wide, deep, region, func(u: float, v: float) -> Vector3:
		var bump: float = bumps[int(round(u * cols)) + int(round(v * rows)) * (cols + 1)]
		var a := u * 2 - 1
		var b := v * 2 - 1
		var x := a * sqrt(1 - (v * v * 0.75 if on_wall else b * b / 2))
		var z := b if on_wall else b * sqrt(1 - a * a / 2)
		return Vector3(x * wide / 2, y + maxf(0.0, top.call(x, z)) * bump, z * deep / 2), Vector3.UP)


func plank(from: Vector3, to: Vector3, wide: float, thick: float, region: String, face := Vector3.BACK) -> void:
	## A squared timber with its grain along it. face is the way its broad side looks.
	var way := (to - from).normalized()
	var side := way.cross(face).normalized() * wide / 2
	var out := side.cross(way).normalized() * thick / 2
	var a := [from + side + out, from - side + out, from - side - out, from + side - out]
	var r: Array = regions[region]
	var long := minf(from.distance_to(to) * PPM, r[2])
	var start: float = rnd.randf() * (r[2] - long)
	var row := 0.0
	for s in 4:
		var j := (s + 1) % 4
		var across: float = a[s].distance_to(a[j]) * PPM
		if row + across > r[3]: row = 0.0
		poly([a[s], a[j], a[j] + to - from, a[s] + to - from], (a[s] + a[j]) / 2 - from, region, Vector2.ZERO,
			[Vector2(start, row), Vector2(start, row + across), Vector2(start + long, row + across), Vector2(start + long, row)])
		row += across
	poly(a, -way, "sawn")
	poly(a.map(func(q: Vector3) -> Vector3: return q + to - from), way, "sawn")


func bent(line: Array, r0: float, r1: float, region: String) -> void:
	## A root or branch that thins from r0 to r1.
	var loops := []
	for i in line.size():
		var way: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := way.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var up := side.cross(way)
		var r := lerpf(r0, r1, float(i) / (line.size() - 1))
		loops.append(range(5).map(func(s: int) -> Vector3: return line[i] + (side * cos(TAU * s / 5) + up * sin(TAU * s / 5)) * r))
	loft(loops, region)


# S3, S4, S7

## A tuft that hangs 0.55 m from its root. Every ribbon bends a little its own way.
func weed() -> void:
	for i in 5:
		var a := (i - 2) * 0.5 + rnd.randf_range(-0.2, 0.2)
		var col := i % 4 * 8.0
		var long := rnd.randf_range(0.42, 0.55)
		var way := Vector3(sin(a), 0, cos(a) * 0.45)
		var side := Vector3(cos(a), 0, -sin(a)) * 0.055
		tint = rnd.randf_range(0.7, 1.0)
		var at := func(t: float) -> Vector3: return Vector3(sin(a) * 0.05, -t * long, 0.02) + way * (0.13 * sqrt(t))
		for s in 3:
			var t0 := s / 3.0
			var t1 := (s + 1) / 3.0
			poly([at.call(t0) - side, at.call(t0) + side, at.call(t1) + side, at.call(t1) - side], Vector3(0, 0.2, 1), "weed", Vector2.ZERO,
				[Vector2(col, t0 * 40), Vector2(col + 8, t0 * 40), Vector2(col + 8, t1 * 40), Vector2(col, t1 * 40)])


## A squared post with a cut for every hand of water. The water stands at zero in the higher pool, and the post reaches 1 m under it.
func depth_post() -> void:
	plank(Vector3(0, -1.0, 0), Vector3(0, -0.35, 0), 0.14, 0.14, "wet_wood")
	tint = 1.2
	plank(Vector3(0, -0.35, 0), Vector3(0, 0.82, 0), 0.14, 0.14, "old_wood")
	tint = 1.0
	for i in 8:
		var y := -0.8 + i * 0.2
		var wide := 0.071 if i % 2 == 0 else 0.03
		for face: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
			var side := face.cross(Vector3.UP)
			poly([face * 0.0715 + side * wide + Vector3.UP * (y + 0.014), face * 0.0715 - side * wide + Vector3.UP * (y + 0.014),
				face * 0.0715 - side * wide + Vector3.UP * (y - 0.014), face * 0.0715 + side * wide + Vector3.UP * (y - 0.014)], face, "void")
	box(Vector3(-0.078, 0.7, -0.078), Vector3(0.078, 0.74, 0.078), "rust")
	box(Vector3(-0.03, 0.7, -0.2), Vector3(0.03, 0.74, -0.07), "rust")


## Two spare boards for the sluice, bound with iron, leaning on a wall one over the other.
func stop_boards() -> void:
	for i in 2:
		xf = Transform3D(Basis(Vector3.BACK, [0.05, -0.07][i]) * Basis(Vector3.RIGHT, [-0.17, -0.24][i]), Vector3([-0.12, 0.34][i], 0.01, [0.24, 0.37][i]))
		var high: float = [1.2, 0.95][i]
		for p in 3:
			tint = rnd.randf_range(0.8, 1.05)
			plank(Vector3(-0.2 + p * 0.2, 0, 0), Vector3(-0.2 + p * 0.2, high - rnd.randf() * 0.04, 0), 0.19, 0.05, "wet_wood" if i else "old_wood")
		tint = 1.0
		for y: float in [0.18, high - 0.22]: box(Vector3(-0.305, y, -0.03), Vector3(0.3, y + 0.05, 0.034), "iron_worn")


## A muck barrow with a board gone and silt in its tray. The wheel is at +X.
func old_barrow() -> void:
	box(Vector3(-0.38, 0.27, -0.23), Vector3(0.36, 0.3, 0.23), "wet_wood")
	for s: int in [-1, 1]:
		plank(Vector3(-0.42, 0.37, s * 0.26), Vector3(0.38, 0.37, s * 0.25), 0.13, 0.03, "wet_wood")
		if s > 0: plank(Vector3(-0.46, 0.51, 0.29), Vector3(0.42, 0.51, 0.28), 0.12, 0.03, "old_wood")
		plank(Vector3(-1.0, 0.36, s * 0.25), Vector3(0.62, 0.21, s * 0.075), 0.06, 0.05, "old_wood", Vector3.UP)
		plank(Vector3(-0.3, 0.3, s * 0.22), Vector3(-0.36, 0.0, s * 0.25), 0.05, 0.05, "old_wood", Vector3.RIGHT)
	box(Vector3(-0.44, 0.3, -0.26), Vector3(-0.41, 0.5, 0.27), "old_wood")
	box(Vector3(0.36, 0.3, -0.25), Vector3(0.39, 0.55, 0.27), "old_wood")
	poly([Vector3(-0.41, 0.36, -0.25), Vector3(0.36, 0.41, -0.25), Vector3(0.36, 0.45, 0.25), Vector3(-0.41, 0.4, 0.25)], Vector3.UP, "silt")
	var hub := Vector3(0.62, 0.2, 0)
	tube(range(13).map(func(i: int) -> Vector3: return hub + Vector3(cos(TAU * i / 12), sin(TAU * i / 12), 0) * 0.19), 0.024, "rust", 4)
	for i in 3:
		var way := Vector3(cos(PI * i / 3), sin(PI * i / 3), 0) * 0.18
		plank(hub - way, hub + way, 0.035, 0.03, "old_wood")
	tube([hub + Vector3(0, 0, -0.1), hub + Vector3(0, 0, 0.1)], 0.02, "iron_worn", 5)


## What is left of a rail: three iron feet in the walkway's edge, 1 m apart, one bent over.
func rail_stumps() -> void:
	for i in 3:
		put(Vector3(i - 1.0, 0, 0))
		box(Vector3(-0.075, 0, -0.075), Vector3(0.075, 0.025, 0.075), "rust", "", 0.01)
		var tops: Array = [[Vector3(0, 0, 0), Vector3(0.0, 0.2, 0.0), Vector3(0.01, 0.23, 0)], [Vector3(0, 0, 0), Vector3(0.01, 0.1, 0.01), Vector3(0.09, 0.15, 0.03), Vector3(0.2, 0.14, 0.05)],
			[Vector3(0, 0, 0), Vector3(-0.01, 0.13, 0.0)]]
		tube(tops[i], 0.026, "rust", 6)


## Silt over what lies in it, for the drowned barrow.
func silt_heap() -> void:
	heap(1.5, 1.1, "silt", func(u: float, v: float) -> float: return 0.2 * (1 - u * u - v * v) + 0.05 * sin(u * 5) * (1 - v * v) * (1 - u * u))


## A spit of silt out of the inlet at the origin. It runs 2.3 m toward +Z and turns 3 m toward +X. The water stands at zero: only the crown breaks it, in
## a few places, and the sides run down until the green hides them.
func silt_bar() -> void:
	var cols := 18
	var rows := 12
	var at := func(u: float, v: float) -> Vector3:
		var line := func(k: float) -> Vector3: return Vector3(3.0 * pow(k, 1.6), 0, 2.3 * (1 - pow(1 - k, 2.2)) + 0.08 * sin(k * 9.0))
		var way: Vector3 = (line.call(minf(u + 0.02, 1.0)) - line.call(maxf(u - 0.02, 0.0))).normalized()
		var half := 0.9 - 0.2 * u + 0.16 * sin(u * 11.0 + (2.0 if v > 0 else 0.0)) + 0.1 * sin(u * 23.0 + v * 2)
		var crown := 0.045 + 0.05 * sin(u * 13.0 + 0.6) - 0.6 * pow(u, 3.5)
		return line.call(u) + Vector3(-way.z, 0, way.x) * v * half + Vector3.UP * (crown - 0.8 * pow(absf(v), 1.9) + 0.03 * sin(u * 31.0 + v * 9.0) * (1 - absf(v)))
	for c in cols:
		for r in rows:
			var q := []
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]: q.append(at.call(float(c + k.x) / cols, float(r + k.y) / rows * 2 - 1))
			var uv := Vector2(c * 7, r * 5)
			poly([q[0], q[1], q[2]], Vector3.UP, "mud", Vector2.ZERO, [uv, uv + Vector2(7, 0), uv + Vector2(7, 5)])
			poly([q[0], q[2], q[3]], Vector3.UP, "mud", Vector2.ZERO, [uv, uv + Vector2(7, 5), uv + Vector2(0, 5)])


## A flat boat for dredging, 1.8 m long. It has water in it. The bow is at +X.
func punt() -> void:
	var half := 0.36
	for s: int in [-1, 1]:
		for k in 2:
			var y0 := 0.02 + k * 0.13
			var y1 := y0 + 0.125
			var z := half + k * 0.03
			loft([[Vector3(-0.8 - k * 0.04, y0, s * z), Vector3(-0.8 - k * 0.04, y1, s * (z + 0.02)), Vector3(-0.8 - k * 0.04, y1, s * (z - 0.02)), Vector3(-0.8 - k * 0.04, y0, s * (z - 0.04))],
				[Vector3(0.8 + k * 0.05, y0 + 0.05, s * z * 0.86), Vector3(0.8 + k * 0.05, y1 + 0.05, s * (z + 0.02) * 0.86), Vector3(0.8 + k * 0.05, y1 + 0.05, s * (z - 0.02) * 0.86), Vector3(0.8 + k * 0.05, y0 + 0.05, s * (z - 0.04) * 0.86)]],
				"old_wood" if k == 1 else "wet_wood", [true, true], [0.85 + k * 0.15])
	for i in 4:
		var z := -0.27 + i * 0.18
		box(Vector3(-0.8, 0.0, z - 0.086), Vector3(0.8, 0.03, z + 0.086), "wet_wood")
	for x: float in [-0.83, 0.85]:
		var lift := 0.05 if x > 0 else 0.0
		box(Vector3(x - 0.025, 0.0 + lift, -0.36), Vector3(x + 0.025, 0.3 + lift, 0.36), "old_wood")
	for x: float in [-0.35, 0.3]: box(Vector3(x - 0.07, 0.2, -0.37), Vector3(x + 0.07, 0.235, 0.37), "old_wood")
	tint = 0.8
	poly([Vector3(-0.78, 0.06, -0.33), Vector3(0.1, 0.06, -0.33), Vector3(0.1, 0.06, 0.33), Vector3(-0.78, 0.06, 0.33)], Vector3.UP, "silt")
	tint = 1.0
	# The chain from its bow to a ring in the bank, 0.75 m off and 0.3 m up.
	for i in 12:
		var t := i / 11.0
		put(Vector3(0.88 + t * 0.62, 0.3 + t * 0.12 - sin(t * PI) * 0.16, 0), 0.0, 0.2)
		box(Vector3(-0.034, -0.012 if i % 2 else -0.022, -0.022 if i % 2 else -0.01), Vector3(0.034, 0.012 if i % 2 else 0.022, 0.022 if i % 2 else 0.01), "iron_worn")


## Two dredging scoops that lean on a wall, poles up, 1.9 m long. Each scoop is an iron basket with its mouth to the room.
func scoops() -> void:
	for i in 2:
		var x: float = [-0.2, 0.2][i]
		xf = Transform3D(Basis(Vector3.BACK, [0.03, -0.09][i]) * Basis(Vector3.RIGHT, -0.13), Vector3(x, 0.0, 0.34))
		tube([Vector3(0, 0.2, 0), Vector3(0.01, 1.0, 0.012), Vector3(0, [1.9, 1.7][i], 0)], 0.023, "old_wood", 6)
		tube([Vector3(0, 0.22, 0), Vector3(0, 0.42, 0.002)], 0.031, "iron_worn", 6)
		var rim := []
		var low := []
		for s in 13:
			var a := TAU * s / 12
			rim.append(Vector3(cos(a) * 0.16, 0.16 + sin(a) * 0.13, 0.1))
			low.append(Vector3(cos(a) * 0.1, 0.15 + sin(a) * 0.08, -0.05))
		for s in 12:
			tint = 0.7 + 0.3 * (s % 2)
			var out: Vector3 = rim[s] - Vector3(0, 0.16, 0.1)
			poly([rim[s], rim[s + 1], low[s + 1], low[s]], out, "iron")
			poly([rim[s], rim[s + 1], low[s + 1], low[s]], -out, "iron")
		tint = 0.6
		for s in range(1, 11): poly([low[0], low[s], low[s + 1]], Vector3.BACK, "iron")
		tint = 1.0
		tube(rim, 0.015, "rust", 4)
	xf = Transform3D.IDENTITY
	box(Vector3(-0.42, 1.42, 0.0), Vector3(0.42, 1.5, 0.05), "old_wood")


func drift_branch() -> void:
	bent([Vector3(-0.5, 0.03, 0.06), Vector3(-0.2, 0.05, -0.02), Vector3(0.12, 0.03, 0.02), Vector3(0.5, 0.05, -0.05)], 0.032, 0.016, "wet_wood")
	bent([Vector3(-0.15, 0.05, -0.02), Vector3(-0.05, 0.1, -0.16), Vector3(0.07, 0.09, -0.27)], 0.017, 0.007, "wet_wood")
	bent([Vector3(0.18, 0.03, 0.02), Vector3(0.3, 0.12, 0.08), Vector3(0.34, 0.2, 0.1)], 0.014, 0.006, "wet_wood")


# S5

## Brick and earth that came off the block behind it. Its origin is the middle of the heap, 0.7 m deep, high at the back.
func brick_fall() -> void:
	heap(1.0, 0.7, "earth", func(u: float, v: float) -> float: return 0.46 * (1 - (v + 1) * 0.5) * (1 - pow(absf(u * 0.95), 3.0)) * (1.0 + 0.15 * sin(u * 6)), 0.0, true)
	for i in 34:
		var u := rnd.randf_range(-0.92, 0.92)
		var v := rnd.randf_range(-0.9, 0.98)
		var h := 0.46 * (1 - (v + 1) * 0.5) * (1 - pow(absf(u * 0.95), 3.0))
		u *= sqrt(1 - (v + 1) * (v + 1) * 0.17)
		brick(Vector3(u * 0.5, maxf(0.0, h - 0.015), v * 0.35), rnd.randf() * TAU, rnd.randf_range(-0.6, 0.6) * clampf(h * 4, 0.05, 1), rnd.randf_range(0.1, 0.21))
	put(Vector3.ZERO)
	plank(Vector3(-0.42, 0.5, -0.24), Vector3(0.38, 0.06, 0.3), 0.1, 0.09, "old_wood")


## Raking shores against a wall: a plate on the brick, two struts to a sole on the floor, and wedges.
func shoring() -> void:
	for x: float in [-0.38, 0.38]:
		plank(Vector3(x, 0.02, 0.05), Vector3(x, 1.75, 0.05), 0.15, 0.07, "old_wood")
		plank(Vector3(x, 0.09, 0.6), Vector3(x, 1.35, 0.09), 0.1, 0.1, "old_wood", Vector3.RIGHT)
		plank(Vector3(x, 0.07, 0.42), Vector3(x, 0.72, 0.09), 0.08, 0.08, "old_wood", Vector3.RIGHT)
		box(Vector3(x - 0.08, 0.0, 0.08), Vector3(x + 0.08, 0.06, 0.68), "wet_wood")
		box(Vector3(x - 0.05, 0.06, 0.6), Vector3(x + 0.05, 0.13, 0.67), "sawn")
		box(Vector3(x - 0.05, 1.36, 0.085), Vector3(x + 0.05, 1.44, 0.13), "sawn")
	plank(Vector3(-0.49, 1.5, 0.11), Vector3(0.49, 1.52, 0.11), 0.15, 0.06, "old_wood")


## A square shovel. It stands on its blade and leans back on the wall.
func shovel() -> void:
	put(Vector3.ZERO)
	var lean := func(y: float, z: float) -> Vector3: return Vector3(0.05 * y, y, 0.3 - y * 0.24 + z)
	tube([lean.call(0.24, 0.0), lean.call(0.7, 0.012), lean.call(1.12, 0.0)], 0.02, "old_wood", 6)
	tube([lean.call(1.12, 0) + Vector3(-0.075, 0, 0), lean.call(1.12, 0) + Vector3(0.075, 0, 0)], 0.018, "old_wood", 5)
	poly([lean.call(0.3, 0.01) + Vector3(-0.11, 0, 0), lean.call(0.3, 0.01) + Vector3(0.11, 0, 0), lean.call(0.0, 0) + Vector3(0.1, 0, 0), lean.call(0.0, 0) + Vector3(-0.1, 0, 0)], Vector3.BACK, "iron_worn")
	for s: int in [-1, 1]:
		poly([lean.call(0.3, 0.01) + Vector3(0.11 * s, 0, 0), lean.call(0.3, 0.045) + Vector3(0.125 * s, 0, 0), lean.call(0.03, 0.03) + Vector3(0.11 * s, 0, 0), lean.call(0.0, 0) + Vector3(0.1 * s, 0, 0)], Vector3.BACK, "iron")
	tube([lean.call(0.2, 0.02), lean.call(0.42, 0.012)], 0.027, "iron", 6)


# S8

## The hall's cut blocks where the brick in front of them has gone.
func old_wall() -> void:
	mark("old_wall", Vector3(-31 / PPM, 1.5, 0.008))


## The same hole seen the other way round, for the far side of the stair door.
func old_wall_b() -> void:
	var r: Array = regions["old_wall"]
	var w: float = r[2] / PPM / 2
	poly([Vector3(-w, 1.5, 0.008), Vector3(w, 1.5, 0.008), Vector3(w, 0, 0.008), Vector3(-w, 0, 0.008)], Vector3.BACK, "old_wall", Vector2.ZERO,
		[Vector2(r[2], 0), Vector2(0, 0), Vector2(0, r[3]), Vector2(r[2], r[3])])


## Bricks from that hole at the wall's foot.
func loose_bricks() -> void:
	for i in 9: brick(Vector3(rnd.randf_range(-0.42, 0.42), 0.0, rnd.randf_range(0.08, 0.34)), rnd.randf() * TAU, rnd.randf_range(-0.12, 0.12), rnd.randf_range(0.08, 0.21))
	brick(Vector3(-0.2, 0.066, 0.13), 0.4, 0.1)


## New bricks in crossed courses, the top one unfinished.
func brick_stack() -> void:
	for c in 6:
		for i in (6 if c < 5 else 3):
			var a := (i % 3 - 1) * 0.112
			var b := (i / 3 - 0.5) * 0.225
			brick(Vector3(a, c * 0.068, b) if c % 2 else Vector3(b, c * 0.068, a), PI / 2 if c % 2 else 0.0)
	brick(Vector3(0.3, 0, 0.16), 0.5)


## A half barrel of lime that set hard, with the paddle still in it.
func lime_tub() -> void:
	turned([[0.0, 0.17], [0.13, 0.205], [0.25, 0.215], [0.25, 0.19], [0.17, 0.18]], "old_wood", 12)
	turned([[0.17, 0.185], [0.185, 0.1], [0.205, 0.0]], "lime_set", 12, 1.0, 0.08)
	for y: float in [0.05, 0.19]: turned([[y, 0.196 + y * 0.09], [y + 0.028, 0.2 + y * 0.09]], "rust", 12)
	for i in 6:
		var a := rnd.randf() * TAU
		tint = 0.9
		put(Vector3(cos(a) * 0.212, 0.25, sin(a) * 0.212), -a)
		box(Vector3(-0.006, -rnd.randf_range(0.05, 0.16), -0.02), Vector3(0.006, 0.004, 0.02), "lime_set")
	tint = 1.0
	put(Vector3(0.03, 0.17, -0.02), 0.5, 0.35)
	box(Vector3(-0.02, 0.0, -0.015), Vector3(0.02, 0.42, 0.015), "old_wood")


## Shreds pulled along the floor toward -Z.
func drag_shreds() -> void:
	for i in 17:
		var t := i / 16.0
		put(Vector3(sin(t * 5) * 0.13 + rnd.randf_range(-0.1, 0.1), 0.008, lerpf(1.15, -1.35, t)), rnd.randf_range(-0.5, 0.5))
		var w := rnd.randf_range(0.04, 0.1)
		var long := rnd.randf_range(0.08, 0.24)
		cloth(1, 3, w, long, ["sacking", "linen_dark", "cloth_brick"][i % 3], func(u: float, v: float) -> Vector3:
			return Vector3((u - 0.5) * w * (1.2 - v * 0.7), absf(sin(v * PI * 1.4)) * 0.025, (v - 0.5) * long), Vector3.UP)


# S9

## A bed of straw, rag and chewed wood, 2.3 m by 1.35 m and 0.1 m high at its rim, trodden down in the middle.
func nest() -> void:
	var sides := 44
	var rings := [0.0, 0.3, 0.55, 0.72, 0.86, 1.0]
	var highs := [0.012, 0.015, 0.03, 0.075, 0.085, 0.0]
	var edge := []
	var bump := []
	for s in sides:
		edge.append(1.0 + 0.09 * sin(s * 0.9) + rnd.randf_range(-0.07, 0.07))
		bump.append(rnd.randf_range(0.65, 1.2))
	var at := func(r: int, s: int) -> Vector3:
		var a := TAU * (s % sides) / sides
		var reach: float = rings[r] * lerpf(1.0, edge[s % sides], rings[r])
		return Vector3(cos(a) * 1.12 * reach, highs[r] * bump[(s * 3 + r) % sides] + 0.002, sin(a) * 0.64 * reach)
	var uv := func(q: Vector3) -> Vector2: return Vector2((q.x + 1.3) / 2.6 * 128, (q.z + 0.8) / 1.6 * 96)
	for r in rings.size() - 1:
		tint = [0.66, 0.72, 0.92, 1.25, 1.05][r]
		for s in sides:
			for q: Array in [[at.call(r, s), at.call(r + 1, s), at.call(r + 1, s + 1)], [at.call(r, s), at.call(r + 1, s + 1), at.call(r, s + 1)]]:
				poly(q, Vector3.UP, "mat", Vector2.ZERO, q.map(uv))
	put(Vector3.ZERO)
	# Stalks that stick out of the rim, and wood chewed to splinters.
	for i in 74:
		var a := rnd.randf() * TAU
		var r := rnd.randf_range(0.7, 1.05)
		var mid := Vector3(cos(a) * 1.12 * r, rnd.randf_range(0.03, 0.085) * (1.0 if r < 0.92 else 0.4), sin(a) * 0.64 * r)
		var way := Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, rnd.randf_range(-0.9, 0.9)) * rnd.randf_range(0.07, 0.17)
		tint = rnd.randf_range(0.95, 1.4)
		if i % 9 == 0: plank(mid - way * 0.8, mid + way * 0.8, rnd.randf_range(0.03, 0.055), 0.018, "wet_wood", Vector3.UP)
		else: tube([mid - way, mid + Vector3.UP * 0.012, mid + way - Vector3.UP * 0.02], 0.007, "mat", 3, false)
	# Rags trodden into it.
	for i in 6:
		var a := TAU * i / 6 + rnd.randf_range(-0.35, 0.35)
		var w := rnd.randf_range(0.2, 0.34)
		tint = [0.9, 1.0, 0.8][i % 3]
		put(Vector3(cos(a) * 0.84, 0.05, sin(a) * 0.48), rnd.randf() * TAU)
		cloth(4, 4, w, 0.26, ["linen_dark", "linen_dark", "blue_dark"][i % 3], func(u: float, v: float) -> Vector3:
			return Vector3((u - 0.5) * w * (0.8 + 0.4 * v), 0.045 * sin(v * PI) + 0.012 * sin(u * 9 + i), (v - 0.5) * (0.26 - 0.08 * sin(u * 5))), Vector3.UP)
	# Bones it has gnawed.
	for q: Array in [[-0.98, 0.3, 0.5, 0.2], [-0.8, 0.44, 1.7, 0.14], [0.72, 0.52, -0.3, 0.23], [0.2, 0.64, 0.25, 0.15], [1.02, -0.2, 1.1, 0.17]]:
		put(Vector3(q[0], 0.07, q[1]), q[2])
		tint = rnd.randf_range(0.85, 1.0)
		var h: float = q[3] / 2
		tube([Vector3(-h, 0, 0), Vector3(0, 0.008, 0), Vector3(h, 0, 0)], 0.013, "bone", 5)
		for e: Vector3 in [Vector3(-h, 0, 0.012), Vector3(-h, 0, -0.012), Vector3(h, 0, 0.011)]: tube([e - Vector3(0.012, 0, 0), e + Vector3(0.012, 0, 0)], 0.018, "bone", 5)
	tint = 1.0


## Roots down a wall from its top right corner. They lie on the brick and fork.
func vault_roots() -> void:
	for i in 5:
		var x := 0.46 - i * 0.12
		var low: float = [0.35, 0.8, 0.55, 1.1, 1.35][i]
		var line := []
		for s in 7:
			var t := s / 6.0
			line.append(Vector3(x - t * 0.09 * i + sin(t * 7 + i * 2) * 0.035, lerpf(2.0, low, t), 0.02 + 0.02 * sin(t * 5 + i)))
		bent(line, 0.032 - i * 0.003, 0.006, "roots")
		for f in 2:
			var from: Vector3 = line[2 + f * 2]
			bent([from, from + Vector3(-0.07, -0.1, 0.015), from + Vector3(-0.1 - f * 0.05, -0.26, 0.0)], 0.013, 0.004, "roots")


## Fine root hair that hangs free of the wall, from its root down 0.5 m.
func root_strand() -> void:
	for i in 4:
		var x := (i - 1.5) * 0.045
		bent([Vector3(x, 0, 0), Vector3(x * 1.4, -0.2, 0.03 + i * 0.01), Vector3(x * 1.2 + 0.02, -0.34 - i * 0.05, 0.02)], 0.009, 0.003, "roots")


## A lump of brickwork off a pier, broken along its joints, with loose brick round it.
func pier_chunk() -> void:
	for c in 5:
		for d in 3:
			for i in 3:
				var x := (i - 1) * 0.225 + (0.11 if c % 2 else 0.0)
				if absf(x) + absf(d - 1) * 0.12 + c * 0.05 + rnd.randf() * 0.14 > 0.52: continue
				var place := Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.3), Vector3(0, 0.08, 0))
				xf = place * Transform3D(Basis.IDENTITY, Vector3(x, c * 0.078, (d - 1) * 0.112))
				tint = rnd.randf_range(0.75, 1.0)
				box(Vector3(-0.105, 0, -0.051), Vector3(0.105, 0.067, 0.051), "brick", "", 0.003)
				tint = 0.9
				box(Vector3(-0.1, 0.06, -0.053), Vector3(0.115, 0.079, 0.053), "mortar")
	tint = 1.0
	for i in 11:
		var a := rnd.randf() * TAU
		brick(Vector3(cos(a) * rnd.randf_range(0.3, 0.6), 0, sin(a) * rnd.randf_range(0.25, 0.42)), rnd.randf() * TAU, rnd.randf_range(-0.1, 0.1), rnd.randf_range(0.07, 0.21))
	tint = 0.55
	heap(0.95, 0.62, "mortar", func(u: float, v: float) -> float: return 0.05 * (1 - u * u - v * v))


# Marks

func tally() -> void: mark("tally", Vector3(-0.47, 1.45, 0.008))
func foam() -> void: mark("foam", Vector3(-0.625, 0.0, -0.625), true)
func grease() -> void: mark("grease", Vector3(-0.56, 1.42, 0.008))
func web_strand() -> void: mark("strand", Vector3(-0.125, 0.0, 0.0))


func foam_line() -> void:
	for i in 2: mark("foam_line", Vector3(-2.0 + i * 2.0, 0.012, -0.125), true)


## A web across a corner of the room. The corner is at the origin, one wall runs to -X and the other to +Z.
func web_corner() -> void:
	var s := 60 / PPM
	poly([Vector3(0, 0, 0.01), Vector3(-0.01 - s * 0.7, 0, 0.01), Vector3(-s * 0.35, -s * 0.8, s * 0.3), Vector3(-0.01, -s, 0.04)], Vector3(-1, 0.4, 1), "web", Vector2.ZERO,
		[Vector2(0, 0), Vector2(60, 0), Vector2(48, 48), Vector2(0, 60)])
	poly([Vector3(-0.01, 0, 0), Vector3(-0.01, 0, s * 0.8), Vector3(-0.03, -s * 0.6, s * 0.4), Vector3(-0.02, -s * 0.8, 0.02)], Vector3(-1, 0.4, 1), "web", Vector2.ZERO,
		[Vector2(0, 0), Vector2(60, 0), Vector2(48, 48), Vector2(0, 60)])


## Paving worn pale along +X, 11 m of it. The way runs through the origin.
func worn_path() -> void:
	for i in 6:
		var short := 0.5 if i == 5 else 1.0
		var r: Array = regions["worn"]
		var x := -0.5 + i * 2.0
		poly([Vector3(x, 0.006, -0.5), Vector3(x + 2 * short, 0.006, -0.5), Vector3(x + 2 * short, 0.006, 0.5), Vector3(x, 0.006, 0.5)], Vector3.UP, "worn", Vector2.ZERO,
			[Vector2(0, 0), Vector2(r[2] * short, 0), Vector2(r[2] * short, r[3]), Vector2(0, r[3])])
