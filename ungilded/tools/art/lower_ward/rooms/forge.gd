extends "kit.gd"
## Builds the Father's forge. Godot --headless --path . -s tools/art/lower_ward/rooms/forge.gd

func _initialize() -> void:
	start()
	forge_ground()
	for name in ["forge_floor", "forge_north", "forge_west", "forge_east", "forge_door", "forge_step", "handcart", "grindstone", "forge_shelves", "iron_bars", "iron_plates", "small_forge", "bellows", "anvil", "forge_bench", "tool_rack", "horseshoe_heap", "horseshoe", "strongbox", "strongbox_open", "key_on_nail", "notes_table", "quench_tub", "wall_lamp", "coal_bin", "iron_scrap", "lantern", "low_rack", "forge_hood", "wall_peg"]:
		save(name, Callable(self, name))
	quit()


const FORGE_W := 8.0
const FORGE_D := 7.0
## The lean-to roof: height at the north wall, rise and run. Cut open at 2.2 m.
const SLOPE := [1.42, 0.78, 0.5]
const FORGE_H := 2.2


func forge_floor() -> void:
	box(Vector3(0, -0.18, FORGE_D), Vector3(FORGE_W, 0, FORGE_D + 0.06), "damp_a")
	for x in [-0.06, FORGE_W]: box(Vector3(x, -0.18, 0), Vector3(x + 0.06, 0, FORGE_D), "damp_a")


## The flags, one sheet with a picture of its own: the worn ways, the burns and the wet are drawn where they belong.
func forge_ground() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + "forge_ground.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_forge_ground.res", ResourceSaver.FLAG_COMPRESS)
	var sheet_mesh := SurfaceTool.new()
	sheet_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in int(FORGE_W):
		for z in int(FORGE_D):
			for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				sheet_mesh.set_color(Color.WHITE)
				sheet_mesh.set_normal(Vector3.UP)
				sheet_mesh.set_uv(Vector2((x + c.x) / FORGE_W, (z + c.y) / FORGE_D))
				sheet_mesh.add_vertex(Vector3(x + c.x, 0, z + c.y))
	var mesh := sheet_mesh.commit()
	mesh.surface_set_material(0, material(ResourceLoader.load(OUT + "atlas_forge_ground.res", "", ResourceLoader.CACHE_MODE_REPLACE), "forge_ground.tres", false))
	mesh.surface_set_name(0, "solid")
	ResourceSaver.save(mesh, OUT + "forge_ground.res", ResourceSaver.FLAG_COMPRESS)


## The hanging lamp's sister: it stands on its foot, with a ring to carry it by.
func lantern() -> void:
	box(Vector3(-0.085, 0, -0.085), Vector3(0.085, 0.04, 0.085), "iron")
	box(Vector3(-0.055, 0.04, -0.055), Vector3(0.055, 0.21, 0.055), "glow", "", true)
	box(Vector3(-0.08, 0.21, -0.08), Vector3(0.08, 0.255, 0.08), "iron")
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		box(Vector3(c.x * 0.066 - 0.01, 0.03, c.y * 0.066 - 0.01), Vector3(c.x * 0.066 + 0.01, 0.22, c.y * 0.066 + 0.01), "iron")
	for s in [-1, 1]: box(Vector3(s * 0.05 - 0.008, 0.255, -0.008), Vector3(s * 0.05 + 0.008, 0.33, 0.008), "iron")
	box(Vector3(-0.058, 0.32, -0.008), Vector3(0.058, 0.336, 0.008), "iron")


