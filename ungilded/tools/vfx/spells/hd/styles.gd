extends RefCounted
## Main shapes that break the ring: things that fall, cross, stand up, open or loom. Same contract as forms.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const WHITE: Color = Color(1, 1, 1)
const HIDDEN: Vector3 = Vector3.ONE * 0.001

static func dice(look: Dictionary, salt: int) -> RandomNumberGenerator:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = int(float(look.get("turn", 0.0)) * 9973.0) + salt
	return random

static func lit(m: Dictionary) -> Dictionary:
	var p: Array = m["light"]
	return {"deep": p[0], "tint": p[1], "core": p[2]}

static func quad(size: Vector2) -> QuadMesh:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = size
	return mesh

static func pivot(k: Kit, label: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = label
	k.root.add_child(node)
	return node

static func cord(k: Kit, label: String, points: Array[Vector3], thick: float, hue: Array, at: float, run: float, gone: float, more: Dictionary = {}, parent: Node3D = null) -> MeshInstance3D:
	var node: MeshInstance3D = k.add(label, Shapes.tube(points, thick, 5), k.shader("strand", Shapes.colours(hue).merged({"thick": thick}).merged(more, true)), parent)
	k.param(node, "head", [[0, 0.0], [at, 0.0, 0.6], [at + run, 1.2]])
	k.param(node, "dissolve", [[0, 0.0], [gone, 0.0], [gone + 0.32, 1.05]])
	return node

## A bent leaf-shaped blade along +y that leans to +z. wide is its widest, blunt moves the widest point to the tip.
static func blade(length: float, wide: float, bend: float, blunt: float = 0.55) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	var at: Vector3 = Vector3.ZERO
	for step: int in 9:
		var t: float = step / 8.0
		var angle: float = bend * t
		var half: float = wide * 0.5 * pow(maxf(0.0, sin(PI * pow(t * 0.94 + 0.06, log(0.5) / log(blunt)))), 0.8)
		var cup: Vector3 = Vector3(0, -sin(angle), cos(angle)) * half * 0.35
		rows.append([at + Vector3(-half, 0, 0) - cup, at, at + Vector3(half, 0, 0) - cup])
		at += Vector3(0, cos(angle), sin(angle)) * length / 8.0
	for step: int in 8:
		for side: int in 2:
			for corner: Array in [[step, side], [step + 1, side + 1], [step + 1, side], [step, side], [step, side + 1], [step + 1, side + 1]]:
				surface.set_uv(Vector2(corner[1] * 0.5, corner[0] / 8.0))
				surface.add_vertex(rows[corner[0]][corner[1]])
	surface.generate_normals()
	return surface.commit()

static func spots(area: float, count: int) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for index: int in count:
		found.append(Vector3(cos(index * 2.39996), 0, sin(index * 2.39996)) * area * 0.88 * sqrt((index + 0.35) / count))
	return found

## Taut lines from pegs in the floor hold the body.
static func tethers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.7, 0.8)
	var random: RandomNumberGenerator = dice(look, 1)
	var hue: Array = m["solid"] if m["hard"] else m["light"]
	for index: int in 5:
		var angle: float = index * TAU / 5.0 + random.randf_range(-0.3, 0.3)
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var from: Vector3 = out * random.randf_range(1.35, 1.7)
		var to: Vector3 = out * 0.22 + Vector3.UP * [1.15, 0.5, 0.85, 0.35, 1.0][index]
		var points: Array[Vector3] = []
		for step: int in 12:
			var t: float = step / 11.0
			points.append(from.lerp(to, t) + Vector3.UP * (-0.14 * sin(t * PI)))
		var at: float = 0.03 + index * 0.05
		var line: MeshInstance3D = cord(k, "Line" + str(index), points, 0.07, hue, at, 0.2, 1.3, {"links": 9.0 if m["hard"] else 0.0, "energy": 0.95 if m["hard"] else 1.3})
		k.param(line, "pulse", [[0, -1.0], [0.42, -0.2], [0.66, 1.3], [0.92, -0.2], [1.2, 1.3]])
		var peg: MeshInstance3D = Shapes.fang(k, "Peg" + str(index), 0.42, 0.14, random, Shapes.colours(m["solid"]).merged({"rim": 0.4}))
		peg.position = from
		peg.basis = Basis(Vector3.UP.cross(out).normalized(), 0.45)
		k.curve(peg, "scale", [[0, HIDDEN], [at - 0.02, HIDDEN, 0.4], [at + 0.06, Vector3.ONE * 1.25], [at + 0.12, Vector3.ONE], [1.35, Vector3.ONE], [1.6, HIDDEN]])
		k.halo("Tug" + str(index), 0.32, 0.0, m["light"][1], m["light"][2], 1.4, [[0, 0.0], [at + 0.17, 0.0], [at + 0.2, 1.0], [at + 0.36, 0.0]], 2.4, 0.7, 0.5).position = to
	Forms.accent(k, m, "Shed", 0.32, 0.6, 0.9, 20)

## Bars rise out of the floor, bend in and meet over the head.
static func cage(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.7, 0.9)
	var hue: Array = m["solid"] if m["hard"] else m["light"]
	var frame: Node3D = pivot(k, "Cage")
	k.curve(frame, "scale", [[0, Vector3.ONE * 1.12], [0.36, Vector3.ONE * 1.12, 0.5], [0.42, Vector3(0.94, 1.0, 0.94)], [0.54, Vector3.ONE], [1.6, Vector3.ONE]])
	for index: int in 9:
		var angle: float = index * TAU / 9.0 + 0.2
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var points: Array[Vector3] = []
		for step: int in 15:
			var t: float = step / 14.0
			points.append(out * 0.88 * pow(maxf(0.0, 1.0 - pow(t, 3.4)), 0.6) + Vector3.UP * (2.05 * t - 0.05))
		var bar: MeshInstance3D = cord(k, "Bar" + str(index), points, 0.055, hue, 0.02 + (index % 3) * 0.04, 0.26, 1.28, {"energy": 0.95 if m["hard"] else 1.25}, frame)
		k.param(bar, "pulse", [[0, -1.0], [0.44, 1.3], [0.9, -0.3]])
	for index: int in 2:
		var hoop: MeshInstance3D = k.band("Hoop" + str(index), 0.88 - index * 0.04, 0.13, m["light"][1], m["light"][2], 1.4, {"hard": 0.9, "breakup": 0.05, "cover": 0.8}, TAU, frame)
		k.curve(hoop, "position", [[0, Vector3(0, 0.05, 0)], [0.2, Vector3(0, 0.05, 0), 0.5], [0.42, Vector3(0, 0.55 + index * 0.75, 0)]])
		k.param(hoop, "amount", [[0, 0.0], [0.18, 0.0], [0.24, 1.0], [1.25, 0.9], [1.55, 0.0]])
	Forms.flash(k, m, "Lock", 0.7, 0.42, 1.2, 2.0)
	k.emit("Bits", 22, 0.42, 0.5, Vector2(0.08, 0.2), k.motes(int(m["mote"]), m["light"][1], m["light"][2], 2.3), {"radius": 0.1, "offset": Vector3(0, 2.0, 0), "speed": Vector2(1.0, 2.8), "gravity": Vector3(0, -6, 0)})
	Forms.accent(k, m, "Shed", 0.1, 0.9, 0.3, 16)

