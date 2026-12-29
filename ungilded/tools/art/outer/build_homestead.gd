extends "res://tools/art/outer/build_life.gd"
## Builds the homestead's own day one props (life_yard_*): the planning board, a stump, old footings, the broken bridge, a
## chopping block, straw, old furrows, a plough and a fallen scarecrow.
##   Godot --headless --path . -s tools/art/outer/build_homestead.gd [-- yard_plough ...]   Names build only those.

const YARD_LOOKS := {
	# The planning board: brown wood (bark row) and paper (petal_b row).
	"life_yard_board": {2: "2a1c16 3c2a20 523a2a 684b35 7e5e42 947252 aa8866 c0a080", 6: "6a5c48 94846a b8a888 d0c2a2 e0d4b8 ebe2ca f3edda fbf7ea"},
	# Old ploughland: dry earth (stone row), a little lighter than the ruts.
	"life_yard_earth": {3: "3b2d20 463626 54412e 624c36 6f573f 7c6249 8a6f54 987d62"},
	# Earth soaked at the well and in the wheel tracks.
	"life_yard_damp": {3: "463627 4d3c2c 544230 5b4835 624e3a 69543f 705a44 776049"},
	# Dry stalks (blade row) and what the farm left lying: brown wood, rusted iron (stone row), faded blue cloth (petal_a row), canvas (petal_b row).
	"life_yard_dry": {4: "5a4424 6e5630 86693a 9e8048 b69858 c8ac6a d8c084 e8d4a0", 2: "2a2320 3d322b 52443a 675749 7d6b5a 93806c a99680 beac96", 3: "241c1c 382a28 503a34 6a4c40 80604e 967660 aa8c74 bea48c", 5: "2a3040 38425a 48566e 5a6a82 6e7e94 8492a4 9ca8b4 b8c0c6", 6: "5e5444 7a6e5a 958871 aa9d84 bcaf95 ccc0a6 dad0b8 e8e0cc"},
}

var only := OS.get_cmdline_user_args()
## True: every face is wound to the side its normal points to. The target outline (ShellMesh) grows a model by its winding.
var wound_out := false


func _initialize() -> void:
	for name: String in YARD_LOOKS:
		if only.is_empty():
			dress(name, YARD_LOOKS[name])
	look = "life_yard_board"
	keep("yard_board", yard_board.bind(901))
	look = "life_thicket"
	keep("yard_stump", whole_stump)
	look = "life_farm"
	for i in 3:
		keep("yard_footing_" + "abc"[i], footing.bind([1.9, 1.3, 0.8][i], 902 + i))
	look = "life_wood"
	keep("yard_bridge_west", bridge_west.bind(906))
	keep("yard_bridge_east", bridge_east.bind(907))
	look = "life_thicket"
	keep("yard_chop", chopping_block.bind(910))
	look = "life_yard_earth"
	for i in 3:
		keep("yard_furrow_" + "abc"[i], furrow.bind([4.2, 3.0, 2.0][i], 911 + i))
	look = "life_yard_damp"
	for i in 2:
		keep("yard_damp_" + "ab"[i], damp_ground.bind([1.25, 0.8][i], 920 + i))
	keep("yard_ruts", ruts.bind(923, 0.42))
	look = "life_yard_dry"
	keep("yard_tent", tent.bind(925))
	for i in 2:
		keep("yard_straw_" + "ab"[i], straw.bind([46, 26][i], [0.75, 0.45][i], 915 + i))
	keep("yard_plough", plough.bind(917))
	keep("yard_scarecrow", scarecrow.bind(918))
	quit()


func keep(name: String, build: Callable) -> void:
	if only.is_empty() or name in only:
		super(name, build)


func tri(p: Array, n: Array, region: String, uv: Array, shade: Array) -> void:
	if wound_out and (p[0] - p[2]).cross(p[0] - p[1]).dot(n[0] + n[1] + n[2]) < 0:
		for corners: Array in [p, n, uv, shade]:
			corners.reverse()
	super(p, n, region, uv, shade)


