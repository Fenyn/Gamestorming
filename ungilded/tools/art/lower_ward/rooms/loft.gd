extends "kit.gd"
## Builds the Player's loft into assets/models/scenery/ward/.
##   python tools/art/lower_ward/rooms/draw_atlas.py
##   Godot --headless --path . -s tools/art/lower_ward/rooms/loft.gd
## The room runs from x 0 east and z 0 south, in metres, floor at 0. Each wall is a model of its own, so the one before the camera can go.

const W := 6.0
const D := 5.0
## The roof comes down to KNEE at the north wall and is cut open ROOF in and RISE up. It is steeper than the camera
## looks down, so its underside shows and it hides no floor.
const KNEE := 0.6
const ROOF := 1.03
const RISE := 1.6
const TOP := KNEE + RISE
## The hatch takes this tile. The Player comes up on the tile west of it.
const HATCH := Vector2i(5, 3)
## The window in the west wall: middle z, sill, width, height.
const WINDOW := [3.35, 0.72, 0.9, 0.72]


func _initialize() -> void:
	start()
	for name in ["loft_floor", "loft_ladder", "loft_north", "loft_west", "loft_east", "loft_hatch_lid", "loft_bed", "loft_box", "loft_stool",
			"loft_boards", "loft_table", "loft_cord", "loft_planks", "loft_ties", "leak_bucket", "barrel", "crate_a", "crate_b", "crate_c"]:
		save(name, Callable(self, name))
	view()
	quit()


## What the window looks at: house K across the alley, drawn by the pane's own shader.
func view() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "neighbour.png"))
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "neighbour.res", ResourceSaver.FLAG_COMPRESS)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/ward_window.gdshader")
	m.set_shader_parameter("neighbour", load(OUT + "neighbour.res"))
	# Written out in full: a headless save turns untouched defaults into null.
	for v in [["wall_depth", 3.0], ["smoke_depth", 1.1], ["picture", Vector2(6, 6)], ["corner", Vector2(-0.6, 0.62)], ["smoke_colour", Color("4a4447")], ["smoke", 0.5], ["drift", Vector2(0.11, 0.2)], ["brightness", 0.75]]:
		m.set_shader_parameter(v[0], v[1])
	ResourceSaver.save(m, OUT + "loft_view.tres")
	var q := QuadMesh.new()
	q.size = Vector2(WINDOW[2], WINDOW[3])
	q.material = load(OUT + "loft_view.tres")
	ResourceSaver.save(q, OUT + "loft_view.res")


func crate_a() -> void: crate(0.62, 0.42, 0.48)
func crate_b() -> void: crate(0.44, 0.32, 0.38)
func crate_c() -> void: crate(0.9, 0.36, 0.46, false)


