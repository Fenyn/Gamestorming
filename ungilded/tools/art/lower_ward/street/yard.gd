extends "market.gd"
## Pallet, bucket, wash trough, barrels, kerbs and pipes.

# ---------------------------------------------------------------- bench, bucket, barrels

## A low pallet: planks on two runners and a thin straw mattress, its top at SIZE.bench.y. It stays empty, because the sick lie
## on it as a sprite.
func sick_bench() -> void:
	var s: Vector3 = SIZE.bench
	var w := s.x / 2
	var d := s.z / 2
	for x in [-w + 0.22, 0.05, w - 0.22]: beam(Vector3(x, 0.035, -d + 0.02), Vector3(x + 0.02, 0.035, d - 0.02), 0.16, 0.07, "timber_b", Vector3.UP, 0.02)
	for k in 4: beam(Vector3(-w + rnd.randf() * 0.05, 0.1, -d + 0.1 + k * 0.2), Vector3(w - rnd.randf() * 0.05, 0.1, -d + 0.1 + k * 0.2), 0.185, 0.06, "timber_a" if k % 2 else "timber_b", Vector3.UP, 0.015)
	block(Vector3(-w + 0.09, 0.12, -d + 0.06), Vector3(w - 0.12, s.y, d - 0.07), "tick", 0.035, 0.012)
	# Straw shows where the ends have come open.
	for x in [-w + 0.08, w - 0.11]: block(Vector3(x - 0.02, 0.125, -d + 0.14), Vector3(x + 0.03, 0.175, d - 0.16), "straw", 0.0, 0.02)


## Where the lane does its washing: thick boards held by iron straps on two sleepers, grey water, a washboard and a wrung cloth.
func wash_trough() -> void:
	var s: Vector3 = SIZE.wash_trough
	var w := s.x / 2
	var d := s.z / 2
	picture(Vector3(-w - 0.35, 0.012, -d - 0.25), Vector3(s.x + 0.7, 0, 0), Vector3(0, 0, s.z + 0.6), "wet")
	for x in [-w + 0.4, w - 0.4]: block(Vector3(x - 0.14, 0, -d), Vector3(x + 0.14, 0.13, d), "timber_b", 0.03, 0.01)
	for side in [-1, 1]:
		var z: float = side * (d - 0.07)
		block(Vector3(-w + 0.03, 0.08, z - 0.055), Vector3(w - 0.03, 0.29, z + 0.055), "timber_b", 0.0, 0.006)
		block(Vector3(-w + 0.02, 0.295, z - 0.065), Vector3(w - 0.04, s.y, z + 0.065), "timber_a", 0.025, 0.006)
		block(Vector3(side * (w - 0.06) - 0.06, 0.08, -d + 0.02), Vector3(side * (w - 0.06) + 0.06, s.y, d - 0.02), "timber_a", 0.025, 0.006)
		for x in [-0.95, 0.0, 0.95]:
			block(Vector3(x - 0.05, 0.1, z + side * 0.07 - 0.015), Vector3(x + 0.05, s.y + 0.01, z + side * 0.07 + 0.015), "iron", 0.0, 0.003)
			block(Vector3(x - 0.05, s.y - 0.01, z - 0.08), Vector3(x + 0.05, s.y + 0.018, z + 0.08), "iron_edge", 0.0, 0.003)
	lay([Vector3(-w + 0.1, s.y - 0.1, -d + 0.1), Vector3(0, s.y - 0.1, -d + 0.1), Vector3(0, s.y - 0.1, d - 0.1), Vector3(-w + 0.1, s.y - 0.1, d - 0.1)], Vector3.UP, "suds", Vector3.RIGHT)
	lay([Vector3(0, s.y - 0.1, -d + 0.1), Vector3(w - 0.1, s.y - 0.1, -d + 0.1), Vector3(w - 0.1, s.y - 0.1, d - 0.1), Vector3(0, s.y - 0.1, d - 0.1)], Vector3.UP, "suds", Vector3.RIGHT)
	# A ribbed board leans on the back rim, a wet cloth hangs over the front one.
	beam(Vector3(-0.35, s.y - 0.16, -0.08), Vector3(-0.35, s.y + 0.2, -d + 0.06), 0.34, 0.035, "timber_edge", Vector3.UP, 0.0)
	for k in 4: beam(Vector3(-0.48, s.y - 0.06 + k * 0.055, -0.13 - k * 0.055), Vector3(-0.22, s.y - 0.06 + k * 0.055, -0.13 - k * 0.055), 0.03, 0.03, "timber_a", Vector3.UP, 0.0)
	cloth([[Vector3(0.4, s.y - 0.08, d - 0.18), Vector3(0.72, s.y - 0.08, d - 0.18)], [Vector3(0.41, s.y + 0.02, d - 0.09), Vector3(0.74, s.y + 0.02, d - 0.09)], [Vector3(0.4, s.y + 0.01, d + 0.03), Vector3(0.75, s.y + 0.01, d + 0.03)], [Vector3(0.43, 0.2, d + 0.06), Vector3(0.74, 0.24, d + 0.05)]], "wash_cloth", Vector3(0, 1, 1))


