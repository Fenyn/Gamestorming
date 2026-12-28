extends "kit.gd"
## Builds the washhouse, the ground floor of house T.
##   python tools/art/lower_ward/rooms/draw_wash_atlas.py
##   Godot --headless --path . -s tools/art/lower_ward/rooms/laundry.gd
## The room runs from x 0 east and z 0 south, in metres, floor at 0. It lies 13.3 east and 24.2 south of the ward's corner.

const W := 6.4
const D := 3.6
const H := 2.2
## The arch to the street, in the east wall: z from, z to, height. House T has the same one: z 24.8 to 27.0.
const ARCH := [0.6, 2.8, 2.1]
const DADO := 0.72

var solid: Material
var shine: Material


func _initialize() -> void:
	open_atlas()
	for name in ["laundry_floor", "laundry_step", "laundry_north", "laundry_west", "laundry_east", "laundry_south", "laundry_copper", "laundry_tub", "laundry_trough",
			"laundry_ladder", "laundry_coal", "laundry_mangle", "laundry_butt", "laundry_rack", "laundry_basket_a", "laundry_basket_b", "laundry_basket_c", "laundry_table",
			"laundry_bundle_a", "laundry_bundle_b", "laundry_heap", "laundry_lye", "laundry_soap", "laundry_bats", "laundry_rail", "laundry_cord", "laundry_arm"]:
		save(name, Callable(self, name))
	quit()


