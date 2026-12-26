extends "build_street.gd"
## The ward's ground props, chains and small dirt.


func extra(list: Dictionary) -> void:
	for l in SIZE.cables: list["chain_%d" % l] = chain.bind(l)
	list["gutter"] = gutter
	list["runoff_gutter"] = runoff.bind("straight")
	list["runoff_gutter_corner"] = runoff.bind("corner")
	list["runoff_gutter_drain"] = runoff.bind("drain")
	list["plank_walk"] = plank_walk
	list["plank_walk_drain"] = plank_walk_drain
	list["bottles_a"] = bottles.bind(4)
	list["bottles_b"] = bottles.bind(2)
	for i in 3: list["rubbish_sack_%s" % "abc"[i]] = rubbish_sack.bind([0.5, 0.6, 0.7][i])
	list["cleric_lantern_old"] = box_lantern.bind(false)
	list["lantern_mended"] = box_lantern.bind(true)
	list["chimney_vent"] = chimney_vent
	list["wall_vent"] = wall_vent
	list["ash_heap"] = ash_heap
	list["refuse_heap"] = refuse_heap
	list["coal_hatch"] = coal_hatch
	list["prop_beam"] = prop_beam
	list["lean_shed"] = lean_shed


## A square timber or bar with sharp edges, 12 triangles.
func plank(a: Vector3, b: Vector3, w: float, h: float, region := "timber_a", up := Vector3.UP, rough := 0.006) -> void:
	beam(a, b, w, h, region, up, 0.0, rough)


## A lumpy round thing. soft: how far its light is that of level ground, so that ash and dust show no facets.
## rings: [height, radius along x, radius along z, and how far its middle has moved in x and z] from the foot up. The last ring closes with a lid.
func lump(rings: Array, region: String, sides := 7, rough := 0.025, soft := 0.0) -> void:
	var rows := []
	for r in rings:
		var row := []
		var mid := Vector3(r[3], 0, r[4]) if r.size() > 3 else Vector3.ZERO
		for s in sides:
			var d := spoke(s, sides, 0.3)
			row.append(mid + Vector3(d.x * r[1], r[0], d.z * r[2]) + Vector3(rnd.randf_range(-rough, rough), rnd.randf_range(-rough, rough) * (0.0 if r[0] <= 0.0 else 1.0), rnd.randf_range(-rough, rough)))
		rows.append(row)
	for i in rows.size() - 1:
		var slope: float = rings[i][1] - rings[i + 1][1]
		for s in sides:
			var t := (s + 1) % sides
			var n: Vector3 = spoke(s, sides, 0.3 + PI / sides) * (rings[i + 1][0] - rings[i][0]) + Vector3.UP * slope
			# A quad out of level bends, so each half gets its own light.
			for p in [[rows[i][s], rows[i][t], rows[i + 1][t]], [rows[i][s], rows[i + 1][t], rows[i + 1][s]]]: lay(p, n.normalized().lerp(Vector3.UP, soft).normalized(), region, spoke(s, sides, 0.3 + PI / sides + PI / 2))
	for s in range(1, sides - 1): lay([rows[-1][0], rows[-1][s], rows[-1][s + 1]], Vector3.UP, region, Vector3.RIGHT)


## Two crossed strips of links along the points.
func links(points: Array, wide := 0.1) -> void:
	var run := 0.0
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK).normalized()
		var up := side.cross(d)
		var long := a.distance_to(b) * PPM
		for k in 2:
			var w: Vector3 = (up if k else side) * wide / 2
			var u := fposmod(run + k * 8.0, 16.0)
			poly([a + w, b + w, b - w, a - w], side if k else up, "chain", [Vector2(u, 0), Vector2(u + long, 0), Vector2(u + long, 7), Vector2(u, 7)])
		run += long


func chain(l: float) -> void:
	var sag := 0.13 * l
	links(range(9).map(func(i: int) -> Vector3: return Vector3(l * i / 8.0, hang(l * i / 8.0, l, sag), 0)), 0.11)
	for x in [0.0, l]: block(Vector3(x - 0.05, -0.1, -0.06), Vector3(x + 0.05, 0.1, 0.06), "iron_edge", 0.0, 0.004)


# ---------------------------------------------------------------- water on the ground

