extends "res://tools/art/lower_ward/stone/house.gd"
## House X, brick tenements by the outer wall: 11 x 8 m, eaves at 10 m, ridge at 16 m running east and west.
## Its marks are two rows of plank galleries with washing on the south side and two brick gables over them.

const EAVES := 10.0
const RISE := 6.0
## On the side over the wall foot, from the east end. Only the last three metres, 8 to 11, show between the houses.
const PIPE_X := 10.45
## The windows there on each floor: x, sill, width, height, 1 when lit or 2 when dim, boarded.
const BACK := [[], [[1.6, 0.75, 0.7, 1.05, 0, false], [5.0, 0.7, 0.7, 1.1, 0, false], [8.35, 0.85, 0.5, 0.85, 0, false], [9.45, 0.7, 0.7, 1.1, 1, false]],
	[[2.2, 0.75, 0.7, 1.05, 0, false], [6.0, 0.85, 0.5, 0.8, 0, false], [8.75, 0.7, 0.75, 1.1, 0, true]],
	[[3.5, 0.8, 0.6, 0.95, 0, false], [8.3, 0.85, 0.5, 0.8, 0, false], [9.5, 0.75, 0.6, 1.0, 0, false]]]


func _init() -> void:
	wide = 11.0
	deep = 8.0
	juts = [0.0, 0.16, 0.28, 0.4]
	jut_sides = "sew"


func ground() -> void:
	side("s", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[1.4, 0.85, 0.7, 1.05, 1], [4.0, 0.85, 0.7, 1.0, 0], [6.8, 0.85, 0.85, 1.05, 2], [9.5, 0.85, 0.75, 1.05, 1]])
		k.pipe([Vector3(5.4, 0.02, 0.2), Vector3(5.4, F, 0.2)], 0.15, "iron")
		corner(0, 1, 0, F)
		corner(w, -1, 0, F))
	side("e", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[1.6, 0.85, 0.7, 1.05, 1], [4.4, 0.85, 0.7, 1.0, 0], [6.6, 0.9, 0.6, 0.95, 0]])
		corner(0, 1, 0, F)
		corner(w, -1, 0, F))
	side("w", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[1.5, 0.85, 0.7, 1.05, 2], [6.3, 0.85, 0.6, 1.0, 1]], [hole(4.0, 0.0, 1.0, 1.9, "door", true)])
		k.block(Vector3(3.3, 0, -0.17), Vector3(4.7, 0.1, 0.28), TRIM, "eswu")
		hung(4.95, 1.8)
		corner(w, -1, 0, F))
	side("n", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[3.0, 0.9, 0.7, 1.0, 0], [6.0, 0.9, 0.7, 1.0, 2]])
		soot(PIPE_X + 0.27, F, 0.5, 1.5)
		k.pipe([Vector3(PIPE_X, 0.02, 0.17), Vector3(PIPE_X, F, 0.17)], 0.11, "copper")
		hung(8.3, 1.7))


func upper(i: int, front: Array, east: Array, west: Array, tiles := BRICKS) -> void:
	side("s", i, func(w: float) -> void:
		bays(w, F, tiles, front)
		k.pipe([Vector3(5.4 + jut(i), 0, 0.2), Vector3(5.4 + jut(i), F, 0.2)], 0.15, "iron"), 5 if i == 1 else 3)
	side("e", i, func(w: float) -> void: bays(w, F, tiles, east), 4 if i == 1 else 2)
	side("w", i, func(w: float) -> void: bays(w, F, tiles, west), 4 if i == 1 else 2)
	side("n", i, func(w: float) -> void: back(w, i, tiles))


## The side over the wall foot: small windows of different sizes, one lit, with a downpipe and soot.
func back(w: float, i: int, tiles: Array) -> void:
	k.sheet(w, 0, F, tiles)
	for b in BACK[i]:
		casement(Vector2(b[0], b[1]), b[2], b[3], b[4])
		k.block(Vector3(b[0] - b[2] / 2 - 0.12, b[1] - 0.1, 0), Vector3(b[0] + b[2] / 2 + 0.12, b[1], 0.12), TRIM, "eswud")
		k.beam(Vector3(b[0] - b[2] / 2 - 0.16, b[1] + b[3] + 0.08, 0.05), Vector3(b[0] + b[2] / 2 + 0.16, b[1] + b[3] + 0.08, 0.05), 0.1, 0.17, "beam", UP, "soud")
		if b[5]:
			for q in 3: timber(Vector2(b[0] - b[2] * 0.7, b[1] + b[3] * (0.2 + q * 0.3) - [0.08, -0.1, 0.04][q]), Vector2(b[0] + b[2] * 0.7, b[1] + b[3] * (0.2 + q * 0.3) + [0.08, -0.1, 0.04][q]), 0.17, 0.13, "beam")
		soot(b[0], b[1] - 0.1, b[2] * 0.9, 0.7)
	k.pipe([Vector3(PIPE_X, 0, 0.17), Vector3(PIPE_X, F, 0.17)], 0.11, "copper")
	# The long streak runs down from a leak beside the pipe, floor after floor.
	soot(PIPE_X + 0.27, F, [0.0, 0.5, 0.45, 0.4][i], F)
	soot(PIPE_X + 0.24, F * 0.6, 0.5, F * 0.58)


