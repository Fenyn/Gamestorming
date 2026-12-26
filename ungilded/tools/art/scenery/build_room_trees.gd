extends "res://tools/art/scenery/build_room_nature.gd"
## Builds the snow trees and the bare and dead trees of the rooms into assets/models/scenery/.
## Run build_room_nature.gd first: it saves the materials. draw_room_nature.py has the commands. No sprite is read.

## Limb thickness of what lies on top: snow, or moss on swamp wood. 0 is bare bark.
var cover := 0.0
## Coarser snow pads, for the trees well outside the board.
var far := false


func _initialize() -> void:
	look = "snowtree"
	cover = 1.0
	for i in 3:
		save("rooms_snow_pine_%s" % "abc"[i], func(): conifer([5.3, 4.6, 3.7][i], [1.3, 1.25, 1.1][i], 500 + i))
		far = true
		save("rooms_snow_pine_far_%s" % "abc"[i], func(): conifer([5.3, 4.6, 3.7][i], [1.3, 1.25, 1.1][i], 500 + i))
		far = false
	for i in 2:
		save("rooms_snow_round_%s" % "ab"[i], func(): snow_round([1.0, 0.86][i], 510 + i))
		save("rooms_snow_bush_%s" % "ab"[i], func(): snow_bush([1.6, 1.3][i], [1.1, 0.85][i], 520 + i))
		save("rooms_snow_bare_%s" % "ab"[i], func(): spread(530 + i, [1.0, 0.88][i]))
	cover = 0.0
	look = "deadwood"
	save("rooms_dead_snag_a", func(): snag(5.3, 540))
	save("rooms_dead_snag_b", func(): snag(4.2, 541))
	save("rooms_dead_bare", func(): spread(542, 0.95))
	look = "swampwood"
	cover = 0.3
	for i in 3:
		save("rooms_swamp_dead_%s" % "abc"[i], func(): leaning(550 + i, [1.0, 0.92, 0.85][i]))
	look = "drywood"
	cover = 0.0
	for i in 2:
		save("rooms_desert_dry_%s" % "ab"[i], func(): dry(560 + i, [1.0, 0.85][i]))
	save("rooms_desert_bare", func(): dry(562, 0.8, false))
	quit()


# ---------------------------------------------------------------- limbs

## A tapered limb through `points`, with its rings square to it. Snow or moss lies along the upper side where it is not steep.
func limb(points: Array, from: float, to: float, sides: int, shade := 0.0) -> void:
	var last := points.size() - 1
	var rings := []
	var across := Vector3.RIGHT
	for k in points.size():
		var along: Vector3 = (points[mini(k + 1, last)] - points[maxi(k - 1, 0)]).normalized()
		across = across - along * across.dot(along)
		across = across.normalized() if across.length() > 0.05 else along.cross(Vector3.FORWARD).normalized()
		rings.append([points[k], along, across, along.cross(across), lerpf(from, to, pow(float(k) / last, 0.8))])
	var down := 0.0
	for k in last:
		var length: float = minf(points[k].distance_to(points[k + 1]) * PPM, 63.0)
		if down + length > 64.0:
			down = 0.0
		for s in sides:
			var p := []
			var n := []
			var uv := []
			for c in [[k, s], [k, s + 1], [k + 1, s + 1], [k + 1, s]]:
				var ring: Array = rings[c[0]]
				var turn: float = TAU * c[1] / sides
				var out: Vector3 = ring[2] * cos(turn) + ring[3] * sin(turn)
				p.append(ring[0] + out * ring[4])
				n.append(out)
				uv.append(Vector2(minf(TAU * maxf(rings[k][4], 0.03) * PPM, 64.0) * c[1] / sides, 64.0 - down - (length if c[0] > k else 0.0)))
			for q in [[0, 1, 2], [0, 2, 3]]:
				tri(q.map(func(i): return p[i]), q.map(func(i): return n[i]), "bark", q.map(func(i): return uv[i]), [shade, shade, shade])
		down += length
	if cover > 0.0:
		lay(rings)


