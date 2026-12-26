extends "laundry.gd"
## Builds the old chapel, the ground floor of house M. It takes its small shapes (stick, pool) from the washhouse.
##   python tools/art/lower_ward/rooms/draw_chapel_atlas.py
##   Godot --headless --path . -s tools/art/lower_ward/rooms/chapel.gd
## The room runs from x 0 east and z 0 south, in metres, floor at 0. It lies 32.5 east and 6.5 south of the ward's corner.
## An aisle runs from the door to Aveline between two rows of pews. The long walls are three bays each: a pointed arch with a window in it, and a half column with
## cut-off ribs between two arches.

const CW := 4.0
const CD := 7.0
## Higher than the ward's other rooms. Outside, the chapel's wall also goes on above the first floor of the houses.
const TALL := 3.0
const DEEP := 0.4
## The middle of each bay, and the half columns between them. The three windows to the east lie where the street shows them.
const BAYS := [0.9, 3.48, 6.0]
const PIERS := [2.19, 4.74]


func _initialize() -> void:
	open_atlas()
	for name in ["chapel_floor", "chapel_step", "chapel_dais", "chapel_runner", "chapel_north", "chapel_west", "chapel_east", "chapel_south", "chapel_post",
			"chapel_pew_a", "chapel_pew_b", "chapel_pew_c", "chapel_pew_d", "chapel_rubble", "chapel_altar", "chapel_gifts", "chapel_lamp", "chapel_candles", "chapel_stand", "chapel_stand_b"]:
		save(name, Callable(self, name))
	quit()


