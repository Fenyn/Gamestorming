extends RefCounted
## The ward's windows, one function for each kind. A window is built in its own frame: x from its middle, y up from its sill, z out of the wall.
## z = 0 is where the pane of the old picture lay. b is the height of the wall's face there: below 0 on a flat wall, above 0 when the pane lies in a hole.

const Kit := preload("res://tools/art/lower_ward/timber/ward_kit.gd")
const RIGHT := Vector3.RIGHT
const UP := Vector3.UP
const OUT := Vector3.BACK

var k: Kit
var w := 0.8
var h := 1.1
var b := -0.09
## "" is unlit; otherwise ember, tallow, grey or corner.
var tone := ""
var arched := false
## Whether the hole has a wooden frame. Holes in cut stone have none.
var framed := true
var wood := "beam"
## Free wall to the left and the right.
var room := Vector2(1, 1)
## What a hole is filled up with.
var stones := ["brick"]
## The wall's own stuff, for narrowing a hole.
var walling := ["brick"]


func build(kind: String) -> void:
	call(kind)


func r(a: float, z: float) -> float: return k.rnd.randf_range(a, z)
func some(p: float) -> bool: return k.rnd.randf() < p


# ---------------------------------------------------------------- parts

## The top of the opening over x, and half its width at y.
func top(x: float) -> float:
	if not arched: return h
	return h - w / 2 + sqrt(maxf(0.0, w * w / 4 - x * x))


func half(y: float) -> float:
	var up := y - (h - w / 2)
	return w / 2 if not arched or up <= 0 else sqrt(maxf(0.0, w * w / 4 - up * up))


## Glass or cloth from x0, y0 to x1, y1, in the window's light. It keeps the pixel size where it can.
func glass(pattern: String, x0: float, y0: float, x1: float, y1: float, z := 0.0, light := tone) -> void:
	if light != "" and pattern == "church": light = ""
	var region := "lit_%s_%s_%d" % [pattern, light, k.rnd.randi() % 3] if light != "" else pattern + "_dark"
	var q: Array = k.regions[region]
	var size := Vector2(x1 - x0, y1 - y0) * 64
	if arched and y1 > h - w / 2:
		var line := []
		for i in 9:
			var x := lerpf(x0, x1, i / 8.0)
			line.append(Vector2(x, minf(y1, top(x))))
		line.append(Vector2(x1, y0))
		line.append(Vector2(x0, y0))
		var by := Vector2(minf(1.0, q[2] / size.x), minf(1.0, q[3] / size.y)) * 64
		k.fan(line.map(func(c: Vector2) -> Vector3: return Vector3(c.x, c.y, z)), line.map(func(c: Vector2) -> Vector2: return Vector2((c.x - x0) * by.x, (y1 - c.y) * by.y)), OUT, region, light != "")
		return
	# An unlit sheet repeats downward. A lit one is one picture, for its lamp.
	var rows := 1 if light != "" else maxi(1, roundi(size.y / q[3]))
	for i in rows:
		var a := lerpf(y1, y0, float(i) / rows)
		var c := lerpf(y1, y0, float(i + 1) / rows)
		var t := Vector2(minf(q[2], size.x), minf(q[3], (a - c) * 64))
		var at := Vector2(0, q[3] - t.y if light != "" else 0.0)
		k.fan([Vector3(x0, a, z), Vector3(x1, a, z), Vector3(x1, c, z), Vector3(x0, c, z)], [at, at + Vector2(t.x, 0), at + t, at + Vector2(0, t.y)], OUT, region, light != "")


## A bar flat on the window from p to q: how wide it is across and how far it stands from z out.
func bar(p: Vector2, q: Vector2, wide: float, z: float, out: float, region: String) -> void:
	k.beam(Vector3(p.x, p.y, z + out / 2), Vector3(q.x, q.y, z + out / 2), wide, out, region, OUT, "sou")


## A plank with ends, turned by its two ends' heights.
func plank(p: Vector2, q: Vector2, wide: float, z: float, thick: float, region: String) -> void:
	k.beam(Vector3(p.x, p.y, z + thick / 2), Vector3(q.x, q.y, z + thick / 2), wide, thick, region, OUT, "soue")


