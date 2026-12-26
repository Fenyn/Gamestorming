extends RefCounted
## The country between the ridge and the wall. World space: the ridge's lip is near the origin, the city lies down -Z.

const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const City := preload("res://tools/art/vista/aurenthal/city.gd")

var shot: Dictionary
var noise := FastNoiseLite.new()
var rnd := RandomNumberGenerator.new()
var road := PackedVector2Array()
var river := PackedVector2Array()
## Dark patches under what stands on the ground.
var shades := []

## The country as the Prologue's maps lay it out, nearer first: the Meadows, the Old Road, the last mile to the gate.
## The order and the sides are the maps' own (assets/world/screens/o1_hollow, o2_meadows, o3_ford); the distances are squeezed.
const ROAD := [[-2.6, 60], [-2.2, 10], [-1.2, -5], [2, -60], [9, -100], [9, -130], [-6, -185], [-15, -232], [-4, -290], [18, -360], [22, -420], [-14, -600], [34, -980]]
## Eight points each: the Meadows' stream, the ford, the river with the fallen bridge.
const WATER := [
	[[-140, -132], [-95, -128], [-40, -118], [-12, -121], [9, -117], [30, -111], [75, -120], [150, -117]],
	[[-200, -250], [-130, -238], [-60, -226], [-15, -232], [40, -223], [100, -232], [160, -240], [260, -236]],
	[[-420, -372], [-260, -392], [-100, -406], [0, -396], [24, -399], [90, -388], [280, -412], [460, -400]]]
const WATER_WIDE := Vector3(4.6, 4.2, 9.0)
const POND := Vector4(43, -166, 15, 13)
const BRIDGE := Vector2(9, -117)
const FALLEN := Vector2(20.7, -398)
const FARMHOUSE := Vector2(20, -97)
const WAYSTATION := Vector2(27, -268)
const FLOWER_HILL := Vector2(-38, -168)
const SWING_HILL := Vector2(-88, -335)
## How far below the camera the ground lies, by distance from it. Each stretch shows behind the one before.
const FALL := [[0, 3.7], [22.2, 3.7], [28, 5.4], [40, 9.0], [60, 13.0], [95, 16.3], [120, 18.0], [160, 19.6], [220, 22.0], [300, 25.4], [420, 30.5], [600, 37.5], [900, 49.0], [1300, 63.0], [1770, 78.7], [99999, 78.7]]


func _init(s: Dictionary) -> void:
	shot = s
	noise.seed = 4
	noise.frequency = 0.01
	rnd.seed = 6
	var at: Vector3 = s.at
	var gate := Vector2(at.x + cos(City.GATE) * 900, at.z + sin(City.GATE) * 610)
	var start: Vector2 = s.road
	var bend: float = s.get("bend", 170.0)
	for i in 14:
		var t := i / 13.0
		var far := pow(t, 1.5)
		road.append(start.lerp(gate, far) + Vector2(sin(t * TAU * 1.25) * bend * sin(t * PI) * smoothstep(0.12, 0.4, t), 0))
	if s.has("ruins"):
		road.clear()
		for p in ROAD:
			road.append(Vector2(p[0], p[1]))
		road.append(gate)
	var from: Vector2 = s.river
	var mouth := Vector2(at.x - 1250, at.z + 60)
	for i in 14:
		var t := i / 13.0
		river.append(from.lerp(mouth, t) + Vector2(sin(t * TAU * 1.1 + 0.6) * 250 * sin(t * PI), 0))


func lip(x: float) -> float:
	return shot.lip + smoothstep(shot.get("arm_at", 60.0), 190, x) * shot.get("arm", 0.0) + smoothstep(-20, -140, x) * shot.get("arm_left", 0.0) + noise.get_noise_2d(x * 5.0, 40) * 2.2 + noise.get_noise_2d(x * 1.1, 80) * 4.0


