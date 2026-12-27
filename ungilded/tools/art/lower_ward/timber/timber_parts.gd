extends RefCounted
## Walls, gables, roofs and trimmings that the timber houses share. A wall is built in its own frame, see at_wall.

const Kit := preload("ward_kit.gd")
const RIGHT := Vector3.RIGHT
const UP := Vector3.UP
const OUT := Vector3.BACK

const STONE := ["stone_ab", "stone_bc"]
const STONE_FOOT := ["stone_foot_ab"]
const BOARDS := ["boards_ab", "boards_bc"]
const BOARDS_FOOT := ["boards_foot_ab"]
const SOOTY := ["boards_soot_ab"]
const CLAP := ["clap_ab"]
const PLASTER := ["plaster_ab"]
const BRICK := ["brick"]
const SLATE := ["slate_ab", "slate_bc"]
const SHINGLE := ["shingle_ab"]
const TIN := ["tin_ab"]
const CLAY := ["clay_a"]
const DARK := ["dark"]

var k: Kit
## The timber of the house in hand.
var wood := "beam_dark"
## What the wall in hand is made of, so that soot is only a step or two darker than it.
var on_plaster := false
var on_stone := false
## The first floor hangs over the walk, where nothing below 2.4 m may stand out more than 0.3 m. Its brackets keep to that.
var over_walk := false


## Work in a wall's own frame: x to the right as seen from outside, y up, z out of the wall. o is its left foot.
func at_wall(o: Vector3, side: String, body: Callable) -> void:
	under(Transform3D(Basis(UP, {"e": PI / 2, "s": 0.0, "w": -PI / 2, "n": PI}[side]), o), body)


func under(t: Transform3D, body: Callable) -> void:
	var was := k.xf
	k.xf = was * t
	body.call()
	k.xf = was


## A flat timber on a wall. Thick ones have an upper and a lower side too.
func timber(a: Vector2, b: Vector2, thick := 0.22, proud := 0.06, region := wood) -> void:
	var p := Vector3(a.x, a.y, proud)
	var q := Vector3(b.x, b.y, proud)
	var n := (q - p).cross(OUT).normalized()
	var by := k.lift([p + n * thick / 2, q + n * thick / 2, q - n * thick / 2, p - n * thick / 2], OUT)
	proud += by
	p.z += by
	q.z += by
	k.strip(p, q, n, thick, OUT, region)
	if thick < 0.27: return
	for s in [-1, 1]: k.strip(p + n * s * thick / 2 - OUT * proud / 2, q + n * s * thick / 2 - OUT * proud / 2, OUT, proud, n * s, region)


## A window in its frame; c is the middle of its sill. lit: 0 dark, 1 bright, 2 dim.
func casement(c: Vector2, w: float, h: float, lit: int, proud := 0.09) -> void:
	proud += k.lift(plate(c.x - w / 2, c.x + w / 2, c.y, c.y + h, proud), OUT)
	k.picture(Vector3(c.x - w / 2, c.y + h, proud), RIGHT * w, Vector3.DOWN * h, "case_frame")
	if lit > 0: k.picture(Vector3(c.x - w * 0.375, c.y + h * 0.9, proud + 0.012), RIGHT * w * 0.75, Vector3.DOWN * h * 0.79, ["", "pane_lit", "pane_dim"][lit], true)
	k.strip(Vector3(c.x - w / 2 - 0.06, c.y + 0.05, proud + 0.05), Vector3(c.x + w / 2 + 0.06, c.y + 0.05, proud + 0.05), UP, 0.12, OUT, "beam")
	k.strip(Vector3(c.x - w / 2 - 0.06, c.y + 0.11, proud), Vector3(c.x + w / 2 + 0.06, c.y + 0.11, proud), OUT, 0.1, UP, "beam")


## The corners of an upright sheet on a wall, z out from it.
func plate(x0: float, x1: float, y0: float, y1: float, z: float) -> Array:
	return [Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z)]


