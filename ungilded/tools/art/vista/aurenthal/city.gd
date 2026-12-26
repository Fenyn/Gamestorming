extends RefCounted
## Aurenthal: a wall like a cliff, wards heaped behind it, and a broken crown of towers on a crag. The middle of the city is
## the origin, +Z faces the ridge, +X is south.

const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const WALL := Vector2(850, 560)
const WALL_HIGH := 128.0
const TIER := 34.0
const CROWN := Vector3(-140, 452, -30)
const GATE := 1.16

var sun := Vector3(0.76, 0.52, 0.34).normalized()
var noise := FastNoiseLite.new()
var rnd := RandomNumberGenerator.new()
## Chimney mouths: position, radius.
var mouths := []
var body: ArrayMesh
var crowds := []


func _init() -> void:
	noise.seed = 9
	noise.frequency = 0.006
	rnd.seed = 21
	var f := Faces.new(3)
	f.sun_at = open_sky
	slopes(f)
	rampart(f)
	gatehouse(f)
	second_hill(f)
	domes(f)
	foundries(f)
	spires(f)
	crown(f)
	body = f.done()
	houses()
	var many := 0
	for c in crowds:
		many += c[1].instance_count
	print("city: %d triangles in the body, %d houses" % [f.tris, many])


# ---------------------------------------------------------------- ground

func crag(x: float, z: float, c: Array) -> float:
	var a: float = (x - c[0]) / (c[2] if x < c[0] else c[3])
	var b: float = (z - c[1]) / (c[4] if z > c[1] else c[5])
	return c[6] * pow(clampf(1.0 - sqrt(a * a + b * b), 0.0, 1.0), c[7])


const CRAGS := [
	[-140, -30, 290, 1050, 520, 330, 470, 1.35],
	[-590, 60, 210, 190, 330, 260, 235, 1.0],
	[470, 40, 230, 330, 330, 260, 185, 1.1],
]


func high(x: float, z: float) -> float:
	var wx := x + noise.get_noise_2d(x * 1.4, z * 1.4) * 46.0
	var wz := z + noise.get_noise_2d(z * 1.4 + 500, x * 1.4) * 46.0
	var h := 0.0
	for c in CRAGS:
		h = maxf(h, crag(wx, wz, c))
	var s := h / TIER
	return (floorf(s) + smoothstep(0.7, 1.0, s - floorf(s))) * TIER


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, high(x, z), z)


## How much sun reaches a point past the city's own bulk.
func open_sky(p: Vector3) -> float:
	for i in range(1, 13):
		var q := p + sun * i * 34.0
		# Inside the crown's drum the rock below it does not count.
		var off := Vector2(q.x - CROWN.x, q.z - CROWN.z).length()
		if off < 90.0 and q.y < CROWN.y + 110.0 or off > 175.0 and q.y < high(q.x, q.z):
			return 0.0
	return 1.0


func slopes(f: Faces) -> void:
	var cell := 10.0
	var p := {}
	for j in range(-26, 56):
		for i in range(-85, 86):
			p[Vector2i(i, j)] = ground(i * cell, j * cell)
	for j in range(-26, 55):
		for i in range(-85, 85):
			var mid := Vector2((i + 0.5) * cell, (j + 0.5) * cell)
			if (mid / WALL).length() > 1.0:
				continue
			var a: Vector3 = p[Vector2i(i, j + 1)]
			var b: Vector3 = p[Vector2i(i + 1, j + 1)]
			var c: Vector3 = p[Vector2i(i + 1, j)]
			var d: Vector3 = p[Vector2i(i, j)]
			var n := (b - d).cross(a - c).normalized()
			var up := absf(n.y)
			var h := a.y
			var layer := Faces.STREET if h < 260 else Faces.GARDEN
			if up < 0.72:
				layer = Faces.CLIFF if (mid.x < -230 and h > 120 and mid.x > -420) or noise.get_noise_2d(mid.x * 2, mid.y * 2) > 0.22 else Faces.ARCADE
			if layer == Faces.ARCADE or layer == Faces.CLIFF:
				# Upright paint: height up the tile, the longer flat way along it.
				upright(f, [a, b, c, d], n if n.y > 0 else -n, layer, clampf(0.55 + h / 520.0, 0.5, 1.1))
			else:
				f.pane(a, b, c, d, a - Vector3.UP * 900, layer, f.grey(0.8), f.grey(0.8), i * 0.37)