## A low trestle rail, 0.95 along x and 0.86 high, for straps and horseshoes. Hooks at x -0.3, 0 and 0.3, y 0.8, z 0.05.
func low_rack() -> void:
	for x in [-0.44, 0.44]:
		for s in [-1, 1]:
			xf = Transform3D(Basis(Vector3.RIGHT, -s * 0.2), Vector3(x, 0, s * 0.17))
			box(Vector3(-0.03, 0, -0.025), Vector3(0.03, 0.86, 0.025), "beam")
	north()
	box(Vector3(-0.48, 0.8, -0.035), Vector3(0.48, 0.87, 0.035), "patch")
	box(Vector3(-0.44, 0.2, -0.02), Vector3(0.44, 0.25, 0.02), "beam")
	for x in [-0.3, 0.0, 0.3]: box(Vector3(x - 0.01, 0.78, 0.03), Vector3(x + 0.01, 0.8, 0.07), "iron")
	# Worn straps over the rail, and shoes on a rod under it.
	for p in [[-0.36, 0.5, 0.05], [-0.17, 0.36, 0.035], [0.14, 0.55, 0.045], [0.21, 0.42, 0.03]]:
		box(Vector3(p[0] - p[2] / 2, 0.875 - p[1], 0.036), Vector3(p[0] + p[2] / 2, 0.88, 0.046), "leather")
		box(Vector3(p[0] - p[2] / 2, 0.87, -0.045), Vector3(p[0] + p[2] / 2, 0.88, 0.046), "leather")
		box(Vector3(p[0] - p[2] / 2, 0.6, -0.046), Vector3(p[0] + p[2] / 2, 0.88, -0.036), "leather")
		box(Vector3(p[0] - p[2] / 2 - 0.008, 0.9 - p[1], 0.04), Vector3(p[0] + p[2] / 2 + 0.008, 0.93 - p[1], 0.054), "edge")
	for i in 5:
		xf = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.3 + i * 0.15, 0.17, 0.035))
		horseshoe()
	north()


## The worn step under the door. It stays when the door and its wall are out of the way.
func forge_step() -> void:
	box(Vector3(-0.55, 0, -0.3), Vector3(0.55, 0.035, 0.06), "damp_b")
	box(Vector3(-0.42, 0.035, -0.24), Vector3(0.42, 0.042, 0.0), "boards")


func forge_north() -> void:
	# Brick to the east, patched boards to the west: two old sheds made one.
	grime = 1.2
	wall(0, 3.4, SLOPE[0], "boards")
	wall(3.4, FORGE_W, SLOPE[0], "brick")
	grime = 0.0
	for x in [0.1, 1.7, 3.4, 7.9]: box(Vector3(x - 0.09, 0, 0), Vector3(x + 0.09, SLOPE[0], 0.1), "beam")
	patch(4.55, 1.08, 1.1, 0.22, 0.02)
	patch(4.65, 0.84, 0.95, 0.2, -0.05)
	patch(0.9, 0.4, 1.2, 0.22, -0.02)
	# Two courses that were laid again with other brick, and mortar gone to black.
	box(Vector3(5.5, 0.55, 0), Vector3(5.98, 0.95, 0.02), "brick_soot")
	box(Vector3(7.3, 0.2, 0), Vector3(7.75, 0.62, 0.02), "brick_a")
	var up := Vector3(0, SLOPE[1], SLOPE[2]).normalized()
	xf = Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), Vector3(0, SLOPE[0], 0))
	var length := Vector2(SLOPE[1], SLOPE[2]).length()
	wall(0, FORGE_W, length, "roof")
	for i in 11: box(Vector3(0.08 + i * 0.78, 0, 0), Vector3(0.19 + i * 0.78, length + rnd.randf_range(0.1, 0.28), 0.12), "beam")
	for p in [[1.3, 0.5, 0.9, 0.2, 0.05], [4.3, 0.35, 0.8, 0.22, -0.04], [6.6, 0.6, 1.0, 0.2, 0.03]]: patch(p[0], p[1], p[2], p[3], p[4], 0.012)
	north()
	box(Vector3(0, SLOPE[0] - 0.08, 0), Vector3(FORGE_W, SLOPE[0] + 0.06, 0.12), "beam")
	box(Vector3(0.1, FORGE_H - 0.17, SLOPE[2] + 0.02), Vector3(FORGE_W - 0.1, FORGE_H + 0.01, SLOPE[2] + 0.2), "beam", "dark")
	for x in [3.4, 5.3]:
		post(x, SLOPE[2] + 0.11, FORGE_H - 0.17, 0.16)
		box(Vector3(x - 0.12, 0, SLOPE[2] - 0.02), Vector3(x + 0.12, 0.1, SLOPE[2] + 0.24), "damp_a")
		for s in [-1, 1]:
			xf = Transform3D(Basis(Vector3.BACK, -s * 0.8), Vector3(x + s * 0.04, 1.62, SLOPE[2] + 0.11))
			box(Vector3(-0.045, 0, -0.045), Vector3(0.045, 0.6, 0.045), "beam")
		north()
	north()
	# Iron hooks for what waits to be mended.
	for i in 12:
		var x := 0.7 + i * 0.6
		box(Vector3(x - 0.012, FORGE_H - 0.24, SLOPE[2] + 0.1), Vector3(x + 0.012, FORGE_H - 0.17, SLOPE[2] + 0.125), "iron")


