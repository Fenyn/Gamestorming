extends RefCounted
## A monster that will not fall, one that is no longer where the blow lands, and one that comes down slowly.
## Drawn in the plane the viewer sees, like rusts.gd: x is right, y is up, z is toward them.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Elements = preload("res://tools/vfx/spells/hd/elements.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Packs = preload("res://tools/vfx/spells/hd/packs.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const RIGHT: Vector3 = Marks.RIGHT
const HIGH: Vector3 = Marks.HIGH
const FLESH: Array = [Color(0.2, 0.02, 0.03), Color(0.62, 0.07, 0.08), Color(0.95, 0.35, 0.28)]
const TAIL: Array = [Color(0.24, 0.27, 0.42), Color(0.48, 0.54, 0.74), Color(0.72, 0.76, 0.9)]
const FUR: Array = [Color(0.2, 0.06, 0.14), Color(0.44, 0.2, 0.32), Color(0.9, 0.7, 0.74)]
const BRISTLE: Array = [Color(0.16, 0.07, 0.04), Color(0.4, 0.2, 0.12), Color(0.72, 0.46, 0.3)]
const LEAF: Array = [Color(0.12, 0.22, 0.1), Color(0.4, 0.54, 0.2), Color(0.72, 0.82, 0.34)]
const AIR: Array = [Color(0.45, 0.55, 0.5), Color(0.78, 0.88, 0.8), Color(1, 1, 0.96)]

## Ferocity, orcs and the cyclops: the heart stops, then beats twice. The veins fill out to the fists and the tusks set.
static func heart_stands(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.3, 1.5, 0.9)
	var chest: Node3D = Bodies.plane(k, "Chest", Packs.chest(0, 0.08, 0.42))
	var heart: Array = []
	for lobe: Array in [[Vector3(-0.06, 0.05, 0), 0.085, Vector3(0.95, 1, 0.8)], [Vector3(0.065, 0.055, 0), 0.077, Vector3(0.95, 1, 0.8)], [Vector3(0.005, -0.055, 0.01), 0.097, Vector3(0.9, 1.15, 0.75)]]:
		heart.append(Bodies.lump(k, "Lobe%d" % heart.size(), lobe[1], lobe[2], lobe[0], FLESH, chest, 1.0 + heart.size() * 0.12))
	heart.append(Marks.limb(k, "Pipe", [Vector3(0.02, 0.1, 0), Vector3(0.05, 0.2, 0), Vector3(-0.05, 0.25, 0)] as Array[Vector3], 0.045, 0.03, FLESH, chest))
	Bodies.fades(k, heart, 0.03, 1.0)
	k.curve(chest, "scale", [[0, Vector3.ONE * 1.1], [0.2, Vector3.ONE * 0.72], [0.27, Vector3.ONE * 1.4, 0.4], [0.38, Vector3.ONE * 0.88], [0.5, Vector3.ONE * 0.85], [0.56, Vector3.ONE * 1.6, 0.4], [0.72, Vector3.ONE], [1.0, Vector3.ONE * 1.05]])
	# Shoulder and fist, hip and foot, head: out from the heart on both sides.
	var ways: Array = [[Vector2(0.2, 0.24), Vector2(0.42, 0.12), Vector2(0.46, -0.22)], [Vector2(0.14, -0.2), Vector2(0.2, -0.5), Vector2(0.24, -0.8)], [Vector2(0.05, 0.2), Vector2(0.12, 0.34), Vector2(0.09, 0.52)]]
	for side: float in [-1.0, 1.0]:
		for way: int in ways.size():
			var knots: Array[Vector3] = [Packs.chest(0, 0.08, 0.4)]
			for turn: Vector2 in ways[way]:
				var last: Vector3 = knots[-1]
				var next: Vector3 = Packs.chest(turn.x * side, turn.y, 0.4)
				for step: int in range(1, 6):
					knots.append(last.lerp(next, step / 5.0) + (RIGHT * sin(step * 2.6 + way) + HIGH * cos(step * 3.1)) * 0.022)
			Styles.cord(k, "Vein%d%s" % [way, "L" if side < 0 else "R"], knots, 0.028, m["light"], 0.27 + way * 0.02, 0.2, 0.86, {"energy": 1.7})
	for side: float in [-1.0, 1.0]:
		var tusk: MeshInstance3D = Marks.limb(k, "Tusk%s" % ("L" if side < 0 else "R"), [Vector3.ZERO, Vector3(side * 0.05, 0.12, 0.02), Vector3(side * 0.02, 0.26, 0.02)] as Array[Vector3], 0.06, 0.008, Bodies.CREAM, Bodies.plane(k, "Set%s" % ("L" if side < 0 else "R"), Packs.chest(side * 0.1, 0.13, 0.5)))
		Bodies.fades(k, [tusk], 0.5, 1.0)
		k.curve(tusk, "position", [[0, Vector3(0, -0.2, 0)], [0.48, Vector3(0, -0.2, 0)], [0.56, Vector3(0, 0.03, 0), 0.5], [0.64, Vector3.ZERO]])
	# What it bled goes back up instead of down.
	k.emit("Rising", 26, 0.3, 0.8, Vector2(0.07, 0.17), k.motes(0, m["solid"][1], m["light"][2], 1.4), {"from": "ring", "radius": 0.5, "offset": Vector3.UP * 0.08, "direction": Vector3.UP, "spread": 8.0, "speed": Vector2(1.0, 2.2), "burst": 0.5, "scale": Marks.FLYING})
	for beat: int in 2:
		var at: float = 0.25 + beat * 0.29
		Moves.ring(k, m, "Beat%d" % beat, 0.06, at, 0.3, 1.0 + beat * 0.6, 0.3, 0.16)
		Marks.star(k, m, "Thump%d" % beat, 0.8 + beat * 0.45, Packs.chest(0, 0.08, 0.6), at + 0.01, 8.0)