func loft_floor() -> void:
	for x in int(W):
		for z in int(D):
			if Vector2i(x, z) == HATCH: continue
			tint = rnd.randf_range(0.8, 1.0)
			face(Vector3(x, 0, z), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3.UP, "floor_b" if (x + z * 3) % 7 == 0 else "floor_a")
	tint = 0.9
	face(Vector3(3.45, 0.004, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3.UP, "floor_wet")
	tint = 1.0
	# Boards of other wood let into the old floor.
	for b in [[1.5, 2.5, 1.35, 0.24], [3.1, 1.76, 0.8, 0.24], [2.6, 3.51, 1.1, 0.24], [0.9, 3.75, 0.9, 0.24]]:
		box(Vector3(b[0], 0, b[1]), Vector3(b[0] + b[2], 0.012, b[1] + b[3]), "floor_b")
	box(Vector3(0, -0.18, D), Vector3(W, 0, D + 0.06), "beam")
	for x in [-0.06, W]: box(Vector3(x, -0.18, 0), Vector3(x + 0.06, 0, D), "beam")
	hatch()


func hatch() -> void:
	var x0 := HATCH.x + 0.06
	var z0 := HATCH.y + 0.06
	var x1 := HATCH.x + 0.86
	var z1 := HATCH.y + 0.94
	for r in [[HATCH.x, HATCH.y, HATCH.x + 1.0, z0], [HATCH.x, z1, HATCH.x + 1.0, HATCH.y + 1.0], [HATCH.x, z0, x0, z1], [x1, z0, HATCH.x + 1.0, z1]]:
		box(Vector3(r[0], -0.16, r[1]), Vector3(r[2], 0.03, r[3]), "beam")
	face(Vector3(x0, -0.1, z0), Vector3(x1 - x0, 0, 0), Vector3(0, -0.62, 0), Vector3.BACK, "boards")
	face(Vector3(x0, -0.1, z1), Vector3(0, 0, z0 - z1), Vector3(0, -0.62, 0), Vector3.RIGHT, "boards")
	face(Vector3(x1, -0.1, z0), Vector3(0, 0, z1 - z0), Vector3(0, -0.62, 0), Vector3.LEFT, "boards")
	# Black outside, for when the east wall is out of the way.
	box(Vector3(x1 + 0.01, -0.74, z0 - 0.05), Vector3(HATCH.x + 1.0, -0.16, z1 + 0.05), "dark")
	box(Vector3(x0 - 0.05, -0.74, z1 + 0.01), Vector3(HATCH.x + 1.0, -0.16, z1 + 0.05), "dark")
	face(Vector3(x0, -0.72, z0), Vector3(x1 - x0, 0, 0), Vector3(0, 0, z1 - z0), Vector3.UP, "floor_a")


## The ladder in the hatch, against its north edge. A model of its own, so that the key cue can light it.
func loft_ladder() -> void:
	var x0 := HATCH.x + 0.06
	var z0 := HATCH.y + 0.06
	var x1 := HATCH.x + 0.86
	for x in [x0 + 0.17, x1 - 0.17]:
		box(Vector3(x - 0.03, -0.72, z0 + 0.03), Vector3(x + 0.03, 0.62, z0 + 0.09), "patch")
	for i in 5:
		box(Vector3(x0 + 0.17, -0.6 + i * 0.25, z0 + 0.04), Vector3(x1 - 0.17, -0.555 + i * 0.25, z0 + 0.08), "patch")


func loft_hatch_lid() -> void:
	# Leans against the wall behind it. The origin is the middle of its foot; its face looks to +z.
	xf = Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3.ZERO)
	box(Vector3(-0.42, 0, -0.02), Vector3(0.42, 0.82, 0.02), "boards")
	for y in [0.12, 0.6]: box(Vector3(-0.36, y, 0.02), Vector3(0.36, y + 0.09, 0.05), "beam")
	box(Vector3(-0.06, 0.38, 0.02), Vector3(0.06, 0.41, 0.05), "iron")


func roof() -> void:
	# Along x east, up the slope and out of it into the room.
	var up := Vector3(0, RISE, ROOF).normalized()
	xf = Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), Vector3(0, KNEE, 0))


func loft_north() -> void:
	grime = 0.7
	wall(0, W, KNEE, "plaster")
	grime = 0.0
	box(Vector3(0, 0, 0), Vector3(W, 0.12, 0.05), "beam")
	patch(3.3, 0.34, 0.9, 0.2, 0.03)
	roof()
	var up := Vector2(ROOF, RISE).length()
	wall(0, W, up, "roof", [[2.86, 3.68, 0.6, 1.42]])
	# The skylight: brown with soot, one light stopped with a board.
	sheet(Vector3(2.86, 1.42, -0.08), Vector3(0.82, 0, 0), Vector3(0, -0.82, 0), "pane_soot", true)
	for x in [2.86, 3.27, 3.68]: box(Vector3(x - 0.045, 0.56, -0.1), Vector3(x + 0.045, 1.46, 0.05 if x != 3.27 else -0.04), "beam")
	for y in [0.58, 1.44]: box(Vector3(2.8, y - 0.05, -0.1), Vector3(3.74, y + 0.05, 0.05), "beam")
	tint = 0.1
	face(Vector3(2.8, 1.5, -0.245), Vector3(0.94, 0, 0), Vector3(0, -0.96, 0), Vector3.FORWARD, "dark", true)
	tint = 1.0
	face(Vector3(3.74, 1.35, 0.012), Vector3(0.5, 0, 0), Vector3(0, -1, 0), Vector3.BACK, "roof_wet", false, Vector2(14, 0))
	for x in [0.07, 0.95, 1.7, 2.7, 3.86, 5.05, W - 0.07]: box(Vector3(x - 0.055, 0, 0), Vector3(x + 0.055, up + rnd.randf_range(0.12, 0.3), 0.12), "beam")
	# Mended again and again: boards over boards, and a sheet of old canvas nailed over the worst of it.
	for p in [[0.52, 0.5, 0.86, 0.2, 0.05], [0.5, 1.2, 0.8, 0.22, -0.04], [1.32, 0.86, 0.7, 0.18, 0.03], [4.46, 1.5, 0.95, 0.2, 0.07], [4.56, 0.9, 0.8, 0.18, -0.09],
			[5.5, 0.62, 0.84, 0.2, 0.05], [5.52, 0.9, 0.78, 0.22, -0.03], [3.3, 0.3, 0.98, 0.2, 0.02]]:
		patch(p[0], p[1], p[2], p[3], p[4], 0.012)
	face(Vector3(5.12, 1.72, 0.03), Vector3(0.78, 0.03, 0), Vector3(0.02, -0.62, 0), Vector3.BACK, "canvas")
	for x in [5.14, 5.5, 5.88]: box(Vector3(x - 0.014, 1.68, 0.03), Vector3(x + 0.014, 1.71, 0.045), "iron")
	north()
	box(Vector3(0, KNEE - 0.08, 0), Vector3(W, KNEE + 0.05, 0.13), "beam")
	chimney()