func high(x: float, z: float) -> float:
	var d := -z
	var at: Vector3 = shot.at
	var base: float = at.y
	if shot.has("ruins"):
		return mapped(x, z)
	var top := noise.get_noise_2d(x * 2, z * 2) * 0.12
	var from_city := (Vector2(x - at.x, z - at.z) * Vector2(0.78, 1.0)).length()
	var roll := noise.get_noise_2d(x * 0.32, z * 0.32) * 34 + noise.get_noise_2d(x * 1.1, z * 1.1) * 8
	var flat_ground := base + roll * smoothstep(720, 1500, from_city) + 2.0
	# Valley sides close the view left and right.
	var line := lerpf(0.0, at.x, clampf(d / -at.z, 0, 1.6))
	var side := smoothstep(shot.valley, shot.valley + 1500, absf(x - line))
	flat_ground += side * (260 + noise.get_noise_2d(x * 0.2, z * 0.2) * 420 + noise.get_noise_2d(x * 0.9, z * 0.9) * 90)
	for i in 13:
		var a := river[i]
		var b := river[i + 1]
		if minf(a.y, b.y) - 90 < z and maxf(a.y, b.y) + 90 > z:
			var off := Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b).distance_to(Vector2(x, z))
			flat_ground = lerpf(base - 6, flat_ground, smoothstep(20, 90, off))
	if d < lip(x):
		return top
	var fall := clampf((d - lip(x)) / float(shot.fall), 0, 1)
	var steep: float = lerpf(pow(fall, 0.55), smoothstep(0.0, 1.0, fall), shot.get("soft", 0.0))
	# Rock steps on the cliff.
	return lerpf(top, flat_ground, clampf(steep + noise.get_noise_2d(x * 6, z * 6) * 0.10 * sin(steep * PI), 0, 1))


## The ground of the mapped country: a flat ridge, its edge, then a long fall to the wall with the two hills on it.
func mapped(x: float, z: float) -> float:
	var at: Vector3 = shot.at
	var p := Vector2(x, z)
	# The edge bends a little; beside the lookout the ridge runs on under its trees.
	var d: float = shot.eye.z - z - noise.get_noise_2d(x * 5.0, 40) * 1.6 - smoothstep(9, 60, absf(x)) * 5.0
	var low := 0.0
	for i in FALL.size() - 1:
		if d < FALL[i + 1][0]:
			var t: float = clampf((d - FALL[i][0]) / float(FALL[i + 1][0] - FALL[i][0]), 0, 1)
			low = lerpf(FALL[i][1], FALL[i + 1][1], t)
			break
	var y: float = shot.eye.y - low + noise.get_noise_2d(x * 2, z * 2) * (0.12 if d < 24 else 0.5)
	var off := near_line(p, road)
	var from_city := (Vector2(x - at.x, z - at.z) * Vector2(0.78, 1.0)).length()
	var roll := noise.get_noise_2d(x * 0.32, z * 0.32) * 20 + noise.get_noise_2d(x * 1.1, z * 1.1) * 6
	y += roll * smoothstep(60, 420, off) * smoothstep(260, 600, d) * smoothstep(720, 1300, from_city)
	y += hill(p, FLOWER_HILL, 17, 7.0) + hill(p, SWING_HILL, 34, 11.0)
	var line := lerpf(0.0, at.x, clampf(-z / -at.z, 0, 1.6))
	var side := smoothstep(shot.valley, shot.valley + 1500, absf(x - line))
	return y + side * (260 + noise.get_noise_2d(x * 0.2, z * 0.2) * 420 + noise.get_noise_2d(x * 0.9, z * 0.9) * 90)


func hill(p: Vector2, at: Vector2, wide: float, tall: float) -> float:
	var t := p.distance_to(at) / wide
	return tall * exp(-t * t * 1.4)


## How far a point is from the nearest bank. Below zero is water.
func from_water(p: Vector2) -> float:
	var best := ((p - Vector2(POND.x, POND.y)) / Vector2(POND.z, POND.w)).length() * 13.0 - 13.0
	for k in 3:
		best = minf(best, near_line(p, bed(k)) - WATER_WIDE[k])
	return best


