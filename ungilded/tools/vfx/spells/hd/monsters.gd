extends RefCounted
## Shapes for what monsters do to an area: spat acid, thrown splinters, rolling stone, waves, and roars.
## Same contract as feats.gd. A cone's middle is the origin and it runs along +z; a line starts at the origin.
## Nodes named Even* keep their shape when a line is stretched to fit (StockSpellFx.Stretch).
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")

static func splat(k: Kit, m: Dictionary, label: String, at: Vector3, radius: float, start: float, gone: float) -> void:
	var p: Array = m["light"]
	var stain: MeshInstance3D = k.mark(label, radius, (m["solid"][0] as Color).lerp(m["solid"][1], 0.45), p[1], 1.5, [[0, 0.0], [start, 0.0], [start + 0.04, 1.0], [gone - 0.35, 0.9], [gone, 0.0]], [[0, 0.0], [start, 1.6], [gone - 0.3, 0.5], [gone, 0.0]], {"cover": 0.9, "grain": 0.4})
	stain.position += Vector3(at.x, 0, at.z)
	stain.rotation.y = at.x * 3.0 + at.z
	k.curve(stain, "scale", [[start, Vector3.ONE * 0.3, 0.4], [start + 0.12, Vector3.ONE * 1.1], [start + 0.2, Vector3.ONE]])