func forge_west() -> void:
	# The forge's own wall: brick black with smoke, patched with what there was.
	xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, FORGE_D))
	cut_end(0, FORGE_H, -1)
	grime = 1.0
	gable(FORGE_D, SLOPE, "brick_soot", [], false)
	grime = 0.0
	for r in [[0.3, 0.25, 1.1, 0.85, "brick_a"], [2.1, 1.3, 2.9, 1.8, "brick_b"], [1.3, 0.9, 1.75, 1.25, "brick_a"], [6.0, 0.2, 6.6, 0.6, "brick_b"]]:
		box(Vector3(r[0], r[1], 0), Vector3(r[2], r[3], 0.018), r[4])
	for p in [[1.2, 1.55, 1.1, 0.22, 0.03], [1.25, 1.8, 0.95, 0.2, -0.04]]: patch(p[0], p[1], p[2], p[3], p[4])
	# Smoke has blackened the wall round the hood.
	face(Vector3(3.6, FORGE_H, 0.02), Vector3(2.2, 0, 0), Vector3(0, -0.8, 0), Vector3.BACK, "sooty")
	box(Vector3(0, FORGE_H - 0.15, 0), Vector3(FORGE_D - SLOPE[2], FORGE_H, 0.1), "beam", "dark")
	for x in [0.09, 3.05]: box(Vector3(x - 0.09, 0, 0), Vector3(x + 0.09, FORGE_H, 0.1), "beam", "dark")
	north()


func forge_east() -> void:
	xf = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(FORGE_W, 0, 0))
	cut_end(FORGE_D, FORGE_H, 1)
	grime = 1.2
	gable(FORGE_D, SLOPE, "boards", [], true)
	grime = 0.0
	for x in [1.0, 3.5, FORGE_D - 0.09]: box(Vector3(x - 0.09, 0, 0), Vector3(x + 0.09, FORGE_H, 0.1), "beam", "dark")
	box(Vector3(SLOPE[2], FORGE_H - 0.15, 0), Vector3(FORGE_D, FORGE_H, 0.12), "beam", "dark")
	box(Vector3(0, 0, 0), Vector3(FORGE_D, 0.14, 0.05), "beam")
	for p in [[4.6, 0.75, 1.6, 0.24, 0.02], [4.7, 1.02, 1.3, 0.2, -0.03], [6.1, 1.5, 1.1, 0.22, 0.04]]: patch(p[0], p[1], p[2], p[3], p[4])
	north()


## A spoked wheel that stands on edge across x. The current transform puts its hub.
func cartwheel(radius: float) -> void:
	var held := xf
	for i in 14:
		xf = held * Transform3D(Basis(Vector3.RIGHT, TAU * i / 14), Vector3.ZERO)
		box(Vector3(-0.03, radius - 0.06, -radius * 0.235), Vector3(0.03, radius, radius * 0.235), "beam")
		box(Vector3(-0.032, radius - 0.004, -radius * 0.235), Vector3(0.032, radius + 0.008, radius * 0.235), "iron")
		if i % 2 == 0: box(Vector3(-0.016, 0.04, -0.018), Vector3(0.016, radius - 0.05, 0.018), "patch")
	xf = held
	box(Vector3(-0.07, -0.06, -0.06), Vector3(0.07, 0.06, 0.06), "beam")


## A handcart in for mending: one wheel on, the other corner propped on a block and the wheel against its side.
## 1.7 m along x with its shafts, 1.0 deep. The origin is the middle of its foot.
func handcart() -> void:
	xf = Transform3D(Basis(Vector3.BACK, -0.05), Vector3(0, 0.02, 0))
	box(Vector3(-0.6, 0.38, -0.36), Vector3(0.6, 0.43, 0.36), "floor_a")
	for z in [-0.36, 0.33]:
		box(Vector3(-0.6, 0.43, z), Vector3(0.6, 0.62, z + 0.03), "boards")
		box(Vector3(-0.62, 0.33, z), Vector3(1.05, 0.39, z + 0.05), "beam")
		for x in [-0.56, 0.0, 0.52]: box(Vector3(x, 0.36, z - 0.02 if z < 0 else z + 0.03), Vector3(x + 0.05, 0.68, z if z < 0 else z + 0.05), "beam")
	box(Vector3(-0.62, 0.43, -0.36), Vector3(-0.59, 0.62, 0.36), "boards")
	box(Vector3(-0.09, 0.3, -0.46), Vector3(-0.03, 0.36, 0.46), "iron")
	north()
	put(Vector3(-0.06, 0.34, -0.45), PI / 2); cartwheel(0.33)
	# The wheel that came off leans on the near side.
	xf = Transform3D(Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.UP, PI / 2), Vector3(-0.36, 0.32, 0.55)); cartwheel(0.33)
	north()
	box(Vector3(-0.02, 0, 0.12), Vector3(0.22, 0.2, 0.36), "beam", "patch")
	box(Vector3(0.0, 0.2, 0.14), Vector3(0.2, 0.33, 0.34), "patch")
	box(Vector3(0.86, 0, -0.3), Vector3(0.92, 0.33, -0.24), "beam")
	# Old iron on the bed of it.
	for i in 6:
		xf = Transform3D(Basis(Vector3.UP, rnd.randf_range(-0.5, 0.5)), Vector3(rnd.randf_range(-0.25, 0.25), 0.45 + i * 0.02, rnd.randf_range(-0.15, 0.15)))
		box(Vector3(-0.3, 0, -0.02), Vector3(0.3, 0.02, 0.02 + (i % 3) * 0.04), "edge" if i % 3 == 0 else "iron")
	north()