## Long points fall at a slant, bite into the floor round the creature and stay.
static func lances(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	Shapes.floor_light(k, m, maxf(1.5, area), 1.6, 1.0)
	var random: RandomNumberGenerator = dice(look, 2)
	var values: Dictionary = Shapes.colours(m["solid"] if m["hard"] else m["light"]).merged({"vein": 0.15, "rim": 0.6, "energy": 1.1})
	var count: int = 6 if area <= 0.0 else 12
	for index: int in count:
		var spot: Vector3 = spots(area, count)[index] if area > 0.0 else Vector3(cos(index * TAU / 6.0 + 0.4), 0, sin(index * TAU / 6.0 + 0.4)) * random.randf_range(0.3, 0.7)
		var lean: Vector3 = Vector3(random.randf_range(-0.5, 0.5), 1.0, random.randf_range(-0.5, 0.2)).normalized()
		var tall: float = random.randf_range(1.35, 1.85)
		var point: MeshInstance3D = k.crystal("Lance" + str(index), tall, 0.1, index + 3, values, 4)
		# The tip looks down the lean.
		point.basis = Basis(Quaternion(Vector3.UP, -lean))
		var home: Vector3 = spot + lean * tall * 0.86
		var at: float = 0.02 + index * (0.055 if area <= 0.0 else 0.035)
		k.curve(point, "position", [[0, home + lean * 3.4], [at, home + lean * 3.4, 1.6], [at + 0.11, home - lean * 0.08], [at + 0.17, home]])
		k.curve(point, "scale", [[0, HIDDEN], [at, HIDDEN], [at + 0.01, Vector3.ONE], [1.3, Vector3.ONE]])
		k.param(point, "dissolve", [[0, 0.0], [1.15, 0.0], [1.45, 1.05]])
		if index < 6:
			k.halo("Bite" + str(index), 0.42, 0.1, m["light"][1], m["light"][2], 1.6, [[0, 0.0], [at + 0.1, 0.0], [at + 0.12, 1.0], [at + 0.28, 0.0, 0.5]], 2.4, 0.9, 0.5).position = spot + Vector3.UP * 0.1
	k.emit("Trails", 18, 0.0, 0.2, Vector2(0.8, 1.6), k.motes(3, m["light"][1], m["light"][2], 1.8), {"from": "ring", "radius": maxf(0.8, area), "height": 0.6, "offset": Vector3(0, 2.4, 0), "direction": Vector3.DOWN, "spread": 14.0, "speed": Vector2(7.0, 11.0), "stretch": 11.0, "spin": false, "burst": 0.1})
	Shapes.dust(k, "Dust", Color(0.12, 0.1, 0.09), Color(0.4, 0.35, 0.3), 0.14, maxf(0.7, area * 0.8), 14, 0.5)
	Forms.accent(k, m, "Shed", 0.14, maxf(0.6, area * 0.7), 0.4, 20)

## One huge thing drops out of the sky. With an icon it is that icon, otherwise a boulder of the material.
static func drop(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.9, 1.4, 1.5)
	var hit: float = 0.2
	var shade: MeshInstance3D = k.mark("Shade", 1.0, Color(0.02, 0.02, 0.03), m["light"][1], 0.0, [[0, 0.2], [hit, 0.9], [hit + 0.25, 0.0]], [[0, 0.0]], {"cover": 0.7, "grain": 0.1})
	k.curve(shade, "scale", [[0, Vector3.ONE * 0.4], [hit, Vector3.ONE]])
	var body: MeshInstance3D
	var rest: float = 0.62 if look.has("icon") else 0.85
	var near: Vector3 = Vector3(0, 0, 0.1) if look.has("icon") else Vector3(0.4, 0, 0.4)
	if look.has("icon"):
		body = k.add("Falling", quad(Vector2.ONE * 1.35), k.shader("glyph", Forms.glyphs(look["icon"], 1, m["solid"], 1.0, {"energy": 1.25, "camera_pull": 0.7})))
	else:
		body = k.crystal("Falling", 1.5, 0.66, 17, {"dark": (m["solid"][0] as Color) * 0.8, "mid": (m["solid"][1] as Color) * 0.75, "bright": (m["solid"][2] as Color) * 0.7, "vein": 0.05, "rim": 0.1}, 7, true)
		k.curve(body, "rotation", [[0, Vector3(1.2, 0.0, 0.6)], [hit, Vector3(0.2, 0.7, 0.15)]])
	k.curve(body, "position", [[0, Vector3(0.7, 5.6, -0.4), 1.7], [hit, near + Vector3.UP * rest], [hit + 0.1, near + Vector3.UP * (rest + 0.12)], [hit + 0.18, near + Vector3.UP * rest]])
	k.curve(body, "scale", [[0, Vector3(0.85, 1.2, 0.85)], [hit - 0.01, Vector3(0.85, 1.25, 0.85)], [hit + 0.02, Vector3(1.3, 0.7, 1.3)], [hit + 0.12, Vector3(0.95, 1.06, 0.95)], [hit + 0.2, Vector3.ONE], [0.75, Vector3.ONE], [0.98, HIDDEN, 1.6]] if look.has("icon") else [[0, Vector3.ONE], [hit + 0.3, Vector3.ONE], [hit + 0.31, HIDDEN]])
	Forms.flash(k, m, "Flash", 1.4, hit, 1.5, 0.4)
	var broken: MeshInstance3D = k.mark("Broken", 1.75, Color(0.05, 0.035, 0.03), m["light"][1], 1.0, [[0, 0.0], [hit, 0.0], [hit + 0.05, 0.95], [1.1, 0.85], [1.45, 0.0]], [[0, 0.0], [hit, 1.3], [0.8, 0.0]], {"cover": 0.85, "grain": 1.2})
	broken.rotation.y = float(look.get("turn", 0.0)) * TAU
	Shapes.dust(k, "Skirt", (m["solid"][0] as Color).lerp(Color(0.2, 0.17, 0.15), 0.5), (m["solid"][1] as Color).lerp(Color(0.55, 0.5, 0.45), 0.5), hit, 0.9, 26, 0.65)
	k.emit("Chunks", 24, hit if look.has("icon") else hit + 0.28, 0.85, Vector2(0.14, 0.36), k.shader("glyph", Forms.glyphs(15, 1, m["solid"])), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.3, 0), "spread": 42.0, "speed": Vector2(3.0, 6.4), "gravity": Vector3(0, -13, 0), "turn": 420.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	Forms.accent(k, m, "Shed", hit, 0.7, 0.5, 22)

## A jagged bolt with forks, struck again twice.
static func jagged(from: Vector3, to: Vector3, steps: int, rough: float, random: RandomNumberGenerator) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for step: int in steps + 1:
		var t: float = step / float(steps)
		var loose: float = rough * sin(clampf(t * 1.15, 0.0, 1.0) * PI) + rough * 0.15
		points.append(from.lerp(to, t) + (Vector3(random.randf_range(-1, 1), random.randf_range(-0.3, 0.3), random.randf_range(-1, 1)) * loose if step < steps else Vector3.ZERO))
	return points

static func sky(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	Shapes.floor_light(k, m, maxf(1.8, area * 1.1), 1.3, 1.7)
	var random: RandomNumberGenerator = dice(look, 3)
	var p: Array = m["light"]
	var hue: Array = [(p[1] as Color), (p[1] as Color).lerp(p[2], 0.6), WHITE]
	var ground: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	if area > 0.0:
		ground = spots(area, 6)
	for index: int in ground.size():
		var at: float = [0.04, 0.17, 0.36, 0.1, 0.25, 0.44][index]
		var bolt: Node3D = pivot(k, "Bolt" + str(index))
		bolt.position = ground[index]
		k.key(bolt, "visible", 0.0, false, 1.0, true)
		k.key(bolt, "visible", at, true, 1.0, true)
		k.key(bolt, "visible", at + 0.07, false, 1.0, true)
		k.key(bolt, "visible", at + 0.1, true, 1.0, true)
		k.key(bolt, "visible", at + [0.17, 0.15, 0.24][index % 3], false, 1.0, true)
		var way: Array[Vector3] = jagged(Vector3(random.randf_range(-0.9, 0.9), 4.6, random.randf_range(-0.8, 0.2)), Vector3(0, 0.05, 0), 13, 0.3, random)
		k.add("Main", Shapes.tube(way, 0.06, 4), k.shader("strand", Shapes.colours(hue).merged({"thick": 0.06, "energy": 2.6, "head": 1.4})), bolt)
		for fork: int in 3:
			var from: Vector3 = way[3 + fork * 3]
			var side: Vector3 = Vector3(random.randf_range(0.5, 1.0) * (1.0 if fork % 2 == 0 else -1.0), -random.randf_range(0.6, 1.1), random.randf_range(-0.5, 0.5))
			k.add("Fork" + str(fork), Shapes.tube(jagged(from, from + side, 6, 0.14, random), 0.03, 4), k.shader("strand", Shapes.colours(hue).merged({"thick": 0.03, "energy": 2.2, "head": 1.1})), bolt)
		if index < 4:
			k.halo("Strike" + str(index), 0.95 - 0.1 * index, 0.3, p[1], WHITE, 1.7, [[0, 0.0], [at - 0.005, 0.0], [at, 1.2], [at + 0.07, 0.3], [at + 0.1, 1.0], [at + 0.26, 0.0, 0.5]], 2.2, 0.8, 0.6).position += ground[index]
	k.emit("Arcs", 18, 0.1, 0.18, Vector2(0.3, 0.7), k.shader("glyph", Forms.glyphs(27, 1, p, 1.0, {"energy": 2.0})), {"from": "ring", "radius": maxf(0.9, area), "inner": 0.3, "height": 0.3, "offset": Vector3(0, 0.25, 0), "burst": 0.0, "scale": [[0, 1.0], [0.4, 0.6], [0.5, 1.0], [1, 0.5]]})
	var over: Dictionary = {"matter": "smoke", "light": p, "solid": [Color(0.05, 0.05, 0.09), Color(0.2, 0.22, 0.32), Color(0.5, 0.52, 0.6)]}
	Forms.puffs(k, over, "Cloud", 26, 0.0, 1.3, Vector2(0.8, 1.6), {"from": "ring", "radius": maxf(1.1, area * 0.9), "height": 0.25, "offset": Vector3(0, 3.1, 0), "speed": Vector2(0.05, 0.25)}, 0.6)
	k.mark("Scorch", maxf(1.0, area * 0.9), Color(0.03, 0.03, 0.04), p[1], 1.2, [[0, 0.0], [0.05, 0.9], [0.9, 0.7], [1.3, 0.0]], [[0, 0.0], [0.05, 1.4], [0.9, 0.0]], {"cover": 0.75, "grain": 1.1})
	k.emit("Sparks", 30, 0.05, 0.5, Vector2(0.3, 0.7), k.motes(3, p[1], WHITE, 2.6), {"from": "ring", "radius": maxf(0.3, area * 0.7), "offset": Vector3(0, 0.1, 0), "spread": 65.0, "speed": Vector2(2.4, 5.5), "gravity": Vector3(0, -9, 0), "stretch": 9.0, "spin": false, "burst": 0.4})

## A flower opens under and round the creature. Over an area many small ones open.
static func bloom(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	Shapes.floor_light(k, m, maxf(1.6, area), 1.7, 1.0)
	var hue: Array = look.get("petals", m["light"] if m["matter"] != "smoke" else [Color(0.45, 0.05, 0.25), Color(1.0, 0.45, 0.65), Color(1.0, 0.92, 0.85)])
	var flowers: Array[Vector3] = [Vector3.ZERO]
	if area > 0.0:
		flowers = spots(area, 7)
	for flower: int in flowers.size():
		var big: float = 1.0 if area <= 0.0 else 0.5 + 0.12 * (flower % 3)
		for layer: int in (3 if area <= 0.0 else 1):
			var count: int = [8, 7, 5][layer] if area <= 0.0 else 6
			for index: int in count:
				var holder: Node3D = pivot(k, "P%d_%d_%d" % [flower, layer, index])
				holder.position = flowers[flower] + Vector3.UP * (0.04 + layer * 0.05)
				holder.rotation.y = (index + layer * 0.5) * TAU / count + flower
				var petal: MeshInstance3D = k.add("Petal", blade(([1.45, 1.1, 0.75][layer] if area <= 0.0 else 0.8 * big / 0.62), [0.72, 0.6, 0.45][layer] * (1.0 if area <= 0.0 else big), 0.55), k.shader("petal", Shapes.colours(hue).merged({"shift": index * 0.13 + layer * 0.3, "energy": 1.05})), holder)
				petal.position.z = 0.12
				var at: float = 0.02 + layer * 0.07 + index * 0.012 + flower * 0.04
				var laid: float = [1.32, 1.02, 0.62][layer] if area <= 0.0 else 1.0
				k.curve(petal, "rotation", [[0, Vector3(-0.25, 0, 0)], [at + 0.08, Vector3(-0.25, 0, 0), 0.45], [at + 0.42, Vector3(laid + 0.14, 0, 0)], [at + 0.56, Vector3(laid, 0, 0)], [1.15, Vector3(laid + 0.05, 0, 0), 1.6], [1.5, Vector3(laid - 0.5, 0, 0)]])
				k.curve(petal, "scale", [[0, HIDDEN], [at, HIDDEN, 0.5], [at + 0.22, Vector3.ONE]])
				k.param(petal, "dissolve", [[0, 0.0], [1.15, 0.0], [1.5, 1.05]])
	k.halo("Heart", 0.9, 0.35, m["light"][1], m["light"][2], 1.0, [[0, 0.0], [0.3, 0.0], [0.42, 1.0], [1.3, 0.0]], 2.2, 0.3, 0.3)
	k.emit("Pollen", 34, 0.38, 1.0, Vector2(0.07, 0.17), k.motes(0, hue[1], hue[2], 2.2, 0.4), {"from": "ring", "radius": maxf(0.6, area * 0.8), "offset": Vector3(0, 0.2, 0), "spread": 25.0, "speed": Vector2(0.7, 2.0), "turbulence": 1.2, "burst": 0.5})

## Tall sheets of glass stand round the creature, flash and break.
static func panes(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.7, 1.7, 0.9)
	var random: RandomNumberGenerator = dice(look, 4)
	var ring: Node3D = pivot(k, "Ring")
	k.curve(ring, "rotation", [[0, Vector3(0, 0.9, 0), 0.5], [0.5, Vector3(0, 0.0, 0)], [1.7, Vector3(0, -0.5, 0)]])
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + 0.3
		var size: Vector2 = Vector2(0.62, random.randf_range(1.35, 1.75))
		var glass: MeshInstance3D = k.add("Pane" + str(index), quad(size), k.shader("pane", lit(m).merged({"size": size, "shift": index * 0.37, "energy": 1.25})), ring)
		var home: Vector3 = Vector3(cos(angle) * 1.0, size.y * 0.5 + 0.06, sin(angle) * 1.0)
		glass.rotation.y = -angle + PI * 0.5
		var at: float = 0.02 + index * 0.05
		k.curve(glass, "position", [[0, home + Vector3.DOWN * 0.5], [at, home + Vector3.DOWN * 0.5, 0.4], [at + 0.18, home + Vector3.UP * 0.12], [at + 0.3, home], [1.7, home + Vector3.UP * 0.1]])
		k.curve(glass, "scale", [[0, Vector3(0.05, 0.2, 1)], [at, Vector3(0.05, 0.2, 1), 0.5], [at + 0.16, Vector3(1.0, 1.08, 1)], [at + 0.28, Vector3.ONE]])
		k.param(glass, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.0], [1.7, 1.0]])
		k.param(glass, "glint", [[0, -0.4], [0.42 + index * 0.06, -0.4], [0.72 + index * 0.06, 1.7]])
		k.param(glass, "broken", [[0, 0.0], [1.12 + index * 0.03, 0.0], [1.5 + index * 0.03, 1.05]])
	k.emit("Slivers", 30, 1.15, 0.5, Vector2(0.1, 0.24), k.motes(2, m["light"][1], WHITE, 2.0), {"from": "ring", "radius": 1.05, "inner": 0.95, "height": 1.3, "offset": Vector3(0, 0.8, 0), "speed": Vector2(0.4, 1.4), "gravity": Vector3(0, -5, 0), "turn": 300.0, "burst": 0.4})
	Forms.accent(k, m, "Shed", 0.3, 0.8, 1.0, 16)

## A clock face stands behind the creature and its hand sweeps.
static func dial(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.7, 0.8)
	var back: float = -1.0 if look.get("backwards", false) else 1.0
	var p: Array = m["light"]
	var face: MeshInstance3D = k.add("Face", quad(Vector2.ONE * 2.5), k.shader("sigil", {"kind": 12, "tint": p[1], "core": p[2], "energy": 1.35, "across": 2.5, "border": true, "face_camera": true, "camera_pull": -0.9, "cover": 0.75, "spin": back, "shift": look.get("turn", 0.0), "fill_share": 0.05}))
	face.position.y = 1.7
	k.param(face, "amount", [[0, 0.0], [0.06, 1.0], [1.25, 1.0], [1.65, 0.7]])
	k.param(face, "draw", [[0, 0.0, 0.6], [0.24, 1.0]])
	k.param(face, "wear", [[0, 0.0], [1.2, 0.0], [1.65, 1.0]])
	k.param(face, "hand", [[0, 0.0], [0.22, 0.0, 1.5], [0.62, back * 1.2], [0.74, back * 1.2], [0.98, back * 1.75], [1.08, back * 1.75], [1.3, back * 2.1]])
	k.curve(face, "scale", [[0, Vector3.ONE * 1.3, 0.4], [0.2, Vector3.ONE * 0.96], [0.3, Vector3.ONE], [0.62, Vector3.ONE], [0.66, Vector3.ONE * 1.06], [0.8, Vector3.ONE]])
	for index: int in 3:
		var at: float = [0.62, 0.98, 1.3][index]
		k.halo("Tock" + str(index), 0.8, 0.9, p[1], p[2], 1.0, [[0, 0.0], [at - 0.01, 0.0], [at, 1.0 - index * 0.25], [at + 0.18, 0.0, 0.5]], 2.3, 0.4, 0.4)
	k.emit("Sand", 60, 0.2, 0.8, Vector2(0.05, 0.11), k.motes(2, p[1], p[2], 1.8), {"from": "ring", "radius": 0.12, "height": 0.1, "offset": Vector3(0, 2.2, 0), "direction": Vector3.DOWN, "spread": 5.0, "speed": Vector2(0.5, 1.0), "gravity": Vector3(0, -4, 0), "burst": 0.0, "scale": [[0, 1.0], [0.9, 1.0], [1, 0.0]]})

## Written ribbons wind round the body.
static func script(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, maxf(1.4, look.get("area", 0.0)), 1.7, 0.9)
	var random: RandomNumberGenerator = dice(look, 5)
	for index: int in 3:
		var reach: float = [0.78, 0.96, 0.66][index]
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps: int = 60
		var around: float = TAU * [1.0, 0.8, 0.92][index]
		for step: int in steps:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var t: float = (step + corner.x) / steps
				surface.set_uv(Vector2(t, corner.y))
				surface.add_vertex(Vector3(cos(t * around) * reach, (0.5 - corner.y) * 0.34 + (t - 0.5) * [0.0, 0.5, -0.3][index], sin(t * around) * reach))
		var ribbon: MeshInstance3D = k.add("Ribbon" + str(index), surface.commit(), k.shader("script", lit(m).merged({"signs": reach * around * 4.0, "energy": 1.5, "paper": 1.0 if look.get("paper", false) else 0.0})))
		var lean: Vector3 = Vector3(random.randf_range(-0.28, 0.28), 0, random.randf_range(-0.28, 0.28))
		var at: float = 0.02 + index * 0.1
		var from: float = random.randf() * TAU
		k.curve(ribbon, "rotation", [[0, lean + Vector3(0, from, 0)], [1.7, lean + Vector3(0, from + [3.2, -2.4, 3.8][index], 0)]])
		k.curve(ribbon, "position", [[0, Vector3(0, [0.3, 0.8, 1.2][index], 0), 0.5], [0.5, Vector3(0, [0.45, 0.98, 1.5][index], 0)], [1.7, Vector3(0, [0.5, 1.05, 1.6][index], 0)]])
		k.param(ribbon, "shown", [[0, 0.0], [at, 0.0, 0.6], [at + 0.42, 1.0]])
		k.param(ribbon, "run", [[0, 0.0], [1.7, 2.0]])
		k.param(ribbon, "amount", [[0, 0.0], [at, 1.0], [1.15, 1.0], [1.55, 0.0]])
		k.curve(ribbon, "scale", [[0, Vector3.ONE], [0.62, Vector3.ONE, 0.5], [0.7, Vector3(0.86, 1.0, 0.86)], [0.85, Vector3.ONE], [1.15, Vector3.ONE], [1.55, Vector3(1.35, 1.1, 1.35)]])
	Forms.flash(k, m, "Said", 0.9, 0.7, 0.9)
	Forms.accent(k, m, "Shed", 0.7, 0.8, 1.2, 20)

## A wave rolls over the creature from one side to the other.
static func tide(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var far: float = maxf(1.9, area * 1.05)
	var wide: float = maxf(2.3, area * 1.6)
	Shapes.floor_light(k, m, maxf(1.6, area), 1.4, 0.9)
	var random: RandomNumberGenerator = dice(look, 6)
	var way: Node3D = pivot(k, "Way")
	way.rotation.y = random.randf_range(-0.5, 0.5) + (PI if random.randf() < 0.5 else 0.0)
	var soft: bool = m["matter"] != "liquid"
	var hue: Array = m["solid"] if not soft or m["hard"] else m["light"]
	for index: int in 3:
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tall: float = [1.05, 0.8, 0.5][index] * (1.0 if area < 3.0 else 1.3)
		var profile: Array[Vector2] = [Vector2(-1.0, 0.0), Vector2(-0.62, 0.16), Vector2(-0.32, 0.44), Vector2(-0.12, 0.75), Vector2(0.08, 0.95), Vector2(0.3, 1.0), Vector2(0.45, 0.88), Vector2(0.48, 0.7)]
		for step: int in 16:
			for level: int in profile.size() - 1:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var t: float = (step + corner.x) / 16.0
					var line: Vector2 = profile[level + corner.y]
					var high: float = 0.45 + 0.55 * sin(t * PI)
					surface.set_uv(Vector2(t, (level + corner.y) / float(profile.size() - 1)))
					surface.add_vertex(Vector3((line.x - 0.45 * pow(absf(t - 0.5) * 2.0, 2.0)) * tall * 0.8, line.y * tall * high, (t - 0.5) * wide))
		var sheet: MeshInstance3D = k.add("Wave" + str(index), surface.commit(), k.shader("surf", Shapes.colours(hue).duplicate()), way)
		for pair: Array in [["deep", hue[0]], ["tint", hue[1]], ["core", hue[2]]]:
			sheet.material_override.set_shader_parameter(pair[0], pair[1])
		sheet.material_override.set_shader_parameter("across", wide)
		sheet.material_override.set_shader_parameter("clear", 0.75 if soft and not m["hard"] else 0.15)
		sheet.material_override.set_shader_parameter("energy", 1.1)
		var at: float = 0.0 + index * 0.16
		k.curve(sheet, "position", [[0, Vector3(-far, 0, 0)], [at, Vector3(-far, 0, 0), 0.9], [at + 0.75, Vector3(far * 0.95, 0, 0)]])
		k.curve(sheet, "scale", [[0, Vector3(0.6, 0.02, 0.8)], [at, Vector3(0.6, 0.02, 0.8), 0.6], [at + 0.24, Vector3(1.0, 1.08, 1.0)], [at + 0.45, Vector3.ONE], [at + 0.75, Vector3(1.4, 0.05, 1.1), 1.8]])
		k.param(sheet, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.0], [at + 0.6, 1.0], [at + 0.75, 0.0]])
		k.param(sheet, "flow", [[0, 0.0], [1.2, 1.5]])
		var spray: ShaderMaterial = k.motes(0 if m["mote"] == 0 else int(m["mote"]), m["light"][1], m["light"][2], 1.7)
		var flying: GPUParticles3D = k.emit("Spray" + str(index), 26 - index * 6, at + 0.12, 0.6, Vector2(0.09, 0.24), spray, {"from": "ring", "radius": wide * 0.3, "offset": Vector3(-far * 0.35, tall * 0.8, 0), "direction": Vector3(1, 1.1, 0), "spread": 28.0, "speed": Vector2(1.8, 4.2), "gravity": Vector3(0, -9, 0), "burst": 0.25, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]}, way)
		flying.set_meta("side", index)
	Forms.puffs(k, m, "Wash", 24, 0.12, 0.9, Vector2(0.35, 0.75), {"from": "ring", "radius": maxf(0.9, area * 0.7), "offset": Vector3(0, 0.14, 0), "direction": way.basis.x, "spread": 20.0, "speed": Vector2(0.8, 2.2), "burst": 0.3}, 0.5)