## Gouts of liquid arc out of the mouth, land and lie there bubbling.
static func spew(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	var mouth: Vector3 = Vector3(0, 1.15, -half + 0.4)
	k.pool("FloorLight", half * 1.3, p[1], p[1], 1.1, [[0, 0.0], [0.2, 1.2], [0.8, 0.8], [1.8, 0.0]])
	k.light("Glow", p[1], half * 2.2, Vector3(0, 1.2, 0), [[0, 0.0], [0.15, 2.4], [0.8, 1.2], [1.6, 0.0]])
	k.halo("Mouth", 0.7, 0.0, p[1], p[2], 1.4, [[0, 1.3], [0.35, 1.0], [0.5, 0.0]], 2.2, 0.4, 0.7).position = mouth
	for gout: int in 3:
		var at: float = gout * 0.11
		var throw: float = run * (1.55 + gout * 0.2)
		Forms.puffs(k, m, "Gout" + str(gout), 30, at, 0.62, Vector2(0.45, 1.0), {"radius": 0.08, "offset": mouth, "direction": Vector3(0, 0.22, 1), "spread": 17.0, "speed": Vector2(0.65, 1.15) * throw, "gravity": Vector3(0, -7.5, 0), "burst": 0.75, "scale": [[0, 0.35], [0.4, 1.0], [1, 0.8]]}, 0.95)
		k.emit("Drops" + str(gout), 26, at, 0.65, Vector2(0.1, 0.26), k.motes(0, p[1], p[2], 1.8), {"radius": 0.1, "offset": mouth, "direction": Vector3(0, 0.3, 1), "spread": 24.0, "speed": Vector2(0.6, 1.4) * throw, "gravity": Vector3(0, -8.5, 0), "burst": 0.6, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Jet", 34, 0.0, 0.42, Vector2(0.6, 1.4), k.motes(3, p[1], p[2], 1.9), {"radius": 0.06, "offset": mouth, "direction": Vector3(0, 0.12, 1), "spread": 15.0, "speed": Vector2(1.6, 2.4) * run, "gravity": Vector3(0, -5, 0), "stretch": 8.0, "spin": false, "burst": 0.6})
	var random: RandomNumberGenerator = Styles.dice(look, 31)
	var index: int = 0
	for row: int in 4:
		for place: int in row + 1:
			var out: float = run * (0.24 + row * 0.215)
			var angle: float = 0.0 if row == 0 else (float(place) / row - 0.5) * PI * 0.4 + random.randf_range(-0.05, 0.05)
			splat(k, m, "Splat" + str(index), Vector3(sin(angle) * out, 0, -half + cos(angle) * out), random.randf_range(0.6, 0.95), 0.16 + row * 0.08, 1.9)
			index += 1
	k.emit("Fizz", 60, 0.35, 0.8, Vector2(0.08, 0.24), k.motes(0, p[1], p[2], 1.6), {"from": "ring", "radius": half * 0.8, "offset": Vector3(0, 0.12, half * 0.2), "spread": 10.0, "speed": Vector2(0.4, 1.3), "burst": 0.2, "scale": [[0, 0.1], [0.75, 1.0], [0.85, 1.35], [0.9, 0.0], [1, 0.0]]})
	Shapes.dust(k, "Fume", (m["solid"][0] as Color) * 0.8, (m["solid"][1] as Color).lerp(p[1], 0.3), 0.45, half * 0.7, 26, 0.4)

## The body throws out a fan of wooden splinters that stick in the floor.
static func splinters(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	var body: Vector3 = Vector3(0, 0.6, -half + 0.2)
	var random: RandomNumberGenerator = Styles.dice(look, 32)
	k.pool("FloorLight", half * 1.3, p[1], p[1], 0.9, [[0, 0.0], [0.05, 1.2], [0.5, 0.6], [1.1, 0.0]])
	k.light("Glow", p[1], half * 2.2, Vector3(0, 1.0, 0), [[0, 0.0], [0.04, 2.0], [0.6, 0.0]])
	for index: int in 24:
		var angle: float = random.randf_range(-0.7, 0.7)
		var out: float = run * sqrt(random.randf_range(0.1, 1.0))
		var way: Vector3 = Vector3(sin(angle), 0, cos(angle))
		var length: float = random.randf_range(0.5, 1.0)
		var tone: float = random.randf_range(0.8, 1.15)
		var shard: MeshInstance3D = k.crystal("Shard" + str(index), length, length * 0.1, 300 + index, {"dark": Color(0.12, 0.07, 0.04) * tone, "mid": Color(0.5, 0.32, 0.16) * tone, "bright": Color(0.98, 0.78, 0.46) * tone, "vein": 0.03, "rim": 0.12}, 4)
		var sunk: float = PI * random.randf_range(0.66, 0.9)
		var at: float = floorf(index / 8.0) * 0.07 + random.randf_range(0.0, 0.03)
		var fly: float = 0.07 + out * 0.028
		var land: Vector3 = Vector3(way.x * out, 0.3 * length, -half + way.z * out)
		# The point leads: it flies tip first and stands leaning back along its path.
		shard.rotation_order = EULER_ORDER_YXZ
		k.curve(shard, "rotation", [[0, Vector3(PI * 0.55, angle, 0)], [at + fly - 0.01, Vector3(PI * 0.6, angle, 0)], [at + fly, Vector3(sunk, angle, 0)], [at + fly + 0.05, Vector3(sunk - 0.2, angle, 0)], [at + fly + 0.1, Vector3(sunk - 0.03, angle, 0)]])
		k.curve(shard, "position", [[at, body], [at + fly, land + Vector3.UP * length * 0.35]])
		k.curve(shard, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.02, Vector3(1.0, 1.35, 1.0)], [at + fly, Vector3(1.0, 1.35, 1.0)], [at + fly + 0.04, Vector3.ONE]])
		k.param(shard, "dissolve", [[0, 0.0], [1.25, 0.0], [1.7, 1.05]])
	for burst: int in 3:
		k.emit("Trail" + str(burst), 22, burst * 0.07, 0.3, Vector2(0.7, 1.6), k.motes(3, p[1], p[2], 1.9), {"radius": 0.12, "offset": body, "direction": Vector3(0, 0.02, 1), "spread": 36.0, "flatness": 0.8, "speed": Vector2(2.0, 3.6) * run, "stretch": 14.0, "spin": false, "burst": 0.9})
	Feats.spark(k, m, "Burst", 1.7, 0.6, 0.0, 13.0)
	(k.root.get_node("Burst") as Node3D).position = body
	k.emit("Bark", 30, 0.02, 0.8, Vector2(0.1, 0.26), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("wood")["solid"], 0.6)), {"radius": 0.15, "offset": body, "direction": Vector3(0, 0.35, 1), "spread": 42.0, "speed": Vector2(2.0, 6.0), "gravity": Vector3(0, -10, 0), "turn": 500.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	Forms.accent(k, m, "Shed", 0.05, half * 0.7, 0.8, 22)

## A ball of mucus bursts: a crown of it stands up, ropes fall outward and the floor is coated.
static func mucus(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Forms.pool(k, m, look)
	Forms.flash(k, m, "Flash", area * 0.9, 0.0, 1.0, 0.5)
	var random: RandomNumberGenerator = Styles.dice(look, 33)
	for index: int in 11:
		var angle: float = index * TAU / 11.0 + random.randf_range(-0.12, 0.12)
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var out: float = area * random.randf_range(0.7, 0.98)
		var high: float = random.randf_range(0.9, 1.7)
		var points: Array[Vector3] = []
		for step: int in 13:
			var t: float = step / 12.0
			points.append(way * out * t + Vector3.UP * (0.08 + high * 4.0 * t * (1.0 - t)))
		Styles.cord(k, "Rope" + str(index), points, random.randf_range(0.05, 0.1), m["solid"], 0.01, 0.2, 0.55 + random.randf_range(0.0, 0.2), {"energy": 1.2})
		splat(k, m, "Splat" + str(index), way * out, random.randf_range(0.35, 0.6), 0.2, 1.8)
	Forms.puffs(k, m, "Crown", 44, 0.0, 0.6, Vector2(0.45, 1.0), {"from": "ring", "radius": 0.5, "spread": 24.0, "speed": Vector2(2.6, 5.2), "radial": Vector2(1.5, 3.4), "gravity": Vector3(0, -9, 0), "burst": 0.9}, 0.95)
	k.emit("Drops", 44, 0.0, 0.75, Vector2(0.1, 0.28), k.motes(0, p[1], p[2], 1.8), {"radius": 0.25, "offset": Vector3(0, 0.3, 0), "spread": 62.0, "speed": Vector2(3.5, 7.0), "gravity": Vector3(0, -12, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})

static func rock(k: Kit, label: String, radius: float, seed_value: int, parent: Node3D) -> MeshInstance3D:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	var rings: Array = []
	for level: int in 10:
		var up: float = PI * level / 9.0
		var row: Array[Vector3] = []
		for side: int in 14:
			var around: float = TAU * side / 14.0 + level * 0.3
			row.append(Vector3(sin(up) * cos(around), cos(up), sin(up) * sin(around)) * radius * (random.randf_range(0.86, 1.1) if level > 0 and level < 9 else 0.95))
		rings.append(row)
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level: int in 9:
		for side: int in 14:
			var next: int = (side + 1) % 14
			for vertex: Vector3 in [rings[level][side], rings[level][next], rings[level + 1][next], rings[level][side], rings[level + 1][next], rings[level + 1][side]]:
				surface.set_uv(Vector2(0, vertex.y / radius * 0.5 + 0.5))
				surface.add_vertex(vertex)
	surface.generate_normals()
	return k.add(label, surface.commit(), k.shader("crystal", {"dark": Color(0.13, 0.11, 0.1), "mid": Color(0.33, 0.29, 0.25), "bright": Color(0.52, 0.46, 0.39), "vein": 0.03, "rim": 0.05}), parent)

static func even(k: Kit, label: String, parent: Node3D = null) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = "Even" + label
	(parent if parent != null else k.root).add_child(node)
	return node

## A boulder grows out of the floor, rolls the length of the line and breaks at its end.
static func boulder(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var length: float = look["length"]
	var big: float = 0.72
	var roll: float = 0.95
	var grey: Array = [Color(0.36, 0.3, 0.25), Color(0.78, 0.68, 0.55)]
	var way: Node3D = Styles.pivot(k, "Way")
	k.curve(way, "position", [[0, Vector3(0, big * 0.2, 1.0), 0.4], [0.08, Vector3(0, big * 1.1, 1.0)], [0.14, Vector3(0, big, 1.2)], [0.26, Vector3(0, big + 0.4, length * 0.2)], [0.38, Vector3(0, big, length * 0.35)], [0.5, Vector3(0, big + 0.2, length * 0.52)], [0.62, Vector3(0, big, length * 0.67)], [roll, Vector3(0, big, length - 0.5)]])
	var held: Node3D = even(k, "Ball", way)
	var ball: MeshInstance3D = rock(k, "Ball", big, 41, held)
	k.curve(ball, "rotation", [[0, Vector3.ZERO], [roll, Vector3(length * 0.8 / big, 0, 0)]])
	k.curve(ball, "scale", [[0, Vector3.ONE * 0.2, 0.4], [0.08, Vector3.ONE * 1.1], [0.14, Vector3.ONE], [roll, Vector3.ONE], [roll + 0.01, Styles.HIDDEN]])
	for step: int in 7:
		var share: float = (step + 0.5) / 7.0
		var at: float = 0.09 + share * (roll - 0.09)
		var here: Node3D = even(k, "Dust" + str(step))
		here.position = Vector3(0, 0, share * length)
		var puff: ShaderMaterial = k.shader("puff", {"ramp": Recipes.smoke_ramp(grey[0], grey[1]), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.75})
		k.emit("Cloud", 9, at, 0.75, Vector2(0.6, 1.3), puff, {"radius": 0.4, "offset": Vector3(0, 0.2, 0), "direction": Vector3(0, 0.6, -1), "spread": 60.0, "speed": Vector2(0.6, 2.0), "scale": [[0, 0.4], [0.3, 1.0], [1, 1.3]]}, here)
		k.emit("Chips", 7, at, 0.65, Vector2(0.12, 0.3), k.shader("glyph", Forms.glyphs(15, 1, m["solid"])), {"radius": 0.4, "offset": Vector3(0, 0.2, 0), "spread": 50.0, "speed": Vector2(2.4, 5.0), "gravity": Vector3(0, -13, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]}, here)
		var track: MeshInstance3D = k.mark("Track" + str(step), 1.05, Color(0.035, 0.028, 0.024), Color(1.0, 0.6, 0.25), 0.7, [[0, 0.0], [at, 0.0], [at + 0.02, 1.0], [1.5, 0.9], [1.9, 0.0]], [[0, 0.0], [at, 0.9], [at + 0.3, 0.0]], {"radial": 0.5, "cover": 0.85, "grain": 1.0})
		track.position.z = share * length
		track.rotation.y = step * 1.3
	var end: Node3D = even(k, "Break")
	end.position = Vector3(0, 0, length - 0.5)
	var random: RandomNumberGenerator = Styles.dice(look, 34)
	for index: int in 11:
		var size: float = random.randf_range(0.25, 0.6)
		var chunk: MeshInstance3D = k.crystal("Chunk" + str(index), size, size * 0.55, 90 + index, {"dark": Color(0.1, 0.07, 0.055), "mid": Color(0.46, 0.36, 0.27), "bright": Color(0.86, 0.72, 0.54), "vein": 0.05, "rim": 0.2}, 5, true)
		k.hang(chunk, end)
		var angle: float = index * 2.4
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle)) * random.randf_range(0.6, 1.5)
		var land: float = roll + random.randf_range(0.28, 0.42)
		k.curve(chunk, "position", [[roll, Vector3(0, big, 0)], [roll + 0.13, out * 0.45 + Vector3.UP * random.randf_range(1.3, 2.0)], [land, out + Vector3.UP * size * 0.3, 1.6], [land + 0.07, out * 1.08 + Vector3.UP * (size * 0.3 + 0.12)], [land + 0.14, out * 1.12 + Vector3.UP * size * 0.3]])
		k.curve(chunk, "rotation", [[roll, Vector3.ZERO], [land + 0.14, Vector3(random.randf_range(3, 8), random.randf_range(-4, 4), 2)]])
		k.curve(chunk, "scale", [[0, Styles.HIDDEN], [roll, Styles.HIDDEN], [roll + 0.01, Vector3.ONE]])
		k.param(chunk, "dissolve", [[0, 0.0], [1.55, 0.0], [1.92, 1.05]])
	k.emit("Crash", 16, roll, 0.75, Vector2(0.8, 1.7), k.shader("puff", {"ramp": Recipes.smoke_ramp(grey[0], grey[1]), "energy": 1.0, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.85}), {"radius": 0.3, "offset": Vector3(0, 0.6, 0), "speed": Vector2(1.4, 3.6), "damping": Vector2(4, 7), "scale": [[0, 0.4], [0.3, 1.0], [1, 1.35]]}, end)

## The floor jumps in rings away from the monster.
static func tremor(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	Styles.slabs(k, m.merged({"solid": [Color(0.09, 0.09, 0.1), Color(0.34, 0.32, 0.31), Color(0.7, 0.64, 0.56)]}, true), look)
	for index: int in 3:
		Moves.ring(k, m, "Shock" + str(index), 0.1, 0.02 + index * 0.16, 0.5, area * 1.05, 0.42, 0.16)
	Shapes.dust(k, "Rim", Color(0.18, 0.13, 0.1), Color(0.7, 0.58, 0.44), 0.3, area * 0.95, 30, 0.6)

## A closed ring of thick liquid rolls out from the body over everything round it.
static func filth(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area, 1.6, 0.8)
	var profile: Array[Vector2] = [Vector2(-0.95, 0.0), Vector2(-0.6, 0.2), Vector2(-0.3, 0.5), Vector2(-0.08, 0.8), Vector2(0.12, 0.98), Vector2(0.32, 1.0), Vector2(0.46, 0.84), Vector2(0.48, 0.6)]
	for index: int in 2:
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tall: float = [1.3, 0.8][index]
		for step: int in 48:
			for level: int in profile.size() - 1:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var t: float = (step + corner.x) / 48.0
					var line: Vector2 = profile[level + corner.y]
					var lump: float = 1.0 + 0.22 * sin(t * TAU * 5.0 + index * 2.0) + 0.1 * sin(t * TAU * 11.0)
					var out: float = 2.0 + line.x * 0.62 + 0.12 * sin(t * TAU * 7.0 + index)
					surface.set_uv(Vector2(t, (level + corner.y) / float(profile.size() - 1)))
					surface.add_vertex(Vector3(cos(t * TAU) * out, line.y * tall * lump, sin(t * TAU) * out))
		var wave: MeshInstance3D = k.add("Wave" + str(index), surface.commit(), k.shader("surf", {"deep": m["solid"][0], "tint": m["solid"][1], "core": (m["solid"][1] as Color).lerp(m["solid"][2], 0.45), "across": 11.0, "torn": 13.0 + index * 2.0, "soft": 1.0, "clear": 0.05, "energy": 1.1}))
		var at: float = index * 0.3
		var far: float = area / 2.45
		k.curve(wave, "scale", [[0, Vector3(0.25, 0.02, 0.25)], [at, Vector3(0.25, 0.1, 0.25), 0.75], [at + 0.2, Vector3(far * 0.5, 1.25, far * 0.5)], [at + 0.42, Vector3(far * 0.82, 1.0, far * 0.82)], [at + 0.72, Vector3(far, 0.06, far), 1.6]])
		k.param(wave, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.0], [at + 0.6, 1.0], [at + 0.72, 0.0]])
		k.param(wave, "flow", [[0, 0.0], [1.3, 1.6]])
	var random: RandomNumberGenerator = Styles.dice(look, 35)
	for index: int in 13:
		var spot: Vector3 = Styles.spots(area, 13)[index]
		splat(k, m, "Splat" + str(index), spot, random.randf_range(0.6, 1.05), 0.1 + spot.length() / area * 0.5, 1.88)
	k.emit("Spray", 60, 0.08, 0.7, Vector2(0.1, 0.28), k.motes(0, p[1], p[2], 1.3), {"from": "ring", "radius": area * 0.45, "inner": 0.6, "offset": Vector3(0, 0.6, 0), "spread": 30.0, "speed": Vector2(2.0, 4.6), "radial": Vector2(2.0, 5.0), "gravity": Vector3(0, -11, 0), "burst": 0.4, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	# What was lying in it.
	k.emit("Refuse", 18, 0.1, 0.95, Vector2(0.26, 0.42), k.shader("glyph", Forms.glyphs(8, 7, [Color(0.2, 0.17, 0.1), Color(0.6, 0.55, 0.38), Color(0.95, 0.9, 0.7)], 0.8)), {"from": "ring", "radius": area * 0.4, "inner": 0.5, "offset": Vector3(0, 0.6, 0), "spread": 24.0, "speed": Vector2(3.0, 5.2), "radial": Vector2(1.5, 3.4), "gravity": Vector3(0, -11, 0), "turn": 400.0, "burst": 0.5, "scale": [[0, 1.0], [0.88, 1.0], [1, 0.0]]})
	Forms.accent(k, m, "Fizz", 0.6, area * 0.8, 0.2, 34)

## Ropes of slime shoot across to the partner, sag, thicken and let go.
static func strand(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var length: float = look["length"]
	var random: RandomNumberGenerator = Styles.dice(look, 36)
	for index: int in 5:
		var side: float = (index - 2) * 0.24
		var sag: float = random.randf_range(0.25, 0.7)
		var high: float = [0.95, 1.3, 0.75, 1.15, 0.85][index]
		var points: Array[Vector3] = []
		for step: int in 31:
			var t: float = step / 30.0
			points.append(Vector3(side * 0.5 + sin(t * 7.0 + index * 1.7) * 0.2, high - sag * sin(t * PI) + sin(t * TAU * 2.0 + index) * 0.07, t * length))
		Styles.cord(k, "Rope" + str(index), points, [0.15, 0.07, 0.11, 0.06, 0.08][index], m["solid"], index * 0.035, 0.22, 0.95 + index * 0.05, {"energy": 0.85})
	for step: int in 6:
		var share: float = (step + 0.5) / 6.0
		var here: Node3D = even(k, "Drip" + str(step))
		here.position = Vector3(0, 0, share * length)
		var at: float = 0.06 + share * 0.2
		Forms.puffs(k, m, "Blob" + str(step), 9, at, 0.5, Vector2(0.35, 0.75), {"radius": 0.25, "offset": Vector3(0, 0.75, 0), "spread": 60.0, "speed": Vector2(0.4, 1.6), "gravity": Vector3(0, -4, 0)}, 0.9)
		k.hang(k.root.get_node("Blob" + str(step)), here)
		k.emit("Drops", 12, at + 0.1, 0.6, Vector2(0.09, 0.22), k.motes(0, p[1], p[2], 1.7), {"radius": 0.35, "offset": Vector3(0, 0.8, 0), "spread": 70.0, "speed": Vector2(0.6, 2.2), "gravity": Vector3(0, -10, 0), "burst": 0.3, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]}, here)
		splat(k, m, "Splat" + str(step), Vector3(sin(step * 2.1) * 0.35, 0, share * length), 0.75, at + 0.16, 1.75)
	k.light("Glow", p[1], length * 0.9, Vector3(0, 1.0, length * 0.5), [[0, 0.0], [0.2, 2.0], [0.9, 1.0], [1.5, 0.0]])

## A roar goes out on every side. pulses, gap and width give its rhythm, high how deep it is (0) or how shrill (1),
## torn how many ragged crescents ride each pulse, needles the straight cracks of a screech.
static func roar(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var pulses: int = look.get("pulses", 3)
	var gap: float = look.get("gap", 0.15)
	var shrill: float = look.get("high", 0.3)
	var mouth: float = 1.25
	Shapes.floor_light(k, m, minf(area, 3.4), 1.2, 1.0)
	for index: int in pulses:
		var at: float = 0.02 + index * gap
		var far: float = area * (1.0 - index * 0.06)
		var time: float = 0.62 - shrill * 0.2
		Feats.spark(k, m, "Burst" + str(index), 1.8 - index * 0.15, mouth, at, 13.0 if shrill > 0.5 else 9.0)
		# The floor ring shows the reach; the ones above it bow the air out like a bell.
		var levels: int = 3 if shrill > 0.5 else 2
		for level: int in levels:
			var ring: MeshInstance3D = k.band("Ring%d_%d" % [index, level], 1.0, look.get("width", 0.1) * (1.0 if level == 0 else 0.6), p[1], p[2], 1.6, {"hard": 0.75, "breakup": 0.8, "along_scale": 5.0, "cover": 0.8, "edge": 0.35})
			var top: float = 0.07 if level == 0 else mouth + (level - 1) * 0.7 * shrill
			var wide: float = far * (1.0 if level == 0 else 0.62 - level * 0.08)
			k.curve(ring, "position", [[at, Vector3(0, minf(top, mouth), 0)], [at + time, Vector3(0, top + (0.0 if level == 0 else shrill * 0.8), 0)]])
			k.curve(ring, "scale", [[at, Vector3(0.25, 1, 0.25), 0.6], [at + time, Vector3(wide, 1, wide)]])
			k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.04, 1.2], [at + time * 0.65, 0.9 if level == 0 else 0.6], [at + time, 0.0]])
		for cry: int in look.get("torn", 0):
			var angle: float = (cry + index * 0.5) * TAU / float(look["torn"])
			var way: Vector3 = Vector3(sin(angle), 0, cos(angle))
			var turned: Node3D = Styles.pivot(k, "Turn%d_%d" % [index, cry])
			turned.rotation.y = angle
			var wave: MeshInstance3D = Feats.cut(k, m, "Cry%d_%d" % [index, cry], 1.0, mouth, at, 0.05, 0.36, {"width": 0.42, "reach": 0.72, "through": 0.35, "follow": 1, "flip": 1.0 if cry % 2 == 0 else -1.0, "cells": 40.0, "energy": 1.4})
			k.hang(wave, turned)
			k.curve(wave, "position", [[at, Vector3(0, mouth, 0.3), 0.7], [at + 0.48, Vector3(0, mouth - 0.3, minf(far * 0.75, 4.2))]])
			k.curve(wave, "scale", [[at, Vector3.ONE * 0.5, 0.6], [at + 0.48, Vector3.ONE * 3.5]])
	for index: int in look.get("needles", 0):
		var angle: float = index * TAU / float(look["needles"]) + (index % 3) * 0.12
		var at: float = 0.03 + (index % 4) * 0.075
		var turned: Node3D = Styles.pivot(k, "Needle%d" % index)
		turned.rotation.y = angle
		var line: MeshInstance3D = Feats.cut(k, m, "Line%d" % index, 2.4, mouth, at, 0.07, 0.05, {"straight": 1.0, "width": 0.07, "follow": 1, "through": 0.1, "energy": 1.6})
		k.hang(line, turned)
		k.curve(line, "position", [[at, Vector3(0, mouth, 0.7), 0.7], [at + 0.3, Vector3(0, mouth + 0.15, minf(area * 0.7, 3.6))]])
	k.emit("Rush", 46, 0.0, 0.5, Vector2(0.4, 1.0), k.motes(3, p[1], p[2], 2.0), {"from": "ring", "radius": 0.4, "offset": Vector3(0, mouth, 0), "direction": Vector3.UP, "spread": 6.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(5.0, 9.5), "stretch": 9.0, "spin": false, "burst": 0.3})
	Forms.puffs(k, m, "Haze", 30, 0.05, 0.75, Vector2(0.5, 1.1), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.3, 0), "spread": 20.0, "speed": Vector2(0.2, 0.7), "radial": Vector2(2.4, 5.0), "radial_curve": [[0, 1.0], [0.5, 0.4], [1, 0.05]], "burst": 0.4}, 0.45)

