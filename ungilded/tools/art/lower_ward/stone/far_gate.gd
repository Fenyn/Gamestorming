extends "res://tools/art/lower_ward/stone/gate_parts.gd"
## The gate to the wards above, made to be seen from far off and never reached. Two round towers and a deep arch.
## The middle of the arch is at x 0, the road at y 0, the wall's face at z 0.

const WEST := Vector3(-2.8, 0, -0.5)
const EAST := Vector3(2.8, 0, -0.5)
const R := 1.35
## The city wall on both sides: how far it runs from the middle, its face, its walk and its thickness.
const WALL_END := 15.0
const WALL_Z := -0.75
const WALK := 8.4
const THICK := 1.4


func body() -> void:
	slab_row(-2.4, 2.4, 0.17, 1.6, 0.98, 0.17)
	slab_row(-2.4, 2.4, 0.34, 1.0, -2.0, 0.17)
	under(Transform3D(Basis.IDENTITY, Vector3(0, 0.34, 0)), arch_wall)
	tower(WEST, R)
	tower(EAST, R)
	for s in [-1, 1]: city_wall(minf(s * 3.0, s * WALL_END), maxf(s * 3.0, s * WALL_END), s)


func arch_wall() -> void:
	var line := round_line(2.7, 5.2)
	pierced(-2.6, 2.6, -0.4, 8.6, 0, line, PALE)
	for s in [-1, 1]: k.surf(Vector3(0, 0, 0.012), RIGHT, Vector3.DOWN, box(s * 1.9 - 0.4, s * 1.9 + 0.4, -0.4, 1.7), OUT, FOUL)
	# Two rings of wedge stones, the inner one gilded.
	wedges(0, line, 13, 0.55, 0.1, EDGE)
	var foot: float = line[1].y
	for s in [-1, 1]: jamb(s * line[-1].x, s, stack(foot), EDGE)
	roll(0, line, 0.04, 0.13, GOLD, foot)
	reveal(0, line, 0.0, -0.9, ["sootstone"])
	# The doors fill the arch to its crown.
	doors(line, -0.85)
	# The guards' gallery on its brackets.
	for i in 5:
		var x := -1.7 + i * 0.85
		k.block(Vector3(x - 0.16, 6.0, 0), Vector3(x + 0.16, 6.3, 0.35), EDGE, "eswud")
		k.block(Vector3(x - 0.16, 6.3, 0), Vector3(x + 0.16, 6.65, 0.7), EDGE, "eswud")
	k.block(Vector3(-2.3, 6.65, 0), Vector3(2.3, 6.9, 0.85), EDGE, "sud")
	k.block(Vector3(-2.3, 6.9, 0), Vector3(2.3, 7.05, 0.9), GOLD, "sud")
	k.block(Vector3(-2.3, 7.05, 0.55), Vector3(2.3, 7.8, 0.8), PALE, "nsu", EDGE)
	for i in 3: k.block(Vector3(-1.75 + i * 1.4, 7.05, -0.02), Vector3(-1.05 + i * 1.4, 8.2, 0.02), ["dark"], "s")
	for x in [-1.4, -0.3, 0.9]: smut(x, 6.65, 1.4, 1.2, 0.03)
	k.block(Vector3(-2.3, 8.6, -0.4), Vector3(2.3, 8.95, 0.25), EDGE, "sud")
	merlons(-2.2, 2.2, 8.95, 0.25)


## The city wall from a tower outwards. The towers' two mouldings run on along it, and it stands on the same sooty foot.
func city_wall(x0: float, x1: float, s: int) -> void:
	var at := Vector3(0, 0, WALL_Z)
	k.surf(at, RIGHT, Vector3.DOWN, box(x0, x1, 2.3, 6.2), OUT, PALE)
	k.surf(at, RIGHT, Vector3.DOWN, box(x0, x1, 6.2, WALK), OUT, GRIME)
	k.surf(at, RIGHT, Vector3.DOWN, box(x0, x1, 1.0, 2.3), OUT, FOUL)
	k.block(Vector3(x0, -4.0, WALL_Z), Vector3(x1, 0.9, WALL_Z + 0.3), FOUL, "s")
	k.patch(Vector3(x0, 1.1, WALL_Z), Vector3(x1, 1.1, WALL_Z), Vector3(x1, 0.9, WALL_Z + 0.3), Vector3(x0, 0.9, WALL_Z + 0.3), Vector3(0, 1, 1), FOUL)
	for h in [[5.0, 5.35, 0.14], [6.2, 6.5, 0.14], [WALK, WALK + 0.28, 0.3]]: k.block(Vector3(x0, h[0], WALL_Z), Vector3(x1, h[1], WALL_Z + h[2]), EDGE, "sud")
	k.block(Vector3(x0, WALK + 0.28, WALL_Z - THICK), Vector3(x1, WALK + 0.3, WALL_Z), ["step_a"], "u")
	k.block(Vector3(x0, WALK + 0.28, WALL_Z - 0.15), Vector3(x1, WALK + 0.75, WALL_Z + 0.25), PALE, "nsu")
	merlons(x0, x1, WALK + 0.75, WALL_Z + 0.25)
	for i in 3: wall_pier(s * (6.6 + i * 3.6))
	for i in 9:
		var x := s * (3.9 + i * 1.25)
		smut(x, [WALK, 5.0][i % 2], 1.3, [2.0, 1.4][i % 2], WALL_Z + 0.03)


