extends RefCounted
## Shapes for monster grips, bites, charges and dirty tricks. Same contract as feats.gd: +z points away from the user.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")

const PAINTS: Array = [[Color(0.5, 0.0, 0.25), Color(1.0, 0.16, 0.55), Color(1.0, 0.75, 0.88)], [Color(0.0, 0.25, 0.45), Color(0.1, 0.72, 1.0), Color(0.75, 0.96, 1.0)],
	[Color(0.5, 0.32, 0.0), Color(1.0, 0.82, 0.08), Color(1.0, 0.97, 0.7)], [Color(0.1, 0.35, 0.0), Color(0.45, 0.95, 0.15), Color(0.88, 1.0, 0.7)]]

## Teeth in a jaw. The side turned away from the light still has to show against a dark floor.
const ENAMEL: Array = [Color(0.52, 0.4, 0.29), Color(0.9, 0.8, 0.62), Color(1.0, 0.98, 0.9)]

## Teeth in a bow, points along +y, the open side toward the user.
static func jaw(k: Kit, label: String, parent: Node3D, wide: float, tall: float, seed_value: int, hue: Array, gone: float) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	var values: Dictionary = Shapes.colours(hue)
	values.merge({"vein": 0.05, "rim": 0.35})
	for index: int in 9:
		var angle: float = lerpf(-0.15, PI + 0.15, index / 8.0)
		var eye_tooth: bool = index == 2 or index == 6
		var tooth: MeshInstance3D = Shapes.fang(k, label + str(index), tall * (1.5 if eye_tooth else random.randf_range(0.8, 1.05)), 0.1 if eye_tooth else 0.075, random, values)
		k.hang(tooth, parent)
		tooth.position = Vector3(cos(angle) * wide, 0, sin(angle) * wide)
		k.param(tooth, "dissolve", [[0, 0.0], [gone, 0.0], [gone + 0.3, 1.05]])

