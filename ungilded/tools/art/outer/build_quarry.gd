extends "res://tools/art/outer/build_homestead.gd"
## Builds what the old quarry has of its own: the cut rock face, floor slabs, dressed blocks, a broken lifting frame, a ladder,
## the clay bank, and the models of its gathering spots (life_quarry_*, life_clay_*, life_rockfall).
##   Godot --headless --path . -s tools/art/outer/build_quarry.gd

const QUARRY_LOOKS := {
	# Pale warm stone between the boulders' grey and the farm ruin's buff.
	"life_quarry": {3: "3b3c41 4d4d4f 615f5d 767169 8b8478 a19989 b8af9d cfc6b3"},
	# The trodden floor is darker and flatter in tone, so the loose rocks stand out on it.
	"life_quarry_floor": {3: "4f4d49 575550 5f5c56 66635c 6d6962 736f67 79756c 807b71"},
	"life_clay": {3: "36221a 482c20 5c3a2a 704935 845a43 976c52 aa8267 bf9c82", 7: "2f4a1f 3d5a26 4a6b2d 587c34 668c3b 749b44 82a84e 90b55a"},
}
const CELL_M := 0.62


func _initialize() -> void:
	for name: String in QUARRY_LOOKS:
		dress(name, QUARRY_LOOKS[name])
	look = "life_quarry"
	# Benches of the face: foot, top, front.
	var high := [[-0.1, 2.3, 0.0], [2.1, 4.4, -1.15], [4.2, 6.3, -2.5]]
	var low := [[-0.1, 1.7, 0.0], [1.5, 3.2, -1.0]]
	keep("quarry_face_a", face.bind(7.4, high, -6.0, 1101))
	keep("quarry_face_b", face.bind(6.4, high, -6.0, 1102))
	keep("quarry_face_c", face.bind(5.4, [[-0.1, 1.5, 0.35], [1.3, 3.1, -0.7], [2.9, 5.5, -2.0]], -6.0, 1103))
	keep("quarry_face_low", func():
		face(5.4, low, -3.2, 1104)
		turf_back(5.4, 3.3, -3.2))
	for i in 3:
		keep("quarry_slab_" + "abc"[i], slab_floor.bind([1.5, 1.05, 2.0][i], 1110 + i))
		keep("quarry_rock_" + "abc"[i], quarry_rock.bind(i, 1120 + i))
	keep("quarry_blocks", dressed.bind(1130))
	keep("quarry_block", dressed_one.bind(1131))
	keep("quarry_rubble", rubble_heap.bind(1132))
	look = "life_quarry_floor"
	keep("quarry_ground_a", stone_ground.bind(2.7, 1170))
	keep("quarry_ground_b", stone_ground.bind(1.7, 1171))
	look = "life_wood"
	keep("quarry_frame", lifting_frame.bind(1140))
	keep("quarry_ladder", ladder.bind(1141))
	keep("quarry_props", old_props.bind(1142))
	look = "life_clay"
	keep("clay_bank", clay_bank.bind(5.4, 1150))
	keep("clay_ground_a", damp_ground.bind(2.2, 1151))
	keep("clay_ground_b", damp_ground.bind(1.3, 1152))
	keep("clay_lump", clay_lump.bind(1153))
	look = "summer"
	keep("rockfall", rockfall.bind(1160))
	quit()