## Planks on posts along the front, a rail and washing on it. The posts stand on the floor below.
func gallery() -> void:
	var out := 0.72
	k.beam(Vector3(0.3, 0.06, out / 2), Vector3(10.9, 0.06, out / 2), out, 0.1, "beam")
	k.beam(Vector3(0.3, 0.04, out), Vector3(10.9, 0.0, out), 0.1, 0.18, "beam_dark")
	k.beam(Vector3(0.3, 0.92, out - 0.02), Vector3(10.9, 0.88, out - 0.02), 0.08, 0.1, "beam")
	for g in 7:
		var x := 0.36 + g * 1.74
		k.beam(Vector3(x, 0, out - 0.04), Vector3(x, F - 0.05, out - 0.04), 0.12, 0.1, "beam", OUT, "sou")
		if g < 6: timber_at(Vector3(x, 0.1, out - 0.05), Vector3(x + 1.7, 0.88, out - 0.05))
	for g in [0, 1, 3, 4, 5]:
		var x: float = 0.75 + g * 1.74 + k.rnd.randf_range(-0.1, 0.25)
		k.picture(Vector3(x, 0.96, out + 0.05), RIGHT * k.rnd.randf_range(0.45, 0.7), Vector3.DOWN * k.rnd.randf_range(0.5, 0.75), "rag")


func timber_at(a: Vector3, b: Vector3) -> void: k.beam(a, b, 0.05, 0.08, "beam", UP, "so")


func floor_1() -> void:
	upper(1, [["W", 1.2], ["W", 1.2], [".", 0.8], ["D", 1.2], ["L", 1.2, 0.7, 1.05], [".", 0.8], ["B", 1.3, 0.8, 1.0], ["W", 1.2]], [["W", 1.1], ["L", 1.1], ["X", 1.0], ["W", 1.1], ["B", 1.2, 0.8, 1.0]], [["W", 1], ["X", 1], ["D", 1], ["W", 1]], BRICK_LIGHT)
	side("s", 1, func(_w: float) -> void: gallery())


func floor_2() -> void:
	upper(2, [["X", 1.0], ["L", 1.2], [".", 0.8], ["W", 1.2], ["W", 1.2], [".", 0.8], ["W", 1.2], ["L", 1.2]], [["X", 1.0], ["W", 1.1], ["W", 1.1], ["\\", 0.9], ["W", 1.1]], [["B", 1], [".", 1], ["W", 1], ["W", 1]])
	side("s", 2, func(_w: float) -> void: gallery())


func floor_3() -> void: upper(3, [["W", 1.2], ["\\", 0.9], ["W", 1.2], [".", 0.8], ["L", 1.5, 1.3, 1.1], ["W", 1.2], ["/", 0.9], ["L", 1.4, 1.2, 1.1]], [["L", 1.1], ["W", 1.1], ["X", 1.0], ["W", 1.1], ["W", 1.1]], [["W", 1], ["X", 1], ["W", 1], ["L", 1]])


func roof() -> void:
	var b := box_of(3)
	var long: float = b[2] - b[0]
	var span: float = b[3]
	under(Transform3D(Basis.IDENTITY, Vector3(b[0], EAVES, 0)), func() -> void:
		steep_roof(long, span, RISE, SLATE, 0.35, 0.25)
		chimney(Vector3(1.8, 3.0, 5.6), 4.6, 0.9)
		chimney(Vector3(5.9, 3.4, 5.4), 3.8, 0.8, Vector3(-0.08, 0, 0.05), 1)
		chimney(Vector3(10.2, 4.2, 2.6), 3.4, 0.85))
	at_wall(Vector3(b[0], EAVES, span), "s", func() -> void:
		cross_gable(3.0, 4.4, 4.3, span / 2 / RISE, SLATE, BRICKS, 1)
		cross_gable(8.4, 4.9, 5.2, span / 2 / RISE, SLATE, BRICKS, 0))
	at_wall(Vector3(b[0], EAVES, 0), "w", func() -> void: gable(span, RISE, [BOARDS], true))
	at_wall(Vector3(b[2], EAVES, span), "e", func() -> void:
		gable(span, RISE, [BOARDS], true)
		for x in [-1.2, 1.2]: casement(Vector2(span / 2 + x, 0.7), 0.7, 1.0, 0)
		casement(Vector2(span / 2, 3.0), 0.55, 0.8, 0))
