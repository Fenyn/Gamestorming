extends "signs.gd"
## The market's two tables and the barrow. A table's customer stands at +Z. The default view comes from its other side, so the goods lie open to that side too.


func works(list: Dictionary) -> void:
	super(list)
	list["trestle_a"] = food_table
	list["trestle_b"] = pot_table
	list["barrow"] = barrow


## Round goods heaped up: `rows` x `cols` below, one fewer each way on top.
func heap(c: Vector3, kind: String, r: float, cols: int, rows: int, missing := 0) -> void:
	for layer in 2:
		for i in cols - layer:
			for k in rows - layer:
				if layer and rnd.randf() < 0.2 or not layer and i == cols - 1 and k < missing: continue
				var q := c + Vector3((i - (cols - layer - 1) / 2.0) * r * 2.0, r * 0.55 + layer * r * 1.25, (k - (rows - layer - 1) / 2.0) * r * 1.95) + Vector3(rnd.randf_range(-0.012, 0.012), 0, rnd.randf_range(-0.012, 0.012))
				at(q, turned.bind([[-r * 0.55, r * 0.7], [r * 0.15, r], [r * 0.75, r * 0.55]], kind, kind, 6, false, rnd.randf()), Vector3(rnd.randf_range(-0.3, 0.3), 0, rnd.randf_range(-0.3, 0.3)))


func bread(c: Vector3, l: float, turn: float) -> void:
	at(c, func() -> void:
		lump([[0.0, l * 0.92, 0.075], [0.05, l, 0.095], [0.1, l * 0.72, 0.055]], "loaf", 8, 0.004)
		for k in 3: plank(Vector3(-l * 0.4 + k * l * 0.4 - 0.02, 0.1, -0.045), Vector3(-l * 0.4 + k * l * 0.4 + 0.02, 0.1, 0.045), 0.022, 0.012, "linen"), Vector3(0, turn, 0))


## A shallow tray that leans toward the customer.
func tray(c: Vector3, w: float, d: float) -> void:
	block(c + Vector3(-w, 0.0, -d), c + Vector3(w, 0.02, d), "timber_b", 0.0, 0.003)
	for z in [-d, d]: plank(c + Vector3(-w - 0.02, 0.045, z), c + Vector3(w + 0.02, 0.045, z), 0.025, 0.085, "timber_edge")
	for x in [-w, w]: plank(c + Vector3(x, 0.04, -d), c + Vector3(x, 0.04, d), 0.025, 0.075, "timber_a")


## Boards 1.96 x 0.8 m on two trestles, their top at 0.61 m, worn pale along the customer's edge.
func boards() -> void:
	for x in [-0.72, 0.72]:
		for z in [-1, 1]: beam(Vector3(x, 0, z * 0.34), Vector3(x, 0.54, z * 0.1), 0.085, 0.08, "timber_b", Vector3.RIGHT)
		beam(Vector3(x, 0.52, -0.34), Vector3(x, 0.52, 0.34), 0.09, 0.09, "timber_b")
		beam(Vector3(x, 0.2, -0.26), Vector3(x, 0.2, 0.26), 0.05, 0.06, "timber_a", Vector3.UP, 0.0)
	plank(Vector3(-0.72, 0.2, 0.03), Vector3(0.72, 0.17, -0.02), 0.06, 0.07, "timber_a")
	for k in 3: beam(Vector3(-0.98 + rnd.randf() * 0.05, 0.585, -0.265 + k * 0.265), Vector3(0.98 - rnd.randf() * 0.06, 0.585 + 0.006 * (k % 2), -0.265 + k * 0.265), 0.255, 0.055, "timber_a" if k != 1 else "timber_b", Vector3.UP, 0.016)
	plank(Vector3(-0.9, 0.612, 0.375), Vector3(0.86, 0.614, 0.375), 0.05, 0.012, "timber_edge")