## Origin on the ground. Heavy staves, two hoops and an iron ear on each side for the handle, which lies over the rim.
func bucket() -> void:
	var r: float = SIZE.bucket.x / 2
	var h: float = SIZE.bucket.y
	var n := 9
	turned([[0, r * 0.76], [h, r]], "staves", "", n)
	turned([[h - 0.03, r + 0.012], [h + 0.012, r + 0.01], [h + 0.013, r - 0.035], [h - 0.07, r - 0.036]], "timber_edge", "water", n)
	for y in [0.05, h - 0.12]: turned([[y, r * lerpf(0.76, 1.0, y / h) + 0.014], [y + 0.05, r * lerpf(0.76, 1.0, (y + 0.05) / h) + 0.014], [y + 0.051, r * 0.8]], "strap", "", n)
	for side in [-1, 1]: beam(Vector3(side * (r + 0.005), h - 0.08, 0), Vector3(side * (r + 0.007), h + 0.065, 0), 0.08, 0.04, "timber_a", Vector3.BACK, 0.0)
	tube(arc(Vector3(0, h + 0.03, 0), Vector3(r + 0.005, 0, 0), Vector3(0, 0.1, r * 0.95), 0, PI, 6), 0.016, "iron_edge", 4, Vector3.UP, false)


func barrel(kind: String) -> void:
	var r: float = SIZE.barrel.x / 2
	var h: float = SIZE.barrel.y
	if kind != "lying":
		barrel_body(r, h, kind)
		return
	for x in [-0.24, 0.24]: beam(Vector3(x, 0.045, -0.3), Vector3(x, 0.045, 0.34), 0.11, 0.09, "timber_b", Vector3.UP, 0.0)
	at(Vector3(-h / 2, r + 0.05, 0), barrel_body.bind(r, h, kind), Vector3(0.5, 0, -PI / 2))
	for z in [-0.25, 0.25]: block(Vector3(-0.3, 0.05, z - 0.07), Vector3(-0.17, 0.16, z + 0.07), "timber_a", 0.0, 0.01)


## An iron hoop: its outer face and its upper edge.
func hoop(y: float, r0: float, r1: float, h := 0.075, region := "strap", stand := 0.016) -> void:
	turned([[y, r0 + stand], [y + h, r1 + stand], [y + h + 0.001, r1 - 0.01]], region, "", 10)


func barrel_body(r: float, h: float, kind: String) -> void:
	var sides := 10
	turned([[0.0, r * 0.8], [h * 0.28, r * 0.965], [h * 0.72, r * 0.965], [h, r * 0.8]], "staves", "", sides)
	# The rim stands above the lid.
	var rim: float = r * 0.8
	var deep := 0.13 if kind == "open" else 0.035
	turned([[h, rim], [h + 0.001, rim - 0.045]], "timber_edge", "", sides)
	turned([[h, rim - 0.045], [h - deep, rim - 0.04]], "dark" if kind == "open" else "timber_edge", "", sides)
	disc(h - deep, rim - 0.04, "water" if kind == "open" else "lid", sides)
	if kind == "lying": at(Vector3.ZERO, disc.bind(0.0, rim, "lid", sides), Vector3(PI, 0, 0))
	hoop(0.05, r * 0.832, r * 0.876)
	hoop(h - 0.125, r * 0.876, r * 0.832)
	if kind != "lying": hoop(h * 0.64, r * 0.965, r * 0.965)
	# On the open one the fourth hoop has gone. Rope does its work.
	if kind == "open": hoop(h * 0.29, r * 0.965, r * 0.965, 0.12, "rope", 0.024)
	else: hoop(h * 0.29, r * 0.965, r * 0.965)

