extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Shapes = preload("res://tools/vfx/spells/event_shapes.gd")
const Arc = preload("res://tools/vfx/spells/arcane_shapes.gd")

static func force_bolt(b: Tools) -> void:
	var color: Color = Color(0.38,0.42,1.0)
	Arc.ground(b, color)
	var pressure: MeshInstance3D = Arc.force_pressure(b, "SinglePressure", 0)
	pressure.position = Vector3(0,0,0.4)
	b.motion(pressure, 0.015, 0.27, Vector3.ZERO, Vector3.ZERO, 1.0)
	b.key(pressure, "scale", 0.015, Vector3(0.2,0.15,1))
	b.key(pressure, "scale", 0.045, Vector3(0.78,0.72,1))
	b.key(pressure, "scale", 0.13, Vector3(0.88,0.85,1))
	Arc.age(b, pressure, 0.015, 0.27)
	for index: int in 2:
		var ray: MeshInstance3D = Arc.arc(b, "SingleRecoil" + str(index), 0.32, 0.13, 1.45, color)
		ray.position.z = 0.34
		ray.rotation.z = index * PI + 0.5
		b.motion(ray, 0.06, 0.28, Vector3.ZERO, Vector3.ZERO, 2.0)
		Arc.age(b, ray, 0.06, 0.28)
	Arc.fragments(b, color, 8, 0.10)
	b.light("BoltContact", color, 0, 0.6, Vector3.ZERO)

static func blazing_bolt(b: Tools) -> void:
	Shapes.ground_embers(b)
	for index: int in 2:
		var stroke: MeshInstance3D = b.spindle("BlazingStrike" + str(index),
			[Vector3(0,-0.85,0), Vector3(0,-0.35,-0.05), Vector3(0,0.1,0.05), Vector3(0,0.65,0)],
			0.28 - index * 0.06, Color.WHITE, 0)
		stroke.position = Vector3(-0.4,-0.12 + index * 0.24,0.35 + index * 0.04)
		stroke.rotation = Vector3(0.12,0.2,-1.12 + index * 0.2)
		local_shader(stroke, "res://assets/shaders/vfx/spell_arcane_strike.gdshader")
		var delay: float = index * 0.09
		b.motion(stroke, delay, 0.29, Vector3(0.8,0.28,0), Vector3.ZERO, 0.15)
		b.key(stroke, "scale", delay, Vector3(0.5,0.75,0.5))
		b.key(stroke, "scale", delay + 0.045, Vector3.ONE)
		b.key(stroke, "scale", delay + 0.15, Vector3(0.65,1.1,0.65))
		Arc.age(b, stroke, delay, 0.29)
		b.flash("StrikeContact" + str(index), Vector3(0.3,0.06 + index * 0.15,0.38),
			Color(1,0.76,0.22), delay + 0.075, 0.09)
	b.particles("StrikeEmbers", "explosions/explosion_light", "Sparks", 10, 0.1, 0.46,
		Color(1,0.35,0.025), Vector2(0.025,0.05), Vector2(0.5,1.3), Vector3(0,-0.7,0))
	b.particles("StrikeSmoke", "explosions/explosion_light", "Smoke", 4, 0.22, 0.45,
		Color(0.12,0.06,0.04,0.2), Vector2(0.07,0.13), Vector2(0.08,0.2), Vector3(0,0.3,0), false)
	b.light("StrikeLight", Color(1,0.35,0.04), 0.025, 1.0, Vector3.ZERO)