## This room has an atlas and materials of its own, so the other rooms' files stay as they are.
func open_atlas() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(HERE + "wash_regions.json"))
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "wash_atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_laundry.res", ResourceSaver.FLAG_COMPRESS)
	var atlas: Texture2D = ResourceLoader.load(OUT + "atlas_laundry.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	lit = material(atlas, "laundry_solid.tres", false)
	shining = material(atlas, "laundry_glow.tres", true)


# ---------------------------------------------------------------- helpers

func south() -> void:
	xf = Transform3D(Basis(Vector3.UP, PI), Vector3(W, 0, D))


## A flat round of something, laid in strips two pixels wide, with its middle at x, y, z.
func pool(x: float, y: float, z: float, r: float, region: String, at := Vector2.ZERO) -> void:
	var n := int(r * 32)
	for i in range(-n, n):
		var q := (i + 0.5) / 32.0
		var half := roundf(sqrt(maxf(0.0, r * r - q * q)) * 32) / 32
		if half > 0: face(Vector3(x - half, y, z + i / 32.0), Vector3(half * 2, 0, 0), Vector3(0, 0, 1 / 32.0), Vector3.UP, region, false, at + Vector2(-half, i / 32.0) * PPM)


## Cloth over a line along x: from x, w wide, its upper edge at y, long metres down, at z. Both sides show. back: how much of it hangs behind the line.
func hang(x: float, y: float, w: float, long: float, z: float, region := "fine", back := 0.0) -> void:
	var n := maxi(2, roundi(w / 0.13))
	var shift := rnd.randi_range(0, 3) * 8.0
	var tip := []
	var out := []
	for i in n + 1:
		out.append(0.028 * (1 if i % 2 else -1) + rnd.randf_range(-0.008, 0.008))
		tip.append(long + rnd.randf_range(-0.035, 0.035))
	for i in n:
		var a := x + w * i / n
		var b := x + w * (i + 1) / n
		for part in [[0.022, tip[i], tip[i + 1], 1.0], [-0.022, back + 0.01 * (i % 3), back + 0.01 * ((i + 1) % 3), -1.0]]:
			if part[1] < 0.05: continue
			var from: float = part[0]
			var rows := ceili(maxf(part[1], part[2]) / 0.8)
			for r in rows:
				var s0 := float(r) / rows
				var s1 := float(r + 1) / rows
				var at := func(px: float, drop: float, sway: float, s: float) -> Vector3: return Vector3(px, y - drop * s, z + from + sway * minf(1.0, s * 1.6))
				var p := [at.call(a, part[1], out[i], s0), at.call(b, part[2], out[i + 1], s0), at.call(b, part[2], out[i + 1], s1), at.call(a, part[1], out[i], s1)]
				var normal := Vector3(0.45 if i % 2 else -0.45, 0.1, part[3]).normalized()
				var u := fposmod(shift + w * i / n * PPM, regions[region][2] - w / n * PPM)
				tint = 0.92 if i % 2 else 1.0
				quad(p, normal, region, Vector2(u, 0), Vector2(u + w / n * PPM, minf(regions[region][3], part[1] / rows * PPM)), tint, false)
	tint = 1.0
	box(Vector3(x, y - 0.012, z - 0.024), Vector3(x + w, y + 0.016, z + 0.024), region)


## A stick from a to b, w thick.
func stick(a: Vector3, b: Vector3, w: float, region: String) -> void:
	var held := xf
	var up := (b - a).normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	xf = held * Transform3D(Basis(side, up, side.cross(up)), a)
	box(Vector3(-w / 2, 0, -w / 2), Vector3(w / 2, a.distance_to(b), w / 2), region)
	xf = held


## Wet cloth lying in a heap in the water, about w by d, its middle at p.
func wad(p: Vector3, w: float, d: float, turn: float, region: String) -> void:
	var held := xf
	for i in 9:
		var a := i * 2.4
		var q := sqrt((i + 0.3) / 9.0) * 0.42
		tint = rnd.randf_range(0.82, 1.08)
		xf = held * Transform3D(Basis(Vector3.UP, turn), p) * Transform3D(Basis.from_euler(Vector3(rnd.randf_range(-0.45, 0.45), rnd.randf() * TAU, rnd.randf_range(-0.45, 0.45))), Vector3(cos(a) * q * w, 0.028 * (1.0 - q), sin(a) * q * d))
		var s := rnd.randf_range(0.17, 0.27)
		box(Vector3(-w * s, -0.02, -d * s * 0.8), Vector3(w * s, 0.018, d * s * 0.8), region)
	tint = 1.0
	xf = held


## Wet that has crept up from the ground, w wide from x.
func tide(x: float, w: float, region: String, high := 0.3) -> void:
	for i in roundi(w * 16):
		high = clampf(high + rnd.randi_range(-1, 1) * 0.0625, 0.125, 0.62)
		tint = 0.6
		face(Vector3(x + i * 0.0625, high, 0.006), Vector3(0.0625, 0, 0), Vector3(0, -high, 0), Vector3.BACK, region, false, Vector2(x + i * 0.0625, -high) * PPM)
	tint = 1.0


## A wall of this room: stone below, stained plaster above, a post every so often. x runs along it.
func washed(long: float, posts: Array, holes := []) -> void:
	grime = 1.0
	wall(0, long, H, "plaster", holes)
	grime = 0.0
	var from := 0.0
	for o in holes + [[long, long, 0, 0]]:
		if o[2] < DADO:
			grime = 0.5
			box(Vector3(from, 0, 0), Vector3(o[0], DADO, 0.05), "damp", "damp_a")
			grime = 0.0
			from = o[1]
	# Soot and steam have darkened the plaster under the beams.
	for i in roundi(long * 8):
		var x := i * 0.125
		var low := 0.18 + 0.0625 * rnd.randi_range(0, 5)
		var clear := true
		for o in holes: clear = clear and (x + 0.125 <= o[0] or x >= o[1] or H - 0.15 - low > o[3])
		if not clear: continue
		tint = 0.62
		face(Vector3(x, H - 0.15, 0.006), Vector3(0.125, 0, 0), Vector3(0, -low, 0), Vector3.BACK, "plaster_a", false, Vector2(x, -H) * PPM)
	tint = 1.0
	for x in posts: box(Vector3(x - 0.08, DADO, 0), Vector3(x + 0.08, H, 0.09), "beam", "dark")
	box(Vector3(0, H - 0.15, 0), Vector3(long, H, 0.1), "beam", "dark")


# ---------------------------------------------------------------- the shell

func laundry_floor() -> void:
	for x in 13:
		for z in 8:
			var w := minf(0.5, W - x * 0.5)
			var d := minf(0.5, D - z * 0.5)
			tint = rnd.randf_range(0.86, 1.08)
			face(Vector3(x * 0.5, 0, z * 0.5), Vector3(w, 0, 0), Vector3(0, 0, d), Vector3.UP, "flag", false, Vector2((x % 2) * 32, (z % 2) * 32))
	# Black round the copper, where the fire is raked out.
	tint = 1.0
	face(Vector3(5.4, 0.003, 0.35), Vector3(1.0, 0, 0), Vector3(0, 0, 1.3), Vector3.UP, "flag_soot")
	# Wet from the trough and the tub to the drain.
	for p in [[0.8, 0.6, 1.7, 0.0], [2.1, 1.0, 1.7, 1.0], [0.85, 1.9, 1.5, 1.0], [3.9, 0.9, 1.6, 0.0]]:
		sheet_alpha(Vector3(p[0], 0.006 + p[0] * 0.0004, p[1]), p[2], p[3] > 0.5)
	# The gully: a channel of darker stone with water in it, from the trough past the drain.
	tint = 1.25
	for q in [[0.85, 2.78], [3.2, 4.6]]:
		box(Vector3(q[0], 0, 1.72), Vector3(q[1], 0.008, 1.76), "damp_b")
		box(Vector3(q[0], 0, 1.88), Vector3(q[1], 0.008, 1.92), "damp_b")
		tint = 1.0
		face(Vector3(q[0], 0.007, 1.76), Vector3(q[1] - q[0], 0, 0), Vector3(0, 0, 0.12), Vector3.UP, "water")
		tint = 1.25
	tint = 1.0
	# The drain: an iron grate in a stone rim.
	tint = 1.3
	box(Vector3(2.72, 0, 1.56), Vector3(3.26, 0.014, 2.08), "flag")
	face(Vector3(2.81, 0.016, 1.65), Vector3(0.36, 0, 0), Vector3(0, 0, 0.34), Vector3.UP, "dark")
	for i in 6: box(Vector3(2.825 + i * 0.061, 0.012, 1.65), Vector3(2.85 + i * 0.061, 0.026, 1.99), "steel")
	for z in [1.65, 1.8, 1.965]: box(Vector3(2.81, 0.012, z), Vector3(3.17, 0.024, z + 0.025), "iron")
	# The cut edge of the ground.
	box(Vector3(0, -0.18, D), Vector3(W, 0, D + 0.06), "damp_a")
	for x in [-0.06, W]: box(Vector3(x, -0.18, 0), Vector3(x + 0.06, 0, D), "damp_a")


## The street kit's wet patch. Its corners are empty, so it is laid as 4-pixel squares where the picture has colour.
func sheet_alpha(at: Vector3, s: float, turned_round: bool) -> void:
	var r: Array = regions["wet"]
	if not has_meta("picture"): set_meta("picture", Image.load_from_file(ProjectSettings.globalize_path(HERE + "wash_atlas.png")))
	var im: Image = get_meta("picture")
	var step := 4
	var k: float = s / r[2]
	for j in range(0, int(r[3]) - 1, step):
		var run := -1
		for i in range(0, int(r[2]) + step, step):
			var full := i < int(r[2]) - 1
			if full: for q in [[0, 0], [3, 0], [0, 3], [3, 3]]: full = full and im.get_pixel(mini(int(r[0]) + i + q[0], int(r[0] + r[2]) - 1), mini(int(r[1]) + j + q[1], int(r[1] + r[3]) - 1)).a > 0.5
			if full and run < 0: run = i
			if not full and run >= 0:
				var a := Vector2(run, j) * k
				var b := Vector2(i, minf(j + step, r[3])) * k
				var o := at + (Vector3(s - b.x, 0, r[3] * k - b.y) if turned_round else Vector3(a.x, 0, a.y))
				var w := b - a
				var p := [o, o + Vector3(w.x, 0, 0), o + Vector3(w.x, 0, w.y), o + Vector3(0, 0, w.y)]
				quad(p, Vector3.UP, "wet", Vector2(run, j), Vector2(i, minf(j + step, r[3])), 1.15, false)
				run = -1


## The worn sill under the arch, as the street has it. It stays when the wall is out of the way.
func laundry_step() -> void:
	box(Vector3(W - 0.02, 0, ARCH[0] - 0.1), Vector3(W + 0.3, 0.03, ARCH[1] + 0.1), "damp_a", "flag")


func laundry_north() -> void:
	washed(W, [0.08, 1.86, 3.0, 5.3], [[2.02, 2.74, 0.74, 1.22]])
	tide(0.9, 0.9, "damp_a")
	tide(4.3, 1.0, "damp_a")
	# Where coal comes in from the lane: a board chute behind the hole, black with dust.
	for x in [2.02, 2.74]: box(Vector3(x - 0.04, 0.7, -0.02), Vector3(x + 0.04, 1.26, 0.08), "beam")
	box(Vector3(1.96, 1.22, -0.02), Vector3(2.8, 1.32, 0.09), "beam")
	face(Vector3(2.02, 1.22, -0.2), Vector3(0.72, 0, 0), Vector3(0, -0.48, 0), Vector3.BACK, "soot")
	face(Vector3(2.06, 1.1, -0.2), Vector3(0.64, 0, 0), Vector3(0, -0.5, 0.42), Vector3(0, 0.64, 0.76), "soot")
	face(Vector3(2.06, 0.6, 0.22), Vector3(0.64, 0, 0), Vector3(0, -0.04, 0), Vector3.BACK, "beam")
	tint = 0.42
	for i in 14:
		var up := 0.0625 * roundi(7.0 * sin(PI * (i + 1) / 15.0) + rnd.randf_range(-1, 1))
		if up > 0: face(Vector3(1.95 + i * 0.0625, 1.32 + up, 0.012), Vector3(0.0625, 0, 0), Vector3(0, -up, 0), Vector3.BACK, "plaster_a", false, Vector2(1.95 + i * 0.0625, -1.32 - up) * PPM)
	tint = 1.0
	# The copper's flue goes into this stack. The bricks near it are black.
	box(Vector3(5.5, 0, 0), Vector3(6.24, H, 0.34), "brick", "dark")
	for q in [[5.56, 0.62, 0.0, 1.0], [5.62, 0.5, 1.0, 1.5], [5.74, 0.3, 1.5, 1.95]]: face(Vector3(q[0], q[3], 0.346), Vector3(q[1], 0, 0), Vector3(0, q[2] - q[3], 0), Vector3.BACK, "brick_soot", false, Vector2(0, -q[3]) * PPM)
	box(Vector3(5.46, 1.02, 0), Vector3(6.28, 1.08, 0.4), "damp_a")
	box(Vector3(5.66, 0.0, 0.34), Vector3(6.06, 0.44, 0.56), "brick", "brick_soot")
	for p in [[4.2, 1.02, 0.9, 0.18, 0.03], [1.35, 0.98, 0.6, 0.2, -0.05]]: patch(p[0], p[1], p[2], p[3], p[4])


func laundry_west() -> void:
	west(D)
	cut_end(0, H, -1)
	washed(D, [0.08, 1.75, D - 0.08])
	tide(0.1, D - 0.2, "damp_a", 0.5)
	# White crust where steam and lye have dried on the stone, and boards over the worst of the plaster.
	for p in [[0.8, 1.86, 0.9, 0.2, 0.03], [2.9, 1.9, 0.8, 0.18, -0.04]]: patch(p[0], p[1], p[2], p[3], p[4])
	north()


func laundry_east() -> void:
	east(W)
	cut_end(D, H, 1)
	# x runs south to north here... from z 0 at x 0.
	washed(D, [0.08, D - 0.08], [[ARCH[0], ARCH[1], 0.0, ARCH[2]]])
	var mid: float = (ARCH[0] + ARCH[1]) / 2
	var r: float = (ARCH[1] - ARCH[0]) / 2
	# The arch: its corners filled in steps, and dressed stones round it.
	for i in 8:
		var a := PI * i / 8
		var b := PI * (i + 1) / 8
		var x0 := mid - cos(a) * r
		var x1 := mid - cos(b) * r
		var y: float = ARCH[2] - 0.42 + 0.42 * minf(sin(a), sin(b))
		if y < ARCH[2] - 0.004: slab(x0, x1, y, ARCH[2], "damp_a", 0.24, false)
		box(Vector3(x0, y - 0.02, -0.02), Vector3(x1, minf(H - 0.02, y + 0.2), 0.07), "damp_b", "damp_a")
	for x in [ARCH[0] - 0.24, ARCH[1]]:
		for k in 6: box(Vector3(x + (0.05 if k % 2 else 0.0), k * 0.28, 0.0), Vector3(x + (0.24 if k % 2 else 0.19) , k * 0.28 + 0.27, 0.075), "damp_b", "damp_a")
	north()


func laundry_south() -> void:
	south()
	washed(W, [0.08, 2.2, 4.3, W - 0.08])
	tide(0.3, 5.6, "damp_a", 0.4)
	for p in [[1.4, 1.3, 1.1, 0.2, 0.04], [3.5, 1.05, 0.9, 0.2, -0.04]]: patch(p[0], p[1], p[2], p[3], p[4])
	north()


# ---------------------------------------------------------------- the work

## The copper in its ring of brick, as house T shows it: 1.04 across, 0.87 high. +Z is the fire's side.
func laundry_copper() -> void:
	turned(0, 0, [[0, 0.52], [0.46, 0.5]], "brick_a", "brick_soot", 14)
	turned(0, 0, [[0.46, 0.38], [0.58, 0.47], [0.7, 0.49], [0.81, 0.46]], "kettle", "kettle", 16)
	turned(0, 0, [[0.81, 0.5], [0.84, 0.52], [0.87, 0.5]], "copper_pipe", "copper_pipe", 16)
	pool(0, 0.874, 0, 0.45, "suds", Vector2(8, 6))
	# Linen boiling up in it, and one piece over the rim to drip.
	for q in [[-0.2, -0.12, 0.3, 0.2, 0.3], [0.1, 0.1, 0.26, 0.18, -0.5], [0.12, -0.24, 0.22, 0.14, 0.9], [-0.16, 0.2, 0.2, 0.14, -0.2]]:
		wad(Vector3(q[0], 0.876, q[1]), q[2], q[3] * 1.2, q[4], "fine")
	put(Vector3(0, 0, 0), -0.95)
	box(Vector3(-0.12, 0.87, 0.36), Vector3(0.12, 0.9, 0.55), "fine")
	face(Vector3(-0.12, 0.9, 0.552), Vector3(0.24, 0, 0), Vector3(0.02, -0.36, 0.0), Vector3.BACK, "fine")
	face(Vector3(0.12, 0.9, 0.5), Vector3(0, 0, 0.05), Vector3(0, -0.34, 0), Vector3.RIGHT, "fine")
	north()
	# The stick it is stirred with.
	stick(Vector3(-0.1, 0.72, 0.1), Vector3(0.22, 1.36, -0.24), 0.05, "patch")
	# The fire's mouth: an iron frame, bars, and the coals behind them.
	box(Vector3(-0.24, 0.05, 0.36), Vector3(0.24, 0.47, 0.53), "iron")
	face(Vector3(-0.18, 0.42, 0.532), Vector3(0.36, 0, 0), Vector3(0, -0.3, 0), Vector3.BACK, "ember", true)
	for x in [-0.18, -0.06, 0.06, 0.18]: box(Vector3(x - 0.016, 0.1, 0.53), Vector3(x + 0.016, 0.44, 0.555), "iron")
	box(Vector3(-0.22, 0.09, 0.53), Vector3(0.22, 0.13, 0.56), "steel")
	# Ash raked out in front of it.
	tint = 0.7
	for i in 7: pool(rnd.randf_range(-0.16, 0.16), 0.008 + i * 0.002, 0.62 + rnd.randf_range(-0.03, 0.05), rnd.randf_range(0.04, 0.09), "linen")
	tint = 1.0


func staved(r0: float, r1: float, h: float, hoops: Array, sides := 14) -> void:
	turned(0, 0, [[0, r0], [h, r1]], "stave", "wood_in", sides)
	for y in hoops:
		var r := lerpf(r0, r1, y / h) + 0.012
		turned(0, 0, [[y, r], [y + 0.04, r + 0.003]], "steel", "wood_in", sides)
	turned(0, 0, [[h - 0.002, r1 + 0.006], [h + 0.012, r1 + 0.002]], "patch", "patch", sides)


## The tub the washing is pounded in, 0.8 across and 0.5 high, as in house T. A pole with a stool's foot stands in it.
func laundry_tub() -> void:
	staved(0.31, 0.39, 0.5, [0.08, 0.36])
	pool(0, 0.515, 0, 0.35, "suds", Vector2(24, 0))
	for q in [[-0.12, 0.08, 0.26, 0.2, 0.5, "fine"], [0.14, 0.1, 0.18, 0.16, -0.3, "shirt"], [0.02, -0.18, 0.2, 0.12, 1.1, "fine"]]:
		wad(Vector3(q[0], 0.518, q[1]), q[2], q[3] * 1.2, q[4], q[5])
	north()
	stick(Vector3(0.05, 0.4, -0.04), Vector3(-0.06, 1.2, 0.06), 0.05, "patch")
	stick(Vector3(-0.2, 1.12, -0.03), Vector3(0.09, 1.13, 0.14), 0.045, "patch")


## The trough's front rim, with a smooth groove across it at each x in worn, where people have leaned for years. half: half a groove's width.
func worn_rim(worn: Array, half: float, deep: float) -> void:
	const X := 1.5
	const TOP := 0.6
	const LOW := 0.5
	const BACK := 0.68
	const FRONT := 0.8
	var at := Vector2(rnd.randi_range(0, 3), rnd.randi_range(0, 3)) * 16.0
	var span: float = regions["flag"][2]
	# Below the grooves, and the ends.
	face(Vector3(-X, LOW, FRONT), Vector3(X * 2, 0, 0), Vector3(0, 0.2 - LOW, 0), Vector3.BACK, "flag", false, at + Vector2(0, TOP - LOW) * PPM)
	face(Vector3(-X, LOW, BACK), Vector3(X * 2, 0, 0), Vector3(0, 0.2 - LOW, 0), Vector3.FORWARD, "flag", false, at + Vector2(0, TOP - LOW) * PPM)
	for s in [-1, 1]: face(Vector3(s * X, TOP, BACK), Vector3(0, 0, FRONT - BACK), Vector3(0, 0.2 - TOP, 0), Vector3(s, 0, 0), "flag", false, at)
	var from := -X
	for x in worn + [X + half]:
		var to: float = x - half
		for z in [BACK, FRONT]: face(Vector3(from, TOP, z), Vector3(to - from, 0, 0), Vector3(0, LOW - TOP, 0), Vector3(0, 0, 1 if z == FRONT else -1), "flag", false, at + Vector2(from + X, 0) * PPM)
		face(Vector3(from, TOP, BACK), Vector3(to - from, 0, 0), Vector3(0, 0, FRONT - BACK), Vector3.UP, "damp_a", false, at + Vector2(from + X, 0) * PPM)
		from = x + half
		if to >= X: break
		const N := 12
		for i in N:
			var x0 := lerpf(x - half, x + half, float(i) / N)
			var x1 := lerpf(x - half, x + half, float(i + 1) / N)
			var y0 := TOP - deep * 0.5 * (1.0 - cos(TAU * i / N))
			var y1 := TOP - deep * 0.5 * (1.0 - cos(TAU * (i + 1) / N))
			var u := fposmod(at.x + (x0 + X) * PPM, span)
			var w := (x1 - x0) * PPM
			for z in [BACK, FRONT]:
				quad([Vector3(x0, y0, z), Vector3(x1, y1, z), Vector3(x1, LOW, z), Vector3(x0, LOW, z)], Vector3(0, 0, 1 if z == FRONT else -1), "flag",
					Vector2(u, 0), Vector2(u + w, (TOP - LOW) * PPM), 1.0, false)
			# Rubbed smooth, so it is paler than the rim.
			quad([Vector3(x0, y0, BACK), Vector3(x1, y1, BACK), Vector3(x1, y1, FRONT), Vector3(x0, y0, FRONT)], Vector3((y0 - y1) * 0.5, x1 - x0, 0).normalized(), "damp_a",
				Vector2(i * w, 8), Vector2((i + 1) * w, 8 + (FRONT - BACK) * PPM), 1.6, false)


## The long stone trough: 3.0 along x, 0.8 deep, its back at z 0. Two basins, one with suds and one for rinsing. Two people wash at it side by side.
func laundry_trough() -> void:
	for x in [-1.25, 0.0, 1.25]: box(Vector3(x - 0.16, 0, 0.08), Vector3(x + 0.16, 0.2, 0.74), "damp_b")
	box(Vector3(-1.5, 0.16, 0.02), Vector3(1.5, 0.24, 0.8), "damp_a")
	box(Vector3(-1.5, 0.2, 0.0), Vector3(1.5, 0.62, 0.11), "flag", "damp_a")
	worn_rim([-0.67, 0.735], 0.12, 0.075)
	for x in [-1.5, -0.06, 1.38]: box(Vector3(x, 0.2, 0.1), Vector3(x + 0.12, 0.6, 0.7), "flag", "damp_a")
	face(Vector3(-1.38, 0.49, 0.11), Vector3(1.32, 0, 0), Vector3(0, 0, 0.57), Vector3.UP, "suds")
	face(Vector3(0.06, 0.49, 0.11), Vector3(1.32, 0, 0), Vector3(0, 0, 0.57), Vector3.UP, "water")
	for q in [[0.3, 0.2, 0.5], [0.85, 0.44, 0.34], [0.6, 0.32, 0.22]]: face(Vector3(q[0], 0.492, q[1]), Vector3(q[2], 0, 0), Vector3(0, 0, 0.03), Vector3.UP, "steel")
	# Four draws nobody uses, so that the linen below lies as it always has.
	for i in 4: rnd.randi_range(0, 3)
	# A ribbed board at each place, sloping into the water.
	for x in [-0.98, 0.4]:
		var held := xf
		xf = Transform3D(Basis(Vector3.RIGHT, 0.62), Vector3(x, 0.66, 0.74))
		box(Vector3(-0.17, -0.02, -0.5), Vector3(0.17, 0.015, 0.02), "patch")
		for k in 8: box(Vector3(-0.14, 0.015, -0.44 + k * 0.052), Vector3(0.14, 0.032, -0.415 + k * 0.052), "patch")
		xf = held
	# What is being washed: wet linen in the suds, a sheet drawn half out over the rim.
	for q in [[-0.5, 0.3, 0.4, 0.26, 0.2], [-1.12, 0.26, 0.24, 0.2, -0.4], [-0.32, 0.46, 0.24, 0.16, 0.9], [1.1, 0.34, 0.3, 0.26, 0.4]]:
		wad(Vector3(q[0], 0.5, q[1]), q[2], q[3] * 1.2, q[4], "fine")
	north()
	wad(Vector3(1.06, 0.53, 0.56), 0.46, 0.3, 0.0, "fine")
	box(Vector3(0.88, 0.6, 0.67), Vector3(1.28, 0.625, 0.82), "fine")
	hang(0.86, 0.62, 0.44, 0.42, 0.81)
	box(Vector3(-0.5, 0.6, 0.66), Vector3(-0.28, 0.625, 0.82), "shirt")
	hang(-0.5, 0.612, 0.22, 0.26, 0.805, "blue_cloth")
	# Soap on the back rim.
	box(Vector3(-1.0, 0.62, 0.02), Vector3(-0.88, 0.67, 0.09), "soap")
	box(Vector3(0.5, 0.62, 0.02), Vector3(0.6, 0.66, 0.09), "soap")


## The ladder to the drying loft and the rim of the hole it goes through. Its foot is at the origin, in front of the wall by 0.62.
func laundry_ladder() -> void:
	for x in [-0.22, 0.22]: stick(Vector3(x, 0, 0), Vector3(x, 2.36, -0.42), 0.06, "patch")
	for k in 8:
		var s := (k + 0.7) / 8.3
		stick(Vector3(-0.22, 2.36 * s, -0.42 * s), Vector3(0.22, 2.36 * s, -0.42 * s), 0.045, "beam")
	for q in [[Vector3(-0.42, 2.1, 0.06), Vector3(0.42, 2.2, 0.16)], [Vector3(-0.42, 2.1, -0.62), Vector3(-0.32, 2.2, 0.06)], [Vector3(0.32, 2.1, -0.62), Vector3(0.42, 2.2, 0.06)]]: box(q[0], q[1], "beam", "dark")


## The coal bay under the chute: 0.92 wide, 0.7 deep, its back at z 0.
func laundry_coal() -> void:
	for x in [-0.46, 0.4]: box(Vector3(x, 0, 0.02), Vector3(x + 0.06, 0.52, 0.7), "patch")
	box(Vector3(-0.46, 0, 0.64), Vector3(0.46, 0.16, 0.7), "patch")
	box(Vector3(-0.44, 0.17, 0.645), Vector3(0.46, 0.33, 0.695), "beam")
	box(Vector3(-0.4, 0, 0.02), Vector3(0.4, 0.2, 0.64), "soot")
	face(Vector3(-0.4, 0.62, 0.06), Vector3(0.8, 0, 0), Vector3(0, -0.36, 0.58), Vector3(0, 0.85, 0.53), "coal")
	for i in 46:
		var x := rnd.randf_range(-0.36, 0.36)
		var z := rnd.randf_range(0.08, 0.6)
		var s := rnd.randf_range(0.025, 0.055)
		xf = Transform3D(Basis.from_euler(Vector3(rnd.randf(), rnd.randf() * TAU, rnd.randf())), Vector3(x, 0.62 - (z - 0.06) * 0.62 + s * 0.4, z))
		box(Vector3(-s, -s, -s), Vector3(s, s, s), "coal", "iron" if i % 3 == 0 else "")
	for q in [[0.2, 0.82], [-0.28, 0.78], [0.02, 0.76]]:
		put(Vector3(q[0], 0.025, q[1]), q[0] * 7)
		box(Vector3(-0.03, -0.025, -0.025), Vector3(0.03, 0.02, 0.03), "coal", "iron")
	north()
	# The shovel.
	stick(Vector3(0.3, 0.42, 0.5), Vector3(0.42, 1.12, 0.1), 0.035, "patch")
	xf = Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.29, 0.36, 0.52))
	box(Vector3(-0.1, -0.1, -0.01), Vector3(0.1, 0.1, 0.015), "steel")
	north()


