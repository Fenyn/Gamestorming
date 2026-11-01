extends RefCounted
## Individual cast silhouettes built from the same elemental parts.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Shapes = preload("res://tools/vfx/spells/event_shapes.gd")
const Arc = preload("res://tools/vfx/spells/arcane_shapes.gd")

static func supports(family: String) -> bool:
	return family in ["sudden-bolt", "blistering-invective"]

static func build(family: String) -> Node3D:
	var b: Tools = Tools.new("Effect")
	if family == "sudden-bolt":
		sudden_bolt(b)
	else:
		blistering_invective(b)
	return b.finish()

static func sudden_bolt(b: Tools) -> void:
	# A descending trunk, then grounded branches. Electric Arc uses lateral delivery and radial contact.
	var trunk: Array[Vector3] = [Vector3(-0.15, 2.5, 0), Vector3(0.18, 1.9, 0.02),
		Vector3(-0.13, 1.45, 0), Vector3(0.18, 0.9, 0.04), Vector3(-0.05, 0.4, 0), Vector3.ZERO]
	Shapes.streak(b, "FallingTrunk", trunk, 0.045, Color(0.72, 0.94, 1), 0.025, 0.18)
	Shapes.streak(b, "Restrike", trunk, 0.025, Color(0.4, 0.7, 1), 0.24, 0.085)
	for index: int in 3:
		var branch: Vector3 = Vector3((index - 1) * 0.65, 0.95 - index * 0.25, 0.25)
		Shapes.streak(b, "CloudFork" + str(index), [trunk[2], branch, branch + Vector3(0.16, -0.3, 0)],
			0.016, Color(0.3, 0.65, 1), 0.04 + index * 0.02, 0.12)
	Shapes.ground(b, Color(0.22, 0.5, 1))
	b.flash("ThunderContact", Vector3.ZERO, Color(0.8, 0.95, 1), 0.075, 0.17)
	b.particles("FallingSparks", "energy/electric_sparks_2", "", 16, 0.10, 0.45,
		Color(0.3, 0.65, 1), Vector2(0.03, 0.065), Vector2(0.6, 1.5), Vector3(0, -2.6, 0))
	b.light("ThunderLight", Color(0.3, 0.65, 1), 0.055, 1.4, Vector3(0, 0.4, 0))

static func blistering_invective(b: Tools) -> void:
	# Two broken, tightening voice waves ignite a compact crown above the recipient.
	for index: int in 2:
		var arc: MeshInstance3D = Arc.arc(b, "ScorchingVoice" + str(index), 0.78, 0.18, 2.45,
			Color(1, 0.21, 0.045), Color(0.12, 0.012, 0.025, 1))
		arc.position = Vector3(0, 0.18 + index * 0.14, 0.18)
		arc.rotation = Vector3(0.25 + index * 0.4, index * 0.8, index * PI)
		b.motion(arc, index * 0.08, 0.48, Vector3(0, 0.08, 0), Vector3(0, 0, -0.5), 0.65)
		b.key(arc, "scale", index * 0.08, Vector3.ONE * 1.25)
		Arc.age(b, arc, index * 0.08, 0.48)
	for index: int in 2:
		var offset: Vector3 = Vector3(-0.40 if index == 0 else 0.38, 0.35, 0.25)
		var size: Vector2 = Vector2(1.0, 1.6) if index == 0 else Vector2(0.65, 1.05)
		Arc.flame(b, index, offset, size, true)
		Arc.flame(b, index, offset, size, false)
	b.particles("CinderWords", "explosions/explosion_light", "Sparks", 10, 0.18, 0.6,
		Color(1, 0.2, 0.025), Vector2(0.022, 0.04), Vector2(0.15, 0.5), Vector3(0, 0.4, 0))
	b.light("CrownLight", Color(1, 0.18, 0.035), 0.1, 0.5, Vector3(0, 0.4, 0))

static func fire_ray() -> Node3D:
	var b: Tools = Tools.new("Beam")
	for index: int in 3:
		var offset: float = (index - 1) * 0.055
		var points: Array[Vector3] = [Vector3(offset, 0, 0), Vector3(offset, 0.04, 0.3),
			Vector3(-offset, -0.025, 0.7), Vector3(0, 0, 1)]
		var ray: MeshInstance3D = b.tube("FireRay" + str(index), points, 0.055 if index == 0 else 0.018,
			[Color(0.24, 0.035, 0.01, 0.9), Color(1, 0.22, 0.025), Color(1, 0.88, 0.4)][index],
			0.0 if index == 0 else 1.5)
		if index == 0:
			var skin: StandardMaterial3D = ray.material_override as StandardMaterial3D
			skin.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		b.motion(ray, 0.015 + index * 0.008, 0.23, Vector3.ZERO, Vector3.ZERO, 1)
		b.key(ray, "scale", 0.015 + index * 0.008, Vector3(1, 1, 0.02))
		b.key(ray, "scale", 0.07, Vector3.ONE)
	return b.finish()
