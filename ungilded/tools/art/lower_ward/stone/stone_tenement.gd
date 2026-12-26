extends "res://tools/art/lower_ward/stone/house.gd"
## House R: 6 x 6 m, four stone floors under one of timber, eaves at 12.5 m, ridge at 17 m running east and west between stepped gables.
## A background house: its marks are the arched gate on the south side and the boarded closet hung on the east side.

const EAVES := 12.5
const RISE := 4.5
## The middle of both gates.
const GATE := 3.0


func _init() -> void:
	wide = 6.0
	deep = 6.0
	juts = [0.0, 0.0, 0.0, 0.0, 0.35]
	jut_sides = "sen"


func ground() -> void:
	side("s", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [], [way_hole(GATE, 1.9, 2.05), hole(1.35, 0.8, 0.5, 1.05, "lit", true)])
		tan_gate()
		piers(w, 0.0, F)
		k.pipe([Vector3(0.85, 0.02, 0.18), Vector3(0.85, F, 0.18)], 0.12, "iron"))
	side("n", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[4.95, 0.95, 0.5, 0.75, 0]], [hole(GATE, 0.0, 1.9, 2.05, "gate", true), hole(1.35, 0.8, 0.5, 1.05, "dark", true)])
		timber(Vector2(3.0, 0), Vector2(3.0, 2.0), 0.07, -0.12, "iron")
		for y in [0.4, 1.25]: timber(Vector2(2.08, y), Vector2(3.92, y), 0.09, -0.13, "iron")
		k.block(Vector3(1.95, 0, -0.17), Vector3(4.05, 0.08, 0.2), TRIM, "eswu")
		hung(4.35, 1.75)
		piers(w, 0.0, F)
		k.pipe([Vector3(0.85, 0.02, 0.18), Vector3(0.85, F, 0.18)], 0.12, "iron"))
	side("e", 0, func(w: float) -> void:
		stone_floor(w, F, HALL, HALL_FOOT, [[1.7, 0.85, 0.85, 1.05, 1], [4.4, 0.95, 0.6, 0.9, 0]])
		piers(w, 0.0, F))
	side("w", 0, func(w: float) -> void: stone_wall(w, 0, F, SHADE, []))


## The south gate stands open on the bank. The arch is the old one; the brick beside it closes a window that is no longer used.
func tan_gate() -> void:
	var line := Kit.arch(1.9, 2.05, 10)
	var a := GATE - 0.95
	var b := GATE + 0.95
	way(GATE, line, HALL, KING)
	wedges(GATE, line, 11, 0.25, 0.08, KING)
	jamb(a, -1, [[0.22, 0.42, 0.08], [0.24, 0.34, 0.08], [0.2, 0.34, 0.08]])
	jamb(b, 1, [[0.42, 0.42, 0.08], [0.26, 0.34, 0.08], [0.38, 0.34, 0.08]])
	k.block(Vector3(4.72, 1.0, 0), Vector3(5.2, 1.78, 0.02), BRICKS, "eswu")
	room(1.05, 4.2, 2.0, 2.3, 0.07, SHADE, ["trim_dark"])
	# One leaf back against the wall, the other pushed in.
	leaf(GATE, line, 1, -175.0, 0.07, 0.1, [0.5, 1.3])
	leaf(GATE, line, -1, 78.0, 0.07, -0.13, [0.5, 1.3])
	# The scraping beam: half a log on two legs, a skin over its high end, lit by the lamp above it.
	k.beam(Vector3(2.0, 0.3, -0.85), Vector3(3.05, 0.92, -0.75), 0.36, 0.14, "beam")
	for q in [[Vector3(2.93, 0.07, -0.95), Vector3(2.9, 0.82, -0.8)], [Vector3(3.0, 0.07, -0.55), Vector3(2.9, 0.82, -0.72)]]: k.beam(q[0], q[1], 0.09, 0.09, "beam_dark")
	under(Transform3D(Basis(OUT, atan2(0.62, 1.05)), Vector3(2.5, 0.68, -0.8)), func() -> void:
		k.picture(Vector3(-0.42, 0.0, -0.24), RIGHT * 0.9, OUT * 0.48, "skin")
		k.picture(Vector3(-0.42, 0.0, 0.24), RIGHT * 0.9, Vector3(0, -0.34, 0.05), "skin"))
	k.beam(Vector3(1.05, 1.62, -1.35), Vector3(4.2, 1.62, -1.35), 0.07, 0.07, "beam")
	for h in [[1.12, 0.62, 1.2], [1.8, 0.66, 1.3], [2.52, 0.6, 1.12], [3.18, 0.64, 1.25]]: hung_hide(Vector3(h[0], 1.64, -1.35), h[1], h[2])
	k.beam(Vector3(2.62, 2.3, -0.5), Vector3(2.62, 1.66, -0.5), 0.03, 0.03, "iron", OUT, "soude")
	k.lantern(Vector3(2.62, 1.66, -0.5))
	# The sill is hollowed and always wet. What runs off it goes down to the drain, west along the bank.
	for s in [[a, GATE - 0.3, 0.0, 0.24], [GATE - 0.29, GATE + 0.34, 0.03, 0.27], [GATE + 0.35, b, 0.0, 0.23]]: k.block(Vector3(s[0], 0, -REVEAL), Vector3(s[1], 0.09 - s[2], s[3]), KING, "eswu")
	for i in 4: k.picture(Vector3(GATE - 0.42 + i * 0.17, 0.095 - (0.028 if i > 0 else 0.0), -REVEAL), RIGHT * 0.2, OUT * 0.5, "soot_%d" % (1 + i % 3))
	for i in 5: k.picture(Vector3(GATE - 0.45 + i * 0.16, 0.02 + i * 0.001, 0.25), RIGHT * 0.26, OUT * [0.7, 1.0, 1.15, 0.85, 0.6][i] + Vector3.LEFT * 0.3, "soot_%d" % (1 + i % 3))


