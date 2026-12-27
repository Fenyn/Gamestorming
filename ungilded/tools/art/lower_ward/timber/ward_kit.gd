extends RefCounted
## Lays the timber atlas on walls, beams, pipes and roofs with few triangles. Metres; 64 pixels a metre. No vertex colours.
## A face that no player can see is left out: backs of timbers, tops of blocks under other blocks, the inside of a jetty.

const PPM := 64.0
const ATLAS := 512.0

var regions := {}
var solid := SurfaceTool.new()
var glow := SurfaceTool.new()
## While this is on, everything goes to the unshaded surface: the inside of a lit room.
var alight := false
var solids := 0
var glows := 0
## Only what lies between these heights is kept, so that one description can be cut into floors.
var low := -INF
var high := INF
var lamps := []
## The flat pieces laid on walls so far, see lift.
var laid := []
var xf := Transform3D.IDENTITY
var rnd := RandomNumberGenerator.new()


func _init(table: Dictionary) -> void:
	regions = table
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)


func mesh(lit: Material, shining: Material) -> ArrayMesh:
	var m := ArrayMesh.new()
	for part in [[solid, solids, lit], [glow, glows, shining]]:
		if part[1] == 0: continue
		part[0].index()
		part[0].commit(m)
		m.surface_set_name(m.get_surface_count() - 1, "glow" if part[2] == shining else "solid")
		m.surface_set_material(m.get_surface_count() - 1, part[2])
	return m


## How far a flat piece must come forward so that it does not lie in one plane with a piece it covers, which would flicker.
## p: its corners, n: the way it faces. The later piece goes on top. Call it once for each piece.
func lift(p: Array, n: Vector3) -> float:
	var q := PackedVector3Array()
	for c in p: q.append(xf * (c as Vector3))
	var way := xf.basis * n
	# In a leaning house the wall's own out is not square to the wall.
	var face := (q[1] - q[0]).cross(q[2] - q[0]).normalized()
	if face.dot(way) < 0.0: face = -face
	var by := 0.0
	var i := 0
	while i < laid.size():
		if laid[i][1].dot(face) > 0.9999 and absf((laid[i][0][0] - q[0]).dot(face)) < 0.0019 and covers(laid[i][0], q, face):
			by += 0.002
			for c in q.size(): q[c] += way * 0.002
			i = -1
		i += 1
	laid.append([q, face])
	return by


## Whether two convex shapes in one plane overlap by more than 4 mm.
static func covers(a: PackedVector3Array, b: PackedVector3Array, n: Vector3) -> bool:
	for shape in [a, b]:
		for i in shape.size():
			var axis: Vector3 = (shape[(i + 1) % shape.size()] - shape[i]).cross(n).normalized()
			var spans := [Vector2(INF, -INF), Vector2(INF, -INF)]
			for k in 2:
				for c in [a, b][k]:
					var d: float = axis.dot(c)
					spans[k] = Vector2(minf(spans[k].x, d), maxf(spans[k].y, d))
			if minf(spans[0].y, spans[1].y) - maxf(spans[0].x, spans[1].x) < 0.004: return false
	return true