## Two posts, four broad boards between them, a narrow roof and three pinned sheets. It faces south.
func yard_board(seed: int) -> void:
	rnd.seed = seed
	for x in [-0.82, 0.82]:
		timber(Vector3(x, -0.15, 0), Vector3(x, 1.72, 0), Vector3(0, 0, 1), 0.13, 0.13, 0.1)
	for k in 4:
		var y := 0.7 + k * 0.225
		timber(Vector3(-0.88, y, 0.08), Vector3(0.88, y, 0.08), Vector3(0, 0, 1), 0.215, 0.05, 0.05 + 0.1 * (k % 2))
	for side in [-1.0, 1.0]:
		timber(Vector3(-1.02, 1.74, side * 0.14), Vector3(1.02, 1.74, side * 0.14), Vector3(0, 1, side * 0.6).normalized(), 0.33, 0.045, 0.0 if side > 0 else 0.25)
	for sheet in [[-0.5, 1.14, 0.34, 0.42, 0.05], [0.02, 1.2, 0.4, 0.3, -0.04], [0.5, 1.02, 0.28, 0.36, 0.08]]:
		pinned(Vector3(sheet[0], sheet[1], 0.118), Vector2(sheet[2], sheet[3]), sheet[4])


## A sheet of paper facing south. Every sheet reads the same pale corner of its region.
func pinned(at: Vector3, size: Vector2, lean: float) -> void:
	var turn := Basis(Vector3.BACK, lean)
	var c := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	var p := c.map(func(q): return at + turn * Vector3(q.x * size.x, q.y * size.y, 0))
	for k in [[0, 1, 2], [0, 2, 3]]:
		tri(k.map(func(j): return p[j]), [Vector3.BACK, Vector3.BACK, Vector3.BACK], "petal_b",
			k.map(func(j): return Vector2(3 + c[j].x, 3 - c[j].y)), [0.0, 0.0, 0.0])


## The brambles' stump with a solid heart, since nothing covers it here.
func whole_stump() -> void:
	stump()
	cap(Vector3(0, 0.45, 0), Vector3.UP, 0.17, 9, 0.35, "cap")


## One low course of an old wall, sunk in the turf. The party walks over it.
func footing(long: float, seed: int) -> void:
	rnd.seed = seed
	var x := -long * 0.5
	while x < long * 0.5:
		var wide := rnd.randf_range(0.26, 0.48)
		for side in [-1.0, 1.0]:
			if rnd.randf() < 0.8:
				var high := rnd.randf_range(0.02, 0.09)
				block(Vector3(x + wide * 0.5, high - 0.08, side * 0.17), Vector3(wide - 0.03, 0.18, 0.3), Basis(Vector3.UP, rnd.randf_range(-0.14, 0.14)), "moss" if rnd.randf() < 0.35 else "stone", -1.0, 0.045)
		x += wide


func deck_board(x: float, from: float, to: float, y: float, drop := 0.0) -> void:
	plank(Vector3(x, y, from), Vector3(x + rnd.randf_range(-0.03, 0.03), y - drop, to), 0.27, 0.06, rnd.randf_range(0.0, 0.25))


## The near end of the bridge, from the bank at x 0 out over the water: sound boards, then broken ones, then a bare beam.
func bridge_west(seed: int) -> void:
	rnd.seed = seed
	for z in [-1.25, 1.25]:
		stick(Vector3(-0.3, 0.05, z), Vector3(1.75 if z < 0 else 1.35, 0.05 if z < 0 else -0.12, z), 0.16)
		for x in [0.12, 1.2]:
			stick(Vector3(x, -0.9, z * 1.06), Vector3(x + 0.03, 0.72 if x < 1 else 0.42, z * 1.08), 0.15)
	for k in 5:
		deck_board(-0.32 + k * 0.29, -1.42, 1.42, 0.16)
	deck_board(1.14, -1.42, 0.35, 0.16, 0.05)
	deck_board(1.43, -1.42, -0.5, 0.15, 0.16)
	plank(Vector3(1.1, 0.12, 0.75), Vector3(1.75, -0.2, 1.15), 0.25, 0.06, 0.2)


