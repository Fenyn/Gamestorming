extends "res://tools/art/lower_ward/timber/timber_parts.gd"
## The homestead's houses, barn, coop, oven and scaffolds. Timber frames on a stone foot, as in the ward, with straight windows.
## A model's origin is the north-west corner of its footprint, at the ground.

const LIT := 1
## Every window drawn so far, for the panes that are lit after dark: [transform, w, h].
var panes := []
## Everything in the hand's way at a door or a window of the framed wall in hand.
const FOOT := 0.55


func casement(c: Vector2, w: float, h: float, _lit: int, proud := 0.09) -> void:
	window(c, w, h, false, proud)


## c is the middle of the sill.
func window(c: Vector2, w: float, h: float, shut_boards := true, proud := 0.08) -> void:
	k.picture(Vector3(c.x - w / 2, c.y + h, proud), RIGHT * w, Vector3.DOWN * h, "window")
	for s in [-1, 1]: k.strip(Vector3(c.x + s * w / 2, c.y, proud / 2), Vector3(c.x + s * w / 2, c.y + h, proud / 2), OUT, proud, RIGHT * s, "beam")
	k.beam(Vector3(c.x - w / 2 - 0.1, c.y - 0.03, proud), Vector3(c.x + w / 2 + 0.1, c.y - 0.03, proud), 0.14, 0.08, "beam", UP, "soude")
	k.beam(Vector3(c.x - w / 2 - 0.08, c.y + h + 0.05, proud), Vector3(c.x + w / 2 + 0.08, c.y + h + 0.05, proud), 0.1, 0.12, "beam", UP, "soude")
	panes.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, proud + 0.012)), w, h])
	if not shut_boards: return
	for s in [-1, 1]:
		var a: float = c.x + s * (w / 2 + 0.03 + w * 0.25)
		k.block(Vector3(a - w * 0.24, c.y - 0.02, 0.03), Vector3(a + w * 0.24, c.y + h + 0.02, 0.085), ["dark"], "ewud")
		k.picture(Vector3(a - w * 0.24, c.y + h + 0.02, 0.086), RIGHT * w * 0.48, Vector3.DOWN * (h + 0.04), "shutter")


func door(x: float, h := 2.0, w := 1.15) -> void:
	k.picture(Vector3(x - w / 2, h, 0.06), RIGHT * w, Vector3.DOWN * h, "house_door")
	for s in [-1, 1]: k.beam(Vector3(x + s * (w / 2 + 0.07), 0, 0.07), Vector3(x + s * (w / 2 + 0.07), h + 0.1, 0.07), 0.16, 0.16, "beam_dark", OUT, "soude")
	k.beam(Vector3(x - w / 2 - 0.22, h + 0.12, 0.08), Vector3(x + w / 2 + 0.22, h + 0.12, 0.08), 0.18, 0.2, "beam_dark", UP, "soude")


## A stone foot that stands out a little, then plaster between timbers. plan: [x, kind], a post at every x but the ends.
## kinds of a bay: W window with shutters, w window, D door, X K / \ braces, . plain.
func front(w: float, h: float, posts: Array, kinds: String, tiles := PLASTER) -> void:
	k.sheet(w, 0, h, tiles)
	var cuts := [0.0] + posts + [w]
	for i in kinds.length():
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		var mid := (a + b) / 2
		var here := kinds[i]
		if here != "D": k.block(Vector3(a, 0, 0), Vector3(b, FOOT, 0.12), STONE, "eswu")
		match here:
			"W": window(Vector2(mid, FOOT + 0.5), 0.92, 1.1)
			"w": window(Vector2(mid, FOOT + 0.5), 0.8, 1.05, false)
			"D": door(mid)
			"X":
				timber(Vector2(a, FOOT), Vector2(b, h), 0.17, 0.045)
				timber(Vector2(a, h), Vector2(b, FOOT), 0.17, 0.04)
			"K":
				timber(Vector2(a, h - 0.8), Vector2(mid, h), 0.17, 0.045)
				timber(Vector2(b, h - 0.8), Vector2(mid, h), 0.17, 0.045)
			"/": timber(Vector2(a, FOOT), Vector2(b, h), 0.18, 0.045)
			"\\": timber(Vector2(a, h), Vector2(b, FOOT), 0.18, 0.045)
	for i in range(1, cuts.size() - 1): timber(Vector2(cuts[i], FOOT if kinds[i] != "D" and kinds[i - 1] != "D" else 0.0), Vector2(cuts[i], h), 0.2)
	var sills := []
	for i in kinds.length():
		if kinds[i] != "D": sills.append([cuts[i], cuts[i + 1]])
	for s in sills: k.beam(Vector3(s[0], FOOT + 0.08, 0.06), Vector3(s[1], FOOT + 0.08, 0.06), 0.14, 0.16, "beam_dark", UP, "su")
	timber(Vector2(0, h - 0.1), Vector2(w, h - 0.1), 0.22, 0.08)
	for x in [0.1, w - 0.1]: timber(Vector2(x, FOOT), Vector2(x, h), 0.24, 0.08)


## Four framed walls round a footprint w by d. plans: side -> [posts, kinds].
func walls(w: float, d: float, h: float, plans: Dictionary, tiles := PLASTER) -> void:
	for q in [["s", Vector3(0, 0, d), w], ["e", Vector3(w, 0, d), d], ["w", Vector3.ZERO, d], ["n", Vector3(w, 0, 0), w]]:
		var plan: Array = plans.get(q[0], [[q[2] / 3.0, q[2] / 1.5], "./."])
		at_wall(q[1], q[0], func() -> void: front(q[2], h, plan[0], plan[1], tiles))


