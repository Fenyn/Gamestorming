extends "wares.gd"
## The tanners' bank over the drain: staved tubs of brown liquor, skins laced to frames, the scraping beam and the boards they stand on.


func works(list: Dictionary) -> void:
	super(list)
	list["vat_a"] = vat.bind("a")
	list["vat_b"] = vat.bind("b")
	list["vat_c"] = vat.bind("c")
	list["hide_frame"] = hide_frame
	list["hide_beam"] = hide_beam
	list["bank_edge"] = bank_edge


## A wet hide over the rim at angle `turn`: one end lies in the liquor, the other hangs down outside.
func over_rim(turn: float, r: float, top: float, wide: float, long: float) -> void:
	at(Vector3.ZERO, func() -> void:
		var rows := []
		for q in [[r - 0.34, top - 0.12], [r - 0.13, top - 0.06], [r - 0.05, top + 0.035], [r + 0.05, top + 0.03], [r + 0.075, top - long * 0.5], [r + 0.1, top - long]]:
			rows.append(range(4).map(func(k: int) -> Vector3:
				var u := k / 3.0 - 0.5
				return Vector3(u * wide * (1.0 + 0.14 * sin(q[1] * 20.0)), q[1] + rnd.randf_range(-0.012, 0.012) + (0.03 if k % 2 else 0.0) * (1.0 if q[1] < top - long * 0.8 else 0.0), q[0] - u * u * wide * 0.35 + rnd.randf_range(-0.01, 0.01))))
		cloth(rows, "drape", Vector3(0, 1, 1)), Vector3(0, turn, 0))


## 1.36 m across and 0.42 high, sunk in the bank: thick staves of uneven height, two hoops, brown liquor.
func vat(kind: String) -> void:
	var r := 0.6
	var top := 0.4
	for s in 18:
		var d := spoke(s, 18)
		var y := top + rnd.randf_range(-0.025, 0.02)
		beam(d * r + Vector3.DOWN * 0.03, d * (r + 0.02) + Vector3.UP * y, 0.215, 0.1, "timber_a" if s % 3 else "timber_b", d, 0.014, 0.006)
	for y in [0.07, 0.25]: turned([[y, r + 0.066 + y * 0.05], [y + 0.075, r + 0.07 + y * 0.05]], "strap" if y < 0.2 else "iron_edge", "", 18, true, PI / 18)
	disc(0.27, r - 0.03, "liquor_" + ("b" if kind == "b" else "a"), 18)
	# Which hides are in, and where they hang.
	match kind:
		"a":
			over_rim(0.55, r, top, 0.52, 0.3)
			over_rim(2.5, r, top, 0.4, 0.24)
		"b":
			over_rim(1.15, r, top, 0.46, 0.32)
			lump([[0.26, 0.2, 0.13, -0.15, -0.1], [0.31, 0.12, 0.07, -0.15, -0.1]], "drape", 7, 0.02)
		"c":
			over_rim(0.15, r, top, 0.6, 0.33)
			over_rim(1.75, r, top, 0.36, 0.22)
	# The pole that turns them.
	if kind != "a": beam(Vector3(-0.28, 0.2, 0.08), Vector3(-0.62, 1.12, -0.42), 0.05, 0.05, "timber_edge", Vector3.BACK, 0.0)
	# Bark and drips round the foot.
	picture(Vector3(-0.56, 0.012, 0.34), Vector3(1.12, 0, 0), Vector3(0, 0, 0.5), "wet_small")


## A skin laced out in a frame of poles 1.7 x 1.75 m that leans back on a prop.
func hide_frame() -> void:
	var lean := func(x: float, y: float, out := 0.0) -> Vector3: return Vector3(x, y, 0.26 - y * 0.2 + out)
	for x in [-0.74, 0.74]: tube([lean.call(x, 0.0), lean.call(x * 0.99, 0.9, 0.01), lean.call(x * 1.01, 1.75)], [0.055, 0.048, 0.042], "timber_b", 6)
	for y in [0.2, 1.66]: tube([lean.call(-0.86, y - 0.02, 0.05), lean.call(0.0, y - 0.012, 0.05), lean.call(0.86, y + 0.015, 0.05)], [0.05, 0.045, 0.04], "timber_a", 6)
	for x in [-0.74, 0.74]:
		for y in [0.2, 1.66]: tube([lean.call(x - 0.06, y - 0.05, 0.075), lean.call(x + 0.06, y + 0.05, 0.075)], 0.036, "rope", 5)
	tube([lean.call(0, 1.5, -0.03), Vector3(0.08, 0, -0.6)], 0.04, "timber_b", 5)
	var o: Vector3 = lean.call(-0.59, 1.55, 0.03)
	var across := Vector3(1.18, 0, 0)
	var down: Vector3 = lean.call(-0.59, 0.31, 0.03) - o
	picture(o, across, down, "skin")
	picture(o + Vector3(0, 0, -0.012), across, down, "skin")
	# Lacing from the skin's edge, u and v in shares of its picture, to the poles.
	for q in [[0.03, 0.09, -0.72, 1.55], [0.2, 0.3, -0.72, 1.2], [0.2, 0.48, -0.72, 0.92], [0.18, 0.66, -0.72, 0.62], [0.05, 0.93, -0.72, 0.32], [0.97, 0.09, 0.72, 1.56], [0.8, 0.3, 0.72, 1.18], [0.8, 0.48, 0.72, 0.94], [0.82, 0.66, 0.72, 0.6], [0.95, 0.93, 0.72, 0.34], [0.25, 0.17, -0.3, 1.65], [0.44, 0.02, -0.08, 1.65], [0.58, 0.02, 0.12, 1.65], [0.75, 0.17, 0.34, 1.65], [0.3, 0.84, -0.26, 0.21], [0.51, 0.97, 0.02, 0.21], [0.7, 0.84, 0.28, 0.21]]:
		tube([o + across * q[0] + down * q[1] + Vector3(0, 0, 0.006), lean.call(q[2], q[3], 0.05)], 0.011, "rope", 3, Vector3.UP, false)