## A grindstone in its frame, over a water trough. 0.8 along x, 0.75 high. The origin is the middle of its foot.
func grindstone() -> void:
	for z in [-0.13, 0.13]:
		for s in [-1, 1]:
			xf = Transform3D(Basis(Vector3.BACK, s * 0.28), Vector3(s * 0.36, 0, z))
			box(Vector3(-0.03, 0, -0.025), Vector3(0.03, 0.56, 0.025), "beam")
		north()
		box(Vector3(-0.38, 0.4, z - 0.03), Vector3(0.38, 0.46, z + 0.03), "beam")
	box(Vector3(-0.22, 0.2, -0.09), Vector3(0.22, 0.32, 0.09), "boards", "water")
	xf = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.48, -0.05))
	turned(0, 0, [[0, 0.27], [0.1, 0.27]], "edge", "edge", 14)
	xf = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.48, 0.05))
	turned(0, 0, [[0, 0.27], [0.001, 0.27]], "edge", "edge", 14)
	north()
	box(Vector3(-0.015, 0.465, -0.24), Vector3(0.015, 0.495, 0.24), "iron")
	box(Vector3(-0.015, 0.33, 0.21), Vector3(0.015, 0.495, 0.24), "iron")
	box(Vector3(-0.02, 0.32, 0.21), Vector3(0.02, 0.36, 0.36), "patch")


## Three boards between two uprights, 1.5 m wide, 0.34 deep, 1.5 high. The back is z = 0. Tops at 0.42, 0.86 and 1.3.
func forge_shelves() -> void:
	for x in [-0.75, 0.0, 0.75]: box(Vector3(x - 0.035, 0, 0.0), Vector3(x + 0.035, 1.5, 0.07), "beam")
	for x in [-0.75, 0.75]: box(Vector3(x - 0.035, 0, 0.27), Vector3(x + 0.035, 1.5, 0.34), "beam")
	for y in [0.0, 0.38, 0.82, 1.26]: box(Vector3(-0.77, y, 0), Vector3(0.77, y + 0.04, 0.33), "patch" if y != 0.82 else "floor_a")


## Bars and rods of iron, tied, laid on two wall brackets. 1.6 m along x, the back is z = 0.
func iron_bars() -> void:
	for x in [-0.5, 0.5]:
		box(Vector3(x - 0.03, -0.16, 0), Vector3(x + 0.03, 0.12, 0.05), "beam")
		box(Vector3(x - 0.03, -0.04, 0), Vector3(x + 0.03, 0.0, 0.26), "beam")
	for i in 13:
		var l := rnd.randf_range(0.6, 0.82)
		var at := rnd.randf_range(-0.08, 0.08)
		var p := Vector3(at, (i % 3) * 0.032, 0.05 + (i / 3) * 0.042)
		box(p + Vector3(-l, 0, 0), p + Vector3(l, 0.026, 0.03), "edge" if i % 4 == 0 else "iron")


## Sheets of old plate, stacked against a wall. 0.8 wide.
func iron_plates() -> void:
	for i in 4:
		var w := rnd.randf_range(0.28, 0.4)
		xf = Transform3D(Basis(Vector3.RIGHT, -0.2 + i * 0.01) * Basis(Vector3.BACK, rnd.randf_range(-0.06, 0.06)), Vector3(rnd.randf_range(-0.12, 0.12), 0, 0.17 + i * 0.03))
		box(Vector3(-w, 0, -0.008), Vector3(w, rnd.randf_range(0.5, 0.85), 0.008), "iron" if i % 2 else "edge")
	north()