## Small living things cross and circle. first and choices name the pictures.
static func flock(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(1.0, area)
	Shapes.floor_light(k, m, reach * 1.4, 1.7, 0.7)
	var values: Dictionary = Forms.glyphs(look.get("flyer", 40), 1, m["solid"], look.get("dye", 1.0), {"energy": 1.25, "flip": look.get("flap", 1.0)})
	var size: Vector2 = look.get("flyer_size", Vector2(0.34, 0.52))
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var wing: Dictionary = values.duplicate()
		k.emit("Pass" + str(index), int(look.get("count", 14.0 if area <= 0.0 else 24.0)), index * 0.28, 1.05, size, k.shader("glyph", wing), {"radius": 0.75 * reach * 0.8, "offset": Vector3(side * (1.9 + reach * 0.5), 1.0 + index * 0.35, side * 0.5), "direction": Vector3(-side, 0.18, -side * 0.25), "spread": 12.0, "speed": Vector2(3.4, 5.0) * sqrt(reach), "damping": Vector2(0.2, 0.8), "spin": false, "turbulence": 2.2, "burst": 0.35, "scale": [[0, 0.0], [0.12, 1.0], [0.85, 1.0], [1, 0.0]]})
	var ring: Node3D = pivot(k, "Circle")
	k.curve(ring, "rotation", [[0, Vector3.ZERO], [1.7, Vector3(0, -7.5, 0)]])
	for index: int in 7:
		var angle: float = index * TAU / 7.0
		var one: MeshInstance3D = k.add("One" + str(index), quad(Vector2.ONE * size.y), k.shader("glyph", Forms.glyphs(look.get("flyer", 40), 1, m["solid"], look.get("dye", 1.0), {"energy": 1.25})), ring)
		var tall: float = 0.4 + 0.24 * ((index * 3) % 7)
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle)) * reach * (0.75 + 0.1 * (index % 3))
		k.curve(one, "position", [[0, out * 2.2 + Vector3.UP * (tall + 0.9), 0.6], [0.5, out + Vector3.UP * tall], [0.9, out + Vector3.UP * (tall + 0.18)], [1.2, out + Vector3.UP * tall, 1.6], [1.6, out * 2.4 + Vector3.UP * (tall + 1.6)]])
		var beats: Array = [[0, HIDDEN]]
		for beat: int in 13:
			beats.append([0.08 + beat * 0.11, Vector3(1.0 if beat % 2 == 0 or look.get("flap", 1.0) == 0.0 else 0.45, 1.0, 1.0)])
		beats.append([1.6, HIDDEN])
		k.curve(one, "scale", beats)
	Forms.accent(k, m, "Shed", 0.2, reach * 0.8, 1.1, 18)

