extends "kit.gd"
## Builds the household things into assets/models/scenery/ward/, with their atlas and material.
##   python tools/art/lower_ward/household/draw_atlas.py
##   Godot --headless --path . -s tools/art/lower_ward/household/build_household.gd
## "-- pot_ boots" builds only the models whose names begin so.
## Origin at the centre of the base and front to +Z. What hangs has its origin at the hook.

func _initialize() -> void:
	start()
	for name in ["pot_b", "kettle", "basket_a", "onion_string", "blanket_folded", "washbasin", "boots", "sewing_box", "carved_toy",
			"clothes_cord", "wall_shelf", "shelf_jars", "wall_pegs", "pegs_clothes", "sack_a", "sack_b", "herb_bundle_a", "herb_bundle_b", "rug", "bowl_set", "drip_pot",
			"basket_b", "rope_coil", "broom", "patched_curtain", "game_board", "candle_stub",
			"mending_pot_a", "mending_pot_b", "mending_pot_c", "mending_pot_d", "mending_pot_e", "coal_sack_a", "coal_sack_b", "pegs_apron", "shelf_goods_a", "shelf_goods_b", "shelf_goods_c",
			"chain_a", "chain_b", "hoops", "cart_wheel", "ladle_bucket", "meal", "paper_rolls", "rag_heap", "harness", "wood_stack", "file_tray",
			"pot_a", "pan", "bowl_a", "bowl_b", "mug_a", "mug_b", "jar_a", "jar_b", "jar_c", "bread_board", "blanket_thrown", "tool_roll", "straw_bed_b", "chamber_pot"]:
		save(name, Callable(self, name))
	quit()


# ---------------------------------------------------------------- kitchen

## An iron pot on three feet, with its handle up. The rim is worn bright.
func pot_b() -> void:
	for i in 3:
		var a := TAU * i / 3 + PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		tube([d * 0.1, d * 0.085 + Vector3.UP * 0.07], 0.017, "iron", 4, false)
	turned([[0.035, 0.0, "iron", 0.7], [0.04, 0.075, "", 0.8], [0.085, 0.128, ""], [0.14, 0.13, ""], [0.175, 0.1, "iron"],
		[0.19, 0.122, "iron"], [0.2, 0.122, "iron"], [0.2, 0.1, "dark"], [0.13, 0.095, "dark"], [0.12, 0.0]], "iron", 10)
	tube(arc(0.0, PI, 6, func(t: float) -> Vector3: return Vector3(cos(t) * 0.118, 0.185 + sin(t) * 0.15, 0)), 0.009, "iron_worn", 4)


## A copper kettle gone brown and burnt black at the foot: a low spout with a bend, and a wooden grip held up on two iron arms.
func kettle() -> void:
	tint = 0.78
	turned([[0.0, 0.0, "iron", 0.6], [0.0, 0.092, "iron", 0.8], [0.012, 0.098, "kettle_low", 0.9], [0.048, 0.093, "kettle", 0.85], [0.08, 0.082, "kettle"], [0.105, 0.045, "kettle"],
		[0.108, 0.05, "leather"], [0.12, 0.028, "kettle"], [0.124, 0.0]], "leather", 10)
	tint = 1.0
	turned([[0.12, 0.011, "iron_worn"], [0.136, 0.014, "iron_worn"], [0.142, 0.0]], "iron", 5)
	tint = 0.78
	tube([Vector3(0.08, 0.03, 0), Vector3(0.122, 0.045, 0), Vector3(0.132, 0.1, 0), Vector3(0.165, 0.118, 0)], 0.015, "kettle", 5)
	tint = 1.0
	for x in [-1, 1]: tube([Vector3(0.072 * x, 0.085, 0), Vector3(0.078 * x, 0.175, 0), Vector3(0.046 * x, 0.205, 0)], 0.009, "iron_worn", 4)
	tube([Vector3(-0.05, 0.204, 0), Vector3(0.05, 0.204, 0)], 0.016, "turned_wood", 5)


## A willow basket with an arched handle, a cloth tucked over what is in it.
func basket_a() -> void:
	turned([[0.0, 0.0, "wicker_in"], [0.0, 0.12, "wicker", 0.75], [0.045, 0.148, "wicker", 0.95], [0.095, 0.166, "cane"], [0.118, 0.18, "cane"], [0.122, 0.152, "wicker_in"],
		[0.07, 0.15]], "wicker", 12, 0.74)
	tube(arc(0.0, PI, 8, func(t: float) -> Vector3: return Vector3(cos(t) * 0.168, 0.105 + sin(t) * 0.2, 0)), 0.014, "cane", 4, false)
	turned([[0.095, 0.155, "linen_dark", 0.9], [0.128, 0.12, "linen", 0.85], [0.15, 0.05, "linen", 0.95], [0.152, 0.0]], "linen", 9, 0.72, 0.13)
	poly([Vector3(-0.06, 0.125, 0.09), Vector3(0.075, 0.125, 0.09), Vector3(0.07, 0.126, 0.14), Vector3(-0.05, 0.126, 0.142)], Vector3.UP, "linen")
	poly([Vector3(-0.05, 0.126, 0.142), Vector3(0.07, 0.126, 0.14), Vector3(0.015, 0.035, 0.134)], Vector3.BACK, "linen")


# ---------------------------------------------------------------- hung up

func bulb(at: Vector3, r: float, region: String, turn: float, lean: float) -> void:
	put(at, turn, lean)
	turned([[-r * 0.85, 0.0, "", 0.55], [-r * 0.6, r * 0.7, "", 0.8], [0.0, r, ""], [r * 0.6, r * 0.66, ""], [r * 1.3, 0.0]], region, 6)
	xf = Transform3D.IDENTITY


## Onions plaited on a cord in pairs, each pair turned a quarter from the last. The origin is the loop over the hook.
func onion_string() -> void:
	tube([Vector3(0.004, -0.07, 0), Vector3(0.012, -0.02, 0), Vector3(-0.012, -0.012, 0), Vector3(-0.004, -0.07, 0)], 0.006, "cord", 3, false)
	turned([[-0.3, 0.012, "dry_leaf", 0.7], [-0.13, 0.02, "dry_leaf", 0.9], [-0.075, 0.012, "dry_leaf"], [-0.045, 0.026, "dry_leaf"], [-0.04, 0.0]], "dry_leaf", 4)
	for i in 7:
		var a := (i / 2) * PI / 2 + (i % 2) * PI + 0.5
		var out := 0.043 if i < 6 else 0.0
		bulb(Vector3(cos(a) * out, -0.135 - (i / 2) * 0.072 - (i % 2) * 0.012, sin(a) * out), rnd.randf_range(0.038, 0.044), "onion_red" if i in [1, 4] else "onion", -a, 0.55 if i < 6 else 0.0)


# ---------------------------------------------------------------- sleeping and washing

## A thick spare blanket folded twice, its fat round folds toward the front.
func blanket_folded() -> void:
	var y := 0.0
	for i in 2:
		var h := 0.074
		var x0: float = -0.2 + 0.01 * i
		var x1: float = 0.2 - 0.004 * i
		var z0 := -0.135
		var z1: float = 0.135 - 0.01 * i
		# The outline from the side, sunk a little in the middle and round where the wool turns.
		var line := [Vector2(z0, y), Vector2(z1 - 0.03, y), Vector2(z1 - 0.004, y + h * 0.22), Vector2(z1, y + h * 0.55), Vector2(z1 - 0.018, y + h * 0.88),
			Vector2(z1 - 0.05, y + h), Vector2(0.0, y + h - 0.006), Vector2(z0 + 0.03, y + h), Vector2(z0, y + h * 0.8)]
		var run := 8.0
		for k in line.size():
			var a: Vector2 = line[k]
			var b: Vector2 = line[(k + 1) % line.size()]
			var mid := (a + b) / 2 - Vector2(0, y + h / 2)
			tint = [0.5, 0.55, 0.75, 0.9, 1.0, 1.0, 0.96, 0.9, 0.6][k]
			var long := a.distance_to(b) * PPM
			# The whole width of the cloth lies over it, so both ends show their stripes.
			for side in 2:
				var l := lerpf(x0, x1, side * 0.5)
				var r := lerpf(x0, x1, side * 0.5 + 0.5)
				var u := 0.0 if side == 0 else 51.0
				poly([Vector3(l, a.y, a.x), Vector3(r, a.y, a.x), Vector3(r, b.y, b.x), Vector3(l, b.y, b.x)], Vector3(0, mid.y, mid.x), "blanket", Vector2.ZERO,
					[Vector2(u, run), Vector2(u + 13, run), Vector2(u + 13, run + long), Vector2(u, run + long)])
			run = fposmod(run + long, 40.0)
		tint = 0.95
		for x in [x0, x1]:
			for k in range(1, line.size() - 1):
				poly([Vector3(x, line[0].y, line[0].x), Vector3(x, line[k].y, line[k].x), Vector3(x, line[k + 1].y, line[k + 1].x)], Vector3(signf(x), 0, 0), "linen_dark")
		y += h - 0.006
	tint = 1.0
	# Two patches, one of them over the front fold, and the threads that hang from the worn end.
	poly([Vector3(0.03, y + 0.003, -0.06), Vector3(0.17, y + 0.003, -0.045), Vector3(0.16, y + 0.003, 0.065), Vector3(0.02, y + 0.003, 0.05)], Vector3.UP, "wool_patch", Vector2.ZERO, [Vector2(1, 1), Vector2(10, 1), Vector2(10, 9), Vector2(1, 9)])
	poly([Vector3(-0.145, 0.066, 0.139), Vector3(-0.045, 0.064, 0.139), Vector3(-0.05, 0.02, 0.138), Vector3(-0.14, 0.018, 0.138)], Vector3.BACK, "wool_patch_b", Vector2.ZERO, [Vector2(1, 1), Vector2(8, 1), Vector2(8, 7), Vector2(1, 7)])
	for i in 7:
		var z := 0.115 - i * 0.035
		poly([Vector3(0.196, y * 0.96, z - 0.013), Vector3(0.196, y * 0.96, z + 0.013), Vector3(0.222 + 0.008 * (i % 2), y * 0.72, z + 0.004)], Vector3.RIGHT, "linen")


