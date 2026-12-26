extends "tannery.gd"
## The cooper's fire and bench, the privies, the ward's tips, coal, the candle rack, and the drain rakers' gate and rakes.
##   python draw_trades.py, then Godot --headless --path <project> -s <this file>. It writes every finished piece of the trades.


func works(list: Dictionary) -> void:
	super(list)
	list["hoop_fire"] = hoop_fire
	list["shave_horse"] = shave_horse
	list["privy"] = privy
	list["tip"] = tip
	list["coal_heap"] = coal_heap
	list["candle_rack"] = candle_rack
	list["raker_gate"] = raker_gate
	list["rakes"] = rakes


## Tongues of fire at the size of the kit's pixels, about a point.
func flames(c: Vector3, r: float, count: int, tall: float) -> void:
	for i in count:
		var d := spoke(i, count, 0.4) * r * (0.35 + 0.65 * (i % 2))
		var h := tall * (1.0 - 0.45 * (i % 2)) * rnd.randf_range(0.8, 1.1)
		for turn in [0.0, PI / 2]: at(c + d, picture.bind(Vector3(-0.07, h, 0), Vector3(0.14, 0, 0), Vector3(0, -h, 0), "flame", true), Vector3(0, turn + 0.7, 0))


## An iron fire basket with a half-made barrel over it. Its staves are held at the top and still stand apart at the foot. Two are left out, so the fire shows.
func hoop_fire() -> void:
	picture(Vector3(-0.5, 0.012, -0.42), Vector3(1.0, 0, 0), Vector3(0, 0, 0.84), "soot_wide")
	for s in 14:
		if s in [2, 3]: continue
		var d := spoke(s, 14)
		var low := d * 0.4
		var mid := d * 0.385 + Vector3.UP * 0.42
		var top := d * 0.28 + Vector3.UP * (0.84 + 0.012 * (s % 3))
		beam(low, mid, 0.135, 0.032, "timber_edge" if s % 4 == 0 else "timber_a", d, 0.0, 0.003)
		beam(mid + Vector3.DOWN * 0.01, top, 0.13, 0.032, "timber_edge" if s % 4 == 0 else "timber_a", d, 0.0, 0.003, 0.9)
	for q in [[0.73, 0.325, 0.312], [0.58, 0.365, 0.352]]: turned([[q[0], q[1]], [q[0] + 0.06, q[2]]], "iron_edge", "", 14, true)
	# The basket stands on three legs inside.
	for k in 3: plank(spoke(k, 3, 0.5) * 0.24, spoke(k, 3, 0.5) * 0.17 + Vector3.UP * 0.2, 0.035, 0.035, "iron", Vector3.BACK)
	for y in [0.2, 0.36]: turned([[y, 0.17], [y + 0.035, 0.18]], "iron", "", 8, true)
	for k in 8: plank(spoke(k, 8) * 0.165 + Vector3.UP * 0.18, spoke(k, 8) * 0.19 + Vector3.UP * 0.42, 0.025, 0.018, "iron_edge", spoke(k, 8))
	at(Vector3(0, 0.22, 0), lump.bind([[0, 0.15, 0.15], [0.1, 0.13, 0.12], [0.14, 0.05, 0.05]], "heap_coal", 7, 0.015))
	flames(Vector3(0, 0.33, 0), 0.12, 7, 0.36)
	# Off-cuts for the fire, and a mallet.
	for k in 4: plank(Vector3(-0.32 + k * 0.11, 0.03 + 0.02 * (k % 2), 0.5), Vector3(-0.24 + k * 0.1, 0.03, 0.72), 0.07, 0.03, "timber_edge" if k % 2 else "timber_a")


