extends "timber_parts.gd"
## What the ward's trades build onto their houses: the cooper's shop, the washhouse, the drying lofts, the back of the common oven, the pass clerk's hatch, the old chapel's porch.
## Each is drawn in a wall's own frame, see at_wall.

const KING := ["king"]
const TRIM := ["king_trim"]


# ---------------------------------------------------------------- small things

## A hoop hung flat against the wall.
func hoop(c: Vector3, r: float, wide := 0.06, region := "iron", n := 20) -> void:
	for i in n:
		var a := Vector3(cos(TAU * i / n), sin(TAU * i / n), 0)
		var b := Vector3(cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n), 0)
		var way := ((a + b) / 2).normalized()
		k.strip(c + a * r, c + b * r, OUT, wide, way, region)
		k.strip(c + a * (r - 0.018), c + b * (r - 0.018), OUT, wide, -way, region)
		k.strip(c + a * (r - 0.009) + OUT * wide / 2, c + b * (r - 0.009) + OUT * wide / 2, way, 0.022, OUT, region)


## Finished hoops on one peg. Each hangs from its top, so they part at the bottom.
func hoops(peg: Vector2, sizes: Array) -> void:
	for i in sizes.size():
		hoop(Vector3(peg.x + (i % 2) * 0.03, peg.y - sizes[i] + 0.02, 0.06 + 0.075 * (sizes.size() - 1 - i)), sizes[i], 0.055, "edge" if i % 2 else "iron")
	k.beam(Vector3(peg.x, peg.y, 0), Vector3(peg.x, peg.y + 0.03, 0.09 + 0.075 * sizes.size()), 0.05, 0.05, "beam", UP, "soude")


## A barrel being raised: the foot is hooped tight and the staves still stand apart at the top.
func raised(at: Vector3, r: float, h: float) -> void:
	var n := 13
	for i in n:
		var t := TAU * i / n
		var way := Vector3(cos(t), 0, sin(t))
		var side := Vector3(-way.z, 0, way.x)
		var low := [at + way * r * 0.86, at + way * r * 1.02 + UP * h * 0.42, at + way * r * 1.5 + UP * h * (1.0 + 0.05 * (i * 5 % 3))]
		var half := [PI * r * 0.84 / n, PI * r * 1.0 / n, 0.052]
		for s in 2:
			for q in [[way, 0.0], [-way, -0.025]]:
				k.strip(low[s] + way * q[1], low[s + 1] + way * q[1], side, half[s] + half[s + 1], q[0], "edge" if i % 4 else "beam")
	for q in [[0.1, 0.97], [0.38, 1.08]]: turned(at, [[h * q[0] - 0.03, r * q[1] + 0.012], [h * q[0] + 0.03, r * (q[1] + 0.02) + 0.012]], ["iron"], "", 0.0)


## The bowl of the copper. list: [height, radius, row of the picture], from the foot up.
func bowl(at: Vector3, list: Array) -> void:
	var n := 16
	for s in list.size() - 1:
		for i in n:
			var way := func(j: int) -> Vector3: return Vector3(cos(TAU * j / n), 0, sin(TAU * j / n))
			var p := func(j: int, q: Array) -> Vector3: return at + way.call(j) * q[1] + UP * q[0]
			var u := float(i % 8) * 8
			k.fan([p.call(i, list[s + 1]), p.call(i + 1, list[s + 1]), p.call(i + 1, list[s]), p.call(i, list[s])], [Vector2(u, list[s + 1][2]), Vector2(u + 8, list[s + 1][2]), Vector2(u + 8, list[s][2]), Vector2(u, list[s][2])], (way.call(i) + way.call(i + 1)).normalized(), "kettle")


## A round thing that stands up. rings: [height, radius] from the foot up. lid: what closes the top, or nothing.
func turned(at: Vector3, list: Array, tiles: Array, lid := "", bend := 0.1) -> void:
	rings(at, list.map(func(q: Array) -> Array: return [q[0], q[1], 0.0]), tiles, Vector3.ZERO, bend)
	if lid == "": return
	var top: Array = list[-1]
	var ring := range(8).map(func(i: int) -> Vector3: return at + Vector3(cos(TAU * (i + 0.5) / 8) * top[1], top[0], sin(TAU * (i + 0.5) / 8) * top[1]))
	k.fan(ring, ring.map(func(p: Vector3) -> Vector2: return Vector2(8, 8) + Vector2(p.x - at.x, p.z - at.z) * 20), UP, lid)


## The open top of a tub or copper: its rim, dark water inside it, and a heap of wet washing.
func wash_top(at: Vector3, r: float, rim: String, over := false) -> void:
	var ring := func(q: float, y: float) -> Array: return range(16).map(func(i: int) -> Vector3: return at + Vector3(cos(TAU * i / 16) * q, y, sin(TAU * i / 16) * q))
	var wide: Array = ring.call(r, 0.0)
	var slim: Array = ring.call(r - 0.06, 0.0)
	for i in 16:
		var j := (i + 1) % 16
		k.fan([wide[i], wide[j], slim[j], slim[i]], [Vector2(0, 0), Vector2(10, 0), Vector2(10, 2), Vector2(0, 2)], UP, rim)
	var water: Array = ring.call(r - 0.06, -0.01)
	k.fan(water, water.map(func(p: Vector3) -> Vector2: return Vector2(8, 8) + Vector2(p.x - at.x, p.z - at.z) * 14), UP, "dark")
	# Wet cloth lying flat in the water, and one piece hung over the rim to drip.
	for shape in [[[-0.8, 0.1], [-0.35, -0.25], [0.1, -0.1], [0.5, -0.3], [0.62, 0.05], [0.15, 0.3], [-0.2, 0.2], [-0.5, 0.5]], [[0.05, 0.6], [0.45, 0.4], [0.7, 0.45], [0.4, 0.72]]]:
		var flat: Array = shape.map(func(q: Array) -> Vector3: return at + Vector3(q[0] * r, 0.0, q[1] * r))
		k.fan(flat, flat.map(func(p: Vector3) -> Vector2: return Vector2(20, 20) + Vector2(p.x - at.x, p.z - at.z) * 32), UP, "linen")
	for i in range(4, 6) if over else []:
		var lip: Array = [wide[i], wide[i + 1], slim[i + 1], slim[i]].map(func(p: Vector3) -> Vector3: return p + UP * 0.015)
		k.fan(lip, [Vector2(0, 4), Vector2(8, 4), Vector2(8, 0), Vector2(0, 0)], UP, "linen")
		var way: Vector3 = ((wide[i] + wide[i + 1]) / 2 - at).normalized()
		var foot := func(j: int) -> Vector3: return wide[j] + (wide[j] - at).normalized() * 0.04 + Vector3.DOWN * (0.3 + 0.07 * (j * 3 % 4))
		k.patch(lip[1], lip[0], foot.call(i), foot.call(i + 1), way, ["linen"], Vector2(0.25 * (i - 3), 0))


