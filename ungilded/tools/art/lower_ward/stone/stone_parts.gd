extends "res://tools/art/lower_ward/timber/timber_parts.gd"
## Walls with deep openings, buttresses, wheels, stepped gables and cut stone, for the stone and brick houses.
## A wall is built in its own frame, see at_wall. An opening is a dictionary, see hole.

const HALL := ["hall_ab", "hall_bc"]
const HALL_FOOT := ["hall_foot_ab"]
const SHADE := ["stone_shade_ab"]
const TRIM := ["trim"]
const PIER := ["pier"]

## How far a window stands back in a stone wall.
const DEEP := 0.17


## x is the middle, y the sill, w and h the size. kind: lit, dim, dark, boarded, door, gate, none, room for a hole with no pane, or open for a hole that the caller fills.
func hole(x: float, y: float, w: float, h: float, kind := "dark", arched_head := false) -> Dictionary:
	return {"x": x, "y": y, "w": w, "h": h, "kind": kind, "arch": arched_head}


## A wall w wide from y0 to y1 with openings cut in it.
func stone_wall(w: float, y0: float, y1: float, tiles: Array, foot: Array, holes := [], edge := TRIM) -> void:
	var lines := [y0, y1]
	for o in holes: lines += [o.y, o.y + o.h]
	lines = lines.filter(func(y: float) -> bool: return y >= y0 and y <= y1)
	lines.sort()
	for i in lines.size() - 1:
		var a: float = lines[i]
		var b: float = lines[i + 1]
		if b - a < 0.005: continue
		var here := holes.filter(func(o: Dictionary) -> bool: return o.y < b - 0.002 and o.y + o.h > a + 0.002)
		here.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.x < q.x)
		var x := 0.0
		for o in here:
			piece(x, o.x - o.w / 2, a, b, tiles, foot)
			x = o.x + o.w / 2
		piece(x, w, a, b, tiles, foot)
	for o in holes: opening(o, tiles, foot, edge)


func piece(x0: float, x1: float, y0: float, y1: float, tiles: Array, foot: Array) -> void:
	if x1 - x0 < 0.005: return
	k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(x0, -y1), Vector2(x1, -y1), Vector2(x1, -y0), Vector2(x0, -y0)], OUT, tiles, foot)


func opening(o: Dictionary, tiles: Array, foot: Array, edge: Array) -> void:
	if o.kind == "open": return
	var line := Kit.arch(o.w, o.h) if o.arch else [Vector2(-o.w / 2, 0), Vector2(-o.w / 2, o.h), Vector2(o.w / 2, o.h), Vector2(o.w / 2, 0)]
	var at := Vector3(o.x, o.y, 0)
	var back := OUT * -DEEP
	if o.arch:
		# The wall's stones between the round head and the square hole.
		for i in range(1, line.size() - 2):
			var side: float = -o.w / 2 if i < line.size() / 2 else o.w / 2
			k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(o.x + side, -o.y - o.h), Vector2(o.x + line[i].x, -o.y - line[i].y), Vector2(o.x + line[i + 1].x, -o.y - line[i + 1].y)], OUT, tiles, foot)
	for i in line.size() - 1:
		var a := at + Vector3(line[i].x, line[i].y, 0)
		var b := at + Vector3(line[i + 1].x, line[i + 1].y, 0)
		var inward := at + Vector3(0, o.h * 0.4, 0) - (a + b) / 2
		k.patch(a, b, b + back, a + back, inward - UP * inward.y * 0.3, ["trim_dark"])
	k.patch(at + Vector3(-o.w / 2, 0, 0), at + Vector3(o.w / 2, 0, 0), at + Vector3(o.w / 2, 0, 0) + back, at + Vector3(-o.w / 2, 0, 0) + back, UP, edge)
	var region: String = {"lit": ["lit_arch_a", "lit_arch_b"][k.rnd.randi() % 2], "dim": "dim_arch", "door": "door", "gate": "boards_ab"}.get(o.kind, "dark_arch")
	var r: Array = k.regions[region]
	if o.kind != "room": k.fan(line.map(func(q: Vector2) -> Vector3: return at + back + Vector3(q.x, q.y, 0)), line.map(func(q: Vector2) -> Vector2: return Vector2((q.x / o.w + 0.5) * r[2], (1.0 - q.y / o.h) * r[3])), OUT, region, o.kind in ["lit", "dim"])
	if not o.kind in ["door", "gate"]: k.block(at + Vector3(-o.w / 2 - 0.12, -0.12, 0), at + Vector3(o.w / 2 + 0.12, 0.0, 0.13), edge, "eswud")
	if o.arch: ring(at + UP * (o.h - o.w / 2), o.w / 2, edge)
	elif edge == TRIM: k.block(at + Vector3(-o.w / 2 - 0.16, o.h, 0), at + Vector3(o.w / 2 + 0.16, o.h + 0.2, 0.07), edge, "eswud")
	if o.kind == "boarded":
		for i in 3:
			var y: float = o.y + o.h * (0.2 + i * 0.3)
			var t: float = [0.1, -0.14, 0.04][i]
			timber(Vector2(o.x - o.w * 0.68, y - t), Vector2(o.x + o.w * 0.68, y + t), 0.2, 0.05, "beam")