## The cooper sits astride at -x and pushes the treadle with his feet; the head clamps a stave on the slope.
func shave_horse() -> void:
	beam(Vector3(-0.78, 0.46, 0), Vector3(0.74, 0.46, 0), 0.24, 0.09, "timber_a", Vector3.UP, 0.022)
	plank(Vector3(-0.7, 0.512, 0), Vector3(-0.3, 0.512, 0), 0.19, 0.012, "timber_edge")
	for x in [-0.62, 0.62]:
		for z in [-1, 1]: beam(Vector3(x * 1.08, 0, z * 0.24), Vector3(x, 0.44, z * 0.08), 0.075, 0.07, "timber_b", Vector3.BACK)
	# The sloping table, the swinging arm with its head, and the treadle.
	beam(Vector3(-0.06, 0.55, 0), Vector3(0.62, 0.72, 0), 0.2, 0.05, "timber_b", Vector3.UP, 0.012)
	block(Vector3(0.44, 0.5, -0.08), Vector3(0.58, 0.67, 0.08), "timber_b", 0.01, 0.004)
	for z in [-0.14, 0.14]: beam(Vector3(0.12, 0.12, z), Vector3(0.26, 0.86, z), 0.06, 0.05, "timber_b", Vector3.BACK, 0.008)
	block(Vector3(0.15, 0.79, -0.19), Vector3(0.35, 0.92, 0.19), "timber_a", 0.03, 0.008)
	beam(Vector3(0.13, 0.13, -0.24), Vector3(0.13, 0.13, 0.24), 0.07, 0.06, "timber_a")
	beam(Vector3(-0.32, 0.55, 0.01), Vector3(0.68, 0.79, 0.03), 0.11, 0.03, "timber_edge", Vector3.UP, 0.0)
	# The drawknife lies on the seat.
	tube([Vector3(-0.5, 0.535, -0.1), Vector3(-0.5, 0.535, 0.1)], 0.015, "iron_edge", 4)
	for z in [-0.11, 0.11]: tube([Vector3(-0.5, 0.535, z), Vector3(-0.6, 0.54, z * 1.05)], 0.022, "timber_edge", 5)
	# Shavings: a pale heap and loose curls.
	at(Vector3(-0.08, 0, 0.3), lump.bind([[0, 0.34, 0.2], [0.06, 0.22, 0.12], [0.1, 0.07, 0.05]], "straw", 9, 0.025))
	for i in 12:
		var p := Vector3(rnd.randf_range(-0.55, 0.45), 0.03, rnd.randf_range(0.12, 0.5))
		at(p, func() -> void: cloth([[Vector3(-0.05, 0, -0.018), Vector3(-0.05, 0, 0.018)], [Vector3(-0.01, 0.035, -0.018), Vector3(-0.01, 0.035, 0.018)], [Vector3(0.03, 0.01, -0.018), Vector3(0.03, 0.01, 0.018)], [Vector3(0.055, 0.03, -0.018), Vector3(0.055, 0.03, 0.018)]], "timber_edge"), Vector3(0, rnd.randf() * TAU, 0))


# ---------------------------------------------------------------- the yard