## A gable of plaster and timber with a small window, over a wall w wide.
func end_gable(w: float, h: float, lit_window := true) -> void:
	k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(w / 2, -h), Vector2(w, 0), Vector2(0, 0)], OUT, PLASTER)
	timber(Vector2(w / 2, h * 0.62), Vector2(w / 2, h), 0.2, 0.05)
	timber(Vector2(w * 0.2, h * 0.38), Vector2(w * 0.8, h * 0.38), 0.18, 0.05)
	for s in [-1, 1]: timber(Vector2(w / 2 + s * w * 0.22, 0), Vector2(w / 2 + s * w * 0.22, h * 0.55), 0.18, 0.05)
	if lit_window: window(Vector2(w / 2, h * 0.38 + 0.1), 0.66, 0.8, false)


func stack_chimney(at: Vector3, h: float, w := 0.95) -> void:
	k.block(at + Vector3(-w / 2, 0, -w * 0.4), at + Vector3(w / 2, h, w * 0.4), STONE, "nesw")
	k.block(at + Vector3(-w * 0.62, h, -w * 0.52), at + Vector3(w * 0.62, h + 0.18, w * 0.52), ["stone_c"], "neswud")
	k.block(at + Vector3(-w * 0.42, h + 0.18, -w * 0.32), at + Vector3(w * 0.42, h + 0.4, w * 0.32), ["stone_b"], "nesw", ["coal"])
	k.block(at + Vector3(-w * 0.4, h + 0.36, -w * 0.3), at + Vector3(w * 0.4, h + 0.38, w * 0.3), ["coal"], "u")


## A roof on two posts before a door at x, in the wall's frame.
func porch(x: float, w := 2.3, out := 1.25, y := 2.35) -> void:
	k.patch(Vector3(x - w / 2, y + 0.55, 0), Vector3(x + w / 2, y + 0.55, 0), Vector3(x + w / 2, y, out + 0.25), Vector3(x - w / 2, y, out + 0.25), Vector3(0, 1, 0.5), SHINGLE)
	k.patch(Vector3(x - w / 2, y + 0.49, 0), Vector3(x + w / 2, y + 0.49, 0), Vector3(x + w / 2, y - 0.06, out + 0.25), Vector3(x - w / 2, y - 0.06, out + 0.25), Vector3.DOWN, ["dark_boards_ab"])
	k.strip(Vector3(x - w / 2, y - 0.04, out + 0.25), Vector3(x + w / 2, y - 0.04, out + 0.25), UP, 0.13, OUT, "beam")
	for s in [-1, 1]:
		k.beam(Vector3(x + s * (w / 2 - 0.02), y + 0.5, 0), Vector3(x + s * (w / 2 - 0.02), y - 0.04, out + 0.25), 0.08, 0.16, "beam", UP, "soude")
		k.beam(Vector3(x + s * (w / 2 - 0.18), 0.12, out), Vector3(x + s * (w / 2 - 0.18), y + 0.05, out), 0.15, 0.15, "beam_dark", OUT, "soue")
		k.beam(Vector3(x + s * (w / 2 - 0.18), y - 0.5, out), Vector3(x + s * (w / 2 - 0.62), y - 0.02, out), 0.1, 0.1, "beam_dark", OUT, "soud")
	k.beam(Vector3(x - w / 2 + 0.1, y, out), Vector3(x + w / 2 - 0.1, y, out), 0.13, 0.15, "beam_dark", UP, "soude")
	k.block(Vector3(x - w / 2, 0, 0), Vector3(x + w / 2, 0.12, out + 0.15), ["stone_c"], "eswu")


## A dormer with a straight window on the slope that faces +z.
func loft_window(x: float, y: float, d: float, h: float, w := 1.35) -> void:
	var run := d / 2 / h
	under(Transform3D(Basis.IDENTITY, Vector3(x, y, d - run * y + 0.1)), func() -> void:
		var a := w / 2
		var hi := 1.0
		var peak := hi + 0.62
		k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(0, -peak), Vector2(a, -hi), Vector2(a, 0.3), Vector2(-a, 0.3), Vector2(-a, -hi)], OUT, PLASTER)
		for s in [-1, 1]: timber(Vector2(s * (a - 0.07), -0.3), Vector2(s * (a - 0.07), hi), 0.14, 0.05)
		window(Vector2(0, 0.08), 0.76, 0.86, false, 0.07)
		for s in [-1, 1]:
			k.fan([Vector3(s * a, hi, 0), Vector3(s * a, hi, -hi * run - 0.2), Vector3(s * a, -0.3, 0.1)], [Vector2(0, 0), Vector2(50, 0), Vector2(0, 63)], Vector3(s, 0, 0), "plaster_a")
			var back := -(peak * run) - 0.2
			k.patch(Vector3(0, peak + 0.07, back), Vector3(0, peak + 0.07, 0.28), Vector3(s * (a + 0.2), hi - 0.1, 0.28), Vector3(s * (a + 0.2), hi - 0.1, back * 0.6), Vector3(s, 0.9, 0), SHINGLE)
			k.strip(Vector3(s * (a + 0.2), hi - 0.15, 0.285), Vector3(0, peak + 0.02, 0.285), UP, 0.16, OUT, "beam"))