## A tree grows behind the creature and spreads its crown over it.
static func tree(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.7, 1.8, 0.8)
	var random: RandomNumberGenerator = dice(look, 7)
	var bark: Array = [Color(0.08, 0.05, 0.04), Color(0.3, 0.2, 0.12), Color(0.62, 0.46, 0.28)]
	var trunk: Array[Vector3] = []
	for step: int in 14:
		var t: float = step / 13.0
		trunk.append(Vector3(-1.05 + 0.1 * sin(t * 4.0) + 0.2 * t, t * 1.75 - 0.1, 0.3 - 0.1 * t + 0.06 * sin(t * 7.0)))
	cord(k, "Trunk", trunk, 0.24, bark, 0.02, 0.32, 1.35)
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + 0.4
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var root_line: Array[Vector3] = []
		for step: int in 8:
			var t: float = step / 7.0
			root_line.append(Vector3(-1.05, 0.2 * (1.0 - t) * (1.0 - t) - 0.05 * t, 0.3) + out * t * random.randf_range(0.36, 0.55))
		cord(k, "Root" + str(index), root_line, 0.1, bark, 0.05 + index * 0.015, 0.22, 1.3)
		var from: Vector3 = trunk[7 + index % 5]
		var limb: Array[Vector3] = []
		for step: int in 9:
			var t: float = step / 8.0
			limb.append(from + out * t * 0.95 + Vector3.UP * (0.55 * sin(t * 1.9)))
		cord(k, "Limb" + str(index), limb, 0.09, bark, 0.22 + index * 0.02, 0.24, 1.32)
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + 0.4
		k.emit("Crown" + str(index), 15, 0.36 + index * 0.03, 1.25, Vector2(0.34, 0.6), k.shader("glyph", Forms.glyphs(16, 4, m["light"], 0.0, {"energy": 0.8 + 0.1 * (index % 3)})), {"from": "shell", "radius": 0.45, "offset": Vector3(-0.6 + cos(angle) * 0.75, 1.9 + 0.18 * (index % 2), -0.15 + sin(angle) * 0.6), "burst": 0.9, "scale": [[0, 0.0], [0.14, 1.15], [0.22, 1.0], [0.85, 1.0], [1, 0.0]]})
	k.emit("Falling", 20, 0.55, 1.1, Vector2(0.14, 0.26), k.shader("glyph", Forms.glyphs(16, 4, m["light"], 0.0, {"energy": 1.15, "flip": 0.8})), {"from": "ring", "radius": 1.0, "height": 0.3, "offset": Vector3(0, 2.0, -0.2), "direction": Vector3.DOWN, "spread": 20.0, "speed": Vector2(0.6, 1.3), "turn": 160.0, "turbulence": 1.0, "burst": 0.2})
	Shapes.dust(k, "Earth", Color(0.12, 0.08, 0.05), Color(0.42, 0.32, 0.22), 0.04, 0.8, 14, 0.5)

