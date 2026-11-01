extends RefCounted
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Form = preload("res://tools/vfx/spells/elemental_shapes.gd")

static func crashing_wave(b: Tools) -> void:
	var anchor: Node3D = Form.ground(b)
	var wash: MeshInstance3D = Form.pool(b, anchor, "WaveWash", Color(0.035, 0.18, 0.24, 0.48),
		Color(0.29, 0.62, 0.72), 0.90, 0.05, 0.94)
	wash.position.z = 0.18
	var points: Array[Vector3] = []
	for step: int in 21:
		var t: float = step / 20.0
		points.append(Vector3(0, sin(t * PI * 0.94) * 1.12, -0.75 + t * 1.35))
	var wave: MeshInstance3D = Form.flowing_sheet(b, "AdvancingWaveFront", points, 2.15,
		Color(0.055, 0.38, 0.55, 0.86), Color(0.73, 0.91, 0.94), 0.35)
	wave.reparent(anchor, false)
	wave.position.z = -0.34
	b.motion(wave, 0.0, 0.76, Vector3(0, 0, 0.92), Vector3.ZERO, 0.12)
	b.key(wave, "scale", 0.0, Vector3(0.68, 0.04, 0.70))
	b.key(wave, "scale", 0.08, Vector3.ONE)
	b.key(wave, "scale", 0.26, Vector3(1.12, 0.87, 1.10))
	b.key(wave, "scale", 0.48, Vector3(1.20, 0.30, 1.25))
	b.key(wave, "position", 0.10, Vector3(0, 0, -0.10))
	b.key(wave, "position", 0.36, Vector3(0, 0, 0.32))
	b.key(wave, "material_override:shader_parameter/age", 0.0, 0.0)
	b.key(wave, "material_override:shader_parameter/age", 0.76, 1.0)
	var source: Tools = Tools.new("WaveFoamSource")
	var foam: GPUParticles3D = source.particles("SweptWaveFoam", "water/water_foam", "", 12,
		0.065, 0.64, Color(0.57, 0.79, 0.87, 0.68), Vector2(0.075, 0.13), Vector2(0.55, 0.95),
		Vector3(0, -1.4, 0), false)
	foam.reparent(anchor, false)
	source.root.free()
	foam.position = Vector3(0, 0.18, 0.40)
	Form.particle_tune(foam, 34)
	var process: ParticleProcessMaterial = foam.process_material as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.82, 0.08, 0.12)
	process.direction = Vector3(0, 0.65, 1).normalized()
	b.key(foam, "emitting", 0, false, true)
	b.key(foam, "emitting", 0.065, true, true)
	b.key(foam, "emitting", 0.215, false, true)