func bed(k: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in WATER[k]:
		out.append(Vector2(p[0], p[1]))
	return out


func ground() -> ArrayMesh:
	var f := Faces.new()
	var rows := []
	var z := 40.0
	while z > -6400:
		rows.append(z)
		if shot.has("ruins"):
			z -= 0.8 if z > -60 else maxf(2.0, -z * 0.02)
		else:
			z -= 1.3 if z > -shot.lip - 14 else maxf(5.0, -z * 0.026)
	var columns := 150
	var points := []
	for zz in rows:
		var line := []
		for i in columns + 1:
			var u := float(i) / columns * 2 - 1
			var x: float = u * (0.35 + 0.65 * absf(u)) * (70 + maxf(0, -zz) * 1.15) + shot.at.x * clampf(-zz / 4000.0, 0, 1) * 0.6
			line.append(Vector3(x, high(x, zz), zz))
		points.append(line)
	for j in rows.size() - 1:
		for i in columns:
			var a: Vector3 = points[j][i]
			var b: Vector3 = points[j][i + 1]
			var c: Vector3 = points[j + 1][i + 1]
			var d: Vector3 = points[j + 1][i]
			for t in [[a, b, c], [a, c, d]]:
				var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
				f.st.set_normal(n if n.y > 0 else -n)
				for p in t:
					f.st.add_vertex(p)
	return f.st.commit()


func from_wall(p: Vector3) -> float:
	return ((Vector2(p.x - shot.at.x, p.z - shot.at.z)) * Vector2(0.78, 1.0)).length()


func near_line(p: Vector2, line: PackedVector2Array) -> float:
	var best := 1e9
	for i in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return best


## Mountains a long way behind, broken by haze.
func peaks() -> ArrayMesh:
	var f := Faces.new(5)
	f.tile = 400
	for i in 46:
		var a := lerpf(-1.1, 1.1, i / 45.0) + f.rnd.randf_range(-0.02, 0.02)
		var far := f.rnd.randf_range(6800, 8800)
		var h := f.rnd.randf_range(260, 620) * (0.6 + 0.6 * absf(a))
		var wide := h * f.rnd.randf_range(1.5, 2.3)
		f.ring(Vector3(sin(a) * far, shot.at.y - 60, -cos(a) * far), wide, wide * 0.06, h, 7, Faces.CLIFF, 0.9, 1.1, false, Vector3(f.rnd.randf_range(-0.3, 0.3) * h, 0, 0))
	return f.done()


## Everything people left in the valley: a broken aqueduct, ruins, farms, carts on the road.
func works() -> ArrayMesh:
	var f := Faces.new(8)
	var at: Vector3 = shot.at
	var foot := func(p: Vector3) -> float: return high(p.x, p.z)
	if shot.has("aqueduct"):
		var a: Vector2 = shot.aqueduct
		var b := Vector2(at.x - 700, at.z + 400)
		var count := 12
		for i in count:
			var p := a.lerp(b, float(i) / count)
			var q := a.lerp(b, float(i + 1) / count)
			var y: float = at.y + 92
			var spans := roundi(p.distance_to(q) / 52.0)
			var gaps := [2] if i == 2 else [1, 2] if i == 5 else []
			f.bridge(Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), 15, p.distance_to(q) / spans, Faces.RAMPART, foot, gaps, 1.15)
	if shot.has("ruins"):
		ruins(f)
		swing(f)
	for k in 0 if shot.has("ruins") else shot.get("farms", 30):
		var t := rnd.randf_range(shot.get("farms_from", 0.12), 0.62)
		var r := road[int(t * 13)].lerp(road[int(t * 13) + 1], fmod(t * 13, 1.0))
		var middle := r + Vector2(rnd.randf_range(-1, 1), rnd.randf_range(-0.5, 0.5)) * rnd.randf_range(40, 620)
		if near_line(middle, river) < 70:
			continue
		for j in rnd.randi_range(3, 9):
			var p := middle + Vector2(rnd.randf_range(-46, 46), rnd.randf_range(-36, 36))
			var dead := from_wall(Vector3(p.x, 0, p.y)) < 1250
			if near_line(p, road) < 14:
				continue
			f.tile = 30
			f.home(Vector3(p.x, high(p.x, p.y) - 2, p.y), Vector3(rnd.randf_range(9, 15), rnd.randf_range(7, 10), 8), rnd.randf() * TAU, Faces.GUILD_WALL, Faces.SLUM_ROOF, 6, 0, 0.8 if dead else 1.1)
		if k % 5 == 0:
			f.tower(Vector3(middle.x, high(middle.x, middle.y), middle.y), 4.5, 30, Faces.GUILD_WALL, Faces.SLUM_ROOF, 5.0, 6)
	if shot.has("posts"):
		# Dead lamps beside the road, one after the other to the gate.
		for k in 34:
			var d: float = 34 + k * 46
			for i in 13:
				if -road[i + 1].y >= d and -road[i].y < d:
					var r := road[i].lerp(road[i + 1], (d + road[i].y) / (road[i].y - road[i + 1].y))
					var p := Vector3(r.x + 5.0 + d * 0.012, 0, -d)
					p.y = high(p.x, p.z) - 0.3
					var lean := Vector3(f.rnd.randf_range(-0.7, 0.7), 0, 0)
					var h := f.rnd.randf_range(5.2, 6.4) * (1.0 + d / 1400.0)
					f.tile = 6
					f.ring(p, 0.12 + d * 0.0005, 0.08 + d * 0.0004, h, 5, Faces.IRON, 0.8, 1.0, true, lean)
					f.block(p + Vector3.UP * h + lean + Vector3(-0.5, 0, 0), Vector3(1.5 + d * 0.0015, 0.16 + d * 0.0004, 0.16), 0, Faces.IRON, 1, 1)
					f.ring(p + Vector3.UP * (h - 0.75) + lean + Vector3(-1.05, 0, 0), 0.2, 0.3 + d * 0.0005, 0.7, 5, Faces.IRON, 1.0, 1.2)
	f.tile = 30
	for k in 0 if shot.has("ruins") else 11:
		# Old standing walls from before the city.
		var p := Vector2(rnd.randf_range(-700, 900), rnd.randf_range(-700, -1800))
		for j in 5:
			var q := p + Vector2(j * 13, rnd.randf_range(-4, 4))
			f.ring(Vector3(q.x, high(q.x, q.y) - 3, q.y), 3.2, 2.7, rnd.randf_range(6, 30), 6, Faces.RAMPART, 0.6, 1.0)
	for k in 0 if shot.has("ruins") else 26:
		var t := rnd.randf_range(0.25, 0.97)
		var r := road[int(t * 13)].lerp(road[int(t * 13) + 1], fmod(t * 13, 1.0))
		if -r.y < shot.get("carts_from", 0.0):
			continue
		var y := high(r.x, r.y)
		f.block(Vector3(r.x, y + 1.0, r.y), Vector3(2.4, 1.0, 4.6), 0.3, Faces.SLUM_WALL, 0.7, 0.9)
		f.home(Vector3(r.x, y + 2.0, r.y), Vector3(4.6, 1.1, 2.6), 0.3 + PI * 0.5, Faces.PALACE if k % 3 else Faces.SLUM_ROOF, Faces.PALACE if k % 3 else Faces.SLUM_ROOF, 1.2)
		for s in [-1, 1]:
			f.block(Vector3(r.x + s * 1.3, y, r.y), Vector3(0.3, 1.6, 1.6), 0.3, Faces.SLUM_ROOF, 0.6, 0.8)
		f.block(Vector3(r.x + 1.3, y + 0.8, r.y - 5.2), Vector3(1.0, 1.3, 2.6), 0.3, Faces.BRICK, 0.6, 0.9)
	return f.done()