## One metre of cut channel stones, set in the paving along x. The ends are flush, so runs join.
func gutter() -> void:
	for side in [-1, 1]:
		var x := -0.5
		for w in ([0.56, 0.44] if side > 0 else [0.38, 0.62]):
			block(Vector3(x + 0.005, -0.05, minf(side * 0.27, side * 0.12)), Vector3(x + w - 0.005, 0.055 + rnd.randf() * 0.015, maxf(side * 0.27, side * 0.12)), "kerb_a", 0.025, 0.007)
			x += w
	lay([Vector3(-0.5, 0.014, -0.14), Vector3(0.5, 0.014, -0.14), Vector3(0.5, 0.014, 0.14), Vector3(-0.5, 0.014, 0.14)], Vector3.UP, "water", Vector3.RIGHT)


## A channel of rough boards that carries the lane's filth along the wall. The corner turns from -X to +Z.
func runoff(kind: String) -> void:
	var far := 0.5 if kind != "corner" else 0.17
	for z in [-0.17, 0.17]:
		var from := -0.5
		var to: float = 0.5 if kind != "corner" else (0.2 if z < 0 else -0.14)
		plank(Vector3(from, 0.055, z), Vector3(to, 0.055 + rnd.randf_range(-0.008, 0.008), z), 0.05, 0.15, "timber_b" if z < 0 else "timber_a")
	lay([Vector3(-0.5, 0.03, -0.15), Vector3(far, 0.03, -0.15), Vector3(far, 0.03, 0.15), Vector3(-0.5, 0.03, 0.15)], Vector3.UP, "muck", Vector3.RIGHT)
	if kind == "corner":
		plank(Vector3(0.17, 0.055, -0.2), Vector3(0.17, 0.055, 0.5), 0.05, 0.15, "timber_a")
		plank(Vector3(-0.17, 0.055, 0.14), Vector3(-0.17, 0.055, 0.5), 0.05, 0.15, "timber_b")
		lay([Vector3(-0.15, 0.03, 0.15), Vector3(0.15, 0.03, 0.15), Vector3(0.15, 0.03, 0.5), Vector3(-0.15, 0.03, 0.5)], Vector3.UP, "muck", Vector3.BACK)
	for p in [Vector3(-0.3, 0, 0.215), Vector3(-0.2, 0, -0.215)]: plank(p, p + Vector3(0.01, 0.17, 0), 0.045, 0.045, "timber_edge", Vector3.BACK)
	if kind != "drain": return
	# The end: a sunk iron grate in a ring of old stones.
	for q in [[Vector3(0.2, -0.05, -0.36), Vector3(0.95, 0.08, -0.2)], [Vector3(0.2, -0.05, 0.2), Vector3(0.95, 0.075, 0.36)], [Vector3(0.8, -0.05, -0.19), Vector3(0.97, 0.085, 0.19)]]: block(q[0], q[1], "stone_b", 0.03, 0.01)
	picture(Vector3(0.36, 0.014, -0.2), Vector3(0.45, 0, 0), Vector3(0, 0, 0.4), "dark")
	picture(Vector3(0.36, 0.045, -0.2), Vector3(0.45, 0, 0), Vector3(0, 0, 0.4), "grate")


# ---------------------------------------------------------------- boards underfoot

## Three odd boards on sleepers over the mud, along z.
func plank_walk() -> void:
	for z in [-0.72, 0.68]: plank(Vector3(-0.47, 0.03, z), Vector3(0.46, 0.03, z + 0.04), 0.14, 0.07, "timber_b")
	var x := -0.33
	for i in 3:
		beam(Vector3(x, 0.09, -0.98 + rnd.randf() * 0.12), Vector3(x + rnd.randf_range(-0.03, 0.03), 0.09 + rnd.randf_range(0, 0.015), 0.98 - rnd.randf() * 0.14), 0.3, 0.055, "timber_a" if i != 1 else "timber_b", Vector3.UP, 0.014, 0.01)
		x += 0.33
	for q in [[-0.33, -0.7], [0.0, -0.7], [0.33, 0.7], [0.0, 0.7]]: bolt(Vector3(q[0], 0.115, q[1]), Vector3.UP, 0.025)


