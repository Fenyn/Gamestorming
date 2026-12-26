extends RefCounted
## The furnace quarter at the south end, downwind: old chimneys, kilns, furnaces and the sheds at their feet, all brick,
## iron, timber and coal. Heights are above the plain. The eye stands at 79, so only what rises past the wall shows.

const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const Hill := preload("res://tools/art/vista/aurenthal/hill.gd")

## The quarter stands on made ground, so that its yards show over the battlements.
const RAISED := 27.0

enum { STEAM, GREY, BROWN, BLACK }

var f: Faces
var hill: Hill
var rnd := RandomNumberGenerator.new()
## Mouths that smoke: place, radius, kind of smoke, strength of the fire under it.
var mouths := []
## Ground that is built on: x, z, radius.
var taken := []


func _init(faces: Faces, h: Hill) -> void:
	f = faces
	hill = h
	rnd.seed = 51
	f.lift = RAISED
	# Furnace doors and hearths: they light the walls near them.
	f.fires = [[Vector3(498, 118, 372), 62.0, 1.0], [Vector3(742, 112, 246), 58.0, 1.0], [Vector3(598, 116, 378), 40.0, 0.5], [Vector3(655, 122, 268), 46.0, 0.6]]
	sheds()
	furnace(Vector3(498, 0, 340), 46, 152, 0.1)
	furnace(Vector3(742, 0, 212), 42, 146, 0.22)
	stoves()
	kilns()
	stacks()
	incline()
	crane()
	ducts()
	quarter_heaps()
	f.fires = []
	f.lift = 0.0
	for m in mouths:
		m[0].y += RAISED
	workshops()


func low(x: float, z: float) -> float:
	return maxf(hill.high(x, z), 0.0) - 8.0 - f.lift


func hold(x: float, z: float, r: float) -> void:
	taken.append([x, z, r])


## A round pipe.
func pipe(a: Vector3, b: Vector3, r: float, layer := Faces.RUST, tone := 0.9) -> void:
	var way := (b - a).normalized()
	var s := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var u := s.cross(way)
	for i in 6:
		var p := s * cos(TAU * i / 6) + u * sin(TAU * i / 6)
		var q := s * cos(TAU * (i + 1) / 6) + u * sin(TAU * (i + 1) / 6)
		f.pane(a + p * r, a + q * r, b + q * r, b + p * r, (a + b) * 0.5, layer, f.grey(tone), f.grey(tone * 1.1))


## A run of pipe through several points, with a flange at each bend and a leg under each span.
func run(points: Array, r: float, legs := true, layer := Faces.RUST) -> void:
	for i in points.size() - 1:
		pipe(points[i], points[i + 1], r, layer)
		var way: Vector3 = (points[i + 1] - points[i]).normalized()
		pipe(points[i] - way * 1.4, points[i] + way * 1.4, r * 1.35, Faces.IRON, 1.0)
		if legs:
			var m: Vector3 = (points[i] + points[i + 1]) * 0.5
			var g := low(m.x, m.z)
			for s in [-1, 1]:
				f.beam(Vector3(m.x + s * 5, g, m.z), m + Vector3(s * r * 0.6, 0, 0), 2.0, Faces.IRON, 0.9)
	pipe(points[-1] - Vector3(0, 0, 1.4), points[-1] + Vector3(0, 0, 1.4), r * 1.35, Faces.IRON, 1.0)


# ---------------------------------------------------------------- chimneys