## Stars light one by one and lines join them into a figure round the creature.
static func stars(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.7, 0.7)
	var random: RandomNumberGenerator = dice(look, 8)
	var sky_ring: Node3D = pivot(k, "Figure")
	k.curve(sky_ring, "rotation", [[0, Vector3(0, -0.5, 0)], [1.8, Vector3(0, 0.6, 0)]])
	var points: Array[Vector3] = []
	for index: int in 9:
		var angle: float = index * TAU / 9.0 * 2.0 + random.randf_range(-0.25, 0.25)
		points.append(Vector3(cos(angle) * random.randf_range(0.75, 1.2), 0.35 + index * 0.21 + random.randf_range(-0.12, 0.12), sin(angle) * random.randf_range(0.75, 1.2)))
	for index: int in points.size():
		var at: float = 0.04 + index * 0.06
		var star: MeshInstance3D = k.halo("Star" + str(index), 0.34 if index % 3 == 0 else 0.24, 0.0, m["light"][1], WHITE, 6.5, [[0, 0.0], [at, 0.0], [at + 0.05, 1.5], [at + 0.16, 0.8], [1.0, 0.8], [1.08, 1.4], [1.5, 0.0]], 3.0, 1.0, 0.1, sky_ring)
		star.position = points[index]
		if index > 0:
			cord(k, "Join" + str(index), [points[index - 1], points[index - 1].lerp(points[index], 0.5), points[index]] as Array[Vector3], 0.022, [m["light"][1], m["light"][1], m["light"][2]], at - 0.05, 0.1, 1.1, {"energy": 1.5}, sky_ring)
	for index: int in 2:
		var from: int = [0, 2][index]
		cord(k, "Cross" + str(index), [points[from], points[from + 5]] as Array[Vector3], 0.016, [m["light"][1], m["light"][1], m["light"][2]], 0.6 + index * 0.08, 0.16, 1.1, {"energy": 1.2}, sky_ring)
	k.emit("Far", 40, 0.05, 1.3, Vector2(0.05, 0.14), k.motes(1, m["light"][1], WHITE, 2.4, 0.8), {"from": "shell", "radius": 1.35, "offset": Vector3(0, 1.1, 0), "speed": Vector2(0.02, 0.1), "burst": 0.3, "spin": false})
	Forms.flash(k, m, "Whole", 1.2, 1.06, 0.8, 1.1)

## Bubbles of all sizes rise, wobble and burst.
static func bubbles(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	Shapes.floor_light(k, m, maxf(1.5, area), 1.7, 0.8)
	var random: RandomNumberGenerator = dice(look, 9)
	var p: Array = m["light"]
	for index: int in 14:
		var size: float = [0.85, 0.32, 0.5, 0.24, 0.62, 0.38, 0.28][index % 7]
		var spot: Vector3 = Vector3(cos(index * 2.4) * random.randf_range(0.35, 1.0), 0, sin(index * 2.4) * random.randf_range(0.35, 1.0)) if area <= 0.0 else spots(area, 14)[index]
		var at: float = 0.02 + index * 0.05
		var pop: float = minf(1.5, at + random.randf_range(0.65, 0.95))
		var high: float = random.randf_range(1.1, 2.3)
		var ball: MeshInstance3D = k.add("Ball" + str(index), quad(Vector2.ONE * size), k.shader("shell", lit(m).merged({"lines": 0.0, "fill": 0.22, "energy": 1.45, "cells": maxf(12.0, size * 32.0), "camera_pull": 0.3})))
		k.param(ball, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.0], [pop, 1.0], [pop + 0.03, 0.0]])
		k.curve(ball, "position", [[at, spot + Vector3(0, 0.05, 0), 0.8], [lerpf(at, pop, 0.5), spot + Vector3(0.14 * sin(index), high * 0.55, 0.1 * cos(index))], [pop, spot + Vector3(-0.1 * sin(index), high, 0)]])
		k.curve(ball, "scale", [[at, HIDDEN, 0.5], [at + 0.2, Vector3(1.1, 0.9, 1)], [at + 0.32, Vector3(0.93, 1.08, 1)], [at + 0.45, Vector3.ONE], [pop - 0.02, Vector3.ONE], [pop + 0.03, Vector3.ONE * 1.35]])
		if index % 2 == 0:
			k.emit("Pop" + str(index), 7, pop, 0.3, Vector2(0.06, 0.13), k.motes(0, p[1], p[2], 2.0), {"from": "shell", "radius": size * 0.45, "offset": spot + Vector3(-0.1 * sin(index), high, 0), "radial": Vector2(0.8, 1.8), "speed": Vector2(0.05, 0.2), "gravity": Vector3(0, -4, 0)})
	k.emit("Fizz", 40, 0.02, 0.9, Vector2(0.05, 0.13), k.motes(0, p[1], p[2], 1.6), {"from": "ring", "radius": maxf(1.0, area), "offset": Vector3(0, 0.05, 0), "spread": 8.0, "speed": Vector2(0.7, 2.0), "burst": 0.1})

