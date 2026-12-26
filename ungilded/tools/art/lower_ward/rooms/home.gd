extends "kit.gd"
## Builds the neighbour's one room, on the ground floor of house G.
## Godot --headless --path . -s tools/art/lower_ward/rooms/home.gd
## The room runs from x 0 east and z 0 south, in metres, floor at 0. The street sees the same door, 0.9 wide with its middle 2.5 from the west end.

const W := 5.0
const D := 4.0
const H := 2.2
const DOOR := [2.05, 2.95, 1.7]


func _initialize() -> void:
	start()
	for name in ["home_floor", "home_north", "home_west", "home_east", "home_south", "home_bed", "home_chain", "home_cord", "home_step", "home_table", "home_bench", "home_drying", "home_coal"]:
		save(name, Callable(self, name))
	quit()


func south() -> void:
	xf = Transform3D(Basis(Vector3.UP, PI), Vector3(W, 0, D))


## A gap in the wall with rag pushed into it, w wide and h high round x, y.
func rag(x: float, y: float, w: float, h: float, region: String) -> void:
	box(Vector3(x - w / 2 - 0.02, y - h / 2 - 0.015, 0.0), Vector3(x + w / 2 + 0.02, y + h / 2 + 0.015, 0.014), "dark")
	var held := xf
	var n := maxi(2, roundi(w / 0.11))
	for i in n:
		xf = held * Transform3D(Basis(Vector3.BACK, rnd.randf_range(-0.35, 0.35)), Vector3(x - w / 2 + (i + 0.5) * w / n, y, 0.01))
		tint = rnd.randf_range(0.7, 1.0)
		var s := h * rnd.randf_range(0.42, 0.58)
		box(Vector3(-w / n * 0.62, -s, 0), Vector3(w / n * 0.62, s, rnd.randf_range(0.03, 0.06)), region)
	# One end hangs out.
	xf = held * Transform3D(Basis(Vector3.BACK, 0.12), Vector3(x + w * 0.25, y - h * 0.4, 0.02))
	box(Vector3(-0.04, -0.11, 0), Vector3(0.04, 0, 0.015), region)
	tint = 1.0
	xf = held


## Wet that has crept up from the ground: the wall's own stuff gone dark, w wide from x, its edge going up and down.
func tide(x: float, w: float, region: String) -> void:
	var n := roundi(w * 16)
	var high := 0.3
	for i in n:
		high = clampf(high + rnd.randi_range(-1, 1) * 0.0625, 0.125, 0.56)
		for part in [[high, 0.5, region], [high - 0.125, 0.62, "water"]]:
			if part[0] <= 0.0: continue
			tint = part[1]
			var at := x + i * 0.0625
			face(Vector3(at, part[0], 0.006 + (0.004 if part[1] > 0.55 else 0.0)), Vector3(0.0625, 0, 0), Vector3(0, -part[0], 0), Vector3.BACK, part[2], false, Vector2(at, -part[0]) * PPM)
	tint = 1.0


func home_floor() -> void:
	for x in int(W):
		for z in int(D):
			tint = rnd.randf_range(0.78, 0.94)
			face(Vector3(x, 0, z), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3.UP, "floor_b" if (x * 2 + z) % 5 == 0 else "floor_a")
	# Damp under the north wall and in the west corner.
	tint = 0.95
	for p in [[4.0, 0.0], [0.0, 3.0]]: face(Vector3(p[0], 0.004, p[1]), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3.UP, "floor_wet")
	tint = 1.0
	for b in [[2.2, 1.26, 1.2, 0.22], [2.9, 2.26, 0.9, 0.22], [2.0, 2.76, 0.7, 0.22], [0.2, 1.76, 0.8, 0.22]]: box(Vector3(b[0], 0, b[1]), Vector3(b[0] + b[2], 0.012, b[1] + b[3]), "patch")
	# The hearthstone.
	box(Vector3(3.0, 0, 0.45), Vector3(4.2, 0.03, 0.8), "flag_soot")
	box(Vector3(0, -0.18, D), Vector3(W, 0, D + 0.06), "damp_a")
	for x in [-0.06, W]: box(Vector3(x, -0.18, 0), Vector3(x + 0.06, 0, D), "damp_a")


## The worn sill under the door. It stays when the wall is out of the way.
func home_step() -> void:
	box(Vector3(-0.47, 0, -0.1), Vector3(0.47, 0.03, 0.1), "patch")