## Two poles at the ends of the table carry a rail; the cloth hangs over it and never comes past the boards.
func awning(from: float, to: float, region: String) -> void:
	for x in [-0.93, 0.93]:
		beam(Vector3(x, 0, -0.02), Vector3(x * 0.99, 2.42, 0.02), 0.075, 0.075, "timber_b", Vector3.BACK)
		plank(Vector3(x, 2.2, -0.36), Vector3(x, 2.24, 0.37), 0.045, 0.05, "timber_a")
		tube([Vector3(x, 0.72, 0), Vector3(x, 0.82, 0)], 0.055, "rope", 5)
	beam(Vector3(-0.98, 2.4, 0.02), Vector3(0.98, 2.38, 0.0), 0.06, 0.06, "timber_a")
	var rows := []
	for q in [[-0.4, 2.07], [-0.38, 2.2], [0.0, 2.44], [0.38, 2.22], [0.4, 2.1]]:
		rows.append(range(6).map(func(k: int) -> Vector3:
			var u := k / 5.0
			var hem: bool = absf(q[0]) > 0.39
			return Vector3(lerpf(from, to, u), q[1] - 0.07 * sin(u * PI) + (rnd.randf_range(-0.03, 0.03) if hem else 0.0), q[0])))
	cloth(rows, region)


func food_table() -> void:
	boards()
	awning(-0.96, 0.96, "canvas")
	var y := 0.614
	cloth([[Vector3(-0.55, y + 0.006, 0.36), Vector3(0.95, y + 0.006, 0.36)], [Vector3(-0.55, y + 0.004, -0.4), Vector3(0.95, y + 0.004, -0.4)], [Vector3(-0.5, 0.36, -0.42), Vector3(0.93, 0.42, -0.42)]], "blanket")
	for k in 4: bread(Vector3(-0.76 + (k % 2) * 0.02, y + 0.005 + (0.085 if k == 3 else 0.0), -0.2 + (k % 3) * 0.19 + (0.1 if k == 3 else 0.0)), 0.16, 0.1 * (k - 1))
	heap(Vector3(-0.27, y + 0.01, 0.0), "cabbage", 0.115, 2, 3)
	tray(Vector3(0.23, y, 0.0), 0.2, 0.27)
	heap(Vector3(0.23, y + 0.03, 0.0), "turnip", 0.068, 3, 4, 1)
	tray(Vector3(0.71, y, 0.0), 0.2, 0.27)
	heap(Vector3(0.71, y + 0.03, 0.0), "apple", 0.06, 3, 4, 2)
	# Onions on a string from the near end of the rail.
	tube([Vector3(0.86, 2.2, -0.3), Vector3(0.86, 1.6, -0.3)], 0.012, "rope", 3)
	for k in 6: at(Vector3(0.86 + 0.04 * (1 if k % 2 else -1), 1.55 + k * 0.075, -0.3), turned.bind([[-0.03, 0.03], [0.01, 0.05], [0.045, 0.02]], "onion", "onion", 6))
	# What fell or did not sell stands under the boards.
	at(Vector3(0.05, 0, 0.0), sack_body.bind(0.75, 1.0, "sacking"))


func mended(r: float, kind: String, tall := 1.0) -> void:
	turned([[0, r * 0.7], [r * 0.3 * tall, r * 0.96], [r * 0.8 * tall, r], [r * 1.15 * tall, r * 0.84]], "pot_" + kind, "", 9)
	turned([[r * 1.15 * tall, r * 0.84], [r * 1.2 * tall, r * 0.98], [r * 1.24 * tall, r * 0.96], [r * 1.2 * tall, r * 0.8]], "iron_edge" if kind == "iron" else "pipe_copper", "", 9, true)
	disc(r * 1.05 * tall, r * 0.82, "dark", 9)
	for side in [-1, 1]: tube(arc(Vector3(side * r * 0.9, r * 0.85 * tall, 0), Vector3(side * r * 0.4, 0, 0), Vector3(0, r * 0.28, 0), -PI / 2, PI / 2, 3), 0.017, "iron_edge", 4)


func pan(r: float) -> void:
	turned([[0.0, r * 0.8], [0.05, r], [0.055, r * 0.9], [0.012, r * 0.76]], "iron_edge", "", 9, true)
	disc(0.012, r * 0.76, "iron", 9)
	plank(Vector3(r * 0.9, 0.045, 0), Vector3(r * 2.3, 0.07, 0), 0.035, 0.016, "iron_edge")