## The strip of snow or moss along a limb. It thins to nothing at both ends and has gaps.
func lay(rings: Array) -> void:
	var rows := []
	for k in rings.size():
		var ring: Array = rings[k]
		var side: Vector3 = ring[1].cross(Vector3.UP)
		var steep: float = absf(ring[1].y)
		if side.length() < 0.3 or steep > 0.93 or rnd.randf() < 0.06:
			rows.append(null)
			continue
		side = side.normalized()
		var top: Vector3 = side.cross(ring[1]).normalized()
		var r: float = ring[4]
		var lift := cover * (0.04 + 0.45 * r) * rnd.randf_range(0.7, 1.35) * (1.0 - 0.5 * steep)
		var wide := maxf(r * 1.15, 0.045 * cover)
		if k == rings.size() - 1:
			lift *= 0.3
		rows.append([ring[0] - side * wide * 0.92 + top * r * 0.3, ring[0] + top * (r + lift), ring[0] + side * wide * 0.92 + top * r * 0.3, side, top])
	for k in rows.size() - 1:
		if rows[k] == null or rows[k + 1] == null:
			continue
		var length: float = minf(rows[k][1].distance_to(rows[k + 1][1]) * PPM, 60.0)
		for h in 2:
			var p := [rows[k][h], rows[k][h + 1], rows[k + 1][h + 1], rows[k + 1][h]]
			var lean: Vector3 = rows[k][3] * (h * 2 - 1) * 0.6 + rows[k][4]
			var u := 20.0 + h * 8.0
			var uv := [Vector2(u, 0), Vector2(u + 8, 0), Vector2(u + 8, length), Vector2(u, length)]
			var dim := [0.3, 0.0, 0.0, 0.3] if h == 0 else [0.0, 0.3, 0.3, 0.0]
			for q in [[0, 1, 2], [0, 2, 3]]:
				tri(q.map(func(i): return p[i]), [lean, lean, lean], "moss", q.map(func(i): return uv[i]), q.map(func(i): return dim[i]))


## A crooked limb that forks and forks again. `lift` is how much it bends back up.
func grow(from: Vector3, along: Vector3, length: float, radius: float, depth: int, lift := 0.35, wander := 0.3) -> void:
	var steps: int = [3, 3, 4, 4][depth]
	var points := [from]
	var way := along.normalized()
	for k in steps:
		way = (way + Vector3(rnd.randf_range(-1, 1), rnd.randf_range(-0.6, 0.6), rnd.randf_range(-1, 1)) * wander + Vector3.UP * lift * 0.4).normalized()
		points.append(points[-1] + way * length / steps)
	limb(points, radius, radius * (0.52 if depth > 0 else 0.3), [3, 4, 5, 6][depth], 0.06 * (3 - depth))
	if depth == 0:
		return
	var side := rnd.randf() * TAU
	for i in [2, 3, 3, 3][depth]:
		var at: int = steps if i < 2 else steps - 1 - rnd.randi() % 2
		var square := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized().rotated(way, side + i * 2.6)
		var turn := (way + square * rnd.randf_range(0.6, 1.0)).normalized()
		grow(points[at], turn, length * rnd.randf_range(0.55, 0.78), radius * (0.52 if at == steps else 0.42), depth - 1, lift, wander)


func roots(radius: float, reach: float, count: int) -> void:
	var held := cover
	cover = 0.0
	for i in count:
		var a := TAU * i / count + rnd.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		limb([d * radius * 0.3 + Vector3.UP * radius * 1.5, d * radius * 1.0 + Vector3.UP * radius * 0.5, d * (radius + reach * rnd.randf_range(0.7, 1.0)) + Vector3.DOWN * 0.05], radius * 0.5, radius * 0.15, 5, 0.12)
	cover = held


## A bent trunk that opens into a wide bare crown.
func spread(seed: int, size: float) -> void:
	rnd.seed = seed
	var bend := Vector3(rnd.randf_range(-0.2, 0.2), 0, rnd.randf_range(-0.2, 0.2)) * size
	var top := Vector3.UP * 1.75 * size + bend * 0.4
	limb([Vector3.DOWN * 0.1, Vector3.UP * 0.55 * size + bend * 0.7, Vector3.UP * 1.2 * size + bend, top], 0.25 * size, 0.17 * size, 7, 0.08)
	roots(0.24 * size, 0.22 * size, 5)
	var turn := rnd.randf() * TAU
	for i in 4:
		var a := turn + TAU * i / 4 + rnd.randf_range(-0.3, 0.3)
		var out := rnd.randf_range(0.75, 1.1) if i > 0 else 0.25
		grow(top + Vector3.DOWN * 0.12 * i * size, Vector3(cos(a) * out, 0.8, sin(a) * out), rnd.randf_range(1.0, 1.25) * size, 0.145 * size, 2)
	if cover >= 1.0:
		drift(0.42 * size, 0.4 * size, seed)


