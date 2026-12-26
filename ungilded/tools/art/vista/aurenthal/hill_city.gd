extends RefCounted
## Aurenthal on its hill. hill.gd is the ground, palace.gd the summit; here are the wall, the wards and the works.
## +Z faces the ridge, +X is south, the plain is 0.

const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const Hill := preload("res://tools/art/vista/aurenthal/hill.gd")
const Palace := preload("res://tools/art/vista/aurenthal/palace.gd")
const City := preload("res://tools/art/vista/aurenthal/city.gd")
const WALL := Vector2(850, 560)
const Shoddy := preload("res://tools/art/vista/aurenthal/shoddy.gd")
const Rampart := preload("res://tools/art/vista/aurenthal/rampart.gd")
const Foundry := preload("res://tools/art/vista/aurenthal/foundry.gd")
const Splendour := preload("res://tools/art/vista/aurenthal/splendour.gd")

var sun := Vector3(0.76, 0.52, 0.34).normalized()
var hill := Hill.new()
var rnd := RandomNumberGenerator.new()
var mouths := []
var body: ArrayMesh
var crowds := []
## Round places no house may stand on: x, z, radius.
var taken := []
## Where shacks stand, for the washing lines.
var poor := []


func _init(bare := false) -> void:
	rnd.seed = 21
	var f := Faces.new(3)
	f.sun_at = open_sky
	if not bare:
		taken = Palace.FOOTPRINT.duplicate()
		landmarks(f)
		var works := Foundry.new(f, hill)
		mouths = works.mouths
		taken.append_array(works.taken)
		Rampart.new(f, hill)
		var cheap := Shoddy.new(f, hill, mouths)
		road(f)
		inner_gates(f)
		spires(f)
		Palace.new(f, hill)
		taken.append_array(Splendour.new(f, hill).clear)
		houses()
		cheap.lines(poor + cheap.poor + cheap.poor + cheap.poor)
		aqueduct(f)
	ground(f, bare)
	body = f.done()
	var many := 0
	for c in crowds:
		many += c[1].instance_count
	print("city: %d triangles in the body, %d houses and trees" % [f.tris, many])


func open_sky(p: Vector3) -> float:
	for i in range(1, 14):
		var q := p + sun * i * 30.0
		if q.y < hill.high(q.x, q.z):
			return 0.0
	return 1.0


# ---------------------------------------------------------------- ground

func ground(f: Faces, bare: bool) -> void:
	patch(f, -1000, 980, -640, 860, 10, bare)
	patch(f, -1400, 1400, -1390, -640, 32, bare)


func patch(f: Faces, x0: int, x1: int, z0: int, z1: int, cell: int, bare: bool) -> void:
	var wide := (x1 - x0) / cell
	var points := []
	for j in (z1 - z0) / cell + 1:
		var row := PackedVector3Array()
		for i in wide + 1:
			row.append(hill.at(x0 + i * cell, z1 - j * cell))
		points.append(row)
	for j in points.size() - 1:
		for i in wide:
			var a: Vector3 = points[j][i]
			var b: Vector3 = points[j][i + 1]
			var c: Vector3 = points[j + 1][i + 1]
			var d: Vector3 = points[j + 1][i]
			var inside := (Vector2(a.x, a.z) / WALL).length() < 1.0
			if maxf(a.y, c.y) < 2.5 and not inside:
				continue
			var n := (b - d).cross(a - c).normalized()
			if n.y < 0:
				n = -n
			var layer := Faces.SCRUB
			var patchy := hill.noise.get_noise_2d(a.x * 2.2, a.z * 2.2)
			var steep_here := hill.climb((a.x + c.x) * 0.5, (a.z + c.z) * 0.5, 16).length()
			if steep_here > 0.85:
				layer = Faces.CRAG
				# Where people have built, walls hold the bank up.
				if not bare and inside and steep_here < 1.25 and patchy > 0.12 and a.x > -260 and a.y < 420:
					layer = Faces.FOOTING
			elif steep_here > 0.55 and patchy > 0.0:
				layer = Faces.CRAG
			elif inside and not bare:
				layer = Faces.STREET if a.y < 350 else Faces.GARDEN
			var shade := f.grey(0.82 + 0.25 * n.y)
			if not inside and not bare and (layer == Faces.SCRUB or a.y < 70):
				# Trodden, sooted ground at the wall's foot; grass comes back up the slopes.
				layer = Faces.STREET if a.y < 62 + patchy * 40 else Faces.SCRUB
				shade = Color(1.35, 1.2, 1.05) if layer == Faces.STREET else Color(0.62, 0.52, 0.45)
			if layer == Faces.CRAG:
				shade = Color(1.36, 1.24, 1.08) * (0.72 + 0.45 * absf(n.y)) * (1.0 + 0.55 * hill.noise.get_noise_2d(a.x * 0.9 + 70, a.y * 2.0 + a.z))
			var tint := shade.srgb_to_linear()
			tint.a = open_sky((a + c) * 0.5 + n * 5)
			var steep := layer != Faces.STREET and layer != Faces.SCRUB and layer != Faces.GARDEN
			for p in [a, b, c, a, c, d]:
				f.st.set_normal(n)
				f.st.set_color(tint)
				var big := 110.0 if layer == Faces.CRAG else 48.0
				f.st.set_uv(Vector2((p.z if absf(n.x) > absf(n.z) else p.x) / big + (p.y / 170.0 if layer == Faces.CRAG else 0.0), -p.y / (31.0 if layer == Faces.ARCADE else big)) if steep else Vector2(p.x, p.z) / 48.0)
				f.st.set_uv2(Vector2(layer, 0))
				f.st.add_vertex(p)
			f.tris += 2


