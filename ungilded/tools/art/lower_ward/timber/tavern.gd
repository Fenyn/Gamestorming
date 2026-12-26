extends "timber_parts.gd"
## House A, the tavern, 10 by 12 m with its front to the street in the east. Two fronts under two steep gables, a corner turret and a big chimney.
## In building coordinates: x 0 to 10, z 0 to 12. The upper floors stand out up to 1.2 m over the street.

# The openings in the front, metres from the north end.
const DOOR_Z := 2.7
const DOOR_W := 1.4
const DOOR_H := 1.75
const WIN_0 := 4.2
const WIN_1 := 7.2
const WIN_SILL := 0.7
const WIN_TOP := 2.4
const SPLIT := 4.0
const X1 := 10.55
const X2 := 10.75
const X3 := 10.95
const X4 := 11.05
const TURRET := Vector3(9.94, 0, 11.75)
const TURRET_R := 1.36


## Everything above the first floor leans to the south, three degrees.
func leaning(body: Callable) -> void:
	under(Transform3D(Basis(RIGHT, Vector3(0, 1, 0.052), OUT), Vector3(0, 0, -0.26)), body)


func east(x: float, y: float, z: float, body: Callable) -> void:
	at_wall(Vector3(x, y, z), "e", body)


func ground() -> void:
	on_stone = true
	at_wall(Vector3(0, 0, 12), "s", func() -> void:
		k.sheet(10, 0, 2.5, STONE, STONE_FOOT)
		k.block(Vector3(0, 0, 0), Vector3(10.1, 0.34, 0.12), STONE_FOOT, "su", ["stone_b"])
		for x in [1.9, 5.6]: casement(Vector2(x, 1.05), 0.8, 0.95, 0, 0.03)
		casement(Vector2(3.9, 1.05), 0.8, 0.95, 2, 0.03)
		for x in [2.6, 7.4]: soot(x, 2.5, 0.9, 1.7, 0.02)
		pillar(0.0, 0.7, 2.5)
		pillar(9.35, 10.0, 2.5))
	at_wall(Vector3(0, 0, 0), "w", func() -> void:
		k.sheet(12, 0, 2.5, STONE, STONE_FOOT)
		for x in [3.1, 8.2]: casement(Vector2(x, 1.2), 0.75, 0.8, 0, 0.03)
		pillar(5.6, 6.2, 2.5)
		pillar(11.4, 12.0, 2.5)
		for x in [1.6, 9.8]: soot(x, 2.5, 0.9, 1.9, 0.02))
	east(10, 0, 12, func() -> void: front())
	on_stone = false
	# The step at the door, worn hollow in the middle.
	var edge := [[1.75, 0.15], [2.2, 0.13], [2.7, 0.085], [3.2, 0.13], [3.65, 0.15]]
	for i in 4:
		var a: Array = edge[i]
		var b: Array = edge[i + 1]
		k.patch(Vector3(10, a[1] + 0.02, a[0]), Vector3(10, b[1] + 0.02, b[0]), Vector3(10.29, b[1], b[0]), Vector3(10.29, a[1], a[0]), UP, ["stone_pier"], Vector2(a[0], 0))
		k.patch(Vector3(10.29, b[1], b[0]), Vector3(10.29, a[1], a[0]), Vector3(10.29, 0, a[0]), Vector3(10.29, 0, b[0]), RIGHT, ["stone_c"], Vector2(4 - b[0], 0))
	for q in [[1.75, Vector3.FORWARD], [3.65, OUT]]: k.patch(Vector3(10, 0.17, q[0]), Vector3(10.29, 0.15, q[0]), Vector3(10.29, 0, q[0]), Vector3(10, 0, q[0]), q[1], ["stone_c"])