## A thick trunk that leans over, with long crooked limbs off its upper side.
func leaning(seed: int, size: float) -> void:
	rnd.seed = seed
	var path := [Vector3(-0.35, -0.1, 0), Vector3(-0.28, 0.6, 0.04), Vector3(0.0, 1.3, 0.1), Vector3(0.42, 1.95, 0.05), Vector3(0.95, 2.4, -0.08)].map(func(p): return p * size + Vector3(rnd.randf_range(-0.06, 0.06), 0, rnd.randf_range(-0.1, 0.1)))
	limb(path, 0.34 * size, 0.16 * size, 8)
	var held := cover
	cover = 0.0
	for i in 6:
		var a := TAU * i / 6 + rnd.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a)) * size
		var at := Vector3(-0.35, 0, 0) * size
		limb([at + d * 0.12 + Vector3.UP * 0.5 * size, at + d * 0.34 + Vector3.UP * 0.16 * size, at + d * rnd.randf_range(0.5, 0.68) + Vector3.DOWN * 0.05], 0.15 * size, 0.04 * size, 5, 0.1)
	cover = held
	grow(path[4], Vector3(0.9, 0.35, rnd.randf_range(-0.5, 0.5)), 1.0 * size, 0.16 * size, 2, 0.2, 0.35)
	grow(path[3], Vector3(-0.8, 0.8, rnd.randf_range(-0.7, 0.7)), 1.15 * size, 0.155 * size, 2, 0.35, 0.35)
	grow(path[3], Vector3(0.2, 0.3, 0.9 if seed % 2 == 0 else -0.9), 0.95 * size, 0.1 * size, 1, 0.3, 0.35)
	grow(path[2], Vector3(0.7, 0.05, -0.8 if seed % 2 == 0 else 0.8), 0.9 * size, 0.09 * size, 1, 0.05, 0.35)


## A dead conifer: a tall spike with short broken branches.
func snag(height: float, seed: int) -> void:
	rnd.seed = seed
	var path := [Vector3.DOWN * 0.1]
	for k in 5:
		path.append(Vector3(rnd.randf_range(-0.05, 0.05), height * [0.12, 0.34, 0.58, 0.82, 1.0][k], rnd.randf_range(-0.05, 0.05)))
	limb(path, 0.27, 0.03, 7)
	roots(0.26, 0.28, 6)
	var count := int(height * 4.2)
	for i in count:
		var f := (i + rnd.randf()) / count
		var y := lerpf(height * 0.22, height * 0.93, f)
		var a := i * 2.4 + rnd.randf_range(-0.4, 0.4)
		var d := Vector3(cos(a), 0, sin(a))
		var reach := lerpf(1.0, 0.22, f) * rnd.randf_range(0.55, 1.1)
		var at := Vector3.UP * y
		var thick := lerpf(0.055, 0.025, f)
		var elbow := at + d * reach * 0.6 + Vector3.DOWN * reach * 0.12
		var tip := at + d * reach + Vector3.UP * reach * rnd.randf_range(0.0, 0.22)
		limb([at, elbow, tip], thick, 0.012, 4, 0.1)
		if reach > 0.55:
			var fork := d.rotated(Vector3.UP, 0.7 if i % 2 == 0 else -0.7)
			limb([elbow, elbow + fork * reach * 0.4 + Vector3.UP * 0.06], thick * 0.6, 0.01, 3, 0.15)


## A low desert tree: a crooked trunk that splits early, with flat tufts of dry leaves.
func dry(seed: int, size: float, leaves := true) -> void:
	rnd.seed = seed
	var bend := Vector3(rnd.randf_range(-0.2, 0.2), 0, rnd.randf_range(-0.2, 0.2)) * size
	var split := Vector3.UP * 1.0 * size + bend
	limb([Vector3.DOWN * 0.1, Vector3.UP * 0.5 * size + bend * 1.3, split], 0.17 * size, 0.12 * size, 6)
	roots(0.16 * size, 0.18 * size, 5)
	var ends := []
	var turn := rnd.randf() * TAU
	for i in 4:
		var a := turn + TAU * i / 4 + rnd.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a)) * rnd.randf_range(0.55, 0.85) * size
		var high := rnd.randf_range(0.95, 1.45) * size
		if not leaves:
			grow(split, out + Vector3.UP * high, rnd.randf_range(0.8, 1.05) * size, 0.09 * size, 1, 0.25, 0.3)
			continue
		var elbow := split + out * 0.65 + Vector3.UP * high * 0.38
		limb([split + Vector3.DOWN * 0.08, elbow, split + out + Vector3.UP * high], 0.09 * size, 0.04 * size, 5, 0.05)
		limb([elbow, elbow + out.rotated(Vector3.UP, 0.9) * 0.6 + Vector3.UP * high * 0.35], 0.045 * size, 0.015, 4, 0.1)
		ends.append(split + out + Vector3.UP * high)
	for end: Vector3 in ends:
		var lobes := []
		for i in 4:
			var a := TAU * i / 4 + rnd.randf_range(-0.4, 0.4)
			lobes.append([end + Vector3(cos(a) * 0.26, rnd.randf_range(-0.02, 0.06), sin(a) * 0.26) * size, 0.25 * size])
		crown(lobes, end - Vector3.UP * 0.35 * size, 0.42 * size, 100.0)


