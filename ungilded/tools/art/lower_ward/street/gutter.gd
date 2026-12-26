extends "works.gd"
## The kerb gutter from the stair to the drain, and what is left of the palace's old road. Both are in map metres.

const DEEP := 0.17
## The road between its kerbs, and the two ruts that carts have worn into it.
const ROAD := [21.66, 25.0]
const RUTS := [22.55, 24.0]


func works(list: Dictionary) -> void:
	super(list)
	list["gutter_run"] = gutter_run
	list["old_road"] = old_road


## One straight stretch. `far` is the side (local z, -1 or 1) whose inner wall the default view shows. `muddy` 0 to 1: how far the lane has crept over the stones.
## `bare` lists the stretches, in metres from a, where a slab or the grate lies over it.
func stretch(a: Vector3, b: Vector3, far: int, muddy: float, bare := []) -> void:
	var held := xf
	var d := b - a
	xf = held * Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), a)
	var l := d.length()
	# The bed, in lengths of up to 2 m.
	var x := 0.0
	var k := rnd.randi() % 4
	while x < l - 0.01:
		var s := minf(2.0, l - x)
		var kind: String = ("bed_f" if k % 3 == 1 else "bed_e") if muddy > 0.9 else "bed_" + ["a", "b", "a", "c"][k % 4]
		picture(Vector3(x, 0.012, DEEP * far), Vector3(s, 0, 0), Vector3(0, 0, -2 * DEEP * far), kind)
		x += s
		k += 1
	for side in [-1, 1]:
		x = 0.0
		while x < l - 0.12:
			var s := minf(rnd.randf_range(0.6, 1.3), l - x)
			if l - x - s < 0.3: s = l - x
			var hidden := bare.any(func(q: Array) -> bool: return x + s > q[0] - 0.05 and x < q[1] + 0.05 and minf(x + s, q[1]) - maxf(x, q[0]) > s * 0.7)
			var gone := rnd.randf() < 0.05 + 0.09 * muddy
			var top := rnd.randf_range(0.03, 0.06)
			var kind := "gutmud" if muddy > 0.9 else "gutstone"
			var wide := rnd.randf_range(0.17, 0.23)
			if gone and not hidden:
				# Where a stone has gone its hole has filled with mud.
				at(Vector3(x + s / 2, 0.0, side * (DEEP + 0.07)), lump.bind([[0.0, s * 0.5, 0.11], [0.022, s * 0.36, 0.06]], "mud", 6, 0.02))
			elif not hidden:
				at(Vector3(x + s / 2, 0, side * (DEEP + wide / 2 - 0.012 + rnd.randf() * 0.014)), block.bind(Vector3(-s / 2 + 0.01, -0.05, -wide / 2), Vector3(s / 2 - 0.01, top, wide / 2), kind + ("_a" if rnd.randf() < 0.6 else "_b"), 0.022, 0.012), Vector3(rnd.randf_range(-0.05, 0.1) * side, rnd.randf_range(-0.03, 0.03), rnd.randf_range(-0.03, 0.03)))
				if rnd.randf() < 0.1 + 0.55 * muddy:
					var w := minf(s + 0.1, 2.0)
					var u := rnd.randi() % int(maxf(1, 128 - w * 64))
					var z0: float = side * (DEEP + wide * 0.42)
					var z1: float = side * (DEEP + wide * 0.42 + 0.24)
					poly([Vector3(x - 0.05, top + 0.02, z0), Vector3(x - 0.05 + w, top + 0.02, z0), Vector3(x - 0.05 + w, 0.008, z1), Vector3(x - 0.05, 0.008, z1)], Vector3.UP, "mud_lip", [Vector2(u, 0), Vector2(u + w * 64, 0), Vector2(u + w * 64, 20), Vector2(u, 20)])
			x += s
	xf = held


