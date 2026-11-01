extends RefCounted
## Area families mark a resolved footprint; their shape does not assert a cast direction.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Shapes = preload("res://tools/vfx/spells/event_shapes.gd")
const Arc = preload("res://tools/vfx/spells/arcane_shapes.gd")
const FAMILIES: Array[String] = ["force", "wind", "sonic", "mental", "shadow-wave", "fire-burst"]

static func supports(family: String) -> bool:
	return family in FAMILIES

static func build(family: String) -> Node3D:
	var b: Tools = Tools.new("Effect")
	match family:
		"force": force(b)
		"wind": wind(b)
		"sonic": sonic(b)
		"mental": mental(b)
		"shadow-wave": shadow(b)
		"fire-burst": fire_burst(b)
	return b.finish()

static func force(b: Tools) -> void:
	var color: Color = Color(0.38, 0.42, 1.0)
	Arc.ground(b, color)
	for index: int in 2:
		var direction: Vector3 = Vector3(-1 if index == 0 else 1, 0.25 if index == 0 else -0.25, 0).normalized()
		var compression: MeshInstance3D = Arc.arc(b, "ConvergingPressure" + str(index), 0.4, 0.2, 1.6, color)
		compression.position = direction * 0.42 + Vector3(0,0,0.32)
		compression.rotation.z = index * PI - 0.8
		b.motion(compression, 0, 0.12, -direction * 0.37, Vector3.ZERO, 0.45)
		b.key(compression, "scale", 0, Vector3.ONE)
		b.key(compression, "scale", 0.025, Vector3.ONE)
		Arc.age(b, compression, 0, 0.12)
	var centers: Array[Vector3] = [Vector3(-0.08,0.04,0.4), Vector3(0.12,-0.04,0.42), Vector3(-0.02,0.11,0.44)]
	for index: int in 3:
		var impact: MeshInstance3D = Arc.force_pressure(b, "ForcePressure" + str(index), index)
		impact.position = centers[index]
		impact.rotation.z = -0.22 + index * 1.15
		var delay: float = 0.025 + index * 0.105
		b.motion(impact, delay, 0.29, Vector3(0,0.035,0), Vector3.ZERO, 1.23)
		b.key(impact, "scale", delay, Vector3(0.28,0.22,1))
		b.key(impact, "scale", delay + 0.028, Vector3(0.92,0.82,1))
		b.key(impact, "scale", delay + 0.09, Vector3(1.02,0.97,1))
		b.key(impact, "scale", delay + 0.20, Vector3(1.16,1.12,1))
		Arc.age(b, impact, delay, 0.29)
	for index: int in 2:
		var direction: Vector3 = Vector3(-0.8,0.55,0.35) if index == 0 else Vector3(0.9,-0.35,0.5)
		var fragment: MeshInstance3D = b.spindle("PressureFragment" + str(index),
			[Vector3(0,-0.22,0), Vector3(0,-0.08,-0.04), Vector3(0,0.06,0.03), Vector3(0,0.24,0)],
			0.12, Color(0.28,0.34,0.82), 0.7)
		fragment.position = Vector3(0,0.02,0.5)
		fragment.rotation = Vector3(0.6,0.35,-0.9 if index == 0 else 1.1)
		var material: StandardMaterial3D = fragment.material_override as StandardMaterial3D
		material.resource_local_to_scene = true
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.motion(fragment, 0.15 + index * 0.07, 0.23, direction * 0.48, Vector3(0.7,0.5,0.3), 0.1)
		b.key(fragment, "scale", 0.19 + index * 0.07, Vector3.ONE)
	Arc.fragments(b, color, 12, 0.2)
	b.light("ForceContact", color, 0.025, 0.8, Vector3(0,0.1,0))