## The far end, from the bank at x 0 back toward the west, less of it left.
func bridge_east(seed: int) -> void:
	rnd.seed = seed
	for z in [-1.25, 1.25]:
		stick(Vector3(0.3, 0.05, z), Vector3(-0.6 if z < 0 else -0.95, 0.03, z), 0.16)
		stick(Vector3(-0.12, -0.9, z * 1.06), Vector3(-0.1, 0.68 if z < 0 else 0.3, z * 1.08), 0.15)
	for k in 2:
		deck_board(0.3 - k * 0.29, -1.42, 1.42, 0.16)
	deck_board(-0.28, -0.7, 1.42, 0.16)
	deck_board(-0.57, 0.5, 1.42, 0.15, 0.03)


## A sawn log on end with an axe in it, and split wood where it fell.
func chopping_block(seed: int) -> void:
	rnd.seed = seed
	limb([Vector3(0, -0.05, 0), Vector3(0, 0.42, 0)], 0.27, 0.25, 9, 0.1)
	cap(Vector3(0, 0.42, 0), Vector3.UP, 0.25, 9, 0.1, "cap")
	timber(Vector3(0.06, 0.44, 0.02), Vector3(0.5, 0.86, 0.12), Vector3(-0.68, 0.7, 0).normalized(), 0.05, 0.05, 0.0)
	block(Vector3(0.05, 0.47, 0.02), Vector3(0.2, 0.13, 0.045), Basis(Vector3.BACK, 0.76), "stone", 0.35)
	for k in 11:
		var a := rnd.randf_range(-0.6, 2.9)
		var far := rnd.randf_range(0.45, 1.05)
		var at := Vector3(cos(a) * far, 0.05, sin(a) * far)
		var d := Vector3(cos(a * 2.3 + k), rnd.randf_range(-0.05, 0.12), sin(a * 2.3 + k)) * 0.21
		timber(at - d, at + d, Vector3(0.3, 0.95, 0).normalized(), 0.13, 0.1, rnd.randf_range(0.0, 0.3))


## One old plough ridge along X, worn low and broken in places. Flat enough to walk over.
func furrow(long: float, seed: int) -> void:
	rnd.seed = seed
	var parts := int(long * 5)
	var row := []
	for i in parts + 1:
		var x := -long * 0.5 + long * i / parts
		var worn := clampf(sin(PI * i / parts) * 2.2, 0.0, 1.0) * clampf(0.75 + 0.55 * sin(x * 2.9 + seed), 0.0, 1.0)
		var z := 0.06 * sin(x * 1.3 + seed) + rnd.randf_range(-0.03, 0.03)
		var wide := (0.1 + 0.14 * worn) * rnd.randf_range(0.8, 1.15)
		row.append([Vector3(x, 0.004, z - wide), Vector3(x, 0.02 + 0.075 * worn * rnd.randf_range(0.7, 1.1), z), Vector3(x, 0.004, z + wide)])
	for i in parts:
		for s in 2:
			var dim := (0.0 if s == 0 else 0.22) + rnd.randf_range(0.0, 0.12)
			facet(row[i][s], row[i][s + 1], row[i + 1][s + 1], "stone", Vector3.DOWN * 9, dim)
			facet(row[i][s], row[i + 1][s + 1], row[i + 1][s], "stone", Vector3.DOWN * 9, dim)


## Loose stalks on the ground.
func straw(count: int, spread: float, seed: int) -> void:
	rnd.seed = seed
	for k in count:
		var a := rnd.randf() * TAU
		var at := Vector3(cos(a), 0, sin(a) * 0.75) * spread * sqrt(rnd.randf()) + Vector3.UP * rnd.randf_range(0.008, 0.03)
		var turn := rnd.randf() * TAU
		dry_stalk(at, at + Vector3(cos(turn), rnd.randf_range(-0.02, 0.05), sin(turn)) * rnd.randf_range(0.12, 0.3), 0.014)


func dry_stalk(a: Vector3, b: Vector3, wide: float) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * wide
	if side.length() < 0.001:
		side = Vector3.RIGHT * wide
	var dim := rnd.randf_range(0.0, 0.5)
	var up := [Vector3.UP, Vector3.UP, Vector3.UP]
	tri([a - side, a + side, b + side], up, "blade", [Vector2(2, 40), Vector2(4, 40), Vector2(4, 20)], [dim, dim, dim])
	tri([a - side, b + side, b - side], up, "blade", [Vector2(2, 40), Vector2(4, 20), Vector2(2, 20)], [dim, dim, dim])