## The door in its frame, a piece of its own that stands against any wall. Its face looks to +z; the origin is the middle of its foot.
func forge_door() -> void:
	for s in [-1, 1]: box(Vector3(s * 0.51 - 0.06, 0, -0.02), Vector3(s * 0.51 + 0.06, 1.82, 0.12), "beam")
	box(Vector3(-0.57, 1.7, -0.02), Vector3(0.57, 1.82, 0.12), "beam")
	box(Vector3(-0.45, 0.02, 0), Vector3(0.45, 1.7, 0.05), "boards")
	for y in [0.3, 1.3]: box(Vector3(-0.42, y, 0.05), Vector3(0.36, y + 0.08, 0.065), "iron")
	box(Vector3(0.3, 0.82, 0.05), Vector3(0.35, 0.96, 0.09), "iron")


## A raised brick hearth with a hood. It faces +z here; turn it to stand against the west wall. The origin is the middle of its back.
func small_forge() -> void:
	grime = 0.5
	box(Vector3(-0.85, 0, 0), Vector3(0.85, 0.56, 0.95), "brick_a", "soot")
	grime = 0.0
	box(Vector3(-0.28, 0.0, 0.93), Vector3(0.28, 0.32, 0.956), "dark")
	for r in [[-0.85, 0.78, 0.85, 0.95], [-0.85, 0, -0.68, 0.95], [0.68, 0, 0.85, 0.95]]:
		box(Vector3(r[0], 0.56, r[1]), Vector3(r[2], 0.66, r[3]), "brick_b")
	sheet(Vector3(-0.6, 0.6, 0.12), Vector3(1.2, 0, 0), Vector3(0, 0, 0.6), "ember", true)
	for i in 22:
		var x := rnd.randf_range(-0.6, 0.6)
		var z := rnd.randf_range(0.1, 0.72)
		var s := rnd.randf_range(0.03, 0.07)
		var hot := absf(x) < 0.32 and z < 0.55
		box(Vector3(x - s, 0.58, z - s), Vector3(x + s, 0.6 + s * 1.5, z + s), "ember" if hot else "soot", "", hot)


## The back, black with soot, and the hood on two brick cheeks. It belongs to the wall, so the wall takes it along when it hides.
func forge_hood() -> void:
	box(Vector3(-0.85, 0.66, 0), Vector3(0.85, 1.4, 0.1), "sooty")
	for s in [-1, 1]: box(Vector3(s * 0.77 - 0.08, 0.66, 0.1), Vector3(s * 0.77 + 0.08, 1.35, 0.42), "brick_soot")
	hood(1.36, 0.95, 0.86, 1.95, 0.36, 0.42)
	box(Vector3(-0.36, 1.95, 0), Vector3(0.36, FORGE_H, 0.42), "brick_a", "dark")
	box(Vector3(-0.98, 1.31, 0), Vector3(0.98, 1.38, 0.9), "iron")


## A chimney hood that narrows from half width w0 and depth d0 at y0 to w1 and d1 at y1.
func hood(y0: float, w0: float, d0: float, y1: float, w1: float, d1: float) -> void:
	var rows := 5
	for i in rows:
		var a := float(i) / rows
		var b := float(i + 1) / rows
		var wa := lerpf(w0, w1, a); var wb := lerpf(w0, w1, b)
		var da := lerpf(d0, d1, a); var db := lerpf(d0, d1, b)
		var ya := lerpf(y0, y1, a); var yb := lerpf(y0, y1, b)
		var region := "brick_soot" if i == 0 else "brick_a"
		var v0 := (rows - 1 - i) * 8.0
		for part in ceili(wa * 2):
			var l := float(part) / ceili(wa * 2)
			var m := float(part + 1) / ceili(wa * 2)
			quad([Vector3(lerpf(-wb, wb, l), yb, db), Vector3(lerpf(-wb, wb, m), yb, db), Vector3(lerpf(-wa, wa, m), ya, da), Vector3(lerpf(-wa, wa, l), ya, da)],
				Vector3(0, d0 - d1, y1 - y0).normalized(), region, Vector2(0, v0), Vector2(64, v0 + 8), tint, false)
		for side in [-1, 1]:
			quad([Vector3(side * wb, yb, 0), Vector3(side * wb, yb, db), Vector3(side * wa, ya, da), Vector3(side * wa, ya, 0)],
				Vector3(side * (y1 - y0), w0 - w1, 0).normalized(), region, Vector2(0, v0), Vector2(da * 64, v0 + 8), tint, false)