## A wide clay basin with its jug standing in it and a cloth over the rim.
func washbasin() -> void:
	turned([[0.0, 0.0, "clay"], [0.0, 0.08, "clay", 0.75], [0.025, 0.09, "clay"], [0.07, 0.15, "glazed"], [0.085, 0.165, "glazed"], [0.087, 0.148, "pale_in"], [0.03, 0.095, "pale_in", 0.75], [0.028, 0.0]], "clay", 12)
	put(Vector3(-0.025, 0.028, -0.02), 0.35)
	turned([[0.0, 0.045, "clay", 0.85], [0.03, 0.062, "glazed"], [0.085, 0.066, "glazed"], [0.14, 0.036, "glazed"], [0.175, 0.034, "glazed"], [0.2, 0.05, "pale_in", 0.6], [0.172, 0.032, "pale_in", 0.3], [0.168, 0.0]], "glazed", 9)
	# The spout is a lip drawn out of the rim.
	poly([Vector3(0.038, 0.2, -0.03), Vector3(0.038, 0.2, 0.03), Vector3(0.082, 0.21, 0)], Vector3.UP, "pale_in")
	for z in [-1, 1]:
		poly([Vector3(0.036, 0.2, 0.03 * z), Vector3(0.082, 0.21, 0), Vector3(0.036, 0.165, 0)], Vector3(0.4, -0.3, z), "glazed")
	tint = 1.0
	tube([Vector3(-0.036, 0.19, 0), Vector3(-0.09, 0.175, 0), Vector3(-0.095, 0.11, 0), Vector3(-0.06, 0.065, 0)], 0.011, "glazed", 4, false)
	xf = Transform3D.IDENTITY
	# The cloth.
	tint = 1.0
	var a := Vector3(0.05, 0.06, 0.1)
	for f in [[0.0, 0.055, 0.85], [0.055, 0.11, 1.08]]:
		var x0: float = 0.03 + f[0]
		var x1: float = 0.03 + f[1]
		tint = f[2]
		var push := 0.008 if f[0] > 0 else 0.0
		poly([Vector3(x0, 0.055, 0.095), Vector3(x1, 0.055, 0.085), Vector3(x1, 0.094, 0.152 + push), Vector3(x0, 0.094, 0.162)], Vector3.UP, "linen")
		poly([Vector3(x0, 0.094, 0.162), Vector3(x1, 0.094, 0.152 + push), Vector3(x1 + 0.004, 0.015, 0.15 + push), Vector3(x0 - 0.004, 0.012, 0.155)], Vector3.BACK, "linen")
	tint = 1.0


# ---------------------------------------------------------------- mending and wearing

func boot(slouch: float) -> void:
	# Sole, foot and shaft. The toe points to +Z.
	box(Vector3(-0.043, 0, -0.06), Vector3(0.043, 0.016, 0.12), "sole")
	var foot := []
	for s in [[-0.062, 0.034, 0.07], [-0.02, 0.038, 0.085], [0.045, 0.043, 0.068], [0.095, 0.043, 0.052], [0.127, 0.026, 0.034]]:
		var w: float = s[1]
		var h: float = s[2]
		foot.append([Vector3(-w, 0.014, s[0]), Vector3(-w, h * 0.7, s[0]), Vector3(-w * 0.5, h, s[0]), Vector3(w * 0.5, h, s[0]), Vector3(w, h * 0.7, s[0]), Vector3(w, 0.014, s[0])])
	loft(foot, "leather", [true, true], [0.9, 1.0, 1.0, 1.0])
	var shaft := []
	for s in [[0.06, 0.038, 0.0, -0.022], [0.1, 0.04, 0.25, -0.03], [0.125, 0.049, 0.7, -0.018], [0.172, 0.048, 1.0, -0.024], [0.196, 0.056, 1.1, -0.024]]:
		var loop := []
		for k in 6:
			var a := TAU * k / 6
			loop.append(Vector3(cos(a) * s[1] + slouch * s[2], s[0] + sin(a) * 0.014 * s[2], sin(a) * s[1] * 1.05 + s[3]))
		shaft.append(loop)
	loft(shaft.slice(0, 4), "leather", [false, false], [0.9, 0.7, 1.0])
	loft(shaft.slice(3), "leather_lit", [false, false], [1.0])
	var hole: Array = shaft[-1].map(func(p: Vector3) -> Vector3: return p.lerp(Vector3(slouch, 0.18, -0.024), 0.2))
	for k in range(1, 5): poly([hole[0], hole[k], hole[k + 1]], Vector3.UP, "dark")
	# A cord round the ankle.
	tube(arc(0, TAU, 5, func(t: float) -> Vector3: return Vector3(cos(t) * 0.047 + slouch * 0.3, 0.098 + sin(t) * 0.01, sin(t) * 0.047 - 0.028)), 0.006, "cord", 3, false)


## A worn pair set side by side with the toes turned out. The left one sags.
func boots() -> void:
	put(Vector3(-0.062, 0, -0.02), -0.3)
	boot(-0.026)
	put(Vector3(0.062, 0, -0.012), 0.22)
	boot(0.008)


## Mending: an open box with a lid leaning back, two reels of thread, and a cloth with its needle left in it.
func sewing_box() -> void:
	tint = 0.8
	box(Vector3(-0.1, 0, -0.065), Vector3(0.1, 0.07, 0.065), "wood_in", "dark")
	tint = 1.0
	tint = 1.0
	for z in [-0.06, 0.06]: box(Vector3(-0.104, 0.064, z - 0.008), Vector3(0.104, 0.078, z + 0.008), "turned_wood")
	for x in [-0.098, 0.098]: box(Vector3(x - 0.007, 0.064, -0.055), Vector3(x + 0.007, 0.078, 0.055), "turned_wood")
	tint = 1.0
	xf = Transform3D(Basis(Vector3.RIGHT, -0.32), Vector3(0, 0.074, -0.066))
	box(Vector3(-0.104, 0, -0.012), Vector3(0.104, 0.115, 0.0), "turned_wood")
	face_front(Vector3(-0.09, 0.012, 0.002), 0.18, 0.09, "cloth_brick")
	xf = Transform3D.IDENTITY
	for r in [[-0.066, -0.022, "cloth_brick"], [-0.06, 0.03, "linen"]]:
		xf = Transform3D(Basis.IDENTITY, Vector3(r[0], 0.045, r[1]))
		tint = 1.0
		turned([[0.0, 0.017, r[2]], [0.05, 0.017, "turned_wood"], [0.05, 0.022, "turned_wood"], [0.06, 0.022, "turned_wood"], [0.06, 0.0]], r[2], 6)
	xf = Transform3D.IDENTITY
	# A grey cloth bundled in, and one brick-red tail over the front.
	tint = 1.0
	xf = Transform3D(Basis.IDENTITY, Vector3(0.03, 0.05, -0.005))
	turned([[0.0, 0.055, "linen", 0.8], [0.03, 0.05, "linen"], [0.048, 0.02, "linen"], [0.05, 0.0]], "linen", 7, 0.8, 0.12)
	xf = Transform3D.IDENTITY
	poly([Vector3(0.01, 0.088, 0.02), Vector3(0.07, 0.085, 0.02), Vector3(0.075, 0.081, 0.074), Vector3(0.012, 0.081, 0.074)], Vector3.UP, "cloth_brick")
	poly([Vector3(0.012, 0.081, 0.074), Vector3(0.075, 0.081, 0.074), Vector3(0.082, 0.022, 0.078), Vector3(0.02, 0.012, 0.078)], Vector3.BACK, "cloth_brick")


# ---------------------------------------------------------------- who lives here

## A small horse whittled from one block. One foreleg has been replaced in paler wood and bound on with thread.
func carved_toy() -> void:
	var body := []
	for s in [[-0.052, 0.013, 0.062, 0.012], [-0.04, 0.018, 0.058, 0.02], [0.0, 0.016, 0.055, 0.017], [0.034, 0.018, 0.058, 0.02], [0.046, 0.012, 0.064, 0.014]]:
		body.append(ring_x(s[0], s[1], s[2], s[3]))
	loft(body, "toy", [true, true], [1.0, 1.0, 1.0, 1.0])
	# Neck and head.
	loft([ring_x(0.014, 0.017, 0.062, 0.022), ring_x(0.04, 0.015, 0.09, 0.02), ring_x(0.05, 0.013, 0.103, 0.014)], "toy", [false, true], [1.0, 1.0])
	loft([ring_x(0.036, 0.013, 0.105, 0.014), ring_x(0.062, 0.013, 0.099, 0.013), ring_x(0.085, 0.01, 0.087, 0.01)], "toy", [true, true], [1.0, 1.0])
	for z in [-0.007, 0.007]:
		poly([Vector3(0.04, 0.112, z - 0.004), Vector3(0.04, 0.112, z + 0.004), Vector3(0.044, 0.128, z)], Vector3.RIGHT, "toy")
	loft([ring_x(0.008, 0.004, 0.077, 0.008), ring_x(0.028, 0.004, 0.1, 0.01), ring_x(0.042, 0.004, 0.112, 0.006)], "toy_mane")
	tube([Vector3(-0.05, 0.068, 0), Vector3(-0.066, 0.06, 0), Vector3(-0.068, 0.034, 0)], 0.007, "toy_mane", 4)
	for l in [[-0.038, -0.011, "toy"], [-0.038, 0.011, "toy"], [0.034, -0.011, "toy"], [0.034, 0.011, "toy_new"]]:
		tint = 1.0 if l[2] == "toy_new" else 0.95
		box(Vector3(l[0] - 0.013, 0, l[1] - 0.009), Vector3(l[0] + 0.013, 0.048, l[1] + 0.009), l[2])
	tint = 1.0
	box(Vector3(0.0195, 0.033, 0.001), Vector3(0.0485, 0.042, 0.0215), "toy_mane")


func face_front(at: Vector3, w: float, h: float, region: String) -> void:
	poly([at + Vector3(0, h, 0), at + Vector3(w, h, 0), at + Vector3(w, 0, 0), at], Vector3.BACK, region)


func ring_x(x: float, wide: float, y: float, tall: float) -> Array:
	return range(6).map(func(k: int) -> Vector3: return Vector3(x, y + sin(TAU * k / 6 + PI / 6) * tall, cos(TAU * k / 6 + PI / 6) * wide))



# ---------------------------------------------------------------- the rest of the loft

func sag(x: float) -> float:
	return -0.07 * sin(PI * x / 1.5)


func peg(x: float, y: float, z := 0.0) -> void:
	tube([Vector3(x, y + 0.025, z), Vector3(x, y - 0.03, z)], 0.011, "turned_wood", 3, false)


## Washing on a cord 1.5 m long: a shirt, trousers and two cloths. The origin is the cord's west end.
func clothes_cord() -> void:
	tube(range(7).map(func(i: int) -> Vector3: return Vector3(i * 0.25, sag(i * 0.25), 0)), 0.008, "cord", 3, false)
	# The red check cloth lies over the cord, longer in front.
	for side in [[0.3, 0.018, 1.0], [0.2, -0.018, 0.7]]:
		tint = side[2]
		cloth(3, 2, 0.24, side[0], "check", func(u: float, v: float) -> Vector3:
			var x := 0.07 + u * 0.24
			return Vector3(x, sag(x) + 0.01 - v * side[0], side[1] * minf(1.0, v * 4.0) + 0.014 * sin(u * 9.0) * v))
	tint = 1.0
	# The shirt hangs from its shoulders, the sleeves straight down.
	var y := sag(0.55)
	cloth(4, 3, 0.27, 0.4, "shirt", func(u: float, v: float) -> Vector3:
		return Vector3(0.55 + (u - 0.5) * (0.24 + v * 0.06), y - 0.4 * v - 0.012 * absf(u - 0.5) * (1.0 - v), 0.022 * cos(u * TAU * 1.5) * (0.4 + v)))
	for s in [-1, 1]:
		cloth(1, 3, 0.09, 0.3, "shirt", func(u: float, v: float) -> Vector3:
			return Vector3(0.55 + s * (0.115 + v * 0.055 + u * 0.075), y - 0.006 - v * 0.29 - u * 0.03, 0.012 + 0.03 * v * (1.0 - u)), Vector3(s * 0.3, 0, 1), Vector2(30, 20))
	poly([Vector3(0.505, y + 0.002, 0.03), Vector3(0.595, y + 0.002, 0.03), Vector3(0.55, y - 0.075, 0.034)], Vector3.BACK, "linen_dark")
	# Trousers, by the waist. One knee is patched.
	y = sag(0.98)
	cloth(4, 1, 0.24, 0.1, "trousers", func(u: float, v: float) -> Vector3: return Vector3(0.98 + (u - 0.5) * 0.22, y - v * 0.1, 0.015 * cos(u * TAU)))
	for s in [-1, 1]:
		cloth(2, 3, 0.11, 0.34, "trousers", func(u: float, v: float) -> Vector3:
			return Vector3(0.98 + s * (0.055 + v * 0.012) + (u - 0.5) * (0.11 - v * 0.015), y - 0.1 - v * 0.34, 0.015 + 0.03 * sin(u * PI) * v), Vector3.BACK, Vector2(2, 4) if s < 0 else Vector2(16, 0))
	# A plain cloth.
	for side in [[0.24, 0.018, 1.0], [0.3, -0.018, 0.75]]:
		tint = side[2]
		cloth(3, 2, 0.22, side[0], "sacking_pale", func(u: float, v: float) -> Vector3:
			var x := 1.2 + u * 0.22
			return Vector3(x, sag(x) + 0.01 - v * side[0], side[1] * minf(1.0, v * 4.0) + 0.014 * cos(u * 8.0) * v))
	tint = 1.0
	for x in [0.45, 0.65, 0.89, 1.07]: peg(x, sag(x), 0.012)