## Two thick slabs over the channel where people cross, hollowed by feet. The channel runs along x.
func crossing(where: Vector3, wide: float, turn: float, broken := false, muddy := false) -> void:
	var stone: Array = ["slab_m", "slab_m", "slab_m"] if muddy else ["slab_a", "slab_b", "slab_c"]
	at(where, func() -> void:
		var m := rnd.randf_range(-0.12, 0.12)
		at(Vector3((m - wide / 2) / 2, 0, 0), block.bind(Vector3(-(m + wide / 2) / 2, 0.0, -0.37), Vector3((m + wide / 2) / 2 - 0.012, 0.075, 0.36), stone[0], 0.028, 0.014), Vector3(0.01, 0, -0.012))
		var w := wide / 2 - m
		var c := m + w / 2
		if not broken: at(Vector3(c, 0, 0), block.bind(Vector3(-w / 2 + 0.012, 0.0, -0.35), Vector3(w / 2, 0.066, 0.38), stone[1], 0.028, 0.014), Vector3(-0.015, 0.02, 0.016))
		else:
			# Split across, one half sunk, a corner gone, held by an iron cramp.
			at(Vector3(c, 0, -0.17), block.bind(Vector3(-w / 2 + 0.012, 0.0, -0.18), Vector3(w / 2, 0.07, 0.15), stone[1], 0.022, 0.016), Vector3(0.03, 0.03, 0))
			at(Vector3(c - 0.05, 0, 0.19), block.bind(Vector3(-w / 2 + 0.06, 0.0, -0.17), Vector3(w / 2 - 0.08, 0.05, 0.17), stone[2], 0.022, 0.016), Vector3(0.07, -0.05, 0.02))
			at(Vector3(c + w * 0.36, 0, 0.24), block.bind(Vector3(-0.07, 0, -0.06), Vector3(0.07, 0.032, 0.07), stone[2], 0.012, 0.012), Vector3(0, 0.7, 0))
			plank(Vector3(c - 0.06, 0.075, -0.1), Vector3(c - 0.08, 0.062, 0.12), 0.035, 0.018, "iron_edge", Vector3.UP), Vector3(0, turn, 0))


## Silt that has settled, with what the water brought.
func silt(c: Vector3, along: float, across: float, count: int, turn := 0.0) -> void:
	at(c, func() -> void:
		lump([[0.0, along, across], [0.03, along * 0.72, across * 0.7], [0.042, along * 0.3, across * 0.3]], "mud", 9, 0.012)
		scraps(Vector3(0, 0.045, 0), along * 0.55, count), Vector3(0, turn, 0))


func gutter_run() -> void:
	var h := PI / 2
	stretch(Vector3(25.45, 0, 7.3), Vector3(25.45, 0, 23.8), 1, 0.15, [[2.0, 3.1], [10.65, 11.75], [14.1, 16.1]])
	stretch(Vector3(25.28, 0, 23.62), Vector3(23.89, 0, 23.62), 1, 0.3)
	stretch(Vector3(23.72, 0, 23.45), Vector3(23.72, 0, 32.6), 1, 1.0, [[3.55, 4.75]])
	stretch(Vector3(23.89, 0, 32.42), Vector3(36.05, 0, 32.42), -1, 1.0, [[2.6, 3.6], [6.1, 7.1], [9.35, 10.65]])
	# The pump's spill.
	stretch(Vector3(24.2, 0, 25.4), Vector3(23.89, 0, 25.4), 1, 0.4)
	crossing(Vector3(25.45, 0, 9.85), 1.1, h)
	crossing(Vector3(25.45, 0, 18.5), 1.1, h, true)
	crossing(Vector3(23.72, 0, 27.6), 1.2, h, false, true)
	crossing(Vector3(27.0, 0, 32.42), 1.0, 0, false, true)
	crossing(Vector3(30.5, 0, 32.42), 1.0, 0, true, true)
	crossing(Vector3(33.9, 0, 32.42), 1.3, 0, false, true)
	grate(Vector3(25.45, 0, 22.42))
	# Caught at the grate, and dropped where the water turns.
	silt(Vector3(25.43, 0.0, 21.2), 0.15, 0.3, 9)
	at(Vector3(25.5, 0.05, 21.3), lump.bind([[0, 0.1, 0.09], [0.05, 0.07, 0.06], [0.075, 0.02, 0.02]], "straw", 7, 0.014))
	plank(Vector3(25.33, 0.05, 21.12), Vector3(25.62, 0.09, 21.36), 0.05, 0.025, "timber_a")
	cloth([[Vector3(25.32, 0.075, 21.3), Vector3(25.44, 0.08, 21.36)], [Vector3(25.28, 0.03, 21.12), Vector3(25.4, 0.045, 21.14)], [Vector3(25.32, 0.022, 20.94), Vector3(25.38, 0.022, 20.92)]], "wash_rag")
	silt(Vector3(25.4, 0.0, 23.64), 0.2, 0.15, 5, 0.6)
	silt(Vector3(23.76, 0.0, 23.7), 0.15, 0.22, 4)
	silt(Vector3(23.74, 0.0, 32.32), 0.16, 0.26, 7, 0.3)
	silt(Vector3(23.76, 0.0, 26.86), 0.14, 0.2, 5)
	silt(Vector3(33.05, 0.0, 32.42), 0.22, 0.15, 6)
	fall()


