extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Form = preload("res://tools/vfx/spells/elemental_shapes.gd")

static func shard(b: Tools, label: String, bone: bool, width: float, length: float,
		tint: Color) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces: int = 6 if bone else 4
	var rings: int = 4
	for ring: int in rings:
		for face: int in faces:
			var values: Array[float] = [0.42, 0.80, 1.0, 0.55, 0.72, 0.38]
			var value: float = values[face]
			for corner: Vector2i in [Vector2i(0,0), Vector2i(1,0), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(0,1)]:
				var t: float = float(ring + corner.x) / rings
				var angle: float = (face + corner.y) * TAU / faces
				var radius: float = (0.8 + sin(t * PI) * 0.35) * (1.0 - t * t)
				var x: float = cos(angle) * width * radius
				var z: float = sin(angle) * width * radius * (0.78 if bone else 0.28)
				var y: float = t * length
				if bone:
					x += t * t * length * 0.22
				else:
					y += sin(angle + 0.7) * length * 0.08 * (1.0 - t)
					x += t * length * 0.055
				var face_tint: Color = Color(tint.r * value, tint.g * value, tint.b * value, 1)
				if not bone and face in [1, 3]:
					face_tint = tint.lightened(0.60)
				surface.set_color(face_tint)
				surface.add_vertex(Vector3(x, y, z))
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(), Color.WHITE, 0, false)
	Form.solid(node)
	return node

static func burst(b: Tools, bone: bool) -> void:
	var count: int = 9 if bone else 7
	var tint: Color = Color(0.92, 0.84, 0.62) if bone else Color(0.72, 0.43, 0.19)
	var name_prefix: String = "IvoryBarb" if bone else "WoodSplinter"
	for index: int in count:
		var lane: float = float(index % 3) - 1.0
		var row: float = floorf(index / 3.0) - 1.0
		var length: float = (0.36 + (index % 3) * 0.07) if bone else (0.48 + (index % 3) * 0.09)
		var width: float = 0.075 if bone else 0.085
		var leading: bool = not bone and index % 3 == 0
		if leading:
			length = 0.78
			width = 0.125
		var node: MeshInstance3D = shard(b, name_prefix + str(index), bone, width, length, tint)
		var incoming: Vector3 = Vector3(lane * 0.36, row * 0.18, 1).normalized() if bone else Vector3(0.04 * lane, -0.08, 1).normalized()
		var hit: Vector3 = Vector3(lane * 0.20, row * 0.18 - 0.08, -0.22)
		if leading:
			hit = Vector3(row * 0.39, row * 0.25 + 0.02, -0.42)
		node.position = hit - incoming * (0.68 if bone else 1.0)
		node.quaternion = Quaternion(Vector3.UP, incoming)
		var initial_rotation: Vector3 = node.rotation
		var delay: float = (index % 3) * 0.008 if bone else floorf(index / 3.0) * 0.065
		var life: float = 0.56 if bone else 0.53
		var end: Vector3 = hit + Vector3(lane * 0.40, -0.53, 0.48) if bone else hit + Vector3(lane * 0.11, -0.50, 0.16)
		b.motion(node, delay, life, end - node.position, Vector3.ZERO, 0.12)
		b.key(node, "scale", delay, Vector3.ONE * 0.75)
		b.key(node, "scale", delay + 0.035, Vector3.ONE)
		b.key(node, "position", delay + 0.075, hit)
		b.key(node, "rotation", delay + 0.075, initial_rotation)
		if bone:
			b.key(node, "position", delay + 0.23, hit + Vector3(lane * 0.27, 0.10 + absf(row) * 0.10, 0.31))
			b.key(node, "rotation", delay + 0.28, initial_rotation + Vector3(1.5, lane * 0.8, 0.6))
			b.key(node, "rotation", delay + life, initial_rotation + Vector3(3.0, lane * 1.5, 1.0))
		else:
			b.key(node, "position", delay + 0.16, hit + Vector3(0, -0.02, 0.04))
			b.key(node, "rotation", delay + 0.16, initial_rotation)
			b.key(node, "rotation", delay + life, initial_rotation + Vector3(0.85, lane * 0.2, 0.18))
		b.key(node, "transparency", delay + 0.28, 0.04)
	var chip_count: int = 5 if bone else 6
	for index: int in chip_count:
		var angle: float = index * 2.4 + 1.2
		var direction: Vector3 = Vector3(cos(angle) * (1.0 if bone else 0.45), 0, absf(sin(angle)) + 0.2).normalized()
		var chip: MeshInstance3D = shard(b, name_prefix + "Chip" + str(index), bone,
			0.035 if bone else 0.065, 0.12 + (index % 2) * 0.055 if bone else 0.24,
			tint.lightened(0.15 if bone else 0.35))
		chip.position = direction * 0.12
		chip.rotation = Vector3(angle, 0.4, angle * 0.5)
		var delay: float = 0.08 + index * 0.013
		var life: float = 0.48
		if not bone:
			var group: float = floorf(index / 2.0)
			var side: float = -1.0 if index % 2 == 0 else 1.0
			chip.position = Vector3((group - 1.0) * 0.39 + side * 0.10,
				(group - 1.0) * 0.25 + 0.02, -0.35)
			direction = Vector3(side * 0.8, 0.15, -0.2).normalized()
			delay = 0.075 + group * 0.065
			life = 0.28
		b.motion(chip, delay, life, direction * 0.55 + Vector3(0, -0.45, 0),
			Vector3(1.5, 1.0, 0.5), 0.08)
		b.key(chip, "position", delay + 0.13, chip.position + direction * 0.3 + Vector3(0, 0.14, 0))
	var dust: GPUParticles3D = b.particles("BoneDust" if bone else "WoodDust",
		"explosions/explosion_light", "Smoke", 6, 0.035, 0.48,
		Color(0.55, 0.50, 0.40, 0.16) if bone else Color(0.32, 0.21, 0.11, 0.16),
		Vector2(0.025, 0.055), Vector2(0.18, 0.32), Vector3(0, -0.3, 0), false)
	Form.particle_tune(dust, 100)