# ---------------------------------------------------------------- snow

## The bough of the shared conifer, darker, with a puffed pad of snow on it.
func bough(at: Vector3, angle: float, reach: float, width: float, dim: float) -> void:
	super.bough(at, angle, reach, width, dim + 0.12)
	if cover < 1.0 or rnd.randf() < 0.08:
		return
	var d := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3.UP.cross(d)
	var droop := 0.2 + reach * 0.24
	var spine := [Vector2(reach * 0.08, 0.26), Vector2(reach * 0.6, 0.1), Vector2(reach, -droop)]
	var full := rnd.randf_range(0.8, 1.05)
	var shift := rnd.randf_range(-0.06, 0.06) * width
	var rows := []
	for r in [[0.22, 0.16, 0.02], [0.48, 0.34, 0.1], [0.76, 0.36, 0.13], [0.97, 0.13, 0.03]]:
		var f: float = r[0] * full
		var on: Vector2 = spine[0].lerp(spine[1], f / 0.55) if f < 0.55 else spine[1].lerp(spine[2], (f - 0.55) / 0.45)
		var mid := at + d * on.x + Vector3.UP * on.y + side * shift
		var half: float = width * r[1] * rnd.randf_range(0.85, 1.15)
		var low := Vector3.DOWN * half * 0.3
		var top: Vector3 = Vector3.UP * r[2] + d * r[2] * 0.4
		rows.append([mid - side * half + low, mid - side * half * 0.5 + top, mid + side * half * 0.5 + top, mid + side * half + low])
	if far:
		far_pad(rows, d, side, dim)
		return
	for k in 3:
		for h in 3:
			var p := [rows[k][h], rows[k][h + 1], rows[k + 1][h + 1], rows[k + 1][h]]
			var n: Vector3 = Vector3.UP * 0.7 + d * (0.3 + 0.25 * k) + side * (h - 1) * 0.7
			var uv := [Vector2(h * 8, k * 14), Vector2(h * 8 + 8, k * 14), Vector2(h * 8 + 8, k * 14 + 14), Vector2(h * 8, k * 14 + 14)]
			var edge := [[0.42, 0.05, 0.05, 0.42], [0.0, 0.0, 0.0, 0.0], [0.05, 0.42, 0.42, 0.05]][h] as Array
			if k == 2:
				edge = [edge[0], edge[1], 0.45, 0.45]
			for q in [[0, 1, 2], [0, 2, 3]]:
				tri(q.map(func(i): return p[i]), [n, n, n], "moss", q.map(func(i): return uv[i]), q.map(func(i): return edge[i] + dim * 0.4))


## The same pad in 8 triangles, not 18: its outline and its ridge.
func far_pad(rows: Array, d: Vector3, side: Vector3, dim: float) -> void:
	var lines := []
	for row in [rows[0], range(4).map(func(i): return (rows[1][i] + rows[2][i]) * 0.5 + Vector3.UP * 0.05), rows[3]]:
		lines.append([row[0], (row[1] + row[2]) * 0.5, row[3]])
	for k in 2:
		for h in 2:
			var p := [lines[k][h], lines[k][h + 1], lines[k + 1][h + 1], lines[k + 1][h]]
			var n: Vector3 = Vector3.UP * 0.7 + d * (0.4 + 0.3 * k) + side * (h * 2 - 1) * 0.35
			var uv := [Vector2(h * 12, k * 21), Vector2(h * 12 + 12, k * 21), Vector2(h * 12 + 12, k * 21 + 21), Vector2(h * 12, k * 21 + 21)]
			var edge := [[0.3, 0.0, 0.0, 0.3], [0.0, 0.3, 0.3, 0.0]][h] as Array
			if k == 1:
				edge = [edge[0], edge[1], 0.45, 0.45]
			for q in [[0, 1, 2], [0, 2, 3]]:
				tri(q.map(func(i): return p[i]), [n, n, n], "moss", q.map(func(i): return uv[i]), q.map(func(i): return edge[i] + dim * 0.4))


