extends "res://tools/art/lower_ward/stone/trade_doors.gd"
## Parts of the far gate and the king's road. A wall frame has x along the map's x, y up from the gate's floor, z towards the street.

const PALE := ["pale_a", "pale_b"]
const SHADED := ["shade_a", "shade_b"]
const FOUL := ["foul_a", "foul_b"]
const PAVE := ["pave_a", "pave_b"]
const GRIME := ["grime_a", "grime_b"]
const EDGE := ["ptrim"]
const GOLD := ["gold"]
const PLATE := ["goldplate"]
const BRONZE := ["bronze"]
var fires := []


## The outline of a round-headed opening with an even count of points, so that two of them can be joined.
func round_line(w: float, h: float) -> Array: return Kit.arch(w, h, 14)


func p3(x: float, q: Vector2, z: float) -> Vector3: return Vector3(x + q.x, q.y, z)


## The inside of an opening from depth z0 back to z1.
func reveal(x: float, line: Array, z0: float, z1: float, tiles: Array) -> void:
	var at := 0.0
	for i in line.size() - 1:
		var mid: Vector2 = (line[i] + line[i + 1]) / 2
		var long: float = line[i].distance_to(line[i + 1])
		k.patch(p3(x, line[i], z0), p3(x, line[i + 1], z0), p3(x, line[i + 1], z1), p3(x, line[i], z1), Vector3(-mid.x, minf(0.0, 1.0 - mid.y), 0), tiles, Vector2(at, 0))
		at += long


## A roll that follows an outline, standing proud of depth z.
func roll(x: float, line: Array, z: float, wide: float, tiles := GOLD, from := 0.0) -> void:
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		if a.y < from and b.y < from: continue
		if a.y < from: a.y = from
		if b.y < from: b.y = from
		var n := (b - a).orthogonal().normalized()
		if n.dot(a + b - Vector2(0, 5)) < 0: n = -n
		var o := n * wide
		k.patch(p3(x, a + o, z + 0.05), p3(x, b + o, z + 0.05), p3(x, b, z + 0.05), p3(x, a, z + 0.05), OUT, tiles)
		k.patch(p3(x, a + o, z), p3(x, b + o, z), p3(x, b + o, z + 0.05), p3(x, a + o, z + 0.05), Vector3(n.x, n.y, 0), tiles)
		k.patch(p3(x, a, z), p3(x, b, z), p3(x, b, z + 0.05), p3(x, a, z + 0.05), Vector3(-n.x, -n.y, 0), tiles)


## A wall from x0 to x1 and y0 to y1 round one arched opening at x.
func pierced(x0: float, x1: float, y0: float, y1: float, x: float, line: Array, tiles: Array, z := 0.0) -> void:
	var w: float = line[-1].x
	var top := 0.0
	for q in line: top = maxf(top, q.y)
	k.surf(Vector3(0, 0, z), RIGHT, Vector3.DOWN, box(x0, x - w, y0, y1), OUT, tiles)
	k.surf(Vector3(0, 0, z), RIGHT, Vector3.DOWN, box(x + w, x1, y0, y1), OUT, tiles)
	k.surf(Vector3(0, 0, z), RIGHT, Vector3.DOWN, box(x - w, x + w, top, y1), OUT, GRIME)
	for i in range(1, line.size() - 2):
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		k.surf(Vector3(0, 0, z), RIGHT, Vector3.DOWN, [Vector2(x + a.x, -top), Vector2(x + b.x, -top), Vector2(x + b.x, -b.y), Vector2(x + a.x, -a.y)], OUT, tiles)


func box(x0: float, x1: float, y0: float, y1: float) -> Array: return [Vector2(x0, -y1), Vector2(x1, -y1), Vector2(x1, -y0), Vector2(x0, -y0)]


## A round tower wall between two heights, r0 at its foot and r1 at its top.
func drum(c: Vector3, y0: float, y1: float, r0: float, r1: float, tiles: Array, sides := 24) -> void:
	var wide := TAU * r0 / sides
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := Vector3(sin(a), 0, cos(a))
		var q := Vector3(sin(b), 0, cos(b))
		k.patch(c + p * r1 + UP * y1, c + q * r1 + UP * y1, c + q * r0 + UP * y0, c + p * r0 + UP * y0, p + q, tiles, Vector2(i * wide, 20.0 - y1))


## A moulding round a tower.
func hoop(c: Vector3, y0: float, y1: float, r: float, tiles: Array, sides := 24) -> void:
	drum(c, y0, y1, r, r, tiles, sides)
	for e in [[y1, UP], [y0, Vector3.DOWN]]:
		for i in sides:
			var p := Vector3(sin(TAU * i / sides), 0, cos(TAU * i / sides))
			var q := Vector3(sin(TAU * (i + 1) / sides), 0, cos(TAU * (i + 1) / sides))
			k.patch(c + p * (r - 0.25) + UP * e[0], c + q * (r - 0.25) + UP * e[0], c + q * r + UP * e[0], c + p * r + UP * e[0], e[1], tiles)


