extends RefCounted
## What the poltergeist's things do when they land, what the pixie does to an arrow, and what the cacodaemon eats and leaves in the blood.
## Drawn in the plane the viewer sees, like maws.gd: x is right, y is up and z comes toward the viewer.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Packs = preload("res://tools/vfx/spells/hd/packs.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const Haunts = preload("res://tools/vfx/spells/hd/haunts.gd")
const RIGHT: Vector3 = Moves.RIGHT
const FRONT: Vector3 = Marks.FRONT
const HIGH: Vector3 = Marks.HIGH
const BUTTERFLY: int = 42

## Broken pieces leave a place and bounce once on the floor.
static func scatter(k: Kit, label: String, count: int, at: float, from: Vector3, hue: Array, size: Vector3, seed_value: int) -> void:
	for index: int in count:
		var spin: float = seed_value + index * 2.4
		var out: Vector3 = Vector3(cos(spin), 0, sin(spin)) * (0.45 + index % 3 * 0.2)
		var rest: Vector3 = from * Vector3(1, 0, 1) + out + Vector3.UP * 0.05
		var piece: MeshInstance3D = Haunts.box(k, "%s%d" % [label, index], size * (0.75 + index % 3 * 0.25), Vector3.ZERO, hue, null, 0.9 + index % 2 * 0.2)
		k.curve(piece, "position", [[0, from], [at, from, 0.6], [at + 0.16, from + out * 0.5 + Vector3.UP * (0.25 + index % 2 * 0.2)], [at + 0.42, rest, 1.9], [at + 0.5, rest + out * 0.12 + Vector3.UP * 0.12], [at + 0.57, rest + out * 0.2]])
		k.curve(piece, "rotation", [[at, Vector3(spin, 0, 0)], [at + 0.57, Vector3(spin + 7.0, index, 6.0)]])
		Bodies.fades(k, [piece], at, 0.95)

## Poltergeist's storm arriving. Its own body throws the chair, the jug and the knife, so this shows only what they do: the jug
## bursts, the knife opens a cut, and the chair goes to pieces.
static func crockery_storm(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.1, 1.2, 0.6)
	var jug: Vector3 = Packs.chest(-0.16, 0.2, 0.42)
	var cut: Vector3 = Packs.chest(0.12, -0.1, 0.42)
	var seat: Vector3 = Packs.chest(-0.02, -0.02, 0.42)
	scatter(k, "Shard", 10, 0.05, jug, Haunts.TIN, Vector3(0.15, 0.035, 0.11), 60)
	k.emit("Spilt", 16, 0.05, 0.6, Vector2(0.07, 0.17), k.motes(0, Haunts.LOST[1], Haunts.DREAM[2], 1.4), {"radius": 0.1, "offset": jug, "direction": Vector3.UP + FRONT * 0.4, "spread": 60.0, "speed": Vector2(1.4, 3.4), "gravity": Vector3(0, -9, 0), "burst": 0.9, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})
	Packs.gash(k, "Cut", [cut + HIGH * 0.17 - RIGHT * 0.13, cut, cut - HIGH * 0.18 + RIGHT * 0.1] as Array[Vector3], 0.045, 0.15, 0.06, 0.9)
	Packs.bleed(k, 0.15, cut, RIGHT + Vector3.UP * 0.3, 12)
	scatter(k, "Leg", 4, 0.26, seat, Haunts.WOOD, Vector3(0.07, 0.42, 0.07), 71)
	scatter(k, "Slat", 3, 0.26, seat, Haunts.WOOD, Vector3(0.34, 0.09, 0.05), 83)
	for blow: Array in [["Jug", jug, 0.05, 1.2], ["Knife", cut, 0.15, 0.9], ["Chair", seat, 0.26, 1.6]]:
		Marks.star(k, m, blow[0] + "Star", blow[3], (blow[1] as Vector3) + FRONT * 0.15, blow[2], 8.0)