func shade(x: float, z: float, wide: float, deep: float) -> void:
	var y := high(x, z)
	var tilt := Vector3(high(x - 2, z) - high(x + 2, z), 4, high(x, z - 2) - high(x, z + 2)).normalized()
	var side := Vector3.RIGHT.slide(tilt).normalized()
	shades.append([Transform3D(Basis(side * wide, tilt, side.cross(tilt) * deep), Vector3(x, y, z) + tilt * (0.05 - z * 0.0009)), Color.WHITE])


## Points on the road, by distance from the camera.
func road_at(d: float) -> Vector2:
	for i in 13:
		if -road[i + 1].y >= d and -road[i].y < d:
			return road[i].lerp(road[i + 1], (d + road[i].y) / (road[i].y - road[i + 1].y))
	return road[13]


## What the maps have standing: the fallen farmhouse, the waystation and its yard, the road's markers. Near the wall, a few walls no one can name.
func ruins(f: Faces) -> void:
	shell(f, on_ground(FARMHOUSE, -0.5), 0.62, -0.35)
	rubble(f, on_ground(FARMHOUSE + Vector2(-5.5, 2.5)), 1.5, 6)
	for part in [[Vector2.ZERO, 1.0, 0.2], [Vector2(17, -7), 0.7, 2.3]]:
		shell(f, on_ground(WAYSTATION + part[0], -0.6), part[1], part[2])
	f.tile = 14
	for wall in [[-9, 5, 3, 9, 1.8, 1.0], [6, 9, 21, 7, 1.4, 2.0], [22, 5, 27, -5, 2.2, 0.8]]:
		broken_wall(f, on_ground(WAYSTATION, -0.4), Basis(), Vector2(wall[0], wall[1]), Vector2(wall[2], wall[3]), wall[4], wall[5], 1.4)
	for spot in [[880, 130], [960, -170], [1060, 210], [1120, -60], [1180, 330]]:
		var r := road_at(spot[0])
		for j in 3:
			var p := r + Vector2(spot[1] + f.rnd.randfn(0, 1) * 46, f.rnd.randfn(0, 1) * 26)
			if near_line(p, road) > 20:
				shell(f, on_ground(p, -0.6), 1.5)
	for m in [[218, 1], [258, -1], [318, -1], [372, 1]]:
		waystone(f, m[0], m[1])


func on_ground(p: Vector2, sink := 0.0) -> Vector3:
	return Vector3(p.x, high(p.x, p.y) + sink, p.y)


## Stones round a point, half sunk, no two alike.
func rubble(f: Faces, at: Vector3, spread: float, many: int) -> void:
	f.tile = 14
	for k in many:
		var a := f.rnd.randf() * TAU
		var out := sqrt(f.rnd.randf()) * spread
		var big := spread * f.rnd.randf_range(0.12, 0.36)
		var p := at + Vector3(cos(a) * out * 1.4, 0, sin(a) * out)
		p.y = high(p.x, p.z) - big * 0.35
		f.ring(p, big, big * f.rnd.randf_range(0.35, 0.7), big * f.rnd.randf_range(0.6, 1.2), 5, Faces.FOOTING, 0.7, 1.35, true, Vector3(f.rnd.randf_range(-0.3, 0.3), 0, f.rnd.randf_range(-0.3, 0.3)) * big, a)
	shade(at.x, at.z, spread * 1.7, spread * 1.2)


