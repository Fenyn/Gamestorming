extends "res://tools/art/outer/build_life.gd"
## Builds the homestead's tilled soil and its crops (life_crop_*, life_soil_*). A square is 1 m with two ridges along X.
##   Godot --headless --path . -s tools/art/outer/build_crops.gd
## Add a growth step's shape in its crop's function; step 1 is sown, step 4 is ripe.

const CROP_LOOKS := {
	"life_soil_dry": {3: "35241a 432e21 523a2a 624733 72553e 82644b 93745a a5866b"},
	"life_soil_wet": {3: "1f1511 291c16 34241c 3f2c22 4a3529 563f31 634a3a 725644"},
	# Broad light leaves (blade row), purple shoulder (petal_a row), cream root (petal_b row), its own earth (stone row).
	"life_crop_turnip": {2: "3a6a34 46783a 548842 66984e 7caa5c 94bc70 acce88 c6dea6", 4: "28482a 33602e 417834 549040 6ca84c 88c05e a8d47a c8e6a0", 5: "4a1e4a 602a5e 783872 924c88 aa649c c080b0 d4a0c4 e6c4d8", 6: "8a7a6a a49484 bcae9a d0c4b0 e0d6c4 ece4d6 f6f0e6 fffbf4"},
	# Dark blue-green feathers, orange shoulder.
	"life_crop_carrot": {2: "1c4a30 245836 2e663e 3a7648 4a8854 5e9a62 78ae76 96c290", 4: "163a2c 1e4c32 28603a 347644 448c4e 5aa25a 78b86a 9ccc84", 5: "7a2e14 963e16 b4521a d06820 e6802c f29a42 fab464 fecf90", 6: "7a2e14 963e16 b4521a d06820 e6802c f29a42 fab464 fecf90"},
	# Mid green bush, tan tubers, white flowers with a yellow heart (petal_b row is the flowers).
	"life_crop_potato": {2: "24481f 2e5628 3a6632 48763c 588848 6c9a56 84ac6a a0c084", 4: "1c3a20 264c28 325f2e 407436 528a40 689e4c 84b25e a4c67a", 5: "5a4028 725236 8a6846 a28058 b8966c caac84 dac29e e8d6ba", 6: "b08a2c d0aa3c e6c85a d8d8d0 e6e6e0 f0f0ec f8f8f6 ffffff"},
	# The bush going over: yellow leaves.
	"life_crop_potato_ripe": {2: "5a4a22 6c5a2a 7e6a32 907a3c a28c48 b49e58 c6b06c d8c484", 4: "4a4a1e 606024 787a2c 929236 aaa844 c0ba58 d2ca74 e2da98", 5: "5a4028 725236 8a6846 a28058 b8966c caac84 dac29e e8d6ba"},
}
## Where the plants stand: two on each ridge.
const FOUR := [Vector3(-0.25, 0.115, -0.25), Vector3(0.27, 0.115, -0.24), Vector3(-0.27, 0.115, 0.26), Vector3(0.24, 0.115, 0.25)]
const TWO := [Vector3(-0.24, 0.1, -0.2), Vector3(0.25, 0.1, 0.2)]


func _initialize() -> void:
	for name: String in CROP_LOOKS:
		dress(name, CROP_LOOKS[name])
	for wet in ["dry", "wet"]:
		look = "life_soil_" + wet
		keep("soil_" + wet, soil.bind(950))
	for step in range(1, 5):
		look = "life_crop_turnip"
		keep("crop_turnip_%d" % step, turnips.bind(step, 960 + step))
		look = "life_crop_carrot"
		keep("crop_carrot_%d" % step, carrots.bind(step, 970 + step))
		look = "life_crop_potato_ripe" if step == 4 else "life_crop_potato"
		keep("crop_potato_%d" % step, potatoes.bind(step, 980 + step))
	quit()