## 8.4 by 5.4. The door is in the south wall at x 4.2.
func farmhouse(more: bool) -> void:
	var w := 8.4
	var d := 5.4
	var h := 2.75
	walls(w, d, h, {"s": [[1.45, 3.3, 5.1, 6.95], "/WDW\\"], "e": [[1.7, 3.7], "KwK"], "w": [[1.7, 3.7], "KwK"], "n": [[1.7, 3.3, 5.1, 6.7], "/./.\\"]})
	at_wall(Vector3(w, h, d), "e", func() -> void: end_gable(d, 3.3))
	at_wall(Vector3(0, h, 0), "w", func() -> void: end_gable(d, 3.3))
	under(Transform3D(Basis.IDENTITY, Vector3(0, h, 0)), func() -> void:
		steep_roof(w, d, 3.3, SHINGLE, 0.45, 0.07)
		for x in ([1.9, 4.2, 6.5] if more else [2.3, 6.1]): loft_window(x, 0.62, d, 3.3))
	stack_chimney(Vector3(6.9, 4.0, 1.9), 3.1)
	at_wall(Vector3(0, 0, d), "s", porch.bind(4.2))
	if more: farm_wing()


## The second step: a lower wing against the west wall, with its own door to the yard and a rain butt's gutter.
func farm_wing() -> void:
	under(Transform3D(Basis.IDENTITY, Vector3(-2.5, 0, 0.9)), func() -> void:
		var w := 2.6
		var d := 4.3
		var h := 2.2
		at_wall(Vector3(0, 0, d), "s", func() -> void: front(w, h, [1.3], "w."))
		at_wall(Vector3.ZERO, "w", func() -> void: front(d, h, [1.4, 2.9], "/w\\"))
		at_wall(Vector3(w, 0, 0), "n", func() -> void: front(w, h, [1.3], "/\\"))
		at_wall(Vector3(0, h, d), "s", func() -> void: k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(0, 0), Vector2(w, -1.7), Vector2(w, 0)], OUT, PLASTER))
		at_wall(Vector3(w, h, 0), "n", func() -> void: k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(0, 0), Vector2(0, -1.7), Vector2(w, 0)], OUT, PLASTER))
		k.patch(Vector3(w, h + 1.78, d + 0.35), Vector3(w, h + 1.78, -0.35), Vector3(-0.4, h - 0.2, -0.35), Vector3(-0.4, h - 0.2, d + 0.35), Vector3(-0.6, 1, 0), SHINGLE)
		k.patch(Vector3(w, h + 1.68, d + 0.35), Vector3(w, h + 1.68, -0.35), Vector3(-0.4, h - 0.3, -0.35), Vector3(-0.4, h - 0.3, d + 0.35), Vector3.DOWN, ["dark_boards_ab"])
		for z in [-0.35, d + 0.35]: k.beam(Vector3(w, h + 1.7, z), Vector3(-0.4, h - 0.28, z), 0.1, 0.26, "beam_dark", UP, "soude")
		k.strip(Vector3(-0.4, h - 0.26, -0.35), Vector3(-0.4, h - 0.26, d + 0.35), UP, 0.14, Vector3.LEFT, "beam"))


## 6.2 by 5.4, the ridge north to south and the gable to the yard. The door is at x 2.0.
func kitchen() -> void:
	var w := 6.2
	var d := 5.4
	var h := 2.5
	at_wall(Vector3(0, 0, d), "s", func() -> void: stone_front(w, h, 1.9, [4.35]))
	at_wall(Vector3(w, 0, d), "e", func() -> void: stone_front(d, h, -1.0, [1.2, 4.2]))
	at_wall(Vector3.ZERO, "w", func() -> void: stone_front(d, h, -1.0, [1.4, 3.9]))
	at_wall(Vector3(w, 0, 0), "n", func() -> void: stone_front(w, h, -1.0, []))
	at_wall(Vector3(0, h, d), "s", func() -> void: end_gable(w, 3.2))
	at_wall(Vector3(w, h, 0), "n", func() -> void: end_gable(w, 3.2, false))
	# steep_roof lays its ridge along x, so it is turned a quarter.
	under(Transform3D(Basis(UP, PI / 2), Vector3(0, h, d)), func() -> void: steep_roof(d, w, 3.2, SHINGLE, 0.45, 0.05))
	k.block(Vector3(w - 0.05, 0, 1.75), Vector3(w + 0.8, 2.1, 3.35), STONE, "nesu", ["stone_c"])
	k.block(Vector3(w - 0.2, 2.1, 1.95), Vector3(w + 0.7, 3.1, 3.15), STONE, "neswu", ["stone_c"])
	stack_chimney(Vector3(w + 0.2, 3.1, 2.55), 3.1)
	at_wall(Vector3(0, 0, d), "s", porch.bind(1.9, 1.9, 0.95, 2.25))


## A wall of field stone with a door (none below 0) and windows with shutters.
func stone_front(w: float, h: float, door_x: float, windows: Array) -> void:
	k.sheet(w, 0, h, STONE)
	for x in windows: window(Vector2(x, 0.95), 0.95, 1.1)
	if door_x > 0: door(door_x)
	for x in [0.0, w]:
		for i in 5:
			var long: float = 0.5 if i % 2 else 0.34
			k.block(Vector3(x - (long if x > 0 else 0.0), i * 0.5, 0), Vector3(x + (0.0 if x > 0 else long), i * 0.5 + 0.47, 0.05), ["stone_c"], "ewsu")
	timber(Vector2(0, h - 0.1), Vector2(w, h - 0.1), 0.24, 0.08)


## 6 by 3.4, with a lean-to 2.3 deep over the forge at the west end of the south wall. The door is at x 5.1.
func smithy() -> void:
	var w := 6.0
	var d := 3.4
	var h := 2.7
	at_wall(Vector3(0, 0, d), "s", func() -> void: stone_front(w, h, 5.1, []))
	for q in [["e", Vector3(w, 0, d), d, [1.7]], ["w", Vector3.ZERO, d, [1.7]], ["n", Vector3(w, 0, 0), w, []]]:
		at_wall(q[1], q[0], func() -> void: stone_front(q[2], h, -1.0, q[3]))
	at_wall(Vector3(w, h, d), "e", func() -> void: end_gable(d, 2.5))
	at_wall(Vector3(0, h, 0), "w", func() -> void: end_gable(d, 2.5))
	under(Transform3D(Basis.IDENTITY, Vector3(0, h, 0)), func() -> void: steep_roof(w, d, 2.5, SHINGLE, 0.4, 0.05))
	stack_chimney(Vector3(2.0, 3.8, 1.5), 3.0, 1.25)
	at_wall(Vector3(0, 0, d), "s", func() -> void:
		porch(2.1, 4.2, 2.3, 2.3)
		k.block(Vector3(1.1, 0.12, 0), Vector3(2.9, 2.75, 0.3), STONE, "esw"))