## The wooden frame round the pane, with a sill that sheds water. t is how wide its timbers are, out how far they stand from the pane.
func frame(t := 0.085, out := 0.07, sill := true, region := wood) -> void:
	if framed:
		var from := minf(b, 0.0)
		if arched:
			var outer := Kit.arch(w + t, h + t / 2, 8)
			var inner := Kit.arch(w - t, h - t / 2, 8)
			for i in outer.size() - 1:
				var p := [outer[i], outer[i + 1], inner[i + 1], inner[i]].map(func(c: Vector2) -> Vector3: return Vector3(c.x, c.y, out))
				k.patch(p[0], p[1], p[2], p[3], OUT, [region], Vector2(0.17 * i, 0))
				k.patch(p[0], p[1], p[1] - OUT * (out - from), p[0] - OUT * (out - from), p[0] + p[1] - p[2] - p[3], [region])
				k.patch(p[3], p[2], p[2] - OUT * out, p[3] - OUT * out, p[2] + p[3] - p[0] - p[1], ["beam_dark"])
		else:
			for s in [-1, 1]: bar(Vector2(s * (w - t) / 2, 0), Vector2(s * (w - t) / 2, h), t, from, out - from, region)
			bar(Vector2(-w / 2 - 0.03, h - t / 2), Vector2(w / 2 + 0.03, h - t / 2 + r(-0.015, 0.015)), t + 0.02, from, out - from + 0.012, region)
	if sill: ledge(0.06 if framed else 0.0, maxf(b, 0.0) + (0.13 if b < 0.05 else 0.06), region)


func ledge(more: float, out: float, region := wood) -> void:
	var from := minf(b, 0.0)
	k.beam(Vector3(-w / 2 - more, 0.045, (from + out) / 2), Vector3(w / 2 + more, 0.045, (from + out) / 2), out - from, 0.09, region, UP, "soude")


func dark(z := -0.008) -> void: glass_flat("hole", z)


func glass_flat(region: String, z: float) -> void:
	var line := Kit.arch(w, h) if arched else [Vector2(-w / 2, 0), Vector2(-w / 2, h), Vector2(w / 2, h), Vector2(w / 2, 0)]
	k.fan(line.map(func(c: Vector2) -> Vector3: return Vector3(c.x, c.y, z)), line.map(func(_c: Vector2) -> Vector2: return Vector2(8, 8)), OUT, region)


## A leaf of planks. Its origin is the hinge's foot, it runs to the right for way 1. holes: whether light comes through it.
func leaf(wide: float, high: float, way: int, light := false) -> void:
	var n := maxi(2, roundi(wide / 0.17))
	var one := wide / n
	var tiles := ["boards_a", "dark_boards_a", "boards_b", "dark_boards_b"]
	for i in n:
		var x0 := one * i + 0.004
		var x1 := one * (i + 1) - 0.004
		var y1 := high - r(0.0, 0.035)
		k.block(Vector3(minf(way * x0, way * x1), r(0.0, 0.025), 0), Vector3(maxf(way * x0, way * x1), y1, r(0.028, 0.042)), [tiles[k.rnd.randi() % 4]], "eswu")
	for y in [high * 0.17, high * 0.8]:
		k.beam(Vector3(0, y, 0.05), Vector3(way * wide * 0.94, y, 0.05), 0.1, 0.03, "beam", OUT, "soue")
		k.strip(Vector3(-way * 0.03, y, 0.071), Vector3(way * wide * 0.62, y, 0.071), UP, 0.035, OUT, "iron")
	if light:
		# A hole sawn through the planks, a diamond.
		var c := Vector3(way * wide * 0.52, high * 0.62, 0.045)
		k.fan([c + UP * 0.075, c + RIGHT * 0.05, c - UP * 0.075, c - RIGHT * 0.05], [Vector2(2, 2), Vector2(8, 8), Vector2(8, 14), Vector2(2, 8)], OUT, "gap_" + tone if tone else "hole", tone != "")


