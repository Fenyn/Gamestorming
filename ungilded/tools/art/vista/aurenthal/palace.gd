extends RefCounted
## The empty palace. Nothing stands on a level: every hall and tower has its own feet in the crag, and the lower halls step
## down the ridge to the high town. The great tower has broken, and no one has mended it.

const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const Hill := preload("res://tools/art/vista/aurenthal/hill.gd")
const FOOTPRINT := [[-200, -120, 74], [-280, -125, 50], [-130, -100, 50], [-74, -100, 38], [-228, -66, 36]]

## x, z, size along, size across, floor, wall height, roof rise, turn. The floors fall away to the south.
const HALLS := [
	[-205, -128, 150, 62, 452, 66, 34, 0.04], [-300, -128, 62, 50, 402, 58, 26, -0.1], [-232, -70, 66, 40, 398, 62, 26, 0.12],
	[-116, -100, 78, 52, 408, 54, 26, -0.12], [-150, -52, 58, 36, 366, 58, 22, 0.05], [-50, -98, 66, 44, 376, 44, 22, -0.2], [8, -86, 46, 36, 352, 36, 18, -0.25],
]
## x, z, radius, height over the rock, cap: 1 gold, 0 bare, -1 a ruin.
const TOWERS := [
	[-176, -150, 33, 296, 1], [-286, -140, 37, 262, -1], [-122, -128, 21, 236, 1], [-338, -128, 17, 160, 1], [-238, -100, 18, 214, 1],
	[-76, -112, 15, 130, 1], [-176, -72, 14, 120, 0], [-98, -62, 12, 96, 1], [-24, -110, 12, 92, 1], [-268, -48, 13, 104, 1], [24, -72, 9, 64, 1], [-206, -34, 11, 70, 0],
]
## Where the plan is centred, and how much smaller than drawn it is built.
const HEART := Vector2(-200, -125)
const SCALE := 0.94


func _init(f: Faces, hill: Hill) -> void:
	f.tile = 52.0
	for h in HALLS:
		hall(f, hill, h)
	for t in TOWERS:
		tower(f, hill, t)
	var broken_at := HEART + (Vector2(-286, -140) - HEART) * SCALE
	scaffold(f, Vector3(broken_at.x, hill.high(broken_at.x, broken_at.y) + 160, broken_at.y + 34))
	curtain(f, hill)
	# The north side: buttresses set back one above another, and crag between them.
	for b in [[-352, -108, 26, 150], [-344, -78, 20, 96], [-372, -128, 24, 104], [-322, -58, 18, 62], [-388, -98, 20, 52]]:
		var low := hill.span(b[0], b[1], 12).x - 12
		var h: float = hill.high(-318, -112) - low + b[3] - 40
		f.prism(Vector3(b[0], low, b[1]), Vector3(b[2], h * 0.6, 26), 0.2, Faces.FOOTING, Vector3(7, 0, -4), 0.86, 0.6, 1.0)
		f.prism(Vector3(b[0] + 7, low + h * 0.6, b[1] - 4), Vector3(b[2] * 0.7, h * 0.4, 18), 0.2, Faces.PEELED, Vector3(5, 0, -3), 0.8, 0.8, 1.05)
		f.ring(Vector3(b[0] + 12, low + h, b[1] - 7), 4.5, 0, 24, 4, Faces.GOLD, 1.0, 1.2, false)
	for c in [[-392, -84, 34, 78], [-366, -56, 26, 60], [-410, -116, 30, 66]]:
		var low := hill.span(c[0], c[1], 20).x - 20
		f.ring(Vector3(c[0], low, c[1]), c[2], c[2] * 0.3, c[3] + 20, 6, Faces.CRAG, 0.85, 1.35, true, Vector3(9, 0, -8), c[0])
	f.tile = 48.0