## A box mangle: a chest of stones that rolls to and fro over the linen. 1.3 along x, 0.62 deep, 1.33 high, its back at z 0.
func laundry_mangle() -> void:
	for x in [-0.6, 0.5]:
		for z in [0.02, 0.52]: box(Vector3(x, 0, z), Vector3(x + 0.1, 0.44, z + 0.1), "beam")
		box(Vector3(x + 0.02, 0.1, 0.12), Vector3(x + 0.08, 0.18, 0.52), "beam")
	box(Vector3(-0.66, 0.42, 0.0), Vector3(0.66, 0.5, 0.64), "patch", "floor_b")
	# Two rollers with linen wound on them.
	for x in [-0.3, 0.26]:
		xf = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, 0.56, 0.32))
		turned(0, 0, [[-0.34, 0.035], [-0.27, 0.036]], "patch", "patch", 8)
		turned(0, 0, [[-0.27, 0.058], [0.27, 0.058]], "fine", "fine", 10)
		turned(0, 0, [[0.27, 0.036], [0.35, 0.035]], "patch", "patch", 8)
		north()
	# The linen that lies out from under it.
	box(Vector3(0.28, 0.5, 0.1), Vector3(0.62, 0.512, 0.54), "fine")
	# The chest and its stones.
	var a := -0.52
	var b := 0.4
	box(Vector3(a, 0.62, 0.06), Vector3(b, 0.66, 0.58), "beam")
	for z in [0.06, 0.54]: box(Vector3(a, 0.64, z), Vector3(b, 0.9, z + 0.04), "boards")
	for x in [a, b - 0.04]: box(Vector3(x, 0.64, 0.06), Vector3(x + 0.04, 0.9, 0.58), "boards")
	box(Vector3(a + 0.04, 0.66, 0.1), Vector3(b - 0.04, 0.78, 0.54), "soot")
	for i in 20:
		var s := rnd.randf_range(0.05, 0.085)
		xf = Transform3D(Basis.from_euler(Vector3(rnd.randf() * 0.5, rnd.randf() * TAU, rnd.randf() * 0.5)), Vector3(lerpf(a + 0.11, b - 0.11, (i % 7) / 6.0), 0.83 + rnd.randf() * 0.04, 0.17 + (i / 7) * 0.145))
		box(Vector3(-s, -s * 0.7, -s), Vector3(s, s * 0.7, s * 0.8), "wall_a" if i % 3 else "damp_a")
	north()
	for x in [a + 0.1, b - 0.16]: box(Vector3(x, 0.63, 0.575), Vector3(x + 0.05, 0.91, 0.592), "iron")
	# The tall frame over it, the wheel that draws it to and fro, and its rope.
	for x in [-0.62, 0.52]:
		for z in [0.03, 0.51]: box(Vector3(x, 0.48, z), Vector3(x + 0.09, 1.3, z + 0.09), "beam")
		box(Vector3(x - 0.01, 1.22, 0.0), Vector3(x + 0.1, 1.32, 0.63), "beam")
	box(Vector3(-0.66, 1.24, 0.26), Vector3(0.66, 1.33, 0.37), "patch")
	for z in [0.03, 0.51]: box(Vector3(-0.6, 0.95, z + 0.02), Vector3(0.58, 1.01, z + 0.06), "patch")
	xf = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.0, 1.13, 0.32))
	turned(0, 0, [[-0.2, 0.05], [0.24, 0.05]], "rope", "patch", 8)
	turned(0, 0, [[0.24, 0.02], [0.36, 0.02]], "steel", "steel", 6)
	north()
	# Six spokes and a rim, on the side people stand.
	for i in 6: stick(Vector3(0, 1.13, 0.67), Vector3(cos(i * TAU / 6) * 0.2, 1.13 + sin(i * TAU / 6) * 0.2, 0.67), 0.026, "patch")
	for i in 12: stick(Vector3(cos(i * TAU / 12) * 0.2, 1.13 + sin(i * TAU / 12) * 0.2, 0.67), Vector3(cos((i + 1) * TAU / 12) * 0.2, 1.13 + sin((i + 1) * TAU / 12) * 0.2, 0.67), 0.036, "beam")
	stick(Vector3(0.14, 1.27, 0.67), Vector3(0.14, 1.27, 0.78), 0.03, "patch")
	for x in [-0.45, 0.33]: stick(Vector3(x, 0.92, 0.32), Vector3(signf(x) * 0.04, 1.1, 0.32), 0.022, "rope")


