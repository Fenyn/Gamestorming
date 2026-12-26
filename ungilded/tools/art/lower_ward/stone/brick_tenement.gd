extends "res://tools/art/lower_ward/stone/house.gd"
## House P: 4 x 6 m, eaves at 10 m, ridge at 13 m running north and south, a big chimney up its south side.
## Every side stands over a lane of 2 m, so its floors stand out 0.4 m at most.

const EAVES := 10.0
const RISE := 3.0
const STACK := 1.45


func _init() -> void:
	wide = 4.0
	deep = 6.0
	juts = [0.0, 0.16, 0.28, 0.4]
	jut_sides = "ew"


func ground() -> void:
	side("s", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[3.1, 0.85, 0.7, 1.05, 0]])
		buttress(STACK - 0.95, STACK + 0.95, 0, F, 0.3))
	side("e", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[1.35, 0.85, 0.65, 1.05, 1]], [hole(3.8, 0.0, 0.95, 1.85, "door", true)])
		k.block(Vector3(3.15, 0, -0.17), Vector3(4.45, 0.1, 0.28), TRIM, "eswu")
		hung(2.95, 1.8)
		k.pipe([Vector3(5.6, 0.02, 0.2), Vector3(5.6, F, 0.2)], 0.1, "copper")
		corner(0, 1, 0, F)
		corner(w, -1, 0, F))
	side("n", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[2.6, 0.85, 0.6, 0.95, 2]])
		corner(w, -1, 0, F))
	side("w", 0, func(w: float) -> void: stone_floor(w, F, HALL, HALL_FOOT, [[1.6, 0.9, 0.6, 0.95, 0], [4.2, 0.9, 0.6, 0.95, 0]]))


func upper(i: int, east: Array, south: Array, north: Array, west: Array, tiles: Array, wide_stack: float, out: float) -> void:
	side("e", i, func(w: float) -> void:
		bays(w, F, tiles, east)
		k.pipe([Vector3(5.6, -0.1, 0.2 - jut(i) + jut(i - 1)), Vector3(5.6, 0.12, 0.2), Vector3(5.6, F, 0.2)], 0.1, "copper"))
	side("s", i, func(w: float) -> void:
		bays(w, F, tiles, south)
		stack(STACK + jut(i), wide_stack, 0, F, out)
		if i == 1:
			for x in [-0.6, 0.0, 0.6]: k.block(Vector3(STACK + jut(i) + x - 0.13, -0.3, 0), Vector3(STACK + jut(i) + x + 0.13, 0, out * 0.8), TRIM, "eswd"))
	side("n", i, func(w: float) -> void: bays(w, F, tiles, north))
	side("w", i, func(w: float) -> void: bays(w, F, tiles, west))


func floor_1() -> void:
	upper(1, [["B", 1.3, 0.8, 1.1], ["/", 0.8], ["W", 1.1, 0.7, 1.1], ["L", 1.2, 0.8, 1.25], [".", 0.7]], [[".", 2.5], ["L", 1.8, 0.75, 1.2]], [["W", 1], ["X", 1], ["W", 1]], [["W", 1], [".", 1], ["W", 1]], BRICK_LIGHT, 1.7, 0.72)


func floor_2() -> void:
	upper(2, [["W", 1.1], ["B", 1.3, 0.8, 1.1], ["X", 1.0], ["W", 1.1], [".", 0.7]], [[".", 2.4], ["B", 1.8, 0.75, 1.1]], [["X", 1], ["L", 1], ["X", 1]], [["B", 1], [".", 1], ["W", 1]], BRICKS, 1.4, 0.66)


func floor_3() -> void:
	upper(3, [["\\", 0.8], ["W", 1.1], ["B", 1.2, 0.8, 1.05], ["L", 1.1, 0.7, 1.0], [".", 0.7]], [[".", 2.2], ["W", 1.8, 0.75, 1.1]], [["W", 1], ["X", 1], ["W", 1]], [["W", 1], [".", 1], ["D", 1]], BRICKS, 1.1, 0.6)


func roof() -> void:
	var b := box_of(3)
	var span: float = b[2] - b[0]
	under(Transform3D(Basis(UP, PI / 2), Vector3(b[0], EAVES, deep)), func() -> void:
		steep_roof(deep, span, RISE, SLATE, 0.3, 0.2)
		dormers(1.0, deep - 1.6, span, RISE, [3], SLATE, 1))
	at_wall(Vector3(b[0], EAVES, deep), "s", func() -> void:
		gable(span, RISE, [BOARDS], true)
		casement(Vector2(span / 2 + 0.75, 0.35), 0.6, 0.9, 1)
		# The chimney stands up past the ridge, broad and a little crooked.
		var x := STACK + jut(3)
		var y := 0.0
		for q in [[1.05, 0.0, 2.6], [0.98, 0.05, 1.7], [0.92, -0.03, 1.6]]:
			k.block(Vector3(x + q[1] - q[0] / 2, y, -0.4), Vector3(x + q[1] + q[0] / 2, y + q[2], 0.55), BRICKS, "nesw")
			k.block(Vector3(x + q[1] - q[0] / 2 - 0.08, y + q[2] - 0.16, -0.48), Vector3(x + q[1] + q[0] / 2 + 0.08, y + q[2], 0.63), TRIM, "neswud")
			y += q[2]
		for s in [-0.22, 0.24]: k.pipe([Vector3(x + s, y - 0.05, 0.08), Vector3(x + s * 1.2, y + 0.55 + s * 0.3, 0.08)], 0.14, "copper", 0.0))
	at_wall(Vector3(b[2], EAVES, 0), "n", func() -> void: gable(span, RISE, [BOARDS], false, false, 0))