func upright(f: Faces, p: Array, n: Vector3, layer: int, tone: float) -> void:
	var tint := f.grey(tone).srgb_to_linear()
	tint.a = open_sky((p[0] + p[2]) * 0.5 + n * 6.0)
	for i in [0, 1, 2, 0, 2, 3]:
		var q: Vector3 = p[i]
		f.st.set_normal(n)
		f.st.set_color(tint)
		f.st.set_uv(Vector2((q.z if absf(n.x) > absf(n.z) else q.x) / f.tile, -q.y / TIER))
		f.st.set_uv2(Vector2(layer, 0))
		f.st.add_vertex(q)
	f.tris += 2


# ---------------------------------------------------------------- the wall

func rim(a: float, out := 0.0) -> Vector3:
	return Vector3(cos(a) * (WALL.x + out), 0, sin(a) * (WALL.y + out))


func rampart(f: Faces) -> void:
	var sides := 34
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		if sin(a) < -0.55:
			continue
		var p := rim(a)
		var q := rim(b)
		var along := q - p
		var turn := -atan2(along.z, along.x)
		var mid := (p + q) * 0.5
		var out := Vector3(mid.x / WALL.x, 0, mid.z / WALL.y).normalized()
		var long := along.length()
		f.block(mid - Vector3.UP * 12, Vector3(long, WALL_HIGH + 12, 26), turn, Faces.RAMPART, 0.42, 0.95)
		# Two rows of arcades stand out from the face, then the walk and its teeth.
		f.block(mid + out * 5 + Vector3.UP * WALL_HIGH * 0.5, Vector3(long, 30, 26), turn, Faces.ARCADE, 0.75, 0.95)
		f.block(mid + out * 8 + Vector3.UP * WALL_HIGH * 0.8, Vector3(long, 26, 30), turn, Faces.ARCADE, 0.85, 1.05)
		f.block(mid + out * 9 + Vector3.UP * (WALL_HIGH + 0.4), Vector3(long, 6, 34), turn, Faces.RAMPART, 0.6, 1.1)
		var teeth := int(long / 13.0)
		for k in teeth:
			f.block(p + along * ((k + 0.5) / teeth) + out * 24 + Vector3.UP * (WALL_HIGH + 6), Vector3(7, 8, 4), turn, Faces.RAMPART, 1.0, 1.15)
		for k in 3:
			var s := p + along * (0.2 + 0.3 * k) + out * 22 - Vector3.UP * 12
			f.block(s, Vector3(11, WALL_HIGH * 0.52, 24), turn, Faces.RAMPART, 0.4, 0.85)
			f.block(s, Vector3(9, WALL_HIGH * 0.86, 12), turn, Faces.RAMPART, 0.45, 1.0)
		var grand := i % 4 == 1
		f.tower(p + out * 8, 30.0 if grand else 21.0, WALL_HIGH * (1.75 if grand else 1.28), Faces.RAMPART, Faces.SLUM_ROOF if grand else -1, 2.6, 10)
		if grand:
			f.ring(p + out * 8 + Vector3.UP * WALL_HIGH * 1.15, 32.5, 32.5, 26, 10, Faces.ARCADE, 0.8, 1.0)


