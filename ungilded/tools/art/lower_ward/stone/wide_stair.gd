extends "res://tools/art/lower_ward/stone/stone_parts.gd"
## The wide stair up out of the ward: 4 m wide, 7 m long, 3.5 m up to the north, between two sloping parapets.
## Its origin is the north-west corner. The gate half way up is a piece of its own.

const WIDE := 4.0
const LONG := 7.0
const RISE := 3.5
const STEPS := 14
const TREAD := 0.4
const SIDE := 0.55
const PARAPET := 0.62


func body() -> void:
	for i in STEPS: step(i)
	k.surf(Vector3(SIDE, RISE, 0), RIGHT, OUT, [Vector2.ZERO, Vector2(WIDE - 2 * SIDE, 0), Vector2(WIDE - 2 * SIDE, LONG - TREAD * STEPS), Vector2(0, LONG - TREAD * STEPS)], UP, ["step"])
	for x in [0.0, WIDE - SIDE]: parapet(x)


## One step, trodden down in the middle, in three or four stones.
func step(i: int) -> void:
	var z := LONG - i * TREAD
	var y := RISE * (i + 1) / STEPS
	var low := RISE * i / STEPS
	var x := SIDE
	var end := WIDE - SIDE
	while x < end - 0.01:
		var e := minf(x + k.rnd.randf_range(0.7, 1.2), end)
		if end - e < 0.4: e = end
		var give := k.rnd.randf_range(-0.012, 0.012)
		var parts := 2
		for j in parts:
			var a := lerpf(x, e - 0.014, float(j) / parts)
			var b := lerpf(x, e - 0.014, float(j + 1) / parts)
			var ya := y + give - worn(a)
			var yb := y + give - worn(b)
			var t := Vector2(k.rnd.randf(), 0)
			k.patch(Vector3(a, ya + worn(a) * 0.7, z - TREAD - 0.03), Vector3(b, yb + worn(b) * 0.7, z - TREAD - 0.03), Vector3(b, yb, z), Vector3(a, ya, z), UP, ["step"], Vector2(t.x, 0.25))
			k.patch(Vector3(a, ya + 0.004, z - 0.07), Vector3(b, yb + 0.004, z - 0.07), Vector3(b, yb + 0.004, z), Vector3(a, ya + 0.004, z), UP, ["nose"], t)
			k.patch(Vector3(a, ya, z), Vector3(b, yb, z), Vector3(b, low - 0.06, z), Vector3(a, low - 0.06, z), OUT, ["riser"], t)
		x = e


func worn(x: float) -> float:
	var t := (x - WIDE / 2) / (WIDE / 2 - SIDE)
	return 0.06 * (1.0 - t * t)


func parapet(x: float) -> void:
	var run := STEPS * TREAD
	var line := [Vector2(0, 0), Vector2(0, PARAPET + 0.1), Vector2(run, RISE + PARAPET + 0.1), Vector2(LONG, RISE + PARAPET + 0.1), Vector2(LONG, 0)]
	for s in [["e", Vector3(x + SIDE, 0, LONG), 1.0], ["w", Vector3(x, 0, 0), -1.0]]:
		at_wall(s[1], s[0], func() -> void:
			k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, line.map(func(q: Vector2) -> Vector2: return Vector2(q.x if s[2] > 0 else LONG - q.x, -q.y)), OUT, ["wall_ab"], ["wall_foot"]))
	# Coping stones down the slope, each a little out of line.
	var n := 6
	for i in n:
		var a := lerpf(0.09, 1.0, float(i) / n)
		var b := lerpf(0.09, 1.0, float(i + 1) / n) - 0.005
		var off := k.rnd.randf_range(-0.02, 0.02)
		var top := PARAPET + 0.18 + k.rnd.randf_range(-0.015, 0.015)
		k.beam(Vector3(x + SIDE / 2 + off, a * RISE + top, LONG - a * run), Vector3(x + SIDE / 2 + off, b * RISE + top, LONG - b * run), SIDE + 0.16, 0.2, "coping", UP, "soue")
	k.block(Vector3(x - 0.08, RISE + PARAPET + 0.08, 0.0), Vector3(x + SIDE + 0.08, RISE + PARAPET + 0.28, LONG - run), ["trim_wall"], "neswud")
	for z in [LONG - 0.62, LONG - run - 0.62]: pillar(x, z, 0.0 if z > 3 else RISE)
	k.lantern(Vector3(x + SIDE / 2, 1.62, LONG + 0.24))
	k.beam(Vector3(x + SIDE / 2, 1.64, LONG), Vector3(x + SIDE / 2, 1.64, LONG + 0.28), 0.05, 0.05, "iron")


func pillar(x: float, z: float, y: float) -> void:
	k.block(Vector3(x - 0.05, 0.0 if y < 1 else y, z), Vector3(x + SIDE + 0.05, y + 1.8, z + 0.68), ["wall_big_a"], "nesw")
	k.block(Vector3(x - 0.13, y + 1.8, z - 0.08), Vector3(x + SIDE + 0.13, y + 1.96, z + 0.76), ["trim_wall"], "neswud")
	k.block(Vector3(x + 0.03, y + 1.96, z + 0.08), Vector3(x + SIDE - 0.03, y + 2.2, z + 0.6), ["trim_wall"], "neswu")
	if y < 1: k.block(Vector3(x - 0.1, 0, z - 0.04), Vector3(x + SIDE + 0.1, 0.35, z + 0.73), ["wall_foot"], "neswu")