func arched(x: float, y: float, w: float, h: float, region: String) -> void:
	k.picture(Vector3(x - w / 2, y + h, 0.05), RIGHT * w, Vector3.DOWN * h, "arch_frame")
	var a := w * 0.8
	var b := h * 0.88
	var r: Array = k.regions[region]
	var line := Kit.arch(a, b)
	k.fan(line.map(func(q: Vector2) -> Vector3: return Vector3(x + q.x, y + 0.06 + q.y, 0.062)), line.map(func(q: Vector2) -> Vector2: return Vector2((q.x / a + 0.5) * r[2], (1.0 - q.y / b) * r[3])), OUT, region, true)


## A run of soot down a wall, w wide and long metres down from its top middle.
func soot(x: float, y: float, w: float, long: float, z := 0.075) -> void:
	z += k.lift(plate(x - w / 2, x + w / 2, y - long, y, z), OUT)
	k.picture(Vector3(x + w / 2, y, z), Vector3.DOWN * long, Vector3.LEFT * w, "soot_%d" % (k.rnd.randi_range(1, 3) if on_plaster else 5 if on_stone else 4))


## A level beam that has sagged in the middle.
func sagging(a: Vector2, b: Vector2, by: float, thick: float, proud: float) -> void:
	var mid := (a + b) / 2 + Vector2(k.rnd.randf_range(-0.15, 0.15) * (b.x - a.x), -by)
	timber(a, mid, thick, proud)
	timber(mid, b, thick, proud)


## One floor of framed wall, w wide, from the wall's foot up to h. spec has a letter for each bay:
## X crossed braces, K a knee, O a diamond, / and \ single braces, W D L a dark, dim or lit window, B brick, = boards nailed on, a dot plain.
## Bays differ in width, and rails and windows in height. ends: the corner posts, l and r.
func framed(w: float, h: float, tiles: Array, spec: String, ends := "lr") -> void:
	on_plaster = tiles == PLASTER
	k.sheet(w, 0, h, tiles)
	var n := spec.length()
	var cuts := [0.0]
	for i in n: cuts.append(cuts[-1] + k.rnd.randf_range(0.75, 1.25) * (0.85 if spec[i] in "/\\." else 1.1))
	for i in n + 1: cuts[i] *= w / cuts[n]
	for i in range(1, n): timber(Vector2(cuts[i], 0), Vector2(cuts[i] + k.rnd.randf_range(-0.07, 0.07), h), k.rnd.randf_range(0.18, 0.25))
	for i in n:
		var x0: float = cuts[i] + 0.08
		var x1: float = cuts[i + 1] - 0.08
		var mid := (x0 + x1) / 2
		var sill := h * k.rnd.randf_range(0.28, 0.44)
		var top := h - 0.06
		if spec[i] not in "./\\=OB": timber(Vector2(x0, sill), Vector2(x1, sill + k.rnd.randf_range(-0.04, 0.04)), 0.16, 0.045)
		match spec[i]:
			"X":
				timber(Vector2(x0, sill), Vector2(x1, top), 0.2, 0.05)
				timber(Vector2(x0, top), Vector2(x1, sill), 0.2, 0.04)
			"O":
				var m := h * 0.52
				for q in [[Vector2(x0, m), Vector2(mid, top)], [Vector2(mid, top), Vector2(x1, m)], [Vector2(x1, m), Vector2(mid, 0.2)], [Vector2(mid, 0.2), Vector2(x0, m)]]: timber(q[0], q[1], 0.18, 0.05)
			"K":
				timber(Vector2(x0, 0.22), Vector2(x1, sill), 0.18, 0.05)
				timber(Vector2(x0, top), Vector2(x1, sill), 0.18, 0.05)
			"/": timber(Vector2(x0, 0.2), Vector2(x1, top), 0.22, 0.05)
			"\\": timber(Vector2(x0, top), Vector2(x1, 0.2), 0.22, 0.05)
			"B": k.sheet(x1 - x0, 0.2, h, BRICK, [], 0.015, x0)
			"W", "D", "L":
				var ww := minf(k.rnd.randf_range(0.72, 1.0), x1 - x0 + 0.06)
				var hh := minf(k.rnd.randf_range(1.0, 1.4), h - sill - 0.2)
				if k.rnd.randf() < 0.5: soot(mid + k.rnd.randf_range(-0.1, 0.1), sill, ww * k.rnd.randf_range(0.5, 0.75), k.rnd.randf_range(0.5, sill))
				casement(Vector2(mid, sill), ww, hh, {"W": 0, "D": 2, "L": 1}[spec[i]])
				if k.rnd.randf() < 0.5: timber(Vector2(x0, 0.22), Vector2(x1, sill), 0.14, 0.045)
			"=":
				for q in 4:
					var y := lerpf(0.45, h - 0.4, q / 3.0) + k.rnd.randf_range(-0.05, 0.05)
					var t := k.rnd.randf_range(-0.12, 0.12)
					var a := Vector2(x0 - 0.12, y - t)
					var b := Vector2(x1 + 0.12, y + t)
					# At a corner the boards end under the post.
					if i == 0 and "l" in ends: a = a.lerp(b, (0.2 - a.x) / (b.x - a.x))
					if i == n - 1 and "r" in ends: b = a.lerp(b, (w - 0.2 - a.x) / (b.x - a.x))
					timber(a, b, 0.26, 0.09, "beam")
	sagging(Vector2(-0.08 if "l" in ends else 0.0, 0.13), Vector2(w + (0.08 if "r" in ends else 0.0), 0.13), k.rnd.randf_range(0.02, 0.06), 0.3, 0.12)
	if "l" in ends: post(0.0, h, 1)
	if "r" in ends: post(w, h, -1)
	soot(k.rnd.randf_range(0.6, w - 0.6), h, k.rnd.randf_range(0.5, 0.8), k.rnd.randf_range(0.9, minf(1.6, h)))
	on_plaster = false