## Two ridges along X. The ends match from square to square, so a row of squares reads as one long bed.
func soil(seed: int) -> void:
	rnd.seed = seed
	var nx := 10
	var nz := 16
	var grid := []
	for i in nx + 1:
		var row := []
		for j in nz + 1:
			var x := -0.5 + float(i) / nx
			var z := -0.5 + float(j) / nz
			var inner := 1.0 if i > 0 and i < nx and j > 0 and j < nz else 0.0
			var high := 0.13 * pow(absf(sin(TAU * z)), 0.8) + 0.012
			if j == 0 or j == nz:
				high = -0.02
			row.append(Vector3(x + inner * rnd.randf_range(-0.03, 0.03), high + inner * rnd.randf_range(-0.014, 0.02), z + inner * rnd.randf_range(-0.012, 0.012)))
		grid.append(row)
	for i in nx:
		for j in nz:
			var valley := 0.95 if j in [0, 7, 8, 15] else 0.5 if j in [1, 6, 9, 14] else 0.0
			var dim := valley + rnd.randf_range(0.0, 0.18)
			facet(grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], "stone", Vector3.DOWN * 9, dim)
			facet(grid[i][j], grid[i + 1][j + 1], grid[i][j + 1], "stone", Vector3.DOWN * 9, dim + rnd.randf_range(-0.04, 0.08))
	for k in 14:
		var side := -0.25 if k % 2 else 0.25
		clod(Vector3(rnd.randf_range(-0.44, 0.44), 0.06, side + rnd.randf_range(-0.16, 0.16)), rnd.randf_range(0.022, 0.045), false)


## One leaf on a bent rib: it rises, arches and droops. Two halves folded along the rib.
func broad_leaf(at: Vector3, a: float, reach: float, high: float, wide: float, dim := 0.0, bare_stalk := 0.25) -> void:
	var d := ring(a)
	var side := Vector3.UP.cross(d)
	var rib := func(t: float) -> Vector3: return at + d * reach * t + Vector3.UP * high * sin(minf(t * 2.1, 2.7))
	stick(at, rib.call(bare_stalk), 0.018)
	var widths := [0.12, 0.8, 1.0, 0.72, 0.0]
	for s in 4:
		var t0 := lerpf(bare_stalk, 1.0, s / 4.0)
		var t1 := lerpf(bare_stalk, 1.0, (s + 1) / 4.0)
		var p0: Vector3 = rib.call(t0)
		var p1: Vector3 = rib.call(t1)
		for q in [-1.0, 1.0]:
			var e0: Vector3 = p0 + side * q * wide * widths[s] + Vector3.UP * wide * 0.3 * widths[s]
			var e1: Vector3 = p1 + side * q * wide * widths[s + 1] + Vector3.UP * wide * 0.3 * widths[s + 1]
			var n: Vector3 = Vector3.UP + d * 0.3 - side * q * 0.35
			var shade := clampf(dim + (0.16 if q > 0 else 0.0) + 0.3 * (1.0 - t1), 0.0, 1.0)
			var u0: float = 4.0 + q * 3.0
			tri([p0, e0, e1], [n, n, n], "blade", [Vector2(4, 28 - 26 * t0), Vector2(u0, 28 - 26 * t0), Vector2(u0, 28 - 26 * t1)], [shade, shade, shade])
			tri([p0, e1, p1], [n, n, n], "blade", [Vector2(4, 28 - 26 * t0), Vector2(u0, 28 - 26 * t1), Vector2(4, 28 - 26 * t1)], [shade, shade, shade])


