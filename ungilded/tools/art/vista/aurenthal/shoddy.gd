extends RefCounted
## The slums inside the wall. Nothing here is straight, nothing matches, and nothing is gilded.

const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const Hill := preload("res://tools/art/vista/aurenthal/hill.gd")
const WALL := Vector2(850, 560)
const HIGH := 80.0
## Roofs that carry washing lines.
var poor := []
## Chimney mouths: no stack leans on one.
var keep_off := []

var f: Faces
var hill: Hill
var rnd := RandomNumberGenerator.new()


func _init(faces: Faces, h: Hill, chimneys: Array) -> void:
	f = faces
	hill = h
	keep_off = chimneys
	rnd.seed = 77
	stacks()
	low_side()


func pick(from: Array) -> Variant:
	return from[rnd.randi() % from.size()]


## Left of the gate the skyline stays low, so that the eye goes up to the gold. Each heap: x, half its width, how far it
## stands over the battlements. No two are alike in height, width or distance from the next.
const HEAPS := [[214, 13, 25], [128, 17, 44], [84, 34, 26], [20, 12, 30], [-88, 15, 20], [-186, 27, 46], [-212, 10, 88], [-352, 48, 58], [-470, 22, 32], [-585, 55, 74]]
## Left of this angle the heaps rule.
const LEFT_FROM := 1.22

## The last kind of pipe set up. The next one differs.
var last_pipe := -1


## Behind the wall the poor build up, not out: leaning stacks of rooms that look over the battlements.
func stacks() -> void:
	# Two rows: one looks over the battlements, and a taller one leans up behind it.
	for row in [[0.86, 0.945, 4, 36, 0.016, 0.034], [0.76, 0.85, 34, 84, 0.022, 0.05]]:
		var a := -0.6
		var count := 0
		while a < PI + 0.6:
			count += 1
			var k := rnd.randf_range(row[0], row[1])
			var x := cos(a) * WALL.x * k
			var z := sin(a) * WALL.y * k
			if a > LEFT_FROM:
				break
			if hill.from_road(x, z) > 26 and keep_off.all(func(m: Array) -> bool: return absf(m[0].x - x) > 34 or absf(m[0].z - z) > 90 or m[0].z > z):
				var rim_y := maxf(0, hill.high(cos(a) * WALL.x, sin(a) * WALL.y))
				var extra := rnd.randf_range(14, 34) if count % 5 == 0 else 0.0
				stack(Vector3(x, hill.high(x, z) - 8, z), rim_y + HIGH + rnd.randf_range(row[2], row[3]) + extra)
			a += rnd.randf_range(row[4], row[5])


func low_side() -> void:
	for row in [[0.925, 0.95, 1.0], [0.84, 0.89, 0.8], [0.74, 0.8, 0.45]]:
		var a := LEFT_FROM
		while a < PI + 0.6:
			var k := rnd.randf_range(row[0], row[1])
			var x := cos(a) * WALL.x * k
			var z := sin(a) * WALL.y * k
			var lift := rnd.randf_range(-7, 19)
			var near := false
			for h in HEAPS:
				var off: float = absf(x - h[0]) / h[1]
				if off < 1.0:
					near = true
					lift = maxf(lift, h[2] * row[2] * (1.0 - off * off * 0.8) * rnd.randf_range(0.55, 1.05))
			var wide := rnd.randf_range(12, 24) if near else rnd.randf_range(16, 46)
			if hill.from_road(x, z) > 26 and keep_off.all(func(m: Array) -> bool: return absf(m[0].x - x) > 24 or absf(m[0].z - z) > 90 or m[0].z > z):
				var rim_y := maxf(0, hill.high(cos(a) * WALL.x, sin(a) * WALL.y))
				stack(Vector3(x, hill.high(x, z) - 8, z), rim_y + HIGH + lift, wide, true)
			# Close together in a heap; long gaps of smog and rock between.
			a += (wide * rnd.randf_range(0.5, 0.95) if near else wide * rnd.randf_range(0.7, 1.1) + (rnd.randf_range(18, 60) if rnd.randf() < 0.24 else 0.0)) / (WALL.x * k * maxf(sin(a), 0.45))