func shelf_board() -> void:
	box(Vector3(-0.4, -0.09, 0), Vector3(0.4, -0.06, 0.17), "turned_wood")
	for x in [-0.29, 0.29]:
		poly([Vector3(x, -0.09, 0), Vector3(x, -0.09, 0.14), Vector3(x, -0.2, 0.0)], Vector3.RIGHT, "wood_in")
		box(Vector3(x - 0.015, -0.2, 0), Vector3(x + 0.015, -0.09, 0.02), "wood_in")


## A bare shelf. The origin is the middle of its back, on the wall.
func wall_shelf() -> void:
	shelf_board()


func jar(x: float, rings: Array, region: String, sides := 6, z := 0.085) -> void:
	put(Vector3(x, -0.06, z), x * 9.0)
	turned(rings, region, sides)
	xf = Transform3D.IDENTITY


## The same shelf with its jars and a small tin, tall and low by turns.
func shelf_jars() -> void:
	shelf_board()
	jar(-0.315, [[0.0, 0.056, "", 0.85], [0.06, 0.068], [0.15, 0.058], [0.18, 0.04, "check"], [0.2, 0.052, "check"], [0.215, 0.03, "check"], [0.217, 0.0]], "glazed")
	jar(-0.18, [[0.0, 0.05, "", 0.8], [0.05, 0.062], [0.09, 0.05], [0.105, 0.055], [0.105, 0.04, "dark"], [0.08, 0.0]], "clay")
	jar(-0.045, [[0.0, 0.048, "", 0.9], [0.13, 0.05], [0.17, 0.024, "cord"], [0.2, 0.02, "cord"], [0.2, 0.0]], "green_glaze", 5)
	box(Vector3(0.045, -0.06, 0.035), Vector3(0.15, 0.03, 0.125), "tin")
	box(Vector3(0.04, 0.03, 0.03), Vector3(0.155, 0.052, 0.13), "tin")
	jar(0.24, [[0.0, 0.055, "", 0.85], [0.07, 0.07], [0.13, 0.05], [0.14, 0.058], [0.14, 0.04, "dark"], [0.12, 0.0]], "slate_glaze")
	jar(0.345, [[0.0, 0.03, "", 0.8], [0.05, 0.038], [0.07, 0.03], [0.07, 0.0, "dark"]], "clay", 5, 0.11)


func rail() -> void:
	box(Vector3(-0.3, -0.035, 0), Vector3(0.3, 0.035, 0.022), "turned_wood")
	for x in [-0.2, 0.0, 0.2]: tube([Vector3(x, 0, 0.02), Vector3(x, 0.018, 0.075)], 0.011, "turned_wood", 4)


## A board with three pegs. The origin is the middle of its back.
func wall_pegs() -> void:
	rail()


## The pegs with a hooded cloak and a blue work tunic on them.
func pegs_clothes() -> void:
	rail()
	# The cloak: gathered at the hood, wide and heavy at the hem.
	cloth(6, 4, 0.4, 0.62, "cloak", func(u: float, v: float) -> Vector3:
		var w := lerpf(0.05, 0.31, pow(v, 0.45))
		var fold := 0.02 * v * (1.0 if int(roundf(u * 6.0)) % 2 else -1.0)
		return Vector3(-0.15 + (u - 0.5) * w, 0.03 - v * 0.64 + 0.02 * sin(u * PI) * v, 0.012 + sin(u * PI) * (0.06 + 0.025 * v) + (fold if u > 0.01 and u < 0.99 else 0.0)))
	# Its hood, fallen forward.
	loft([[Vector3(-0.2, 0.0, 0.05), Vector3(-0.1, 0.0, 0.05), Vector3(-0.11, 0.045, 0.06), Vector3(-0.19, 0.045, 0.06)],
		[Vector3(-0.215, -0.07, 0.07), Vector3(-0.085, -0.07, 0.07), Vector3(-0.095, -0.04, 0.115), Vector3(-0.205, -0.04, 0.115)],
		[Vector3(-0.18, -0.15, 0.065), Vector3(-0.12, -0.15, 0.065), Vector3(-0.125, -0.13, 0.1), Vector3(-0.175, -0.13, 0.1)]], "cloak", [true, true], [0.9, 0.75])
	# The tunic: hung by the neck, belted with a cord.
	cloth(4, 3, 0.24, 0.42, "blue_cloth", func(u: float, v: float) -> Vector3:
		var w := lerpf(0.17, 0.24, v)
		return Vector3(0.17 + (u - 0.5) * w, 0.03 - v * 0.44 - absf(u - 0.5) * 0.06 * (1.0 - v), 0.018 + sin(u * PI) * 0.05 + 0.012 * v * cos(u * TAU * 2.0)))
	for s in [-1, 1]:
		cloth(1, 2, 0.08, 0.3, "blue_cloth", func(u: float, v: float) -> Vector3:
			return Vector3(0.17 + s * (0.075 + u * 0.05 + v * 0.03), 0.0 - v * 0.3 - u * 0.03, 0.045 - u * 0.03 + v * 0.02), Vector3(s * 0.4, 0, 1), Vector2(40, 10))
	poly([Vector3(0.13, 0.032, 0.062), Vector3(0.21, 0.032, 0.062), Vector3(0.17, -0.05, 0.075)], Vector3.BACK, "blue_dark")
	tube([Vector3(0.065, -0.24, 0.02), Vector3(0.12, -0.25, 0.066), Vector3(0.22, -0.25, 0.066), Vector3(0.275, -0.24, 0.02)], 0.011, "cord", 3, false)


func sack(region: String, tall: float, wide: float, lean: float) -> void:
	var r := wide / 2
	put(Vector3.ZERO, 0.0)
	turned([[0.0, r * 0.82, "", 0.6], [tall * 0.12, r * 0.98, "", 0.8], [tall * 0.38, r, "", 0.95], [tall * 0.6, r * 0.8], [tall * 0.76, r * 0.42, "", 0.85], [tall * 0.81, r * 0.2]], region, 9, 0.86, 0.07)
	# The gathered mouth above the tie.
	xf = Transform3D(Basis(Vector3.BACK, lean), Vector3(0, tall * 0.8, 0))
	turned([[-0.01, r * 0.2], [tall * 0.12, r * 0.5], [tall * 0.19, r * 0.36], [tall * 0.1, 0.0]], region, 8, 0.8, 0.16)
	tube(arc(0, TAU, 6, func(t: float) -> Vector3: return Vector3(cos(t) * r * 0.24, 0.0, sin(t) * r * 0.22)), 0.013, "cord", 3, false)
	tube([Vector3(0.0, 0.0, r * 0.22), Vector3(0.03, -0.05, r * 0.42), Vector3(0.02, -0.11, r * 0.66)], 0.009, "cord", 3)
	xf = Transform3D.IDENTITY


## A full sack, tied, with a sewn patch.
func sack_a() -> void:
	sack("sacking", 0.5, 0.42, 0.25)
	poly([Vector3(-0.14, 0.27, 0.165), Vector3(-0.02, 0.275, 0.186), Vector3(-0.02, 0.15, 0.194), Vector3(-0.145, 0.145, 0.172)], Vector3.BACK, "sack_patch")


## A lower, wider one in paler cloth.
func sack_b() -> void:
	sack("sacking_pale", 0.38, 0.44, -0.5)


func loop_and_tie(y: float) -> void:
	tube([Vector3(0.004, y, 0), Vector3(0.012, -0.012, 0), Vector3(-0.012, -0.012, 0), Vector3(-0.004, y, 0)], 0.006, "cord", 3, false)


## Green herbs hung head down.
func herb_bundle_a() -> void:
	loop_and_tie(-0.08)
	turned([[-0.13, 0.03, "stem"], [-0.085, 0.016, "cord"], [-0.07, 0.018, "stem"], [-0.03, 0.03, "stem"], [-0.025, 0.0]], "stem", 6)
	for i in 7:
		var a := i * TAU / 6
		var out := 0.05 if i < 6 else 0.0
		var foot := Vector3(cos(a) * out, -0.24 - (i % 3) * 0.02, sin(a) * out)
		var neck := foot * 0.2 + Vector3(0, -0.09, 0)
		leafy(neck, foot, 0.037, "herb")


func leafy(from: Vector3, to: Vector3, r: float, region: String) -> void:
	var way := (to - from).normalized()
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.7 else Vector3.BACK).normalized()
	var other := side.cross(way)
	var rows := []
	for q in [[0.0, 0.2], [0.55, 1.0], [0.85, 0.75], [1.0, 0.15]]:
		var c := from.lerp(to, q[0])
		rows.append(range(4).map(func(k: int) -> Vector3: return c + (side * cos(k * PI / 2) + other * sin(k * PI / 2)) * r * q[1]))
	loft(rows, region, [false, true], [0.75, 0.9, 1.0])


## Red flower heads on pale stems, drying.
func herb_bundle_b() -> void:
	loop_and_tie(-0.08)
	turned([[-0.19, 0.045, "stem", 0.85], [-0.09, 0.016, "cord"], [-0.075, 0.018, "stem"], [-0.02, 0.036, "stem"], [-0.018, 0.0]], "stem", 6)
	for i in 6:
		var a := i * TAU / 5 + 0.3
		var out := 0.048 if i < 5 else 0.0
		xf = Transform3D(Basis.IDENTITY, Vector3(cos(a) * out, -0.21 - (i % 2) * 0.03 - (0.02 if i == 5 else 0.0), sin(a) * out))
		turned([[-0.035, 0.0, "", 0.8], [-0.015, 0.032, "", 0.95], [0.02, 0.026], [0.035, 0.0]], "herb_red", 6)
	xf = Transform3D.IDENTITY


