extends "res://tools/art/lower_ward/stone/trade_doors.gd"
## A tall house in floors of 2.5 m that stand out further as they go up. Each house extends this with its own floors.
## Its origin is the north-west corner of its footprint.

const F := 2.5
const BRICK_LIGHT := ["brick_light_ab"]
const BRICKS := ["brick_ab"]
const PLASTER_LIGHT := ["plaster_light_ab"]

var wide := 6.0
var deep := 6.0
## How far each floor stands out from the footprint, and on which sides.
var juts := [0.0]
var jut_sides := "s"


func jut(i: int) -> float: return juts[clampi(i, 0, juts.size() - 1)]


## The box of floor i: x from, z from, x to, z to.
func box_of(i: int) -> Array:
	var j := jut(i)
	return [-j if "w" in jut_sides else 0.0, -j if "n" in jut_sides else 0.0, wide + (j if "e" in jut_sides else 0.0), deep + (j if "s" in jut_sides else 0.0)]


func length_of(side: String, i: int) -> float:
	var b := box_of(i)
	return b[2] - b[0] if side in "sn" else b[3] - b[1]


## Work on one side of floor i. The body gets the wall's length. The brackets under it come by themselves.
func side(which: String, i: int, body: Callable, brackets := 0) -> void:
	var b := box_of(i)
	var y := i * F
	var o: Vector3 = {"s": Vector3(b[0], y, b[3]), "e": Vector3(b[2], y, b[3]), "w": Vector3(b[0], y, b[1]), "n": Vector3(b[2], y, b[1])}[which]
	var long := length_of(which, i)
	at_wall(o, which, func() -> void:
		body.call(long)
		var step := jut(i) - jut(i - 1) if i > 0 and which in jut_sides else 0.0
		if step > 0.02: jetty(long, step, brackets if brackets > 0 else maxi(2, roundi(long / 1.6)), 0.24, 0.7))


## A framed wall. list has a bay for each entry: [kind, share of the length, window width, window height, sill].
## Kinds: X crossed, K knee, / and \ braces, O diamond, a dot plain, W dark, D dim, L lit, B boarded window.
func bays(w: float, h: float, tiles: Array, list: Array, ends := "lr") -> void:
	k.sheet(w, 0, h, tiles)
	var all := 0.0
	for b in list: all += b[1]
	var x := 0.0
	for n in list.size():
		var b: Array = list[n]
		var x1: float = x + b[1] / all * w
		if n > 0: timber(Vector2(x, 0), Vector2(x + k.rnd.randf_range(-0.05, 0.05), h), k.rnd.randf_range(0.18, 0.24))
		bay(b, x + 0.08, x1 - 0.08, h)
		x = x1
	sagging(Vector2(-0.08 if "l" in ends else 0.0, 0.13), Vector2(w + (0.08 if "r" in ends else 0.0), 0.13), k.rnd.randf_range(0.02, 0.05), 0.3, 0.12)
	if "l" in ends: post(0.0, h, 1)
	if "r" in ends: post(w, h, -1)


func bay(b: Array, x0: float, x1: float, h: float) -> void:
	var mid := (x0 + x1) / 2
	var sill: float = b[4] if b.size() > 4 else h * k.rnd.randf_range(0.3, 0.42)
	var top := h - 0.06
	match b[0]:
		"X":
			timber(Vector2(x0, sill), Vector2(x1, sill), 0.16, 0.045)
			timber(Vector2(x0, sill), Vector2(x1, top), 0.19, 0.05)
			timber(Vector2(x0, top), Vector2(x1, sill), 0.19, 0.04)
		"K":
			timber(Vector2(x0, sill), Vector2(x1, sill), 0.16, 0.045)
			timber(Vector2(x0, 0.22), Vector2(x1, sill), 0.18, 0.05)
			timber(Vector2(x0, top), Vector2(x1, sill), 0.18, 0.05)
		"O":
			var m := h * 0.52
			for q in [[Vector2(x0, m), Vector2(mid, top)], [Vector2(mid, top), Vector2(x1, m)], [Vector2(x1, m), Vector2(mid, 0.2)], [Vector2(mid, 0.2), Vector2(x0, m)]]: timber(q[0], q[1], 0.18, 0.05)
		"/": timber(Vector2(x0, 0.2), Vector2(x1, top), 0.22, 0.05)
		"\\": timber(Vector2(x0, top), Vector2(x1, 0.2), 0.22, 0.05)
		"W", "D", "L", "B":
			var ww: float = b[2] if b.size() > 2 else k.rnd.randf_range(0.6, 0.95)
			var hh: float = b[3] if b.size() > 3 else k.rnd.randf_range(0.95, 1.3)
			sill = minf(sill, h - hh - 0.2)
			timber(Vector2(x0, sill), Vector2(x1, sill), 0.16, 0.045)
			soot(mid, sill + 0.03, ww * 0.9, k.rnd.randf_range(0.6, 1.1))
			var parts := maxi(1, roundi(ww / 0.85))
			for p in parts: casement(Vector2(mid + (p - (parts - 1) / 2.0) * ww / parts, sill), ww / parts + 0.02, hh, {"W": 0, "B": 0, "D": 2, "L": 1}[b[0]])
			if b[0] == "B":
				for p in 3: timber(Vector2(mid - ww * 0.65, sill + hh * (0.2 + p * 0.3) - [0.1, -0.12, 0.05][p]), Vector2(mid + ww * 0.65, sill + hh * (0.2 + p * 0.3) + [0.1, -0.12, 0.05][p]), 0.19, 0.14, "beam")
			if ww < 1.0 and x1 - x0 > ww + 0.5: timber(Vector2(x0, 0.22), Vector2(mid - ww / 2 - 0.1, sill), 0.14, 0.045)


