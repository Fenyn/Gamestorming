extends RefCounted
## A recipient cue for an established bond. Target selection belongs to the spell plan.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")

static func spirit_link(b: Tools) -> void:
	var pearl: Color = Color(0.63, 0.95, 0.91)
	var shade: Color = Color(0.025, 0.13, 0.18, 0.8)
	for strand: int in 2:
		var phase: float = strand * PI + 0.3
		var points: Array[Vector3] = []
		for step: int in 29:
			points.append(circulation(step / 28.0, phase))
		for layer: int in 2:
			var curve: MeshInstance3D = b.tube("BondCurve%d_%d" % [strand, layer], points,
				0.065 if layer == 0 else 0.035, shade if layer == 0 else pearl, 0.0 if layer == 0 else 0.7)
			curve.material_override = b.material(shade if layer == 0 else pearl,
				0.0 if layer == 0 else 0.7, false)
			var material: StandardMaterial3D = curve.material_override as StandardMaterial3D
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.render_priority = -1 if layer == 0 else 0
			b.motion(curve, 0.01 + strand * 0.035, 0.86, Vector3(0,0.13,0), Vector3(0,0.55,0), 0.84)
			b.key(curve, "scale", 0.08 + strand * 0.035, Vector3.ONE)
		for bead: int in 2:
			var sphere: SphereMesh = SphereMesh.new()
			sphere.radius = 0.075 if bead == 0 else 0.045
			sphere.height = sphere.radius * 2.0
			sphere.radial_segments = 10
			sphere.rings = 5
			var mote: MeshInstance3D = b.mesh("BondPearl%d_%d" % [strand, bead], sphere,
				Color(0.87,1.0,0.94), 0.7)
			var delay: float = 0.035 + strand * 0.035 + bead * 0.075
			mote.position = circulation(0.08, phase)
			b.motion(mote, delay, 0.74, Vector3.ZERO, Vector3.ZERO, 0.25)
			for step: int in 13:
				var t: float = step / 12.0
				var position: Vector3 = circulation(0.08 + t * 0.82, phase)
				position = position.rotated(Vector3.UP, t * 0.55) + Vector3(0,t * 0.13,0)
				b.key(mote, "position", delay + t * 0.74, position)
	var dust: GPUParticles3D = b.particles("BondResidue", "explosions/explosion_light", "Sparks", 8,
		0.39, 0.5, pearl, Vector2(0.015,0.025), Vector2(0.04,0.11), Vector3(0,0.07,0))
	dust.position.y = -0.1
	b.light("BondLight", pearl, 0.05, 0.24, Vector3(0,-0.15,0))

static func circulation(t: float, phase: float) -> Vector3:
	var angle: float = phase + t * TAU * 0.72
	var radius: float = 0.55 - sin(t * PI) * 0.08
	return Vector3(cos(angle) * radius, -0.44 + t * 0.68, sin(angle) * radius)