func chimney() -> void:
	# The tavern's flue on its way to the roof. It warms the bed on its west side.
	stack(1.8, 2.6, 0.0, 1.58, 0.64, "brick")
	stack(1.74, 2.66, 0.0, 0.16, 0.7, "brick_a")
	stack(1.76, 2.64, 1.02, 1.1, 0.68, "brick_b")
	for i in 3: box(Vector3(1.86 + i * 0.22, 0.62 - i * 0.08, 0.63), Vector3(2.04 + i * 0.22, 0.69 - i * 0.08, 0.652), "soot")
	box(Vector3(2.18, 0.72, 0.62), Vector3(2.44, 0.8, 0.66), "wool")


## Brickwork d deep from y0 to y1 that ends where it meets the slope.
func stack(x0: float, x1: float, y0: float, y1: float, d: float, region: String) -> void:
	face(Vector3(x0, y1, d), Vector3(x1 - x0, 0, 0), Vector3(0, y0 - y1, 0), Vector3.BACK, region)
	var n := 16
	for i in n:
		var z := d * i / n
		var top := minf(y1, KNEE + z * RISE / ROOF)
		if top <= y0: continue
		var at := Vector2(z, y1 - top) * PPM
		face(Vector3(x0, top, z), Vector3(0, 0, d / n), Vector3(0, y0 - top, 0), Vector3.LEFT, region, false, at)
		face(Vector3(x1, top, z + d / n), Vector3(0, 0, -d / n), Vector3(0, y0 - top, 0), Vector3.RIGHT, region, false, at)
		if y1 < 1.2: face(Vector3(x0, top, z), Vector3(x1 - x0, 0, 0), Vector3(0, 0, d / n), Vector3.UP, region)


func loft_west() -> void:
	xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, D))
	cut_end(0, TOP, -1)
	var a: float = D - WINDOW[0] - WINDOW[2] / 2
	var b: float = a + WINDOW[2]
	var y0: float = WINDOW[1]
	var y1: float = y0 + WINDOW[3]
	grime = 0.9
	gable(D, [KNEE, RISE, ROOF], "boards", [[a, b, y0, y1]], false)
	grime = 0.0
	for x in [a - 0.05, b + 0.05]: box(Vector3(x - 0.05, y0 - 0.02, -0.2), Vector3(x + 0.05, y1 + 0.02, 0.05), "beam")
	box(Vector3(a - 0.14, y0 - 0.09, -0.2), Vector3(b + 0.14, y0, 0.14), "patch")
	box(Vector3(a - 0.14, y1, -0.2), Vector3(b + 0.14, y1 + 0.1, 0.06), "beam")
	# The bars, and one light stopped with a rag.
	box(Vector3((a + b) / 2 - 0.02, y0, -0.15), Vector3((a + b) / 2 + 0.02, y1, -0.11), "beam")
	box(Vector3(a, (y0 + y1) / 2 - 0.015, -0.15), Vector3(b, (y0 + y1) / 2 + 0.015, -0.11), "beam")
	box(Vector3(a, y0, -0.15), Vector3((a + b) / 2, (y0 + y1) / 2, -0.08), "wool")
	# A shutter that hangs from its upper hinge.
	xf = xf * Transform3D(Basis(Vector3.BACK, -0.09), Vector3(a - 0.1, y1, 0.05))
	box(Vector3(-0.42, -0.74, 0), Vector3(0, 0, 0.03), "boards")
	for y in [-0.14, -0.64]: box(Vector3(-0.4, y, 0.03), Vector3(0.02, y + 0.06, 0.045), "beam")
	xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, D))
	for x in [0.08, 2.5, D - ROOF]: box(Vector3(x - 0.08, 0, 0), Vector3(x + 0.08, TOP, 0.1), "beam", "dark")
	box(Vector3(0, TOP - 0.15, 0), Vector3(D - ROOF, TOP, 0.12), "beam", "dark")
	box(Vector3(0, 0, 0), Vector3(D, 0.12, 0.05), "beam")
	for p in [[3.2, 0.42, 1.2, 0.22, 0.04], [3.15, 0.7, 1.05, 0.2, -0.03], [0.7, 0.35, 1.0, 0.2, 0.02], [3.0, 1.72, 0.8, 0.2, 0.05]]: patch(p[0], p[1], p[2], p[3], p[4])
	xf = Transform3D.IDENTITY


