extends RefCounted
## Spell-specific timing and shapes for the next combat coverage batch.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Sacred = preload("res://tools/vfx/spells/sacred_shapes.gd")

static func holy_light(b: Tools) -> void:
	var gold: Color = Color(1.0,0.74,0.20)
	# A horizontal burning ray has a short contact, then six outward curling tongues.
	var path: Array[Vector3] = [Vector3(-1.65,0.38,0.10), Vector3(-0.85,0.24,0.10), Vector3(-0.08,0.10,0.10), Vector3(0.48,0.02,0.10)]
	for layer: int in 3:
		var color: Color = [Color(0.22,0.045,0.015), gold, Color(1,0.98,0.78)][layer]
		var ray: MeshInstance3D = b.tube("HolyRay" + str(layer), path,
			[0.13,0.09,0.052][layer], color, 0)
		set_material(b, ray, color, [0.0,0.8,1.5][layer], layer - 1)
		b.motion(ray, 0.0, 0.26, Vector3(0.26,-0.05,0), Vector3.ZERO, 0.16)
		b.key(ray, "scale", 0.025, Vector3.ONE)
		b.key(ray, "scale", 0.12, Vector3.ONE)
	b.flash("HolyContact", Vector3.ZERO, Color(1,0.98,0.72), 0.025, 0.20)
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + 0.2
		var radial: Vector3 = Vector3(cos(angle),sin(angle),sin(angle * 2.0) * 0.25)
		var tangent: Vector3 = Vector3(-sin(angle),cos(angle),0)
		var points: Array[Vector3] = [radial * 0.12, radial * 0.36 + tangent * 0.08,
			radial * 0.70 + tangent * 0.16, radial * 0.94 + tangent * 0.05,
			radial * 0.95 - tangent * 0.13]
		var tongue: MeshInstance3D = Sacred.leaf(b, "HolyFlame" + str(index), points,
			0.29, Color(1,0.61 + index * 0.035,0.12), Color(0.28,0.045,0.015))
		Sacred.animate_surface(b, tongue, 0.07 + index * 0.012, 0.55,
			radial * 0.19 + Vector3.UP * 0.12, Vector3(0,0,0.18), 0.60)
	residue(b, "HolyEmbers", gold, 0.30, Vector3(0,0.07,0), 12, Vector3(0,0.16,0))
	b.light("HolyLight", Color(1,0.83,0.42), 0.02, 0.60, Vector3.ZERO)

static func admonishing_ray(b: Tools) -> void:
	var gold: Color = Color(1,0.83,0.40)
	# The ray ends abruptly at a curved stopping face, then recoils into two small arcs.
	var path: Array[Vector3] = [Vector3(-1.10,0.22,0.16), Vector3(-0.54,0.14,0.16), Vector3(0.03,0.06,0.16)]
	for layer: int in 2:
		var ray: MeshInstance3D = b.tube("AdmonitionRay" + str(layer), path,
			0.095 if layer == 0 else 0.052, gold, 0)
		set_material(b, ray, Color(0.20,0.085,0.025) if layer == 0 else Color(1,0.97,0.76), 0.0 if layer == 0 else 0.9, layer - 1)
		b.motion(ray, 0.0, 0.16, Vector3(0.16,-0.02,0), Vector3.ZERO, 0.05)
		b.key(ray, "scale", 0.025, Vector3.ONE)
	for side: int in 2:
		var sign_x: float = -1.0 if side == 0 else 1.0
		var points: Array[Vector3] = []
		for step: int in 17:
			var t: float = step / 16.0
			var angle: float = -1.18 + t * 2.36
			points.append(Vector3(sign_x * (0.22 + cos(angle) * 0.48), sin(angle) * 0.74 + 0.10, sin(t * PI) * 0.15))
		for layer: int in 2:
			var arc: MeshInstance3D = b.tube("AdmonitionStop%d_%d" % [side,layer], points,
				0.105 if layer == 0 else 0.065, gold, 0)
			set_material(b, arc, Color(0.20,0.085,0.025) if layer == 0 else Color(1,0.93,0.62), 0.0 if layer == 0 else 0.8, layer - 1)
			b.motion(arc, 0.02 + side * 0.025, 0.44, Vector3(sign_x * 0.13,0,0), Vector3(0,sign_x * 0.24,0), 0.42)
			b.key(arc, "scale", 0.075 + side * 0.025, Vector3.ONE)
	var stop: MeshInstance3D = b.tube("AdmonitionContact", [Vector3(0,-0.25,0.18),Vector3(0,0.36,0.18)], 0.085, Color(1,0.97,0.76), 0.6)
	b.motion(stop, 0.025, 0.17, Vector3.ZERO, Vector3.ZERO, 0.15)
	residue(b, "AdmonitionDust", gold, 0.20, Vector3.ZERO, 6, Vector3(0,-0.06,0))
	b.light("AdmonitionLight", gold, 0.025, 0.23, Vector3.ZERO)