## An old brick stack, piece by piece: it tapers, leans, is patched, and blackens toward its mouth.
func brick(x: float, z: float, r: float, top: float, lean: Vector3, kind: int, fire := 0.0, thin := 0.62, broken := false) -> void:
	var foot := low(x, z)
	var h := top - foot
	var parts := 9
	var turn := rnd.randf() * TAU
	var spot := func(t: float) -> Vector3: return Vector3(x, foot + h * t, z) + lean * t * t
	var wide := func(t: float) -> float: return r * lerpf(1.0, thin, pow(t, 0.8))
	f.block(Vector3(x, foot, z), Vector3(r * 3.0, minf(h * 0.34, 112 - foot), r * 2.8), 0.1, Faces.BADBRICK, 0.6, 0.85)
	for k in parts:
		var t0 := float(k) / parts
		var t1 := (k + 1.0) / parts
		var soot0 := 1.22 * (1.0 - 0.6 * smoothstep(0.5, 1.0, t0))
		var soot1 := 1.22 * (1.0 - 0.6 * smoothstep(0.5, 1.0, t1))
		var a: Vector3 = spot.call(t0)
		var b: Vector3 = spot.call(t1)
		f.ring(a, wide.call(t0), wide.call(t1), b.y - a.y, 12, Faces.BADBRICK if k in [2, 5] else Faces.BRICK, soot0 * (1.25 if k == 5 else 1.0), soot1, false, Vector3(b.x - a.x, 0, b.z - a.z), turn)
	# Newer brick let into the old, and a crack stitched with iron.
	for k in 7:
		var t := rnd.randf_range(0.36, 0.86)
		var p: Vector3 = spot.call(t)
		var way := rnd.randf_range(0.5, 2.7)
		var w: float = wide.call(t + 0.04)
		f.block(p + Vector3(cos(way), 0, sin(way)) * (w - 0.6), Vector3(w * rnd.randf_range(0.4, 0.8), h * rnd.randf_range(0.03, 0.07), 2.2), PI * 0.5 - way, Faces.BADBRICK if k % 2 else Faces.RUBBLE, 1.25 * (1.0 - 0.6 * smoothstep(0.5, 1.0, t)), 1.35 * (1.0 - 0.6 * smoothstep(0.5, 1.0, t)))
	# Hoops at no even gap.
	var y := 0.38
	while y < 0.93:
		var p: Vector3 = spot.call(y)
		var w: float = wide.call(y) * 1.05
		f.ring(p, w, w, rnd.randf_range(2.2, 4.0), 12, Faces.IRON, 0.7, 1.0, true, Vector3.ZERO, turn)
		y += rnd.randf_range(0.06, 0.17)
	if broken:
		# The head fell in long ago: a ragged edge, high on one side.
		var p: Vector3 = spot.call(1.0)
		for i in 12:
			var a := TAU * i / 12 + turn
			var tall: float = (0.5 + 0.5 * cos(a - 2.2)) * r * 1.5 + rnd.randf_range(0, 4)
			f.block(p - Vector3.UP * 1.5 + Vector3(cos(a), 0, sin(a)) * r * thin * 0.88, Vector3(r * thin * 0.56, tall + 2, 2.6), PI * 0.5 - a, Faces.BRICK, 0.6, 0.7)
		return
	var head: Vector3 = spot.call(1.0)
	mouth(head, r * thin, turn, fire)
	mouths.append([head + Vector3.UP * r * 0.55, r * thin * 1.02, kind, fire])
	ladder(spot, wide, 0.36, 0.95)


## Stepped courses under the lip, the lip in teeth, and the fire behind them.
func mouth(at: Vector3, r: float, turn: float, fire: float) -> void:
	f.ring(at - Vector3.UP * r * 0.5, r, r * 1.16, r * 0.22, 12, Faces.BRICK, 0.36, 0.42, false, Vector3.ZERO, turn)
	f.ring(at - Vector3.UP * r * 0.28, r * 1.16, r * 1.3, r * 0.2, 12, Faces.BRICK, 0.42, 0.36, false, Vector3.ZERO, turn)
	f.ring(at - Vector3.UP * r * 0.08, r * 1.3, r * 1.3, r * 0.34, 12, Faces.BRICK, 0.4, 0.34, false, Vector3.ZERO, turn)
	for i in 12:
		if i % 3 == 1:
			continue
		var a := TAU * (i + 0.5) / 12 + turn
		f.block(at + Vector3.UP * r * 0.26 + Vector3(cos(a), 0, sin(a)) * r * 1.16, Vector3(r * 0.62, r * (0.2 + 0.12 * (i % 4)), r * 0.24), PI * 0.5 - a, Faces.BRICK, 0.34, 0.26)
	# The far side of the throat, seen through the gaps.
	f.ring(at + Vector3.UP * r * 0.1, r * 0.98, r * 0.98, r * 0.42, 12, Faces.HOT if fire > 0.0 else Faces.IRON, 1.0 if fire > 0.0 else 0.2, 1.0 if fire > 0.0 else 0.2, false, Vector3.ZERO, turn)


