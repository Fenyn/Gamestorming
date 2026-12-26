extends RefCounted
## Builds one mesh out of painted faces. UV2.x is the tile, COLOR the soot tint, COLOR.a how much sun reaches the face.

enum { SLUM_WALL, SLUM_ROOF, GUILD_WALL, GUILD_ROOF, NOBLE_WALL, GOLD_ROOF, RAMPART, ARCADE, IRON, BRICK, STREET, GARDEN, PALACE, CLIFF, GOLD, FORGE, CRAG, SCRUB, FOOTING, ROAD, PEELED,
	RUBBLE, BADBRICK, PLANKS, RUST, TIN, THATCH, SHACK, PLAIN_WALL, PLAIN_ROOF, MARBLE, STATUE, SLAG, SLUDGE, CLOTH, EMBER, LEAVES, ASHLAR, HOT }

var st := SurfaceTool.new()
var tris := 0
## Metres that one tile covers.
var tile := 48.0
## Set to a Callable(Vector3) -> float to bake big shadows.
var sun_at: Callable
## Fires that light the faces near them while the list is set: place, reach, strength.
var fires := []
## Metres that every face is raised by.
var lift := 0.0
var rnd := RandomNumberGenerator.new()


func _init(s := 1) -> void:
	rnd.seed = s
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func done() -> ArrayMesh:
	st.index()
	return st.commit()


func grey(k: float) -> Color:
	return Color(k, k * 0.97, k * 0.95)


## a and b are the foot, c and d the top (c above b).
func pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, middle: Vector3, layer: int, foot: Color, top: Color, shift := 0.0) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 0.001:
		n = (c - a).cross(d - a)
	n = n.normalized()
	if n.dot((a + b + c + d) * 0.25 - middle) < 0:
		n = -n
	var wide := a.distance_to(b) / tile
	var narrow := d.distance_to(c) / tile
	var high := ((a + b) * 0.5).distance_to((c + d) * 0.5) / tile
	var uv := [Vector2(shift, high), Vector2(shift + wide, high), Vector2(shift + (wide + narrow) * 0.5, 0), Vector2(shift + (wide - narrow) * 0.5, 0)]
	var p := [a, b, c, d]
	var sun := 1.0
	if sun_at.is_valid():
		sun = sun_at.call((a + b + c + d) * 0.25 + n * 6.0 + Vector3.UP * lift)
	for i in [0, 1, 2, 0, 2, 3]:
		var tint := (foot if i < 2 else top).srgb_to_linear()
		for fire in fires:
			var to: Vector3 = fire[0] - p[i]
			var near: float = 1.0 - to.length() / fire[1]
			if near > 0.0:
				var w: float = near * near * fire[2] * (0.3 + 0.7 * maxf(0.0, n.dot(to.normalized())))
				tint *= Color(1.0 + 13.0 * w, 1.0 + 4.2 * w, 1.0 + 0.8 * w)
		tint.a = sun
		st.set_normal(n)
		st.set_color(tint)
		st.set_uv(uv[i])
		st.set_uv2(Vector2(layer, 0))
		st.add_vertex(p[i] + Vector3.UP * lift)
	tris += 2


func corners(at: Vector3, size: Vector3, b: Basis) -> Array:
	var p := []
	for y in 2:
		for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			p.append(at + b * Vector3(c[0] * size.x * 0.5, y * size.y, c[1] * size.z * 0.5))
	return p


func block(at: Vector3, size: Vector3, turn: float, layer: int, foot := 0.75, top := 1.0, lid := -1) -> void:
	var p := corners(at, size, Basis(Vector3.UP, turn))
	var m := at + Vector3.UP * size.y * 0.5
	for i in 4:
		var j := (i + 1) % 4
		pane(p[i], p[j], p[j + 4], p[i + 4], m, layer, grey(foot), grey(top))
	pane(p[4], p[5], p[6], p[7], m, layer if lid < 0 else lid, grey(top), grey(top))


## A block whose top is moved sideways by lean and scaled by thin.
func prism(at: Vector3, size: Vector3, turn: float, layer: int, lean := Vector3.ZERO, thin := 1.0, foot := 0.75, top := 1.0, lid := -1) -> void:
	var p := corners(at, size, Basis(Vector3.UP, turn))
	var above := at + Vector3.UP * size.y
	for i in range(4, 8):
		p[i] = above + (p[i] - above) * thin + lean
	var m := at + Vector3.UP * size.y * 0.5 + lean * 0.5
	for i in 4:
		var j := (i + 1) % 4
		pane(p[i], p[j], p[j + 4], p[i + 4], m, layer, grey(foot), grey(top))
	pane(p[4], p[5], p[6], p[7], m, layer if lid < 0 else lid, grey(top), grey(top))


