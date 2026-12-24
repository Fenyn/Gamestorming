extends RefCounted
## What the scamps breathe, what winds, ghosts and leshies let loose, and what a few runners leave behind them. Each is made
## from that monster's own body. Same contract as breaths.gd: a cone's middle is the origin and it runs along +z, a line starts
## at the origin, a stride goes along +z, everything else is round the origin.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
const Breaths = preload("res://tools/vfx/spells/hd/breaths.gd")
const Clouds = preload("res://tools/vfx/spells/hd/clouds.gd")
const Prowls = preload("res://tools/vfx/spells/hd/prowls.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const FACE: int = 39
const HAND: int = 34
const BRASS: Array = [Color(0.22, 0.13, 0.04), Color(0.66, 0.47, 0.18), Color(0.98, 0.84, 0.48)]
const LEAF: Array = [Color(0.06, 0.2, 0.05), Color(0.26, 0.5, 0.14), Color(0.68, 0.85, 0.36)]
const CREAM: Array = [Color(0.45, 0.36, 0.24), Color(0.9, 0.82, 0.62), Color(1, 0.97, 0.86)]

# Pieces

static func stone(k: Kit, label: String, size: Vector2, seed_value: int, hue: Array, tone: float = 1.0) -> MeshInstance3D:
	return k.crystal(label, size.y, size.x, seed_value, Marks.skin(hue, tone), 6 + seed_value % 3, true)

## A smooth round lump, drawn in flat faces.
static func dome(k: Kit, label: String, radius: float, hue: Array, tone: float = 1.0, parent: Node3D = null) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 7
	return k.add(label, mesh, k.shader("crystal", Marks.skin(hue, tone)), parent)

static func pop(k: Kit, node: Node3D, at: float, gone: float) -> void:
	k.curve(node, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.08, Vector3(1.25, 0.8, 1.25)], [at + 0.15, Vector3(0.9, 1.15, 0.9)], [at + 0.22, Vector3.ONE], [gone, Vector3.ONE], [gone + 0.25, Styles.HIDDEN]])

## Places spread evenly over a round area, nearest first.
static func spread(count: int, reach: float, from: float = 0.7) -> Array[Vector3]:
	var places: Array[Vector3] = []
	for index: int in count:
		var out: float = lerpf(from, reach, sqrt((index + 0.5) / count))
		places.append(Vector3(cos(index * 2.39996), 0, sin(index * 2.39996)) * out)
	return places

# The scamps

## Air scamp: the little cloud it lives in is blown out at them, and the wind in it has edges.
static func cloud_cut(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var mouth: Vector3 = Vector3(0, 0.95, -half + 0.2)
	k.pool("FloorLight", half * 1.2, p[1], p[2], 0.8, [[0, 0.0], [0.1, 1.0], [0.6, 0.5], [1.2, 0.0]])
	for index: int in 8:
		var at: float = 0.02 + index * 0.055
		var wide: float = 0.62 + index % 3 * 0.12
		var points: Array[Vector3] = []
		for step: int in 19:
			var angle: float = lerpf(-wide, wide, step / 18.0)
			points.append(Vector3(sin(angle), 0, cos(angle) - 0.55))
		var lean: float = [-0.5, 0.35, -0.15, 0.6, -0.7, 0.1, 0.45, -0.3][index]
		var blade: MeshInstance3D = k.add("Edge%d" % index, Shapes.tube(points, 0.075, 5, true), k.shader("strand", Shapes.colours(p).merged({"thick": 0.06, "energy": 1.7, "head": 1.2})))
		blade.rotation.z = lean
		var goal: Vector3 = Breaths.inside(half, 0.93 - index % 3 * 0.1, sin(index * 2.4) * 0.35) + Vector3.UP * (0.45 + index % 4 * 0.22)
		k.curve(blade, "position", [[0, mouth], [at, mouth, 0.8], [at + 0.32, goal]])
		k.curve(blade, "scale", [[0, Styles.HIDDEN], [at, Vector3.ONE * 0.15], [at + 0.32, Vector3.ONE * (1.35 + index % 3 * 0.2)]])
		k.param(blade, "dissolve", [[0, 0.0], [at + 0.22, 0.0], [at + 0.4, 1.05]])
	Forms.puffs(k, Shapes.material("mist"), "Cloud", 30, 0.0, 0.75, Vector2(0.4, 0.95), {"radius": 0.14, "offset": mouth, "direction": Vector3(0, -0.05, 1), "spread": 30.0, "speed": Vector2(2.6, 6.2), "damping": Vector2(3, 6), "burst": 0.4, "scale": [[0, 0.3], [0.4, 1.0], [1, 1.3]]}, 0.6)
	k.emit("Lines", 26, 0.0, 0.34, Vector2(0.35, 0.8), k.motes(3, p[1], p[2], 1.6), {"radius": 0.2, "offset": mouth, "direction": Vector3(0, 0, 1), "spread": 28.0, "speed": Vector2(5.0, 9.0), "damping": Vector2(3, 6), "stretch": 9.0, "spin": false, "burst": 0.2})
	for curl: int in 5:
		var home: Vector3 = Breaths.inside(half, 0.5 + curl % 3 * 0.2, (curl - 2) * 0.42) + Vector3.UP * (0.4 + curl % 2 * 0.5)
		var points: Array[Vector3] = []
		for step: int in 22:
			var t: float = step / 21.0
			points.append(home + (Moves.RIGHT * cos(t * 7.5) + Marks.HIGH * sin(t * 7.5)) * 0.26 * (1.0 - t * 0.85))
		Styles.cord(k, "Curl%d" % curl, points, 0.04, Shapes.material("mist")["light"], 0.24 + curl * 0.05, 0.22, 0.62 + curl * 0.05, {"energy": 1.3})

## Earth scamp: gravel pours off its back and out of its mouth together, with the moss that grew on it.
static func scree_spill(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var half: float = look["area"]
	var mouth: Vector3 = Vector3(0, 0.85, -half + 0.2)
	k.pool("FloorLight", half * 1.2, m["light"][1], m["light"][1], 0.5, [[0, 0.0], [0.1, 1.0], [0.6, 0.5], [1.4, 0.0]])
	var random: RandomNumberGenerator = Styles.dice(look, 21)
	var moss: Array = [Color(0.12, 0.16, 0.05), Color(0.3, 0.37, 0.12), Color(0.56, 0.62, 0.26)]
	for index: int in 30:
		var mossy: bool = index % 6 == 4
		var big: float = [0.34, 0.16, 0.24, 0.13, 0.2][index % 5] * random.randf_range(0.9, 1.15)
		var rock: MeshInstance3D = stone(k, "Stone%d" % index, Vector2(big, big * 0.95), 300 + index * 7, moss if mossy else m["solid"], random.randf_range(0.8, 1.1))
		var stop: Vector3 = Breaths.inside(half, 0.32 + (index * 5 % 30) / 30.0 * 0.66, sin(index * 2.4) * 0.95) + Vector3.UP * big * 0.4
		var at: float = 0.01 + index * 0.014
		var land: float = at + 0.14 + stop.distance_to(mouth) * 0.05
		var first: Vector3 = mouth.lerp(stop, 0.62)
		first.y = big * 0.4
		k.curve(rock, "position", [[0, mouth], [at, mouth, 0.8], [land, first], [land + 0.08, first.lerp(stop, 0.6) + Vector3.UP * (0.24 + big * 0.5), 1.6], [land + 0.17, first.lerp(stop, 0.85)], [land + 0.3, stop, 0.5]])
		k.curve(rock, "rotation", [[at, Vector3(index, 0, index)], [land + 0.3, Vector3(index + 9.0, random.randf_range(-2, 2), index + random.randf_range(-3, 3))]])
		k.curve(rock, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.03, Vector3.ONE]])
		k.param(rock, "dissolve", [[0, 0.0], [1.15, 0.0], [1.5, 1.05]])
	var dust: ShaderMaterial = Breaths.smoke(k, Color(0.2, 0.15, 0.12), Color(0.72, 0.6, 0.48), 0.6)
	k.emit("Dust", 26, 0.02, 0.85, Vector2(0.45, 0.95), dust, {"radius": 0.15, "offset": mouth - Vector3(0, 0.4, 0), "direction": Vector3(0, -0.02, 1), "spread": 32.0, "speed": Vector2(2.0, 5.0), "damping": Vector2(3, 5), "burst": 0.5, "scale": [[0, 0.2], [0.4, 1.0], [1, 1.3]]})
	k.emit("Grit", 40, 0.02, 0.6, Vector2(0.06, 0.14), k.motes(2, m["solid"][1], m["solid"][2], 1.0), {"radius": 0.15, "offset": mouth, "direction": Vector3(0, 0.2, 1), "spread": 32.0, "speed": Vector2(2.5, 6.0), "gravity": Vector3(0, -10, 0), "burst": 0.4, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})