## The iron grate that carts cross: two long bars let into the stones, and cross bars that wheels have bent.
func grate(c: Vector3) -> void:
	at(c, func() -> void:
		for x in [-0.24, 0.24]:
			for k in 2: block(Vector3(x - 0.05, -0.03, -1.0 + k), Vector3(x + 0.05, 0.05, -0.01 + k), "iron", 0.012, 0.004)
		for i in 15:
			if i == 9: continue
			var z := -0.93 + i * 0.132
			var bent := 0.022 if i in [4, 5, 10] else 0.0
			plank(Vector3(-0.21, 0.04, z), Vector3(0.0, 0.04 - bent, z + rnd.randf_range(-0.012, 0.012)), 0.062, 0.022, "iron_edge" if i % 3 else "worn", Vector3.UP, 0.003)
			plank(Vector3(0.0, 0.04 - bent, z), Vector3(0.21, 0.04, z), 0.062, 0.022, "iron_edge" if i % 3 else "worn", Vector3.UP, 0.003)
		for z in [-0.98, 0.98]: block(Vector3(-0.28, -0.03, z - 0.04), Vector3(0.28, 0.056, z + 0.04), "iron", 0.012, 0.004))


## The last stone, worn to a spout, where the gutter falls into the drain.
func fall() -> void:
	for side in [-1, 1]: block(Vector3(35.6, -0.12, 32.42 + side * 0.26 - 0.11), Vector3(36.14, 0.09, 32.42 + side * 0.26 + 0.11), "gutmud_a", 0.035, 0.016)
	block(Vector3(35.8, -0.12, 32.27), Vector3(36.22, 0.018, 32.57), "gutmud_b", 0.02, 0.01)
	picture(Vector3(35.78, 0.026, 32.3), Vector3(0.43, 0, 0), Vector3(0, 0, 0.24), "bed_e")
	picture(Vector3(36.235, 0.02, 32.54), Vector3(0, 0, -0.24), Vector3(0.01, -0.5, 0), "bed_e")
	scraps(Vector3(35.9, 0.04, 32.35), 0.1, 3)


# ---------------------------------------------------------------- the old road

func taken(a: Vector2, b: Vector2) -> bool:
	# The gutter's own ground, and the pump's.
	return Rect2(a, b - a).intersects(Rect2(23.36, 23.24, 2.6, 0.76)) or Rect2(a, b - a).intersects(Rect2(23.36, 23.3, 0.74, 9.0)) or Rect2(a, b - a).intersects(Rect2(23.95, 23.9, 2.1, 2.2))