## A pole out of a window with washing on it. x is its place, y its height.
func washing(x: float, y: float) -> void:
	k.beam(Vector3(x, y, 0), Vector3(x, y + 0.1, 1.5), 0.05, 0.05, "beam", UP, "soue")
	for z in [0.3, 0.75, 1.15]:
		var a := Vector3(x + 0.03, y + 0.02 + z * 0.06, z + 0.34)
		k.picture(a, Vector3.FORWARD * 0.34, Vector3.DOWN * k.rnd.randf_range(0.5, 0.75), "rag")
		k.picture(a + Vector3(-0.01, 0, -0.34), OUT * 0.34, Vector3.DOWN * 0.6, "rag")


## A stone floor with square windows. list: [x, sill, width, height, lit, shutters]. more: openings made by hole().
func stone_floor(w: float, h: float, tiles: Array, foot: Array, list: Array, more := []) -> void:
	var holes := list.map(func(b: Array) -> Dictionary: return hole(b[0], b[1], b[2], b[3], "none")) + more
	stone_wall(w, 0, h, tiles, foot, holes)
	for b in list:
		var parts := maxi(1, roundi(b[2] / 0.8))
		for p in parts: casement(Vector2(b[0] + (p - (parts - 1) / 2.0) * b[2] / parts, b[1]), b[2] / parts + 0.02, b[3], b[4], -0.06)
		k.beam(Vector3(b[0] - b[2] / 2 - 0.18, b[1] + b[3] + 0.09, 0.05), Vector3(b[0] + b[2] / 2 + 0.18, b[1] + b[3] + 0.09, 0.05), 0.1, 0.19, "beam", UP, "soud")
		if b.size() > 5 and b[5]: shutters(b[0], b[1], b[2], b[3])
		else:
			for s in [-1, 1]: k.strip(Vector3(b[0] + s * (b[2] / 2 + 0.05), b[1], 0.03), Vector3(b[0] + s * (b[2] / 2 + 0.05), b[1] + b[3], 0.03), RIGHT, 0.13, OUT, "beam")
	odd_stones(w, 0.3, h - 0.3, roundi(w * 0.6), holes)


## A pair of open plank shutters against the wall.
func shutters(x: float, y: float, w: float, h: float) -> void:
	var leaf := w * 0.42
	for s in [-1, 1]:
		var a: float = x + s * (w / 2 + 0.03)
		var b: float = a + s * leaf
		k.block(Vector3(minf(a, b), y, 0.02), Vector3(maxf(a, b), y + h, 0.08), ["boards_a"], "eswud")
		for t in [0.2, 0.78]: k.strip(Vector3(minf(a, b), y + h * t, 0.09), Vector3(maxf(a, b), y + h * t, 0.09), UP, 0.1, OUT, "beam")