## The water butt that the buckets fill: 0.6 across, 0.72 high, with a dipper.
func laundry_butt() -> void:
	turned(0, 0, [[0, 0.24], [0.2, 0.285], [0.4, 0.3], [0.6, 0.285], [0.72, 0.262]], "stave", "wood_in", 14)
	for y in [0.05, 0.2, 0.5, 0.64]:
		var r := 0.306 - absf(y + 0.02 - 0.38) * 0.14
		turned(0, 0, [[y, r], [y + 0.04, r]], "iron", "wood_in", 14)
	pool(0, 0.724, 0, 0.235, "water")
	for q in [[-0.1, -0.06, 0.2], [0.0, 0.08, 0.14]]: face(Vector3(q[0], 0.727, q[1]), Vector3(q[2], 0, 0), Vector3(0, 0, 0.03), Vector3.UP, "steel")
	turned(0.11, 0.1, [[0.69, 0.05], [0.77, 0.06]], "steel", "dark", 8)
	stick(Vector3(0.14, 0.76, 0.12), Vector3(0.36, 0.86, 0.26), 0.025, "patch")


## A low rack for the finished baskets: two shelves, 1.5 along x. The upper one is at the back, z 0.
func laundry_rack() -> void:
	for x in [-0.72, 0.0, 0.68]:
		box(Vector3(x, 0, 0.02), Vector3(x + 0.05, 0.5, 0.07), "beam")
		box(Vector3(x, 0, 0.3), Vector3(x + 0.05, 0.5, 0.35), "beam")
		box(Vector3(x, 0, 0.6), Vector3(x + 0.05, 0.2, 0.65), "beam")
	box(Vector3(-0.76, 0.48, 0.0), Vector3(0.76, 0.52, 0.37), "patch")
	box(Vector3(-0.76, 0.18, 0.31), Vector3(0.76, 0.22, 0.68), "floor_b")