## A timber or pipe from one point to another.
func beam(a: Vector3, b: Vector3, wide: float, layer: int, tone := 1.0) -> void:
	var way := (b - a).normalized()
	var s := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() * wide * 0.5
	var u := s.cross(way)
	var m := (a + b) * 0.5
	for k in [[s + u, s - u], [s - u, -s - u], [-s - u, -s + u], [-s + u, s + u]]:
		pane(a + k[0], a + k[1], b + k[1], b + k[0], m, layer, grey(tone * 0.85), grey(tone))


## A single-pitch roof that overhangs and does not sit straight.
func shed(at: Vector3, size: Vector3, turn: float, layer: int, rise: float, tone := 1.0) -> void:
	var e := corners(at, Vector3(size.x * 1.16, 0, size.z * 1.2), Basis(Vector3.UP, turn))
	var up := Vector3.UP * rise
	var m := at - Vector3.UP * 20
	pane(e[3], e[2], e[1] + up, e[0] + up, m, layer, grey(tone * 0.85), grey(tone * 1.1))
	pane(e[3] - Vector3.UP * 1.4, e[2] - Vector3.UP * 1.4, e[2], e[3], at, layer, grey(tone * 0.5), grey(tone * 0.6))
	pane(e[0], e[1], e[1] + up, e[0] + up, at, PLANKS, grey(tone * 0.6), grey(tone * 0.7))
	for k in [[0, 3], [1, 2]]:
		pane(e[k[0]], e[k[1]], e[k[1]], e[k[0]] + up, at, PLANKS, grey(tone * 0.6), grey(tone * 0.8))


## A gabled building; hip pulls the ends of the crest in, jetty leans the upper floors out over the street.
func home(at: Vector3, size: Vector3, turn: float, wall_layer: int, roof_layer: int, rise: float, hip := 0.0, tone := 1.0, jetty := 0.0) -> void:
	var b := Basis(Vector3.UP, turn)
	if jetty > 0:
		block(at, Vector3(size.x, size.y * 0.5, size.z), turn, wall_layer, 0.4 * tone, 0.75 * tone)
		block(at + Vector3.UP * size.y * 0.5, Vector3(size.x + jetty, size.y * 0.5, size.z + jetty), turn, wall_layer, 0.7 * tone, tone)
		size += Vector3(jetty, 0, jetty)
	else:
		block(at, size, turn, wall_layer, 0.6 * tone, tone)
	var e := corners(at + Vector3.UP * (size.y - 0.8), Vector3(size.x + 2, 0, size.z + 2), b)
	var crest := size.x * 0.5 + (1.0 if hip == 0 else -hip)
	var r0: Vector3 = at + b * Vector3(-crest, size.y + rise, 0)
	var r1: Vector3 = at + b * Vector3(crest, size.y + rise, 0)
	var m := at + Vector3.UP * size.y * 0.7
	var ends := roof_layer if hip > 0 else wall_layer
	pane(e[0], e[1], r1, r0, m, roof_layer, grey(tone * 0.8), grey(tone * 1.05))
	pane(e[3], e[2], r1, r0, m, roof_layer, grey(tone * 0.8), grey(tone * 1.05))
	pane(e[0], e[3], r0, r0, m, ends, grey(tone * 0.85), grey(tone))
	pane(e[1], e[2], r1, r1, m, ends, grey(tone * 0.85), grey(tone))


## A many-sided column. lean moves its top sideways.
func ring(at: Vector3, r0: float, r1: float, h: float, sides: int, layer: int, foot := 0.75, top := 1.0, lid := true, lean := Vector3.ZERO, turn := 0.0) -> void:
	var up := at + Vector3.UP * h + lean
	for i in sides:
		var a := TAU * i / sides + turn
		var b := TAU * (i + 1) / sides + turn
		var d0 := Vector3(cos(a), 0, sin(a))
		var d1 := Vector3(cos(b), 0, sin(b))
		pane(at + d0 * r0, at + d1 * r0, up + d1 * r1, up + d0 * r1, at + Vector3.UP * h * 0.4 + lean * 0.4, layer, grey(foot), grey(top), roundf(float(i) * r0 * TAU / sides / tile * 4.0) / 4.0)
		if lid and r1 > 0:
			pane(up + d0 * r1, up + d1 * r1, up, up, at, layer, grey(top), grey(top))