## A rug of rag strips, flat, with one corner that has been walked up.
func rug() -> void:
	var lift := func(u: float, v: float) -> Vector3:
		var edge := 0.012 * sin(u * 11.0) * (1.0 if v > 0.5 else -0.7)
		return Vector3((u - 0.5) * 0.9, 0.016 + (0.03 if u > 0.99 and v > 0.99 else 0.0) + 0.004 * sin(u * 7.0 + v * 5.0), (v - 0.5) * 0.54 + (edge if v in [0.0, 1.0] else 0.0))
	cloth(6, 3, 0.9, 0.54, "rug", lift, Vector3.UP)
	tint = 0.5
	for i in 6:
		for v in [0.0, 1.0]:
			var a: Vector3 = lift.call(i / 6.0, v)
			var b: Vector3 = lift.call((i + 1) / 6.0, v)
			poly([a, b, Vector3(b.x, 0, b.z), Vector3(a.x, 0, a.z)], Vector3(0, 0, v - 0.5), "linen_dark")
	tint = 1.0
	for s in [-1, 1]:
		for i in 6:
			var z := -0.225 + i * 0.09
			poly([Vector3(s * 0.448, 0.014, z - 0.022), Vector3(s * 0.448, 0.014, z + 0.022), Vector3(s * 0.485, 0.003, z + 0.006)], Vector3.UP, "sacking_pale")


## A wooden bowl with its spoon, and a clay cup.
func bowl_set() -> void:
	xf = Transform3D(Basis.IDENTITY, Vector3(-0.06, 0, 0))
	turned([[0.0, 0.045, "", 0.75], [0.045, 0.088, "", 0.95], [0.062, 0.093], [0.062, 0.078, "wood_in"], [0.02, 0.04, "wood_in"], [0.018, 0.0]], "turned_wood", 9)
	tube([Vector3(-0.01, 0.028, 0.0), Vector3(0.045, 0.068, -0.045), Vector3(0.08, 0.092, -0.07)], 0.007, "wax", 4, true, 1.5)
	xf = Transform3D(Basis.IDENTITY, Vector3(0.09, 0, 0.03))
	turned([[0.0, 0.034, "", 0.8], [0.045, 0.042], [0.09, 0.038], [0.09, 0.028, "dark"], [0.07, 0.0]], "clay", 7)
	tube([Vector3(0.036, 0.075, 0), Vector3(0.066, 0.065, 0), Vector3(0.062, 0.03, 0), Vector3(0.038, 0.02, 0)], 0.008, "clay", 4, false)
	xf = Transform3D.IDENTITY


## A broken pot kept for the second drip: a piece gone from the rim, a cord round it, water in it.
func drip_pot() -> void:
	turned([[0.0, 0.06, "", 0.7], [0.04, 0.095, "", 0.9], [0.1, 0.108], [0.145, 0.085], [0.18, 0.1], [0.18, 0.084, "clay_dark"], [0.13, 0.072, "clay_dark", 0.8], [0.09, 0.088, "water"], [0.09, 0.0]], "clay", 10, 1.0, 0.0, 0.055)
	tube(arc(0, TAU, 10, func(t: float) -> Vector3: return Vector3(cos(t) * 0.109, 0.1, sin(t) * 0.109)), 0.009, "cord", 3, false)
	# The crack runs on down from the gap.
	for q in [[Vector3(-0.012, 0.135, 0.09), Vector3(0.01, 0.135, 0.09), Vector3(0.022, 0.112, 0.109)], [Vector3(0.022, 0.092, 0.111), Vector3(0.008, 0.09, 0.111), Vector3(0.002, 0.045, 0.1)]]: poly(q, Vector3.BACK, "crack")


## A low grey basket of roots with two small handles.
func basket_b() -> void:
	turned([[0.0, 0.0], [0.0, 0.13, "", 0.75], [0.07, 0.165, "", 0.9], [0.135, 0.185], [0.155, 0.19], [0.155, 0.16, "wicker_in"], [0.08, 0.15]], "wicker_grey", 11, 0.78)
	turned([[0.09, 0.15, "wicker_in"], [0.1, 0.0]], "wicker_in", 8, 0.78)
	for s in [-1, 1]: tube([Vector3(s * 0.18, 0.13, -0.05), Vector3(s * 0.2, 0.205, -0.025), Vector3(s * 0.2, 0.205, 0.025), Vector3(s * 0.18, 0.13, 0.05)], 0.012, "wicker_grey", 4, false)
	for q in [[-0.09, 0.02, 0.055, 0.4], [0.0, -0.05, 0.06, 1.9], [0.09, 0.0, 0.055, 2.8], [0.01, 0.055, 0.052, 5.0]]:
		xf = Transform3D(Basis(Vector3.UP, q[3]) * Basis(Vector3.BACK, 0.8), Vector3(q[0], 0.145, q[1]))
		var r: float = q[2]
		turned([[-r * 1.4, 0.0, "root"], [-r * 0.4, r * 0.85, "root"], [r * 0.35, r, "herb_red"], [r * 0.8, 0.0]], "root", 6)
	xf = Transform3D.IDENTITY


## A coil of rope on a peg. The origin is the hook, and nothing goes behind the wall.
func rope_coil() -> void:
	for q in [[0.12, 0.155, 0.018, 0.0], [0.135, 0.165, 0.048, 0.012], [0.112, 0.145, 0.074, -0.014]]:
		tube(arc(0, TAU, 9, func(t: float) -> Vector3: return Vector3(sin(t) * q[0] + q[3], cos(t) * q[1] - q[1] + 0.012 - q[2] * 0.12, q[2])), 0.017, "rope", 3, false)
	# The end is wound round the coil and hangs.
	tube([Vector3(-0.05, -0.02, 0.09), Vector3(0.05, -0.05, 0.1), Vector3(0.062, -0.12, 0.1), Vector3(0.05, -0.37, 0.05)], 0.016, "rope", 4)


## A birch broom, standing on its twigs.
func broom() -> void:
	tube([Vector3(0, 0.3, 0), Vector3(0.006, 0.65, 0), Vector3(-0.004, 1.0, 0)], 0.017, "turned_wood", 5)
	turned([[0.0, 0.1, "", 0.8], [0.05, 0.098, "", 0.95], [0.19, 0.062, "cord"], [0.215, 0.058, "straw"], [0.27, 0.042, "cord"], [0.295, 0.038, "straw"], [0.33, 0.028], [0.335, 0.0]], "straw", 8, 0.55, 0.05)


## A red curtain mended with whatever there was. The origin is the middle of its top.
func patched_curtain() -> void:
	cloth(10, 4, 0.7, 1.1, "curtain", func(u: float, v: float) -> Vector3:
		var i := int(roundf(u * 10.0))
		var fold := (1.0 if i % 2 else -1.0) * (0.022 + 0.02 * v)
		return Vector3((u - 0.5) * lerpf(0.66, 0.7, v), -0.03 - v * 1.05 - (0.02 * float(i % 3) if v > 0.99 else 0.0), 0.045 + fold))
	for i in 5: tube(arc(0, TAU, 4, func(t: float) -> Vector3: return Vector3((i * 2 + 1) / 10.0 * 0.66 - 0.33, -0.016 + cos(t) * 0.024, 0.03 + sin(t) * 0.03)), 0.006, "iron_worn", 3, false)


## A worn game board with its pieces where the last game stopped. Some are only pebbles.
func game_board() -> void:
	box(Vector3(-0.15, 0, -0.15), Vector3(0.15, 0.024, 0.15), "wood_in")
	poly([Vector3(-0.15, 0.025, -0.15), Vector3(0.15, 0.025, -0.15), Vector3(0.15, 0.025, 0.15), Vector3(-0.15, 0.025, 0.15)], Vector3.UP, "board")
	for q in [[-2, 1, "wax"], [0, 2, "wax"], [1, 0, "wax"], [-1, -1, "dark"], [2, -2, "dark"], [1, 1, "dark"], [-2, -2, "dark"]]:
		xf = Transform3D(Basis.IDENTITY, Vector3(q[0] * 0.047, 0.025, q[1] * 0.047))
		turned([[0.0, 0.019, "", 0.8], [0.018, 0.017], [0.018, 0.0]], q[2], 6)
	xf = Transform3D.IDENTITY


## A burnt-down candle in a dish with a ring to hold it by. Not lit.
func candle_stub() -> void:
	turned([[0.0, 0.045, "", 0.7], [0.022, 0.062], [0.022, 0.052, "iron"], [0.008, 0.0]], "tin", 8)
	turned([[0.008, 0.03], [0.03, 0.022], [0.066, 0.02], [0.072, 0.014], [0.066, 0.0]], "wax", 7, 1.0, 0.08)
	tube([Vector3(0, 0.06, 0), Vector3(0.004, 0.088, 0)], 0.004, "dark", 3)
	tube(arc(-PI * 0.7, PI * 0.7, 5, func(t: float) -> Vector3: return Vector3(0.08 + cos(t) * 0.022, 0.018, sin(t) * 0.022)), 0.006, "iron_worn", 3, false)


# ---------------------------------------------------------------- the forge

const FACING := Basis(Vector3.RIGHT, PI / 2)


func ring(at: Vector3, r: float, thick: float, region: String, steps := 6, turn := 0.0) -> void:
	tube(arc(0, TAU, steps, func(t: float) -> Vector3: return at + Vector3(cos(t) * r * cos(turn), sin(t) * r, cos(t) * r * sin(turn))), thick, region, 3, false)


## An iron pot hung by its handle, with a plate riveted over the hole in its side. The origin is the hook.
func mending_pot_a() -> void:
	xf = Transform3D(Basis(Vector3.UP, 0.3), Vector3(0, -0.34, 0))
	turned([[0.0, 0.0, "iron", 0.6], [0.0, 0.07, "", 0.7], [0.04, 0.115, "", 0.9], [0.11, 0.125], [0.155, 0.1], [0.17, 0.118], [0.182, 0.118], [0.182, 0.1, "dark"], [0.1, 0.0]], "iron", 10)
	tube(arc(0.0, PI, 6, func(t: float) -> Vector3: return Vector3(cos(t) * 0.112, 0.165 + sin(t) * 0.172, 0)), 0.008, "iron_worn", 4, false)
	# The plate bends round the belly.
	for s in [-1, 1]: poly([Vector3(0, 0.112, 0.13), Vector3(s * 0.045, 0.114, 0.116), Vector3(s * 0.042, 0.046, 0.107), Vector3(0, 0.043, 0.121)], Vector3(s * 0.3, -0.1, 1), "mend", Vector2.ZERO, [Vector2(5, 0), Vector2(5 + s * 5, 0), Vector2(5 + s * 5, 10), Vector2(5, 10)])


## A frying pan hung by the eye of its handle, its inside to the room.
func mending_pot_b() -> void:
	tube([Vector3(0, -0.018, 0.018), Vector3(0, -0.1, 0.02), Vector3(0, -0.185, 0.032)], 0.011, "iron_worn", 4, true, 1.5)
	ring(Vector3(0, -0.004, 0.018), 0.016, 0.006, "iron_worn", 5)
	xf = Transform3D(FACING, Vector3(0, -0.285, 0.006))
	turned([[0.0, 0.0, "iron"], [0.0, 0.085, "iron"], [0.04, 0.112, "iron_worn"], [0.045, 0.106, "iron_worn", 0.7], [0.01, 0.08, "pan_in"], [0.01, 0.0]], "iron", 11)