## A one-horse plough lying where it was left: the beam along X, two handles behind, a rusted share in the ground.
func plough(seed: int) -> void:
	rnd.seed = seed
	timber(Vector3(-0.35, 0.42, 0), Vector3(1.15, 0.5, 0), Vector3.UP, 0.1, 0.12, 0.05)
	for z in [-1.0, 1.0]:
		timber(Vector3(-0.1, 0.12, z * 0.06), Vector3(-1.15, 0.86, z * 0.27), Vector3(0.55, 0.83, 0).normalized(), 0.065, 0.07, 0.15)
	timber(Vector3(-0.72, 0.56, -0.2), Vector3(-0.72, 0.56, 0.2), Vector3.UP, 0.05, 0.05, 0.25)
	timber(Vector3(-0.05, 0.02, 0), Vector3(-0.02, 0.46, 0), Vector3.RIGHT, 0.09, 0.09, 0.1)
	timber(Vector3(0.55, 0.05, 0), Vector3(0.6, 0.48, 0), Vector3.RIGHT, 0.045, 0.05, 0.2)
	wound_out = true
	# The share is a closed wedge, blunt at its point so that the outline goes round it.
	var tip := Vector3(0.52, -0.03, 0.02)
	var back := [Vector3(-0.12, 0.02, -0.03), Vector3(-0.1, 0.36, 0.02), Vector3(-0.34, 0.34, 0.26), Vector3(-0.22, 0.02, 0.22)]
	var point := back.map(func(corner: Vector3): return tip.lerp(corner, 0.09))
	var middle: Vector3 = (tip + back[0] + back[1] + back[2] + back[3]) / 5.0
	for i in 4:
		var next := (i + 1) % 4
		facet(point[i], back[i], back[next], "stone", middle, 0.15)
		facet(point[i], back[next], point[next], "stone", middle, 0.15)
	for end: Array in [point, back]:
		facet(end[0], end[1], end[2], "stone", middle, 0.15)
		facet(end[0], end[2], end[3], "stone", middle, 0.15)
	limb([Vector3(1.08, 0.5, 0), Vector3(1.24, 0.42, 0.03), Vector3(1.3, 0.24, 0.02)], 0.028, 0.022, 5, 0.3, "stone")
	wound_out = false


## A scarecrow that fell on its back: the pole along X, a crossbar in a faded shirt, straw coming out at the neck and cuffs.
func scarecrow(seed: int) -> void:
	rnd.seed = seed
	timber(Vector3(-1.25, 0.05, 0), Vector3(0.95, 0.13, 0), Vector3.UP, 0.075, 0.075, 0.1)
	timber(Vector3(0.42, 0.16, -0.72), Vector3(0.5, 0.12, 0.74), Vector3.UP, 0.06, 0.06, 0.2)
	for z in [-1.0, 1.0]:
		cloth([Vector3(0.62, 0.2, 0), Vector3(0.58, 0.19, z * 0.6), Vector3(0.34, 0.1, z * 0.62), Vector3(0.26, 0.2, 0)], 0.1)
		cloth([Vector3(0.3, 0.2, 0), Vector3(0.28, 0.12, z * 0.24), Vector3(-0.38, 0.05, z * 0.32), Vector3(-0.3, 0.15, 0)], 0.3)
		for k in 7:
			var cuff := Vector3(0.45 + rnd.randf_range(-0.08, 0.08), 0.12, z * 0.58)
			dry_stalk(cuff, cuff + Vector3(rnd.randf_range(-0.12, 0.12), rnd.randf_range(-0.05, 0.04), z * rnd.randf_range(0.14, 0.26)), 0.014)
	limb([Vector3(0.7, 0.16, 0), Vector3(0.78, 0.17, 0.01), Vector3(0.86, 0.17, 0.01)], 0.07, 0.14, 8, 0.15, "petal_b")
	limb([Vector3(0.86, 0.17, 0.01), Vector3(0.95, 0.17, 0.02), Vector3(1.02, 0.17, 0.02)], 0.14, 0.06, 8, 0.25, "petal_b")
	for k in 12:
		var at := Vector3(0.68, 0.18, rnd.randf_range(-0.1, 0.1))
		dry_stalk(at, at + Vector3(rnd.randf_range(-0.12, 0.05), 0.02, rnd.randf_range(-0.2, 0.2)), 0.014)