## 1.0 x 0.9 x 2.2 m. Warped boards, a door hung on leather with a small air hole, a roof held down by a stone.
func privy() -> void:
	for x in [-0.47, 0.47]:
		for z in [-0.4, 0.4]: beam(Vector3(x, 0, z), Vector3(x, 2.12 if z < 0 else 1.92, z), 0.08, 0.08, "timber_b", Vector3.BACK, 0.0)
	for side in [-1, 1]:
		for i in 4:
			var z := -0.31 + i * 0.205
			var top := 2.06 - i * 0.055
			beam(Vector3(side * 0.5, 0.02 + rnd.randf() * 0.05, z), Vector3(side * (0.5 + rnd.randf_range(-0.012, 0.022)), top, z + rnd.randf_range(-0.015, 0.015)), 0.19, 0.035, "timber_a" if i % 2 else "timber_b", Vector3.RIGHT, 0.008, 0.006)
	# Two jambs, then the door between them, dropped a little on its hinges.
	for x in [-0.41, 0.41]: beam(Vector3(x, 0, 0.43), Vector3(x, 1.9, 0.43), 0.14, 0.04, "timber_b", Vector3.BACK, 0.0)
	beam(Vector3(-0.48, 1.84, 0.44), Vector3(0.48, 1.86, 0.44), 0.05, 0.12, "timber_b", Vector3.UP, 0.0)
	picture(Vector3(-0.36, 1.8, 0.415), Vector3(0.72, 0, 0), Vector3(0, -1.76, 0), "dark")
	at(Vector3(-0.34, 0.07, 0.46), func() -> void:
		for i in 4:
			var tall: float = 1.68 + [0.0, 0.03, -0.02, 0.02][i]
			beam(Vector3(0.085 + i * 0.165, -0.02 if i == 2 else 0.0, 0), Vector3(0.085 + i * 0.165 + rnd.randf_range(-0.008, 0.008), tall, 0.01 * (i % 2)), 0.155, 0.035, "timber_a" if i != 1 else "timber_edge", Vector3.BACK, 0.006, 0.005)
		for y in [0.32, 1.28]: plank(Vector3(0.0, y, 0.035), Vector3(0.66, y + 0.03, 0.035), 0.03, 0.1, "timber_b")
		plank(Vector3(0.05, 0.42, 0.034), Vector3(0.6, 1.24, 0.034), 0.024, 0.08, "timber_b")
		for y in [0.34, 1.3]: plank(Vector3(-0.1, y, 0.05), Vector3(0.12, y + 0.008, 0.055), 0.014, 0.08, "sacking")
		# The hole is two hand-widths of missing board, not a round bore.
		block(Vector3(0.27, 1.46, 0.02), Vector3(0.4, 1.58, 0.034), "dark", 0.0, 0.004)
		tube([Vector3(0.6, 0.86, 0.04), Vector3(0.6, 0.8, 0.08), Vector3(0.62, 0.72, 0.05)], 0.014, "rope", 4), Vector3(0, -0.07, 0.012))
	block(Vector3(-0.42, 0, 0.5), Vector3(0.42, 0.07, 0.76), "gutmud_a", 0.025, 0.014)
	for i in 5: beam(Vector3(-0.5 + i * 0.25, 2.19 + rnd.randf_range(-0.01, 0.02), -0.48), Vector3(-0.5 + i * 0.25 + rnd.randf_range(-0.02, 0.02), 1.95 + (0.03 if i % 2 else 0.0), 0.64 + rnd.randf_range(-0.05, 0.06)), 0.245, 0.04, "timber_b" if i % 2 else "timber_a", Vector3.UP, 0.008)
	plank(Vector3(-0.6, 2.13, 0.0), Vector3(0.62, 2.12, 0.02), 0.09, 0.035, "timber_b")
	at(Vector3(0.28, 2.12, 0.22), block.bind(Vector3(-0.11, -0.04, -0.09), Vector3(0.1, 0.08, 0.08), "gutmud_b", 0.02, 0.018), Vector3(0.2, 0.5, 0))
	picture(Vector3(-0.62, 0.014, 0.55), Vector3(1.24, 0, 0), Vector3(0, 0, 0.5), "wet_small")