## A sheet between four corners, laid in cells small enough for the atlas. bump moves its inner corners in and out.
func sheet(a: Vector3, b: Vector3, c: Vector3, d: Vector3, region: String, inside: Vector3, bump: float, dim: Callable) -> void:
	var nu := maxi(1, ceili(maxf(a.distance_to(b), d.distance_to(c)) / CELL_M))
	var nv := maxi(1, ceili(maxf(a.distance_to(d), b.distance_to(c)) / CELL_M))
	var way := (b - a).cross(d - a).normalized()
	var grid := []
	for i in nu + 1:
		var row := []
		for j in nv + 1:
			var p := a.lerp(b, float(i) / nu).lerp(d.lerp(c, float(i) / nu), float(j) / nv)
			if i > 0 and i < nu and j > 0 and j < nv:
				p += way * rnd.randf_range(-bump, bump) + (b - a).normalized() * rnd.randf_range(-0.1, 0.1) * minf(bump * 8.0, 1.0)
			row.append(p)
		grid.append(row)
	for i in nu:
		for j in nv:
			var q := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			var shade: float = dim.call((q[0].y + q[2].y) * 0.5)
			facet(q[0], q[1], q[2], region, inside, shade + rnd.randf_range(0.0, 0.1))
			facet(q[0], q[2], q[3], region, inside, shade + rnd.randf_range(0.0, 0.1))


## A quarry wall along X that looks to +Z, cut back in benches. Each bench is a row of columns that stand a little out or in.
func face(long: float, benches: Array, back: float, seed: int) -> void:
	rnd.seed = seed
	for n in benches.size():
		var foot: float = benches[n][0]
		var top: float = benches[n][1]
		var behind: float = benches[n + 1][2] - 0.5 if n + 1 < benches.size() else back
		var x := -long * 0.5
		while x < long * 0.5 - 0.01:
			var wide := rnd.randf_range(0.85, 1.75)
			if long * 0.5 - x - wide < 0.7:
				wide = long * 0.5 - x
			var z: float = benches[n][2] + rnd.randf_range(-0.36, 0.3)
			var y := top + rnd.randf_range(-0.28, 0.12)
			var smooth := rnd.randf() < 0.55
			var lean := rnd.randf_range(0.04, 0.16)
			var inside := Vector3(x + wide * 0.5, foot - 2.0, back - 3.0)
			var middle := Vector3(x + wide * 0.5, (foot + y) * 0.5, z - 1.0)
			var dim := func(h: float) -> float: return clampf(0.42 - 0.34 * (h - foot) / (y - foot), 0.04, 0.42)
			var f := [Vector3(x, foot, z), Vector3(x + wide, foot, z), Vector3(x + wide, y, z - lean), Vector3(x, y, z - lean)]
			sheet(f[0], f[1], f[2], f[3], "stone", middle, 0.0 if smooth else 0.14, dim)
			for side in [0, 1]:
				var s: float = x + wide * side
				sheet(Vector3(s, foot, z - 1.0), Vector3(s, foot, z), Vector3(s, y, z - lean), Vector3(s, y, z - 1.0), "stone", middle, 0.0, func(_h): return 0.34)
			# The last top is the ground of the hill, so grass covers it.
			var last := n + 1 == benches.size()
			var ridge := top + 0.12 if last and back > -4.0 else y + (0.12 if last else 0.0)
			sheet(f[3], f[2], Vector3(x + wide, y, z - lean - 0.55), Vector3(x, y, z - lean - 0.55), "stone", inside, 0.03, func(_h): return 0.0)
			sheet(Vector3(x, y, z - lean - 0.55), Vector3(x + wide, y, z - lean - 0.55), Vector3(x + wide, ridge, behind), Vector3(x, ridge, behind), "moss" if last or rnd.randf() < 0.45 else "stone", inside, 0.05, func(_h): return 0.08)
			if smooth:
				pick_marks(x + 0.08, wide - 0.16, foot + 0.35, y - 0.2, z, lean / (y - foot), foot)
			x += wide


## The turf behind a low wall, down to the ground at the back and round both ends.
func turf_back(long: float, top: float, back: float) -> void:
	var half := long * 0.5
	var under := Vector3(0, -6, back)
	var shade := func(h: float) -> float: return 0.2 - 0.05 * h
	sheet(Vector3(-half, top, back), Vector3(half, top, back), Vector3(half, -0.1, back - 3.6), Vector3(-half, -0.1, back - 3.6), "moss", under, 0.1, shade)
	for side: float in [-1.0, 1.0]:
		var s := half * side
		sheet(Vector3(s, top, -1.5), Vector3(s, top, back), Vector3(s + side * 2.6, -0.1, back), Vector3(s + side * 1.9, -0.1, -1.2), "moss", under, 0.08, shade)
		sheet(Vector3(s, top, back), Vector3(s, -0.1, back - 3.6), Vector3(s + side * 1.9, -0.1, back - 2.6), Vector3(s + side * 2.6, -0.1, back), "moss", under, 0.05, shade)