# ---------------------------------------------------------------- the road up

func road(f: Faces) -> void:
	var line: Array = hill.road
	for k in 5:
		# Out of the gate and down to the valley road.
		var p := hill.at(lerpf(341, 360, k / 5.0), lerpf(536, 580, k / 5.0))
		var q := hill.at(lerpf(341, 360, (k + 1) / 5.0), lerpf(536, 580, (k + 1) / 5.0))
		var w0 := Vector3(lerpf(21, 10, k / 5.0), 0, 0)
		var w1 := Vector3(lerpf(21, 10, (k + 1) / 5.0), 0, 0)
		var up := Vector3.UP * 1.5
		f.pane(p - w0 + up, q - w1 + up, q + w1 + up, p + w0 + up, p - Vector3.UP * 50, Faces.ROAD, Color(0.62, 0.54, 0.45), Color(0.62, 0.54, 0.45))
	for i in line.size() - 1:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var side := Vector3(-(b - a).z, 0, (b - a).x).normalized()
		if side.z < 0:
			side = -side
		var lift := Vector3.UP * 2.5
		var deep := Vector3.UP * (a.y - minf(hill.high(a.x + side.x * 26, a.z + side.z * 26), a.y - 12) + 5)
		var m := (a + b) * 0.5
		f.pane(a - side * 10 + lift, b - side * 10 + lift, b + side * 10 + lift, a + side * 10 + lift, m - Vector3.UP * 50, Faces.ROAD, f.grey(1.9), f.grey(1.9))
		# The bank below is walled, with a parapet.
		f.pane(a + side * 10 - deep, b + side * 10 - deep, b + side * 10 + lift * 3.4, a + side * 10 + lift * 3.4, m - side * 30, Faces.FOOTING, f.grey(1.0), f.grey(2.0))
		# Its pale kerb is what shows from the plain.
		f.pane(a + side * 10.5 + lift * 2.0, b + side * 10.5 + lift * 2.0, b + side * 10.5 + lift * 4.0, a + side * 10.5 + lift * 4.0, m - side * 30, Faces.ROAD, f.grey(2.1), f.grey(2.3))


## Where the road passes from ward to ward.
func inner_gates(f: Faces) -> void:
	for g in hill.gates.size():
		var i := mini(hill.gates[g], hill.road.size() - 2)
		var at: Vector3 = hill.road[i]
		var way: Vector3 = (hill.road[i + 1] - at) * Vector3(1, 0, 1)
		var side := Vector3(-way.z, 0, way.x).normalized()
		var turn := atan2(way.x, way.z)
		var high_up: bool = g > 1
		for k in [-1, 1]:
			var p: Vector3 = at + side * k * 17
			p.y = clampf(hill.high(p.x, p.z), at.y - 22, at.y) - 8
			f.tower(p, 12.5, 78 + at.y - p.y, Faces.FOOTING if not high_up else Faces.NOBLE_WALL, Faces.GOLD_ROOF if high_up else Faces.GUILD_ROOF if g == 1 else Faces.TIN, 3.4 if g else 1.6, 8, 1.1)
		f.block(at + Vector3.UP * 36, Vector3(32, 26, 16), turn, Faces.ARCADE, 0.8, 1.1)
		taken.append([at.x, at.z, 24])