## Jaws come from the user's side and snap shut. snaps is how often, shake how far they worry what they hold.
static func chomp(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var snaps: int = look.get("snaps", 1)
	var shake: float = look.get("shake", 0.0)
	var shut: float = 0.12
	var last: float = shut + (snaps - 1) * 0.26
	var gone: float = last + (0.75 if shake > 0.0 else 0.3)
	Shapes.floor_light(k, m, 1.3, gone + 0.4, 0.9)
	var head: Node3D = Styles.pivot(k, "Head")
	head.position = Vector3(0, 0.95, -0.15)
	head.scale = Vector3.ONE * float(look.get("size", 1.0))
	if shake > 0.0:
		var sway: Array = [[0, Vector3.ZERO], [last + 0.06, Vector3.ZERO]]
		for index: int in 5:
			sway.append([last + 0.16 + index * 0.1, Vector3(0, 0, shake * (1.0 if index % 2 == 0 else -1.0) * (1.0 - index * 0.12))])
		sway.append([gone, Vector3.ZERO])
		k.curve(head, "rotation", sway)
	for side: int in 2:
		var top: bool = side == 1
		var hinge: Node3D = Node3D.new()
		hinge.name = "Hinge" + str(side)
		head.add_child(hinge)
		var way: float = 1.0 if top else -1.0
		var turned: float = PI if top else 0.0
		var open: Array = [[0, Vector3(0, way * 1.05, -0.35), 2.2]]
		for snap: int in snaps:
			open.append([shut + snap * 0.26, Vector3(0, way * 0.36, 0), 0.5])
			if snap < snaps - 1:
				open.append([shut + snap * 0.26 + 0.14, Vector3(0, way * 0.78, -0.1), 2.0])
		open.append([gone, Vector3(0, way * 0.4, 0)])
		open.append([gone + 0.3, Vector3(0, way * 0.8, -0.2)])
		k.curve(hinge, "position", open)
		var row: Node3D = Node3D.new()
		row.name = "Row"
		hinge.add_child(row)
		# Turned over about z, so both bows stay open toward the user.
		row.rotation.z = turned
		jaw(k, "Tooth" + str(side), row, 0.62, 0.42, 7 + side, ENAMEL, gone)
		var gum: MeshInstance3D = k.band("Gum" + str(side), 0.62, 0.22, m["solid"][1], p[1], 0.9, {"breakup": 0.25, "hard": 0.9, "cover": 1.0}, PI, row)
		k.param(gum, "amount", [[0, 0.0], [0.04, 1.0], [gone, 1.0], [gone + 0.3, 0.0]])
	for snap: int in snaps:
		var at: float = shut + snap * 0.26
		Feats.spark(k, m, "Snap" + str(snap), 1.7, 0.95, at, 9.0)
		k.emit("Drops" + str(snap), 22, at, 0.65, Vector2(0.1, 0.24), k.motes(0, m["solid"][1], p[1], 1.6), {"radius": 0.25, "offset": Vector3(0, 0.95, 0), "spread": 70.0, "speed": Vector2(1.8, 4.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	if shake > 0.0:
		for index: int in 4:
			Feats.cut(k, m, "Tear" + str(index), 1.9, 0.95, last + 0.14 + index * 0.1, 0.07, 0.04, {"tilt": 0.0 if index % 2 == 0 else PI, "flip": 1.0 if index % 2 == 0 else -1.0, "width": 0.18, "reach": 0.9, "through": 0.3})
	k.mark("Pool", 0.75, (m["solid"][0] as Color) * 0.8, p[1], 0.7, [[0, 0.0], [shut, 0.0], [shut + 0.25, 0.85], [gone + 0.2, 0.75], [gone + 0.55, 0.0]], [[0, 0.0], [shut, 0.6], [gone, 0.0]], {"cover": 0.8, "grain": 0.5})

## It has hold and spins: hoops of water turn round the line between the two.
static func roll(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.7, 1.6, 1.0)
	var barrel: Node3D = Styles.pivot(k, "Barrel")
	barrel.position.y = 0.85
	k.curve(barrel, "rotation", [[0, Vector3.ZERO, 1.6], [0.9, Vector3(0, 0, -14.0), 0.6], [1.4, Vector3(0, 0, -17.0)]])
	for index: int in 4:
		var hoop: MeshInstance3D = k.band("Hoop" + str(index), 0.62 + (index % 2) * 0.2, 0.2, p[1], p[2], 1.4, {"hard": 0.8, "breakup": 0.45, "along_scale": 4.0, "cover": 0.95, "edge": 0.35}, PI * 1.3, barrel)
		hoop.rotation = Vector3(PI * 0.5, 0, index * 2.2)
		hoop.position.z = (index - 1.5) * 0.34
		var at: float = index * 0.06
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.2], [0.95, 1.0], [1.35, 0.0]])
	for index: int in 3:
		Feats.spark(k, m, "Slap" + str(index), 1.7 - index * 0.2, 0.5, 0.06 + index * 0.24, 8.0, Vector2((index - 1) * 0.3, 0))
		k.emit("Spray" + str(index), 30, 0.04 + index * 0.24, 0.65, Vector2(0.12, 0.32), k.motes(0, p[1], p[2], 1.5), {"from": "ring", "radius": 0.6, "offset": Vector3(0, 0.5, 0), "spread": 34.0, "speed": Vector2(2.4, 5.0), "radial": Vector2(0.8, 2.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Forms.puffs(k, m, "Foam", 34, 0.05, 0.8, Vector2(0.35, 0.75), {"from": "ring", "radius": 0.7, "inner": 0.4, "offset": Vector3(0, 0.15, 0), "spread": 25.0, "speed": Vector2(0.3, 1.0), "radial": Vector2(1.0, 2.6), "burst": 0.3}, 0.7)

## One stride of something wet and heavy: a slick where it slid, with bubbles bursting in it.
static func slick(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	for index: int in 3:
		Monsters.splat(k, m, "Slick" + str(index), Vector3((index - 1) * 0.5, 0, (index % 2) * 0.5 - 0.3), 0.85 - (index % 2) * 0.15, index * 0.05, 1.7)
	Forms.puffs(k, m, "Wobble", 14, 0.0, 0.55, Vector2(0.4, 0.8), {"from": "ring", "radius": 0.6, "offset": Vector3(0, 0.2, 0), "spread": 30.0, "speed": Vector2(0.4, 1.2)}, 0.8)
	k.emit("Bubbles", 14, 0.12, 0.8, Vector2(0.12, 0.3), k.motes(0, p[1], p[2], 1.5), {"from": "ring", "radius": 0.8, "offset": Vector3(0, 0.05, 0), "spread": 14.0, "speed": Vector2(0.3, 1.0), "burst": 0.3, "scale": [[0, 0.3], [0.7, 1.0], [0.85, 1.4], [1, 0.0]]})

## One stride at full tilt: lines of air behind it and what its feet or fins throw up.
static func dash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	for index: int in 3:
		# Short lines that stay behind the body, or the strides join them into a rod through it.
		k.emit("Lines" + str(index), 6, index * 0.03, 0.3, Vector2(0.3, 0.65), k.motes(3, p[1], p[2], 1.8), {"radius": 0.18, "offset": Vector3((index - 1) * 0.35, 0.35 + index * 0.35, -0.55), "direction": Vector3(0, 0, -1), "spread": 4.0, "speed": Vector2(2.0, 4.5), "damping": Vector2(8, 12), "stretch": 8.0, "spin": false})
	Moves.ring(k, m, "Foot", 0.06, 0.0, 0.2, 0.85, 0.28, 0.14)
	if m["matter"] == "liquid":
		k.emit("Spray", 26, 0.0, 0.55, Vector2(0.1, 0.28), k.motes(0, p[1], p[2], 1.5), {"radius": 0.3, "offset": Vector3(0, 0.3, -0.2), "direction": Vector3(0, 0.8, -1), "spread": 36.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -10, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Forms.puffs(k, m, "Wake", 14, 0.0, 0.7, Vector2(0.4, 0.85), {"radius": 0.3, "offset": Vector3(0, 0.18, -0.2), "direction": Vector3(0, 0.4, -1), "spread": 34.0, "speed": Vector2(0.8, 2.4), "damping": Vector2(2, 4)}, 0.65)

## An egg full of paint breaks in a face: four colours burst, run down and leave stars.
static func paint(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.3, 1.5, 0.7)
	Feats.spark(k, m, "Crack", 1.8, 1.2, 0.0, 9.0)
	for index: int in PAINTS.size():
		var hue: Dictionary = {"light": PAINTS[index], "solid": PAINTS[index], "matter": "liquid"}
		var angle: float = index * TAU / 4.0 + 0.6
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var at: float = index * 0.025
		k.emit("Gout" + str(index), 20, at, 0.8, Vector2(0.14, 0.4), k.motes(0, PAINTS[index][1], PAINTS[index][2], 1.25), {"radius": 0.14, "offset": Vector3(0, 1.2, 0), "direction": way + Vector3(0, 0.7, 0), "spread": 34.0, "speed": Vector2(1.6, 4.4), "gravity": Vector3(0, -9, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
		Forms.puffs(k, hue, "Cloud" + str(index), 9, at, 0.6, Vector2(0.45, 0.85), {"radius": 0.15, "offset": Vector3(0, 1.2, 0) + way * 0.25, "direction": way + Vector3(0, 0.3, 0), "spread": 30.0, "speed": Vector2(0.8, 2.0), "damping": Vector2(3, 5)}, 0.85)
		for drop: int in 2:
			Monsters.splat(k, hue, "Splat%d%d" % [index, drop], way.rotated(Vector3.UP, drop * 0.7) * (0.45 + drop * 0.5), 0.55 - drop * 0.12, 0.28 + drop * 0.1 + at, 1.85)
	k.emit("Shell", 9, 0.0, 0.75, Vector2(0.12, 0.24), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("bone")["solid"])), {"radius": 0.1, "offset": Vector3(0, 1.2, 0), "spread": 80.0, "speed": Vector2(2.0, 4.0), "gravity": Vector3(0, -12, 0), "turn": 420.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	k.emit("Stars", 9, 0.25, 0.6, Vector2(0.3, 0.55), k.motes(1, Color(1.0, 0.95, 0.6), Color.WHITE, 2.2), {"radius": 0.45, "offset": Vector3(0, 1.45, 0), "burst": 0.1, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})

## Iron jaws are hammered open on the floor, tremble, and lie still.
static func snare(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.0, 1.5, 0.7)
	for side: int in 2:
		var hinge: Node3D = Styles.pivot(k, "Side" + str(side))
		hinge.position.y = 0.08
		hinge.rotation.y = PI * side
		var row: Node3D = Node3D.new()
		row.name = "Row"
		hinge.add_child(row)
		k.curve(row, "rotation", [[0, Vector3(-1.4, 0, 0), 0.7], [0.12, Vector3(-0.9, 0, 0)], [0.3, Vector3(-0.8, 0, 0), 0.6], [0.42, Vector3.ZERO], [0.48, Vector3(-0.3, 0, 0)], [0.54, Vector3.ZERO], [1.5, Vector3.ZERO]])
		jaw(k, "Tooth" + str(side), row, 0.55, 0.36, 21 + side, Shapes.material("steel")["solid"], 1.45)
		var rim: MeshInstance3D = k.band("Rim" + str(side), 0.55, 0.16, m["solid"][1], m["solid"][2], 0.9, {"breakup": 0.05, "hard": 1.0, "cover": 1.0}, PI, row)
		k.param(rim, "amount", [[0, 0.0], [0.05, 1.0], [1.45, 1.0], [1.75, 0.0]])
	for index: int in 3:
		var at: float = 0.05 + index * 0.18
		Feats.spark(k, Shapes.material("fire"), "Tap" + str(index), 0.9 + index * 0.25, 0.2, at, 7.0, Vector2((index - 1) * 0.3, 0))
		k.emit("Sparks" + str(index), 12, at, 0.4, Vector2(0.2, 0.45), k.motes(3, Color(1.0, 0.6, 0.15), Color(1.0, 0.95, 0.75), 2.4), {"radius": 0.06, "offset": Vector3((index - 1) * 0.3, 0.2, 0), "spread": 60.0, "speed": Vector2(1.6, 3.6), "gravity": Vector3(0, -8, 0), "stretch": 6.0, "spin": false})
	Moves.ring(k, m, "Set", 0.05, 0.42, 0.5, 1.4, 0.4, 0.09)
	Shapes.dust(k, "Dust", Color(0.18, 0.16, 0.14), Color(0.55, 0.5, 0.45), 0.42, 0.5, 14, 0.45)

## Grease runs out from under a belly and lies shining on the floor.
static func grease(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var pool: MeshInstance3D = k.mark("Spread", area * 1.15, (m["solid"][0] as Color).lerp(m["solid"][1], 0.55), p[2], 1.1, [[0, 0.0], [0.05, 0.9], [1.4, 0.85], [1.9, 0.0]], [[0, 0.0], [0.1, 0.5], [0.6, 1.0], [1.5, 0.3], [1.9, 0.0]], {"cover": 0.8, "grain": 0.25})
	k.curve(pool, "scale", [[0, Vector3.ONE * 0.2, 0.45], [0.6, Vector3.ONE]])
	k.light("Glow", p[1], area * 2.0, Vector3(0, 0.8, 0), [[0, 0.0], [0.15, 1.8], [0.9, 0.9], [1.6, 0.0]])
	for index: int in 9:
		var spot: Vector3 = Styles.spots(area, 9)[index]
		Monsters.splat(k, m, "Splat" + str(index), spot, 0.7 + (index % 3) * 0.12, 0.06 + spot.length() / area * 0.35, 1.9)
	for index: int in 3:
		Moves.ring(k, m, "Lap" + str(index), 0.06, 0.05 + index * 0.16, 0.4, area * (1.0 - index * 0.1), 0.5, 0.1)
	k.emit("Glug", 34, 0.02, 0.6, Vector2(0.14, 0.34), k.motes(0, m["solid"][1], p[2], 1.3), {"from": "ring", "radius": 0.7, "offset": Vector3(0, 0.25, 0), "spread": 34.0, "speed": Vector2(1.4, 3.0), "radial": Vector2(1.2, 3.2), "gravity": Vector3(0, -10, 0), "burst": 0.4, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Shine", 16, 0.4, 0.55, Vector2(0.3, 0.6), k.motes(1, p[2], Color.WHITE, 2.0), {"from": "ring", "radius": area * 0.8, "inner": 0.2, "offset": Vector3(0, 0.12, 0), "burst": 0.05, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})
