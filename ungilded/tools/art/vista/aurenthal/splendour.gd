extends RefCounted
## What the money bought: walls the height of a church that hold up the high town, a great stair, temples on their own crags
## joined to it by tall bridges, domes and hanging gardens.

const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const Hill := preload("res://tools/art/vista/aurenthal/hill.gd")
## Heights of the foot and the top of the cliff that divides the city.
const FOOT := 344.0
const TOP := 402.0

var f: Faces
var hill: Hill
## Places no house may stand on: x, z, radius.
var clear := []


func _init(faces: Faces, h: Hill) -> void:
	f = faces
	hill = h
	f.tile = 48.0
	face()
	stair()
	for c in Hill.CRAGS:
		temple(c)
	domes()
	gardens()


## Where the slope first reaches this height, coming from the plain.
func brow(x: float, target: float) -> Vector3:
	var z := 420.0
	while z > -120 and hill.high(x, z) < target:
		z -= 3
	return Vector3(x, target, z)


## The cliff that parts rich from poor. Bare rock shows where it stands by itself; huge plain walls hold the rest of it, each
## with buttresses that run the whole height, and the high town builds to the edge.
func face() -> void:
	for w in [[-318, -196, 26], [-30, 48, 16], [176, 220, 2], [220, 264, -20], [286, 338, -40]]:
		var last := Vector3.ZERO
		var count: int = roundi((w[1] - w[0]) / 13.0)
		var top: float = TOP + w[2]
		for i in count + 1:
			var x := lerpf(w[0], w[1], float(i) / count)
			var p := brow(x, FOOT + 6)
			if i > 0:
				p.z = clampf(p.z, last.z - 9, last.z + 9)
			p.y = minf(hill.high(p.x, p.z + 8), FOOT) - 26
			if i > 0:
				var m := (p + last) * 0.5 - Vector3(0, 0, 80)
				var back := Vector3(0, 0, -9)
				var a1 := Vector3(last.x, top, last.z) + back
				var b1 := Vector3(p.x, top, p.z) + back
				f.pane(last, p, b1, a1, m, Faces.FOOTING, f.grey(0.62), f.grey(1.2), i * 0.27)
				f.pane(a1, b1, b1 - Vector3(0, 0, 46), a1 - Vector3(0, 0, 46), m - Vector3.UP * 400, Faces.FOOTING, f.grey(1.2), f.grey(1.2))
				f.pane(a1 + Vector3(0, -3, 2.5), b1 + Vector3(0, -3, 2.5), b1 + Vector3(0, 6, 2.5), a1 + Vector3(0, 6, 2.5), m, Faces.FOOTING, f.grey(1.45), f.grey(1.6))
			if i == 0 or i == count:
				# The ends turn back into the rock.
				var end := Vector3(p.x, top, p.z - 9)
				f.pane(p, p - Vector3(0, 0, 90), end - Vector3(0, 0, 90), end, Vector3((w[0] + w[1]) * 0.5, top, p.z), Faces.FOOTING, f.grey(0.55), f.grey(0.95))
			if i % 3 == 0:
				var tall := top - p.y
				f.prism(p + Vector3(0, 0, 6), Vector3(10, tall * 0.55, 26), 0, Faces.FOOTING, Vector3(0, 0, -5), 0.86, 0.6, 1.05)
				f.prism(p + Vector3(0, tall * 0.55, 1), Vector3(8.4, tall * 0.38, 18), 0, Faces.FOOTING, Vector3(0, 0, -6), 0.8, 0.95, 1.3)
			last = p
		# Great houses stand on the edge, shoulder to shoulder.
		var x: float = w[0] + 12
		while x < w[1] - 8:
			var wide := f.rnd.randf_range(18, 28)
			var z := brow(x, FOOT + 6).z - 36
			f.home(Vector3(x, top - 6, z), Vector3(wide, f.rnd.randf_range(28, 46), 22), 0, Faces.MARBLE, Faces.GOLD_ROOF, 12, 4)
			if f.rnd.randf() < 0.4:
				f.tower(Vector3(x + wide * 0.5, top - 8, z + 4), 5, f.rnd.randf_range(62, 86), Faces.MARBLE, Faces.GOLD_ROOF, 4.2, 8)
			clear.append([x, z, 20])
			x += wide + f.rnd.randf_range(1, 6)


