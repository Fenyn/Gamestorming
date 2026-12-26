extends "res://tools/art/lower_ward/stone/house.gd"
## House F, the Cleric's house: 7 x 7 m, eaves at 7.5 m, ridge at 12.5 m running east and west. Its front is the west side.
## The wall right of the door stays bare for the sick pallet, from 3.8 to 6.8 m.

const EAVES := 7.5
const RISE := 5.0


func _init() -> void:
	wide = 7.0
	deep = 7.0


func ground() -> void:
	side("w", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[1.15, 0.8, 0.82, 1.1, 1, true]], [hole(2.85, 0.0, 0.95, 1.85, "door")])
		for s in [-1, 1]: k.beam(Vector3(2.85 + s * 0.56, 0, 0.04), Vector3(2.85 + s * 0.56, 1.9, 0.04), 0.15, 0.12, "beam", OUT, "sou")
		lean_to(2.15, 3.55, 2.05, 0.3, 0.3, SLATE)
		k.block(Vector3(2.2, 0, -0.17), Vector3(3.5, 0.1, 0.28), TRIM, "eswu")
		hung(3.72, 1.8)
		for x in [0.0, w]: corner(x, 1 if x < 1 else -1, 0, F))
	side("s", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[1.7, 0.8, 0.82, 1.1, 1, true], [5.4, 0.85, 0.75, 1.0, 0, true]])
		hung(3.4, 1.8)
		for x in [0.0, w]: corner(x, 1 if x < 1 else -1, 0, F))
	side("e", 0, func(w: float) -> void:
		stone_floor(w, F, SHADE, HALL_FOOT, [[3.4, 0.9, 0.7, 0.95, 0]])
		corner(0, 1, 0, F))
	side("n", 0, func(w: float) -> void: stone_wall(w, 0, F, SHADE, []))


func floor_1() -> void:
	side("w", 1, func(w: float) -> void:
		stone_floor(w, F, HALL, [], [[1.0, 0.75, 0.75, 1.1, 0, true], [6.0, 0.8, 0.5, 0.85, 0]])
		oriel(3.3, 0.6, 1.9, 1.5, 0.55, [1, 1, 1])
		both_corners(w, F - 0.2)
		course(w, F))
	side("s", 1, func(w: float) -> void:
		stone_floor(w, F, HALL, [], [[4.6, 0.75, 0.75, 1.1, 0, true], [6.2, 0.75, 0.6, 1.0, 2]])
		oriel(2.1, 0.6, 1.9, 1.5, 0.55, [0, 1, 0])
		both_corners(w, F - 0.2)
		course(w, F))
	side("e", 1, func(w: float) -> void:
		stone_floor(w, F, SHADE, [], [[2.4, 0.8, 0.7, 1.0, 0], [4.8, 0.8, 0.7, 1.0, 0]])
		course(w, F))
	side("n", 1, func(w: float) -> void: stone_wall(w, 0, F, SHADE, []))


func both_corners(w: float, h: float) -> void:
	corner(0, 1, 0, h)
	corner(w, -1, 0, h)


func floor_2() -> void:
	side("w", 2, func(w: float) -> void:
		stone_floor(w, F, HALL, [], [[1.0, 0.7, 0.55, 0.9, 0, true], [2.75, 0.65, 0.95, 1.15, 1, true], [5.4, 0.65, 0.8, 1.1, 0, true]])
		both_corners(w, F))
	side("s", 2, func(w: float) -> void:
		stone_floor(w, F, HALL, [], [[1.3, 0.65, 0.8, 1.1, 0, true], [3.5, 0.65, 0.8, 1.1, 1, true], [5.7, 0.7, 0.6, 0.95, 0, true]])
		both_corners(w, F))
	side("e", 2, func(w: float) -> void: stone_floor(w, F, SHADE, [], [[2.0, 0.7, 0.7, 1.0, 0], [5.0, 0.7, 0.7, 1.0, 2]]))
	side("n", 2, func(w: float) -> void: stone_wall(w, 0, F, SHADE, []))


func roof() -> void:
	under(Transform3D(Basis.IDENTITY, Vector3(0, EAVES, 0)), func() -> void:
		steep_roof(wide, deep, RISE, SLATE, 0.35, 0.12)
		dormers(0.6, wide - 1.2, deep, RISE, [3, 2], SLATE, 1)
		chimney(Vector3(5.4, 2.6, 2.0), 3.4, 0.85, Vector3(0.05, 0, 0.03)))
	at_wall(Vector3(0, EAVES, 0), "w", func() -> void: gable(deep, RISE, [PLASTER_LIGHT, PLASTER_LIGHT], false, false, 1))
	at_wall(Vector3(wide, EAVES, deep), "e", func() -> void: gable(deep, RISE, [PLASTER, BOARDS], false, false, 0))