## Pipes on a low side roof: often none, and never the same sort twice running.
func odd_pipe(at: Vector3, size: Vector3) -> void:
	if rnd.randf() > 0.4:
		return
	var kind := (last_pipe + rnd.randi_range(1, 3)) % 4
	last_pipe = kind
	var foot := at + Vector3(rnd.randf_range(-0.38, 0.38) * size.x, -4, 0)
	match kind:
		0:
			f.beam(foot, foot + Vector3(rnd.randf_range(-1, 1), rnd.randf_range(7, 10), 0), 2.6, Faces.RUST, 0.8)
		1:
			var elbow := foot + Vector3(rnd.randf_range(-1, 1), rnd.randf_range(10, 14), 0)
			f.beam(foot, elbow, 2.0, Faces.RUST, 0.8)
			f.beam(elbow, elbow + Vector3(pick([-1, 1]) * rnd.randf_range(5, 8), 3, 0), 2.0, Faces.RUST, 0.85)
		2:
			f.beam(foot, foot + Vector3(rnd.randf_range(-3, 3), rnd.randf_range(20, 27), 0), 1.6, Faces.RUST, 0.75)
		3:
			f.ring(foot, 2.6, 2.2, 10, 6, Faces.BADBRICK, 0.7, 0.9)


func stack(at: Vector3, top: float, wide := 0.0, odd := false) -> void:
	var size := Vector3(rnd.randf_range(17, 30) if wide == 0.0 else wide, 0, rnd.randf_range(15, 22))
	var turn := rnd.randf_range(-0.3, 0.3)
	var lean := Vector3(rnd.randf_range(-0.09, 0.09), 0, rnd.randf_range(-0.05, 0.05))
	while at.y < top:
		var h := rnd.randf_range(9, 15)
		size.y = h
		var tone := rnd.randf_range(0.8, 1.15)
		f.prism(at, size, turn, pick([Faces.SHACK, Faces.SHACK, Faces.PLANKS, Faces.BADBRICK, Faces.TIN, Faces.SHACK]), lean * h, 1.0, 0.7 * tone, tone)
		if rnd.randf() < 0.4:
			hut(at + Vector3((size.x * 0.5 + 3) * pick([-1, 1]), 0, rnd.randf_range(0, 5)), rnd.randf_range(0.55, 0.85), turn, odd)
		at += lean * h + Vector3(rnd.randf_range(-3, 3), h, rnd.randf_range(-2, 2))
		size.x = clampf(size.x * rnd.randf_range(0.8, 1.16), 13, 30) if not odd else maxf(size.x * rnd.randf_range(0.78, 1.08), 10)
		size.z = clampf(size.z * rnd.randf_range(0.85, 1.12), 12, 22)
		turn += rnd.randf_range(-0.15, 0.15)
	poor.append(at - Vector3.UP * 20)
	f.shed(at, size, turn + PI * (rnd.randi() % 2), pick([Faces.TIN, Faces.THATCH, Faces.TIN, Faces.PLANKS]), rnd.randf_range(3, 8), 1.05)
	if odd:
		odd_pipe(at, size)
		return
	for k in rnd.randi_range(1, 2):
		var x := rnd.randf_range(-0.4, 0.4) * size.x
		f.beam(at + Vector3(x, -4, 0), at + Vector3(x + rnd.randf_range(-2, 2), rnd.randf_range(11, 24), 0), 2.0, Faces.RUST, 0.8)


func hut(at: Vector3, size: float, turn: float, odd := false) -> void:
	var s := Vector3(rnd.randf_range(9, 16), rnd.randf_range(9, 15), 10) * size
	turn += rnd.randf_range(-0.25, 0.25)
	var lean := Vector3(rnd.randf_range(-2.5, 2.5), 0, rnd.randf_range(-1.5, 1.5))
	var tone := rnd.randf_range(0.75, 1.1)
	f.prism(at, s, turn, Faces.SHACK, lean, rnd.randf_range(0.95, 1.12), 0.65 * tone, tone)
	f.shed(at + lean + Vector3.UP * s.y, s, turn + PI * (rnd.randi() % 2), pick([Faces.TIN, Faces.TIN, Faces.THATCH, Faces.PLANKS]), rnd.randf_range(2.5, 6), tone)
	if rnd.randf() < (0.12 if odd else 0.55):
		f.beam(at + Vector3(s.x * 0.3, s.y * 0.7, 0), at + lean + Vector3(s.x * 0.3 + 1, s.y + rnd.randf_range(10, 19), 0), 1.7, Faces.RUST, 0.8)