## A gate as big as a cathedral.
func gatehouse(f: Faces) -> void:
	var p := rim(GATE)
	var out := Vector3(cos(GATE) / WALL.x, 0, sin(GATE) / WALL.y).normalized()
	var side := Vector3(out.z, 0, -out.x)
	var turn := atan2(out.x, out.z)
	for k in [-1, 1]:
		var t: Vector3 = p + side * k * 62.0 + out * 22.0
		f.tower(t, 29.0, 275.0 if k > 0 else 250.0, Faces.RAMPART, Faces.GUILD_ROOF, 3.4, 10, 1.05)
		for y in [95, 150, 205]:
			f.ring(t + Vector3.UP * y, 31, 31, 30, 10, Faces.ARCADE, 0.8, 1.05)
		f.tower(p + side * k * 100.0 + out * 14.0, 15.0, 168.0, Faces.RAMPART, Faces.GUILD_ROOF, 3.4, 8)
		f.block(p + side * k * 33.0 + out * 38.0 - Vector3.UP * 12, Vector3(9, 190, 20), turn, Faces.RAMPART, 0.5, 1.1)
	f.block(p + out * 14.0 - Vector3.UP * 12, Vector3(92, 212, 44), turn, Faces.RAMPART, 0.6, 1.1)
	f.block(p + out * 16.0 + Vector3.UP * 150, Vector3(92, 34, 46), turn, Faces.ARCADE, 0.9, 1.15)
	f.home(p + out * 14.0 + Vector3.UP * 200, Vector3(44, 18, 92), turn, Faces.RAMPART, Faces.GUILD_ROOF, 46.0, 0.0, 1.05)
	# Two leaves of iron under a pointed arch, and the light of the street behind them.
	var m := p + out * 37.0
	pointed(f, m, side, out, 36.0, 98.0, 74.0, Faces.PALACE, 0.5)
	pointed(f, m + out * 1.5, side, out, 29.0, 94.0, 64.0, Faces.IRON, 1.0)
	f.block(m + out * 2.4 - Vector3.UP * 12, Vector3(3.4, 150, 2), turn, Faces.FORGE, 1.0, 1.0)
	for k in [-1, 1]:
		f.block(p + side * k * 62.0 + out * 52.5 + Vector3.UP * 44, Vector3(17, 92, 1), turn, Faces.GOLD, 0.45, 0.9)


## A flat door with a pointed head.
func pointed(f: Faces, at: Vector3, side: Vector3, out: Vector3, half: float, straight: float, head: float, layer: int, tone: float) -> void:
	var last := half
	f.pane(at - side * half - Vector3.UP * 12, at + side * half - Vector3.UP * 12, at + side * half + Vector3.UP * straight, at - side * half + Vector3.UP * straight, at - out * 9, layer, f.grey(tone * 0.7), f.grey(tone))
	for k in 6:
		var now := half * (1.0 - pow((k + 1) / 6.0, 1.7))
		var y := Vector3.UP * (straight + head * k / 6.0)
		f.pane(at - side * last + y, at + side * last + y, at + side * now + y + Vector3.UP * head / 6.0, at - side * now + y + Vector3.UP * head / 6.0, at - out * 9, layer, f.grey(tone), f.grey(tone))
		last = now


# ---------------------------------------------------------------- landmarks

func second_hill(f: Faces) -> void:
	# The guilds' church: a long nave, a lantern tower and a crossing dome.
	var at := ground(-590, 60)
	at.y = 206
	f.ring(at - Vector3.UP * 70, 92, 84, 74, 12, Faces.ARCADE, 0.6, 0.95)
	f.home(at, Vector3(112, 48, 40), 0.25, Faces.GUILD_WALL, Faces.GUILD_ROOF, 34)
	f.home(at + Vector3(0, 0, 10), Vector3(74, 40, 34), 0.25 + PI * 0.5, Faces.GUILD_WALL, Faces.GUILD_ROOF, 30)
	f.tower(at + Vector3(-54, 0, 22), 13, 118, Faces.GUILD_WALL, Faces.GUILD_ROOF, 6.0, 8)
	f.tower(at + Vector3(-46, 0, -16), 11, 96, Faces.GUILD_WALL, Faces.GUILD_ROOF, 6.0, 8)
	f.ring(at + Vector3.UP * 60, 23, 22, 32, 10, Faces.GUILD_WALL, 0.8, 1.0)
	f.dome(at + Vector3.UP * 92, 25, 28, Faces.GOLD_ROOF)
	# The high bridge to the crown's rock.
	var foot := func(p: Vector3) -> float: return high(p.x, p.z)
	f.bridge(Vector3(-505, 236, 40), Vector3(-262, 292, -8), 15, 46, Faces.RAMPART, foot, [], 1.1)
	f.bridge(Vector3(95, 262, 40), Vector3(430, 184, 90), 13, 42, Faces.RAMPART, foot, [], 1.1)