## One slab, with the ruts that cross it.
func paver(a: Vector2, b: Vector2, top: float, kind: String, lean: Vector2) -> void:
	var c := (a + b) / 2
	var h := (b - a) / 2
	at(Vector3(c.x, 0, c.y), func() -> void:
		block(Vector3(-h.x, -0.05, -h.y), Vector3(h.x, top, h.y), kind, 0.03, 0.014)
		for q in RUTS:
			var x: float = q + sin(c.y * 0.7 + q) * 0.05
			if x - 0.11 < a.x or x + 0.11 > b.x: continue
			var l := minf((b.y - a.y), 2.0)
			var u := fposmod(a.y * 64, 128 - l * 64)
			var y := top + 0.007
			poly([Vector3(x - c.x + 0.11, y, -h.y + 0.02), Vector3(x - c.x + 0.11, y, h.y - 0.02), Vector3(x - c.x - 0.11, y, h.y - 0.02), Vector3(x - c.x - 0.11, y, -h.y + 0.02)], Vector3.UP, "rut", [Vector2(u, 14), Vector2(u + l * 64, 14), Vector2(u + l * 64, 0), Vector2(u, 0)]), Vector3(lean.x, 0, lean.y))


## Uneven slabs in broken rows. Toward the square more of them are split, sunk or gone, and cobbles fill the holes.
func old_road() -> void:
	var z := 7.1
	var row := 0
	while z < 29.3:
		var x: float = ROAD[0] + rnd.randf_range(-0.06, 0.12)
		var worn := clampf((z - 8.0) / 20.0, 0.0, 1.0)
		var low := z
		var cuts := []
		while x < ROAD[1] - 0.3:
			var w := rnd.randf_range(0.6, 1.35)
			if ROAD[1] - x - w < 0.45: w = ROAD[1] - x
			cuts.append([x, minf(w, 1.4)])
			x += w
		var deep := rnd.randf_range(0.62, 1.2)
		for q in cuts:
			var a := Vector2(q[0] + 0.02, z + rnd.randf_range(0.0, 0.05))
			var b := Vector2(q[0] + q[1] - 0.02, z + deep - rnd.randf_range(0.02, 0.07))
			if taken(a, b): continue
			var luck := rnd.randf()
			var top := rnd.randf_range(0.028, 0.05)
			var lean := Vector2(rnd.randf_range(-0.012, 0.012), rnd.randf_range(-0.012, 0.012))
			if luck < 0.05 + 0.2 * worn:
				# Taken long ago. Cobbles, or only mud.
				if rnd.randf() < 0.65: picture(Vector3(a.x, 0.013, a.y), Vector3(minf(b.x - a.x, 1.5), 0, 0), Vector3(0, 0, minf(b.y - a.y, 1.31)), "cobbles")
			elif luck < 0.17 + 0.25 * worn:
				# Split in two, and the halves have settled apart.
				var t := rnd.randf_range(0.35, 0.65)
				if q[1] > deep:
					var m := lerpf(a.x, b.x, t)
					paver(a, Vector2(m - 0.012, b.y), top, "slab_c", Vector2(0.012, -0.03))
					paver(Vector2(m + 0.012, a.y), b, top - 0.012, "slab_d", Vector2(-0.015, 0.03))
				else:
					var m := lerpf(a.y, b.y, t)
					paver(a, Vector2(b.x, m - 0.012), top, "slab_c", Vector2(0.03, 0.01))
					paver(Vector2(a.x, m + 0.012), b, top - 0.012, "slab_d", Vector2(-0.03, -0.01))
			elif luck < 0.27 + 0.25 * worn: paver(a, b, 0.012, "slab_b", lean * 3.0)
			else: paver(a, b, top, "slab_" + ["a", "a", "b", "c", "d"][rnd.randi() % 5], lean)
		z += deep
		row += 1
		if z == low: break
	# The west kerb, sunk, with gaps where stones were taken.
	z = 7.2
	while z < 28.8:
		var l := rnd.randf_range(0.6, 1.25)
		if rnd.randf() > 0.2 and not (z + l > 20.9 and z < 24.0): at(Vector3(21.5, 0, z + l / 2), block.bind(Vector3(-0.13, -0.05, -l / 2 + 0.015), Vector3(0.13, rnd.randf_range(0.05, 0.095), l / 2 - 0.015), "gutstone_a" if rnd.randf() < 0.6 else "gutstone_b", 0.035, 0.014), Vector3(0, rnd.randf_range(-0.03, 0.03), rnd.randf_range(-0.05, 0.08)))
		z += l
