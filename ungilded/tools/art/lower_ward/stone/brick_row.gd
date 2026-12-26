extends "res://tools/art/lower_ward/stone/house.gd"
## House W, a row of brick tenements at the back of the ward: 15 x 5 m, eaves at 12.5 m, ridge at 16 m running east and west.
## Its marks are the wheel on its pipes, three gables to the south and the stepped gable at its east end.

const EAVES := 12.5
const RISE := 3.5
## The middle of the foundry gate.
const GATE := 6.0
## The two pipes that climb the front.
const PIPES := [[3.9, 0.15, "copper"], [9.3, 0.15, "iron"]]


func _init() -> void:
	wide = 15.0
	deep = 5.0
	juts = [0.0, 0.15, 0.27, 0.37, 0.45]
	jut_sides = "s"


func climb(i: int) -> void:
	for p in PIPES: k.pipe([Vector3(p[0], 0.0, 0.32), Vector3(p[0], F, 0.32)], p[1], p[2])


func ground() -> void:
	side("s", 0, func(w: float) -> void:
		stone_floor(w, F, BRICKS, HALL_FOOT, [[1.6, 0.85, 0.7, 1.0, 0], [8.1, 0.8, 0.7, 1.05, 0], [10.9, 0.85, 0.7, 1.0, 0], [13.0, 0.85, 0.8, 1.05, 1]], [way_hole(GATE, 1.9, 2.2)])
		foundry_gate()
		for p in PIPES: k.pipe([Vector3(p[0], 0.02, 0.17), Vector3(p[0], F - 0.35, 0.17), Vector3(p[0], F, 0.3)], p[1], p[2])
		corner(0, 1, 0, F)
		corner(w, -1, 0, F))
	side("e", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[2.5, 0.85, 0.7, 1.0, 1]])
		corner(0, 1, 0, F))
	side("w", 0, func(w: float) -> void: stone_floor(w, F, SHADE, HALL_FOOT, [[2.5, 0.85, 0.7, 1.0, 0]]))
	side("n", 0, func(w: float) -> void: stone_wall(w, 0, F, SHADE, []))


## Iron-bound doors under a flat brick arch, one of them ajar, with the furnace behind.
func foundry_gate() -> void:
	var line := low_arch(1.9, 2.2, 0.16)
	var a := GATE - 0.95
	var b := GATE + 0.95
	way(GATE, line, BRICKS, BRICKS)
	for x in [a - 0.32, b]: k.block(Vector3(x, 0, 0), Vector3(x + 0.32, 2.05, 0.09), BRICKS, "eswu")
	for x in [a - 0.36, b - 0.02]: k.block(Vector3(x, 0, 0), Vector3(x + 0.38, 0.42, 0.15), TRIM, "eswu")
	wedges(GATE, line, 17, 0.24, 0.09, BRICKS)
	k.block(Vector3(a - 0.1, 1.98, -0.1), Vector3(b + 0.1, 2.08, -0.02), ["iron"], "eswud")
	# The fire's light on the back wall and along the floor.
	room(a - 0.1, b + 0.1, 1.3, 2.3, 0.06, BRICKS, BRICKS)
	k.picture(Vector3(GATE - 0.7, 2.0, -1.28), RIGHT * 1.9, Vector3.DOWN * 1.94, "furnace", true)
	k.picture(Vector3(GATE - 0.3, 0.075, -1.27), RIGHT * 1.0, OUT * 1.0, "furnace_floor", true)
	leaf(GATE, line, -1, 0.0, 0.06, -0.13, [0.32, 0.86, 1.4, 1.9])
	leaf(GATE, line, 1, 62.0, 0.06, -0.13, [0.32, 0.86, 1.4, 1.9])
	k.block(Vector3(a, 0, -REVEAL), Vector3(b, 0.07, 0.2), ["iron"], "eswu")
	k.lamps.append(k.xf * Vector3(GATE + 0.05, 1.1, 0.25))
	# Smoke has blackened the wall over the gap.
	for q in [[-0.75, 0.7, 0.3], [-0.3, 0.9, 0.28], [0.15, 1.1, 0.3], [0.55, 1.0, 0.3], [0.9, 0.7, 0.28]]: rising_soot(GATE + q[0], 2.12, q[1], q[2])


## Soot over an opening: thick at the foot and thin above, where a drip is the other way about.
func rising_soot(x: float, y: float, w: float, long: float, z := 0.1) -> void: k.picture(Vector3(x - w / 2, y, z), UP * long, RIGHT * w, "soot_5")


func upper(i: int, front: Array, end: Array, tiles := BRICKS) -> void:
	side("s", i, func(w: float) -> void:
		bays(w, F, tiles, front)
		climb(i)
		# The whole front is black from the furnaces, most of all over the gate.
		for n in 9: soot(0.8 + n * 1.65, F - 0.05, 1.3, [1.6, 1.1, 1.9, 1.4, 1.7, 1.2, 1.8, 1.0, 1.5][(n + i * 2) % 9], 0.02)
		if i < 3: for n in 5: rising_soot(GATE + jut(i) - 0.9 + n * 0.45, 0.1, 0.7, [0.9, 1.5, 1.9, 1.6, 1.0][n] / i, 0.085), 7 if i == 1 else 4)
	side("e", i, func(w: float) -> void: bays(w, F, tiles, end))
	side("w", i, func(w: float) -> void: bays(w, F, tiles, [["W", 1], [".", 1], ["W", 1]]))
	side("n", i, func(w: float) -> void: k.sheet(w, 0, F, BRICKS))


