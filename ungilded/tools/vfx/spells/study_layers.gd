extends RefCounted
## Main silhouettes are authored; stock fragments supply short secondary motion.
const Tools = preload("res://tools/vfx/spells/layer_tools.gd")
const Shapes = preload("res://tools/vfx/spells/event_shapes.gd")

static func ignition(b: Tools) -> void:
	b.flash("Contact", Vector3(0, -0.1, 0), Color(1, 0.85, 0.35), 0, 0.095)
	Shapes.ground_embers(b)
	var offsets: Array[Vector3] = [Vector3(-0.60, -0.16, 0.1), Vector3(0.55, 0.08, 0.05), Vector3(0.1, -0.1, -0.45)]
	var sizes: Array[Vector2] = [Vector2(0.94, 1.0), Vector2(0.78, 1.50), Vector2(0.50, 0.75)]
	for index: int in 3:
		Shapes.flame_tongue(b, index, offsets[index], sizes[index], true)
		Shapes.flame_tongue(b, index, offsets[index], sizes[index], false)
	for index: int in 7:
		var angle: float = index * 2.4
		var start: Vector3 = Vector3(cos(angle) * 0.2, -0.08, sin(angle) * 0.16)
		var direction: Vector3 = Vector3(cos(angle) * 0.65, 0.85 + (index % 3) * 0.25, sin(angle) * 0.45)
		var ember: MeshInstance3D = b.tube("DetachedEmber" + str(index), [Vector3.ZERO, direction * 0.15],
			0.03 + (index % 2) * 0.012, Color(1, 0.55, 0.07), 2.0)
		ember.position = start
		var delay: float = 0.16 + index * 0.025
		b.motion(ember, delay, 0.65, direction, Vector3(0.2, 0, 0.4), 0.25)
		b.key(ember, "position", delay + 0.22, start + direction * 0.6)
	b.particles("Embers", "explosions/explosion_light", "Sparks", 12, 0.10, 0.65,
		Color(1, 0.4, 0.04), Vector2(0.035, 0.06), Vector2(0.5, 1.5), Vector3(0, -0.9, 0))
	b.particles("Smoke", "explosions/explosion_light", "Smoke", 6, 0.3, 0.8,
		Color(0.16, 0.07, 0.035, 0.25), Vector2(0.07, 0.14), Vector2(0.15, 0.3), Vector3(0, 0.4, 0), false)
	b.light("WarmContact", Color(1, 0.35, 0.06), 0, 1.3, Vector3(0, -0.1, 0))
	b.light("CoolingFlame", Color(1, 0.15, 0.02), 0.2, 0.35, Vector3(0, 0.25, 0))