## Rows of slanted strokes a pick left on a smooth face.
func pick_marks(x: float, wide: float, from: float, to: float, z: float, lean: float, foot: float) -> void:
	var y := from
	var way := 1.0 if rnd.randf() < 0.5 else -1.0
	while y + 0.36 < to:
		var u := x + rnd.randf_range(0.0, 0.1)
		while u + 0.2 < x + wide:
			if rnd.randf() < 0.86:
				var tall := rnd.randf_range(0.24, 0.36)
				var p := Vector3(u + (0.0 if way > 0 else 0.16), y, z - lean * (y - foot) + 0.014)
				var q := p + Vector3(way * 0.16, tall, -lean * tall)
				var w := Vector3(0.022, 0, 0)
				facet(p - w, p + w, q + w, "stone", p + Vector3.BACK * -1.0, 0.62)
				facet(p - w, q + w, q - w, "stone", p + Vector3.BACK * -1.0, 0.62)
			u += rnd.randf_range(0.13, 0.2)
		y += rnd.randf_range(0.42, 0.52)


## Flat bedrock broken into plates, with gaps between them where the grass comes through.
func slab_floor(reach: float, seed: int) -> void:
	rnd.seed = seed
	var step := 0.72
	var n := ceili(reach * 1.3 / step)
	var corner := func(i: int, j: int) -> Vector3:
		var dice := RandomNumberGenerator.new()
		dice.seed = seed * 7919 + i * 131 + j * 17
		return Vector3((i + dice.randf_range(-0.32, 0.32)) * step * 1.25, 0, (j + dice.randf_range(-0.3, 0.3)) * step)
	for i in range(-n, n):
		for j in range(-n, n):
			var c := [corner.call(i, j), corner.call(i + 1, j), corner.call(i + 1, j + 1), corner.call(i, j + 1)]
			var mid: Vector3 = (c[0] + c[1] + c[2] + c[3]) * 0.25
			if Vector2(mid.x / 1.3, mid.z).length() > reach * rnd.randf_range(0.72, 1.0) or rnd.randf() < 0.14:
				continue
			var high := rnd.randf_range(0.02, 0.06)
			var dim := rnd.randf_range(0.0, 0.2)
			var up := []
			for p: Vector3 in c:
				up.append(p.lerp(mid, 0.07) + Vector3.UP * (high + rnd.randf_range(-0.012, 0.012)))
			facet(up[0], up[1], up[2], "stone", Vector3.DOWN * 9, dim)
			facet(up[0], up[2], up[3], "stone", Vector3.DOWN * 9, dim + 0.03)
			for k in 4:
				var a: Vector3 = up[k]
				var b: Vector3 = up[(k + 1) % 4]
				facet(a, b, Vector3(b.x, -0.04, b.z), "stone", mid, 0.5)
				facet(a, Vector3(b.x, -0.04, b.z), Vector3(a.x, -0.04, a.z), "stone", mid, 0.5)