## A flat convex shape. uv in pixels of the region. n says which side is the outside.
func fan(p: Array, uv: Array, n: Vector3, region: String, shines := false) -> void:
	shines = shines or alight
	var r: Array = regions[region]
	var ps := []
	var ts := []
	for i in p.size():
		ps.append(xf * (p[i] as Vector3))
		ts.append(Vector2(8, 8) if region == "dark" else (uv[i] as Vector2).clamp(Vector2.ONE * 0.04, Vector2(r[2], r[3]) - Vector2.ONE * 0.04))
	for side in [[low, 1.0], [high, -1.0]]:
		if is_inf(side[0]): continue
		var qs := []
		var us := []
		for i in ps.size():
			var j := (i + 1) % ps.size()
			var a: float = (ps[i].y - side[0]) * side[1]
			var b: float = (ps[j].y - side[0]) * side[1]
			if a >= -1e-5:
				qs.append(ps[i])
				us.append(ts[i])
			if (a > 1e-5 and b < -1e-5) or (a < -1e-5 and b > 1e-5):
				qs.append(ps[i].lerp(ps[j], a / (a - b)))
				us.append(ts[i].lerp(ts[j], a / (a - b)))
		ps = qs
		ts = us
	if ps.size() < 3: return
	var real := Vector3.ZERO
	for i in range(1, ps.size() - 1): real += (ps[i] - ps[0]).cross(ps[i + 1] - ps[0])
	if real.length() < 1e-5: return
	real = real.normalized()
	var want := xf.basis * n
	var flip := real.dot(want) > 0.0
	if not flip: real = -real
	var tool := glow if shines else solid
	for i in range(1, ps.size() - 1):
		for c in ([0, i + 1, i] if flip else [0, i, i + 1]):
			tool.set_normal(real)
			tool.set_uv((Vector2(r[0], r[1]) + ts[c]) / ATLAS)
			tool.add_vertex(ps[c])
		if shines: glows += 1
		else: solids += 1


func pick(tiles: Array, i: int, j: int) -> String:
	return tiles[absi(hash(Vector2i(i, j)) + int(rnd.seed)) % tiles.size()]


## A convex shape in the plane of u and v, both unit vectors, in metres from o. foot: tiles for the metre above v = 0.
func surf(o: Vector3, u: Vector3, v: Vector3, shape: Array, n: Vector3, tiles: Array, foot := [], at := Vector2.ZERO) -> void:
	lay(shape, func(q: Vector2) -> Vector3: return o + u * (q.x - at.x) + v * (q.y - at.y), n, tiles, foot, at)


## A wall w wide from y0 to y1, its left foot at the origin of the wall's own frame.
func sheet(w: float, y0: float, y1: float, tiles: Array, foot := [], z := 0.0, x := 0.0) -> void:
	surf(Vector3(x, 0, z), Vector3.RIGHT, Vector3.DOWN, [Vector2(0, -y1), Vector2(w, -y1), Vector2(w, -y0), Vector2(0, -y0)], Vector3.BACK, tiles, foot)


## A four-cornered sheet that may be twisted: a to b along the top, d to c along the foot.
func patch(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, tiles: Array, at := Vector2.ZERO) -> void:
	var w := maxf(a.distance_to(b), d.distance_to(c))
	var h := maxf(a.distance_to(d), b.distance_to(c))
	if w < 0.004 or h < 0.004: return
	var where := func(q: Vector2) -> Vector3: return a.lerp(b, (q.x - at.x) / w).lerp(d.lerp(c, (q.x - at.x) / w), (q.y - at.y) / h)
	lay([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)], where, n, tiles, [], at)


func lay(shape: Array, where: Callable, n: Vector3, tiles: Array, foot: Array, at: Vector2) -> void:
	var r: Array = regions[tiles[0]]
	var cell := Vector2(r[2], r[3]) / PPM
	var moved := PackedVector2Array()
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for p in shape:
		var q: Vector2 = p + at
		moved.append(q)
		lo = lo.min(q)
		hi = hi.max(q)
	if tiles[0] == "dark":
		fan(Array(moved).map(where), Array(moved), n, "dark")
		return
	for j in range(floori(lo.y / cell.y + 0.0005), ceili(hi.y / cell.y - 0.0005)):
		for i in range(floori(lo.x / cell.x + 0.0005), ceili(hi.x / cell.x - 0.0005)):
			var c := Vector2(i, j) * cell
			var part := cut(moved, c, c + cell)
			if part.size() < 3: continue
			var ps := []
			var uvs := []
			for q in part:
				ps.append(where.call(q))
				uvs.append((q - c) * PPM)
			fan(ps, uvs, n, pick(foot if j == -1 and not foot.is_empty() else tiles, i, j))


