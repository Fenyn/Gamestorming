extends RefCounted
## What mounts, lurkers and water beasts do with the place they are in: a mount that throws its rider, a horse called out of
## mist, ice bent by its dragon, a dive that drags the water along, a spider on its thread, a heap of swamp that wakes, a body
## that turns to wood or stone. Same contract as gusts.gd: everything is round the origin.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Gusts = preload("res://tools/vfx/spells/hd/gusts.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const LEAF: Array = [Color(0.06, 0.2, 0.05), Color(0.26, 0.5, 0.14), Color(0.68, 0.85, 0.36)]
const PLUME: Array = [Color(0.62, 0.52, 0.24), Color(0.93, 0.9, 0.8), Color(1, 1, 0.96)]

# Pieces

static func around(angle: float, far: float, high: float = 0.0) -> Vector3:
	return Vector3(cos(angle) * far, high, sin(angle) * far)

## A flat leaf or feather that is thrown, rocks as it falls and lies on the floor.
static func flutter(k: Kit, label: String, size: Vector2, hue: Array, from: Vector3, top: Vector3, rest: Vector3, at: float, down: float) -> void:
	var blade: MeshInstance3D = k.add(label, Styles.blade(size.y, size.x, 0.35), k.shader("crystal", Marks.skin(hue, 1.0)))
	var way: Array = [[0, from], [at, from, 0.5], [at + 0.14, top]]
	var turn: Array = [[0, Vector3(1.2, at * 40.0, 0)], [at, Vector3(1.2, at * 40.0, 0)]]
	for step: int in 5:
		var t: float = (step + 1) / 5.0
		way.append([lerpf(at + 0.14, down, t), top.lerp(rest, t) + Moves.RIGHT * sin(t * TAU) * 0.13 * (1.0 - t)])
		turn.append([lerpf(at + 0.14, down, t), Vector3(1.57 + sin(t * TAU) * 0.6 * (1.0 - t), at * 40.0 + t * 1.5, 0)])
	k.curve(blade, "position", way)
	k.curve(blade, "rotation", turn)
	k.param(blade, "dissolve", [[0, 1.05], [maxf(0.001, at - 0.02), 1.05], [at, 0.0], [down + 0.1, 0.0], [down + 0.32, 1.05]])

# Mounts

