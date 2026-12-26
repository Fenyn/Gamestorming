extends SceneTree
## Shapes for the ward's street kit: hewn beams and blocks with worn edges, tubes, round things and cloth.

const PPM := 64.0
const ATLAS := 512.0
var regions := {}
var st: SurfaceTool
var glow: SurfaceTool
var glows := 0
var tris := 0
var xf := Transform3D.IDENTITY
## The strip for the top edges that run along a block's length, when it differs from the other edges.
var lip := ""
var lip_axis := 0
var rnd := RandomNumberGenerator.new()


## A flat piece of three or four points that faces n. uv is in pixels of the region.
func poly(p: Array, n: Vector3, region: String, uv: Array, shines := false) -> void:
	var r: Array = regions[region]
	var tool := glow if shines else st
	var order := [0, 1, 2] if p.size() == 3 else [0, 1, 2, 0, 2, 3]
	var cross: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if p.size() == 4 and cross.length() < 1e-7: cross = (p[2] - p[0]).cross(p[3] - p[0])
	# The front of a face runs clockwise.
	if cross.dot(n) > 0.0: order.reverse()
	if cross.length() > 1e-9: n = -cross.normalized() * (-1.0 if cross.dot(n) > 0.0 else 1.0)
	var kept := []
	for k in range(0, order.size(), 3):
		var o: Vector3 = p[order[k]]
		if (p[order[k + 1]] - o).cross(p[order[k + 2]] - o).length() > 1e-7: kept.append_array([order[k], order[k + 1], order[k + 2]])
	tris += kept.size() / 3
	if shines: glows += 1
	for i in kept:
		var t: Vector2 = uv[i].clamp(Vector2.ONE * 0.03, Vector2(r[2], r[3]) - Vector2.ONE * 0.03)
		tool.set_normal((xf.basis * n).normalized())
		tool.set_uv((Vector2(r[0], r[1]) + t) / ATLAS)
		tool.add_vertex(xf * p[i])


## Lays a region at 64 pixels a metre over a face, its x along the axis `along`, from a random corner.
func lay(p: Array, n: Vector3, region: String, along: Vector3, shines := false) -> void:
	var r: Array = regions[region]
	var v := n.cross(along).normalized()
	var low := Vector2(INF, INF)
	var high := -low
	var uv := []
	for q in p:
		var t := Vector2(q.dot(along), q.dot(v)) * PPM
		uv.append(t)
		low = low.min(t)
		high = high.max(t)
	var room := Vector2(r[2], r[3]) - (high - low)
	var at := Vector2(rnd.randf() * maxf(room.x, 0), rnd.randf() * maxf(room.y, 0)).floor()
	for i in uv.size(): uv[i] = uv[i] - low + at
	poly(p, n, region, uv, shines)