## A round of one flat colour: rings of [height, radius, region, shade].
func root(at: Vector3, rings: Array, sides := 8) -> void:
	for r in rings.size() - 1:
		for s in sides:
			var d0 := ring(TAU * s / sides)
			var d1 := ring(TAU * (s + 1) / sides)
			var p := [at + d0 * rings[r][1] + Vector3.UP * rings[r][0], at + d1 * rings[r][1] + Vector3.UP * rings[r][0], at + d1 * rings[r + 1][1] + Vector3.UP * rings[r + 1][0], at + d0 * rings[r + 1][1] + Vector3.UP * rings[r + 1][0]]
			var tilt: Vector3 = Vector3.UP * (rings[r][1] - rings[r + 1][1]) * 6.0
			for k in [[0, 1, 2], [0, 2, 3]]:
				tri(k.map(func(j): return p[j]), k.map(func(j): return ([d0, d1, d1, d0][j] as Vector3) + tilt), rings[r][2], [Vector2(3, 3), Vector2(4, 3), Vector2(4, 4)], [rings[r][3], rings[r][3], rings[r][3]])


func turnips(step: int, seed: int) -> void:
	rnd.seed = seed
	for i in 4:
		var at: Vector3 = FOUR[i]
		var a := rnd.randf() * TAU
		if step == 1:
			for k in 2:
				broad_leaf(at, a + PI * k, 0.15, 0.07, 0.055, 0.0, 0.3)
			continue
		var count: int = [0, 0, 5, 7, 7][step]
		var reach: float = [0, 0, 0.21, 0.26, 0.29][step]
		var crown := at + Vector3.UP * (0.12 if step == 4 else 0.02 if step == 3 else 0.0)
		for k in count:
			var far := reach * rnd.randf_range(0.8, 1.1)
			broad_leaf(crown, a + TAU * k / count + rnd.randf_range(-0.2, 0.2), far, far * rnd.randf_range(0.7, 1.0), far * 0.27, 0.12 * (k % 3))
		if step == 3:
			root(at, [[-0.02, 0.05, "petal_a", 0.3], [0.03, 0.045, "petal_a", 0.1], [0.045, 0.0, "petal_a", 0.0]], 7)
		if step == 4:
			root(at, [[-0.05, 0.075, "petal_b", 0.35], [0.0, 0.11, "petal_b", 0.1], [0.045, 0.118, "petal_a", 0.35], [0.09, 0.09, "petal_a", 0.15], [0.125, 0.03, "petal_a", 0.0], [0.13, 0.0, "petal_a", 0.0]])


## One feathery frond: a rib with thin leaflets that shorten to the tip.
func feather(at: Vector3, a: float, reach: float, high: float, dim: float) -> void:
	var d := ring(a)
	var side := Vector3.UP.cross(d)
	var rib := func(t: float) -> Vector3: return at + d * reach * t * t + Vector3.UP * high * sin(t * 1.9)
	for s in 5:
		stick(rib.call(s / 5.0), rib.call((s + 1) / 5.0), 0.012)
	for s in 9:
		var t := 0.2 + 0.8 * s / 9.0
		var p: Vector3 = rib.call(t)
		var long := (1.12 - t) * high * 0.42
		for q in [-1.0, 0.0, 1.0]:
			var way: Vector3 = (side * q + d * 0.5 + Vector3.UP * (0.45 - 0.5 * t)).normalized() * long
			var w: Vector3 = way.cross(Vector3.UP).normalized() * 0.024
			var n: Vector3 = Vector3.UP + d * 0.4
			tri([p - w, p + w, p + way], [n, n, n], "blade", [Vector2(1, 24), Vector2(7, 24), Vector2(4, 3)], [dim + 0.2, dim + 0.2, dim])


func carrots(step: int, seed: int) -> void:
	rnd.seed = seed
	for i in 4:
		var at: Vector3 = FOUR[i]
		var a := rnd.randf() * TAU
		if step == 1:
			for k in 3:
				blade(at + ring(k * 2.1) * 0.012, a + TAU * k / 3, 0.14, 0.08, 0.04)
			continue
		var count: int = [0, 0, 4, 7, 8][step]
		var high: float = [0, 0, 0.21, 0.31, 0.36][step]
		var crown := at + Vector3.UP * (0.1 if step == 4 else 0.0)
		for k in count:
			var tall := high * rnd.randf_range(0.8, 1.1)
			feather(crown, a + TAU * k / count + rnd.randf_range(-0.25, 0.25), tall * rnd.randf_range(0.45, 0.8), tall, 0.1 * (k % 3))
		if step == 4:
			root(at, [[-0.05, 0.062, "petal_a", 0.45], [0.02, 0.078, "petal_a", 0.2], [0.075, 0.07, "petal_a", 0.05], [0.1, 0.03, "petal_a", 0.0], [0.105, 0.0, "petal_a", 0.3]])