## Two long boards over the open drain, along x: they sag, and cleats hold them together.
func plank_walk_drain() -> void:
	for side in [-1, 1]:
		var z: float = side * 0.15
		var low: float = -0.02 - 0.02 * (side + 1)
		beam(Vector3(-1.65 + 0.05 * (side + 1), 0.07, z), Vector3(0.02, 0.07 + low, z), 0.285, 0.07, "timber_a" if side > 0 else "timber_b", Vector3.UP, 0.015, 0.006)
		beam(Vector3(0.0, 0.07 + low, z), Vector3(1.65 - 0.04 * (1 - side), 0.07, z), 0.28, 0.07, "timber_a" if side > 0 else "timber_b", Vector3.UP, 0.015, 0.006)
	for x in [-1.0, -0.1, 0.85]: plank(Vector3(x, 0.115 - 0.035 * (1.0 - absf(x)), -0.29), Vector3(x + 0.05, 0.115 - 0.035 * (1.0 - absf(x)), 0.29), 0.11, 0.035, "timber_edge")
	for x in [-1.56, 1.56]: block(Vector3(x - 0.1, -0.02, -0.33), Vector3(x + 0.1, 0.045, 0.33), "stone_b", 0.02, 0.01)


# ---------------------------------------------------------------- what people throw away

func bottles(count: int) -> void:
	for i in count:
		var tall: float = [0.2, 0.17, 0.2, 0.15][i]
		var r: float = [0.045, 0.055, 0.042, 0.05][i]
		var spot: Vector3 = [Vector3(-0.09, 0, -0.03), Vector3(0.05, 0.053 if count == 2 else 0.0, -0.07), Vector3(0.02, 0.045, 0.1), Vector3(-0.17, 0, 0.07)][i]
		var shape := turned.bind([[0, r], [tall * 0.55, r], [tall * 0.75, r * 0.38], [tall, r * 0.42]], "bottle" if i != 1 else "pot", "dark", 6, false, rnd.randf())
		var foot := func() -> void: at(Vector3.ZERO, disc.bind(0.0, r, "dark", 6), Vector3(PI, 0, 0))
		# The third has fallen over, and shows its foot.
		at(spot, shape, Vector3(PI / 2 - 0.02, 0.9, 0) if i == 2 or count == 2 and i == 1 else Vector3(rnd.randf_range(-0.04, 0.04), 0, 0))
		if i == 2 or count == 2 and i == 1: at(spot, foot, Vector3(PI / 2 - 0.02, 0.9, 0))


func rubbish_sack(h: float) -> void:
	var k := h / 0.6
	var fat := rnd.randf_range(0.95, 1.1)
	at(Vector3.ZERO, sack_body.bind(k, fat, "sacking"), Vector3(rnd.randf_range(-0.05, 0.05), 0, 0))


## A slumped sack. The cloth has sunk to one side and the tied neck hangs over.
func sack_body(k: float, fat: float, region: String) -> void:
	var w := k * fat
	lump([[0.0, 0.25 * w, 0.21 * w], [0.09 * k, 0.32 * w, 0.27 * w], [0.23 * k, 0.27 * w, 0.24 * w, 0.02 * k, 0.01 * k], [0.36 * k, 0.16 * w, 0.14 * w, 0.06 * k, 0.03 * k], [0.44 * k, 0.05 * w, 0.045 * w, 0.11 * k, 0.05 * k], [0.55 * k, 0.1 * w, 0.06 * w, 0.17 * k, 0.07 * k]], region, 7, 0.026 * k)
	at(Vector3(0.112 * k, 0.44 * k, 0.05 * k), turned.bind([[-0.025 * k, 0.04 * k], [-0.02 * k, 0.072 * k], [0.02 * k, 0.072 * k], [0.025 * k, 0.04 * k]], "rope", "", 6), Vector3(0.15, 0, -0.45))