## 7.6 by 4.4: a shop counter under a striped awning, and the door at x 5.45.
func trading_post() -> void:
	var w := 7.6
	var d := 4.4
	var h := 2.7
	walls(w, d, h, {"s": [[1.1, 4.6, 6.3], "/.D\\"], "e": [[1.4, 3.0], "KwK"], "w": [[1.4, 3.0], "KwK"], "n": [[1.5, 3.0, 4.6, 6.1], "/./.\\"]})
	at_wall(Vector3(w, h, d), "e", func() -> void: end_gable(d, 3.0))
	at_wall(Vector3(0, h, 0), "w", func() -> void: end_gable(d, 3.0))
	under(Transform3D(Basis.IDENTITY, Vector3(0, h, 0)), func() -> void:
		steep_roof(w, d, 3.0, SHINGLE, 0.45, 0.07)
		for x in [2.1, 5.5]: loft_window(x, 0.6, d, 3.0))
	stack_chimney(Vector3(6.6, 3.9, 1.5), 2.8, 0.85)
	at_wall(Vector3(0, 0, d), "s", func() -> void:
		k.picture(Vector3(1.4, 2.15, 0.07), RIGHT * 2.9, Vector3.DOWN * 1.2, "dark")
		for y in [1.38, 1.76]: timber(Vector2(1.45, y), Vector2(4.25, y), 0.06, 0.12, "beam")
		for x in [1.35, 4.35]: timber(Vector2(x, 0.9), Vector2(x, 2.25), 0.16, 0.13)
		timber(Vector2(1.2, 2.22), Vector2(4.5, 2.22), 0.16, 0.13)
		k.block(Vector3(1.2, 0.86, 0.05), Vector3(4.5, 0.95, 0.62), ["boards_a"], "ewsud")
		for x in [1.45, 2.85, 4.25]: k.beam(Vector3(x, 0.45, 0.14), Vector3(x, 0.86, 0.5), 0.09, 0.09, "beam_dark", RIGHT, "soue")
		awning(1.0, 4.7, 2.62, 2.12, 1.35))


## Striped cloth from the wall at height y down to low, out metres before it, in the wall's frame.
func awning(from: float, to: float, y: float, low: float, out: float) -> void:
	var count := 10
	var step := (to - from) / count
	for i in count:
		var a := from + i * step
		var cloth: String = ["cloth_pale", "cloth_red"][i % 2]
		var top := [Vector3(a, y, 0.1), Vector3(a + step, y, 0.1)]
		var edge := [Vector3(a, low, out), Vector3(a + step, low, out)]
		var hem := [Vector3(a, low - 0.2, out + 0.02), Vector3(a + step, low - 0.2, out + 0.02)]
		k.patch(top[0], top[1], edge[1], edge[0], Vector3(0, 1, 0.4), [cloth])
		k.patch(top[0] + Vector3.DOWN * 0.02, top[1] + Vector3.DOWN * 0.02, edge[1] + Vector3.DOWN * 0.02, edge[0] + Vector3.DOWN * 0.02, Vector3(0, -1, -0.4), [cloth])
		k.patch(edge[0], edge[1], hem[1], hem[0], OUT, [cloth])
	for x in [from + 0.06, to - 0.06]:
		k.beam(Vector3(x, 0, out - 0.05), Vector3(x, low, out - 0.05), 0.09, 0.09, "beam_dark", OUT, "soue")


## A bread oven under its own small roof, against the wall behind it. 2.2 wide, 2 deep, its mouth to the south.
func oven() -> void:
	k.block(Vector3(0, 0, 0), Vector3(2.2, 0.85, 1.7), STONE, "nesw", ["stone_c"])
	var c := Vector3(1.1, 0.85, 0.8)
	var rings := []
	for q in [[0.92, 0.0], [0.86, 0.4], [0.62, 0.74], [0.28, 0.92]]:
		var ring := []
		for i in 10: ring.append(c + Vector3(cos(TAU * i / 10) * q[0], q[1], sin(TAU * i / 10) * q[0] * 0.86))
		rings.append(ring)
	for r in 3:
		for i in 10:
			var j := (i + 1) % 10
			k.patch(rings[r + 1][i], rings[r + 1][j], rings[r][j], rings[r][i], (rings[r][i] + rings[r][j]) / 2 - c + UP * r * 0.4, CLAY)
	k.fan(rings[3], rings[3].map(func(p: Vector3) -> Vector2: return Vector2(16, 16) + Vector2(p.x - c.x, p.z - c.z) * 40), UP, "clay_a")
	k.block(Vector3(0.72, 0.85, 1.3), Vector3(1.48, 1.42, 1.68), ["stone_c"], "ewsu")
	k.picture(Vector3(0.86, 1.3, 1.69), RIGHT * 0.48, Vector3.DOWN * 0.42, "coal")
	k.block(Vector3(0.95, 1.7, 0.3), Vector3(1.25, 2.9, 0.6), STONE, "nesw", ["coal"])
	k.block(Vector3(0.3, 0.12, 1.705), Vector3(0.95, 0.6, 1.71), ["coal"], "s")
	for x in [0.06, 2.14]: k.beam(Vector3(x, 0.85, 1.62), Vector3(x, 2.15, 1.62), 0.12, 0.12, "beam_dark", OUT, "soue")
	k.patch(Vector3(-0.2, 2.75, -0.1), Vector3(2.4, 2.75, -0.1), Vector3(2.4, 2.12, 1.95), Vector3(-0.2, 2.12, 1.95), Vector3(0, 1, 0.4), SHINGLE)
	k.patch(Vector3(-0.2, 2.67, -0.1), Vector3(2.4, 2.67, -0.1), Vector3(2.4, 2.04, 1.95), Vector3(-0.2, 2.04, 1.95), Vector3.DOWN, ["dark_boards_ab"])
	k.strip(Vector3(-0.2, 2.07, 1.95), Vector3(2.4, 2.07, 1.95), UP, 0.12, OUT, "beam")
	for x in [-0.2, 2.4]: k.beam(Vector3(x, 2.7, -0.1), Vector3(x, 2.07, 1.95), 0.06, 0.14, "beam", UP, "soude")


