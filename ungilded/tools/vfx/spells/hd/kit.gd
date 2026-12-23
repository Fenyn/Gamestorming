extends RefCounted
## Builds HD-2D effect scenes from eroding particles, light pools, bands and facets.
## Sizes are metres at the feet of a 1.5 m hero. One AnimationPlayer owns all timing.
const DIR: String = "res://scenes/fx/spells/hd/"
var root: Node3D
var animation: Animation = Animation.new()
var tracks: Dictionary = {}
var noise: Texture2D = load(DIR + "noise.res")

func _init(label: String) -> void:
	root = Node3D.new()
	root.name = label
	animation.length = 0.1

func key(node: Node, property: String, time: float, value: Variant, ease_power: float = 1.0, discrete: bool = false) -> void:
	var path: String = String(root.get_path_to(node)) + ":" + property
	if not tracks.has(path):
		var track: int = animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track, NodePath(path))
		if discrete:
			animation.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
		tracks[path] = track
	animation.track_insert_key(int(tracks[path]), time, value, ease_power)
	animation.length = maxf(animation.length, time)

## Keys are [time, value] or [time, value, ease]. Ease below 1 leaves fast and settles.
func curve(node: Node, property: String, keys: Array) -> void:
	for entry: Array in keys:
		key(node, property, float(entry[0]), entry[1], float(entry[2]) if entry.size() > 2 else 1.0)

func param(node: Node, parameter: String, keys: Array) -> void:
	curve(node, "material_override:shader_parameter/" + parameter, keys)

func shader(file: String, values: Dictionary) -> ShaderMaterial:
	var result: ShaderMaterial = ShaderMaterial.new()
	result.shader = load(DIR + file + ".gdshader")
	result.resource_local_to_scene = true
	# Above the veil that darkens the board (SpellVeil.EffectPriority).
	result.render_priority = 10
	if file != "mote":
		result.set_shader_parameter("noise", noise)
	for name: String in values:
		result.set_shader_parameter(name, values[name])
	return result

func add(label: String, shape: Mesh, drawing: Material, parent: Node3D = null) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = label
	node.mesh = shape
	node.material_override = drawing
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4.0
	(parent if parent != null else root).add_child(node)
	return node

static func ramp(stops: Array) -> GradientTexture1D:
	var gradient: Gradient = Gradient.new()
	var offsets: PackedFloat32Array = []
	var colors: PackedColorArray = []
	for stop: Array in stops:
		offsets.append(float(stop[0]))
		colors.append(stop[1])
	gradient.offsets = offsets
	gradient.colors = colors
	var texture: GradientTexture1D = GradientTexture1D.new()
	texture.gradient = gradient
	texture.width = 64
	return texture

static func fade(points: Array) -> CurveTexture:
	var shape: Curve = Curve.new()
	shape.max_value = 2.0
	for point: Array in points:
		shape.add_point(Vector2(float(point[0]), float(point[1])))
	var texture: CurveTexture = CurveTexture.new()
	texture.width = 64
	texture.curve = shape
	return texture

func pool(label: String, radius: float, tint: Color, core: Color, energy: float, keys: Array, falloff: float = 1.7) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	var node: MeshInstance3D = add(label, quad, shader("glow", {"tint": tint, "core": tint.lerp(core, 0.3), "core_size": 0.7, "energy": energy * 0.17, "falloff": falloff}))
	node.position.y = 0.035
	param(node, "amount", keys)
	return node

## What stays on the floor afterwards. glow keys light its veins, amount keys show the stain.
func mark(label: String, radius: float, stain: Color, vein: Color, energy: float, amount: Array, glow: Array, options: Dictionary = {}) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	var values: Dictionary = {"stain": stain, "vein": vein, "energy": energy, "cells": radius * 2.0 * 26.0}
	values.merge(options, true)
	var node: MeshInstance3D = add(label, quad, shader("mark", values))
	node.position.y = 0.025
	node.material_override.render_priority = 9
	param(node, "amount", amount)
	param(node, "glow", glow)
	return node