static func void_warp(b: Tools) -> void:
	Shapes.ground(b, Color(0.45, 0.12, 0.8), true)
	var tear: MeshInstance3D = b.spindle("DarkTear",
		[Vector3(-0.32,-0.35,0.10), Vector3(-0.20,-0.2,0.1), Vector3(-0.08,0,0.12),
		 Vector3(0.08,0.16,0.12), Vector3(0.15,0.28,0.14), Vector3(0.28,0.4,0.14)],
		0.28, Color(0.025,0.005,0.045,0.95), 0)
	(tear.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.motion(tear, 0.02, 0.30, Vector3.ZERO, Vector3(0.2,0,-0.5), 0.02)
	b.key(tear, "scale", 0.10, Vector3(0.85,1.15,0.8))
	for index: int in 3:
		var angle: float = 0.4 + index * 2.1
		var origin: Vector3 = Vector3(cos(angle) * 1.10, sin(angle) * 0.95, sin(angle * 2) * 0.25)
		var pull: MeshInstance3D = b.spindle("ConvergingShard" + str(index),
			[Vector3.ZERO, origin * 0.14, origin * 0.3, origin * 0.55],
			0.13, Color(0.55, 0.2, 0.85, 0.95), 1.5)
		pull.position = origin
		var delay: float = index * 0.025
		b.motion(pull, delay, 0.19, -origin, Vector3(0,0,-0.2), 0.1)
		b.key(pull, "scale", delay, Vector3.ONE)
	for index: int in 2:
		var curl: MeshInstance3D = Shapes.crescent(b, "Fold" + str(index), 0.62 + index * 0.12,
			0.42 - index * 0.045, 2.5 - index * 0.7, Color(0.65, 0.23, 1), 2.2, 0.22)
		curl.rotation = Vector3(0.2 + index * 0.55, -0.4 + index * 0.6, 0.7 + index * 3.2)
		curl.position = Vector3(0.05 * index, 0.04, 0.1)
		var delay: float = index * 0.025
		b.motion(curl, delay, 0.60, Vector3(0, 0.05, 0), Vector3(0.5, -0.3, -1.2), 0.05)
		b.key(curl, "scale", delay, Vector3.ONE * 1.2)
		b.key(curl, "scale", delay + 0.07, Vector3.ONE * 1.1)
		b.key(curl, "scale", delay + 0.18, Vector3(0.4, 0.5, 0.45))
		b.key(curl, "scale", delay + 0.28, Vector3(0.25, 0.3, 0.25))
		b.key(curl, "material_override:shader_parameter/age", delay, 0.0)
		b.key(curl, "material_override:shader_parameter/age", delay + 0.6, 1.0)
	for index: int in 8:
		var angle: float = index * 2.4
		var position: Vector3 = Vector3(cos(angle) * 0.95, sin(angle) * 0.65, sin(angle * 2) * 0.25)
		var shard: MeshInstance3D = b.tube("SuckedFragment" + str(index),
			[position * 0.7, position * 0.82 + Vector3(0.04, 0.05, 0), position], 0.035,
			Color(0.7, 0.4, 1), 1.7)
		var delay: float = index * 0.01
		b.motion(shard, delay, 0.20, Vector3.ZERO, Vector3(0, 0.2, -0.3), 0.04)
		b.key(shard, "scale", delay, Vector3.ONE)
		b.key(shard, "scale", delay + 0.08, Vector3.ONE * 0.8)
	b.flash("Compression", Vector3(0, 0.02, 0.1), Color(0.85, 0.55, 1), 0.12, 0.12)
	Shapes.streak(b, "CompressionCut", [Vector3(-0.3,-0.15,0.1), Vector3.ZERO, Vector3(0.22,0.34,0.1)],
		0.035, Color(0.8, 0.45, 1), 0.14, 0.09)
	for index: int in 3:
		var angle: float = index * PI / 3
		var ray: Vector3 = Vector3(cos(angle), sin(angle), 0) * (0.27 if index == 0 else 0.18)
		Shapes.streak(b, "CompressionRay" + str(index), [-ray, Vector3.ZERO, ray],
			0.014, Color(0.9, 0.7, 1), 0.12, 0.075)
	b.particles("VoidAsh", "splash/slime_splash_2", "", 12, 0.24, 0.5,
		Color(0.4, 0.12, 0.6, 0.6), Vector2(0.025, 0.055), Vector2(0.2, 0.6), Vector3(0, 0.2, 0), false)
	b.light("CompressionLight", Color(0.35, 0.12, 0.7), 0.15, 0.45, Vector3(0, 0.05, 0.15))

static func electric_contact(b: Tools) -> void:
	Shapes.ground(b, Color(0.2, 0.5, 0.9))
	b.flash("Contact", Vector3.ZERO, Color(0.7, 0.95, 1), 0.015, 0.17)
	for beat: int in 2:
		for index: int in 5:
			var angle: float = index * 2.4 + beat * 0.9
			var end: Vector3 = Vector3(cos(angle) * 0.85, sin(angle) * 0.85, sin(angle * 2) * 0.2)
			var points: Array[Vector3] = [Vector3.ZERO, end * 0.3 + Vector3(0.12, 0.03, 0),
				end * 0.5 + Vector3(-0.06, 0.1, 0.02), end * 0.7, end]
			Shapes.streak(b, "ContactFork%d_%d" % [beat,index], points, 0.028,
				Color(0.5, 0.85, 1), 0.015 + beat * 0.18 + index * 0.006, 0.10)
	b.particles("Sparks", "energy/electric_sparks_2", "", 20, 0.05, 0.5,
		Color(0.3, 0.65, 1), Vector2(0.055, 0.10), Vector2(0.8, 1.9), Vector3(0, -1.8, 0))
	b.particles("Residual", "energy/electric_sparks_2", "", 8, 0.25, 0.4,
		Color(0.12, 0.3, 0.8), Vector2(0.025, 0.05), Vector2(0.2, 0.4), Vector3(0, -0.5, 0))
	b.light("ContactLight", Color(0.2, 0.5, 1), 0.02, 1.7, Vector3(0, 0.1, 0))

static func electric_link() -> Node3D:
	var b: Tools = Tools.new("Beam")
	for variant: int in 4:
		var points: Array[Vector3] = []
		for step: int in 17:
			var t: float = step / 16.0
			var envelope: float = sin(t * PI)
			points.append(Vector3(sin(step * 4.7 + variant * 2) * 0.37 * envelope,
				(sin(step * 2.3 + variant) * 0.25 + 0.15) * envelope, t))
		var start: float = variant * 0.06
		Shapes.streak(b, "Path" + str(variant), points, 0.040 if variant == 0 else 0.023,
			Color(0.98, 1, 1) if variant == 0 else Color(0.7, 0.9, 1), start, 0.065, true)
		for branch: int in 2:
			var source: Vector3 = points[5 + branch * 5]
			var side: float = -1.0 if branch == 0 else 1.0
			Shapes.streak(b, "Branch%d_%d" % [variant,branch],
				[source, source + Vector3(side * 0.19, 0.08, 0.07), source + Vector3(side * 0.3, -0.12, 0.1),
				 source + Vector3(side * 0.46, 0.06, 0.14)], 0.012, Color(0.3, 0.6, 1), start + 0.012, 0.06, true)
	b.flash("Release", Vector3.ZERO, Color(0.5, 0.85, 1), 0, 0.10)
	return b.finish()
