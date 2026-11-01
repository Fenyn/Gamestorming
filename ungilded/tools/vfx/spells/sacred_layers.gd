extends RefCounted
## Resolution cues. The spell plan owns recipients and gameplay consequences.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Shapes = preload("res://tools/vfx/spells/event_shapes.gd")
const Sacred = preload("res://tools/vfx/spells/sacred_shapes.gd")
const Support = preload("res://tools/vfx/spells/sacred_support.gd")
const Specific = preload("res://tools/vfx/spells/sacred_spell_layers.gd")
const FAMILIES: Array[String] = ["vitality", "healing", "ward", "boon", "runic", "spirit", "spirit-link", "holy-light", "admonishing-ray", "sudden-blight"]

static func supports(family: String) -> bool:
	return family in FAMILIES

static func build(family: String) -> Node3D:
	var b: Tools = Tools.new("Effect")
	match family:
		"vitality": vitality(b)
		"healing": healing(b)
		"ward": ward(b)
		"boon": boon(b)
		"runic": runic(b)
		"spirit": spirit(b)
		"spirit-link": Support.spirit_link(b)
		"holy-light": Specific.holy_light(b)
		"admonishing-ray": Specific.admonishing_ray(b)
		"sudden-blight": Specific.sudden_blight(b)
	return b.finish()

static func vitality(b: Tools) -> void:
	var gold: Color = Color(1.0, 0.88, 0.42)
	Sacred.ground(b, gold)
	b.flash("RadiantContact", Vector3.ZERO, Color(1, 0.98, 0.86), 0.02, 0.16)
	var path: Array[Vector3] = [Vector3(-0.50,1.12,0), Vector3(-0.32,0.72,0), Vector3(-0.07,0.20,0), Vector3(0.19,-0.38,0)]
	for layer: int in 3:
		var color: Color = [Color(0.14,0.045,0.01,0.85), gold, Color(1,0.99,0.88)][layer]
		var spear: MeshInstance3D = b.spindle("RadiantSpear" + str(layer), path,
			[0.23,0.16,0.045][layer], color, 0)
		var material: StandardMaterial3D = b.material(color, [0.0,0.65,1.4][layer], false)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.render_priority = layer - 1
		spear.material_override = material
		b.motion(spear, 0.0, 0.29, Vector3(0.13,-0.35,0), Vector3.ZERO, 0.12)
		b.key(spear, "scale", 0.0, Vector3.ONE)
	for index: int in 5:
		var angle: float = index * TAU / 5.0
		var direction: Vector3 = Vector3(cos(angle), sin(angle) * 0.65, sin(angle) * 0.45)
		var ray: MeshInstance3D = Sacred.leaf(b, "RadiantShard" + str(index),
			[direction * 0.08, direction * 0.22, direction * 0.48, direction * 0.72],
			0.19, gold, Color(0.18, 0.08, 0.025))
		Sacred.animate_surface(b, ray, 0.045 + index * 0.012, 0.43, direction * 0.28, Vector3.ZERO, 0.35)
	residue(b, "RadiantDust", gold, 0.17, Vector3.ZERO, 12)
	b.light("RadiantLight", Color(1,0.90,0.66), 0.02, 0.40, Vector3.ZERO)

static func healing(b: Tools) -> void:
	var green: Color = Color(0.22, 0.94, 0.55)
	Sacred.ground(b, green)
	for index: int in 3:
		var points: Array[Vector3] = []
		var angle: float = index * TAU / 3.0
		for step: int in 18:
			var t: float = step / 17.0
			var theta: float = angle + t * 1.7
			points.append(Vector3(cos(theta) * (0.44 - t * 0.13), 0.14 + t * 0.87, sin(theta) * (0.44 - t * 0.13)))
		var leaf: MeshInstance3D = Sacred.leaf(b, "MendingLeaf" + str(index), points, 0.28,
			green, Color(0.015, 0.17, 0.08))
		Sacred.animate_surface(b, leaf, 0.005 + index * 0.025, 0.79, Vector3(0,0.30,0), Vector3(0,0.40,0), 0.72)
		b.key(leaf, "scale", 0.04 + index * 0.025, Vector3(1,0.80,1))
		b.key(leaf, "scale", 0.16 + index * 0.025, Vector3.ONE)
	b.flash("MendingContact", Vector3(0,0.55,0), Color(0.74,1,0.77), 0.01, 0.11)
	residue(b, "MendingMotes", green, 0.26, Vector3(0,0.40,0), 14)
	b.light("MendingLight", green, 0.09, 0.55, Vector3(0,0.45,0))