## A leafy dome: leaves all over it that point out and droop, darker low down.
func bush_dome(at: Vector3, wide: float, high: float, count: int, size: float) -> void:
	for k in 4:
		stick(at, at + ring(k * 1.7) * wide * 0.4 + Vector3.UP * high * 0.7, 0.02)
	for k in count:
		var t := (k + 0.5) / count
		var a := k * 2.39996
		var up := 1.0 - t
		var from := at + ring(a) * wide * 0.55 * sqrt(1.0 - up * up) + Vector3.UP * high * (0.15 + 0.7 * up)
		broad_leaf(from, a + rnd.randf_range(-0.4, 0.4), size * rnd.randf_range(0.85, 1.15), size * lerpf(0.05, 0.55, up), size * 0.36, 0.55 * t + rnd.randf_range(0.0, 0.1), 0.1)


func potatoes(step: int, seed: int) -> void:
	rnd.seed = seed
	for i in 2:
		var at: Vector3 = TWO[i]
		if step == 1:
			for k in 5:
				broad_leaf(at + Vector3.UP * 0.035, k * TAU / 5 + i, 0.15, 0.06, 0.055, 0.1, 0.1)
			continue
		var wide: float = [0, 0, 0.17, 0.28, 0.3][step]
		var high: float = [0, 0, 0.17, 0.32, 0.22][step]
		bush_dome(at, wide, high, [0, 0, 16, 34, 26][step], [0, 0, 0.14, 0.16, 0.16][step])
		if step == 3:
			for k in 4:
				var head := at + ring(k * 1.9 + i) * wide * 0.4 + Vector3.UP * (high + 0.08 + 0.02 * (k % 2))
				stick(head + Vector3.DOWN * 0.12, head, 0.012)
				flower(head, 0.055)
		if step == 4:
			for k in 5:
				var tuber := at + ring(k * 1.35 + i * 2.0) * rnd.randf_range(0.24, 0.31) + Vector3.UP * 0.0
				tuber.z = clampf(tuber.z, -0.42, 0.42)
				tuber.x = clampf(tuber.x, -0.42, 0.42)
				var fat := rnd.randf_range(0.048, 0.066)
				at_place(Transform3D(Basis(Vector3.UP, k * 1.1).scaled(Vector3(1.4, 1, 1)), tuber), func():
					root(Vector3.ZERO, [[-0.03, fat * 0.8, "petal_a", 0.4], [0.02, fat, "petal_a", 0.15], [0.05, fat * 0.65, "petal_a", 0.0], [0.065, 0.0, "petal_a", 0.0]], 7))


func flower(at: Vector3, size: float) -> void:
	for k in 5:
		var d := ring(TAU * k / 5)
		var w := d.cross(Vector3.UP) * size * 0.5
		var n := Vector3.UP + d * 0.2
		tri([at, at + d * size * 0.7 - w, at + d * size * 1.1 + Vector3.UP * size * 0.2], [n, n, n], "petal_b", [Vector2(3, 3), Vector2(4, 3), Vector2(4, 4)], [0, 0, 0])
		tri([at, at + d * size * 1.1 + Vector3.UP * size * 0.2, at + d * size * 0.7 + w], [n, n, n], "petal_b", [Vector2(3, 3), Vector2(4, 3), Vector2(4, 4)], [0, 0, 0])
	cap(at + Vector3.UP * size * 0.25, Vector3.UP, size * 0.3, 5, 1.0, "petal_b")