## A copper saucepan with a long handle, black underneath and dented.
func mending_pot_c() -> void:
	ring(Vector3(0, -0.006, 0.02), 0.016, 0.006, "iron_worn", 5)
	tube([Vector3(0, -0.02, 0.02), Vector3(0.004, -0.17, 0.03)], 0.011, "iron_worn", 4, true, 1.4)
	xf = Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(0.004, -0.265, 0.02))
	turned([[0.0, 0.0, "coal"], [0.0, 0.08, "copper", 0.7], [0.03, 0.088, "copper"], [0.095, 0.09, "copper"], [0.105, 0.097, "copper"], [0.105, 0.085, "clay_dark"], [0.03, 0.0]], "copper", 10, 1.0, 0.035)


## A tin kettle that has lost its lid. It hangs by its handle, and its spout is bent.
func mending_pot_d() -> void:
	xf = Transform3D(Basis(Vector3.UP, 0.35), Vector3(0, -0.3, 0))
	turned([[0.0, 0.0, "coal"], [0.0, 0.1, "coal", 0.8], [0.03, 0.108, "steel", 0.8], [0.1, 0.09, "steel"], [0.15, 0.055, "steel"], [0.16, 0.06, "steel"], [0.16, 0.046, "dark"], [0.12, 0.0]], "steel", 9)
	tube([Vector3(0.09, 0.05, 0), Vector3(0.135, 0.08, 0.0), Vector3(0.14, 0.125, 0.01), Vector3(0.175, 0.13, 0.02)], 0.015, "steel", 5)
	tube(arc(0.0, PI, 5, func(t: float) -> Vector3: return Vector3(cos(t) * 0.075, 0.13 + sin(t) * 0.165, 0)), 0.009, "rust", 4, false)


## A stew pot with two ears, hung by one of them so that it tips. The side is cracked.
func mending_pot_e() -> void:
	ring(Vector3(0, -0.022, 0), 0.028, 0.008, "iron_worn", 6)
	xf = Transform3D(Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, -1.15), Vector3(0.022, -0.19, 0))
	turned([[-0.08, 0.0, "coal"], [-0.08, 0.1, "clay", 0.6], [-0.05, 0.12, "clay", 0.9], [0.05, 0.122, "clay"], [0.07, 0.13, "clay"], [0.07, 0.112, "clay_dark"], [-0.04, 0.0]], "clay", 10)
	for s in [-1, 1]: tube([Vector3(s * 0.12, 0.04, -0.03), Vector3(s * 0.155, 0.045, -0.015), Vector3(s * 0.155, 0.045, 0.015), Vector3(s * 0.12, 0.04, 0.03)], 0.009, "clay", 4, false)
	poly([Vector3(-0.02, 0.05, 0.12), Vector3(0.0, 0.05, 0.122), Vector3(0.012, -0.03, 0.12)], Vector3.BACK, "crack")


func coal_lumps(n: int, y: float, spread: float, size: float) -> void:
	for i in n:
		var a := i * 2.4
		var d := spread * sqrt(float(i) / n)
		xf = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.5 + i), Vector3(cos(a) * d, y + (spread - d) * 0.35, sin(a) * d * 0.85))
		var r := size * rnd.randf_range(0.8, 1.15)
		turned([[-r * 0.8, 0.0], [-r * 0.3, r], [r * 0.5, r * 0.8], [r * 0.8, 0.0]], "coal", 4)
	xf = Transform3D.IDENTITY


## Soft, uneven rings for a sagging sack. rows: height, radius, how far it leans to +X, how lumpy it is. low and high are the x and z it has to fill.
func slump(rows: Array, low: Vector2, high: Vector2, phase: float) -> Array:
	var loops := []
	var least := Vector2.INF
	var most := -Vector2.INF
	for q in rows:
		var loop := []
		for k in 11:
			var a := TAU * k / 11
			var r: float = q[1] * (1.0 + q[3] * (sin(a * 2.0 + phase + q[0] * 5.0) + 0.7 * sin(a * 3.0 - phase * 2.0 + q[0] * 9.0)))
			# The rim of a leaning row hangs lower on the side it leans to.
			loop.append(Vector3(cos(a) * r + q[2], maxf(0.0, q[0] - cos(a) * q[2] * 0.45 + (0.018 * sin(a * 3.0 + phase) if q[0] > 0.05 else 0.0)), sin(a) * r * 0.86))
			least = least.min(Vector2(loop[-1].x, loop[-1].z))
			most = most.max(Vector2(loop[-1].x, loop[-1].z))
		loops.append(loop)
	for loop in loops:
		for k in 11:
			loop[k].x = remap(loop[k].x, least.x, most.x, low.x, high.x)
			loop[k].z = remap(loop[k].z, least.y, most.y, low.y, high.y)
	return loops


## A charcoal sack, open. It has settled on its foot, and the black mouth has flopped over.
func coal_sack_a() -> void:
	var l := slump([[0.0, 0.165, 0.0, 0.03], [0.055, 0.215, 0.012, 0.07], [0.15, 0.2, 0.02, 0.09], [0.24, 0.15, -0.012, 0.1], [0.33, 0.16, -0.03, 0.08], [0.39, 0.125, -0.02, 0.06], [0.435, 0.16, 0.012, 0.09], [0.4, 0.105, 0.0, 0.05]], Vector2(-0.22, -0.19), Vector2(0.2, 0.18), 0.6)
	loft(l.slice(0, 5), "coal_cloth", [false, false], [0.55, 0.9, 0.85, 1.0])
	loft(l.slice(4, 6), "sooty", [false, false], [0.9])
	loft(l.slice(5), "coal", [false, false], [1.0, 0.6])
	loft([l[7], l[7].map(func(p: Vector3) -> Vector3: return Vector3(p.x * 0.5, 0.36, p.z * 0.5))], "dark", [false, true], [0.7])
	coal_lumps(6, 0.405, 0.09, 0.05)


## A charcoal sack half used up, slumped to one side with its mouth hanging open.
func coal_sack_b() -> void:
	var l := slump([[0.0, 0.17, 0.0, 0.03], [0.045, 0.22, 0.0, 0.07], [0.12, 0.2, -0.015, 0.1], [0.19, 0.145, 0.0, 0.1], [0.255, 0.15, 0.035, 0.08], [0.305, 0.115, 0.06, 0.06], [0.37, 0.14, 0.09, 0.08]], Vector2(-0.23, -0.17), Vector2(0.22, 0.17), 2.1)
	loft(l.slice(0, 4), "coal_cloth", [false, false], [0.55, 0.9, 0.8])
	loft(l.slice(3, 5), "sooty", [false, false], [1.0])
	loft(l.slice(4), "coal", [false, false], [0.8, 1.0])
	loft([l[6], l[6].map(func(p: Vector3) -> Vector3: return p.lerp(Vector3(0.05, 0.27, 0), 0.6))], "dark", [false, true], [0.7])
	for q in [[0.12, 0.31, 0.05, 0.05], [0.03, 0.34, -0.02, 0.055], [0.15, 0.29, -0.05, 0.05], [0.07, 0.32, 0.09, 0.042]]:
		xf = Transform3D(Basis(Vector3.UP, q[0] * 40.0) * Basis(Vector3.BACK, 0.6), Vector3(q[0], q[1], q[2]))
		turned([[-q[3], 0.0], [-q[3] * 0.3, q[3]], [q[3] * 0.5, q[3] * 0.8], [q[3] * 0.9, 0.0]], "coal", 4)
	for q in [[0.0, 0.0, 0.032], [-0.03, 0.07, 0.024]]:
		xf = Transform3D(Basis(Vector3.UP, q[1] * 30.0), Vector3(0.2 + q[0], q[2] * 0.8, 0.13 + q[1]))
		turned([[-q[2] * 0.8, 0.0], [-q[2] * 0.3, q[2]], [q[2] * 0.5, q[2] * 0.8], [q[2] * 0.8, 0.0]], "coal", 4)
	xf = Transform3D.IDENTITY


## The Father's leather apron on its neck strap, burnt at the lap, with thick gloves tied beside it. The origin is the hook, the back lies on the wall.
func pegs_apron() -> void:
	tube([Vector3(-0.075, -0.13, 0.02), Vector3(-0.012, 0.012, 0.035), Vector3(0.012, 0.012, 0.035), Vector3(0.075, -0.13, 0.02)], 0.008, "hide_dark", 3, false)
	cloth(5, 5, 0.4, 0.58, "hide", func(u: float, v: float) -> Vector3:
		var w := 0.16 if v < 0.1 else 0.2 if v < 0.3 else lerpf(0.33, 0.4, v)
		return Vector3((u - 0.5) * w, -0.12 - v * 0.57 - absf(u - 0.5) * 0.04, 0.012 + sin(u * PI) * 0.045 + 0.012 * v * cos(u * TAU * 2.0)), Vector3.BACK, Vector2(10, 0))
	for s in [-1, 1]: tube([Vector3(s * 0.165, -0.36, 0.015), Vector3(s * 0.185, -0.45, 0.03), Vector3(s * 0.17, -0.56, 0.05)], 0.007, "cord", 3, false)
	# A pocket with a rag in it.
	poly([Vector3(-0.07, -0.4, 0.071), Vector3(0.05, -0.4, 0.071), Vector3(0.05, -0.51, 0.073), Vector3(-0.07, -0.51, 0.073)], Vector3.BACK, "hide_dark")
	poly([Vector3(-0.03, -0.385, 0.073), Vector3(0.03, -0.39, 0.074), Vector3(0.02, -0.47, 0.076)], Vector3.BACK, "cloth_brick")
	for q in [[0.135, -0.13, 0.05, 0.1], [0.2, -0.1, 0.035, 0.32]]:
		xf = Transform3D(Basis(Vector3.BACK, q[3]), Vector3(q[0], q[1], q[2]))
		var rows := []
		for r in [[0.0, 0.043, 0.014], [-0.07, 0.03, 0.014], [-0.11, 0.036, 0.016], [-0.18, 0.026, 0.011]]:
			rows.append([Vector3(-r[1], r[0], -r[2]), Vector3(r[1], r[0], -r[2]), Vector3(r[1], r[0], r[2]), Vector3(-r[1], r[0], r[2])])
		loft(rows, "sacking_pale", [true, true], [0.75, 0.95, 1.0])
		loft([[Vector3(0.02, -0.075, -0.01), Vector3(0.036, -0.11, -0.01), Vector3(0.036, -0.11, 0.012), Vector3(0.02, -0.075, 0.012)],
			[Vector3(0.05, -0.105, -0.006), Vector3(0.055, -0.13, -0.006), Vector3(0.055, -0.13, 0.008), Vector3(0.05, -0.105, 0.008)]], "sacking_pale", [false, true], [0.85])
	xf = Transform3D.IDENTITY
	tube([Vector3(0.0, 0.0, 0.04), Vector3(0.135, -0.13, 0.052), Vector3(0.2, -0.1, 0.037)], 0.005, "cord", 3, false)