## A barrel with four hoops, h high and r wide at the belly. open: no lid, and dark inside.
func barrel(at: Vector3, r: float, h: float, open := false) -> void:
	turned(at, [[0, r * 0.8], [h * 0.5, r], [h, r * 0.8]], ["boards_c"], "dark" if open else "edge")
	for q in [0.1, 0.32, 0.68, 0.9]:
		var wide := r * lerpf(1.0, 0.8, absf(q - 0.5) * 2.0) + 0.012
		turned(at, [[h * q - 0.03, wide], [h * q + 0.03, wide]], ["iron"], "", 0.0)


## A washed sheet over a rail, its upper edge at y. It hangs in folds and its hem is uneven.
func linen(x: float, y: float, w: float, long: float, z: float) -> void:
	var n := maxi(2, roundi(w / 0.26))
	var top := []
	var hem := []
	for i in n + 1:
		var fold := 0.045 * (1 if i % 2 else -1)
		top.append(Vector3(x + w * i / n, y, z + fold * 0.3))
		hem.append(Vector3(x + w * i / n + k.rnd.randf_range(-0.02, 0.02), y - long + k.rnd.randf_range(-0.07, 0.07), z + fold))
	for i in n: k.patch(top[i], top[i + 1], hem[i + 1], hem[i], Vector3(0.3 if i % 2 else -0.3, 0, 1), ["linen"], Vector2(w * i / n + x, 0))


## A stretched skin hung by the hind legs: neck down, four legs out to the sides.
func hide(c: Vector3, w: float, h: float, region := "sack") -> void:
	var p := [Vector2(-0.5, 0.5), Vector2(-0.2, 0.42), Vector2(0, 0.5), Vector2(0.2, 0.42), Vector2(0.5, 0.5), Vector2(0.36, 0.2), Vector2(0.34, -0.12), Vector2(0.5, -0.3), Vector2(0.22, -0.32), Vector2(0.1, -0.5), Vector2(-0.1, -0.5), Vector2(-0.22, -0.32), Vector2(-0.5, -0.3), Vector2(-0.34, -0.12), Vector2(-0.36, 0.2)]
	var out := p.map(func(q: Vector2) -> Vector3: return c + Vector3(q.x * w, q.y * h, 0))
	for i in p.size():
		var j := (i + 1) % p.size()
		k.fan([c, out[i], out[j]], [Vector2(16, 16), Vector2(16, 16) + p[i] * Vector2(30, -30), Vector2(16, 16) + p[j] * Vector2(30, -30)], OUT, region)


## The room behind an opening from x a to b, from floor y0 up to y1, d deep. lit: its walls glow with the light inside.
func recess(a: float, b: float, y0: float, y1: float, d: float, back: Array, floor_tiles: Array, lit := false) -> void:
	k.alight = lit
	at_wall(Vector3(a, 0, -d), "s", func() -> void: k.sheet(b - a, y0, y1, back))
	at_wall(Vector3(a, 0, 0), "e", func() -> void: k.sheet(d, y0, y1, back))
	at_wall(Vector3(b, 0, -d), "w", func() -> void: k.sheet(d, y0, y1, back))
	k.block(Vector3(a, y0, -d), Vector3(b, y0 + 0.02, 0.0), floor_tiles, "u")
	k.alight = false
	k.block(Vector3(a, y1 - 0.01, -d), Vector3(b, y1, 0), DARK, "d")


## A wall w wide and h high with an opening from x a to b, y0 to y1.
func pierced(w: float, h: float, a: float, b: float, y0: float, y1: float, tiles: Array, foot := []) -> void:
	k.sheet(a, 0, h, tiles, foot)
	k.sheet(w - b, 0, h, tiles, foot, 0, b)
	if y0 > 0: k.sheet(b - a, 0, y0, tiles, foot, 0, a)
	k.sheet(b - a, y1, h, tiles, [], 0, a)


## The line of a pointed opening, w wide and h high, from the left foot over the top to the right foot.
static func pointed(w: float, h: float, steps := 4) -> Array:
	var line := [Vector2(-w / 2, 0)]
	var spring := h - w * 0.866
	for i in steps + 1: line.append(Vector2(w / 2 - w * cos(PI / 3 * i / steps), spring + w * sin(PI / 3 * i / steps)))
	for i in range(steps - 1, -1, -1): line.append(Vector2(-w / 2 + w * cos(PI / 3 * i / steps), spring + w * sin(PI / 3 * i / steps)))
	line.append(Vector2(w / 2, 0))
	return line


## Cut stones round an opening. line and outer have the same number of corners. The stones stand proud, and go back by deep.
func surround_stones(c: Vector2, line: Array, outer: Array, proud: float, deep: float, tiles: Array) -> void:
	for i in line.size() - 1:
		var p := [outer[i], outer[i + 1], line[i + 1], line[i]].map(func(q: Vector2) -> Vector3: return Vector3(c.x + q.x, c.y + q.y, proud))
		k.patch(p[0], p[1], p[2], p[3], OUT, tiles)
		var mid := Vector3(c.x, c.y + 0.9, proud)
		k.patch(p[3], p[2], p[2] - OUT * (proud + deep), p[3] - OUT * (proud + deep), mid - (p[2] + p[3]) / 2, tiles)