## A corner post with two notched bands. way: which way the wall runs from it.
func post(x: float, h: float, way: int) -> void:
	timber(Vector2(x + way * 0.12, 0), Vector2(x + way * 0.12, h), 0.34, 0.09)
	# The bands of the two walls at a corner stand 3 mm apart in height, so that their tops do not flicker.
	for y in [0.5 + way * 0.0015, h * 0.66 + way * 0.0015]: k.beam(Vector3(x - way * 0.08, y, 0.06), Vector3(x + way * 0.32, y, 0.06), 0.13, 0.2, "beam", OUT, "sou")


## A carved bracket at x under a floor that stands out by j over the wall behind it. The wall's frame stands at the outer face.
func bracket(x: float, j: float, g := 0.3, drop := 1.1) -> void:
	var q := [Vector2(-j, 0), Vector2(0.14, 0), Vector2(0.16, -0.2), Vector2(0.02, -0.3), Vector2(-j * 0.35, -drop * 0.42), Vector2(-j * 0.45, -drop * 0.62), Vector2(-j + 0.13, -drop * 0.82), Vector2(-j + 0.1, -drop), Vector2(-j, -drop)]
	if over_walk:
		var near := minf(-j + 0.27, 0.12)
		q = [Vector2(-j, 0), Vector2(0.14, 0), Vector2(0.14, -0.06), Vector2(near, -0.09), Vector2(near, -0.3), Vector2(-j + 0.2, -drop * 0.55), Vector2(-j + 0.13, -drop * 0.82), Vector2(-j + 0.1, -drop), Vector2(-j, -drop)]
	for s in [-1, 1]:
		k.fan(q.map(func(c: Vector2) -> Vector3: return Vector3(x + s * g / 2, c.y, c.x)), q.map(func(c: Vector2) -> Vector2: return Vector2((c.x + j) * 64 + 4, 63 + c.y * 50)), Vector3(s, 0, 0), "beam")
	for i in range(1, 7):
		var a := Vector3(x, q[i].y, q[i].x)
		var b := Vector3(x, q[i + 1].y, q[i + 1].x)
		k.strip(a, b, RIGHT, g, (b - a).cross(RIGHT) * -1.0 if (b - a).cross(RIGHT).z < 0 else (b - a).cross(RIGHT), "beam")


## Brackets along a wall w wide, and the dark underside of the floor on them.
func jetty(w: float, j: float, count: int, g := 0.3, drop := 1.1, from := 0.0) -> void:
	for i in count: bracket(lerpf(from + 0.2, w - 0.2, float(i) / maxi(1, count - 1)), j, g, drop)
	k.surf(Vector3.ZERO, RIGHT, Vector3.FORWARD, [Vector2(0, 0), Vector2(w, 0), Vector2(w, j), Vector2(0, j)], Vector3.DOWN, DARK)


