extends RefCounted
## Build-time timeline and geometry helpers. Playback uses exported paths and AnimationPlayer.
const STOCK: String = "res://PolyBlocks/EffectBlocks/assets/"
var root: Node3D
var animation: Animation = Animation.new()
var tracks: Dictionary = {}

func _init(label: String) -> void:
	root = Node3D.new()
	root.name = label
	animation.length = 0.1

func key(node: Node, property: String, time: float, value: Variant, discrete: bool = false) -> void:
	var path: String = String(root.get_path_to(node)) + ":" + property
	if not tracks.has(path):
		var track: int = animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track, NodePath(path))
		if discrete:
			animation.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
		tracks[path] = track
	animation.track_insert_key(int(tracks[path]), time, value)
	animation.length = maxf(animation.length, time)

func material(color: Color, emission: float, additive: bool = true) -> StandardMaterial3D:
	var result: StandardMaterial3D = StandardMaterial3D.new()
	result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	result.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if additive else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	result.vertex_color_use_as_albedo = true
	result.albedo_color = color
	result.roughness = 0.95
	result.emission_enabled = emission > 0
	result.emission = color
	result.emission_energy_multiplier = emission
	return result

func mesh(label: String, shape: Mesh, color: Color, emission: float, additive: bool = true) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = label
	node.mesh = shape
	node.material_override = material(color, emission, additive)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return node

func ribbon(label: String, points: Array[Vector3], width: float, color: Color, emission: float,
		phase: float = 0.0, additive: bool = true, taper: float = 0.92) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in points.size() - 1:
		var t: float = float(index) / (points.size() - 1)
		var next_t: float = float(index + 1) / (points.size() - 1)
		var a: Vector3 = Vector3(cos(phase + t), 0.1, sin(phase + t)).normalized() * width * (1.0 - t * taper)
		var b: Vector3 = Vector3(cos(phase + next_t), 0.1, sin(phase + next_t)).normalized() * width * (1.0 - next_t * taper)
		for vertex: Vector3 in [points[index] - a, points[index] + a, points[index + 1] + b,
				points[index] - a, points[index + 1] + b, points[index + 1] - b]:
			surface.set_color(Color(1, 1, 1, 0.9))
			surface.add_vertex(vertex)
	surface.generate_normals()
	return mesh(label, surface.commit(), color, emission, additive)

func tube(label: String, points: Array[Vector3], radius: float, color: Color, emission: float) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in points.size() - 1:
		var direction: Vector3 = (points[index + 1] - points[index]).normalized()
		var side: Vector3 = direction.cross(Vector3.UP if absf(direction.y) < 0.95 else Vector3.FORWARD).normalized()
		var other: Vector3 = direction.cross(side).normalized()
		for face: int in 4:
			var a: float = face * PI * 0.5
			var b: float = a + PI * 0.5
			var offset_a: Vector3 = (side * cos(a) + other * sin(a)) * radius
			var offset_b: Vector3 = (side * cos(b) + other * sin(b)) * radius
			var vertices: Array[Vector3] = [points[index] + offset_a, points[index] + offset_b, points[index + 1] + offset_b,
					points[index] + offset_a, points[index + 1] + offset_b, points[index + 1] + offset_a]
			for corner: int in 6:
				var center: Vector3 = points[index + (1 if corner in [2, 4, 5] else 0)]
				surface.set_uv(Vector2(center.x, center.y))
				surface.set_uv2(Vector2(center.z, 0))
				var value: float = 1.0 - face * 0.1
				surface.set_color(Color(value, value, value, 0.9))
				surface.add_vertex(vertices[corner])
	surface.generate_normals()
	return mesh(label, surface.commit(), color, emission)

func motion(node: MeshInstance3D, delay: float, duration: float, drift: Vector3,
		turn: Vector3 = Vector3.ZERO, growth: float = 1.25) -> void:
	node.visible = false
	key(node, "visible", 0, false, true)
	key(node, "visible", delay, true, true)
	key(node, "visible", delay + duration, false, true)
	key(node, "position", delay, node.position)
	key(node, "position", delay + duration, node.position + drift)
	key(node, "rotation", delay, node.rotation)
	key(node, "rotation", delay + duration, node.rotation + turn)
	key(node, "scale", delay, Vector3.ONE * 0.2)
	key(node, "scale", delay + minf(0.08, duration * 0.2), Vector3.ONE)
	key(node, "scale", delay + duration, Vector3.ONE * growth)
	key(node, "transparency", delay, 1.0)
	key(node, "transparency", delay + 0.035, 0.0)
	key(node, "transparency", delay + duration * 0.5, 0.1)
	key(node, "transparency", delay + duration, 1.0)