## A tall pointed window. fill: brick when it has been walled up, otherwise the picture of its glass.
func lancet(x: float, y: float, w: float, h: float, fill: String) -> void:
	var line := pointed(w, h, 3)
	surround_stones(Vector2(x, y), line, pointed(w + 0.26, h + 0.19, 3), 0.05, 0.0, TRIM)
	if fill == "brick":
		k.surf(Vector3(x, y, 0.012), RIGHT, Vector3.DOWN, line.map(func(q: Vector2) -> Vector2: return q * Vector2(1, -1)), OUT, BRICK)
	else:
		var r: Array = k.regions[fill]
		k.fan(line.map(func(q: Vector2) -> Vector3: return Vector3(x + q.x, y + q.y, 0.012)), line.map(func(q: Vector2) -> Vector2: return Vector2((q.x / w + 0.5) * r[2], (1.0 - q.y / h) * r[3])), OUT, fill, fill != "dark")
	k.block(Vector3(x - w / 2 - 0.2, y - 0.1, 0), Vector3(x + w / 2 + 0.2, y, 0.12), TRIM, "esuwd")


# ---------------------------------------------------------------- the cooper

## A lean-to roof of shingles on struts, x to x + w along the wall, with its lower edge at y and out from the wall.
func pent(x: float, w: float, y: float, out: float, high: float) -> void:
	var n := 4
	var top := []
	var low := []
	for i in n + 1:
		var sag := sin(PI * i / n) * 0.05
		top.append(Vector3(x + w * i / n, y + high, 0.02))
		low.append(Vector3(x + w * i / n, y + 0.08 - sag + k.rnd.randf_range(-0.015, 0.015), out))
	for i in n:
		k.patch(top[i], top[i + 1], low[i + 1], low[i], Vector3(0, 1, 0.6), SHINGLE, Vector2(w * i / n, 0))
		k.patch(low[i] - UP * 0.07, low[i + 1] - UP * 0.07, top[i + 1] - UP * 0.07, top[i] - UP * 0.07, Vector3(0, -1, -0.5), DARK)
		k.strip(low[i] - UP * 0.04, low[i + 1] - UP * 0.04, UP, 0.09, OUT, "beam")
	for i in [0, n]: k.beam(top[i] - UP * 0.05, low[i] - UP * 0.05, 0.08, 0.12, "beam", UP, "sod")


## The open front of the cooper's shop, a to b, h high, on three posts.
func cooper_shop(a: float, b: float, h: float) -> void:
	var mid := (a + b) / 2
	recess(a, b, 0, h, 1.2, ["boards_soot_ab"], ["boards_b"])
	for x in [a, mid, b]:
		k.beam(Vector3(x, 0, 0.05), Vector3(x + 0.03, h, 0.05), 0.2, 0.18, "beam", OUT, "sou")
		k.block(Vector3(x - 0.16, 0, 0), Vector3(x + 0.16, 0.16, 0.2), ["stone_pier"], "esuw")
	k.beam(Vector3(a - 0.3, h + 0.06, 0.06), Vector3(b + 0.3, h + 0.06, 0.06), 0.24, 0.22, "beam", UP, "soude")
	for x in [[a, 1], [mid, -1], [mid, 1], [b, -1]]: k.beam(Vector3(x[0], h - 0.42, 0.06), Vector3(x[0] + x[1] * 0.4, h - 0.02, 0.06), 0.1, 0.1, "beam", OUT, "sou")
	# The bench along the back, with a tub in the making, a mallet and shavings under it.
	k.block(Vector3(a + 0.35, 0.72, -1.05), Vector3(mid + 0.55, 0.81, -0.5), ["edge"], "esu")
	for x in [a + 0.45, mid + 0.42]: k.beam(Vector3(x, 0, -0.56), Vector3(x, 0.72, -0.56), 0.11, 0.1, "beam", OUT, "sou")
	turned(Vector3(mid - 0.35, 0.81, -0.76), [[0, 0.17], [0.34, 0.21]], ["boards_c"], "dark")
	turned(Vector3(mid - 0.35, 0.81, -0.76), [[0.08, 0.195], [0.14, 0.205]], ["iron"], "", 0.0)
	k.beam(Vector3(a + 0.75, 0.86, -0.72), Vector3(a + 1.05, 0.86, -0.6), 0.05, 0.05, "edge", UP, "sou")
	k.block(Vector3(a + 0.98, 0.81, -0.7), Vector3(a + 1.12, 0.95, -0.5), ["beam"], "esu")
	for i in 9:
		var p := Vector3(k.rnd.randf_range(a + 0.3, b - 0.5), 0.03, k.rnd.randf_range(-0.7, 0.05))
		k.strip(p, p + Vector3(k.rnd.randf_range(0.1, 0.25), 0, k.rnd.randf_range(-0.12, 0.12)), OUT, 0.06, UP, "edge")
	# Staves stand against the right end, split and pale. A barrel is done and one waits for its lid.
	for i in 6:
		var x := b - 0.95 + i * 0.13
		k.beam(Vector3(x, 0.02, -0.3 - (i % 2) * 0.1), Vector3(x + 0.04, 1.2 + (i * 5 % 3) * 0.1, -0.72 - (i % 2) * 0.1), 0.115, 0.03, "edge" if i % 3 else "beam", Vector3.BACK, "sou")
	barrel(Vector3(a + 0.6, 0, -0.14), 0.28, 0.74)
	raised(Vector3(b - 0.72, 0, -0.2), 0.32, 1.0)
	# Hoops on pegs, on the wall beside the opening and on the posts.
	hoops(Vector2(a - 0.44, 1.6), [0.36, 0.26, 0.16])
	hoops(Vector2(mid + 0.02, 1.62), [0.27, 0.18])
	hoops(Vector2(b + 0.36, 1.72), [0.32, 0.22])
	k.lantern(Vector3(mid + 0.85, h - 0.08, -0.02))
	k.lantern(Vector3(a + 0.7, h - 0.3, -0.7))