static func fireball(b: Tools) -> void:
	Shapes.ground_embers(b)
	var offsets: Array[Vector3] = [Vector3(0,0.55,0), Vector3(-0.3,0.55,0.13), Vector3(0.28,0.72,-0.08)]
	for index: int in 3:
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.42 if index == 0 else 0.18
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 32
		sphere.rings = 20
		var lobe: MeshInstance3D = b.mesh("Detonation" + str(index), sphere, Color.WHITE, 0)
		lobe.position = offsets[index]
		local_shader(lobe, "res://assets/shaders/vfx/spell_arcane_detonation.gdshader")
		(lobe.material_override as ShaderMaterial).set_shader_parameter("seed", index * 2.1)
		var delay: float = index * 0.025
		b.motion(lobe, delay, 0.38, Vector3(0,0.12,0), Vector3(0,0.15,0), 1.4)
		b.key(lobe, "scale", delay + 0.055, Vector3.ONE * 1.05)
		b.key(lobe, "scale", delay + 0.12, Vector3.ONE * 1.22)
		Arc.age(b, lobe, delay, 0.38)
	for index: int in 3:
		var wake: MeshInstance3D = Arc.arc(b, "BlastPressure" + str(index), 0.43, 0.14, 1.55,
			Color(1,0.28,0.025), Color(0.07,0.018,0.005,0.9))
		wake.position = Vector3(0,0.18,0)
		wake.rotation = Vector3(PI / 2,index * 2.1,0)
		b.motion(wake, 0.05, 0.34, Vector3.ZERO, Vector3.ZERO, 2.5)
		Arc.age(b, wake, 0.05, 0.34)
	b.particles("BlastEmbers", "explosions/explosion_light", "Sparks", 20, 0.08, 0.58,
		Color(1,0.38,0.025), Vector2(0.03,0.06), Vector2(0.7,1.6), Vector3(0,-1,0))
	b.particles("BlastSmoke", "explosions/explosion_light", "Smoke", 8, 0.28, 0.6,
		Color(0.12,0.055,0.035,0.3), Vector2(0.12,0.22), Vector2(0.15,0.3), Vector3(0,0.4,0), false)
	b.light("DetonationLight", Color(1,0.38,0.05), 0, 1.5, Vector3(0,0.45,0))
	b.light("EmberLight", Color(1,0.13,0.015), 0.22, 0.4, Vector3(0,0.5,0))

static func noise_blast(b: Tools) -> void:
	var color: Color = Color(0.95,0.5,0.65)
	Arc.ground(b, color)
	for index: int in 2:
		var compression: MeshInstance3D = Arc.arc(b, "NoiseCompression" + str(index), 0.4,0.17,2.0,color)
		compression.position = Vector3(0,0.8,0)
		compression.rotation = Vector3(PI / 2,index * PI,0)
		b.motion(compression, 0, 0.12, Vector3.ZERO, Vector3.ZERO, 0.15)
		b.key(compression, "scale", 0, Vector3.ONE)
		b.key(compression, "scale", 0.025, Vector3.ONE * 0.85)
		Arc.age(b, compression, 0, 0.12)
	for echo: int in 2:
		for half: int in 2:
			var wave: MeshInstance3D = Shapes.crescent(b, "NoiseFront" + str(echo) + str(half),
				0.48,0.095 - echo * 0.025,2.65,color,0)
			local_shader(wave,"res://assets/shaders/vfx/spell_arcane_pressure_front.gdshader")
			wave.position = Vector3(0,0.8 - echo * 0.08,0)
			wave.rotation = Vector3(PI / 2 - 0.16,half * PI + 0.2,0.08)
			var delay: float = 0.045 + echo * 0.10
			b.motion(wave, delay, 0.32, Vector3.ZERO, Vector3.ZERO, 2.4)
			b.key(wave, "scale", delay + 0.035, Vector3.ONE * 0.75)
			b.key(wave, "scale", delay + 0.12, Vector3.ONE * 1.65)
			Arc.age(b, wave, delay, 0.32)
	b.flash("NoiseContact", Vector3(0,0.8,0), Color(1,0.82,0.86), 0.045, 0.13)
	Arc.fragments(b, color, 10, 0.13)
	b.light("NoiseLight", color, 0.03, 0.65, Vector3(0,0.8,0))

static func local_shader(node: MeshInstance3D, path: String) -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.resource_local_to_scene = true
	material.shader = load(path)
	node.material_override = material