func stand(x: float, z: float, rings: Array, region: String, sides := 7) -> void:
	put(Vector3(x, 0, z), x * 9.0)
	turned(rings, region, sides)
	xf = Transform3D.IDENTITY


func nails(at: Vector3, n: int) -> void:
	for i in n:
		var a := i * 1.9
		var d := Vector3(cos(a), 0.25, sin(a) * 0.6) * 0.035
		tube([at + Vector3((i % 3 - 1) * 0.025, 0, (i % 2) * 0.03 - 0.015) - d, at + Vector3((i % 3 - 1) * 0.025, 0.006, (i % 2) * 0.03 - 0.015) + d], 0.005, "steel", 3, false)


## For a shelf: grease, oil and flux in jars. The origin is the middle of the base, on the board.
func shelf_goods_a() -> void:
	stand(-0.31, 0.0, [[0.0, 0.06, "", 0.85], [0.1, 0.068], [0.15, 0.05], [0.165, 0.058, "check"], [0.19, 0.03, "check"], [0.195, 0.0]], "glazed")
	stand(-0.15, 0.02, [[0.0, 0.05, "", 0.8], [0.05, 0.062], [0.1, 0.05], [0.11, 0.056], [0.11, 0.042, "coal"], [0.09, 0.0]], "clay")
	stand(0.0, -0.015, [[0.0, 0.05, "", 0.9], [0.12, 0.052], [0.16, 0.022, "green_glaze"], [0.21, 0.02, "crust"], [0.235, 0.016, "crust"], [0.235, 0.0]], "green_glaze", 6)
	stand(0.13, 0.03, [[0.0, 0.035, "", 0.85], [0.07, 0.036, "wax"], [0.085, 0.03, "wax"], [0.085, 0.0]], "slate_glaze", 6)
	stand(0.29, -0.005, [[0.0, 0.065, "", 0.85], [0.08, 0.08], [0.14, 0.06], [0.155, 0.068], [0.155, 0.05, "dark"], [0.13, 0.0]], "slate_glaze")


## For a shelf: old tins, one on its side and two stacked, and a coil of wire.
func shelf_goods_b() -> void:
	stand(-0.32, 0.0, [[0.0, 0.058, "", 0.8], [0.14, 0.058], [0.14, 0.05, "rust"], [0.12, 0.0, "rust"]], "tin", 8)
	box(Vector3(-0.23, 0, -0.06), Vector3(-0.07, 0.075, 0.06), "copper")
	box(Vector3(-0.205, 0.075, -0.05), Vector3(-0.085, 0.14, 0.045), "slate_glaze")
	box(Vector3(-0.21, 0.13, -0.055), Vector3(-0.08, 0.15, 0.05), "steel")
	xf = Transform3D(Basis(Vector3.UP, 0.35) * FACING, Vector3(0.05, 0.05, -0.07))
	turned([[0.0, 0.0, "steel"], [0.0, 0.05, "tin", 0.8], [0.13, 0.05, "tin"], [0.13, 0.042, "dark"], [0.05, 0.0]], "tin", 8)
	xf = Transform3D.IDENTITY
	for y in [0.012, 0.03]: tube(arc(0, TAU, 9, func(t: float) -> Vector3: return Vector3(0.27 + cos(t) * (0.08 - y * 0.3), y, sin(t) * (0.08 - y * 0.3))), 0.012, "rust", 3, false)
	stand(0.27, 0.0, [[0.0, 0.04, "", 0.8], [0.1, 0.042], [0.1, 0.034, "dark"], [0.08, 0.0]], "clay", 6)


## For a shelf: an open box of nails, a second box with its lid on, and a pot of long rivets.
func shelf_goods_c() -> void:
	var a := Vector3(-0.36, 0, -0.075)
	var b := Vector3(-0.1, 0.085, 0.075)
	box(a, Vector3(b.x, 0.045, b.z), "wood_in", "coal")
	for z in [a.z, b.z - 0.014]: box(Vector3(a.x, 0.0, z), Vector3(b.x, b.y, z + 0.014), "turned_wood")
	for x in [a.x, b.x - 0.014, -0.237]: box(Vector3(x, 0.0, a.z + 0.014), Vector3(x + 0.014, b.y - 0.01, b.z - 0.014), "turned_wood")
	nails(Vector3(-0.295, 0.06, 0), 6)
	nails(Vector3(-0.165, 0.058, 0), 5)
	xf = Transform3D(Basis(Vector3.UP, -0.2), Vector3(0.06, 0, 0))
	box(Vector3(-0.08, 0, -0.06), Vector3(0.08, 0.08, 0.06), "leather_lit")
	box(Vector3(-0.086, 0.08, -0.066), Vector3(0.086, 0.1, 0.066), "hide_dark")
	xf = Transform3D.IDENTITY
	stand(0.26, 0.0, [[0.0, 0.055, "", 0.8], [0.09, 0.066], [0.09, 0.054, "dark"], [0.06, 0.0]], "glazed")
	for i in 5: tube([Vector3(0.26 + cos(i * 1.3) * 0.02, 0.06, sin(i * 1.3) * 0.02), Vector3(0.26 + cos(i * 1.3) * 0.06, 0.16 + 0.02 * (i % 2), sin(i * 1.3) * 0.05)], 0.006, "steel" if i % 2 else "rust", 3, false)


func link(at: Vector3, tall: float, wide: float, turn: float, region := "rust") -> void:
	var side := Vector3(cos(turn), 0, sin(turn)) * wide
	tube([at + side * 0.2, at + side + Vector3(0, -tall * 0.3, 0), at + side + Vector3(0, -tall * 0.7, 0), at - side * 0.1 + Vector3(0, -tall, 0),
		at - side + Vector3(0, -tall * 0.7, 0), at - side + Vector3(0, -tall * 0.3, 0), at + side * 0.2], 0.009, region, 3, false)


## A heavy chain. The origin is the hook, in the top link.
func chain_a() -> void:
	for i in 7: link(Vector3(0, 0.012 - i * 0.084, 0), 0.108, 0.027, i * PI / 2 + 0.3, "rust" if i % 3 else "iron_worn")


## A chain hung doubled over its hook, with an iron hook on the longer end.
func chain_b() -> void:
	for i in 4: link(Vector3(-0.03 - i * 0.004, 0.01 - i * 0.084, 0), 0.108, 0.025, i * PI / 2 + 0.2, "iron_worn" if i % 2 else "rust")
	for i in 3: link(Vector3(0.03 + i * 0.004, 0.0 - i * 0.084, 0), 0.108, 0.025, i * PI / 2 + 1.0)
	tube([Vector3(-0.042, -0.33, 0), Vector3(-0.042, -0.43, 0), Vector3(-0.012, -0.47, 0), Vector3(0.022, -0.44, 0), Vector3(0.024, -0.405, 0)], 0.013, "iron_worn", 4)


## Two barrel hoops on one nail. The origin is the nail, and nothing goes behind the wall.
func hoops() -> void:
	for q in [[0.25, 0.02, 0.0, "rust"], [0.205, 0.055, 0.03, "iron_worn"]]:
		var steps := 14
		for i in steps:
			var a: float = TAU * i / steps
			var b: float = TAU * (i + 1) / steps
			var r: float = q[0]
			var mid := Vector3(q[2], -r + 0.008, 0)
			for g in [[r, 1.0], [r - 0.008, -1.0]]:
				poly([mid + Vector3(sin(a) * g[0], cos(a) * g[0], q[1] - 0.017), mid + Vector3(sin(b) * g[0], cos(b) * g[0], q[1] - 0.017), mid + Vector3(sin(b) * g[0], cos(b) * g[0], q[1] + 0.017), mid + Vector3(sin(a) * g[0], cos(a) * g[0], q[1] + 0.017)],
					Vector3(sin((a + b) / 2), cos((a + b) / 2), 0) * g[1], q[3])
			poly([mid + Vector3(sin(a) * r, cos(a) * r, q[1] + 0.017), mid + Vector3(sin(b) * r, cos(b) * r, q[1] + 0.017), mid + Vector3(sin(b) * (r - 0.016), cos(b) * (r - 0.016), q[1] + 0.017), mid + Vector3(sin(a) * (r - 0.016), cos(a) * (r - 0.016), q[1] + 0.017)], Vector3.BACK, q[3])


## A small cart wheel waiting for a spoke, already leaning back. The origin is the middle of its base.
func cart_wheel() -> void:
	var lean := Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.348, 0))
	xf = lean * Transform3D(FACING, Vector3.ZERO)
	turned([[-0.025, 0.35, "rust"], [0.025, 0.35, "split"], [0.03, 0.335, "turned_wood"], [0.03, 0.288, "wood_in"], [-0.025, 0.288, "wood_in"], [-0.025, 0.35]], "turned_wood", 14)
	turned([[-0.05, 0.0, "iron"], [-0.05, 0.05, "turned_wood"], [0.055, 0.058, "iron_worn"], [0.07, 0.045, "iron_worn"], [0.07, 0.026, "dark"], [0.04, 0.0]], "turned_wood", 8)
	xf = lean
	for i in 8:
		var a := TAU * (i + 0.35) / 8
		var d := Vector3(cos(a), sin(a), 0)
		if i == 1:
			tube([d * 0.05, d * 0.15 + Vector3(0, 0, 0.012)], 0.016, "split", 4)
			continue
		tube([d * 0.05, d * 0.29], 0.016, "turned_wood", 4, false)


## A coopered bucket of water with an iron ladle left in it.
func ladle_bucket() -> void:
	turned([[0.0, 0.1, "", 0.7], [0.03, 0.105, "rust"], [0.055, 0.11, "turned_wood"], [0.17, 0.13, "rust"], [0.195, 0.134, "turned_wood"], [0.22, 0.137, "split"], [0.22, 0.12, "wood_in"], [0.17, 0.115, "water"], [0.168, 0.0]], "turned_wood", 10)
	tube(arc(0.12, PI - 0.12, 5, func(t: float) -> Vector3: return Vector3(cos(t) * 0.137, 0.2 + sin(t) * 0.05, sin(t) * 0.13)), 0.008, "iron_worn", 3, false)
	tube([Vector3(-0.03, 0.17, -0.02), Vector3(0.09, 0.29, -0.06), Vector3(0.13, 0.33, -0.075), Vector3(0.155, 0.31, -0.08)], 0.009, "iron_worn", 4, true, 1.3)
	xf = Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.045, 0.165, -0.015))
	turned([[-0.01, 0.02], [0.02, 0.045], [0.022, 0.037, "dark"], [0.01, 0.0]], "steel", 7)
	xf = Transform3D.IDENTITY