## What the ward throws away, sorted by those who sell it on. 2.7 m along x: ash, then crocks and bones, then wood and rags, with old boards between.
func tip() -> void:
	lump([[0.0, 1.32, 0.6], [0.12, 1.2, 0.46], [0.2, 0.9, 0.3]], "heap_muck", 13, 0.03)
	for x in [-0.44, 0.45]:
		plank(Vector3(x, 0.2, -0.55), Vector3(x + 0.03, 0.17, 0.42), 0.05, 0.4, "timber_b" if x < 0 else "timber_a")
		beam(Vector3(x + 0.02, 0, 0.34), Vector3(x, 0.5, 0.32), 0.07, 0.07, "timber_b", Vector3.BACK)
	# Ash, with a shovel in it.
	at(Vector3(-0.88, 0, -0.1), lump.bind([[0.0, 0.4, 0.5], [0.2, 0.34, 0.38], [0.42, 0.2, 0.2], [0.52, 0.07, 0.07]], "ash", 9, 0.025))
	beam(Vector3(-0.86, 0.36, 0.02), Vector3(-0.62, 1.12, 0.22), 0.04, 0.04, "timber_edge", Vector3.BACK, 0.0)
	# Crocks and bones.
	at(Vector3(0.0, 0, -0.14), lump.bind([[0.0, 0.42, 0.46], [0.2, 0.33, 0.32], [0.36, 0.14, 0.15]], "heap_muck", 9, 0.03))
	for q in [[-0.16, 0.24, 0.16, 0.12, 0.7], [0.18, 0.2, 0.2, 0.14, -0.6], [0.02, 0.4, -0.08, 0.13, 0.4]]: at(Vector3(q[0], q[1], q[2]), func() -> void: turned([[0, q[3] * 0.6], [q[3] * 0.5, q[3]], [q[3] * 1.1, q[3] * 0.9]], "pot", "heap_muck", 8, true), Vector3(q[4], q[0] * 8, 0.5))
	for i in 9:
		var p := Vector3(rnd.randf_range(-0.3, 0.32), 0.0, rnd.randf_range(-0.1, 0.5))
		p.y = 0.34 - p.z * 0.5 - absf(p.x) * 0.3
		at(p, func() -> void:
			if i % 3: block(Vector3(-0.055, -0.01, -0.04), Vector3(0.055, 0.02, 0.04), "pot" if i % 2 else "linen", 0.0, 0.018)
			else: tube([Vector3(-0.09, 0, 0), Vector3(-0.07, 0, 0), Vector3(0.07, 0.01, 0), Vector3(0.09, 0.01, 0)], [0.028, 0.014, 0.014, 0.03], "linen", 5), Vector3(0.3, rnd.randf() * TAU, 0.1))
	# Broken wood, a hoop, rags and a sack.
	at(Vector3(0.9, 0, -0.1), lump.bind([[0.0, 0.4, 0.48], [0.18, 0.3, 0.34], [0.3, 0.12, 0.14]], "heap_muck", 9, 0.03))
	for q in [[0.62, 0.12, 0.42, 0.98, 0.6, -0.36], [1.22, 0.1, 0.3, 0.74, 0.66, -0.3], [0.78, 0.2, 0.3, 1.2, 0.38, -0.1], [0.6, 0.26, 0.05, 1.16, 0.2, 0.32]]: plank(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), 0.12, 0.035, "timber_a" if q[0] > 0.7 else "timber_b")
	at(Vector3(1.0, 0.36, 0.12), broken_wheel.bind(0.3, 3, 7), Vector3(1.0, 0.4, 0.2))
	cloth([[Vector3(0.52, 0.36, 0.0), Vector3(0.72, 0.42, -0.02), Vector3(0.88, 0.36, 0.0)], [Vector3(0.5, 0.2, 0.26), Vector3(0.7, 0.24, 0.3), Vector3(0.9, 0.2, 0.28)], [Vector3(0.54, 0.03, 0.44), Vector3(0.7, 0.05, 0.52), Vector3(0.84, 0.03, 0.46)]], "wash_rag", Vector3(0, 1, 1))
	at(Vector3(1.12, 0.0, 0.36), sack_body.bind(0.62, 1.0, "sacking"), Vector3(0, 0.4, 0))


func coal_heap() -> void:
	lump([[0.0, 1.0, 1.25], [0.28, 0.84, 1.02], [0.62, 0.5, 0.62], [0.86, 0.22, 0.28], [0.95, 0.08, 0.1]], "heap_coal", 12, 0.05)
	for i in 26:
		var a := rnd.randf() * TAU
		var t := rnd.randf()
		var s := rnd.randf_range(0.05, 0.1)
		at(Vector3(cos(a) * lerpf(1.12, 0.5, t), lerpf(0.03, 0.58, t), sin(a) * lerpf(1.36, 0.62, t)), block.bind(Vector3(-s, -s * 0.7, -s * 0.8), Vector3(s, s * 0.7, s * 0.8), "heap_coal", 0.0, 0.025), Vector3(rnd.randf(), rnd.randf() * TAU, rnd.randf()))
	# The coalman's shovel.
	beam(Vector3(0.2, 0.42, 0.72), Vector3(0.62, 1.3, 1.02), 0.045, 0.045, "timber_edge", Vector3.BACK, 0.0)
	plank(Vector3(0.54, 1.31, 1.05), Vector3(0.7, 1.3, 0.99), 0.045, 0.045, "timber_a")
	at(Vector3(0.12, 0.3, 0.68), block.bind(Vector3(-0.13, -0.15, -0.015), Vector3(0.13, 0.15, 0.015), "iron_edge", 0.0, 0.008), Vector3(0.35, 0.2, -0.42))