func spindle(label: String, points: Array[Vector3], width: float, color: Color, emission: float) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in points.size() - 1:
		var t: float = float(index) / (points.size() - 1)
		var next_t: float = float(index + 1) / (points.size() - 1)
		var radius: float = maxf(0.001, sin(t * PI) * pow(1.0 - t, 0.65) * width)
		var next_radius: float = maxf(0.001, sin(next_t * PI) * pow(1.0 - next_t, 0.65) * width)
		for face: int in 8:
			var a: Vector3 = Vector3(cos(face * TAU / 8), 0, sin(face * TAU / 8))
			var b: Vector3 = Vector3(cos((face + 1) * TAU / 8), 0, sin((face + 1) * TAU / 8))
			var vertices: Array[Vector3] = [points[index] + a * radius, points[index] + b * radius, points[index + 1] + b * next_radius,
				points[index] + a * radius, points[index + 1] + b * next_radius, points[index + 1] + a * next_radius]
			var uvs: Array[Vector2] = [Vector2(face / 8.0, t), Vector2((face + 1) / 8.0, t), Vector2((face + 1) / 8.0, next_t),
				Vector2(face / 8.0, t), Vector2((face + 1) / 8.0, next_t), Vector2(face / 8.0, next_t)]
			for corner: int in 6:
				var value: float = 0.65 + 0.35 * sin(face * TAU / 8 + 0.5)
				surface.set_color(Color(value, value, value, 1))
				surface.set_uv(uvs[corner])
				surface.add_vertex(vertices[corner])
	surface.generate_normals()
	return mesh(label, surface.commit(), color, emission, false)

func flash(label: String, position: Vector3, color: Color, delay: float, size: float) -> void:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = size
	sphere.height = size * 2
	sphere.radial_segments = 10
	sphere.rings = 5
	var node: MeshInstance3D = mesh(label, sphere, color, 3.0)
	node.position = position
	motion(node, delay, 0.14, Vector3.UP * 0.08, Vector3.ZERO, 0.05)

func light(label: String, color: Color, delay: float, energy: float, position: Vector3) -> void:
	var node: OmniLight3D = OmniLight3D.new()
	node.name = label
	node.light_color = color
	node.light_energy = 0
	node.omni_range = 2.6
	node.shadow_enabled = false
	node.position = position
	root.add_child(node)
	key(node, "light_energy", 0, 0.0)
	key(node, "light_energy", delay, 0.0)
	key(node, "light_energy", delay + 0.03, energy)
	key(node, "light_energy", delay + 0.23, 0.0)

func particles(label: String, scene: String, part: String, count: int, delay: float, lifetime: float,
		color: Color, size: Vector2, speed: Vector2, gravity: Vector3, additive: bool = true) -> GPUParticles3D:
	var packed: PackedScene = load(STOCK + scene + ".tscn") as PackedScene
	var original: Node = packed.instantiate()
	var source: Node = original if part.is_empty() else original.get_node(NodePath(part))
	var node: GPUParticles3D = source.duplicate(0) as GPUParticles3D
	original.free()
	for child: Node in node.get_children():
		child.free()
	node.sub_emitter = NodePath()
	node.name = label
	node.transform = Transform3D.IDENTITY
	node.amount = count
	node.lifetime = lifetime
	node.one_shot = true
	node.explosiveness = 0.95
	node.set_meta("timeline_emitter", true)
	var process: ParticleProcessMaterial = node.process_material.duplicate(true) as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.24
	process.direction = Vector3.UP
	process.spread = 100
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.gravity = gravity
	process.scale_min = size.x
	process.scale_max = size.y
	process.emission_curve = null
	process.alpha_curve = null
	process.color = Color.WHITE
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.18, 0.65, 1.0])
	ramp.colors = PackedColorArray([color.lightened(0.35), color, color.darkened(0.3), Color(color.r, color.g, color.b, 0)])
	var texture: GradientTexture1D = GradientTexture1D.new()
	texture.gradient = ramp
	process.color_ramp = texture
	node.process_material = process
	var drawing: StandardMaterial3D = material(Color.WHITE, 0.7 if additive else 0, additive)
	drawing.emission = color
	drawing.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	drawing.billboard_keep_scale = true
	node.material_override = drawing
	root.add_child(node)
	key(node, "emitting", 0, false, true)
	key(node, "emitting", delay, true, true)
	key(node, "emitting", delay + 0.15, false, true)
	return node

func finish() -> Node3D:
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation("play", animation)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "LayersAnim"
	player.add_animation_library("", library)
	root.add_child(player)
	return root