# ---------------------------------------------------------------- the washhouse

## The washhouse door, in the wall's own metres: its middle, width and height. The leaf hangs on the left and is thrown back against the wall, so that the lit room shows from the street.
const WASH_DOOR := [1.21, 0.9, 1.85]
const WASH_LEAF_OUT := 0.12
const WASH_LEAF_OPEN := 162.0


## The people's door on the left, and beside it a low arch from x a to b, h high at the crown, where the copper stands. The room behind both is lit, and wet.
func wash_front(w: float, h: float, a: float, b: float, top: float) -> void:
	var mid := (a + b) / 2
	var r := (b - a) / 2
	var line := [Vector2(-r, 0)]
	var outer := [Vector2(-r - 0.26, 0)]
	for i in 9:
		var t := PI - PI * i / 8
		line.append(Vector2(cos(t) * r, top - 0.42 + sin(t) * 0.42))
		outer.append(Vector2(cos(t) * (r + 0.26), top - 0.42 + sin(t) * 0.66))
	line.append(Vector2(r, 0))
	outer.append(Vector2(r + 0.26, 0))
	var c: float = WASH_DOOR[0]
	var half: float = WASH_DOOR[1] / 2
	var way := Kit.arch(WASH_DOOR[1], WASH_DOOR[2], 6)
	k.sheet(c - half, 0, h, STONE, STONE_FOOT)
	k.sheet(a - c - half, 0, h, STONE, STONE_FOOT, 0, c + half)
	k.sheet(w - b, 0, h, STONE, STONE_FOOT, 0, b)
	for q in [[mid, line], [c, way]]:
		for i in range(1, q[1].size() - 2):
			var p: Vector2 = q[1][i]
			var n: Vector2 = q[1][i + 1]
			k.surf(Vector3(q[0], 0, 0), RIGHT, Vector3.DOWN, [Vector2(p.x, -h), Vector2(n.x, -h), Vector2(n.x, -n.y), Vector2(p.x, -p.y)], OUT, STONE)
	surround_stones(Vector2(mid, 0), line, outer, 0.1, 0.12, ["stone_c"])
	surround_stones(Vector2(c, 0), way, Kit.arch(WASH_DOOR[1] + 0.34, WASH_DOOR[2] + 0.17, 6), 0.09, 0.22, ["stone_b"])
	# The room is 4 mm wider each way than the openings, so that its walls lie behind the stones.
	recess(c - half - 0.004, b + 0.004, 0, top, 2.5, ["plaster_a"], ["stone_c"])
	# What stands inside stands where the room w6_washhouse has it: the copper on its fire, the tub, and two sheets on the rail.
	var pot := 2.8
	turned(Vector3(pot, 0, -0.82), [[0, 0.52], [0.5, 0.5]], BRICK, "coal")
	bowl(Vector3(pot, 0.46, -0.82), [[0.0, 0.38, 19], [0.12, 0.47, 14], [0.24, 0.49, 8], [0.35, 0.46, 3], [0.38, 0.52, 2], [0.41, 0.5, 0]])
	wash_top(Vector3(pot, 0.87, -0.82), 0.5, "kettle", true)
	k.picture(Vector3(pot - 0.18, 0.42, -0.32), RIGHT * 0.36, Vector3.DOWN * 0.3, "lamp", true)
	for x in [pot - 0.18, pot, pot + 0.18]: k.beam(Vector3(x, 0.08, -0.31), Vector3(x, 0.46, -0.31), 0.04, 0.03, "iron", OUT, "sou")
	k.beam(Vector3(pot - 0.15, 0.7, -0.7), Vector3(pot + 0.13, 1.35, -0.5), 0.06, 0.05, "edge", OUT, "sou")
	var tub := Vector3(pot - 0.12, 0, -1.78)
	turned(tub, [[0, 0.3], [0.5, 0.4]], ["boards_c"])
	wash_top(tub + UP * 0.5, 0.4, "edge")
	for y in [0.12, 0.38]: turned(tub, [[y - 0.03, 0.325 + y * 0.2], [y + 0.03, 0.335 + y * 0.2]], ["iron"], "", 0.0)
	k.beam(Vector3(c - half, 1.96, -2.3), Vector3(b, 1.96, -2.3), 0.05, 0.05, "beam", UP, "sod")
	linen(1.12, 1.98, 0.8, 0.54, -2.25)
	linen(1.95, 1.98, 0.5, 0.46, -2.25)
	k.lantern(Vector3(pot, 2.02, -0.82))
	# The lamp for the door, on an arm between the two.
	k.beam(Vector3(1.86, 2.2, 0), Vector3(1.86, 2.17, 0.27), 0.03, 0.04, "iron", UP, "soud")
	k.lantern(Vector3(1.86, 2.15, 0.24))
	# The arch's sill, worn and wet, and the water that runs off it.
	k.block(Vector3(a + 0.02, 0, 0), Vector3(b + 0.2, 0.09, 0.29), ["stone_shade_a"], "esuw", ["stone_b"])
	k.block(Vector3(mid - 0.45, 0.03, 0.28), Vector3(mid + 0.3, 0.092, 0.295), ["slate_a"], "su")
	# The doorstep, hollow in the middle where people tread.
	k.block(Vector3(c - half - 0.17, 0, 0), Vector3(c - 0.24, 0.11, 0.36), ["stone_c"], "esuw")
	k.block(Vector3(c - 0.24, 0, 0), Vector3(c + 0.2, 0.085, 0.345), ["stone_c"], "su")
	k.block(Vector3(c + 0.2, 0, 0), Vector3(c + half + 0.17, 0.11, 0.36), ["stone_c"], "esuw")