## Coal in a boarded corner, 0.9 m wide, and iron scrap that leans on a wall. Origins at the middle of the foot, backs to -z.
func coal_bin() -> void:
	for x in [-0.45, 0.45]: box(Vector3(x - 0.03, 0, 0), Vector3(x + 0.03, 0.42, 0.62), "boards")
	box(Vector3(-0.45, 0, 0.58), Vector3(0.45, 0.34, 0.63), "boards")
	for i in 40:
		var z := rnd.randf_range(0.06, 0.54)
		var s := rnd.randf_range(0.04, 0.09)
		put(Vector3(rnd.randf_range(-0.36, 0.36), 0.18 + (0.6 - z) * 0.35, z), rnd.randf() * TAU)
		box(Vector3(-s, -s, -s), Vector3(s, s, s), "soot", "iron" if i % 3 == 0 else "")
	north()


func iron_scrap() -> void:
	for i in 7:
		var h := rnd.randf_range(0.7, 1.35)
		xf = Transform3D(Basis(Vector3.RIGHT, -0.2 - i * 0.012) * Basis(Vector3.BACK, rnd.randf_range(-0.12, 0.12)), Vector3(-0.45 + i * 0.14, 0, 0.3))
		box(Vector3(-0.018, 0, -0.012), Vector3(0.018 + (i % 3) * 0.012, h, 0.012), "edge" if i % 3 == 1 else "iron")
	north()


## 1.1 m long, nozzle to +x. The origin is the middle of its foot.
func bellows() -> void:
	for x in [-0.35, 0.3]:
		for z in [-0.2, 0.2]: box(Vector3(x - 0.03, 0, z - 0.03), Vector3(x + 0.03, 0.44, z + 0.03), "beam")
	box(Vector3(-0.42, 0.4, -0.24), Vector3(0.36, 0.45, 0.24), "patch")
	for i in 4: box(Vector3(-0.38 + i * 0.012, 0.45 + i * 0.05, -0.21 + i * 0.006), Vector3(0.3 - i * 0.05, 0.495 + i * 0.05, 0.21 - i * 0.006), "leather")
	box(Vector3(-0.42, 0.65, -0.24), Vector3(0.22, 0.7, 0.24), "patch")
	box(Vector3(0.3, 0.44, -0.05), Vector3(0.68, 0.53, 0.05), "iron")
	box(Vector3(-0.66, 0.67, -0.03), Vector3(-0.4, 0.71, 0.03), "beam")


## On a sawn trunk, bare: the hot iron and tongs are drawn with the Father. The face is 0.52 m high, 0.42 long and 0.26 wide.
## The origin is the middle of the face; the horn points to +z, away from the smith.
func anvil() -> void:
	turned(0, 0, [[0, 0.24], [0.28, 0.21]], "beam", "patch", 10)
	turned(0, 0, [[0.05, 0.246], [0.09, 0.243]], "iron", "dark", 10)
	box(Vector3(-0.12, 0.28, -0.16), Vector3(0.12, 0.33, 0.16), "iron")
	box(Vector3(-0.07, 0.33, -0.1), Vector3(0.07, 0.41, 0.1), "iron")
	box(Vector3(-0.13, 0.41, -0.21), Vector3(0.13, 0.52, 0.21), "iron", "edge")
	box(Vector3(-0.08, 0.43, 0.21), Vector3(0.08, 0.51, 0.31), "iron", "edge")
	box(Vector3(-0.04, 0.46, 0.31), Vector3(0.04, 0.51, 0.4), "iron", "edge")


## 1.7 m along z. The Father stands on its east side and faces west.
func forge_bench() -> void:
	for x in [-0.24, 0.24]:
		for z in [-0.75, 0.75]: box(Vector3(x - 0.05, 0, z - 0.05), Vector3(x + 0.05, 0.5, z + 0.05), "beam")
	box(Vector3(-0.22, 0.14, -0.78), Vector3(0.22, 0.18, 0.78), "boards")
	box(Vector3(-0.32, 0.5, -0.86), Vector3(0.32, 0.57, 0.86), "beam", "floor_a")
	# A blade on the bench, a hammer, tongs, and a vice at the north end.
	box(Vector3(-0.02, 0.57, -0.42), Vector3(0.05, 0.585, 0.08), "edge")
	box(Vector3(-0.01, 0.57, 0.08), Vector3(0.04, 0.585, 0.2), "iron")
	box(Vector3(-0.2, 0.57, -0.6), Vector3(-0.17, 0.6, -0.3), "patch")
	box(Vector3(-0.25, 0.57, -0.66), Vector3(-0.12, 0.65, -0.58), "iron")
	for s in [-1, 1]: box(Vector3(-0.2 + s * 0.025 - 0.01, 0.57, -0.1), Vector3(-0.2 + s * 0.025 + 0.01, 0.585, 0.35), "iron")
	box(Vector3(0.1, 0.57, -0.72), Vector3(0.24, 0.74, -0.66), "iron")
	box(Vector3(0.1, 0.57, -0.62), Vector3(0.24, 0.74, -0.56), "iron")