## The gable over a wall w wide, its peak at h. fills: tiles for each attic floor from the lowest up.
func gable(w: float, h: float, fills: Array, plain := false, hoist := false, lit := 0) -> void:
	var y := 0.0
	var row := 0
	while y < h - 0.3:
		var top := y + 2.3
		if h - top < 1.0: top = h
		var a := w / 2 * (1.0 - y / h)
		var b := w / 2 * (1.0 - top / h)
		var th := top - y
		under(Transform3D(Basis.IDENTITY, Vector3(w / 2, y, 0)), func() -> void:
			k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(-b, -th), Vector2(b, -th), Vector2(a, 0), Vector2(-a, 0)] if b > 0.02 else [Vector2(0, -th), Vector2(a, 0), Vector2(-a, 0)], OUT, fills[row % fills.size()])
			if plain: return
			sagging(Vector2(-a, 0.12), Vector2(a, 0.12), 0.04, 0.3, 0.12)
			if b > 0.3: attic(a, b, th, row, lit)
			else:
				if th > 1.7: casement(Vector2(0, 0.35), 0.62, 0.95, 0)
				if hoist: hoist_beam(th * 0.52 + 0.5))
		y = top
		row += 1
	if plain: return
	for s in [0, w]: k.beam(Vector3(s, 0, 0.103 if s else 0.1), Vector3(w / 2, h, 0.103 if s else 0.1), 0.2, 0.3, wood, UP, "sod")


func attic(a: float, b: float, th: float, row: int, lit: int) -> void:
	var bays := maxi(1, roundi(b * 2 / 1.45))
	for i in bays + 1: timber(Vector2(lerpf(-b, b, float(i) / bays), 0), Vector2(lerpf(-b, b, float(i) / bays), th), 0.2)
	for i in bays:
		var x0 := lerpf(-b, b, float(i) / bays) + 0.08
		var x1 := lerpf(-b, b, float(i + 1) / bays) - 0.08
		if (i + row) % 2 == (bays / 2) % 2 or bays < 3:
			var y := k.rnd.randf_range(0.45, 0.8)
			casement(Vector2((x0 + x1) / 2, y), minf(k.rnd.randf_range(0.7, 0.95), x1 - x0 + 0.05), minf(1.3, th - y - 0.15), lit if i == bays / 2 and row == 0 else 0)
		else:
			timber(Vector2(x0, 0.2), Vector2(x1, th - 0.1), 0.18, 0.05)
			timber(Vector2(x0, th - 0.1), Vector2(x1, 0.2), 0.18, 0.04)
	for s in [-1, 1]: timber(Vector2(s * (a - 0.4), 0.2), Vector2(s * b, th * 0.8), 0.18, 0.05)


## A beam over the top window with a wheel, a rope and a crate on the hook.
func hoist_beam(y: float) -> void:
	k.beam(Vector3(0, y, 0), Vector3(0, y + 0.1, 1.15), 0.2, 0.24, "beam", UP, "soude")
	k.beam(Vector3(0, y - 0.6, 0.0), Vector3(0, y - 0.05, 0.65), 0.14, 0.14, "beam", UP, "sod")
	k.collar(Vector3(0, y - 0.1, 1.0), RIGHT, 0.17, 0.09)
	k.pipe([Vector3(0, y - 0.05, 1.0), Vector3(0, y - 3.4, 1.0)], 0.025, "sack", 0.0, 3)
	k.block(Vector3(-0.2, y - 3.8, 0.8), Vector3(0.2, y - 3.4, 1.2), ["sack"], "neswd")