## The leaf of that door. Origin: the foot of its hinge, and it reaches to the right when it is shut.
func wash_leaf() -> void:
	var w: float = WASH_DOOR[1] - 0.02
	var line := Kit.arch(w, WASH_DOOR[2] - 0.02, 6)
	var shape := line.map(func(q: Vector2) -> Vector2: return Vector2(q.x + w / 2, -maxf(q.y, 0.03)))
	k.surf(Vector3(0, 0, 0.025), RIGHT, Vector3.DOWN, shape, OUT, ["boards_b"])
	k.surf(Vector3(0, 0, -0.025), RIGHT, Vector3.DOWN, shape, -OUT, ["boards_b"])
	for i in shape.size() - 1:
		var p := Vector3(shape[i].x, -shape[i].y, 0.025)
		var q := Vector3(shape[i + 1].x, -shape[i + 1].y, 0.025)
		k.patch(p, q, q - OUT * 0.05, p - OUT * 0.05, (p + q) / 2 - Vector3(w / 2, 0.9, 0), ["edge"])
	for y in [0.36, 1.2]:
		k.strip(Vector3(0.02, y, 0.031), Vector3(w - 0.12, y, 0.031), UP, 0.085, OUT, "iron")
		k.beam(Vector3(0.06, y, -0.04), Vector3(w - 0.06, y, -0.04), 0.13, 0.035, "beam", -OUT, "soude")
	k.beam(Vector3(0.08, 0.42, -0.04), Vector3(w - 0.1, 1.14, -0.04), 0.11, 0.03, "beam", -OUT, "soude")
	for z in [0.05, -0.06]: k.beam(Vector3(w - 0.1, 0.8, z), Vector3(w - 0.1, 0.96, z), 0.04, 0.05, "iron", OUT if z > 0 else -OUT, "soude")


# ---------------------------------------------------------------- the drying lofts

## One floor of a drying loft: an open bay from x a to b, y0 to y1, on posts.
func loft_frame(w: float, h: float, a: float, b: float, y0: float, y1: float, bays: int, tiles: Array, inside: Array, d: float) -> void:
	pierced(w, h, a, b, y0, y1, tiles)
	recess(a, b, y0, y1, d, inside, ["boards_b"])
	timber(Vector2(-0.08, 0.13), Vector2(w + 0.08, 0.13), 0.3, 0.12)
	for i in bays + 1:
		var x := lerpf(a, b, float(i) / bays)
		k.beam(Vector3(x, y0 - 0.05, 0.02), Vector3(x + k.rnd.randf_range(-0.04, 0.04), y1 + 0.06, 0.02), 0.17, 0.16, wood, OUT, "sou")
	k.beam(Vector3(a - 0.25, y1 + 0.08, 0.05), Vector3(b + 0.25, y1 + 0.05, 0.05), 0.22, 0.2, wood, UP, "soude")
	k.beam(Vector3(a - 0.2, y0 - 0.02, 0.05), Vector3(b + 0.2, y0, 0.05), 0.15, 0.2, wood, UP, "soude")


## The washhouse's loft: rails with the high town's sheets on them. Some hang out over the edge.
func wash_loft(w: float, h: float, a: float, b: float, first: bool, tiles: Array) -> void:
	var y1 := 2.0
	loft_frame(w, h, a, b, 0.3, y1, 3 if first else 2, tiles, ["boards_soot_ab"], 0.95)
	for z in [0.09, -0.6]: k.beam(Vector3(a, y1 - 0.2, z), Vector3(b, y1 - 0.24, z), 0.06, 0.06, "edge", UP, "sod")
	k.beam(Vector3(a, 0.92, 0.07), Vector3(b, 0.9, 0.07), 0.08, 0.08, "edge", UP, "soud")
	if first:
		linen(a + 0.1, y1 - 0.16, 0.92, 1.25, 0.12)
		linen(a + 1.3, y1 - 0.16, 0.78, 0.8, 0.12)
		linen(a + 2.36, y1 - 0.16, 0.9, 1.4, 0.12)
		linen(a + 0.9, y1 - 0.2, 1.6, 1.1, -0.56)
		linen(a + 1.25, 0.96, 0.86, 1.15, 0.15)
	else:
		linen(a + 0.15, y1 - 0.16, 1.05, 1.05, 0.12)
		linen(a + 2.0, y1 - 0.16, 1.2, 1.3, 0.12)
		linen(a + 1.3, y1 - 0.2, 1.0, 1.15, -0.56)
		linen(a + 0.35, 0.96, 0.7, 0.95, 0.15)


## The tanners' loft: upright slats with gaps between them, hides in the dark behind. gap: the bay whose slats are one shutter, propped open, or -1.
func hide_loft(w: float, h: float, a: float, b: float, open: int, tiles: Array) -> void:
	var y0 := 0.35
	var y1 := 2.1
	loft_frame(w, h, a, b, y0, y1, 3, tiles, ["dark"], 0.8)
	var bay := (b - a) / 3
	for i in 3:
		var x0 := a + bay * i + 0.1
		var x1 := x0 + bay - 0.2
		var n := roundi((x1 - x0) / 0.29)
		if i == open:
			for c in [[0.27, "sack", 1.25], [0.73, "sack", 1.35]]: hide(Vector3(lerpf(x0, x1, c[0]), 1.2, -0.2 - c[0] * 0.2), 0.86, c[2], c[1])
			# The shutter hangs from the upper beam and a stick holds it out.
			under(Transform3D(Basis(RIGHT, deg_to_rad(-74)), Vector3(0, y1 - 0.05, 0.12)), func() -> void:
				var long := y1 - y0 - 0.35
				for s in n: k.beam(Vector3(lerpf(x0, x1, (s + 0.5) / n), -long, 0), Vector3(lerpf(x0, x1, (s + 0.5) / n), 0, 0), 0.17, 0.035, "beam", OUT, "soud")
				for y in [-0.2, -long + 0.2]: k.beam(Vector3(x0, y, 0.035), Vector3(x1, y, 0.035), 0.1, 0.04, "beam", OUT, "sou"))
			k.beam(Vector3(x1 - 0.12, y0 + 0.05, 0.12), Vector3(x1 - 0.12, y1 - 0.42, 1.28), 0.05, 0.05, "edge", UP, "soud")
			continue
		hide(Vector3((x0 + x1) / 2 + k.rnd.randf_range(-0.1, 0.1), 1.22, -0.08), 1.3, 1.45, "sack")
		for s in n:
			var x := lerpf(x0, x1, (s + 0.5) / n) + k.rnd.randf_range(-0.012, 0.012)
			k.beam(Vector3(x, y0, 0.07), Vector3(x + k.rnd.randf_range(-0.025, 0.025), y1, 0.07), 0.115, 0.05, "beam" if (s * 7 + i) % 5 else "edge", OUT, "sou")
	if open >= 0:
		# Wet ones drip over the sill, outside.
		for q in [[0.5, 1.15, 1.4], [1.38, 0.95, 1.15]]:
			var x: float = a + bay * q[0]
			hide(Vector3(x, y0 + 0.1 - q[2] / 2, 0.2), q[1], q[2])
			k.beam(Vector3(x - q[1] * 0.62, y0 + 0.09, 0.19), Vector3(x + q[1] * 0.62, y0 + 0.09, 0.19), 0.05, 0.05, "edge", UP, "soude")
	k.beam(Vector3(a, 1.2, 0.03), Vector3(b, 1.24, 0.03), 0.09, 0.05, "beam", UP, "s")