func loft_east() -> void:
	xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(W, 0, 0))
	cut_end(D, TOP, 1)
	grime = 0.9
	gable(D, [KNEE, RISE, ROOF], "boards", [], true)
	grime = 0.0
	for x in [ROOF, 2.75, D - 0.08]: box(Vector3(x - 0.08, 0, 0), Vector3(x + 0.08, TOP, 0.1), "beam", "dark")
	box(Vector3(ROOF, TOP - 0.15, 0), Vector3(D, TOP, 0.12), "beam", "dark")
	box(Vector3(0, 0, 0), Vector3(3.0, 0.12, 0.05), "beam")
	for p in [[1.85, 1.5, 1.2, 0.2, 0.05], [1.9, 1.24, 1.1, 0.22, -0.03], [4.0, 1.7, 1.0, 0.2, -0.04], [4.3, 0.5, 0.9, 0.22, 0.03]]: patch(p[0], p[1], p[2], p[3], p[4])
	xf = Transform3D.IDENTITY


## Two posts under the roof's cut edge, with braces. They stand back by the slope, so nobody walks behind them. Things hang from the hooks.
func loft_ties() -> void:
	for x in [2.74, 4.9]:
		post(x, ROOF - 0.12, TOP - 0.15, 0.13)
		box(Vector3(x - 0.1, 0, ROOF - 0.22), Vector3(x + 0.1, 0.07, ROOF - 0.04), "beam")
		for s in [-1, 1]:
			xf = Transform3D(Basis(Vector3.BACK, -s * 0.8), Vector3(x + s * 0.03, 1.62, ROOF - 0.12))
			box(Vector3(-0.04, 0, -0.04), Vector3(0.04, 0.62, 0.04), "beam")
		xf = Transform3D.IDENTITY
	box(Vector3(0, TOP - 0.15, ROOF - 0.19), Vector3(W, TOP + 0.01, ROOF + 0.02), "beam", "dark")
	for x in [0.5, 1.2, 3.5, 5.3]: box(Vector3(x - 0.012, TOP - 0.22, ROOF - 0.06), Vector3(x + 0.012, TOP - 0.15, ROOF - 0.035), "iron")


## An old door laid on two sawn barrels, 0.95 by 0.55 and 0.42 high.
func loft_table() -> void:
	for x in [-0.26, 0.26]:
		turned(x, 0, [[0, 0.17], [0.18, 0.2], [0.37, 0.18]], "stave", "barrel_top", 11)
		for y in [0.06, 0.28]: turned(x, 0, [[y, 0.196], [y + 0.035, 0.199]], "iron", "barrel_top", 11)
	box(Vector3(-0.48, 0.37, -0.27), Vector3(0.48, 0.42, 0.27), "patch", "floor_b")
	for x in [-0.34, 0.3]: box(Vector3(x, 0.42, -0.24), Vector3(x + 0.06, 0.428, 0.2), "iron")