# ---------------------------------------------------------------- shacks

## Eight crooked piles of rooms.
static func shacks() -> Array:
	var made := []
	for k in 8:
		var g := Faces.new(60 + k)
		g.tile = 30.0
		var at := Vector3(0, -12, 0)
		var size := Vector3(g.rnd.randf_range(11, 16), 13, g.rnd.randf_range(9, 12))
		g.block(at, size, 0, Faces.RUBBLE, 0.45, 0.65)
		at.y = 0.5
		var turn := 0.0
		for floor in [2, 3, 2, 4, 3, 5, 2, 3][k]:
			size = Vector3(size.x * g.rnd.randf_range(0.82, 1.12), g.rnd.randf_range(7, 10), size.z * g.rnd.randf_range(0.86, 1.14))
			turn += g.rnd.randf_range(-0.16, 0.16)
			var lean := Vector3(g.rnd.randf_range(-1.6, 1.6), 0, g.rnd.randf_range(-1.2, 1.2))
			g.prism(at, size, turn, [Faces.SHACK, Faces.SHACK, Faces.PLANKS, Faces.BADBRICK, Faces.SHACK, Faces.TIN][g.rnd.randi() % 6], lean, 1.0, 0.5 + floor * 0.0 + at.y * 0.012, 0.8 + at.y * 0.012)
			at += lean + Vector3(g.rnd.randf_range(-2, 2), size.y, g.rnd.randf_range(-1.5, 1.5))
			if g.rnd.randf() < 0.45:
				# A lean-to stuck on the side.
				var s := Vector3(6, 5, 7)
				var side := at + Vector3((size.x * 0.5 + 2.5) * (1 if k % 2 else -1), -size.y, 1)
				g.prism(side, s, turn, Faces.PLANKS, Vector3.ZERO, 1.0, 0.6, 0.85)
				g.shed(side + Vector3.UP * 5, s, turn, Faces.TIN, 2.0)
				g.beam(side - Vector3.UP * 9, side, 1.2, Faces.PLANKS, 0.9)
		g.shed(at, size, turn + PI * (k % 2), [Faces.TIN, Faces.THATCH, Faces.TIN, Faces.PLANKS, Faces.TIN, Faces.SLUM_ROOF, Faces.THATCH, Faces.TIN][k], g.rnd.randf_range(2.5, 6.5), 1.05)
		if k in [1, 4, 6]:
			g.beam(at + Vector3(size.x * 0.3, -4, 0), at + Vector3(size.x * (0.2 + k * 0.05), 5 + k * 2, 0), 1.6, Faces.RUST, 0.75)
		made.append(g.done())
	return made


## Washing and rope walks from roof to roof.
func lines(spots: Array) -> void:
	var done := 0
	for i in 2600:
		if done > 150:
			return
		var a: Vector3 = spots[rnd.randi() % spots.size()] + Vector3.UP * rnd.randf_range(17, 27)
		var b: Vector3 = spots[rnd.randi() % spots.size()] + Vector3.UP * rnd.randf_range(17, 27)
		var far := a.distance_to(b)
		if far < 22 or far > 62 or absf(a.y - b.y) > 16 or absf(a.z - b.z) > far * 0.7:
			continue
		done += 1
		var walk := done % 6 == 0
		var last := a
		for k in 6:
			var t := (k + 1) / 6.0
			var p := a.lerp(b, t) - Vector3.UP * sin(t * PI) * far * 0.12
			f.beam(last, p, 2.4 if walk else 0.8, Faces.PLANKS, 1.0)
			if not walk and rnd.randf() < 0.75:
				var wide := (p - last) * 0.72
				var drop := Vector3.UP * rnd.randf_range(3.5, 7)
				var dye: Color = pick([Color(1.1, 1.05, 0.95), Color(0.85, 0.5, 0.4), Color(0.6, 0.66, 0.72), Color(1.0, 0.82, 0.5), Color(0.75, 0.72, 0.66)])
				f.pane(last - drop, last + wide - drop * 0.9, last + wide, last, a - Vector3(0, 0, 99), Faces.CLOTH, dye * 0.75, dye)
			last = p
