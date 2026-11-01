extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Form = preload("res://tools/vfx/spells/elemental_shapes.gd")

static func drop(b: Tools, parent: Node3D, label: String, origin: Vector3,
		direction: Vector3, tint: Color, delay: float, size: float) -> void:
	var shape: SphereMesh = SphereMesh.new()
	shape.radius = size
	shape.height = size * 3.0
	shape.radial_segments = 12
	shape.rings = 6
	var node: MeshInstance3D = b.mesh(label, shape, tint, 0.12, false)
	Form.liquid_skin(node, tint)
	if parent != b.root:
		node.reparent(parent, false)
	node.position = origin
	var end: float = delay + 0.53
	b.motion(node, delay, 0.53, direction + Vector3(0, -0.26, 0), Vector3(0.35, 0.4, 0.25), 0.18)
	b.key(node, "position", delay + 0.18, origin + direction * 0.6 + Vector3(0, 0.26, 0))
	b.key(node, "transparency", end - 0.15, 0.05)

static func acid(b: Tools) -> void:
	var anchor: Node3D = Form.ground(b)
	Form.pool(b, anchor, "AcidResidue", Color(0.07, 0.16, 0.025, 0.66), Color(0.36, 0.64, 0.07),
		0.7, 0.10, 1.08)
	b.flash("AcidContact", Vector3(0, 0.02, 0), Color(0.8, 1, 0.35), 0.01, 0.085)
	for index: int in 3:
		var angle: float = [0.4, 2.7, 4.9][index]
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var shape: SphereMesh = SphereMesh.new()
		shape.radius = 0.5
		shape.height = 1.0
		shape.radial_segments = 16
		shape.rings = 8
		var lobe: MeshInstance3D = b.mesh("AcidSplash" + str(index), shape, Color.WHITE, 0, false)
		Form.liquid_skin(lobe, Color(0.45, 0.73, 0.055))
		lobe.position = direction * 0.16 + Vector3(0, -0.05 + index * 0.07, 0)
		lobe.rotation.y = -angle
		var delay: float = 0.008 + index * 0.025
		var size: Vector3 = Vector3(0.72 - index * 0.07, 0.25 + index * 0.03, 0.35)
		b.motion(lobe, delay, 0.44, direction * 0.55 + Vector3(0, -0.45, 0), Vector3(0, 0, -0.2), 0.15)
		b.key(lobe, "scale", delay + 0.07, size)
		b.key(lobe, "scale", delay + 0.08, size)
		b.key(lobe, "scale", delay + 0.22, size * Vector3(1.1, 0.75, 0.85))
		b.key(lobe, "position", delay + 0.15, lobe.position + direction * 0.34 + Vector3(0, 0.12, 0))
	for index: int in 7:
		var direction: Vector3 = Vector3(cos(index * 2.4), 0, sin(index * 2.4))
		drop(b, b.root, "AcidDrop" + str(index), direction * 0.35 + Vector3(0, 0.08, 0),
			direction * 0.56, Color(0.56, 0.79, 0.11), 0.07 + index * 0.016, 0.085 + (index % 2) * 0.02)
	var spray: GPUParticles3D = b.particles("CausticSpray", "splash/slime_splash_1", "", 14,
		0.07, 0.56, Color(0.39, 0.64, 0.065, 0.7), Vector2(0.03, 0.055), Vector2(0.45, 0.9), Vector3(0, -2.6, 0), false)
	Form.particle_tune(spray, 100)
	b.light("CausticLight", Color(0.45, 0.8, 0.08), 0.01, 0.35, Vector3(0, 0.1, 0))