## The street front at eye height. In its frame x runs north from the south corner, so the door's middle is at 9.3.
func front() -> void:
	var door := 12 - DOOR_Z
	var a := 12 - WIN_1
	var b := 12 - WIN_0
	k.sheet(a, 0, 2.5, STONE, STONE_FOOT)
	k.sheet(b - a, 0, WIN_SILL, STONE, STONE_FOOT, 0, a)
	k.sheet(b - a, WIN_TOP, 2.5, ["stone_shade_ab"], [], 0, a)
	k.sheet(door - DOOR_W / 2 - b, 0, 2.5, STONE, STONE_FOOT, 0, b)
	k.sheet(12 - door - DOOR_W / 2, 0, 2.5, STONE, STONE_FOOT, 0, door + DOOR_W / 2)
	var line := Kit.arch(DOOR_W, DOOR_H)
	for i in range(1, line.size() - 2):
		var p: Vector2 = line[i]
		var q: Vector2 = line[i + 1]
		k.surf(Vector3(door, 0, 0), RIGHT, Vector3.DOWN, [Vector2(p.x, -2.5), Vector2(q.x, -2.5), Vector2(q.x, -q.y), Vector2(p.x, -p.y)], OUT, ["stone_c"])
	# A course that stands out along the foot, rough pillars, and the thick pier between the window and the door.
	k.block(Vector3(0, 0, 0), Vector3(b + 0.1, 0.34, 0.14), STONE_FOOT, "su", ["stone_b"])
	pillar(0.0, 0.75, 2.5)
	pillar(4.0, 4.68, 2.5)
	pillar(10.1, 10.75, 2.5)
	pillar(11.35, 12.0, 2.5)
	var y := 0.0
	for q in [[0.4, 0.3], [0.45, 0.24], [0.36, 0.29], [0.44, 0.22], [0.4, 0.28], [0.45, 0.24]]:
		k.block(Vector3(7.86, y + 0.012, -0.02), Vector3(8.54, y + q[0], q[1]), ["stone_pier"], "ewsu")
		y += q[0]
	surround(door)
	# A boarded-up opening and a patch of brick.
	k.sheet(1.0, 0.7, 1.75, DARK, [], 0.01, 2.2)
	for q in [[0.9, 0.04], [1.17, -0.07], [1.43, 0.05], [1.25, 0.62]]: timber(Vector2(2.0, q[0] - q[1]), Vector2(3.4, q[0] + q[1]), 0.22, 0.07, "beam")
	k.sheet(0.7, 0.85, 1.5, BRICK, [], 0.02, 1.0)
	for q in [[1.6, 0.9, 1.7], [3.6, 0.8, 1.5], [11.1, 0.7, 1.4]]: soot(q[0], 2.5, q[1], q[2], 0.03)
	soot(6.3, 0.62, 2.4, 0.6, 0.03)
	# The thick pipe comes down by the corner, and two thin ones run under the overhang.
	pipe_down()
	k.pipe([Vector3(0.9, 2.3, 0.2), Vector3(11.7, 2.3, 0.2)], 0.05, "copper", 3.6, 5)
	for x in [8.0, 11.62]: wall_lantern(Vector3(x, 1.75, 0.2))


## The stones round the door: each a wedge of its own, some longer than others, with a keystone.
func surround(x: float) -> void:
	var inner := Kit.arch(DOOR_W + 0.18, DOOR_H + 0.09, 7)
	var stones := [[inner[0], Vector2(inner[1].x, 0.55)], [Vector2(inner[1].x, 0.58), inner[1]]]
	for i in range(1, inner.size() - 2): stones.append([inner[i], inner[i + 1]])
	stones.append([inner[-2], Vector2(inner[-2].x, 0.58)])
	stones.append([Vector2(inner[-2].x, 0.55), inner[-1]])
	var mid := Vector2(0, DOOR_H - DOOR_W / 2)
	for i in stones.size():
		var a: Vector2 = stones[i][0]
		var b: Vector2 = stones[i][1]
		var key := i == stones.size() / 2
		var long: float = 0.4 if key else [0.32, 0.25][i % 2]
		var proud: float = 0.24 if key else [0.2, 0.15][i % 2]
		var out := func(q: Vector2) -> Vector2: return q + (Vector2(signf(q.x), 0) if q.y <= mid.y else (q - mid).normalized()) * long
		var p := [out.call(a), out.call(b), b, a].map(func(q: Vector2) -> Vector3: return Vector3(x + q.x, q.y, proud))
		var c: Vector3 = (p[0] + p[2]) / 2
		var tiles := ["stone_pier"] if i % 2 else ["stone_c"]
		k.patch(p[0], p[1], p[2], p[3], OUT, tiles)
		for e in 4:
			var u: Vector3 = p[e]
			var v: Vector3 = p[(e + 1) % 4]
			k.patch(u, v, v - OUT * proud, u - OUT * proud, (u + v) / 2 - c, ["stone_shade_a"])