## A leaf on its hinge at the window's side s, turned out by degrees, 180 flat against the wall.
func hung(s: int, wide: float, high: float, turn: float, drop := 0.0, y := 0.05) -> void:
	var was := k.xf
	k.xf = was * Transform3D(Basis(OUT, drop) * Basis(UP, s * deg_to_rad(turn)), Vector3(s * (w / 2 - 0.01), y, maxf(b, 0.0) + 0.075 if turn < 179 else maxf(b, 0.03) + 0.012))
	if turn < 179: leaf(wide, high, -s)
	k.xf = was
	if turn >= 179:
		k.xf = was * Transform3D(Basis(OUT, drop), Vector3(s * (w / 2 + 0.03), y, maxf(b, 0.03) + 0.015))
		leaf(wide, high, s)
		k.xf = was


# ---------------------------------------------------------------- kinds

## Diamond lattice in two leaves, one of them open a little.
func lattice() -> void:
	frame(0.08, 0.06)
	var a := w / 2 - (0.07 if framed else 0.0)
	var c := 0.09
	var e := h - (0.07 if framed else 0.0)
	if w < 0.58:
		glass("lattice", -a, c, a, e)
		return
	var open: int = 0 if arched or not some(0.4) else [-1, 1][k.rnd.randi() % 2]
	for s in [-1, 1]:
		if s != open:
			glass("lattice", minf(0, s * a), c, maxf(0, s * a), e)
			continue
		glass_part("hole", minf(0, s * a), c, maxf(0, s * a), e, -0.004)
		var was := k.xf
		k.xf = was * Transform3D(Basis(UP, s * 0.6), Vector3(s * a, 0, 0.03))
		glass("lattice", minf(0, -s * a), c, maxf(0, -s * a), e, 0.0)
		for y in [c + 0.015, e - 0.015]: bar(Vector2(0, y), Vector2(-s * a, y), 0.035, -0.01, 0.025, "iron")
		for x in [-s * 0.012, -s * (a - 0.012)]: bar(Vector2(x, c), Vector2(x, e), 0.03, -0.01, 0.025, "iron")
		k.xf = was
	bar(Vector2(0, c), Vector2(0, top(0) - 0.02), 0.07, 0.0, 0.05, wood)


func glass_part(region: String, x0: float, y0: float, x1: float, y1: float, z := 0.0) -> void:
	k.fan([Vector3(x0, y1, z), Vector3(x1, y1, z), Vector3(x1, y0, z), Vector3(x0, y0, z)], [Vector2(2, 2), Vector2(14, 2), Vector2(14, 14), Vector2(2, 14)], OUT, region)


## Bars between panes: cols and rows of them, and where each pane lies.
func grid(cols: int, rows: int, wide: float, out: float, region: String, edge := 0.07) -> Array:
	var a := w / 2 - edge
	var c := 0.09
	var e := h - edge
	var cells := []
	for i in range(1, cols):
		var x := lerpf(-a, a, float(i) / cols)
		bar(Vector2(x, c), Vector2(x, minf(e, top(x))), wide, 0.0, out, region)
	for j in range(1, rows):
		var y := lerpf(c, e, float(j) / rows)
		var x := minf(a, half(y))
		bar(Vector2(-x, y), Vector2(x, y), wide, 0.0, out * 0.9, region)
	for j in rows: for i in cols: cells.append(Rect2(lerpf(-a, a, float(i) / cols), lerpf(c, e, float(j) / rows), 2 * a / cols, (e - c) / rows))
	return cells


## Small square panes in wooden bars, with a heavier post in the middle when it is wide.
func panes() -> void:
	frame(0.09, 0.055)
	var edge := 0.075 if framed else 0.0
	glass("plain", -w / 2 + edge, 0.08, w / 2 - edge, h - edge)
	grid(maxi(2, roundi(w / 0.24)), maxi(3, roundi(h / 0.27)), 0.032, 0.03, wood, edge)
	if w > 0.7: bar(Vector2(0, 0.08), Vector2(0, top(0) - 0.03), 0.07, 0.0, 0.05, wood)


