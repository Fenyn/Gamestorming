extends "res://tools/art/lower_ward/rooms/chapel.gd"
## Builds what the title picture adds to the old chapel: the floor of the homes above it, seen from below, with a piece of one lit
## room behind its broken boards, and the wall of house E close behind the west windows.
##   Godot --headless --path . -s tools/art/title/chapel_ceiling.gd
## It reads the chapel's atlas and materials and saves only to TO.

const TO := "res://assets/models/scenery/title_chapel/"
const DIM := 0.5
## The underside of the boards, and the hole in them: west, north, east, south.
const BOARDS := 3.23
const HOLE := [0.42, 2.42, 1.12, 3.12]
## z, underside, height and width of each beam. The two on the old ribs are the heaviest.
const BEAMS := [[0.1, 3.0, 0.2, 0.2], [1.24, 2.98, 0.22, 0.2], [2.19, 2.94, 0.26, 0.24], [3.48, 2.98, 0.22, 0.2], [4.74, 2.94, 0.26, 0.24], [6.0, 2.98, 0.22, 0.2], [7.0, 2.98, 0.22, 0.2]]
const JOISTS := [0.04, 0.42, 0.88, 1.34, 1.8, 2.24, 2.7, 3.14, 3.58, 3.96]
## Light between two boards: from x, to x, z. None lies behind the title's letters or its palace.
const CRACKS := [[0.2, 0.86, 1.62], [2.75, 3.12, 1.62], [3.2, 3.9, 1.98], [2.95, 3.52, 2.66], [3.62, 3.95, 2.98], [0.02, 0.4, 2.98], [3.3, 3.9, 1.44]]

## Where the west and the east wall have lost their tops: from z, to z.
const DOWN := [[[2.4, 3.5], [5.75, 6.55]], [[2.75, 3.55], [6.0, 6.85]]]


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(HERE + "chapel_regions.json"))
	lit = load(OUT + "chapel_solid.tres")
	shining = load(OUT + "chapel_glow.tres")
	for name in ["ceiling", "room_above", "house_e_wall", "ceiling_cracks", "lamp_shaft"]:
		save(name, Callable(self, name))
	quit()