## A tin plate with the heel of a loaf, and a mug.
func meal() -> void:
	xf = Transform3D(Basis.IDENTITY, Vector3(-0.055, 0, 0))
	turned([[0.0, 0.06, "", 0.7], [0.016, 0.095, "steel"], [0.018, 0.088, "steel"], [0.008, 0.06, "steel"], [0.008, 0.0]], "steel", 10)
	xf = Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.065, 0.008, -0.005))
	loft([[Vector3(-0.055, 0, -0.036), Vector3(-0.055, 0.03, -0.034), Vector3(-0.055, 0.046, 0.0), Vector3(-0.055, 0.03, 0.034), Vector3(-0.055, 0, 0.036)],
		[Vector3(0.0, 0, -0.045), Vector3(0.0, 0.042, -0.04), Vector3(0.0, 0.062, 0.0), Vector3(0.0, 0.042, 0.04), Vector3(0.0, 0, 0.045)],
		[Vector3(0.036, 0, -0.045), Vector3(0.028, 0.04, -0.04), Vector3(0.022, 0.06, 0.0), Vector3(0.028, 0.04, 0.04), Vector3(0.036, 0, 0.045)]], "crust", [true, false])
	poly([Vector3(0.036, 0, -0.045), Vector3(0.028, 0.04, -0.04), Vector3(0.022, 0.06, 0.0), Vector3(0.028, 0.04, 0.04)], Vector3.RIGHT, "crumb")
	poly([Vector3(0.036, 0, -0.045), Vector3(0.028, 0.04, 0.04), Vector3(0.036, 0, 0.045)], Vector3.RIGHT, "crumb")
	xf = Transform3D(Basis(Vector3.UP, -0.6), Vector3(0.1, 0, 0.01))
	turned([[0.0, 0.036, "", 0.8], [0.05, 0.043], [0.095, 0.038], [0.095, 0.03, "dark"], [0.075, 0.0]], "slate_glaze", 7)
	tube([Vector3(0.036, 0.08, 0), Vector3(0.066, 0.07, 0), Vector3(0.062, 0.03, 0), Vector3(0.038, 0.02, 0)], 0.008, "slate_glaze", 4, false)
	xf = Transform3D.IDENTITY


func roll(at: Vector3, turn: float, long: float, r: float, tied: bool) -> void:
	xf = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, PI / 2), at + Vector3(0, r, 0))
	turned([[-long / 2, 0.0, "dark"], [-long / 2, r * 0.6, "linen"], [-long / 2, r, "paper"], [long / 2, r, "linen"], [long / 2, r * 0.6, "dark"], [long / 2 - 0.01, 0.0]], "paper", 7)
	if tied: turned([[-0.012, r * 1.08], [0.012, r * 1.08]], "cloth_brick", 7)
	xf = Transform3D.IDENTITY


## Three rolls of blank paper, one lying across the others, and a sheet that won't lie flat.
func paper_rolls() -> void:
	roll(Vector3(-0.01, 0, -0.045), 0.08, 0.27, 0.024, true)
	roll(Vector3(0.0, 0, 0.01), -0.06, 0.25, 0.021, false)
	roll(Vector3(0.02, 0.04, -0.02), 0.7, 0.2, 0.019, true)
	cloth(4, 1, 0.16, 0.1, "paper", func(u: float, v: float) -> Vector3: return Vector3(-0.09 + u * 0.16, 0.004 + pow(absf(u - 0.35), 2.0) * 0.1, 0.045 + v * 0.085 + u * 0.01), Vector3.UP)


## Rags for wiping down, heaped in an open crate, with one over the front. Only for inside crate_c: the origin is the crate floor, and there is nothing below 0.14 m.
func rag_heap() -> void:
	const COLS := 8
	const ROWS := 5
	const CLOTHS := ["linen_dark", "cloth_brick", "sacking_pale", "blue_cloth", "linen", "check", "hide_dark", "cloth_brick", "linen", "blue_dark"]
	var pts := []
	for j in ROWS + 1:
		var row := []
		for i in COLS + 1:
			var x := float(i) / COLS * 2.0 - 1.0
			var z := float(j) / ROWS * 2.0 - 1.0
			var h := 0.26 + 0.17 * (1.0 - x * x * 0.8) * (1.0 - z * z * 0.7) + (rnd.randf_range(-0.035, 0.035) if absf(x) < 0.99 and absf(z) < 0.99 else 0.0)
			row.append(Vector3(x * 0.4 + rnd.randf_range(-0.012, 0.012), h, z * 0.195))
		pts.append(row)
	for j in ROWS:
		for i in COLS:
			# Each rag covers a slanting patch of the heap, and its lower side lies in shade.
			tint = 0.72 if (i + j) % 3 == 0 else 1.0
			var region: String = CLOTHS[((i + j % 2) / 2 * 3 + (j + 1) / 2 * 5) % CLOTHS.size()]
			var q := [pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i]]
			poly([q[0], q[1], q[2]], Vector3.UP, region, Vector2(i * 2, j * 3))
			tint *= 0.85
			poly([q[0], q[2], q[3]], Vector3.UP, region, Vector2(i * 2, j * 3))
	tint = 1.0
	cloth(2, 2, 0.17, 0.2, "linen", func(u: float, v: float) -> Vector3: return Vector3(-0.24 + u * 0.17 + v * 0.015, 0.365 - v * 0.2 - 0.02 * u, 0.243 + 0.014 * sin(u * PI)))
	poly([Vector3(-0.24, 0.365, 0.243), Vector3(-0.07, 0.345, 0.243), Vector3(-0.09, 0.4, 0.12), Vector3(-0.22, 0.4, 0.12)], Vector3.UP, "linen")


## A stuffed horse collar with its straps and rings. The origin is the hook, the back lies on the wall.
func harness() -> void:
	var at := func(t: float, k: float) -> Vector3: return Vector3(sin(t) * 0.135 * k * (1.0 - 0.25 * cos(t)), cos(t) * 0.2 * k - 0.2, 0.05)
	tube(arc(0, TAU, 11, func(t: float) -> Vector3: return at.call(t, 1.0)), 0.042, "leather", 5, false)
	tube(arc(0.35, TAU - 0.35, 9, func(t: float) -> Vector3: return at.call(t, 1.05) + Vector3(0, 0, 0.04)), 0.013, "iron_worn", 3, false)
	for s in [-1, 1]:
		ring(Vector3(s * 0.165, -0.24, 0.095), 0.022, 0.007, "rust", 5)
		var pts := [Vector3(s * 0.165, -0.26, 0.095), Vector3(s * 0.185, -0.42, 0.06), Vector3(s * 0.12 , -0.56 - s * 0.03, 0.04)]
		for i in 2: poly([pts[i] + Vector3(-0.017, 0, 0), pts[i] + Vector3(0.017, 0, 0), pts[i + 1] + Vector3(0.017, 0, 0), pts[i + 1] + Vector3(-0.017, 0, 0)], Vector3.BACK, "hide_dark")
	# A long rein looped over the hook.
	for q in [[-0.035, 0.0], [0.05, 0.012]]:
		var pts := [Vector3(0.0, 0.045, 0.1), Vector3(q[0] * 1.5, -0.14, 0.108 + q[1]), Vector3(q[0], -0.36, 0.1 + q[1]), Vector3(0.01, -0.45, 0.095 + q[1])]
		for i in 3: poly([pts[i] + Vector3(-0.014, 0, 0), pts[i] + Vector3(0.014, 0, 0), pts[i + 1] + Vector3(0.014, 0, 0), pts[i + 1] + Vector3(-0.014, 0, 0)], Vector3.BACK, "hide_dark")


## Short logs stacked in rows, their cut ends to the front. A few are split and show pale wood.
func wood_stack() -> void:
	for row in 4:
		var n := 6 - row
		for i in n:
			var r := rnd.randf_range(0.057, 0.066)
			var mid := Vector3((i - (n - 1) / 2.0) * 0.117, 0.055 + row * 0.1, 0)
			var turn := rnd.randf_range(0.0, TAU)
			var push := rnd.randf_range(-0.02, 0.025)
			var split := (i * 2 + row * 3) % 5 == 0
			var front := []
			var back := []
			for k in 5:
				var a := turn + TAU * k / 5
				var p := mid + Vector3(cos(a), sin(a), 0) * r * (0.55 if split and k == 0 else 1.0)
				p.y = maxf(p.y, 0.0)
				front.append(p + Vector3(0, 0, 0.15 + push))
				back.append(p + Vector3(0, 0, -0.15 + push))
			tint = rnd.randf_range(0.8, 1.0)
			for k in 5:
				var q := (k + 1) % 5
				poly([front[k], back[k], back[q], front[q]], (front[k] + front[q]) / 2.0 - mid - Vector3(0, 0, 0.15 + push), "split" if split and k in [0, 4] else "bark", Vector2(0, k * 2))
			for k in range(1, 4): poly([front[0], front[k], front[k + 1]], Vector3.BACK, "log_end")
	tint = 1.0


## A shallow tray of files and a punch, their handles all one way but one.
func file_tray() -> void:
	box(Vector3(-0.175, 0, -0.075), Vector3(0.175, 0.012, 0.075), "wood_in")
	for z in [-0.075, 0.065]: box(Vector3(-0.175, 0.0, z), Vector3(0.175, 0.04, z + 0.01), "turned_wood")
	for x in [-0.175, 0.165]: box(Vector3(x, 0.0, -0.065), Vector3(x + 0.01, 0.04, 0.065), "turned_wood")
	for q in [[-0.045, 0.05, 1.0, 0.011], [-0.015, -0.04, 1.0, 0.008], [0.017, 0.03, -1.0, 0.012], [0.045, -0.02, 1.0, 0.007]]:
		xf = Transform3D(Basis(Vector3.UP, q[1] + (PI if q[2] < 0 else 0.0)), Vector3(0, 0.03, q[0]))
		tube([Vector3(-0.15, 0, 0), Vector3(-0.07, 0, 0)], 0.014, "toy" if q[1] > 0 else "cloth_brick", 5)
		tube([Vector3(-0.07, 0, 0), Vector3(0.13, 0, 0)], q[3], "steel", 4, true, 1.3)
	xf = Transform3D.IDENTITY


# ---------------------------------------------------------------- one of each, for shelves, tables and the second home

## A small clay cooking pot with one ear and its lid on.
func pot_a() -> void:
	turned([[0.0, 0.055, "coal"], [0.02, 0.085, "clay", 0.8], [0.075, 0.1, "clay"], [0.12, 0.08, "clay"], [0.135, 0.088, "clay"], [0.142, 0.084, "clay_dark"], [0.165, 0.04, "clay_dark"], [0.17, 0.014, "clay"], [0.19, 0.02, "clay"], [0.195, 0.0]], "clay", 10)
	tube([Vector3(0.082, 0.115, 0), Vector3(0.125, 0.11, 0), Vector3(0.122, 0.06, 0), Vector3(0.094, 0.05, 0)], 0.01, "clay", 4, false)


## A frying pan standing on its base, 0.35 m with its handle.
func pan() -> void:
	xf = Transform3D(Basis.IDENTITY, Vector3(-0.075, 0, 0))
	turned([[0.0, 0.0, "coal"], [0.0, 0.075, "coal"], [0.035, 0.1, "iron_worn"], [0.038, 0.093, "iron_worn", 0.7], [0.008, 0.07, "pan_in"], [0.008, 0.0]], "iron", 10)
	tube([Vector3(0.095, 0.032, 0), Vector3(0.17, 0.05, 0), Vector3(0.25, 0.055, 0)], 0.011, "iron_worn", 4, true, 1.5)
	xf = Transform3D.IDENTITY


## A turned wooden bowl.
func bowl_a() -> void:
	turned([[0.0, 0.042, "", 0.75], [0.04, 0.078, "", 0.95], [0.058, 0.082], [0.058, 0.07, "wood_in"], [0.018, 0.035, "wood_in"], [0.016, 0.0]], "turned_wood", 9)