func cut(shape: PackedVector2Array, lo: Vector2, hi: Vector2) -> PackedVector2Array:
	var out := shape
	for side in 4:
		var got := PackedVector2Array()
		var axis := side / 2
		var line: float = (lo if side % 2 == 0 else hi)[axis]
		var s := 1.0 if side % 2 == 0 else -1.0
		for i in out.size():
			var a := out[i]
			var b := out[(i + 1) % out.size()]
			var da := (a[axis] - line) * s
			var db := (b[axis] - line) * s
			if da >= -1e-6: got.append(a)
			if (da > 1e-6 and db < -1e-6) or (da < -1e-6 and db > 1e-6): got.append(a.lerp(b, da / (da - db)))
		out = got
	return out


## One picture stretched over a sheet: a is its top left corner, u its width, v its height.
func picture(a: Vector3, u: Vector3, v: Vector3, region: String, shines := false) -> void:
	var r: Array = regions[region]
	fan([a, a + u, a + u + v, a + v], [Vector2.ZERO, Vector2(r[2], 0), Vector2(r[2], r[3]), Vector2(0, r[3])], v.cross(u), region, shines)


## One long face of a timber from p to q, wide along across, showing one of the four beams painted in the region.
func strip(p: Vector3, q: Vector3, across: Vector3, wide: float, n: Vector3, region: String) -> void:
	var r: Array = regions[region]
	var rows := 4 if r[3] == 64 else 1
	var tall: float = r[3] / float(rows)
	var row := rnd.randi() % rows
	var long := p.distance_to(q)
	var full: float = r[2] / PPM
	var count := maxi(1, ceili(long / full - 0.12))
	var from := rnd.randf() * maxf(0.0, r[2] - long * PPM) if count == 1 else 0.0
	var a := across * wide / 2
	for i in count:
		var s := p.lerp(q, float(i) / count)
		var t := p.lerp(q, float(i + 1) / count)
		var u := minf(r[2], long / count * PPM)
		fan([s + a, t + a, t - a, s - a], [Vector2(from, row * tall), Vector2(from + u, row * tall), Vector2(from + u, (row + 1) * tall), Vector2(from, (row + 1) * tall)], n, region)


## A beam from p to q, w across and h deep, up being the side h runs along. faces: s and o are its two sides, u its top, d its underside, e both ends.
func beam(p: Vector3, q: Vector3, w: float, h: float, region := "beam", up := Vector3.UP, faces := "soude") -> void:
	var d := (q - p).normalized()
	if absf(d.dot(up)) > 0.95: up = Vector3.BACK if absf(d.z) < 0.7 else Vector3.RIGHT
	var s := d.cross(up).normalized()
	up = s.cross(d).normalized()
	for f in [["s", s, up, w, h], ["o", -s, up, w, h], ["u", up, s, h, w], ["d", -up, s, h, w]]:
		if f[0] in faces: strip(p + f[1] * f[3] / 2, q + f[1] * f[3] / 2, f[2], f[4], f[1], region)
	if "e" in faces:
		for e in [[p, -d], [q, d]]: strip(e[0] - s * w / 2, e[0] + s * w / 2, up, h, e[1], region)


## faces: n e s w u d.
func block(a: Vector3, b: Vector3, tiles: Array, faces := "neswu", top := []) -> void:
	var at := Vector2(rnd.randi_range(0, 2), 0) * 0.25
	var s := b - a
	for f in [["s", Vector3(a.x, b.y, b.z), Vector3.RIGHT, s.x, Vector3.BACK], ["n", Vector3(b.x, b.y, a.z), Vector3.LEFT, s.x, Vector3.FORWARD],
			["e", b, Vector3.FORWARD, s.z, Vector3.RIGHT], ["w", Vector3(a.x, b.y, a.z), Vector3.BACK, s.z, Vector3.LEFT]]:
		if f[0] in faces: surf(f[1], f[2], Vector3.DOWN, [Vector2.ZERO, Vector2(f[3], 0), Vector2(f[3], s.y), Vector2(0, s.y)], f[4], tiles, [], at)
	for f in [["u", b.y, Vector3.UP], ["d", a.y, Vector3.DOWN]]:
		if f[0] in faces: surf(Vector3(a.x, f[1], a.z), Vector3.RIGHT, Vector3.BACK, [Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, s.z), Vector2(0, s.z)], f[2], tiles if top.is_empty() else top)


