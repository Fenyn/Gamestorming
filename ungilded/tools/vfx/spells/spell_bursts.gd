extends RefCounted
## Reusable impact waves and rune shapes, built around the stock scenes.
const Shapes = preload("res://tools/vfx/spells/spell_accents.gd")

static func add(effect: Node3D, family: String, source_scale: float) -> void:
	if family not in ["fire", "fire-burst", "sonic", "shadow-wave", "spirit", "runic"]:
		return
	var colors: Dictionary = {
		"fire": Color(1, 0.35, 0.04), "fire-burst": Color(1, 0.55, 0.08),
		"sonic": Color(1, 0.65, 0.85), "shadow-wave": Color(0.45, 0.08, 0.65),
		"spirit": Color(1, 0.85, 0.45), "runic": Color(0.3, 0.8, 1),
	}
	var color: Color = colors[family]
	var burst: Node3D = Node3D.new()
	burst.name = "ImpactWave"
	var correction: Vector3 = Vector3.ONE / effect.scale / source_scale
	burst.scale = correction
	effect.add_child(burst)
	if family in ["sonic", "shadow-wave"]:
		var source_mesh: MeshInstance3D = effect as MeshInstance3D
		var source_material: ShaderMaterial = source_mesh.get_active_material(0).duplicate(true) as ShaderMaterial
		source_material.set_shader_parameter("emission_color", Vector3(color.r, color.g, color.b))
		source_material.set_shader_parameter("emission_strength", 3.0)
		source_mesh.material_override = source_material
	match family:
		"fire", "fire-burst":
			ring(burst, 0.48 if family == "fire" else 0.85, 0.1, color, 0.0)
			ring(burst, 0.26, 0.22, Color(1, 0.85, 0.35), 0.7)
		"sonic":
			for index: int in 3:
				ring(burst, 0.4 + index * 0.25, 0.2 + index * 0.18, color, index * 0.25)
		"runic":
			ring(burst, 0.6, 0.08, color, 0.0)
			var rune: Array[Vector3] = [Vector3(0, 1.4, 0), Vector3(0.3, 1.05, 0),
				Vector3(0, 0.7, 0), Vector3(-0.3, 1.05, 0), Vector3(0, 1.4, 0)]
			for index: int in rune.size() - 1:
				Shapes.segment(burst, rune[index], rune[index + 1], 0.025, color, 3.0)
			Shapes.star(burst, Vector3(0, 1.05, 0), 0.14, Color(0.8, 0.95, 1))
		"shadow-wave":
			for column: int in 5:
				for step: int in 5:
					var a: Vector3 = Vector3((column - 2) * 0.22 + sin(step * 1.3) * 0.15, step * 0.22, 0)
					var b: Vector3 = Vector3((column - 2) * 0.22 + sin((step + 1) * 1.3) * 0.15, (step + 1) * 0.22, 0)
					Shapes.segment(burst, a, b, 0.025, color, 1.3)
		"spirit":
			for side: float in [-1.0, 1.0]:
				for index: int in 5:
					var a: float = index * 0.25
					var b: float = a + 0.25
					Shapes.segment(burst, Vector3(side * (0.18 + sin(a) * 0.6), 0.3 + a * 0.7, 0),
						Vector3(side * (0.18 + sin(b) * 0.6), 0.3 + b * 0.7, 0), 0.028, color, 2.0)
			var bird: GPUParticles3D = effect.get_node("Pheonix") as GPUParticles3D
			bird.one_shot = true
			bird.explosiveness = 1.0
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "PulseLight"
	light.position.y = 0.5
	light.light_color = color
	light.light_energy = 1.5
	light.omni_range = 2.5
	light.shadow_enabled = false
	burst.add_child(light)
	Shapes.animate(burst, correction, 0.7 if family in ["fire", "fire-burst"] else 1.0, 1.5)

static func ring(parent: Node3D, radius: float, height: float, color: Color, tilt: float) -> void:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = radius * 0.9
	mesh.outer_radius = radius
	mesh.rings = 24
	mesh.ring_segments = 6
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Shapes.material(color, 2.5)
	node.position.y = height
	node.rotation.x = tilt
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