func ladder(spot: Callable, wide: Callable, from: float, to: float) -> void:
	var out := Vector3(0.45, 0, 0.9)
	var last := Vector3.ZERO
	for k in 25:
		var t := lerpf(from, to, k / 24.0)
		var p: Vector3 = spot.call(t) + out * (wide.call(t) * 1.06 + 0.8)
		f.beam(p - Vector3(2.0, 0, 0), p + Vector3(2.0, 0, 0), 0.8, Faces.IRON, 1.2)
		if k:
			for s in [-1.7, 1.7]:
				f.beam(last + Vector3(s, 0, 0), p + Vector3(s, 0, 0), 0.9, Faces.IRON, 1.1)
		last = p
	catwalk(spot.call(0.8), wide.call(0.8))


func catwalk(at: Vector3, r: float) -> void:
	f.ring(at, r * 1.02, r + 4.6, 1.5, 12, Faces.PLANKS, 0.6, 0.9)
	f.ring(at + Vector3.UP * 5.2, r + 4.4, r + 4.4, 0.8, 12, Faces.IRON, 1.0, 1.2, false)
	for i in 12:
		var d := Vector3(cos(TAU * i / 12), 0, sin(TAU * i / 12)) * (r + 4.4)
		f.beam(at + d + Vector3.UP, at + d + Vector3.UP * 5.6, 0.8, Faces.IRON, 1.1)


## A riveted iron flue in lengths, held up by wires.
func flue(x: float, z: float, r: float, top: float, kind: int, wires := 0) -> void:
	var foot := low(x, z)
	var parts := 7
	for k in parts:
		var y0 := lerpf(foot, top, float(k) / parts)
		var y1 := lerpf(foot, top, (k + 1.0) / parts)
		var tone := 1.25 * (1.0 - 0.6 * smoothstep(0.55, 1.0, float(k) / parts))
		f.ring(Vector3(x, y0, z), r, r * 0.96, y1 - y0, 8, Faces.RUST if k % 3 else Faces.TIN, tone, tone * 0.92, false)
		f.ring(Vector3(x, y1 - 1.2, z), r * 1.14, r * 1.14, 2.4, 8, Faces.IRON, 0.9, 1.2)
	f.ring(Vector3(x, top, z), r * 1.0, r * 1.35, 4, 8, Faces.IRON, 0.6, 0.5, false)
	# A tin hood on three legs.
	for i in 3:
		var d := Vector3(cos(TAU * i / 3), 0, sin(TAU * i / 3)) * r
		f.beam(Vector3(x, top + 3, z) + d, Vector3(x, top + 10, z) + d, 1.0, Faces.IRON, 1.0)
	f.ring(Vector3(x, top + 10, z), r * 1.7, 0.0, 5, 8, Faces.RUST, 0.6, 0.9, false)
	for i in wires:
		var a := TAU * i / wires + 0.5
		var stake := Vector3(x + cos(a) * 62, 0, z + sin(a) * 40)
		stake.y = maxf(low(stake.x, stake.z), 104)
		var last := Vector3(x, lerpf(foot, top, 0.86), z)
		for k in 5:
			var t := (k + 1) / 5.0
			var p := Vector3(x, lerpf(foot, top, 0.86), z).lerp(stake, t) - Vector3.UP * sin(t * PI) * 5
			f.beam(last, p, 0.8, Faces.IRON, 1.0)
			last = p
	mouths.append([Vector3(x, top + 5, z), r, kind, 0.0])
	hold(x, z, r * 2.5)


func stacks() -> void:
	brick(676, 232, 23, 270, Vector3(13, 0, 0), BLACK, 1.0)
	brick(552, 296, 20, 222, Vector3(-11, 0, 4), BROWN, 0.8, 0.7)
	flue(768, 128, 6.5, 240, BROWN, 5)
	brick(604, 70, 19, 232, Vector3(6, 0, 0), GREY, 0.0, 0.6, true)
	# Three short ones that share a base.
	var g := low(622, 318)
	f.block(Vector3(622, g, 318), Vector3(74, 132 - g, 34), 0.06, Faces.BADBRICK, 0.6, 0.95, Faces.SLUM_ROOF)
	for s in [[-23, 176, GREY, 0.0], [0, 192, BROWN, 0.7], [23, 162, GREY, 0.0]]:
		brick(622 + s[0], 318, 8.4, s[1], Vector3(s[0] * 0.08, 0, 0), s[2], s[3], 0.78)
	brick(452, 262, 11, 246, Vector3(3, 0, 0), BROWN, 0.0, 0.6)
	for t in [[676, 232, 60], [552, 296, 52], [604, 70, 50], [622, 318, 56], [452, 262, 34]]:
		hold(t[0], t[1], t[2])