func home_north() -> void:
	grime = 1.3
	wall(0, W, H, "plaster")
	grime = 0.0
	tide(1.8, 1.25, "plaster_a")
	tide(4.15, 0.75, "plaster_a")
	for x in [0.08, 1.72, W - 0.08]: box(Vector3(x - 0.08, 0, 0), Vector3(x + 0.08, H, 0.09), "beam", "dark")
	box(Vector3(0, H - 0.15, 0), Vector3(W, H, 0.1), "beam", "dark")
	# Boards over the worst of the plaster.
	for p in [[0.85, 1.72, 1.2, 0.2, 0.03], [0.95, 1.48, 1.0, 0.18, -0.04], [2.3, 0.62, 0.95, 0.2, 0.05], [4.55, 1.5, 0.62, 0.2, -0.05]]: patch(p[0], p[1], p[2], p[3], p[4])
	rag(2.3, 1.72, 0.42, 0.09, "wool")
	# A pole on two brackets for what hangs to dry.
	for x in [1.98, 2.92]: box(Vector3(x - 0.02, 1.99, 0), Vector3(x + 0.02, 2.05, 0.2), "beam")
	box(Vector3(1.9, 1.99, 0.17), Vector3(3.0, 2.02, 0.2), "patch")
	hearth()


## A small brick hearth with no fire in it: swept ash and two burnt ends.
func hearth() -> void:
	var a := 3.05
	var b := 4.15
	var d := 0.5
	box(Vector3(a, 0, 0), Vector3(3.3, 0.66, d), "brick_a")
	box(Vector3(3.9, 0, 0), Vector3(b, 0.66, d), "brick_a")
	box(Vector3(a, 0.78, 0), Vector3(b, H, d - 0.06), "brick", "dark")
	box(Vector3(a - 0.04, 0.64, 0), Vector3(b + 0.04, 0.78, d + 0.05), "beam")
	face(Vector3(3.3, 0.66, 0.03), Vector3(0.6, 0, 0), Vector3(0, -0.66, 0), Vector3.BACK, "soot")
	face(Vector3(3.3, 0.66, 0.03), Vector3(0, 0, d - 0.03), Vector3(0, -0.66, 0), Vector3.RIGHT, "sooty")
	face(Vector3(3.9, 0.66, d), Vector3(0, 0, 0.03 - d), Vector3(0, -0.66, 0), Vector3.LEFT, "sooty")
	# Smoke has got out over the lintel.
	for q in [[3.25, 0.7, 0.9], [3.31, 0.58, 1.02], [3.44, 0.34, 1.21]]: face(Vector3(q[0], q[2], d - 0.056), Vector3(q[1], 0, 0), Vector3(0, 0.78 - q[2], 0), Vector3.BACK, "brick_soot", false, Vector2(0, -q[2]) * PPM)
	box(Vector3(3.36, 0.0, 0.08), Vector3(3.84, 0.035, 0.4), "soot")
	tint = 0.75
	box(Vector3(3.44, 0.035, 0.14), Vector3(3.76, 0.055, 0.34), "linen")
	tint = 1.0
	for q in [[3.42, 0.36, 0.5], [3.7, 0.38, -0.6]]:
		xf = Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0.035, q[1]))
		box(Vector3(-0.08, 0, -0.018), Vector3(0.08, 0.035, 0.018), "soot")
	north()


func home_west() -> void:
	west(D)
	cut_end(0, H, -1)
	grime = 1.0
	wall(0, D, H, "boards")
	grime = 0.0
	tide(0.1, 1.5, "boards")
	for x in [0.08, 2.1, D - 0.08]: box(Vector3(x - 0.08, 0, 0), Vector3(x + 0.08, H, 0.09), "beam", "dark")
	box(Vector3(0, H - 0.15, 0), Vector3(D, H, 0.1), "beam", "dark")
	for p in [[1.1, 1.02, 1.3, 0.2, 0.03], [1.2, 0.78, 1.0, 0.2, -0.03], [2.9, 1.12, 1.1, 0.2, -0.04], [0.8, 1.72, 0.9, 0.2, 0.05]]: patch(p[0], p[1], p[2], p[3], p[4])
	rag(1.7, 1.42, 0.5, 0.08, "blanket")
	rag(3.1, 1.52, 0.4, 0.08, "linen")
	north()


func home_east() -> void:
	east(W)
	cut_end(D, H, 1)
	grime = 1.0
	wall(0, D, H, "boards")
	grime = 0.0
	tide(0.0, 1.2, "boards")
	for x in [0.08, 2.0, D - 0.08]: box(Vector3(x - 0.08, 0, 0), Vector3(x + 0.08, H, 0.09), "beam", "dark")
	box(Vector3(0, H - 0.15, 0), Vector3(D, H, 0.1), "beam", "dark")
	for p in [[1.1, 1.3, 1.2, 0.2, -0.03], [3.0, 0.7, 1.1, 0.2, 0.04]]: patch(p[0], p[1], p[2], p[3], p[4])
	rag(3.0, 1.4, 0.5, 0.08, "wool")
	north()