## A steep roof whose ridge runs along local x, over a house d deep in local z. It sags in the middle and flares at the eaves.
## trim: the eave on the local +z side stops this far short of the far end, to make room for a turret.
func steep_roof(length: float, d: float, h: float, tiles: Array, over := 0.4, sag := 0.25, trim := 0.0) -> void:
	var n := maxi(2, roundi(length / 2.8))
	var knee := 0.17
	for s in [1, -1]:
		var ridge := []
		var bend := []
		var eave := []
		for i in n + 1:
			var x := lerpf(-over, length + over, float(i) / n)
			var down: float = sin(PI * i / n) * sag
			var wob := k.rnd.randf_range(-0.05, 0.05)
			ridge.append(Vector3(x, h - down, d / 2))
			bend.append(Vector3(x, h * knee - down * 0.6 + wob, d / 2 + s * d / 2 * (1.0 - knee)))
			eave.append(Vector3(x, -0.1 + wob * 0.6, d / 2 + s * (d / 2 + over + 0.1)))
		slope(ridge, bend, Vector3(0, 0.6, s), tiles)
		var short: bool = trim > 0.0 and s == 1
		if short:
			# Drop the stretches past the turret and end the last one at it.
			while eave.size() > 2 and eave[-2].x > length - trim:
				eave.pop_back()
				bend.pop_back()
			var t: float = (length - trim - eave[-2].x) / (eave[-1].x - eave[-2].x)
			eave[-1] = eave[-2].lerp(eave[-1], t)
			bend[-1] = bend[-2].lerp(bend[-1], t)
		slope(bend, eave, Vector3(0, 1.0, s), tiles)
		for i in eave.size() - 1:
			# The eave's edge, and the dark below it.
			k.strip(eave[i] - UP * 0.06, eave[i + 1] - UP * 0.06, UP, 0.14, Vector3(0, 0, s), wood)
			var in0 := Vector3(eave[i].x, eave[i].y, d / 2 + s * d / 2)
			var in1 := Vector3(eave[i + 1].x, eave[i + 1].y, d / 2 + s * d / 2)
			k.fan([eave[i] - UP * 0.1, eave[i + 1] - UP * 0.1, in1, in0], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.DOWN, "dark")
		for end in [-over, length + over]:
			# The edge beams of the two slopes, and the two lengths of each, stand 3 mm apart where they cross.
			var x: float = end + (0.003 if s < 0 else 0.0)
			k.beam(Vector3(x, h - 0.08, d / 2), Vector3(x, h * knee - 0.1, d / 2 + s * d / 2 * (1.0 - knee)), 0.1, 0.3, wood, UP, "sod")
			if short and x > 0.0: continue
			k.beam(Vector3(x + 0.006, h * knee - 0.08, d / 2 + s * d / 2 * (1.0 - knee)), Vector3(x + 0.006, -0.2, d / 2 + s * (d / 2 + over + 0.1)), 0.1, 0.28, wood, UP, "sode")
	for i in n: k.beam(Vector3(lerpf(-over, length + over, float(i) / n), h + 0.03 - sin(PI * i / n) * sag, d / 2), Vector3(lerpf(-over, length + over, float(i + 1) / n), h + 0.03 - sin(PI * (i + 1) / n) * sag, d / 2), 0.28, 0.14, "beam_dark", UP, "sou")


## One side of a roof from its ridge line to its eave line.
func slope(ridge: Array, eave: Array, n: Vector3, tiles: Array) -> void:
	var along := 0.0
	for i in ridge.size() - 1:
		k.patch(ridge[i], ridge[i + 1], eave[i + 1], eave[i], n, tiles, Vector2(along, 0))
		along += ridge[i].distance_to(ridge[i + 1])


## Rows of small dormers on the side of a steep roof that faces local +z. rows: how many in each, from the eaves up. from: where they begin.
func dormers(from: float, length: float, d: float, h: float, rows: Array, tiles: Array, lit_one := -1) -> void:
	var no := 0
	for r in rows.size():
		var y: float = h * (0.2 + r * 0.26)
		for i in rows[r]:
			var x: float = from + (i + 0.5 + r * 0.15 + k.rnd.randf_range(-0.08, 0.08)) * length / rows[r]
			dormer(Vector3(x, y, d - d / 2 * (y / h) + 0.12), 1.05 - r * 0.15, d / 2 / h, tiles, 2 if no == lit_one else 0)
			no += 1


