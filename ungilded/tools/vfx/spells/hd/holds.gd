extends RefCounted
## What bigger monsters do to a creature they have just hit or still hold: the tooth left in the wound, the second
## pair of jaws, the fangs that go through armour. Same contract as feats.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Tricks = preload("res://tools/vfx/spells/hd/tricks.gd")
const Rushes = preload("res://tools/vfx/spells/hd/rushes.gd")
const SKY: Vector3 = Vector3(0, 0.75, -0.65)

## One long tooth, its point at the origin and its root up and toward the user.
static func tooth(k: Kit, label: String, length: float, thick: float, hue: Array, way: Vector3) -> MeshInstance3D:
	var points: Array[Vector3] = []
	for step: int in 9:
		var t: float = step / 8.0
		points.append(way.normalized() * length * t + Vector3.UP * sin(t * PI) * length * 0.12)
	return Blows.hook(k, label, points, 0.012, thick, hue)

## A tooth breaks off in the wound. It stands there, and venom wells up round it and runs down.
static func lodged(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var spot: Vector3 = Vector3(0, 1.0, -0.22)
	Shapes.floor_light(k, m, 1.3, 1.5, 0.9)
	Feats.cut(k, Shapes.material("bone"), "Bite", 2.6, 1.0, 0.0, 0.05, 0.05, {"straight": 1.0, "width": 0.12, "tilt": -0.9, "through": 0.1, "follow": 1})
	Feats.spark(k, m, "Snap", 1.8, 1.0, 0.04, 9.0)
	var fang: MeshInstance3D = tooth(k, "Tooth", 0.85, 0.15, Blows.IVORY, SKY)
	k.curve(fang, "position", [[0, spot + SKY * 1.6, 2.0], [0.06, spot], [0.1, spot + SKY * 0.12], [0.16, spot]])
	k.curve(fang, "rotation", [[0.06, Vector3.ZERO], [0.1, Vector3(0, 0, 0.22)], [0.17, Vector3(0, 0, -0.16)], [0.26, Vector3(0, 0, 0.08)], [0.36, Vector3.ZERO]])
	k.param(fang, "dissolve", [[0, 0.0], [1.25, 0.0], [1.6, 1.05]])
	for beat: int in 3:
		var at: float = 0.3 + beat * 0.32
		Feats.spark(k, m, "Beat" + str(beat), 1.15 - beat * 0.12, 1.0, at, 7.0)
		k.emit("Run" + str(beat), 12, at, 0.6, Vector2(0.12, 0.26), k.motes(0, m["solid"][1], m["light"][1], 1.4), {"radius": 0.1, "offset": spot + Vector3(0, 0, -0.2), "spread": 40.0, "speed": Vector2(0.4, 1.4), "gravity": Vector3(0, -7, 0), "burst": 0.5, "scale": [[0, 0.7], [0.3, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.mark("Pool", 0.8, (m["solid"][0] as Color) * 0.8, m["light"][1], 0.7, [[0, 0.0], [0.45, 0.0], [0.9, 0.85], [1.35, 0.75], [1.75, 0.0]], [[0, 0.0], [0.6, 0.6], [1.4, 0.0]], {"cover": 0.8, "grain": 0.5})

## The outer jaws hold, and a second, smaller pair shoots out from between them and drags back.
static func gullet(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.2, 0.9)
	var gone: float = 0.75
	for pair: int in 2:
		var inner: bool = pair == 1
		var wide: float = 0.32 if inner else 0.7
		var head: Node3D = Styles.pivot(k, "Head" + str(pair))
		head.position = Vector3(0, 0.95, -0.15)
		if inner:
			k.curve(head, "position", [[0, Vector3(0, 0.95, -1.5)], [0.12, Vector3(0, 0.95, -1.4), 2.2], [0.24, Vector3(0, 0.95, -0.2), 0.6], [0.34, Vector3(0, 0.95, -0.25)], [0.62, Vector3(0, 0.9, -1.0), 0.6]])
		for side: int in 2:
			var way: float = 1.0 if side == 1 else -1.0
			var hinge: Node3D = Node3D.new()
			hinge.name = "Hinge" + str(side)
			head.add_child(hinge)
			var wait: float = 0.12 if inner else 0.0
			k.curve(hinge, "position", [[0, Vector3(0, way * wide * 1.6, 0)], [wait + 0.02, Vector3(0, way * wide * 1.6, 0), 2.2], [wait + 0.12, Vector3(0, way * wide * (0.3 if inner else 0.85), 0)], [gone + 0.3, Vector3(0, way * wide * (0.4 if inner else 1.25), 0)]])
			var row: Node3D = Node3D.new()
			row.name = "Row"
			hinge.add_child(row)
			row.rotation.z = PI if side == 1 else 0.0
			Tricks.jaw(k, "Tooth" + str(pair) + str(side), row, wide, 0.24 if inner else 0.4, 17 + pair * 3 + side, Tricks.ENAMEL, gone if not inner else 0.55)
			var gum: MeshInstance3D = k.band("Gum" + str(pair) + str(side), wide, wide * 0.34, m["solid"][1], m["light"][1], 0.9, {"breakup": 0.25, "hard": 0.9, "cover": 1.0}, PI, row)
			k.param(gum, "amount", [[0, 0.0], [0.04 + wait, 1.0], [0.6, 1.0], [gone + 0.2, 0.0]])
	Feats.spark(k, m, "Snap0", 1.5, 0.95, 0.11, 7.0)
	Feats.spark(k, Shapes.material("blood"), "Snap1", 2.0, 0.95, 0.24, 11.0)
	for index: int in 4:
		Feats.cut(k, m, "Drag" + str(index), 1.8 - (index % 2) * 0.4, 0.65 + index * 0.2, 0.36 + index * 0.02, 0.12, 0.05, {"straight": 1.0, "tilt": 0.0, "width": 0.05, "through": -0.4, "follow": 1})
	k.emit("Blood", 26, 0.24, 0.65, Vector2(0.1, 0.24), k.motes(0, Shapes.material("blood")["solid"][1], Shapes.material("blood")["light"][1], 1.5), {"radius": 0.15, "offset": Vector3(0, 0.95, -0.1), "direction": Vector3(0, 0.5, -1), "spread": 50.0, "speed": Vector2(1.8, 4.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## Two long fangs come down through the armour, and its plates break off.
static func prise(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.2, 1.0)
	for side: int in 2:
		var spot: Vector3 = Vector3(-0.2 + side * 0.4, 0.95, -0.2)
		var fang: MeshInstance3D = tooth(k, "Fang" + str(side), 1.25, 0.15, Blows.IVORY, Vector3(0, 1.0, -0.35))
		k.curve(fang, "position", [[0, spot + Vector3(0, 1.2, -0.4), 2.2], [0.07, spot], [0.5, spot + Vector3(0, -0.12, 0)], [0.72, spot + Vector3(0, 0.9, -0.5), 1.6]])
		k.param(fang, "dissolve", [[0, 0.0], [0.5, 0.0], [0.74, 1.05]])
		Feats.cut(k, Shapes.material("light"), "Line" + str(side), 2.4, 1.5, 0.0, 0.05, 0.05, {"straight": 1.0, "tilt": -PI * 0.5, "width": 0.09, "slide": Vector2(-0.24 + side * 0.48, 0)})
		Feats.spark(k, Shapes.material("fire"), "Pierce" + str(side), 1.5, 0.95, 0.06 + side * 0.03, 8.0, Vector2(-0.24 + side * 0.48, 0))
	for index: int in 5:
		Feats.cut(k, Shapes.material("light"), "Crack" + str(index), 1.5, 0.9, 0.08, 0.06, 0.12, {"straight": 1.0, "width": 0.06, "tilt": index * TAU / 5.0 + 0.7, "through": -0.72})
	var random: RandomNumberGenerator = Styles.dice(look, 71)
	for index: int in 8:
		var size: float = [0.44, 0.3, 0.38, 0.24][index % 4]
		var plate: MeshInstance3D = k.crystal("Plate" + str(index), size, size * 0.8, 710 + index * 7, Blows.facets(m["solid"], random.randf_range(0.85, 1.25)).merged({"rim": 0.4}, true), 5, true)
		var angle: float = index * TAU / 8.0 + 0.3
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle)) * random.randf_range(0.8, 1.35)
		var from: Vector3 = Vector3(cos(angle) * 0.22, 0.95, sin(angle) * 0.22)
		var land: float = random.randf_range(0.42, 0.58)
		k.curve(plate, "position", [[0, from], [0.08, from, 0.6], [0.24, from + out * 0.5 + Vector3.UP * random.randf_range(0.3, 0.8)], [land, out + Vector3.UP * 0.06, 1.6], [land + 0.09, out * 1.06 + Vector3.UP * 0.18], [land + 0.18, out * 1.1 + Vector3.UP * 0.05]])
		k.curve(plate, "rotation", [[0.08, Vector3(index, 0, 0)], [land + 0.18, Vector3(index + 6.0, random.randf_range(-4, 4), PI * 0.5)]])
		k.curve(plate, "scale", [[0, Styles.HIDDEN], [0.07, Styles.HIDDEN], [0.08, Vector3(1, 1, 0.3)]])
		k.param(plate, "dissolve", [[0, 0.0], [1.2, 0.0], [1.6, 1.05]])
	Feats.chips(k, Shapes.material("fire"), "Sparks", 0.07, 30, 0.95)

## Grave wrappings wind round the throat, one turn after another, and pull tight. Breath goes out as dust.
static func throttle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var linen: Dictionary = m.merged({"light": [Color(0.23, 0.17, 0.1), Color(0.71, 0.6, 0.4), Color(0.96, 0.89, 0.7)]}, true)
	Shapes.floor_light(k, m, 1.0, 1.2, 0.7)
	var knot: Node3D = Styles.pivot(k, "Knot")
	knot.position.y = 1.12
	k.curve(knot, "scale", [[0, Vector3.ONE * 1.25], [0.42, Vector3.ONE * 1.15], [0.5, Vector3(0.8, 1, 0.8), 0.5], [0.72, Vector3(0.9, 1, 0.9)], [0.8, Vector3(0.74, 1, 0.74), 0.5], [1.3, Vector3(0.78, 1, 0.78)]])
	for turn: int in 3:
		var points: Array[Vector3] = []
		for step: int in 40:
			var t: float = step / 39.0
			var angle: float = turn * 2.1 + (1.0 if turn != 1 else -1.0) * t * TAU * 1.15
			# The loose end trails out before it takes hold.
			var out: float = 0.5 + 0.55 * smoothstep(0.16, 0.0, t)
			points.append(Vector3(cos(angle) * out, [-0.1, 0.03, 0.15][turn] + sin(angle + turn) * [0.07, -0.09, 0.06][turn], sin(angle) * out))
		Styles.cord(k, "Wrap" + str(turn), points, 0.062, linen["light"], turn * 0.1, 0.2, 1.05, {}, knot)
	for beat: int in 2:
		var at: float = 0.46 + beat * 0.3
		Feats.spark(k, m, "Squeeze" + str(beat), 1.2 - beat * 0.25, 1.15, at, 8.0)
		Forms.puffs(k, m, "Breath" + str(beat), 10, at, 0.7, Vector2(0.22, 0.5), {"radius": 0.1, "offset": Vector3(0, 1.35, 0.1), "direction": Vector3(0, 0.8, 0.5), "spread": 30.0, "speed": Vector2(0.8, 1.9), "damping": Vector2(2, 4)}, 0.7)
	k.emit("Lint", 14, 0.45, 0.8, Vector2(0.08, 0.16), k.motes(0, linen["light"][1], linen["light"][2], 1.1), {"radius": 0.25, "offset": Vector3(0, 1.15, 0), "spread": 70.0, "speed": Vector2(0.6, 1.8), "gravity": Vector3(0, -4, 0), "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})

## The wave that hit them drags back and takes their feet: a low breaker that runs both ways along the floor.
static func backwash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.6, 1.2, 1.0)
	for side: int in 2:
		var way: float = -1.0 if side == 1 else 1.0
		Feats.cut(k, m, "Curl" + str(side), 3.0, 0.62, side * 0.14, 0.12, 0.12, {"tilt": PI * 0.5 + 0.2 * way, "flip": way, "width": 0.46, "reach": 0.9, "through": 0.36, "follow": 2, "energy": 1.1})
		Feats.cut(k, m, "Foam" + str(side), 3.1, 0.68, 0.02 + side * 0.14, 0.12, 0.14, {"tilt": PI * 0.5 + 0.2 * way, "flip": way, "width": 0.1, "reach": 0.95, "through": 0.36, "follow": 2, "energy": 2.0, "camera_pull": 1.2})
		k.emit("Rush" + str(side), 26, 0.06 + side * 0.14, 0.55, Vector2(0.3, 0.7), Rushes.fog(k, p[0], p[2], 0.85), {"radius": 0.4, "offset": Vector3(0, 0.2, 0.7 * -way), "direction": Vector3(0, 0.25, way), "spread": 16.0, "speed": Vector2(2.6, 4.6), "damping": Vector2(3, 5), "burst": 0.6, "scale": [[0, 0.5], [0.4, 1.0], [1, 0.4]]})
	k.emit("Spray", 40, 0.08, 0.65, Vector2(0.09, 0.22), k.motes(0, p[1], p[2], 1.6), {"radius": 0.45, "offset": Vector3(0, 0.35, 0), "direction": Vector3.UP, "spread": 50.0, "speed": Vector2(2.2, 4.8), "gravity": Vector3(0, -11, 0), "burst": 0.6, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	for index: int in 2:
		Moves.ring(k, m, "Ripple" + str(index), 0.06, 0.12 + index * 0.16, 0.4, 1.7 - index * 0.4, 0.5, 0.12)

## The one that holds them braces and hauls: every strand jerks tight at once and drags a little grit with it.
static func haul(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 0.9, 0.7)
	for index: int in 7:
		var angle: float = index * TAU / 7.0 + 0.3
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var points: Array[Vector3] = [out * 1.75 + Vector3.UP * 0.05, out * 1.3 + Vector3.UP * 0.07, out * 0.8 + Vector3.UP * 0.05]
		Styles.cord(k, "Strand" + str(index), points, 0.05, m["light"], index * 0.02, 0.08, 0.35, {})
	for index: int in 2:
		Moves.ring(k, m, "In" + str(index), 0.06, 0.04 + index * 0.16, 1.8 - index * 0.4, 0.7, 0.3, 0.12)
	Shapes.dust(k, "Grit", Color(0.24, 0.18, 0.13), Color(0.66, 0.54, 0.42), 0.06, 0.7, 22, 0.9)