## The rope from wall to wall, at z 0. The household cord with its washing hangs at x 3.3 to 4.8.
func loft_cord() -> void:
	for part in [[0.0, 2.06, 3.32, 1.92], [4.82, 1.92, W, 2.02]]:
		var a := Vector3(part[0], part[1], 0)
		var b := Vector3(part[2], part[3], 0)
		xf = Transform3D(Basis(Vector3.BACK, (b - a).angle_to(Vector3.RIGHT) * signf(b.y - a.y)), a)
		box(Vector3(0, -0.007, -0.007), Vector3(a.distance_to(b), 0.007, 0.007), "linen")
	xf = Transform3D.IDENTITY


## Three odd boards that lean on the wall behind them. 0.7 wide, 1.5 high.
func loft_planks() -> void:
	for i in 3:
		xf = Transform3D(Basis(Vector3.RIGHT, -0.16) * Basis(Vector3.BACK, [-0.06, 0.03, 0.1][i]), Vector3(-0.22 + i * 0.2, 0, 0.24 + i * 0.03))
		box(Vector3(-0.09, 0, -0.015), Vector3(0.09, [1.5, 1.25, 1.38][i], 0.015), ["beam", "patch", "floor_a"][i])
	xf = Transform3D.IDENTITY


## Head to the north. 0.8 wide, 1.5 long: the Player is 1.2 m tall. The origin is the middle of its foot.
func loft_bed() -> void:
	for x in [-0.4, 0.4]:
		box(Vector3(x - 0.03, 0, -0.76), Vector3(x + 0.03, 0.34, -0.7), "beam")
		box(Vector3(x - 0.03, 0, 0.7), Vector3(x + 0.03, 0.28, 0.76), "beam")
		box(Vector3(x - 0.02, 0.1, -0.74), Vector3(x + 0.02, 0.21, 0.74), "patch" if x > 0 else "beam")
	box(Vector3(-0.4, 0.1, 0.7), Vector3(0.4, 0.21, 0.74), "beam")
	box(Vector3(-0.4, 0.1, -0.76), Vector3(0.4, 0.42, -0.72), "boards")
	box(Vector3(-0.37, 0.12, -0.71), Vector3(0.37, 0.27, 0.69), "straw")
	box(Vector3(-0.24, 0.27, -0.68), Vector3(0.24, 0.35, -0.42), "linen")
	# The blanket: over the top and down the open side, with one corner turned back.
	face(Vector3(-0.38, 0.295, -0.3), Vector3(0.78, 0, 0), Vector3(0, 0, 0.98), Vector3.UP, "blanket")
	face(Vector3(0.4, 0.295, -0.3), Vector3(0, 0, 0.98), Vector3(0, -0.2, 0), Vector3.RIGHT, "blanket", false, Vector2(0, 12))
	face(Vector3(-0.38, 0.295, 0.68), Vector3(0.78, 0, 0), Vector3(0, -0.13, 0), Vector3.BACK, "blanket", false, Vector2(0, 30))
	box(Vector3(-0.38, 0.29, -0.36), Vector3(0.4, 0.33, -0.22), "linen")


## The Player's own box, with its lock. The front is +z.
func loft_box() -> void:
	box(Vector3(-0.34, 0, -0.22), Vector3(0.34, 0.3, 0.22), "floor_b")
	box(Vector3(-0.36, 0.3, -0.24), Vector3(0.36, 0.37, 0.24), "beam", "patch")
	for x in [-0.3, 0.3]: box(Vector3(x - 0.03, 0, 0.22), Vector3(x + 0.03, 0.3, 0.24), "iron")
	box(Vector3(-0.05, 0.2, 0.22), Vector3(0.05, 0.31, 0.25), "edge")


func loft_stool() -> void:
	for a in 3:
		var d := Vector3(cos(a * TAU / 3), 0, sin(a * TAU / 3)) * 0.12
		box(d + Vector3(-0.025, 0, -0.025), d + Vector3(0.025, 0.27, 0.025), "beam")
	turned(0, 0, [[0.27, 0.18], [0.32, 0.18]], "beam", "patch", 9)


## Spare boards for the roof, stacked flat, 1.9 m along x.
func loft_boards() -> void:
	for i in 7:
		var x := rnd.randf_range(-0.12, 0.12)
		var z := (i % 2) * 0.2 - 0.2 + rnd.randf_range(-0.02, 0.02)
		var y := (i / 2) * 0.045
		var l := rnd.randf_range(0.75, 0.95)
		box(Vector3(x - l, y, z), Vector3(x + l, y + 0.04, z + 0.19), ["patch", "beam", "floor_a"][i % 3])