func cloth(p: Array, dim: float) -> void:
	for k in [[0, 1, 2], [0, 2, 3]]:
		tri(k.map(func(j): return p[j]), [Vector3.UP, Vector3.UP, Vector3.UP], "petal_a", k.map(func(j): return Vector2(2 + (j % 2) * 3, 2 + (j / 2) * 3)), [dim, dim, dim + 0.15])


## Dark wet earth, ragged at the rim. Flat.
func damp_ground(reach: float, seed: int) -> void:
	rnd.seed = seed
	var n := 40
	var edge := []
	for s in n:
		var a := TAU * s / n
		edge.append(Vector3(cos(a), 0, sin(a) * 0.72) * reach * (1.0 + 0.16 * sin(a * 3.0 + seed) + 0.08 * sin(a * 7.0) + rnd.randf_range(-0.09, 0.09)))
	for part in [[1.0, 0.008, 0.0], [0.72, 0.012, 0.28]]:
		var lift: Vector3 = Vector3.UP * part[1]
		for s in n:
			facet(lift, edge[s] * part[0] + lift, edge[(s + 1) % n] * part[0] + lift, "stone", Vector3.DOWN * 9, part[2] + rnd.randf_range(0.0, 0.05))


## A small canvas tent, its ridge along Z and its mouth to the south, with one flap folded back.
func tent(seed: int) -> void:
	rnd.seed = seed
	for z in [-1.15, 1.15]:
		for x in [-1.0, 1.0]:
			limb([Vector3(x * 1.02, -0.05, z), Vector3(-x * 0.1, 1.72, z * 0.98)], 0.035, 0.03, 6, 0.1)
	limb([Vector3(0, 1.6, -1.3), Vector3(0, 1.57, 0), Vector3(0, 1.6, 1.32)], 0.035, 0.035, 6, 0.15)
	stick(Vector3(0, 1.55, 1.3), Vector3(0.1, 0.0, 2.0), 0.014)
	for x in [-1.0, 1.0]:
		canvas(Vector3(0, 1.62, -1.18), Vector3(0, 1.62, 1.18), Vector3(x * 1.12, 0.04, 1.2), Vector3(x * 1.12, 0.04, -1.2), Vector3(x, 1, 0), 0.0 if x < 0 else 0.22)
		for z in [-1.0, 0.0, 1.0]:
			stick(Vector3(x * 1.1, 0.1, z), Vector3(x * 1.22, -0.05, z), 0.035)
	canvas(Vector3(-0.02, 1.58, -1.16), Vector3(0.02, 1.58, -1.16), Vector3(1.08, 0.04, -1.18), Vector3(-1.08, 0.04, -1.18), Vector3(0, 0.2, -1), 0.5)
	canvas(Vector3(-0.08, 1.5, 1.17), Vector3(-0.06, 1.5, 1.2), Vector3(-0.72, 0.05, 1.34), Vector3(-1.08, 0.04, 1.2), Vector3(0, 0.2, 1), 0.3)


## Cloth between four corners, a to b along the top. It sags a little and hangs in folds.
func canvas(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out_way: Vector3, dark: float) -> void:
	var across := 9
	var down := 7
	var way := out_way.normalized()
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / across
		var v := float(j) / down
		return a.lerp(b, u).lerp(d.lerp(c, u), v) - way * (0.09 * sin(u * PI) * sin(v * PI) + 0.025 * sin(u * 19.0) * v)
	for i in across:
		for j in down:
			var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			var n := (q[1] - q[0] as Vector3).cross(q[3] - q[0]).normalized()
			n = n if n.dot(way) > 0 else -n
			var dim := clampf(dark + 0.12 + 0.12 * sin(i * 2.1) + 0.12 * float(j) / down + rnd.randf_range(0.0, 0.08) + (0.2 if j == down - 1 else 0.0), 0.0, 1.0)
			for k in [[0, 1, 2], [0, 2, 3]]:
				tri(k.map(func(e): return q[e]), [n, n, n], "petal_b", k.map(func(e): return Vector2(3 + e % 2, 3 + e / 2)), [dim, dim, dim])