## A box with cut edges. Its corners are pushed about by `rough` metres, so that nothing looks machined.
## The faces take `region`, the edges its worn "_edge" strip, the two ends along x take `ends`. No underside unless asked.
## `narrow` is the share of its thickness that it keeps at the +x end. cut 0 gives a plain box.
func block(a: Vector3, b: Vector3, region: String, cut := 0.03, rough := 0.01, ends := "", under := false, narrow := 1.0) -> void:
	var c := (a + b) / 2.0
	var h := (b - a) / 2.0
	cut = minf(cut, minf(h.x, minf(h.y, h.z)) * 0.8)
	var kind := region.trim_suffix("_a").trim_suffix("_b")
	var edge := kind + "_edge" if regions.has(kind + "_edge") else region
	var s := {}
	var push := {}
	for i in 8:
		push[i] = Vector3(rnd.randf_range(-rough, rough), rnd.randf_range(-rough, rough), rnd.randf_range(-rough, rough))
		for axis in 3:
			var g := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
			var q := g * (h - Vector3.ONE * cut)
			q[axis] = g[axis] * h[axis]
			if i & 1: q *= Vector3(1, narrow, narrow)
			s[[i, axis]] = c + q + push[i]
	var longest := h.max_axis_index()
	for axis in 3:
		var others := [0, 1, 2].filter(func(o: int) -> bool: return o != axis)
		var o0: int = others[0]
		var o1: int = others[1]
		var along := Vector3.ZERO
		along[longest if longest != axis else (o0 if h[o0] >= h[o1] else o1)] = 1.0
		# Courses of brick lie level.
		if region == "brick" and axis != 1: along = Vector3.BACK if axis == 0 else Vector3.RIGHT
		for side in 2:
			if axis == 1 and side == 0 and not under: continue
			var n := Vector3.ZERO
			n[axis] = 1.0 if side else -1.0
			var base := (1 << axis) if side else 0
			var ring := [base, base | (1 << o0), base | (1 << o0) | (1 << o1), base | (1 << o1)]
			lay(ring.map(func(i: int) -> Vector3: return s[[i, axis]]), n, ends if ends != "" and axis == 0 else region, along)
		if cut <= 0.0: continue
		# The four edges that run along this axis.
		for k in 4:
			if o0 == 1 and not (k & 1) and not under or o1 == 1 and not (k & 2) and not under: continue
			var i0 := ((1 << o0) if k & 1 else 0) | ((1 << o1) if k & 2 else 0)
			var i1 := i0 | (1 << axis)
			var n := Vector3.ZERO
			n[o0] = 1.0 if k & 1 else -1.0
			n[o1] = 1.0 if k & 2 else -1.0
			var run := Vector3.ZERO
			run[axis] = 1.0
			lay([s[[i0, o0]], s[[i1, o0]], s[[i1, o1]], s[[i0, o1]]], n.normalized(), lip if lip != "" and axis == lip_axis and n.y > 0.0 else edge, run)
	if cut <= 0.0: return
	for i in 8:
		if not (i & 2) and not under: continue
		var n := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1).normalized()
		lay([s[[i, 0]], s[[i, 1]], s[[i, 2]]], n, edge, Vector3.RIGHT)


## A hewn timber from a to b, w wide and h thick. `up` is the side that h is measured along.
func beam(a: Vector3, b: Vector3, w: float, h: float, region := "timber_a", up := Vector3.UP, cut := 0.018, rough := 0.007, narrow := 1.0) -> void:
	var held := xf
	var x := (b - a).normalized()
	if absf(x.dot(up)) > 0.95: up = Vector3.BACK
	var z := x.cross(up).normalized()
	xf = held * Transform3D(Basis(x, z.cross(x), z), a)
	block(Vector3(0, -h / 2, -w / 2), Vector3(a.distance_to(b), h / 2, w / 2), region, cut, rough, "endgrain" if region.begins_with("timber") else "", true, narrow)
	xf = held


## A round thing standing at the origin of the transform. rings: [height, radius] from the foot up. The region wraps it once,
## its foot at the bottom, unless `tiled`, which lays it at 64 pixels a metre.
func turned(rings: Array, region: String, cap := "", sides := 10, tiled := false, turn := 0.0, shines := false) -> void:
	var r: Array = regions[region]
	var tall: float = rings[-1][0] - rings[0][0]
	for i in rings.size() - 1:
		var y0: float = rings[i][0]
		var y1: float = rings[i + 1][0]
		for s in sides:
			var d0 := spoke(s, sides, turn)
			var d1 := spoke(s + 1, sides, turn)
			var u0: float = float(r[2]) * s / sides
			var u1: float = float(r[2]) * (s + 1) / sides
			var v0: float = r[3] * (1.0 - (y1 - rings[0][0]) / maxf(tall, 0.001))
			var v1: float = r[3] * (1.0 - (y0 - rings[0][0]) / maxf(tall, 0.001))
			if tiled:
				var w: float = TAU * maxf(rings[i][1], rings[i + 1][1]) / sides * PPM
				u0 = fposmod(s * w, maxf(1.0, r[2] - w))
				u1 = u0 + w
				v0 = 0.0
				v1 = Vector2(y1 - y0, rings[i + 1][1] - rings[i][1]).length() * PPM
			var out: Vector3 = Vector3((d0 + d1).x, 0, (d0 + d1).z).normalized() * (y1 - y0) + Vector3.UP * (rings[i][1] - rings[i + 1][1]) * signf(y1 - y0 if y1 != y0 else 1.0)
			if absf(y1 - y0) < 0.0005: out = Vector3.UP
			var ring := [d0 * rings[i + 1][1] + Vector3.UP * y1, d1 * rings[i + 1][1] + Vector3.UP * y1, d1 * rings[i][1] + Vector3.UP * y0, d0 * rings[i][1] + Vector3.UP * y0]
			poly(ring, out, region, [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)], shines)
	if cap != "": disc(rings[-1][0], rings[-1][1], cap, sides, turn)