## Half a log on legs, its round side up, with a skin over it and the two-handed knife on top. The scraper stands at its high end, -Z.
func hide_beam() -> void:
	var a := Vector3(0, 0.1, 0.62)
	var b := Vector3(0, 0.84, -0.5)
	var up := (b - a).normalized().cross(Vector3.LEFT).normalized()
	if up.y < 0: up = -up
	var log_row := func(p: Vector3, r: float, h: float) -> Array: return range(7).map(func(k: int) -> Vector3: return p + Vector3(-cos(k * PI / 6.0) * r, 0, 0) + up * sin(k * PI / 6.0) * h)
	cloth([log_row.call(b, 0.23, 0.15), log_row.call(a.lerp(b, 0.5), 0.235, 0.155), log_row.call(a, 0.24, 0.15)], "timber_b", up)
	for p in [a, b]:
		var row: Array = log_row.call(p, 0.23, 0.15)
		for k in range(1, 6): lay([row[0], row[k], row[k + 1]], (a - b).normalized() * (1.0 if p == a else -1.0), "endgrain", Vector3.RIGHT)
	block(Vector3(-0.23, 0.0, 0.5), Vector3(0.23, 0.12, 0.68), "timber_b", 0.02, 0.01)
	for x in [-0.15, 0.15]: beam(Vector3(x * 1.5, 0, -0.58), Vector3(x, 0.8, -0.4), 0.085, 0.085, "timber_b", Vector3.BACK)
	cloth([log_row.call(b + (a - b) * 0.06, 0.25, 0.17), log_row.call(a.lerp(b, 0.72), 0.262, 0.178), log_row.call(a.lerp(b, 0.45), 0.268, 0.18), log_row.call(a.lerp(b, 0.16), 0.25, 0.17)], "skin", up)
	var c := a.lerp(b, 0.62) + up * 0.2
	tube([c + Vector3(-0.3, 0.01, 0), c + Vector3(-0.12, -0.005, 0.03), c + Vector3(0.12, -0.005, 0.03), c + Vector3(0.3, 0.01, 0)], 0.016, "iron_edge", 4)
	for x in [-0.33, 0.33]: tube([c + Vector3(x * 0.88, 0.01, 0), c + Vector3(x * 1.2, 0.012, -0.01)], 0.026, "timber_edge", 5)
	# Scraped hair and flesh in a heap at the low end.
	at(Vector3(0.06, 0, 0.78), lump.bind([[0, 0.3, 0.16], [0.07, 0.2, 0.1], [0.11, 0.07, 0.04]], "sacking", 8, 0.02))


## In map metres. The kerb at the drain's far side, and boards laid on sleepers for the tanners to stand on.
func bank_edge() -> void:
	for i in 3: at(Vector3(39.02, 0, 30.5 + i), block.bind(Vector3(-0.17, -0.1, -0.47), Vector3(0.18, 0.13 + 0.015 * (i % 2), 0.47), "gutmud_a" if i % 2 else "gutmud_b", 0.04, 0.018), Vector3(0, rnd.randf_range(-0.04, 0.04), 0.04 * (i - 1)))
	for i in 9: beam(Vector3(39.5 + i * 0.86, 0.025, 30.96), Vector3(39.52 + i * 0.86, 0.025, 31.46), 0.09, 0.05, "timber_b", Vector3.UP, 0.0)
	for k in 3:
		var x := 39.35 + 0.1 * k
		while x < 46.6:
			var l := minf(rnd.randf_range(1.3, 2.3), 46.85 - x)
			var gone := rnd.randf() < 0.12
			if not gone: beam(Vector3(x, 0.066 + rnd.randf_range(-0.004, 0.01), 31.05 + k * 0.165), Vector3(x + l - 0.02, 0.066, 31.05 + k * 0.165 + rnd.randf_range(-0.012, 0.012)), 0.152, 0.035, "grey_a" if rnd.randf() < 0.5 else "grey_b", Vector3.UP, 0.008)
			x += l