## Ferocity, boar, daeodon and rhinoceros: both forefeet come down, the bristles stand up along its back, and it snorts.
static func bristle_stands(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.3, 1.5, 0.7)
	for foot: int in 2:
		var side: float = foot * 2.0 - 1.0
		var at: float = 0.12 + foot * 0.16
		var stamp: Node3D = Bodies.plane(k, "Foot%d" % foot, Vector3.UP * 0.12 + RIGHT * side * 0.34 + Marks.FRONT * 0.35)
		var ground: Vector3 = stamp.position
		var parts: Array = [Marks.limb(k, "Leg%d" % foot, [Vector3(0, 0.1, 0), Vector3(side * -0.02, 0.3, 0), Vector3(side * -0.05, 0.55, 0)] as Array[Vector3], 0.075, 0.11, m["solid"], stamp)]
		for toe: float in [-1.0, 1.0]:
			parts.append(Marks.limb(k, "Toe%d%d" % [foot, int(toe)], [Vector3(toe * 0.045, 0.14, 0.02), Vector3(toe * 0.055, 0.05, 0.05), Vector3(toe * 0.05, -0.03, 0.09)] as Array[Vector3], 0.062, 0.035, Bodies.CREAM, stamp))
		Bodies.fades(k, parts, maxf(0.02, at - 0.1), at + 0.4)
		k.curve(stamp, "position", [[0, ground + HIGH * 0.55], [maxf(0.001, at - 0.1), ground + HIGH * 0.55], [at, ground, 2.0], [at + 0.06, ground + HIGH * 0.04], [at + 0.1, ground]])
		Forms.puffs(k, Shapes.material("earth"), "Stamp%d" % foot, 10, at, 0.65, Vector2(0.3, 0.62), {"from": "ring", "radius": 0.2, "offset": ground, "spread": 25.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(1.2, 2.8), "damping": Vector2(3, 5), "burst": 0.95}, 0.6)
		Marks.splash_out(k, Shapes.material("earth"), "Clods%d" % foot, 9, at, ground, Vector3.UP + RIGHT * side * 0.4, Vector2(1.8, 3.6), {"spread": 40.0})
	for hair: int in 15:
		var t: float = hair / 14.0
		var angle: float = lerpf(PI * 0.93, PI * 0.07, t)
		var way: Vector3 = Vector3(cos(angle), sin(angle), 0)
		var root: Node3D = Bodies.plane(k, "Root%d" % hair, Packs.chest(way.x * 0.46, 0.02 + way.y * 0.46, 0.2))
		var long: float = 0.3 + 0.14 * sin(hair * 2.3)
		var spine: MeshInstance3D = Marks.limb(k, "Hair%d" % hair, [Vector3.ZERO, way * long * 0.55 + Vector3(0.03, 0, 0), way * long] as Array[Vector3], 0.05, 0.004, BRISTLE, root)
		var up: float = 0.32 + t * 0.14
		k.curve(root, "scale", [[0, Vector3.ONE * 0.02], [up, Vector3.ONE * 0.02], [up + 0.07, Vector3.ONE * 1.3, 0.5], [up + 0.13, Vector3.ONE], [0.74, Vector3.ONE], [0.8, Vector3.ONE * 1.18], [0.9, Vector3.ONE]])
		k.param(spine, "dissolve", [[0, 0.0], [1.05, 0.0], [1.3, 1.05]])
	var steam: Dictionary = {"light": [Color(0.5, 0.48, 0.46), Color(0.86, 0.84, 0.8), Color.WHITE], "solid": [Color(0.5, 0.48, 0.46), Color(0.86, 0.84, 0.8), Color.WHITE], "matter": "mist"}
	for side: float in [-1.0, 1.0]:
		Forms.puffs(k, steam, "Snort%s" % ("L" if side < 0 else "R"), 12, 0.7, 0.55, Vector2(0.16, 0.42), {"radius": 0.04, "offset": Packs.chest(side * 0.09, 0.02, 0.6), "direction": RIGHT * side - HIGH * 0.45, "spread": 10.0, "speed": Vector2(1.8, 3.8), "damping": Vector2(3, 6), "burst": 0.6}, 0.7)

