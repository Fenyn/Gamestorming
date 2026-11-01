extends RefCounted
## Build-time volumes and curved surfaces for sacred spell recipes.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")

static func skin(color: Color, edge: Color, energy: float = 1.2) -> ShaderMaterial:
	var result: ShaderMaterial = ShaderMaterial.new()
	result.resource_local_to_scene = true
	result.shader = load("res://assets/shaders/vfx/spell_sacred_surface.gdshader")
	result.set_shader_parameter("tint", color)
	result.set_shader_parameter("edge", edge)
	result.set_shader_parameter("energy", energy)
	return result

static func leaf(b: Tools, label: String, points: Array[Vector3], width: float,
		color: Color, edge: Color) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in points.size() - 1:
		var tangent: Vector3 = (points[index + 1] - points[index]).normalized()
		var side: Vector3 = tangent.cross(Vector3.FORWARD).normalized()
		if side.length_squared() < 0.1:
			side = tangent.cross(Vector3.UP).normalized()
		for corner: Vector2i in [Vector2i(0,0), Vector2i(0,1), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(1,0)]:
			var t: float = float(index + corner.x) / (points.size() - 1)
			var breadth: float = pow(maxf(0.0, sin(t * PI)), 0.65) * width
			surface.set_uv(Vector2(t, corner.y))
			surface.add_vertex(points[index + corner.x] + side * (corner.y - 0.5) * breadth)
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(), color, 0, false)
	node.material_override = skin(color, edge)
	return node

static func shield(b: Tools, label: String, angle: float, color: Color) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in 16:
		for corner: Vector2i in [Vector2i(0,0), Vector2i(0,1), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(1,0)]:
			var u: float = (index + corner.x) / 16.0
			var azimuth: float = angle + (u - 0.5) * 1.38
			var top: float = 1.12 + 0.20 * sin(u * PI)
			var bottom: float = 0.08 + 0.37 * absf(u - 0.5) * 2.0
			surface.set_uv(Vector2(u, corner.y))
			surface.add_vertex(Vector3(cos(azimuth) * 0.91, lerpf(bottom, top, corner.y), sin(azimuth) * 0.91))
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(), color, 0, false)
	var material: ShaderMaterial = skin(color, Color(0.008, 0.025, 0.09, 0.8), 1.35)
	material.set_shader_parameter("panel", true)
	node.material_override = material
	return node

static func stroke(b: Tools, label: String, points: Array[Vector3], radius: float,
		color: Color, delay: float, duration: float, drift: Vector3 = Vector3.ZERO) -> void:
	for layer: int in 2:
		var node: MeshInstance3D = b.tube(label + str(layer), points,
			radius * (2.0 if layer == 0 else 1.0),
			Color(color.r * 0.13, color.g * 0.13, color.b * 0.20, 0.6) if layer == 0 else color,
			0.0 if layer == 0 else 1.1)
		if layer == 0:
			var material: StandardMaterial3D = node.material_override as StandardMaterial3D
			material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			material.render_priority = -1
		b.motion(node, delay, duration, drift, Vector3.ZERO, 0.6)
		b.key(node, "scale", delay + 0.035, Vector3.ONE)

static func star(b: Tools, label: String, backing: bool) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size: float = 1.10 if backing else 1.0
	for side: int in 2:
		for index: int in 8:
			var vertices: Array[Vector3] = [Vector3(0,0,0.08 if side == 0 else -0.08)]
			for corner: int in 2:
				var point: int = (index + corner) % 8
				var angle: float = point * PI / 4.0
				var radius: float = 1.0 if point % 2 == 0 else 0.27
				vertices.append(Vector3(cos(angle) * 0.48, sin(angle) * 0.58, 0) * radius)
			for corner: int in 3:
				surface.set_color(Color.WHITE if corner == 0 else Color(0.8,0.61,0.22))
				surface.add_vertex(vertices[corner] * size)
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(),
		Color(0.20,0.08,0.015,0.75) if backing else Color(1,0.91,0.48), 0.0 if backing else 0.6, false)
	var material: StandardMaterial3D = node.material_override as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.render_priority = -1 if backing else 0
	return node

static func animate_surface(b: Tools, node: MeshInstance3D, delay: float, duration: float,
		drift: Vector3, turn: Vector3 = Vector3.ZERO, growth: float = 0.6) -> void:
	b.motion(node, delay, duration, drift, turn, growth)
	b.key(node, "material_override:shader_parameter/age", delay, 0.0)
	b.key(node, "material_override:shader_parameter/age", delay + duration, 1.0)

static func ground(b: Tools, color: Color) -> void:
	var anchor: Node3D = Node3D.new()
	anchor.name = "Ground"
	b.root.add_child(anchor)
	for index: int in 4:
		var angle: float = index * PI * 0.5 + 0.3
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var node: MeshInstance3D = b.tube("GroundContact" + str(index),
			[direction * 0.20, direction * 0.37, direction * 0.46], 0.018, color, 0.6)
		node.reparent(anchor, false)
		node.position.y = 0.035
		b.motion(node, 0.025 + index * 0.015, 0.33, direction * 0.10, Vector3.ZERO, 0.25)
