extends "parts.gd"
## The pump and the two stalls.

# ---------------------------------------------------------------- the pump

func pump(bare := false) -> void:
	var p: float = SIZE.pump_plinth / 2
	# Two courses of old slabs, sunk at one corner.
	for x in 2:
		for z in 2:
			block(Vector3(-p + x * p, 0, -p + z * p) + Vector3(0.008, 0, 0.008), Vector3(x * p, 0.11 - 0.02 * ((x + z) % 2), z * p) - Vector3(0.008, 0, 0.008), "stone_b" if (x + z) % 2 else "stone_a", 0.045, 0.024)
	picture(Vector3(-1.4, 0.012, -1.15), Vector3(2.8, 0, 0), Vector3(0, 0, 2.6), "wet")
	block(Vector3(-0.5, 0.08, -p + 0.1), Vector3(0.5, 0.24, -0.08), "stone_a", 0.04, 0.012)
	at(Vector3(0, 0.08, 0.42), trough)
	at(Vector3(0, 0.22, -0.42), pump_post.bind(bare), Vector3(0.02, 0, 0.035))


## A trough of old rough stones, no two alike, held by iron straps over the lip.
func trough() -> void:
	var s: Vector3 = SIZE.trough
	var w := s.x / 2
	var d := s.z / 2
	var t := 0.18
	for side in [-1, 1]:
		var joint: float = 0.16 * side
		var z0: float = minf(side * d, side * (d - t))
		for half in [[-w, joint - 0.006, 0.0], [joint + 0.006, w, 0.045]]:
			block(Vector3(half[0], 0, z0), Vector3(half[1], s.y - half[2] * (1 if side > 0 else 0.4), z0 + t), "stone_a" if side * half[0] > 0 else "stone_b", 0.055, 0.022)
		block(Vector3(minf(side * (w - 0.01), side * (w - t)), 0, -d + t - 0.03), Vector3(maxf(side * (w - 0.01), side * (w - t)), s.y - 0.05, d - t + 0.03), "stone_b", 0.05, 0.016)
		# A strap over the front lip and down the outside.
		var x: float = side * 0.5
		var y := s.y - (0.045 if side > 0 else 0.0)
		block(Vector3(x - 0.05, y - 0.02, d - t - 0.03), Vector3(x + 0.05, y + 0.03, d + 0.03), "iron_edge", 0.01, 0.003)
		block(Vector3(x - 0.05, 0.1, d - 0.01), Vector3(x + 0.05, y + 0.01, d + 0.035), "iron", 0.01, 0.003)
		for q in [0.16, 0.34]: bolt(Vector3(x, q, d + 0.035), Vector3.BACK, 0.028)
	lay([Vector3(-w + t, s.y - 0.12, -d + t), Vector3(w - t, s.y - 0.12, -d + t), Vector3(w - t, s.y - 0.12, d - t), Vector3(-w + t, s.y - 0.12, d - t)], Vector3.UP, "water", Vector3.RIGHT)