## Two fists on the chest, then the ground takes it up.
static func drumming(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, minf(area, 3.0), 1.4, 0.9)
	for beat: int in 5:
		var at: float = 0.02 + beat * 0.13
		var side: float = -0.36 if beat % 2 == 0 else 0.36
		Feats.spark(k, m, "Fist" + str(beat), 1.3 if beat < 4 else 2.2, 1.25, at, 9.0, Vector2(side if beat < 4 else 0.0, 0))
		Moves.ring(k, m, "Beat" + str(beat), 0.08, at, 0.5, area * (0.55 + beat * 0.11), 0.46, 0.05 + beat * 0.008)
		k.emit("Hop" + str(beat), 10, at, 0.5, Vector2(0.1, 0.24), k.shader("glyph", Forms.glyphs(15, 1, m["solid"])), {"from": "ring", "radius": 1.0 + beat * 0.55, "inner": 0.7 + beat * 0.5, "spread": 14.0, "speed": Vector2(2.0, 3.4), "gravity": Vector3(0, -13, 0), "turn": 300.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	Shapes.dust(k, "Dust", Color(0.18, 0.13, 0.1), Color(0.7, 0.58, 0.44), 0.05, 1.3, 30, 0.55)

## A creature that heard it: it shakes, sweat flies, and short jags stand over its head.
static func quail(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 0.95, 1.0, 0.8)
	Moves.ring(k, m, "Close", 0.07, 0.0, 1.5, 0.55, 0.3, 0.1)
	for index: int in 3:
		var lean: float = (index - 1) * 0.5
		Feats.cut(k, m, "Jag" + str(index), 0.95 if index == 1 else 0.75, 2.05, 0.04 + index * 0.04, 0.05, 0.42, {"straight": 1.0, "width": 0.17, "tilt": PI * 0.5 - lean, "slide": Vector2((index - 1) * 0.42, 0.06 if index == 1 else -0.06), "cells": 20.0, "energy": 1.6})
	for side: int in 2:
		for step: int in 2:
			Feats.cut(k, m, "Shake%d%d" % [side, step], 0.8, 0.95, 0.06 + step * 0.16, 0.06, 0.1, {"width": 0.12, "reach": 0.5, "tilt": PI * 0.5, "flip": 1.0 if side == 0 else -1.0, "slide": Vector2((side * 2 - 1) * (0.62 + step * 0.14), 0), "cells": 22.0})
	k.emit("Sweat", 12, 0.05, 0.5, Vector2(0.12, 0.24), k.shader("glyph", Forms.glyphs(35, 1, Shapes.material("water")["solid"], 0.0)), {"radius": 0.3, "offset": Vector3(0, 1.4, 0), "spread": 60.0, "speed": Vector2(1.4, 2.8), "gravity": Vector3(0, -7, 0), "spin": false, "burst": 0.3, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## One stride of a heavy runner: the floor cracks, dust kicks up behind, stones hop.
static func hooves(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var dark: Color = Color(0.2, 0.15, 0.11)
	var pale: Color = Color(0.72, 0.6, 0.46)
	var puff: ShaderMaterial = k.shader("puff", {"ramp": Recipes.smoke_ramp(dark, pale), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.8})
	for index: int in 2:
		var side: float = -0.32 if index == 0 else 0.32
		var at: float = index * 0.09
		var foot: Vector3 = Vector3(side, 0, 0.25 - index * 0.5)
		var crack: MeshInstance3D = k.mark("Crack" + str(index), 0.62, Color(0.035, 0.028, 0.024), Color(1.0, 0.6, 0.25), 0.9, [[0, 0.0], [at, 0.0], [at + 0.02, 1.0], [0.95, 0.9], [1.35, 0.0]], [[0, 0.0], [at, 1.3], [at + 0.25, 0.0]], {"radial": 0.8, "cover": 0.85, "grain": 1.0})
		crack.position += foot
		crack.rotation.y = side * 5.0
		Moves.ring(k, m, "Thud" + str(index), 0.07, at, 0.15, 0.85, 0.24, 0.16)
		(k.root.get_node("Thud" + str(index)) as Node3D).position += foot
		k.emit("Kick" + str(index), 13, at, 0.8, Vector2(0.7, 1.45), puff, {"radius": 0.2, "offset": foot + Vector3(0, 0.15, 0), "direction": Vector3(side, 0.5, -1), "spread": 34.0, "speed": Vector2(1.0, 2.8), "damping": Vector2(2, 4), "scale": [[0, 0.35], [0.3, 1.0], [1, 1.35]]})
		k.emit("Chips" + str(index), 7, at, 0.6, Vector2(0.12, 0.28), k.shader("glyph", Forms.glyphs(15, 1, m["solid"])), {"radius": 0.25, "offset": foot + Vector3(0, 0.1, 0), "direction": Vector3(0, 1, -0.5), "spread": 40.0, "speed": Vector2(2.6, 5.0), "gravity": Vector3(0, -13, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})

## The glow gathers in the body, then goes off white over everything close by.
static func glare(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var pop: float = 0.16
	k.pool("FloorLight", area * 1.15, p[1], p[2], 1.3, [[0, 0.0], [pop, 0.25], [pop + 0.04, 1.6], [0.5, 0.7], [1.1, 0.0]])
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.5), area * 2.2, Vector3(0, 0.9, 0), [[0, 0.0], [pop, 0.6], [pop + 0.04, 4.2], [0.45, 1.6], [1.0, 0.0]])
	k.emit("Gather", 26, 0.0, 0.18, Vector2(0.3, 0.7), k.motes(3, p[1], p[2], 2.0), {"from": "shell", "radius": 1.3, "offset": Vector3(0, 0.6, 0), "speed": Vector2.ZERO, "radial": Vector2(-7.0, -5.0), "stretch": 6.0, "spin": false, "burst": 0.8})
	k.halo("Core", 1.5, 0.65, p[1], p[2], 1.7, [[0, 0.15], [pop, 0.4], [pop + 0.03, 1.5], [pop + 0.14, 1.0], [pop + 0.4, 0.0]], 2.0, 0.9, 0.8)
	Feats.spark(k, m, "Pop", 3.4, 0.65, pop, 12.0)
	Feats.spark(k, m, "Pop2", 2.0, 0.65, pop + 0.07, 8.0)
	for index: int in 14:
		var angle: float = index * TAU / 14.0 + (index % 3) * 0.1
		var at: float = pop + (index % 3) * 0.02
		var turned: Node3D = Styles.pivot(k, "Ray%d" % index)
		turned.rotation.y = angle
		var ray: MeshInstance3D = Feats.cut(k, m, "Line%d" % index, 2.0 if index % 2 == 0 else 1.4, 0.65, at, 0.06, 0.1, {"straight": 1.0, "width": 0.13 if index % 2 == 0 else 0.08, "follow": 1, "through": 0.15, "energy": 1.7})
		k.hang(ray, turned)
		k.curve(ray, "position", [[at, Vector3(0, 0.65, 0.5), 0.6], [at + 0.26, Vector3(0, 0.8, area * 0.8)]])
	for index: int in 2:
		Moves.ring(k, m, "Rim" + str(index), 0.07 + index * 0.4, pop + index * 0.06, 0.3, area * (1.0 if index == 0 else 0.75), 0.36, 0.2 if index == 0 else 0.08)
	# After it the glow is spent and falls as embers.
	k.emit("Spent", 44, pop + 0.06, 1.2, Vector2(0.08, 0.2), k.motes(1, p[1], p[2], 1.8, 0.4), {"from": "shell", "radius": area * 0.55, "offset": Vector3(0, 0.9, 0), "spread": 40.0, "speed": Vector2(0.2, 0.9), "gravity": Vector3(0, -1.1, 0), "burst": 0.9, "scale": [[0, 1.0], [0.6, 0.7], [1, 0.0]]})

## A fan sweeps twice, and dust and feathers wind up out of the floor round the bird.
static func dustup(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	var air: Dictionary = Shapes.material("wind")
	var a: Array = air["light"]
	k.pool("FloorLight", area * 1.3, m["light"][1], m["light"][1], 0.7, [[0, 0.0], [0.15, 1.0], [0.8, 0.6], [1.6, 0.0]])
	for index: int in 2:
		Feats.cut(k, air, "Fan" + str(index), 2.6, 1.0, 0.02 + index * 0.17, 0.1, 0.16, {"width": 0.5, "reach": 0.8, "through": 0.5, "flip": 1.0 if index == 0 else -1.0, "tilt": 0.5 - index, "cells": 34.0, "energy": 1.3})
	var puff: ShaderMaterial = k.shader("puff", {"ramp": Recipes.smoke_ramp(Color(0.27, 0.2, 0.13), Color(0.82, 0.7, 0.52)), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.72})
	for step: int in 4:
		k.emit("Dust" + str(step), 20, 0.1 + step * 0.1, 1.15, Vector2(0.55, 1.1), puff, {"from": "ring", "radius": area * (1.05 - step * 0.12), "inner": area * 0.45, "height": 0.2, "offset": Vector3(0, 0.15 + step * 0.42, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.3, 1.0), "turbulence": 0.9, "burst": 0.6, "scale": [[0, 0.3], [0.25, 1.0], [0.8, 1.15], [1, 0.8]]})
	var whirl: Node3D = Styles.pivot(k, "Whirl")
	k.curve(whirl, "rotation", [[0, Vector3.ZERO, 0.7], [1.7, Vector3(0, -9.5, 0)]])
	for index: int in 3:
		var points: Array[Vector3] = []
		for step: int in 25:
			var t: float = step / 24.0
			var angle: float = index * TAU / 3.0 + t * 3.6
			points.append(Vector3(cos(angle), 0, sin(angle)) * area * (0.65 + t * 0.4) + Vector3.UP * (0.12 + t * 1.7))
		Styles.cord(k, "Gust" + str(index), points, 0.035, a, 0.06 + index * 0.08, 0.35, 1.0 + index * 0.1, {"energy": 1.1}, whirl)
	for index: int in 9:
		var angle: float = index * TAU * 0.382
		var out: float = area * (0.6 + (index % 4) * 0.16)
		var start: float = 0.08 + index * 0.05
		var feather: MeshInstance3D = k.add("Feather" + str(index), Styles.quad(Vector2.ONE * (0.62 + (index % 3) * 0.1)), k.shader("glyph", Forms.glyphs(36, 1, [Color(0.12, 0.1, 0.2), Color(0.3, 0.32, 0.55), Color(0.8, 0.86, 1.0)], 1.0, {"energy": 0.95, "camera_pull": 0.5})), whirl)
		k.curve(feather, "position", [[start, Vector3(cos(angle), 0, sin(angle)) * out * 0.5 + Vector3.UP * 0.4, 0.7], [start + 0.6, Vector3(cos(angle), 0, sin(angle)) * out + Vector3.UP * (1.2 + (index % 4) * 0.32)], [1.75, Vector3(cos(angle), 0, sin(angle)) * out * 1.25 + Vector3.UP * (0.5 + (index % 3) * 0.3)]])
		k.curve(feather, "scale", [[0, Styles.HIDDEN], [start, Styles.HIDDEN], [start + 0.08, Vector3.ONE], [1.5, Vector3.ONE], [1.75, Styles.HIDDEN]])

## Off-key singing: notes jump about at crooked angles over a wobbling, broken beat.
static func jangle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, minf(area, 2.6), 1.5, 0.9)
	var tints: Array = [m["solid"], Shapes.material("coral")["solid"], Shapes.material("metal")["solid"]]
	for index: int in 5:
		var at: float = [0.02, 0.16, 0.24, 0.46, 0.55][index]
		Feats.spark(k, m, "Honk" + str(index), [1.5, 0.9, 1.2, 0.9, 1.6][index], 1.05, at, 7.0, Vector2([0.0, 0.3, -0.25, 0.25, 0.0][index], [0.0, 0.15, -0.1, 0.2, 0.0][index]))
		var ring: MeshInstance3D = k.band("Beat" + str(index), 1.0, 0.09, p[1], p[2], 1.5, {"hard": 0.75, "breakup": 0.95, "along_scale": 7.0, "cover": 0.8, "edge": 0.35})
		ring.position.y = 0.08 + index * 0.02
		k.curve(ring, "rotation", [[at, Vector3((index % 2) * 0.1 - 0.05, 0, 0.07 - (index % 3) * 0.06)], [at + 0.6, Vector3(0, 1.0 - (index % 2) * 2.0, 0)]])
		k.curve(ring, "scale", [[at, Vector3(0.3, 1, 0.3), 0.6], [at + 0.6, Vector3(minf(area, 4.2) * (1.0 - index * 0.06), 1, minf(area, 4.2) * (0.86 + index * 0.03))]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.1], [at + 0.36, 0.8], [at + 0.6, 0.0]])
	var random: RandomNumberGenerator = Styles.dice(look, 37)
	for index: int in 16:
		var angle: float = index * TAU * 0.382 + random.randf_range(-0.2, 0.2)
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var start: float = 0.03 + index * 0.05
		var far: float = random.randf_range(1.3, 2.9)
		var high: float = random.randf_range(1.2, 2.3)
		var note: MeshInstance3D = k.add("Note" + str(index), Styles.quad(Vector2.ONE * random.randf_range(0.42, 0.66)), k.shader("glyph", Forms.glyphs(45, 1, tints[index % 3], 1.0, {"energy": 1.3, "camera_pull": 0.2})))
		var keys: Array = [[start, Vector3(0, 1.1, 0), 0.6]]
		# Each hop lands to the wrong side.
		for hop: int in 4:
			var t: float = (hop + 1) / 4.0
			keys.append([start + 0.14 * (hop + 1), way * far * t + way.cross(Vector3.UP) * (0.3 if hop % 2 == 0 else -0.3) + Vector3.UP * (high + (0.3 if hop % 2 == 0 else -0.15))])
		k.curve(note, "position", keys)
		k.curve(note, "scale", [[0, Styles.HIDDEN], [start, Styles.HIDDEN], [start + 0.05, Vector3(1.35, 0.8, 1)], [start + 0.14, Vector3(0.85, 1.25, 1)], [start + 0.28, Vector3(1.2, 0.85, 1)], [start + 0.42, Vector3.ONE], [start + 0.62, Vector3.ONE], [start + 0.78, Styles.HIDDEN]])

## What the listener gets: three crooked notes knocking on its head.
static func earworm(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.0, 1.4, 0.7)
	var tints: Array = [m["solid"], Shapes.material("coral")["solid"], Shapes.material("metal")["solid"]]
	for index: int in 3:
		var side: float = index - 1.0
		var note: MeshInstance3D = k.add("Note" + str(index), Styles.quad(Vector2.ONE * 0.52), k.shader("glyph", Forms.glyphs(45, 1, tints[index], 1.0, {"energy": 1.35, "camera_pull": 0.9})))
		var home: Vector3 = Vector3(side * 0.42, 2.0 + absf(side) * -0.1, -side * 0.42)
		var keys: Array = []
		var sizes: Array = [[0, Styles.HIDDEN], [0.02 + index * 0.08, Styles.HIDDEN]]
		for knock: int in 4:
			var at: float = 0.04 + index * 0.08 + knock * 0.3
			keys.append([at, home + Vector3.UP * 0.45])
			keys.append([at + 0.13, home])
			sizes.append([at + 0.06, Vector3(0.9, 1.2, 1)])
			sizes.append([at + 0.14, Vector3(1.35, 0.7, 1)])
			if index == knock % 3:
				Feats.spark(k, m, "Knock" + str(knock), 0.85, 1.75, at + 0.12, 7.0, Vector2(side * 0.4, 0))
		sizes.append([1.25 + index * 0.08, Vector3.ONE])
		sizes.append([1.45 + index * 0.08, Styles.HIDDEN])
		k.curve(note, "position", keys)
		k.curve(note, "scale", sizes)

## Stamping and snorting: four heavy beats go out through the floor and steam blows from the nose.
static func stamp(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, minf(area, 3.0), 1.5, 0.9)
	for beat: int in 4:
		var at: float = [0.02, 0.17, 0.5, 0.65][beat]
		Moves.ring(k, m, "Beat" + str(beat), 0.08, at, 0.5, minf(area, 4.6) * (0.7 + (beat % 2) * 0.3), 0.55, 0.2 if beat % 2 == 1 else 0.12)
		Shapes.dust(k, "Dust" + str(beat), Color(0.18, 0.13, 0.1), Color(0.7, 0.58, 0.44), at, 0.9 + beat * 0.2, 14, 0.6)
		k.emit("Hop" + str(beat), 12, at, 0.55, Vector2(0.12, 0.28), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 1.6 + beat * 0.4, "inner": 0.8, "spread": 14.0, "speed": Vector2(2.2, 3.8), "gravity": Vector3(0, -13, 0), "turn": 300.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	for side: int in 2:
		Forms.puffs(k, Shapes.material("mist"), "Snort" + str(side), 16, 0.3 + side * 0.03, 0.6, Vector2(0.3, 0.8), {"radius": 0.06, "offset": Vector3(0, 1.45, 0), "direction": Vector3(side * 2 - 1, -0.35, 1.0 - side * 2), "spread": 16.0, "speed": Vector2(2.4, 4.6), "damping": Vector2(4, 7), "burst": 0.7}, 0.8)

## Something out of sight is coming: the floor jumps under the listener, closer each time, and it feels the dread.
static func hunted(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Feats.dread(k, m, look)
	for beat: int in 4:
		var at: float = [0.0, 0.14, 0.44, 0.58][beat]
		Moves.ring(k, m, "Beat" + str(beat), 0.09, at, 1.9 - beat * 0.15, 0.5, 0.3, 0.12 + beat * 0.03)
		k.emit("Hop" + str(beat), 7, at, 0.45, Vector2(0.1, 0.24), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 0.8, "inner": 0.4, "spread": 12.0, "speed": Vector2(1.8, 3.0), "gravity": Vector3(0, -13, 0), "turn": 300.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})

## The head bursts into cold flame and its light washes over the floor.
static func jackfire(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var head: float = 1.25
	k.pool("FloorLight", area * 1.1, p[1], p[1], 1.0, [[0, 0.0], [0.08, 0.3], [0.2, 1.4], [0.9, 0.9], [1.7, 0.0]])
	k.light("Glow", p[1], area * 2.0, Vector3(0, head + 1.6, 0), [[0, 0.0], [0.08, 0.5], [0.16, 2.2], [1.0, 1.4], [1.7, 0.0]])
	Feats.spark(k, m, "Burst", 2.2, head + 0.2, 0.06, 11.0)
	k.halo("Head", 0.95, head + 0.15, p[0], p[1], 0.8, [[0, 0.0], [0.08, 1.2], [0.3, 0.5], [1.2, 0.35], [1.6, 0.0]], 2.2, 0.4, 0.5)
	var ramp: GradientTexture1D = k.ramp([[0.0, (p[0] as Color) * 0.6], [0.45, p[0]], [0.8, p[1]], [1.0, p[2]]])
	for index: int in 7:
		var angle: float = index * TAU / 7.0
		var middle: bool = index == 6
		var tongue: MeshInstance3D = k.column("Flame" + str(index), 1.0 if middle else 0.55, 2.4 if middle else 1.3 + (index % 3) * 0.35, ramp, 0.85, {"flame": 1.0, "shift": index * 0.31, "rise": 1.5, "top_fade": 0.6, "additive": 0.05, "foot": 0.6})
		tongue.position = Vector3(0, head + 0.3, 0) if middle else Vector3(cos(angle) * 0.34, head + 0.05 + (index % 3) * 0.12, sin(angle) * 0.34)
		var at: float = 0.05 + (index % 3) * 0.03
		k.param(tongue, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.5], [0.9, 1.1], [1.6, 0.0]])
		k.param(tongue, "age", [[0, 0.0], [1.7, 2.4]])
		k.curve(tongue, "scale", [[at, Vector3(0.5, 0.1, 1), 0.4], [at + 0.12, Vector3(1.3, 1.5, 1)], [at + 0.3, Vector3.ONE], [1.1, Vector3(0.95, 0.9, 1)], [1.6, Vector3(0.5, 0.4, 1)]])
	# The reach of the light: one sheet of low flame running out along the floor.
	for index: int in 2:
		Moves.ring(k, m, "Wash" + str(index), 0.07, 0.1 + index * 0.1, 0.4, area * (1.0 - index * 0.25), 0.6, 0.26 - index * 0.12)
	for index: int in 12:
		var angle: float = index * TAU / 12.0
		var lick: MeshInstance3D = k.column("Lick" + str(index), 0.95, 1.05 + (index % 3) * 0.25, ramp, 0.95, {"flame": 1.0, "shift": index * 0.17, "rise": 1.4, "top_fade": 0.6, "additive": 0.1, "foot": 0.8})
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		k.curve(lick, "position", [[0.1, way * 0.4 + Vector3.UP * 0.05, 0.6], [0.7, way * area * 0.92 + Vector3.UP * 0.05]])
		k.param(lick, "amount", [[0, 0.0], [0.1, 0.0], [0.16, 1.2], [0.5, 0.9], [0.85, 0.0]])
		k.param(lick, "age", [[0, 0.0], [1.0, 1.6]])
	k.emit("Wisps", 34, 0.1, 1.2, Vector2(0.12, 0.3), k.motes(0, p[1], p[2], 1.8), {"radius": 0.35, "offset": Vector3(0, head + 0.5, 0), "direction": Vector3.UP, "spread": 24.0, "speed": Vector2(0.8, 2.2), "turbulence": 0.8, "burst": 0.3, "scale": [[0, 0.4], [0.3, 1.0], [1, 0.0]]})

## The belly gives: acid and foul gas go over everything near, and gobbets rain down far out.
static func rupture(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var foul: Dictionary = Shapes.material("filth")
	var pop: float = 0.12
	k.pool("FloorLight", minf(area, 4.5), p[1], p[1], 1.1, [[0, 0.0], [pop, 1.4], [0.8, 0.7], [1.7, 0.0]])
	k.light("Glow", p[1], area * 1.4, Vector3(0, 1.0, 0), [[0, 0.0], [pop, 3.0], [0.8, 1.2], [1.6, 0.0]])
	# It swells first.
	k.halo("Swell", 1.0, 0.8, p[1], p[2], 1.2, [[0, 0.3], [pop, 1.4], [pop + 0.08, 0.0]], 2.2, 0.3, 0.6)
	Feats.spark(k, m, "Pop", 3.0, 0.8, pop, 9.0)
	var random: RandomNumberGenerator = Styles.dice(look, 38)
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + random.randf_range(-0.25, 0.25)
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var out: float = area * random.randf_range(0.35, 0.72)
		var high: float = random.randf_range(1.1, 2.0)
		var points: Array[Vector3] = []
		for step: int in 13:
			var t: float = step / 12.0
			points.append(way * out * t + Vector3.UP * (0.6 * (1.0 - t) + 0.06 + high * 4.0 * t * (1.0 - t)))
		var from: Dictionary = m if index % 3 != 0 else foul
		Styles.cord(k, "Gut" + str(index), points, random.randf_range(0.05, 0.1), from["solid"], pop, 0.14, 0.34 + random.randf_range(0.0, 0.1), {"energy": 1.1})
		splat(k, from.merged({"light": from["light"]}), "Splat" + str(index), way * out, random.randf_range(0.7, 1.15), pop + 0.2, 1.88)
	for index: int in 12:
		var angle: float = index * TAU * 0.382
		var spot: Vector3 = Vector3(cos(angle), 0, sin(angle)) * area * (0.72 + (index % 4) * 0.08)
		splat(k, m if index % 2 == 0 else foul, "Far" + str(index), spot, random.randf_range(0.4, 0.75), pop + 0.32, 1.88)
	splat(k, m, "Under", Vector3.ZERO, 1.5, pop, 1.9)
	Forms.puffs(k, m, "Gush", 70, pop, 0.75, Vector2(0.6, 1.4), {"radius": 0.4, "offset": Vector3(0, 0.6, 0), "spread": 65.0, "speed": Vector2(3.0, 7.5), "gravity": Vector3(0, -9, 0), "burst": 0.95}, 0.95)
	k.emit("Drops", 60, pop, 0.85, Vector2(0.12, 0.32), k.motes(0, p[1], p[2], 1.6), {"radius": 0.3, "offset": Vector3(0, 0.7, 0), "spread": 65.0, "speed": Vector2(5.0, 11.0), "gravity": Vector3(0, -13, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Scraps", 16, pop, 0.95, Vector2(0.24, 0.42), k.shader("glyph", Forms.glyphs(8, 7, [Color(0.22, 0.06, 0.08), Color(0.66, 0.26, 0.26), Color(1.0, 0.78, 0.68)], 0.9)), {"radius": 0.3, "offset": Vector3(0, 0.7, 0), "spread": 60.0, "speed": Vector2(4.0, 8.0), "gravity": Vector3(0, -13, 0), "turn": 420.0, "scale": [[0, 1.0], [0.88, 1.0], [1, 0.0]]})
	var gas: ShaderMaterial = k.shader("puff", {"ramp": Recipes.smoke_ramp(Color(0.13, 0.15, 0.03), Color(0.52, 0.6, 0.16)), "energy": 0.9, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.6})
	k.emit("Gas", 54, pop + 0.05, 1.35, Vector2(0.9, 1.9), gas, {"from": "ring", "radius": 1.0, "inner": 0.3, "offset": Vector3(0, 0.35, 0), "spread": 20.0, "speed": Vector2(0.3, 0.9), "radial": Vector2(3.0, 7.0), "radial_curve": [[0, 1.0], [0.4, 0.4], [1, 0.05]], "burst": 0.7, "scale": [[0, 0.3], [0.3, 1.0], [1, 1.3]]})
	Moves.ring(k, m, "Shock", 0.08, pop, 0.4, area * 0.95, 0.5, 0.2)

## Its stomach turns: sick bubbles wobble up past a green face.
static func queasy(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.0, 1.4, 0.8)
	Forms.puffs(k, m, "Splash", 16, 0.0, 0.4, Vector2(0.35, 0.7), {"radius": 0.25, "offset": Vector3(0, 0.9, 0), "spread": 80.0, "speed": Vector2(1.6, 3.4), "gravity": Vector3(0, -8, 0), "burst": 0.95}, 0.95)
	var turn: Node3D = Styles.pivot(k, "Turn")
	turn.position.y = 1.85
	k.curve(turn, "rotation", [[0, Vector3(0.25, 0, 0)], [1.6, Vector3(-0.2, -8.0, 0.25)]])
	for index: int in 2:
		var points: Array[Vector3] = []
		for step: int in 19:
			var t: float = step / 18.0
			points.append(Vector3(cos(t * TAU * 1.4 + index * PI), 0, sin(t * TAU * 1.4 + index * PI)) * (0.12 + t * 0.5))
		Styles.cord(k, "Curl" + str(index), points, 0.05, m["solid"], 0.1, 0.25, 1.3, {"energy": 1.2}, turn)
	k.emit("Bubbles", 20, 0.12, 0.95, Vector2(0.14, 0.32), k.motes(0, p[1], p[2], 1.5), {"radius": 0.4, "offset": Vector3(0, 1.2, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(0.6, 1.4), "turbulence": 0.7, "burst": 0.2, "scale": [[0, 0.2], [0.75, 1.0], [0.88, 1.35], [0.92, 0.0], [1, 0.0]]})