func domes(f: Faces) -> void:
	for d in [[60, 250, 30, 1], [270, 150, 38, 0], [-330, 300, 27, 1], [560, 210, 26, 0], [170, 20, 24, 1]]:
		var at := ground(d[0], d[1])
		f.ring(at - Vector3.UP * 20, d[2] * 1.5, d[2] * 1.45, 34, 10, Faces.ARCADE, 0.6, 0.95)
		f.ring(at + Vector3.UP * 14, d[2] * 1.02, d[2], d[2] * 1.1, 12, Faces.GUILD_WALL, 0.8, 1.0)
		f.dome(at + Vector3.UP * (14 + d[2] * 1.1), d[2] * 1.06, d[2] * 1.15, Faces.GOLD_ROOF if d[3] else Faces.GUILD_ROOF)
	for h in [[-60, 330], [380, 300], [-460, 330], [650, 70], [200, 360], [-250, 400], [330, 30], [500, 360]]:
		var at := ground(h[0], h[1])
		var turn := rnd.randf_range(-0.6, 0.6)
		var low: bool = at.y < 90
		f.home(at - Vector3.UP * 12, Vector3(64, 50, 30), turn, Faces.GUILD_WALL, Faces.SLUM_ROOF if low else Faces.GUILD_ROOF, 30)
		f.tower(at + Vector3(34, 0, 8), 8.5, rnd.randf_range(88, 122), Faces.GUILD_WALL, Faces.GUILD_ROOF, 5.0, 8)


func foundries(f: Faces) -> void:
	for s in [[690, 150, 15, 205], [738, 60, 12, 170], [640, -40, 14, 230], [590, 130, 11, 160], [770, 170, 10, 140], [700, -110, 13, 215], [500, -150, 12, 240],
			[-745, -60, 13, 200], [-690, -150, 14, 235], [-770, 60, 10, 150], [-430, -190, 12, 250]]:
		var at := ground(s[0], s[1])
		f.block(at + Vector3(-s[2] * 2.6, -10, 6), Vector3(58, 44, 40), 0.1, Faces.FORGE, 0.9, 1.0, Faces.SLUM_ROOF)
		f.block(at + Vector3(-s[2] * 2.6, 34, 6), Vector3(46, 16, 14), 0.1, Faces.BRICK, 0.7, 0.9, Faces.IRON)
		f.ring(at - Vector3.UP * 10, s[2] * 1.45, s[2] * 0.78, s[3] + 10, 10, Faces.BRICK, 1.0, 0.75, false)
		for y in [0.45, 0.72, 0.97]:
			f.ring(at + Vector3.UP * s[3] * y, s[2] * lerpf(1.45, 0.78, y) * 1.14, s[2] * lerpf(1.45, 0.78, y) * 1.14, 6, 10, Faces.IRON, 0.8, 1.0)
		mouths.append([at + Vector3.UP * (s[3] + 4), s[2]])


func spires(f: Faces) -> void:
	for i in 46:
		var a := rnd.randf_range(-0.35, PI + 0.35)
		var t := rnd.randf_range(0.3, 0.93)
		var at := ground(cos(a) * WALL.x * t, sin(a) * WALL.y * t)
		if at.y > 280 or absf(at.x - 95) < 40:
			continue
		f.spire(at, rnd.randf_range(80, 150) * (1.35 if i % 7 == 0 else 1.0))


# ---------------------------------------------------------------- the crown