## Wererat, Nimble Dodge: it drops aside under the blow. The steel goes through where it was and takes some fur, and the tail whips after.
static func tail_feint(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 0.9, 0.4)
	var cut: Array[Vector3] = []
	for step: int in 18:
		var t: float = step / 17.0
		cut.append(Packs.chest(0.95 - t * 1.9, 0.42 - t * 0.5 + sin(t * PI) * 0.16, 0.46))
	Styles.cord(k, "Missed", cut, 0.05, AIR, 0.1, 0.12, 0.26, {"energy": 1.6})
	for tuft: int in 9:
		var t: float = 0.3 + tuft * 0.05
		var place: Vector3 = Packs.chest(0.95 - t * 1.9, 0.42 - t * 0.5 + 0.14, 0.48)
		var hair: Node3D = Bodies.plane(k, "Tuft%d" % tuft, place)
		var lean: float = tuft * 1.3
		var strand: MeshInstance3D = Marks.limb(k, "Hair%d" % tuft, [Vector3(-0.07, 0, 0), Vector3(0, 0.03, 0), Vector3(0.09, 0.01, 0)] as Array[Vector3], 0.026, 0.006, FUR, hair)
		Bodies.fades(k, [strand], 0.12 + tuft * 0.008, 0.75)
		k.curve(hair, "position", [[0, place], [0.13, place], [0.3, place + RIGHT * (-0.12 - tuft % 3 * 0.09) + HIGH * (0.1 + tuft % 4 * 0.06), 0.6], [0.95, place + RIGHT * (-0.25 + sin(lean) * 0.2) - HIGH * (0.35 + tuft % 3 * 0.1)]])
		k.curve(strand, "rotation", [[0, Vector3(0, 0, lean)], [0.95, Vector3(0, 0, lean + 4.0 - tuft % 2 * 7.0)]])
	# It ducks the other way: three lines bend round and down.
	for line: int in 3:
		var points: Array[Vector3] = []
		for step: int in 16:
			var t: float = step / 15.0
			points.append(Packs.chest(-0.1 + sin(t * PI * 0.5) * (0.5 + line * 0.1), 0.38 - line * 0.16 - t * t * 0.55, 0.3))
		Styles.cord(k, "Duck%d" % line, points, 0.04 - line * 0.007, FUR, 0.03 + line * 0.02, 0.13, 0.24 + line * 0.03, {"energy": 1.3})
	var whip: Node3D = Bodies.plane(k, "Whip", Packs.chest(0.3, -0.42, 0.4))
	var tail: Array[Vector3] = []
	for step: int in 26:
		var t: float = step / 25.0
		tail.append(Vector3(-0.1 - t * 0.85 + sin(t * 5.0) * 0.06, -0.12 + t * t * 0.75 + sin(t * 6.5) * 0.11, 0))
	var made: Array = [Marks.limb(k, "Tail", tail, 0.075, 0.012, TAIL, whip)]
	for ring: int in 6:
		made.append(Bodies.lump(k, "Band%d" % ring, 0.078 - ring * 0.008, Vector3(0.35, 1, 1), tail[2 + ring * 3], TAIL, whip, 0.75))
	Bodies.fades(k, made, 0.1, 0.62)
	var flat: Basis = whip.basis
	k.curve(whip, "quaternion", [[0, (flat * Basis(Vector3(0, 0, 1), 0.9)).get_rotation_quaternion()], [0.1, (flat * Basis(Vector3(0, 0, 1), 0.9)).get_rotation_quaternion()], [0.28, (flat * Basis(Vector3(0, 0, 1), -0.75)).get_rotation_quaternion(), 0.6], [0.42, (flat * Basis(Vector3(0, 0, 1), -0.2)).get_rotation_quaternion()], [0.6, (flat * Basis(Vector3(0, 0, 1), -0.4)).get_rotation_quaternion()]])
	Forms.puffs(k, m, "Skid", 9, 0.12, 0.55, Vector2(0.24, 0.48), {"radius": 0.12, "offset": Vector3.UP * 0.12 + RIGHT * 0.3, "direction": -RIGHT + Vector3.UP * 0.3, "spread": 22.0, "speed": Vector2(1.0, 2.4), "damping": Vector2(3, 5), "burst": 0.9}, 0.55)

