extends RefCounted
## Blows of the beasts and hunters of the lower levels, each made from the part of the monster that lands it.
## The pieces come from marks.gd. abilities.txt pairs them up.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const Extras = preload("res://tools/vfx/spells/hd/extras.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const RIGHT: Vector3 = Moves.RIGHT
const FRONT: Vector3 = Marks.FRONT
const Scars = preload("res://tools/vfx/spells/hd/scars.gd")
const HIGH: Vector3 = Marks.HIGH
const TOWARD: Vector3 = Marks.TOWARD
const BLOOD: String = "blood"

static func chest(across: float = 0.0, up: float = 0.0, out: float = 0.34) -> Vector3:
	return Vector3.UP * 0.92 + RIGHT * across + HIGH * up + TOWARD * out

## A cut the claw behind it leaves open.
static func gash(k: Kit, label: String, points: Array[Vector3], thick: float, at: float, run: float, gone: float) -> void:
	var bow: Array[Vector3] = Marks.bow_of(points[0], points[1] * 2.0 - (points[0] + points[2]) * 0.5 + RIGHT * 0.05, points[2], 14)
	var node: MeshInstance3D = k.add(label, Shapes.tube(bow, thick * 1.35, 5, true), k.shader("strand", Shapes.colours(Shapes.material(BLOOD)["light"]).merged({"thick": thick, "energy": 1.35})))
	k.param(node, "head", [[0, 0.0], [at, 0.0, 0.6], [at + run, 1.2]])
	k.param(node, "dissolve", [[0, 0.0], [gone, 0.0], [gone + 0.32, 1.05]])

static func bleed(k: Kit, at: float, place: Vector3, way: Vector3, count: int = 14) -> void:
	Marks.splash_out(k, Shapes.material(BLOOD), "Blood%d" % int(at * 100), count, at, place, way, Vector2(1.4, 3.2), {"spread": 36.0})

## Claws come down along a line together, each a hook at the head of its own cut.
static func claws(k: Kit, m: Dictionary, label: String, from: Vector3, way: Vector3, apart: Vector3, count: int, long: float, at: float, gone: float, size: float = 0.3) -> void:
	for index: int in count:
		var side: Vector3 = apart * (index - (count - 1) * 0.5)
		var start: Vector3 = from + side
		var end: Vector3 = start + way * long * (1.0 - 0.12 * absf(index - (count - 1) * 0.5))
		var back: Vector3 = -way.normalized() * size + TOWARD * size * 0.4
		var hook: MeshInstance3D = Marks.limb(k, label + str(index), [Vector3.ZERO, back * 0.4 + TOWARD * 0.05, back * 0.8 + TOWARD * 0.02, back] as Array[Vector3], 0.008, size * 0.2, m["solid"])
		k.curve(hook, "position", [[0, start - way * 0.25], [maxf(0.001, at - 0.04), start - way * 0.25, 1.6], [at + 0.02, start], [at + 0.12, end, 0.6], [at + 0.3, end + way * 0.05]])
		k.param(hook, "dissolve", [[0, 1.05], [maxf(0.001, at - 0.04), 1.05], [at, 0.0], [at + 0.16, 0.0], [at + 0.34, 1.05]])
		gash(k, label + "Cut" + str(index), [start, start.lerp(end, 0.5) + side * 0.15, end] as Array[Vector3], 0.032, at, 0.12, gone)

## Feathers knocked loose rock down to the floor.
static func moult(k: Kit, hue: Array, count: int, at: float, place: Vector3) -> void:
	for index: int in count:
		var way: float = index * 2.4
		var plume: MeshInstance3D = k.add("Plume" + str(index), Styles.blade(0.26 + index % 3 * 0.05, 0.09, 0.6, 0.42), k.shader("crystal", Marks.skin(hue, 0.85 + 0.15 * (index % 3))))
		var places: Array = [[0, place], [at, place, 0.5]]
		var turns: Array = []
		for step: int in 6:
			var t: float = step / 5.0
			places.append([at + 0.1 + t * 0.85, place + Vector3(cos(way), 0, sin(way)) * (0.35 + t * 0.25) + Vector3.UP * (0.35 - t * 1.15) + RIGHT * sin(t * 8.0 + index) * 0.12])
			turns.append([at + 0.1 + t * 0.85, Vector3(sin(t * 8.0 + index), way, 1.3 * cos(t * 8.0 + index))])
		k.curve(plume, "position", places)
		k.curve(plume, "rotation", turns)
		k.curve(plume, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.05, Vector3.ONE]])
		k.param(plume, "dissolve", [[0, 0.0], [at + 0.65, 0.0], [at + 0.95, 1.05]])

# Cats, bears and lizards

## Leopard: all of its weight lands on two forepaws. Both sets of claws hook in at the shoulders and drag down.
static func cat_land(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 0.9, 1.0, 0.6)
	for paw: int in 2:
		var side: float = paw * 2.0 - 1.0
		claws(k, m, "Claw%d" % paw, chest(side * 0.24, 0.42), -HIGH - RIGHT * side * 0.22, RIGHT * 0.085, 4, 0.55, 0.05 + paw * 0.05, 0.62)
		Marks.star(k, Shapes.material(BLOOD), "Land%d" % paw, 1.0, chest(side * 0.22, 0.3), 0.05 + paw * 0.05, 7.0)
	bleed(k, 0.1, chest(0, 0.1), Vector3.UP * 0.4 + FRONT)
	Forms.puffs(k, Shapes.material("sand"), "Thud", 14, 0.08, 0.65, Vector2(0.25, 0.5), {"from": "ring", "radius": 0.4, "inner": 0.2, "offset": Vector3(0, 0.1, 0), "spread": 20.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(1.0, 2.2), "damping": Vector2(2, 4)}, 0.45)

## Grizzly bear: one forepaw as wide as the body swats across, and the floor jumps under it.
static func bear_maul(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 1.0, 1.1, 0.7)
	claws(k, m, "Claw", chest(-0.5, 0.2), RIGHT - HIGH * 0.38, HIGH * 0.13, 5, 1.05, 0.06, 0.66, 0.4)
	Marks.star(k, Shapes.material("bone"), "Swat", 1.5, chest(0, 0.05), 0.08, 8.0)
	bleed(k, 0.1, chest(0.2, 0.0), RIGHT + Vector3.UP * 0.3, 20)
	k.mark("Broken", 1.0, Color(0.03, 0.025, 0.02), m["light"][1], 0.4, [[0, 0.0], [0.1, 0.0], [0.14, 0.85], [0.9, 0.75], [1.2, 0.0]], [[0, 0.0], [0.14, 0.5], [0.6, 0.0]], {"cover": 0.8, "grain": 1.1, "radial": 1.0})
	Blows.shards(k, "Chip", Shapes.material("rock")["solid"], 7, 0.12, 0.13, Vector3(0, 0.05, 0), 0.9, 0.0, 23)