## The tavern's own: pale, with thin bars and no post.
func pale() -> void:
	frame(0.07, 0.05)
	var edge := 0.055 if framed else 0.0
	glass("plain", -w / 2 + edge, 0.08, w / 2 - edge, h - edge)
	grid(3 if w > 0.6 else 2, maxi(3, roundi(h / 0.3)), 0.024, 0.02, "beam_dark", edge)


## Thick round panes in lead under a heavy crossbar.
func bullseye() -> void:
	frame(0.11, 0.09)
	var a := w / 2 - (0.095 if framed else 0.0)
	var mid := 0.09 + (h - 0.09) * 0.6
	glass("crown", -a, 0.09, a, mid)
	glass("crown", -a, mid, a, h - (0.095 if framed else 0.0))
	bar(Vector2(-a, mid), Vector2(a, mid), 0.09, 0.0, 0.07, wood)
	if w > 0.75: bar(Vector2(0, 0.09), Vector2(0, mid), 0.055, 0.0, 0.05, wood)


## Oiled cloth nailed over the opening with laths. It has no glass and no lead.
func oilcloth() -> void:
	var a := w / 2 + 0.02
	var c := 0.06
	var e := h - 0.01
	ledge(0.05, maxf(b, 0.0) + 0.08)
	var region := "lit_cloth_%s_%d" % [tone, k.rnd.randi() % 3] if tone else "cloth_dark"
	var q: Array = k.regions[region]
	# The wind fills it a little and it hangs in the middle.
	var at := func(i: int, j: int) -> Vector3:
		var u := i / 4.0
		var v := j / 4.0
		return Vector3(lerpf(-a, a, u), lerpf(c, e, v) - (0.05 * sin(u * PI) if j == 4 else 0.0), 0.02 + 0.055 * sin(u * PI) * sin(v * PI) + (0.02 if (i + j) % 2 else 0.0))
	for i in 4: for j in 4:
		var uv := func(m: int, n: int) -> Vector2: return Vector2(m / 4.0 * minf(q[2], w * 64), q[3] - n / 4.0 * minf(q[3], h * 64))
		for t in [[[i, j], [i + 1, j], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i, j + 1]]]:
			k.fan(t.map(func(n: Array) -> Vector3: return at.call(n[0], n[1])), t.map(func(n: Array) -> Vector2: return uv.call(n[0], n[1])), OUT, region, tone != "")
	var from := minf(b, 0.0)
	for s in [-1, 1]: bar(Vector2(s * a, c - 0.02), Vector2(s * (a + r(-0.02, 0.02)), e + 0.05), 0.065, from, 0.065 - from, wood)
	bar(Vector2(-a - 0.06, e + r(-0.03, 0.03)), Vector2(a + 0.08, e + r(-0.03, 0.03)), 0.08, from, 0.075 - from, wood)
	if some(0.6): bar(Vector2(-a, r(0.3, 0.5) * h), Vector2(a, r(0.4, 0.65) * h), 0.045, 0.06, 0.03, "beam")


## Plank shutters shut. Lamplight comes through the gap and a hole in each.
func shut() -> void:
	var a := w / 2
	frame(0.08, 0.05)
	var a_gap := maxf(b, 0.02) + 0.003 if b < 0.1 else b * 0.4 + 0.003
	if tone: k.picture(Vector3(-0.03, h - 0.06, a_gap), RIGHT * 0.06, Vector3.DOWN * (h - 0.14), "gap_" + tone, true)
	else: glass_part("hole", -0.04, 0.08, 0.04, h - 0.06, a_gap)
	var was := k.xf
	for s in [-1, 1]:
		k.xf = was * Transform3D(Basis(OUT, r(-0.012, 0.012)), Vector3(s * (a - 0.02), 0.09, maxf(b, 0.02) if b < 0.1 else b * 0.4))
		leaf(a - 0.047, h - 0.13, -s, true)
		k.xf = was