## 5.2 by 4.6, the gable with the big doors to the south.
func barn() -> void:
	var w := 5.2
	var d := 4.6
	var h := 2.9
	for q in [["s", Vector3(0, 0, d), w], ["e", Vector3(w, 0, d), d], ["w", Vector3.ZERO, d], ["n", Vector3(w, 0, 0), w]]:
		at_wall(q[1], q[0], func() -> void:
			k.sheet(q[2], 0, h, BOARDS)
			var way: float = q[2]
			if q[0] == "s":
				for side in [[0.0, 1.25], [way - 1.25, way]]: k.block(Vector3(side[0], 0, 0), Vector3(side[1], 0.5, 0.12), STONE, "eswu")
				barn_doors(way / 2, 2.7, 2.35)
			else:
				k.block(Vector3(0, 0, 0), Vector3(way, 0.5, 0.12), STONE, "eswu")
				for i in 3: timber(Vector2(way * (i + 0.5) / 3 - 0.6, 0.6), Vector2(way * (i + 0.5) / 3 + 0.6, h - 0.2), 0.16, 0.05, "beam_dark")
				if q[0] != "n": window(Vector2(way / 2, 1.3), 0.7, 0.8, false)
			timber(Vector2(0, h - 0.1), Vector2(way, h - 0.1), 0.22, 0.08, "beam_dark")
			for x in [0.11, way - 0.11]: timber(Vector2(x, 0.4), Vector2(x, h), 0.26, 0.08, "beam_dark"))
	var rise := 2.6
	for q in [["e", Vector3(w, h, d)], ["w", Vector3(0, h, 0)]]:
		at_wall(q[1], q[0], func() -> void:
			k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(d / 2, -rise), Vector2(d, 0), Vector2(0, 0)], OUT, CLAP)
			timber(Vector2(d / 2, 0), Vector2(d / 2, rise), 0.16, 0.05, "beam_dark"))
	# The ridge runs east to west: a gable to the north hides the smithy's yard.
	under(Transform3D(Basis.IDENTITY, Vector3(0, h, 0)), func() -> void: steep_roof(w, d, rise, SHINGLE, 0.4, 0.06))
	hay_loft(w / 2, h, d, rise)


## The hay door in its own small gable over the barn doors, flush with the south wall, with the hoist above it.
func hay_loft(x: float, y: float, d: float, rise: float, w := 1.9) -> void:
	var a := w / 2
	var hi := 0.95
	var peak := 1.9
	var run := d / 2 / rise
	under(Transform3D(Basis.IDENTITY, Vector3(x, y, d + 0.3)), func() -> void:
		k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(0, -peak), Vector2(a, -hi), Vector2(a, 0.2), Vector2(-a, 0.2), Vector2(-a, -hi)], OUT, CLAP)
		k.surf(Vector3(0, -0.2, 0), RIGHT, Vector3(0, 0, -1), [Vector2(-a, 0), Vector2(a, 0), Vector2(a, 0.5), Vector2(-a, 0.5)], Vector3.DOWN, BOARDS)
		k.picture(Vector3(-0.5, 1.12, 0.05), RIGHT, Vector3.DOWN * 1.1, "dark")
		k.picture(Vector3(0.52, 1.14, 0.06), RIGHT * 0.4, Vector3.DOWN * 1.12, "boards_a")
		for f in [[Vector2(-0.56, -0.1), Vector2(-0.56, 1.2)], [Vector2(0.56, -0.1), Vector2(0.56, 1.2)], [Vector2(-0.66, 1.16), Vector2(0.66, 1.16)], [Vector2(-a, -0.12), Vector2(a, -0.12)]]:
			timber(f[0], f[1], 0.13, 0.08, "beam")
		k.beam(Vector3(0, 1.5, 0), Vector3(0, 1.55, 0.55), 0.14, 0.16, "beam_dark", UP, "soude")
		k.pipe([Vector3(0, 1.45, 0.45), Vector3(0, 0.5, 0.45)], 0.03, "sack", 0.0, 4)
		for s in [-1, 1]:
			k.fan([Vector3(s * a, hi, 0), Vector3(s * a, hi, -hi * run - 0.7), Vector3(s * a, -0.2, 0)], [Vector2(0, 0), Vector2(50, 0), Vector2(0, 63)], Vector3(s, 0, 0), "boards_a")
			var back := -(peak * run) - 0.6
			k.patch(Vector3(0, peak + 0.07, back), Vector3(0, peak + 0.07, 0.3), Vector3(s * (a + 0.2), hi - 0.1, 0.3), Vector3(s * (a + 0.2), hi - 0.1, back * 0.6), Vector3(s, 0.9, 0), SHINGLE)
			k.strip(Vector3(s * (a + 0.2), hi - 0.15, 0.305), Vector3(0, peak + 0.02, 0.305), UP, 0.16, OUT, "beam"))