func pump_post(bare := false) -> void:
	var h: float = SIZE.pump_post - 0.22
	var half := 0.235
	beam(Vector3.ZERO, Vector3(0, h, 0), half * 2.3, half * 2.3, "timber_a", Vector3.BACK, 0.06, 0.012, 0.84)
	band(0.12, half * 1.13, 0.12)
	band(h - 0.62, half * 1.05, 0.12)
	# A mended split: rope wound round the post.
	for k in 3: rope(arc(Vector3(0, 0.36 + k * 0.05, 0), Vector3(half * 1.36, 0, 0), Vector3(0, 0, half * 1.36), 0.39, TAU + 0.39, 8), 0.028)
	# Two slanted braces to the ground.
	for side in [-1, 1]:
		beam(Vector3(side * 0.6, 0.0, 0), Vector3(side * 0.16, 0.62, 0), 0.23, 0.18, "timber_b")
	# The spout: a fat iron nose that stands out over the middle of the trough, and the leak from it.
	var y := 0.9
	tube([Vector3(0, y, half), Vector3(0, y, half + 0.06)], 0.17, "iron_edge", 8)
	tube([Vector3(0, y, half - 0.03), Vector3(0, y + 0.03, 0.58), Vector3(0, y - 0.01, 0.76), Vector3(0, y - 0.13, 0.84), Vector3(0, y - 0.21, 0.85)], [0.105, 0.1, 0.095, 0.095, 0.105], "spout", 8)
	tube([Vector3(0, y - 0.18, 0.848), Vector3(0, y - 0.225, 0.852)], 0.122, "worn", 8)
	picture(Vector3(-0.06, y - 0.2, 0.86), Vector3(0.12, 0, 0), Vector3(0, -0.5, 0), "drip")
	if bare: at(Vector3.ZERO, pump_pin, Vector3(0, PI / 4, 0))
	else: pump_handle(half, h)
	# A steep little gable keeps the rain out. It covers the post only.
	var top := Vector3(0, h + 0.58, 0)
	for side in [-1, 1]:
		var eave := Vector3(side * 0.42, h - 0.04, 0)
		var rows := []
		for i in 3:
			var q := top.lerp(eave, i / 2.0) + Vector3(0, -0.025 if i == 1 else 0.0, 0)
			rows.append([q + Vector3(0, 0, -0.34), q + Vector3(0, -0.02, 0), q + Vector3(0, 0, 0.34)])
		cloth(rows, "shingle", Vector3(side, 0.7, 0).normalized())
		beam(eave + Vector3(0, -0.02, -0.36), eave + Vector3(0, -0.02, 0.36), 0.1, 0.08, "timber_b")
		for z in [-0.29, 0.29]: beam(top + Vector3(-side * 0.02, -0.06, z), eave + Vector3(0, -0.05, z), 0.12, 0.12, "timber_a")
		at(Vector3(side * half * 0.85, h - 0.05, 0.12), corbel.bind(0.17, 0.3, 0.16), Vector3(0, 0.0 if side > 0 else PI, 0))
	block(Vector3(-half, h - 0.02, -0.26), Vector3(half, h + 0.12, 0.26), "timber_b", 0.02, 0.006)
	beam(top + Vector3(0, 0.0, -0.42), top + Vector3(0, 0.025, 0.42), 0.15, 0.13, "timber_a")

## An iron fork on the east side and a long iron lever that hangs clear of the post, with a wooden grip.
func pump_handle(half: float, h: float) -> void:
	for z in [-0.09, 0.09]: beam(Vector3(half - 0.03, h - 0.3, z), Vector3(half + 0.24, h - 0.24, z), 0.05, 0.13, "iron", Vector3.UP, 0.0, 0.002)
	tube([Vector3(half + 0.17, h - 0.26, -0.16), Vector3(half + 0.17, h - 0.26, 0.16)], 0.045, "iron_edge", 6)
	var x := half + 0.17
	tube([Vector3(half - 0.04, h - 0.14, 0), Vector3(x, h - 0.24, 0), Vector3(x + 0.3, h - 0.3, 0), Vector3(x + 0.5, h - 0.5, 0), Vector3(x + 0.55, h - 0.84, 0), Vector3(x + 0.62, h - 1.02, 0)], [0.05, 0.07, 0.056, 0.05, 0.045, 0.04], "iron_edge", 6)
	tube([Vector3(x + 0.55, h - 0.86, 0), Vector3(x + 0.66, h - 1.14, 0)], 0.065, "timber_edge", 6)


## The fork alone, for someone whose pictures hold the lever. Its pin is 1.12 m over the ground.
func pump_pin() -> void:
	for z in [-0.08, 0.08]: beam(Vector3(0.2, 0.8, z), Vector3(0.42, 0.93, z), 0.05, 0.12, "iron", Vector3.UP, 0.0, 0.002)
	tube([Vector3(0.364, 0.9, -0.14), Vector3(0.364, 0.9, 0.14)], 0.045, "iron_edge", 6)


# ---------------------------------------------------------------- the stalls