## Rough blocks that stand out of a wall, between a and b along it.
func pillar(a: float, b: float, top: float) -> void:
	var y := 0.0
	while y < top - 0.05:
		var h := minf(k.rnd.randf_range(0.34, 0.5), top - y)
		if top - y - h < 0.2: h = top - y
		k.block(Vector3(a - k.rnd.randf_range(-0.04, 0.05), y + 0.012, 0), Vector3(b + k.rnd.randf_range(-0.05, 0.05), y + h, k.rnd.randf_range(0.07, 0.17)), [["stone_a", "stone_b", "stone_c"][k.rnd.randi() % 3]], "ewsu")
		y += h


func wall_lantern(p: Vector3) -> void:
	k.beam(Vector3(p.x, p.y + 0.06, 0), p + UP * 0.02, 0.035, 0.04, "iron", UP, "soud")
	k.lantern(p)


func pipe_down() -> void:
	# It goes up into the overhang and comes out of the first floor.
	k.pipe([Vector3(3.8, 0.0, 0.09), Vector3(3.8, 2.5, 0.09)], 0.16, "iron", 1.1, 8)


func floor_1() -> void:
	over_walk = true
	east(X1, 2.5, 12, func() -> void:
		for x in [2.6, 4.45, 8.2, 10.4, 11.75]: bracket(x, 0.55, 0.34, 1.15)
		k.surf(Vector3.ZERO, RIGHT, Vector3.FORWARD, [Vector2(0, 0), Vector2(12, 0), Vector2(12, 0.55), Vector2(0, 0.55)], Vector3.DOWN, DARK)
		# Boards behind the name board, and brick between crossed timbers on both sides of it.
		k.sheet(2.0, 0, 2.5, BOARDS)
		k.sheet(3.2, 0, 2.5, BRICK, [], 0, 2.0)
		k.sheet(2.9, 0, 2.5, BOARDS, [], 0, 5.2)
		k.sheet(3.9, 0, 2.5, BRICK, [], 0, 8.1)
		sagging(Vector2(0, 0.12), Vector2(12.06, 0.12), 0.05, 0.3, 0.12)
		for x in [2.0, 3.55, 5.2, 8.1, 9.0, 10.4]: timber(Vector2(x, 0.2), Vector2(x + k.rnd.randf_range(-0.08, 0.08), 2.5), 0.22)
		timber(Vector2(2.0, 0.95), Vector2(5.2, 0.9), 0.15, 0.045)
		timber(Vector2(8.1, 0.92), Vector2(12, 0.97), 0.15, 0.045)
		for q in [[2.1, 0.28, 3.45, 0.85], [2.1, 0.85, 3.45, 0.28], [3.65, 0.28, 5.1, 0.85], [3.65, 0.85, 5.1, 0.28], [8.2, 0.28, 8.95, 0.85], [9.1, 0.85, 10.3, 0.28], [9.1, 0.28, 10.3, 0.85],
				[10.5, 0.28, 11.8, 0.88], [10.5, 1.05, 11.8, 2.4], [10.5, 2.4, 11.8, 1.05], [8.2, 2.4, 8.92, 1.05]]: timber(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 0.17, 0.05)
		timber(Vector2(0, 2.42), Vector2(12, 2.42), 0.16, 0.07)
		post(12.0, 2.5, -1)
		for x in [2.78, 4.35]: arched(x, 1.0, 0.72, 1.28, "lit_arch_a" if x < 3 else "lit_arch_b")
		arched(9.7, 1.05, 0.72, 1.28, "lit_arch_b")
		for q in [[2.8, 1.0, 0.4, 0.8], [9.7, 1.05, 0.4, 0.8], [6.6, 2.5, 0.8, 1.2], [11.2, 2.5, 0.6, 1.2]]: soot(q[0], q[1], q[2], q[3])
		for x in [5.4, 7.15]:
			k.beam(Vector3(x, 1.86, 0), Vector3(x, 1.84, 0.95), 0.03, 0.04, "iron", UP, "soud")
			k.lantern(Vector3(x, 1.82, 0.92)))
	k.surf(Vector3(X1, 2.5, 0), Vector3.LEFT, Vector3.DOWN, [Vector2(0, -2.5), Vector2(0.6, -2.5), Vector2(0.6, 0), Vector2(0, 0)], Vector3.FORWARD, BOARDS)
	# The thick pipe: along the front, round the north corner, and a branch up the wall.
	east(10, 0, 12, func() -> void:
		k.pipe([Vector3(3.8, 2.94, 0.5), Vector3(3.8, 2.94, 0.74)], 0.16, "iron", 0.0, 8)
		k.pipe([Vector3(3.8, 2.94, 0.72), Vector3(12.25, 2.94, 0.72), Vector3(12.25, 2.94, -0.2)], 0.16, "iron", 1.7, 8)
		k.collar(Vector3(3.8, 2.94, 0.72), RIGHT, 0.23, 0.34, "iron", 8)
		k.pipe([Vector3(3.62, 2.94, 0.72), Vector3(3.62, 5.0, 0.72)], 0.12, "iron", 1.3))
	at_wall(Vector3(0, 2.5, 12.1), "s", func() -> void:
		k.surf(Vector3.ZERO, RIGHT, Vector3.FORWARD, [Vector2(0, 0), Vector2(10, 0), Vector2(10, 0.1), Vector2(0, 0.1)], Vector3.DOWN, DARK)
		for x in [0.3, 2.7, 5.2, 7.6]: bracket(x, 0.12, 0.26, 0.9)
		framed(9.0, 2.5, BOARDS, "/=.W.DX", "l"))
	at_wall(Vector3(-0.15, 2.5, 0), "w", func() -> void:
		k.surf(Vector3.ZERO, RIGHT, Vector3.FORWARD, [Vector2(0, 0), Vector2(12, 0), Vector2(12, 0.15), Vector2(0, 0.15)], Vector3.DOWN, DARK)
		jetty(12, 0.12, 4, 0.26, 0.8)
		plain_wall(12, 2.5, BOARDS, [2.0, 7.4], 1, "./.\\"))
	over_walk = false
	# The turret stands on a carved corbel, which stays close to the wall below 2.4 m.
	rings(TURRET, [[2.25, 0.2, 0.0], [2.42, 0.3, 0.0], [2.85, TURRET_R * 0.7, 0.0], [3.15, TURRET_R + 0.09, 0.0]], ["dark_boards_ab"])
	turret_floor(TURRET, TURRET_R, 3.1, 5.0, ["boards_a"], "L.X---WD")