## Fire scamp: it breathes flame and laughs, because some of the flames have wings and flutter off to find more to burn.
static func bat_flames(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Feats.dragonfire(k, m, look)
	var half: float = look["area"]
	for index: int in 5:
		var at: float = 0.2 + index * 0.07
		var side: float = [-0.9, 0.55, -0.3, 0.95, 0.1][index]
		var from: Vector3 = Breaths.inside(half, 0.45, side * 0.5) + Vector3.UP * 0.6
		var out: Vector3 = Breaths.inside(half, 1.15, side * 1.1) + Vector3.UP * [1.5, 1.2, 1.9, 1.75, 1.45][index]
		var bat: Node3D = ember_bat(k, "Bat%d" % index, 0.8 + index % 2 * 0.2, at, at + 0.75)
		var path: Array = [[0, from], [at, from]]
		for step: int in 6:
			var t: float = (step + 1) / 6.0
			path.append([at + t * 0.95, from.lerp(out, t) + Vector3.UP * sin(t * 9.0 + index) * 0.16])
		k.curve(bat, "position", path)

## A small bat made of flame, seen from the front: black body, two ribbed wings with bright edges that beat.
static func ember_bat(k: Kit, label: String, size: float, at: float, gone: float) -> Node3D:
	var node: Node3D = Styles.pivot(k, label)
	node.basis = Basis(Moves.RIGHT, Marks.HIGH, Marks.TOWARD).orthonormalized().scaled(Vector3.ONE * size)
	var coal: Array = [Color(0.1, 0.01, 0.0), Color(0.34, 0.05, 0.02), Color(0.85, 0.3, 0.08)]
	var flame: Array = [Color(0.6, 0.08, 0.01), Color(1.0, 0.36, 0.05), Color(1.0, 0.86, 0.36)]
	var body: MeshInstance3D = dome(k, label + "Body", 0.075, coal, 1.0, node)
	body.scale = Vector3(0.9, 1.3, 0.8)
	var made: Array = [body]
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		made.append(Marks.limb(k, "%sEar%d" % [label, half], [Vector3(side * 0.03, 0.07, 0), Vector3(side * 0.06, 0.17, 0)] as Array[Vector3], 0.03, 0.004, coal, node))
		var wing: Node3D = Node3D.new()
		wing.name = "%sWing%d" % [label, half]
		node.add_child(wing)
		for rib: int in 4:
			var tip: Vector3 = [Vector3(0.46, 0.13, 0), Vector3(0.38, -0.06, 0), Vector3(0.26, -0.15, 0), Vector3(0.12, -0.17, 0)][rib]
			var bend: Vector3 = Vector3(0.2 - rib * 0.04, 0.15 - rib * 0.035, 0)
			made.append(Marks.limb(k, "%sRib%d%d" % [label, half, rib], [Vector3(side * 0.03, 0.02, 0), Vector3(side * bend.x, bend.y, 0.01), Vector3(side * tip.x, tip.y, 0)] as Array[Vector3], 0.05, 0.022, coal if rib == 0 else flame, wing))
		var beats: Array = [[0, Vector3(0, 0, side * 0.5)]]
		for beat: int in 11:
			beats.append([at + beat * 0.075, Vector3(0, 0, side * (0.55 if beat % 2 else -0.5))])
		k.curve(wing, "rotation", beats)
	for piece: MeshInstance3D in made:
		k.param(piece, "dissolve", [[0, 1.05], [maxf(0.001, at - 0.03), 1.05], [at, 0.0], [gone, 0.0], [gone + 0.22, 1.05]])
	return node

## Water scamp: the film of water on its fur goes with the acid. A fan of drops, a curtain behind them, and the floor pits.
static func acid_spit(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var mouth: Vector3 = Vector3(0, 0.95, -half + 0.2)
	var water: Array = [Color(0.03, 0.2, 0.2), Color(0.16, 0.5, 0.48), Color(0.66, 0.94, 0.88)]
	k.pool("FloorLight", half * 1.2, p[1], p[1], 0.8, [[0, 0.0], [0.1, 1.0], [0.8, 0.6], [1.5, 0.0]])
	var random: RandomNumberGenerator = Styles.dice(look, 22)
	for index: int in 15:
		var at: float = 0.02 + index * 0.02
		var spot: Vector3 = Breaths.inside(half, 0.36 + (index * 4 % 15) / 15.0 * 0.6, sin(index * 2.4) * 0.92)
		var size: float = [0.2, 0.12, 0.16][index % 3]
		var land: float = at + 0.2 + spot.distance_to(mouth) * 0.045
		var high: Vector3 = mouth.lerp(spot, 0.45) + Vector3.UP * (0.4 + index % 3 * 0.12)
		var arc: Array[Vector3] = []
		for step: int in 15:
			var t: float = step / 14.0
			arc.append(mouth.lerp(high, t).lerp(high.lerp(spot, t), t))
		var jet: MeshInstance3D = k.add("Jet%d" % index, Shapes.tube(arc, size * 0.55, 6, true), k.shader("strand", Shapes.colours(water if index % 3 == 1 else m["solid"]).merged({"thick": 0.06, "energy": 1.25})))
		k.param(jet, "head", [[0, 0.0], [at, 0.0], [land, 1.2]])
		k.param(jet, "dissolve", [[0, 0.0], [land - 0.05, 0.0], [land + 0.12, 1.05]])
		for bead: int in 2:
			var drop: MeshInstance3D = dome(k, "Bead%d%d" % [index, bead], size * (0.42 - bead * 0.14), water if index % 3 == 1 else m["solid"], 0.95)
			var late: float = 0.03 + bead * 0.05
			k.curve(drop, "position", [[0, mouth], [at + late, mouth, 0.8], [lerpf(at, land, 0.5) + late, high], [land + late, spot + Vector3(bead * 0.1, 0, bead * -0.12), 1.6]])
			k.curve(drop, "scale", [[0, Styles.HIDDEN], [at + late, Styles.HIDDEN], [at + late + 0.03, Vector3(0.8, 0.8, 1.4)], [land + late, Vector3.ONE], [land + late + 0.05, Vector3(1.7, 0.15, 1.7)], [land + late + 0.09, Styles.HIDDEN]])
		Monsters.splat(k, m, "Pit%d" % index, spot, size * random.randf_range(1.7, 2.4), land, 1.75)
		if index % 2 == 0:
			k.emit("Fizz%d" % index, 5, land, 0.7, Vector2(0.06, 0.15), k.motes(0, p[1], p[2], 1.7), {"radius": size, "offset": spot + Vector3.UP * 0.06, "direction": Vector3.UP, "spread": 25.0, "speed": Vector2(0.5, 1.5), "burst": 0.2, "scale": [[0, 0.5], [0.6, 1.0], [1, 0.0]]})
	k.emit("Curtain", 80, 0.0, 0.4, Vector2(0.09, 0.24), k.motes(0, water[1], water[2], 1.5), {"radius": 0.12, "offset": mouth, "direction": Vector3(0, 0.12, 1), "spread": 32.0, "flatness": 0.5, "speed": Vector2(3.5, 7.0), "gravity": Vector3(0, -7, 0), "stretch": 2.6, "spin": false, "burst": 0.35, "scale": [[0, 1.0], [0.85, 0.8], [1, 0.0]]})
	Forms.puffs(k, m, "Reek", 14, 0.35, 0.9, Vector2(0.3, 0.7), {"radius": half * 0.6, "flatness": 0.1, "offset": Vector3(0, 0.12, half * 0.2), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.3, 0.9), "burst": 0.4}, 0.4)

# Things that look and shine

## Cassisian: two thin beams, one from each eye hole of the helmet, held steady to the end of the line.
static func twin_beams(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var length: float = look["length"]
	k.light("Glow", p[1], length * 1.6, Vector3(0, 1.1, length * 0.5), [[0, 0.0], [0.12, 0.6], [0.16, 2.4], [0.7, 1.4], [0.95, 0.0]])
	for eye: int in 2:
		var x: float = 0.1 if eye else -0.1
		var root: Vector3 = Vector3(x, 1.05, 0.1)
		var glint: MeshInstance3D = k.halo("Eye%d" % eye, 0.26, 0.0, p[1], p[2], 2.2, [[0, 0.0], [0.1, 1.4], [0.7, 1.2], [0.85, 0.0]], 1.6, 0.6, 0.5)
		glint.position = root
		var end: Vector3 = Vector3(x * 1.6, 0.55, length)
		for layer: int in 2:
			var beam: MeshInstance3D = k.add("Beam%d%d" % [eye, layer], Shapes.tube([root, root.lerp(end, 0.33), root.lerp(end, 0.66), end] as Array[Vector3], 0.055 - layer * 0.03, 6), k.shader("strand", {"dark": p[0] if layer == 0 else p[1], "mid": p[1] if layer == 0 else p[2], "bright": p[2] if layer == 0 else Color.WHITE, "thick": 0.05, "energy": 1.9 + layer * 0.5}))
			k.param(beam, "head", [[0, 0.0], [0.13, 0.0, 0.8], [0.22, 1.2]])
			k.param(beam, "dissolve", [[0, 0.0], [0.7, 0.0], [0.88, 1.05]])
	for step: int in 6:
		var share: float = (step + 0.7) / 6.0
		var at: float = 0.15 + share * 0.08
		var here: Node3D = Monsters.even(k, "Seared%d" % step)
		here.position = Vector3(0, 0, share * length)
		Forms.puffs(k, m, "Lick%d" % step, 7, at, 0.6, Vector2(0.22, 0.46), {"radius": 0.16, "offset": Vector3(0, 0.95 - share * 0.5, 0), "direction": Vector3.UP, "spread": 40.0, "speed": Vector2(0.4, 1.2), "burst": 0.2}, 0.6)
		k.hang(k.root.get_node("Lick%d" % step), here)
		Monsters.splat(k, m, "Line%d" % step, Vector3(0, 0, share * length), 0.32, at, 1.5)
	var tip: Node3D = Monsters.even(k, "Tip")
	tip.position = Vector3(0, 0, length)
	Feats.spark(k, m, "Break", 1.3, 0.55, 0.2, 8.0)
	k.hang(k.root.get_node("Break"), tip)
	Moves.ring(k, Shapes.material("light"), "Halo", 1.42, 0.06, 0.12, 0.42, 0.55, 0.1)
	for side: int in 2:
		var plume: MeshInstance3D = k.add("Plume%d" % side, Styles.blade(0.3, 0.1, 0.5, 0.45), k.shader("crystal", Marks.skin(CREAM, 1.05)))
		var x: float = side * 2.0 - 1.0
		var places: Array = [[0, Vector3(x * 0.3, 1.1, 0)], [0.16, Vector3(x * 0.3, 1.1, 0)]]
		var turns: Array = []
		for step: int in 6:
			var t: float = step / 5.0
			places.append([0.24 + t * 0.9, Vector3(x * (0.45 + 0.14 * sin(t * 9.0)), 1.2 - t * 1.15, -0.1)])
			turns.append([0.24 + t * 0.9, Vector3(1.2 * sin(t * 8.0), x * t * 2.0, x * cos(t * 8.0))])
		k.curve(plume, "position", places)
		k.curve(plume, "rotation", turns)
		k.param(plume, "dissolve", [[0, 1.05], [0.15, 1.05], [0.18, 0.0], [1.0, 0.0], [1.25, 1.05]])

## Arbiter: the brass shell springs open round the one great eye and everything it held goes out as lightning. Then the shell
## drops shut and it is spent.
static func eye_storm(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area * 1.1, 1.1, 1.1)
	var core: Vector3 = Vector3(0, 1.15, 0)
	var iris: MeshInstance3D = k.halo("Iris", 0.4, core.y, p[1], p[2], 2.2, [[0, 0.0], [0.1, 0.8], [0.17, 2.0], [0.55, 1.2], [0.66, 0.0]], 1.5, 0.5, 0.6)
	k.curve(iris, "scale", [[0, Vector3(0.6, 0.6, 0.6)], [0.14, Vector3(0.5, 0.5, 0.5)], [0.19, Vector3.ONE * 1.7], [0.5, Vector3.ONE * 1.1]])
	for plate: int in 6:
		var angle: float = plate * TAU / 6.0
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var arc: Array[Vector3] = []
		for step: int in 9:
			var t: float = lerpf(-1.0, 1.0, step / 8.0)
			arc.append(way * cos(t) * 0.42 + Vector3.UP * sin(t) * 0.42)
		var rib: MeshInstance3D = k.add("Rib%d" % plate, Shapes.tube(arc, 0.1, 5, true), k.shader("crystal", Marks.skin(BRASS, 1.0)))
		k.curve(rib, "position", [[0, core], [0.13, core - way * 0.04], [0.19, core + way * 0.5, 0.5], [0.46, core + way * 0.42], [0.62, core - Vector3.UP * 0.3 + way * 0.05, 1.6], [0.9, core - Vector3.UP * 0.75]])
		k.param(rib, "dissolve", [[0, 0.5], [0.05, 0.0], [0.8, 0.0], [1.1, 1.05]])
	var random: RandomNumberGenerator = Styles.dice(look, 23)
	for bolt: int in 15:
		var angle: float = bolt * TAU / 7.5 + random.randf_range(-0.15, 0.15)
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var side: Vector3 = Vector3(-way.z, 0, way.x)
		var at: float = 0.16 + (bolt % 3) * 0.09
		var points: Array[Vector3] = [core + way * 0.3]
		for step: int in 7:
			var t: float = (step + 1) / 7.0
			points.append(core.lerp(way * area, t) + Vector3.UP * (0.35 * sin(t * PI) + random.randf_range(-0.14, 0.14) * (1.0 - t)) + side * random.randf_range(-0.24, 0.24) * sin(t * PI))
		points[-1].y = 0.06
		var node: MeshInstance3D = k.add("Bolt%d" % bolt, Shapes.tube(points, 0.05, 4, true), k.shader("strand", {"dark": p[1], "mid": p[2], "bright": Color.WHITE, "thick": 0.04, "energy": 2.2}))
		k.param(node, "head", [[0, 0.0], [at, 0.0], [at + 0.05, 1.2]])
		k.param(node, "dissolve", [[0, 0.0], [at + 0.1, 0.0], [at + 0.2, 1.05]])
		k.emit("Touch%d" % bolt, 5, at + 0.05, 0.4, Vector2(0.08, 0.2), k.motes(3, p[1], p[2], 2.0), {"radius": 0.05, "offset": way * area + Vector3.UP * 0.1, "direction": Vector3.UP + way * 0.4, "spread": 60.0, "speed": Vector2(1.5, 3.6), "gravity": Vector3(0, -8, 0), "stretch": 4.0, "spin": false, "burst": 0.9})
	Moves.ring(k, m, "Edge", 0.06, 0.17, 0.4, area, 0.3, 0.14)
	k.emit("Smoke", 8, 0.62, 0.9, Vector2(0.2, 0.45), Breaths.smoke(k, Color(0.12, 0.12, 0.14), Color(0.5, 0.5, 0.55), 0.5), {"radius": 0.15, "offset": Vector3(0, 0.6, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(0.4, 1.0), "burst": 0.4, "scale": [[0, 0.3], [0.5, 1.0], [1, 1.3]]})

# Winds

## Living whirlwind: it throws one of its arms down the line. The dust in it has a face, eyes and a howling mouth, and it goes past.
static func whirl_line(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var length: float = look["length"]
	var pale: Array = [Color(0.2, 0.36, 0.38), Color(0.5, 0.7, 0.7), Color(0.9, 1.0, 0.98)]
	for index: int in 7:
		var points: Array[Vector3] = []
		var from: float = index * TAU / 7.0
		for step: int in 65:
			var t: float = step / 64.0
			var wide: float = (0.22 + t * 0.78) * (0.8 + 0.2 * sin(t * 9.0 + index))
			var turn: float = from + t * 15.0
			points.append(Vector3(cos(turn) * wide, 0.95 + sin(turn) * wide * 0.75, t * length))
		Styles.cord(k, "Arm%d" % index, points, 0.075 + index % 3 * 0.03, pale if index % 3 == 1 else m["solid"], index * 0.03, 0.42, 0.56 + index * 0.03, {"energy": 1.1})
	Moves.picture(k, m, "Howl", FACE, 1.0, [[0, Vector3(0, 1.1, 0.3)], [0.5, Vector3(0, 1.25, length * 0.92)]], [[0, 0.0], [0.04, 0.7], [0.4, 0.6], [0.54, 0.0]], {"recolour": 1.0, "energy": 1.0, "camera_pull": 1.0})
	for step: int in 7:
		var share: float = (step + 0.5) / 7.0
		var at: float = 0.03 + share * 0.4
		var here: Vector3 = Vector3(0, 0.2, share * length)
		Forms.puffs(k, m, "Dust%d" % step, 9, at, 0.85, Vector2(0.45, 0.95), {"radius": 0.4, "offset": here, "direction": Vector3(0, 0.25, 1), "spread": 40.0, "speed": Vector2(1.5, 4.0), "damping": Vector2(2, 4), "burst": 0.5}, 0.5)
	var random: RandomNumberGenerator = Styles.dice(look, 24)
	for chunk: int in 12:
		var wood: bool = chunk % 3 == 0
		var bit: MeshInstance3D = k.crystal("Bit%d" % chunk, 0.5 if wood else 0.2, 0.09 if wood else 0.16, 610 + chunk, Marks.skin([Color(0.18, 0.1, 0.05), Color(0.44, 0.29, 0.17), Color(0.74, 0.56, 0.36)] if wood else Shapes.material("rock")["solid"], 1.0), 5, true)
		var at: float = random.randf_range(0.0, 0.18)
		var path: Array = [[0, Vector3(0, 0.9, 0)], [at, Vector3(0, 0.9, 0)]]
		for step: int in 7:
			var t: float = (step + 1) / 7.0
			var turn: float = chunk * 2.4 + t * 11.0
			path.append([at + t * 0.5, Vector3(cos(turn) * (0.3 + t * 0.7), 0.95 + sin(turn) * (0.25 + t * 0.4), t * length)])
		k.curve(bit, "position", path)
		k.curve(bit, "rotation", [[at, Vector3.ZERO], [at + 0.5, Vector3(12, chunk, 9)]])
		k.curve(bit, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.03, Vector3.ONE], [at + 0.44, Vector3.ONE], [at + 0.52, Styles.HIDDEN]])

## Jaathoom: his beard and hair are cloud, and he lets them go. Long white arms of it wheel out over the whole sky he holds and
## carry off whatever stands there, with violet lightning in the folds.
static func genie_gale(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	var p: Array = m["light"]
	var cloud: Array = [Color(0.4, 0.42, 0.52), Color(0.76, 0.78, 0.86), Color(1, 1, 1)]
	k.pool("FloorLight", area, p[1], p[1], 0.7, [[0, 0.0], [0.15, 1.0], [0.9, 0.5], [1.5, 0.0]])
	var wheel: Node3D = Styles.pivot(k, "Wheel")
	k.curve(wheel, "rotation", [[0, Vector3.ZERO, 0.7], [1.5, Vector3(0, -4.2, 0)]])
	for arm: int in 5:
		for lock: int in 3:
			var points: Array[Vector3] = []
			for step: int in 40:
				var t: float = step / 39.0
				var turn: float = arm * TAU / 5.0 + lock * 0.13 + t * 2.7
				points.append(Vector3(cos(turn), 0, sin(turn)) * lerpf(0.35, area * (0.98 - lock * 0.06), t) + Vector3.UP * (1.7 - t * 1.25 + lock * 0.16 + 0.12 * sin(t * 10.0 + lock)))
			var at: float = 0.02 + arm * 0.02 + lock * 0.05
			Styles.cord(k, "Lock%d%d" % [arm, lock], points, 0.24 - lock * 0.07, cloud if lock < 2 else m["solid"], at, 0.5, 0.82 + lock * 0.06, {"energy": 0.8}, wheel)
		for puff: int in 3:
			var turn: float = arm * TAU / 5.0 + (0.35 + puff * 0.28) * 2.7
			var spot: Vector3 = Vector3(cos(turn), 0, sin(turn)) * area * (0.38 + puff * 0.26)
			Forms.puffs(k, Shapes.material("mist"), "Fold%d%d" % [arm, puff], 5, 0.16 + puff * 0.12, 0.95, Vector2(0.6, 1.3), {"radius": 0.4, "offset": spot + Vector3.UP * (0.9 - puff * 0.25), "direction": Vector3(-sin(turn), 0.1, cos(turn)), "spread": 25.0, "speed": Vector2(1.0, 2.6), "burst": 0.6}, 0.5)
	var random: RandomNumberGenerator = Styles.dice(look, 25)
	for flash: int in 5:
		var angle: float = flash * 2.4
		var spot: Vector3 = Vector3(cos(angle), 0, sin(angle)) * area * 0.55
		var points: Array[Vector3] = []
		for step: int in 7:
			points.append(spot + Vector3(random.randf_range(-0.4, 0.4), 1.7 - step * 0.27, random.randf_range(-0.4, 0.4)))
		var at: float = 0.3 + flash * 0.12
		var bolt: MeshInstance3D = k.add("Flash%d" % flash, Shapes.tube(points, 0.04, 4, true), k.shader("strand", {"dark": Color(0.3, 0.16, 0.6), "mid": Color(0.7, 0.55, 1.0), "bright": Color.WHITE, "thick": 0.04, "energy": 2.0}))
		k.param(bolt, "head", [[0, 0.0], [at, 0.0], [at + 0.04, 1.2]])
		k.param(bolt, "dissolve", [[0, 0.0], [at + 0.08, 0.0], [at + 0.17, 1.05]])
	Moves.ring(k, m, "Edge", 0.07, 0.3, area * 0.4, area, 0.5, 0.08)

## Ghosts: what is left of a person who died unjustly tells it once more. Its own face is drawn long over it, and pale hands come
## up out of the floor, all the way out, and reach.
static func ghost_lament(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, 3.0, 1.7, 0.9)
	var face: MeshInstance3D = Moves.picture(k, m, "Face", FACE, 1.5, [[0, Vector3(0, 1.2, 0)], [0.35, Vector3(0, 2.2, 0), 0.6], [1.3, Vector3(0, 2.45, 0)]], [[0, 0.0], [0.12, 0.9], [1.0, 0.9], [1.35, 0.0]], {"recolour": 1.0, "energy": 1.2, "camera_pull": 0.6})
	k.curve(face, "scale", [[0, Vector3(0.6, 0.6, 1)], [0.35, Vector3(1.0, 1.0, 1)], [0.7, Vector3(0.85, 1.35, 1)], [1.3, Vector3(0.75, 1.6, 1)]])
	for tear: int in 4:
		k.emit("Tear%d" % tear, 6, 0.3 + tear * 0.18, 0.7, Vector2(0.09, 0.17), k.motes(0, p[1], p[2], 1.8), {"radius": 0.04, "offset": Vector3(0, 2.3, 0) + Moves.RIGHT * (0.22 if tear % 2 else -0.22) + Marks.TOWARD * 0.3, "direction": Vector3.DOWN, "spread": 6.0, "speed": Vector2(0.4, 1.0), "gravity": Vector3(0, -4, 0), "burst": 0.3, "scale": [[0, 0.5], [0.3, 1.0], [0.9, 0.9], [1, 0.0]]})
	var places: Array[Vector3] = spread(17, minf(area, 5.2), 1.1)
	for index: int in places.size():
		var at: float = 0.1 + places[index].length() * 0.13
		var spot: Vector3 = places[index]
		var hand: MeshInstance3D = Moves.picture(k, m, "Reach%d" % index, HAND, 0.62, [[0, spot - Vector3.UP * 0.35], [at, spot - Vector3.UP * 0.35, 0.5], [at + 0.22, spot + Vector3.UP * 0.5], [at + 0.5, spot + Vector3.UP * 0.62], [at + 0.8, spot - Vector3.UP * 0.3, 1.6]], [[0, 0.0], [at, 0.0], [at + 0.06, 0.95], [at + 0.6, 0.85], [at + 0.8, 0.0]], {"recolour": 1.0, "energy": 1.15, "camera_pull": 0.2, "mirror": 1.0 if index % 2 else -1.0})
		k.curve(hand, "scale", [[at, Vector3(0.7, 0.7, 1)], [at + 0.25, Vector3(1, 1.15, 1)], [at + 0.4, Vector3(1.06, 1.0, 1)], [at + 0.55, Vector3(0.96, 1.12, 1)]])
		var arm: Array[Vector3] = [spot + Vector3.UP * 0.02, spot + Vector3.UP * 0.2, spot + Vector3.UP * 0.38]
		var wrist: MeshInstance3D = k.add("Wrist%d" % index, Shapes.tube(arm, 0.07, 5), k.shader("strand", Shapes.colours(m["solid"]).merged({"thick": 0.06, "energy": 1.1})))
		k.param(wrist, "head", [[0, 0.0], [at + 0.03, 0.0], [at + 0.2, 1.2]])
		k.param(wrist, "dissolve", [[0, 0.0], [at + 0.5, 0.0], [at + 0.74, 1.05]])
	for wave: int in 3:
		Moves.ring(k, m, "Moan%d" % wave, 0.06, 0.06 + wave * 0.2, 0.3, area, 0.8, 0.1)
	Forms.puffs(k, Shapes.material("mist"), "Chill", 26, 0.1, 1.4, Vector2(0.6, 1.3), {"from": "ring", "radius": 2.6, "inner": 0.6, "offset": Vector3(0, 0.15, 0), "spread": 20.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(0.6, 1.4), "burst": 0.6}, 0.3)

# Leshies

static func mushroom(k: Kit, label: String, tall: float, wide: float, cap: Array) -> Node3D:
	var node: Node3D = Styles.pivot(k, label)
	var foot: CylinderMesh = CylinderMesh.new()
	foot.top_radius = wide * 0.24
	foot.bottom_radius = wide * 0.32
	foot.height = tall
	foot.radial_segments = 7
	foot.rings = 1
	k.add(label + "Foot", foot, k.shader("crystal", Marks.skin(CREAM, 0.9)), node).position.y = tall * 0.5
	var hood: MeshInstance3D = dome(k, label + "Hood", wide, cap, 1.0, node)
	hood.scale = Vector3(1, 0.62, 1)
	hood.position.y = tall
	for spot: int in 4:
		var angle: float = spot * TAU / 4.0 + 0.6
		var fleck: MeshInstance3D = dome(k, "%sFleck%d" % [label, spot], wide * 0.2, CREAM, 1.05, node)
		fleck.scale = Vector3(1, 0.6, 1)
		fleck.position = Vector3(cos(angle) * wide * 0.62, tall + wide * 0.42, sin(angle) * wide * 0.62)
	return node

## Fungus leshy: the red cap squeezes down like a puffball, twice, and each time a ring of gold spores rolls out and hangs.
static func cap_puff(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area, 1.7, 0.7)
	var cap: Node3D = Styles.pivot(k, "Cap")
	cap.position = Vector3(0, 1.0, 0)
	var made: Array = [dome(k, "Hood", 0.62, [Color(0.34, 0.07, 0.06), Color(0.68, 0.2, 0.15), Color(0.96, 0.52, 0.36)], 1.0, cap)]
	(made[0] as MeshInstance3D).scale = Vector3(1, 0.62, 1)
	for spot: int in 8:
		var angle: float = spot * TAU / 7.0
		var out: float = 0.0 if spot == 7 else 0.42
		var fleck: MeshInstance3D = dome(k, "Fleck%d" % spot, 0.1 + spot % 2 * 0.03, CREAM, 1.05, cap)
		fleck.scale = Vector3(1, 0.55, 1)
		fleck.position = Vector3(cos(angle) * out, 0.28 if out > 0.0 else 0.38, sin(angle) * out)
		made.append(fleck)
	k.curve(cap, "scale", [[0, Vector3(0.5, 0.5, 0.5)], [0.08, Vector3(1.0, 1.15, 1.0)], [0.14, Vector3(1.35, 0.55, 1.35)], [0.26, Vector3(0.95, 1.2, 0.95)], [0.38, Vector3(1.05, 1.05, 1.05)], [0.46, Vector3(1.4, 0.5, 1.4)], [0.6, Vector3(0.96, 1.15, 0.96)], [0.75, Vector3.ONE]])
	for piece: MeshInstance3D in made:
		k.param(piece, "dissolve", [[0, 0.6], [0.05, 0.0], [0.8, 0.0], [1.05, 1.05]])
	for puff: int in 2:
		var at: float = 0.12 + puff * 0.32
		Forms.puffs(k, m, "Spores%d" % puff, 40, at, 1.3, Vector2(0.4, 0.95), {"from": "ring", "radius": 0.6, "inner": 0.4, "height": 0.2, "offset": Vector3(0, 0.25, 0), "direction": Vector3.UP, "spread": 30.0, "speed": Vector2(0.3, 0.8), "radial": Vector2(area * 1.3, area * 2.6), "radial_curve": [[0, 1.0], [0.4, 0.25], [1, 0.0]], "damping": Vector2(1, 2), "gravity": Vector3(0, -0.6, 0), "burst": 0.85}, 0.6)
		k.emit("Dots%d" % puff, 46, at, 1.6, Vector2(0.06, 0.14), k.motes(0, p[1], p[2], 1.6), {"from": "ring", "radius": 0.5, "inner": 0.3, "offset": Vector3(0, 0.25, 0), "direction": Vector3.UP, "spread": 60.0, "speed": Vector2(0.3, 1.0), "radial": Vector2(area * 1.0, area * 3.0), "radial_curve": [[0, 1.0], [0.4, 0.2], [1, 0.0]], "turbulence": 0.6, "gravity": Vector3(0, -0.5, 0), "burst": 0.8, "scale": [[0, 0.6], [0.3, 1.0], [0.85, 0.9], [1, 0.0]]})
	Moves.ring(k, m, "Edge", 0.06, 0.14, 0.5, area, 0.5, 0.12)

## A leshy dies and the green in it goes back to the ground: what grew on its body comes up everywhere, nearest first.
## seed: cap, leaf or gourd.
static func last_green(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var kind: String = look.get("seed", "leaf")
	Shapes.floor_light(k, m, area * 0.7, 2.0, 1.1)
	Feats.spark(k, m, "Burst", 2.6, 0.9, 0.0, 10.0)
	Moves.ring(k, m, "Wave", 0.06, 0.04, 0.4, area, 0.75, 0.12)
	k.emit("Life", 60, 0.02, 1.3, Vector2(0.08, 0.2), k.motes(1, p[1], p[2], 1.9, 0.3), {"from": "ring", "radius": 0.5, "inner": 0.2, "offset": Vector3(0, 0.25, 0), "direction": Vector3.UP, "spread": 60.0, "speed": Vector2(1.0, 2.8), "radial": Vector2(area * 0.5, area * 1.6), "radial_curve": [[0, 1.0], [0.6, 0.2], [1, 0.0]], "gravity": Vector3(0, -2, 0), "burst": 0.8, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})
	var count: int = {"cap": 26, "leaf": 30, "gourd": 9}[kind]
	var places: Array[Vector3] = spread(count, area * 0.88, 0.9)
	for index: int in count:
		var spot: Vector3 = places[index]
		var at: float = 0.08 + spot.length() * 0.085
		if kind == "cap":
			var size: float = [1.7, 1.0, 1.35][index % 3]
			var red: Array = [[Color(0.34, 0.07, 0.06), Color(0.68, 0.2, 0.15), Color(0.96, 0.52, 0.36)], [Color(0.24, 0.14, 0.08), Color(0.6, 0.42, 0.24), Color(0.9, 0.76, 0.52)]][index % 2]
			var node: Node3D = mushroom(k, "Cap%d" % index, 0.34 * size, 0.27 * size, red)
			node.position = spot
			node.rotation = Vector3(0.14 * sin(index), index, 0.14 * cos(index))
			pop(k, node, at, 1.7)
		elif kind == "leaf":
			var fern: Node3D = Styles.pivot(k, "Fern%d" % index)
			fern.position = spot
			fern.rotation.y = index * 1.7
			for blade: int in 5:
				var leaf: MeshInstance3D = k.add("Leaf%d_%d" % [index, blade], Styles.blade(0.8 + blade % 2 * 0.24, 0.26, 0.75, 0.42), k.shader("crystal", Marks.skin(LEAF if (index + blade) % 5 else [Color(0.45, 0.2, 0.03), Color(0.85, 0.5, 0.12), Color(1, 0.82, 0.4)], 0.85 + blade % 3 * 0.15)), fern)
				leaf.rotation = Vector3(0.25, blade * TAU / 5.0, 0)
			pop(k, fern, at, 1.7)
		else:
			var gourd: Node3D = Styles.pivot(k, "Gourd%d" % index)
			var bed: Node3D = Styles.pivot(k, "Bed%d" % index)
			bed.position = spot
			bed.scale = Vector3.ONE * (1.3 + index % 3 * 0.25)
			k.hang(gourd, bed)
			gourd.rotation.y = index
			for rib: int in 6:
				var slice: MeshInstance3D = dome(k, "Rib%d_%d" % [index, rib], 0.19, [Color(0.45, 0.16, 0.03), Color(0.84, 0.42, 0.1), Color(1, 0.74, 0.34)], 0.92 + rib % 2 * 0.16, gourd)
				slice.position = Vector3(cos(rib * TAU / 6.0) * 0.13, 0.18, sin(rib * TAU / 6.0) * 0.13)
			var stalk: MeshInstance3D = k.add("Stalk%d" % index, Shapes.tube([Vector3(0, 0.32, 0), Vector3(0.03, 0.45, 0), Vector3(0.12, 0.5, 0.03)] as Array[Vector3], 0.04, 5), k.shader("crystal", Marks.skin(LEAF, 0.8)), gourd)
			stalk.position.y = 0.02
			pop(k, gourd, at + 0.12, 1.7)
			var vine: Array[Vector3] = []
			for step: int in 24:
				var t: float = step / 23.0
				vine.append(spot * t + Vector3(-spot.z, 0, spot.x).normalized() * sin(t * 9.0 + index) * 0.32 * t + Vector3.UP * (0.07 + 0.06 * absf(sin(t * 13.0))))
			Styles.cord(k, "Vine%d" % index, vine, 0.085, LEAF, 0.03, at + 0.08, 1.55, {"energy": 1.0})
			for leaf: int in 3:
				var here: Vector3 = vine[7 + leaf * 6]
				var blade: MeshInstance3D = k.add("Pad%d_%d" % [index, leaf], Styles.blade(0.56, 0.42, 0.5, 0.5), k.shader("crystal", Marks.skin(LEAF, 1.1)))
				blade.position = here
				blade.rotation = Vector3(0.9, leaf * 2.1 + index, 0)
				pop(k, blade, at * (0.4 + leaf * 0.25), 1.6)

# Runners

## Hadrosaurid: two broad three-toed feet at a time, and the ground answers. It is as heavy as a house and in a hurry.
static func duckbill_dash(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Prowls.tracks(k, m, Prowls.CLAW, 1.15)
	for foot: int in 2:
		var spot: Vector3 = Vector3(-0.24 if foot == 0 else 0.24, 0.05, foot * 0.5 - 0.35)
		k.mark("Crack%d" % foot, 0.75, Color(0.04, 0.03, 0.025), m["light"][1], 0.3, [[0, 0.0], [foot * 0.08, 0.0], [foot * 0.08 + 0.04, 0.8], [0.9, 0.7], [1.3, 0.0]], [[0, 0.0], [foot * 0.08 + 0.04, 0.4], [0.5, 0.0]], {"cover": 0.7, "grain": 1.1, "radial": 1.0}).position += spot * Vector3(1, 0, 1)
	k.emit("Clods", 12, 0.02, 0.6, Vector2(0.12, 0.28), k.motes(2, m["solid"][1], m["solid"][2], 1.0), {"radius": 0.3, "offset": Vector3(0, 0.1, -0.2), "direction": Vector3(0, 1, -1.2), "spread": 30.0, "speed": Vector2(2.4, 5.0), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	for streak: int in 2:
		var x: float = (streak - 0.5) * 0.1
		Styles.cord(k, "Crest%d" % streak, [Vector3(x, 1.4 + streak % 2 * 0.1, 0.3), Vector3(x * 1.2, 1.44, -0.4), Vector3(x * 1.6, 1.36, -1.1)] as Array[Vector3], 0.03, [Color(0.4, 0.08, 0.05), Color(0.8, 0.26, 0.18), Color(1, 0.66, 0.5)], streak * 0.02, 0.12, 0.2, {"energy": 1.2})

## A hoof goes down and leaves its curve in the floor.
static func hoof(k: Kit, label: String, spot: Vector3, at: float, hue: Array) -> void:
	var points: Array[Vector3] = []
	for step: int in 13:
		var angle: float = lerpf(-0.45, PI + 0.45, step / 12.0)
		points.append(spot + Vector3(cos(angle) * 0.13, 0.03, sin(angle) * 0.17))
	var shoe: MeshInstance3D = k.add(label, Shapes.tube(points, 0.035, 4), k.shader("strand", Shapes.colours(hue).merged({"thick": 0.03, "energy": 1.5, "head": 1.2})))
	k.param(shoe, "dissolve", [[0, 1.05], [maxf(0.001, at), 1.05], [at + 0.02, 0.0], [0.8, 0.0], [1.15, 1.05]])

## Pegasus: four quick hoofs and one beat of the white wings, half a run and half a flight.
static func wing_gallop(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Prowls.wingbeat(k, m, look)
	for foot: int in 4:
		var spot: Vector3 = Vector3(0.18 if foot % 2 else -0.18, 0, foot * 0.28 - 0.5)
		hoof(k, "Hoof%d" % foot, spot, foot * 0.045, [Color(0.5, 0.4, 0.12), Color(0.86, 0.76, 0.42), Color(1, 0.97, 0.8)])
		Moves.ring(k, m, "Clip%d" % foot, 0.05, foot * 0.045, 0.1, 0.42, 0.2, 0.1)
		(k.root.get_node("Clip%d" % foot) as Node3D).position += spot

## Skeletal horse: bare bone on stone. Cold blue sparks at each hoof, grave dust behind, and pieces of itself left on the way.
static func bone_gallop(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var cold: Array = Shapes.material("spirit")["light"]
	for foot: int in 4:
		var spot: Vector3 = Vector3(0.18 if foot % 2 else -0.18, 0, foot * 0.28 - 0.5)
		var at: float = foot * 0.045
		hoof(k, "Hoof%d" % foot, spot, at, cold)
		k.emit("Spark%d" % foot, 7, at, 0.35, Vector2(0.12, 0.3), k.motes(3, cold[1], cold[2], 2.0), {"radius": 0.05, "offset": spot + Vector3.UP * 0.05, "direction": Vector3(0, 0.7, -1), "spread": 34.0, "speed": Vector2(2.0, 4.5), "gravity": Vector3(0, -8, 0), "stretch": 5.0, "spin": false, "burst": 0.9})
	Forms.puffs(k, m, "Grave", 14, 0.03, 0.8, Vector2(0.35, 0.75), {"radius": 0.25, "offset": Vector3(0, 0.2, -0.3), "direction": Vector3(0, 0.4, -1), "spread": 32.0, "speed": Vector2(0.8, 2.2), "damping": Vector2(2, 4), "burst": 0.6}, 0.5)
	for chip: int in 3:
		var bone: MeshInstance3D = k.crystal("Chip%d" % chip, 0.26, 0.07, 820 + chip, Marks.skin(Swarms.ENAMEL, 1.0), 5, true)
		var from: Vector3 = Vector3((chip - 1) * 0.15, 0.8, 0)
		var rest: Vector3 = Vector3((chip - 1) * 0.45, 0.05, -0.5 - chip * 0.2)
		k.curve(bone, "position", [[0, from], [0.05, from, 0.7], [0.2, from.lerp(rest, 0.5) + Vector3.UP * 0.25], [0.36, rest, 1.7], [0.44, rest + Vector3.UP * 0.1], [0.5, rest]])
		k.curve(bone, "rotation", [[0.05, Vector3.ZERO], [0.5, Vector3(9, chip, 7 + chip)]])
		k.param(bone, "dissolve", [[0, 1.05], [0.04, 1.05], [0.06, 0.0], [0.85, 0.0], [1.1, 1.05]])

## Kraken: it goes backward out of its own ink. The black cloud is left hanging where it was, and the water shuts behind it.
static func ink_jet(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var ink: ShaderMaterial = Breaths.smoke(k, Color(0.02, 0.015, 0.04), Color(0.17, 0.11, 0.27), 0.85)
	k.emit("Ink", 26, 0.0, 1.2, Vector2(0.6, 1.4), ink, {"radius": 0.3, "offset": Vector3(0, 0.7, -0.2), "direction": Vector3(0, 0.05, -1), "spread": 34.0, "speed": Vector2(1.0, 3.6), "damping": Vector2(3, 5), "burst": 0.7, "scale": [[0, 0.3], [0.4, 1.0], [1, 1.35]]})
	for ring: int in 3:
		var points: Array[Vector3] = []
		for step: int in 25:
			var angle: float = step * TAU / 24.0
			points.append(Vector3(cos(angle), sin(angle), 0) * 0.55)
		var hoop: MeshInstance3D = k.add("Hoop%d" % ring, Shapes.tube(points, 0.045, 5), k.shader("strand", Shapes.colours(Shapes.material("water")["light"]).merged({"thick": 0.04, "energy": 1.4, "head": 1.2})))
		var at: float = ring * 0.07
		k.curve(hoop, "position", [[0, Vector3(0, 0.75, 0.5)], [at, Vector3(0, 0.75, 0.5)], [at + 0.4, Vector3(0, 0.75, -0.9)]])
		k.curve(hoop, "scale", [[0, Styles.HIDDEN], [at, Vector3.ONE * 0.5, 0.5], [at + 0.4, Vector3.ONE * (1.5 + ring * 0.2)]])
		k.param(hoop, "dissolve", [[0, 0.0], [at + 0.2, 0.0], [at + 0.42, 1.05]])
	for arm: int in 5:
		var x: float = (arm - 2) * 0.17
		var points: Array[Vector3] = []
		for step: int in 18:
			var t: float = step / 17.0
			points.append(Vector3(x * (1.0 + t) + 0.1 * sin(t * 8.0 + arm), 0.7 + 0.14 * cos(t * 6.0 + arm * 2.0), 0.7 - t * 2.3))
		var tentacle: MeshInstance3D = k.add("Trail%d" % arm, Shapes.tube(points, 0.1, 6, true), k.shader("strand", Shapes.colours(m["solid"]).merged({"thick": 0.08, "energy": 1.0})))
		k.param(tentacle, "head", [[0, 0.0], [arm * 0.015, 0.0], [0.16 + arm * 0.015, 1.2]])
		k.param(tentacle, "dissolve", [[0, 0.0], [0.26, 0.0], [0.5, 1.05]])
	var foam: Array = Shapes.material("water")["light"]
	k.emit("Bubbles", 22, 0.03, 0.9, Vector2(0.07, 0.18), k.motes(0, foam[1], foam[2], 1.5), {"radius": 0.4, "offset": Vector3(0, 0.6, -0.4), "direction": Vector3(0, 1, -0.6), "spread": 40.0, "speed": Vector2(0.6, 1.8), "turbulence": 0.6, "burst": 0.4, "scale": Marks.FLYING})

## Warsworn: the dead of a whole battle fall forward together. Arms come up out of the wave as it breaks, still holding on to swords.
static func corpse_wave(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var random: RandomNumberGenerator = Styles.dice(look, 26)
	k.mark("Gore", 1.1, Color(0.09, 0.02, 0.02), m["light"][1], 0.3, [[0, 0.0], [0.12, 0.85], [1.1, 0.75], [1.5, 0.0]], [[0, 0.0], [0.12, 0.4], [0.6, 0.0]], {"cover": 0.85, "grain": 1.0, "radial": 0.6})
	for index: int in 9:
		var x: float = (index - 4) * 0.24
		var z: float = random.randf_range(-0.45, 0.45)
		var at: float = 0.02 + (z + 0.45) * 0.16 + index % 3 * 0.03
		var body: Node3D = Styles.pivot(k, "Dead%d" % index)
		body.position = Vector3(x, 0, z)
		var tone: float = random.randf_range(0.75, 1.1)
		var tall: float = random.randf_range(0.7, 1.05)
		var arm: MeshInstance3D = Marks.limb(k, "Arm%d" % index, [Vector3.ZERO, Vector3(0.05, tall * 0.5, 0.05), Vector3(0.02, tall, 0.2)] as Array[Vector3], 0.1, 0.055, [m["solid"][0] * tone, m["solid"][1] * tone, m["solid"][2] * tone], body)
		var parts: Array = [arm]
		if index % 3 == 1:
			parts.append(Marks.limb(k, "Blade%d" % index, [Vector3(0.02, tall - 0.05, 0.1), Vector3(0.02, tall + 0.34, 0.42), Vector3(0.02, tall + 0.62, 0.72)] as Array[Vector3], 0.045, 0.006, [Color(0.2, 0.14, 0.12), Color(0.52, 0.42, 0.36), Color(0.86, 0.8, 0.74)], body))
		else:
			for finger: int in 4:
				parts.append(Marks.limb(k, "Finger%d%d" % [index, finger], [Vector3(0.02, tall, 0.2), Vector3(0.02 + (finger - 1.5) * 0.06, tall + 0.09, 0.27), Vector3(0.02 + (finger - 1.5) * 0.07, tall + 0.1, 0.37)] as Array[Vector3], 0.028, 0.012, m["solid"], body))
		k.curve(body, "rotation", [[0, Vector3(-1.2, 0, 0)], [at, Vector3(-1.2, 0, 0), 0.6], [at + 0.16, Vector3(-0.1, 0, 0)], [at + 0.34, Vector3(1.25, 0, 0), 1.8], [at + 0.42, Vector3(1.1, 0, 0)], [at + 0.48, Vector3(1.25, 0, 0)]])
		for part: MeshInstance3D in parts:
			k.param(part, "dissolve", [[0, 1.05], [at, 1.05], [at + 0.05, 0.0], [at + 0.6, 0.0], [at + 0.85, 1.05]])
		k.emit("Hit%d" % index, 4, at + 0.34, 0.5, Vector2(0.1, 0.24), k.motes(2, m["solid"][1], m["solid"][2], 0.9), {"radius": 0.1, "offset": Vector3(x, 0.08, z + 0.7), "direction": Vector3(0, 1, 0.8), "spread": 40.0, "speed": Vector2(1.4, 3.2), "gravity": Vector3(0, -10, 0), "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	Forms.puffs(k, Shapes.material("earth"), "Dust", 14, 0.3, 0.7, Vector2(0.4, 0.85), {"radius": 0.6, "flatness": 0.4, "offset": Vector3(0, 0.12, 0.5), "direction": Vector3(0, 0.3, 1), "spread": 40.0, "speed": Vector2(1.0, 2.6), "damping": Vector2(2, 4), "burst": 0.7}, 0.45)