# ---------------------------------------------------------------- big buildings

## A building with its feet in the slope: walls run down to the lowest ground under it.
func rooted(f: Faces, at: Vector3, size: Vector3, turn: float, wall: int, roof: int, rise: float, hip := 0.0, tone := 1.0) -> void:
	var s := hill.span(at.x, at.z, maxf(size.x, size.z) * 0.5)
	if s.y - s.x > 46 or hill.from_road(at.x, at.z) < size.x * 0.6:
		return
	at.y = lerpf(s.x, s.y, 0.6)
	f.block(Vector3(at.x, s.x - 8, at.z), Vector3(size.x + 3, at.y - s.x + 9, size.z + 3), turn, Faces.FOOTING, 0.7 * tone, tone)
	f.home(at, size, turn, wall, roof, rise, hip, tone)
	taken.append([at.x, at.z, maxf(size.x, size.z) * 0.55])


func facing(x: float, z: float) -> float:
	var up := hill.climb(x, z, 22)
	return atan2(up.x, up.y) if up.length() > 0.05 else 0.0


func landmarks(f: Faces) -> void:
	for d in [[300, 285, 25, 1], [-30, 268, 22, 1], [470, 105, 27, 0], [-395, 210, 21, 0], [115, 135, 24, 1]]:
		var s := hill.span(d[0], d[1], d[2] * 1.3)
		var r: float = d[2]
		if s.y - s.x > 48 or hill.from_road(d[0], d[1]) < r * 1.6:
			continue
		var at := Vector3(d[0], s.x - 6, d[1])
		var deep := s.y - s.x + 14
		f.ring(at, r * 1.4, r * 1.34, deep, 10, Faces.ARCADE, 0.65, 1.0)
		var rich: bool = s.x > 340
		f.ring(at + Vector3.UP * deep, r * 1.02, r, r * 1.05, 12, Faces.GUILD_WALL if rich else Faces.BADBRICK, 0.8, 1.0)
		f.dome(at + Vector3.UP * (deep + r * 1.05), r * 1.06, r * 1.15, (Faces.GOLD_ROOF if d[3] else Faces.GUILD_ROOF) if rich else Faces.TIN)
		taken.append([d[0], d[1], r * 1.6])
	# Great houses along the crest of the high town, stepping up to the palace.
	for h in [[-24, -62, 40], [36, -48, 46], [98, -44, 36], [158, -38, 48], [222, -26, 38], [286, -12, 42], [348, 6, 34], [66, -8, 34], [190, 6, 36]]:
		var turn := facing(h[0], h[1]) * 0.5
		if hill.from_road(h[0], h[1]) < h[2] * 0.6:
			continue
		rooted(f, Vector3(h[0], 0, h[1]), Vector3(h[2], 44, 24), turn, Faces.MARBLE, Faces.GOLD_ROOF, 18, 4.0)
		f.tower(hill.at(h[0] + h[2] * 0.5, h[1]) - Vector3.UP * 16, 6.5, rnd.randf_range(96, 140), Faces.MARBLE, Faces.GOLD_ROOF, 4.4, 8)
	for h in [[180, 262], [430, 220], [-190, 380], [-20, 400], [590, 130], [-430, 330], [20, 150], [270, 40], [410, 330], [-640, 260], [190, 440], [-150, 150]]:
		var at := hill.at(h[0], h[1])
		if at.y < 262:
			continue
		var low := false
		var turn := facing(h[0], h[1])
		rooted(f, at, Vector3(54, 36, 26), turn, Faces.GUILD_WALL, Faces.SLUM_ROOF if low else Faces.GUILD_ROOF, 24)
		if hill.span(h[0], h[1], 27).y - hill.span(h[0], h[1], 27).x > 46 or hill.from_road(h[0], h[1]) < 33:
			continue
		f.tower(at + Vector3(cos(turn), 0, -sin(turn)) * 30 - Vector3.UP * 14, 7.5, rnd.randf_range(92, 118), Faces.GUILD_WALL, Faces.GUILD_ROOF, 5, 8)


