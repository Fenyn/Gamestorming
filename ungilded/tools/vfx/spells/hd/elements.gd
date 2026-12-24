extends RefCounted
## Elemental Toss in air, water, metal and wood: a thrown chunk and what it does on contact.
## Same size, weight and length as Recipes.stone_impact. +z runs away from the caster.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const H: float = 0.75
const WHITE: Color = Color.WHITE
const STEEL: Dictionary = {"dark": Color(0.1, 0.12, 0.17), "mid": Color(0.42, 0.47, 0.56), "bright": Color(0.92, 0.96, 1.0), "vein": 0.0, "rim": 0.35}
const BARK: Dictionary = {"dark": Color(0.09, 0.05, 0.03), "mid": Color(0.36, 0.22, 0.12), "bright": Color(0.6, 0.41, 0.24), "vein": 0.05, "rim": 0.15}
const PITH: Dictionary = {"dark": Color(0.42, 0.27, 0.13), "mid": Color(0.8, 0.6, 0.34), "bright": Color(1.0, 0.87, 0.6), "vein": 0.0, "rim": 0.1}

static func roll(salt: int) -> RandomNumberGenerator:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = salt
	return random

## A thrown piece: up, down, one bounce, then it lies there until it dissolves.
static func toss(k: Kit, node: Node3D, way: Vector3, reach: float, top: float, land: float, turns: Vector3, rest: float, flat: Vector3) -> void:
	k.curve(node, "position", [[0, way * 0.1 + Vector3.UP * H], [land * 0.3, way * reach * 0.42 + Vector3.UP * (H + top)], [land * 0.62, way * reach * 0.75 + Vector3.UP * (H + top) * 0.62],
		[land, way * reach + Vector3.UP * rest], [land + 0.1, way * reach * 1.09 + Vector3.UP * (rest + 0.1)], [land + 0.2, way * reach * 1.15 + Vector3.UP * rest], [2.2, way * reach * 1.15 + Vector3.UP * rest]])
	k.curve(node, "rotation", [[0, flat - turns], [land + 0.2, flat]])

static func leaf(k: Kit) -> ShaderMaterial:
	return k.shader("glyph", {"atlas": load("res://assets/sprites/fx/spell_glyphs.res"), "first": 16, "choices": 4, "energy": 1.05, "flip": 0.7})

static func melt(k: Kit, node: Node3D) -> void:
	k.param(node, "dissolve", [[0.0, 0.0], [1.6, 0.0], [2.2, 1.05]])