func waystone(f: Faces, d: float, side: int) -> void:
	var r := road_at(d)
	var big := 1.0 + d / 420.0
	var p := Vector3(r.x + side * (3.6 + d * 0.012), 0, -d)
	p.y = high(p.x, p.z) - 0.4
	f.tile = 5.0 * big
	var lean := Vector3(-side * 0.22, 0, 0.05) * big
	# Worn round at the shoulders, miles cut in the face.
	f.ring(p, 0.62 * big, 0.55 * big, 1.5 * big, 7, Faces.FOOTING, 0.95, 1.5, false, lean, 0.3)
	f.ring(p + Vector3.UP * 1.5 * big + lean, 0.55 * big, 0.46 * big, 0.55 * big, 7, Faces.FOOTING, 1.5, 1.65, false, lean * 0.3, 0.3)
	f.ring(p + Vector3.UP * 2.05 * big + lean * 1.3, 0.46 * big, 0.12 * big, 0.3 * big, 7, Faces.FOOTING, 1.65, 1.8, true, lean * 0.1, 0.3)
	var face := p + Vector3(0, 1.45 * big, 0.64 * big) + lean
	# Notches count the miles, cut in a row.
	for k in 3:
		var y := -0.05 - k * 0.2
		f.pane(face + Vector3(-0.24, y - 0.035, 0) * big, face + Vector3(0.24, y - 0.035, 0) * big, face + Vector3(0.24, y + 0.035, 0) * big, face + Vector3(-0.24, y + 0.035, 0) * big, face - Vector3(0, 0, 9), Faces.FOOTING, f.grey(0.4), f.grey(0.4))
	shade(p.x - 0.3 * big, p.z + 0.1, 1.5 * big, 0.8 * big)


## Torn banners on leaning poles, both sides of the road. The cloth is its own mesh, so that it can move.
func banners() -> Array:
	var poles := Faces.new(19)
	var cloth := Faces.new(20)
	for m in [[212, -1], [262, 1], [306, -1], [366, -1], [640, 1], [820, -1]]:
		var d: float = m[0]
		var r := road_at(d)
		var big := 0.85 + d / 420.0
		var p := Vector3(r.x + m[1] * (4.2 + d * 0.02), 0, -d)
		p.y = high(p.x, p.z) - 0.4
		var tall := poles.rnd.randf_range(5.4, 6.8) * big
		var lean := Vector3(-m[1] * poles.rnd.randf_range(0.5, 1.2), 0, -0.3) * big
		poles.tile = 5
		poles.beam(p, p + Vector3.UP * tall + lean, 0.17 * big, Faces.PLANKS, 1.0)
		var top := p + (Vector3.UP * tall + lean) * 0.95
		var reach: float = 1.5 * big * -m[1]
		poles.beam(top - Vector3(reach * 0.15, 0, 0), top + Vector3(reach, 0.1 * big, 0), 0.12 * big, Faces.PLANKS, 1.0)
		shade(p.x, p.z, 0.8 * big, 0.4 * big)
		var strips := 4
		for s in strips:
			var x0: float = reach * (0.08 + 0.9 * s / strips)
			var x1: float = reach * (0.08 + 0.9 * (s + 1) / strips)
			var drop: float = [3.1, 2.2, 2.7, 1.5][(s + int(d)) % 4] * big
			for k in 5:
				var t0 := k / 5.0
				var t1 := (k + 1) / 5.0
				var pinch := 0.35 if k == 4 else 0.0
				var q := [top + Vector3(lerpf(x0, x1, pinch), -drop * t1, 0), top + Vector3(lerpf(x1, x0, pinch), -drop * t1, 0), top + Vector3(x1, -drop * t0, 0), top + Vector3(x0, -drop * t0, 0)]
				cloth.tile = 6.0 * big
				var dye := Color(0.62, 0.3, 0.24)
				cloth.pane(q[0], q[1], q[2], q[3], top - Vector3(0, 0, 9), Faces.CLOTH, dye * lerpf(1.1, 0.6, t1), dye * lerpf(1.1, 0.6, t0), 0.0)
	return [poles.done(), cloth.done()]