func floor_1() -> void: upper(1, [["W", 1.4], ["L", 1.3], [".", 0.9], ["W", 1.4], ["L", 1.7, 1.5, 1.15], [".", 0.9], ["L", 1.3, 0.7, 1.0], ["W", 1.4], ["D", 1.4]], [["L", 1], ["W", 1], ["X", 1]])


func floor_2() -> void:
	upper(2, [["W", 1.4], ["X", 1.1], [".", 3.6], ["W", 1.3], [".", 1.0], ["W", 1.4], ["\\", 1.0], ["W", 1.7, 1.4, 1.1]], [["X", 1], ["W", 1], ["W", 1]])
	side("s", 2, func(_w: float) -> void:
		k.pipe([Vector3(3.9, 1.2, 0.32), Vector3(9.3, 1.2, 0.32)], 0.12, "copper")
		wheel(Vector3(6.6, 1.2, 0.52), 1.0, 0.14, 6))


func floor_3() -> void: upper(3, [["W", 1.4], ["W", 1.3], [".", 0.9], ["D", 1.4], ["W", 1.4], [".", 0.9], ["W", 1.3], ["/", 1.0], ["W", 1.4]], [["W", 1], ["B", 1], ["W", 1]])


func floor_4() -> void: upper(4, [["\\", 1.0], ["W", 1.4], [".", 0.9], ["W", 1.4], [".", 1.0], ["L", 1.6, 1.4, 1.1], ["W", 1.3], ["W", 1.5, 1.3, 1.1], ["/", 1.0]], [["W", 1], ["X", 1], ["L", 1]])


func roof() -> void:
	var b := box_of(4)
	var span: float = b[3]
	under(Transform3D(Basis.IDENTITY, Vector3(0, EAVES, 0)), func() -> void:
		steep_roof(wide - 0.35, span, RISE, SLATE, 0.0, 0.2)
		for x in [4.0, 8.6]: furnace_stack(Vector3(x, 0.5, 2.4), 10.0)
		chimney(Vector3(13.4, 1.8, 3.6), 3.4, 0.85, Vector3(0.05, 0, 0.05), 1))
	at_wall(Vector3(0, EAVES, span), "s", func() -> void:
		for g in [[1.7, 2.9, 2.7, 0], [6.4, 3.9, 3.4, 0], [11.9, 3.3, 2.7, 1]]: cross_gable(g[0], g[1], g[2], span / 2 / RISE, SLATE, BRICKS, g[3]))
	at_wall(Vector3(wide, EAVES, span), "e", func() -> void:
		stepped_gable(span, RISE, HALL)
		casement(Vector2(span / 2, 0.8), 0.7, 1.0, 1))
	at_wall(Vector3(0, EAVES, 0), "w", func() -> void: gable(span, RISE, [BRICKS], true))


## A square stack over a furnace, 1.85 m wide at its foot. Plain bands, a stepped head and soot from the top down.
func furnace_stack(c: Vector3, h: float) -> void:
	var half := func(y: float) -> float: return lerpf(0.925, 0.6, y / h)
	var tiers := 5
	for i in tiers:
		var y0 := h * i / tiers
		var y1 := h * (i + 1) / tiers
		square(c, y0, y1, half.call(y0), half.call(y1), BRICKS)
		if i > 0: square(c, y0 - 0.14, y0 + 0.02, half.call(y0) + 0.06, half.call(y0) + 0.06, BRICK_LIGHT, true)
	for i in 3: square(c, h - 0.62 + i * 0.17, h - 0.45 + i * 0.17, 0.66 + i * 0.07, 0.66 + i * 0.07, BRICKS, true)
	square(c, h - 0.11, h + 0.04, 0.88, 0.88, TRIM, true)
	k.block(c + Vector3(-0.45, h + 0.04, -0.45), c + Vector3(0.45, h + 0.045, 0.45), ["coal"], "u")
	for q in [["s", Vector3(0, 0, 1)], ["e", RIGHT], ["w", Vector3.LEFT], ["n", Vector3(0, 0, -1)]]:
		at_wall(c + q[1] * 0.9 + UP * h, q[0], func() -> void:
			for n in 3: soot((n - 1) * 0.5, 0.02, 0.6, [1.3, 1.6, 1.2][n], 0.02))
		at_wall(c + q[1] * 0.71 + UP * (h - 0.7), q[0], func() -> void:
			for n in 3: soot((n - 1) * 0.42, 0.1, 0.55, [2.6, 3.4, 2.2][n], 0.02 + n * 0.004))


## Four sides of a square shape that may narrow, r half its width. closed: with its top and underside.
func square(c: Vector3, y0: float, y1: float, r0: float, r1: float, tiles: Array, closed := false) -> void:
	var p := [Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]
	for i in 4:
		var a: Vector3 = p[i]
		var b: Vector3 = p[(i + 1) % 4]
		k.patch(c + a * r1 + UP * y1, c + b * r1 + UP * y1, c + b * r0 + UP * y0, c + a * r0 + UP * y0, a + b, tiles)
	if not closed: return
	k.block(c + Vector3(-r1, y1 - 0.001, -r1), c + Vector3(r1, y1, r1), tiles, "u")
	k.block(c + Vector3(-r0, y0, -r0), c + Vector3(r0, y0 + 0.001, r0), tiles, "d")