## A glazed bowl with a piece out of its rim.
func bowl_b() -> void:
	turned([[0.0, 0.038, "clay"], [0.012, 0.045, "clay"], [0.045, 0.085, "glazed"], [0.062, 0.09, "glazed"], [0.062, 0.078, "pale_in"], [0.02, 0.04, "pale_in", 0.8], [0.018, 0.0]], "clay", 9, 1.0, 0.0, 0.022)


func mug_handle(region: String, r: float) -> void:
	tube([Vector3(r - 0.004, 0.075, 0), Vector3(r + 0.026, 0.066, 0), Vector3(r + 0.023, 0.03, 0), Vector3(r - 0.002, 0.02, 0)], 0.008, region, 4, false)


## A blue glazed mug.
func mug_a() -> void:
	turned([[0.0, 0.034, "clay", 0.8], [0.012, 0.038, "slate_glaze"], [0.05, 0.042], [0.09, 0.037], [0.09, 0.028, "dark"], [0.07, 0.0]], "slate_glaze", 8)
	mug_handle("slate_glaze", 0.04)


## A wooden mug bound with two hoops.
func mug_b() -> void:
	turned([[0.0, 0.043, "", 0.8], [0.022, 0.042, "rust"], [0.036, 0.041, "turned_wood"], [0.064, 0.0395, "rust"], [0.076, 0.039, "turned_wood"], [0.09, 0.037], [0.09, 0.029, "dark"], [0.07, 0.0]], "turned_wood", 8)
	mug_handle("turned_wood", 0.04)


## A tall pale jar with a cloth tied over it.
func jar_a() -> void:
	turned([[0.0, 0.052, "clay", 0.85], [0.03, 0.062, "glazed"], [0.13, 0.056], [0.155, 0.038, "check"], [0.172, 0.05, "check"], [0.188, 0.028, "check"], [0.19, 0.0]], "glazed", 8)


## A squat red jar, open.
func jar_b() -> void:
	turned([[0.0, 0.045, "", 0.8], [0.045, 0.064], [0.09, 0.05], [0.12, 0.055], [0.12, 0.042, "dark"], [0.09, 0.0]], "clay", 8)


## A green jar with a wooden stopper.
func jar_c() -> void:
	turned([[0.0, 0.046, "clay", 0.85], [0.025, 0.055, "green_glaze"], [0.1, 0.052], [0.128, 0.034], [0.135, 0.038, "turned_wood"], [0.155, 0.034, "turned_wood"], [0.158, 0.0]], "green_glaze", 8)


## A board with half a loaf, a cut slice and the knife.
func bread_board() -> void:
	box(Vector3(-0.15, 0, -0.08), Vector3(0.11, 0.018, 0.08), "turned_wood", "split")
	box(Vector3(0.11, 0, -0.025), Vector3(0.15, 0.018, 0.025), "turned_wood")
	var slices := []
	for q in [[-0.125, 0.6], [-0.09, 0.95], [0.0, 1.0]]:
		slices.append([Vector3(q[0], 0.018, -0.05 * q[1]), Vector3(q[0], 0.06, -0.05 * q[1]), Vector3(q[0], 0.018 + 0.075 * q[1], 0.0), Vector3(q[0], 0.06, 0.05 * q[1]), Vector3(q[0], 0.018, 0.05 * q[1])])
	loft(slices, "crust", [true, false])
	for k in range(1, 4): poly([slices[2][0], slices[2][k], slices[2][k + 1]], Vector3.RIGHT, "crumb")
	xf = Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.05, 0.019, 0.015))
	box(Vector3(-0.034, 0, -0.045), Vector3(0.034, 0.012, 0.04), "crust", "crumb")
	xf = Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.0, 0.022, 0.065))
	tube([Vector3(0.03, 0, 0), Vector3(0.1, 0, 0)], 0.008, "hide_dark", 4)
	poly([Vector3(0.03, 0.002, -0.009), Vector3(0.03, 0.002, 0.009), Vector3(-0.09, 0.002, 0.006)], Vector3.UP, "steel")
	xf = Transform3D.IDENTITY


## A brown blanket thrown down, humped in the middle with one corner turned back.
func blanket_thrown() -> void:
	var lift := func(u: float, v: float) -> Vector3:
		var e := sin(u * PI) * sin(v * PI)
		var fold := 0.03 * sin(u * 9.0 + v * 4.0) * e
		return Vector3((u - 0.5) * 0.72 + 0.05 * sin(v * 5.0), 0.012 + 0.1 * e + fold + 0.025 * absf(sin(u * 6.0 + v * 7.0)), (v - 0.5) * 0.5 + 0.04 * sin(u * 6.0))
	cloth(8, 6, 0.9, 0.7, "wool_brown", lift, Vector3.UP)
	for i in 8:
		for v in [0.0, 1.0]:
			var a: Vector3 = lift.call(i / 8.0, v)
			var b: Vector3 = lift.call((i + 1) / 8.0, v)
			poly([a, b, Vector3(b.x, 0, b.z), Vector3(a.x, 0, a.z)], Vector3(0, 0, v - 0.5), "hide_dark")
	for j in 6:
		for u in [0.0, 1.0]:
			var a: Vector3 = lift.call(u, j / 6.0)
			var b: Vector3 = lift.call(u, (j + 1) / 6.0)
			poly([a, b, Vector3(b.x, 0, b.z), Vector3(a.x, 0, a.z)], Vector3(u - 0.5, 0, 0), "hide_dark")
	# The turned corner shows the paler lining.
	poly([Vector3(0.14, 0.1, 0.27), Vector3(0.37, 0.07, 0.03), Vector3(0.17, 0.13, 0.06)], Vector3.UP, "sacking_pale")


## A leather tool roll, half open, with its tools in their pockets.
func tool_roll() -> void:
	box(Vector3(-0.1, 0, -0.08), Vector3(0.175, 0.01, 0.08), "hide_dark", "hide")
	box(Vector3(-0.1, 0.01, 0.0), Vector3(0.165, 0.018, 0.078), "hide")
	xf = Transform3D(FACING, Vector3(-0.13, 0.036, 0))
	turned([[-0.082, 0.0, "dark"], [-0.082, 0.024, "hide"], [-0.082, 0.036, "hide"], [0.082, 0.036, "hide"], [0.082, 0.024, "dark"], [0.082, 0.0]], "hide", 8)
	xf = Transform3D.IDENTITY
	for i in 5:
		var x := -0.065 + i * 0.05
		tube([Vector3(x, 0.02, 0.03), Vector3(x + 0.004, 0.022, -0.02 - 0.012 * (i % 2))], 0.007, "steel", 4)
		tube([Vector3(x + 0.004, 0.022, -0.02 - 0.012 * (i % 2)), Vector3(x + 0.006, 0.024, -0.085 - 0.012 * (i % 3))], 0.012, ["turned_wood", "toy", "cloth_brick"][i % 3], 4)
	tube([Vector3(0.17, 0.012, 0.0), Vector3(0.2, 0.006, 0.03), Vector3(0.185, 0.005, 0.08)], 0.006, "cord", 3)


## The second bed: a straw tick on the floor on two boards, sunk where somebody sleeps, with a sack for a pillow and a short brown blanket. The head is to -X.
func straw_bed_b() -> void:
	for z in [-0.2, 0.2]: box(Vector3(-0.65, 0, z - 0.06), Vector3(0.65, 0.035, z + 0.06), "wood_in")
	var top := func(u: float, v: float) -> Vector3:
		var sag := 0.035 * sin(u * PI) * sin(v * PI)
		var edge := 0.03 if u in [0.0, 1.0] or v in [0.0, 1.0] else 0.0
		return Vector3((u - 0.5) * 1.28, 0.15 - sag - edge + 0.008 * sin(u * 19.0 + v * 6.0), (v - 0.5) * 0.58)
	cloth(6, 4, 1.0, 0.58, "ticking", top, Vector3.UP)
	for i in 6:
		for v in [0.0, 1.0]:
			var a: Vector3 = top.call(i / 6.0, v)
			var b: Vector3 = top.call((i + 1) / 6.0, v)
			var out := Vector3(0, 0, v - 0.5)
			var push := out * 0.05
			poly([a, b, Vector3(b.x, 0.075, b.z) + push, Vector3(a.x, 0.075, a.z) + push], out, "ticking")
			poly([Vector3(a.x, 0.075, a.z) + push, Vector3(b.x, 0.075, b.z) + push, Vector3(b.x, 0.03, b.z), Vector3(a.x, 0.03, a.z)], out, "straw" if i in [1, 4] else "linen_dark")
	for j in 4:
		for u in [0.0, 1.0]:
			var a: Vector3 = top.call(u, j / 4.0)
			var b: Vector3 = top.call(u, (j + 1) / 4.0)
			poly([a, b, Vector3(b.x, 0.03, b.z), Vector3(a.x, 0.03, a.z)], Vector3(u - 0.5, 0, 0), "ticking")
	# The pillow, a stuffed sack.
	xf = Transform3D(Basis(Vector3.UP, 0.12) * FACING, Vector3(-0.49, 0.16, 0.0))
	turned([[-0.2, 0.0], [-0.19, 0.05, "", 0.9], [-0.1, 0.1], [0.1, 0.1], [0.19, 0.05, "", 0.9], [0.2, 0.0]], "sacking_pale", 8, 0.55, 0.06)
	xf = Transform3D.IDENTITY
	# The blanket is pushed down to the foot and hangs over the front.
	cloth(5, 5, 0.6, 0.8, "wool_brown", func(u: float, v: float) -> Vector3:
		var x := 0.02 + u * 0.56 + 0.05 * v * (1.0 - u)
		if v < 0.75: return Vector3(x, 0.165 + 0.02 * sin(u * 9.0 + v * 5.0) + (0.035 if u < 0.05 else 0.0), -0.28 + v / 0.75 * 0.58)
		return Vector3(x, 0.15 - (v - 0.75) * 0.42 - 0.015 * sin(u * 8.0), 0.325 + 0.012 * sin(u * 14.0)), Vector3(0, 1, 0.7))
	for q in [[-0.3, 0.31, 0.5], [0.0, 0.315, -0.4], [-0.62, 0.2, 1.4]]:
		for k in 2: poly([Vector3(q[0], 0.06, q[1]), Vector3(q[0] + 0.02, 0.062, q[1]), Vector3(q[0] + 0.03 * q[2] + 0.03 * k, 0.012, q[1] + 0.03)], Vector3.BACK, "straw")


## A lidded chamber pot, white glaze gone grey, with a chipped rim.
func chamber_pot() -> void:
	turned([[0.0, 0.06, "clay", 0.8], [0.015, 0.075, "linen"], [0.06, 0.1, "linen"], [0.105, 0.092, "linen"], [0.118, 0.108, "linen"], [0.124, 0.102, "turned_wood"], [0.136, 0.1, "turned_wood"], [0.138, 0.022, "turned_wood"], [0.16, 0.018, "turned_wood"], [0.162, 0.0]], "linen", 10)
	tube([Vector3(0.094, 0.1, 0), Vector3(0.14, 0.095, 0), Vector3(0.136, 0.045, 0), Vector3(0.095, 0.035, 0)], 0.01, "linen", 4, false)