## o is the middle of its foot. run is how far the main roof goes back for each metre up.
func dormer(o: Vector3, w: float, run: float, tiles: Array, lit: int) -> void:
	under(Transform3D(Basis(OUT, k.rnd.randf_range(-0.05, 0.05)), o), func() -> void:
		var a := w / 2
		var hi := 0.95
		var peak := hi + w * 0.75
		k.surf(Vector3.ZERO, RIGHT, Vector3.DOWN, [Vector2(-a, -hi), Vector2(0, -peak), Vector2(a, -hi), Vector2(a, 0.25), Vector2(-a, 0.25)], OUT, ["boards_soot_a"])
		casement(Vector2(0, 0.08), w * 0.72, 0.9, lit, 0.05)
		for s in [-1, 1]:
			k.fan([Vector3(s * a, hi, 0), Vector3(s * a, hi, -hi * run - 0.2), Vector3(s * a, -0.25, 0)], [Vector2(0, 0), Vector2(50, 0), Vector2(0, 63)], Vector3(s, 0, 0), "boards_soot_b")
			var back := -(peak * run) - 0.15
			k.patch(Vector3(0, peak + 0.06, back), Vector3(0, peak + 0.08, 0.26), Vector3(s * (a + 0.2), hi - 0.2, 0.26), Vector3(s * (a + 0.2), hi - 0.18, back * 0.65), Vector3(s, 0.8, 0), tiles)
			k.strip(Vector3(s * (a + 0.2), hi - 0.24, 0.265), Vector3(0, peak + 0.02, 0.265), UP, 0.17, OUT, "beam"))


## A crooked chimney: stacked blocks that wander, a wide cap, pots and soot.
func chimney(at: Vector3, h: float, w := 0.9, lean := Vector3(0.12, 0, 0.05), pots := 2) -> void:
	var y := 0.0
	var c := at
	while y < h:
		var s := minf(1.0, h - y)
		k.block(c + Vector3(-w / 2, 0, -w * 0.42), c + Vector3(w / 2, s + 0.01, w * 0.42), BRICK, "esu" if y < 1.0 else "neswu")
		c += UP * s + lean * k.rnd.randf_range(0.5, 1.5) * (-0.7 if y > h * 0.5 else 1.0)
		y += s
	for q in [["e", Vector3(w / 2, 0, 0), w * 0.8], ["s", Vector3(0, 0, w * 0.42), w * 0.95]]:
		at_wall(c + q[1] - UP * 0.02, q[0], func() -> void: soot(0, 0, q[2] * 0.7, minf(2.2, h * 0.5), 0.12))
	k.block(c + Vector3(-w * 0.62, 0, -w * 0.55), c + Vector3(w * 0.62, 0.18, w * 0.55), ["stone_c"], "neswd")
	k.block(c + Vector3(-w * 0.62, 0.18, -w * 0.55), c + Vector3(w * 0.62, 0.181, w * 0.55), ["coal"], "u")
	k.block(c + Vector3(-w * 0.45, 0.18, -w * 0.4), c + Vector3(w * 0.45, 0.42, w * 0.4), BRICK, "neswu", ["coal"])
	for i in pots: k.pipe([c + Vector3((i - (pots - 1) / 2.0) * w * 0.5, 0.38, 0), c + Vector3((i - (pots - 1) / 2.0) * w * 0.58, 0.95 + i * 0.12, 0)], 0.14, "copper", 0.0)


## One floor of an eight-sided corner turret. skip: the sides that stand inside the house, counted from the south-east side round to the south-west.
func turret_floor(c: Vector3, r: float, y0: float, y1: float, tiles: Array, spec: String) -> void:
	for i in 8:
		if spec[i] == "-": continue
		var a := c + Vector3(cos(TAU * (i + 0.5) / 8), 0, sin(TAU * (i + 0.5) / 8)) * r
		var b := c + Vector3(cos(TAU * (i + 1.5) / 8), 0, sin(TAU * (i + 1.5) / 8)) * r
		var n := ((a + b) / 2 - c).normalized()
		var w := a.distance_to(b)
		var h := y1 - y0
		on_plaster = tiles[0].begins_with("plaster")
		under(Transform3D(Basis(UP, atan2(n.x, n.z)), b + UP * y0), func() -> void:
			k.sheet(w, 0, h, tiles)
			for x in [0.06, w - 0.06]: timber(Vector2(x, 0), Vector2(x, h), 0.19, 0.05)
			timber(Vector2(0, 0.12), Vector2(w, 0.12), 0.28, 0.09)
			timber(Vector2(0, h * 0.36), Vector2(w, h * 0.36), 0.14, 0.04)
			if spec[i] in "WDL":
				if spec[i] == "D": soot(w / 2, h * 0.38, w * 0.4, h * 0.34)
				casement(Vector2(w / 2, h * 0.38), w * 0.7, h * 0.52, {"W": 0, "D": 2, "L": 1}[spec[i]])
			elif spec[i] == "X": timber(Vector2(0.1, h * 0.4), Vector2(w - 0.1, h - 0.1), 0.17, 0.045))