static func wind(b: Tools) -> void:
	var color: Color = Color(0.48,0.85,0.8)
	Arc.ground(b, color)
	for index: int in 3:
		var sweep: MeshInstance3D = Arc.arc(b, "WindCut" + str(index), 0.58 + index * 0.08,
			0.22 - index * 0.045, 1.55 - index * 0.30, color)
		sweep.rotation = Vector3(0.2 + index * 0.15, -0.25, -0.65 + index * 0.25)
		sweep.position = Vector3(-0.55 + index * 0.16, index * 0.14 - 0.15, 0.16 + index * 0.06)
		var delay: float = index * 0.075
		b.motion(sweep, delay, 0.37, Vector3(0.42,0.15,0), Vector3(0,0,0.75), 1.3)
		b.key(sweep, "rotation", delay + 0.10, sweep.rotation + Vector3(0,0,0.5))
		Arc.age(b, sweep, delay, 0.37)
	Arc.fragments(b, Color(0.6,0.82,0.75), 10, 0.08)
	b.light("WindContact", color, 0, 0.35, Vector3.ZERO)

static func sonic(b: Tools) -> void:
	var color: Color = Color(0.96,0.43,0.68)
	Arc.ground(b, color)
	for index: int in 3:
		var shell: MeshInstance3D = Arc.arc(b, "PressureShell" + str(index), 0.66 + index * 0.04,
			0.17 - index * 0.025, 4.2, color, Color(0.07,0.012,0.055,0.88))
		shell.rotation = Vector3(-0.8, 0.35, 0.2)
		shell.position = Vector3(0, 0.05 + index * 0.03, -0.12 + index * 0.17)
		var delay: float = index * 0.115
		b.motion(shell, delay, 0.55, Vector3(0,0.12,0), Vector3.ZERO, 1.65)
		b.key(shell, "scale", delay + 0.045, Vector3.ONE * 0.72)
		b.key(shell, "scale", delay + 0.12, Vector3.ONE * 0.95)
		b.key(shell, "scale", delay + 0.27, Vector3.ONE * 1.35)
		Arc.age(b, shell, delay, 0.55)
	b.flash("FirstPressure", Vector3.ZERO, color.lightened(0.5), 0, 0.08)
	Arc.fragments(b, color, 10, 0.15)
	b.light("SoundContact", color, 0, 0.5, Vector3(0,0.1,0))