## Slicing crescents cross the target, then the wind they carried spins up around it and lets go.
static func air(k: Kit) -> void:
	var m: Dictionary = Shapes.material("wind")
	var p: Array = m["light"]
	k.pool("FloorLight", 1.4, p[1], p[1], 0.8, [[0, 1.3], [0.14, 0.6, 0.5], [0.6, 0.0]])
	k.halo("Flash", 0.8, H, p[1], WHITE, 2.0, [[0, 1.2], [0.04, 1.0], [0.13, 0.0]], 2.4, 0.5, 0.7)
	for index: int in 4:
		Feats.cut(k, m, "Slice" + str(index), [3.1, 2.7, 2.9, 2.3][index], [0.85, 0.75, 0.95, 0.7][index], index * 0.055, 0.07, 0.05,
			{"tilt": [-0.5, 0.75, 0.1, -1.2][index], "flip": [1.0, -1.0, 1.0, -1.0][index], "width": [0.3, 0.24, 0.2, 0.18][index], "through": 0.3, "reach": 1.0, "follow": 2})
	# The whirl: bands at rising heights, each a turning arc.
	for index: int in 5:
		var up: float = index / 4.0
		var hoop: MeshInstance3D = k.band("Whirl" + str(index), 0.55 + up * 0.35, 0.16, p[1], p[2], 1.25, {"taper": 1.0, "breakup": 0.8, "along_scale": 3.0, "cover": 0.45})
		var at: float = 0.1 + index * 0.035
		hoop.position.y = 0.08 + up * 1.25
		k.curve(hoop, "rotation", [[0, Vector3(0.1 * sin(index * 2.0), index * 1.9, 0.12 * cos(index * 1.7))], [1.1, Vector3(-0.08, index * 1.9 - 15.0, 0.08), 0.8]])
		k.curve(hoop, "scale", [[at, Vector3.ONE * 0.55, 0.5], [at + 0.3, Vector3.ONE], [0.95, Vector3.ONE * 1.7, 1.5]])
		k.param(hoop, "head", [[0, 0.72]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.0], [0.6, 0.8], [0.95, 0.0]])
	var ring: MeshInstance3D = k.band("Push", 0.7, 0.26, p[1], p[2], 0.9, {"breakup": 1.0, "along_scale": 5.0, "cover": 0.4})
	ring.position.y = 0.07
	k.curve(ring, "scale", [[0, Vector3.ONE * 0.3, 0.4], [0.35, Vector3.ONE * 2.1]])
	k.param(ring, "amount", [[0, 1.0], [0.18, 0.8], [0.36, 0.0]])
	Shapes.dust(k, "Dust", Color(0.3, 0.34, 0.33), Color(0.78, 0.86, 0.83), 0.04, 0.5, 16, 0.45)
	k.emit("Leaves", 22, 0.06, 1.7, Vector2(0.15, 0.28), leaf(k),
		{"from": "ring", "radius": 0.6, "inner": 0.2, "height": 0.7, "offset": Vector3(0, 0.5, 0), "spread": 50.0, "speed": Vector2(1.6, 3.6), "radial": Vector2(0.6, 1.8), "damping": Vector2(2, 3), "gravity": Vector3(0, -2.2, 0), "turn": 260.0, "turbulence": 1.0, "burst": 0.85, "scale": [[0, 0.3], [0.1, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Streaks", 26, 0.0, 0.4, Vector2(0.4, 0.9), k.motes(3, p[1], p[2], 2.0), {"radius": 0.1, "offset": Vector3(0, H, 0), "speed": Vector2(3.5, 7.5), "damping": Vector2(7, 11), "stretch": 11.0, "spin": false})
	k.light("Hit", p[1], 2.8, Vector3(0, H, 0.4), [[0, 3.0], [0.1, 1.3, 0.5], [0.6, 0.0]])

## The ball bursts at the chest, a torn crown of it stands up from the floor and falls into a puddle that ripples.
static func water(k: Kit) -> void:
	var m: Dictionary = Shapes.material("water")
	var p: Array = m["light"]
	var s: Array = m["solid"]
	k.pool("FloorLight", 1.3, p[1], p[1], 0.8, [[0, 1.3], [0.14, 0.6, 0.5], [0.6, 0.0]])
	k.halo("Flash", 0.8, H, p[1], p[2], 2.0, [[0, 1.1], [0.04, 1.0], [0.13, 0.0]], 2.4, 0.4, 0.7)
	var wet: ShaderMaterial = k.shader("puff", Forms.matter(m))
	k.emit("Burst", 30, 0.0, 0.5, Vector2(0.55, 1.15), wet, {"radius": 0.2, "offset": Vector3(0, H, 0), "speed": Vector2(1.6, 4.2), "damping": Vector2(4, 6), "gravity": Vector3(0, -5, 0), "scale": [[0, 0.75], [0.25, 1.0], [1, 0.45]]})
	k.emit("Ropes", 30, 0.0, 0.5, Vector2(0.35, 0.8), k.motes(3, s[1], p[2], 1.5), {"radius": 0.12, "offset": Vector3(0, H, 0), "direction": Vector3(0, 0.5, 0.6), "spread": 80.0, "speed": Vector2(2.6, 5.6), "gravity": Vector3(0, -10, 0), "stretch": 4.5, "spin": false})
	for layer: int in 2:
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var profile: Array[Vector2] = [Vector2(0.5, 0.0), Vector2(0.58, 0.22), Vector2(0.72, 0.5), Vector2(0.94, 0.78), Vector2(1.2, 0.96), Vector2(1.44, 1.0)]
		for step: int in 40:
			for level: int in profile.size() - 1:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var t: float = (step + corner.x) / 40.0
					var line: Vector2 = profile[level + corner.y]
					surface.set_uv(Vector2(t, (level + corner.y) / float(profile.size() - 1)))
					surface.add_vertex(Vector3(cos(t * TAU) * line.x, line.y, sin(t * TAU) * line.x) * [0.8, 0.5][layer])
		var wall: MeshInstance3D = k.add("Wall" + str(layer), surface.commit(), k.shader("surf", {"deep": s[0], "tint": s[1], "core": p[2], "across": [5.0, 3.0][layer], "clear": 0.12, "energy": 1.2, "torn": [11.0, 8.0][layer], "soft": 1.0}))
		wall.rotation.y = 1.3 + layer * 2.0
		var at: float = 0.07 + layer * 0.08
		k.curve(wall, "scale", [[0, Vector3(0.35, 0.02, 0.35)], [at, Vector3(0.35, 0.02, 0.35), 0.45], [at + 0.17, Vector3(0.95, 1.05, 0.95)], [at + 0.28, Vector3(1.05, 0.9, 1.05)], [at + 0.56, Vector3(1.4, 0.03, 1.4), 1.9]])
		k.param(wall, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.0], [at + 0.56, 1.0], [at + 0.57, 0.0]])
		k.param(wall, "flow", [[0, 0.0], [1.0, 1.2]])
	k.emit("Flung", 54, 0.02, 0.75, Vector2(0.12, 0.32), k.motes(0, s[1], p[2], 1.6), {"radius": 0.25, "offset": Vector3(0, H * 0.8, 0), "spread": 75.0, "speed": Vector2(2.2, 4.8), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	k.mark("Puddle", 1.35, (s[0] as Color).lerp(s[1], 0.3), p[1], 0.8, [[0, 0.0], [0.06, 0.0], [0.22, 0.95], [1.7, 0.85], [2.3, 0.0]], [[0, 0.0], [0.15, 0.9], [0.9, 0.15], [2.0, 0.0]], {"cover": 0.85, "grain": 0.5})
	for index: int in 3:
		var ripple: MeshInstance3D = k.band("Ripple" + str(index), 0.8, 0.07, p[1], p[2], 1.0, {"breakup": 0.45, "along_scale": 4.0, "hard": 0.6, "cover": 0.5})
		var start: float = 0.5 + index * 0.26
		ripple.position = Vector3([0.0, 0.18, -0.12][index], 0.05, [0.0, 0.1, 0.16][index])
		k.curve(ripple, "scale", [[start, Vector3.ONE * 0.15, 0.6], [start + 0.6, Vector3.ONE * 1.25]])
		k.param(ripple, "amount", [[0, 0.0], [start, 0.0], [start + 0.05, 0.9], [start + 0.6, 0.0]])
	k.light("Hit", p[1], 2.8, Vector3(0, H, 0.4), [[0, 3.0], [0.1, 1.3, 0.5], [0.6, 0.0]])

## A long spike goes through and stands shaking in the floor behind. Smaller ones fan out past it.
static func metal(k: Kit) -> void:
	var m: Dictionary = Shapes.material("steel")
	var hot: Array = [Color(0.9, 0.4, 0.08), Color(1.0, 0.7, 0.25), Color(1.0, 0.96, 0.8)]
	k.pool("FloorLight", 1.3, hot[1], hot[1], 0.9, [[0, 1.4], [0.12, 0.6, 0.5], [0.4, 0.0]])
	k.halo("Flash", 0.85, H, hot[1], hot[2], 2.6, [[0, 1.2], [0.04, 1.0], [0.13, 0.0]], 2.4, 0.5, 0.7)
	Feats.spark(k, m, "Bite", 1.6, H, 0.0, 7.0)
	var line: MeshInstance3D = k.tail("Pierce", 3.0, 0.075, Color(0.5, 0.72, 1.0), WHITE, 2.4, k.root)
	line.rotation.y = PI
	k.curve(line, "position", [[0, Vector3(0, H, 0.5)], [0.05, Vector3(0, H - 0.15, 1.1)]])
	k.param(line, "amount", [[0, 1.3], [0.07, 1.0], [0.16, 0.0]])
	var random: RandomNumberGenerator = roll(31)
	for index: int in 11:
		var big: bool = index == 0
		var length: float = 1.25 if big else random.randf_range(0.35, 0.68)
		var side: float = 0.12 if big else (-1.25 + 2.5 * (index - 1) / 9.0 + random.randf_range(-0.12, 0.12))
		var out: float = 0.78 if big else random.randf_range(0.5, 1.35)
		var way: Vector3 = Vector3(sin(side), 0, cos(side))
		var shard: MeshInstance3D = k.crystal("Spike" + str(index), length, length * (0.075 if big else 0.1), 500 + index, STEEL, 4)
		shard.rotation_order = EULER_ORDER_YXZ
		var sunk: float = PI * (0.76 if big else random.randf_range(0.66, 0.88))
		var fly: float = 0.05 + out * 0.05
		var land: Vector3 = Vector3(way.x * out, length * 0.62 * -cos(sunk), way.z * out)
		# The tip sits just under the floor, so the end stands up and back along its path.
		var back: Vector3 = -way * sin(sunk) * length * 0.85
		k.curve(shard, "position", [[0, Vector3.UP * H + way * 0.1], [fly, land + back + Vector3.UP * length * -cos(sunk) * 0.25]])
		var shake: Array = [[0, Vector3(PI * 0.55, side, 0)], [fly - 0.01, Vector3(PI * 0.6, side, 0)], [fly, Vector3(sunk, side, 0)]]
		for beat: int in 7:
			shake.append([fly + 0.035 * (beat + 1), Vector3(sunk + (0.2 if big else 0.12) * pow(0.62, beat) * (1.0 if beat % 2 == 0 else -1.0), side, 0)])
		shake.append([fly + 0.32, Vector3(sunk, side, 0)])
		k.curve(shard, "rotation", shake)
		k.curve(shard, "scale", [[0, Vector3(1.0, 1.25, 1.0)], [fly, Vector3(1.0, 1.25, 1.0)], [fly + 0.03, Vector3.ONE]])
		melt(k, shard)
		if big:
			var glint: MeshInstance3D = k.halo("Glint", 0.34, land.y + 0.35, Color(0.7, 0.85, 1.0), WHITE, 2.4, [[0, 0.0], [0.42, 0.0], [0.5, 1.0], [0.66, 0.0]], 2.0, 0.6, 0.3)
			glint.position += Vector3(land.x + back.x, 0, land.z + back.z)
	k.mark("Cracks", 1.1, Color(0.03, 0.03, 0.04), hot[1], 1.4, [[0, 0.0], [0.05, 0.0], [0.08, 0.9], [1.7, 0.9], [2.3, 0.0]], [[0, 0.0], [0.05, 0.0], [0.08, 1.0], [0.35, 0.0]], {"radial": 1.0, "cover": 0.75}).position += Vector3(0, 0, 0.6)
	k.emit("Sparks", 44, 0.0, 0.5, Vector2(0.25, 0.6), k.motes(3, hot[1], hot[2], 2.6), {"radius": 0.08, "offset": Vector3(0, H, 0), "direction": Vector3(0, 0.45, 1), "spread": 62.0, "speed": Vector2(3.0, 8.0), "damping": Vector2(3, 6), "gravity": Vector3(0, -11, 0), "stretch": 9.0, "spin": false})
	k.emit("Embers", 20, 0.05, 0.85, Vector2(0.05, 0.1), k.motes(2, hot[1], hot[2], 2.2), {"radius": 0.1, "offset": Vector3(0, H, 0), "direction": Vector3(0, 0.6, 1), "spread": 60.0, "speed": Vector2(1.5, 4.0), "gravity": Vector3(0, -9, 0), "turn": 300.0})
	Shapes.dust(k, "Dust", Color(0.2, 0.2, 0.22), Color(0.62, 0.62, 0.64), 0.05, 0.5, 14, 0.5)
	k.light("Hit", hot[1], 2.8, Vector3(0, H, 0.4), [[0, 3.4], [0.1, 1.4, 0.5], [0.35, 0.0]])

## One length of log. The cut ends show pale wood.
static func log_piece(k: Kit, label: String, length: float, thick: float, parent: Node3D = null) -> Node3D:
	var body: Node3D = Node3D.new()
	body.name = label
	(parent if parent != null else k.root).add_child(body)
	var shape: CylinderMesh = CylinderMesh.new()
	shape.height = length
	shape.top_radius = thick
	shape.bottom_radius = thick * 1.12
	shape.radial_segments = 8
	shape.rings = 1
	k.add(label + "Bark", shape, k.shader("crystal", BARK), body)
	# These materials keep no depth, so the ends are flat discs seen from outside only, drawn after the bark.
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for end: float in [1.0, -1.0]:
		var wide: float = thick * (0.8 if end > 0.0 else 0.9)
		for side: int in 8:
			var from: float = side * TAU / 8.0
			var to: float = (side + 1) * TAU / 8.0
			var rim: Array[Vector3] = [Vector3(sin(from) * wide, end * (length * 0.5 + 0.005), cos(from) * wide), Vector3(sin(to) * wide, end * (length * 0.5 + 0.005), cos(to) * wide)]
			for vertex: Vector3 in [Vector3(0, end * (length * 0.5 + 0.005), 0), rim[1 if end > 0.0 else 0], rim[0 if end > 0.0 else 1]]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	k.add(label + "Pith", surface.commit(), k.shader("crystal", PITH), body).sorting_offset = 0.2
	return body

## The log breaks: two halves and split staves tumble and bounce, bark and leaves come down after.
static func wood(k: Kit) -> void:
	var warm: Array = [Color(0.7, 0.42, 0.15), Color(1.0, 0.72, 0.36), Color(1.0, 0.92, 0.7)]
	k.pool("FloorLight", 1.3, warm[1], warm[1], 0.8, [[0, 1.3], [0.12, 0.6, 0.5], [0.4, 0.0]])
	k.halo("Flash", 0.85, H, warm[1], warm[2], 2.4, [[0, 1.2], [0.04, 1.0], [0.13, 0.0]], 2.4, 0.5, 0.7)
	var ring: MeshInstance3D = k.band("DustRing", 0.7, 0.3, Color(0.66, 0.5, 0.32), Color(0.98, 0.84, 0.6), 0.8, {"breakup": 1.0, "along_scale": 5.0, "cover": 0.5})
	ring.position.y = 0.08
	k.curve(ring, "scale", [[0, Vector3.ONE * 0.3, 0.4], [0.35, Vector3.ONE * 2.1]])
	k.param(ring, "amount", [[0, 1.0], [0.18, 0.8], [0.36, 0.0]])
	for index: int in 2:
		var half: Node3D = log_piece(k, "Half" + str(index), 0.5, 0.16)
		var way: Vector3 = Vector3([-0.8, 0.75][index], 0, [0.45, 0.7][index]).normalized()
		toss(k, half, way, [0.95, 0.8][index], [0.5, 0.7][index], [0.5, 0.58][index], Vector3([8.0, -7.0][index], 1.5, 0), 0.16, Vector3(PI * 0.5, [0.6, -0.9][index], 0))
		for part: Node in half.get_children():
			melt(k, part)
	var random: RandomNumberGenerator = roll(57)
	for index: int in 14:
		var length: float = random.randf_range(0.28, 0.72)
		var tone: Dictionary = (PITH if index % 3 != 0 else BARK)
		var stave: MeshInstance3D = k.crystal("Stave" + str(index), length, length * random.randf_range(0.07, 0.12), 600 + index, tone, 4)
		var angle: float = index * 2.4
		toss(k, stave, Vector3(cos(angle), 0, sin(angle)), random.randf_range(0.55, 1.4), random.randf_range(0.25, 0.85), random.randf_range(0.42, 0.62),
			Vector3(random.randf_range(5, 11), random.randf_range(-3, 3), 1.0), 0.05, Vector3(PI * 0.5, random.randf() * TAU, 0))
		melt(k, stave)
	k.emit("Chips", 30, 0.0, 0.7, Vector2(0.09, 0.2), k.shader("glyph", Forms.glyphs(15, 1, [BARK["dark"], BARK["mid"], PITH["mid"]], 1.0)), {"radius": 0.12, "offset": Vector3(0, H, 0), "speed": Vector2(2.4, 5.4), "gravity": Vector3(0, -10, 0), "turn": 500.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	k.emit("Splinters", 30, 0.0, 0.42, Vector2(0.25, 0.6), k.motes(3, warm[1], warm[2], 1.8), {"radius": 0.1, "offset": Vector3(0, H, 0), "speed": Vector2(3.0, 7.0), "damping": Vector2(5, 9), "gravity": Vector3(0, -7, 0), "stretch": 8.0, "spin": false})
	var dust: ShaderMaterial = k.shader("puff", {"ramp": load("res://tools/vfx/spells/hd/recipes.gd").smoke_ramp(Color(0.24, 0.15, 0.09), Color(0.82, 0.64, 0.42)), "energy": 1.0, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.75})
	k.emit("Dust", 14, 0.0, 0.55, Vector2(0.5, 1.05), dust, {"radius": 0.2, "offset": Vector3(0, H, 0), "speed": Vector2(1.2, 3.2), "damping": Vector2(4, 7), "turn": 60.0, "scale": [[0, 0.4], [0.3, 1.0], [1, 1.3]]})
	Shapes.dust(k, "LowDust", Color(0.26, 0.18, 0.11), Color(0.8, 0.64, 0.44), 0.05, 0.4, 12, 0.6)
	k.emit("Leaves", 16, 0.05, 1.9, Vector2(0.15, 0.27), leaf(k),
		{"radius": 0.35, "offset": Vector3(0, H + 0.2, 0), "spread": 80.0, "speed": Vector2(1.6, 3.4), "damping": Vector2(3, 4), "gravity": Vector3(0, -1.9, 0), "turn": 200.0, "turbulence": 0.8, "scale": [[0, 0.3], [0.1, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.light("Hit", warm[1], 2.8, Vector3(0, H, 0.4), [[0, 3.4], [0.1, 1.4, 0.5], [0.35, 0.0]])

## The thrown chunks. The runtime flies the head with its -z along the path.
static func head(k: Kit, node: Node3D, kind: String) -> void:
	var label: String = String(node.name)
	match kind:
		"gust":
			for index: int in 3:
				var arc: MeshInstance3D = k.band(label + "Arc" + str(index), 0.4 - index * 0.09, 0.2 - index * 0.03, Color(0.62, 0.95, 0.88), WHITE, 1.9, {"taper": 1.0, "breakup": 0.2, "hard": 0.6, "cover": 0.6, "edge": 0.35, "upright": 1.0}, PI * 0.95, node)
				k.param(arc, "amount", [[0, 1.0]])
				k.param(arc, "tilt", [[0, index * TAU / 3.0], [0.6, index * TAU / 3.0 - 26.0]])
		"blob":
			var round: QuadMesh = QuadMesh.new()
			round.size = Vector2.ONE * 0.78
			var skin: Dictionary = Shapes.material("water")
			var drop: MeshInstance3D = k.add(label + "Round", round, k.shader("shell", {"deep": skin["solid"][0], "tint": skin["solid"][1], "core": skin["light"][2], "energy": 1.3, "fill": 0.95, "lines": 0.0, "cells": 34.0, "camera_pull": 0.1}), node)
			k.param(drop, "amount", [[0, 1.0]])
			k.curve(drop, "scale", [[0, Vector3(1.0, 1.0, 1.0)], [0.08, Vector3(1.12, 0.9, 1.0)], [0.16, Vector3(0.92, 1.08, 1.0)], [0.24, Vector3(1.1, 0.92, 1.0)], [0.32, Vector3(0.94, 1.06, 1.0)], [0.4, Vector3(1.08, 0.94, 1.0)], [0.5, Vector3.ONE]])
			var ball: ShaderMaterial = k.shader("puff", Forms.matter(Shapes.material("water")))
			k.emit(label + "Ball", 20, 0.0, 0.16, Vector2(0.5, 0.72), ball, {"stream": true, "radius": 0.07, "speed": Vector2(0.05, 0.3), "scale": [[0, 0.7], [0.4, 1.0], [1, 0.6]]}, node)
			k.halo(label + "Shine", 0.2, 0.08, Color(0.6, 0.9, 1.0), WHITE, 2.2, [[0, 1.0], [2.0, 1.0]], 2.0, 0.0, 0.5, node)
		"spike":
			var spike: MeshInstance3D = k.crystal(label + "Spike", 1.2, 0.1, 500, STEEL, 4)
			k.hang(spike, node)
			spike.rotation_order = EULER_ORDER_YXZ
			spike.position = Vector3(0, 0, 0.7)
			k.curve(spike, "rotation", [[0, Vector3(-PI * 0.5, 0, 0)]])
			k.tail(label + "Streak", 1.7, 0.1, Color(0.55, 0.68, 0.85), WHITE, 1.8, node)
		"log":
			var piece: Node3D = log_piece(k, label + "Log", 0.95, 0.15, node)
			k.curve(piece, "rotation", [[0, Vector3(0.4, 0, 0.25)], [0.6, Vector3(-12.5, 0, 0.25)]])

static func trail(k: Kit, node: Node3D, kind: String) -> void:
	var label: String = String(node.name)
	var world: Dictionary = {"stream": true, "local": false}
	match kind:
		"gust":
			var p: Array = Shapes.material("wind")["light"]
			k.tail(label + "Tail", 1.6, 0.3, p[1], p[2], 0.9, node)
			k.emit(label + "Wisps", 26, 0.0, 0.35, Vector2(0.3, 0.6), k.motes(3, p[1], p[2], 1.6), world.merged({"radius": 0.25, "speed": Vector2(0.4, 1.4), "stretch": 8.0, "spin": false}), node)
			k.emit(label + "Leaves", 10, 0.0, 0.7, Vector2(0.14, 0.24), leaf(k), world.merged({"radius": 0.2, "speed": Vector2(0.4, 1.2), "gravity": Vector3(0, -2, 0), "turn": 260.0, "scale": [[0, 0.4], [0.15, 1.0], [1, 0.0]]}), node)
		"blob":
			var m: Dictionary = Shapes.material("water")
			k.emit(label + "Wake", 34, 0.0, 0.3, Vector2(0.2, 0.42), k.shader("puff", Forms.matter(m)), world.merged({"radius": 0.1, "speed": Vector2(0.2, 0.7), "gravity": Vector3(0, -3, 0), "scale": [[0, 1.0], [1, 0.2]]}), node)
			k.emit(label + "Drops", 34, 0.0, 0.5, Vector2(0.07, 0.17), k.motes(0, m["solid"][1], m["light"][2], 1.6), world.merged({"radius": 0.18, "speed": Vector2(0.4, 1.3), "gravity": Vector3(0, -7, 0), "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]}), node)
		"spike":
			k.emit(label + "Sparks", 22, 0.0, 0.3, Vector2(0.14, 0.32), k.motes(3, Color(1.0, 0.7, 0.25), Color(1.0, 0.96, 0.8), 2.2), world.merged({"radius": 0.05, "speed": Vector2(0.5, 1.6), "gravity": Vector3(0, -5, 0), "stretch": 7.0, "spin": false}), node)
		"log":
			var bark: ShaderMaterial = k.shader("glyph", Forms.glyphs(15, 1, [BARK["dark"], BARK["mid"], PITH["mid"]], 1.0))
			k.emit(label + "Bark", 22, 0.0, 0.5, Vector2(0.08, 0.17), bark, world.merged({"radius": 0.25, "speed": Vector2(0.4, 1.3), "gravity": Vector3(0, -6, 0), "turn": 400.0, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]}), node)
			k.emit(label + "Leaves", 8, 0.0, 0.8, Vector2(0.14, 0.24), leaf(k), world.merged({"radius": 0.2, "speed": Vector2(0.3, 1.0), "gravity": Vector3(0, -2, 0), "turn": 260.0, "scale": [[0, 0.4], [0.15, 1.0], [1, 0.0]]}), node)