## Dipped candles hang by their wicks from rods, over a tray. The tallow has run down everything.
func candle_rack() -> void:
	for x in [-0.64, 0.64]:
		for z in [-1, 1]: beam(Vector3(x, 0, z * 0.32), Vector3(x, 1.42, z * 0.05), 0.075, 0.07, "timber_b", Vector3.RIGHT, 0.01)
		beam(Vector3(x, 0.8, -0.24), Vector3(x, 0.8, 0.24), 0.06, 0.07, "timber_a", Vector3.UP, 0.0)
		for q in [[1.4, 0.08, 0.2], [0.82, 0.22, 0.16]]: block(Vector3(x - 0.05, q[0] - q[2], q[1] - 0.02), Vector3(x + 0.04, q[0] + 0.02, q[1] + 0.03), "tallow", 0.0, 0.014)
	for r in [[1.41, 0.0, 9], [0.84, -0.22, 8], [0.84, 0.22, 9]]:
		beam(Vector3(-0.74, r[0], r[1]), Vector3(0.74, r[0] + 0.01, r[1]), 0.045, 0.045, "timber_edge", Vector3.UP, 0.0)
		for i in r[2]:
			if r[1] > 0 and i == 6: continue
			var x: float = -0.54 + i * 0.132
			var l := rnd.randf_range(0.27, 0.35)
			var fat := rnd.randf_range(0.032, 0.042)
			tube([Vector3(x, r[0] + 0.03, r[1]), Vector3(x, r[0] - 0.09, r[1])], 0.008, "rope", 3, Vector3.UP, false)
			at(Vector3(x, r[0] - 0.08 - l, r[1]), turned.bind([[-0.02, 0.012], [0.02, fat], [l * 0.7, fat * 0.92], [l, 0.012]], "tallow", "", 6, true), Vector3(rnd.randf_range(-0.04, 0.04), 0, rnd.randf_range(-0.05, 0.05)))
	# The tray and what has dripped into it.
	block(Vector3(-0.52, 0.0, -0.24), Vector3(0.52, 0.04, 0.24), "iron", 0.0, 0.004)
	for z in [-0.24, 0.24]: plank(Vector3(-0.54, 0.08, z), Vector3(0.54, 0.08, z), 0.025, 0.13, "iron_edge")
	for x in [-0.53, 0.53]: plank(Vector3(x, 0.08, -0.24), Vector3(x, 0.08, 0.24), 0.025, 0.13, "iron")
	at(Vector3(0, 0.04, 0), lump.bind([[0, 0.5, 0.21], [0.05, 0.46, 0.18]], "tallow", 12, 0.02))
	for i in 8: at(Vector3(rnd.randf_range(-0.42, 0.42), 0.08, rnd.randf_range(-0.14, 0.14)), lump.bind([[0, 0.055, 0.05], [0.03, 0.03, 0.03], [0.05, 0.01, 0.01]], "tallow", 6, 0.006))


# ---------------------------------------------------------------- the drain rakers