## Bottle kilns: fat shoulders, a narrow neck and a hoop or two.
func kilns() -> void:
	for k in [[424, 396, 25, 168], [470, 404, 20, 150], [726, 132, 25, 186], [676, 146, 21, 168], [392, 352, 19, 158]]:
		var at := Vector3(k[0], low(k[0], k[1]), k[1])
		var r: float = k[2]
		var h: float = k[3] - at.y
		var body := r * 2.6
		f.ring(at, r * 1.05, r * 1.05, h - body, 14, Faces.BADBRICK, 0.6, 0.85, false)
		var last := Vector2(r * 1.05, h - body)
		for p in [[1.08, 0.12], [0.98, 0.32], [0.76, 0.52], [0.52, 0.7], [0.4, 0.84], [0.36, 0.95], [0.44, 0.97], [0.44, 1.0]]:
			var next := Vector2(r * p[0], h - body + body * p[1])
			var dark: float = 1.15 - p[1] * 0.75
			f.ring(at + Vector3.UP * last.y, last.x, next.x, next.y - last.y, 14, Faces.BRICK if p[1] > 0.6 else Faces.BADBRICK, dark * 1.05, dark, false)
			last = next
		for y in [0.2, 0.45]:
			var w := r * (1.1 if y < 0.3 else 0.9)
			f.ring(at + Vector3.UP * (h - body + body * y), w, w, 2.0, 14, Faces.IRON, 0.7, 1.0)
		mouths.append([Vector3(k[0], k[3], k[1]), r * 0.4, STEAM if k[2] < 22 else GREY, 0.0])
		hold(k[0], k[1], r * 1.6)


# ---------------------------------------------------------------- works

## A long shed under a roof of teeth: each has a glazed upright and a tin slope.
func saw(x: float, z: float, size: Vector2, eave: float, turn: float, teeth: int, rise: float) -> void:
	var g := low(x, z)
	var b := Basis(Vector3.UP, turn)
	f.block(Vector3(x, g, z), Vector3(size.x, eave - 16 - g, size.y), turn, Faces.BRICK, 0.7, 1.0)
	f.block(Vector3(x, eave - 16, z), Vector3(size.x, 16, size.y), turn, Faces.FORGE, 0.9, 1.05)
	var step := size.x / teeth
	for k in teeth:
		var x0 := -size.x * 0.5 + k * step
		var c := func(u: float, y: float, v: float) -> Vector3: return Vector3(x, eave, z) + b * Vector3(x0 + u * step, y, v * size.y * 0.53)
		var m: Vector3 = c.call(0.5, 0.0, 0.0)
		f.pane(c.call(0.0, 0.0, 1.0), c.call(1.0, 0.0, 1.0), c.call(1.0, 0.5, 1.0), c.call(0.0, rise, 1.0), m, Faces.BADBRICK, f.grey(0.9), f.grey(1.0))
		f.pane(c.call(0.0, 0.0, -1.0), c.call(0.0, 0.0, 1.0), c.call(0.0, rise, 1.0), c.call(0.0, rise, -1.0), m, Faces.SLUM_WALL, f.grey(0.9), f.grey(1.1))
		f.pane(c.call(1.0, 0.0, 1.0), c.call(1.0, 0.0, -1.0), c.call(0.0, rise, -1.0), c.call(0.0, rise, 1.0), m - Vector3.UP * 20, Faces.TIN, f.grey(0.8), f.grey(1.15))
		f.beam(c.call(0.0, rise, 1.04), c.call(1.0, 0.8, 1.04), 1.6, Faces.PLANKS, 0.7)
		if k % 2:
			var v: Vector3 = c.call(0.45, rise * 0.45, 0.2)
			f.ring(v, 2.4, 2.2, 10, 6, Faces.RUST, 0.8, 0.9)
			if k % 4 == 1:
				mouths.append([v + Vector3.UP * 10, 2.4, STEAM, 0.0])
	hold(x, z, size.x * 0.36)
	hold(x - size.x * 0.3, z, size.y * 0.7)
	hold(x + size.x * 0.3, z, size.y * 0.7)