## Leaf leshy, Glide: its leaves open over it like a seed's wing. It rocks from side to side on the air and loses a few on the way.
static func leaf_canopy(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.6, 0.5)
	var top: Node3D = Bodies.plane(k, "Top", Packs.chest(0, 0.95, 0.1))
	var flat: Basis = top.basis * Basis(Vector3.RIGHT, 0.3)
	var rock: Array = []
	var drift: Array = []
	for step: int in 11:
		var t: float = step / 10.0
		var lean: float = sin(t * TAU * 1.25) * 0.24 * (1.0 - t * 0.4)
		rock.append([t * 1.4, (flat * Basis(Vector3(0, 0, 1), lean)).get_rotation_quaternion()])
		drift.append([t * 1.4, Packs.chest(sin(t * TAU * 1.25) * 0.16, 1.02 - t * 0.2, 0.1)])
	k.curve(top, "quaternion", rock)
	k.curve(top, "position", drift)
	for leaf: int in 9:
		var angle: float = leaf * TAU / 9.0
		var arm: Node3D = Bodies.joint("Arm%d" % leaf, top, Vector3(cos(angle) * 0.05, 0, sin(angle) * 0.05))
		var blade: MeshInstance3D = k.add("Leaf%d" % leaf, Styles.blade(0.78, 0.36, 0.7), k.shader("crystal", Marks.skin(LEAF, 0.8 + leaf % 3 * 0.18)), arm)
		var spread: Basis = Basis(Vector3.UP, PI * 0.5 - angle) * Basis(Vector3.RIGHT, 1.85)
		var shut: Basis = Basis(Vector3.UP, PI * 0.5 - angle) * Basis(Vector3.RIGHT, 2.9)
		var open: float = 0.04 + leaf % 3 * 0.02
		k.curve(arm, "quaternion", [[0, shut.get_rotation_quaternion()], [open, shut.get_rotation_quaternion()], [open + 0.14, (Basis(Vector3.UP, PI * 0.5 - angle) * Basis(Vector3.RIGHT, 1.55)).get_rotation_quaternion(), 0.5], [open + 0.24, spread.get_rotation_quaternion()], [1.2, spread.get_rotation_quaternion()], [1.42, shut.get_rotation_quaternion()]])
		Bodies.fades(k, [blade], 0.02, 1.25)
	for stem: int in 2:
		var side: float = stem * 2.0 - 1.0
		var vine: MeshInstance3D = Marks.limb(k, "Stem%d" % stem, [Vector3(0, 0, 0.05), Vector3(side * 0.14, -0.3, 0.1), Vector3(side * 0.2, -0.62, 0.14)] as Array[Vector3], 0.024, 0.018, LEAF, top)
		Bodies.fades(k, [vine], 0.08, 1.25)
	for draught: int in 4:
		var points: Array[Vector3] = []
		for step: int in 20:
			var t: float = step / 19.0
			var turn: float = draught * PI * 0.5 + t * 2.2
			points.append(Vector3(cos(turn), 0, sin(turn)) * (0.42 + t * 0.35) + Vector3.UP * (0.1 + t * 1.65))
		Styles.cord(k, "Draught%d" % draught, points, 0.028, AIR, 0.1 + draught * 0.16, 0.34, 0.42 + draught * 0.16, {"energy": 1.0})
	k.emit("Shed", 9, 0.15, 1.3, Vector2(0.14, 0.26), Elements.leaf(k), {"radius": 0.5, "offset": Vector3.UP * 1.75, "direction": Vector3.DOWN, "spread": 40.0, "speed": Vector2(0.3, 0.8), "gravity": Vector3(0, -0.6, 0), "turn": 220.0, "burst": 0.3, "scale": [[0, 0.4], [0.12, 1.0], [0.85, 1.0], [1, 0.0]]})