## The street side: the door the street sees, and the small window west of it.
func home_south() -> void:
	south()
	grime = 1.0
	wall(0, W, H, "boards", [[W - DOOR[1], W - DOOR[0], 0.0, DOOR[2]], [W - 1.26, W - 0.64, 0.65, 1.45]])
	grime = 0.0
	for x in [W - DOOR[1] - 0.07, W - DOOR[0] + 0.07]: box(Vector3(x - 0.07, 0, -0.26), Vector3(x + 0.07, DOOR[2] + 0.1, 0.06), "beam")
	box(Vector3(W - DOOR[1] - 0.16, DOOR[2], -0.26), Vector3(W - DOOR[0] + 0.16, DOOR[2] + 0.14, 0.07), "beam")
	sheet(Vector3(W - 1.26, 1.45, -0.12), Vector3(0.62, 0, 0), Vector3(0, -0.8, 0), "pane_soot")
	box(Vector3(W - 1.26, 0.65, -0.1), Vector3(W - 0.95, 1.04, -0.04), "wool")
	box(Vector3(W - 1.34, 0.58, -0.2), Vector3(W - 0.56, 0.66, 0.08), "patch")
	box(Vector3(0, H - 0.15, 0), Vector3(W, H, 0.1), "beam", "dark")
	north()


## One bed for the whole family: 1.62 wide, 1.6 long, knocked together from old boards. Head to -z. The origin is the middle of its foot.
## The two posts at its foot carry a rod for the curtain, 1.68 up.
func home_bed() -> void:
	for x in [-0.78, 0.78]:
		box(Vector3(x - 0.035, 0, -0.8), Vector3(x + 0.035, 0.52, -0.73), "beam")
		box(Vector3(x - 0.035, 0, 0.73), Vector3(x + 0.035, 1.74, 0.8), "beam")
	box(Vector3(-0.8, 1.67, 0.75), Vector3(0.8, 1.7, 0.78), "patch")
	box(Vector3(0.77, 0.08, -0.76), Vector3(0.81, 0.22, 0.76), "patch")
	box(Vector3(-0.81, 0.08, -0.76), Vector3(-0.77, 0.22, 0.76), "beam")
	box(Vector3(-0.78, 0.09, 0.75), Vector3(0.78, 0.23, 0.79), "floor_b")
	box(Vector3(-0.78, 0.1, -0.8), Vector3(0.78, 0.27, -0.76), "boards")
	box(Vector3(-0.78, 0.31, -0.795), Vector3(0.78, 0.48, -0.76), "patch")
	box(Vector3(-0.76, 0.1, -0.75), Vector3(0.76, 0.26, 0.74), "straw")
	# Two long bolsters and a short one, in different cloth.
	roll(Vector3(-0.37, 0.33, -0.62), 0.74, 0.085, 0.02, "linen")
	roll(Vector3(0.39, 0.33, -0.62), 0.7, 0.08, -0.03, "canvas")
	roll(Vector3(0.5, 0.32, -0.44), 0.42, 0.06, 0.05, "wool")
	# Three covers, side by side and over one another.
	face(Vector3(-0.77, 0.275, -0.42), Vector3(0.94, 0, 0), Vector3(0, 0, 1.0), Vector3.UP, "blanket", false, Vector2(20, 0))
	face(Vector3(0.08, 0.288, -0.32), Vector3(0.72, 0, 0), Vector3(0, 0, 0.72), Vector3.UP, "canvas")
	face(Vector3(0.815, 0.288, -0.32), Vector3(0, 0, 0.72), Vector3(0, -0.17, 0), Vector3.RIGHT, "canvas", false, Vector2(0, 10))
	face(Vector3(0.8, 0.288, -0.32), Vector3(0.015, 0, 0), Vector3(0, 0, 0.72), Vector3.UP, "canvas")
	box(Vector3(-0.77, 0.27, -0.46), Vector3(0.16, 0.31, -0.34), "linen")
	# Rolled up at the foot for whoever comes in last.
	roll(Vector3(-0.42, 0.35, 0.62), 0.62, 0.09, 0.03, "wool")
	roll(Vector3(0.38, 0.345, 0.6), 0.66, 0.085, -0.04, "blanket")
	north()


## A roll of cloth lying along x, w long, with its middle at p.
func roll(p: Vector3, w: float, r: float, turn: float, region: String) -> void:
	xf = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, PI / 2), p)
	turned(0, 0, [[-w / 2, r * 0.7], [-w / 2 + 0.03, r], [w / 2 - 0.03, r * 1.02], [w / 2, r * 0.7]], region, region, 8)
	xf = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, -PI / 2), p)
	turned(0, 0, [[w / 2 - 0.004, r * 0.7], [w / 2, r * 0.7]], region, region, 8)
	north()