func spoke(s: int, sides: int, turn := 0.0) -> Vector3:
	return Vector3(cos(TAU * s / sides + turn), 0, sin(TAU * s / sides + turn))


## A flat round lid at height y. The whole region covers it.
func disc(y: float, radius: float, region: String, sides := 10, turn := 0.0) -> void:
	var c := Vector2(regions[region][2], regions[region][3]) / 2.0
	for s in range(1, sides - 1):
		var p := [spoke(0, sides, turn), spoke(s, sides, turn), spoke(s + 1, sides, turn)]
		poly(p.map(func(d: Vector3) -> Vector3: return d * radius + Vector3.UP * y), Vector3.UP, region, p.map(func(d: Vector3) -> Vector2: return c + Vector2(d.x, d.z) * c))


## A tube through the points. `up` is the side that carries the painted shine. r may be one radius or one for each point.
func tube(points: Array, r, region: String, sides := 8, up := Vector3.UP, capped := true) -> void:
	var g: Array = regions[region]
	var rings := []
	var run := [0.0]
	var side := Vector3.ZERO
	for i in points.size():
		var d: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if i > 0: run.append(run[-1] + points[i].distance_to(points[i - 1]) * PPM)
		if side == Vector3.ZERO: side = d.cross(up if absf(d.dot(up)) < 0.95 else Vector3.BACK).normalized()
		side = (side - d * side.dot(d)).normalized()
		var top := side.cross(d).normalized()
		var radius: float = r[i] if r is Array else r
		var ring := []
		for s in sides:
			var a := TAU * (s - 0.5) / sides
			ring.append(points[i] + (top * cos(a) + side * sin(a)) * radius)
		rings.append(ring)
	for i in points.size() - 1:
		var span: float = minf(run[i + 1] - run[i], g[2])
		var u0 := fposmod(run[i], maxf(1.0, g[2] - span))
		for s in sides:
			var t := (s + 1) % sides
			var v0: float = float(g[3]) * s / sides
			var v1: float = float(g[3]) * (s + 1) / sides
			var ring := [rings[i][s], rings[i + 1][s], rings[i + 1][t], rings[i][t]]
			var mid: Vector3 = (ring[0] + ring[1] + ring[2] + ring[3]) / 4.0
			poly(ring, (mid - (points[i] + points[i + 1]) / 2.0).normalized(), region, [Vector2(u0, v0), Vector2(u0 + span, v0), Vector2(u0 + span, v1), Vector2(u0, v1)])
	if not capped: return
	for e in [0, points.size() - 1]:
		var n: Vector3 = (points[e] - points[1 if e == 0 else e - 1]).normalized()
		for s in range(1, sides - 1):
			lay([rings[e][0], rings[e][s], rings[e][s + 1]], n, "iron" if region.begins_with("pipe") else region, n.cross(up if absf(n.dot(up)) < 0.95 else Vector3.BACK).normalized())


## An arc of points round c, from angle a0 to a1, in the plane of x and y (metres along each).
func arc(c: Vector3, x: Vector3, y: Vector3, a0: float, a1: float, steps: int) -> Array:
	return range(steps + 1).map(func(i: int) -> Vector3: return c + x * cos(lerpf(a0, a1, float(i) / steps)) + y * sin(lerpf(a0, a1, float(i) / steps)))


## A sheet over a grid of points (rows of equal length), seen from both sides. The region covers it once.
func cloth(rows: Array, region: String, n := Vector3.UP) -> void:
	var r: Array = regions[region]
	var wide: int = rows[0].size() - 1
	var deep := rows.size() - 1
	for i in deep:
		for k in wide:
			var u: Vector2 = Vector2(float(k) / wide, float(k + 1) / wide) * r[2]
			var v: Vector2 = Vector2(float(i) / deep, float(i + 1) / deep) * r[3]
			poly([rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]], n, region, [Vector2(u.x, v.x), Vector2(u.y, v.x), Vector2(u.y, v.y), Vector2(u.x, v.y)])


## Runs a shape with the transform moved, then puts it back.
func at(where: Vector3, shape: Callable, turn := Vector3.ZERO) -> void:
	var held := xf
	xf = xf * Transform3D(Basis.from_euler(turn), where)
	shape.call()
	xf = held
