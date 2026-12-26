extends RefCounted
## The rock Aurenthal stands on: the last hill of a range. A steep crag on the north side, one long shoulder that climbs
## to it from the south, spurs that run out under the wall. City space: +X south, +Z toward the ridge, 0 the plain.

## x, z, height. Each line is the crest of a ridge.
const CRESTS := [
	[[730, 80, 16], [610, 50, 104], [490, 20, 196], [350, -10, 268], [160, -60, 338], [-40, -100, 388], [-200, -130, 436], [-300, -140, 412], [-385, -150, 318], [-540, -140, 250], [-700, -120, 196], [-880, -110, 128]],
	# Spurs toward the plain.
	[[-215, -120, 425], [-262, 90, 262], [-300, 300, 128], [-345, 560, 62], [-400, 820, 16]],
	[[150, -60, 325], [178, 130, 232], [160, 330, 130], [120, 480, 40]],
	[[-340, -140, 330], [-500, 40, 176], [-690, 220, 92], [-900, 400, 46], [-1150, 560, 10]],
	[[490, 20, 190], [560, 190, 120], [600, 350, 50]],
	# The range behind.
	[[-230, -140, 400], [-330, -420, 300], [-520, -760, 420], [-430, -1250, 560], [-800, -1900, 760]],
	[[-430, -1250, 560], [300, -1600, 430], [1100, -2100, 560]],
	[[-520, -760, 400], [-1000, -700, 330], [-1700, -900, 480]],
]
## How wide each crest falls away: the crag is far steeper on its north side.
const WIDTHS := [250.0, 120.0, 135.0, 140.0, 130.0, 300.0, 430.0, 300.0]
## Cliff bands: at this height on the plain slope the rock jumps up by so much.
const BANDS := [[172, 46], [300, 52], [418, 66]]
## Lone crags that carry a temple: x, z, height of the top, radius of the temple, and where the bridge from it lands.
const CRAGS := [[112, 128, 484, 21, -66, -40], [-452, 62, 446, 17, -322, -96]]
const CELL := 8.0
const LEFT := -1400
const NEAR := 1000
const COLUMNS := 351
const ROWS := 300

var noise := FastNoiseLite.new()
var grid := PackedFloat32Array()
var road := []
## Places along the road where a ward gate stands.
var gates := []
var marks := []


func _init() -> void:
	noise.seed = 9
	noise.frequency = 0.006
	grid.resize(COLUMNS * ROWS)
	for j in ROWS:
		for i in COLUMNS:
			grid[j * COLUMNS + i] = rock(LEFT + i * CELL, NEAR - j * CELL)
	trace_road()
	grade_road()
	lay_road()
	raise_crags()
	lay_road()