## Rings of an eight-sided shape: the corbel under a turret or its bent spire. rings: [height, radius, how far it has bent].
func rings(c: Vector3, list: Array, tiles: Array, bend := Vector3.ZERO, tilt := 0.1) -> void:
	for q in list.size() - 1:
		for i in 8:
			var p := func(ring: Array, s: int) -> Vector3: return c + bend * ring[2] + Vector3(cos(TAU * (s + 0.5) / 8) * ring[1], ring[0], sin(TAU * (s + 0.5) / 8) * ring[1])
			var lo: Array = list[q]
			var hi: Array = list[q + 1]
			var n: Vector3 = p.call(lo, i) + p.call(lo, i + 1) - 2 * c
			k.patch(p.call(hi, i + 1), p.call(hi, i), p.call(lo, i), p.call(lo, i + 1), Vector3(n.x, tilt, n.z), tiles)


## A shack knocked together from boards, with a sheet of tin for a roof. at is its north-west foot. It has no north side.
func shack(at: Vector3, size: Vector3, tiles: Array, east: int, south: int) -> void:
	under(Transform3D(Basis.from_euler(Vector3(k.rnd.randf_range(-0.03, 0.03), k.rnd.randf_range(-0.04, 0.04), k.rnd.randf_range(-0.04, 0.04))), at), func() -> void:
		k.block(Vector3.ZERO, size, tiles, "eswd")
		at_wall(Vector3(0, 0, size.z), "s", func() -> void:
			if south >= 0: casement(Vector2(size.x * 0.5, 0.6), 0.72, 0.85, south, 0.03)
			for x in [0.07, size.x - 0.07]: timber(Vector2(x, -0.05), Vector2(x, size.y), 0.16, 0.05)
			timber(Vector2(-0.05, 0.05), Vector2(size.x + 0.05, 0.05), 0.18, 0.06))
		at_wall(Vector3(size.x, 0, size.z), "e", func() -> void:
			if east >= 0: casement(Vector2(size.z * 0.5, 0.6), 0.62, 0.8, east, 0.03)
			timber(Vector2(0.07, -0.05), Vector2(0.07, size.y), 0.16, 0.05))
		var top := size.y
		var a := Vector3(-0.2, top + 0.45, -0.15)
		var b := Vector3(size.x + 0.25, top + 0.4, -0.15)
		var c := Vector3(size.x + 0.25, top - 0.08, size.z + 0.35)
		var d := Vector3(-0.2, top - 0.04, size.z + 0.35)
		k.patch(a, b, c, d, UP, TIN)
		k.strip(d - UP * 0.03, c - UP * 0.03, UP, 0.06, OUT, "iron")
		k.strip(c - UP * 0.03, b - UP * 0.03, UP, 0.06, RIGHT, "iron"))


## A wall that no street looks on: boards or plaster, posts, a sill beam and a few windows.
func plain_wall(w: float, h: float, tiles: Array, windows: Array, lit := -1, braces := "") -> void:
	k.sheet(w, 0, h, tiles)
	timber(Vector2(0, 0.13), Vector2(w, 0.13), 0.26, 0.1)
	for i in 5: timber(Vector2(lerpf(0.12, w - 0.12, i / 4.0), 0), Vector2(lerpf(0.12, w - 0.12, i / 4.0), h), 0.24)
	on_plaster = tiles == PLASTER
	for i in windows.size():
		soot(windows[i], 0.85, 0.5, 0.7)
		casement(Vector2(windows[i], 0.85), 0.8, 1.1, 2 if i == lit else 0)
	for i in 4:
		if braces.length() <= i or braces[i] == ".": continue
		var x0 := lerpf(0.12, w - 0.12, i / 4.0) + 0.1
		var x1 := lerpf(0.12, w - 0.12, (i + 1) / 4.0) - 0.1
		timber(Vector2(x0, 0.25 if braces[i] == "/" else h - 0.1), Vector2(x1, h - 0.1 if braces[i] == "/" else 0.25), 0.2, 0.05)
	on_plaster = false