func hall(f: Faces, hill: Hill, h: Array) -> void:
	var spot := HEART + (Vector2(h[0], h[1]) - HEART) * SCALE
	var size := Vector3(h[2], h[5], h[3]) * SCALE
	var rock := hill.span(spot.x, spot.y, maxf(size.x, size.z) * 0.4)
	var at := Vector3(spot.x, lerpf(rock.x, rock.y, 0.8) + 3, spot.y)
	var b := Basis(Vector3.UP, h[7])
	var low := hill.span(at.x, at.z, maxf(size.x, size.z) * 0.55).x - 10
	f.block(Vector3(at.x, low, at.z), Vector3(size.x + 5, at.y - low, size.z + 5), h[7], Faces.FOOTING, 0.7, 1.05)
	f.block(at, Vector3(size.x, size.y * 0.42, size.z), h[7], Faces.PEELED, 0.85, 1.0)
	f.home(at + Vector3.UP * size.y * 0.42, Vector3(size.x, size.y * 0.58, size.z), h[7], Faces.MARBLE, Faces.GOLD_ROOF, h[6], 6.0)
	# Buttresses run from the rock up the front, each as deep as the ground there asks.
	var many := maxi(2, int(size.x / 19.0))
	for k in many + 1:
		var p := at + b * Vector3((float(k) / many - 0.5) * size.x, 0, size.z * 0.5 + 5)
		var foot := hill.high(p.x, p.z + 8) - 8
		f.block(Vector3(p.x, foot, p.z + 5), Vector3(6.5, maxf(8, at.y - foot - 6), 16), h[7], Faces.FOOTING, 0.6, 1.0)
		f.block(Vector3(p.x, foot, p.z), Vector3(5.5, maxf(8, at.y + size.y * 0.62 - foot), 9), h[7], Faces.FOOTING, 0.65, 1.2)
		if k % 2 == 0:
			f.ring(Vector3(p.x, at.y + size.y * 0.62, p.z), 3.4, 0, 20, 4, Faces.GOLD, 0.8, 1.05, false)


func tower(f: Faces, hill: Hill, t: Array) -> void:
	var r: float = t[2] * SCALE
	var spot := HEART + (Vector2(t[0], t[1]) - HEART) * SCALE
	var rock := hill.span(spot.x, spot.y, r * 1.2)
	var low := rock.x - 10
	var at := Vector3(spot.x, low, spot.y)
	var tall: float = lerpf(rock.x, rock.y, 0.7) + t[3] * SCALE - low
	f.ring(at, r * 1.4, r * 1.08, tall * 0.34, 10, Faces.FOOTING, 0.65, 1.0, false)
	f.ring(at + Vector3.UP * tall * 0.34, r * 1.08, r, tall * 0.26, 10, Faces.PEELED, 0.85, 1.0, false)
	f.ring(at + Vector3.UP * tall * 0.34, r * 1.2, r * 1.16, 5, 10, Faces.FOOTING, 1.0, 1.2)
	if t[4] < 0:
		broken(f, at + Vector3.UP * tall * 0.6, r, tall * 0.4)
		return
	f.ring(at + Vector3.UP * tall * 0.6, r, r * 0.93, tall * 0.4, 10, Faces.MARBLE, 0.92, 1.08, false)
	var top := at + Vector3.UP * tall
	f.ring(top - Vector3.UP * 8, r * 0.95, r * 1.2, 8, 10, Faces.FOOTING, 0.7, 1.0, false)
	f.ring(top, r * 1.2, r * 1.2, r * 0.36, 10, Faces.GOLD if t[4] else Faces.FOOTING, 0.8, 1.05)
	if t[4] == 0:
		# The cap is gone; its ribs still stand.
		for k in 6:
			var d := Vector3(cos(TAU * k / 6), 0, sin(TAU * k / 6))
			f.ring(top + d * r, r * 0.12, r * 0.08, r * (2.6 if k % 3 else 1.3), 4, Faces.IRON, 1.0, 1.2, true, -d * r * (0.7 if k % 3 else 0.25))
		return
	f.ring(top + Vector3.UP * r * 0.36, r * 1.1, r * 0.5, r * 1.5, 10, Faces.GOLD_ROOF, 0.7, 0.95, false)
	f.ring(top + Vector3.UP * r * 1.86, r * 0.5, 0, r * 2.3, 10, Faces.GOLD, 0.95, 1.15, false)