## The bare rock.
func rock(x: float, z: float) -> float:
	var wx := x + noise.get_noise_2d(x * 0.9, z * 0.9) * 60 + noise.get_noise_2d(x * 3.4, z * 3.4) * 20
	var wz := z + noise.get_noise_2d(z * 0.9 + 500, x * 0.9) * 60 + noise.get_noise_2d(z * 3.4 + 90, x * 3.4) * 20
	var p := Vector2(wx, wz)
	var best := 0.0
	for c in CRESTS.size():
		var line: Array = CRESTS[c]
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1])
			var way := Vector2(line[i + 1][0], line[i + 1][1]) - a
			var t := clampf((p - a).dot(way) / way.length_squared(), 0, 1)
			var top := lerpf(line[i][2], line[i + 1][2], t)
			if top <= best:
				continue
			var off := p - a - way * t
			var wide: float = WIDTHS[c]
			if c == 0:
				if off.y > 0:
					wide = lerpf(lerpf(380.0, 170.0, smoothstep(-230, -350, p.x)), 330.0, smoothstep(-420, -560, p.x))
				if off.y < 0:
					wide = 170.0
			var d := off.length() / wide
			var shed := top * exp(-pow(d, 1.25))
			if c == 0:
				shed *= 1.0 - 0.8 * smoothstep(0.62, 0.98, (Vector2(x, z) / Vector2(850, 560)).length()) * smoothstep(0, 200, z)
			best = maxf(best, shed)
	# Gullies run down the slope, and ledges break it.
	var gully := absf(noise.get_noise_2d(x * 2.3 + 40, z * 0.8)) * 2.0
	best *= 1.0 - 0.2 * clampf(0.45 - gully, 0, 1) * smoothstep(20, 120, best)
	var tier := 31.0
	var s := (best + noise.get_noise_2d(x * 0.8, z * 0.8 + 900) * 40) / tier
	var stepped := best + (smoothstep(0.55, 1.0, s - floorf(s)) - (s - floorf(s))) * tier
	# The great cliffs. Each wanders up and down the slope, and fades to a steep bank here and there.
	var jump := 0.0
	for b in BANDS:
		var line: float = b[0] + noise.get_noise_2d(x * 0.55 + b[0], z * 0.55) * 34
		var sharp := lerpf(7.0, 34.0, smoothstep(0.12, 0.4, noise.get_noise_2d(x * 1.1, z * 1.1 + b[0] * 7)))
		jump += b[1] * smoothstep(line - sharp, line + sharp, best)
	best += jump
	stepped += jump
	return maxf(0.0, lerpf(best, stepped, 0.4 * smoothstep(14, 60, best))) + noise.get_noise_2d(x * 9, z * 9) * 3.0 * smoothstep(20, 90, best) - 4.0 * (1.0 - smoothstep(0, 14, best))


## The great road: up from the gate, then along the brink of each cliff in turn, so nothing stands in front of it.
func trace_road() -> void:
	var ramp := {}
	var line := [Vector2(339, 540), Vector2(335, 440), Vector2(220, 412), Vector2(60, 400), Vector2(-70, 372), Vector2(-150, 330)]
	marks.append(line.size() - 1)
	line.append_array(brink(-170, 410, 0))
	marks.append(line.size() - 6)
	# A ramp cut across the face of the second cliff, back to the north, and a short one the other way above it.
	climb_face(line, ramp, 395, 40, 1, 0.0, 1.0)
	marks.append(line.size() - 1)
	line.append_array(brink(20, -120, 1))
	line.append_array([Vector2(-60, 40), Vector2(10, 12), Vector2(20, -40), Vector2(-60, -70)])
	marks.append(line.size() - 1)
	for i in line.size() - 1:
		if i in marks:
			gates.append(road.size())
		var many := maxi(1, int(line[i].distance_to(line[i + 1]) / 9.0))
		for k in many:
			var p: Vector2 = line[i].lerp(line[i + 1], float(k) / many)
			road.append(Vector3(p.x, lerpf(ramp[i], ramp[i + 1], float(k) / many) if ramp.has(i) and ramp.has(i + 1) else 0.0, p.y))


func climb_face(line: Array, ramp: Dictionary, from: float, to: float, band: int, t0: float, t1: float) -> void:
	var foot := 0.0
	for b in band:
		foot += BANDS[b][1]
	foot += BANDS[band][0] - 8
	var many := 12
	for i in many + 1:
		var t := float(i) / many
		var x := lerpf(from, to, t)
		var spots := []
		for target in [foot, foot + BANDS[band][1] + 12]:
			var z := 470.0
			while z > -60 and high(x, z) < target:
				z -= 4
			spots.append(z)
		ramp[line.size()] = foot + lerpf(t0, t1, t) * (BANDS[band][1] + 12)
		line.append(Vector2(x, lerpf(spots[0] + 4, spots[1] - 12, lerpf(t0, t1, t))))