## A mount that wants its rider off: two hard stamps, and what it stands on or is covered with flies off it.
static func buck_off(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	k.pool("Glow", 0.9, p[1], p[1], 0.35, [[0, 0.0], [0.03, 1.0], [0.4, 0.5], [0.8, 0.0]])
	for stamp: int in 2:
		var at: float = 0.01 + stamp * 0.26
		var spot: Vector3 = Moves.RIGHT * (-0.42 if stamp == 0 else 0.4)
		k.mark("Dent%d" % stamp, 0.55, Color(0.05, 0.035, 0.025), p[1], 0.2, [[0, 0.0], [at, 0.0], [at + 0.03, 0.8], [1.0, 0.7], [1.35, 0.0]], [[0, 0.0], [at + 0.03, 0.3], [0.7, 0.0]], {"cover": 0.7, "grain": 1.1, "radial": 1.0}).position += spot
		Moves.ring(k, m, "Thud%d" % stamp, 0.05, at, 0.12, 0.8, 0.26, 0.12)
		(k.root.get_node("Thud%d" % stamp) as Node3D).position += spot
		Forms.puffs(k, m, "Dust%d" % stamp, 15, at, 0.75, Vector2(0.26, 0.6), {"from": "ring", "radius": 0.28, "inner": 0.1, "offset": spot + Vector3.UP * 0.1, "direction": Vector3.UP, "spread": 60.0, "speed": Vector2(0.4, 1.3), "radial": Vector2(0.6, 1.5), "damping": Vector2(1, 3), "burst": 0.85}, 0.55)
		k.emit("Clods%d" % stamp, 13, at, 0.6, Vector2(0.09, 0.22), k.motes(int(m.get("mote", 0)), m["solid"][1], m["solid"][2], 1.0), {"radius": 0.2, "offset": spot + Vector3.UP * 0.1, "direction": Vector3.UP, "spread": 42.0, "speed": Vector2(2.2, 4.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})

## Pegasus: it kneels and its wing is the stair. White feathers with gold tips come loose under the foot of the one who climbs.
static func wing_stair(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	k.pool("Glow", 1.1, p[1], p[2], 0.5, [[0, 0.0], [0.2, 1.0], [0.8, 0.6], [1.5, 0.0]])
	for tread: int in 4:
		var at: float = 0.12 + tread * 0.15
		var place: Vector3 = Marks.spot(-0.85 + tread * 0.24, 0.12 + tread * 0.25, 0.45 - tread * 0.09)
		Moves.ring(k, m, "Tread%d" % tread, 0.02, at, 0.06, 0.26, 0.5, 0.07)
		(k.root.get_node("Tread%d" % tread) as Node3D).position += place
		k.halo("Shine%d" % tread, 0.24, place.y, p[1], p[2], 1.0, [[0, 0.0], [at, 0.0], [at + 0.05, 1.0], [at + 0.45, 0.0]]).position = place
		for side: int in 2:
			var out: Vector3 = Marks.spot(-0.95 + tread * 0.3 + side * 0.16, 0.0, 0.75 - tread * 0.16 - side * 0.3) + Vector3.UP * 0.04
			flutter(k, "Plume%d%d" % [tread, side], Vector2(0.075, 0.24), PLUME if side else [Color(0.4, 0.32, 0.12), Color(0.74, 0.62, 0.3), Color(0.92, 0.84, 0.55)], place, place + Vector3(0.05 - side * 0.2, 0.3 + side * 0.12, 0.05), out, at + 0.04 + side * 0.03, 1.15 + tread * 0.1 + side * 0.06)
	k.emit("Down", 18, 0.15, 1.1, Vector2(0.05, 0.13), k.motes(0, PLUME[1], PLUME[2], 1.1), {"radius": 0.5, "offset": Marks.spot(-0.4, 0.6, 0.2), "direction": Vector3.UP, "spread": 70.0, "speed": Vector2(0.3, 0.9), "gravity": Vector3(0, -0.9, 0), "turbulence": 0.8, "burst": 0.3})

## Graveknight: the ground goes cold and black, hoofs beat closer without a horse, then grave mist stands up in its shape.
static func grave_steed(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	k.mark("Grave", 1.5, Color(0.015, 0.02, 0.04), p[1], 1.0, [[0, 0.0], [0.2, 0.9], [1.3, 0.85], [1.8, 0.0]], [[0, 0.0], [0.35, 0.8], [1.2, 0.3], [1.6, 0.0]], {"cover": 0.9, "grain": 0.8, "radial": 0.7})
	k.light("Lamp", p[1], 3.0, Vector3(0, 1.0, 0.3), [[0, 0.0], [0.45, 0.9], [1.2, 0.5], [1.75, 0.0]])
	for beat: int in 8:
		var at: float = 0.03 + beat * 0.066
		var spot: Vector3 = around(2.4 + beat * 0.72, 1.45 - beat * 0.15)
		Gusts.hoof(k, "Hoof%d" % beat, spot, at, p)
		Moves.ring(k, m, "Clip%d" % beat, 0.04, at, 0.08, 0.36, 0.22, 0.09)
		(k.root.get_node("Clip%d" % beat) as Node3D).position += spot
	for wisp: int in 7:
		var angle: float = wisp * TAU / 7.0
		var points: Array[Vector3] = []
		for step: int in 17:
			var t: float = step / 16.0
			points.append(around(angle + t * 2.2, 1.0 - 0.62 * t + 0.12 * sin(t * 7.0), 0.05 + t * (1.35 + wisp % 3 * 0.22)))
		Styles.cord(k, "Wisp%d" % wisp, points, 0.045, p, 0.42 + wisp * 0.035, 0.34, 1.1 + wisp * 0.04, {"energy": 1.3})
	Forms.puffs(k, m, "Mist", 34, 0.36, 1.1, Vector2(0.5, 1.05), {"from": "ring", "radius": 0.95, "inner": 0.1, "height": 0.2, "offset": Vector3(0, 0.25, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(0.8, 2.1), "damping": Vector2(1, 2), "burst": 0.4}, 0.6)
	k.emit("Soil", 18, 0.4, 0.7, Vector2(0.08, 0.18), k.motes(0, Color(0.12, 0.11, 0.14), Color(0.34, 0.33, 0.4), 1.0), {"from": "ring", "radius": 0.9, "inner": 0.3, "offset": Vector3(0, 0.08, 0), "spread": 25.0, "speed": Vector2(1.8, 3.4), "gravity": Vector3(0, -9, 0)})

# Ice and water

## White dragon: a cube of ice two squares wide goes soft under its breath and sets again in the shape it wants. Edges run
## round it, blocks push up at the corners, and the top turns slick.
static func ice_shaped(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	k.pool("Glow", 1.9, p[1], p[2], 0.8, [[0, 0.0], [0.15, 1.0], [0.7, 0.6], [1.6, 0.0]])
	k.light("Lamp", p[1], 3.6, Vector3(0, 0.9, 0), [[0, 0.0], [0.2, 1.0], [1.0, 0.5], [1.7, 0.0]])
	k.mark("Slick", 1.45, m["solid"][1], p[2], 0.8, [[0, 0.0], [0.3, 0.7], [1.4, 0.6], [1.8, 0.0]], [[0, 0.0], [0.3, 1.0], [1.2, 0.0]], {"cover": 0.6, "grain": 0.25, "radial": 0.2})
	for side: int in 4:
		var a: Vector3 = around(PI * 0.25 + side * PI * 0.5, 1.4, 0.06)
		var b: Vector3 = around(PI * 0.75 + side * PI * 0.5, 1.4, 0.06)
		Styles.cord(k, "Edge%d" % side, [a, a.lerp(b, 0.3) + a * 0.03, a.lerp(b, 0.65) - a * 0.03, b] as Array[Vector3], 0.05, p, 0.02 + side * 0.07, 0.13, 1.3, {"energy": 1.6})
	for block: int in 12:
		var out: Vector3 = [Vector3(-0.9, 0, -0.9), Vector3(0.9, 0, -0.9), Vector3(0.9, 0, 0.9), Vector3(-0.9, 0, 0.9)][block % 4]
		var along: Vector3 = Vector3(out.z, 0, -out.x) * ([0.0, 0.62, -0.5][block / 4])
		var high: float = [0.95, 0.52, 0.4][block / 4] * (0.9 + block % 3 * 0.12)
		var at: float = 0.28 + block % 4 * 0.05 + block / 4 * 0.06
		var ice: MeshInstance3D = k.crystal("Block%d" % block, high, 0.2 - block / 4 * 0.03, 710 + block * 7, {"dark": m["solid"][0], "mid": m["solid"][1], "bright": m["solid"][2], "vein": 0.15, "rim": 0.4}, 5)
		ice.position = out + along
		ice.rotation = Vector3(-out.z * 0.2, block, out.x * 0.2)
		k.curve(ice, "scale", [[0, Styles.HIDDEN], [at, Vector3(0.8, 0.02, 0.8), 0.5], [at + 0.13, Vector3(0.9, 1.18, 0.9)], [at + 0.22, Vector3(1.05, 0.95, 1.05)], [at + 0.3, Vector3.ONE]])
		k.param(ice, "dissolve", [[0, 0.0], [1.2 + block % 4 * 0.05, 0.0], [1.6 + block % 4 * 0.05, 1.05]])
	Forms.puffs(k, Shapes.material("mist"), "Cold", 26, 0.05, 1.2, Vector2(0.4, 0.9), {"from": "ring", "radius": 1.2, "inner": 0.3, "offset": Vector3(0, 0.15, 0), "direction": Vector3.UP, "spread": 50.0, "speed": Vector2(0.2, 0.8), "damping": Vector2(1, 2), "burst": 0.5}, 0.4)
	k.emit("Chips", 34, 0.3, 0.7, Vector2(0.07, 0.18), k.motes(2, p[1], p[2], 1.5), {"from": "ring", "radius": 1.25, "inner": 0.9, "offset": Vector3(0, 0.15, 0), "spread": 40.0, "speed": Vector2(1.6, 3.6), "gravity": Vector3(0, -9, 0), "burst": 0.7})

## Brine shark: it goes down like a screw. The water turns after it, the hole in the middle shuts, and one last column jumps up.
static func undertow(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	k.pool("Glow", 1.5, p[1], p[2], 0.6, [[0, 0.0], [0.15, 1.0], [0.8, 0.6], [1.5, 0.0]])
	k.mark("Deep", 1.0, Color(0.01, 0.05, 0.08), p[1], 0.7, [[0, 0.0], [0.25, 0.9], [0.75, 0.95], [1.05, 0.0]], [[0, 0.0], [0.4, 0.6], [1.0, 0.0]], {"cover": 0.95, "grain": 0.2, "radial": 0.0})
	var turn: Node3D = Styles.pivot(k, "Turn")
	k.curve(turn, "rotation", [[0, Vector3.ZERO], [0.95, Vector3(0, -8.5, 0), 1.5], [1.4, Vector3(0, -10.0, 0)]])
	k.curve(turn, "scale", [[0, Vector3(0.6, 1, 0.6)], [0.25, Vector3(1.1, 1, 1.1)], [0.7, Vector3.ONE], [0.98, Vector3(0.16, 1, 0.16)]])
	for arm: int in 6:
		var points: Array[Vector3] = []
		for step: int in 20:
			var t: float = step / 19.0
			points.append(around(arm * TAU / 6.0 + t * 2.6, lerpf(1.45, 0.22, t), 0.16 - t * 0.1 + arm % 2 * 0.05))
		Styles.cord(k, "Arm%d" % arm, points, 0.05 - arm % 2 * 0.018, m["solid"], arm * 0.03, 0.26, 0.98, {"energy": 0.85}, turn)
	k.emit("Foam", 40, 0.05, 0.8, Vector2(0.09, 0.24), k.motes(0, p[1], p[2], 1.3), {"from": "ring", "radius": 1.35, "inner": 1.0, "offset": Vector3(0, 0.16, 0), "spread": 12.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(-1.9, -1.1), "burst": 0.3}, turn)
	k.emit("Jump", 34, 1.0, 0.7, Vector2(0.1, 0.27), k.motes(0, p[1], p[2], 1.4), {"radius": 0.12, "offset": Vector3(0, 0.1, 0), "direction": Vector3.UP, "spread": 13.0, "speed": Vector2(2.4, 5.2), "gravity": Vector3(0, -9.5, 0), "burst": 0.85})
	for ring: int in 3:
		Moves.ring(k, m, "Shut%d" % ring, 0.05, 1.02 + ring * 0.12, 0.15, 1.2 + ring * 0.15, 0.45, 0.11)

# Lurkers

## Hunting spider: one thread, straight up into the dark. It is let out, hums under the weight, is cut and blows away.
static func web_line(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var sway: Node3D = Styles.pivot(k, "Sway")
	sway.position.y = 5.0
	k.curve(sway, "rotation", [[0, Vector3(0, 0, 0.03)], [0.2, Vector3(0.012, 0, -0.022)], [0.4, Vector3(-0.008, 0, 0.014)], [0.6, Vector3.ZERO], [0.95, Vector3.ZERO], [1.6, Vector3(0.14, 0, 0.2), 0.7]])
	for strand: int in 2:
		var points: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			points.append(Vector3(sin(t * 19.0 + strand * PI) * 0.014, -t * 4.25, cos(t * 19.0 + strand * PI) * 0.014))
		Styles.cord(k, "Thread%d" % strand, points, 0.024, m["solid"], 0.0, 0.2, 1.25, {"energy": 1.3}, sway)
	for bead: int in 9:
		var drop: MeshInstance3D = Bodies.lump(k, "Bead%d" % bead, 0.032 + bead % 3 * 0.008, Vector3(1, 1.4, 1), Vector3(0, -0.5 - bead * 0.42, 0), [m["light"][1], m["light"][2], Color.WHITE], sway, 1.2)
		var at: float = 0.16 + bead * 0.02
		k.curve(drop, "position", [[0, drop.position + Vector3.UP * 0.3], [at, drop.position + Vector3.UP * 0.3], [at + 0.3, drop.position], [1.2, drop.position - Vector3.UP * 0.18]])
		Bodies.fades(k, [drop], at, 1.05)
	k.emit("Floss", 14, 0.95, 0.9, Vector2(0.25, 0.6), k.motes(3, m["light"][1], m["light"][2], 1.2), {"radius": 0.2, "offset": Vector3(0, 1.2, 0), "direction": Vector3.UP, "spread": 80.0, "speed": Vector2(0.4, 1.1), "stretch": 14.0, "spin": false, "turbulence": 0.8})

## Shambler: what looked like a heap of swamp heaves up. Wet soil and rotten leaves slide off it, roots tear out of the floor.
static func heap_wakes(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	k.mark("Mud", 1.25, Color(0.05, 0.045, 0.025), m["solid"][1], 0.3, [[0, 0.0], [0.08, 0.9], [1.2, 0.8], [1.7, 0.0]], [[0, 0.0], [0.1, 0.4], [0.8, 0.0]], {"cover": 0.9, "grain": 1.0, "radial": 0.4})
	for root: int in 7:
		var angle: float = root * TAU / 7.0 + 0.3
		var at: float = 0.03 + root * 3 % 7 * 0.035
		var points: Array[Vector3] = [Vector3(0, -0.15, 0), Vector3(0.02, 0.2, 0.06), Vector3(0, 0.42, 0.2), Vector3(0, 0.44, 0.42), Vector3(0, 0.22, 0.6)]
		var limb: MeshInstance3D = Marks.limb(k, "Root%d" % root, points, 0.085, 0.02, [Color(0.13, 0.08, 0.05), Color(0.4, 0.26, 0.16), Color(0.66, 0.48, 0.3)])
		limb.position = around(angle, 0.62)
		limb.rotation.y = PI * 0.5 - angle
		k.curve(limb, "scale", [[0, Vector3(0.6, 0.02, 0.4)], [at, Vector3(0.6, 0.02, 0.4), 0.5], [at + 0.13, Vector3(1, 1.25, 0.9)], [at + 0.26, Vector3.ONE], [0.8, Vector3(1, 0.9, 1.05)], [1.25, Vector3(1, 0.1, 1)]])
		k.param(limb, "dissolve", [[0, 1.05], [maxf(0.001, at - 0.01), 1.05], [at, 0.0], [1.0, 0.0], [1.3, 1.05]])
	for leaf: int in 9:
		var way: float = leaf * 2.4
		flutter(k, "Leaf%d" % leaf, Vector2(0.2, 0.32), m["solid"] if leaf % 3 else [Color(0.2, 0.1, 0.05), Color(0.5, 0.3, 0.14), Color(0.75, 0.55, 0.3)], around(way, 0.35, 0.4), around(way, 0.8, 1.35 + leaf % 3 * 0.28), around(way, 1.15 + leaf % 2 * 0.3, 0.04), 0.05 + leaf % 4 * 0.03, 1.1 + leaf * 0.045)
	k.emit("Soil", 36, 0.03, 0.75, Vector2(0.1, 0.25), k.motes(0, Color(0.16, 0.11, 0.07), Color(0.4, 0.3, 0.18), 1.0), {"from": "ring", "radius": 0.7, "inner": 0.2, "offset": Vector3(0, 0.25, 0), "spread": 42.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -10, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Drip", 18, 0.3, 0.6, Vector2(0.06, 0.14), k.motes(0, m["solid"][1], m["light"][2], 1.1), {"radius": 0.6, "offset": Vector3(0, 1.1, 0), "direction": Vector3.DOWN, "spread": 20.0, "speed": Vector2(0.2, 0.8), "gravity": Vector3(0, -8, 0), "burst": 0.2})
	Forms.puffs(k, m, "Rot", 14, 0.05, 1.0, Vector2(0.4, 0.8), {"from": "ring", "radius": 0.6, "inner": 0.2, "offset": Vector3(0, 0.3, 0), "direction": Vector3.UP, "spread": 40.0, "speed": Vector2(0.4, 1.2), "damping": Vector2(1, 3), "burst": 0.6}, 0.4)

## Dryad: strips of bark climb round her from the roots up and close, then the crown lets a few leaves go and is still.
static func bark_closes(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	k.pool("Glow", 0.95, p[1], p[2], 0.45, [[0, 0.0], [0.3, 1.0], [0.9, 0.7], [1.5, 0.0]])
	for root: int in 6:
		var angle: float = root * TAU / 6.0 + 0.2
		var points: Array[Vector3] = []
		for step: int in 9:
			var t: float = step / 8.0
			points.append(around(angle + sin(t * 6.0 + root) * 0.16, 0.15 + t * 0.85, 0.05))
		Styles.cord(k, "Root%d" % root, points, 0.07, m["solid"], root * 0.02, 0.3, 1.2, {"energy": 0.9})
	for strip: int in 5:
		var points: Array[Vector3] = Marks.round_body(0.05, 1.45, 0.36, 0.7, strip * TAU / 5.0, 24)
		Styles.cord(k, "Bark%d" % strip, points, 0.1, m["solid"], 0.12 + strip * 0.05, 0.42, 1.05 + strip * 0.03, {"energy": 0.9})
	for leaf: int in 8:
		var way: float = leaf * 2.4 + 0.5
		flutter(k, "Leaf%d" % leaf, Vector2(0.15, 0.27), LEAF if leaf % 3 else [Color(0.4, 0.14, 0.04), Color(0.8, 0.42, 0.14), Color(1, 0.75, 0.36)], around(way, 0.3, 1.6), around(way, 0.6, 1.85 + leaf % 2 * 0.15), around(way, 0.75 + leaf % 3 * 0.16, 0.04), 0.5 + leaf * 0.03, 1.32 + leaf * 0.03)
	k.emit("Sap", 16, 0.2, 0.9, Vector2(0.05, 0.12), k.motes(0, p[1], p[2], 1.8, 0.4), {"from": "ring", "radius": 0.45, "inner": 0.3, "height": 0.2, "offset": Vector3(0, 0.2, 0), "direction": Vector3.UP, "spread": 8.0, "speed": Vector2(0.8, 1.6), "burst": 0.2})

## Poracha: the cat goes flat and square into the thing it sits on. Dust slides off the edges, a last twitch, then nothing.
static func stone_closes(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	k.pool("Glow", 0.8, m["light"][1], m["light"][1], 0.3, [[0, 0.0], [0.3, 1.0], [0.8, 0.5], [1.3, 0.0]])
	k.mark("Footing", 0.95, Color(0.04, 0.035, 0.03), m["light"][1], 0.15, [[0, 0.0], [0.3, 0.0], [0.5, 0.7], [1.1, 0.6], [1.5, 0.0]], [[0, 0.0], [0.5, 0.2], [0.9, 0.0]], {"cover": 0.7, "grain": 0.9, "radial": 0.2})
	for grit: int in 10:
		var angle: float = grit * 2.4
		var chip: MeshInstance3D = Gusts.stone(k, "Chip%d" % grit, Vector2(0.1 + grit % 3 * 0.03, 0.1), 820 + grit * 7, m["solid"], 0.8 + grit % 3 * 0.15)
		var at: float = 0.2 + grit * 0.04
		var edge: Vector3 = around(angle, 0.58, 0.7 - grit % 3 * 0.2)
		k.curve(chip, "position", [[0, edge], [at, edge, 1.8], [at + 0.24, around(angle, 0.72, 0.05)], [at + 0.32, around(angle, 0.8, 0.12), 0.6], [at + 0.4, around(angle, 0.86, 0.04)]])
		k.curve(chip, "rotation", [[at, Vector3(grit, 0, 0)], [at + 0.4, Vector3(grit + 4.0, 1, 2)]])
		Bodies.fades(k, [chip], at, 1.15)
	Forms.puffs(k, m, "Settle", 16, 0.45, 0.9, Vector2(0.24, 0.55), {"from": "ring", "radius": 0.6, "inner": 0.45, "offset": Vector3(0, 0.1, 0), "direction": Vector3.UP, "spread": 60.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(0.4, 1.0), "damping": Vector2(1, 3), "burst": 0.8}, 0.5)
