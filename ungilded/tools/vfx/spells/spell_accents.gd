extends RefCounted
## Build-time mesh accents. Stock effects still supply the particles and ground layers.

static func add(effect: Node3D, family: String, source_scale: float) -> void:
	if family not in ["electric", "boon", "mental", "ward", "frost", "force", "vitality", "wind", "water", "growth"]:
		return
	var accent: Node3D = Node3D.new()
	accent.name = "Accent"
	var correction: Vector3 = Vector3.ONE / effect.scale / source_scale
	accent.scale = correction
	effect.add_child(accent)
	match family:
		"growth":
			for vine: int in 3:
				for index: int in 10:
					var a: float = index * 0.55 + vine * TAU / 3.0
					var b: float = a + 0.55
					segment(accent, Vector3(cos(a) * 0.38, 0.04 + index * 0.06, sin(a) * 0.38),
						Vector3(cos(b) * 0.38, 0.1 + index * 0.06, sin(b) * 0.38),
						0.025, Color(0.22, 0.65, 0.12) if vine != 1 else Color(0.3, 0.19, 0.07), 0.5)
		"frost":
			for index: int in 5:
				var angle: float = TAU * index / 5.0
				var base: Vector3 = Vector3(cos(angle), 0, sin(angle)) * 0.2
				spike(accent, base, base + Vector3(cos(angle) * 0.16, 0.45, sin(angle) * 0.16), 0.075, Color(0.4, 0.8, 1.0))
		"force":
			for side: float in [-1.0, 0.0, 1.0]:
				segment(accent, Vector3(side * 0.4, 0.8, -0.1), Vector3(0, 0.25, 0), 0.025, Color(0.8, 0.3, 1.0), 2.5)
		"vitality":
			segment(accent, Vector3(-0.3, 0.9, 0), Vector3(0.3, 0.1, 0), 0.035, Color(1.0, 0.82, 0.4), 3.0)
			star(accent, Vector3(0, 0.5, 0), 0.23, Color(1.0, 0.9, 0.6))
		"wind":
			for band: int in 2:
				for index: int in 9:
					var a: float = index * 0.22 + band * PI
					var b: float = a + 0.22
					segment(accent, Vector3(cos(a) * 0.55, 0.2 + band * 0.22, sin(a) * 0.55),
						Vector3(cos(b) * 0.55, 0.2 + band * 0.22, sin(b) * 0.55), 0.014, Color(0.65, 0.85, 0.9), 1.5)
		"water":
			for side: float in [-1.0, 1.0]:
				segment(accent, Vector3(side * 0.35, 0.1, 0.3), Vector3(side * 0.5, 0.95, 0.3),
					0.2, Color(0.16, 0.65, 1.0), 1.5)
			for index: int in 7:
				var angle: float = TAU * index / 7.0
				var base: Vector3 = Vector3(cos(angle), 0, sin(angle)) * 0.75
				spike(accent, base, base + Vector3(cos(angle) * 0.18, 1.1, sin(angle) * 0.18), 0.085, Color(0.15, 0.55, 0.95))
		"electric":
			var points: Array[Vector3] = [Vector3(-0.18, 1.05, 0), Vector3(0.12, 0.64, 0),
				Vector3(-0.12, 0.64, 0), Vector3(0.17, 0.1, 0)]
			for index: int in points.size() - 1:
				segment(accent, points[index], points[index + 1], 0.052, Color(0.08, 0.4, 1.0), 2.5)
				segment(accent, points[index], points[index + 1], 0.018, Color(0.7, 0.95, 1.0), 4.0)
			segment(accent, points[1], Vector3(0.48, 0.87, 0), 0.024, Color(0.2, 0.65, 1.0), 3.0)
		"boon":
			star(accent, Vector3(0.18, 1.5, 0), 0.32, Color(1.0, 0.64, 0.12))
			star(accent, Vector3(-0.33, 1.15, 0), 0.09, Color(1.0, 0.86, 0.4))
			star(accent, Vector3(0.3, 1.53, 0), 0.075, Color(1.0, 0.86, 0.4))
		"mental":
			# Inward bars frame the stock eye and give the mental cue a jagged silhouette.
			for side: float in [-1.0, 1.0]:
				segment(accent, Vector3(side * 0.38, 0.78, 0), Vector3(side * 0.25, 0.52, 0),
					0.035, Color(0.7, 0.1, 0.8), 2.0)
				segment(accent, Vector3(side * 0.25, 0.52, 0), Vector3(side * 0.34, 0.3, 0),
					0.035, Color(0.4, 0.05, 0.55), 2.0)
		"ward":
			var shield: Array[Vector3] = [Vector3(-0.25, 1.3, 0), Vector3(0.25, 1.3, 0),
				Vector3(0.23, 0.95, 0), Vector3(0, 0.72, 0), Vector3(-0.23, 0.95, 0), Vector3(-0.25, 1.3, 0)]
			for index: int in shield.size() - 1:
				segment(accent, shield[index], shield[index + 1], 0.026, Color(0.4, 0.75, 1.0), 2.5)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "PulseLight"
	light.position.y = 0.5
	light.light_color = Color(0.25, 0.6, 1.0) if family in ["electric", "ward", "frost", "water", "wind"] else Color(1.0, 0.6, 0.15) if family in ["boon", "vitality"] else Color(0.6, 0.1, 0.8)
	if family == "growth":
		light.light_color = Color(0.3, 0.7, 0.1)
	light.light_energy = 0.8
	light.omni_range = 1.7
	light.shadow_enabled = false
	accent.add_child(light)
	animate(accent, correction, 0.5 if family == "electric" else 0.85)