## Bare trodden stone, a flat sheet with a ragged edge, in cells small enough for the atlas.
func stone_ground(reach: float, seed: int) -> void:
	rnd.seed = seed
	var step := 0.55
	var n := ceili(reach * 1.4 / step)
	var grid := {}
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			grid[Vector2i(i, j)] = Vector3((i + rnd.randf_range(-0.3, 0.3)) * step, 0.008, (j + rnd.randf_range(-0.3, 0.3)) * step)
	for i in range(-n, n):
		for j in range(-n, n):
			var c := [grid[Vector2i(i, j)], grid[Vector2i(i + 1, j)], grid[Vector2i(i + 1, j + 1)], grid[Vector2i(i, j + 1)]]
			for t in [[0, 1, 2], [0, 2, 3]]:
				var mid: Vector3 = (c[t[0]] + c[t[1]] + c[t[2]]) / 3.0
				var a := atan2(mid.z, mid.x)
				var rim := reach * (1.0 + 0.17 * sin(a * 3.0 + seed) + 0.1 * sin(a * 5.0 + 1.0))
				if Vector2(mid.x / 1.25, mid.z).length() < rim * rnd.randf_range(0.96, 1.0):
					facet(c[t[0]], c[t[1]], c[t[2]], "stone", Vector3.DOWN * 9, rnd.randf_range(0.0, 0.16))


## A lump of the bank that broke off: one large stone, a smaller one against it, chips at the foot.
func quarry_rock(kind: int, seed: int) -> void:
	var half: Vector3 = [Vector3(0.52, 0.5, 0.42), Vector3(0.44, 0.62, 0.4), Vector3(0.58, 0.4, 0.44)][kind]
	at_place(Transform3D(Basis(Vector3.UP, kind * 0.7), Vector3.ZERO), rock.bind(half, seed, 2, 0.1))
	at_place(Transform3D(Basis(Vector3.UP, kind * 1.9), Vector3([0.42, -0.4, 0.46][kind], 0, 0.3)), rock.bind(half * 0.5, seed + 40, 2, 0.0))
	rnd.seed = seed
	for k in 7:
		var a := k * 2.39996 + kind
		block(ring(a) * rnd.randf_range(0.5, 0.72) + Vector3.UP * 0.03, Vector3(rnd.randf_range(0.08, 0.17), 0.08, rnd.randf_range(0.07, 0.13)), Basis(Vector3.UP, a), "stone", rnd.randf_range(0.0, 0.3))


## Squared blocks somebody cut and never fetched.
func dressed(seed: int) -> void:
	rnd.seed = seed
	for b in [[Vector3(-0.62, 0.3, 0.05), Vector3(1.1, 0.6, 0.66), 0.03], [Vector3(0.6, 0.3, -0.04), Vector3(1.16, 0.6, 0.68), -0.05], [Vector3(-0.14, 0.88, 0.0), Vector3(1.12, 0.56, 0.62), 0.12], [Vector3(1.62, 0.22, 0.42), Vector3(0.8, 0.56, 0.6), 0.5]]:
		big_block(b[0], b[1], b[2], 0.18)


func dressed_one(seed: int) -> void:
	rnd.seed = seed
	big_block(Vector3(0, 0.24, 0), Vector3(1.05, 0.58, 0.64), 0.0, 0.3)


## A block larger than one atlas tile.
func big_block(at: Vector3, size: Vector3, turn: float, moss: float) -> void:
	at_place(Transform3D(Basis(Vector3.UP, turn), at), func():
		var h := size * 0.5
		var c := []
		for i in 8:
			c.append(Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z) - Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * rnd.randf_range(0.0, 0.05))
		var dim := rnd.randf_range(0.0, 0.14)
		for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
			sheet(c[f[0]], c[f[1]], c[f[2]], c[f[3]], "stone", Vector3.ZERO, 0.0, func(_y): return dim + 0.12)
		sheet(c[2], c[3], c[7], c[6], "moss" if rnd.randf() < moss else "stone", Vector3.ZERO, 0.0, func(_y): return dim))


func rubble_heap(seed: int) -> void:
	for k in 9:
		var a := k * 2.39996
		var far := 0.75 * sqrt(k / 9.0)
		at_place(Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * far * 1.4, 0.18 * (1.0 - far), sin(a) * far)), rock.bind(Vector3(0.3, 0.26, 0.26) * (1.15 - 0.5 * far), seed * 10 + k, 1, 0.12))