func save(name: String, build: Callable) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tris = 0
	xf = Transform3D.IDENTITY
	tint = 1.0
	grime = 0.0
	rnd.seed = hash(name)
	build.call()
	st.index()
	var mesh := st.commit()
	if name not in ["ceiling_cracks", "lamp_shaft"]: mesh.surface_set_material(0, lit)
	mesh.resource_name = name
	ResourceSaver.save(mesh, TO + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-20s %5d tris  %s" % [name, tris, mesh.get_aabb()])


## How far the floor sags at x, z.
func sag(x: float, z: float) -> float:
	var q := (x - 2.0) / 2.0
	return -0.055 * maxf(0.0, 1.0 - q * q) * (0.75 + 0.25 * sin(z * 2.1))


## A beam from a to b with its grain along it, w wide and h high.
func bar(a: Vector3, b: Vector3, w: float, h: float, region := "beam") -> void:
	var held := xf
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	xf = held * Transform3D(Basis(along, side.cross(along), side), a)
	box(Vector3(0, -h / 2, -w / 2), Vector3(a.distance_to(b), h / 2, w / 2), region)
	xf = held


func ceiling() -> void:
	wall_tops()
	for b in BEAMS:
		var y: float = b[1] + b[2] / 2
		var last := Vector3(-0.32, y, b[0])
		tint = DIM * rnd.randf_range(1.3, 1.55)
		for x in [0.9, 2.05, 3.1, 4.32]:
			var next := Vector3(x, y + (sag(x, b[0]) if x < 4 else 0.0), b[0])
			bar(last, next + Vector3(0.004, 0, 0), b[3], b[2])
			last = next
	for i in JOISTS.size():
		for k in BEAMS.size() - 1:
			var x: float = JOISTS[i]
			var a: float = BEAMS[k][0]
			var c: float = BEAMS[k + 1][0]
			# The joist over the hole has broken off.
			if k == 2 and x > HOLE[0] and x < HOLE[2]:
				joist(x, a, HOLE[1] - 0.06, 0.0, 0.05)
				joist(x, HOLE[3] + 0.04, c, 0.0, 0.0)
				splinters(Vector3(x, BOARDS - 0.12 + sag(x, 2.4), HOLE[1] - 0.05))
				continue
			joist(x, a, c, rnd.randf_range(-0.012, 0.012), rnd.randf_range(-0.012, 0.012))
	# A second joist nailed beside a weak one.
	tint = DIM * 1.7
	bar(Vector3(1.88, 3.13, 1.3), Vector3(1.9, 3.12, 2.1), 0.06, 0.13, "patch")
	bar(Vector3(3.06, 3.13, 2.3), Vector3(3.05, 3.13, 3.4), 0.06, 0.13, "patch")
	boards()
	props()


func joist(x: float, a: float, c: float, da: float, dc: float) -> void:
	# The outer ones are deep: they lie on the ends of the old side ribs.
	var h := 0.2 if x in [0.42, 3.58] else 0.13
	tint = DIM * rnd.randf_range(1.0, 1.3)
	bar(Vector3(x, BOARDS - h / 2 + sag(x, a) + da, a), Vector3(x, BOARDS - h / 2 + sag(x, c) + dc, c), 0.1, h)


func boards() -> void:
	var z := -0.3
	while z < 7.3:
		var wide := 0.18
		# Boards end on joists.
		var ends := [-0.34]
		for j in JOISTS.slice(1, 9):
			if j - ends[-1] > 0.8 and rnd.randf() < 0.45: ends.append(j)
		ends.append(4.36)
		for i in ends.size() - 1: board(ends[i], ends[i + 1], z, z + wide)
		z += wide
	# Pieces of other wood nailed under the worst places.
	for q in [[2.32, 1.62, 0.62, 0.21, 0.04], [3.2, 2.42, 0.52, 0.2, -0.07], [1.2, 1.5, 0.5, 0.17, -0.05], [1.36, 2.62, 0.5, 0.2, 0.06]]:
		var mid := Vector3(q[0] + q[2] / 2, BOARDS - 0.014 + sag(q[0], q[1]), q[1])
		xf = Transform3D(Basis(Vector3.UP, q[4]), mid)
		tint = DIM * 1.55
		box(Vector3(-q[2] / 2, -0.012, -q[3] / 2), Vector3(q[2] / 2, 0.012, q[3] / 2), "patch")
		xf = Transform3D.IDENTITY
	# What is left at the edge of the hole hangs down.
	for q in [[0.5, 2.44, 0.34, 0.5], [0.8, 2.44, 0.2, 0.3], [0.98, 3.1, 0.26, -0.4]]:
		tint = DIM * 1.8
		var from := Vector3(q[0], BOARDS + 0.01, q[1])
		bar(from, from + Vector3(0.03, -q[2] * 0.6, q[2] * q[3]), 0.13, 0.022, "roof_a")


func board(a: float, b: float, z0: float, z1: float) -> void:
	var tone := DIM * rnd.randf_range(0.62, 1.0)
	var drop := rnd.randf_range(-0.008, 0.006)
	var mid := (z0 + z1) / 2
	var parts := [[a, b]]
	if mid > HOLE[1] and mid < HOLE[3]:
		var w := float(HOLE[0]) + rnd.randf_range(-0.12, 0.1)
		var e := float(HOLE[2]) + rnd.randf_range(-0.1, 0.12)
		parts = [[a, minf(b, w)], [maxf(a, e), b]]
	for p in parts:
		var x: float = p[0]
		while x < p[1] - 0.01:
			var next := minf(x + 0.5, p[1])
			var held := xf
			var y0 := BOARDS + sag(x, mid) + drop
			var y1 := BOARDS + sag(next, mid) + drop
			xf = Transform3D(Basis(Vector3.BACK, atan2(y1 - y0, next - x)), Vector3(x, y0, 0))
			tint = tone
			# The edge toward the camera is cut away where light comes through.
			var cut := 0.004
			for c in CRACKS:
				if c[2] > z0 - 0.001 and c[2] < z1 and next > c[0] and x < c[1]: cut = 0.022
			box(Vector3(0, 0, z0 + 0.004), Vector3(next - x + 0.002, 0.03, z1 - cut), "roof")
			xf = held
			x = next


func splinters(at: Vector3) -> void:
	for k in 4:
		tint = DIM * rnd.randf_range(1.5, 2.1)
		var o := Vector3(rnd.randf_range(-0.035, 0.035), rnd.randf_range(-0.04, 0.04), 0)
		box(at + o - Vector3(0.012, 0.012, 0.02), at + o + Vector3(0.012, 0.012, rnd.randf_range(0.04, 0.13)), "beam")


## Timber and leftover stones on the old wall, up to the boards. Where the wall has come down, brick fills it.
func wall_tops() -> void:
	tint = DIM * 0.9
	for q in [[Vector3(-0.36, 2.45, -0.3), Vector3(-0.05, 3.3, 7.3)], [Vector3(4.05, 2.45, -0.3), Vector3(4.36, 3.3, 7.3)], [Vector3(-0.3, 2.76, -0.36), Vector3(4.3, 3.3, -0.05)]]:
		box(q[0], q[1], "brick")
	for side in 2:
		var z := -0.05
		while z < 7.0:
			var long := rnd.randf_range(0.26, 0.5)
			# Not where the wall under it has come down.
			var down: bool = DOWN[side].any(func(d: Array) -> bool: return z + long > d[0] and z < d[1])
			if rnd.randf() < 0.55 and not down:
				tint = DIM * rnd.randf_range(1.9, 2.5)
				var high := rnd.randf_range(0.1, 0.22)
				var x := -0.16 if side == 0 else 3.94
				box(Vector3(x, 3.0, z), Vector3(x + 0.22, 3.0 + high, z + long - 0.02), "king_trim")
			z += long
	for q in [[0.12, 0.42, 0.16], [0.98, 1.32, 0.1], [2.4, 2.86, 0.2], [3.36, 3.7, 0.13]]:
		tint = DIM * 2.1
		box(Vector3(q[0], 3.0, -0.04), Vector3(q[1], 3.0 + q[2], 0.22), "king_trim")


## Rough posts under the beam before the altar, one at each wall.
func props() -> void:
	for q in [[0.27, 1.3, 0.03], [3.74, 1.28, -0.05]]:
		tint = 0.8
		box(Vector3(q[0] - 0.13, 0, q[1] - 0.13), Vector3(q[0] + 0.13, 0.05, q[1] + 0.13), "patch")
		stick(Vector3(q[0], 0.05, q[1]), Vector3(q[0] + q[2], 2.9, q[1] - 0.05), 0.14, "beam")
		tint = 0.95
		box(Vector3(q[0] + q[2] - 0.24, 2.9, q[1] - 0.17), Vector3(q[0] + q[2] + 0.24, 2.985, q[1] + 0.05), "patch")


## The corner of the lit room over the hole: two walls in their frame, a shelf, and its own beams.
func room_above() -> void:
	tint = 1.0
	face(Vector3(-0.35, 5.5, 1.3), Vector3(2.6, 0, 0), Vector3(0, -2.3, 0), Vector3.BACK, "plaster")
	face(Vector3(-0.3, 5.5, 4.6), Vector3(0, 0, -3.4), Vector3(0, -2.3, 0), Vector3.RIGHT, "plaster")
	face(Vector3(2.2, 5.5, 1.2), Vector3(0, 0, 3.4), Vector3(0, -2.3, 0), Vector3.LEFT, "plaster")
	face(Vector3(-0.35, 5.3, 1.2), Vector3(2.6, 0, 0), Vector3(0, 0, 3.4), Vector3.DOWN, "boards")
	tint = 0.75
	for x in [-0.2, 0.62, 1.4, 2.1]: bar(Vector3(x, 3.3, 1.34), Vector3(x, 5.3, 1.34), 0.13, 0.1)
	bar(Vector3(-0.35, 4.45, 1.35), Vector3(2.2, 4.45, 1.35), 0.1, 0.13)
	bar(Vector3(0.66, 3.5, 1.33), Vector3(1.38, 4.4, 1.33), 0.08, 0.1)
	for z in [1.7, 2.3, 2.9, 3.5]: bar(Vector3(-0.35, 5.22, z), Vector3(2.2, 5.22, z), 0.12, 0.15)


## House E stands against the chapel here: its bricks almost touch the glass.
func house_e_wall() -> void:
	tint = 0.5
	for z in [0.9, 3.48]: face(Vector3(-0.23, 2.45, z + 0.32), Vector3(0, 0, -0.64), Vector3(0, -1.5, 0), Vector3.RIGHT, "brick_a", false, Vector2(z * 40.0, 20))


func ceiling_cracks() -> void:
	for c in CRACKS:
		# The gap is at the south edge of the board that lies over it.
		var z: float = -0.3 + 0.18 * (floorf((c[2] + 0.3) / 0.18) + 1.0) - 0.011
		for k in 2:
			var a: float = lerpf(c[0], c[1], k / 2.0)
			var b: float = lerpf(c[0], c[1], (k + 1) / 2.0)
			for p in [[a, -1, 0], [b, -1, 1], [b, 1, 1], [a, -1, 0], [b, 1, 1], [a, 1, 0]]:
				st.set_uv(Vector2((k + p[2]) / 2.0, 0))
				st.set_normal(Vector3.DOWN)
				st.add_vertex(Vector3(p[0], BOARDS + 0.012 + sag(p[0], z), z + p[1] * 0.012))


## One sheet from the hole to the statue's feet that faces the title's camera.
func lamp_shaft() -> void:
	var from := Vector3(0.77, 3.24, 2.78)
	var to := Vector3(2.0, 0.35, 1.5)
	var side := (to - from).cross(Vector3(2.0, 0.75, 6.3) - Vector3(2.0, 2.0, 0.6)).normalized() * 0.5
	var c := [[from - side * 0.62, 0, 0], [from + side * 0.62, 1, 0], [to + side * 1.25, 1, 1], [to - side * 1.25, 0, 1]]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_uv(Vector2(c[k][1], c[k][2]))
		st.add_vertex(c[k][0])