func floor_2() -> void:
	east(X2, 5, 12, func() -> void:
		jetty(8, 0.2, 5, 0.32, 1.0, 1.7)
		framed(8, 2.5, PLASTER, ".\\D=KW/", "r"))
	east(X2 - 0.06, 5, SPLIT, func() -> void:
		jetty(4, 0.14, 3, 0.32, 1.0)
		framed(4, 2.5, CLAP, "W/D", "r"))
	side_strip(X2, 5.0, CLAP)
	leaning(func() -> void:
		at_wall(Vector3(0, 5, 12.2), "s", func() -> void:
			jetty(9, 0.1, 5, 0.28, 0.8)
			framed(9, 2.5, PLASTER, "KW=X.OW", "l"))
		at_wall(Vector3(-0.27, 5, 0), "w", func() -> void:
			plain_wall(12, 2.5, PLASTER, [1.7, 4.6, 10.4], -1, "..\\/")))
	# A closet hung on the south wall.
	shack(Vector3(3.1, 5.25, 12.2), Vector3(1.8, 1.75, 0.85), CLAP, 0, -1)
	for x in [3.3, 4.7]: k.beam(Vector3(x, 4.1, 12.1), Vector3(x, 5.25, 12.95), 0.15, 0.15, "beam", UP, "sod")
	east(10, 0, 12, func() -> void: k.pipe([Vector3(3.62, 5.0, 0.72), Vector3(3.62, 5.3, 0.95), Vector3(3.62, 7.5, 0.95)], 0.12, "iron", 1.6))
	turret_floor(TURRET, TURRET_R, 5.0, 7.5, ["plaster_a"], "DX.---.D")


