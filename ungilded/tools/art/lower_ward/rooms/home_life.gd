extends "kit.gd"
## Builds the small things people look at in the loft, the neighbour's home and the forge: a bedroll, height notches, a tray of mushrooms, a board of nails and spilled wax.
## Godot --headless --path . -s tools/art/lower_ward/rooms/home_life.gd

## Multiplies the atlas colour of what is built next.
var hue := Color.WHITE
## Lights what is built next as if every side of it faced up, so that thin wax has no dark rim.
var faces_up := false


func _initialize() -> void:
	start()
	for name in ["bedroll", "height_notches", "mushroom_tray", "nail_board", "candle_wax"]: save(name, Callable(self, name))
	quit()


func quad(p: Array, n: Vector3, region: String, uv0: Vector2, uv1: Vector2, shade: float, shines: bool) -> void:
	var r: Array = regions[region]
	tris += 2
	var uv := [uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP if faces_up else (xf.basis * n).normalized())
		st.set_color(Color(hue.r * shade, hue.g * shade, hue.b * shade))
		var t: Vector2 = uv[i].clamp(Vector2.ONE * 0.02, Vector2(r[2], r[3]) - Vector2.ONE * 0.02)
		st.set_uv((Vector2(r[0], r[1]) + t) / ATLAS)
		st.add_vertex(xf * p[i])


## A thin straw mattress rolled in its blanket and tied, 0.72 along x. It lies on the floor with a flat pillow on top.
func bedroll() -> void:
	var r := 0.15
	var lie := Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, r - 0.01, 0))
	xf = lie
	turned(0, 0, [[-0.36, r - 0.02], [-0.33, r], [-0.02, r * 1.03], [0.33, r], [0.36, r - 0.02]], "blanket", "straw", 10)
	# Both ends show the roll: straw, and the cover wound through it.
	for s in [-1, 1]:
		var end := Transform3D(Basis(Vector3.UP, s * PI / 2), Vector3(s * 0.362, r - 0.01, 0))
		xf = end
		for i in 15:
			var a := i * TAU / 7.0
			var q := lerpf(0.02, r - 0.045, i / 14.0)
			xf = end * Transform3D(Basis(Vector3.BACK, a + PI / 2), Vector3(cos(a) * q, sin(a) * q, 0))
			tint = 0.95
			box(Vector3(-0.012 - q * 0.36, -0.009, -0.004), Vector3(0.012 + q * 0.36, 0.009, 0.008), "linen")
		tint = 1.0
	# The loose end of the blanket.
	xf = Transform3D(Basis(Vector3.UP, 0.05), Vector3(0, 0, 0))
	box(Vector3(-0.32, 0, 0.04), Vector3(0.31, 0.014, r + 0.05), "blanket")
	xf = lie
	for y in [-0.19, 0.17]:
		turned(0, 0, [[y, r * 1.06], [y + 0.035, r * 1.06]], "leather", "leather", 10)
	xf = Transform3D(Basis(Vector3.UP, 0.12), Vector3(0.02, r * 2 - 0.015, -0.01))
	box(Vector3(-0.17, 0, -0.1), Vector3(0.17, 0.05, 0.1), "linen")
	box(Vector3(-0.14, 0.05, -0.07), Vector3(0.14, 0.068, 0.07), "linen")
	north()


## The face of a post, scraped smooth, with a cut for each year: one side for each boy. 0.13 wide, as the post is. It faces +z.
func height_notches() -> void:
	box(Vector3(-0.065, 0.34, 0), Vector3(0.065, 1.24, 0.012), "patch")
	for side in [[-1, [0.44, 0.55, 0.64, 0.75, 0.85, 0.93, 1.03, 1.14]], [1, [0.5, 0.6, 0.71, 0.78, 0.89, 1.0, 1.07, 1.17]]]:
		for y in side[1]:
			xf = Transform3D(Basis(Vector3.BACK, rnd.randf_range(-0.12, 0.12)), Vector3(side[0] * 0.034, y, 0))
			box(Vector3(-0.027, -0.011, 0.01), Vector3(0.027, 0.011, 0.014), "dark")
			box(Vector3(-0.027, -0.024, 0.01), Vector3(0.027, -0.011, 0.018), "linen")
	north()


func mushroom(at: Vector3, r: float, lean: Vector3, blue := false) -> void:
	xf = Transform3D(Basis.from_euler(lean), at)
	hue = Color(1.0, 0.95, 0.82)
	turned(0, 0, [[0, r * 0.28], [r * 0.9, r * 0.24]], "linen", "linen", 6)
	if blue: hue = Color(0.35, 0.62, 1.0)
	turned(0, 0, [[r * 0.75, r * 0.72], [r * 0.95, r], [r * 1.12, r * 0.94]], "linen", "linen", 8)
	hue = Color(1.0, 0.86, 0.66) if not blue else Color(0.95, 0.92, 0.85)
	turned(0, 0, [[r * 1.12, r * 0.9], [r * 1.42, r * 0.58], [r * 1.5, r * 0.1]], "linen", "linen", 8)
	hue = Color.WHITE