## Open shutters: one flat against the wall, one that hangs by its upper hinge. Small panes behind.
func ajar() -> void:
	frame(0.075, 0.05)
	var edge := 0.07 if framed else 0.0
	glass("plain", -w / 2 + edge, 0.08, w / 2 - edge, h - edge)
	grid(2, maxi(2, roundi(h / 0.4)), 0.035, 0.025, wood, edge)
	var one := clampf(w / 2, 0.26, 0.46)
	var bad: int = [-1, 1][k.rnd.randi() % 2]
	for s in [-1, 1]:
		var free: float = room.x if s < 0 else room.y
		if s == bad:
			if free > one + 0.2: hung(s, one, h - 0.08, 180, s * r(0.13, 0.2), -0.05)
			else: hung(s, one, h - 0.1, r(70, 105), s * r(0.05, 0.09))
		elif free > one + 0.06: hung(s, one, h - 0.08, 180)
		elif some(0.6): hung(s, one, h - 0.1, r(85, 115))


## Upright iron bars before a dark pane.
func bars() -> void:
	if framed: frame(0.1, 0.05, true, "beam_dark")
	var edge := 0.08 if framed else 0.0
	glass("soot", -w / 2 + edge, 0.08, w / 2 - edge, h - edge)
	var z := maxf(b * 0.5, 0.05)
	var n := maxi(3, roundi(w / 0.17))
	var bent := k.rnd.randi() % (n * 3)
	for i in n:
		var x := lerpf(-w / 2 + edge, w / 2 - edge, (i + 0.5) / n)
		var t := minf(h - edge, top(x)) + (0.02 if framed else 0.0)
		if i == bent:
			var m := Vector2(x + 0.05, h * 0.5)
			bar(Vector2(x, 0.06), m, 0.04, z, 0.035, "iron")
			bar(m, Vector2(x, t), 0.04, z, 0.035, "iron")
		else: bar(Vector2(x, 0.06), Vector2(x, t), 0.04, z, 0.035, "iron")
	for y in ([0.3, 0.72] if h > 0.9 else [0.52]):
		var x := minf(w / 2, half(h * y)) + (0.03 if framed else 0.0)
		bar(Vector2(-x, h * y), Vector2(x, h * y), 0.055, z + 0.03, 0.02, "iron")


## A wide low iron grid of sooty panes under a brick lintel. Some panes are out, one is stopped with a board, and a row tilts open.
func factory() -> void:
	var from := minf(b, 0.0)
	var cols := maxi(3, roundi(w / 0.21))
	var rows := maxi(2, roundi(h / 0.25))
	var a := w / 2 - 0.03
	glass_part("hole", -a, 0.07, a, h - 0.03, -0.002)
	var one := Vector2(2 * a / cols, (h - 0.1) / rows)
	var open := rows - 1 if some(0.5) and rows > 2 else -1
	var out := []
	for i in 1 + cols * rows / 9: out.append(k.rnd.randi() % (cols * rows))
	var parts := 2 if cols > 5 else 1
	for j in rows:
		var y := 0.07 + one.y * j
		if j == open:
			# The row of the vent hangs from its upper edge and leans out.
			var was := k.xf
			k.xf = was * Transform3D(Basis(RIGHT, -0.5), Vector3(0, y + one.y, 0.03))
			glass("soot", -a, -one.y, a, 0, 0.0)
			for i in cols + 1: bar(Vector2(-a + one.x * i, -one.y), Vector2(-a + one.x * i, 0), 0.022, 0.0, 0.02, "iron")
			bar(Vector2(-a, -one.y), Vector2(a, -one.y), 0.04, 0.0, 0.025, "iron")
			k.xf = was
			continue
		for i in cols:
			var n := j * cols + i
			if n == out[0]: glass_part("boards_a", -a + one.x * i, y, -a + one.x * (i + 1), y + one.y, 0.012)
			elif n not in out: continue
			else: glass_part("hole", -a + one.x * i, y, -a + one.x * (i + 1), y + one.y, 0.004)
	var high := h - 0.03 if open < 0 else 0.07 + one.y * open
	for p in parts: glass("soot", lerpf(-a, a, float(p) / parts), 0.07, lerpf(-a, a, (p + 1.0) / parts), high)
	for i in cols + 1: bar(Vector2(-a + one.x * i, 0.05), Vector2(-a + one.x * i, high), 0.03 if i % 3 else 0.045, 0.0, 0.03, "iron")
	for j in rows + 1:
		if open < 0 or j <= open: bar(Vector2(-a, 0.07 + one.y * j), Vector2(a, 0.07 + one.y * j), 0.03, 0.0, 0.026, "iron")
	for s in [-1, 1]: bar(Vector2(s * w / 2, 0.02), Vector2(s * w / 2, h), 0.06, from, 0.05 - from, "iron")
	if b < 0.05:
		k.block(Vector3(-w / 2 - 0.12, h - 0.01, from), Vector3(w / 2 + 0.12, h + 0.15, 0.07), stones, "eswud")
		k.block(Vector3(-w / 2 - 0.08, -0.03, from), Vector3(w / 2 + 0.08, 0.06, 0.1), stones, "eswud")


