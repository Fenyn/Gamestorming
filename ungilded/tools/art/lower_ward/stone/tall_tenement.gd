extends "res://tools/art/lower_ward/stone/house.gd"
## House E, the tallest tenement: 6 x 7 m, eaves at 15 m, ridge at 20 m running east and west, a round turret at its south-west corner.
## Its front is the west side, on the tavern street. L and M hide most of the south and east sides.

const EAVES := 15.0
const RISE := 5.0
const R := 1.25


func _init() -> void:
	wide = 6.0
	deep = 7.0
	juts = [0.0, 0.22, 0.38, 0.5, 0.6, 0.7]
	jut_sides = "ws"


func ground() -> void:
	side("w", 0, func(w: float) -> void:
		var list := [hole(1.2, 0.85, 0.62, 0.95, "dark"), hole(2.85, 0.0, 0.95, 1.85, "door", true), hole(4.55, 0.78, 1.15, 1.1, "none")]
		stone_wall(w, 0, F, HALL, HALL_FOOT, list)
		# The common room's window, low down beside the door.
		for s in [-1, 1]: casement(Vector2(4.55 + s * 0.29, 0.78), 0.6, 1.1, 1, -0.06)
		k.block(Vector3(2.2, 0, -0.17), Vector3(3.5, 0.1, 0.28), TRIM, "eswu")
		k.beam(Vector3(3.66, 1.86, 0), Vector3(3.66, 1.86, 0.26), 0.05, 0.05, "iron")
		k.lantern(Vector3(3.66, 1.83, 0.2))
		buttress(6.4, 7.0, 0, F, 0.24, false, "r")
		corner(0, 1, 0, F)
		odd_stones(w, 0.3, F - 0.3, 5, list)
		soot(1.2, 0.72, 0.7, 0.6)
		soot(4.6, 0.66, 1.1, 0.5)
		k.pipe([Vector3(0.7, 0.02, 0.2), Vector3(0.7, F, 0.2)], 0.1, "copper"))
	side("s", 0, func(w: float) -> void:
		var list := [hole(1.25, 0.85, 0.6, 0.95, "lit")]
		stone_wall(w, 0, F, HALL, HALL_FOOT, list)
		buttress(0.0, 0.54, 0, F, 0.24, false, "l")
		soot(1.25, 0.72, 0.7, 0.6))
	side("e", 0, func(w: float) -> void: stone_wall(w, 0, F, SHADE, []))
	side("n", 0, func(w: float) -> void: stone_wall(w, 0, F, SHADE, []))


func upper(i: int, front: Array, flank: Array, tiles: Array, tower: String, tower_tiles: Array) -> void:
	side("w", i, func(w: float) -> void:
		bays(w, F, tiles, front, "l")
		k.pipe([Vector3(0.7 + jut(i), 0, 0.2), Vector3(0.7 + jut(i), F, 0.2)] if jut(i) - jut(i - 1) < 0.02 else [Vector3(0.7 + jut(i), -0.1, 0.02), Vector3(0.7 + jut(i), 0.12, 0.2), Vector3(0.7 + jut(i), F, 0.2)], 0.1, "copper"))
	side("s", i, func(w: float) -> void: bays(w, F, tiles, flank, "r"))
	for s in "en": side(s, i, func(w: float) -> void: k.sheet(w, 0, F, BRICKS))
	if tower != "": turret_floor(middle(), R, i * F, (i + 1) * F, tower_tiles, tower + "---")


## The turret's axis.
func middle() -> Vector3: return Vector3(-0.45, 0, deep + 0.45)