func spires(f: Faces) -> void:
	for i in 26:
		var a := rnd.randf_range(-0.2, PI + 0.2)
		var t := rnd.randf_range(0.2, 0.93)
		var at := hill.at(cos(a) * WALL.x * t, sin(a) * WALL.y * t)
		if at.y > 285 or hill.from_road(at.x, at.z) < 16:
			continue
		f.spire(at, rnd.randf_range(62, 112) * (1.3 if i % 8 == 0 else 1.0))


## Water comes level from the range behind and enters the crag below the palace.
func aqueduct(f: Faces) -> void:
	var foot := func(p: Vector3) -> float: return hill.high(p.x, p.z)
	f.bridge(Vector3(-1500, 418, -330), Vector3(-640, 402, -160), 18, 72, Faces.FOOTING, foot, [], 2.2)
	f.bridge(Vector3(-640, 402, -160), Vector3(-352, 396, -96), 18, 72, Faces.FOOTING, foot, [], 2.2)


# ---------------------------------------------------------------- houses

## Houses stand in rows along the contours: each spot slides uphill or down to the nearest row, and turns to face out.
func houses() -> void:
	var spots := {slum = [], plain = [], guild = [], noble = [], tree = []}
	var full := {}
	for t in 60000:
		var a := rnd.randf_range(-0.62, PI + 0.62)
		var k := sqrt(rnd.randf())
		var x := cos(a) * (WALL.x - 34) * k
		var z := sin(a) * (WALL.y - 34) * k
		var h := hill.high(x, z)
		var up := hill.climb(x, z)
		var steep := up.length()
		if steep > 0.08 and steep < 1.6:
			var row := roundf(h / 13.0) * 13.0
			var slide := up / (steep * steep) * (row - h)
			if slide.length() < 16:
				x += slide.x
				z += slide.y
				h = hill.high(x, z)
				up = hill.climb(x, z)
				steep = up.length()
		var ward := "slum" if h + hill.noise.get_noise_2d(x, z) * 24 < 205 else "plain" if h + hill.noise.get_noise_2d(x, z) * 16 < 272 else "guild" if h < 432 and x < 60 or h < 396 else "noble"
		var room: float = {slum = 9.5, plain = 13.0, guild = 14.5, noble = 17.0}[ward]
		# Rock wins where it is steep: fewer houses, then none.
		if steep > (1.35 if ward == "noble" else 1.3 if ward == "slum" else 1.05) or steep > (1.0 if ward == "slum" else 0.75) and rnd.randf() < (steep - 0.75) * 2.5 or blocked(x, z):
			if steep > 0.5 and steep < 1.5 and rnd.randf() < 0.09 and not blocked(x, z):
				spots.tree.append([Vector3(x, h - 2, z), 0.0, rnd.randf_range(0.7, 1.3)])
			continue
		var cell := Vector2i(floori(x / room), floori(z / room))
		var clash := false
		for i in [-1, 0, 1]:
			for j in [-1, 0, 1]:
				for other in full.get(cell + Vector2i(i, j), []):
					clash = clash or Vector2(x, z).distance_squared_to(other) < room * room * 0.8
		# The cliff side and the crags stay bare.
		var wild := hill.noise.get_noise_2d(x * 1.5 + 300, z * 1.5)
		if steep > 0.5 and (x < -250 and x > -430 or wild > (0.3 if ward == "slum" else 0.2) and ward != "noble"):
			if rnd.randf() < 0.12:
				spots.tree.append([Vector3(x, h - 2, z), 0.0, rnd.randf_range(0.6, 1.1)])
			continue
		if clash or hill.from_road(x, z) < 19 or hill.from_road(x + up.x / maxf(steep, 0.01) * 38, z + up.y / maxf(steep, 0.01) * 38) < 13 or hill.from_road(x + up.x / maxf(steep, 0.01) * 20, z + up.y / maxf(steep, 0.01) * 20) < 15:
			continue
		if ward == "noble" and rnd.randf() < 0.1:
			spots.tree.append([Vector3(x, h - 1, z), 0.0, rnd.randf_range(0.9, 1.5)])
			continue
		full.get_or_add(cell, []).append(Vector2(x, z))
		if ward == "slum":
			poor.append(Vector3(x, h, z))
		spots[ward].append([Vector3(x, h, z), atan2(up.x, up.y) if steep > 0.1 else rnd.randf() * TAU, 1.0])
	for ward in spots:
		var meshes := models(ward)
		var places := meshes.map(func(_m): return [])
		for s in spots[ward]:
			var turn: float = s[1] + rnd.randf_range(-0.12, 0.12) + (PI * 0.5 if rnd.randf() < 0.25 else 0.0)
			var size: Vector3 = Vector3(rnd.randf_range(0.85, 1.15), rnd.randf_range(0.8, 1.25), rnd.randf_range(0.85, 1.1)) * s[2]
			var tone := rnd.randf_range(0.75, 1.15)
			var dye := Color(1, 1, 1)
			if ward == "slum":
				size *= rnd.randf_range(0.95, 1.4)
				dye = [Color(0.86, 0.78, 0.7), Color(1.05, 0.88, 0.62), Color(0.95, 0.68, 0.54), Color(0.68, 0.64, 0.62), Color(0.9, 0.86, 0.68)][rnd.randi() % 5]
			places[rnd.randi() % meshes.size()].append([Transform3D(Basis(Vector3.UP, turn).scaled_local(size), s[0]), Color(tone * dye.r, tone * dye.g, tone * dye.b, open_sky(s[0] + Vector3.UP * 22))])
		for m in meshes.size():
			crowds.append([ward, City.multi(meshes[m], places[m])])