## Two stone posts at the head of the steps. One leaf is swung right back and stands beyond the east post, clear of the way down. The other has gone from its hinges.
func raker_gate() -> void:
	for x in [-1.0, 1.0]:
		at(Vector3(x, 0, 0), func() -> void:
			block(Vector3(-0.17, -0.05, -0.17), Vector3(0.17, 0.2, 0.17), "stone_b", 0.035, 0.012)
			block(Vector3(-0.14, 0.19, -0.14), Vector3(0.14, 1.36, 0.14), "stone_a", 0.04, 0.014)
			block(Vector3(-0.2, 1.35, -0.2), Vector3(0.2, 1.47, 0.2), "stone_b", 0.035, 0.014)
			lump([[1.46, 0.15, 0.15], [1.56, 0.09, 0.09], [1.6, 0.02, 0.02]], "stone_a", 6, 0.01), Vector3(0, 0, 0.018 * x))
		for y in [0.38, 1.12]: tube([Vector3(x + 0.12 * x, y, 0.04), Vector3(x + 0.2 * x, y, 0.05), Vector3(x + 0.2 * x, y + 0.08, 0.05)], 0.022, "iron", 4)
	at(Vector3(1.21, 0.02, 0.05), func() -> void:
		for y in [0.18, 0.72, 1.14]: plank(Vector3(0.0, y, 0), Vector3(0.84, y - 0.02, 0), 0.03, 0.055, "iron")
		plank(Vector3(0.03, 0.2, 0.012), Vector3(0.8, 0.7, 0.012), 0.02, 0.04, "iron")
		for i in 7:
			if i == 4: continue
			var x := 0.03 + i * 0.13
			var top := 1.34 - 0.03 * absf(i - 3)
			tube([Vector3(x, 0.08, 0), Vector3(x + 0.008, top - 0.1, 0)], 0.015, "iron_edge", 4)
			turned_spike(Vector3(x + 0.008, top - 0.1, 0))
		# One bar is bent out.
		tube([Vector3(0.55, 0.08, 0), Vector3(0.57, 0.4, 0.09), Vector3(0.54, 0.72, 0.03)], 0.015, "iron_edge", 4), Vector3(0.05, 0.1, -0.05))
	at(Vector3(-1.0, 0.95, 0.17), func() -> void: links([Vector3(0.05, 0.15, 0), Vector3(0.06, -0.3, 0.03), Vector3(0.03, -0.9, 0.09), Vector3(0.12, -0.93, 0.25)]))


func turned_spike(p: Vector3) -> void:
	at(p, turned.bind([[0, 0.016], [0.03, 0.036], [0.13, 0.002]], "iron_edge", "", 4, true))


## Three long rakes and a skimmer on a pole lean on the wall behind, -Z, with a bucket at their feet. 1 m along x.
func rakes() -> void:
	for k in 3:
		var foot := Vector3(-0.1 + k * 0.27, 0, 0.42 - k * 0.05)
		var top := foot + Vector3(0.05 - 0.03 * k, 2.12 - 0.06 * k, -foot.z + 0.05)
		beam(foot, top, 0.045, 0.045, "timber_edge" if k != 1 else "timber_a", Vector3.BACK, 0.0)
		var d := (top - foot).normalized()
		if k == 2:
			# The skimmer: an iron hoop with a net of sacking.
			at(top + d * 0.13, func() -> void:
				tube(arc(Vector3.ZERO, Vector3(0.13, 0, 0), Vector3(0, 0.14, 0), 0, TAU, 10), 0.014, "iron_edge", 4)
				cloth([[Vector3(-0.1, 0.09, 0), Vector3(0.1, 0.09, 0)], [Vector3(-0.11, -0.03, 0.05), Vector3(0.11, -0.03, 0.05)], [Vector3(-0.05, -0.12, 0.01), Vector3(0.05, -0.12, 0.01)]], "sacking", Vector3.BACK))
			continue
		beam(top + Vector3(-0.17, -0.02, 0.0), top + Vector3(0.17, 0.0, 0.0), 0.045, 0.05, "timber_b", Vector3.UP, 0.0)
		for q in 5: tube([top + Vector3(-0.14 + q * 0.07, -0.01, 0.02), top + Vector3(-0.14 + q * 0.07, -0.03, 0.11), top + Vector3(-0.14 + q * 0.07, -0.15, 0.14)], [0.014, 0.013, 0.006], "iron_edge", 3, Vector3.UP, false)
		tube([foot.lerp(top, 0.94), foot.lerp(top, 1.0)], 0.034, "iron", 5)
	at(Vector3(0.62, 0, 0.3), bucket)
