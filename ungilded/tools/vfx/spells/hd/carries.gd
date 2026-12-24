extends RefCounted
## What the last few ways to move leave on the floor. One call is one stride, and +z points the way it goes, like prowls.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const Prowls = preload("res://tools/vfx/spells/hd/prowls.gd")
const Haunts = preload("res://tools/vfx/spells/hd/haunts.gd")

const GRIT: Array = [Color(0.2, 0.18, 0.17), Color(0.45, 0.42, 0.38), Color(0.7, 0.67, 0.6)]
const GUST: Array = [Color(0.3, 0.34, 0.38), Color(0.68, 0.74, 0.8), Color(0.95, 0.98, 1)]

## Gogiteth, Carry Off Prey: its legs stab down in turn on both sides, and what it holds is dragged between them.
static func prey_drag(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	for leg: int in 6:
		var side: float = 1.0 if leg % 2 else -1.0
		var at: float = 0.02 + leg * 0.055
		var foot: Vector3 = Vector3(side * (0.72 + leg % 3 * 0.08), 0.02, -0.5 + leg / 2 * 0.5 + (0.2 if leg % 2 else 0.0))
		var joint: Node3D = Bodies.joint("Leg%d" % leg, k.root, foot)
		var knee: Vector3 = Vector3(-side * 0.2, 0.72, -0.12)
		var parts: Array = [
			Marks.limb(k, "Shin%d" % leg, [Vector3(0, 0.12, 0), Vector3(side * 0.08, 0.42, -0.03), knee] as Array[Vector3], 0.045, 0.075, m["solid"], joint),
			Marks.limb(k, "Thigh%d" % leg, [knee, knee + Vector3(-side * 0.16, 0.06, -0.05), knee + Vector3(-side * 0.36, -0.08, -0.1)] as Array[Vector3], 0.08, 0.05, m["solid"], joint),
			Marks.limb(k, "Claw%d" % leg, [Vector3(0, 0.17, 0), Vector3(side * 0.02, 0.08, 0.03), Vector3(0, -0.02, 0.09)] as Array[Vector3], 0.055, 0.008, Bodies.CREAM, joint)]
		k.curve(joint, "position", [[0, foot + Vector3(0, 0.5, -0.4)], [maxf(0.001, at - 0.01), foot + Vector3(0, 0.5, -0.4)], [at + 0.07, foot, 1.7], [at + 0.34, foot], [at + 0.48, foot + Vector3(0, 0.4, 0.3)]])
		Bodies.fades(k, parts, at, at + 0.3)
		k.emit("Chip%d" % leg, 5, at + 0.07, 0.45, Vector2(0.06, 0.13), k.motes(0, Color(0.42, 0.38, 0.34), Color(0.72, 0.68, 0.6), 1.0), {"radius": 0.06, "offset": foot + Vector3.UP * 0.06, "direction": Vector3(side * 0.4, 1, -0.6), "spread": 30.0, "speed": Vector2(1.2, 2.6), "gravity": Vector3(0, -9, 0), "burst": 0.9, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	var blood: Array = Shapes.material("blood")["solid"]
	for smear: int in 4:
		var points: Array[Vector3] = []
		for step: int in 14:
			var t: float = step / 13.0
			points.append(Vector3(-0.21 + smear * 0.14 + sin(t * 5.0 + smear) * 0.05, 0.035, -0.8 + t * 1.5 + smear % 2 * 0.1))
		Styles.cord(k, "Smear%d" % smear, points, 0.05 - smear % 2 * 0.018, blood, 0.05 + smear * 0.02, 0.32, 0.95, {"energy": 0.8})
	Forms.puffs(k, {"light": GRIT, "solid": GRIT, "matter": "mist"}, "Scrape", 9, 0.06, 0.7, Vector2(0.28, 0.55), {"radius": 0.22, "offset": Vector3(0, 0.14, -0.1), "direction": Vector3(0, 0.4, -1), "spread": 35.0, "speed": Vector2(0.4, 1.3), "damping": Vector2(1, 3)}, 0.5)

## Barreling and Bashing Charge: the shoulder goes first. Air folds back from it like water from a bow, and the floor dust goes with it.
static func shoulder_wave(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Prowls.tracks(k, m, Prowls.BOOT, 0.6)
	for side: float in [-1.0, 1.0]:
		for fold: int in 3:
			var points: Array[Vector3] = []
			for step: int in 14:
				var t: float = step / 13.0
				points.append(Vector3(side * (0.05 + sin(t * PI * 0.55) * (0.4 + fold * 0.12)), 1.12 - fold * 0.34 - t * 0.1, 0.6 - t * t * (0.8 + fold * 0.2)))
			Styles.cord(k, "Fold%s%d" % ["L" if side < 0 else "R", fold], points, 0.036, GUST, fold * 0.02, 0.12, 0.16 + fold * 0.02, {"energy": 1.0})
		Forms.puffs(k, m, "Parted%s" % ("L" if side < 0 else "R"), 14, 0.02, 0.65, Vector2(0.34, 0.75), {"radius": 0.14, "offset": Vector3(side * 0.35, 0.16, 0.2), "direction": Vector3(side, 0.3, -0.35), "spread": 22.0, "speed": Vector2(1.8, 3.8), "damping": Vector2(3, 6), "burst": 0.85}, 0.6)
	k.emit("Knocked", 10, 0.03, 0.5, Vector2(0.08, 0.17), k.motes(0, m["solid"][1], m["solid"][2], 1.1), {"radius": 0.25, "offset": Vector3(0, 0.3, 0.4), "direction": Vector3(0, 0.8, 0.5), "spread": 65.0, "speed": Vector2(2.0, 4.0), "gravity": Vector3(0, -11, 0), "burst": 0.9, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## Shielded Stride: a round shield goes along on the open side, and what comes at it slides off.
static func shield_walk(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Prowls.tracks(k, m, Prowls.BOOT, 0.5)
	var held: Node3D = Styles.pivot(k, "Shield")
	held.position = Vector3(0, 0.85, 0.5)
	k.curve(held, "position", [[0, Vector3(0, 0.75, 0.3)], [0.1, Vector3(0, 0.92, 0.52), 0.6], [0.5, Vector3(0, 0.86, 0.62)]])
	var parts: Array = [Bodies.lump(k, "Boss", 0.1, Vector3(1, 1, 0.8), Vector3(0, 0, 0.07), m["solid"], held, 1.2)]
	var rim: Array[Vector3] = []
	for step: int in 33:
		var angle: float = step / 32.0 * TAU
		rim.append(Vector3(cos(angle) * 0.42, sin(angle) * 0.42, 0))
	Styles.cord(k, "Rim", rim, 0.05, m["light"], 0.0, 0.1, 0.5, {"energy": 1.4}, held)
	for board: int in 5:
		var x: float = (board - 2) * 0.15
		var tall: float = sqrt(0.4 * 0.4 - x * x) * 2.0 - 0.02
		parts.append(Haunts.box(k, "Board%d" % board, Vector3(0.14, tall, 0.045), Vector3(x, 0, 0), Haunts.WOOD, held, 0.9 + board % 2 * 0.2))
	Bodies.fades(k, parts, 0.05, 0.5)
	for glance: int in 3:
		var side: float = [-1.0, 1.0, -1.0][glance]
		var high: float = 0.7 + glance * 0.22
		Styles.cord(k, "Glance%d" % glance, Marks.bow_of(Vector3(side * 0.15, high, 1.15), Vector3(side * 0.12, high, 0.68), Vector3(side * 0.95, high + 0.25, 0.35), 14), 0.03, m["light"], 0.1 + glance * 0.07, 0.12, 0.26 + glance * 0.07, {"energy": 1.5})

## Tap into Blood, the step: each foot leaves a print in the sorcerer's own blood, and a thread of it runs ahead to the next.
static func blood_step(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Prowls.tracks(k, m, Prowls.BOOT, 0.56)
	for foot: int in 2:
		(k.root.get_node("Scuff%d" % foot) as GPUParticles3D).amount = 3
	for thread: int in 2:
		var side: float = -0.24 if thread == 0 else 0.24
		var points: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			points.append(Vector3(side + sin(t * 9.0 + thread * 2.0) * 0.16 * sin(t * PI), 0.06 + sin(t * PI) * (0.75 - thread * 0.15), -0.35 + thread * 0.4 + t * 1.0))
		Styles.cord(k, "Thread%d" % thread, points, 0.045, m["light"], 0.06 + thread * 0.08, 0.26, 0.42 + thread * 0.08, {"energy": 1.35})
		k.emit("Beads%d" % thread, 7, 0.08 + thread * 0.08, 0.7, Vector2(0.06, 0.13), k.motes(0, m["light"][1], m["light"][2], 1.5), {"radius": 0.1, "offset": Vector3(side, 0.1, -0.35 + thread * 0.5), "direction": Vector3.UP, "spread": 18.0, "speed": Vector2(0.8, 1.7), "gravity": Vector3(0, -1.2, 0), "burst": 0.6, "scale": Marks.FLYING})

## Burrow: whatever it is goes along just under the floor. The slabs over its back lift, tip apart and settle again.
static func burrow_run(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	for slab: int in 8:
		var side: float = 1.0 if slab % 2 else -1.0
		var at: float = 0.01 + slab * 0.04
		var place: Vector3 = Vector3(side * (0.19 + slab % 3 * 0.04), -0.12, -0.7 + slab * 0.19)
		var clod: MeshInstance3D = k.crystal("Slab%d" % slab, 0.26 + slab % 3 * 0.04, 0.24, 520 + slab * 7, Marks.skin(m["solid"], 0.9 + slab % 2 * 0.2), 6, true)
		k.curve(clod, "position", [[0, place - Vector3.UP * 0.2], [at, place - Vector3.UP * 0.2], [at + 0.09, place + Vector3.UP * 0.34, 0.6], [at + 0.3, place + Vector3.UP * 0.22], [at + 0.75, place - Vector3.UP * 0.2]])
		k.curve(clod, "rotation", [[0, Vector3(0, slab, 0)], [at, Vector3(0, slab, 0)], [at + 0.09, Vector3(-0.2, slab, side * -0.65)], [at + 0.75, Vector3(0, slab, side * -0.2)]])
		k.emit("Crumb%d" % slab, 5, at + 0.04, 0.5, Vector2(0.07, 0.15), k.motes(0, m["solid"][1], m["solid"][2], 1.0), {"radius": 0.1, "offset": place + Vector3.UP * 0.3, "direction": Vector3(side * 0.6, 1, 0), "spread": 30.0, "speed": Vector2(1.0, 2.5), "gravity": Vector3(0, -9, 0), "burst": 0.8, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Forms.puffs(k, m, "Raised", 14, 0.03, 0.8, Vector2(0.3, 0.6), {"radius": 0.35, "offset": Vector3(0, 0.12, 0), "direction": Vector3(0, 1, -0.4), "spread": 50.0, "speed": Vector2(0.4, 1.3), "damping": Vector2(1, 3), "burst": 0.5}, 0.55)

# What is spat

## A ball of slime in the air. It wobbles, and strings of it hang behind. -z points the way it flies.
static func spat_head(k: Kit, node: Node3D, material: String) -> void:
	var label: String = String(node.name)
	var m: Dictionary = Shapes.material(material)
	var skin: MeshInstance3D = Bodies.lump(k, label + "Skin", 0.23, Vector3.ONE, Vector3.ZERO, m["solid"], node, 1.15)
	Bodies.lump(k, label + "Wet", 0.07, Vector3(1.3, 0.8, 1), Vector3(-0.07, 0.16, -0.1), [m["light"][1], m["light"][2], Color.WHITE], node, 1.5)
	k.curve(skin, "scale", [[0, Vector3.ONE * 0.5], [0.07, Vector3(1.18, 0.84, 1)], [0.15, Vector3(0.88, 1.14, 1)], [0.23, Vector3(1.14, 0.88, 1)], [0.31, Vector3(0.92, 1.1, 1)], [0.4, Vector3(1.1, 0.92, 1)], [0.5, Vector3.ONE]])
	for clot: int in 5:
		var angle: float = clot * TAU / 5.0
		var lump: MeshInstance3D = Bodies.lump(k, "%sClot%d" % [label, clot], 0.13 - clot % 2 * 0.03, Vector3(1, 1, 1.3), Vector3(cos(angle) * 0.17, sin(angle) * 0.17, 0.05 + clot * 0.05), m["solid"], node, 0.9 + clot % 3 * 0.15)
		k.curve(lump, "position", [[0, lump.position], [0.1, lump.position * 1.25], [0.2, lump.position * 0.85], [0.3, lump.position * 1.2], [0.5, lump.position]])
	for string: int in 3:
		var x: float = (string - 1) * 0.12
		Marks.limb(k, "%sString%d" % [label, string], [Vector3(x, 0.02, 0.1), Vector3(x * 1.4, -0.03, 0.4), Vector3(x * 1.1, -0.1 - string % 2 * 0.06, 0.72), Vector3(x * 1.3, -0.2, 0.95 - string % 2 * 0.2)] as Array[Vector3], 0.07, 0.012, m["solid"], node)

static func spat_trail(k: Kit, node: Node3D, material: String) -> void:
	var label: String = String(node.name)
	var m: Dictionary = Shapes.material(material)
	k.emit(label + "Drips", 26, 0.0, 0.5, Vector2(0.08, 0.2), k.motes(0, m["solid"][1], m["light"][2], 1.2), {"stream": true, "local": false, "radius": 0.14, "speed": Vector2(0.2, 0.8), "gravity": Vector3(0, -7, 0), "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]}, node)
	k.emit(label + "Wake", 20, 0.0, 0.26, Vector2(0.18, 0.36), k.shader("puff", Forms.matter(m)), {"stream": true, "local": false, "radius": 0.08, "speed": Vector2(0.1, 0.4), "gravity": Vector3(0, -3, 0), "scale": [[0, 1.0], [1, 0.2]]}, node)

# The bola

const ROPE: Array = [Color(0.34, 0.22, 0.12), Color(0.72, 0.54, 0.34), Color(0.95, 0.82, 0.6)]
const STONE: Array = [Color(0.2, 0.2, 0.24), Color(0.46, 0.46, 0.52), Color(0.8, 0.8, 0.84)]

static func weight(k: Kit, label: String, place: Vector3, parent: Node3D) -> Array:
	return [Bodies.lump(k, label, 0.1, Vector3(1, 0.95, 1), place, STONE, parent), Haunts.box(k, label + "Lash", Vector3(0.215, 0.045, 0.215), place, ROPE, parent, 0.9)]

## Three stones on cords, whirling flat as it flies.
static func bola_head(k: Kit, node: Node3D) -> void:
	var label: String = String(node.name)
	var spin: Node3D = Bodies.joint(label + "Spin", node, Vector3.ZERO)
	k.curve(spin, "rotation", [[0, Vector3(0.25, 0, 0)], [0.6, Vector3(0.25, 15.0, 0)]])
	for arm: int in 3:
		var angle: float = arm * TAU / 3.0
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var side: Vector3 = Vector3(-out.z, 0, out.x)
		Marks.limb(k, "%sCord%d" % [label, arm], [Vector3.ZERO, out * 0.22 + side * 0.05, out * 0.46] as Array[Vector3], 0.03, 0.026, ROPE, spin)
		weight(k, "%sStone%d" % [label, arm], out * 0.52, spin)
		var streak: Array[Vector3] = []
		for step: int in 10:
			var turn: float = angle - step / 9.0 * 1.1
			streak.append(Vector3(cos(turn), 0, sin(turn)) * 0.52)
		var blur: MeshInstance3D = k.add("%sBlur%d" % [label, arm], Shapes.tube(streak, 0.03, 5), k.shader("strand", Shapes.colours(GUST).merged({"thick": 0.03, "energy": 0.9})), spin)
		k.param(blur, "head", [[0, 1.2]])

static func bola_trail(k: Kit, node: Node3D) -> void:
	k.emit(String(node.name) + "Whirl", 14, 0.0, 0.28, Vector2(0.2, 0.42), k.motes(3, GUST[1], GUST[2], 1.0), {"stream": true, "local": false, "radius": 0.4, "speed": Vector2(0.2, 0.7), "stretch": 6.0, "spin": false}, node)

## Tangle Prey: the cords catch the legs, and the stones run round them, faster as the cord gets shorter, until they knock together.
static func bola_wrap(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.4, 0.5)
	for arm: int in 3:
		var start: float = arm * TAU / 3.0 + 0.4
		var low: float = 0.24 + arm * 0.15
		var coil: Array[Vector3] = Marks.round_body(low + 0.05, low - 0.03, 0.29, 2.3, start, 44, 0.02)
		var node: MeshInstance3D = k.add("Coil%d" % arm, Shapes.tube(coil, 0.046, 5), k.shader("strand", Shapes.colours(ROPE).merged({"thick": 0.046, "energy": 1.35})))
		k.param(node, "head", [[0, 0.0], [0.3, 1.2, 1.6]])
		k.param(node, "dissolve", [[0, 0.0], [1.15, 0.0], [1.45, 1.05]])
		k.curve(node, "scale", [[0, Vector3(1.25, 1, 1.25)], [0.32, Vector3(1.2, 1, 1.2)], [0.38, Vector3(0.9, 1, 0.9), 0.5], [0.46, Vector3.ONE]])
		var ball: Node3D = Bodies.joint("Ball%d" % arm, k.root, Vector3.ZERO)
		Bodies.fades(k, weight(k, "Stone%d" % arm, Vector3.ZERO, ball), 0.01, 1.15)
		var path: Array = []
		for step: int in 25:
			var t: float = step / 24.0
			var turn: float = start + t * t * 2.3 * TAU
			var far: float = lerpf(0.85, 0.4, t)
			path.append([t * 0.34, Vector3(cos(turn) * far, low + 0.15 * (1.0 - t), sin(turn) * far)])
		var held: Vector3 = path[-1][1]
		path.append([0.4, held * Vector3(1.25, 1, 1.25)])
		path.append([0.48, held])
		path.append([0.7, held - Vector3.UP * 0.05])
		k.curve(ball, "position", path)
		Marks.star(k, m, "Knock%d" % arm, 0.6, held * Vector3(1.15, 1, 1.15), 0.34 + arm * 0.05, 6.0)
	Forms.puffs(k, {"light": GRIT, "solid": GRIT, "matter": "mist"}, "Floor", 12, 0.36, 0.6, Vector2(0.26, 0.55), {"from": "ring", "radius": 0.3, "offset": Vector3.UP * 0.1, "spread": 22.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(1.0, 2.2), "damping": Vector2(3, 5), "burst": 0.9}, 0.5)
