extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")

static func ground(b: Tools) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = "Ground"
	b.root.add_child(node)
	return node

static func solid(node: MeshInstance3D, priority: int = 0) -> void:
	var skin: StandardMaterial3D = node.material_override as StandardMaterial3D
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.render_priority = priority
	skin.resource_local_to_scene = true

static func crystal(b: Tools, label: String, width: float, height: float, tint: Color,
		emission: float = 0.0, blunt: bool = false) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bottom: Vector3 = Vector3(0, -height * 0.12, 0)
	var tip: Vector3 = Vector3(width * 0.28, height, -width * 0.13)
	for face: int in 5:
		var angle: float = face * TAU / 5
		var next: float = (face + 1) * TAU / 5
		var a: Vector3 = Vector3(cos(angle) * width, height * 0.2, sin(angle) * width)
		var c: Vector3 = Vector3(cos(next) * width, height * 0.2, sin(next) * width)
		var value: float = [0.38, 0.72, 1.0, 0.58, 0.27][face]
		var vertices: Array[Vector3] = [bottom, c, a, a, c, tip]
		if blunt:
			var upper_a: Vector3 = a * Vector3(0.66, 0, 0.66) + Vector3(0.03, height * 0.8, 0)
			var upper_c: Vector3 = c * Vector3(0.66, 0, 0.66) + Vector3(0.03, height * 0.8, 0)
			vertices = [bottom, c, a, a, c, upper_c, a, upper_c, upper_a, upper_a, upper_c, tip]
		for vertex: Vector3 in vertices:
			surface.set_color(Color(value, value, value, 1))
			surface.add_vertex(vertex)
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(), tint, emission, false)
	solid(node)
	return node

static func reveal(b: Tools, node: MeshInstance3D, delay: float, peak: float, end: float,
		stretch: Vector3 = Vector3.ONE) -> void:
	b.motion(node, delay, end - delay, Vector3.ZERO, Vector3.ZERO, 0.15)
	b.key(node, "scale", delay, Vector3(0.6, 0.015, 0.6) * stretch)
	b.key(node, "scale", peak, stretch)
	b.key(node, "scale", end - 0.18, stretch * Vector3(0.9, 0.75, 0.9))
	b.key(node, "transparency", peak, 0.0)
	b.key(node, "transparency", end - 0.2, 0.15)

static func pool(b: Tools, anchor: Node3D, label: String, tint: Color, rim: Color,
		radius: float, delay: float, end: float, oil: bool = false) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	var node: MeshInstance3D = b.mesh(label, plane, tint, 0, false)
	node.reparent(anchor, false)
	node.position.y = 0.026
	var skin: ShaderMaterial = ShaderMaterial.new()
	skin.resource_local_to_scene = true
	skin.shader = load("res://assets/shaders/vfx/spell_elemental_pool.gdshader")
	skin.set_shader_parameter("body_color", tint)
	skin.set_shader_parameter("rim_color", rim)
	skin.set_shader_parameter("oil", oil)
	skin.render_priority = 1
	node.material_override = skin
	b.motion(node, delay, end - delay, Vector3.ZERO, Vector3.ZERO, 1.1)
	b.key(node, "scale", delay, Vector3.ONE * 0.08)
	b.key(node, "scale", delay + 0.17, Vector3.ONE * 0.85)
	b.key(node, "scale", delay + 0.35, Vector3.ONE)
	b.key(node, "material_override:shader_parameter/age", delay, 0.0)
	b.key(node, "material_override:shader_parameter/age", end, 1.0)
	return node

static func liquid_skin(node: MeshInstance3D, tint: Color) -> void:
	var skin: ShaderMaterial = ShaderMaterial.new()
	skin.resource_local_to_scene = true
	skin.shader = load("res://assets/shaders/vfx/spell_elemental_liquid.gdshader")
	skin.set_shader_parameter("tint", tint)
	node.material_override = skin

static func flowing_sheet(b: Tools, label: String, points: Array[Vector3], width: float,
		tint: Color, foam: Color, tip_taper: float = 0.96) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: int = 6
	for index: int in points.size() - 1:
		for column: int in columns:
			for corner: Vector2i in [Vector2i(0,0), Vector2i(0,1), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(1,0)]:
				var row: int = index + corner.x
				var t: float = float(row) / (points.size() - 1)
				var across: float = float(column + corner.y) / columns
				var u: float = across * 2.0 - 1.0
				var tangent: Vector3 = points[mini(row + 1, points.size() - 1)] - points[maxi(row - 1, 0)]
				var side: Vector3 = Vector3(tangent.z, 0, -tangent.x).normalized()
				var taper: float = 1.0 - smoothstep(0.58, 1.0, t) * tip_taper
				var spread: float = width * (0.55 + 0.45 * sin(t * PI)) * taper
				var vertex: Vector3 = points[row] + side * u * spread * 0.5
				vertex.y -= u * u * 0.22 * sin(t * PI)
				vertex += side * sin(t * PI * 1.5) * 0.06
				surface.set_uv(Vector2(across, t))
				surface.add_vertex(vertex)
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(), tint, 0, false)
	var skin: ShaderMaterial = ShaderMaterial.new()
	skin.resource_local_to_scene = true
	skin.shader = load("res://assets/shaders/vfx/spell_elemental_sheet.gdshader")
	skin.set_shader_parameter("body_color", tint)
	skin.set_shader_parameter("foam_color", foam)
	node.material_override = skin
	return node

static func particle_tune(node: GPUParticles3D, spread: float = 65.0) -> void:
	node.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 6, 6))
	node.use_fixed_seed = false
	var process: ParticleProcessMaterial = node.process_material as ParticleProcessMaterial
	process.spread = spread
	process.damping_min = 0.4
	process.damping_max = 1.0
	process.emission_sphere_radius = 0.2
