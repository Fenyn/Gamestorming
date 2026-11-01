extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Form = preload("res://tools/vfx/spells/elemental_shapes.gd")

static func frost(b: Tools) -> void:
	var anchor: Node3D = Form.ground(b)
	b.flash("ColdContact", Vector3(0, -0.04, 0), Color(0.75, 0.94, 1), 0.01, 0.095)
	for index: int in 5:
		var angle: float = 0.35 + index * 2.4
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var tooth: MeshInstance3D = Form.crystal(b, "IceTooth" + str(index),
			0.105 + (index % 2) * 0.025, 0.47 + (index % 3) * 0.11, Color(0.4, 0.8, 1), 0.28)
		tooth.position = direction * 0.33 + Vector3(0, -0.29, 0)
		tooth.rotation = Vector3(direction.z * 0.48, angle, -direction.x * 0.48)
		var delay: float = index * 0.012
		Form.reveal(b, tooth, delay, delay + 0.09, 0.70 + index * 0.025)
		var glint: MeshInstance3D = b.tube("IceEdge" + str(index),
			[Vector3(0, 0.07, 0), Vector3(0.025, 0.31, 0), Vector3(0.035, 0.47, 0)],
			0.019, Color(0.73, 0.96, 1), 1.0)
		glint.position = tooth.position + direction * 0.04
		glint.rotation = tooth.rotation
		Form.reveal(b, glint, delay + 0.005, delay + 0.09, 0.56 + index * 0.025)
		var crack: MeshInstance3D = b.tube("GroundRime" + str(index),
			[direction * 0.13, direction * 0.33 + Vector3(0.04, 0, 0), direction * 0.58],
			0.018, Color(0.2, 0.58, 0.76), 0.4)
		crack.reparent(anchor, false)
		crack.position.y = 0.035
		b.motion(crack, 0.035 + index * 0.018, 0.70, Vector3.ZERO, Vector3.ZERO, 1.1)
	for index: int in 7:
		var angle: float = index * 2.4
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var shard: MeshInstance3D = Form.crystal(b, "FallingIce" + str(index), 0.045, 0.14,
			Color(0.46, 0.8, 0.92), 0.25)
		shard.position = direction * 0.3 + Vector3(0, 0.1, 0)
		var delay: float = 0.32 + index * 0.014
		b.motion(shard, delay, 0.48, direction * 0.26 + Vector3(0, -0.48, 0),
			Vector3(0.5, 0.7, 0.4), 0.12)
		b.key(shard, "position", delay + 0.13, shard.position + direction * 0.16 + Vector3(0, 0.15, 0))
	var mist: GPUParticles3D = b.particles("ColdMist", "explosions/explosion_light", "Smoke", 6,
		0.22, 0.65, Color(0.24, 0.43, 0.56, 0.20), Vector2(0.04, 0.09), Vector2(0.1, 0.22), Vector3(0, 0.12, 0), false)
	Form.particle_tune(mist)
	b.light("ColdLight", Color(0.25, 0.65, 1), 0.02, 0.6, Vector3(0, 0.1, 0))