## A basket of clean linen, 0.42 by 0.3. The rag tied to its handle tells whose it is.
func basket(tag: String, cloth: String) -> void:
	turned(0, 0, [[0, 0.15], [0.1, 0.175], [0.2, 0.19]], "wicker", "wicker_in", 12)
	turned(0, 0, [[0.19, 0.2], [0.22, 0.2]], "wicker", "wicker_in", 12)
	for q in [[-0.03, 0.0, 0.26, 0.24, 0.2, 0.06, "fine"], [0.02, 0.02, 0.22, 0.2, -0.3, 0.05, cloth], [0.0, 0.0, 0.2, 0.18, 0.1, 0.04, "fine"]]:
		put(Vector3(q[0], 0.2 + (0.0 if q[5] > 0.055 else (0.055 if q[5] > 0.045 else 0.1)), q[1]), q[4])
		box(Vector3(-q[2] / 2, 0, -q[3] / 2), Vector3(q[2] / 2, q[5], q[3] / 2), q[6])
	north()
	for s in [-1, 1]:
		stick(Vector3(s * 0.19, 0.2, -0.05), Vector3(s * 0.21, 0.29, -0.03), 0.022, "wicker")
		stick(Vector3(s * 0.19, 0.2, 0.05), Vector3(s * 0.21, 0.29, 0.03), 0.022, "wicker")
		stick(Vector3(s * 0.21, 0.285, -0.04), Vector3(s * 0.21, 0.285, 0.04), 0.024, "wicker")
	tint = 1.35
	box(Vector3(0.185, 0.262, -0.045), Vector3(0.24, 0.315, 0.045), tag)
	box(Vector3(0.225, 0.08, -0.06), Vector3(0.24, 0.28, 0.0), tag)
	box(Vector3(0.222, 0.13, 0.012), Vector3(0.236, 0.28, 0.06), tag)
	tint = 1.0