## Tongs, hammers and files on a rail, 1.4 m along x, on the wall behind it.
func tool_rack() -> void:
	box(Vector3(-0.7, 1.14, 0), Vector3(0.7, 1.22, 0.05), "patch")
	for i in 7:
		var x := -0.6 + i * 0.2
		var long := [0.44, 0.36, 0.5, 0.32, 0.46, 0.38, 0.42][i] as float
		if i % 3 == 0:
			box(Vector3(x - 0.015, 1.14 - long, 0.05), Vector3(x + 0.015, 1.16, 0.075), "patch")
			box(Vector3(x - 0.07, 1.14 - long - 0.02, 0.04), Vector3(x + 0.07, 1.14 - long + 0.06, 0.1), "iron")
		else:
			for s in [-1, 1]: box(Vector3(x + s * 0.025 - 0.01, 1.14 - long, 0.05), Vector3(x + s * 0.025 + 0.01, 1.18, 0.07), "edge" if i % 2 else "iron")


func horseshoe() -> void:
	for i in 7:
		var a := lerpf(-0.6, PI + 0.6, i / 6.0)
		var p := Vector3(cos(a) * 0.07, 0, sin(a) * 0.08)
		var held := xf
		xf = xf * Transform3D(Basis(Vector3.UP, -a), p)
		box(Vector3(-0.014, 0, -0.026), Vector3(0.014, 0.015, 0.026), "edge" if i % 2 else "iron")
		xf = held


func horseshoe_heap() -> void:
	box(Vector3(-0.34, 0, -0.24), Vector3(0.34, 0.05, 0.24), "boards")
	for s in [-1, 1]:
		box(Vector3(-0.34, 0, s * 0.24 - 0.02), Vector3(0.34, 0.2, s * 0.24 + 0.02), "boards")
		box(Vector3(s * 0.34 - 0.02, 0, -0.26), Vector3(s * 0.34 + 0.02, 0.2, 0.26), "boards")
	for i in 26:
		var r := sqrt(rnd.randf())
		var a := rnd.randf() * TAU
		xf = Transform3D(Basis(Vector3.UP, rnd.randf() * TAU) * Basis(Vector3.RIGHT, rnd.randf_range(-0.5, 0.5)),
			Vector3(cos(a) * r * 0.24, 0.1 + (1 - r) * 0.2 * rnd.randf(), sin(a) * r * 0.15))
		horseshoe()
	north()


func strongbox() -> void:
	box(Vector3(-0.35, 0, -0.225), Vector3(0.35, 0.33, 0.225), "beam")
	box(Vector3(-0.36, 0.33, -0.235), Vector3(0.36, 0.45, 0.235), "beam")
	for x in [-0.32, 0, 0.32]: box(Vector3(x - 0.035, -0.0, -0.24), Vector3(x + 0.035, 0.462, 0.245), "iron")
	for y in [0.0, 0.29, 0.4]: box(Vector3(-0.365, y, -0.238), Vector3(0.365, y + 0.045, 0.24), "iron")
	box(Vector3(-0.07, 0.2, 0.245), Vector3(0.07, 0.34, 0.265), "edge")
	box(Vector3(-0.012, 0.24, 0.265), Vector3(0.012, 0.3, 0.268), "dark")


