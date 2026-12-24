extends SceneTree
## Writes the pieces that an aura raises from the floor (AuraLook.Growth).
## godot --headless --path . -s res://tools/vfx/auras/build_growths.gd
const OUT: String = "res://scenes/fx/auras/growth_%s.res"
const ROCK: Array = [Color("34323a"), Color("77747a"), Color("c9c2b6")]
const MARBLE: Array = [Color("5a5f66"), Color("a3a7a6"), Color("e6e2d6")]
const ROOT: Array = [Color("1e1a12"), Color("4a4128"), Color("8b8147")]
const LEAF: Array = [Color("123a12"), Color("3a7426"), Color("a4cc58")]
const CAP: Array = [Color("4c0f0d"), Color("8c2a20"), Color("cc5a3c")]
const STEM: Array = [Color("8f7f5e"), Color("d8c8a0"), Color("fff6dc")]
const GOURD: Array = [Color("8a350a"), Color("d56e1c"), Color("ffc060")]
const THORN: Array = [Color("5a5648"), Color("8c8468"), Color("c8bd92")]

var random: RandomNumberGenerator = RandomNumberGenerator.new()
var surface: SurfaceTool

func _init() -> void:
	for index: int in 3:
		start(20 + index)
		var lead: float = [0.62, 0.5, 0.72][index]
		var tilt: float = random.randf_range(0, TAU)
		spike(Vector3.ZERO, lead, 0.15, ROCK, Vector2(cos(tilt), sin(tilt)) * 0.12)
		for side: int in 2:
			var angle: float = tilt + PI + (side - 0.5) * 1.7
			var out: Vector2 = Vector2(cos(angle), sin(angle))
			spike(Vector3(out.x, 0, out.y) * 0.13, lead * random.randf_range(0.35, 0.55), 0.09, ROCK, out * 0.1)
		save("spikes_%d" % index)
	for index: int in 3:
		start(40 + index)
		block(Vector3.ZERO, [0.66, 0.46, 0.84][index], 0.23, MARBLE)
		block(Vector3(0.2, 0, 0.12), [0.34, 0.24, 0.3][index], 0.16, MARBLE)
		block(Vector3(-0.24, 0, 0.14), 0.13, 0.1, MARBLE)
		save("marble_%d" % index)
	for index: int in 3:
		start(60 + index)
		for vine: int in 2:
			vine_run(vine * 1.9 + index, [1.0, 0.85, 1.15][index] * (1.0 - vine * 0.25), [0.2, 0.15, 0.25][index], 0.05 - vine * 0.01)
		save("tangle_%d" % index)
	for index: int in 3:
		start(80 + index)
		if index == 0:
			fern(Vector3.ZERO, 6, 0.46)
		elif index == 1:
			toadstool(Vector3.ZERO, 0.3, 0.17)
			toadstool(Vector3(0.21, 0, 0.1), 0.17, 0.11)
			toadstool(Vector3(-0.15, 0, 0.17), 0.12, 0.08)
		else:
			for rib: int in 5:
				var angle: float = rib * TAU / 5.0
				rings(Vector3(cos(angle), 0, sin(angle)) * 0.08, 0.26, [Vector2(0.0, 0.05), Vector2(0.25, 0.12), Vector2(0.7, 0.12), Vector2(1.0, 0.03), Vector2(1.0, 0.0)], 6, Vector2.ZERO, GOURD, 0.05)
			spike(Vector3(0, 0.22, 0), 0.14, 0.03, LEAF, Vector2(0.05, 0.02))
			fern(Vector3(0.24, 0, 0.08), 4, 0.3)
		save("sprout_%d" % index)
	quit()

## Leaves that lean out from one root.
func fern(at: Vector3, leaves: int, tall: float) -> void:
	for leaf: int in leaves:
		var angle: float = leaf * TAU / leaves + random.randf_range(-0.2, 0.2)
		spike(at, tall * random.randf_range(0.7, 1.0), 0.06, LEAF, Vector2(cos(angle), sin(angle)) * tall * 0.75)

func toadstool(at: Vector3, tall: float, wide: float) -> void:
	rings(at, tall, [Vector2(-0.05, wide * 0.36), Vector2(0.8, wide * 0.24)], 6, Vector2.ZERO, STEM, 0.08)
	rings(at + Vector3.UP * tall * 0.7, wide * 0.8, [Vector2(0.0, wide * 0.3), Vector2(0.05, wide), Vector2(0.5, wide * 0.8), Vector2(0.9, wide * 0.4), Vector2(1.0, 0.0)], 8, Vector2.ZERO, CAP, 0.05)