func laundry_basket_a() -> void: basket("cloth_brick", "shirt")
func laundry_basket_b() -> void: basket("blue_cloth", "fine")
func laundry_basket_c() -> void: basket("green_glaze", "linen_dark")


## The folding table: 1.5 along x, 0.54 deep, 0.52 high, with an ironing cloth on it.
func laundry_table() -> void:
	for x in [-0.66, 0.6]:
		for z in [-0.22, 0.16]: box(Vector3(x, 0, z), Vector3(x + 0.06, 0.47, z + 0.06), "beam")
		box(Vector3(x + 0.01, 0.12, -0.16), Vector3(x + 0.05, 0.17, 0.16), "beam")
	box(Vector3(-0.64, 0.12, -0.02), Vector3(0.64, 0.16, 0.03), "beam")
	box(Vector3(-0.75, 0.47, -0.27), Vector3(0.75, 0.515, 0.27), "floor_b")
	box(Vector3(-0.3, 0.515, -0.24), Vector3(0.7, 0.525, 0.275), "canvas")


## A bundle of fine linen, folded, stacked and tied with cord: 0.4 by 0.28.
func laundry_bundle_a() -> void:
	var y := 0.0
	for i in 5:
		put(Vector3(rnd.randf_range(-0.01, 0.01), y, rnd.randf_range(-0.01, 0.01)), rnd.randf_range(-0.05, 0.05))
		var h := rnd.randf_range(0.035, 0.05)
		tint = rnd.randf_range(1.05, 1.2)
		box(Vector3(-0.19, 0, -0.135), Vector3(0.19, h, 0.135), "fine")
		tint = 0.8
		box(Vector3(-0.186, h - 0.004, -0.131), Vector3(0.186, h + 0.002, 0.131), "fine")
		y += h
	tint = 1.0
	north()
	box(Vector3(-0.014, -0.001, -0.148), Vector3(0.014, y + 0.008, 0.148), "cord")
	box(Vector3(-0.205, -0.001, -0.014), Vector3(0.205, y + 0.008, 0.014), "cord")
	box(Vector3(-0.035, y + 0.004, -0.03), Vector3(0.035, y + 0.028, 0.03), "cord")