## Tongues of liquid leap out and up in a ragged ring, hang and fall.
static func crown(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var big: float = maxf(1.0, area * 0.75)
	Shapes.floor_light(k, m, 1.7 * big, 1.3, 1.1)
	var random: RandomNumberGenerator = dice(look, 10)
	var hue: Array = m["solid"] if m["matter"] == "liquid" else m["light"]
	# A flared wall of the liquid with a torn edge, and a smaller one inside it.
	for layer: int in 2:
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var profile: Array[Vector2] = [Vector2(0.55, 0.0), Vector2(0.62, 0.22), Vector2(0.74, 0.5), Vector2(0.92, 0.8), Vector2(1.18, 1.08), Vector2(1.42, 1.22)]
		for step: int in 40:
			for level: int in profile.size() - 1:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var t: float = (step + corner.x) / 40.0
					var line: Vector2 = profile[level + corner.y]
					surface.set_uv(Vector2(t, (level + corner.y) / float(profile.size() - 1)))
					surface.add_vertex(Vector3(cos(t * TAU) * line.x, line.y, sin(t * TAU) * line.x) * [1.0, 0.62][layer])
		var wall: MeshInstance3D = k.add("Wall" + str(layer), surface.commit(), k.shader("surf", {"deep": hue[0], "tint": hue[1], "core": m["light"][2], "across": [5.0, 3.0][layer], "clear": 0.35, "energy": 1.15, "torn": [11.0, 8.0][layer]}))
		wall.rotation.y = random.randf() * TAU
		var at: float = 0.03 + layer * 0.09
		k.curve(wall, "scale", [[0, Vector3(0.35, 0.02, 0.35) * big], [at, Vector3(0.35, 0.02, 0.35) * big, 0.45], [at + 0.2, Vector3(0.95, 1.1, 0.95) * big], [at + 0.32, Vector3(1.05, 0.95, 1.05) * big], [at + 0.66, Vector3(1.4, 0.03, 1.4) * big, 1.9]])
		k.param(wall, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.0], [at + 0.66, 1.0], [at + 0.67, 0.0]])
		k.param(wall, "flow", [[0, 0.0], [1.0, 1.2]])
	k.mark("Splat", 1.7 * big, (hue[0] as Color).lerp(hue[1], 0.35), m["light"][1], 0.9, [[0, 0.0], [0.05, 0.0], [0.2, 0.95], [1.1, 0.85], [1.5, 0.0]], [[0, 0.0], [0.15, 0.9], [0.9, 0.0]], {"cover": 0.85, "grain": 0.7})
	k.emit("Flung", 64, 0.06, 0.75, Vector2(0.1, 0.27), k.motes(0, hue[1], m["light"][2], 1.6), {"from": "ring", "radius": 0.4 * big, "offset": Vector3(0, 0.2, 0), "spread": 38.0, "speed": Vector2(2.8, 5.6) * sqrt(big), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	k.emit("Patter", 26, 0.6, 0.35, Vector2(0.08, 0.18), k.motes(0, m["light"][1], m["light"][2], 1.7), {"from": "ring", "radius": 1.5 * big, "inner": 0.7 * big, "offset": Vector3(0, 0.05, 0), "spread": 30.0, "speed": Vector2(0.8, 1.8), "gravity": Vector3(0, -9, 0), "burst": 0.2})

## Flames stand up one after another round the feet, or over an area.
static func flames(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	Shapes.floor_light(k, m, maxf(1.7, area * 1.2), 1.6, 1.5)
	var random: RandomNumberGenerator = dice(look, 11)
	var colours: GradientTexture1D = Recipes.fire_ramp() if m["matter"] == "flame" else Recipes.glow_ramp(m["light"])
	var count: int = 12 if area <= 2.0 else 16
	for index: int in count:
		var angle: float = index * TAU / 12.0
		var spot: Vector3 = Vector3(cos(angle), 0, sin(angle)) * maxf(1.0, area * 0.9) if area <= 2.0 else spots(area, count)[index]
		var tall: float = random.randf_range(0.9, 1.7) * (1.0 if area <= 0.0 else 1.25)
		var tongue: MeshInstance3D = k.column("Flame" + str(index), 0.72 if area <= 0.0 else 1.1, tall, colours, 1.25, {"flame": 1.0, "shift": index * 0.29, "rise": 1.6, "top_fade": 0.6})
		tongue.position = spot
		var at: float = 0.02 + (index * 0.035 if area <= 0.0 else spot.length() / area * 0.3)
		k.param(tongue, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.5], [at + 0.3, 1.15], [1.1, 1.1], [1.5, 0.0]])
		k.param(tongue, "age", [[0, 0.0], [1.6, 2.0]])
		k.curve(tongue, "scale", [[0, Vector3(0.6, 0.1, 1)], [at, Vector3(0.6, 0.1, 1), 0.4], [at + 0.12, Vector3(1.05, 1.35, 1)], [at + 0.26, Vector3.ONE], [0.8, Vector3(1.0, 0.85, 1)], [1.0, Vector3(1.0, 1.1, 1)], [1.5, Vector3(0.6, 0.4, 1)]])
	k.mark("Burnt", maxf(1.3, area * 1.05), Color(0.03, 0.02, 0.02), m["light"][1], 1.3, [[0, 0.0], [0.1, 0.8], [1.2, 0.75], [1.6, 0.0]], [[0, 0.0], [0.15, 1.2], [1.2, 0.0]], {"cover": 0.8, "grain": 0.9})
	Forms.accent(k, m, "Shed", 0.15, maxf(1.0, area * 0.9), 0.8, 34)

## The air tears open beside the body and shuts again.
static func rift(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, maxf(1.5, look.get("area", 0.0)), 1.6, 1.1)
	var turn: float = look.get("turn", 0.5)
	var slit: MeshInstance3D = k.add("Slit", quad(Vector2(2.5, 2.9)), k.shader("rift", lit(m).merged({"shift": turn, "lean": lerpf(-0.35, 0.35, turn), "camera_pull": -0.55, "energy": 1.5, "cells": 88.0})))
	slit.position.y = 1.2
	k.param(slit, "amount", [[0, 0.0], [0.02, 1.0], [1.45, 1.0], [1.55, 0.0]])
	k.param(slit, "open", [[0, 0.0], [0.1, 0.1], [0.2, 0.12, 0.35], [0.34, 1.15], [0.46, 0.92], [0.9, 1.0], [1.15, 0.95, 2.0], [1.4, 0.0]])
	k.param(slit, "age", [[0, 0.0], [1.6, 2.4]])
	k.curve(slit, "scale", [[0, Vector3(1.0, 0.2, 1.0), 0.4], [0.14, Vector3.ONE], [1.6, Vector3.ONE]])
	var p: Array = m["light"]
	k.emit("Drawn", 34, 0.28, 0.4, Vector2(0.3, 0.7), k.motes(3, p[1], p[2], 2.0), {"from": "shell", "radius": 1.5, "offset": Vector3(0, 1.1, -0.2), "radial": Vector2(-4.0, -2.8), "speed": Vector2(0.01, 0.02), "stretch": 9.0, "spin": false, "burst": 0.0, "scale": [[0, 0.2], [0.6, 1.0], [1, 0.2]]})
	k.halo("Shut", 1.3, 1.15, p[1], WHITE, 1.6, [[0, 0.0], [1.37, 0.0], [1.4, 1.2], [1.6, 0.0, 0.5]], 2.4, 1.0, -0.2)
	Forms.accent(k, m, "Shed", 0.3, 0.8, 1.2, 20)

## A huge pale shape rises behind the creature and opens its mouth.
static func loom(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, maxf(1.6, look.get("area", 0.0)), 1.7, 0.9)
	var head: MeshInstance3D = k.add("Shape", quad(Vector2.ONE * 2.7), k.shader("loom", lit(m).merged({"kind": look.get("face", 0), "camera_pull": -1.0, "energy": 1.35, "cells": 88.0})))
	k.curve(head, "position", [[0, Vector3(0, 1.0, 0), 0.5], [0.42, Vector3(0, 2.05, 0)], [0.56, Vector3(0, 1.92, 0)], [1.7, Vector3(0, 2.1, 0)]])
	k.curve(head, "scale", [[0, Vector3.ONE * 0.75, 0.5], [0.42, Vector3.ONE * 0.95], [0.52, Vector3.ONE * 1.14, 0.5], [0.8, Vector3.ONE * 1.05], [1.7, Vector3.ONE * 1.2]])
	k.param(head, "amount", [[0, 0.0], [0.3, 0.95], [1.7, 0.95]])
	k.param(head, "gape", [[0, 0.0], [0.4, 0.0, 0.4], [0.52, 1.0], [1.1, 0.85], [1.5, 0.6]])
	k.param(head, "dissolve", [[0, 0.75], [0.3, 0.0], [1.05, 0.0], [1.65, 1.05]])
	k.param(head, "age", [[0, 0.0], [1.7, 1.6]])
	k.halo("Behind", 1.6, 1.6, m["light"][1], m["light"][1], 0.55, [[0, 0.0], [0.4, 0.3], [0.52, 1.2], [1.0, 0.5], [1.6, 0.0]], 2.0, 0.9, -1.5)
	Forms.puffs(k, {"matter": "smoke", "light": m["light"], "solid": [(m["light"][0] as Color) * 0.6, m["light"][0], m["light"][1]]}, "Smoke", 28, 0.0, 1.3, Vector2(0.5, 1.1), {"from": "ring", "radius": 0.9, "inner": 0.3, "offset": Vector3(0, 0.3, -0.4), "spread": 30.0, "speed": Vector2(0.4, 1.3), "burst": 0.35}, 0.45)
	var area: float = look.get("area", 0.0)
	var cry: MeshInstance3D = k.add("Cry", quad(Vector2.ONE * 2.6), k.shader("star", lit(m).merged({"points": 15.0, "energy": 0.8, "camera_pull": -1.2, "hollow": 0.0})))
	cry.position.y = 1.5
	k.param(cry, "amount", [[0, 0.0], [0.51, 0.0], [0.52, 0.7], [0.72, 0.0]])
	k.param(cry, "hollow", [[0.52, 0.55], [0.7, 1.0]])
	k.curve(cry, "scale", [[0.52, Vector3.ONE * 0.9, 0.5], [0.72, Vector3.ONE * (1.6 + area * 0.2)]])
	Forms.accent(k, m, "Shed", 0.5, 0.8, 1.2, 18)

## Curtains of light hang in the air and sway.
static func curtains(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(1.0, area)
	Shapes.floor_light(k, m, reach * 1.3, 1.8, 0.9)
	var p: Array = m["light"]
	var second: Color = look.get("second", Color.from_hsv(fposmod((p[1] as Color).h + 0.14, 1.0), (p[1] as Color).s * 0.8, 1.0))
	var count: int = 4 if area <= 0.0 else 6
	for index: int in count:
		var long: float = reach * [2.3, 1.7, 2.0, 1.5, 1.9, 1.6][index]
		var tall: float = [2.7, 2.1, 1.7, 2.4, 2.0, 2.6][index]
		var mesh: PlaneMesh = PlaneMesh.new()
		mesh.orientation = PlaneMesh.FACE_Z
		mesh.size = Vector2(long, tall)
		mesh.subdivide_width = 24
		var sheet: MeshInstance3D = k.add("Curtain" + str(index), mesh, k.shader("aurora", lit(m).merged({"across": long, "shift": index * 0.31 + float(look.get("turn", 0.0)), "second": second, "energy": 0.62 if (p[1] as Color).get_luminance() > 0.35 else 0.85})))
		sheet.position = Vector3([0.1, -0.3, 0.35, 0.0, -0.4, 0.3][index] * reach, tall * 0.5 + 0.02, [-0.75, 0.0, 0.7, 0.35, -0.35, 0.95][index] * reach)
		sheet.rotation.y = 0.75 + [0.1, -0.35, 0.3, -0.15, 0.4, -0.3][index]
		var at: float = 0.02 + index * 0.08
		k.param(sheet, "amount", [[0, 0.0], [at, 0.0], [at + 0.28, 1.05], [1.15, 0.95], [1.7, 0.0]])
		k.param(sheet, "age", [[0, 0.0], [1.8, 1.9]])
		k.curve(sheet, "scale", [[0, Vector3(0.5, 0.1, 1.0)], [at, Vector3(0.5, 0.1, 1.0), 0.5], [at + 0.36, Vector3.ONE], [1.8, Vector3(1.12, 1.05, 1.0)]])
	Forms.accent(k, m, "Shed", 0.3, reach, 1.2, 24)

## Floor stones jump up in a wave from the middle and drop back.
static func slabs(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = maxf(1.35, look.get("area", 0.0))
	Shapes.floor_light(k, m, area * 1.1, 1.5, 0.9)
	var random: RandomNumberGenerator = dice(look, 12)
	var hue: Array = m["solid"]
	var size: float = 0.62 if area < 2.0 else area / 3.4
	var half: int = int(ceil(area / size))
	var made: int = 0
	for x: int in range(-half, half + 1):
		for z: int in range(-half, half + 1):
			var spot: Vector3 = Vector3(x, 0, z) * size
			var out: float = spot.length()
			if out > area or (area < 2.0 and x == 0 and z == 0) or out < float(look.get("hollow", 0.0)):
				continue
			made += 1
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(size * 0.92, 0.2, size * 0.92)
			var tone: float = random.randf_range(0.75, 1.1)
			var stone: MeshInstance3D = k.add("Slab" + str(made), box, k.shader("crystal", {"dark": (hue[0] as Color) * tone * 0.7, "mid": (hue[1] as Color) * tone * 0.6, "bright": (hue[1] as Color).lerp(hue[2], 0.4) * tone * 0.75, "vein": 0.05, "rim": 0.05}))
			var at: float = 0.03 + out / area * 0.4
			var high: float = random.randf_range(0.28, 0.6) * (1.15 - out / area * 0.5)
			var axis: Vector3 = Vector3(-spot.z, 0, spot.x).normalized() if out > 0.01 else Vector3.RIGHT
			var tilt: Vector3 = Vector3(axis.x, 0, axis.z) * -random.randf_range(0.3, 0.75)
			k.curve(stone, "position", [[0, spot + Vector3.DOWN * 0.14], [at, spot + Vector3.DOWN * 0.14, 0.4], [at + 0.12, spot + Vector3.UP * high], [at + 0.3, spot + Vector3.UP * (0.05 if area < 2.0 else -0.02), 1.7], [1.2, spot + Vector3.UP * (0.05 if area < 2.0 else -0.02)], [1.5, spot + Vector3.DOWN * 0.16]])
			k.curve(stone, "rotation", [[0, Vector3.ZERO], [at, Vector3.ZERO, 0.5], [at + 0.13, tilt], [at + 0.3, tilt * (0.45 if area < 2.0 else 0.15), 1.6], [1.2, tilt * (0.45 if area < 2.0 else 0.15)], [1.5, Vector3.ZERO]])
	Shapes.dust(k, "Dust", (hue[0] as Color).lerp(hue[1], 0.3), (hue[1] as Color).lerp(hue[2], 0.4), 0.08, area * 0.7, 26, 0.5)
	k.emit("Chips", 34, 0.1, 0.8, Vector2(0.1, 0.24), k.shader("glyph", Forms.glyphs(15, 1, hue)), {"from": "ring", "radius": area, "offset": Vector3(0, 0.2, 0), "spread": 24.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -12, 0), "turn": 400.0, "burst": 0.35, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})

## A net drops over the body and draws in.
static func net(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.7, 0.7)
	var hue: Array = m["solid"] if m["hard"] else m["light"]
	var drape: Node3D = pivot(k, "Net")
	k.curve(drape, "position", [[0, Vector3(0, 2.6, 0), 1.7], [0.26, Vector3.ZERO]])
	k.curve(drape, "scale", [[0, Vector3(0.5, 0.35, 0.5), 0.6], [0.22, Vector3(1.35, 0.8, 1.35)], [0.34, Vector3(1.05, 1.0, 1.05)], [0.5, Vector3(0.78, 0.98, 0.78)], [0.64, Vector3(0.86, 1.0, 0.86)], [0.92, Vector3(0.86, 1.0, 0.86)], [1.0, Vector3(0.74, 0.95, 0.74)], [1.6, Vector3(0.78, 0.95, 0.78)]])
	var skirt: Callable = func(t: float) -> Vector2: return Vector2(0.03 + 0.82 * pow(sin(t * PI * 0.5), 0.75) + 0.35 * pow(t, 7.0), 1.55 * pow(1.0 - pow(t, 2.2), 0.8) + 0.03)
	for index: int in 15:
		for twist: int in 2:
			var line: Array[Vector3] = []
			for step: int in 12:
				var t: float = step / 11.0
				var at: Vector2 = skirt.call(t)
				var angle: float = index * TAU / 15.0 + (t * 1.5 if twist == 0 else -t * 1.5)
				line.append(Vector3(cos(angle) * at.x, at.y, sin(angle) * at.x))
			var rope: MeshInstance3D = cord(k, "Rope%d_%d" % [twist, index], line, 0.026, hue, 0.0, 0.01, 1.25, {"energy": 1.1 if m["hard"] else 1.4, "head": 1.3}, drape)
			k.param(rope, "pulse", [[0, -1.0], [0.34, -0.3], [0.8, 1.3]])
	var hem: Array[Vector3] = []
	for step: int in 25:
		hem.append(Vector3(cos(step * TAU / 24.0) * 1.19, 0.04, sin(step * TAU / 24.0) * 1.19))
	cord(k, "Hem", hem, 0.05, hue, 0.0, 0.01, 1.25, {"energy": 1.1}, drape)
	Shapes.dust(k, "Dust", Color(0.14, 0.12, 0.1), Color(0.42, 0.38, 0.33), 0.25, 1.1, 14, 0.45)
	Forms.accent(k, m, "Shed", 0.3, 1.0, 0.6, 18)

## A flat star with hard points: one frame of comic force, then pieces.
static func blast(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var big: float = maxf(1.0, area * 0.8)
	Shapes.floor_light(k, m, 1.8 * big, 1.1, 1.7)
	var turn: float = look.get("turn", 0.0)
	for index: int in 3:
		var at: float = [0.0, 0.05, 0.16][index]
		var size: float = [2.3, 3.1, 2.4][index] * big
		var star: MeshInstance3D = k.add("Star" + str(index), quad(Vector2.ONE * size), k.shader("star", lit(m).merged({"points": [9.0, 13.0, 17.0][index], "shift": turn + index * 0.31, "energy": 1.35, "camera_pull": 0.9 - index * 0.5, "cells": 60.0 * sqrt(big)})))
		star.position.y = 0.8
		k.param(star, "amount", [[0, 1.0 if index == 0 else 0.0], [maxf(0.001, at), 1.0], [at + 0.16, 1.0], [at + 0.3, 0.0]])
		k.param(star, "hollow", [[at + 0.04, 0.0], [at + 0.28, 1.0, 0.7]])
		k.curve(star, "scale", [[at, Vector3.ONE * 0.45, 0.35], [at + 0.08, Vector3.ONE], [at + 0.3, Vector3.ONE * 1.25]])
	var random: RandomNumberGenerator = dice(look, 13)
	for index: int in 9:
		var way: Vector3 = Vector3(cos(index * 2.4), random.randf_range(0.1, 0.9), sin(index * 2.4)).normalized()
		var shard: MeshInstance3D = k.crystal("Shard" + str(index), random.randf_range(0.4, 0.8), 0.08, index, Shapes.colours(m["solid"] if m["hard"] else m["light"]).merged({"rim": 0.7, "energy": 1.2}), 3)
		shard.basis = Basis(Quaternion(Vector3.UP, way))
		k.curve(shard, "position", [[0, Vector3(0, 0.75, 0) + way * 0.2, 0.3], [0.3, Vector3(0, 0.75, 0) + way * 1.7 * big], [0.6, Vector3(0, 0.7, 0) + way * 2.0 * big]])
		k.curve(shard, "scale", [[0, Vector3.ONE], [0.3, Vector3.ONE], [0.6, HIDDEN]])
	Forms.puffs(k, m, "After", 26, 0.12, 0.9, Vector2(0.45, 0.95) * sqrt(big), {"from": "shell", "radius": 0.7 * big, "offset": Vector3(0, 0.7, 0), "radial": Vector2(0.8, 2.0), "radial_curve": [[0, 1.0], [0.5, 0.3], [1, 0.0]], "speed": Vector2(0.1, 0.4)}, 0.6)
	Forms.accent(k, m, "Shed", 0.04, 0.6 * big, 0.9, 28)

## Jets arch out of the floor and fall in a ring.
static func fountain(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(1.25, area)
	Shapes.floor_light(k, m, reach * 1.2, 1.7, 0.9)
	var random: RandomNumberGenerator = dice(look, 14)
	var hue: Array = m["solid"] if m["matter"] == "liquid" or m["hard"] else m["light"]
	for index: int in 8:
		var angle: float = index * TAU / 8.0 + random.randf_range(-0.2, 0.2)
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var tall: float = random.randf_range(1.7, 2.5)
		var far: float = reach * random.randf_range(0.8, 1.1)
		var points: Array[Vector3] = []
		for step: int in 18:
			var t: float = step / 17.0
			points.append(out * (0.12 + far * t) + Vector3.UP * (4.0 * tall * t * (1.0 - t) * (1.0 - 0.25 * t)))
		var at: float = 0.02 + (index % 4) * 0.06
		var jet: MeshInstance3D = cord(k, "Jet" + str(index), points, 0.045, [hue[1], (hue[1] as Color).lerp(m["light"][1], 0.5), m["light"][2]], at, 0.4, 0.75, {"energy": 1.15})
		k.param(jet, "pulse", [[0, -0.5], [at + 0.3, -0.3], [at + 0.6, 1.3], [at + 0.62, -0.3], [at + 0.95, 1.3]])
	k.emit("Rise", 130, 0.02, 0.85, Vector2(0.12, 0.34), k.motes(0 if m["mote"] == 0 else int(m["mote"]), hue[1], m["light"][2], 1.6), {"radius": 0.15, "offset": Vector3(0, 0.1, 0), "spread": 24.0, "speed": Vector2(5.0, 7.6), "gravity": Vector3(0, -13, 0), "burst": 0.05, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Land", 40, 0.38, 0.4, Vector2(0.08, 0.2), k.motes(0, m["light"][1], m["light"][2], 1.7), {"from": "ring", "radius": reach * 1.1, "inner": reach * 0.8, "offset": Vector3(0, 0.05, 0), "spread": 40.0, "speed": Vector2(1.0, 2.4), "gravity": Vector3(0, -9, 0), "burst": 0.05})
	Forms.puffs(k, m, "Foot", 20, 0.35, 0.9, Vector2(0.3, 0.65), {"from": "ring", "radius": reach, "inner": reach * 0.8, "offset": Vector3(0, 0.12, 0), "spread": 30.0, "speed": Vector2(0.2, 0.8), "burst": 0.2}, 0.5)

## Slanted shafts of light come down from one side.
static func shafts(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(0.9, area * 0.9)
	Shapes.floor_light(k, m, reach * 1.7, 1.7, 1.2)
	var random: RandomNumberGenerator = dice(look, 15)
	var side: float = 1.0 if random.randf() < 0.5 else -1.0
	var p: Array = m["light"]
	for index: int in 6:
		var wide: float = [0.22, 0.6, 0.16, 0.42, 0.2, 0.34][index] * sqrt(reach + 0.1)
		var foot: Vector3 = Vector3(lerpf(-1.35, 1.35, index / 5.0) * reach, 0.02, random.randf_range(-0.5, 0.5) * reach)
		var top: Vector3 = foot + Vector3(side * 1.9, 4.2, -1.1)
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			surface.set_uv(Vector2(corner.x, 1.0 - corner.y))
			surface.add_vertex(foot.lerp(top, corner.y) + Vector3(0.78, 0, -0.62) * (corner.x - 0.5) * wide * lerpf(1.25, 0.7, corner.y))
		var shaft: MeshInstance3D = k.add("Shaft" + str(index), surface.commit(), k.shader("shaft", lit(m).merged({"energy": 0.8, "shift": index * 0.27})))
		var at: float = 0.03 + index * 0.07
		k.param(shaft, "amount", [[0, 0.0], [at, 0.0], [at + 0.1, 1.2], [at + 0.3, 0.8], [1.1, 0.85], [1.6, 0.0]])
		k.param(shaft, "fall", [[0, 0.0], [at, 0.0, 0.7], [at + 0.16, 1.0]])
		k.param(shaft, "age", [[0, 0.0], [1.7, 1.4]])
		var land: MeshInstance3D = k.pool("Land" + str(index), wide * 0.95, p[1], p[2], 3.2, [[0, 0.0], [at + 0.12, 0.0], [at + 0.17, 1.3], [1.1, 0.8], [1.6, 0.0]], 1.2)
		land.position = foot + Vector3.UP * (0.02 + index * 0.003)
	k.emit("Motes", 40, 0.1, 1.3, Vector2(0.05, 0.13), k.motes(0, p[1], WHITE, 2.4, 0.6), {"from": "ring", "radius": reach, "height": 1.8, "offset": Vector3(0, 1.0, 0), "direction": Vector3.DOWN, "spread": 40.0, "speed": Vector2(0.1, 0.4), "burst": 0.3, "turbulence": 0.6})
	Forms.accent(k, m, "Shed", 0.25, reach * 0.8, 1.0, 14)

## A solid of light lines turns round the creature inside another one.
static func solid(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.6, 0.9)
	var p: Array = m["light"]
	for layer: int in 2:
		var frame: Node3D = pivot(k, "Solid" + str(layer))
		frame.position.y = 0.9
		var corners: Array[Vector3] = []
		var pairs: Array = []
		var tall: float = 1.4
		if (layer == 0) == (float(look.get("turn", 0.0)) < 0.5):
			corners = [Vector3(0, tall, 0), Vector3(0, -1.0, 0), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
			pairs = [[0, 2], [0, 3], [0, 4], [0, 5], [1, 2], [1, 3], [1, 4], [1, 5], [2, 4], [4, 3], [3, 5], [5, 2]]
		else:
			for index: int in 8:
				corners.append(Vector3(1.0 if index & 1 else -1.0, 1.0 if index & 2 else -1.0, 1.0 if index & 4 else -1.0) * 0.66)
			for a: int in 8:
				for bit: int in [1, 2, 4]:
					if not a & bit:
						pairs.append([a, a | bit])
		var reach: float = [1.05, 0.72][layer]
		for index: int in pairs.size():
			var a: Vector3 = corners[pairs[index][0]] * reach
			var b: Vector3 = corners[pairs[index][1]] * reach
			var edge: MeshInstance3D = cord(k, "Edge%d_%d" % [layer, index], [a, a.lerp(b, 0.5), b] as Array[Vector3], 0.04, [p[1], (p[1] as Color).lerp(p[2], 0.35), p[2]], 0.02 + layer * 0.1 + index * 0.012, 0.18, 1.15, {"energy": 1.35}, frame)
			k.param(edge, "pulse", [[0, -1.0], [0.55, -0.2], [0.75, 1.3]])
		for index: int in corners.size():
			k.halo("Corner%d_%d" % [layer, index], 0.18, 0.0, p[1], WHITE, 5.0, [[0, 0.0], [0.16 + layer * 0.1, 0.0], [0.2 + layer * 0.1, 1.2], [1.1, 0.8], [1.4, 0.0]], 3.0, 0.6, 0.1, frame).position = corners[index] * reach
		var way: float = [1.0, -1.4][layer]
		k.curve(frame, "rotation", [[0, Vector3(0.25 * layer, 0, 0), 0.6], [0.6, Vector3(0.2 + 0.4 * layer, way * 1.8, 0.1)], [1.6, Vector3(0.35 + layer, way * 3.4, 0.2)]])
		k.curve(frame, "scale", [[0, Vector3.ONE * 1.5, 0.4], [0.3, Vector3.ONE * 0.95], [0.4, Vector3.ONE], [0.58, Vector3.ONE], [0.64, Vector3.ONE * 1.1], [0.8, Vector3.ONE], [1.15, Vector3.ONE], [1.5, Vector3.ONE * [1.5, 0.3][layer]]])
	Forms.accent(k, m, "Shed", 0.6, 0.9, 1.0, 20)

## Signs stack up in the air, one over the other, and close from the top.
static func stack(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.7, 0.9)
	var p: Array = m["light"]
	var kinds: Array = look.get("signs", [[4, 13, 6], [10, 4, 9], [6, 9, 13], [13, 10, 6]][int(float(look.get("turn", 0.0)) * 3.99)])
	for index: int in 4:
		var wide: float = [2.7, 2.1, 1.55, 1.05][index]
		var plane: QuadMesh = quad(Vector2.ONE * wide)
		plane.orientation = PlaneMesh.FACE_Y
		var disc: MeshInstance3D = k.add("Disc" + str(index), plane, k.shader("sigil", {"kind": kinds[index % kinds.size()], "tint": p[1], "core": p[2], "energy": 1.35, "across": wide, "border": index == 0, "cover": 0.7, "shift": look.get("turn", 0.0), "fill_share": 0.012}))
		var home: float = [0.06, 0.75, 1.4, 2.0][index]
		var at: float = 0.02 + index * 0.1
		k.curve(disc, "position", [[0, Vector3(0, 0.05, 0)], [at, Vector3(0, 0.05, 0), 0.45], [at + 0.22, Vector3(0, home * 1.06, 0)], [at + 0.32, Vector3(0, home, 0)], [0.95, Vector3(0, home, 0), 2.0], [1.2, Vector3(0, 0.05 + index * 0.02, 0)]])
		k.curve(disc, "rotation", [[0, Vector3.ZERO], [1.6, Vector3(0, [1.4, -2.2, 3.0, -4.0][index], 0)]])
		k.curve(disc, "scale", [[0, Vector3.ONE * 0.3], [at, Vector3.ONE * 0.3, 0.5], [at + 0.2, Vector3.ONE * 1.08], [at + 0.3, Vector3.ONE]])
		k.param(disc, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.2], [1.15, 1.0], [1.22, 1.8], [1.6, 0.6]])
		k.param(disc, "wear", [[0, 0.0], [1.22, 0.0], [1.6, 1.0]])
	k.halo("Fall", 1.4, 0.4, p[1], p[2], 1.2, [[0, 0.0], [1.18, 0.0], [1.22, 1.1], [1.5, 0.0, 0.5]], 2.3, 0.7, 0.4)
	k.emit("Up", 26, 0.1, 0.8, Vector2(0.25, 0.6), k.motes(3, p[1], p[2], 1.9), {"from": "ring", "radius": 1.0, "inner": 0.7, "offset": Vector3(0, 0.05, 0), "spread": 3.0, "speed": Vector2(1.4, 3.0), "stretch": 7.0, "spin": false, "burst": 0.1})
	Forms.accent(k, m, "Shed", 1.2, 1.0, 0.5, 18)