## The great stair: flights of pale steps between landings, from the foot of the cliff to the palace door.
func stair() -> void:
	var a := brow(-112, FOOT - 2) + Vector3(0, 0, 58)
	var b := Vector3(-128, hill.high(-128, -40) + 8, -40)
	a.y = hill.high(a.x, a.z) + 2
	var flights := 5
	var each := 7
	var wide := 36.0
	for k in flights:
		var p := a.lerp(b, float(k) / flights)
		var q := a.lerp(b, (k + 0.74) / flights)
		q.y = a.lerp(b, (k + 1.0) / flights).y
		for i in each:
			var s := p.lerp(q, (i + 0.5) / each)
			var y := lerpf(p.y, q.y, (i + 1.0) / each)
			var low := minf(hill.high(s.x, s.z), y - 6) - 16
			# The riser is in shade and the tread catches the light.
			f.block(Vector3(s.x, low, s.z), Vector3(wide, y - 1.6 - low, absf(p.z - q.z) / each + 1), 0, Faces.FOOTING, 0.8, 0.95)
			f.block(Vector3(s.x, y - 1.6, s.z), Vector3(wide, 1.6, absf(p.z - q.z) / each + 2.4), 0, Faces.ROAD, 1.7, 1.8)
		var n := a.lerp(b, (k + 0.87) / flights)
		var ground := minf(hill.high(n.x, n.z), q.y - 6) - 16
		f.block(Vector3(n.x, ground, n.z), Vector3(wide * 1.55, q.y - ground, absf(b.z - a.z) / flights * 0.3), 0, Faces.FOOTING, 0.7, 1.35)
		for e in [-1, 1]:
			f.block(Vector3(n.x + e * wide * 0.72, q.y, n.z + 3), Vector3(6, 15, 7), 0, Faces.FOOTING, 1.1, 1.5)
			f.ring(Vector3(n.x + e * wide * 0.72, q.y + 15, n.z + 3), 3, 0, 9, 4, Faces.GOLD, 0.9, 1.1, false)
			f.prism(Vector3((p.x + q.x) * 0.5 + e * wide * 0.54, p.y - 24, (p.z + q.z) * 0.5), Vector3(4, q.y - p.y + 26, absf(p.z - q.z)), 0, Faces.FOOTING, Vector3.ZERO, 1.0, 0.7, 1.3)
		clear.append([p.x, p.z, 34])
		clear.append([q.x, q.z, 34])
	clear.append([a.x, a.z + 22, 32])


## A temple on its own crag, tied to the palace by a bridge on tall arches.
func temple(c: Array) -> void:
	var at := Vector3(c[0], c[2] - 14, c[1])
	var r: float = c[3]
	f.ring(at - Vector3.UP * 34, r * 1.5, r * 1.35, 46, 12, Faces.FOOTING, 0.7, 1.1)
	f.ring(at + Vector3.UP * 12, r * 1.42, r * 1.42, 5, 12, Faces.GOLD, 0.9, 1.1)
	f.ring(at + Vector3.UP * 17, r * 1.05, r, r * 1.5, 12, Faces.MARBLE, 0.8, 1.05)
	for i in 12:
		var d := Vector3(cos(TAU * i / 12), 0, sin(TAU * i / 12)) * r * 1.28
		f.ring(at + d + Vector3.UP * 17, 2.7, 2.4, r * 1.3, 6, Faces.MARBLE, 0.9, 1.2)
	f.ring(at + Vector3.UP * (17 + r * 1.3), r * 1.42, r * 1.36, 7, 12, Faces.GOLD, 0.95, 1.15)
	f.dome(at + Vector3.UP * (24 + r * 1.4), r * 1.1, r * 1.25, Faces.GOLD_ROOF)
	f.ring(at + Vector3.UP * (24 + r * 2.9), r * 0.13, 0, r * 1.5, 6, Faces.GOLD, 1.0, 1.25, false)
	var end := Vector3(c[4], c[2], c[5])
	var foot := func(p: Vector3) -> float: return hill.high(p.x, p.z)
	f.bridge(Vector3(at.x, c[2], at.z) + (end - Vector3(at.x, c[2], at.z)).normalized() * r * 1.2, end, 14, 46, Faces.FOOTING, foot, [], 1.75)


func domes() -> void:
	for d in [[150, -44, 25], [262, -20, 21], [-24, -96, 30], [372, 4, 17], [-352, -92, 19]]:
		var r: float = d[2]
		var s := hill.span(d[0], d[1], r)
		var at := Vector3(d[0], s.x - 8, d[1])
		var deep := s.y - s.x + 14
		f.ring(at, r * 1.3, r * 1.24, deep, 12, Faces.FOOTING, 0.7, 1.05)
		f.ring(at + Vector3.UP * deep, r * 1.02, r, r * 1.5, 12, Faces.MARBLE, 0.85, 1.05)
		f.ring(at + Vector3.UP * (deep + r * 1.5), r * 1.12, r * 1.1, 5, 12, Faces.GOLD, 0.95, 1.15)
		f.dome(at + Vector3.UP * (deep + r * 1.5 + 5), r * 1.04, r * 1.2, Faces.GOLD_ROOF)


## Terraces that hang off the palace rock, dripping green.
func gardens() -> void:
	for g in [[-292, -50, 44, 0], [-244, -22, 40, 14], [-186, 0, 46, -12], [-20, -34, 44, 8], [42, -18, 40, -6], [96, -8, 38, 4]]:
		var s := hill.span(g[0], g[1], 14)
		var y: float = s.y + 6 + g[3]
		f.block(Vector3(g[0], s.x - 12, g[1]), Vector3(g[2], y - s.x + 12, 22), 0, Faces.ARCADE, 0.95, 1.4, Faces.GARDEN)
		f.block(Vector3(g[0], y, g[1] + 10.5), Vector3(g[2] + 2, 5, 3), 0, Faces.GOLD, 0.95, 1.15)
		for k in 7:
			var x: float = g[0] + (k / 6.0 - 0.5) * g[2] * 0.9
			var h := f.rnd.randf_range(9, 26)
			f.pane(Vector3(x - 1.4, y - h, g[1] + 12.4), Vector3(x + 1.6, y - h, g[1] + 12.4), Vector3(x + 3.4, y + 3, g[1] + 12.4), Vector3(x - 3.2, y + 3, g[1] + 12.4), Vector3(x, y, g[1] - 30), Faces.GARDEN, f.grey(0.8), f.grey(1.15))
			if k % 2 == 0:
				f.ring(Vector3(x, y, g[1] + 2), 3.6, 0.6, f.rnd.randf_range(13, 22), 6, Faces.GARDEN, 0.7, 1.1)