## Round tower: splayed foot, shaft, corbelled head, then teeth or a steep cap with a finial.
func tower(at: Vector3, r: float, h: float, layer: int, roof := -1, steep := 3.0, sides := 10, tone := 1.0) -> void:
	ring(at - Vector3.UP * 10, r * 1.25, r, 10 + h * 0.18, sides, layer, 0.42 * tone, 0.75 * tone, false)
	ring(at + Vector3.UP * h * 0.18, r, r * 0.94, h * 0.74, sides, layer, 0.75 * tone, tone, false)
	ring(at + Vector3.UP * h * 0.92, r * 0.94, r * 1.25, h * 0.05, sides, layer, 0.45 * tone, 0.55 * tone, false)
	ring(at + Vector3.UP * h * 0.97, r * 1.25, r * 1.25, r * 0.5, sides, layer, 0.95 * tone, 1.08 * tone)
	var y := h * 0.97 + r * 0.5
	if roof >= 0:
		ring(at + Vector3.UP * y, r * 1.36, r * 0.5, r * steep * 0.5, sides, roof, 0.8 * tone, tone, false)
		ring(at + Vector3.UP * (y + r * steep * 0.5), r * 0.5, 0.0, r * steep * 0.62, sides, roof, tone, 1.1 * tone, false)
		return
	for k in 8:
		var d := Vector3(cos(TAU * k / 8), 0, sin(TAU * k / 8))
		block(at + d * r * 1.12 + Vector3.UP * y, Vector3(r * 0.42, r * 0.42, r * 0.42), -TAU * k / 8, layer, tone, 1.1 * tone)


func dome(at: Vector3, r: float, h: float, layer: int, sides := 12) -> void:
	var last := Vector2(r, 0)
	for k in 5:
		var t := (k + 1) / 5.0
		var next := Vector2(r * cos(t * PI * 0.5) if k < 4 else r * 0.1, h * sin(t * PI * 0.5))
		ring(at + Vector3.UP * last.y, last.x, next.x, next.y - last.y, sides, layer, 0.75 + t * 0.2, 0.8 + t * 0.25, k == 4)
		last = next
	ring(at + Vector3.UP * h, r * 0.16, r * 0.13, r * 0.35, 6, layer, 0.8, 1.0)
	ring(at + Vector3.UP * (h + r * 0.35), r * 0.17, 0.0, r * 0.6, 6, layer, 1.0, 1.15)


## An iron spire: square shafts that narrow, with thorns at every joint.
func spire(at: Vector3, h: float, wide := 0.07) -> void:
	var w := h * wide
	var turn := rnd.randf() * TAU
	ring(at - Vector3.UP * 8, w * 1.7, w, h * 0.12 + 8, 4, IRON, 0.7, 1.0, false, Vector3.ZERO, turn)
	var y := h * 0.12
	for part in [0.3, 0.22, 0.36]:
		var last: bool = part == 0.36
		ring(at + Vector3.UP * y, w, 0.0 if last else w * 0.78, h * part, 4, IRON, 0.9, 1.15, false, Vector3.ZERO, turn)
		if not last:
			for k in 4:
				var d := Vector3(cos(TAU * k / 4 + turn), 0, sin(TAU * k / 4 + turn))
				ring(at + Vector3.UP * (y + h * part * 0.86) + d * w * 0.9, w * 0.34, 0.0, h * rnd.randf_range(0.1, 0.19), 3, IRON, 1.0, 1.2, false, d * w * 0.9)
		y += h * part
		w *= 0.6


## Arches in a row between two points, both at the height of the deck. Feet go down to the ground given by foot(Vector3).
func bridge(a: Vector3, b: Vector3, wide: float, span: float, layer: int, foot: Callable, gaps := [], tone := 1.0) -> void:
	var along := b - a
	var count := maxi(2, roundi(along.length() / span))
	var turn := -atan2(along.z, along.x)
	var step := along / count
	var side := Vector3(-along.z, 0, along.x).normalized()
	for i in count + 1:
		var top := a + step * i
		var low: float = foot.call(top) - 6.0
		var broken := gaps.has(i)
		var h := (top.y - low) * (0.45 if broken else 1.0)
		block(Vector3(top.x, low, top.z), Vector3(span * 0.24, h, wide), turn, layer, 0.55 * tone, tone)
		block(Vector3(top.x, low, top.z), Vector3(span * 0.34, h * 0.3, wide * 1.3), turn, layer, 0.5 * tone, 0.85 * tone)
		if i == count or broken or gaps.has(i + 1):
			continue
		var next := top + step
		block((top + next) * 0.5 - Vector3.UP * span * 0.13, Vector3(step.length(), span * 0.19, wide), turn, layer, 0.8 * tone, 1.1 * tone)
		# The arch: four wedges on each face, under the deck.
		for s in [-1, 1]:
			var o: Vector3 = side * s * wide * 0.5 - Vector3.UP * span * 0.13
			for k in 6:
				var t0 := lerpf(0.12, 0.88, k / 6.0)
				var t1 := lerpf(0.12, 0.88, (k + 1) / 6.0)
				var y0 := -span * 0.36 * (1.0 - sqrt(maxf(0.0, 1.0 - pow((t0 - 0.5) / 0.38, 2))))
				var y1 := -span * 0.36 * (1.0 - sqrt(maxf(0.0, 1.0 - pow((t1 - 0.5) / 0.38, 2))))
				var p := top + step * t0 + o
				var q := top + step * t1 + o
				pane(p + Vector3.UP * y0, q + Vector3.UP * y1, q, p, top - o * 9.0, layer, grey(0.7 * tone), grey(0.9 * tone))