func start(value: int) -> void:
	random.seed = value
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func save(name: String) -> void:
	surface.generate_normals()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.95
	material.metallic_specular = 0.1
	surface.set_material(material)
	var error: Error = ResourceSaver.save(surface.commit(), OUT % name)
	assert(error == OK, name)
	print("growth_", name)

## One flat face in one flat tone, lighter with height.
func face(a: Vector3, b: Vector3, c: Vector3, tones: Array, tall: float) -> void:
	var middle: float = clampf((a.y + b.y + c.y) / 3.0 / tall + random.randf_range(-0.12, 0.12), 0.0, 1.0)
	var tone: Color = (tones[0] as Color).lerp(tones[1], middle * 2.0) if middle < 0.5 else (tones[1] as Color).lerp(tones[2], middle * 2.0 - 1.0)
	for corner: Vector3 in [a, b, c]:
		surface.set_color(tone)
		surface.set_smooth_group(-1)
		surface.add_vertex(corner)

func rings(at: Vector3, tall: float, levels: Array, sides: int, lean: Vector2, tones: Array, rough: float = 0.2) -> void:
	var all: Array = []
	for level: Vector2 in levels:
		var ring: Array[Vector3] = []
		for side: int in sides:
			var angle: float = side * TAU / sides + random.randf_range(-rough, rough)
			var out: float = level.y * random.randf_range(1.0 - rough, 1.0 + rough * 0.75)
			ring.append(at + Vector3(cos(angle) * out + lean.x * level.x, level.x * tall, sin(angle) * out + lean.y * level.x))
		all.append(ring)
	for level: int in all.size() - 1:
		for side: int in sides:
			var next: int = (side + 1) % sides
			face(all[level][side], all[level + 1][side], all[level + 1][next], tones, tall)
			face(all[level][side], all[level + 1][next], all[level][next], tones, tall)

func spike(at: Vector3, tall: float, wide: float, tones: Array, lean: Vector2) -> void:
	rings(at, tall, [Vector2(-0.05, wide * 1.2), Vector2(0.3, wide * 0.85), Vector2(0.7, wide * 0.42), Vector2(1.0, 0.0)], 5, lean, tones)

func block(at: Vector3, tall: float, wide: float, tones: Array) -> void:
	var lean: Vector2 = Vector2(random.randf_range(-0.05, 0.05), random.randf_range(-0.05, 0.05))
	rings(at, tall, [Vector2(-0.05, wide * 0.9), Vector2(0.35, wide), Vector2(0.86, wide * 0.72), Vector2(1.0, wide * 0.3), Vector2(1.0, 0.0)], 5, lean, tones)

## A root that runs over the floor, rises out of it twice and bends as it goes.
func vine_run(yaw: float, span: float, tall: float, thick: float) -> void:
	var bend: float = random.randf_range(0.5, 0.9) * (1.0 if random.randf() < 0.5 else -1.0)
	var points: Array[Vector3] = []
	for step: int in 13:
		var t: float = step / 12.0
		var turn: float = yaw + bend * (t - 0.5) * 2.0
		var hump: float = absf(sin(t * TAU)) * (1.0 if t < 0.5 else 0.6)
		points.append(Vector3(cos(turn), 0, sin(turn)) * (t - 0.5) * span + Vector3(-sin(yaw), 0, cos(yaw)) * sin(t * PI) * 0.14 + Vector3.UP * (hump * tall - 0.015))
	var before: Array[Vector3] = []
	for step: int in points.size():
		var along: Vector3 = (points[mini(step + 1, points.size() - 1)] - points[maxi(step - 1, 0)]).normalized()
		var across: Vector3 = along.cross(Vector3.UP).normalized()
		var up: Vector3 = across.cross(along)
		var ring: Array[Vector3] = []
		for side: int in 5:
			var angle: float = side * TAU / 5.0
			ring.append(points[step] + (across * cos(angle) + up * sin(angle)) * thick * (1.15 - 0.75 * step / 12.0))
		if step > 0:
			for side: int in 5:
				var next: int = (side + 1) % 5
				face(before[side], ring[side], ring[next], ROOT, tall)
				face(before[side], ring[next], before[next], ROOT, tall)
			if step % 3 == 1 and step < 11:
				spike(points[step] + up * thick * 0.6, 0.08, 0.02, THORN, Vector2(across.x, across.z) * (0.05 if step % 2 == 0 else -0.05))
		before = ring