func wall_pier(x: float) -> void:
	k.block(Vector3(x - 0.5, -4.0, WALL_Z), Vector3(x + 0.5, 2.3, WALL_Z + 0.85), FOUL, "esw")
	k.block(Vector3(x - 0.5, 2.3, WALL_Z), Vector3(x + 0.5, 6.6, WALL_Z + 0.85), PALE, "esw")
	k.patch(Vector3(x - 0.56, 7.4, WALL_Z), Vector3(x + 0.56, 7.4, WALL_Z), Vector3(x + 0.56, 6.55, WALL_Z + 0.95), Vector3(x - 0.56, 6.55, WALL_Z + 0.95), Vector3(0, 1, 1), EDGE)
	for e in [-1, 1]: k.fan([Vector3(x + e * 0.5, 6.6, WALL_Z), Vector3(x + e * 0.5, 6.6, WALL_Z + 0.85), Vector3(x + e * 0.5, 7.35, WALL_Z)], [Vector2(0, 40), Vector2(54, 40), Vector2(0, 0)], Vector3(e, 0, 0), "pale_a")


## Two leaves of bronze plates. Plates that the round head cuts are cut with it.
func doors(line: Array, z: float) -> void:
	var w: float = line[-1].x
	k.fan(line.map(func(q: Vector2) -> Vector3: return p3(0, q, z)), line.map(func(q: Vector2) -> Vector2: return Vector2(q.x + w, 5.2 - q.y) * 11), OUT, "bronze")
	for i in 6:
		var y := 0.12 + i * 0.86
		k.block(Vector3(-half(line, y + 0.1), y, z), Vector3(half(line, y + 0.1), y + 0.1, z + 0.07), GOLD if i in [2, 4] else BRONZE, "sud")
	for s in [-1, 1]:
		for x in [0.5, 0.95]:
			var top := 0.0
			while top < 5.2 and half(line, top) > x: top += 0.05
			k.block(Vector3(s * x - 0.045, 0, z), Vector3(s * x + 0.045, top, z + 0.06), BRONZE, "ews")
	k.block(Vector3(-0.08, 0.04, z), Vector3(0.08, 5.15, z + 0.12), PLATE, "ews")


func half(line: Array, y: float) -> float:
	var out := 0.0
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		if (a.y - y) * (b.y - y) <= 0.0 and a.y != b.y: out = maxf(out, absf(lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))))
	return out


func stack(h: float) -> Array:
	var out := []
	var n := roundi(h / 0.55)
	for i in n: out.append([0.66 if i % 2 else 0.42, h / n, 0.1])
	return out


func tower(c: Vector3, r: float) -> void:
	drum(c, -0.5, 0.7, r + 0.35, r + 0.35, FOUL)
	drum(c, 0.7, 1.3, r + 0.35, r + 0.05, FOUL)
	drum(c, 1.2, 2.3, r, r, FOUL)
	drum(c, 2.3, 6.2, r, r, PALE)
	hoop(c, 5.0, 5.35, r + 0.16, EDGE)
	hoop(c, 6.2, 6.5, r + 0.16, EDGE)
	hoop(c, 6.5, 6.65, r + 0.12, GOLD)
	drum(c, 6.2, 9.0, r, r, GRIME)
	drum(c, 9.0, 9.7, r, r + 0.4, EDGE)
	hoop(c, 9.7, 9.9, r + 0.45, GOLD)
	drum(c, 9.9, 10.5, r + 0.4, r + 0.4, PALE)
	for i in 10:
		under(Transform3D(Basis(UP, TAU * i / 10), c), func() -> void: k.block(Vector3(-0.34, 10.5, r), Vector3(0.34, 11.1, r + 0.4), PALE, "neswu"))
	drum(c, 10.6, 12.9, r + 0.1, 0.02, ["foul_a"], 16)
	k.collar(c + UP * 13.0, UP, 0.16, 0.3, "goldplate", 6)
	for q in [[0.15, 3.4], [-0.35, 7.8], [0.45, 7.8]]: slit(c, r, q[0], q[1])
	for i in 7:
		var a := -0.9 + i * 0.3
		face(c, r, a, func() -> void: smut(0, [5.0, 9.0][i % 2], 1.2, [1.3, 2.2][i % 2], 0.03))


func face(c: Vector3, r: float, a: float, what: Callable) -> void: under(Transform3D(Basis(UP, a), c + Vector3(sin(a), 0, cos(a)) * r), what)


func slit(c: Vector3, r: float, a: float, y: float) -> void:
	face(c, r, a, func() -> void:
		k.block(Vector3(-0.24, y - 0.15, -0.05), Vector3(0.24, y + 1.4, 0.06), EDGE, "eswud")
		k.picture(Vector3(-0.09, y + 1.25, 0.07), RIGHT * 0.18, Vector3.DOWN * 1.2, "dark"))


func dress() -> void:
	face(WEST, R, 0.55, func() -> void: great_lantern(Vector3(0, 4.3, 0), OUT, 0.6, 1.7))
	face(EAST, R, -0.6, func() -> void: great_lantern(Vector3(0, 4.3, 0), OUT, 0.6, 1.7))
	for s in [-1, 1]: brazier(Vector3(s * 2.0, 0.0, 2.0), 1.25)
	# One plain cloth in the middle, clear of both towers.
	banner(Vector3(0, 8.75, 1.24), OUT, 1.0, 3.0)