static func material(color: Color, energy: float) -> StandardMaterial3D:
	var result: StandardMaterial3D = StandardMaterial3D.new()
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	result.albedo_color = color
	result.emission_enabled = true
	result.emission = color
	result.emission_energy_multiplier = energy
	return result

static func segment(parent: Node3D, start: Vector3, finish: Vector3, radius: float, color: Color, energy: float) -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = start.distance_to(finish)
	mesh.radial_segments = 5
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material(color, energy)
	if radius > 0.04:
		var outer: StandardMaterial3D = node.material_override as StandardMaterial3D
		outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		outer.albedo_color.a = 0.4
	parent.add_child(node)
	node.position = (start + finish) * 0.5
	node.quaternion = Quaternion(Vector3.UP, (finish - start).normalized())
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func spike(parent: Node3D, start: Vector3, finish: Vector3, radius: float, color: Color) -> void:
	segment(parent, start, finish, radius, color, 1.6)
	var node: MeshInstance3D = parent.get_child(parent.get_child_count() - 1) as MeshInstance3D
	var mesh: CylinderMesh = node.mesh as CylinderMesh
	mesh.top_radius = 0.005

static func star(parent: Node3D, position: Vector3, size: float, color: Color) -> void:
	segment(parent, position - Vector3.UP * size, position + Vector3.UP * size, size * 0.14, color, 2.0)
	segment(parent, position - Vector3.RIGHT * size * 0.65, position + Vector3.RIGHT * size * 0.65, size * 0.14, color, 2.0)

static func animate(accent: Node3D, scale: Vector3, duration: float, energy: float = 1.2) -> void:
	var animation: Animation = Animation.new()
	animation.length = duration
	var track: int = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath(".:scale"))
	animation.track_insert_key(track, 0.0, scale * 0.65)
	animation.track_insert_key(track, 0.06, scale)
	animation.track_insert_key(track, duration * 0.65, scale * 1.04)
	animation.track_insert_key(track, duration, scale * 0.001)
	track = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath("PulseLight:light_energy"))
	animation.track_insert_key(track, 0.0, energy)
	animation.track_insert_key(track, 0.25, 0.0)
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation("play", animation)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "AccentAnim"
	player.add_animation_library("", library)
	accent.add_child(player)