func open_atlas() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(HERE + "chapel_regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "chapel_atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_chapel.res", ResourceSaver.FLAG_COMPRESS)
	var atlas: Texture2D = ResourceLoader.load(OUT + "atlas_chapel.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	lit = material(atlas, "chapel_solid.tres", false)
	shining = material(atlas, "chapel_glow.tres", true)
	# What a lamp outside a coloured window carries onto the floor.
	var light := Image.load_from_file(ProjectSettings.globalize_path(HERE + "chapel_light.png"))
	light.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(light), OUT + "chapel_light.res", ResourceSaver.FLAG_COMPRESS)


# ---------------------------------------------------------------- the walls

func south() -> void:
	xf = Transform3D(Basis(Vector3.UP, PI), Vector3(CW, 0, CD))


## How high a pointed opening of half width r and full height top is, at q from its middle.
func point(q: float, r: float, top: float) -> float:
	return top - r * 1.75 + sqrt(maxf(0.0, 4.0 * r * r - pow(absf(q) + r, 2.0))) * 1.75 / 1.7321


## Cut stones along a pointed line of half width r that ends at top: thick wide, out from the wall. Those in gone have fallen, and some are chipped.
func arc(mid: float, r: float, top: float, thick: float, out: float, stones: int, gone := []) -> void:
	for i in stones:
		var worn := rnd.randf() < 0.25
		if i in gone: continue
		var a := -r + 2 * r * i / stones
		var b := -r + 2 * r * (i + 1) / stones
		tint = 1.45 + rnd.randf_range(-0.12, 0.12)
		var p := Vector3(mid + a, point(a, r, top), out)
		var q := Vector3(mid + b, point(b, r, top), out)
		var off := Vector3(p.y - q.y, q.x - p.x, 0).normalized() * thick * 0.46
		stick(p + off * (0.75 if worn else 1.0), q + off * (0.75 if worn else 1.0) - (q - p).normalized() * (0.03 if worn else 0.01), thick * (0.76 if worn else 1.0), "king_trim")
	tint = 1.0


## The big blind arch of a bay: its foot on each side rests on a small shaped stone.
func bay(mid: float, gone := []) -> void:
	arc(mid, 0.8, 2.78, 0.16, 0.05, 14, gone)
	for s in [-1, 1]:
		tint = 1.5
		var x: float = mid + s * 0.875
		box(Vector3(x - 0.115, 1.3, 0), Vector3(x + 0.115, 1.38, 0.16), "king_trim")
		box(Vector3(x - 0.085, 1.21, 0), Vector3(x + 0.085, 1.3, 0.11), "king_trim")
		box(Vector3(x - 0.05, 1.13, 0), Vector3(x + 0.05, 1.21, 0.06), "king_trim")
	tint = 1.0


## Fill a square hole above a pointed line, and lay cut stones round it. Holes are [x0, x1, sill, top].
func pointed(o: Array) -> void:
	var mid: float = (o[0] + o[1]) / 2
	var r: float = (o[1] - o[0]) / 2
	arc(mid, r, o[3], 0.12, 0.0, 6 if r < 0.4 else 10)
	# The wall over it goes down in narrow steps that stay behind the cut stones.
	var steps := roundi(r * 32)
	tint = 0.8
	for i in steps:
		var a := -r + 2 * r * i / steps
		var b := -r + 2 * r * (i + 1) / steps
		var y := maxf(point(a, r, o[3]), point(b, r, o[3]))
		if y < o[3] - 0.005: slab(mid + a, mid + b, y, o[3], "limewash", DEEP, false)
	for x in [o[0] - 0.11, o[1]]:
		var y: float = o[2]
		var k := 0
		while y < o[3] - r * 1.75:
			var h := minf(0.27, o[3] - r * 1.75 - y)
			tint = 1.4 + rnd.randf_range(-0.1, 0.1)
			box(Vector3(x - (0.05 if k % 2 and x < mid else 0.0), y, -0.02), Vector3(x + 0.11 + (0.05 if k % 2 and x > mid else 0.0), y + h - 0.012, 0.05), "king_trim")
			y += h
			k += 1
	tint = 1.0


## A chapel wall: old white over the king's stone, a plinth, and a moulding under the ceiling.
func royal(long: float, holes: Array) -> void:
	grime = 1.3
	tint = 0.8
	wall(0, long, TALL, "limewash", holes, 0.0, DEEP)
	tint = 1.0
	grime = 0.0
	var from := 0.0
	for o in holes + [[long, long, 0, 0]]:
		if o[2] < 0.3:
			tint = 1.2
			box(Vector3(from, 0, 0), Vector3(o[0], 0.2, 0.06), "king_trim")
			from = o[1]
	tint = 1.35
	box(Vector3(0, TALL - 0.12, 0), Vector3(long, TALL, 0.07), "king_trim", "dark")
	tint = 1.0


## Where the white has come off: w by h of bare stones, ragged at the edge, from x, y up.
func bare(x: float, y: float, w: float, h: float) -> void:
	var n := roundi(w * 16)
	for i in n:
		var q := absf((i + 0.5) / n * 2 - 1)
		var cut := h * 0.5 * q * q + 0.0625 * rnd.randi_range(0, 2)
		var a := y + (cut if y > 0.3 else 0.0)
		var b := y + h - cut
		if b - a > 0.05:
			tint = 1.15
			face(Vector3(x + i * 0.0625, b, 0.005), Vector3(0.0625, 0, 0), Vector3(0, a - b, 0), Vector3.BACK, "king_wall", false, Vector2(x + i * 0.0625, -b) * PPM)
	tint = 1.0


## A dark stain on the white, w by h from x, y up, strongest at its foot when it is damp and at its top when it is soot.
func stain(x: float, y: float, w: float, h: float, soot := false) -> void:
	var n := roundi(w * 16)
	for i in n:
		var q := absf((i + 0.5) / n * 2 - 1)
		var tall := maxf(0.125, h * (1.0 - 0.6 * q * q) - 0.0625 * rnd.randi_range(0, 3))
		for k in 2:
			var part := tall if k == 0 else tall * 0.55
			tint = [0.6, 0.47][k]
			var foot := y + (tall - part if soot else 0.0)
			face(Vector3(x + i * 0.0625, foot + part, 0.003 + k * 0.001), Vector3(0.0625, 0, 0), Vector3(0, -part, 0), Vector3.BACK, "limewash", false, Vector2(x + i * 0.0625, -y) * PPM)
	tint = 1.0


## A half column. Three ribs spring from it toward the vault that is gone, and end where the ceiling is cut.
func pier(x: float, ribs := [-1, 0, 1]) -> void:
	tint = 1.4
	box(Vector3(x - 0.17, 0, 0), Vector3(x + 0.17, 0.3, 0.2), "king_trim")
	turned(x, 0.04, [[0.3, 0.14], [0.36, 0.105], [1.46, 0.1]], "king_trim", "", 12)
	turned(x, 0.04, [[1.46, 0.11], [1.5, 0.15], [1.54, 0.12], [1.66, 0.19]], "king_trim", "king_trim", 12)
	box(Vector3(x - 0.2, 1.65, 0), Vector3(x + 0.2, 1.73, 0.23), "king_trim")
	for s in ribs:
		var last := Vector3(x + s * 0.09, 1.7, 0.1)
		for i in range(1, 6):
			var t := i / 5.0 * 0.72
			var far := 2.1 * (1.0 - cos(t))
			tint = 1.45 + rnd.randf_range(-0.1, 0.1)
			var next := Vector3(x + s * (0.09 + far * 0.85), 1.7 + 1.9 * sin(t), 0.1 + far * (0.6 if s else 1.0))
			stick(last, next + (next - last).normalized() * 0.015, 0.12, "king_trim")
			last = next
	tint = 1.0


## What closes an opening, set back in the wall: brick, boards, or old glass. Brick can reach part of the way up in front of glass.
func closed(o: Array, how: String, high := 1.0) -> void:
	var w: float = o[1] - o[0]
	var h: float = o[3] - o[2]
	if how.begins_with("glass"):
		sheet(Vector3(o[0], o[3], -0.2), Vector3(w, 0, 0), Vector3(0, -h, 0), how, true)
	if how == "brick" or high < 1.0:
		tint = 0.95
		face(Vector3(o[0], o[2] + h * high, -0.14), Vector3(w, 0, 0), Vector3(0, -h * high, 0), Vector3.BACK, "brick")
		if high < 1.0: face(Vector3(o[0], o[2] + h * high, -0.2), Vector3(w, 0, 0), Vector3(0, 0, 0.06), Vector3.UP, "brick")
		# A brick or two never fitted.
		for q in [[0.1, 0.42], [0.3, 0.2]]: box(Vector3(o[0] + q[0], o[2] + h * high * q[1], -0.14), Vector3(o[0] + q[0] + 0.13, o[2] + h * high * q[1] + 0.06, -0.11), "brick_a")
	elif how == "boards":
		# Grey light at the edges of the boards.
		tint = 1.0
		face(Vector3(o[0], o[3], -0.3), Vector3(w, 0, 0), Vector3(0, -h, 0), Vector3.BACK, "steel", true)
		for i in 5:
			var held := xf
			xf = xf * Transform3D(Basis(Vector3.BACK, rnd.randf_range(-0.05, 0.05)), Vector3((o[0] + o[1]) / 2, o[2] + 0.13 + i * 0.255, -0.12))
			box(Vector3(-w / 2 - 0.02, -0.112, 0), Vector3(w / 2 + 0.02, 0.112, 0.035), "patch" if i % 2 else "beam")
			xf = held
	# The sill slopes in.
	tint = 1.4
	box(Vector3(o[0] - 0.08, o[2] - 0.08, -0.12), Vector3(o[1] + 0.08, o[2] + 0.01, 0.08), "king_trim")
	tint = 1.0


## The end of a wall where the room is cut open.
func ends(x: float, side: int) -> void:
	face(Vector3(x + side * 0.004, TALL, -DEEP - 0.002), Vector3(0, 0, DEEP + 0.003), Vector3(0, -TALL - 0.18, 0), Vector3(side, 0, 0), "dark")


const NICHE := [1.25, 2.75, 0.0, 2.72]


func chapel_north() -> void:
	var holes := [[0.32, 0.88, 1.0, 2.3], NICHE, [3.12, 3.68, 1.0, 2.3]]
	royal(CW, holes)
	for o in holes: pointed(o)
	closed(holes[0], "glass_a")
	closed(holes[2], "glass_b")
	tint = 0.75
	face(Vector3(NICHE[0], NICHE[3], -0.36), Vector3(NICHE[1] - NICHE[0], 0, 0), Vector3(0, -NICHE[3], 0), Vector3.BACK, "king_wall")
	# The floor of the niche, level with the raised end of the room.
	tint = 1.6
	box(Vector3(NICHE[0], 0, -0.36), Vector3(NICHE[1], 0.14, 0), "king_trim", "king")
	tint = 1.0
	# Boards over the worst of the glass.
	for q in [[1.32, 0.1], [1.52, -0.07]]: patch(3.4, q[0], 0.72, 0.13, q[1], 0.05)
	stain(0.0, 0.2, 1.1, 0.75)
	stain(0.94, 1.45, 0.19, 0.9, true)
	stain(2.9, 1.45, 0.19, 0.9, true)
	stain(3.0, 0.5, 0.85, 0.42, true)
	bare(0.05, 0.2, 0.9, 0.6)
	bare(3.3, 0.2, 0.7, 0.4)


func chapel_west() -> void:
	west(CD)
	ends(0, -1)
	# x runs south to north here.
	var holes := []
	for z in [6.0, 3.48, 0.9]: holes.append([CD - z - 0.3, CD - z + 0.3, 0.98, 2.38])
	royal(CD, holes)
	for i in 3:
		pointed(holes[i])
		bay(CD - [6.0, 3.48, 0.9][i], [[4], [10, 11], []][i])
	closed(holes[0], "brick")
	closed(holes[1], "glass_b", 0.3)
	closed(holes[2], "glass_a")
	for z in PIERS: pier(CD - z)
	stain(2.5, 0.2, 1.7, 0.7)
	stain(5.0, 0.2, 1.2, 0.6)
	stain(1.0, 2.45, 0.35, 0.42, true)
	stain(5.35, 1.9, 0.3, 0.6)
	bare(0.0, 0.2, 1.2, 0.8)
	bare(1.35, 1.35, 0.4, 0.7)
	bare(2.8, 0.2, 0.7, 0.55)
	bare(3.9, 1.2, 0.3, 0.75)
	bare(4.1, 0.2, 0.6, 0.65)
	bare(5.4, 0.2, 0.6, 0.6)
	bare(6.45, 0.7, 0.5, 0.75)


func chapel_east() -> void:
	east(CW)
	ends(CD, 1)
	var holes := []
	for z in BAYS: holes.append([z - 0.25, z + 0.25, 0.75, 1.98])
	royal(CD, holes)
	for i in 3:
		pointed(holes[i])
		closed(holes[i], ["brick", "boards", "brick"][i])
		bay(BAYS[i], [[], [3], [9, 10]][i])
	for z in PIERS: pier(z)
	stain(0.2, 0.2, 1.4, 0.6)
	stain(3.0, 0.2, 1.5, 0.7)
	bare(1.2, 0.2, 0.8, 0.6)
	bare(3.78, 1.25, 0.4, 0.8)
	bare(2.6, 0.2, 0.6, 0.5)
	bare(5.2, 0.2, 0.6, 0.9)
	bare(6.3, 1.3, 0.4, 0.6)


func chapel_south() -> void:
	south()
	# x runs east to west here: the two windows, then the door.
	var holes := [[0.12, 0.58, 0.75, 1.98], [1.02, 1.48, 0.75, 1.98], [2.0, 3.0, 0.0, 2.02]]
	royal(CW, holes)
	for i in 3: pointed(holes[i])
	closed(holes[0], "brick")
	closed(holes[1], "lit")
	tint = 0.75
	sheet(Vector3(holes[1][0], holes[1][3], -0.24), Vector3(0.46, 0, 0), Vector3(0, -1.23, 0), "lit_arch_a", true)
	tint = 1.0
	# Two leaves of old planks on long hinges. The one on the west is shut, the other stands open a hand's breadth.
	for s in [0, 1]:
		var held := xf
		xf = xf * Transform3D(Basis(Vector3.UP, 0.0 if s else 0.34), Vector3(3.0 if s else 2.0, 0, -0.26))
		var d := -1.0 if s else 1.0
		for i in 4:
			var q := 0.125 * i
			var top := roundf(minf(point(0.5 - q, 0.5, 2.0), point(0.375 - q, 0.5, 2.0)) * 32) / 32
			box(Vector3(minf(d * q, d * (q + 0.12)), 0.02, -0.03), Vector3(maxf(d * q, d * (q + 0.12)), top, 0.02), "boards" if i % 2 else "beam")
		for y in [0.45, 1.15]: box(Vector3(minf(0, d * 0.44), y, 0.02), Vector3(maxf(0, d * 0.44), y + 0.08, 0.035), "iron")
		xf = held
	stain(0.6, 0.2, 1.1, 0.5)
	bare(3.15, 0.2, 0.8, 0.8)
	bare(0.2, 2.3, 1.0, 0.5)
	bare(1.55, 1.0, 0.3, 0.8)


# ---------------------------------------------------------------- the ground

func chapel_floor() -> void:
	# Big slabs, each course shifted by half a one. The middle has been walked smooth and pale.
	for r in 10:
		var z := r * 0.7
		var x := -0.45 if r % 2 else 0.0
		var k := r
		while x < CW - 0.01:
			var a := maxf(0.0, x)
			var b := minf(CW, x + 0.9)
			var walked := 1.0 - clampf(absf((a + b) / 2 - 2.0) / 1.5, 0.0, 1.0)
			tint = 0.88 + 0.45 * walked + rnd.randf_range(-0.14, 0.1)
			face(Vector3(a + 0.012, 0, z + 0.012), Vector3(b - a - 0.024, 0, 0), Vector3(0, 0, 0.676), Vector3.UP, "king_trim" if k % 3 else "king", false, Vector2(rnd.randi_range(0, 3) * 16, rnd.randi_range(0, 3) * 16))
			x += 0.9
			k += 1
	tint = 1.0
	face(Vector3(0, -0.012, 0), Vector3(CW, 0, 0), Vector3(0, 0, CD), Vector3.UP, "soot")
	# Cracked slabs.
	for q in [[1.3, 2.3, 0.5], [2.5, 3.9, 2.4], [1.2, 5.2, -0.4], [2.7, 6.3, 0.9], [0.5, 6.4, 0.2], [2.35, 1.5, 1.9]]:
		var p := Vector2(q[0], q[1])
		for i in 5:
			var a: float = q[2] + rnd.randf_range(-0.6, 0.6)
			var d := Vector2(cos(a), sin(a)) * rnd.randf_range(0.07, 0.14)
			var side := Vector2(-d.y, d.x).normalized() * (0.009 - 0.0014 * i)
			quad([Vector3(p.x - side.x, 0.004, p.y - side.y), Vector3(p.x + d.x - side.x, 0.004, p.y + d.y - side.y), Vector3(p.x + d.x + side.x, 0.004, p.y + d.y + side.y), Vector3(p.x + side.x, 0.004, p.y + side.y)], Vector3.UP, "soot", Vector2.ZERO, Vector2.ONE * 4, 0.5, false)
			p += d
	# Grit and flakes of the white along the walls. The middle is swept.
	for i in 150:
		var far := pow(rnd.randf(), 2.2) * 0.55
		var z := rnd.randf_range(1.2, 6.95)
		var at := Vector3(far + 0.07 if i % 2 else CW - far - 0.07, 0.025 if z > 1.75 and z < 5.75 else 0.0, z)
		if i % 5 == 0: at = Vector3(rnd.randf_range(2.2, 3.9) if i % 2 else rnd.randf_range(0.1, 0.85), 0, CD - 0.05 - far * 0.7)
		var s := rnd.randf_range(0.012, 0.034)
		put(at, rnd.randf() * TAU)
		tint = rnd.randf_range(0.6, 1.0)
		box(Vector3(-s, 0, -s * 0.7), Vector3(s, s * 0.6, s * 0.7), "limewash" if i % 3 else "king_trim")
	north()
	tint = 1.0
	# The pews stand on low floors of boards.
	for x in [0.0, 2.95]: box(Vector3(x, 0, 1.75), Vector3(x + 1.05, 0.025, 5.75), "patch")
	# The cut edge of the ground.
	box(Vector3(0, -0.18, CD), Vector3(CW, 0, CD + 0.06), "damp_a")
	for x in [-0.06, CW]: box(Vector3(x, -0.18, 0), Vector3(x + 0.06, 0, CD), "damp_a")


## The worn doorstep. It stays when the wall is out of the way.
func chapel_step() -> void:
	tint = 1.2
	box(Vector3(0.9, 0, CD - 0.02), Vector3(2.1, 0.03, CD + 0.34), "damp_a", "flag")
	tint = 1.0


## The raised end of the room, and the block the statue stands on: its top is 0.45 up, at x 2, z 0.33.
func chapel_dais() -> void:
	tint = 1.7
	box(Vector3(0, 0, 0), Vector3(CW, 0.138, 1.0), "king_trim", "soot")
	# Its slabs, with open joints.
	for r in 3:
		for i in 6:
			var a := maxf(0.0, i * 0.8 - 0.4 * (r % 2))
			var b := minf(CW, i * 0.8 - 0.4 * (r % 2) + 0.8)
			if b <= a: continue
			tint = 1.75 + rnd.randf_range(-0.15, 0.15)
			face(Vector3(a + 0.01, 0.14, r * 0.3334), Vector3(b - a - 0.02, 0, 0), Vector3(0, 0, 0.316 if r < 2 else 0.3334), Vector3.UP, "king", false, Vector2(rnd.randi_range(0, 3) * 5, rnd.randi_range(0, 2) * 5))
	tint = 1.45
	box(Vector3(0.55, 0, 1.0), Vector3(CW - 0.55, 0.07, 1.12), "king_trim", "king_trim")
	box(Vector3(1.55, 0.14, 0.0), Vector3(2.45, 0.2, 0.74), "king_trim")
	box(Vector3(1.6, 0.2, 0.0), Vector3(2.4, 0.4, 0.7), "king_trim")
	box(Vector3(1.56, 0.4, 0.0), Vector3(2.44, 0.45, 0.73), "king_trim")
	tint = 1.0


## A long threadbare cloth from the door to the step, 0.75 wide: ragged edges, two holes to the stone, its near end in strips.
func chapel_runner() -> void:
	const CELL := 0.0625
	var holes := [[9.4, 21.0, 1.9, 2.6], [3.0, 54.0, 1.6, 2.2], [6.8, 70.0, 1.3, 1.7]]
	var left := 0
	var right := 0
	for r in 77:
		if r % 2 == 0:
			left = clampi(left + rnd.randi_range(-1, 1), 0, 1)
			right = clampi(right + rnd.randi_range(-1, 1), 0, 1)
		var from := -1
		for i in 13:
			var there := i >= left and i < 12 - right
			for h in holes: there = there and pow((i - h[0]) / h[2], 2) + pow((r - h[1]) / h[3], 2) > 1.0
			if r > 71: there = there and r - 71 <= (i * 7 + i / 3) % 6
			if there and from < 0: from = i
			if not there and from >= 0:
				var x := 1.635 + 0.02 * sin(r * CELL * 1.7) + from * CELL
				var w := (i - from) * CELL
				tint = 0.84
				face(Vector3(x, 0.008, 1.16 + r * CELL), Vector3(w, 0, 0), Vector3(0, 0, CELL), Vector3.UP, "runner", false, Vector2(from * 4, r * 4))
				from = -1
	tint = 1.0


# ---------------------------------------------------------------- what stands in it

## A rough post that holds the houses up: on a foot of planks, wedged, with one brace toward +Z.
func chapel_post() -> void:
	box(Vector3(-0.2, 0, -0.15), Vector3(0.2, 0.06, 0.15), "patch")
	post(0, 0, TALL, 0.17, "beam")
	box(Vector3(-0.1, TALL - 0.16, -0.5), Vector3(0.1, TALL - 0.01, 0.5), "patch", "dark")
	stick(Vector3(0, 2.3, 0.06), Vector3(0, TALL - 0.12, 0.42), 0.09, "patch")
	for s in [-1, 1]: box(Vector3(s * 0.12 - 0.035, 0.06, -0.06), Vector3(s * 0.12 + 0.035, 0.1, 0.06), "edge")
	for y in [0.3, 1.9]: box(Vector3(-0.092, y, -0.092), Vector3(0.092, y + 0.04, 0.092), "iron")


## The shaped end of a pew: a wide foot, a waist, and a round top. x is its middle.
func pew_end(x: float) -> void:
	tint = 1.42
	box(Vector3(x - 0.035, 0, -0.24), Vector3(x + 0.035, 0.44, 0.2), "beam")
	box(Vector3(x - 0.035, 0.44, -0.04), Vector3(x + 0.035, 0.84, 0.2), "beam")
	var held := xf
	xf = xf * Transform3D(Basis.IDENTITY, Vector3(x, 0.84, 0.08))
	turned(0, 0, [[0, 0.045], [0.04, 0.085], [0.1, 0.085], [0.15, 0.03]], "patch", "patch", 8)
	xf = held
	tint = 1.0


## An old pew, 1.06 long, its middle at 0. People sit facing -Z.
func pew(back := true, mended := false, gap := false) -> void:
	tint = 1.35
	box(Vector3(-0.5, 0.38, -0.22), Vector3(0.5, 0.43, 0.14), "patch")
	tint = 1.1
	box(Vector3(-0.48, 0.06, 0.06), Vector3(0.48, 0.38, 0.09), "boards")
	if back:
		for q in ([[-0.5, -0.16], [0.13, 0.5]] if gap else [[-0.5, 0.5]]): box(Vector3(q[0], 0.43, 0.12), Vector3(q[1], 0.76, 0.16), "boards")
		tint = 1.45
		box(Vector3(-0.5, 0.76, 0.08), Vector3(0.5, 0.81, 0.19), "patch")
	if mended:
		tint = 1.4
		box(Vector3(-0.3, 0.5, 0.155), Vector3(0.12, 0.66, 0.185), "floor_b")
		box(Vector3(-0.1, 0.425, -0.23), Vector3(0.24, 0.45, 0.13), "floor_b")
	for x in [-0.495, 0.495]: pew_end(x)


func chapel_pew_a() -> void: pew()


func chapel_pew_b() -> void: pew(true, true)


## A pew that lost its back: the seat and its ends, with the loose rail on the seat.
func chapel_pew_c() -> void:
	pew(false)
	xf = Transform3D(Basis(Vector3.UP, 0.12), Vector3(0, 0.43, -0.03))
	box(Vector3(-0.44, 0, -0.06), Vector3(0.4, 0.04, 0.06), "patch")
	north()


## A pew with a board out of its back and one foot rotted away: a stone and a slip of wood hold that end up.
func chapel_pew_d() -> void:
	xf = Transform3D(Basis(Vector3.BACK, 0.035), Vector3(0, 0.025, 0))
	pew(true, false, true)
	north()
	tint = 1.3
	box(Vector3(0.36, 0, -0.2), Vector3(0.62, 0.035, 0.1), "king_trim")
	tint = 1.0


## Fallen pieces of the vault, swept into a corner: 0.8 by 0.6. The corner is at +X, -Z.
func chapel_rubble() -> void:
	for i in 24:
		var t := i / 23.0
		var s := lerpf(0.15, 0.05, sqrt(t))
		var p := Vector3(0.3 - rnd.randf() * lerpf(0.35, 0.72, t), s * 0.6 + (1.0 - t) * 0.16 * rnd.randf(), -0.2 + rnd.randf() * lerpf(0.2, 0.52, t))
		xf = Transform3D(Basis.from_euler(Vector3(rnd.randf_range(-0.35, 0.35), rnd.randf() * TAU, rnd.randf_range(-0.35, 0.35))), p)
		tint = rnd.randf_range(1.0, 1.35)
		box(Vector3(-s, -s * 0.6, -s * 0.75), Vector3(s, s * 0.6, s * 0.75), "king_trim")
	# One length of rib, with its rounded edge.
	xf = Transform3D(Basis.from_euler(Vector3(0.1, 0.7, 1.2)), Vector3(-0.02, 0.24, 0.08))
	tint = 1.3
	turned(0, 0, [[-0.2, 0.07], [0.22, 0.07]], "king_trim", "king_trim", 8)
	tint = 1.0
	north()


## The table before her: 1.5 by 0.36, 0.72 high, under a white cloth that hangs down in front and at the ends. Two candle stubs stand on it.
func chapel_altar() -> void:
	tint = 1.5
	box(Vector3(-0.62, 0, -0.12), Vector3(0.62, 0.66, 0.1), "king_trim")
	box(Vector3(-0.75, 0.66, -0.18), Vector3(0.75, 0.72, 0.18), "king_trim")
	tint = 0.95
	box(Vector3(-0.77, 0.715, -0.19), Vector3(0.77, 0.732, 0.19), "fine")
	# The cloth is one piece: its hem is higher at one end.
	for i in 12:
		var x := -0.77 + i * 1.54 / 12
		# The hem is torn off in places.
		var low: float = [0.4, 0.42, 0.41, 0.33, 0.37, 0.42, 0.4, 0.42, 0.36, 0.3, 0.38, 0.41][i]
		tint = 0.92 if i % 2 else 1.02
		# Strips of the cloth in an order that shows the mend and each stain once.
		var u: int = [6, 7, 0, 1, 2, 3, 4, 5, 6, 7, 6, 7][i] * 8
		quad([Vector3(x, 0.732, 0.192), Vector3(x + 0.1284, 0.732, 0.192), Vector3(x + 0.1284, 0.732 - low, 0.2 + 0.012 * (i % 2)), Vector3(x, 0.732 - low, 0.2 + 0.012 * ((i + 1) % 2))], Vector3(0.2 if i % 2 else -0.2, 0, 1).normalized(), "altar", Vector2(u, 0), Vector2(u + 8, minf(40, low * 95)), tint, false)
	tint = 0.9
	for s in [-1, 1]: face(Vector3(s * 0.772, 0.732, 0.19 * -s if s < 0 else -0.19), Vector3(0, 0, -0.38 if s < 0 else 0.38), Vector3(0, -0.4, 0), Vector3(s, 0, 0), "altar")
	tint = 1.0
	for x in [-0.6, 0.6]:
		turned(x, 0, [[0.732, 0.05], [0.75, 0.05], [0.76, 0.02], [0.86, 0.018], [0.87, 0.04]], "copper", "copper", 8)
		turned(x, 0, [[0.87, 0.025], [0.96 if x < 0 else 0.91, 0.022]], "wax", "wax", 8)
		runs(x, 0, 0.87, 0.96 if x < 0 else 0.91, 0.027)
		flame(Vector3(x, 0.96 if x < 0 else 0.91, 0), 1.4)


## Small things left at her feet: a loaf on a cloth, a bowl of meal, a folded shirt, a knot of herbs. 0.6 by 0.3.
func chapel_gifts() -> void:
	put(Vector3(-0.16, 0, 0.02), 0.3)
	box(Vector3(-0.15, 0, -0.11), Vector3(0.15, 0.008, 0.11), "shirt")
	put(Vector3(-0.17, 0.008, 0.01), 0.5)
	tint = 1.3
	box(Vector3(-0.09, 0, -0.05), Vector3(0.09, 0.05, 0.05), "crust")
	box(Vector3(-0.07, 0.05, -0.035), Vector3(0.07, 0.07, 0.035), "crust")
	tint = 1.0
	north()
	turned(0.12, 0.05, [[0, 0.04], [0.03, 0.075], [0.06, 0.085]], "pot", "straw", 10)
	put(Vector3(0.1, 0, -0.14), -0.2)
	box(Vector3(-0.09, 0, -0.07), Vector3(0.09, 0.035, 0.07), "wool_brown")
	box(Vector3(-0.085, 0.035, -0.065), Vector3(0.08, 0.06, 0.06), "fine")
	north()
	for i in 7: stick(Vector3(0.27, 0.012 + i * 0.003, 0.0), Vector3(0.23 + i * 0.022, 0.03, 0.17), 0.014, "herb")
	box(Vector3(0.245, 0, 0.04), Vector3(0.3, 0.045, 0.065), "cord")


## An oil lamp: a clay dish on a stub of stone, with one flame. 0.24 high.
func chapel_lamp() -> void:
	tint = 1.3
	box(Vector3(-0.08, 0, -0.08), Vector3(0.08, 0.1, 0.08), "king_trim")
	tint = 1.0
	turned(0, 0, [[0.1, 0.04], [0.12, 0.07], [0.15, 0.085]], "pot", "soot", 10)
	box(Vector3(0.0, 0.135, 0.05), Vector3(0.03, 0.155, 0.11), "pot")
	flame(Vector3(0.012, 0.155, 0.09), 1.2)


func flame(p: Vector3, s: float) -> void:
	box(p + Vector3(-0.012, 0, -0.012) * s, p + Vector3(0.012, 0.045, 0.012) * s, "flame", "", true)
	box(p + Vector3(-0.007, 0.045, -0.007) * s, p + Vector3(0.007, 0.07, 0.007) * s, "flame", "", true)


## Candle ends on a board across two stones, 0.7 wide, 0.4 high. Three burn.
func chapel_candles() -> void:
	tint = 1.25
	for x in [-0.3, 0.16]: box(Vector3(x, 0, -0.1), Vector3(x + 0.15, 0.3, 0.1), "king_trim")
	tint = 1.0
	box(Vector3(-0.36, 0.3, -0.13), Vector3(0.36, 0.34, 0.13), "patch")
	for q in [[-0.28, 0.02, 0.1, 1], [-0.19, -0.06, 0.05, 0], [-0.1, 0.05, 0.13, 0], [-0.02, -0.04, 0.07, 1], [0.09, 0.03, 0.04, 0], [0.17, -0.05, 0.12, 1], [0.27, 0.04, 0.06, 0]]:
		pool(q[0], 0.343, q[1], 0.045, "wax")
		turned(q[0], q[1], [[0.34, 0.026], [0.34 + q[2], 0.022]], "wax", "wax", 8)
		if q[3]: flame(Vector3(q[0], 0.34 + q[2], q[1]), 1.0)


## Wax that ran down a candle from its top and set at its foot.
func runs(x: float, z: float, foot: float, top: float, r: float) -> void:
	pool(x, foot + 0.003, z, r * 2.1, "wax")
	for i in 4:
		var a := i * TAU / 4 + 0.6
		var h: float = (top - foot) * [0.9, 0.5, 0.75, 0.35][i]
		var p := Vector3(x + cos(a) * r, 0, z + sin(a) * r)
		box(p + Vector3(-0.008, top - h, -0.008), p + Vector3(0.008, top - 0.004, 0.008), "wax")


## A tall wooden candle stand, 1.06 high, with a stub on it that ends at top.
func stand(top: float) -> void:
	for i in 3: stick(Vector3(cos(i * TAU / 3) * 0.15, 0, sin(i * TAU / 3) * 0.15), Vector3(0, 0.2, 0), 0.04, "beam")
	tint = 1.15
	turned(0, 0, [[0.12, 0.035], [0.5, 0.025], [0.54, 0.045], [0.58, 0.025], [1.0, 0.025], [1.04, 0.09], [1.06, 0.09]], "patch", "patch", 8)
	tint = 1.0
	turned(0, 0, [[1.06, 0.04], [top, 0.034]], "wax", "wax", 8)
	runs(0, 0, 1.06, top, 0.04)
	flame(Vector3(0, top, 0), 1.6)


func chapel_stand() -> void: stand(1.17)


func chapel_stand_b() -> void: stand(1.12)