# ---------------------------------------------------------------- the common oven

## The common oven, a model of its own, because house U is cut away while the party is in the square. Its origin is on U's east wall at street level.
## It is 2.1 m wide, comes 0.5 m out of the wall (+z), goes 1.2 m back into the house, and is 1.75 m high. U's flue stands on its collar.
func oven() -> void:
	var plan := [Vector2(-1, -1.2), Vector2(-1, -0.6), Vector2(-1, 0)]
	for i in range(1, 7): plan.append(Vector2(-cos(PI * i / 7), sin(PI * i / 7) * 0.44 / sin(PI * 3 / 7)))
	plan.append_array([Vector2(1, 0), Vector2(1, -0.6), Vector2(1, -1.2)])
	k.block(Vector3(-1.05, 0, -1.2), Vector3(1.05, 0.44, 0.5), STONE_FOOT, "neswu", ["stone_c"])
	# Upright brick, then the start of the vault.
	oven_ring(plan, [[0.44, 1.0, 0.0], [0.95, 1.0, 0.0], [1.2, 0.98, 0.0]], BRICK)
	for y in [0.62, 1.04]: oven_ring(plan, [[y - 0.035, 1.012, 0.0], [y + 0.035, 1.012, 0.0]], ["iron"])
	# A small roof of clay tiles goes round it, up to the collar of the flue.
	oven_ring(plan, [[1.13, 1.05, 0.05], [1.24, 1.05, 0.05]], ["beam_dark"])
	oven_ring(plan, [[1.23, 1.05, 0.055], [1.44, 0.72, 0.03], [1.62, 0.32, 0.12]], ["slate_ab"])
	k.block(Vector3(-0.35, 1.42, -0.12), Vector3(0.35, 1.7, 0.35), BRICK, "nesw")
	k.block(Vector3(-0.39, 1.66, -0.16), Vector3(0.39, 1.75, 0.38), ["stone_c"], "neswud", ["coal"])
	k.picture(Vector3(0.26, 1.66, 0.36), Vector3.DOWN * 0.24, Vector3.LEFT * 0.52, "soot_4")
	# The cleaning door hangs open on its hinge, with bars behind it, and soot above.
	var z := 0.445
	k.picture(Vector3(-0.26, 0.98, z + 0.012), UP * 0.17, RIGHT * 0.52, "soot_4")
	for q in [[-0.27, -0.2], [0.2, 0.27]]: k.block(Vector3(q[0], 0.52, z - 0.05), Vector3(q[1], 0.97, z + 0.03), ["iron"], "esuw")
	for q in [[0.91, 0.97], [0.5, 0.56]]: k.block(Vector3(-0.27, q[0], z - 0.05), Vector3(0.27, q[1], z + 0.03), ["iron"], "esud")
	k.picture(Vector3(-0.2, 0.92, z + 0.01), RIGHT * 0.4, Vector3.DOWN * 0.37, "lamp", true)
	for x in [-0.1, 0.0, 0.1]: k.block(Vector3(x - 0.013, 0.55, z + 0.008), Vector3(x + 0.013, 0.92, z + 0.026), ["iron"], "esw")
	var leaf := [Vector3(0.21, 0.93, z + 0.03), Vector3(0.52, 0.93, 0.495), Vector3(0.52, 0.55, 0.495), Vector3(0.21, 0.55, z + 0.03)]
	for n in [Vector3(-0.2, 0, 1), Vector3(0.2, 0, -1)]: k.patch(leaf[0], leaf[1], leaf[2], leaf[3], n, ["iron"])
	k.lamps.append(k.xf * Vector3(0, 0.72, 0.85))


## Bands round the oven's plan. list: [height, scale, how far it stands wider], from the lowest up.
func oven_ring(plan: Array, list: Array, tiles: Array) -> void:
	var at := func(q: Array, i: int) -> Vector3:
		var p: Vector2 = plan[i % plan.size()]
		var middle := Vector2(0, 0.1)
		var v: Vector2 = middle + (p - middle) * (q[1] as float)
		return Vector3(v.x, q[0], minf(v.y, 0.497))
	for r in list.size() - 1:
		var along := 0.0
		for i in plan.size():
			var a: Vector3 = at.call(list[r], i)
			var b: Vector3 = at.call(list[r], i + 1)
			var n := (b - a).cross(UP) * -1.0
			if n.dot((a + b) / 2 - Vector3(0, a.y, -0.35)) < 0: n = -n
			var lean: float = n.length() * (list[r][1] - list[r + 1][1]) * 2.0
			k.patch(at.call(list[r + 1], i), at.call(list[r + 1], i + 1), b, a, n + UP * lean, tiles, Vector2(along, list[-1][0] - list[r + 1][0]))
			along += a.distance_to(b)


## A flue of brick against the wall, w wide. foot: with a band of iron where one floor meets the next.
func flue(x: float, y0: float, y1: float, w := 0.6, d := 0.3) -> void:
	k.block(Vector3(x - w / 2, y0, 0), Vector3(x + w / 2, y1, d), BRICK, "esw")
	k.block(Vector3(x - w / 2 - 0.02, y0, 0), Vector3(x + w / 2 + 0.02, y0 + 0.08, d + 0.015), ["iron"], "eswud")