## The great tower snapped: a torn edge that climbs to one side, floors open to the sky.
func broken(f: Faces, at: Vector3, r: float, tall: float) -> void:
	var sides := 14
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a), 0, sin(a)) * r
		var d1 := Vector3(cos(b), 0, sin(b)) * r
		var h0 := tall * (0.6 - 0.3 * cos(a + 0.5) + f.rnd.randf_range(-0.13, 0.1))
		var h1 := tall * (0.6 - 0.3 * cos(b + 0.5) + f.rnd.randf_range(-0.13, 0.1))
		f.pane(at + d0, at + d1, at + d1 + Vector3.UP * h1, at + d0 + Vector3.UP * h0, at, Faces.PEELED if i % 3 == 0 else Faces.PALACE, f.grey(0.8), f.grey(1.0))
		f.pane(at + d0 + Vector3.UP * h0, at + d1 + Vector3.UP * h1, at + d1 * 0.78 + Vector3.UP * h1, at + d0 * 0.78 + Vector3.UP * h0, at, Faces.STATUE, f.grey(1.05), f.grey(1.05))
		f.pane(at + d0 * 0.86, at + d1 * 0.86, at + d1 * 0.86 + Vector3.UP * h1, at + d0 * 0.86 + Vector3.UP * h0, at + (d0 + d1) * 2, Faces.FOOTING, f.grey(0.35), f.grey(0.55))
	for k in 3:
		f.ring(at + Vector3.UP * tall * (0.12 + 0.2 * k), r * 0.86, r * 0.86, 2, 10, Faces.FOOTING, 0.4, 0.5)


## Old scaffolding, climbing one side of the break.
func scaffold(f: Faces, at: Vector3) -> void:
	for x in 4:
		f.block(at + Vector3(x * 11 - 18, -110, 0), Vector3(1.6, 132 + (x % 2) * 22, 1.6), 0, Faces.SLUM_ROOF, 1.2, 1.3)
	for y in 7:
		f.block(at + Vector3(-2, -104 + y * 20, 0), Vector3(44 - (y / 5) * 12, 1.5, 5), 0, Faces.SLUM_WALL, 1.0, 1.2)


## The palace's outer wall steps down the crag and runs into the high town.
func curtain(f: Faces, hill: Hill) -> void:
	var line := [Vector2(-372, -112), Vector2(-338, -62), Vector2(-290, -14), Vector2(-226, 8), Vector2(-160, -2), Vector2(-104, -18), Vector2(-52, -34), Vector2(10, -36), Vector2(56, -58)]
	for i in line.size():
		line[i] = HEART + (line[i] - HEART) * SCALE
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		for k in 2:
			var p := a.lerp(b, k * 0.5)
			var q := a.lerp(b, k * 0.5 + 0.5)
			var m := (p + q) * 0.5
			var low := minf(hill.high(p.x, p.y), hill.high(q.x, q.y))
			var top := maxf(hill.high(p.x, p.y), hill.high(q.x, q.y)) + 25
			f.block(Vector3(m.x, low - 14, m.y), Vector3(p.distance_to(q) + 1.5, top - low + 14, 7), -(q - p).angle(), Faces.FOOTING, 0.7, 1.15)
			for t in 3:
				var n := p.lerp(q, (t + 0.5) / 3)
				f.block(Vector3(n.x, top, n.y), Vector3(4.5, 5, 8), -(q - p).angle(), Faces.FOOTING, 1.1, 1.25)
		var low := hill.high(a.x, a.y)
		f.tower(Vector3(a.x, low - 16, a.y), 9.5, 62, Faces.FOOTING, Faces.GOLD_ROOF if i % 3 == 1 else -1, 3.0, 8, 1.15)