func blocked(x: float, z: float) -> bool:
	for t in taken:
		if (t[0] - x) * (t[0] - x) + (t[1] - z) * (t[1] - z) < t[2] * t[2]:
			return true
	return false


## Every house has a plinth that reaches down the bank.
func models(ward: String) -> Array:
	if ward == "slum":
		return Shoddy.shacks()
	var made := []
	for k in (2 if ward == "tree" else 4):
		var f := Faces.new(30 + k)
		f.tile = 34.0
		match ward:
			"plain":
				f.block(Vector3(0, -13, 0), Vector3(16, 14, 12), 0, Faces.FOOTING, 0.6, 0.8)
				f.home(Vector3.ZERO, Vector3(14 + k, 15 + k * 4, 11), 0, Faces.PLAIN_WALL, Faces.PLAIN_ROOF, 8 + k % 2 * 2, 0, 1.0)
				f.block(Vector3(-4, 16 + k * 4, 1), Vector3(2.6, 11, 2.6), 0, Faces.BRICK, 0.6, 0.6)
			"guild":
				f.block(Vector3(0, -14, 0), Vector3(17, 15, 12), 0, Faces.FOOTING, 0.8, 1.0)
				f.home(Vector3.ZERO, Vector3(16, 17 + k * 3, 11), 0, Faces.GUILD_WALL, Faces.GUILD_ROOF, 8, 3.0 if k % 2 else 0.0)
				f.block(Vector3(5, 20 + k * 3, 0), Vector3(2.6, 9, 2.6), 0, Faces.RAMPART, 0.8, 0.9)
			"noble":
				f.block(Vector3(0, -16, 0), Vector3(20, 17, 14), 0, Faces.FOOTING, 0.9, 1.15)
				f.home(Vector3.ZERO, Vector3(18, 20 + k * 4, 12), 0, Faces.MARBLE, Faces.GOLD_ROOF, 8, 4)
				if k > 1:
					f.tower(Vector3(9, -6, 3), 3.8, 48 + k * 7, Faces.MARBLE, Faces.GOLD_ROOF, 4.0, 6)
			"tree":
				f.ring(Vector3.ZERO, 3.2, 4.4, 4, 6, Faces.LEAVES, 0.45, 0.7, false)
				f.ring(Vector3(0, 4, 0), 4.4, 0.5 if k else 2.4, 12 if k else 5, 6, Faces.LEAVES, 0.7, 1.1)
		made.append(f.done())
	return made