func floor_1() -> void:
	upper(1, [["\\", 0.9], ["L", 1.7, 1.55, 1.15, 0.8], ["X", 1.1], ["W", 1.3, 0.8, 1.2], [".", 1.7]], [[".", 1.5], ["D", 1.2], ["W", 1.2], ["X", 1.0], ["W", 1.2]], BRICK_LIGHT, "", [])
	# Stepped stones carry the turret.
	var rows := [[3.1, 0.3]]
	for q in [0.55, 0.8, 1.03, 1.22, 1.38]:
		rows.append([rows[-1][0] + 0.1, q])
		rows.append([rows[-1][0] + 0.28, q])
	rings(middle(), rows.map(func(r: Array) -> Array: return [r[0], r[1], 0.0]), TRIM)


func floor_2() -> void:
	upper(2, [["W", 1.1], ["K", 0.9], ["L", 1.2, 0.8, 1.25], ["W", 1.2], [".", 1.3]], [[".", 1.4], ["L", 1.1], ["\\", 0.9], ["W", 1.1], ["W", 1.1]], BRICKS, "WDXWL", PLASTER)


func floor_3() -> void:
	upper(3, [["X", 1.0], ["D", 1.6, 1.4, 1.05], ["/", 0.8], ["W", 1.1], [".", 1.3]], [[".", 1.4], ["B", 1.1], ["W", 1.1], ["X", 1.0], ["L", 1.1]], BRICKS, "XWWXD", BRICKS)


func floor_4() -> void:
	upper(4, [["W", 1.1], ["L", 1.2], ["\\", 0.8], ["B", 1.2], [".", 1.2]], [[".", 1.4], ["W", 1.1], ["K", 0.9], ["L", 1.2], ["W", 1.1]], BRICKS, "WXLWX", PLASTER)
	side("s", 4, func(w: float) -> void: washing(w * 0.55, 1.0))


func floor_5() -> void:
	upper(5, [["O", 1.0], ["W", 1.1], ["O", 1.0], ["L", 1.2], [".", 1.2]], [[".", 1.4], ["D", 1.1], ["O", 1.0], ["W", 1.1], ["O", 1.0]], PLASTER, "LWXDW", BRICKS)


func roof() -> void:
	var b := box_of(5)
	var long: float = b[2] - b[0]
	var span: float = b[3] - b[1]
	under(Transform3D(Basis.IDENTITY, Vector3(b[0], EAVES, b[1])), func() -> void:
		steep_roof(long, span, RISE, SLATE, 0.35, 0.22)
		dormers(1.7, long - 1.8, span, RISE, [2, 2], SLATE, 2)
		chimney(Vector3(4.9, 2.6, 5.2), 3.6, 0.85)
		chimney(Vector3(3.0, 3.4, 1.9), 3.0, 0.75, Vector3(-0.1, 0, 0.06), 1))
	at_wall(Vector3(b[0], EAVES, b[1]), "w", func() -> void: gable(span, RISE, [PLASTER, CLAPBOARD], false, false, 1))
	at_wall(Vector3(b[2], EAVES, b[3]), "e", func() -> void: gable(span, RISE, [BOARDS], true))
	# The turret's drum goes on past the eaves, under a bent spire.
	var c := middle()
	turret_floor(c, R, EAVES, EAVES + 0.95, PLASTER, "....." + "...")
	rings(c, [[15.85, R + 0.4, 0.0], [16.5, R + 0.06, 0.0], [17.9, 0.82, 0.03], [19.4, 0.44, 0.1], [21.0, 0.05, 0.22]], SLATE, Vector3(-0.6, 0, 0.5))
	for i in 8:
		var a := c + Vector3(cos(TAU * (i + 0.5) / 8), 0, sin(TAU * (i + 0.5) / 8)) * (R + 0.4) + UP * 15.85
		var d := c + Vector3(cos(TAU * (i + 1.5) / 8), 0, sin(TAU * (i + 1.5) / 8)) * (R + 0.4) + UP * 15.85
		k.fan([a, d, c + UP * 15.85], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.DOWN, "dark")
	k.beam(c + Vector3(-0.13, 20.9, 0.11), c + Vector3(-0.16, 21.7, 0.13), 0.05, 0.05, "iron")


const CLAPBOARD := ["boards_ab"]