## A hand lantern the size of assets/sprites/decor/lantern.png, 0.18 wide and 0.28 high: a dark case, grey bands over and under the pane, a ring on top.
## The mended one is dented tin with a patch.
func box_lantern(mended: bool) -> void:
	var case := "tin" if mended else "iron"
	var w := 0.09
	xf = Transform3D(Basis(Vector3.BACK, 0.07) if mended else Basis.IDENTITY, Vector3(0, 0.006 if mended else 0.0, 0))
	block(Vector3(-w + 0.01, 0, -w + 0.01), Vector3(w - 0.01, 0.022, w - 0.01), "iron", 0.0, 0.0)
	block(Vector3(-w, 0.02, -w), Vector3(w, 0.045, w), "stone_edge" if not mended else case, 0.0, 0.002)
	block(Vector3(-w, 0.16, -w), Vector3(w, 0.185, w), "stone_edge" if not mended else case, 0.0, 0.002)
	turned([[0.185, 0.125], [0.205, 0.075], [0.222, 0.07], [0.223, 0.0]], case, "", 4, true, PI / 4)
	for x in [-1, 1]:
		for z in [-1, 1]: block(Vector3(x * (w - 0.012) - 0.014, 0.04, z * (w - 0.012) - 0.014), Vector3(x * (w - 0.012) + 0.014, 0.165, z * (w - 0.012) + 0.014), "iron", 0.0, 0.0)
	for s in 4:
		at(Vector3(0, 0.1025, 0), func() -> void: picture(Vector3(-w + 0.02, 0.06, w - 0.012), Vector3(w * 2 - 0.04, 0, 0), Vector3(0, -0.12, 0), "flame", true), Vector3(0, s * PI / 2, 0))
	if mended:
		# A plate of other metal, riveted over the broken corner.
		block(Vector3(0.02, 0.03, w - 0.004), Vector3(0.095, 0.1, w + 0.008), "pipe_copper", 0.0, 0.003)
		for q in [Vector3(0.032, 0.042, w + 0.008), Vector3(0.083, 0.088, w + 0.008)]: bolt(q, Vector3.BACK, 0.008)
	tube(arc(Vector3(0, 0.25, 0), Vector3(0.034, 0, 0), Vector3(0, 0.028, 0), 0, TAU, 6), 0.0085, "iron", 3, Vector3.BACK, false)
	lamp_at(Vector3(0, 0.1, 0))
	xf = Transform3D.IDENTITY


# ---------------------------------------------------------------- smoke and dirt

## A squat stack for a roof, with a leaning iron cowl. Smoke leaves at 1.18 m.
func chimney_vent() -> void:
	block(Vector3(-0.3, -0.3, -0.27), Vector3(0.3, 0.55, 0.27), "brick", 0.0, 0.015)
	block(Vector3(-0.36, 0.53, -0.33), Vector3(0.36, 0.65, 0.33), "stone_b", 0.03, 0.012)
	for s in 2: at(Vector3(0, 0.53, 0), func() -> void: soot(Vector3(0.03, 0, 0.29), 0.5, 0.7), Vector3(0, s * PI / 2, 0))
	at(Vector3(-0.1, 0.63, 0), func() -> void:
		turned([[0, 0.16], [0.06, 0.13], [0.34, 0.12]], "pipe_iron", "dark", 7, true)
		for k in 3: plank(spoke(k, 3) * 0.1 + Vector3(0, 0.3, 0), spoke(k, 3) * 0.12 + Vector3(0, 0.5, 0), 0.03, 0.02, "iron", Vector3.BACK)
		turned([[0.47, 0.2], [0.6, 0.02]], "iron", "", 7, true), Vector3(0.05, 0, 0.12))
	at(Vector3(0.19, 0.63, 0.02), turned.bind([[0, 0.12], [0.2, 0.09], [0.26, 0.11]], "pot", "dark", 7, true), Vector3(0, 0, -0.06))


## An iron grille low in a wall. It has breathed soot up the wall for years. The origin is the middle of the grille, on the wall.
func wall_vent() -> void:
	picture(Vector3(-0.36, 0.2, 0.006), Vector3(0.72, 0, 0), Vector3(0, 1.0, 0), "soot")
	picture(Vector3(-0.2, 0.15, 0.012), Vector3(0.4, 0, 0), Vector3(0, -0.3, 0), "dark")
	picture(Vector3(-0.21, 0.155, 0.05), Vector3(0.42, 0, 0), Vector3(0, -0.31, 0), "grate")
	block(Vector3(-0.31, -0.24, 0), Vector3(0.31, -0.14, 0.11), "stone_a", 0.02, 0.008)
	block(Vector3(-0.32, 0.14, 0), Vector3(0.3, 0.26, 0.09), "stone_b", 0.02, 0.008)
	for x in [-0.255, 0.255]: block(Vector3(x - 0.055, -0.15, 0), Vector3(x + 0.055, 0.15, 0.08), "stone_b" if x < 0 else "stone_a", 0.0, 0.008)


func ash_heap() -> void:
	lump([[0.0, 0.5, 0.42], [0.06, 0.42, 0.35], [0.16, 0.27, 0.22], [0.25, 0.12, 0.1], [0.28, 0.04, 0.04]], "ash", 12, 0.006, 0.8)
	at(Vector3(0.36, 0, 0.26), lump.bind([[0.0, 0.2, 0.16], [0.05, 0.12, 0.1], [0.08, 0.04, 0.04]], "ash", 9, 0.006, 0.8))
	for i in 7:
		var a := rnd.randf() * TAU
		at(Vector3(cos(a) * 0.42, 0.03, sin(a) * 0.34), func() -> void: block(Vector3(-0.035, -0.03, -0.03), Vector3(0.035, 0.025, 0.03), "coal", 0.0, 0.01), Vector3(0, rnd.randf() * TAU, 0))
	plank(Vector3(-0.25, 0.13, 0.1), Vector3(0.02, 0.27, 0.17), 0.05, 0.045, "coal")