## Two leaves, each with a crossed frame. The right one stands a hand open.
func barn_doors(x: float, w: float, h: float) -> void:
	k.picture(Vector3(x - w / 2, h, 0.02), RIGHT * w, Vector3.DOWN * h, "dark")
	for s in [-1, 1]:
		var turn := Basis.IDENTITY if s < 0 else Basis(UP, 0.35)
		under(Transform3D(turn, Vector3(x + s * w / 2, 0.04, 0.07)), func() -> void:
			var a: float = -s * w / 2 * 0.98
			var l := minf(0.0, a)
			var r := maxf(0.0, a)
			k.block(Vector3(l, 0, -0.03), Vector3(r, h, 0.03), ["boards_ab"], "neswu")
			for y in [0.12, h - 0.14, h * 0.5]: timber(Vector2(l, y), Vector2(r, y), 0.16, 0.06, "beam")
			for e in [l + 0.08, r - 0.08]: timber(Vector2(e, 0), Vector2(e, h), 0.15, 0.065, "beam")
			timber(Vector2(l + 0.1, 0.2), Vector2(r - 0.1, h * 0.5), 0.13, 0.055, "beam")
			timber(Vector2(l + 0.1, h - 0.2), Vector2(r - 0.1, h * 0.5), 0.13, 0.055, "beam"))
	k.beam(Vector3(x - w / 2 - 0.2, h + 0.12, 0.08), Vector3(x + w / 2 + 0.2, h + 0.12, 0.08), 0.2, 0.22, "beam_dark", UP, "soude")


## A henhouse on legs, 1.7 by 1.2, with a ramp to the south and nest boxes on its east side.
func coop() -> void:
	var w := 1.7
	var d := 1.2
	var y := 0.55
	for x in [0.08, w - 0.08]:
		for z in [0.08, d - 0.08]: k.beam(Vector3(x, 0, z), Vector3(x, y, z), 0.12, 0.12, "beam_dark", OUT, "soue")
	k.block(Vector3(0, y, 0), Vector3(w, y + 1.05, d), ["clap_ab"], "nesw")
	k.block(Vector3(0, y - 0.02, 0), Vector3(w, y, d), DARK, "d")
	at_wall(Vector3(0, y, d), "s", func() -> void:
		k.picture(Vector3(0.36, 0.72, 0.012), RIGHT * 0.46, Vector3.DOWN * 0.68, "dark")
		for f in [[Vector2(0.32, 0), Vector2(0.32, 0.78)], [Vector2(0.86, 0), Vector2(0.86, 0.78)], [Vector2(0.26, 0.76), Vector2(0.92, 0.76)], [Vector2(0, 0.04), Vector2(w, 0.04)]]: timber(f[0], f[1], 0.09, 0.05, "beam")
		window(Vector2(1.3, 0.35), 0.42, 0.42, false, 0.05))
	for x in [0.0, w]: k.beam(Vector3(x, y, d), Vector3(x, y + 1.05, d), 0.1, 0.1, "beam", OUT, "soue")
	under(Transform3D(Basis.IDENTITY, Vector3(0, y + 1.05, 0)), func() -> void:
		for q in [["w", Vector3.ZERO], ["e", Vector3(w, 0, d)]]: at_wall(q[1], q[0], func() -> void: k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(d / 2, -0.62), Vector2(d, 0), Vector2(0, 0)], OUT, CLAP))
		for s in [1, -1]:
			k.patch(Vector3(-0.2, 0.68, d / 2), Vector3(w + 0.2, 0.68, d / 2), Vector3(w + 0.2, -0.12, d / 2 + s * (d / 2 + 0.22)), Vector3(-0.2, -0.12, d / 2 + s * (d / 2 + 0.22)), Vector3(0, 1, s), SHINGLE)
			for x in [-0.2, w + 0.2]: k.beam(Vector3(x, 0.63, d / 2), Vector3(x, -0.15, d / 2 + s * (d / 2 + 0.2)), 0.06, 0.12, "beam", UP, "soude")
			k.strip(Vector3(-0.2, -0.15, d / 2 + s * (d / 2 + 0.22)), Vector3(w + 0.2, -0.15, d / 2 + s * (d / 2 + 0.22)), UP, 0.08, Vector3(0, 0, s), "beam"))
	k.block(Vector3(w, y + 0.1, 0.15), Vector3(w + 0.4, y + 0.5, d - 0.15), ["clap_a"], "nesd")
	k.patch(Vector3(w, y + 0.66, 0.08), Vector3(w, y + 0.66, d - 0.08), Vector3(w + 0.46, y + 0.48, d - 0.08), Vector3(w + 0.46, y + 0.48, 0.08), Vector3(0.4, 1, 0), ["boards_a"])
	k.beam(Vector3(0.59, y, d), Vector3(0.59, 0.03, d + 1.05), 0.4, 0.05, "beam", UP, "soude")
	for i in 5: k.beam(Vector3(0.39, y - 0.06 - i * 0.1, d + 0.17 + i * 0.2), Vector3(0.79, y - 0.06 - i * 0.1, d + 0.17 + i * 0.2), 0.05, 0.05, "beam_dark", UP, "soude")


