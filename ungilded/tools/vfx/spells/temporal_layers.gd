extends RefCounted
## Slow contracts open orbital bands, arrests their motion, then releases them.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Shapes = preload("res://tools/vfx/spells/event_shapes.gd")
const FAMILIES: Array[String] = ["temporal"]

static func supports(family: String) -> bool:
	return family in FAMILIES

static func build(_family: String) -> Node3D:
	var b: Tools = Tools.new("Effect")
	ground(b)
	for index: int in 3:
		band(b, index)
	var motes: GPUParticles3D = b.particles("ArrestMotes", "energy/electric_sparks_2", "", 8,
		0.12, 0.55, Color(0.65,0.6,0.35), Vector2(0.018,0.035), Vector2(0.04,0.12), Vector3.ZERO)
	var process: ParticleProcessMaterial = motes.process_material as ParticleProcessMaterial
	process.damping_min = 2.0
	process.damping_max = 3.0
	b.light("ArrestLight", Color(0.52,0.65,0.72), 0.08, 0.45, Vector3(0,0.1,0))
	return b.finish()

static func band(b: Tools, index: int) -> void:
	var node: MeshInstance3D = ribbon(b, "ArrestBand" + str(index), 0.55 - index * 0.025,
		0.14 - index * 0.015, 4.15 - index * 0.3)
	node.position = Vector3(0, -0.23 + index * 0.23, 0)
	var initial: Vector3 = Vector3(1.18 + index * 0.19, index * 2.0, 0.12 - index * 0.12)
	node.rotation = initial
	var delay: float = index * 0.035
	var duration: float = 0.86
	b.motion(node, delay, duration, Vector3.ZERO, Vector3.ZERO, 0.55)
	b.key(node, "scale", delay, Vector3.ONE * 1.3)
	b.key(node, "scale", delay + 0.07, Vector3.ONE * 1.15)
	b.key(node, "scale", delay + 0.25, Vector3.ONE * 0.82)
	b.key(node, "scale", delay + 0.60, Vector3.ONE * 0.82)
	b.key(node, "rotation", delay + 0.08, initial + Vector3(0,0.92,0))
	b.key(node, "rotation", delay + 0.18, initial + Vector3(0,1.30,0))
	b.key(node, "rotation", delay + 0.28, initial + Vector3(0,1.38,0))
	b.key(node, "rotation", delay + 0.68, initial + Vector3(0,1.38,0))
	b.key(node, "rotation", delay + duration, initial + Vector3(0,1.38,0))
	b.key(node, "transparency", delay + 0.08, 0.0)
	b.key(node, "transparency", delay + 0.62, 0.05)
	age(b, node, delay, duration)

static func ground(b: Tools) -> void:
	var anchor: Node3D = Node3D.new()
	anchor.name = "Ground"
	b.root.add_child(anchor)
	for index: int in 2:
		var node: MeshInstance3D = ribbon(b, "GroundDrag" + str(index), 0.49, 0.09, 2.0)
		node.reparent(anchor, false)
		node.position.y = 0.028
		node.rotation = Vector3(-PI / 2, index * PI, 0)
		b.motion(node, 0, 0.65, Vector3.ZERO, Vector3.ZERO, 0.6)
		b.key(node, "scale", 0, Vector3.ONE * 1.3)
		b.key(node, "scale", 0.08, Vector3.ONE * 1.1)
		b.key(node, "scale", 0.25, Vector3.ONE * 0.85)
		b.key(node, "scale", 0.5, Vector3.ONE * 0.85)
		age(b, node, 0, 0.65)

static func ribbon(b: Tools, label: String, radius: float, width: float, span: float) -> MeshInstance3D:
	var node: MeshInstance3D = Shapes.crescent(b, label, radius, width, span, Color.WHITE, 0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.resource_local_to_scene = true
	material.shader = load("res://assets/shaders/vfx/spell_temporal_band.gdshader")
	node.material_override = material
	return node

static func age(b: Tools, node: MeshInstance3D, start: float, duration: float) -> void:
	b.key(node, "material_override:shader_parameter/age", start, 0.0)
	b.key(node, "material_override:shader_parameter/age", start + duration, 1.0)
