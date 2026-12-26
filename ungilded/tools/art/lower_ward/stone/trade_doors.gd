extends "res://tools/art/lower_ward/stone/stone_parts.gd"
## Wide doors that a trade works through, with a piece of the room behind them. A door's middle is x and its sill is on the ground.
## Nothing here may be placed by chance: the ground floor is built twice, below and above its cut, and both halves must agree.

## Dressed stone from before the houses were divided up. Each block is one stone.
const KING := ["king"]
const REVEAL := 0.24


## The outline of an opening under a low arch, from the left foot over the top. rise is the height of the arch alone.
func low_arch(w: float, h: float, rise: float, steps := 8) -> Array:
	var r := (w * w / 4 + rise * rise) / (2 * rise)
	var half := asin(minf(1.0, w / 2 / r))
	var out := [Vector2(-w / 2, 0)]
	for i in steps + 1:
		var a := lerpf(-half, half, float(i) / steps)
		out.append(Vector2(sin(a) * r, h - r + cos(a) * r))
	out.append(Vector2(w / 2, 0))
	return out


## The hole itself, for stone_wall to leave open.
func way_hole(x: float, w: float, h: float) -> Dictionary: return hole(x, 0, w, h, "open")


## The wall over the arch, the sides and the underside of the opening. Give it the same outline as the doors.
func way(x: float, line: Array, tiles: Array, inner: Array) -> void:
	var h: float = 0
	for q in line: h = maxf(h, q.y)
	var w: float = line[-1].x - line[0].x
	for i in range(1, line.size() - 2):
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(x + a.x, -h), Vector2(x + b.x, -h), Vector2(x + b.x, -b.y), Vector2(x + a.x, -a.y)], OUT, tiles)
	for i in line.size() - 1:
		var a := Vector3(x + line[i].x, line[i].y, 0)
		var b := Vector3(x + line[i + 1].x, line[i + 1].y, 0)
		k.patch(a, b, b - OUT * REVEAL, a - OUT * REVEAL, Vector3(x, h * 0.4, 0) - (a + b) / 2, inner)


## Wedge stones that follow the arch of an outline.
func wedges(x: float, line: Array, count: int, thick: float, proud: float, tiles: Array) -> void:
	var arc := line.slice(1, -1)
	var c := centre(arc[0], arc[arc.size() / 2], arc[-1])
	var r: float = c.distance_to(arc[0])
	var from: float = (arc[0] - c).angle()
	var to: float = (arc[-1] - c).angle()
	for i in count:
		var give := 0.012 / r
		var a0 := lerpf(from, to, float(i) / count) - give
		var a1 := lerpf(from, to, float(i + 1) / count) + give
		var key := 0.05 if i == count / 2 else 0.0
		var p := Vector3(cos(a0), sin(a0), 0)
		var q := Vector3(cos(a1), sin(a1), 0)
		var o := Vector3(x + c.x, c.y, 0)
		var front := OUT * (proud + key * 0.6)
		var v := [o + p * (r + thick + key), o + q * (r + thick + key), o + q * r, o + p * r]
		k.patch(v[0] + front, v[1] + front, v[2] + front, v[3] + front, OUT, tiles)
		k.patch(v[0], v[1], v[1] + front, v[0] + front, p + q, tiles)
		k.patch(v[3], v[2], v[2] + front, v[3] + front, -p - q, tiles)
		k.patch(v[0], v[3], v[3] + front, v[0] + front, p - q, tiles)
		k.patch(v[1], v[2], v[2] + front, v[1] + front, q - p, tiles)


func centre(a: Vector2, b: Vector2, c: Vector2) -> Vector2:
	var half := (c.x - a.x) / 2
	var rise := b.y - a.y
	return Vector2(b.x, b.y - (half * half + rise * rise) / (2 * rise))


## Long and short stones up one side of an opening. x is the edge and way the side they lie on. list: [length, height, proud].
func jamb(x: float, dir: int, list: Array, tiles := KING) -> void:
	var y := 0.0
	for s in list:
		k.block(Vector3(minf(x, x + dir * s[0]), y, 0), Vector3(maxf(x, x + dir * s[0]), y + s[1] - 0.012, s[2]), tiles, "eswud")
		y += s[1]