## A block of coursed stone. Its courses lie at the same heights on every side, so they meet at the corners.
func pier(a: Vector3, b: Vector3, tiles: Array, faces := "esw", wide_tiles := false) -> void:
	var s := b - a
	var at := Vector2(0.0 if wide_tiles else 0.17, ceilf(b.y) - b.y)
	for f in [["s", Vector3(a.x, b.y, b.z), RIGHT, s.x, OUT], ["e", b, Vector3.FORWARD, s.z, RIGHT], ["w", Vector3(a.x, b.y, a.z), OUT, s.z, Vector3.LEFT]]:
		if f[0] in faces: k.surf(f[1], f[2], Vector3.DOWN, [Vector2.ZERO, Vector2(f[3], 0), Vector2(f[3], s.y), Vector2(0, s.y)], f[4], tiles, [], at)


## Wedge stones round an arched head. c is the middle of the round.
func ring(c: Vector3, r: float, tiles: Array, thick := 0.21, proud := 0.07, count := 7) -> void:
	for i in count:
		var a0 := PI * (i + 0.04) / count
		var a1 := PI * (i + 0.96) / count
		var p := [Vector3(cos(a0), sin(a0), 0), Vector3(cos(a1), sin(a1), 0)]
		var more := 0.08 if i == count / 2 else 0.0
		var q := [c + p[0] * (r + thick + more), c + p[1] * (r + thick + more), c + p[1] * r, c + p[0] * r]
		var front := OUT * (proud + more * 0.5)
		k.patch(q[0] + front, q[1] + front, q[2] + front, q[3] + front, OUT, tiles, Vector2(0.12 * i, 0.1))
		k.patch(q[0], q[1], q[1] + front, q[0] + front, p[0] + p[1], tiles)
		for e in [[q[0], q[3], p[0] - p[1]], [q[1], q[2], p[1] - p[0]]]: k.patch(e[0], e[1], e[1] + front, e[0] + front, e[2], ["trim_dark"])


## A pier standing against the wall from y0 to y1; its top slopes back to the wall when it has a cap.
## turns: l or r when it also wraps the corner on its left or right, and the next wall's buttress makes the other half.
func buttress(x0: float, x1: float, y0: float, y1: float, out: float, cap := false, turns := "", tiles := PIER) -> void:
	var top := y1 - (out * 1.5 if cap else 0.0)
	var l := x0 - (out if turns == "l" else 0.0)
	var r := x1 + (out if turns == "r" else 0.0)
	pier(Vector3(l, y0, 0), Vector3(r, top, out), tiles, "s" + ("" if turns == "l" else "w") + ("" if turns == "r" else "e"))
	if not cap: return
	var lip := 0.05
	var a := [Vector3(l - lip, top, out + lip), Vector3(r + lip, top, out + lip), Vector3(x1 + (0.0 if turns == "r" else lip), y1, 0), Vector3(x0 - (0.0 if turns == "l" else lip), y1, 0)]
	k.patch(a[3], a[2], a[1], a[0], Vector3(0, 1, 1), TRIM)
	k.surf(Vector3(0, 0, out + lip), RIGHT, Vector3.DOWN, [Vector2(l - lip, -top), Vector2(r + lip, -top), Vector2(r + lip, 0.1 - top), Vector2(l - lip, 0.1 - top)], OUT, TRIM)
	if turns != "l": k.fan([a[0], a[3], Vector3(a[0].x, top, 0)], [Vector2(0, 30), Vector2(30, 0), Vector2(30, 30)], Vector3.LEFT, "trim")
	if turns != "r": k.fan([a[1], a[2], Vector3(a[1].x, top, 0)], [Vector2(0, 30), Vector2(30, 0), Vector2(30, 30)], RIGHT, "trim")