## The long shovel that the baker uses, on two pegs.
func peel(x: float, y: float) -> void:
	k.beam(Vector3(x, y, 0.19), Vector3(x + 1.35, y + 0.02, 0.19), 0.05, 0.05, "edge", UP, "soude")
	k.block(Vector3(x + 1.3, y - 0.12, 0.17), Vector3(x + 1.75, y + 0.16, 0.21), ["edge"], "eswud")
	for px in [x + 0.2, x + 1.1]: k.beam(Vector3(px, y - 0.05, 0), Vector3(px, y - 0.04, 0.24), 0.05, 0.05, "iron", UP, "soude")


# ---------------------------------------------------------------- the pass clerk

## A hatch a to b wide from the sill y0 to y1: a lit office, a shelf outside, bars with a gap under them for the papers.
func clerk_hatch(a: float, b: float, y0: float, y1: float) -> void:
	recess(a, b, y0, y1, 0.6, ["edge"], ["edge"], true)
	# Pigeonholes with rolled papers on the back wall.
	k.alight = true
	for y in [y0 + 0.24, y0 + 0.5]: k.block(Vector3(a + 0.08, y, -0.6), Vector3(b, y + 0.035, -0.42), ["beam"], "su")
	for i in 5: k.block(Vector3(a + 0.12 + i * 0.18, y0 + 0.275 if i % 2 else y0 + 0.535, -0.58), Vector3(a + 0.24 + i * 0.18, y0 + 0.36 if i % 2 else y0 + 0.62, -0.42), ["linen"], "esu")
	k.alight = false
	for x in [a - 0.07, b + 0.07]: k.beam(Vector3(x, y0 - 0.1, 0.05), Vector3(x, y1 + 0.05, 0.05), 0.16, 0.16, "edge", OUT, "sou")
	k.beam(Vector3(a - 0.2, y1 + 0.1, 0.06), Vector3(b + 0.2, y1 + 0.1, 0.06), 0.18, 0.2, "edge", UP, "soude")
	k.block(Vector3(a - 0.16, y0 - 0.07, 0), Vector3(b + 0.16, y0, 0.25), ["edge"], "eswud")
	for x in [a + 0.02, b - 0.02]: k.beam(Vector3(x, y0 - 0.34, 0.02), Vector3(x, y0 - 0.08, 0.2), 0.08, 0.08, "beam", UP, "sod")
	var low := y0 + 0.24
	for i in 6: k.beam(Vector3(lerpf(a, b, (i + 0.5) / 6), low, 0.06), Vector3(lerpf(a, b, (i + 0.5) / 6), y1, 0.06), 0.034, 0.03, "iron", OUT, "sou")
	for y in [low, (low + y1) / 2]: k.beam(Vector3(a, y, 0.065), Vector3(b, y, 0.065), 0.04, 0.035, "iron", UP, "su")
	k.lantern(Vector3(b - 0.2, y1 - 0.02, -0.3))
	# A sheet of paper with a stone on it, and an ink pot.
	k.block(Vector3(a + 0.5, y0, 0.03), Vector3(a + 0.74, y0 + 0.012, 0.21), ["linen"], "su")
	k.block(Vector3(a + 0.6, y0 + 0.012, 0.09), Vector3(a + 0.67, y0 + 0.05, 0.15), ["stone_pier"], "esu")
	k.block(Vector3(a + 0.2, y0, 0.08), Vector3(a + 0.29, y0 + 0.1, 0.17), ["iron"], "esuw")


# ---------------------------------------------------------------- the old chapel