func crown(f: Faces) -> void:
	f.tile = 62.0
	var at := Vector3(CROWN.x, 0, CROWN.z)
	# A drum of arcades holds the palace up; the rock drops sheer on the north side.
	f.ring(at + Vector3.UP * 250, 150, 128, 100, 16, Faces.CLIFF, 0.6, 0.85)
	f.ring(at + Vector3.UP * 330, 134, 124, 42, 16, Faces.ARCADE, 0.8, 1.0)
	f.ring(at + Vector3.UP * 372, 128, 118, 42, 16, Faces.ARCADE, 0.9, 1.1)
	f.ring(at + Vector3.UP * 414, 124, 124, 8, 16, Faces.GOLD, 0.7, 1.0)
	f.ring(at + Vector3.UP * 418, 112, 104, 34, 16, Faces.PALACE, 0.85, 1.05, true)
	at.y = CROWN.y
	# The keep, split at the top: the taller half still wears its gold.
	f.ring(at, 52, 44, 92, 12, Faces.PALACE, 0.8, 1.0)
	f.ring(at + Vector3.UP * 92, 50, 50, 8, 12, Faces.GOLD, 0.8, 1.0)
	f.ring(at + Vector3.UP * 100, 40, 34, 90, 10, Faces.PALACE, 0.85, 1.05)
	f.ring(at + Vector3.UP * 190, 38, 38, 7, 10, Faces.GOLD, 0.8, 1.0)
	f.ring(at + Vector3(-7, 197, 0), 24, 17, 74, 8, Faces.PALACE, 0.85, 1.05)
	f.ring(at + Vector3(-7, 271, 0), 22, 22, 6, 8, Faces.GOLD, 0.8, 1.0)
	f.ring(at + Vector3(-7, 277, 0), 20, 0, 96, 8, Faces.GOLD, 0.75, 1.1, false, Vector3(-5, 0, 0))
	# The other half broke off long ago.
	for k in 6:
		f.ring(at + Vector3(6 + k * 6.0, 176 - k * 7, 10 - k * 3), 12.0, 2.0, [88, 46, 70, 26, 44, 20][k], 4, Faces.PALACE, 0.8, 1.0, true, Vector3(k * 2.4 + 2, 0, 0), k * 0.5)
	# The points of the crown. They lean out, no two are the same height, and one is a stump.
	var tall := [168, 226, 118, 26, 186, 140, 204, 96, 152]
	for i in tall.size():
		var a := PI * 1.02 - TAU * i / tall.size()
		var d := Vector3(cos(a), 0, sin(a))
		var foot := at + d * 94.0
		var h: float = tall[i]
		var r := 15.0 if i % 2 == 0 else 19.0
		f.ring(foot - Vector3.UP * 34, r * 1.3, r, 74, 8, Faces.PALACE, 0.8, 0.95, false)
		if h < 60:
			for k in 4:
				f.ring(foot + Vector3(k * 7 - 11, 38, 0), 6, 1.5, 9 + (k * 13) % 23, 4, Faces.PALACE, 0.8, 0.95)
			continue
		f.ring(foot + Vector3.UP * 40, r, r * 0.8, h - 40, 8, Faces.PALACE, 0.9, 1.05, false, d * h * 0.09)
		f.ring(foot + Vector3.UP * h * 0.56 + d * h * 0.045, r * 1.08, r * 1.12, 9, 8, Faces.GOLD, 0.6, 0.95)
		var top := foot + Vector3.UP * h + d * h * 0.09
		f.ring(top, r * 1.15, r * 1.15, 6, 8, Faces.GOLD, 0.8, 1.0)
		f.ring(top + Vector3.UP * 6, r * 1.05, r * 0.42, r * 1.9, 8, Faces.GOLD, 0.75, 0.95, false, d * 3.0)
		f.ring(top + Vector3.UP * (6 + r * 1.9) + d * 3.0, r * 0.42, 0.0, r * 2.4, 8, Faces.GOLD, 0.95, 1.15, false, d * 5.0)
		# A flying buttress back to the keep.
		var to := at + d * 46.0 + Vector3.UP * minf(h * 0.8, 150)
		var from := foot + Vector3.UP * minf(h * 0.55, 96)
		var side := Vector3(-d.z, 0, d.x) * 3.0
		for s in [-1, 1]:
			f.pane(from + side * s - Vector3.UP * 9, to + side * s - Vector3.UP * 9, to + side * s, from + side * s, (from + to) * 0.5 - side * s * 5.0, Faces.PALACE, f.grey(0.8), f.grey(1.0))


# ---------------------------------------------------------------- houses

