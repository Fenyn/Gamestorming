extends RefCounted
## Reusable build-time shapes. AnimationPlayer owns every cast's clock.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")

static func crescent(b: Tools, label: String, radius: float, width: float, arc: float,
		color: Color, emission: float = 1.5, irregular: float = 0.0) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in 48:
		for corner: Vector2i in [Vector2i(0,0), Vector2i(0,1), Vector2i(1,1), Vector2i(0,0), Vector2i(1,1), Vector2i(1,0)]:
			var t: float = (index + corner.x) / 48.0
			var angle: float = t * arc
			var r: float = radius * (1.0 + irregular * sin(angle * 2.3) + irregular * 0.4 * sin(angle * 5.1)) + (corner.y - 0.5) * width
			surface.set_uv(Vector2(t, corner.y))
			surface.add_vertex(Vector3(cos(angle) * r, sin(angle) * r, sin(t * PI) * 0.15))
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(), color, emission, false)
	var skin: ShaderMaterial = ShaderMaterial.new()
	skin.resource_local_to_scene = true
	skin.shader = load("res://assets/shaders/vfx/spell_crescent.gdshader")
	skin.set_shader_parameter("rim", color)
	skin.set_shader_parameter("strength", emission)
	node.material_override = skin
	return node

static func ground(b: Tools, color: Color, inward: bool = false) -> void:
	var anchor: Node3D = Node3D.new()
	anchor.name = "Ground"
	b.root.add_child(anchor)
	for index: int in 3:
		var node: MeshInstance3D = crescent(b, "Footprint" + str(index), 0.45, 0.12,
			1.4 + index * 0.25, color, 1.2)
		node.reparent(anchor, false)
		node.position.y = 0.035
		node.rotation = Vector3(-PI / 2, index * 2.1, 0)
		b.motion(node, index * 0.025, 0.48, Vector3.ZERO, Vector3(0, 0.5, 0), 0.3 if inward else 1.65)
		if inward:
			b.key(node, "scale", index * 0.025, Vector3.ONE * 1.5)
			b.key(node, "scale", index * 0.025 + 0.08, Vector3.ONE * 1.3)

static func streak(b: Tools, label: String, points: Array[Vector3], radius: float,
		color: Color, delay: float, duration: float, link: bool = false) -> void:
	for layer: int in (3 if link else 2):
		var width: float = [4.2, 2.5, 1.0][layer] if link else (2.8 if layer == 0 else 1.0)
		var node: MeshInstance3D = b.tube(label + str(layer), points, radius * width,
			Color(color.r * 0.2, color.g * 0.3, color.b * 0.6, 0.5) if layer == 0 else color,
			0.35 if layer == 0 else 2.2)
		b.motion(node, delay, duration, Vector3.ZERO, Vector3.ZERO, 1)
		b.key(node, "scale", delay, Vector3.ONE)
		b.key(node, "transparency", delay, 0.0)
		if link:
			var skin: ShaderMaterial = ShaderMaterial.new()
			skin.resource_local_to_scene = true
			skin.shader = load("res://assets/shaders/vfx/spell_bolt.gdshader")
			skin.set_shader_parameter("tint", [Color(0.012,0.03,0.10,0.85), Color(0.1,0.45,1,0.55), color][layer])
			skin.set_shader_parameter("energy", [0.0, 1.1, 2.0][layer])
			skin.render_priority = layer
			node.material_override = skin
			b.key(node, "material_override:shader_parameter/dissolve", delay + duration * 0.35, 0.0)
			b.key(node, "material_override:shader_parameter/dissolve", delay + duration, 1.1)

static func flame_tongue(b: Tools, index: int, offset: Vector3, size: Vector2, backing: bool) -> void:
	var shape: QuadMesh = QuadMesh.new()
	shape.size = size * (1.25 if backing else 1.0)
	var flame: MeshInstance3D = b.mesh(("FlameBacking" if backing else "FlameTongue") + str(index), shape, Color.WHITE, 0)
	flame.position = offset
	var skin: ShaderMaterial = ShaderMaterial.new()
	skin.resource_local_to_scene = true
	skin.shader = load("res://assets/shaders/vfx/spell_flame.gdshader")
	skin.set_shader_parameter("seed", index * 7.73)
	skin.set_shader_parameter("heat", 0.9)
	skin.set_shader_parameter("lean", [0.32, -0.34, 0.18][index])
	skin.set_shader_parameter("backing", backing)
	skin.render_priority = -1 if backing else 0
	flame.material_override = skin
	var delay: float = 0.015 + index * 0.055
	var duration: float = 0.6 - index * 0.07
	b.motion(flame, delay, duration, offset * Vector3(0.6, 0, 0.6) + Vector3(0, 0.65, 0), Vector3.ZERO, 0.5)
	b.key(flame, "scale", delay + 0.07, Vector3(1, 0.65, 1))
	b.key(flame, "scale", delay + 0.18, Vector3(0.85, 1.15, 1))
	b.key(flame, "scale", delay + 0.38, Vector3(0.6, 1.3, 1))
	b.key(flame, "material_override:shader_parameter/age", delay, 0.0)
	b.key(flame, "material_override:shader_parameter/age", delay + duration, 1.0)

static func ground_embers(b: Tools) -> void:
	var anchor: Node3D = Node3D.new()
	anchor.name = "Ground"
	b.root.add_child(anchor)
	for index: int in 8:
		var angle: float = index * 2.4
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var ember: MeshInstance3D = b.tube("FloorEmber" + str(index),
			[direction * 0.2, direction * 0.35], 0.015, Color(1,0.32,0.02), 1.1)
		ember.reparent(anchor, false)
		ember.position.y = 0.035
		b.motion(ember, 0.03 + index * 0.015, 0.38, direction * 0.30, Vector3.ZERO, 0.2)