## Two folded sheets, not yet tied.
func laundry_bundle_b() -> void:
	for i in 2:
		put(Vector3(0.01 * i, i * 0.045, 0), 0.08 - i * 0.14)
		tint = 1.15
		box(Vector3(-0.2, 0, -0.14), Vector3(0.2, 0.043, 0.14), "fine")
	tint = 1.0
	north()


## The dirty wash, tipped out in a corner: 0.9 across, 0.5 high.
func laundry_heap() -> void:
	var cloths := ["linen_dark", "shirt", "wool", "linen", "canvas", "cloth_brick", "blue_cloth", "linen", "wash_cloth"]
	for i in 34:
		var t := i / 33.0
		var a := i * 2.4
		var r := 0.36 * sqrt(1.0 - t)
		var s := rnd.randf_range(0.09, 0.15)
		tint = rnd.randf_range(0.6, 0.85)
		xf = Transform3D(Basis.from_euler(Vector3(rnd.randf_range(-0.5, 0.5), rnd.randf() * TAU, rnd.randf_range(-0.5, 0.5))), Vector3(cos(a) * r * 1.15, 0.05 + 0.36 * t, sin(a) * r * 0.62))
		box(Vector3(-s, -0.035, -s * 0.6), Vector3(s, 0.04, s * 0.6), cloths[i % cloths.size()])
	tint = 1.0
	north()


