extends "res://tools/art/lower_ward/stone/stone_parts.gd"
## Where the rakers' steps go under the street: a stone front with an arch over the last step and a low barred one over the drain, and the ground behind it.
## Its origin is the west end of the yard's edge, on the ground, as drop_face.gd's was. The front faces north. From canal and culvert portals: a wide low front, wedge stones flush round the arch, a plain coping, black inside.

const LONG := 7.0
const FLOOR_Y := -1.7
const TOP := 0.74
## The ground behind the front, and how far south it goes.
const BANK := 0.42
const BACK := 4.05
## Middle (in the front's own frame, from its east end), foot, width and height.
const STAIR := {"x": 5.0, "y": FLOOR_Y, "w": 1.66, "h": 1.95}
const DRAIN := {"x": 1.5, "y": -0.72, "w": 2.04, "h": 1.02}
const WALL := ["stone_ab", "stone_bc"]
const LOW := ["stone_shade_ab"]


func body() -> void:
	under(Transform3D(Basis(UP, PI), Vector3(LONG, 0, 0)), front)
	bank()
	steps_sides()


func front() -> void:
	# The wall in columns between the two arches, darker below the street.
	for span in [[0.0, DRAIN.x - DRAIN.w / 2], [DRAIN.x + DRAIN.w / 2, STAIR.x - STAIR.w / 2], [STAIR.x + STAIR.w / 2, LONG]]:
		piece(span[0], span[1], -0.5, TOP, WALL, [])
		piece(span[0], span[1], FLOOR_Y - 0.3, -0.5, LOW, [])
	for o in [STAIR, DRAIN]: mouth(o)
	k.rnd.seed = 11
	ring(Vector3(STAIR.x, STAIR.y + STAIR.h - STAIR.w / 2, 0), STAIR.w / 2, TRIM, 0.27, 0.08, 9)
	ring(Vector3(DRAIN.x, DRAIN.y, 0), DRAIN.w / 2, TRIM, 0.22, 0.06, 9)
	for x in [STAIR.x - 1.13, STAIR.x + 1.13]:
		k.block(Vector3(x - 0.16, FLOOR_Y - 0.2, 0), Vector3(x + 0.16, TOP, 0.13), PIER, "eswu")
	grating()
	# Coping, wide and uneven. One stone by the drain is gone.
	var x := 0.0
	while x < LONG - 0.01:
		var e := minf(x + k.rnd.randf_range(0.7, 1.15), LONG)
		if LONG - e < 0.4: e = LONG
		if not (x > 2.4 and x < 3.2): k.block(Vector3(x + 0.006, TOP, -0.5), Vector3(e - 0.006, TOP + k.rnd.randf_range(0.13, 0.17), 0.12), TRIM, "neswud")
		x = e
	k.surf(Vector3(0, 0, -0.44), RIGHT, Vector3.DOWN, [Vector2(0, -TOP), Vector2(LONG, -TOP), Vector2(LONG, 0.1 - BANK), Vector2(0, 0.1 - BANK)], Vector3.FORWARD, WALL)
	k.surf(Vector3(0, TOP + 0.01, 0), RIGHT, Vector3.FORWARD, [Vector2.ZERO, Vector2(LONG, 0), Vector2(LONG, 0.44), Vector2(0, 0.44)], UP, WALL)
	on_stone = true
	for q in [[0.35, 0.8], [2.9, 0.9], [3.6, 1.2], [6.6, 1.1], [1.5, 0.35]]: soot(q[0], TOP - 0.02, 0.6, q[1], 0.03)
	on_stone = false
	for m in [[0.05, 0.1, 0.45], [2.62, 0.05, 0.5], [3.3, -0.2, 0.4], [6.35, 0.2, 0.45], [2.75, 0.75, 0.35]]: k.picture(Vector3(m[0], m[1], 0.035), RIGHT * m[2], Vector3.DOWN * m[2] * 1.2, "moss")