## A house half built, w by d: the stone foot, a bare frame, the first rafters, and poles with planks round it.
func frame(w: float, d: float, h: float, rise: float) -> void:
	for q in [["s", Vector3(0, 0, d), w], ["e", Vector3(w, 0, d), d], ["w", Vector3.ZERO, d], ["n", Vector3(w, 0, 0), w]]:
		at_wall(q[1], q[0], func() -> void:
			for p in ([[0.0, w * 0.4], [w * 0.6, w]] if q[0] == "s" else [[0.0, q[2]]]): k.block(Vector3(p[0], 0, -0.3), Vector3(p[1], FOOT, 0.02), STONE, "neswu", ["stone_c"]))
	k.surf(Vector3(0.3, 0.05, 0.3), RIGHT, OUT, [Vector2.ZERO, Vector2(w - 0.6, 0), Vector2(w - 0.6, d - 0.6), Vector2(0, d - 0.6)], UP, BOARDS)
	var xs := []
	var n := roundi(w / 1.7)
	for i in n + 1: xs.append(lerpf(0.1, w - 0.1, float(i) / n))
	for x in xs:
		for z in [0.12, d - 0.12]: k.beam(Vector3(x, FOOT if z < 1 or absf(x - w / 2) > w * 0.1 else 0.0, z), Vector3(x, h, z), 0.17, 0.17, "beam", OUT, "soue")
	for z in [d * 0.35, d * 0.68]:
		for x in [0.12, w - 0.12]: k.beam(Vector3(x, FOOT, z), Vector3(x, h, z), 0.17, 0.17, "beam", OUT, "soue")
	for z in [0.12, d - 0.12]: k.beam(Vector3(-0.1, h, z), Vector3(w + 0.1, h, z), 0.18, 0.2, "beam", UP)
	for x in [0.12, w - 0.12]: k.beam(Vector3(x, h, 0), Vector3(x, h, d), 0.18, 0.2, "beam", UP)
	for x in [0.1, w - 0.1]:
		for z in [0.12, d - 0.12]: k.beam(Vector3(x, h - 0.9, z), Vector3(x + (0.85 if x < 1 else -0.85), h - 0.08, z), 0.12, 0.12, "beam", OUT, "soud")
	for i in n + 1:
		if i > n * 0.62: continue
		for s in [1, -1]: k.beam(Vector3(xs[i], h + 0.08, d / 2 + s * d / 2), Vector3(xs[i], h + rise, d / 2), 0.13, 0.16, "beam", UP)
		k.beam(Vector3(xs[i], h + rise * 0.5, d * 0.27), Vector3(xs[i], h + rise * 0.5, d * 0.73), 0.1, 0.12, "beam", UP)
	k.beam(Vector3(xs[0] - 0.1, h + rise, d / 2), Vector3(xs[roundi(n * 0.62)] + 0.5, h + rise, d / 2), 0.12, 0.18, "beam", UP)
	poles(w, d, h)


## Poles, two decks of planks and slanting braces along the south and east sides.
func poles(w: float, d: float, h: float) -> void:
	var out := 1.0
	var n := maxi(2, roundi(w / 2.3))
	for i in n + 1:
		var x := lerpf(-0.3, w + 0.3, float(i) / n)
		pole(Vector3(x, 0, d + out), Vector3(x + k.rnd.randf_range(-0.05, 0.05), h + 1.2 + k.rnd.randf_range(-0.2, 0.35), d + out))
		pole(Vector3(x, h * 0.92, d + out + 0.1), Vector3(x, h * 0.92, d - 0.2), 0.05)
	for y in [h * 0.9, h + 0.95]: pole(Vector3(-0.6, y, d + out + 0.08), Vector3(w + 0.6, y + 0.05, d + out + 0.08), 0.05)
	pole(Vector3(-0.3, 0.1, d + out + 0.12), Vector3(w / n - 0.3, h * 0.9, d + out + 0.12), 0.045)
	for q in 3: k.beam(Vector3(-0.45, h * 0.92 + 0.08, d + 0.28 + q * 0.27), Vector3(w * 0.72 + q * 0.2, h * 0.92 + 0.08, d + 0.28 + q * 0.27), 0.25, 0.05, "beam", UP)


func pole(a: Vector3, b: Vector3, r := 0.06) -> void:
	k.pipe([a, b], r, "beam", 0.0, 5)


## Scaffolding by itself, w long, for a wall that gets something new.
func small_poles(w: float) -> void:
	poles(w, 0.0, 2.3)
	for i in 3: k.block(Vector3(0.2 + i * 0.5, 0, 1.5), Vector3(0.62 + i * 0.5, 0.28, 1.85), ["stone_%s" % "abc"[i]], "neswu")
	for i in 2: k.block(Vector3(0.4 + i * 0.5, 0.28, 1.52), Vector3(0.82 + i * 0.5, 0.54, 1.83), ["stone_%s" % "ca"[i]], "neswu")


## Squared timbers on two bearers, 2.6 long.
func lumber() -> void:
	for x in [0.4, 2.2]: k.beam(Vector3(x, 0.07, 0), Vector3(x, 0.07, 1.1), 0.14, 0.14, "beam_dark", UP)
	for row in 3:
		for i in 4 - row: k.beam(Vector3(k.rnd.randf_range(-0.12, 0.12), 0.25 + row * 0.22, 0.2 + i * 0.25 + row * 0.12), Vector3(2.6 + k.rnd.randf_range(-0.15, 0.15), 0.25 + row * 0.22, 0.2 + i * 0.25 + row * 0.12), 0.22, 0.2, "beam", UP)


func cut_stones() -> void:
	for q in [[0, 0, 0], [0.55, 0, 0.05], [1.1, 0, -0.04], [0.25, 0.32, 0.03], [0.82, 0.32, 0.0], [0.5, 0.64, 0.05], [1.5, 0, 0.5]]:
		k.block(Vector3(q[0], q[1], q[2]), Vector3(q[0] + 0.5, q[1] + 0.31, q[2] + 0.42), ["stone_" + "abc"[k.rnd.randi() % 3]], "neswu")