func floor_3() -> void:
	leaning(func() -> void:
		east(X3, 7.5, 12, func() -> void:
			jetty(8, 0.2, 5, 0.32, 1.0, 1.7)
			framed(8, 2.5, PLASTER, "./DOB.W\\", "r"))
		east(X3 - 0.06, 7.5, SPLIT, func() -> void:
			jetty(4, 0.2, 3, 0.32, 1.0)
			framed(4, 2.5, PLASTER, "KDX", "r"))
		side_strip(X3, 7.5, PLASTER)
		at_wall(Vector3(0, 7.5, 12.28), "s", func() -> void:
			jetty(9, 0.08, 4, 0.28, 0.8)
			framed(9, 2.5, SOOTY, "W\\X=DK.", "l"))
		at_wall(Vector3(-0.35, 7.5, 0), "w", func() -> void:
			plain_wall(12, 2.5, SOOTY, [8.0, 10.6], 1, "/...")
			# The loft's window, 5 m from the north end.
			casement(Vector2(5.0, 0.85), 1.0, 1.25, 2, 0.13)))
	east(10, 0, 12, func() -> void: k.pipe([Vector3(3.62, 7.5, 0.95), Vector3(3.62, 7.7, 1.14), Vector3(3.62, 9.2, 1.14), Vector3(3.62, 9.4, 0.8)], 0.12, "iron", 1.3))
	turret_floor(TURRET, TURRET_R, 7.5, 10.0, ["boards_soot_a"], "WWW---WW")


## The short wall that shows past the neighbour's front at the north end.
func side_strip(x: float, y: float, tiles: Array) -> void:
	k.surf(Vector3(x, y, 0), Vector3.LEFT, Vector3.DOWN, [Vector2(0, -2.5), Vector2(1.0, -2.5), Vector2(1.0, 0), Vector2(0, 0)], Vector3.FORWARD, tiles)


func roof() -> void:
	leaning(func() -> void:
		east(X4, 10, 12.2, func() -> void:
			jetty(8.2, 0.1, 5, 0.32, 1.0, 1.8)
			gable(8.2, 6.0, [PLASTER, SOOTY, PLASTER], false, true, 2))
		east(X4 - 0.05, 10, SPLIT, func() -> void:
			jetty(4.1, 0.1, 3, 0.32, 1.0)
			gable(4.1, 4.1, [CLAP, SOOTY]))
		at_wall(Vector3(-0.35, 10, SPLIT), "w", func() -> void: gable(8.2, 6.0, [SOOTY, PLASTER, SOOTY], true))
		at_wall(Vector3(-0.35, 10, 0), "w", func() -> void: gable(4, 4.1, [CLAP], true))
		under(Transform3D(Basis.IDENTITY, Vector3(-0.35, 10, SPLIT)), func() -> void:
			steep_roof(11.4, 8.2, 6.08, SLATE, 0.3, 0.28, 2.3)
			dormers(2.7, 6.1, 8.2, 6.0, [3, 3], ["slate_ab"], 1)
			mend(8.2, 6.0, [[4.6, 0.42], [7.9, 0.62], [2.4, 0.2]]))
		under(Transform3D(Basis.IDENTITY, Vector3(-0.35, 10, 0)), func() -> void: steep_roof(11.35, 4.0, 4.18, SHINGLE, 0.36, 0.2))
		shack(Vector3(0.6, 10.3, 10.9), Vector3(2.3, 1.75, 1.6), CLAP, 0, 2)
		for x in [0.8, 2.6]: k.beam(Vector3(x, 8.6, 12.3), Vector3(x, 10.3, 12.45), 0.16, 0.16, "beam", UP, "sod")
		chimney(Vector3(8.2, 10.8, 4.4), 7.6, 1.75, Vector3(0.1, 0, -0.17), 3)
		chimney(Vector3(1.7, 12.6, 3.2), 3.8, 0.85, Vector3(-0.12, 0, 0)))
	turret_floor(TURRET, TURRET_R, 10.0, 11.2, ["dark_boards_a"], "...---.." )
	rings(TURRET, [[10.95, TURRET_R + 0.42, 0.0], [11.8, TURRET_R * 0.86, 0.3], [14.6, TURRET_R * 0.44, 1.4], [18.0, 0.04, 4.0]], SHINGLE, Vector3(0.1, 0, 0.06))
	rings(TURRET, [[10.99, TURRET_R - 0.05, 0.0], [10.95, TURRET_R + 0.42, 0.0]], ["dark_boards_a"], Vector3.ZERO, -99.0)
	k.beam(TURRET + Vector3(0.4, 17.8, 0.24), TURRET + Vector3(0.44, 18.7, 0.26), 0.05, 0.05, "iron", OUT, "soud")