## A tall hall with a raised vent along its crest.
func hall(x: float, z: float, size: Vector2, eave: float, turn: float) -> void:
	var g := low(x, z)
	var b := Basis(Vector3.UP, turn)
	f.block(Vector3(x, g, z), Vector3(size.x, eave - 24 - g, size.y), turn, Faces.BRICK, 0.7, 0.95)
	f.home(Vector3(x, eave - 24, z), Vector3(size.x, 24, size.y), turn, Faces.FORGE, Faces.SLUM_ROOF, 20, 0.0, 1.1)
	f.home(Vector3(x, eave + 13, z), Vector3(size.x * 0.74, 8, size.y * 0.24), turn, Faces.SHACK, Faces.TIN, 6, 0.0, 0.95)
	for s in [-0.36, 0.0, 0.36]:
		var p: Vector3 = Vector3(x, eave, z) + b * Vector3(size.x * s, 0, size.y * 0.5 + 1.2)
		f.block(p - Vector3.UP * (eave - g), Vector3(4, eave - g + 3, 3), turn, Faces.BADBRICK, 0.7, 0.9)
	mouths.append([Vector3(x - size.x * 0.25, eave + 26, z), 4.0, STEAM, 0.0])
	hold(x, z, size.x * 0.4)


func sheds() -> void:
	saw(566, 372, Vector2(112, 34), 109, 0.1, 6, 15)
	saw(690, 288, Vector2(92, 30), 111, 0.22, 5, 14)
	hall(650, 240, Vector2(104, 40), 140, 0.12)
	hall(560, 236, Vector2(82, 36), 152, -0.06)
	hall(500, 190, Vector2(70, 34), 168, 0.0)


## A stone furnace: battered sides, a tapping arch full of light, a round throat and a charging deck.
func furnace(at: Vector3, wide: float, top: float, turn: float) -> void:
	at.y = low(at.x, at.z)
	var b := Basis(Vector3.UP, turn)
	var knee := 96.0
	f.block(at, Vector3(wide * 1.06, knee - at.y, wide), turn, Faces.RUBBLE, 0.6, 0.9)
	var base := Vector3(at.x, knee, at.z)
	f.prism(base, Vector3(wide, top - knee - 14, wide * 0.94), turn, Faces.RUBBLE, Vector3.ZERO, 0.7, 0.9, 1.0)
	for y in [0.3, 0.62, 0.9]:
		var w := wide * lerpf(1.0, 0.7, y) + 1.4
		f.block(base + Vector3.UP * (top - knee - 14) * y, Vector3(w, 2.0, w * 0.94), turn, Faces.IRON, 0.8, 1.1)
	# The throat, banded, with a rail round the deck.
	f.block(Vector3(at.x, top - 15, at.z), Vector3(wide * 0.92, 2.4, wide * 0.86), turn, Faces.PLANKS, 0.6, 1.0)
	f.ring(Vector3(at.x, top - 13, at.z), wide * 0.27, wide * 0.24, 13, 12, Faces.BADBRICK, 0.8, 0.5, false)
	f.ring(Vector3(at.x, top - 5, at.z), wide * 0.28, wide * 0.28, 2, 12, Faces.IRON, 0.8, 1.0)
	f.ring(Vector3(at.x, top - 1.5, at.z), wide * 0.25, wide * 0.23, 2.6, 12, Faces.HOT, 1.0, 1.0, false)
	for i in 9:
		var p := Vector3(at.x, top - 13, at.z) + b * Vector3((i / 8.0 - 0.5) * wide * 0.88, 0, wide * 0.42)
		f.beam(p, p + Vector3.UP * 5, 0.9, Faces.IRON, 1.0)
	f.beam(Vector3(at.x, top - 8.2, at.z) + b * Vector3(-wide * 0.45, 0, wide * 0.42), Vector3(at.x, top - 8.2, at.z) + b * Vector3(wide * 0.45, 0, wide * 0.42), 0.9, Faces.IRON, 1.1)
	# The arch in the front face: deep, in rings of dark stone, with the hearth inside.
	var front := base + b * Vector3(0, 0, wide * 0.47 + 0.4)
	for r in [[0.31, Faces.FOOTING, 1.35], [0.24, Faces.IRON, 0.25], [0.19, Faces.HOT, 1.0]]:
		var last := Vector2.ZERO
		var w: float = wide * r[0]
		var push: Vector3 = b * Vector3(0, 0, {Faces.FOOTING: 0.0, Faces.IRON: 0.5, Faces.HOT: 1.0}[r[1]])
		for k in 9:
			var a := PI * k / 8.0
			var p := Vector2(cos(a) * w, 10.0 + sin(a) * w)
			if k:
				f.pane(front + push + b * Vector3(p.x, 0, 0), front + push + b * Vector3(last.x, 0, 0), front + push + b * Vector3(last.x, last.y, 0), front + push + b * Vector3(p.x, p.y, 0), base, r[1], f.grey(r[2]), f.grey(r[2]))
			last = p
	mouths.append([Vector3(at.x, top + 1, at.z), wide * 0.2, GREY, 0.9])
	hold(at.x, at.z, wide * 0.9)