## Three legs lashed at the top, one of them snapped, and the drum the rope ran on.
func lifting_frame(seed: int) -> void:
	rnd.seed = seed
	var top := Vector3(0.1, 3.3, 0.0)
	for foot in [Vector3(-1.15, -0.1, 0.55), Vector3(1.2, -0.1, 0.65)]:
		timber(foot, top + (top - foot).normalized() * 0.3, Vector3(0, 0, 1), 0.17, 0.17, rnd.randf_range(0.05, 0.2))
	timber(Vector3(0.15, -0.1, -1.25), top, Vector3(1, 0, 0), 0.16, 0.16, 0.15)
	timber(Vector3(-0.72, 1.16, 0.38), Vector3(0.8, 1.2, 0.42), Vector3.UP, 0.13, 0.1, 0.1)
	pipe(Vector3(-0.5, 0.8, 0.62), Vector3(0.62, 0.82, 0.66), 0.15, 0.15, 8, 0.2, "bark")
	cap(Vector3(-0.5, 0.8, 0.62), Vector3.LEFT, 0.15, 8, 0.05, "bark")
	cap(Vector3(0.62, 0.82, 0.66), Vector3.RIGHT, 0.15, 8, 0.05, "bark")
	timber(Vector3(1.5, 0.08, 0.9), Vector3(2.9, 0.1, 1.5), Vector3.UP, 0.15, 0.15, 0.25)


func ladder(seed: int) -> void:
	rnd.seed = seed
	for x in [-0.24, 0.24]:
		timber(Vector3(x, -0.05, 0.62), Vector3(x * 0.92, 2.75, -0.18), Vector3(0, 0, 1), 0.07, 0.07, 0.1)
	for k in 8:
		if k == 3 or k == 6:
			continue
		var t := (k + 0.7) / 8.4
		var at := Vector3(0, -0.05, 0.66).lerp(Vector3(0, 2.75, -0.14), t)
		timber(at + Vector3(-0.27, rnd.randf_range(-0.02, 0.02), 0), at + Vector3(0.27, rnd.randf_range(-0.02, 0.02), 0), Vector3.UP, 0.05, 0.05, 0.2)


## Poles that shored the rock up, one still standing and two down.
func old_props(seed: int) -> void:
	rnd.seed = seed
	timber(Vector3(-0.6, -0.1, 0.3), Vector3(-0.45, 2.2, -0.12), Vector3(0, 0, 1), 0.18, 0.18, 0.1)
	timber(Vector3(-0.95, 2.18, -0.1), Vector3(0.35, 2.05, -0.08), Vector3.UP, 0.2, 0.13, 0.2)
	timber(Vector3(0.3, 0.02, 0.9), Vector3(0.75, 1.95, -0.05), Vector3(0, 0, 1), 0.16, 0.16, 0.2)
	timber(Vector3(-0.5, 0.08, 1.0), Vector3(1.5, 0.1, 0.72), Vector3.UP, 0.17, 0.17, 0.3)


