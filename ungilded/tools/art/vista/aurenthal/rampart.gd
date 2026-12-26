extends RefCounted
## The city wall. One authority built it and keeps it up: dressed stone in even courses, a sloped foot, round towers of one
## design at even gaps, a walkway behind plain battlements, and a big shut gate. Foundry soot runs down it.

const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const Hill := preload("res://tools/art/vista/aurenthal/hill.gd")
const City := preload("res://tools/art/vista/aurenthal/city.gd")
const WALL := Vector2(850, 560)
const HIGH := 80.0
## Half the wall's thickness at the walkway.
const THICK := 9.0
const S := Faces.ASHLAR

var f: Faces
var hill: Hill
var rnd := RandomNumberGenerator.new()


func _init(faces: Faces, h: Hill) -> void:
	f = faces
	hill = h
	f.tile = 44.0
	rnd.seed = 5
	var reach := 0.115
	for way in [-1, 1]:
		var a: float = City.GATE + way * 0.092
		while a > -0.7 and a < PI + 0.7:
			bay(a, a + way * reach)
			a += way * reach
			tower(spot(a, 7.0), 20.0, HIGH + 27.0)
	gate()
	f.tile = 48.0


func out_of(a: float) -> Vector3:
	return Vector3(cos(a) / WALL.x, 0, sin(a) / WALL.y).normalized()


func spot(a: float, off: float) -> Vector3:
	var p := Vector3(cos(a) * WALL.x, 0, sin(a) * WALL.y)
	return p + out_of(a) * off + Vector3.UP * maxf(0, hill.high(p.x, p.z))


## One length between two towers. Its top is level.
func bay(a: float, b: float) -> void:
	var parts := 5
	var top := HIGH
	var low := 999.0
	for i in parts + 1:
		var y := spot(lerpf(a, b, float(i) / parts), 0).y
		top = maxf(top, y + HIGH)
		low = minf(low, y)
	top = roundf(top / 6.0) * 6.0
	for i in parts:
		var p := lerpf(a, b, float(i) / parts)
		var q := lerpf(a, b, (i + 1.0) / parts)
		var at := func(t: float, off: float, y: float) -> Vector3:
			var g := spot(t, off)
			return Vector3(g.x, y, g.z)
		var inside: Vector3 = at.call((p + q) * 0.5, -200.0, top * 0.5)
		# Sloped foot, face, the string course under the parapet, the parapet.
		for r in [[low - 16, THICK + 19, low + 30, THICK + 3, 0.72, 0.95], [low + 30, THICK + 3, top - 3.4, THICK, 0.95, 1.12], [top - 3.4, THICK, top - 1.6, THICK + 2, 0.5, 0.55], [top - 1.6, THICK + 2, top + 3, THICK + 2, 1.15, 1.25],
				[low + 30, THICK + 4, low + 31.6, THICK + 4, 1.35, 1.35], [low + 28.6, THICK + 3.6, low + 30, THICK + 4, 0.5, 0.5], [low + 55, THICK + 2.6, low + 56.2, THICK + 2.6, 1.3, 1.3]]:
			f.pane(at.call(p, r[1], r[0]), at.call(q, r[1], r[0]), at.call(q, r[3], r[2]), at.call(p, r[3], r[2]), inside, S, f.grey(r[4]), f.grey(r[5]), i * 0.5)
		f.pane(at.call(p, THICK, top), at.call(q, THICK, top), at.call(q, -THICK, top), at.call(p, -THICK, top), inside - Vector3.UP * 300, S, f.grey(1.0), f.grey(1.0))
		f.pane(at.call(p, -THICK, low - 16), at.call(q, -THICK, low - 16), at.call(q, -THICK, top), at.call(p, -THICK, top), at.call((p + q) * 0.5, 50, top * 0.5), S, f.grey(0.6), f.grey(0.8))
		for k in 4:
			var t := lerpf(p, q, (k + 0.5) / 4.0)
			var o := out_of(t)
			f.block(at.call(t, THICK + 1.0, top + 3), Vector3(2.7, 3.4, 2), atan2(o.x, o.z), S, 1.1, 1.3)