## Hot-blast stoves: iron drums with round heads, tied by a walk.
func stoves() -> void:
	for k in 3:
		var x := 434.0 + k * 17
		var z := 316.0 - k * 5
		var g := low(x, z)
		var top := 136.0 + k * 5
		f.ring(Vector3(x, g, z), 7.6, 7.6, top - g, 10, Faces.RUST, 0.7, 1.15, false)
		f.ring(Vector3(x, top, z), 7.6, 5.4, 4, 10, Faces.RUST, 1.1, 1.25, false)
		f.ring(Vector3(x, top + 4, z), 5.4, 1.2, 2.6, 10, Faces.RUST, 1.25, 1.35)
		for y in [0.55, 0.75, 0.93]:
			f.ring(Vector3(x, lerpf(g, top, y), z), 8.1, 8.1, 1.6, 10, Faces.IRON, 0.8, 1.1)
		pipe(Vector3(x, top + 5, z), Vector3(x, top + 14, z), 1.5, Faces.IRON, 1.0)
	f.beam(Vector3(428, 131, 325), Vector3(476, 141, 315), 2.0, Faces.PLANKS, 0.9)
	hold(451, 311, 30)


## The ore ramp: carts go up a trestle to the furnace throat.
func incline() -> void:
	for r in [[Vector3(626, 100, 392), Vector3(520, 138, 344)], [Vector3(640, 104, 196), Vector3(724, 132, 212)]]:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var side := (b - a).cross(Vector3.UP).normalized() * 3.4
		for s in [-1, 1]:
			f.beam(a + side * s, b + side * s, 2.4, Faces.PLANKS, 0.8)
			f.beam(a + side * s + Vector3.UP * 5, b + side * s + Vector3.UP * 5, 0.9, Faces.PLANKS, 0.8)
		var many := 8
		for k in many + 1:
			var p := a.lerp(b, float(k) / many)
			var g := low(p.x, p.z)
			for s in [-1, 1]:
				f.beam(Vector3(p.x, g, p.z) + side * s * 1.5, p + side * s, 1.8, Faces.PLANKS, 0.75)
				f.beam(p + side * s, p + side * s + Vector3.UP * 5, 0.9, Faces.PLANKS, 0.8)
			if k < many:
				var q := a.lerp(b, (k + 1.0) / many)
				f.beam(p - Vector3.UP * 15 + side, q + side, 1.2, Faces.PLANKS, 0.7)
		for t in [0.22, 0.5, 0.78]:
			var p := a.lerp(b, t)
			f.block(p + Vector3.UP * 1.4, Vector3(7, 4.2, 5), -atan2((b - a).z, (b - a).x), Faces.RUST, 0.8, 1.1, Faces.SLAG)