static func mental(b: Tools) -> void:
	var color: Color = Color(0.76,0.3,0.85)
	Arc.ground(b, color)
	for index: int in 2:
		var lid: MeshInstance3D = Arc.eye_lid(b, "MindLid" + str(index), color)
		lid.rotation.z = index * PI
		lid.position = Vector3(0,0.22,0.38)
		b.motion(lid, 0, 0.63, Vector3(0,0.05,0), Vector3.ZERO, 0.2)
		b.key(lid, "scale", 0.07, Vector3(1.1,1.1,1))
		b.key(lid, "scale", 0.22, Vector3(1.0,0.9,1))
		b.key(lid, "scale", 0.42, Vector3(0.85,0.08,1))
		Arc.age(b, lid, 0, 0.63)
	for layer: int in 2:
		var pupil: MeshInstance3D = b.spindle("MindPupil" + str(layer),
			[Vector3(0,-0.22,0), Vector3(0,-0.11,0), Vector3(0,0.11,0), Vector3(0,0.22,0)],
			0.22 if layer == 0 else 0.15, color if layer == 0 else Color(0.012,0.004,0.025),
			1.4 if layer == 0 else 0.0)
		pupil.position = Vector3(0,0.22,0.4 + layer * 0.06)
		(pupil.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		(pupil.material_override as StandardMaterial3D).render_priority = 2 + layer
		b.motion(pupil, 0.015, 0.43, Vector3.ZERO, Vector3.ZERO, 0.1)
		b.key(pupil, "scale", 0.06, Vector3.ONE)
		b.key(pupil, "scale", 0.27, Vector3(1,0.7,1))
		b.key(pupil, "scale", 0.39, Vector3(0.6,0.03,0.6))
	for index: int in 4:
		var direction: Vector3 = Vector3(cos(index * PI / 2 + 0.6), sin(index * PI / 2 + 0.6),0)
		var shard: MeshInstance3D = b.tube("MindSplinter" + str(index), [direction * 0.62, direction * 0.78],
			0.018, color, 1.0)
		shard.position = Vector3(0,0.22,0.4)
		b.motion(shard, 0.08 + index * 0.025, 0.28, -direction * 0.35, Vector3.ZERO, 0.15)
	Arc.fragments(b, color, 8, 0.24)
	b.light("MindContact", color, 0.03, 0.4, Vector3(0,0.25,0.1))

static func shadow(b: Tools) -> void:
	var color: Color = Color(0.37,0.12,0.6)
	Arc.ground(b, color)
	for index: int in 5:
		var angle: float = index * 2.4
		var direction: Vector3 = Vector3(cos(angle),0,sin(angle))
		var points: Array[Vector3] = []
		for step: int in 13:
			var t: float = step / 12.0
			points.append(direction * (0.45 - t * 0.35 + sin(t * 7 + index) * 0.26)
				+ Vector3(sin(t * 8 + index) * t * 0.18, t * (0.85 + index % 3 * 0.15) - 0.3, 0))
		var tendril: MeshInstance3D = b.spindle("ShadowTendril" + str(index), points, 0.105, color, 0)
		Arc.skin(tendril, Color(0.012,0.006,0.025,0.95), color, Color(0.65,0.32,0.83), 0.7, true)
		var delay: float = index * 0.035
		b.motion(tendril, delay, 0.68, Vector3(0,0.12,0), Vector3(0,0.35,0), 0.3)
		b.key(tendril, "scale", delay + 0.08, Vector3(1.1,0.55,1.1))
		b.key(tendril, "scale", delay + 0.23, Vector3(0.95,1.2,0.95))
		b.key(tendril, "scale", delay + 0.46, Vector3(0.6,0.85,0.6))
		Arc.age(b, tendril, delay, 0.68)
	b.particles("ShadowAsh", "splash/slime_splash_2", "", 12, 0.22, 0.55,
		Color(0.19,0.09,0.25,0.5), Vector2(0.025,0.05), Vector2(0.1,0.35), Vector3(0,0.25,0), false)
	b.light("ShadowRim", color, 0.08, 0.35, Vector3(0,0.1,0))

static func fire_burst(b: Tools) -> void:
	Shapes.ground_embers(b)
	b.flash("FireContact", Vector3(0,-0.10,0), Color(1,0.85,0.32), 0, 0.12)
	var offsets: Array[Vector3] = [Vector3(0,0.48,0.2), Vector3(-0.55,0.46,0.05), Vector3(0.55,0.52,-0.15)]
	var sizes: Array[Vector2] = [Vector2(1.5,0.95), Vector2(1.3,0.90), Vector2(1.2,1.0)]
	for index: int in 3:
		Arc.flame(b, index, offsets[index], sizes[index], true)
		Arc.flame(b, index, offsets[index], sizes[index], false)
	b.particles("BurstEmbers", "explosions/explosion_light", "Sparks", 18, 0.08, 0.65,
		Color(1,0.42,0.04), Vector2(0.035,0.065), Vector2(0.7,1.6), Vector3(0,-1.2,0))
	b.particles("CoolingSmoke", "explosions/explosion_light", "Smoke", 7, 0.26, 0.7,
		Color(0.13,0.055,0.035,0.22), Vector2(0.09,0.16), Vector2(0.15,0.3), Vector3(0,0.35,0), false)
	b.light("FireContactLight", Color(1,0.4,0.08), 0, 1.5, Vector3(0,-0.1,0))
	b.light("FireAfterglow", Color(1,0.15,0.025), 0.16, 0.4, Vector3(0,0.2,0))