static func sudden_blight(b: Tools) -> void:
	var faded: Color = Color(0.43,0.48,0.19)
	var ground: Node3D = Node3D.new()
	ground.name = "Ground"
	b.root.add_child(ground)
	# Upright fronds wilt outward in sequence. No inward pull or central void.
	for index: int in 8:
		var angle: float = index * TAU / 8.0 + 0.15
		var radial: Vector3 = Vector3(cos(angle),0,sin(angle))
		var tangent: Vector3 = Vector3(-sin(angle),0,cos(angle))
		var frond: MeshInstance3D = wilt_frond(b, "BlightedFrond" + str(index), radial, tangent)
		frond.reparent(ground, false)
		var delay: float = 0.015 + index * 0.018
		Sacred.animate_surface(b, frond, delay, 0.62, radial * 0.40, Vector3.ZERO, 0.7)
		b.key(frond, "scale", delay + 0.055, Vector3.ONE)
		b.key(frond, "scale", delay + 0.26, Vector3(1.10,0.50,1.10))
		b.key(frond, "scale", delay + 0.62, Vector3(1.18,0.08,1.18))
		b.key(frond, "material_override:shader_parameter/tint", delay, faded)
		b.key(frond, "material_override:shader_parameter/tint", delay + 0.22, Color(0.26,0.20,0.08))
	residue(b, "BlightAsh", Color(0.34,0.24,0.10), 0.29, Vector3(0,0.27,0), 16, Vector3(0,-0.32,0))
	b.light("BlightLight", Color(0.64,0.69,0.31), 0.025, 0.16, Vector3(0,0.25,0))

static func wilt_frond(b: Tools, label: String, radial: Vector3, tangent: Vector3) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment: int in 12:
		for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(1,0)]:
			var t: float = (segment + corner.x) / 12.0
			var arch: float = sin(t * PI)
			var center: Vector3 = radial * (0.16 + t * 0.99) + Vector3.UP * (0.025 + arch * 0.30)
			center += tangent * sin(t * TAU) * 0.055
			surface.set_uv(Vector2(t, corner.y))
			surface.add_vertex(center + tangent * (corner.y - 0.5) * arch * 0.19)
	surface.generate_normals()
	var node: MeshInstance3D = b.mesh(label, surface.commit(), Color.WHITE, 0, false)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.resource_local_to_scene = true
	material.shader = load("res://assets/shaders/vfx/spell_sacred_decay.gdshader")
	node.material_override = material
	return node

static func set_material(b: Tools, node: MeshInstance3D, color: Color, energy: float, priority: int) -> void:
	var material: StandardMaterial3D = b.material(color, energy, false)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.render_priority = priority
	node.material_override = material

static func residue(b: Tools, label: String, color: Color, delay: float, position: Vector3, count: int, gravity: Vector3) -> void:
	var particles: GPUParticles3D = b.particles(label, "explosions/explosion_light", "Sparks", count,
		delay, 0.50, color, Vector2(0.018,0.032), Vector2(0.10,0.25), gravity)
	particles.position = position