## What is left of one house: a back wall with its gable, one side fallen away in a slope, a doorway, a beam, a chimney.
func shell(f: Faces, at: Vector3, big: float, face := INF) -> void:
	f.tile = 17.0 * big
	var turn := f.rnd.randf_range(-0.7, 0.7) + (PI if f.rnd.randf() < 0.25 else 0.0)
	if face != INF:
		turn = face
	var b := Basis(Vector3.UP, turn).scaled(Vector3.ONE * big)
	var w := f.rnd.randf_range(4.6, 6.4)
	var d := f.rnd.randf_range(3.0, 4.0)
	var h := f.rnd.randf_range(3.6, 4.6)
	var tone := f.rnd.randf_range(1.35, 1.95)
	# Back wall, whole or half, and the gable at one end.
	broken_wall(f, at, b, Vector2(-w, -d), Vector2(w, -d), h, f.rnd.randf_range(1.2, h), tone * 0.8)
	var gable := f.rnd.randf() < 0.65
	broken_wall(f, at, b, Vector2(-w, -d), Vector2(-w, d), h, h if gable else 1.0, tone)
	if gable:
		for s in [-0.45, 0.45]:
			f.pane(at + b * Vector3(-w + s, h, -d), at + b * Vector3(-w + s, h, d), at + b * Vector3(-w + s, h + 3.2, 0), at + b * Vector3(-w + s, h + 3.2, 0), at + b * Vector3(-w - s, h, 0), Faces.PLAIN_ROOF, f.grey(tone * 1.3), f.grey(tone * 1.6))
		for e in [-d, d]:
			f.pane(at + b * Vector3(-w - 0.45, h, e), at + b * Vector3(-w + 0.45, h, e), at + b * Vector3(-w + 0.45, h + 3.2, 0), at + b * Vector3(-w - 0.45, h + 3.2, 0), at + b * Vector3(-w, h, 0), Faces.PLAIN_ROOF, f.grey(tone * 1.7), f.grey(tone * 1.9))
	# The front: a stump, the doorway, a longer stump.
	broken_wall(f, at, b, Vector2(-w, d), Vector2(-1.1, d), f.rnd.randf_range(2.6, 4.0), 2.9, tone * 1.15)
	broken_wall(f, at, b, Vector2(1.1, d), Vector2(w * f.rnd.randf_range(0.5, 1.0), d), 2.9, f.rnd.randf_range(0.4, 1.8), tone * 1.15)
	if f.rnd.randf() < 0.6:
		f.beam(at + b * Vector3(-1.7, 2.8, d), at + b * Vector3(1.7, 2.9, d), 0.55 * big, Faces.PLANKS, 1.0)
	if f.rnd.randf() < 0.75:
		f.beam(at + b * Vector3(-w * 0.7, h * 0.95, -d * 0.6), at + b * Vector3(w * 0.75, 0.2, d * 0.7), 0.5 * big, Faces.PLANKS, 0.95)
	if f.rnd.randf() < 0.5:
		f.prism(at + b * Vector3(w * 0.85, -0.5, -d * 0.5), Vector3(1.7, 6.6, 1.5) * big, turn, Faces.BADBRICK, Vector3(0.2, 0, 0) * big, 0.72, 0.62, 0.95)
	rubble(f, at + b * Vector3(w * 0.6, 0, d * 0.8), 2.6 * big, 7)
	shade(at.x - 1.5 * big, at.z, w * 1.5 * big, d * 1.7 * big)


func broken_wall(f: Faces, at: Vector3, b: Basis, p: Vector2, q: Vector2, h0: float, h1: float, tone: float) -> void:
	var a := at + b * Vector3(p.x, -0.8, p.y)
	var c := at + b * Vector3(q.x, -0.8, q.y)
	var side := (c - a).cross(Vector3.UP).normalized() * 0.45 * b.get_scale().x
	var up := Vector3.UP * b.get_scale().x
	var steps := 3
	var last := h0
	for k in steps:
		var x0 := a.lerp(c, float(k) / steps)
		var x1 := a.lerp(c, (k + 1.0) / steps)
		var next := lerpf(h0, h1, (k + 1.0) / steps) + (f.rnd.randf_range(-0.35, 0.35) if k < steps - 1 else 0.0)
		var m := (x0 + x1) * 0.5
		for s in [-1, 1]:
			f.pane(x0 + side * s, x1 + side * s, x1 + side * s + up * (next + 0.8), x0 + side * s + up * (last + 0.8), m - side * s, Faces.PLAIN_ROOF, f.grey(tone * 0.9), f.grey(tone * 1.55))
		f.pane(x0 - side + up * (last + 0.8), x1 - side + up * (next + 0.8), x1 + side + up * (next + 0.8), x0 + side + up * (last + 0.8), m, Faces.PLAIN_ROOF, f.grey(tone * 1.9), f.grey(tone * 1.9))
		if k == steps - 1:
			f.pane(x1 - side, x1 + side, x1 + side + up * (next + 0.8), x1 - side + up * (next + 0.8), m, Faces.PLAIN_ROOF, f.grey(tone), f.grey(tone * 1.6))
		last = next