func stall_a() -> void:
	var s: Vector3 = SIZE.stall
	var w := s.x / 2
	var d := s.z / 2
	stall_frame(s, 1.3)
	# The awning: patched canvas that sags between its poles, over the back two thirds, so the goods show from above.
	var rows := []
	for i in 5:
		var t := i / 4.0
		var row := []
		for k in 9:
			var u := k / 8.0
			var sag := sin(u * PI * 2.0) ** 2 * 0.12 * sin(minf(t, 0.8) / 0.8 * PI)
			var x := lerpf(-w, w, u)
			if i == 4: row.append(Vector3(x, 1.25 - [0.0, 0.05, 0.09, 0.03, 0.0, 0.06, 0.1, 0.05, 0.0][k], 0.325))
			else: row.append(Vector3(x, lerpf(s.y, 1.42, t / 0.75) - sag + rnd.randf_range(-0.008, 0.008), lerpf(-d - 0.02, 0.275, t / 0.75)))
		rows.append(row)
	cloth(rows, "canvas")
	# Three trays: a few turnips, an empty one, a few bruised apples. A pot, a string of onions.
	for k in 3: at(Vector3(-0.6 + k * 0.6, SIZE.counter + 0.03, 0.29), produce_box.bind(["turnip", "", "apple"][k], 0.058, [6, 0, 5][k]), Vector3(0.28, rnd.randf_range(-0.05, 0.05), 0))
	at(Vector3(-0.45, SIZE.counter + 0.04, -0.14), pot.bind(0.12, "pot", false))
	at(Vector3(0.02, 1.23, 0.24), lantern.bind(0.85), Vector3(0, 0.3, 0.04))
	rope([Vector3(0.6, 1.24, 0.24), Vector3(0.61, 0.96, 0.25)], 0.012)
	for i in 5: at(Vector3(0.6 + (0.035 if i % 2 else -0.035), 1.13 - i * 0.05, 0.26), turned.bind([[-0.04, 0.0], [0.0, 0.05], [0.05, 0.0]], "onion", "", 5))


## `inset` moves the west posts in, so that somebody can work at that end of the counter.
## Four stout posts, a counter on boards and two bent braces. `front` is the height of the front rail.
func stall_frame(s: Vector3, front: float, inset := 0.0) -> void:
	var w := s.x / 2 - 0.13
	var d := s.z / 2 - 0.12
	var c: float = SIZE.counter
	for side in [-1, 1]:
		var at_x: float = w if side > 0 else inset - w
		beam(Vector3(at_x, 0, -d), Vector3(at_x + side * 0.01, s.y - 0.04, -d), 0.24, 0.24, "timber_b", Vector3.BACK, 0.035, 0.008, 0.85)
		beam(Vector3(at_x, 0, 0.17), Vector3(at_x - side * 0.015, front, 0.17), 0.25, 0.25, "timber_a", Vector3.BACK, 0.04, 0.008, 0.85)
		beam(Vector3(at_x, s.y - 0.12, -d), Vector3(at_x, front - 0.04, 0.2), 0.09, 0.1, "timber_b")
		# A knee brace under the rail, a foot rail along the ground.
		beam(Vector3((at_x - side * 0.04), front - 0.42, 0.17), Vector3((at_x - side * 0.42), front - 0.04, 0.17), 0.17, 0.16, "timber_b", Vector3.BACK)
		at(Vector3((at_x - side * 0.1), front - 0.06, 0.17), corbel.bind(0.2, 0.2, 0.2), Vector3(0, PI if side > 0 else 0.0, 0))
		beam(Vector3(at_x, 0.09, -d), Vector3(at_x, 0.09, d + 0.05), 0.12, 0.12, "timber_b")
		block(Vector3(at_x - 0.127, front - 0.56, 0.04), Vector3(at_x + 0.127, front - 0.46, 0.3), "iron", 0.01, 0.002)
	beam(Vector3(-w - 0.13, front - 0.01, 0.17), Vector3(w + 0.13, front + 0.02, 0.17), 0.2, 0.2, "timber_a", Vector3.UP, 0.03)
	beam(Vector3(-w - 0.2, s.y - 0.09, -d), Vector3(w + 0.2, s.y - 0.09, -d), 0.18, 0.18, "timber_b")
	# The front: upright boards of odd widths, one missing, one nailed across.
	var x := -w
	var i := 0
	while x < w - 0.06:
		var b := minf(rnd.randf_range(0.17, 0.27), w - x)
		if i != 5: beam(Vector3(x + b / 2, 0.02 + rnd.randf() * 0.05, d - 0.02), Vector3(x + b / 2, c - 0.04, d - 0.02), b - 0.012, 0.04, "timber_b" if i % 3 == 1 else "timber_a", Vector3.BACK, 0.012)
		x += b
		i += 1
	beam(Vector3(0.05, 0.2, d + 0.015), Vector3(w + 0.02, 0.35, d + 0.015), 0.14, 0.035, "timber_a", Vector3.BACK, 0.012)
	for q in [Vector3(0.13, 0.215, d + 0.03), Vector3(w - 0.07, 0.335, d + 0.03)]: bolt(q, Vector3.BACK, 0.02)
	# The counter: three thick planks that do not end together.
	for k in 3:
		beam(Vector3(-w - 0.09 - rnd.randf() * 0.04, c, -0.17 + k * 0.265), Vector3(w + 0.09 + rnd.randf() * 0.04, c + rnd.randf_range(-0.006, 0.006), -0.17 + k * 0.265), 0.25, 0.09, "timber_a", Vector3.UP, 0.02)