func houses() -> void:
	var kinds := {slum = [], guild = [], noble = []}
	var spots := {}
	var cell := 15.0
	for j in range(-14, 40):
		for i in range(-60, 60):
			var x := (i + rnd.randf_range(-0.3, 0.3)) * cell
			var z := (j + rnd.randf_range(-0.3, 0.3)) * cell
			var t := (Vector2(x, z) / (WALL - Vector2(28, 28))).length()
			if t > 1.0 or Vector2(x - CROWN.x, z - CROWN.z).length() < 142:
				continue
			var h := high(x, z)
			var slope := absf(high(x + 7, z) - high(x - 7, z)) + absf(high(x, z + 7) - high(x, z - 7))
			var ward := "slum" if h + noise.get_noise_2d(x, z) * 60 < 92 else "guild" if h < 255 else "noble"
			if slope > 21 or ward == "noble" and rnd.randf() < 0.3 or ward == "guild" and (i % 5 == 0 or rnd.randf() < 0.1) or rnd.randf() < 0.04:
				continue
			spots.get_or_add(ward, []).append([Vector3(x, h - 5, z), h])
	# Shacks that lean on the foot of the wall.
	for k in 520:
		var a := rnd.randf_range(-0.2, PI + 0.2)
		if absf(a - GATE) < 0.1:
			continue
		spots.slum.append([rim(a, 30.0 + pow(rnd.randf(), 2.0) * 90.0) - Vector3.UP * 5, -1.0])
	for ward in kinds:
		var meshes := models(ward)
		var places := []
		for m in meshes:
			places.append([])
		for s in spots[ward]:
			var turn := rnd.randf() * TAU if s[1] < 0 or ward == "slum" else roundf(rnd.randf() * 2) * PI * 0.5 + noise.get_noise_2d(s[0].x * 0.5, s[0].z * 0.5) * 2.0
			var size := Vector3(rnd.randf_range(0.85, 1.2), rnd.randf_range(0.75, 1.35), rnd.randf_range(0.85, 1.15)) * (0.62 if s[1] < 0 else 1.0)
			var tone := rnd.randf_range(0.7, 1.15)
			places[rnd.randi() % meshes.size()].append([Transform3D(Basis(Vector3.UP, turn).scaled_local(size), s[0]), Color(tone, tone, tone, open_sky(s[0] + Vector3.UP * 26))])
		for m in meshes.size():
			crowds.append([ward, multi(meshes[m], places[m])])


static func multi(mesh: Mesh, places: Array) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i][0])
		many.set_instance_color(i, places[i][1])
	return many


func models(ward: String) -> Array:
	var made := []
	for k in 4:
		var f := Faces.new(30 + k)
		f.tile = 34.0
		match ward:
			"slum":
				f.home(Vector3.ZERO, Vector3(13 + k, 24 + k * 5, 11), 0, Faces.SLUM_WALL, Faces.SLUM_ROOF, 11 + k, 0, 1.0, 2.0)
				if k % 2:
					f.home(Vector3(7, 0, 4), Vector3(9, 16, 12), PI * 0.5, Faces.SLUM_WALL, Faces.SLUM_ROOF, 7, 0, 0.9)
				f.block(Vector3(-4, 24 + k * 5, 2), Vector3(2.4, 15 + k, 2.4), 0, Faces.BRICK, 0.7, 0.6)
			"guild":
				f.home(Vector3.ZERO, Vector3(20, 25 + k * 4, 13), 0, Faces.GUILD_WALL, Faces.GUILD_ROOF, 10, 4.0 if k % 2 else 0.0)
				f.block(Vector3(6, 26 + k * 4, 0), Vector3(3, 13, 3), 0, Faces.RAMPART, 0.8, 0.9)
				if k == 2:
					f.tower(Vector3(-11, 0, 5), 4.2, 46, Faces.GUILD_WALL, Faces.GUILD_ROOF, 4.5, 6)
			"noble":
				f.home(Vector3.ZERO, Vector3(21, 22 + k * 3, 14), 0, Faces.NOBLE_WALL, Faces.GOLD_ROOF, 9, 5)
				f.tower(Vector3(11, 0, 3), 4.5, 38 + k * 8, Faces.NOBLE_WALL, Faces.GOLD_ROOF, 4.0, 6)
				f.ring(Vector3(-15, 2, 5), 5, 1.6, 15, 6, Faces.GARDEN, 0.7, 1.1)
		made.append(f.done())
	return made