## The mender's table. Its cloth covers only half the rail; pots and pans hang from the rest.
func pot_table() -> void:
	boards()
	awning(-0.95, 0.12, "tick")
	var y := 0.614
	at(Vector3(-0.66, y, -0.02), mended.bind(0.21, "copper", 1.15), Vector3(0, 0.4, 0))
	at(Vector3(-0.24, y, 0.14), mended.bind(0.14, "iron", 1.2), Vector3(0, 2.0, 0))
	at(Vector3(-0.22, y, -0.2), pan.bind(0.14), Vector3(0, 0.6, 0))
	at(Vector3(0.2, y, 0.02), mended.bind(0.17, "iron"), Vector3(0, 1.0, 0))
	at(Vector3(0.53, y + 0.13, -0.12), mended.bind(0.13, "copper"), Vector3(1.5, 0.7, 0))
	at(Vector3(0.6, y, 0.22), iron_tray)
	at(Vector3(0.86, y, -0.08), mended.bind(0.09, "copper", 1.4), Vector3(0, 2.5, 0))
	at(Vector3(0.42, 2.34, 0.02), func() -> void:
		for q in [[0.0, 0.13], [0.36, 0.1]]:
			tube([Vector3(q[0], 0.04, 0), Vector3(q[0], -0.12, 0)], 0.012, "iron_edge", 3)
			at(Vector3(q[0], -0.1 - q[1] * 2.3, -0.02), pan.bind(q[1]), Vector3(-PI / 2 + 0.1, 0, PI / 2)))
	at(Vector3(-0.35, 0, 0.0), mended.bind(0.2, "iron", 1.1), Vector3(0, 0.9, 0))
	at(Vector3(0.3, 0.175, 0.05), crate.bind(Vector3(0.42, 0.34, 0.36)), Vector3(0, 0.15, 0))


## A handcart of 1.2 x 0.76 m whose handles point to +x. One wheel has a new spoke, one side board is tied on.
func barrow() -> void:
	for k in 3: plank(Vector3(-0.62, 0.45, -0.25 + k * 0.25), Vector3(0.6, 0.46, -0.25 + k * 0.25), 0.24, 0.05, "timber_a" if k % 2 else "timber_b")
	for z in [-0.37, 0.37]:
		beam(Vector3(-0.66, 0.4, z * 0.86), Vector3(0.62, 0.44, z * 0.86), 0.08, 0.09, "timber_b")
		beam(Vector3(-0.64, 0.56, z), Vector3(0.62, 0.57, z * 1.02), 0.045, 0.17, "timber_a" if z > 0 else "timber_b", Vector3.UP, 0.01)
		for x in [-0.45, 0.3]: plank(Vector3(x, 0.4, z * 1.09), Vector3(x, 0.67, z * 1.09), 0.06, 0.03, "timber_b", Vector3.RIGHT)
		# Handles, pale where hands hold them, and bound with rag.
		beam(Vector3(0.5, 0.44, z * 0.86), Vector3(0.98, 0.6, z * 0.86), 0.06, 0.06, "timber_a", Vector3.UP, 0.012)
		tube([Vector3(0.9, 0.573, z * 0.86), Vector3(1.08, 0.633, z * 0.86)], 0.034, "timber_edge" if z > 0 else "linen", 5)
		beam(Vector3(0.38, 0, z * 0.78), Vector3(0.36, 0.42, z * 0.78), 0.075, 0.075, "timber_b", Vector3.BACK)
	for x in [-0.63, 0.6]: beam(Vector3(x, 0.55, -0.36), Vector3(x, 0.55, 0.36), 0.045, 0.14, "timber_b", Vector3.UP, 0.01)
	tube([Vector3(0.1, 0.42, 0.4), Vector3(0.1, 0.68, 0.41), Vector3(0.12, 0.66, 0.34)], 0.02, "rope", 4, Vector3.UP, false)
	tube([Vector3(-0.32, 0.31, -0.5), Vector3(-0.32, 0.31, 0.5)], 0.035, "iron_edge", 5)
	for z in [-0.44, 0.44]: at(Vector3(-0.32, 0.31, z), wheel.bind(0.3), Vector3(PI / 2, 0, 0))
	plank(Vector3(-0.03, 0.42, 0.0), Vector3(-0.03, 0.62, 0.0), 0.7, 0.03, "timber_a", Vector3.RIGHT)
	heap(Vector3(-0.33, 0.5, 0.0), "onion", 0.075, 3, 4)
	heap(Vector3(0.29, 0.5, 0.0), "cabbage", 0.11, 2, 3)