## A course of cut stone along the top of a floor, where the house is cut open.
func course(w: float, y: float, high := 0.2, out := 0.12, tiles := TRIM) -> void:
	var x := -out
	while x < w + out - 0.01:
		var long := minf(k.rnd.randf_range(0.8, 1.3), w + out - x)
		if w + out - x - long < 0.35: long = w + out - x
		var give := k.rnd.randf_range(0.0, 0.03)
		k.block(Vector3(x, y - high, 0), Vector3(x + long - 0.01, y, out - give), tiles, "eswud")
		x += long


## Big corner stones, long and short in turn. way: which way the wall runs from the corner at x.
func corner(x: float, way: int, y0: float, y1: float, tiles := TRIM) -> void:
	var y := y0
	var i := 0 if way > 0 else 1
	while y < y1 - 0.05:
		var h := minf(0.42, y1 - y)
		var long := 0.55 if i % 2 else 0.32
		k.block(Vector3(minf(x - way * 0.05, x + way * long), y, 0), Vector3(maxf(x - way * 0.05, x + way * long), y + h - 0.012, 0.05), tiles, "eswu")
		y += h
		i += 1


## Odd stones that stand out of the wall. keep: openings that they stay clear of.
func odd_stones(w: float, y0: float, y1: float, count: int, keep: Array) -> void:
	for i in count:
		var s := Vector2(k.rnd.randf_range(0.3, 0.62), k.rnd.randf_range(0.2, 0.28))
		var p := Vector2(k.rnd.randf_range(0.6, w - 1.2), k.rnd.randf_range(y0 + 0.2, y1 - 0.6))
		if keep.any(func(o: Dictionary) -> bool: return p.x < o.x + o.w / 2 + 0.3 and p.x + s.x > o.x - o.w / 2 - 0.3 and p.y < o.y + o.h + 0.35 and p.y + s.y > o.y - 0.2): continue
		k.block(Vector3(p.x, p.y, 0), Vector3(p.x + s.x, p.y + s.y, 0.05), TRIM, "eswu")


## A spoked wheel flat against a wall, its middle at c. The rim is one metal and the spokes another.
func wheel(c: Vector3, r: float, thick: float, spokes: int, rim := "copper", arms := "iron") -> void:
	var n := 18
	var wide := r * 0.2
	for i in n:
		var a := Vector3(cos(TAU * i / n), sin(TAU * i / n), 0)
		var b := Vector3(cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n), 0)
		var z := OUT * thick / 2
		var t := Vector2(0.21 * i, 0.05)
		k.patch(c + a * r + z, c + b * r + z, c + b * (r - wide) + z, c + a * (r - wide) + z, OUT, [rim], t)
		k.patch(c + a * r - z, c + b * r - z, c + b * r + z, c + a * r + z, a + b, [rim], t)
		k.patch(c + a * (r - wide) - z, c + b * (r - wide) - z, c + b * (r - wide) + z, c + a * (r - wide) + z, -a - b, [arms], t)
		if i % 2 == 0:
			var m := c + (a + b).normalized() * (r - wide / 2) + z
			k.block(m - Vector3(0.035, 0.035, 0), m + Vector3(0.035, 0.035, 0.03), [arms], "eswu")
	for i in spokes:
		var a := Vector3(cos(TAU * i / spokes), sin(TAU * i / spokes), 0)
		k.beam(c + a * 0.1, c + a * (r - wide * 0.8), 0.1, 0.08, arms, OUT, "sou")
	k.collar(c, OUT, 0.17, thick * 1.8, rim, 8)
	k.collar(c + OUT * thick, OUT, 0.09, 0.12, arms, 6)