## Boards nailed over holes in the slates of the slope that faces local +z. spots: along, and how far up from 0 to 1.
func mend(d: float, h: float, spots: Array) -> void:
	for s in spots:
		for i in 3:
			var up: float = s[1] + k.rnd.randf_range(-0.03, 0.03)
			var foot := Vector3(s[0] + i * 0.24, h * up, d - d / 2 * up)
			var way := Vector3(0, h, -d / 2).normalized()
			var n := Vector3(0, d / 2, h).normalized()
			k.beam(foot + n * 0.06, foot + n * 0.06 + way * k.rnd.randf_range(0.7, 0.95), 0.21, 0.04, "beam", n, "sou")


# ---------------------------------------------------------------- parts that can be taken off

## The lit window. Origin: the middle of its sill in the wall's outer face, front to +z.
func window() -> void:
	var w := WIN_1 - WIN_0
	var h := WIN_TOP - WIN_SILL
	k.picture(Vector3(-w / 2, h, -0.08), RIGHT * w, Vector3.DOWN * h, "tavern_glass", true)
	k.beam(Vector3(-w / 2 - 0.15, -0.1, 0.08), Vector3(w / 2 + 0.15, -0.1, 0.08), 0.32, 0.24, "beam", UP, "soude")
	k.beam(Vector3(-w / 2 - 0.15, h + 0.02, 0.04), Vector3(w / 2 + 0.15, h + 0.02, 0.04), 0.24, 0.2, "beam", UP, "soude")
	for s in [-1, 1]:
		k.beam(Vector3(s * (w / 2 - 0.03), 0, 0), Vector3(s * (w / 2 - 0.03), h, 0), 0.14, 0.22, "beam", OUT, "sou")
		k.beam(Vector3(s * (w / 2 - 0.05), h - 0.45, -0.02), Vector3(s * (w / 2 - 0.47), h, -0.02), 0.1, 0.1, "beam_dark", OUT, "sou")


## The arched door. Origin: the middle of its foot in the wall's outer face, front to +z.
func door() -> void:
	var line := Kit.arch(DOOR_W, DOOR_H)
	var z := -0.14
	k.surf(Vector3(0, 0, z), RIGHT, Vector3.DOWN, line.map(func(q: Vector2) -> Vector2: return q * Vector2(1, -1)), OUT, ["dark_boards_b"])
	for i in line.size() - 1:
		var a := Vector3(line[i].x, line[i].y, 0)
		var b := Vector3(line[i + 1].x, line[i + 1].y, 0)
		k.patch(a, b, b + Vector3(0, 0, z), a + Vector3(0, 0, z), Vector3(0, 0.9, 0) - (a + b) / 2, ["stone_a"])
	# The grey metal rim.
	var outer := Kit.arch(DOOR_W + 0.2, DOOR_H + 0.1)
	for i in line.size() - 1:
		var p := [outer[i], outer[i + 1], line[i + 1], line[i]].map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, 0.05))
		k.patch(p[0], p[1], p[2], p[3], OUT, ["rim"])
		k.patch(p[0], p[1], p[1] - OUT * 0.05, p[0] - OUT * 0.05, p[0] + p[1] - p[2] - p[3], ["rim"])
	# A tall pane on the left, a round one on the right, two straps and a ring.
	k.surf(Vector3(0, 0, z + 0.01), RIGHT, Vector3.DOWN, [Vector2(-0.52, -0.7), Vector2(-0.52, -1.3), Vector2(-0.3, -1.57), Vector2(-0.18, -1.6), Vector2(-0.18, -0.7)], OUT, DARK)
	glass(z + 0.02, [Vector2(-0.48, 0.74), Vector2(-0.48, 1.28), Vector2(-0.3, 1.51), Vector2(-0.22, 1.54), Vector2(-0.22, 0.74)])
	for q in [[0.215, false], [0.17, true]]:
		var ring := range(10).map(func(i: int) -> Vector2: return Vector2(0.24 + cos(TAU * i / 10) * q[0], 1.18 + sin(TAU * i / 10) * q[0]))
		if q[1]: glass(z + 0.02, ring)
		else: k.fan(ring.map(func(c: Vector2) -> Vector3: return Vector3(c.x, c.y, z + 0.01)), ring, OUT, "dark")
	for y in [0.25, 0.62]: k.strip(Vector3(-0.64, y, z + 0.015), Vector3(0.5, y, z + 0.015), UP, 0.08, OUT, "iron")
	k.block(Vector3(0.48, 0.8, z), Vector3(0.56, 0.9, z + 0.07), ["iron"], "eswu")