## Leaf clumps like the round tree's. Snow lies unevenly on the upper ones, dark leaves show between, and a dark band runs below.
func snow_crown(lobes: Array, middle: Vector3, card: float, per_metre: float) -> void:
	var low := INF
	var high := -INF
	for lobe in lobes:
		low = minf(low, lobe[0].y - lobe[1])
		high = maxf(high, lobe[0].y + lobe[1])
	var shade := func(p: Vector3, n: Vector3) -> float:
		return 0.4 * (1.0 - (p.y - low) / (high - low)) + 0.14 * (1.0 - n.y)
	for index in lobes.size():
		var at: Vector3 = lobes[index][0]
		var radius: float = lobes[index][1]
		core(at, radius * 0.84, middle, shade)
		var count := int(per_metre * radius * radius)
		for i in count:
			var y := 1.0 - 2.0 * (i + 0.5) / count
			var around := i * 2.39996 + index
			var out := Vector3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y))
			out = (out + Vector3(rnd.randf_range(-0.18, 0.18), 0.1, rnd.randf_range(-0.18, 0.18))).normalized()
			var p := at + out * radius * rnd.randf_range(0.88, 1.02)
			var buried := false
			for other in lobes.size():
				if other != index and p.distance_to(lobes[other][0]) < lobes[other][1] * 0.84:
					buried = true
			if buried:
				continue
			var rise := (p.y - low) / (high - low)
			snowy_card = out.y > -0.25 and rise > 0.34 + rnd.randf_range(-0.12, 0.12) and (rnd.randf() > 0.1 or out.y > 0.45)
			leaf_card(p, out, card * rnd.randf_range(0.82, 1.12), middle, shade)
			# A clod of snow caught in the clump.
			if snowy_card and out.y > 0.35 and rnd.randf() < 0.3:
				snowy_card = false
				var state := rnd.state
				var half := card * rnd.randf_range(0.2, 0.34)
				soft = p - out * half
				lump(p - out * half * 0.2, Vector3(half * 1.25, half * 0.6, half), 700 + i + index * 40, 2.0, 1, 0.9, -0.3)
				soft = Vector3.INF
				rnd.state = state
	snowy_card = false


var snowy_card := false


func vert(p: Vector3, n: Vector3, region: String, uv: Vector2, shade: float) -> void:
	super.vert(p, n, "snow_" + region if snowy_card and region in ["leaf_a", "leaf_b"] else region, uv, shade * (0.6 if snowy_card else 1.0))


func snow_round(size: float, seed: int) -> void:
	rnd.seed = seed
	var bend := Vector3(rnd.randf_range(-0.15, 0.15), 0, rnd.randf_range(-0.15, 0.15)) * size
	var held := cover
	cover = 0.0
	limb([Vector3.DOWN * 0.1, Vector3.UP * 0.7 * size + bend, Vector3.UP * 1.6 * size + bend * 0.6, Vector3.UP * 2.6 * size], 0.27 * size, 0.12 * size, 7, 0.1)
	roots(0.26 * size, 0.22 * size, 5)
	var top := Vector3.UP * 2.85 * size
	var turn := rnd.randf() * TAU
	var lobes := [[top + Vector3.UP * 0.3 * size, 1.0 * size]]
	for i in 6:
		var a := turn + TAU * i / 6 + rnd.randf_range(-0.2, 0.2)
		var r := rnd.randf_range(0.55, 0.72) * size
		lobes.append([top + Vector3(cos(a) * 0.95, rnd.randf_range(-0.3, 0.12), sin(a) * 0.95) * size, r])
		if i % 2 == 0:
			limb([Vector3.UP * 1.5 * size + bend * 0.6, top + Vector3(cos(a) * 0.7, -0.5, sin(a) * 0.7) * size], 0.08 * size, 0.04 * size, 5, 0.2)
	cover = held
	snow_crown(lobes, top - Vector3.UP * 0.3 * size, 0.78, 31.0 / size)


func snow_bush(width: float, height: float, seed: int) -> void:
	rnd.seed = seed
	var lobes := [[Vector3(0, height * 0.5, 0), height * 0.5]]
	for i in 5:
		var a := TAU * i / 5 + rnd.randf_range(-0.3, 0.3)
		var r := height * rnd.randf_range(0.36, 0.45)
		lobes.append([Vector3(cos(a) * (width * 0.5 - r * 0.8), r * 0.8, sin(a) * (width * 0.5 - r * 0.8)), r])
	snow_crown(lobes, Vector3(0, -height * 0.1, 0), clampf(height * 0.62, 0.4, 0.58), 62.0)