## A window that stands out from a stone wall on stepped stones, under a small slate roof. panes: 1 lit, 0 dark, 2 dim, from left to right; the ends take the first and the last.
func oriel(x: float, y: float, w: float, h: float, out: float, panes: Array) -> void:
	var a := x - w / 2
	var b := x + w / 2
	for i in 3: k.block(Vector3(a + (2 - i) * 0.14, y - 0.48 + i * 0.16, 0), Vector3(b - (2 - i) * 0.14, y - 0.32 + i * 0.16, out * (i + 1) / 3.0), TRIM, "eswd")
	k.block(Vector3(a, y, 0), Vector3(b, y + h, out), ["dark_boards_ab"], "esw")
	var tall := h - 0.52
	var one := (w - 0.12) / panes.size()
	for i in panes.size(): casement(Vector2(a + 0.06 + (i + 0.5) * one, y + 0.38), one, tall, panes[i], out + 0.02)
	for s in [-1, 1]:
		under(Transform3D(Basis(UP, s * PI / 2), Vector3(b if s > 0 else a, 0, out if s > 0 else 0.0)), func() -> void: casement(Vector2(out / 2, y + 0.38), out - 0.08, tall, panes[-1 if s > 0 else 0], 0.02))
		k.beam(Vector3(x + s * (w / 2 - 0.04), y, out), Vector3(x + s * (w / 2 - 0.04), y + h, out), 0.14, 0.1, "beam", OUT, "soue")
	for q in [0.1, h - 0.06]: k.beam(Vector3(a - 0.05, y + q, out + 0.02), Vector3(b + 0.05, y + q, out + 0.02), 0.12, 0.2, "beam")
	lean_to(a - 0.12, b + 0.12, y + h, 0.55, out + 0.16, SLATE)


## A small roof against a wall, from its front edge at y up to rise.
func lean_to(a: float, b: float, y: float, rise: float, out: float, tiles: Array) -> void:
	k.patch(Vector3(a, y + rise, 0), Vector3(b, y + rise, 0), Vector3(b, y, out), Vector3(a, y, out), Vector3(0, 1, 0.6), tiles)
	k.strip(Vector3(a, y - 0.03, out), Vector3(b, y - 0.03, out), UP, 0.09, OUT, "beam_dark")
	k.patch(Vector3(a, y - 0.02, 0), Vector3(b, y - 0.02, 0), Vector3(b, y - 0.02, out), Vector3(a, y - 0.02, out), Vector3.DOWN, DARK)
	for x in [a, b]: k.fan([Vector3(x, y + rise, 0), Vector3(x, y, out), Vector3(x, y - 0.06, 0)], [Vector2(0, 0), Vector2(30, 30), Vector2(0, 30)], LEFT if x == a else RIGHT, "boards_a")


const LEFT := Vector3.LEFT


## A gable over the eaves whose own roof runs back into the main one. Work in the wall's frame, from the eaves. run: how far the main roof goes back for each metre up.
func cross_gable(x: float, w: float, h: float, run: float, tiles: Array, fill: Array, lit := 0) -> void:
	under(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0.05)), func() -> void:
		var a := w / 2
		k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(0, -h), Vector2(a, 0), Vector2(-a, 0)], OUT, fill)
		timber(Vector2(-a * 0.8, h * 0.2), Vector2(a * 0.8, h * 0.2), 0.2, 0.06)
		timber(Vector2(-a * 0.36, h * 0.64), Vector2(a * 0.36, h * 0.64), 0.16, 0.05)
		timber(Vector2(0, h * 0.64), Vector2(0, h), 0.18, 0.05)
		for s in [-1, 1]: casement(Vector2(s * a * 0.24, h * 0.26), a * 0.4, h * 0.3, lit if s < 0 else 0)
		for s in [-1, 1]:
			var e := a + 0.22
			var low := -0.22 * h / a
			k.patch(Vector3(0, h + 0.1, -h * run - 0.2), Vector3(0, h + 0.1, 0.34), Vector3(s * e, low + 0.1, 0.34), Vector3(s * e, low + 0.1, 0.0), Vector3(s * h, a, 0), tiles)
			k.beam(Vector3(s * e, low, 0.27), Vector3(0, h + 0.02, 0.27), 0.12, 0.26, wood, UP, "soud"))


## A brick stack against a wall, from y0 to y1, on a stone lip with iron bands.
func stack(x: float, w: float, y0: float, y1: float, out: float, tiles := BRICKS) -> void:
	k.block(Vector3(x - w / 2, y0, 0), Vector3(x + w / 2, y1, out), tiles, "esw")
	k.block(Vector3(x - w / 2 - 0.07, y1 - 0.18, 0), Vector3(x + w / 2 + 0.07, y1, out + 0.07), TRIM, "eswud")
	for t in [0.28, 0.66]: k.block(Vector3(x - w / 2 - 0.02, lerpf(y0, y1, t), 0), Vector3(x + w / 2 + 0.02, lerpf(y0, y1, t) + 0.07, out + 0.02), ["iron"], "eswu")


## A lantern on an iron arm.
func hung(x: float, y: float) -> void:
	k.beam(Vector3(x, y, 0), Vector3(x, y, 0.26), 0.05, 0.05, "iron")
	k.lantern(Vector3(x, y - 0.03, 0.2))