## Poltergeist's answer to whoever comes near. What it threw breaks on them, and three cold fingers of its will come after it.
static func chair_smash(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.1, 1.2, 0.6)
	var goal: Vector3 = Packs.chest(0, 0.18, 0.45)
	scatter(k, "Leg", 5, 0.06, goal, Haunts.WOOD, Vector3(0.075, 0.5, 0.075), 71)
	scatter(k, "Slat", 4, 0.06, goal, Haunts.WOOD, Vector3(0.42, 0.11, 0.05), 83)
	Marks.star(k, Shapes.material("bone"), "Crash", 1.9, goal + FRONT * 0.2, 0.06, 9.0)
	k.emit("Chips", 24, 0.06, 0.6, Vector2(0.1, 0.26), k.motes(2, Haunts.WOOD[1], Haunts.WOOD[2], 1.1), {"radius": 0.15, "offset": goal, "direction": RIGHT + Vector3.UP * 0.6, "spread": 70.0, "speed": Vector2(2.0, 5.2), "gravity": Vector3(0, -10, 0), "burst": 0.9, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	for finger: int in 3:
		var y: float = 0.2 - finger * 0.16
		Styles.cord(k, "Grip%d" % finger, [Packs.chest(-0.95, 0.5 + y, 0.3), Packs.chest(-0.5, 0.44 + y * 0.8, 0.35), Packs.chest(0.1, 0.18 + y * 0.6, 0.42), Packs.chest(0.34, -0.05 + y * 0.7, 0.4)] as Array[Vector3], 0.05, m["solid"], finger * 0.015, 0.14, 0.34, {"energy": 1.2})
	Packs.bleed(k, 0.07, goal, RIGHT + Vector3.UP * 0.4, 7)

# The pixie's arrow

static func arrow(k: Kit, label: String, parent: Node3D) -> Array:
	var made: Array = [Marks.limb(k, label + "Shaft", [Vector3(-0.5, 0, 0), Vector3(0, 0, 0), Vector3(0.45, 0, 0)] as Array[Vector3], 0.024, 0.024, Haunts.REED, parent), Marks.limb(k, label + "Point", [Vector3(0.42, 0, 0), Vector3(0.5, 0, 0), Vector3(0.68, 0, 0)] as Array[Vector3], 0.075, 0.004, Haunts.TIN, parent)]
	var plume: Array = [Color(0.24, 0.1, 0.3), Color(0.62, 0.38, 0.72), Color(0.95, 0.8, 1)]
	for side: int in 2:
		var y: float = side * 2.0 - 1.0
		for feather: int in 3:
			made.append(Marks.limb(k, "%sVane%d%d" % [label, side, feather], [Vector3(-0.3 - feather * 0.07, 0, 0.01), Vector3(-0.38 - feather * 0.07, y * 0.09, 0.01), Vector3(-0.47 - feather * 0.07, y * 0.12, 0.01)] as Array[Vector3], 0.03, 0.008, plume, parent))
	return made

## Pixie: it holds the arrow up level and shakes its own wings over it. The dust runs down the shaft to the point and stays.
static func pixie_sprinkle(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.6, 0.7)
	var shaft: Node3D = Bodies.plane(k, "Arrow", Packs.chest(0, 0.0, 0.5))
	var tilt: Basis = shaft.basis * Basis(Vector3(0, 0, 1), 0.16)
	shaft.basis = tilt
	k.curve(shaft, "scale", [[0, Vector3.ONE * 0.4], [0.1, Vector3.ONE * 1.12], [0.16, Vector3.ONE], [0.86, Vector3.ONE], [0.92, Vector3.ONE * 1.15], [1.02, Vector3.ONE]])
	Bodies.fades(k, arrow(k, "Arrow", shaft), 0.04, 1.25)
	var back: Node3D = Bodies.plane(k, "Back", Packs.chest(-0.05, 0.42, 0.1))
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		var wing: Node3D = Bodies.joint("Wing%d" % half, back, Vector3(side * 0.03, 0, 0))
		var parts: Array = []
		for lobe: Array in [[Vector3(side * 0.34, 0.2, 0), Vector3(0.38, 0.15, 0.03), side * 0.55], [Vector3(side * 0.27, -0.04, -0.02), Vector3(0.28, 0.11, 0.03), side * -0.25]]:
			var pane: MeshInstance3D = Bodies.lump(k, "Pane%d%d" % [half, parts.size()], 1.0, lobe[1], lobe[0], [Color(0.3, 0.14, 0.36), Color(0.68, 0.46, 0.76), Color(0.98, 0.86, 1)], wing, 1.0 + parts.size() * 0.1)
			pane.rotation.z = lobe[2]
			parts.append(pane)
			parts.append(Marks.limb(k, "Vein%d%d" % [half, parts.size()], [Vector3.ZERO, lobe[0] + Vector3(0, 0, 0.04), lobe[0] * 1.75 + Vector3(0, 0, 0.03)] as Array[Vector3], 0.012, 0.004, Bodies.CREAM, wing))
		var beats: Array = []
		for beat: int in 22:
			beats.append([beat * 0.045, Vector3(0, 0, side * (0.3 if beat % 2 else -0.32))])
		k.curve(wing, "rotation", beats)
		Bodies.fades(k, parts, 0.03, 0.9)
	var dyes: Array = [Haunts.JOY, Haunts.PINK, Haunts.DREAM]
	for pinch: int in 6:
		var x: float = -0.45 + pinch * 0.2
		var hue: Array = dyes[pinch % 3]
		k.emit("Fall%d" % pinch, 12, 0.12 + pinch * 0.07, 0.75, Vector2(0.05, 0.13), k.motes(1, hue[1], hue[2], 2.0, 0.4), {"radius": 0.09, "offset": Packs.chest(x, 0.5, 0.5), "direction": -HIGH, "spread": 14.0, "speed": Vector2(0.5, 1.2), "gravity": Vector3(0, -0.8, 0), "burst": 0.45, "scale": Marks.FLYING})
		var grain: MeshInstance3D = Bodies.lump(k, "Grain%d" % pinch, 0.035, Vector3(1.6, 0.7, 1), Vector3(x * 0.95, 0.025, 0.03), hue, shaft, 1.5)
		Bodies.fades(k, [grain], 0.4 + pinch * 0.07, 1.25)
	var coil: Array[Vector3] = []
	for step: int in 60:
		var t: float = step / 59.0
		coil.append(Vector3(-0.5 + t * 1.1, sin(t * 26.0) * 0.075, cos(t * 26.0) * 0.075))
	Styles.cord(k, "Wind", coil, 0.022, Haunts.JOY, 0.5, 0.36, 1.2, {"energy": 1.7}, shaft)
	var tip: Vector3 = Packs.chest(0, 0.0, 0.5) + tilt * Vector3(0.56, 0, 0.05)
	Marks.star(k, m, "Set", 1.1, tip, 0.88, 8.0)
	k.halo("Tip", 0.34, 0.0, Haunts.JOY[1], Haunts.JOY[2], 2.0, [[0, 0.0], [0.82, 0.0], [0.9, 1.4], [1.2, 0.8], [1.45, 0.0]], 2.0, 0.6, 0.5).position = tip

## The dusted arrow strikes and there is no wound. It goes up in a puff of colours, and small things with wings fly out of it.
static func dust_pop(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.3, 0.7)
	var hit: Vector3 = Packs.chest(0, 0.08, 0.42)
	var dyes: Array = [Haunts.JOY, Haunts.PINK, Haunts.DREAM, Haunts.LOST]
	Marks.star(k, m, "Pop", 1.5, hit, 0.0, 10.0)
	for dye: int in 4:
		var angle: float = dye * TAU / 4.0 + 0.5
		var out: Vector3 = RIGHT * cos(angle) + HIGH * sin(angle)
		Forms.puffs(k, {"light": dyes[dye], "solid": dyes[dye], "matter": "mist"}, "Puff%d" % dye, 6, 0.01, 0.85, Vector2(0.22, 0.5), {"radius": 0.08, "offset": hit + out * 0.12, "direction": out, "spread": 28.0, "speed": Vector2(0.6, 1.7), "damping": Vector2(1, 3), "burst": 0.9}, 0.5)
		k.emit("Dust%d" % dye, 9, 0.01, 1.0, Vector2(0.06, 0.14), k.motes(1, dyes[dye][1], dyes[dye][2], 2.0, 0.4), {"radius": 0.06, "offset": hit, "direction": out, "spread": 45.0, "speed": Vector2(0.8, 2.2), "damping": Vector2(1, 2), "gravity": Vector3(0, -1.0, 0), "burst": 0.9, "scale": Marks.FLYING})
		var points: Array[Vector3] = []
		for step: int in 18:
			var t: float = step / 17.0
			var turn: float = angle + t * 3.6
			points.append(hit + (RIGHT * cos(turn) + HIGH * sin(turn)) * lerpf(0.06, 0.6, t))
		Styles.cord(k, "Curl%d" % dye, points, 0.05, dyes[dye], 0.02 + dye * 0.02, 0.2, 0.42, {"energy": 1.5})
	for fly: int in 3:
		var side: float = fly - 1.0
		var path: Array = [[0, hit]]
		var flap: Array = []
		for step: int in 9:
			var t: float = step / 8.0
			path.append([0.05 + t * 1.0, hit + RIGHT * (side * (0.2 + t * 0.55) + sin(t * 9.0) * 0.08) + Vector3.UP * (t * (0.7 + fly % 2 * 0.25) + sin(t * 14.0 + fly) * 0.06)])
			flap.append([0.05 + t * 1.0, Vector3(0.4 if step % 2 else 1.05, 1, 1)])
		k.curve(Moves.picture(k, {"solid": dyes[fly]}, "Moth%d" % fly, BUTTERFLY, 0.34, path, [[0, 0.0], [0.05, 1.0], [0.85, 0.9], [1.1, 0.0]], {"recolour": 1.0, "energy": 1.4}), "scale", flap)

# The cacodaemon

## It brings the soul gem up, tosses it, and bites it in half. What was in there goes round it once and closes its hide.
static func gem_crunch(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.2, 1.9, 0.9)
	var home: Vector3 = Packs.chest(0, 0.1, 0.4)
	var head: Dictionary = Haunts.caco_head(k, "Head", home, 0.8)
	Bodies.fades(k, head["parts"], 0.05, 1.2)
	Haunts.caco_bite(k, head, [[0, 0.0], [0.1, 0.8], [0.2, 0.4], [0.42, 1.0], [0.58, 1.0], [0.64, 0.12], [0.74, 0.7], [0.82, 0.05], [0.92, 0.5], [1.0, 0.0], [1.4, 0.05]])
	k.curve(head["node"], "scale", [[0, Vector3.ONE * 0.6], [0.12, Vector3.ONE * 0.85], [0.6, Vector3.ONE * 0.8], [0.66, Vector3(0.92, 0.7, 0.8)], [0.74, Vector3.ONE * 0.8], [0.84, Vector3(0.9, 0.72, 0.8)], [0.92, Vector3.ONE * 0.8], [1.02, Vector3(0.88, 0.74, 0.8)], [1.14, Vector3.ONE * 0.9]])
	var mouth: Vector3 = home + Marks.TOWARD * 0.4 - HIGH * 0.06
	var gem: MeshInstance3D = k.crystal("Gem", 0.32, 0.17, 77, {"dark": m["light"][0], "mid": m["light"][1], "bright": Color.WHITE, "vein": 0.0, "rim": 0.3}, 6)
	k.curve(gem, "position", [[0, mouth], [0.12, mouth, 0.5], [0.34, mouth + Vector3.UP * 0.95, 1.9], [0.6, mouth]])
	k.curve(gem, "rotation", [[0.1, Vector3.ZERO], [0.62, Vector3(7, 3, 5)]])
	k.curve(gem, "scale", [[0, Styles.HIDDEN], [0.1, Styles.HIDDEN], [0.16, Vector3.ONE], [0.63, Vector3.ONE], [0.66, Styles.HIDDEN]])
	for bite: int in 3:
		var at: float = [0.64, 0.82, 1.0][bite]
		Marks.star(k, m if bite == 0 else Shapes.material("bone"), "Crunch%d" % bite, 1.3 - bite * 0.3, mouth + FRONT * 0.2, at, 8.0)
		k.emit("Splinter%d" % bite, 12 - bite * 3, at, 0.6, Vector2(0.1, 0.24), k.motes(2, m["light"][1], Color.WHITE, 1.7), {"radius": 0.12, "offset": mouth, "direction": FRONT + Vector3.UP * 0.5, "spread": 65.0, "speed": Vector2(1.6, 3.8), "gravity": Vector3(0, -8, 0), "burst": 0.9, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	for soul: int in 3:
		Styles.cord(k, "Round%d" % soul, Marks.round_body(0.25 + soul * 0.2, 1.15 + soul * 0.18, 0.75, 1.1, soul * TAU / 3.0, 44, 0.08), 0.06, m["light"], 0.72 + soul * 0.08, 0.35, 1.35, {"energy": 1.6})
	k.emit("Mend", 26, 0.8, 1.0, Vector2(0.07, 0.17), k.motes(1, Haunts.PINK[1], Haunts.PINK[2], 1.9), {"from": "ring", "radius": 0.6, "inner": 0.3, "offset": Vector3(0, 0.2, 0), "direction": Vector3.UP, "spread": 10.0, "speed": Vector2(0.8, 1.9), "burst": 0.3, "scale": Marks.FLYING})

## Cacodaemonia: a round bite, and its spit is in the blood. The veins go dark up to the head, and there the thing's own yellow eyes
## open, one after another, looking out. From now on it can talk to them.
static func caco_whisper(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.5, 0.5)
	var wound: Vector3 = Packs.chest(0.05, -0.12, 0.42)
	for tooth: int in 11:
		var angle: float = tooth * TAU / 11.0
		var here: Vector3 = wound + (RIGHT * cos(angle) + HIGH * sin(angle) * 0.85) * 0.22
		Marks.splash_out(k, Shapes.material("blood"), "Hole%d" % tooth, 2, 0.01, here, FRONT, Vector2(0.4, 1.2), {"spread": 30.0})
		var pit: MeshInstance3D = k.add("Pit%d" % tooth, Shapes.tube([here + (here - wound) * 0.28, here - (here - wound) * 0.18] as Array[Vector3], 0.03, 5), k.shader("crystal", Marks.skin([Color(0.12, 0.0, 0.03), Color(0.5, 0.05, 0.1), Color(0.85, 0.25, 0.25)], 1.0)))
		Bodies.fades(k, [pit], 0.004, 1.05)
	for vein: int in 5:
		var x: float = (vein - 2) * 0.09
		Styles.cord(k, "Vein%d" % vein, [wound + RIGHT * x, Packs.chest(x * 1.7 + 0.05, 0.16, 0.42), Packs.chest(x * 1.1 - 0.03, 0.34, 0.42), Packs.chest(x * 1.8, 0.56, 0.4)] as Array[Vector3], 0.03, m["solid"], 0.08 + vein * 0.03, 0.26, 1.05, {"energy": 1.15})
	var spots: Array = [[-0.24, 0.6, 1.0], [0.2, 0.72, 0.8], [0.0, 0.88, 0.65], [0.38, 0.5, 0.7], [-0.44, 0.78, 0.6]]
	for index: int in spots.size():
		var s: Array = spots[index]
		var at: float = 0.34 + index * 0.09
		var eye: Node3D = Bodies.plane(k, "Eye%d" % index, Packs.chest(s[0], s[1], 0.5))
		var parts: Array = [Bodies.lump(k, "Lid%d" % index, 0.115, Vector3(1.35, 0.95, 0.5), Vector3(0, 0, -0.02), Haunts.CACO, eye), Bodies.lump(k, "Ball%d" % index, 0.095, Vector3(1.25, 0.8, 0.6), Vector3(0, 0, 0.03), Haunts.YOLK, eye, 1.25), Bodies.lump(k, "Slit%d" % index, 0.03, Vector3(0.65, 2.0, 0.8), Vector3(0, 0, 0.085), Bodies.BLACK, eye)]
		var wide: Vector3 = Vector3.ONE * s[2]
		var shut: Vector3 = Vector3(1.05, 0.08, 1) * s[2]
		k.curve(eye, "scale", [[0, shut], [at, shut], [at + 0.07, wide * 1.15], [at + 0.13, wide], [0.86, wide], [0.9, shut], [0.95, wide], [1.12, wide], [1.2, shut]])
		k.curve((parts[2] as MeshInstance3D), "position", [[0, Vector3(-0.04, 0, 0.085)], [0.7, Vector3(-0.04, 0, 0.085)], [0.74, Vector3(0.04, 0, 0.085)], [1.0, Vector3(0.04, 0, 0.085)]])
		Bodies.fades(k, parts, at - 0.02, 1.12)
	Marks.star(k, Shapes.material("bone"), "Snap", 1.0, wound + FRONT * 0.1, 0.0, 7.0)