## The hole walled in to a slot, as for a store that needs air and no thief.
func slit() -> void:
	var s := 0.1
	var z := maxf(b - 0.05, 0.05)
	var y1 := top(s) - 0.12
	glass("plain", -s - 0.02, 0.14, s + 0.02, y1, z - 0.06)
	for e in [-1, 1]:
		# The jambs, splayed inward.
		var line := [Vector2(e * s, 0.0), Vector2(e * w / 2, 0.0)]
		for i in 5:
			var x: float = e * lerpf(w / 2, s, i / 4.0)
			line.append(Vector2(x, top(x)))
		k.surf(Vector3(0, 0, z), RIGHT, Vector3.DOWN, line.map(func(c: Vector2) -> Vector2: return Vector2(c.x, -c.y)), OUT, walling)
		k.patch(Vector3(e * s, 0, z), Vector3(e * s, top(s), z), Vector3(e * s * 0.8, top(s), 0), Vector3(e * s * 0.8, 0, 0), Vector3(-e, 0, 0.4), stones)
	k.block(Vector3(-s - 0.09, y1, 0), Vector3(s + 0.09, y1 + 0.13, z + 0.045), stones, "eswud")
	k.block(Vector3(-s - 0.07, 0.03, 0), Vector3(s + 0.07, 0.14, z + 0.06), stones, "eswud")
	if some(0.5): bar(Vector2(0, 0.12), Vector2(0, y1), 0.03, z * 0.5, 0.03, "iron")


## Rough boards nailed over a frame with broken glass.
func boarded() -> void:
	frame(0.08, 0.04)
	broken()
	var z := maxf(b, 0.045)
	var y := 0.14
	var i := 0
	while y < h - 0.02:
		var wide := r(0.15, 0.22)
		var lean: float = r(-0.07, 0.07) if i != 2 else r(0.12, 0.2) * [-1, 1][k.rnd.randi() % 2]
		var over := minf(0.11, minf(room.x, room.y) + 0.03)
		plank(Vector2(-w / 2 - over * r(0.3, 1), y - lean), Vector2(w / 2 + over * r(0.3, 1), y + lean), wide, z + 0.002 * i + (0.03 if i == 2 else 0.0), 0.03, "beam")
		y += wide + (r(0.0, 0.03) if some(0.65) else r(0.1, 0.2))
		i += 1


func broken() -> void:
	var edge := 0.07 if framed else 0.0
	dark()
	if tone: glass("plain", -w / 2 + edge, 0.08, w / 2 - edge, h - edge)
	else:
		for i in 2: k.picture(Vector3(-w / 2 + edge, lerpf(h - edge, 0.08, i / 2.0), 0.0), RIGHT * (w - 2 * edge), Vector3.DOWN * (h - edge - 0.08) / 2, "broken_dark")