const DARK: Array = [Color(0.02, 0.02, 0.05), Color(0.1, 0.08, 0.17), Color(0.36, 0.3, 0.5)]
const SMOKE: Array = [Color(0.24, 0.24, 0.27), Color(0.5, 0.5, 0.54), Color(0.78, 0.78, 0.8)]

## Final Night, on whoever carries a light: two dark fingers pinch the flame out, and it leaves a thread of smoke.
static func flame_pinch(k: Kit, _m: Dictionary, _look: Dictionary) -> void:
	var wick: Vector3 = Packs.chest(0.05, 0.12, 0.5)
	var fire: Dictionary = Shapes.material("fire")
	var flame: Node3D = Bodies.plane(k, "Flame", wick)
	var tongue: MeshInstance3D = Bodies.lump(k, "Tongue", 0.12, Vector3(0.75, 1.7, 0.6), Vector3(0, 0.12, 0), fire["light"], flame, 1.5)
	var core: MeshInstance3D = Bodies.lump(k, "Core", 0.07, Vector3(0.8, 1.6, 0.6), Vector3(0, 0.07, 0.06), [Color(1, 0.8, 0.4), Color(1, 0.95, 0.7), Color.WHITE], flame, 1.6)
	k.curve(flame, "scale", [[0, Vector3.ONE * 0.6], [0.06, Vector3(1.2, 1.35, 1.2)], [0.14, Vector3(0.9, 1.0, 0.9)], [0.2, Vector3(1.1, 0.8, 1.1)], [0.26, Vector3(0.25, 0.3, 0.25)], [0.27, Styles.HIDDEN]])
	Bodies.fades(k, [tongue, core], 0.01, 0.3)
	for side: float in [-1.0, 1.0]:
		var hand: Node3D = Bodies.plane(k, "Hand%s" % ("L" if side < 0 else "R"), wick + RIGHT * side * 0.5)
		var finger: MeshInstance3D = Marks.limb(k, "Finger%s" % ("L" if side < 0 else "R"), [Vector3(side * 0.62, 0.42, -0.1), Vector3(side * 0.42, 0.34, 0), Vector3(side * 0.18, 0.24, 0.05), Vector3(side * 0.02, 0.1, 0.08)] as Array[Vector3], 0.095, 0.03, DARK, hand)
		Bodies.fades(k, [finger], 0.06, 0.5)
		k.curve(hand, "position", [[0, wick + RIGHT * side * 0.6], [0.12, wick + RIGHT * side * 0.34], [0.25, wick, 2.2], [0.42, wick], [0.62, wick + RIGHT * side * 0.45]])
	for thread: int in 2:
		var points: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			points.append(wick + HIGH * (0.1 + t * (0.95 - thread * 0.2)) + RIGHT * sin(t * 7.5 + thread * 2.4) * (0.03 + t * 0.13))
		Styles.cord(k, "Thread%d" % thread, points, 0.034 - thread * 0.01, SMOKE, 0.28 + thread * 0.07, 0.6, 1.05, {"energy": 0.85})
	k.emit("Sparks", 7, 0.25, 0.5, Vector2(0.05, 0.1), k.motes(0, fire["light"][1], fire["light"][2], 1.8), {"radius": 0.03, "offset": wick, "direction": HIGH, "spread": 60.0, "speed": Vector2(0.6, 1.6), "gravity": Vector3(0, -5, 0), "burst": 0.95, "scale": [[0, 1.0], [1, 0.0]]})