## A trader's cart with a striped awning, the shafts to the east. Its wheels are models of their own (cart_wheel), so that they turn. The origin is the middle of the bed, at the ground.
func market_cart() -> void:
	k.block(Vector3(-1.2, 0.62, -0.6), Vector3(1.2, 0.72, 0.6), ["boards_a"], "neswud")
	for s in [-1, 1]:
		k.block(Vector3(-1.2, 0.72, s * 0.6 - 0.03), Vector3(1.2, 0.98, s * 0.6 + 0.03), ["boards_b"], "neswu")
		k.block(Vector3(s * 1.2 - 0.03, 0.72, -0.57), Vector3(s * 1.2 + 0.03, 1.08, 0.57), ["boards_c"], "neswu")
		k.beam(Vector3(1.1, 0.6, s * 0.42), Vector3(2.5, 0.42, s * 0.42), 0.09, 0.09, "beam", UP)
		k.beam(Vector3(2.1, 0.0, s * 0.42), Vector3(2.1, 0.48, s * 0.42), 0.07, 0.07, "beam_dark", OUT)
		for x in [-1.14, 1.14]: k.beam(Vector3(x, 0.6, s * 0.56), Vector3(x, 2.1, s * 0.56), 0.08, 0.08, "beam_dark", OUT)
	k.beam(Vector3(-0.1, 0.55, -0.8), Vector3(-0.1, 0.55, 0.8), 0.1, 0.1, "beam_dark", UP)
	var step := 2.8 / 8
	for i in 8:
		var a := -1.4 + i * step
		var cloth: String = ["cloth_pale", "cloth_red"][i % 2]
		for s in [-1, 1]:
			var top := [Vector3(a, 2.45, 0), Vector3(a + step, 2.45, 0)]
			var low := [Vector3(a, 2.08, s * 0.85), Vector3(a + step, 2.08, s * 0.85)]
			var hem := [Vector3(a, 1.88, s * 0.87), Vector3(a + step, 1.88, s * 0.87)]
			for side in [-1, 1]:
				k.patch(top[0], top[1], low[1], low[0], (top[0] + low[1]) / 2 + Vector3(0, -side * 0.5, 0), [cloth])
				k.patch(low[0], low[1], hem[1], hem[0], (low[0] + hem[1]) / 2 + Vector3(0, 0, -side * s * 0.5), [cloth])


## One wheel of the market cart round its hub.
func cart_wheel() -> void: wheel(Vector3.ZERO, 0.55)


func wheel(at: Vector3, r: float) -> void:
	var rim := []
	for i in 12: rim.append(at + Vector3(cos(TAU * i / 12), sin(TAU * i / 12), 0) * (r - 0.04))
	for i in 12: k.beam(rim[i], rim[(i + 1) % 12], 0.09, 0.08, "beam", OUT)
	for i in 4: k.beam(rim[i], rim[i + 6], 0.05, 0.05, "beam_dark", OUT)
	k.block(at - Vector3(0.09, 0.09, 0.08), at + Vector3(0.09, 0.09, 0.08), ["beam"], "neswud")


## 1.6 m of fence round its middle, with one post. Its pales stand close enough to keep hens in.
func hen_fence() -> void:
	hen_post()
	pales(-0.8, 0.8, 9, 0.0)


func hen_post() -> void:
	k.block(Vector3(-0.07, 0, -0.07), Vector3(0.07, 1.12, 0.07), ["beam_dark"], "neswu")


## The gate leaf, 1.3 m long from its hinge.
func hen_gate() -> void:
	pales(0.08, 1.34, 7, 0.06)
	k.beam(Vector3(0.12, 0.3, -0.02), Vector3(1.3, 0.72, -0.02), 0.05, 0.07, "beam", UP)


func pales(from: float, to: float, count: int, foot: float) -> void:
	for y in [0.28, 0.74]: k.beam(Vector3(from, y, 0), Vector3(to, y, 0), 0.06, 0.09, "beam", UP)
	var step := (to - from) / count
	for i in count:
		var x := from + (i + 0.5) * step
		var top := 0.9 + k.rnd.randf_range(-0.05, 0.06)
		k.block(Vector3(x - 0.045, foot, 0.03), Vector3(x + 0.045, top, 0.055), ["boards_b"], "neswu")


## A small round thing in the colour of a region, r wide each way and high tall.
func ball(r: float, high: float, region: String, stalk := false) -> void:
	var rings := []
	for q in [[0.0, 0.0], [0.8, 0.22], [1.0, 0.5], [0.68, 0.84], [0.0, 1.0]]:
		var ring := []
		for i in 6: ring.append(Vector3(cos(TAU * i / 6) * q[0] * r, q[1] * high, sin(TAU * i / 6) * q[0] * r))
		rings.append(ring)
	for n in 4:
		for i in 6:
			var j := (i + 1) % 6
			var mid: Vector3 = (rings[n][i] + rings[n][j] + rings[n + 1][i] + rings[n + 1][j]) / 4
			k.patch(rings[n + 1][i], rings[n + 1][j], rings[n][j], rings[n][i], mid - UP * high * 0.5, [region])
	if stalk: k.beam(Vector3(0, high * 0.9, 0), Vector3(0.02, high * 1.4, 0), 0.02, 0.02, "beam_dark", OUT, "soue")


## The windows of the last model, lit.
func glow() -> void:
	for p in panes:
		var was := k.xf
		k.xf = p[0]
		k.picture(Vector3(-p[1] * 0.42, p[2] * 0.93, 0), RIGHT * p[1] * 0.84, Vector3.DOWN * p[2] * 0.86, "window_lit", true)
		k.xf = was