# ---------------------------------------------------------------- the ground

## One metre of kerb along x. Its ends are flush, so runs join.
func kerb(stones: int) -> void:
	var s: Vector3 = SIZE.kerb
	var x := -s.x / 2
	for i in stones:
		var last := i == stones - 1
		var w := s.x / 2 - x if last else s.x / stones * rnd.randf_range(0.8, 1.2)
		var drop := rnd.randf_range(0.0, 0.03)
		block(Vector3(x + 0.006, -0.03, -s.z / 2 + rnd.randf_range(0, 0.02)), Vector3(x + w - 0.006, s.y - drop, s.z / 2 - rnd.randf_range(0, 0.025)), "kerb_a", 0.04, 0.012)
		x += w


func kerb_corner() -> void:
	var s: Vector3 = SIZE.kerb
	block(Vector3(-s.z / 2, -0.03, -s.z / 2), Vector3(0.3, s.y, s.z / 2), "kerb_a", 0.05, 0.012)
	lip_axis = 2
	block(Vector3(-s.z / 2, -0.03, s.z / 2 + 0.01), Vector3(s.z / 2 - 0.01, s.y - 0.02, 0.5), "kerb_a", 0.04, 0.012)
	lip_axis = 0
	block(Vector3(0.31, -0.03, -s.z / 2), Vector3(0.5, s.y - 0.015, s.z / 2 - 0.01), "kerb_a", 0.035, 0.01)

# ---------------------------------------------------------------- pipes

## The distance from the wall to the middle of a pipe.
func off(r: float) -> float:
	return r * 1.02


## A bolted collar round the point c, across the direction d.
func collar(c: Vector3, d: Vector3, r: float) -> void:
	var up := Vector3.BACK if absf(d.z) < 0.9 else Vector3.UP
	var half := 0.035 + r * 0.14
	tube([c - d * half, c + d * half], r * 1.36, "iron_edge", 8, up)
	var side := d.cross(up).normalized()
	for a in [-0.75, 0.05, 0.85]:
		var q := c + (up * cos(a) + side * sin(a)) * r * 1.2
		tube([q - d * (half + 0.022), q + d * (half + 0.022)], 0.022 + r * 0.08, "iron", 4, up)


## A bracket from the wall under the pipe at x.
func hanger(x: float, r: float) -> void:
	tube(arc(Vector3(x, 0, off(r)), Vector3(0, r * 1.1, 0), Vector3(0, 0, r * 1.1), 0, PI, 5), 0.02 + r * 0.05, "iron_edge", 4, Vector3.RIGHT, false)
	block(Vector3(x - 0.05, r, 0), Vector3(x + 0.05, r * 1.7 + 0.04, 0.035), "iron_edge", 0.0, 0.003)


## Runs from the origin to +X, the wall at z 0. The collar stands at its west end, so a run has one at every joint.
func pipe_straight(r: float, region: String) -> void:
	var l: float = SIZE.pipe_length
	var z := off(r)
	soot(Vector3(0.08, -r * 0.7, 0.006), 0.4 + r, 0.7)
	tube([Vector3(0, 0, z), Vector3(l / 2, 0, z), Vector3(l, 0, z)], r, region, 8, Vector3(0, 0.7, 1), false)
	collar(Vector3(0.05, 0, z), Vector3.RIGHT, r)
	hanger(l * 0.55, r)


## Comes in from the west at the origin and goes down.
func pipe_elbow(r: float, region: String) -> void:
	var z := off(r)
	var b := r * 1.7
	soot(Vector3(0.08 + b, -b - 0.12, 0.006), r * 3.2, 0.75)
	tube([Vector3(0, 0, z)] + arc(Vector3(0.08, -b, z), Vector3(b, 0, 0), Vector3(0, b, 0), PI / 2, 0, 4) + [Vector3(0.08 + b, -b - 0.1, z)], r, region, 8, Vector3(0, 0.7, 1), false)
	disc_down(Vector3(0.08 + b, -b - 0.1, z), r)
	collar(Vector3(0.05, 0, z), Vector3.RIGHT, r)
	collar(Vector3(0.08 + b, -b - 0.06, z), Vector3.UP, r)