## The lye barrel: wood ash on straw, water poured through it, and what runs out caught in a crock. +Z is the tap's side.
func laundry_lye() -> void:
	for x in [-0.22, 0.14]: box(Vector3(x, 0, -0.24), Vector3(x + 0.08, 0.26, 0.24), "beam")
	xf = Transform3D(Basis.IDENTITY, Vector3(0, 0.26, 0))
	staved(0.22, 0.27, 0.52, [0.07, 0.38], 12)
	tint = 0.85
	pool(0, 0.535, 0, 0.23, "linen")
	tint = 1.0
	for i in 9: stick(Vector3(rnd.randf_range(-0.2, 0.2), 0.53, rnd.randf_range(-0.2, 0.2)), Vector3(rnd.randf_range(-0.2, 0.2), 0.56, rnd.randf_range(-0.2, 0.2)), 0.016, "straw")
	stick(Vector3(0, 0.07, 0.2), Vector3(0, 0.05, 0.33), 0.035, "patch")
	north()
	turned(0, 0.34, [[0, 0.09], [0.08, 0.12], [0.16, 0.1], [0.18, 0.11]], "pot", "green_glaze", 10)


## A wall shelf with soap laid out to dry. The middle of its back is at y 0.
func laundry_soap() -> void:
	box(Vector3(-0.42, -0.02, 0), Vector3(0.42, 0.015, 0.2), "patch")
	for x in [-0.34, 0.3]:
		box(Vector3(x, -0.16, 0), Vector3(x + 0.04, -0.02, 0.035), "beam")
		stick(Vector3(x + 0.02, -0.14, 0.03), Vector3(x + 0.02, -0.02, 0.16), 0.03, "beam")
	for i in 7:
		put(Vector3(-0.33 + (i % 4) * 0.115 + (0.05 if i > 3 else 0.0), 0.015 + (0.055 if i > 3 else 0.0), 0.1), rnd.randf_range(-0.12, 0.12))
		box(Vector3(-0.045, 0, -0.065), Vector3(0.045, 0.052, 0.065), "soap")
	north()
	turned(0.2, 0.1, [[0.015, 0.055], [0.08, 0.075], [0.15, 0.05], [0.17, 0.055]], "pot", "dark", 9)
	turned(0.34, 0.1, [[0.015, 0.045], [0.1, 0.05], [0.12, 0.035]], "green_glaze", "dark", 8)


## Three wash bats on a peg rail, 0.7 wide. The rail's back is at z 0.
func laundry_bats() -> void:
	box(Vector3(-0.36, -0.035, 0), Vector3(0.36, 0.035, 0.03), "beam")
	for q in [[-0.24, 0.04], [0.0, -0.05], [0.25, 0.03]]:
		box(Vector3(q[0] - 0.012, -0.01, 0.03), Vector3(q[0] + 0.012, 0.014, 0.1), "patch")
		xf = Transform3D(Basis(Vector3.BACK, q[1]), Vector3(q[0], 0, 0.055))
		box(Vector3(-0.02, -0.2, -0.014), Vector3(0.02, 0.03, 0.014), "patch")
		box(Vector3(-0.075, -0.5, -0.016), Vector3(0.075, -0.18, 0.016), "floor_b")
		north()


# ---------------------------------------------------------------- overhead

## The rail across the room with the fine sheets, along x here, 3.6 long, at y 0. The long ones hang where nobody walks.
func laundry_rail() -> void:
	box(Vector3(0.0, -0.03, -0.03), Vector3(D, 0.025, 0.03), "patch")
	hang(0.1, 0.03, 0.66, 0.86, 0.0, "fine", 0.5)
	hang(0.92, 0.03, 0.62, 0.52, 0.0, "fine", 0.3)
	hang(1.72, 0.03, 0.74, 0.55, 0.0, "fine", 0.34)
	hang(2.86, 0.03, 0.62, 0.62, 0.0, "fine", 0.4)


## The washers' own things, on a cord along x from the west wall to the rail, 4.35 long, at y 0.
func laundry_cord() -> void:
	var n := 14
	var at := func(s: float) -> float: return -0.12 * sin(s * PI)
	for i in n: stick(Vector3(4.35 * i / n, at.call(float(i) / n), 0), Vector3(4.35 * (i + 1) / n, at.call(float(i + 1) / n), 0), 0.014, "rope")
	hang(2.52, -0.105, 0.34, 0.5, 0.0, "blue_cloth", 0.4)
	hang(2.98, -0.085, 0.2, 0.36, 0.0, "wool", 0.2)
	hang(3.3, -0.07, 0.42, 0.46, 0.0, "blanket", 0.36)
	hang(3.86, -0.03, 0.22, 0.34, 0.0, "shirt", 0.2)


## The iron arm on the flue that holds the lamp over the copper. Its end on the bricks is the origin, and it runs 0.68 along z.
func laundry_arm() -> void:
	box(Vector3(-0.05, -0.2, 0), Vector3(0.05, 0.06, 0.02), "iron")
	box(Vector3(-0.015, 0, 0), Vector3(0.015, 0.03, 0.7), "iron")
	stick(Vector3(0, -0.18, 0.01), Vector3(0, 0.005, 0.36), 0.024, "iron")