static func water(b: Tools) -> void:
	var anchor: Node3D = Form.ground(b)
	Form.pool(b, anchor, "WaterFootprint", Color(0.025, 0.18, 0.26, 0.48), Color(0.26, 0.66, 0.78),
		0.67, 0.0, 0.96)
	for index: int in 2:
		var angle: float = [0.35, 3.45][index]
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var points: Array[Vector3] = []
		for step: int in 17:
			var t: float = step / 16.0
			var radius: float = 0.34 + t * 0.95
			var height: float = sin(t * PI * 0.94) * (1.86 - index * 0.22)
			points.append(direction * radius + Vector3(0, height, 0))
		var sheet: MeshInstance3D = Form.flowing_sheet(b, "CurlingWater" + str(index), points,
			0.86, Color(0.08, 0.43, 0.61, 0.82), Color(0.67, 0.91, 0.96))
		sheet.reparent(anchor, false)
		var delay: float = index * 0.045
		Form.reveal(b, sheet, delay, delay + 0.12, 0.78 + delay)
		b.key(sheet, "scale", delay + 0.28, Vector3(1.12, 0.95, 1.12))
		b.key(sheet, "scale", delay + 0.52, Vector3(1.3, 0.42, 1.3))
		b.key(sheet, "material_override:shader_parameter/age", delay, 0.0)
		b.key(sheet, "material_override:shader_parameter/age", delay + 0.72, 1.0)
	for index: int in 7:
		var direction: Vector3 = Vector3(cos(index * 2.4), 0, sin(index * 2.4))
		drop(b, anchor, "FallingWater" + str(index), direction * 0.70 + Vector3(0, 0.85, 0),
			direction * 0.48, Color(0.27, 0.69, 0.85), 0.14 + index * 0.018, 0.075)
	for index: int in 2:
		var angle: float = [0.35, 3.45][index]
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		ground_foam(b, anchor, index, direction)
	b.light("WaterContactLight", Color(0.1, 0.5, 0.7), 0.02, 0.35, Vector3(0, 0.25, 0))

static func ground_foam(b: Tools, anchor: Node3D, index: int, direction: Vector3) -> void:
	# Build the stock emitter separately so its final Ground path exists before tracks are recorded.
	var source: Tools = Tools.new("FoamSource")
	var delay: float = 0.035 + index * 0.035
	var foam: GPUParticles3D = source.particles("CrestFoam" + str(index), "water/water_foam", "", 10,
		delay, 0.65, Color(0.72, 0.91, 0.96, 0.9), Vector2(0.15, 0.25), Vector2(0.45, 0.8), Vector3(0, -1.5, 0), false)
	foam.reparent(anchor, false)
	source.root.free()
	foam.position = direction * 0.78 + Vector3(0, 0.28, 0)
	Form.particle_tune(foam, 38)
	var process: ParticleProcessMaterial = foam.process_material as ParticleProcessMaterial
	process.emission_sphere_radius = 0.18
	process.direction = (direction * 0.8 + Vector3.UP).normalized()
	b.key(foam, "emitting", 0, false, true)
	b.key(foam, "emitting", delay, true, true)
	b.key(foam, "emitting", delay + 0.15, false, true)

static func slick(b: Tools) -> void:
	var anchor: Node3D = Form.ground(b)
	Form.pool(b, anchor, "SpreadingGrease", Color(0.13, 0.11, 0.16, 0.94), Color(0.65, 0.69, 0.73),
		1.12, 0.0, 1.15, true)
	for index: int in 3:
		var angle: float = [0.4, 2.3, 4.1][index]
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var points: Array[Vector3] = [direction * 0.2 + Vector3(0, 0.03, 0),
			direction * 0.33 + Vector3(0, 0.17, 0), direction * 0.5 + Vector3(0, 0.15, 0),
			direction * 0.65 + Vector3(0, 0.025, 0)]
		var splash: MeshInstance3D = b.spindle("GreaseLobe" + str(index), points, 0.12,
			Color(0.15, 0.11, 0.2), 0)
		Form.solid(splash)
		splash.reparent(anchor, false)
		var delay: float = 0.015 + index * 0.018
		b.motion(splash, delay, 0.36, Vector3.ZERO, Vector3.ZERO, 0.5)
		b.key(splash, "scale", delay + 0.11, Vector3.ONE)
		b.key(splash, "scale", delay + 0.3, Vector3(1.25, 0.08, 1.25))
	var drops: GPUParticles3D = b.particles("GreaseDrops", "splash/slime_splash_2", "", 8,
		0.05, 0.42, Color(0.18, 0.13, 0.24, 0.7), Vector2(0.025, 0.04), Vector2(0.25, 0.45), Vector3(0, -2.0, 0), false)
	drops.position.y = 0.10
	Form.particle_tune(drops, 90)