## A great lantern in a gilded cage on a bracket. at: the wall point it hangs from, out: which way.
func great_lantern(at: Vector3, out: Vector3, reach := 0.6, size := 1.0) -> void:
	var c := at + out * reach
	k.beam(at + UP * 0.3, c + UP * 0.3, 0.07, 0.09, "goldplate")
	k.beam(at - UP * 0.25, c + UP * 0.26 - out * 0.15, 0.05, 0.06, "goldplate")
	k.beam(c + UP * 0.3, c, 0.04, 0.04, "iron", OUT)
	var r := 0.17 * size
	k.collar(c - UP * 0.02, UP, r * 1.1, 0.1, "goldplate", 6)
	k.collar(c - UP * 0.1, UP, r * 1.75, 0.07, "goldplate", 6)
	for i in 6:
		var a := Vector3(sin(TAU * i / 6), 0, cos(TAU * i / 6)) * r * 1.5
		var b := Vector3(sin(TAU * (i + 1) / 6), 0, cos(TAU * (i + 1) / 6)) * r * 1.5
		k.picture(c + a - UP * 0.13, b - a, Vector3.DOWN * 0.5 * size, "lantern", true)
	k.collar(c - UP * (0.13 + 0.5 * size), UP, r * 1.75, 0.07, "goldplate", 6)
	k.collar(c - UP * (0.22 + 0.5 * size), UP, r * 0.7, 0.12, "goldplate", 6)
	k.lamps.append(k.xf * (c - UP * 0.4 + out * 0.25))


## A fire bowl on its foot; c is where the foot stands.
func brazier(c: Vector3, size := 1.0) -> void:
	k.collar(c + UP * 0.06 * size, UP, 0.26 * size, 0.12 * size, "goldplate", 8)
	k.collar(c + UP * 0.24 * size, UP, 0.1 * size, 0.28 * size, "goldplate", 8)
	drum(c, 0.36 * size, 0.62 * size, 0.16 * size, 0.46 * size, BRONZE, 10)
	hoop(c, 0.6 * size, 0.7 * size, 0.5 * size, GOLD, 10)
	k.collar(c + UP * 0.64 * size, UP, 0.4 * size, 0.06, "coal", 10)
	for i in 4:
		var a := PI * i / 4 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var high: float = [1.05, 0.8, 0.95, 0.7][i] * size
		var wide: float = [0.72, 0.6, 0.66, 0.56][i] * size
		var region: String = ["flame_a", "flame_b"][i % 2]
		k.picture(c + UP * (0.64 * size + high) - d * wide / 2, d * wide, Vector3.DOWN * high, region, true)
		k.picture(c + UP * (0.64 * size + high) + d * wide / 2, -d * wide, Vector3.DOWN * high, region, true)
	fires.append(k.xf * (c + UP * 1.25 * size))


## A long plain cloth, its rail at top and its fringe at the foot. n: the way it faces.
func banner(top: Vector3, n: Vector3, w: float, long: float) -> void:
	var side := UP.cross(n).normalized()
	k.beam(top - side * (w / 2 + 0.12), top + side * (w / 2 + 0.12), 0.07, 0.07, "goldplate")
	var parts := 4
	var pieces := ceili(long / w)
	for j in pieces:
		var last := j == pieces - 1
		var r: Array = k.regions["red_end" if last else "red"]
		for i in parts:
			var za: float = [0.03, 0.1, 0.02, 0.09, 0.03][i]
			var zb: float = [0.03, 0.1, 0.02, 0.09, 0.03][i + 1]
			var a := top + side * w * (float(i) / parts - 0.5) + n * za - UP * long * j / pieces
			var b := top + side * w * (float(i + 1) / parts - 0.5) + n * zb - UP * long * j / pieces
			var d := UP * long / pieces
			var u0: float = r[2] * i / float(parts)
			var u1: float = r[2] * (i + 1) / float(parts)
			k.fan([a, b, b - d, a - d], [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, r[3]), Vector2(u0, r[3])], n, "red_end" if last else "red")


## One step of paving stones side by side.
## A step across the road, in stones 0.9 to 1.5 m wide. face is its riser's picture.
func slab_row(x0: float, x1: float, y: float, front: float, back: float, rise: float, face := "riser") -> void:
	var x := x0
	while x < x1 - 0.01:
		var e := minf(x + k.rnd.randf_range(0.9, 1.5), x1)
		if x1 - e < 0.5: e = x1
		slab(x, e, y, front, back, rise, face, "abc"[absi(hash(Vector2(x, front))) % 3])
		x = e


func slab(x0: float, x1: float, y: float, front: float, back: float, rise: float, face: String, v: String) -> void:
	k.patch(Vector3(x0, y, back), Vector3(x1, y, back), Vector3(x1, y, front), Vector3(x0, y, front), UP, ["step_" + v])
	k.patch(Vector3(x0, y + 0.004, front - 0.08), Vector3(x1, y + 0.004, front - 0.08), Vector3(x1, y + 0.004, front), Vector3(x0, y + 0.004, front), UP, ["nose_" + v])
	k.patch(Vector3(x0, y, front), Vector3(x1, y, front), Vector3(x1, y - rise - 0.03, front), Vector3(x0, y - rise - 0.03, front), OUT, [face + "_" + v])
	for s in [[x0, Vector3.LEFT], [x1, RIGHT]]: k.patch(Vector3(s[0], y, back), Vector3(s[0], y, front), Vector3(s[0], y - rise, front), Vector3(s[0], y - rise, back), s[1], ["riser_" + v])


## Soot under a ledge.
func smut(x: float, y: float, w: float, long: float, z: float) -> void: k.picture(Vector3(x - w / 2, y, z), RIGHT * w, Vector3.DOWN * long, ["soot_1", "soot_2", "soot_3", "soot_5"][k.rnd.randi() % 4])


func merlons(x0: float, x1: float, y: float, z: float) -> void:
	var n := roundi((x1 - x0) / 1.1)
	var w := (x1 - x0) / n
	for i in n: k.block(Vector3(x0 + i * w + 0.15, y, z - 0.4), Vector3(x0 + (i + 1) * w - 0.15, y + 0.85, z), PALE, "neswu")