func halo(label: String, radius: float, height: float, tint: Color, core: Color, energy: float, keys: Array,
		falloff: float = 2.2, rays: float = 0.0, pull: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	var node: MeshInstance3D = add(label, quad, shader("glow", {"tint": tint, "core": core, "energy": energy * 0.3,
		"falloff": falloff, "face_camera": true, "ray_strength": rays, "camera_pull": pull}), parent)
	node.position.y = height
	param(node, "amount", keys)
	return node

## A flat strip around the Y axis; tilt the node to stand it up.
func band(label: String, radius: float, width: float, tint: Color, core: Color, energy: float, options: Dictionary = {},
		arc: float = TAU, parent: Node3D = null) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 72
	for index: int in steps:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var along: float = (index + corner.x) / steps
			var reach: float = radius + (corner.y - 0.5) * width
			surface.set_uv(Vector2(along, corner.y))
			surface.add_vertex(Vector3(cos(along * arc) * reach, 0, sin(along * arc) * reach))
	surface.generate_normals()
	var values: Dictionary = {"tint": tint, "core": core, "energy": energy}
	values.merge(options, true)
	return add(label, surface.commit(), shader("band", values), parent)

func column(label: String, width: float, height: float, colors: GradientTexture1D, energy: float, options: Dictionary = {}) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(width, height)
	quad.center_offset = Vector3(0, height * 0.5, 0)
	var values: Dictionary = {"ramp": colors, "energy": energy}
	values.merge(options, true)
	return add(label, quad, shader("column", values))

## A pointed prism with uneven faces, base at the origin, tip up.
func crystal(label: String, height: float, width: float, seed_value: int, values: Dictionary, sides: int = 5, blunt: bool = false) -> MeshInstance3D:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	var rings: Array = []
	var levels: Array = [[-0.05, 0.75], [0.28, 1.0], [0.68, 0.72], [1.0, 0.0]] if not blunt else [[-0.5, 0.0], [-0.22, 0.85], [0.2, 1.0], [0.5, 0.0]]
	for level: Array in levels:
		var ring: Array[Vector3] = []
		for side: int in sides:
			var angle: float = side * TAU / sides + random.randf_range(-0.22, 0.22)
			var reach: float = float(level[1]) * width * random.randf_range(0.75, 1.15)
			ring.append(Vector3(cos(angle) * reach, float(level[0]) * height + random.randf_range(-0.05, 0.05) * height * signf(float(level[1])), sin(angle) * reach))
		rings.append(ring)
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level: int in rings.size() - 1:
		for side: int in sides:
			var next: int = (side + 1) % sides
			for vertex: Vector3 in [rings[level][side], rings[level + 1][side], rings[level + 1][next],
					rings[level][side], rings[level + 1][next], rings[level][next]]:
				surface.set_uv(Vector2(0, vertex.y / height))
				surface.add_vertex(vertex)
	surface.generate_normals()
	return add(label, surface.commit(), shader("crystal", values))

func light(label: String, color: Color, reach: float, position: Vector3, keys: Array) -> OmniLight3D:
	var node: OmniLight3D = OmniLight3D.new()
	node.name = label
	node.light_color = color
	node.light_energy = 0.0
	node.omni_range = reach
	node.omni_attenuation = 0.9
	node.position = position
	root.add_child(node)
	curve(node, "light_energy", keys)
	return node

## Options: from (sphere, ring, box), radius, inner, height, direction, spread, speed, gravity, damping,
## radial, scale, spin, stretch, stream (emit over the whole lifetime), local, turbulence.
func emit(label: String, count: int, delay: float, lifetime: float, size: Vector2, drawing: ShaderMaterial,
		options: Dictionary = {}, parent: Node3D = null) -> GPUParticles3D:
	var node: GPUParticles3D = GPUParticles3D.new()
	node.name = label
	node.amount = count
	node.lifetime = lifetime
	node.one_shot = true
	node.explosiveness = 0.0 if options.get("stream", false) else float(options.get("burst", 0.94))
	node.randomness = 0.35
	node.fixed_fps = 60
	node.set_meta("timeline_emitter", true)
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	match String(options.get("from", "sphere")):
		"ring":
			process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			process.emission_ring_axis = Vector3.UP
			process.emission_ring_radius = float(options.get("radius", 0.5))
			process.emission_ring_inner_radius = float(options.get("inner", 0.0))
			process.emission_ring_height = float(options.get("height", 0.05))
		"shell":
			process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
			process.emission_sphere_radius = float(options.get("radius", 0.5))
		_:
			process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			process.emission_sphere_radius = float(options.get("radius", 0.2))
	process.emission_shape_offset = options.get("offset", Vector3.ZERO)
	process.direction = options.get("direction", Vector3.UP)
	process.spread = float(options.get("spread", 180.0))
	process.flatness = float(options.get("flatness", 0.0))
	var speed: Vector2 = options.get("speed", Vector2.ZERO)
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.gravity = options.get("gravity", Vector3.ZERO)
	var damping: Vector2 = options.get("damping", Vector2.ZERO)
	process.damping_min = damping.x
	process.damping_max = damping.y
	var radial: Vector2 = options.get("radial", Vector2.ZERO)
	if radial != Vector2.ZERO:
		process.radial_velocity_min = radial.x
		process.radial_velocity_max = radial.y
		if options.has("radial_curve"):
			process.radial_velocity_curve = fade(options["radial_curve"])
	process.angle_min = -180.0 if options.get("spin", true) else 0.0
	process.angle_max = 180.0 if options.get("spin", true) else 0.0
	var turn: float = float(options.get("turn", 0.0))
	process.angular_velocity_min = -turn
	process.angular_velocity_max = turn
	process.scale_min = size.x
	process.scale_max = size.y
	process.scale_curve = fade(options.get("scale", [[0, 0.3], [0.15, 1.0], [1, 0.0]]))
	process.color = options.get("color", Color.WHITE)
	if options.has("fade"):
		process.alpha_curve = fade(options["fade"])
	if options.has("turbulence"):
		process.turbulence_enabled = true
		process.turbulence_noise_strength = float(options["turbulence"])
		process.turbulence_noise_scale = 2.0
		process.turbulence_influence_min = 0.05
		process.turbulence_influence_max = 0.15
	node.process_material = process
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	if options.has("stretch"):
		quad.size = Vector2(1.0 / float(options["stretch"]), 1.0)
		node.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		drawing.set_shader_parameter("face_camera", false)
	node.draw_pass_1 = quad
	node.material_override = drawing
	node.set_meta("world", not options.get("local", true))
	(parent if parent != null else root).add_child(node)
	key(node, "emitting", 0.0, false, 1.0, true)
	key(node, "emitting", delay, true, 1.0, true)
	return node

func tail(label: String, length: float, width: float, tint: Color, core: Color, energy: float, parent: Node3D) -> MeshInstance3D:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in 8:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var back: float = (index + corner.y) / 8.0
			surface.set_uv(Vector2(corner.x, back))
			surface.add_vertex(Vector3(corner.x * 2.0 - 1.0, 0, back * length))
	return add(label, surface.commit(), shader("tail", {"tint": tint, "core": core, "energy": energy, "width": width}), parent)

func motes(shape: int, tint: Color, core: Color, energy: float, twinkle: float = 0.0) -> ShaderMaterial:
	return shader("mote", {"shape": shape, "tint": tint, "core": core, "energy": energy, "twinkle": twinkle})

## Moves a node under another one and takes its keys along.
func hang(node: Node3D, parent: Node3D) -> void:
	var before: String = String(root.get_path_to(node)) + ":"
	node.reparent(parent, false)
	var after: String = String(root.get_path_to(node)) + ":"
	for path: String in tracks.keys():
		if path.begins_with(before):
			var moved: String = after + path.trim_prefix(before)
			animation.track_set_path(int(tracks[path]), NodePath(moved))
			tracks[moved] = tracks[path]
			tracks.erase(path)

func finish() -> Node3D:
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation("play", animation)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "LayersAnim"
	player.add_animation_library("", library)
	root.add_child(player)
	return root