## The same chest with its lid up against the wall behind it. Empty.
func strongbox_open() -> void:
	for r in [[-0.35, -0.225, 0.35, -0.195], [-0.35, 0.195, 0.35, 0.225], [-0.35, -0.195, -0.32, 0.195], [0.32, -0.195, 0.35, 0.195]]:
		box(Vector3(r[0], 0, r[1]), Vector3(r[2], 0.33, r[3]), "beam")
	box(Vector3(-0.32, 0.03, -0.195), Vector3(0.32, 0.05, 0.195), "wool")
	for x in [-0.32, 0, 0.32]:
		box(Vector3(x - 0.035, 0, 0.22), Vector3(x + 0.035, 0.335, 0.245), "iron")
	for y in [0.0, 0.29]: box(Vector3(-0.365, y, 0.2), Vector3(0.365, y + 0.045, 0.24), "iron")
	for s in [-1, 1]:
		for y in [0.0, 0.29]: box(Vector3(s * 0.355 - 0.01, y, -0.238), Vector3(s * 0.355 + 0.01, y + 0.045, 0.24), "iron")
	box(Vector3(-0.07, 0.2, 0.245), Vector3(0.07, 0.3, 0.265), "edge")
	xf = Transform3D(Basis(Vector3.RIGHT, -1.75), Vector3(0, 0.34, -0.225))
	box(Vector3(-0.36, 0, 0), Vector3(0.36, 0.12, 0.47), "beam")
	for x in [-0.32, 0, 0.32]: box(Vector3(x - 0.035, -0.005, -0.005), Vector3(x + 0.035, 0.13, 0.48), "iron")
	north()


## The nail is at the origin. The key hangs below it and faces +z.
func key_on_nail() -> void:
	box(Vector3(-0.16, -0.36, 0), Vector3(0.16, 0.1, 0.022), "patch")
	box(Vector3(-0.012, -0.012, 0.02), Vector3(0.012, 0.012, 0.06), "edge")
	for r in [[-0.05, -0.11, -0.03, -0.01], [0.03, -0.11, 0.05, -0.01], [-0.05, -0.02, 0.05, 0.0], [-0.05, -0.12, 0.05, -0.1], [-0.012, -0.27, 0.012, -0.12], [0.012, -0.27, 0.05, -0.245], [0.012, -0.225, 0.04, -0.2]]:
		box(Vector3(r[0], r[1], 0.035), Vector3(r[2], r[3], 0.055), "edge")


func notes_table() -> void:
	for x in [-0.4, 0.4]:
		for z in [-0.22, 0.22]: box(Vector3(x - 0.035, 0, z - 0.035), Vector3(x + 0.035, 0.46, z + 0.035), "beam")
	box(Vector3(-0.48, 0.46, -0.3), Vector3(0.48, 0.52, 0.3), "beam", "floor_a")
	put(Vector3(-0.12, 0.522, 0.02), 0.2)
	sheet(Vector3(-0.13, 0.002, -0.1), Vector3(0.26, 0, 0), Vector3(0, 0, 0.22), "paper")
	put(Vector3(0.16, 0.522, -0.06), -0.35)
	sheet(Vector3(-0.1, 0.005, -0.1), Vector3(0.2, 0, 0), Vector3(0, 0, 0.2), "paper")
	north()


func quench_tub() -> void:
	turned(0, 0, [[0, 0.23], [0.2, 0.26], [0.42, 0.25]], "boards", "water", 11)
	for y in [0.08, 0.32]: turned(0, 0, [[y, 0.258], [y + 0.04, 0.264]], "iron", "water", 11)
	turned(0, 0, [[0.41, 0.262], [0.43, 0.255]], "patch", "water", 11)


## A caged lamp that hangs from the origin on a hook.
func wall_lamp() -> void:
	box(Vector3(-0.012, -0.3, -0.012), Vector3(0.012, 0, 0.012), "iron")
	box(Vector3(-0.08, -0.35, -0.08), Vector3(0.08, -0.3, 0.08), "iron")
	box(Vector3(-0.055, -0.52, -0.055), Vector3(0.055, -0.35, 0.055), "glow", "", true)
	box(Vector3(-0.08, -0.56, -0.08), Vector3(0.08, -0.52, 0.08), "iron")
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		box(Vector3(c.x * 0.066 - 0.01, -0.53, c.y * 0.066 - 0.01), Vector3(c.x * 0.066 + 0.01, -0.34, c.y * 0.066 + 0.01), "iron")


## A wooden peg driven into a wall. It sticks out along +z; what hangs on it shares its origin.
func wall_peg() -> void:
	box(Vector3(-0.045, -0.05, -0.02), Vector3(0.045, 0.06, 0.012), "patch")
	box(Vector3(-0.014, -0.014, 0.012), Vector3(0.014, 0.014, 0.1), "beam")
	box(Vector3(-0.018, -0.018, 0.1), Vector3(0.018, 0.026, 0.115), "beam")