func refuse_heap() -> void:
	lump([[0.0, 0.52, 0.5], [0.14, 0.44, 0.42], [0.3, 0.24, 0.24], [0.4, 0.08, 0.08]], "refuse", 9, 0.045)
	plank(Vector3(-0.42, 0.05, 0.3), Vector3(0.1, 0.44, 0.05), 0.12, 0.03, "timber_b")
	plank(Vector3(0.3, 0.04, 0.4), Vector3(0.18, 0.5, -0.1), 0.09, 0.035, "timber_a")
	at(Vector3(0.3, 0.17, 0.16), turned.bind([[0, 0.06], [0.03, 0.095], [0.08, 0.1], [0.11, 0.08], [0.12, 0.095]], "pot", "dark", 7, true), Vector3(1.0, 0.6, 0.4))
	at(Vector3(-0.2, 0.2, 0.24), sack_body.bind(0.5, 1.0, "sacking"), Vector3(0.9, -0.4, 0))
	cloth([[Vector3(0.1, 0.36, 0.16), Vector3(0.34, 0.3, 0.1)], [Vector3(0.06, 0.2, 0.36), Vector3(0.36, 0.17, 0.32)], [Vector3(0.1, 0.02, 0.52), Vector3(0.38, 0.02, 0.48)]], "wash_rag", Vector3(0, 1, 1))


## Two sloping leaves over the coal hole, 0.8 m deep, against the wall behind it (-Z). One board has gone, and coal shows.
func coal_hatch() -> void:
	var w := 0.68
	for side in [-1, 1]:
		var x: float = side * (w - 0.07)
		block(Vector3(x - 0.09, -0.02, -0.4), Vector3(x + 0.09, 0.2, 0.34), "stone_b" if side > 0 else "stone_a", 0.03, 0.012)
		# The cheek under the slope.
		lay([Vector3(side * w, 0.18, 0.28), Vector3(side * w, 0.18, -0.4), Vector3(side * w, 0.56, -0.4)], Vector3(side, 0, 0), "timber_b", Vector3.BACK)
	block(Vector3(-w, -0.02, 0.28), Vector3(w, 0.17, 0.4), "stone_a", 0.03, 0.012)
	var up := Vector3(0, 0.76, 0.41).normalized()
	for i in 6:
		var x := -w + 0.115 + i * 0.226
		if i == 4: continue
		plank(Vector3(x, 0.61 + rnd.randf_range(-0.01, 0.01), -0.4), Vector3(x, 0.2, 0.36 + rnd.randf_range(-0.02, 0.02)), 0.213, 0.05, "timber_a" if i % 2 else "timber_b", up)
	lay([Vector3(0.66, 0.55, -0.4), Vector3(0.4, 0.55, -0.4), Vector3(0.4, 0.17, 0.3), Vector3(0.66, 0.17, 0.3)], up, "dark", Vector3.RIGHT)
	for q in [[-0.66, -0.04, -0.25], [-0.66, -0.04, 0.19], [0.02, 0.66, -0.25], [0.02, 0.66, 0.19]]:
		var y: float = 0.645 - (q[2] + 0.4) * 0.54
		plank(Vector3(q[0], y, q[2]), Vector3(q[1], y, q[2]), 0.075, 0.018, "iron", up, 0.0)
	at(Vector3(-0.14, 0.4, 0.1), func() -> void: tube(arc(Vector3.ZERO, Vector3(0.055, 0, 0), Vector3(0, 0.02, 0.055), 0, TAU, 6), 0.012, "iron_edge", 3, Vector3.UP, false))
	for i in 5: at(Vector3(0.44 + (i % 3) * 0.085, 0.24 + (i / 3) * 0.1, 0.27 - (i / 3) * 0.14), func() -> void: block(Vector3(-0.045, -0.04, -0.04), Vector3(0.045, 0.04, 0.04), "coal", 0.0, 0.014), Vector3(0.4, rnd.randf() * TAU, 0))


# ---------------------------------------------------------------- what breaks up a lane