func tower(at: Vector3, r: float, tall: float) -> void:
	var sides := 14
	at.y -= 16
	tall += 16
	f.ring(at, r * 1.45, r * 1.06, 50, sides, S, 0.72, 0.95, false)
	f.ring(at + Vector3.UP * 50, r * 1.06, r, tall - 62, sides, S, 0.95, 1.12, false)
	f.ring(at + Vector3.UP * (tall - 12), r, r * 1.16, 5, sides, S, 0.5, 0.55, false)
	f.ring(at + Vector3.UP * (tall - 7), r * 1.16, r * 1.16, 9, sides, S, 1.12, 1.22)
	var teeth := roundi(r * 1.16 * TAU / 6.4)
	for k in teeth:
		var d := Vector3(cos(TAU * k / teeth), 0, sin(TAU * k / teeth))
		f.block(at + d * r * 1.1 + Vector3.UP * (tall + 2), Vector3(3.2, 3.8, 2), atan2(d.x, d.z), S, 1.1, 1.3)
	# Arrow slits, one above the other.
	for y in [0.42, 0.6, 0.78]:
		for a in [0.9, 1.75, 2.6]:
			var d := Vector3(cos(a), 0, sin(a))
			f.block(at + d * r * 1.01 + Vector3.UP * tall * y, Vector3(1.0, 4.4, 1.2), atan2(d.x, d.z), Faces.IRON, 0.2, 0.2)


## Two great drums, the block between them, and a round arch closed by its portcullis.
func gate() -> void:
	var p := spot(City.GATE, 0)
	var out := out_of(City.GATE)
	var side := Vector3(out.z, 0, -out.x)
	var turn := atan2(out.x, out.z)
	for k in [-1, 1]:
		tower(p + side * k * 60.0 + out * 14.0, 31.0, HIGH + 62.0)
	var top := HIGH + 34.0
	f.block(p - Vector3.UP * 16, Vector3(92, top + 16, 46), turn, S, 0.8, 1.1)
	var front := p + out * 23.4
	f.block(p + Vector3.UP * (top - 2) , Vector3(94, 9, 52), turn, S, 1.12, 1.22)
	f.block(p + Vector3.UP * (top - 7), Vector3(93, 5, 49), turn, S, 0.5, 0.55)
	for k in 14:
		f.block(p + side * (k - 6.5) * 6.6 + out * 24.6 + Vector3.UP * (top + 7), Vector3(3.3, 3.8, 2), turn, S, 1.1, 1.3)
	# The arch: portcullis set back in the dark, then a ring of long stones.
	var r := 20.0
	var spring := 42.0
	var back := p - out * 40
	var c := front + Vector3.UP * spring + out * 0.6
	f.tile = 30.0
	f.pane(front + out * 0.6 - side * r - Vector3.UP * 10, front + out * 0.6 + side * r - Vector3.UP * 10, c + side * r, c - side * r, back, Faces.IRON, f.grey(1.0), f.grey(0.7))
	for k in 10:
		var a0 := PI * k / 10.0
		var a1 := PI * (k + 1) / 10.0
		var d0 := side * cos(a0) + Vector3.UP * sin(a0)
		var d1 := side * cos(a1) + Vector3.UP * sin(a1)
		f.pane(c, c, c + d1 * r, c + d0 * r, back, Faces.IRON, f.grey(0.7), f.grey(0.35))
		var tone := 1.35 if k % 2 else 1.15
		f.pane(c + d0 * r + out * 2, c + d1 * r + out * 2, c + d1 * (r + 9) + out * 2, c + d0 * (r + 9) + out * 2, back, S, f.grey(tone), f.grey(tone))
		f.pane(c + d0 * r, c + d1 * r, c + d1 * r + out * 2, c + d0 * r + out * 2, c + (d0 + d1) * r * 3, S, f.grey(0.4), f.grey(0.5))
	# Bars that show from the plain.
	for k in 7:
		var x := (k - 3) * 5.6
		var y := spring + sqrt(maxf(0.0, r * r - x * x))
		f.block(front + side * x + out * 1.2 - Vector3.UP * 8, Vector3(1.3, y + 8, 0.8), turn, Faces.IRON, 2.2, 1.6)
	for y in [8, 19, 30, 41, 52]:
		var w := r if y < spring else sqrt(r * r - pow(y - spring, 2))
		f.block(front + out * 1.3 + Vector3.UP * y, Vector3(w * 2, 1.3, 0.8), turn, Faces.IRON, 2.2, 2.0)
	for k in [-1, 1]:
		f.block(front + side * k * (r + 4.5) + out * 0.8 - Vector3.UP * 12, Vector3(9, spring + 12, 3.4), turn, S, 0.95, 1.3)
	# The city's banners, whole and hung straight, dulled by smoke.
	f.tile = 54.0
	for k in [-1, 1]:
		var q: Vector3 = p + side * k * 60.0 + out * 47.5
		f.pane(q - side * 7.5 + Vector3.UP * 52, q + side * 7.5 + Vector3.UP * 52, q + side * 7.5 + Vector3.UP * 118, q - side * 7.5 + Vector3.UP * 118, p, Faces.CLOTH, Color(0.5, 0.21, 0.17), Color(0.74, 0.32, 0.25))
		f.block(q + Vector3.UP * 118, Vector3(18, 2, 2), turn, Faces.IRON, 1.2, 1.4)