## Walled up, a little behind the wall's face. A stovepipe comes out of some.
func bricked() -> void:
	if framed: frame(0.07, 0.03, true, "beam_dark")
	var z := 0.008 if framed else b * 0.55
	var edge := 0.06 if framed else 0.0
	var line := []
	if arched:
		for c in Kit.arch(w, h): line.append(Vector2(c.x, -c.y))
	else: line = [Vector2(-w / 2 + edge, 0), Vector2(-w / 2 + edge, edge - h), Vector2(w / 2 - edge, edge - h), Vector2(w / 2 - edge, 0)]
	k.surf(Vector3(0, 0, z), RIGHT, Vector3.DOWN, line, OUT, stones)
	# Some of the bricks stand out.
	for i in 4:
		var p := Vector2(r(-w / 2 + 0.1, w / 2 - 0.3), r(0.15, h * 0.75))
		k.block(Vector3(p.x, p.y, z), Vector3(p.x + r(0.16, 0.24), p.y + 0.1, z + r(0.015, 0.03)), stones, "eswu")
	if some(0.45):
		var x := r(-0.1, 0.1)
		var y := h * r(0.55, 0.65)
		k.pipe([Vector3(x, y, z), Vector3(x, y, maxf(b, 0) + 0.13), Vector3(x, y + 0.42, maxf(b, 0) + 0.13)], 0.06, "iron", 0.0)
		k.collar(Vector3(x, y + 0.45, maxf(b, 0) + 0.13), UP, 0.09, 0.04, "iron")


## Square panes of which one is stuffed with a rag, one mended with a board and one gone.
func rag() -> void:
	frame(0.085, 0.05)
	var edge := 0.075 if framed else 0.0
	glass("plain", -w / 2 + edge, 0.08, w / 2 - edge, h - edge)
	var cells := grid(2, 3 if h > 0.95 else 2, 0.045, 0.035, wood, edge)
	var order := range(cells.size())
	for i in order.size():
		var j := k.rnd.randi() % order.size()
		var was: int = order[i]
		order[i] = order[j]
		order[j] = was
	var c: Rect2 = cells[order[0]].grow(-0.015)
	glass_part("hole", c.position.x, c.position.y, c.end.x, c.end.y, 0.004)
	# The rag: a lump with a loose end that hangs out.
	var m := Vector3(c.get_center().x, c.get_center().y, 0.13)
	var ring := []
	for i in 7:
		var a := TAU * i / 7
		ring.append(Vector3(m.x + cos(a) * c.size.x * r(0.42, 0.52), m.y + sin(a) * c.size.y * r(0.4, 0.5), 0.02))
	for i in 7:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 7]
		k.fan([m, p, q], [Vector2(16, 4), Vector2(3 + i % 3 * 5, 28), Vector2(18 + i % 2 * 9, 27)], (p + q) / 2 - m + OUT * 0.25, "rag")
	k.patch(m + Vector3(-0.07, 0.0, -0.01), m + Vector3(0.05, 0.0, -0.01), m + Vector3(0.07, -0.26, -0.05), m + Vector3(-0.03, -0.3, -0.05), OUT, ["rag"])
	c = cells[order[1]].grow(0.015)
	k.block(Vector3(c.position.x, c.position.y, 0.0), Vector3(c.end.x, c.end.y, 0.05), ["boards_b"], "eswu")
	c = cells[order[2]].grow(-0.012)
	k.picture(Vector3(c.position.x, c.end.y, 0.006), RIGHT * c.size.x, Vector3.DOWN * c.size.y, "broken_dark")


## Sacking on a pole over an opening with no glass, drawn to one side.
func sacking() -> void:
	frame(0.075, 0.04)
	dark()
	if tone: glass("soot", -w / 2 + 0.06, 0.08, w / 2 - 0.06, h - 0.06, 0.0)
	var y := h - 0.02
	var z := maxf(b, 0.04) + 0.045
	k.beam(Vector3(-w / 2 - 0.1, y, z), Vector3(w / 2 + 0.1, y + 0.02, z), 0.045, 0.045, "beam", UP, "soude")
	var way: int = [-1, 1][k.rnd.randi() % 2]
	var cover := r(0.62, 1.0) * w
	var n := maxi(4, roundi(cover / 0.11))
	var q: Array = k.regions["sack"]
	for i in n:
		var p0: float = -way * w / 2 + way * cover * i / n
		var p1: float = -way * w / 2 + way * cover * (i + 1) / n
		var z0 := z + (0.045 if i % 2 else -0.005)
		var z1 := z + (-0.005 if i % 2 else 0.045)
		# It is hitched up toward its free side.
		var y0 := 0.02 + 0.35 * pow(float(i) / n, 2.0) + (0.03 if i % 2 else 0.0)
		var y1 := 0.02 + 0.35 * pow(float(i + 1) / n, 2.0) + (0.0 if i % 2 else 0.03)
		var u := float(i % 3) * 8
		for t in 2:
			var a0 := lerpf(y + 0.02, y0, t / 2.0)
			var a1 := lerpf(y + 0.02, y0, (t + 1) / 2.0)
			var c0 := lerpf(y + 0.02, y1, t / 2.0)
			var c1 := lerpf(y + 0.02, y1, (t + 1) / 2.0)
			k.fan([Vector3(p0, a0, z0), Vector3(p1, c0, z1), Vector3(p1, c1, z1), Vector3(p0, a1, z0)], [Vector2(u, 0), Vector2(u + 8, 0), Vector2(u + 8, q[3]), Vector2(u, q[3])], OUT, "sack")