## Velociraptor: it hangs on with both feet, and the sickle on each second toe opens them downward.
static func sickle_kick(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 0.8, 1.0, 0.5)
	for foot: int in 2:
		var side: float = foot * 2.0 - 1.0
		var at: float = 0.05 + foot * 0.14
		claws(k, m, "Sickle%d" % foot, chest(side * 0.17, 0.4), -HIGH + RIGHT * side * 0.12, RIGHT, 1, 0.8, at, 0.62, 0.42)
		Marks.star(k, Shapes.material("bone"), "Kick%d" % foot, 0.9, chest(side * 0.17, 0.34), at, 5.0)
		bleed(k, at + 0.05, chest(side * 0.17, 0.0), FRONT + Vector3.UP * 0.3, 9)
	moult(k, m["solid"], 5, 0.12, chest(0, 0.3))

## Deinonychus: a long narrow snout snaps in, snaps again higher up, and is gone.
static func raptor_snap(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 0.8, 1.0, 0.5)
	for snap: int in 2:
		var at: float = 0.05 + snap * 0.17
		var place: Vector3 = chest(-0.05 + snap * 0.12, -0.1 + snap * 0.36)
		for half: int in 2:
			var up: float = 1.0 - half * 2.0
			var jaw: MeshInstance3D = Marks.limb(k, "Jaw%d%d" % [snap, half], [place + RIGHT * 0.16, place - RIGHT * 0.25 + HIGH * up * 0.05, place - RIGHT * 0.75 + HIGH * up * 0.1] as Array[Vector3], 0.028, 0.1, m["solid"])
			k.curve(jaw, "position", [[0, -RIGHT * 0.5 + HIGH * up * 0.3], [maxf(0.001, at - 0.05), -RIGHT * 0.5 + HIGH * up * 0.3, 2.0], [at, HIGH * up * 0.035], [at + 0.08, HIGH * up * 0.035], [at + 0.15, -RIGHT * 0.55]])
			k.param(jaw, "dissolve", [[0, 1.05], [maxf(0.001, at - 0.05), 1.05], [at - 0.01, 0.0], [at + 0.08, 0.0], [at + 0.17, 1.05]])
			for tooth: int in 5:
				Marks.tusk(k, "Tooth%d%d%d" % [snap, half, tooth], place + RIGHT * (0.12 - tooth * 0.09), Vector3.UP * up, 0.1, 0.028, Swarms.ENAMEL, at, at + 0.1, 0.0)
		bleed(k, at, place, RIGHT * 0.4 + FRONT, 9)
	moult(k, m["solid"], 5, 0.1, chest(0, 0.2))