## Double loading doors in a stone wall; one leaf stands open. x is the middle, y the sill. The hole behind an open pair is of kind room.
func loading_door(x: float, y: float, w: float, h: float, open := true) -> void:
	var back := -DEEP * 0.6
	for s in [-1, 1]:
		if s == 1 and open: continue
		k.picture(Vector3(x + (0.0 if s == 1 else -w / 2), y + h, back), RIGHT * w / 2, Vector3.DOWN * h, "door")
	if open:
		k.picture(Vector3(x - w / 2, y + h, -DEEP), RIGHT * w, Vector3.DOWN * h, "dark")
		under(Transform3D(Basis(UP, -0.5), Vector3(x + w / 2 + 0.02, y, 0.06)), func() -> void:
			k.picture(Vector3(0, h - 0.04, 0.0), RIGHT * w / 2, Vector3.DOWN * (h - 0.06), "door")
			k.block(Vector3(0, 0.02, -0.05), Vector3(w / 2, h - 0.04, -0.002), ["beam_dark"], "ewun"))
	for s in [-1, 1]: k.beam(Vector3(x + s * (w / 2 + 0.07), y, 0.05), Vector3(x + s * (w / 2 + 0.07), y + h, 0.05), 0.17, 0.12, "beam", OUT, "sou")
	k.beam(Vector3(x - w / 2 - 0.26, y + h + 0.1, 0.07), Vector3(x + w / 2 + 0.26, y + h + 0.1, 0.07), 0.18, 0.24, "beam")
	k.beam(Vector3(x - w / 2 - 0.2, y - 0.06, 0.16), Vector3(x + w / 2 + 0.2, y - 0.06, 0.16), 0.36, 0.12, "beam")
	for s in [-1, 1]: k.beam(Vector3(x + s * w * 0.4, y - 0.5, 0.02), Vector3(x + s * w * 0.4, y - 0.1, 0.28), 0.1, 0.1, "beam", UP, "sod")


## A stepped gable, w wide and rise high from y 0, standing up past the roof behind it.
func stepped_gable(w: float, rise: float, tiles: Array, steps := 6) -> void:
	var half := w / 2
	var run := half / steps
	for i in steps:
		var y0 := rise * i / steps
		var y1 := rise * (i + 1) / steps + 0.32
		var x := run * i
		piece(x, w - x, y0 if i == 0 else y0 + 0.32, y1, tiles, [])
		k.surf(Vector3(0, 0, -0.42), RIGHT, Vector3.DOWN, [Vector2(x, -y1), Vector2(w - x, -y1), Vector2(w - x, -y0), Vector2(x, -y0)], Vector3.FORWARD, tiles)
		for s in [-1, 1]:
			var e: float = half + s * (half - x)
			k.patch(Vector3(e, y1, -0.42), Vector3(e, y1, 0), Vector3(e, y0, 0), Vector3(e, y0, -0.42), RIGHT * s, tiles)
			var inner: float = e - s * (run if i < steps - 1 else run)
			k.block(Vector3(minf(e + s * 0.07, inner), y1, -0.49), Vector3(maxf(e + s * 0.07, inner), y1 + 0.13, 0.08), TRIM, "neswud")


## An older wall that the house was built onto: two metres of big close blocks from x0, a little behind the wall's face.
## The wall leaves it open, see old_hole. The house's rough stones close over its top and bite into its ends.
const OLD := Vector2(2.0, 1.4375)
const OLD_BACK := -0.05


func old_hole(x0: float) -> Dictionary: return hole(x0 + OLD.x / 2, 0, OLD.x, OLD.y, "open")