func produce_box(kind: String, r: float, count: int) -> void:
	for z in [-0.17, 0.17]: beam(Vector3(-0.28, 0.07, z), Vector3(0.28, 0.07, z), 0.04, 0.13, "timber_a", Vector3.UP, 0.0)
	for x in [-0.26, 0.26]: beam(Vector3(x, 0.07, -0.17), Vector3(x, 0.07, 0.17), 0.04, 0.12, "timber_b", Vector3.UP, 0.0)
	lay([Vector3(-0.25, 0.05, -0.16), Vector3(0.25, 0.05, -0.16), Vector3(0.25, 0.05, 0.16), Vector3(-0.25, 0.05, 0.16)], Vector3.UP, "timber_b", Vector3.RIGHT)
	# What is left has rolled down to the front.
	for i in count:
		var q := Vector3(-0.16 + (i % 4) * r * 2.1 + (r if i >= 4 else 0.0), 0.05 + r * 0.5, 0.09 - (i / 4) * r * 1.9)
		at(q, turned.bind([[-r * 0.35, r * 0.85], [r * 0.3, r], [r * 0.8, r * 0.55]], kind, kind, 6, false, rnd.randf()), Vector3(rnd.randf_range(-0.3, 0.3), 0, rnd.randf_range(-0.3, 0.3)))


## The ironmonger's: a roof of warped boards, pots on hooks, and a barrel where one leg has gone.
func stall_b() -> void:
	var s: Vector3 = SIZE.stall
	var w := s.x / 2
	stall_frame(s, 1.34, 0.32)
	for k in 7:
		var x := lerpf(-w + 0.17, w - 0.17, k / 6.0)
		var y := rnd.randf_range(-0.012, 0.018) + (0.03 if k % 2 else 0.0)
		beam(Vector3(x, s.y + y, -s.z / 2 - 0.02), Vector3(x + rnd.randf_range(-0.02, 0.02), 1.4 + y, 0.33 + rnd.randf_range(-0.04, 0.05)), 0.32, 0.055, "timber_b" if k % 3 else "timber_a", Vector3.UP, 0.014, 0.01)
	beam(Vector3(-w - 0.02, 1.6, -0.12), Vector3(w * 0.4, 1.63, -0.14), 0.1, 0.06, "timber_a", Vector3.UP, 0.014)
	at(Vector3(-0.42, 1.24, 0.24), pot.bind(0.13, "pot", true))
	at(Vector3(0.4, 1.23, 0.25), lantern.bind(0.85), Vector3(0, 0.1, -0.03))
	# On the counter: a cracked pot, one on its side, an empty tray, a mended hammer, one horseshoe.
	var y: float = SIZE.counter + 0.05
	at(Vector3(-0.74, y, 0.395), iron_tray)
	at(Vector3(-0.5, y, -0.05), pot.bind(0.15, "pot", false), Vector3(0, 2.2, 0))
	at(Vector3(-0.12, y + 0.1, 0.2), pot.bind(0.11, "pot", false), Vector3(1.45, 0.5, 0))
	at(Vector3(0.22, y - 0.01, 0.26), produce_box.bind("", 0.055, 0), Vector3(0.22, 0.1, 0))
	at(Vector3(0.6, y + 0.04, 0.42), hammer, Vector3(0, 0.2, 0))