## Giant monitor lizard: a slow heavy lurch, one wet bite, and ropes of spit when it lets go.
static func lizard_lurch(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Scars.bite_row(k, "Bite", chest(0, -0.15), 0.3, Swarms.ENAMEL, 0.07, 0.42, 8, 0.17)
	Marks.star(k, Shapes.material(BLOOD), "Shut", 1.1, chest(0, -0.15), 0.08, 7.0)
	bleed(k, 0.09, chest(0, -0.15), FRONT + Vector3.UP * 0.2)
	Marks.drool(k, m, look)

# Things with horns and tusks

## Boar: two curved tusks go in low and hook upward, and the earth they ploughed comes with them.
static func tusk_toss(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.0, 0.5)
	for side: int in 2:
		var way: float = side * 2.0 - 1.0
		var tusk: MeshInstance3D = Marks.limb(k, "Tusk" + str(side), [Vector3.ZERO, -HIGH * 0.2 + RIGHT * way * 0.07, -HIGH * 0.4 + RIGHT * way * 0.02, -HIGH * 0.52 - RIGHT * way * 0.1] as Array[Vector3], 0.01, 0.1, Swarms.ENAMEL)
		var low: Vector3 = chest(way * 0.2, -0.55)
		var top: Vector3 = chest(way * 0.24, 0.38)
		k.curve(tusk, "position", [[0, low - RIGHT * 0.5], [0.05, low], [0.09, low + HIGH * 0.08], [0.2, top, 0.5], [0.34, top + HIGH * 0.08]])
		k.param(tusk, "dissolve", [[0, 0.4], [0.03, 0.0], [0.3, 0.0], [0.5, 1.05]])
		gash(k, "Rip" + str(side), [low + HIGH * 0.12, low.lerp(top, 0.5) + RIGHT * way * 0.05, top] as Array[Vector3], 0.042, 0.08, 0.14, 0.62)
	Marks.star(k, Shapes.material("bone"), "Toss", 1.4, chest(0, 0.05), 0.09, 8.0)
	Marks.splash_out(k, Shapes.material("earth"), "Clods", 22, 0.07, Vector3(0, 0.1, 0) + FRONT * 0.2, Vector3.UP + FRONT * 0.3, Vector2(2.2, 4.6), {"spread": 26.0, "size": Vector2(0.12, 0.3), "seconds": 0.75, "radius": 0.25}, 2)
	bleed(k, 0.12, chest(0, 0.1), Vector3.UP, 12)

## Daeodon: a jaw as long as a man's leg shuts across the whole body, and shuts again until something inside breaks.
static func bone_crusher(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 1.0, 1.1, 0.6)
	var place: Vector3 = chest(0, -0.05)
	for bite: int in 2:
		var at: float = 0.06 + bite * 0.22
		Scars.bite_row(k, "Bite%d_" % bite, place, 0.44, Swarms.ENAMEL, at, at + 0.16, 7, 0.24)
		for corner: int in 4:
			var up: float = 1.0 if corner < 2 else -1.0
			Marks.tusk(k, "Fang%d%d" % [bite, corner], place + RIGHT * (0.34 if corner % 2 == 0 else -0.34) - HIGH * up * 0.1, Vector3.UP * up, 0.32, 0.075, m["light"], at, at + 0.16, 0.4)
		Marks.star(k, Shapes.material("bone" if bite else BLOOD), "Crunch%d" % bite, 1.1 + bite * 0.3, place, at + 0.01, 8.0)
		bleed(k, at + 0.02, place, FRONT + Vector3.UP * 0.3, 11)
	Blows.shards(k, "Bone", Shapes.material("bone")["solid"], 9, 0.29, 0.12, Vector3(0, 0.8, 0), 0.9, 0.1, 57)

## Rhinoceros: one great horn, straight in and up. Nothing it hits stays where it was.
static func horn_toss(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.1, 1.1, 0.6)
	var points: Array[Vector3] = []
	for step: int in 10:
		var t: float = step / 9.0
		points.append(-HIGH * t * 0.85 - RIGHT * (0.2 + 0.55 * t * t) * t)
	var tip: Vector3 = chest(0.14, 0.32)
	for small: int in 2:
		var horn: MeshInstance3D = Marks.limb(k, "Horn" + str(small), points, 0.012, 0.2 - small * 0.05, Swarms.ENAMEL)
		var rest: Vector3 = tip - (RIGHT * 0.5 + HIGH * 0.35) * small
		k.curve(horn, "position", [[0, rest - RIGHT * 0.8 - HIGH * 0.5], [0.06, rest - HIGH * 0.25, 1.6], [0.12, rest], [0.24, rest + HIGH * 0.22, 0.5], [0.5, rest + HIGH * 0.26]])
		k.curve(horn, "scale", [[0, Vector3.ONE * (1.0 - small * 0.45)]])
		k.param(horn, "dissolve", [[0, 0.5], [0.04, 0.0], [0.4, 0.0], [0.62, 1.05]])
	Marks.star(k, Shapes.material("bone"), "Hit", 1.35, chest(0.18, 0.3), 0.1, 9.0)
	Moves.ring(k, m, "Shock", 0.08, 0.08, 0.3, 1.7, 0.34, 0.12)
	Blows.shards(k, "Stone", Shapes.material("rock")["solid"], 9, 0.08, 0.17, Vector3(0, 0.1, 0), 1.2, 0.2, 41)
	bleed(k, 0.1, chest(0.1, 0.2), RIGHT * 0.4 + Vector3.UP)

## Minotaur: both horns go past the ribs on either side and pin them between.
static func bull_horns(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.1, 0.6)
	for side: int in 2:
		var way: float = side * 2.0 - 1.0
		var points: Array[Vector3] = Marks.bow_of(chest(way * 0.12, 0.34), chest(way * 0.72, 0.3), chest(way * 0.42, -0.42), 11)
		var horn: MeshInstance3D = Marks.limb(k, "Horn" + str(side), points, 0.012, 0.13, Swarms.ENAMEL)
		k.curve(horn, "position", [[0, -HIGH * 0.7 + RIGHT * way * 0.25], [0.06, -HIGH * 0.5 + RIGHT * way * 0.2, 1.8], [0.12, Vector3.ZERO], [0.2, HIGH * 0.05], [0.26, Vector3.ZERO], [0.5, HIGH * 0.02]])
		k.param(horn, "dissolve", [[0, 0.6], [0.04, 0.0], [0.5, 0.0], [0.74, 1.05]])
	Marks.star(k, Shapes.material(BLOOD), "Pin", 1.6, chest(0, 0.1), 0.12, 8.0)
	for puff: int in 2:
		var side: float = puff * 2.0 - 1.0
		Forms.puffs(k, Shapes.material("mist"), "Snort" + str(puff), 9, 0.2, 0.55, Vector2(0.18, 0.4), {"radius": 0.05, "offset": chest(side * 0.12, -0.36), "direction": RIGHT * side - Vector3.UP * 0.5, "spread": 16.0, "speed": Vector2(1.0, 2.2), "damping": Vector2(3, 5)}, 0.6)
	bleed(k, 0.13, chest(0, 0.2), FRONT + Vector3.UP * 0.4)

## Unicorn: one straight lance of light with the twist of the horn running up it.
static func spiral_horn(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.1, 1.1, 0.9)
	var tip: Vector3 = chest(0.5, -0.05)
	var root: Vector3 = chest(-0.75, 0.42)
	var horn: MeshInstance3D = Marks.limb(k, "Horn", [tip, tip.lerp(root, 0.5), root] as Array[Vector3], 0.01, 0.085, [Color(0.6, 0.5, 0.3), Color(0.96, 0.88, 0.66), Color(1, 1, 1)])
	k.curve(horn, "position", [[0, (root - tip) * 0.6], [0.06, Vector3.ZERO, 1.8], [0.34, Vector3.ZERO], [0.5, (root - tip) * 0.35]])
	k.param(horn, "dissolve", [[0, 0.0], [0.34, 0.0], [0.56, 1.05]])
	var side: Vector3 = (root - tip).cross(TOWARD).normalized()
	var twist: Array[Vector3] = []
	for step: int in 46:
		var t: float = step / 45.0
		var angle: float = t * TAU * 4.0
		twist.append(tip.lerp(root, t) + (side * cos(angle) + TOWARD * sin(angle)) * (0.05 + t * 0.1))
	Styles.cord(k, "Twist", twist, 0.026, m["light"], 0.06, 0.24, 0.56, {"energy": 1.8})
	Marks.star(k, m, "Pierce", 1.5, chest(0.1, 0.1), 0.07, 8.0)
	k.emit("Motes", 26, 0.1, 0.9, Vector2(0.08, 0.2), k.motes(1, m["light"][1], m["light"][2], 1.8), {"radius": 0.3, "offset": chest(0.2, 0.0), "direction": RIGHT + Vector3.UP * 0.4, "spread": 50.0, "speed": Vector2(0.6, 2.2), "damping": Vector2(1, 2), "burst": 0.6})

## Pachycephalosaurus: a dome of solid bone with a crown of knobs meets the ribs, and the clang goes out in rings.
static func dome_butt(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.0, 0.5)
	var place: Vector3 = chest(-0.14, 0.05)
	var dome: MeshInstance3D = k.add("Dome", ball(0.32), k.shader("crystal", Marks.skin([Color(0.42, 0.27, 0.2), Color(0.86, 0.66, 0.5), Color(1.0, 0.92, 0.78)])))
	k.curve(dome, "position", [[0, place - RIGHT * 0.9 + HIGH * 0.25], [0.06, place, 1.8], [0.1, place - RIGHT * 0.03], [0.36, place - RIGHT * 0.1], [0.54, place - RIGHT * 0.45]])
	k.curve(dome, "scale", [[0, Vector3.ONE], [0.06, Vector3(0.86, 1.16, 0.86)], [0.14, Vector3.ONE]])
	k.param(dome, "dissolve", [[0, 0.3], [0.03, 0.0], [0.38, 0.0], [0.56, 1.05]])
	for index: int in 9:
		var angle: float = PI * 0.5 + (index / 8.0) * PI
		var way: Vector3 = RIGHT * cos(angle) + HIGH * sin(angle)
		Marks.tusk(k, "Knob" + str(index), place + way * 0.36, -(RIGHT * cos(angle) + Vector3.UP * sin(angle)), 0.14, 0.07, m["light"], 0.06, 0.38, 0.0)
	Marks.star(k, Shapes.material("bone"), "Clang", 1.2, chest(0.24, 0.05), 0.06, 10.0)
	for ring: int in 3:
		var node: MeshInstance3D = k.add("Ring" + str(ring), Shapes.tube(circle(0.34, 28), 0.02 - ring * 0.004, 5), k.shader("strand", Shapes.colours(m["light"]).merged({"thick": 0.02, "energy": 1.5, "head": 1.2})))
		var at: float = 0.07 + ring * 0.07
		k.curve(node, "position", [[0, chest(0.14, 0.05)]])
		k.curve(node, "scale", [[0, Styles.HIDDEN], [at, Vector3.ONE * 0.4, 0.5], [at + 0.3, Vector3.ONE * (2.2 + ring * 0.4)]])
		k.param(node, "dissolve", [[0, 0.0], [at + 0.12, 0.0], [at + 0.3, 1.05]])

static func ball(radius: float) -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	return mesh

static func circle(radius: float, steps: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for step: int in steps + 1:
		var angle: float = step * TAU / steps
		points.append((RIGHT * cos(angle) + HIGH * sin(angle)) * radius)
	return points

## Skeletal giant: a horned skull bigger than they are comes out of the dust, jaw open, and goes through them.
static func giant_skull(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material("spirit"), 1.2, 1.2, 0.7)
	Moves.picture(k, m, "Skull", 26, 1.5, [[0, chest(-0.9, 0.35, 0.1)], [0.14, chest(-0.1, 0.12, 0.3), 1.6], [0.4, chest(0.25, 0.1, 0.4)]], [[0, 0.0], [0.04, 1.2], [0.2, 1.1], [0.42, 0.0]], {"recolour": 1.0})
	for side: int in 2:
		var way: float = side * 2.0 - 1.0
		var horn: MeshInstance3D = Marks.limb(k, "Horn" + str(side), Marks.bow_of(RIGHT * way * 0.5 + HIGH * 0.98, RIGHT * way * 0.92 + HIGH * 0.72, RIGHT * way * 0.42 + HIGH * 0.4, 9), 0.012, 0.12, Swarms.ENAMEL)
		k.curve(horn, "position", [[0, chest(-0.9, 0.35, 0.1)], [0.14, chest(-0.1, 0.12, 0.3), 1.6], [0.4, chest(0.25, 0.1, 0.4)]])
		k.param(horn, "dissolve", [[0, 0.7], [0.05, 0.0], [0.2, 0.0], [0.42, 1.05]])
	Marks.star(k, Shapes.material("bone"), "Through", 1.7, chest(0, 0.05), 0.14, 9.0)
	Blows.shards(k, "Bone", Shapes.material("bone")["solid"], 11, 0.14, 0.2, Vector3(0, 0.8, 0), 1.2, 0.15, 71)
	Forms.puffs(k, Shapes.material("spirit"), "Dread", 14, 0.16, 0.8, Vector2(0.3, 0.6), {"radius": 0.3, "offset": Vector3(0, 0.9, 0), "direction": RIGHT + Vector3.UP * 0.4, "spread": 50.0, "speed": Vector2(0.6, 1.8), "damping": Vector2(2, 3)}, 0.4)

# Things with wings

## Hippogriff: it rakes on the way past. The talons open one long line and the hooves behind them kick at the end of it.
static func passing_rake(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 0.9, 1.0, 0.5)
	claws(k, m, "Talon", chest(-0.55, 0.42), RIGHT - HIGH * 0.2, HIGH * 0.12, 3, 1.1, 0.05, 0.6, 0.34)
	bleed(k, 0.08, chest(0, 0.25), RIGHT + Vector3.UP * 0.2)
	for hoof: int in 2:
		var at: float = 0.2 + hoof * 0.07
		Marks.star(k, Shapes.material("bone"), "Hoof%d" % hoof, 1.0, chest(-0.06 + hoof * 0.22, 0.05 - hoof * 0.2), at, 6.0)
	moult(k, m["solid"], 7, 0.08, chest(0.1, 0.4))

## Pteranodon: the long beak goes under them like a net under a fish, and lifts.
static func beak_scoop(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.0, 0.45)
	for half: int in 2:
		var up: float = 1.0 - half * 2.0
		var beak: MeshInstance3D = Marks.limb(k, "Beak" + str(half), [chest(0.62, -0.1), chest(0.05, -0.14 + up * 0.06), chest(-0.7, 0.0 + up * 0.13)] as Array[Vector3], 0.012, 0.11, m["solid"])
		k.curve(beak, "position", [[0, -RIGHT * 1.2 - HIGH * 0.4], [0.07, -HIGH * (0.3 - up * 0.1), 1.6], [0.12, -HIGH * 0.12 - HIGH * up * 0.02], [0.32, HIGH * 0.42, 0.5], [0.5, RIGHT * 0.4 + HIGH * 0.8]])
		k.param(beak, "dissolve", [[0, 0.4], [0.04, 0.0], [0.32, 0.0], [0.5, 1.05]])
	Marks.star(k, Shapes.material("bone"), "Snap", 1.2, chest(0.05, -0.2), 0.12, 6.0)
	for line: int in 5:
		var points: Array[Vector3] = Marks.bow_of(chest(-0.8, -0.3 - line * 0.07), chest(0.1, -0.7 - line * 0.05), chest(0.75, 0.35 + line * 0.12), 12)
		Styles.cord(k, "Air" + str(line), points, 0.022, Shapes.material("wind")["light"], 0.08 + line * 0.02, 0.18, 0.34 + line * 0.02, {"energy": 1.3})
	bleed(k, 0.13, chest(0, -0.1), Vector3.UP + RIGHT * 0.3, 10)

# Things of the water

## Merfolk warrior: the trident arrives inside its own wave, three points with the sea behind them.
static func prong_wave(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var sea: Dictionary = Shapes.material("water")
	Marks.glow(k, sea, 1.1, 1.1, 0.7)
	for prong: int in 3:
		var high: float = (prong - 1.0) * 0.21
		Marks.tusk(k, "Prong" + str(prong), chest(0.12 - absf(high) * 0.4, high), -RIGHT, 0.8, 0.05, m["light"], 0.06, 0.4, 0.0)
		Marks.star(k, sea, "Point" + str(prong), 0.8, chest(0.08, high), 0.06 + prong * 0.02, 5.0)
	for index: int in 7:
		var angle: float = (index / 6.0 - 0.5) * PI * 1.1
		var points: Array[Vector3] = Marks.bow_of(chest(-0.7, 0), chest(0.1, sin(angle) * 0.35), chest(0.55 * cos(angle) + 0.3, sin(angle) * 0.95), 12)
		Styles.cord(k, "Jet" + str(index), points, 0.06, sea["solid"], 0.04 + index % 3 * 0.02, 0.18, 0.36, {"energy": 1.25})
	Marks.splash_out(k, sea, "Drops", 30, 0.08, chest(0.1, 0), RIGHT + Vector3.UP * 0.7, Vector2(1.8, 4.4), {"spread": 48.0, "size": Vector2(0.1, 0.26), "seconds": 0.7})

## Hippocampus: it turns to go, and the tail fluke slaps a sheet of water in their face.
static func fluke_slap(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var sea: Dictionary = Shapes.material("water")
	Marks.glow(k, sea, 1.1, 1.1, 0.7)
	var tail: Node3D = Styles.pivot(k, "Tail")
	tail.position = chest(-0.85, -0.45, 0.2)
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		var fluke: MeshInstance3D = Marks.limb(k, "Fluke" + str(half), [RIGHT * 0.5, RIGHT * 0.72 + HIGH * side * 0.16, RIGHT * 0.98 + HIGH * side * 0.4] as Array[Vector3], 0.17, 0.015, m["solid"], tail)
		k.param(fluke, "dissolve", [[0, 0.3], [0.04, 0.0], [0.3, 0.0], [0.5, 1.05]])
	var stock: MeshInstance3D = Marks.limb(k, "Stock", [Vector3.ZERO - HIGH * 0.25, RIGHT * 0.25, RIGHT * 0.58] as Array[Vector3], 0.15, 0.09, m["solid"], tail)
	k.param(stock, "dissolve", [[0, 0.3], [0.04, 0.0], [0.3, 0.0], [0.5, 1.05]])
	k.curve(tail, "position", [[0, chest(-1.2, 0.5, 0.2)], [0.09, chest(-0.8, -0.05, 0.3), 1.8], [0.2, chest(-0.7, -0.3, 0.3)], [0.5, chest(-1.1, -0.6, 0.2)]])
	Marks.star(k, sea, "Slap", 1.6, chest(0, 0.1), 0.09, 9.0)
	for index: int in 9:
		var angle: float = (index / 8.0 - 0.5) * PI * 1.15
		var points: Array[Vector3] = Marks.bow_of(chest(-0.1, 0.05), chest(cos(angle) * 0.5, sin(angle) * 0.6), chest(cos(angle) * 0.7 + 0.2, sin(angle) * 0.95 - 0.25), 11)
		Styles.cord(k, "Sheet" + str(index), points, 0.05, sea["solid"], 0.09, 0.16, 0.36, {"energy": 1.25})
	Marks.splash_out(k, sea, "Drops", 30, 0.1, chest(0, 0.1), RIGHT + Vector3.UP * 0.8, Vector2(1.6, 4.0), {"spread": 60.0, "size": Vector2(0.1, 0.24), "seconds": 0.7})

## Sedacthy scout: they feed as a school. Mouth after mouth takes its piece, and the water goes red.
static func school_bites(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 0.9, 1.1, 0.5)
	var places: Array[Vector3] = [chest(-0.14, 0.34), chest(0.18, 0.08), chest(-0.08, -0.22), chest(0.12, -0.48)]
	for index: int in 4:
		var at: float = 0.05 + index * 0.1
		Scars.bite_row(k, "Mouth%d_" % index, places[index], 0.15, Swarms.ENAMEL, at, at + 0.12, 5, 0.12)
		Marks.star(k, Shapes.material(BLOOD), "Bite%d" % index, 0.75, places[index], at, 6.0)
		bleed(k, at + 0.01, places[index], RIGHT * (1.0 if index % 2 == 0 else -1.0) + FRONT, 7)
	Forms.puffs(k, Shapes.material(BLOOD), "Cloud", 16, 0.15, 0.9, Vector2(0.25, 0.6), {"radius": 0.3, "offset": Vector3(0, 0.75, 0) + FRONT * 0.2, "spread": 180.0, "speed": Vector2(0.15, 0.5), "turbulence": 0.5, "burst": 0.4}, 0.4)

# Hands, coils and leaves

## Ogre glutton: a hand grabs the middle and the mouth comes down on what sticks out.
static func glutton_bite(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 1.0, 1.1, 0.6)
	for finger: int in 4:
		var y: float = 0.06 - finger * 0.17
		var points: Array[Vector3] = [chest(-0.62, y - 0.02, 0.1), chest(-0.42, y + 0.06, 0.46), chest(-0.05, y + 0.02, 0.5), chest(0.16, y - 0.03, 0.42)]
		var piece: MeshInstance3D = Marks.limb(k, "Finger" + str(finger), points, 0.068, 0.045, m["solid"])
		k.curve(piece, "position", [[0, -RIGHT * 0.5], [0.05 + finger * 0.012, Vector3.ZERO, 1.8], [0.3, Vector3.ZERO], [0.36, RIGHT * 0.03], [0.5, Vector3.ZERO]])
		k.param(piece, "dissolve", [[0, 0.5], [0.05, 0.0], [0.52, 0.0], [0.74, 1.05]])
	Scars.bite_row(k, "Bite", chest(0.02, 0.38), 0.34, Swarms.ENAMEL, 0.16, 0.5, 6, 0.24)
	Marks.star(k, Shapes.material(BLOOD), "Chomp", 1.5, chest(0.02, 0.38), 0.17, 8.0)
	bleed(k, 0.17, chest(0, 0.35), FRONT + Vector3.UP * 0.5, 20)
	Swarms.drip(k, Shapes.material("mucus"), "Drool", chest(0, 0.2), 0.24, 12, 0.24)

## Ogre glutton's feast: it chews with its mouth open, swallows, and the wound closes over a full belly.
static func gorge(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.4, 0.5)
	for beat: int in 3:
		Scars.bite_row(k, "Chew%d_" % beat, chest(0.05, 0.42), 0.26, Swarms.ENAMEL, 0.06 + beat * 0.2, 0.13 + beat * 0.2, 5, 0.16)
		Marks.splash_out(k, Shapes.material("bone"), "Crumb%d" % beat, 7, 0.08 + beat * 0.2, chest(0.05, 0.36), RIGHT * (0.5 if beat % 2 == 0 else -0.5) + FRONT + Vector3.UP * 0.4, Vector2(0.8, 1.8), {}, 2)
	var lump: MeshInstance3D = k.halo("Swallow", 0.26, 0.0, m["light"][1], m["light"][2], 1.6, [[0, 0.0], [0.62, 0.0], [0.68, 1.6], [0.9, 1.3], [1.15, 0.0]], 1.4, 0.0, 0.9)
	k.curve(lump, "position", [[0, chest(0.05, 0.3)], [0.66, chest(0.05, 0.3)], [0.88, chest(0, -0.2)]])
	for ring: int in 2:
		Moves.ring(k, Shapes.material("vitality"), "Full" + str(ring), 0.7, 0.88 + ring * 0.1, 0.35, 0.95, 0.34, 0.07)
	Moves.picture(k, Shapes.material("vitality"), "Heart", 28, 0.4, [[0, chest(0, 0.1)], [0.88, chest(0, 0.1)], [1.5, chest(0, 0.9)]], [[0, 0.0], [0.88, 0.0], [0.95, 1.2], [1.3, 1.0], [1.5, 0.0]], {"recolour": 1.0})

## Arboreal warden: the shield is living wood. Boughs burst from its rim, shove, and leave their leaves behind.
static func bough_shove(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.1, 0.5)
	var bark: Array = [Color(0.2, 0.12, 0.07), Color(0.52, 0.36, 0.22), Color(0.86, 0.68, 0.46)]
	var rim: Array[Vector3] = circle(0.36, 24)
	for lap: int in 3:
		var hoop: MeshInstance3D = k.add("Grain" + str(lap), Shapes.tube(rim, 0.06 if lap == 0 else 0.028, 5), k.shader("strand", Shapes.colours(bark).merged({"thick": 0.05, "energy": 1.1, "head": 1.2})))
		var small: float = 1.0 - lap * 0.34
		k.curve(hoop, "position", [[0, chest(-0.8, 0.05)], [0.07, chest(-0.22, 0.05), 1.8], [0.2, chest(-0.1, 0.05)], [0.45, chest(-0.3, 0.05)]])
		k.curve(hoop, "scale", [[0, Vector3.ONE * small]])
		k.param(hoop, "dissolve", [[0, 0.0], [0.3, 0.0], [0.52, 1.05]])
	for index: int in 7:
		var angle: float = (index / 6.0 - 0.5) * PI * 0.95
		var start: Vector3 = chest(-0.18 + cos(angle) * 0.2, 0.05 + sin(angle) * 0.36)
		var points: Array[Vector3] = Marks.bow_of(start, start + RIGHT * 0.35 + HIGH * sin(angle) * 0.1, start + RIGHT * (0.5 + 0.35 * cos(angle)) + HIGH * sin(angle) * 0.5, 10)
		Styles.cord(k, "Bough" + str(index), points, 0.055, bark, 0.07 + index % 3 * 0.015, 0.12, 0.44, {"energy": 1.0})
	Marks.star(k, Shapes.material("bone"), "Shove", 1.5, chest(0, 0.05), 0.08, 8.0)
	moult(k, m["solid"], 9, 0.12, chest(0.25, 0.2))

## Bugbear prowler: hairy hands come out of the dark on both sides, over the mouth and round the throat.
static func dark_grab(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var night: Dictionary = Shapes.material("shadow")
	Forms.puffs(k, night, "Dark", 22, 0.0, 0.95, Vector2(0.4, 0.85), {"from": "ring", "radius": 0.5, "inner": 0.3, "height": 0.9, "offset": Vector3(0, 0.95, 0), "spread": 40.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(-0.7, -0.3), "burst": 0.7}, 0.7)
	Scars.cold_fingers(k, m, look)
	for eye: int in 2:
		var glint: MeshInstance3D = k.halo("Eye" + str(eye), 0.07, 0.0, Color(1.0, 0.72, 0.1), Color(1, 1, 0.7), 2.2, [[0, 0.0], [0.03, 1.8], [0.4, 1.6], [0.6, 0.0]], 1.2, 0.0, 0.2)
		glint.position = Vector3.UP * 1.75 - FRONT * 0.35 + RIGHT * (eye * 0.2 - 0.1)

## Giant mantis: two forelegs lined with spikes unfold and shut on them like a pair of jackknives.
static func mantis_scythe(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, Shapes.material(BLOOD), 0.9, 1.0, 0.5)
	for arm: int in 2:
		var side: float = arm * 2.0 - 1.0
		var at: float = 0.06 + arm * 0.06
		var elbow: Vector3 = chest(side * 0.8, 0.5, 0.2)
		var points: Array[Vector3] = [chest(-side * 0.2, -0.05 - arm * 0.2), chest(side * 0.12, 0.13 - arm * 0.16), chest(side * 0.5, 0.36), elbow]
		var limb: Array = [Marks.limb(k, "Scythe" + str(arm), points, 0.012, 0.085, m["solid"])]
		for spike: int in 5:
			var place: Vector3 = points[1].lerp(points[2], spike / 4.0)
			limb.append(Marks.limb(k, "Spike%d%d" % [arm, spike], [place, place - HIGH * 0.08 - RIGHT * side * 0.03, place - HIGH * 0.16 - RIGHT * side * 0.07] as Array[Vector3], 0.035, 0.005, Swarms.ENAMEL))
		for part: MeshInstance3D in limb:
			k.curve(part, "position", [[0, RIGHT * side * 0.6 + HIGH * 0.5], [at - 0.03, RIGHT * side * 0.5 + HIGH * 0.4, 2.2], [at + 0.02, Vector3.ZERO], [0.34, RIGHT * side * 0.02], [0.4, -RIGHT * side * 0.05], [0.6, RIGHT * side * 0.5]])
			k.param(part, "dissolve", [[0, 0.6], [at, 0.0], [0.42, 0.0], [0.62, 1.05]])
		gash(k, "Cut" + str(arm), [points[0], points[1], chest(side * 0.34, 0.24 - arm * 0.1)] as Array[Vector3], 0.036, at + 0.02, 0.1, 0.62)
		Marks.star(k, Shapes.material("bone"), "Snip" + str(arm), 1.1, chest(side * 0.05, 0.05 - arm * 0.15), at + 0.02, 6.0)
	bleed(k, 0.1, chest(0, 0), FRONT + Vector3.UP * 0.3, 16)

## Adamantine dragon: claws no armour stops. Sparks run along every cut.
static func dragon_rake(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.1, 1.0, 0.7)
	claws(k, m, "Claw", chest(-0.42, 0.5), RIGHT * 0.8 - HIGH, (RIGHT * 0.8 + HIGH) * 0.13, 4, 0.95, 0.05, 0.62, 0.46)
	var spark: Dictionary = Shapes.material("metal")
	for index: int in 3:
		k.emit("Sparks" + str(index), 12, 0.06 + index * 0.04, 0.4, Vector2(0.2, 0.5), k.motes(3, spark["light"][1], spark["light"][2], 2.2), {"radius": 0.1, "offset": chest(-0.25 + index * 0.25, 0.3 - index * 0.3), "direction": RIGHT * 0.8 - Vector3.UP + FRONT, "spread": 34.0, "speed": Vector2(3.0, 6.5), "damping": Vector2(6, 10), "gravity": Vector3(0, -7, 0), "stretch": 7.0, "spin": false, "burst": 0.6})
	Marks.star(k, Shapes.material("steel"), "Hit", 1.7, chest(0, 0.05), 0.06, 9.0)

## A plated tail comes round low and takes the legs.
static func tail_sweep(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.0, 0.5)
	var swing: Node3D = Styles.pivot(k, "Swing")
	k.curve(swing, "rotation", [[0, Vector3(0, 1.7, 0)], [0.05, Vector3(0, 1.3, 0), 1.8], [0.2, Vector3(0, -1.0, 0), 0.5], [0.34, Vector3(0, -1.3, 0)]])
	var points: Array[Vector3] = []
	for step: int in 13:
		var angle: float = PI * 0.25 - 0.9 + step * 0.14
		points.append(Vector3(sin(angle), 0, cos(angle)) * 0.66 + Vector3.UP * 0.3)
	var tail: MeshInstance3D = Marks.limb(k, "Tail", points, 0.17, 0.03, m["solid"], swing)
	k.param(tail, "dissolve", [[0, 0.5], [0.04, 0.0], [0.24, 0.0], [0.42, 1.05]])
	for index: int in 5:
		var root: Vector3 = points[1 + index * 2]
		var out: Vector3 = Vector3(root.x, 0, root.z).normalized()
		var plate: MeshInstance3D = Marks.limb(k, "Plate" + str(index), [root + Vector3.UP * 0.1, root + Vector3.UP * 0.2 + out * 0.03, root + Vector3.UP * (0.36 - index * 0.03)] as Array[Vector3], 0.07, 0.008, m["light"], swing)
		k.param(plate, "dissolve", [[0, 0.5], [0.04, 0.0], [0.24, 0.0], [0.42, 1.05]])
	Marks.star(k, Shapes.material("bone"), "Trip", 1.5, chest(0, -0.5), 0.1, 8.0)
	Moves.ring(k, m, "Sweep", 0.12, 0.06, 0.5, 1.35, 0.34, 0.14)
	Forms.puffs(k, Shapes.material("sand"), "Dust", 18, 0.09, 0.7, Vector2(0.28, 0.55), {"from": "ring", "radius": 0.6, "inner": 0.4, "offset": Vector3(0, 0.1, 0), "spread": 20.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(0.8, 2.0), "damping": Vector2(2, 4)}, 0.5)

## Snapping flytrap: two lobes fringed with teeth fold shut round them from both sides.
static func trap_shut(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.1, 0.5)
	for lobe: int in 2:
		var side: float = lobe * 2.0 - 1.0
		var hinge: Node3D = Styles.pivot(k, "Lobe" + str(lobe))
		hinge.position = Vector3.UP * 0.35 + FRONT * 0.12
		hinge.rotation.y = PI * 0.25
		var arm: Node3D = Node3D.new()
		arm.name = "Arm"
		hinge.add_child(arm)
		k.curve(arm, "rotation", [[0, Vector3(0, 0, -side * 1.5)], [0.05, Vector3(0, 0, -side * 1.4), 2.4], [0.14, Vector3(0, 0, -side * 0.22)], [0.2, Vector3(0, 0, -side * 0.34)], [0.28, Vector3(0, 0, -side * 0.24)], [0.6, Vector3(0, 0, -side * 0.26)]])
		for leaf: int in 5:
			var fan: float = (leaf - 2.0) * 0.36
			var blade: MeshInstance3D = k.add("Leaf%d%d" % [lobe, leaf], Styles.blade(1.05 - absf(fan) * 0.25, 0.42, -side * 0.0 + 0.5, 0.55), k.shader("crystal", Marks.skin(m["solid"], 0.85 + 0.12 * (leaf % 2))), arm)
			blade.rotation = Vector3(0, side * PI * 0.5 + fan, 0)
			blade.position = Vector3(side * 0.1, 0, fan * 0.35)
			k.param(blade, "dissolve", [[0, 0.5], [0.05, 0.0], [0.62, 0.0], [0.86, 1.05]])
			var tooth: MeshInstance3D = Marks.limb(k, "Tooth%d%d" % [lobe, leaf], [Vector3(side * 0.24, 0.72 - absf(fan) * 0.2, fan * 0.75), Vector3(side * 0.12, 0.86 - absf(fan) * 0.2, fan * 0.75), Vector3(-side * 0.04, 0.9 - absf(fan) * 0.2, fan * 0.75)] as Array[Vector3], 0.045, 0.006, Swarms.ENAMEL, arm)
			k.param(tooth, "dissolve", [[0, 0.5], [0.05, 0.0], [0.62, 0.0], [0.86, 1.05]])
	Marks.star(k, m, "Shut", 1.5, chest(0, 0.1), 0.14, 8.0)
	Swarms.drip(k, Shapes.material("acid"), "Juice", chest(0, -0.1), 0.2, 16, 0.26)

## Hydra: every head gets its turn.
static func hydra_heads(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.1, 0.5)
	for head: int in 5:
		var side: float = -1.0 if head % 2 == 0 else 1.0
		var at: float = 0.03 + head * 0.07
		var place: Vector3 = chest(side * (0.05 + head % 3 * 0.06), 0.4 - head * 0.2)
		var from: Vector3 = chest(side * 1.0, 0.9 - head * 0.3, 0.2)
		var points: Array[Vector3] = Marks.bow_of(place, place + RIGHT * side * 0.4 + HIGH * 0.42, from, 12)
		var neck: MeshInstance3D = Marks.limb(k, "Neck" + str(head), points, 0.045, 0.11, m["solid"])
		k.curve(neck, "position", [[0, RIGHT * side * 0.7], [at, RIGHT * side * 0.5, 2.0], [at + 0.06, Vector3.ZERO], [at + 0.24, Vector3.ZERO], [at + 0.44, RIGHT * side * 0.6]])
		k.param(neck, "dissolve", [[0, 1.05], [at, 0.6], [at + 0.03, 0.0], [at + 0.24, 0.0], [at + 0.44, 1.05]])
		Scars.bite_row(k, "Bite%d_" % head, place, 0.1, Swarms.ENAMEL, at + 0.06, at + 0.26, 3, 0.13)
		Marks.star(k, Shapes.material(BLOOD), "Hit%d" % head, 0.8, place, at + 0.06, 6.0)
		bleed(k, at + 0.07, place, FRONT - RIGHT * side * 0.5, 7)

## Python: three thick patterned coils drop over them and tighten twice.
static func python_squeeze(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.4, 0.35)
	var body: Node3D = Styles.pivot(k, "Body")
	k.curve(body, "scale", [[0, Vector3(1.5, 1, 1.5)], [0.24, Vector3(1.1, 1, 1.1)], [0.36, Vector3(1.12, 1, 1.12), 0.5], [0.44, Vector3(0.84, 1, 0.84)], [0.66, Vector3(0.95, 1, 0.95), 0.5], [0.74, Vector3(0.76, 1, 0.76)], [1.4, Vector3(0.78, 1, 0.78)]])
	var path: Array[Vector3] = Marks.round_body(0.28, 1.12, 0.44, 3.0, 0.6, 66)
	Styles.cord(k, "Python", path, 0.12, m["solid"], 0.0, 0.3, 1.05, {"energy": 0.95}, body)
	for spot: int in 21:
		var place: Vector3 = path[2 + spot * 3]
		var out: Vector3 = Vector3(place.x, 0, place.z).normalized()
		var patch: MeshInstance3D = k.crystal("Patch" + str(spot), 0.07, 0.16, 800 + spot, Marks.skin([Color(0.12, 0.06, 0.03), Color(0.3, 0.16, 0.08), Color(0.62, 0.4, 0.2)]), 6, true)
		k.root.remove_child(patch)
		body.add_child(patch)
		patch.position = place + out * 0.105
		k.curve(patch, "scale", [[0, Styles.HIDDEN], [0.02 + spot * 0.013, Styles.HIDDEN], [0.06 + spot * 0.013, Vector3.ONE], [1.05, Vector3.ONE], [1.2, Styles.HIDDEN]])
	for beat: int in 2:
		var at: float = 0.44 + beat * 0.3
		Marks.star(k, Shapes.material("bone"), "Crush" + str(beat), 1.1 + beat * 0.2, chest(0, 0.1, 0.5), at, 7.0)
		Forms.puffs(k, Shapes.material("mist"), "Breath" + str(beat), 8, at, 0.6, Vector2(0.18, 0.4), {"radius": 0.08, "offset": Vector3(0, 1.4, 0) + FRONT * 0.15, "direction": Vector3.UP * 0.6 + FRONT, "spread": 26.0, "speed": Vector2(0.7, 1.6), "damping": Vector2(2, 4)}, 0.55)

## Dullahan: it holds the new head up by the hair. The head screams once, green in the eyes, and goes on the belt with the others.
static func head_taken(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.3, 1.5, 0.7)
	var low: Vector3 = chest(0.75, -0.75, 0.4)
	var held: Vector3 = chest(0.55, 0.5, 0.4)
	var lift: Array = [[0, low], [0.12, low, 0.5], [0.4, held], [0.95, held + HIGH * 0.04], [1.25, chest(0.12, -0.3, 0.45)]]
	Moves.picture(k, m, "Head", 26, 0.72, lift, [[0, 0.0], [0.08, 1.2], [1.1, 1.1], [1.28, 0.0]], {"recolour": 0.35})
	gash(k, "Sweep", [chest(-0.5, -0.35), chest(0.3, -0.8), chest(1.0, -0.45)] as Array[Vector3], 0.05, 0.0, 0.1, 0.3)
	Marks.star(k, Shapes.material("bone"), "Off", 1.1, low, 0.03, 6.0)
	bleed(k, 0.1, low, Vector3.UP + RIGHT * 0.3, 14)
	for strand: int in 5:
		var side: Vector3 = RIGHT * (strand - 2) * 0.07
		var hair: MeshInstance3D = Marks.limb(k, "Hair" + str(strand), [HIGH * 0.3 + side, HIGH * 0.48 + side * 0.5, HIGH * 0.66] as Array[Vector3], 0.022, 0.01, [Color(0.05, 0.04, 0.05), Color(0.16, 0.13, 0.15), Color(0.4, 0.34, 0.36)])
		k.curve(hair, "position", lift)
		k.param(hair, "dissolve", [[0, 1.05], [0.1, 0.0], [1.05, 0.0], [1.22, 1.05]])
	for ring: int in 3:
		var hoop: MeshInstance3D = k.add("Scream" + str(ring), Shapes.tube(circle(0.4, 28), 0.018, 5), k.shader("strand", Shapes.colours(m["light"]).merged({"thick": 0.02, "energy": 1.6, "head": 1.2})))
		var at: float = 0.48 + ring * 0.12
		k.curve(hoop, "position", [[0, held]])
		k.curve(hoop, "scale", [[0, Styles.HIDDEN], [at, Vector3.ONE * 0.5, 0.5], [at + 0.4, Vector3.ONE * (3.0 + ring * 0.5)]])
		k.param(hoop, "dissolve", [[0, 0.0], [at + 0.15, 0.0], [at + 0.4, 1.05]])
	k.emit("Drip", 14, 0.4, 0.6, Vector2(0.07, 0.16), k.motes(0, Shapes.material(BLOOD)["light"][1], Shapes.material(BLOOD)["light"][2], 1.4), {"radius": 0.06, "offset": held - HIGH * 0.3, "direction": Vector3.DOWN, "spread": 8.0, "speed": Vector2(0.3, 1.0), "gravity": Vector3(0, -6, 0), "burst": 0.2})