## The porch, 1.8 m wide, 1.4 m deep and 4.3 m high, c its middle: a pointed door in cut stone under a gable with a walled-up round window.
func chapel_porch(c: float) -> void:
	var a := 0.9
	var d := 1.36
	var eave := 2.42
	var peak := 4.1
	for s in [[c + a, "e", d], [c - a, "w", 0.0]]: at_wall(Vector3(s[0], 0, s[2]), s[1], func() -> void:
		k.sheet(d, 0, eave, KING)
		damp(0, d))
	at_wall(Vector3(c - a, 0, d), "s", func() -> void:
		var door := pointed(1.0, 2.2)
		var x := a
		# The wall beside and over the pointed opening.
		k.sheet(a - 0.5, 0, eave, KING)
		k.sheet(a - 0.5, 0, eave, KING, [], 0, a + 0.5)
		for i in range(1, door.size() - 2):
			var p: Vector2 = door[i]
			var q: Vector2 = door[i + 1]
			k.surf(Vector3(x, 0, 0), RIGHT, Vector3.DOWN, [Vector2(p.x, -eave), Vector2(q.x, -eave), Vector2(q.x, -q.y), Vector2(p.x, -p.y)], OUT, KING)
		k.surf(Vector3(x, eave, 0), RIGHT, Vector3.DOWN, [Vector2(0, eave - peak), Vector2(a, 0), Vector2(-a, 0)], OUT, KING)
		surround_stones(Vector2(x, 0), door, pointed(1.34, 2.44), 0.07, 0.3, TRIM)
		for s in [-1, 1]:
			# A small buttress at each corner, worn off at the top.
			k.block(Vector3(x + s * (a - 0.13) - 0.15, 0, 0), Vector3(x + s * (a - 0.13) + 0.15, 1.5, 0.2), KING, "esw")
			k.patch(Vector3(x + s * (a - 0.13) - 0.15, 1.8, 0), Vector3(x + s * (a - 0.13) + 0.15, 1.8, 0), Vector3(x + s * (a - 0.13) + 0.15, 1.5, 0.2), Vector3(x + s * (a - 0.13) - 0.15, 1.5, 0.2), Vector3(0, 1, 1), TRIM)
		# Two leaves of old planks with long hinges. The right one stands open a hand's breadth, and light comes out.
		k.surf(Vector3(x, 0.12, -0.24), RIGHT, Vector3.DOWN, pointed(1.0, 2.08).map(func(q: Vector2) -> Vector2: return q * Vector2(1, -1)), OUT, ["boards_b"])
		k.alight = true
		k.picture(Vector3(x + 0.02, 1.95, -0.23), RIGHT * 0.09, Vector3.DOWN * 1.8, "lamp")
		k.alight = false
		for y in [0.55, 1.3]:
			for s in [[-0.5, -0.06], [0.14, 0.5]]: k.strip(Vector3(x + s[0], y, -0.225), Vector3(x + s[1], y, -0.225), UP, 0.09, OUT, "iron")
		hoop(Vector3(x - 0.13, 0.95, -0.22), 0.06, 0.03, "iron", 6)
		# The round window over the door was walled up with brick.
		var round := range(12).map(func(i: int) -> Vector2: return Vector2(cos(TAU * i / 12), sin(TAU * i / 12)))
		k.surf(Vector3(x, 3.02, 0.012), RIGHT, Vector3.DOWN, round.map(func(q: Vector2) -> Vector2: return q * 0.31), OUT, BRICK)
		for i in 12:
			var p: Vector2 = round[i]
			var q: Vector2 = round[(i + 1) % 12]
			var v := func(u: Vector2, r: float) -> Vector3: return Vector3(x + u.x * r, 3.02 + u.y * r, 0.06)
			k.patch(v.call(p, 0.44), v.call(q, 0.44), v.call(q, 0.31), v.call(p, 0.31), OUT, TRIM)
			k.patch(v.call(p, 0.31), v.call(q, 0.31), v.call(q, 0.31) - OUT * 0.06, v.call(p, 0.31) - OUT * 0.06, -Vector3(p.x + q.x, p.y + q.y, 0), TRIM)
		# Coping stones up the gable, one gone, and the stump of what stood on the peak.
		for s in [-1, 1]:
			for i in 4:
				if s == -1 and i == 1: continue
				var e := Vector3(x + s * (a + 0.14), eave - 0.12, -0.06)
				var t := Vector3(x, peak + 0.12, -0.06)
				k.beam(e.lerp(t, i / 4.0 + 0.012), e.lerp(t, (i + 1) / 4.0), 0.19, 0.34, "king_trim", UP, "soude")
		k.block(Vector3(x - 0.1, peak + 0.06, -0.16), Vector3(x + 0.1, peak + 0.24, 0.06), TRIM, "eswu")
		# Three treads, worn down in the middle.
		for t in [[0.0, 0.14, 0.02, 0.62], [0.0, 0.05, 0.02, 0.8]]:
			for q in [[-1.0, 0.0, -0.35, -0.035], [-0.35, -0.035, 0.35, -0.035], [0.35, -0.035, 1.0, 0.0]]:
				var z: float = 0.32 if t[1] > 0.1 else 0.6
				k.patch(Vector3(x + q[0] * t[3], t[1] + q[1], -0.3), Vector3(x + q[2] * t[3], t[1] + q[3], -0.3), Vector3(x + q[2] * t[3], t[1] + q[3], z), Vector3(x + q[0] * t[3], t[1] + q[1], z), UP, TRIM)
				k.patch(Vector3(x + q[0] * t[3], t[1] + q[1], z), Vector3(x + q[2] * t[3], t[1] + q[3], z), Vector3(x + q[2] * t[3], 0, z), Vector3(x + q[0] * t[3], 0, z), OUT, TRIM)
		k.beam(Vector3(x + 0.72, 1.98, 0), Vector3(x + 0.72, 1.98, 0.27), 0.035, 0.04, "iron", UP, "soud")
		k.lantern(Vector3(x + 0.72, 1.95, 0.24)))
	# The roof of old slates.
	for s in [-1, 1]:
		var e0 := Vector3(c + s * (a + 0.16), eave - 0.18, 0)
		var t0 := Vector3(c, peak + 0.02, 0)
		k.patch(t0, t0 + OUT * (d - 0.16), e0 + OUT * (d - 0.16), e0, Vector3(s, 0.6, 0), SLATE)
		k.strip(e0 - UP * 0.04, e0 + OUT * (d - 0.16) - UP * 0.04, UP, 0.08, Vector3(s, 0, 0), "beam_dark")
	# When the floor above is cut away, this closes the porch.
	k.block(Vector3(c - a, 2.38, 0), Vector3(c + a, 2.4, d), DARK, "u")
	k.block(Vector3(c - a, 0.42, 0), Vector3(c + a, 0.43, d - 0.32), DARK, "u")


## Damp and moss along the foot of the king's stone.
func damp(x0: float, x1: float, z := 0.012) -> void:
	var x := x0
	while x < x1 - 0.05:
		var w := minf(1.25, x1 - x)
		k.fan([Vector3(x, 0.56, z), Vector3(x + w, 0.56, z), Vector3(x + w, 0, z), Vector3(x, 0, z)], [Vector2.ZERO, Vector2(w * 64, 0), Vector2(w * 64, 36), Vector2(0, 36)], OUT, "king_foot")
		x += w


## What still stands of the chapel's wall above the first floor: whole blocks in steps, from x0, each [width, height].
func stump(x0: float, steps: Array, z: float) -> void:
	var x := x0
	for s in steps:
		k.sheet(s[0], 0, s[1], KING, [], z, x)
		k.block(Vector3(x, s[1] - 0.01, 0), Vector3(x + s[0], s[1], z), TRIM, "u")
		for e in [["e", x + s[0], z], ["w", x, 0.0]]: at_wall(Vector3(e[1], 0, e[2]), e[0], func() -> void: k.sheet(z, 0, s[1], KING))
		x += s[0]


## A buttress of the chapel that the first floor's beam now rests on.
func buttress(x: float, w: float, h: float) -> void:
	k.block(Vector3(x - w / 2 - 0.05, 0, 0), Vector3(x + w / 2 + 0.05, 0.42, 0.29), KING, "esuw", TRIM)
	k.block(Vector3(x - w / 2, 0.42, 0), Vector3(x + w / 2, h, 0.22), KING, "esuw", TRIM)