func old_stonework(x0: float) -> void:
	k.picture(Vector3(x0, OLD.y, OLD_BACK), RIGHT * OLD.x, Vector3.DOWN, "old_top")
	k.picture(Vector3(x0, OLD.y - 1.0, OLD_BACK), RIGHT * OLD.x, Vector3.DOWN * (OLD.y - 1.0), "old_low")
	for s in [0, 1]:
		var y := 0.0
		var reaches: Array = [[0.3, 0.12, 0.36, 0.16, 0.42], [0.1, 0.26, 0.14, 0.32, 0.2]][s]
		for i in reaches.size():
			var high: float = [0.3, 0.26, 0.31, 0.27, 0.32][i]
			var a: float = x0 - 0.12 if s == 0 else x0 + OLD.x - reaches[i]
			bite(a, y, a + (reaches[i] + 0.12 if s == 0 else reaches[i]), y + high)
			y += high
	var x := x0 + 0.25
	for q in [[0.34, 0.17], [0.27, 0.34], [0.4, 0.12], [0.3, 0.24], [0.36, 0.09]]:
		bite(x, OLD.y - q[1], x + q[0], OLD.y + 0.06)
		x += q[0]


## One of the house's rough stones, laid over the edge of the older wall.
func bite(a: float, y0: float, b: float, y1: float) -> void:
	k.block(Vector3(a, y0, OLD_BACK), Vector3(b - 0.012, y1 - 0.012, k.rnd.randf_range(0.012, 0.035)), TRIM, "eswud")


## A hoist: a beam on a strut under a tin hood, with a wheel, a rope and a sack. x is its middle, y its underside, out its length.
func hoist(x: float, y: float, out: float, drop: float) -> void:
	k.beam(Vector3(x, y, -0.3), Vector3(x, y + 0.08, out), 0.22, 0.24, "beam")
	k.beam(Vector3(x, y - 0.7, 0.0), Vector3(x, y - 0.05, out * 0.55), 0.15, 0.15, "beam", UP, "sod")
	k.patch(Vector3(x - 0.42, y + 0.5, 0), Vector3(x + 0.42, y + 0.5, 0), Vector3(x + 0.46, y + 0.26, out + 0.12), Vector3(x - 0.46, y + 0.26, out + 0.12), Vector3(0, 1, 0.2), TIN)
	k.patch(Vector3(x - 0.42, y + 0.49, 0), Vector3(x + 0.42, y + 0.49, 0), Vector3(x + 0.46, y + 0.25, out + 0.12), Vector3(x - 0.46, y + 0.25, out + 0.12), Vector3(0, -1, -0.2), DARK)
	k.strip(Vector3(x - 0.46, y + 0.23, out + 0.12), Vector3(x + 0.46, y + 0.23, out + 0.12), UP, 0.07, OUT, "iron")
	var z := out - 0.2
	k.collar(Vector3(x, y - 0.12, z), RIGHT, 0.18, 0.09)
	k.pipe([Vector3(x, y - 0.05, z), Vector3(x, y - drop, z)], 0.022, "rag", 0.0, 3)
	rings(Vector3(x, y - drop - 0.92, z), [[0.0, 0.14, 0.0], [0.05, 0.2, 0.0], [0.3, 0.23, 0.0], [0.62, 0.17, 0.0], [0.78, 0.055, 0.0], [0.92, 0.12, 0.0]], ["sack"])
	k.collar(Vector3(x, y - drop - 0.14, z), UP, 0.07, 0.05, "rag")


## The timber dormer, with the undersides of its little roof.
func dormer(o: Vector3, w: float, run: float, tiles: Array, lit: int) -> void:
	super(o, w, run, tiles, lit)
	under(Transform3D(Basis.IDENTITY, o), func() -> void:
		var peak := 0.95 + w * 0.75
		for s in [-1, 1]: k.fan([Vector3(0, peak + 0.03, 0.26), Vector3(s * (w / 2 + 0.2), 0.73, 0.26), Vector3(s * (w / 2 + 0.2), 0.73, -0.3), Vector3(0, peak + 0.03, -0.3)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3(-s, -1, 0), "dark"))