static func earth(b: Tools) -> void:
	var anchor: Node3D = Form.ground(b)
	for index: int in 6:
		var angle: float = index * 2.4 + 0.2
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var stone: MeshInstance3D = Form.crystal(b, "RaisedScree" + str(index),
			0.16 + (index % 3) * 0.035, 0.33 + (index % 3) * 0.13, Color(0.70, 0.52, 0.32), 0, true)
		stone.reparent(anchor, false)
		stone.position = direction * (0.28 + (index % 2) * 0.22) + Vector3(0, 0.02, 0)
		stone.rotation = Vector3(direction.z * 0.35, angle, -direction.x * 0.4)
		var delay: float = index * 0.016
		Form.reveal(b, stone, delay, delay + 0.12, 0.93 + index * 0.025)
		b.key(stone, "position", delay + 0.20, stone.position + direction * 0.08 + Vector3(0, 0.12, 0))
		b.key(stone, "position", delay + 0.43, stone.position + direction * 0.18)
		b.key(stone, "position", 0.93 + index * 0.025, stone.position + direction * 0.18 - Vector3(0, 0.08, 0))
		var fracture: MeshInstance3D = b.tube("EarthFracture" + str(index),
			[direction * 0.12, direction * 0.4 + Vector3(0.07, 0, 0), direction * 0.76],
			0.026, Color(0.11, 0.065, 0.035), 0)
		Form.solid(fracture)
		fracture.reparent(anchor, false)
		fracture.position.y = 0.025
		b.motion(fracture, delay, 0.86, Vector3.ZERO, Vector3.ZERO, 1.05)
	for index: int in 7:
		var direction: Vector3 = Vector3(cos(index * 2.4), 0, sin(index * 2.4))
		var chip: MeshInstance3D = Form.crystal(b, "FlyingChip" + str(index), 0.065, 0.13,
			Color(0.65, 0.48, 0.3), 0, true)
		chip.reparent(anchor, false)
		chip.position = direction * 0.22 + Vector3(0, 0.05, 0)
		var delay: float = 0.08 + index * 0.012
		b.motion(chip, delay, 0.60, direction * 0.66, Vector3(1.4, 0.5, 0.7), 0.28)
		b.key(chip, "position", delay + 0.18, chip.position + direction * 0.40 + Vector3(0, 0.43, 0))
	var dust: GPUParticles3D = b.particles("ScreeDust", "explosions/explosion_light", "Smoke", 8,
		0.08, 0.7, Color(0.3, 0.23, 0.15, 0.26), Vector2(0.05, 0.10), Vector2(0.25, 0.45), Vector3(0, -0.2, 0), false)
	dust.position.y = 0.13
	Form.particle_tune(dust, 85)

static func growth(b: Tools) -> void:
	var anchor: Node3D = Form.ground(b)
	for index: int in 3:
		var coil: Node3D = Node3D.new()
		coil.name = "TighteningCoil" + str(index)
		anchor.add_child(coil)
		var points: Array[Vector3] = []
		var phase: float = index * 2.3 + 0.4
		for step: int in 15:
			var t: float = step / 14.0
			var angle: float = phase + t * 3.3
			var radius: float = 0.58 - t * 0.18
			points.append(Vector3(cos(angle) * radius, t * (1.08 + (index % 2) * 0.18), sin(angle) * radius))
		var vine: MeshInstance3D = b.tube("CoilingVine" + str(index), points, 0.073,
			Color(0.23, 0.46, 0.08), 0.08)
		Form.solid(vine)
		vine.reparent(coil, false)
		var delay: float = index * 0.02
		Form.reveal(b, vine, delay, delay + 0.11, 1.08 + index * 0.025)
		b.key(coil, "rotation", delay + 0.12, Vector3.ZERO)
		b.key(coil, "rotation", delay + 0.62, Vector3(0, 0.95, 0))
		b.key(coil, "scale", delay + 0.12, Vector3.ONE)
		b.key(coil, "scale", delay + 0.62, Vector3(0.67, 1.12, 0.67))
		var edge_points: Array[Vector3] = []
		for point: Vector3 in points:
			edge_points.append(point + Vector3(0.04, 0.02, 0.025))
		var edge: MeshInstance3D = b.tube("VineRidge" + str(index), edge_points, 0.025,
			Color(0.61, 0.8, 0.23), 0.2)
		Form.solid(edge)
		edge.reparent(coil, false)
		Form.reveal(b, edge, delay + 0.005, delay + 0.11, 1.08 + index * 0.025)
		for leaf_index: int in 3:
			var point: Vector3 = points[4 + leaf_index * 4]
			var leaf: MeshInstance3D = Form.crystal(b, "VineLeaf%d_%d" % [index, leaf_index],
				0.09, 0.27, Color(0.42, 0.67, 0.12), 0.08)
			leaf.reparent(coil, false)
			leaf.position = point
			leaf.rotation = Vector3(0.5, phase + leaf_index, 0.8)
			Form.reveal(b, leaf, delay + 0.055 + leaf_index * 0.025, delay + 0.15 + leaf_index * 0.025, 1.08)
	var pollen: GPUParticles3D = b.particles("PlantFragments", "splash/slime_splash_2", "", 9,
		0.18, 0.65, Color(0.42, 0.6, 0.12, 0.65), Vector2(0.025, 0.045), Vector2(0.28, 0.55), Vector3(0, -0.6, 0), false)
	pollen.position.y = 0.3
	Form.particle_tune(pollen)