## A timber gantry over the yard, with a ladle on its chain.
func crane() -> void:
	var a := Vector3(640, 0, 322)
	var b := Vector3(700, 0, 306)
	var top := 138.0
	for p in [a, b]:
		for s in [-1, 1]:
			f.beam(Vector3(p.x + s * 7, low(p.x, p.z), p.z), Vector3(p.x, top, p.z), 2.6, Faces.PLANKS, 0.85)
		f.beam(Vector3(p.x - 4, top - 26, p.z), Vector3(p.x + 4, top - 26, p.z), 1.6, Faces.PLANKS, 0.8)
	var from := Vector3(a.x - 16, top, a.z)
	var to := Vector3(b.x + 16, top, b.z)
	f.beam(from, to, 3.4, Faces.PLANKS, 0.95)
	f.beam(from.lerp(to, 0.2) + Vector3.UP * 9, from.lerp(to, 0.8) + Vector3.UP * 9, 1.4, Faces.IRON, 1.0)
	for t in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:
		f.beam(from.lerp(to, t), from.lerp(to, clampf(t, 0.2, 0.8)) + Vector3.UP * 9, 1.1, Faces.IRON, 1.0)
	var hang := from.lerp(to, 0.62)
	f.block(hang - Vector3.UP * 4, Vector3(9, 4, 6), 0, Faces.IRON, 0.8, 1.0)
	f.beam(hang, hang - Vector3.UP * 17, 0.9, Faces.IRON, 1.0)
	f.ring(hang - Vector3.UP * 26, 3.2, 4.8, 8, 8, Faces.RUST, 0.7, 1.0, false)
	f.ring(hang - Vector3.UP * 18.6, 4.4, 4.4, 1.4, 8, Faces.HOT, 1.0, 1.0)


func ducts() -> void:
	# Hot gas comes down from each throat to the stoves and the halls.
	run([Vector3(498, 150, 340), Vector3(486, 158, 338), Vector3(474, 146, 324), Vector3(468, 128, 312)], 3.4, false)
	run([Vector3(742, 144, 212), Vector3(728, 154, 214), Vector3(704, 142, 230), Vector3(690, 128, 244)], 3.4, false)
	# The long main that ties the halls to the great stacks.
	run([Vector3(470, 126, 334), Vector3(520, 126, 322), Vector3(552, 126, 318), Vector3(588, 126, 322)], 3.0)
	run([Vector3(600, 146, 262), Vector3(640, 150, 266), Vector3(664, 150, 258)], 3.0, false)
	run([Vector3(700, 128, 270), Vector3(736, 128, 244), Vector3(766, 122, 190), Vector3(768, 118, 136)], 2.8)
	# And one that leaves the quarter and feeds the workshops of the slums.
	run([Vector3(430, 124, 408), Vector3(388, 126, 432), Vector3(300, 124, 446), Vector3(214, 122, 452), Vector3(128, 120, 452), Vector3(122, 50, 451)], 2.6)


func quarter_heaps() -> void:
	for h in [[784, 40, 74, 150], [530, 130, 70, 176], [-530, 180, 66, 132]]:
		var at := hill.at(h[0], h[1]) - Vector3.UP * 10
		var y: float = h[3] - at.y
		if y > 20:
			f.ring(at, h[2], h[2] * 0.42, y * 0.7, 9, Faces.SLAG, 0.8, 1.1, false, Vector3(6, 0, 0))
			f.ring(at + Vector3(6, y * 0.7, 0), h[2] * 0.42, 5, y * 0.3, 9, Faces.SLAG, 1.0, 1.3, true, Vector3(-4, 0, 3))


## Small fires through the rest of the lower wards, fewer toward the left.
func workshops() -> void:
	for s in [[226, 440, 7, 148, GREY], [-296, 400, 9, 200, GREY], [-560, 262, 8, 164, GREY]]:
		brick(s[0], s[1], s[2], s[3], Vector3(rnd.randf_range(-5, 5), 0, 0), s[4], 0.0, 0.66)
		hold(s[0], s[1], 26)
	for s in [[300, 470, 2.6, 150], [104, 470, 2.4, 134], [-128, 446, 2.8, 158], [-410, 360, 2.6, 142]]:
		flue(s[0], s[1], s[2], s[3], STEAM)