## The room behind: floor, two sides and a back, with a dark ceiling. x0, x1 and the depths are in the wall's frame.
func room(x0: float, x1: float, deep: float, h: float, y: float, walls: Array, floor_tiles: Array, back := []) -> void:
	k.surf(Vector3(x0, y, -deep), RIGHT, OUT, [Vector2.ZERO, Vector2(x1 - x0, 0), Vector2(x1 - x0, deep), Vector2(0, deep)], UP, floor_tiles)
	k.patch(Vector3(x0, h, -deep), Vector3(x1, h, -deep), Vector3(x1, y, -deep), Vector3(x0, y, -deep), OUT, walls if back.is_empty() else back)
	k.patch(Vector3(x0, h, -REVEAL), Vector3(x0, h, -deep), Vector3(x0, y, -deep), Vector3(x0, y, -REVEAL), RIGHT, walls)
	k.patch(Vector3(x1, h, -deep), Vector3(x1, h, -REVEAL), Vector3(x1, y, -REVEAL), Vector3(x1, y, -deep), Vector3.LEFT, walls)
	k.patch(Vector3(x0, h, -deep), Vector3(x1, h, -deep), Vector3(x1, h, -0.02), Vector3(x0, h, -0.02), Vector3.DOWN, DARK)


## One leaf of a pair, cut to the arch. s is -1 for the left leaf. open: degrees it is turned in, or out when below nought.
func leaf(x: float, line: Array, s: int, open: float, y := 0.0, z := -0.12, straps := []) -> void:
	var half: float = line[-1].x
	var h: float = 0
	for q in line: h = maxf(h, q.y)
	var shape := [Vector2(0, y + 0.02), Vector2(half - 0.012, y + 0.02)]
	for q in line.slice(line.size() / 2, line.size() - 1): shape.append(Vector2(half - maxf(q.x, 0.012), q.y - 0.02))
	var turn := Basis(UP, deg_to_rad(-open * s) + (PI if s > 0 else 0.0))
	under(Transform3D(turn, Vector3(x + s * half, 0, z)), func() -> void:
		# The right leaf is the left one turned about, so its front is on the other side.
		var front := Vector3(0, 0, -s * 0.035)
		var r: Array = k.regions["door"]
		for f in [1, -1]:
			k.fan(shape.map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, 0) + front * f), shape.map(func(q: Vector2) -> Vector2: return Vector2(q.x / half * r[2], (1.0 - q.y / h) * r[3])), front * f, "door")
		for i in shape.size():
			var a: Vector2 = shape[i]
			var b: Vector2 = shape[(i + 1) % shape.size()]
			var n := Vector3(b.y - a.y, a.x - b.x, 0)
			k.patch(Vector3(a.x, a.y, 0) + front, Vector3(b.x, b.y, 0) + front, Vector3(b.x, b.y, 0) - front, Vector3(a.x, a.y, 0) - front, n, ["beam_dark"])
		for q in straps:
			for f in [1, -1]:
				var o: Vector3 = front * f * 1.5
				k.block(Vector3(0.0, q - 0.045, minf(o.z, front.z * f)), Vector3(half * 0.92, q + 0.045, maxf(o.z, front.z * f)), ["iron"], "neswud")
				for t in [0.14, 0.46, 0.78]: k.block(Vector3(half * t - 0.025, q - 0.025, minf(o.z, o.z * 1.6)), Vector3(half * t + 0.025, q + 0.025, maxf(o.z, o.z * 1.6)), ["iron"], "neswud"))


## A sack lying on its side, its middle at c, along x or, with a turn, along another way.
func lying_sack(c: Vector3, turn := 0.0, long := 0.7, high := 0.31) -> void:
	var b := Basis(UP, turn) * Basis.from_scale(Vector3(1, high / 0.44, 1.12)) * Basis(Vector3(0, 0, 1), -PI / 2)
	under(Transform3D(b, c), func() -> void:
		var h := long / 2
		rings(Vector3.ZERO, [[-h, 0.06, 0.0], [-h * 0.86, 0.17, 0.0], [-h * 0.4, 0.235, 0.0], [h * 0.3, 0.235, 0.0], [h * 0.72, 0.18, 0.0], [h * 0.86, 0.05, 0.0], [h, 0.1, 0.0]], ["sack"], Vector3.ZERO, 0.0))


## A worn stone set on the ground to keep cart wheels off a corner.
func guard_stone(at: Vector3, high: float) -> void: rings(at, [[0.0, 0.17, 0.0], [high * 0.55, 0.15, 0.0], [high * 0.86, 0.115, 0.0], [high, 0.05, 0.0]], KING)


## A skin hung over a rail at a, w wide and long metres down.
func hung_hide(a: Vector3, w: float, long: float) -> void:
	k.picture(a + OUT * 0.03, RIGHT * w, Vector3.DOWN * long + OUT * 0.05, "hide")
	k.picture(a - OUT * 0.03, RIGHT * w, Vector3.DOWN * long * 0.7 - OUT * 0.05, "hide")
