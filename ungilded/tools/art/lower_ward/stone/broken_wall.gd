extends "res://tools/art/lower_ward/stone/stone_parts.gd"
## What is left of older walls in house D's stone: a stub at D's corner and a garden wall across the court.
## Each fills the tiles that it blocks, with trodden earth at its foot. Its origin is their north-west corner.

const COURSE := 0.27
const ROCK := ["rock"]


## Runs east from house D's corner, 1.6 m high there.
func stub() -> void:
	earth(1.0)
	laid(0.0, 0.98, 0.14, 0.84, func(x: float) -> float: return 1.6 - 0.25 * smoothstep(0.2, 0.4, x) - 0.55 * smoothstep(0.42, 0.62, x) - 0.35 * smoothstep(0.66, 0.9, x), 1.6)
	for s in [[0.55, 0.85, 0.3, 0.15, 0.17], [0.12, 0.86, 0.24, 0.12, 0.13], [0.62, 0.0, 0.26, 0.13, 0.14]]: k.block(Vector3(s[0], 0, s[1]), Vector3(s[0] + s[2], s[4], s[1] + s[3]), ROCK)
	moss(Vector3(0.2, 0.0, 0.0), [[0.05, -0.08, 0.5, 0.3], [0.5, -0.06, 0.45, 0.24]], 0.84)


## Five metres, up to house F. Its middle has fallen in.
func garden() -> void:
	earth(5.0)
	laid(0.0, 5.0, 0.25, 0.75, func(x: float) -> float: return 0.88 - 0.5 * smoothstep(1.5, 2.2, x) * (1.0 - smoothstep(2.9, 3.6, x)) - 0.3 * (1.0 - smoothstep(0.1, 0.5, x)), 0.88)
	for s in [[1.75, 0.78, 0.34, 0.2, 0.16], [2.35, 0.8, 0.26, 0.17, 0.13], [2.95, 0.77, 0.3, 0.21, 0.18], [2.2, 0.03, 0.36, 0.2, 0.16], [3.3, 0.06, 0.25, 0.17, 0.12]]: k.block(Vector3(s[0], 0, s[1]), Vector3(s[0] + s[2], s[4], s[1] + s[3]), ROCK)
	moss(Vector3.ZERO, [[0.2, -0.1, 0.7, 0.36], [0.75, -0.1, 0.45, 0.24], [1.5, -0.08, 0.6, 0.26], [2.1, -0.1, 0.75, 0.32], [3.5, -0.08, 0.5, 0.26], [4.2, -0.1, 0.8, 0.36]], 0.75)


func earth(w: float) -> void: k.surf(Vector3(0, 0.012, 0), RIGHT, OUT, [Vector2.ZERO, Vector2(w, 0), Vector2(w, 1), Vector2(0, 1)], UP, ["earth"])


## Rough stones in courses from x0 to x1, in two faces with a dark fill between them, up to the height that line gives at x.
## No stone goes over most.
func laid(x0: float, x1: float, z0: float, z1: float, line: Callable, most: float) -> void:
	for face in 2:
		var y := 0.0
		var row := 0
		while y < most - 0.05:
			var x := x0
			while x < x1 - 0.01:
				var wide := k.rnd.randf_range(0.3, 0.55) * (0.6 if x == x0 and (row + face) % 2 else 1.0)
				var e := minf(x + wide, x1)
				if x1 - e < 0.16: e = x1
				var top: float = line.call((x + e) / 2)
				# The last stone on each spot is as high as the break leaves it.
				var h := minf(COURSE, top - y)
				if h > 0.09:
					var last: bool = top - y < COURSE + 0.09
					if last: h = minf(top - y, COURSE + 0.09) - k.rnd.randf_range(0.0, 0.04)
					var out := k.rnd.randf_range(0.0, 0.045)
					var mid := (z0 + z1) / 2
					var a := Vector3(x + 0.006, y, mid if face == 0 else z0 + out)
					var b := Vector3(e - 0.006, y + h - (0.0 if last else 0.012), z1 - out if face == 0 else mid)
					if last: worn(a, b)
					else: k.block(a, b, ROCK, "esw" if face == 0 else "enw")
				x = e
			y += COURSE
			row += 1
	# What shows in the joints.
	var n := ceili((x1 - x0) / 0.25)
	for i in n:
		var a := lerpf(x0, x1, float(i) / n)
		var b := lerpf(x0, x1, float(i + 1) / n)
		var top := minf(line.call(a), line.call(b)) - 0.16
		if top > 0.05: k.block(Vector3(a + 0.02, 0, z0 + 0.06), Vector3(b, top, z1 - 0.06), ["trim_dark"])


## A top stone with its upper edges worn off.
func worn(a: Vector3, b: Vector3) -> void:
	var c := 0.045
	k.block(a, b - UP * c, ROCK, "nesw")
	var low := [Vector3(a.x, b.y - c, a.z), Vector3(b.x, b.y - c, a.z), Vector3(b.x, b.y - c, b.z), Vector3(a.x, b.y - c, b.z)]
	var high := [Vector3(a.x + c, b.y, a.z + c), Vector3(b.x - c, b.y, a.z + c), Vector3(b.x - c, b.y, b.z - c), Vector3(a.x + c, b.y, b.z - c)]
	for i in 4:
		var j := (i + 1) % 4
		k.patch(high[i], high[j], low[j], low[i], (low[i] + low[j]) / 2 - (a + b) / 2 + UP * 0.1, ROCK)
	k.patch(high[0], high[1], high[2], high[3], UP, ROCK)
	if k.rnd.randf() < 0.45:
		var s := minf(b.x - a.x, b.z - a.z)
		k.picture(Vector3((a.x + b.x - s) / 2, b.y + 0.006, (a.z + b.z - s) / 2), RIGHT * s, OUT * s, "moss")


## Cushions of moss at the foot of the south face, z from the wall: x, foot, width, height.
func moss(o: Vector3, list: Array, z: float) -> void:
	for m in list: k.picture(o + Vector3(m[0], m[1] + m[3], z + 0.012), RIGHT * m[2], Vector3.DOWN * m[3], "moss")