## A wet cut in the hillside along X that looks to +Z: a dug slope that has slumped, with a few smooth scrapes down it, lumps at
## its foot and ragged turf over the edge. The front is one bent sheet, so no column or step shows in it.
func clay_bank(long: float, seed: int) -> void:
	rnd.seed = seed
	var edge := [_bank_at(-1.0)]
	var x := -long * 0.5
	var at := [x]
	while x < long * 0.5 - 0.01:
		x = minf(x + rnd.randf_range(0.42, 0.75), long * 0.5)
		if long * 0.5 - x < 0.3:
			x = long * 0.5
		at.append(x)
		edge.append(_bank_at(x / (long * 0.5)))
	_dug_slope(long, at, edge, seed)
	for n in at.size() - 1:
		var l: Vector2 = edge[n]
		var r: Vector2 = edge[n + 1]
		var under := Vector3((at[n] + at[n + 1]) * 0.5, -8.7, l.y - 1.4)
		var turf := func(e: Vector2, across: float, k: int) -> Vector3: return Vector3(across, [e.x + 0.03, e.x * 0.9, -0.12][k], e.y + [0.05, -0.8, -2.4][k])
		for k in 2:
			sheet(turf.call(l, at[n], k), turf.call(r, at[n + 1], k), turf.call(r, at[n + 1], k + 1), turf.call(l, at[n], k + 1), "moss", under, 0.03, func(_h): return 0.04 + 0.08 * k)
		for k in 6:
			var t := rnd.randf()
			var e := l.lerp(r, t)
			blade(Vector3(lerpf(at[n], at[n + 1], t), e.x + 0.02, e.y + 0.05), PI * 0.5 + rnd.randf_range(-0.9, 0.9), rnd.randf_range(0.14, 0.26), 0.16, 0.04)
	# The lip: flaps of turf that hang over the cut to uneven lengths.
	var along := -long * 0.5 + 0.12
	while along < long * 0.5 - 0.12:
		var wide := rnd.randf_range(0.1, 0.24) * (2.2 if rnd.randf() < 0.35 else 1.0)
		var a := _edge_at(at, edge, along)
		var b := _edge_at(at, edge, along + wide)
		var drop := minf(0.03 + 0.36 * pow(rnd.randf(), 2.0), a.x * 0.5)
		var from := Vector3(along - 0.02, a.x + 0.035, a.y + 0.04)
		var to := Vector3(along + wide + 0.02, b.x + 0.035, b.y + 0.04)
		var tip := (from + to) * 0.5 + Vector3(rnd.randf_range(-0.35, 0.35) * wide, -drop, 0.1 + drop * 0.35)
		var side := Vector3(0, -drop * 0.45, 0.09)
		var inside := (from + to) * 0.5 + Vector3(0, -0.2, -1.0)
		facet(from, to, to + side, "moss", inside, 0.16)
		facet(from, to + side, from + side, "moss", inside, 0.16)
		facet(from + side, to + side, tip, "moss", inside, 0.3)
		along += wide
	var lumps := []
	for k in 9:
		var size := rnd.randf_range(0.09, 0.2)
		lumps.append([Vector3(rnd.randf_range(-0.4, 0.4) * long, -0.02, rnd.randf_range(0.5, 0.86)), Vector3(size * 1.3, size * 0.75, size), rnd.randf() * TAU])
	for k in 12:
		clod(Vector3(rnd.randf_range(-0.42, 0.42) * long, 0.02, rnd.randf_range(0.5, 1.0)), rnd.randf_range(0.05, 0.12), false)
	for k in lumps.size():
		at_place(Transform3D(Basis(Vector3.UP, lumps[k][2]), lumps[k][0]), rock.bind(lumps[k][1], seed * 10 + k, 1, 0.0))


## The height and place of the bank's edge at x.
func _edge_at(at: Array, edge: Array, x: float) -> Vector2:
	for n in at.size() - 1:
		if x <= at[n + 1]:
			return edge[n].lerp(edge[n + 1], clampf((x - at[n]) / (at[n + 1] - at[n]), 0.0, 1.0))
	return edge[-1]