## Points a little way in from the top edge of a cliff band.
func brink(from: float, to: float, band: int) -> Array:
	var top := 0.0
	for b in band + 1:
		top += BANDS[b][1]
	top += BANDS[band][0] + 4
	var depths := []
	var many := 14
	for i in many + 1:
		var z := 470.0
		while z > -40 and high(lerpf(from, to, float(i) / many), z) < top:
			z -= 4
		depths.append(z - 13)
	var out := []
	for i in many + 1:
		var a: float = depths[maxi(0, i - 1)]
		var b: float = depths[mini(many, i + 1)]
		out.append(Vector2(lerpf(from, to, float(i) / many), minf(depths[i], (a + b + depths[i]) / 3.0)))
	return out


func grade_road() -> void:
	for turn in 3:
		var from := PackedFloat32Array()
		for p in road:
			from.append((p.y if p.y > 0 else high(p.x, p.z)) if turn == 0 else p.y)
		for i in road.size():
			var sum := 0.0
			for k in range(-6, 7):
				sum += from[clampi(i + k, 0, road.size() - 1)]
			road[i].y = sum / 13.0
	for i in range(1, road.size()):
		road[i].y = maxf(road[i].y, road[i - 1].y + 0.2)


func raise_crags() -> void:
	for c in CRAGS:
		for j in ROWS:
			for i in COLUMNS:
				var x: float = LEFT + i * CELL
				var z: float = NEAR - j * CELL
				var d := Vector2(x - c[0], z - c[1]).length() + noise.get_noise_2d(x * 4, z * 4) * 16 + sin(atan2(z - c[1], x - c[0]) * 5.0 + c[0]) * 5.0
				if d < 130:
					var k := j * COLUMNS + i
					grid[k] = maxf(grid[k], lerpf(c[2] - 6.0, grid[k], (smoothstep(c[3] * 1.25, c[3] * 1.25 + 22.0, d) + smoothstep(c[3] * 1.25 + 26.0, c[3] * 1.25 + 74.0, d)) * 0.5))


func lay_road() -> void:
	var changed := {}
	for p in road:
		var ci := roundi((p.x - LEFT) / CELL)
		var cj := roundi((NEAR - p.z) / CELL)
		for j in range(cj - 5, cj + 6):
			for i in range(ci - 5, ci + 6):
				var d := Vector2(LEFT + i * CELL - p.x, NEAR - j * CELL - p.z).length()
				var key := j * COLUMNS + i
				if d < 40 and (not changed.has(key) or changed[key][0] > d):
					changed[key] = [d, p.y]
	for key in changed:
		grid[key] = lerpf(changed[key][1], grid[key], smoothstep(11, 38, changed[key][0]))


func high(x: float, z: float) -> float:
	var u := clampf((x - LEFT) / CELL, 0, COLUMNS - 1.01)
	var v := clampf((NEAR - z) / CELL, 0, ROWS - 1.01)
	var i := int(u)
	var j := int(v)
	var k := j * COLUMNS + i
	return lerpf(lerpf(grid[k], grid[k + 1], u - i), lerpf(grid[k + COLUMNS], grid[k + COLUMNS + 1], u - i), v - j)


func at(x: float, z: float) -> Vector3:
	return Vector3(x, high(x, z), z)


## Uphill, as rise per metre.
func climb(x: float, z: float, reach := 9.0) -> Vector2:
	return Vector2(high(x + reach, z) - high(x - reach, z), high(x, z + reach) - high(x, z - reach)) / (reach * 2)


func from_road(x: float, z: float) -> float:
	var best := 1e9
	for p in road:
		best = minf(best, (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z))
	return sqrt(best)


## The lowest and highest ground under a round footprint.
func span(x: float, z: float, r: float) -> Vector2:
	var low := high(x, z)
	var top := low
	for k in 8:
		var h := high(x + cos(TAU * k / 8) * r, z + sin(TAU * k / 8) * r)
		low = minf(low, h)
		top = maxf(top, h)
	return Vector2(low, top)