## True where a tree would stand between the camera and the road behind it.
func hides_road(p: Vector2) -> bool:
	var line: float = (p.x - shot.eye.x) / (shot.eye.z - p.y)
	for k in 16:
		var r := road_at(-p.y + 20 + k * k * 7.0)
		if absf((r.x - shot.eye.x) / (shot.eye.z - r.y) - line) < 0.013:
			return true
	return false


## Woods thin out and die as they near the wall.
func woods() -> Array:
	var out := []
	var kinds := [[], [], [], []]
	noise.frequency = 0.01
	for i in 15000:
		var d: float = 420.0 + pow(rnd.randf(), 1.25) * 2300.0
		var x: float = rnd.randf_range(-1, 1) * (d * 0.75 + 80)
		var p := Vector2(x, -d)
		var gap := from_wall(Vector3(p.x, 0, p.y)) + noise.get_noise_2d(x, d) * 300
		if noise.get_noise_2d(x * 0.55, d * 0.55 + 300) < 0.1 or gap < 1250 or near_line(p, road) < 20 or from_water(p) < 8 or hides_road(p):
			continue
		var dead := gap < 1560
		if dead and rnd.randf() < 0.75:
			continue
		var tone := rnd.randf_range(0.75, 1.15)
		var s := rnd.randf_range(0.7, 1.2)
		if d < 1300:
			shade(x - s, -d + s, 5.6 * s, 4.0 * s)
		kinds[2 if dead else 0 if rnd.randf() < 0.62 else 1].append([Transform3D(Basis(Vector3.UP, rnd.randf() * TAU).scaled(Vector3(s, s * rnd.randf_range(0.85, 1.2), s)), Vector3(x, high(x, -d) - 1, -d)), Color(tone * 0.42, tone * 0.66, tone * 0.86, 1)])
	for k in 4:
		var f := Faces.new(12 + k)
		f.tile = 22
		if k == 0:
			f.ring(Vector3.ZERO, 0.9, 0.7, 4, 4, Faces.BRICK, 0.6, 0.6, false)
			f.ring(Vector3(0, 3, 0), 3.4, 5.6, 3.4, 7, Faces.LEAVES, 0.42, 0.7, false)
			f.ring(Vector3(0, 6.4, 0), 5.6, 4.2, 3.6, 7, Faces.LEAVES, 0.7, 1.0, false, Vector3(0.6, 0, 0))
			f.ring(Vector3(0.6, 10, 0), 4.2, 0.6, 2.6, 7, Faces.LEAVES, 1.0, 1.25, false)
		elif k == 1:
			for y in 3:
				f.ring(Vector3(0, 2 + y * 4, 0), 4.4 - y * 1.1, 0.5, 6.5, 6, Faces.LEAVES, 0.4 + y * 0.1, 0.75 + y * 0.12, false)
		elif k == 3:
			# A thicket: uneven lobes that lean on each other, flat-footed.
			for b in [[0, 0, 1.0, 1.35], [0.95, 0.2, 0.72, 0.95], [-0.8, 0.35, 0.8, 0.8], [0.3, -0.7, 0.75, 1.1], [-0.35, 0.85, 0.6, 0.6], [1.5, -0.3, 0.45, 0.55]]:
				var at := Vector3(b[0], -0.2, b[1])
				f.ring(at, b[2] * 0.95, b[2], b[3] * 0.45, 6, Faces.LEAVES, 0.35, 0.65, false, Vector3.ZERO, b[0] * 3)
				f.ring(at + Vector3.UP * b[3] * 0.45, b[2], b[2] * 0.62, b[3] * 0.4, 6, Faces.LEAVES, 0.65, 0.95, false, Vector3(0.08, 0, 0), b[0] * 3)
				f.ring(at + Vector3(0.08, b[3] * 0.85, 0), b[2] * 0.62, b[2] * 0.1, b[3] * 0.22, 6, Faces.LEAVES, 0.95, 1.2, false, Vector3.ZERO, b[0] * 3)
		else:
			f.ring(Vector3.ZERO, 1.0, 0.3, 11, 4, Faces.SLUM_ROOF, 0.9, 1.0, false, Vector3(1, 0, 0))
			for b in 4:
				f.ring(Vector3(0.4, 4 + b * 1.6, 0), 0.4, 0.08, 4.5, 3, Faces.SLUM_ROOF, 0.9, 1.0, false, Vector3(cos(b * 2.1) * 4, 0, sin(b * 2.1) * 4))
		out.append(City.multi(f.done(), kinds[k]))
	return out