## The front of the clay bank: steep under the turf, running out at the foot. Scrapes are smooth hollows where a spade went down.
func _dug_slope(long: float, at: Array, edge: Array, seed: int) -> void:
	var bumps := FastNoiseLite.new()
	bumps.seed = seed
	bumps.frequency = 0.75
	bumps.fractal_octaves = 2
	const SCRAPES := [[-1.5, 0.42, 0.2, 0.84], [-0.35, 0.5, 0.3, 0.95], [0.75, 0.46, 0.1, 0.74], [1.7, 0.38, 0.24, 0.86]]
	var scraped := func(x: float, v: float) -> float:
		var most := 0.0
		for s in SCRAPES:
			var off: float = (x - s[0] - 0.12 * (v - 0.5)) / s[1]
			most = maxf(most, smoothstep(1.0, 0.7, absf(off)) * smoothstep(s[2], s[2] + 0.12, v) * smoothstep(s[3], s[3] - 0.1, v))
		return most
	var across := 30
	var up := 8
	var grid := []
	for i in across + 1:
		var row := []
		for j in up + 1:
			var v := float(j) / up
			var x := long * (float(i) / across - 0.5)
			if i > 0 and i < across and j > 0 and j < up:
				x += rnd.randf_range(-0.03, 0.03)
				v += rnd.randf_range(-0.02, 0.02)
			var e := _edge_at(at, edge, x)
			var out := 0.5 * pow(1.0 - v, 1.9) + 0.09 * sin(v * PI)
			var free := sin(minf(v, 1.0) * PI) * minf(e.x / 0.8, 1.0)
			out += (bumps.get_noise_2d(x * 1.6, v * 2.4) * 0.24 * (1.0 - 0.95 * scraped.call(x, v)) - 0.16 * scraped.call(x, v)) * free
			row.append([Vector3(x, lerpf(-0.08, e.x, v), e.y + out), v])
		grid.append(row)
	for i in across:
		for j in up:
			var q := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			for t in ([[0, 1, 2], [0, 2, 3]] if (i + j) % 2 else [[0, 1, 3], [1, 2, 3]]):
				var middle: Vector3 = (q[t[0]][0] + q[t[1]][0] + q[t[2]][0]) / 3.0
				var v: float = (q[t[0]][1] + q[t[1]][1] + q[t[2]][1]) / 3.0
				# Wet and dark under the turf and at the foot, paler where the spade went.
				var dim: float = 0.26 + 0.2 * smoothstep(0.35, 0.0, v) + 0.22 * smoothstep(0.82, 1.0, v) - 0.24 * scraped.call(middle.x, v) + 0.2 * bumps.get_noise_2d(middle.x * 2.2 + 40.0, v * 3.0)
				facet(q[t[0]][0], q[t[1]][0], q[t[2]][0], "stone", middle + Vector3(0, -0.3, -1.5), clampf(dim, 0.02, 0.6))


## How high the bank stands and where its edge runs, t from -1 to 1 along it. It falls to the ground at both ends.
func _bank_at(t: float) -> Vector2:
	return Vector2(1.5 * sqrt(maxf(0.0, 1.0 - t * t)) + 0.04 + rnd.randf_range(-0.05, 0.05), 0.75 * t * t + rnd.randf_range(-0.07, 0.07))


## Clay a spade has started on: a wet mound with two flat cuts, on its own stained ground.
func clay_lump(seed: int) -> void:
	damp_ground(0.62, seed)
	at_place(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, -0.04)), rock.bind(Vector3(0.46, 0.3, 0.36), seed + 3, 2, 0.0))
	rnd.seed = seed
	for k in 3:
		block(Vector3(-0.3 + 0.27 * k, 0.09, 0.44 + 0.04 * (k % 2)), Vector3(0.22, 0.17, 0.15), Basis(Vector3.UP, 0.3 * k - 0.2), "stone", 0.05 + 0.08 * k, 0.03)
	for k in 6:
		clod(ring(k * 1.9) * rnd.randf_range(0.42, 0.6), rnd.randf_range(0.05, 0.09), false)


## A heap of fallen boulders as wide as half the road.
func rockfall(seed: int) -> void:
	for r in [[Vector3(0, -0.1, -0.1), Vector3(0.78, 0.86, 0.7)], [Vector3(-0.55, -0.06, 0.32), Vector3(0.46, 0.42, 0.4)], [Vector3(0.56, -0.06, 0.28), Vector3(0.5, 0.5, 0.42)], [Vector3(0.12, 0.62, -0.02), Vector3(0.42, 0.36, 0.4)],
			[Vector3(-0.5, -0.05, -0.42), Vector3(0.5, 0.56, 0.44)], [Vector3(0.5, -0.05, -0.48), Vector3(0.46, 0.48, 0.42)], [Vector3(0.02, -0.04, 0.72), Vector3(0.28, 0.22, 0.24)]]:
		seed += 1
		at_place(Transform3D(Basis(Vector3.UP, seed * 1.7), r[0]), rock.bind(r[1], seed, 2, 0.3))