## A shop's hatch: the lower board let down on chains as a counter, the upper one propped open.
func hatch() -> void:
	frame(0.09, 0.05, false)
	dark()
	if tone: glass("soot", -w / 2 + 0.07, 0.04, w / 2 - 0.07, h - 0.06)
	# A shelf inside with pots on it.
	bar(Vector2(-w / 2 + 0.07, h * 0.52), Vector2(w / 2 - 0.07, h * 0.52), 0.035, 0.002, 0.02, "beam_dark")
	for x in [-0.28, -0.12, 0.09, 0.27]: glass_part("hole", w * x - 0.05, h * 0.53, w * x + 0.05, h * 0.53 + r(0.09, 0.19), 0.006)
	var z := maxf(b, 0.0) + 0.03
	var deep := minf(0.24, 0.27 + minf(b, 0.0))
	k.block(Vector3(-w / 2 - 0.03, 0.0, z), Vector3(w / 2 + 0.03, 0.045, z + deep), ["boards_a"], "eswud")
	for s in [-1, 1]:
		k.beam(Vector3(s * w / 2, 0.04, z + deep - 0.03), Vector3(s * w / 2, h * 0.55, z), 0.018, 0.018, "iron", RIGHT, "soud")
		k.beam(Vector3(s * w * 0.36, h * 0.5, z), Vector3(s * w * 0.36, h - 0.1, z + deep * 0.75), 0.03, 0.03, "beam", RIGHT, "soud")
	k.patch(Vector3(-w / 2 - 0.05, h + 0.04, z), Vector3(w / 2 + 0.05, h + 0.04, z), Vector3(w / 2 + 0.05, h - 0.14, z + deep), Vector3(-w / 2 - 0.05, h - 0.14, z + deep), Vector3(0, 1, 0.5), ["boards_b"])
	k.patch(Vector3(-w / 2 - 0.05, h + 0.01, z), Vector3(w / 2 + 0.05, h + 0.01, z), Vector3(w / 2 + 0.05, h - 0.17, z + deep), Vector3(-w / 2 - 0.05, h - 0.17, z + deep), Vector3(0, -1, 0), ["dark_boards_a"])
	k.strip(Vector3(-w / 2 - 0.05, h - 0.155, z + deep), Vector3(w / 2 + 0.05, h - 0.155, z + deep), UP, 0.035, OUT, "beam")
	# What is for sale or for sorting: two bundles on the board.
	for x in [-w * 0.24, w * 0.2]: k.block(Vector3(x - 0.09, 0.045, z + 0.03), Vector3(x + 0.08, r(0.13, 0.2), z + deep - 0.05), ["sack" if x < 0 else "rag"], "eswu")


## The chapel's old glass, dull and dirty, with some of it out.
func church() -> void:
	glass("church", -w / 2, 0.0, w / 2, h, 0.0, "")
	for y in [0.32, 0.64]: bar(Vector2(-half(h * y), h * y), Vector2(half(h * y), h * y), 0.03, 0.01, 0.02, "iron")


## A hole behind a door or a hoist: only the dark.
func plain_dark() -> void: dark(0.0)


## Broken glass behind boards that the house already has.
func gone() -> void:
	frame(0.08, 0.04)
	broken()
