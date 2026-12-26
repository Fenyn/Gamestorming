extends "res://tools/art/scenery/build_scenery.gd"
## Builds the rock mouth of the beast den.
##   Godot --headless --path . -s tools/art/outer/build_den.gd

var place := Transform3D.IDENTITY
## On while the floor is laid: a corner is darker the further in it lies.
var sinks := false


func _initialize() -> void:
	save("den_mouth", mouth)
	shadow_in("den_mouth")
	save("den_crag", func(): stone(Vector3.ZERO, Vector3(0.95, 1.1, 0.8), 0.0, 311))
	quit()


## Every rock is built round the origin, so it is moved as its corners are laid.
func vert(p: Vector3, n: Vector3, region: String, uv: Vector2, shade: float) -> void:
	var at := place * p
	super(at, place.basis * n, region, uv, shade + (clampf((0.95 - at.z) / 1.1, 0.0, 1.0) if sinks else 0.0))


func stone(at: Vector3, half: Vector3, turn: float, seed: int) -> void:
	place = Transform3D(Basis(Vector3.UP, turn), at)
	rock(half, seed, 2, 0.35)
	place = Transform3D.IDENTITY


## Two leaning jambs, a lintel on them and rubble at their feet. The opening is 2.2 m wide, 1.8 m high, and looks along +Z.
func mouth() -> void:
	for side in [-1.0, 1.0]:
		stone(Vector3(side * 1.65, 0, 0.1), Vector3(0.72, 1.0, 0.7), side * 0.4, 301 + int(side))
		stone(Vector3(side * 1.5, 1.05, -0.1), Vector3(0.62, 0.62, 0.62), side * 1.1, 304 + int(side))
		stone(Vector3(side * 2.55, 0, 0.35), Vector3(0.55, 0.6, 0.5), side * 0.9, 307 + int(side))
		stone(Vector3(side * 1.05, 0, 0.75), Vector3(0.24, 0.2, 0.2), side, 314 + int(side))
	stone(Vector3(-0.55, 1.65, -0.05), Vector3(1.0, 0.5, 0.75), 0.15, 320)
	stone(Vector3(0.75, 1.72, -0.1), Vector3(0.95, 0.46, 0.72), -0.2, 321)
	floor_in()


## The grass before the mouth of o7_den slopes up under the lintel. Metres over the mouth's own foot.
func ground(z: float) -> float:
	return clampf(0.25 - 0.125 * (z + 0.3), 0.0, 0.25)


## Flat rock from the dark inside out to the grass, whole under the lintel and broken into loose slabs at its front.
func floor_in() -> void:
	sinks = true
	rnd.seed = 330
	var front := []
	for i in 9:
		front.append(Vector3(-1.35 + i * 0.3375, 0.05, 0.52 + rnd.randf_range(-0.12, 0.16)))
	for i in 8:
		var a: Vector3 = front[i]
		var b: Vector3 = front[i + 1]
		for row in 3:
			var p := []
			for q in [[a, row], [b, row], [b, row + 1], [a, row + 1]]:
				var z := lerpf(-0.34, q[0].z, q[1] / 3.0)
				p.append(Vector3(q[0].x, ground(z) + 0.05 + 0.015 * float((i + q[1]) % 2), z))
			facet(p[0], p[1], p[2], "stone", Vector3(0, -1, 0), 0.0)
			facet(p[0], p[2], p[3], "stone", Vector3(0, -1, 0), 0.0)
		a.y = ground(a.z) + 0.05
		b.y = ground(b.z) + 0.05
		facet(a, b, b + Vector3.DOWN * 0.1, "stone", Vector3(0, 0, -1), 0.25)
		facet(a, b + Vector3.DOWN * 0.1, a + Vector3.DOWN * 0.1, "stone", Vector3(0, 0, -1), 0.25)
	var loose := [[-0.75, 0.82, 0.3, 0.2], [-0.12, 0.92, 0.34, 0.24], [0.52, 0.8, 0.27, 0.19], [0.2, 1.3, 0.2, 0.15], [-0.5, 1.24, 0.16, 0.12]]
	for i in loose.size():
		var s: Array = loose[i]
		place = Transform3D(Basis(Vector3.UP, i * 0.9), Vector3(s[0], ground(s[1]), s[1]))
		rock(Vector3(s[2], 0.07, s[3]), 331 + i, 2, 0.0)
	place = Transform3D.IDENTITY
	sinks = false


## The dark that lies on the floor, in pixel cells that fade in six steps toward the light, with a ragged edge to each step.
## It has the colour of the hole behind it.
func shadow_in(name: String) -> void:
	const CELL := 0.0625
	rnd.seed = 340
	var cells := SurfaceTool.new()
	cells.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 14:
		for i in 44:
			var x := (i - 22) * CELL
			var z := -0.34 + j * CELL
			# The light reaches further in at the middle.
			var deep := 1.15 - (j + rnd.randf_range(-0.8, 0.8)) / (9.0 + 3.0 * absf(x))
			var step := clampi(ceili(deep * 6.0), 0, 6)
			if step == 0:
				continue
			cells.set_color(Color(1, 1, 1, step / 6.0))
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				cells.add_vertex(Vector3(x + c[0] * CELL, ground(z + c[1] * CELL) + 0.075, z + c[1] * CELL))
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.025, 0.022, 0.03)
	dark.vertex_color_use_as_albedo = true
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.disable_fog = true
	var mesh: ArrayMesh = ResourceLoader.load(OUT + name + ".res", "", ResourceLoader.CACHE_MODE_REPLACE)
	cells.commit(mesh)
	mesh.surface_set_material(1, dark)
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