## A pipe through the points, six-sided, with short bends and a collar every so often.
func pipe(points: Array, r: float, region := "iron", every := 2.6, sides := 6) -> void:
	var way := [points[0]]
	for i in range(1, points.size() - 1):
		var p: Vector3 = points[i]
		way.append(p + (points[i - 1] - p).normalized() * r * 1.5)
		way.append(p + (points[i + 1] - p).normalized() * r * 1.5)
	way.append(points[-1])
	var side := Vector3.ZERO
	var last := []
	for i in way.size():
		var d: Vector3 = ((way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) as Vector3).normalized()
		if side == Vector3.ZERO: side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - d * side.dot(d)).normalized()
		var ring := []
		for s in sides: ring.append(way[i] + (side * cos(TAU * (s + 0.5) / sides) + d.cross(side) * sin(TAU * (s + 0.5) / sides)) * r)
		if not last.is_empty():
			for s in sides:
				var t := (s + 1) % sides
				patch(last[s], ring[s], ring[t], last[t], (last[s] + ring[t]) / 2.0 - (way[i] + way[i - 1]) / 2.0, [region], Vector2(0, (s % 3) * 0.1))
		last = ring
	if every <= 0.0: return
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var n := maxi(1, roundi(a.distance_to(b) / every))
		for c in n: collar(a.lerp(b, (c + 0.5) / n), (b - a).normalized(), r * 1.3, r * 0.6, region, sides)


func collar(c: Vector3, d: Vector3, r: float, thick: float, region := "iron", sides := 6, caps := true) -> void:
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var ends := [[], []]
	for e in 2:
		for s in sides: ends[e].append(c + d * thick * (e - 0.5) + (side * cos(TAU * (s + 0.5) / sides) + d.cross(side) * sin(TAU * (s + 0.5) / sides)) * r)
		var uv := []
		for s in sides: uv.append(Vector2(8 + cos(TAU * s / sides) * 6, 8 + sin(TAU * s / sides) * 6))
		if caps: fan(ends[e], uv, d * (e * 2 - 1), region)
	for s in sides:
		var t := (s + 1) % sides
		patch(ends[0][s], ends[1][s], ends[1][t], ends[0][t], (ends[0][s] + ends[1][t]) / 2.0 - c, [region])


## The outline of an arched opening, w wide and h high at the crown, from the left foot over the top. Its foot is at the origin.
static func arch(w: float, h: float, steps := 6) -> Array:
	var out := [Vector2(-w / 2, 0)]
	for i in steps + 1:
		var a := PI - PI * i / steps
		out.append(Vector2(cos(a) * w / 2, h - w / 2 + sin(a) * w / 2))
	out.append(Vector2(w / 2, 0))
	return out


## A caged lantern, its hook at p.
func lantern(p: Vector3) -> void:
	var c := p - Vector3.UP * 0.08
	block(c + Vector3(-0.1, -0.07, -0.1), c + Vector3(0.1, -0.02, 0.1), ["dark"], "neswu")
	block(c + Vector3(-0.04, -0.02, -0.04), c + Vector3(0.04, 0.08, 0.04), ["dark"], "nesw")
	for f in [[Vector3(-0.075, -0.07, 0.075), Vector3.RIGHT], [Vector3(0.075, -0.07, 0.075), Vector3.FORWARD], [Vector3(0.075, -0.07, -0.075), Vector3.LEFT], [Vector3(-0.075, -0.07, -0.075), Vector3.BACK]]:
		picture(c + f[0], f[1] * 0.15, Vector3.DOWN * 0.22, "lantern", true)
	lamps.append(xf * (c - Vector3.UP * 0.17))