## A flat tray of old iron at the west end, where the stallholder sorts it: bent nails, a hinge, two horseshoes.
func iron_tray() -> void:
	block(Vector3(-0.24, 0, -0.09), Vector3(0.24, 0.02, 0.1), "timber_b", 0.0, 0.0)
	for z in [-0.085, 0.095]: block(Vector3(-0.25, 0, z - 0.014), Vector3(0.25, 0.055, z + 0.014), "timber_edge", 0.0, 0.003)
	for x in [-0.24, 0.24]: block(Vector3(x - 0.014, 0, -0.09), Vector3(x + 0.014, 0.05, 0.1), "timber_edge", 0.0, 0.003)
	at(Vector3(0.13, 0.04, -0.01), horseshoe, Vector3(0.1, 0.5, 0))
	at(Vector3(0.02, 0.055, 0.03), horseshoe, Vector3(-0.2, 2.2, 0.1))
	at(Vector3(-0.09, 0.035, 0.0), func() -> void:
		for side in [-1, 1]: block(Vector3(side * 0.045 - 0.04, 0, -0.05), Vector3(side * 0.045 + 0.04, 0.014, 0.05), "iron_edge" if side > 0 else "iron", 0.0, 0.003)
		tube([Vector3(0, 0.012, -0.055), Vector3(0, 0.012, 0.055)], 0.013, "iron_edge", 4), Vector3(0, 0.4, 0.15))
	for i in 9:
		at(Vector3(rnd.randf_range(-0.21, 0.2), 0.035 + rnd.randf() * 0.02, rnd.randf_range(-0.05, 0.06)), func() -> void: tube([Vector3(-0.045, 0, 0), Vector3(0.01, 0.012, 0), Vector3(0.045, 0, 0.02)], [0.012, 0.009, 0.004], "iron_edge" if i % 3 else "rope", 3, Vector3.UP, false), Vector3(0, rnd.randf() * TAU, 0))


## A forge hammer whose handle has split and is bound with cord.
func hammer() -> void:
	beam(Vector3(-0.2, 0, 0), Vector3(0.16, 0, 0), 0.035, 0.035, "timber_edge", Vector3.UP, 0.0)
	block(Vector3(0.13, -0.045, -0.09), Vector3(0.22, 0.05, 0.09), "iron_edge", 0.02, 0.004)
	tube([Vector3(-0.06, 0, 0), Vector3(0.03, 0, 0)], 0.03, "rope", 5)


func pot(r: float, region: String, hung: bool) -> void:
	var y := -r * 1.9 if hung else 0.0
	at(Vector3(0, y, 0), turned.bind([[0, r * 0.55], [r * 0.25, r * 0.92], [r * 0.75, r], [r * 1.05, r * 0.82], [r * 1.15, r * 0.95], [r * 1.15, r * 0.78]], region, "dark", 7, true))
	var grip := arc(Vector3(0, y + r * 1.1, 0), Vector3(r * 0.9, 0, 0), Vector3(0, r * 0.8, 0), 0, PI, 5)
	if hung: tube(grip, 0.013, "iron_edge", 4)
	else:
		for side in [-1, 1]: tube(arc(Vector3(side * r * 0.9, r * 0.8, 0), Vector3(side * r * 0.35, 0, 0), Vector3(0, r * 0.25, 0), -PI / 2, PI / 2, 3), 0.014, "iron_edge", 4)


func horseshoe() -> void:
	tube(arc(Vector3.ZERO, Vector3(0.07, 0, 0), Vector3(0, 0, 0.085), -0.9, PI + 0.9, 7), 0.017, "iron_edge", 4)