static func ward(b: Tools) -> void:
	var blue: Color = Color(0.20, 0.62, 1.0)
	Sacred.ground(b, blue)
	for index: int in 3:
		var panel: MeshInstance3D = Sacred.shield(b, "WardPanel" + str(index), index * TAU / 3.0 + 0.25, blue)
		Sacred.animate_surface(b, panel, 0.02 + index * 0.04, 0.77, Vector3(0,0.06,0), Vector3(0,0.12,0), 1.05)
		b.key(panel, "scale", 0.11 + index * 0.04, Vector3.ONE)
		b.key(panel, "scale", 0.36 + index * 0.04, Vector3.ONE)
	residue(b, "WardFragments", blue, 0.43, Vector3(0,0.45,0), 9)
	b.light("WardLight", blue, 0.04, 0.55, Vector3(0,0.5,0))

static func boon(b: Tools) -> void:
	var gold: Color = Color(1, 0.74, 0.22)
	Sacred.ground(b, gold)
	var center: Vector3 = Vector3(-0.37,1.48,0.16)
	for layer: int in 2:
		var star: MeshInstance3D = Sacred.star(b, "BenedictionStar" + str(layer), layer == 0)
		star.position = center
		b.motion(star, 0.025, 0.58, Vector3(0,0.12,0), Vector3.ZERO, 0.35)
	# A second depth axis keeps the blessing visible from either board angle.
	Sacred.stroke(b, "StarDepth", [center + Vector3(0,0,-0.25), center, center + Vector3(0,0,0.25)],
		0.022, Color(1,0.91,0.52), 0.05, 0.43, Vector3(0,0.12,0))
	residue(b, "BoonMotes", gold, 0.30, Vector3(0,0.75,0), 10)
	b.light("BoonLight", gold, 0.05, 0.45, Vector3(0,0.8,0))

static func runic(b: Tools) -> void:
	var cyan: Color = Color(0.25, 0.83, 1.0)
	Sacred.ground(b, cyan)
	for index: int in 3:
		var angle: float = index * TAU / 3.0 + 0.30
		var radial: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var side: Vector3 = Vector3(-sin(angle), 0, cos(angle))
		var center: Vector3 = radial * 0.78 + Vector3(0,1.02,0)
		var delay: float = 0.005 + index * 0.025
		Sacred.stroke(b, "RuneStem" + str(index),
			[center - Vector3.UP * 0.38, center + Vector3.UP * 0.40], 0.052, cyan, delay, 0.71, Vector3(0,0.12,0))
		Sacred.stroke(b, "RuneBranch" + str(index),
			[center + Vector3.UP * 0.30, center + side * 0.25, center + Vector3.UP * -0.20],
			0.043, cyan, delay + 0.025, 0.62, Vector3(0,0.12,0))
	residue(b, "RunicChips", cyan, 0.39, Vector3(0,0.60,0), 9)
	b.light("RunicLight", cyan, 0.10, 0.45, Vector3(0,0.55,0))

static func spirit(b: Tools) -> void:
	var pearl: Color = Color(0.66, 0.86, 1.0)
	Sacred.ground(b, Color(0.42,0.61,0.86))
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var points: Array[Vector3] = []
		for step: int in 22:
			var t: float = step / 21.0
			points.append(Vector3(side * (0.15 + sin(t * PI) * 0.50), -0.38 + t * 0.94,
				cos(t * PI + index * PI) * 0.24))
		var wisp: MeshInstance3D = Sacred.leaf(b, "SpiritWisp" + str(index), points, 0.31,
			pearl, Color(0.08,0.12,0.27))
		Sacred.animate_surface(b, wisp, 0.025 + index * 0.065, 0.76, Vector3(side * 0.08,0.25,0),
			Vector3(0,side * 0.25,side * -0.10), 0.70)
		for feather: int in 3:
			var base: Vector3 = Vector3(side * (0.38 + feather * 0.07), -0.10 + feather * 0.15, 0.10)
			var end: Vector3 = base + Vector3(side * (0.48 - feather * 0.08), -0.28 + feather * 0.05, 0.12)
			var pinion: MeshInstance3D = Sacred.leaf(b, "SpiritFeather%d_%d" % [index,feather],
				[base, base.lerp(end,0.35) + Vector3(0,0.08,0), base.lerp(end,0.70), end],
				0.14, pearl, Color(0.08,0.12,0.27))
			Sacred.animate_surface(b, pinion, 0.04 + index * 0.065 + feather * 0.02, 0.63,
				Vector3(side * 0.08,0.25,0), Vector3(0,side * 0.25,side * -0.10), 0.7)
	residue(b, "SpiritDust", pearl, 0.33, Vector3(0,0.10,0), 12)
	b.light("SpiritLight", pearl, 0.06, 0.40, Vector3.ZERO)

static func residue(b: Tools, label: String, color: Color, delay: float, position: Vector3, count: int) -> void:
	var node: GPUParticles3D = b.particles(label, "explosions/explosion_light", "Sparks", count,
		delay, 0.55, color, Vector2(0.018,0.035), Vector2(0.12,0.34), Vector3(0,0.24,0))
	node.position = position
	var process: ParticleProcessMaterial = node.process_material as ParticleProcessMaterial
	process.spread = 35.0
	process.damping_min = 0.4
	process.damping_max = 0.7