## The corners' piers, a cap on the third floor's.
func piers(w: float, y0: float, y1: float, cap := false) -> void:
	buttress(0.0, 0.5, y0, y1, 0.25, cap, "l")
	buttress(w - 0.5, w, y0, y1, 0.25, cap, "r")


func stone_storey(i: int, south: Array, east: Array, last := false) -> void:
	for s in "sn": side(s, i, func(w: float) -> void:
		stone_floor(w, F, HALL, [], south)
		piers(w, 0.0, F if not last else 1.5, last)
		k.pipe([Vector3(0.85, 0, 0.18), Vector3(0.85, F, 0.18)], 0.12, "iron"))
	side("e", i, func(w: float) -> void:
		stone_floor(w, F, HALL, [], east)
		piers(w, 0.0, F if not last else 1.5, last))
	side("w", i, func(w: float) -> void: stone_wall(w, 0, F, SHADE, []))


func floor_1() -> void: stone_storey(1, [[2.0, 0.7, 0.8, 1.1, 2], [4.3, 0.7, 0.6, 1.0, 0]], [[1.5, 0.7, 0.6, 1.0, 0], [4.2, 0.7, 0.8, 1.1, 1]])


func floor_2() -> void: stone_storey(2, [[1.8, 0.7, 0.6, 1.0, 0], [3.9, 0.7, 0.75, 1.1, 1]], [[1.6, 0.7, 0.75, 1.1, 0], [4.4, 0.7, 0.55, 0.9, 2]])


func floor_3() -> void:
	stone_storey(3, [[2.1, 0.7, 0.75, 1.1, 0], [4.4, 0.7, 0.6, 1.0, 0]], [[0.95, 0.7, 0.5, 0.9, 0], [5.0, 0.7, 0.5, 0.9, 0]], true)
	side("e", 3, func(_w: float) -> void:
		k.block(Vector3(2.0, 0.35, 0), Vector3(4.1, 1.95, 0.65), ["boards_ab"], "eswd")
		for x in [2.05, 4.05]: k.beam(Vector3(x, 0.35, 0.65), Vector3(x, 1.95, 0.65), 0.13, 0.08, "beam", OUT, "sou")
		for x in [2.4, 3.7]: k.beam(Vector3(x, -0.35, 0.02), Vector3(x, 0.32, 0.55), 0.14, 0.14, "beam", UP, "sod")
		casement(Vector2(3.05, 0.75), 0.7, 0.85, 1, 0.67)
		k.patch(Vector3(1.85, 2.25, 0), Vector3(4.25, 2.25, 0), Vector3(4.25, 1.95, 0.82), Vector3(1.85, 1.95, 0.82), Vector3(0, 1, 0.3), TIN))


func floor_4() -> void:
	for s in "sn": side(s, 4, func(w: float) -> void: bays(w, F, PLASTER, [["L", 1.2, 0.85, 1.15], ["X", 1.0], ["W", 1.1, 0.7, 1.1], ["/", 0.9], ["W", 1.1, 0.7, 1.1]]))
	side("e", 4, func(w: float) -> void: bays(w, F, PLASTER, [["W", 1.1], ["X", 1.0], ["B", 1.3, 0.8, 1.05], ["\\", 0.9], ["D", 1.1]]))
	side("w", 4, func(w: float) -> void: k.sheet(w, 0, F, PLASTER))


func roof() -> void:
	var b := box_of(4)
	var long: float = b[2] - b[0]
	var span: float = b[3] - b[1]
	under(Transform3D(Basis.IDENTITY, Vector3(b[0], EAVES, b[1])), func() -> void:
		under(Transform3D(Basis.IDENTITY, Vector3(0.3, 0, 0)), func() -> void: steep_roof(long - 0.6, span, RISE, SLATE, 0.0, 0.12))
		dormers(1.2, long - 2.2, span, RISE, [2, 1], SLATE, 1)
		chimney(Vector3(1.4, 2.4, 2.0), 3.6, 0.8)
		chimney(Vector3(5.0, 2.0, 5.0), 3.2, 0.75, Vector3(-0.08, 0, 0.04), 1))
	at_wall(Vector3(b[2], EAVES, b[3]), "e", func() -> void:
		stepped_gable(span, RISE, HALL)
		for s in [-1, 1]: casement(Vector2(span / 2 + s * 0.8, 0.6), 0.6, 0.95, 0)
		casement(Vector2(span / 2, 2.3), 0.5, 0.75, 2))
	at_wall(Vector3(b[0], EAVES, b[1]), "w", func() -> void: stepped_gable(span, RISE, SHADE))
