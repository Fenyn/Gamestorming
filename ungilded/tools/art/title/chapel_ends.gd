extends "res://tools/art/title/chapel_ceiling.gd"
## The walkable chapel is open at the top. This builds what is left of the title's ceiling there: short broken ends of its beams, joists and
## boards along three walls, the whole piece round the hole that the lamplight comes through, the stones on the wall tops, and the two posts
## before the altar, all where the title has them. One mesh for each wall, so that each goes when its wall does.
##   Godot --headless --path . -s tools/art/title/chapel_ends.gd


## How far east each board of the piece round the hole still reaches, from north to south.
const PIECE := [0.36, 1.38, 1.6, 1.42, 1.5, 1.05, 1.02, 0.7, 0.28]


func _initialize() -> void:
	lit = load(OUT + "chapel_solid.tres")
	regions = JSON.parse_string(FileAccess.get_file_as_string(HERE + "chapel_regions.json"))
	for name in ["ends_north", "ends_west", "ends_east"]: save(name, Callable(self, name))
	quit()


func ends_north() -> void:
	for q in [[0.12, 0.42, 0.16], [0.98, 1.32, 0.1], [2.4, 2.86, 0.2], [3.36, 3.7, 0.13]]:
		tint = DIM * 2.1
		box(Vector3(q[0], 3.0, -0.04), Vector3(q[1], 3.0 + q[2], 0.22), "king_trim")
	for x in JOISTS.slice(1, 9):
		var long := rnd.randf_range(0.22, 0.5)
		joist(x, -0.05, long, 0.0, 0.0)
		splinters(Vector3(x, BOARDS - 0.08, long + 0.02))
	for k in 2:
		var z := 0.0 + 0.18 * k
		var x := 0.0
		while x < 4.0:
			var next := minf(x + rnd.randf_range(0.4, 0.9), 4.0)
			if rnd.randf() < (0.8 if k == 0 else 0.4): plank(Vector3(x, BOARDS, z), Vector3(next - 0.01, BOARDS + 0.03, z + 0.17))
			x = next


func ends_west() -> void:
	side(-0.1, 1.0)
	prop_at(0)
	tops(0)
	round_the_hole()


## The title's ceiling from the beam north of the hole to the beam south of it, broken off a little east of the hole.
func round_the_hole() -> void:
	for i in 2:
		var b: Array = BEAMS[2 + i]
		var end: float = [1.52, 1.1][i]
		tint = DIM * 1.45
		var y: float = b[1] + b[2] / 2
		bar(Vector3(-0.1, y, b[0]), Vector3(end, y + sag(end, b[0]), b[0]), b[3], b[2])
		for k in 3: splinters(Vector3(end + 0.01, y + 0.06 * (k - 1), b[0]))
	joist(0.42, BEAMS[2][0], BEAMS[3][0], 0.0, 0.0)
	joist(1.34, BEAMS[2][0], 2.98, 0.0, 0.03)
	splinters(Vector3(1.34, BOARDS - 0.1, 2.99))
	joist(0.88, BEAMS[2][0], HOLE[1] - 0.06, 0.0, 0.05)
	joist(0.88, HOLE[3] + 0.04, BEAMS[3][0], 0.0, 0.0)
	splinters(Vector3(0.88, BOARDS - 0.12, HOLE[1] - 0.05))
	for k in PIECE.size(): board(-0.1, PIECE[k], 2.04 + 0.18 * k, 2.22 + 0.18 * k)
	for q in [[0.5, 2.44, 0.34, 0.5], [0.8, 2.44, 0.2, 0.3], [0.98, 3.1, 0.26, -0.4]]:
		tint = DIM * 1.8
		var from := Vector3(q[0], BOARDS + 0.01, q[1])
		bar(from, from + Vector3(0.03, -q[2] * 0.6, q[2] * q[3]), 0.13, 0.022, "roof_a")


## The leftover stones on a side wall. The title's own numbers come out of the same seed.
func tops(wanted: int) -> void:
	rnd.seed = hash("ceiling")
	for side_wall in 2:
		var z := -0.05
		while z < 7.0:
			var long := rnd.randf_range(0.26, 0.5)
			var down: bool = DOWN[side_wall].any(func(d: Array) -> bool: return z + long > d[0] and z < d[1])
			if rnd.randf() < 0.55 and not down:
				tint = DIM * rnd.randf_range(1.9, 2.5)
				var high := rnd.randf_range(0.1, 0.22)
				var x := -0.16 if side_wall == 0 else 3.94
				if side_wall == wanted: box(Vector3(x, 3.0, z), Vector3(x + 0.22, 3.0 + high, z + long - 0.02), "king_trim")
			z += long


func ends_east() -> void:
	side(4.1, -1.0)
	prop_at(1)
	tops(1)


func side(wall: float, way: float) -> void:
	for b in BEAMS.slice(1, 6):
		if way > 0 and b in [BEAMS[2], BEAMS[3]]: continue
		tint = DIM * rnd.randf_range(1.3, 1.55)
		var y: float = b[1] + b[2] / 2
		var long := rnd.randf_range(0.36, 0.6)
		bar(Vector3(wall, y, b[0]), Vector3(wall + way * long, y - 0.01, b[0]), b[3], b[2])
		for k in 4:
			tint = DIM * rnd.randf_range(1.5, 2.1)
			var at := Vector3(wall + way * long, y + rnd.randf_range(-0.09, 0.09), b[0] + rnd.randf_range(-0.08, 0.08))
			var out := Vector3(way * rnd.randf_range(0.04, 0.12), 0.015, 0.015)
			box((at - Vector3(0, 0.015, 0.015)).min(at + out), (at - Vector3(0, 0.015, 0.015)).max(at + out), "beam")
	var z := 0.3
	while z < 6.8:
		if rnd.randf() < 0.45 and not (way > 0 and z > 1.86 and z < 3.66):
			var end := wall + way * rnd.randf_range(0.22, 0.46)
			plank(Vector3(minf(wall, end), BOARDS, z), Vector3(maxf(wall, end), BOARDS + 0.03, z + 0.17))
		z += 0.18


func plank(a: Vector3, b: Vector3) -> void:
	tint = DIM * rnd.randf_range(0.8, 1.2)
	box(a, b, "roof")


func prop_at(i: int) -> void:
	var q: Array = [[0.27, 1.3, 0.03], [3.74, 1.28, -0.05]][i]
	tint = 0.8
	box(Vector3(q[0] - 0.13, 0, q[1] - 0.13), Vector3(q[0] + 0.13, 0.05, q[1] + 0.13), "patch")
	stick(Vector3(q[0], 0.05, q[1]), Vector3(q[0] + q[2], 2.9, q[1] - 0.05), 0.14, "beam")
	tint = 0.95
	box(Vector3(q[0] + q[2] - 0.24, 2.9, q[1] - 0.17), Vector3(q[0] + q[2] + 0.24, 2.985, q[1] + 0.05), "patch")