## Three odd boards on two trestles: 1.0 along z, 0.6 wide, 0.46 high.
func home_table() -> void:
	for z in [-0.34, 0.34]:
		for s in [-1, 1]:
			xf = Transform3D(Basis(Vector3.BACK, s * 0.2), Vector3(s * 0.2, 0, z))
			box(Vector3(-0.025, 0, -0.03), Vector3(0.025, 0.42, 0.03), "beam")
		north()
		box(Vector3(-0.24, 0.38, z - 0.03), Vector3(0.24, 0.42, z + 0.03), "patch")
		box(Vector3(-0.18, 0.14, z - 0.015), Vector3(0.18, 0.18, z + 0.015), "beam")
	for q in [[-0.3, -0.105, 0.5, "floor_b"], [-0.095, 0.1, 0.48, "patch"], [0.11, 0.3, 0.5, "floor_a"]]:
		tint = rnd.randf_range(0.88, 1.0)
		box(Vector3(q[0], 0.42, -q[2]), Vector3(q[1], 0.455, q[2]), q[3])
	tint = 1.0


## A plank on two blocks: 0.95 along z.
func home_bench() -> void:
	for z in [-0.32, 0.32]: box(Vector3(-0.1, 0, z - 0.06), Vector3(0.1, 0.25, z + 0.06), "beam")
	box(Vector3(-0.13, 0.25, -0.475), Vector3(0.13, 0.29, 0.475), "floor_b")


## Small cloths on a cord between two nails, to hang on a wall: 0.9 wide. The cord is at y 0.
func home_drying() -> void:
	for x in [-0.45, 0.45]: box(Vector3(x - 0.012, -0.012, 0), Vector3(x + 0.012, 0.012, 0.05), "iron")
	for i in 9:
		var y := -0.035 * (1.0 - pow((i - 4) / 4.5, 2))
		box(Vector3(-0.45 + i * 0.1, y - 0.005, 0.03), Vector3(-0.35 + i * 0.1, y + 0.005, 0.04), "linen")
	for q in [[-0.36, 0.2, 0.26, "linen"], [-0.1, 0.1, 0.2, "wool"], [0.02, 0.1, 0.19, "wool"], [0.18, 0.2, 0.3, "canvas"]]:
		tint = rnd.randf_range(0.85, 1.0)
		box(Vector3(q[0], -0.03 - q[2], 0.028), Vector3(q[0] + q[1], -0.02, 0.046), q[3])
	tint = 1.0


## The chain the lamp hangs by, from a ceiling that is cut away. Its foot is at y 0.
func home_chain() -> void:
	for i in 5: box(Vector3(-0.012 if i % 2 else -0.005, i * 0.036, -0.005 if i % 2 else -0.012), Vector3(0.012 if i % 2 else 0.005, i * 0.036 + 0.042, 0.005 if i % 2 else 0.012), "iron")


## The washing line from the west wall up to a ceiling that is cut away, at z 0. The household cord with its washing hangs at x 0.15 to 1.65.
func home_cord() -> void:
	for part in [[0.0, 1.92, 0.17, 1.9], [1.65, 1.9, 2.25, H]]:
		var a := Vector3(part[0], part[1], 0)
		var b := Vector3(part[2], part[3], 0)
		xf = Transform3D(Basis(Vector3.BACK, (b - a).angle_to(Vector3.RIGHT) * signf(b.y - a.y)), a)
		box(Vector3(0, -0.007, -0.007), Vector3(a.distance_to(b), 0.007, 0.007), "linen")
	north()


## A small old basket with a few lumps of coal in it, picked up in the street. 0.3 across.
func home_coal() -> void:
	turned(0, 0, [[0, 0.09], [0.07, 0.13], [0.14, 0.145]], "straw", "soot", 9)
	for q in [[0.045, 0.118], [0.105, 0.14]]: turned(0, 0, [[q[0], q[1]], [q[0] + 0.02, q[1] + 0.006]], "leather", "soot", 9)
	turned(0, 0, [[0.125, 0.15], [0.15, 0.15]], "patch", "soot", 9)
	for i in 11:
		var a := i * 2.4
		var r := 0.03 + 0.075 * sqrt(i / 11.0)
		var s := rnd.randf_range(0.022, 0.038)
		xf = Transform3D(Basis.from_euler(Vector3(rnd.randf(), rnd.randf() * TAU, rnd.randf())), Vector3(cos(a) * r, 0.185 - r * 0.35, sin(a) * r))
		box(Vector3(-s, -s, -s), Vector3(s, s, s), "soot", "iron" if i % 3 == 0 else "")
	north()