## A timber that holds up a leaning wall: 0.8 m out, 3 m high. The origin is on the wall, at the ground.
func prop_beam() -> void:
	block(Vector3(-0.24, 2.45, 0), Vector3(0.24, 3.0, 0.09), "timber_b", 0.02, 0.008)
	beam(Vector3(0.03, 0.06, 0.66), Vector3(0, 2.8, 0.12), 0.27, 0.27, "timber_a", Vector3.BACK, 0.035, 0.012)
	beam(Vector3(0, 0.95, 0.0), Vector3(0.01, 1.0, 0.55), 0.17, 0.17, "timber_b", Vector3.UP, 0.02)
	block(Vector3(-0.3, -0.03, 0.5), Vector3(0.32, 0.13, 0.8), "stone_a", 0.04, 0.014)
	block(Vector3(-0.12, 0.12, 0.7), Vector3(0.13, 0.26, 0.8), "timber_b", 0.0, 0.01)
	at(Vector3(0.012, 1.9, 0.31), func() -> void: block(Vector3(-0.155, 0, -0.155), Vector3(0.155, 0.09, 0.155), "iron", 0.0, 0.004, "", true), Vector3(-0.194, 0, 0))
	for k in 2: at(Vector3(0.02, 0.99 + k * 0.055, 0.49), func() -> void: rope(arc(Vector3.ZERO, Vector3(0.2, 0, 0), Vector3(0, 0, 0.2), 0.39 + PI / 8, TAU + 0.39 + PI / 8, 4), 0.028), Vector3(-0.194, 0, 0))


## A shed of scrap boards against the wall behind it, 2 x 1 x 2. The door hangs open a hand's breadth.
func lean_shed() -> void:
	for x in [-0.92, 0.92]:
		plank(Vector3(x, 0, 0.4), Vector3(x + 0.02, 1.52, 0.4), 0.15, 0.15, "grey_b", Vector3.BACK)
	plank(Vector3(-1.02, 1.5, 0.42), Vector3(1.03, 1.46, 0.42), 0.14, 0.14, "grey_a")
	# The front: odd boards, a gap where the door is.
	var x := -0.86
	var i := 0
	while x < 0.86:
		var b := minf([0.24, 0.19, 0.27, 0.21][i % 4], 0.88 - x)
		if x < 0.0 or x > 0.62: plank(Vector3(x + b / 2, 0.03 + rnd.randf() * 0.06, 0.43), Vector3(x + b / 2 + rnd.randf_range(-0.012, 0.012), 1.45, 0.43), b - 0.012, 0.04, "grey_b" if i % 3 == 1 else "grey_a", Vector3.BACK)
		x += b
		i += 1
	lay([Vector3(-0.1, 0, 0.36), Vector3(0.78, 0, 0.36), Vector3(0.78, 1.45, 0.36), Vector3(-0.1, 1.45, 0.36)], Vector3.BACK, "dark", Vector3.RIGHT)
	at(Vector3(0.63, 0.06, 0.45), func() -> void:
		for k in 3: plank(Vector3(-0.1 - k * 0.2, 0, 0), Vector3(-0.1 - k * 0.2, 1.36, 0), 0.19, 0.035, "grey_a" if k != 1 else "grey_b", Vector3.BACK)
		for y in [0.28, 1.08]: plank(Vector3(-0.6, y, 0.025), Vector3(0.0, y + 0.02, 0.025), 0.03, 0.1, "iron"), Vector3(0, 0.32, 0))
	# The sides, a few boards each. A nailed patch on the east one.
	for side in [-1, 1]:
		for k in 3: plank(Vector3(side * 0.95, 0.03 * k, -0.35 + k * 0.29), Vector3(side * 0.95, 1.8 - k * 0.13, -0.35 + k * 0.29), 0.04, 0.275, "grey_a" if k % 2 else "grey_b", Vector3.BACK)
	plank(Vector3(1.0, 0.6, -0.36), Vector3(1.0, 0.75, 0.3), 0.03, 0.22, "grey_a")
	# The roof: boards that lap, and a stone to hold them.
	for k in 6:
		var rx := -0.92 + k * 0.368
		plank(Vector3(rx, 1.95 + (k % 2) * 0.03, -0.5), Vector3(rx + rnd.randf_range(-0.02, 0.02), 1.51 + (k % 2) * 0.03, 0.62 - rnd.randf() * 0.07), 0.385, 0.045, "grey_b" if k % 2 else "grey_a")
	block(Vector3(0.3, 1.72, -0.12), Vector3(0.58, 1.9, 0.12), "stone_a", 0.0, 0.03)
