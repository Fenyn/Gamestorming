extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Shapes = preload("res://tools/vfx/spells/event_shapes.gd")

static func skin(node: MeshInstance3D, dark: Color, body: Color, core: Color,
		strength: float = 1.3, tendril: bool = false) -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.resource_local_to_scene = true
	material.shader = load("res://assets/shaders/vfx/spell_arcane_shape.gdshader")
	material.set_shader_parameter("dark", dark)
	material.set_shader_parameter("body", body)
	material.set_shader_parameter("core", core)
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("tendril", tendril)
	material.render_priority = 1
	node.material_override = material

static func arc(b: Tools, label: String, radius: float, width: float, angle: float,
		body: Color, dark: Color = Color(0.025, 0.045, 0.09, 0.85)) -> MeshInstance3D:
	var node: MeshInstance3D = Shapes.crescent(b, label, radius, width, angle, body, 1.2)
	skin(node, dark, body, body.lightened(0.7))
	return node

static func age(b: Tools, node: MeshInstance3D, start: float, duration: float) -> void:
	b.key(node, "material_override:shader_parameter/age", start, 0.0)
	b.key(node, "material_override:shader_parameter/age", start + duration, 1.0)

static func force_pressure(b: Tools, label: String, index: int) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	var sizes: Array[Vector2] = [Vector2(1.65,1.4), Vector2(1.4,0.9), Vector2(1.15,1.65)]
	quad.size = sizes[index]
	var node: MeshInstance3D = b.mesh(label, quad, Color.WHITE, 0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.resource_local_to_scene = true
	material.shader = load("res://assets/shaders/vfx/spell_arcane_force.gdshader")
	material.set_shader_parameter("seed", float(index) * 2.13)
	material.set_shader_parameter("lobes", [5.0, 3.0, 4.0][index])
	material.set_shader_parameter("variation", 0.0 if index == 0 else 0.45)
	material.set_shader_parameter("opening_start", 0.2 if index == 0 else 0.08)
	material.set_shader_parameter("opening_end", 0.88 if index == 0 else 0.65)
	material.render_priority = 2 + index
	node.material_override = material
	return node

static func eye_lid(b: Tools, label: String, color: Color) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step: int in 32:
		for corner: Vector2i in [Vector2i(0,0), Vector2i(0,1), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(1,0)]:
			var t: float = (step + corner.x) / 32.0
			surface.set_uv(Vector2(t, corner.y))
			surface.add_vertex(Vector3((t - 0.5) * 1.15, sin(t * PI) * 0.24 + (corner.y - 0.5) * 0.16, 0))
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(), color, 0)
	skin(node, Color(0.025,0.005,0.045,0.95), color, color.lightened(0.65), 1.4)
	return node

static func ground(b: Tools, color: Color) -> void:
	var anchor: Node3D = Node3D.new()
	anchor.name = "Ground"
	b.root.add_child(anchor)
	for index: int in 3:
		var mark: MeshInstance3D = arc(b, "FloorWake" + str(index), 0.34, 0.09, 1.5, color)
		mark.reparent(anchor, false)
		mark.position.y = 0.025
		mark.rotation = Vector3(-PI / 2, index * 2.1, 0)
		b.motion(mark, index * 0.03, 0.37, Vector3.ZERO, Vector3(0, 0.2, 0), 1.8)
		age(b, mark, index * 0.03, 0.37)

static func fragments(b: Tools, color: Color, amount: int = 12, delay: float = 0.12) -> void:
	var node: GPUParticles3D = b.particles("Residue", "energy/electric_sparks_2", "", amount, delay, 0.45,
		color, Vector2(0.018, 0.045), Vector2(0.3, 0.8), Vector3(0, -0.5, 0))
	(node.process_material as ParticleProcessMaterial).damping_min = 1.3
	(node.process_material as ParticleProcessMaterial).damping_max = 2.0

static func flame(b: Tools, index: int, offset: Vector3, size: Vector2, backing: bool) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size * (1.25 if backing else 1.0)
	var node: MeshInstance3D = b.mesh(("FireBacking" if backing else "FireTongue") + str(index), quad, Color.WHITE, 0)
	node.position = offset
	var material: ShaderMaterial = ShaderMaterial.new()
	material.resource_local_to_scene = true
	material.shader = load("res://assets/shaders/vfx/spell_arcane_flame.gdshader")
	material.set_shader_parameter("seed", index * 7.73)
	material.set_shader_parameter("heat", 0.9)
	material.set_shader_parameter("lean", [0.15, -0.34, 0.32][index])
	material.set_shader_parameter("backing", backing)
	material.render_priority = -1 if backing else 0
	node.material_override = material
	var delay: float = index * 0.035
	var duration: float = 0.62 - index * 0.035
	b.motion(node, delay, duration, offset * Vector3(0.35,0,0.35) + Vector3(0,0.5,0), Vector3.ZERO, 0.5)
	b.key(node, "scale", delay + 0.035, Vector3(1,0.65,1))
	b.key(node, "scale", delay + 0.14, Vector3(0.95,1.05,1))
	b.key(node, "scale", delay + 0.35, Vector3(0.65,1.2,1))
	age(b, node, delay, duration)