## The maps' own trees and flowers in the Meadows and along the Old Road, as [model, transform]. They stand thick at the sides, as the maps' edges do.
func plants() -> Array:
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = 21
	for i in 2600:
		var d := r.randf_range(96, 440)
		var x := r.randf_range(-1, 1) * (d * 0.62)
		var p := Vector2(x, shot.eye.z - d)
		var side := absf(x) / d
		if r.randf() > lerpf(0.05, 0.5, smoothstep(0.2, 0.46, side)) + 0.25 * smoothstep(0.1, 0.3, noise.get_noise_2d(x * 1.6, d * 2.4)):
			continue
		if near_line(p, road) < 8 or from_water(p) < 2.5 or hides_road(p):
			continue
		# Nothing stands behind the boys' heads.
		var clear := x / d > -0.17 and x / d < 0.0 and d < 230
		for spot in [[FARMHOUSE, 15], [WAYSTATION, 34], [FLOWER_HILL, 17], [SWING_HILL, 40]]:
			# What stands in front of a landmark counts too.
			var seen: Vector2 = spot[0]
			clear = clear or p.distance_to(seen) < spot[1] or p.y > seen.y and absf(x / d - seen.x / (shot.eye.z - seen.y)) < 0.8 * spot[1] / (shot.eye.z - seen.y)
		if clear:
			continue
		var s := r.randf_range(0.95, 1.35) * (1.0 + d / 700.0)
		out.append([["tree_round_a", "tree_round_b", "conifer_a", "conifer_b", "bush"][r.randi() % 5], Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), on_ground(p, -0.1))])
		shade(x - s * 0.4, p.y + s * 0.3, s * 1.7, s * 1.3)
	for i in 1500:
		var d := r.randf_range(96, 250)
		var p := Vector2(r.randf_range(-0.52, 0.52) * d, shot.eye.z - d)
		if near_line(p, road) > 3.4 and from_water(p) > 1.0:
			out.append([["grass_low_a", "grass_tall_a", "grass_tall_b", "flowers_mixed"][r.randi() % 4], Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(1.0, 1.7)), on_ground(p))])
	for i in 330:
		var p := FLOWER_HILL + Vector2(r.randfn(0, 6.5), r.randfn(0, 6.5))
		out.append([["flowers_red", "flowers_mixed", "fireweed"][r.randi() % 3], Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(2.4, 4.0)), on_ground(p))])
	out.append(["tree_great", Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3.ONE * 3.1), on_ground(SWING_HILL, -0.4))])
	for part in [["outer_bridge_west", 11.5], ["outer_bridge_fallen", 0.0], ["outer_bridge_east", -11.5]]:
		out.append([part[0], Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 2.7), Vector3(FALLEN.x, high(FALLEN.x, FALLEN.y) + (1.6 if part[1] else -0.4), FALLEN.y + part[1]))])
	shade(SWING_HILL.x - 3, SWING_HILL.y + 2, 9, 6)
	return out


## The Meadows' plank bridge, whole, and the Old Road's stone one, fallen in the river.
func bridges() -> ArrayMesh:
	var f := Faces.new(31)
	f.tile = 4.0
	var y := high(BRIDGE.x, BRIDGE.y) + 0.5
	for k in 17:
		var z := BRIDGE.y + 6.8 - k * 0.85
		f.block(Vector3(BRIDGE.x, y - 0.2, z), Vector3(5.4, 0.24, 0.72), f.rnd.randf_range(-0.015, 0.015), Faces.PLANKS, 1.5, 1.8 + 0.3 * (k % 2))
	for s in [-1, 1]:
		f.block(Vector3(BRIDGE.x + s * 2.2, y - 0.75, BRIDGE.y), Vector3(0.5, 0.55, 14.6), 0, Faces.PLANKS, 0.7, 0.9)
	return f.done()


## The swing under the great tree's long branch.
func swing(f: Faces) -> void:
	var foot := on_ground(SWING_HILL)
	f.tile = 5.0
	# The limb the ropes hang from. It leaves the trunk under the crown.
	var root := foot + Vector3(0.2, 7.0, 0.3)
	var tip := foot + Vector3(7.6, 9.6, 1.9)
	f.beam(root, root.lerp(tip, 0.55), 0.85, Faces.PLANKS, 0.75)
	f.beam(root.lerp(tip, 0.5), tip, 0.6, Faces.PLANKS, 0.75)
	for s in [-0.9, 0.9]:
		f.beam(foot + Vector3(5.6 + s, 1.6, 3), root.lerp(tip, (5.2 + s * 0.8) / 7.4), 0.22, Faces.PLANKS, 1.0)
	f.block(foot + Vector3(5.6, 1.4, 3), Vector3(2.4, 0.35, 0.9), 0, Faces.PLANKS, 1.5, 1.7)