## A flat wicker tray of mushrooms, 0.46 across, and three with a blue edge apart from them on a rag.
func mushroom_tray() -> void:
	turned(0, 0, [[0, 0.17], [0.05, 0.22]], "straw", "straw", 12)
	for q in [[0.012, 0.185], [0.045, 0.225]]: turned(0, 0, [[q[0], q[1]], [q[0] + 0.02, q[1] + 0.006]], "leather", "straw", 12)
	for i in 17:
		var a := i * 2.4
		var q := 0.165 * sqrt((i + 0.3) / 17.0)
		mushroom(Vector3(cos(a) * q, 0.045 + 0.055 * (1.0 - q / 0.165), sin(a) * q), rnd.randf_range(0.046, 0.066), Vector3(sin(a) * 0.45, rnd.randf() * TAU, -cos(a) * 0.45))
	xf = Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.36, 0, 0.09))
	box(Vector3(-0.12, 0, -0.1), Vector3(0.12, 0.008, 0.1), "wool")
	for m in [[Vector3(0.31, 0.008, 0.06), 0.05, Vector3(0.1, 0, 0.2)], [Vector3(0.41, 0.008, 0.06), 0.042, Vector3(-0.2, 1, -0.1)], [Vector3(0.36, 0.008, 0.14), 0.046, Vector3(0.35, 2, 0)]]:
		mushroom(m[0], m[1], m[2], true)
	north()


## Seven crooked nails in a row on a bit of board, 0.52 wide, hung on a wall by a cord. The nail it hangs from is at y 0. It faces +z.
func nail_board() -> void:
	for s in [-1, 1]:
		xf = Transform3D(Basis(Vector3.BACK, s * -0.55), Vector3.ZERO)
		box(Vector3(minf(0, s * 0.235), -0.006, 0.012), Vector3(maxf(0, s * 0.235), 0.006, 0.024), "linen")
	north()
	box(Vector3(-0.014, -0.014, 0), Vector3(0.014, 0.014, 0.05), "iron")
	box(Vector3(-0.26, -0.34, 0), Vector3(0.26, -0.11, 0.025), "patch")
	hue = Color(1.35, 1.35, 1.45).clamp()
	for i in 7:
		var x := -0.21 + i * 0.07
		var bend: float = [0.5, -0.35, 0.25, -0.7, 0.4, -0.2, 0.12][i]
		var long: float = [0.6, 0.75, 0.7, 0.9, 0.85, 1.0, 1.05][i]
		var top := Transform3D(Basis(Vector3.BACK, -bend * 0.4), Vector3(x, -0.14, 0.028))
		xf = top
		box(Vector3(-0.021, -0.008, 0), Vector3(0.021, 0.012, 0.026), "iron")
		box(Vector3(-0.009, -0.085 * long, 0.002), Vector3(0.009, 0, 0.02), "iron")
		xf = top * Transform3D(Basis(Vector3.BACK, bend), Vector3(0, -0.08 * long, 0))
		box(Vector3(-0.007, -0.08 * long, 0.003), Vector3(0.007, 0.004, 0.017), "iron")
	hue = Color.WHITE
	north()


## One flat, round-edged pool of wax: its middle, how far it goes along x and z, its height and its turn.
func pool(x: float, z: float, wide: float, deep: float, high: float, turn := 0.0) -> void:
	xf = Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(wide, 1, deep)), Vector3(x, 0, z))
	turned(0, 0, [[0, 1.0], [high * 0.7, 0.96], [high, 0.82]], "wax", "wax", 9)


## Wax spilled round a candle in its holder on a table. The origin is the candle's foot. The table's edge is 0.14 in front of it, at +z,
## and one run goes over that edge.
func candle_wax() -> void:
	faces_up = true
	hue = Color(1.0, 0.95, 0.82)
	pool(0.0, 0.0, 0.115, 0.1, 0.007)
	pool(-0.075, 0.03, 0.07, 0.055, 0.0055, 0.4)
	pool(0.07, -0.05, 0.075, 0.05, 0.006, -0.5)
	pool(0.055, 0.075, 0.034, 0.07, 0.005, 0.1)
	# Down the holder.
	for q in [[0.3, 0.05], [2.1, 0.036], [3.7, 0.044], [5.2, 0.03]]:
		xf = Transform3D(Basis(Vector3.UP, q[0]), Vector3.ZERO)
		box(Vector3(-0.011, 0, 0.03), Vector3(0.011, q[1], 0.068), "wax")
	# Over the edge of the table.
	north()
	box(Vector3(0.028, -0.03, 0.12), Vector3(0.09, 0.006, 0.152), "wax")
	box(Vector3(0.034, -0.1, 0.138), Vector3(0.053, -0.02, 0.154), "wax")
	box(Vector3(0.066, -0.065, 0.138), Vector3(0.084, -0.02, 0.153), "wax")
	# Old spots further off.
	for q in [[-0.13, -0.06, 0.02], [0.17, 0.05, 0.024], [0.15, 0.1, 0.014], [-0.06, -0.15, 0.024], [-0.1, -0.2, 0.014], [0.0, -0.17, 0.013], [-0.13, 0.115, 0.018]]:
		pool(q[0], q[1], q[2], q[2] * 0.85, 0.007, q[0] * 9)
	faces_up = false
	hue = Color.WHITE
	north()