## The dark inside of an open pipe end that points down.
func disc_down(c: Vector3, r: float) -> void:
	at(c, disc.bind(0.0, r, "dark", 8))


## 0.6 m of pipe with a gate valve, its wheel out to the street.
func pipe_valve(r: float, region: String) -> void:
	var z := off(r)
	tube([Vector3(0, 0, z), Vector3(0.6, 0, z)], r, region, 8, Vector3(0, 0.7, 1), false)
	for x in [0.05, 0.46 if r > 0.1 else 0.43]: collar(Vector3(x, 0, z), Vector3.RIGHT, r)
	at(Vector3(0.26, 0, z), func() -> void:
		turned([[0, r * 1.2], [r * 1.3, r * 1.1], [r * 1.45, r * 0.7], [r * 1.9, r * 0.45]], "iron", "", 6, true)
		tube([Vector3(0, r * 1.8, 0), Vector3(0, r * 2.35 + 0.03, 0)], 0.03, "iron_edge", 4)
		var w := 0.09 + r * 0.9
		var y := r * 2.25 + 0.02
		tube(arc(Vector3(0, y, 0), Vector3(w, 0, 0), Vector3(0, 0, w), 0, TAU, 8), 0.026, "iron_edge", 3, Vector3.UP, false)
		for k in 3: tube([spoke(k, 6) * w + Vector3(0, y, 0), spoke(k + 3, 6) * w + Vector3(0, y, 0)], 0.018, "iron_edge", 3, Vector3.UP, false), Vector3(PI / 2 - 0.25, 0, 0))


## The end of a run: a cowl that turns out over the street and breathes steam from its mouth.
func pipe_vent(r: float, region: String) -> void:
	var z := off(r)
	var c := Vector3(0.12, 0, z + r * 1.6)
	tube([Vector3(0, 0, z)] + arc(c, Vector3(0, 0, -r * 1.6), Vector3(r * 1.6, 0, 0), 0, PI / 2, 4) + [c + Vector3(r * 1.6, -0.02, r * 0.9), c + Vector3(r * 1.6, -0.05, r * 1.5)], [r, r, r, r, r, r, r * 1.05, r * 1.35], region, 8, Vector3.UP, false)
	collar(Vector3(0.05, 0, z), Vector3.RIGHT, r)
	at(c + Vector3(r * 1.6, -0.03, r * 1.15), func() -> void:
		disc(0.0, r * 1.05, "dark", 10)
		for k in 3: tube([Vector3((k - 1) * r * 0.55, 0.01, -r), Vector3((k - 1) * r * 0.55, 0.01, r)], 0.014, "iron_edge", 4), Vector3(PI / 2, 0, 0))


## A wide iron mouth in a ring of stones, low on a wall. The origin is on the wall at the foot of the ring.
func drain_mouth() -> void:
	var c := Vector3(0, 0.4, 0)
	picture(Vector3(-0.6, 0.012, 0.02), Vector3(1.2, 0, 0), Vector3(0, 0, 1.05), "wet_small")
	soot(Vector3(0, 0.36, 0.006), 1.0, 0.36, "soot_wide")
	for k in 9:
		var a := TAU * k / 9.0 + 0.17
		at(c + Vector3(cos(a), sin(a), 0) * 0.31, func() -> void: block(Vector3(-0.085, -0.1, 0), Vector3(0.09, 0.1, 0.1 + 0.03 * (k % 2)), "stone_a" if k % 2 else "stone_b", 0.0, 0.016), Vector3(0, 0, a))
	at(c + Vector3(0, 0, 0.02), func() -> void:
		turned([[0.06, 0.225], [0.22, 0.225], [0.23, 0.27], [0.27, 0.27], [0.27, 0.2], [0.03, 0.19]], "iron_edge", "dark", 10, true), Vector3(PI / 2, 0, 0))
	cloth([[Vector3(-0.12, 0.23, 0.14), Vector3(0.12, 0.23, 0.14)], [Vector3(-0.13, 0.215, 0.29), Vector3(0.13, 0.215, 0.29)], [Vector3(-0.1, 0.09, 0.36), Vector3(0.1, 0.09, 0.36)], [Vector3(-0.12, 0.01, 0.37), Vector3(0.13, 0.01, 0.37)]], "water", Vector3(0, 0.5, 1))