func glass(z: float, shape: Array) -> void:
	k.fan(shape.map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, z)), shape.map(func(q: Vector2) -> Vector2: return Vector2(fposmod(q.x + 0.5, 1.0) * 32, (1.0 - (q.y - 0.7) / 0.9) * 32)), OUT, "door_glass", true)


## The board without its words. Origin: the middle of its top edge, front to +z, brackets behind.
func board() -> void:
	var top := [[-1.5, -0.22], [-1.38, -0.05], [-0.62, -0.05], [-0.2, 0.03], [0.3, -0.03], [0.75, 0.05], [1.4, -0.08], [1.5, -0.25]]
	var low := [[-1.5, -0.66], [-1.35, -0.86], [-0.95, -0.9], [-0.2, -0.83], [0.2, -0.9], [0.95, -0.92], [1.38, -0.82], [1.5, -0.62]]
	var back := Vector3(0, 0, -0.09)
	for i in top.size() - 1:
		var a := Vector3(top[i][0], top[i][1], 0.07)
		var b := Vector3(top[i + 1][0], top[i + 1][1], 0.07)
		var c := Vector3(low[i + 1][0], low[i + 1][1], 0.07)
		var d := Vector3(low[i][0], low[i][1], 0.07)
		var uv := [a, b, c, d].map(func(v: Vector3) -> Vector2: return Vector2((v.x + 1.5) * 64, -v.y * 60))
		k.fan([a, b, c, d], uv, OUT, "sign")
		k.fan([a + back, b + back, c + back, d + back], uv, Vector3.FORWARD, "dark")
		k.beam(a - Vector3(0, 0.035, 0), b - Vector3(0, 0.035, 0), 0.09, 0.08, "edge", UP, "sou")
		k.beam(d + Vector3(0, 0.035, 0), c + Vector3(0, 0.035, 0), 0.09, 0.08, "edge", UP, "sod")
	for i in [0, top.size() - 1]: k.beam(Vector3(top[i][0] * 0.977, top[i][1], 0.07), Vector3(low[i][0] * 0.977, low[i][1], 0.07), 0.08, 0.09, "edge", OUT, "sou")
	for x in [-1.1, 1.1]:
		k.beam(Vector3(x, -0.1, -0.02), Vector3(x, 0.02, -0.42), 0.07, 0.07, "beam", UP, "soud")
		k.beam(Vector3(x, -0.8, -0.02), Vector3(x, -0.95, -0.4), 0.07, 0.07, "beam", UP, "soud")


## The words, on a clear plate that lies on the board.
func board_text() -> void:
	k.picture(Vector3(-1.44, -0.05, 0.085), RIGHT * 2.88, Vector3.DOWN * 0.81, "letters")


## Two mugs on a scrolled iron bracket. Origin: where the arm meets the wall; the arm runs to +x and the sign faces +z.
func sign_mugs() -> void:
	k.beam(Vector3(0, 0, 0), Vector3(1.45, 0, 0), 0.035, 0.04, "iron", UP, "soude")
	var last := Vector3.ZERO
	for i in 7:
		var a := lerpf(-PI * 0.5, PI * 1.1, i / 6.0)
		var r := lerpf(0.15, 0.05, i / 6.0)
		var p := Vector3(0.3 + cos(a) * r, -0.16 + sin(a) * r, 0)
		if i > 0: k.beam(last, p, 0.024, 0.024, "iron", OUT, "sou")
		last = p
	for x in [0.55, 1.3]: k.strip(Vector3(x, 0, 0), Vector3(x, -0.18, 0), RIGHT, 0.02, OUT, "iron")
	k.block(Vector3(0.42, -0.68, -0.025), Vector3(1.42, -0.12, 0.025), ["edge"], "ewud")
	k.picture(Vector3(0.42, -0.12, 0.026), RIGHT, Vector3.DOWN * 0.56, "mug")
	k.picture(Vector3(1.42, -0.12, -0.026), Vector3.LEFT, Vector3.DOWN * 0.56, "mug")