## The stones between a round head and the wall's top, and the way in, darker with every length until nothing shows.
func mouth(o: Dictionary) -> void:
	var line := Kit.arch(o.w, o.h)
	for i in range(1, line.size() - 2):
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(o.x + a.x, -TOP), Vector2(o.x + b.x, -TOP), Vector2(o.x + b.x, -o.y - b.y), Vector2(o.x + a.x, -o.y - a.y)], OUT, WALL)
	var at := Vector3(o.x, o.y, 0)
	var depths := [0.0, -0.55, -1.3, -2.3]
	var tiles := [LOW, ["deep"], ["dark"]]
	for d in 3:
		for i in line.size() - 1:
			if line[i].distance_to(line[i + 1]) < 0.01: continue
			var a := at + Vector3(line[i].x, line[i].y, 0)
			var b := at + Vector3(line[i + 1].x, line[i + 1].y, 0)
			var inward := at + Vector3(0, o.h * 0.45, 0) - (a + b) / 2
			k.patch(a + OUT * depths[d], b + OUT * depths[d], b + OUT * depths[d + 1], a + OUT * depths[d + 1], inward, tiles[d])
		var l := at + Vector3(-o.w / 2, 0.02, 0)
		k.patch(l + OUT * depths[d], l + RIGHT * o.w + OUT * depths[d], l + RIGHT * o.w + OUT * depths[d + 1], l + OUT * depths[d + 1], UP, tiles[d])
	var r: Array = k.regions["dark"]
	k.fan(line.map(func(q: Vector2) -> Vector3: return at + Vector3(q.x, q.y, depths[3])), line.map(func(q: Vector2) -> Vector2: return Vector2((q.x / o.w + 0.5) * r[2], (1.0 - q.y / o.h) * r[3])), OUT, "dark")


## Upright bars over the drain, one of them bent, with a rail across.
func grating() -> void:
	var r: float = DRAIN.w / 2
	for i in 9:
		var x := -r + r * 2.0 * (i + 0.5) / 9.0
		var top: float = DRAIN.y + sqrt(r * r - x * x)
		var give := 0.09 if i == 5 else 0.0
		k.beam(Vector3(DRAIN.x + x, DRAIN.y, -0.14), Vector3(DRAIN.x + x + give, top, -0.14 + give), 0.05, 0.05, "iron", OUT, "sou")
	k.beam(Vector3(DRAIN.x - r * 0.98, 0.03, -0.13), Vector3(DRAIN.x + r * 0.98, 0.03, -0.13), 0.06, 0.08, "iron", OUT, "soud")


## Trodden earth over the vaults, with a low kerb where it ends.
func bank() -> void:
	var n := 7
	for i in n:
		for j in 4:
			var q := []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var z := lerpf(0.44, BACK, c[1] / 4.0)
				q.append(Vector3(c[0] * LONG / n, BANK + (0.06 * sin(c[0] * 2.1 + c[1] * 1.7) if c[1] in [1, 2, 3] else 0.0), z))
			k.patch(q[0], q[1], q[2], q[3], UP, ["earth"], Vector2(i * 0.31, j * 0.17))
	var x := 0.0
	while x < LONG - 0.01:
		var e := minf(x + k.rnd.randf_range(0.6, 1.0), LONG)
		if LONG - e < 0.3: e = LONG
		k.block(Vector3(x + 0.006, -0.3, BACK - 0.12), Vector3(e - 0.006, BANK + k.rnd.randf_range(0.03, 0.09), BACK + 0.2), TRIM, "neswu")
		x = e
	for s in [0.0, LONG]: k.patch(Vector3(s, BANK, 0.0), Vector3(s, BANK, BACK), Vector3(s, -0.3, BACK), Vector3(s, -0.3, 0.0), Vector3.LEFT if s == 0.0 else RIGHT, WALL)
	# Slabs let into the earth where people cross.
	for q in [[1.2, 1.1, 0.8, 0.55], [2.15, 1.35, 0.7, 0.6], [3.05, 1.5, 0.9, 0.5], [4.2, 1.35, 0.75, 0.6], [5.15, 1.6, 0.85, 0.55]]:
		k.block(Vector3(q[0], BANK - 0.1, q[1]), Vector3(q[0] + q[2], BANK + 0.085, q[1] + q[3]), TRIM, "neswu")


## The walls beside the steps, with a kerb on each. The steps are build_blocks.py's.
func steps_sides() -> void:
	for side in [["e", 1.03, -1.95, 1.92], ["w", 2.97, 0.0, 1.92]]:
		at_wall(Vector3(side[1], 0, 0.0 if side[0] == "e" else -1.92), side[0], func() -> void:
			piece(0.0, side[3], -0.6, 0.06, WALL, [])
			piece(0.0, side[3], FLOOR_Y - 0.3, -0.6, LOW, [])
			on_stone = true
			soot(0.7, -0.1, 0.5, 1.2, 0.02)
			on_stone = false)
	for x in [0.8, 2.95]:
		var z := -1.7
		while z < -0.05:
			var e := minf(z + k.rnd.randf_range(0.45, 0.7), 0.0)
			if -e < 0.25: e = 0.0
			k.block(Vector3(x, -0.05, z + 0.005), Vector3(x + 0.25, 0.13 + k.rnd.randf_range(0.0, 0.03), e - 0.005), TRIM, "neswu")
			z = e
