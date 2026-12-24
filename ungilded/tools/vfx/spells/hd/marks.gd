extends RefCounted
## What the hit of a biting or stinging monster leaves behind, each made from that monster's own body.
## It comes on top of the Strike's own effect, so it is small and over in about a second. extras.txt pairs them up.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const Extras = preload("res://tools/vfx/spells/hd/extras.gd")
const RIGHT: Vector3 = Moves.RIGHT
const FRONT: Vector3 = Vector3(0.7071, 0, 0.7071)
## Up and toward the viewer as the combat camera sees them. Teeth, claws and circles are drawn flat to it.
const HIGH: Vector3 = Vector3(-0.4667, 0.75, -0.4667)
const TOWARD: Vector3 = Vector3(0.5303, 0.66, 0.5303)
const FLYING: Array = [[0, 0.6], [0.3, 1.0], [0.8, 0.9], [1, 0.0]]

# Pieces

## A place on the side of the body that faces the camera.
static func spot(across: float, high: float, out: float = 0.3) -> Vector3:
	return RIGHT * across + Vector3.UP * high + FRONT * out

## The same place given flat to the viewer.
static func seen(way: Vector3) -> Vector3:
	return RIGHT * way.dot(RIGHT) + HIGH * way.y + TOWARD * way.dot(FRONT)

## Skin, shell or clay: the monster's own colours without the shine of cut stone.
static func skin(hue: Array, tone: float = 1.0) -> Dictionary:
	return {"dark": (hue[0] as Color) * tone, "mid": (hue[0] as Color).lerp(hue[1], 0.75) * tone, "bright": (hue[1] as Color).lerp(hue[2], 0.3) * tone, "vein": 0.0, "rim": 0.06}

static func limb(k: Kit, label: String, points: Array[Vector3], from: float, to: float, hue: Array, parent: Node3D = null) -> MeshInstance3D:
	return k.add(label, Blows.taper(points, from, to), k.shader("crystal", skin(hue, 1.1)), parent)

## A small light on the one hit. The Strike has lit the place already.
static func glow(k: Kit, m: Dictionary, radius: float, seconds: float, energy: float) -> void:
	var p: Array = m["light"]
	k.pool("Glow", radius, p[1], p[1], energy, [[0, 0.0], [0.05, 1.0], [seconds * 0.55, 0.6], [seconds, 0.0]])
	k.light("Lamp", (p[1] as Color).lerp(p[2], 0.2), radius * 1.7, Vector3(0, 0.9, 0.4), [[0, 0.0], [0.05, 0.9], [seconds * 0.5, 0.45], [seconds, 0.0]])

## A star where a blow lands, on the spot itself, that stays dark until then.
static func star(k: Kit, m: Dictionary, label: String, size: float, place: Vector3, at: float, points: float) -> void:
	var node: MeshInstance3D = k.add(label, Styles.quad(Vector2.ONE * size), k.shader("star", Styles.lit(m).merged({"points": points, "shift": at + size, "energy": 1.4, "camera_pull": 1.15, "cells": size * 26.0})))
	node.position = place
	k.param(node, "amount", [[0, 0.0], [maxf(0.001, at - 0.01), 0.0], [maxf(0.002, at), 1.0], [at + 0.12, 1.0], [at + 0.22, 0.0]])
	k.param(node, "hollow", [[0, 0.0], [at + 0.03, 0.0], [at + 0.2, 1.0, 0.7]])
	k.curve(node, "scale", [[at, Vector3.ONE * 0.5, 0.4], [at + 0.06, Vector3.ONE], [at + 0.22, Vector3.ONE * 1.2]])

static func round_body(low: float, high: float, radius: float, turns: float, start: float = 0.0, steps: int = 40, wave: float = 0.0) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for step: int in steps:
		var t: float = step / (steps - 1.0)
		var angle: float = start + t * turns * TAU
		points.append(Vector3(cos(angle), 0, sin(angle)) * radius + Vector3.UP * (lerpf(low, high, t) + sin(angle * 2.0) * wave))
	return points

## A solid piece of the monster is driven in along from, holds, and crumbles.
static func drive(k: Kit, label: String, points: Array[Vector3], thin: float, thick: float, hue: Array, from: Vector3, at: float, gone: float) -> MeshInstance3D:
	var piece: MeshInstance3D = limb(k, label, points, thin, thick, hue)
	k.curve(piece, "position", [[0, from], [maxf(0.001, at - 0.08), from, 2.0], [at, Vector3.ZERO], [at + 0.05, from * 0.08], [at + 0.1, Vector3.ZERO], [gone, Vector3.ZERO], [gone + 0.2, from * 0.3]])
	k.curve(piece, "scale", [[0, Styles.HIDDEN], [maxf(0.001, at - 0.09), Styles.HIDDEN], [maxf(0.002, at - 0.07), Vector3.ONE]])
	k.param(piece, "dissolve", [[0, 0.0], [gone, 0.0], [gone + 0.22, 1.05]])
	return piece

## A curved point whose tip is at the wound. way is where its root lies, as the viewer sees it.
static func tusk(k: Kit, label: String, tip: Vector3, way: Vector3, length: float, thick: float, hue: Array, at: float, gone: float, bow: float = 0.25) -> MeshInstance3D:
	var out: Vector3 = seen(way).normalized()
	var points: Array[Vector3] = []
	for step: int in 9:
		var t: float = step / 8.0
		points.append(tip + out * length * t + HIGH * sin(t * PI) * length * bow)
	return drive(k, label, points, 0.012, thick, hue, out * length * 0.8, at, gone)

static func splash_out(k: Kit, m: Dictionary, label: String, count: int, at: float, from: Vector3, way: Vector3, speed: Vector2, options: Dictionary = {}, shape: int = 0) -> void:
	k.emit(label, count, at, options.get("seconds", 0.55), options.get("size", Vector2(0.08, 0.2)), k.motes(shape, m["solid"][1], m["light"][2], 1.3), {"radius": 0.06, "offset": from, "direction": way, "spread": 28.0, "speed": speed, "gravity": Vector3(0, -7, 0), "burst": 0.7, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]}.merged(options, true))

## Flies: dark specks that never settle.
static func flies(k: Kit, label: String, count: int, at: float, seconds: float, high: float = 1.3, radius: float = 0.5) -> void:
	for index: int in count:
		var fly: MeshInstance3D = speck(k, label + str(index), 0.034)
		var places: Array = []
		for step: int in 13:
			var t: float = step / 12.0
			var angle: float = index * 2.4 + t * (7.0 + index % 3) * (1.0 if index % 2 == 0 else -1.0)
			places.append([at + t * seconds, Vector3(cos(angle), 0, sin(angle)) * radius * (0.75 + 0.35 * sin(t * 13.0 + index)) + Vector3.UP * (high + 0.22 * sin(t * 17.0 + index * 1.7))])
		k.curve(fly, "position", places)
		k.curve(fly, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.05, Vector3.ONE], [at + seconds - 0.08, Vector3.ONE], [at + seconds, Styles.HIDDEN]])

static func speck(k: Kit, label: String, size: float) -> MeshInstance3D:
	return k.crystal(label, size, size * 1.3, hash(label) % 900, {"dark": Color(0.01, 0.01, 0.01), "mid": Color(0.05, 0.04, 0.03), "bright": Color(0.32, 0.28, 0.2), "vein": 0.0, "rim": 0.0}, 5, true)

## A tail made of plates runs along the points, each plate a little smaller, and arrives plate by plate.
static func plates(k: Kit, label: String, points: Array[Vector3], big: float, small: float, hue: Array, at: float, run: float, gone: float) -> void:
	for index: int in points.size():
		var t: float = index / (points.size() - 1.0)
		var size: float = lerpf(big, small, t)
		var plate: MeshInstance3D = k.crystal(label + str(index), size * 1.3, size, 410 + index * 3, skin(hue, 0.9 + 0.2 * (index % 2)), 7, true)
		plate.position = points[index]
		if index > 0:
			plate.quaternion = Quaternion(Vector3.UP, (points[index] - points[index - 1]).normalized())
		k.curve(plate, "scale", [[0, Styles.HIDDEN], [at + t * run, Styles.HIDDEN, 0.4], [at + t * run + 0.04, Vector3.ONE * 1.15], [at + t * run + 0.08, Vector3.ONE]])
		k.param(plate, "dissolve", [[0, 0.0], [gone, 0.0], [gone + 0.22, 1.05]])

static func bow_of(from: Vector3, top: Vector3, to: Vector3, steps: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for step: int in steps:
		var t: float = step / (steps - 1.0)
		points.append(from.lerp(top, t).lerp(top.lerp(to, t), t))
	return points

## A long body with a head that strikes at the end of it. Used for real snakes and for venom that moves like one.
static func snake(k: Kit, m: Dictionary, label: String, points: Array[Vector3], thick: float, at: float, run: float, gone: float) -> void:
	Styles.cord(k, label, points, thick, m["solid"], at, run, gone, {"energy": 1.15})
	var tip: Vector3 = points[-1]
	var back: Vector3 = (points[-3] - tip).normalized()
	for half: int in 2:
		var jaw: Vector3 = (back + Vector3.UP * (0.75 if half == 0 else -0.6)).normalized()
		tusk(k, label + "Jaw" + str(half), tip, jaw, thick * 4.2, thick * 1.5, m["solid"], at + run * 0.92, gone - 0.04, 0.1)
	Swarms.welt(k, m, label + "Bite", tip, at + run, thick * 3.4)

# Snakes and lizards

## Serpentfolk: their venom is a snake itself. It winds from the hip to the throat, rears and bites.
static func serpent_coil(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.8, 1.1, 0.45)
	var points: Array[Vector3] = round_body(0.35, 1.2, 0.36, 1.7, 2.2)
	points.append(points[-1] + Vector3.UP * 0.22 + FRONT * 0.18)
	points.append(spot(0.04, 1.32, 0.3))
	snake(k, m, "Coil", points, 0.066, 0.0, 0.42, 0.82)
	Swarms.drip(k, m, "Venom", spot(0.02, 1.25), 0.44, 9, 0.05)

## Compsognathus: it is tiny and quick. Small bites hop up one leg, and the flesh there goes numb and pale.
static func tiny_pecks(k: Kit, m: Dictionary, look: Dictionary) -> void:
	for index: int in 6:
		var at: float = 0.02 + index * 0.075
		var place: Vector3 = spot(0.14 - index % 2 * 0.2, 0.22 + index * 0.13)
		for half: int in 2:
			tusk(k, "Peck%d%d" % [index, half], place, FRONT + RIGHT * (0.7 if index % 2 == 0 else -0.7) + Vector3.UP * (0.8 - half * 1.6), 0.15, 0.04, Swarms.ENAMEL, at, at + 0.16)
		Swarms.welt(k, m, "Numb" + str(index), place, at + 0.02, 0.13)

## Giant viper and viper: two long hollow fangs swing down from the roof of its mouth, and the venom sprays past them.
static func viper_fangs(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.7, 1.0, 0.45)
	var wound: Vector3 = spot(0, 0.95)
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		tusk(k, "Fang" + str(half), wound + RIGHT * side * 0.12, FRONT * 0.7 + Vector3.UP + RIGHT * side * 0.15, 0.46, 0.055, Swarms.ENAMEL, 0.07, 0.34, 0.3)
		Swarms.drip(k, m, "Run" + str(half), wound + RIGHT * side * 0.12, 0.12 + half * 0.05, 8, 0.03)
	splash_out(k, m, "Spray", 14, 0.07, wound, FRONT + Vector3.UP * 0.4, Vector2(1.0, 2.6), {"spread": 50.0})
	Extras.veins(k, m, look, Vector3.UP * 0.92, 0.16, 7, 0.5)

## Giant monitor lizard: thick ropes of spit hang from the bite, stretch and drop.
static func drool(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.7, 1.1, 0.4)
	for index: int in 5:
		var top: Vector3 = spot(-0.24 + index * 0.12, 0.98 + 0.07 * sin(index * 2.0))
		var points: Array[Vector3] = []
		for step: int in 10:
			var t: float = step / 9.0
			points.append(top + Vector3.DOWN * t * (0.4 + index % 3 * 0.17) + RIGHT * sin(t * 4.0 + index) * 0.02)
		Styles.cord(k, "Rope" + str(index), points, 0.045 + index % 2 * 0.018, m["solid"], index * 0.035, 0.5, 0.72, {"energy": 1.2})
	Forms.puffs(k, m, "Froth", 9, 0.02, 0.6, Vector2(0.12, 0.26), {"radius": 0.16, "offset": spot(0, 1.0), "spread": 60.0, "speed": Vector2(0.1, 0.4), "burst": 0.7}, 0.75)
	Swarms.drip(k, m, "Drops", spot(0, 0.6), 0.45, 9, 0.2)

## Medusa: the snakes of her hair come from every side and bite in turn.
static func snake_nest(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.8, 1.1, 0.5)
	var ends: Array[Vector3] = [spot(-0.16, 1.2), spot(0.17, 1.02), spot(-0.08, 0.72), spot(0.12, 0.5), spot(0.0, 1.38)]
	for index: int in 5:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var points: Array[Vector3] = []
		var from: Vector3 = RIGHT * side * (0.95 - index * 0.06) + Vector3.UP * (1.75 - index * 0.26) + FRONT * 0.35
		for step: int in 16:
			var t: float = step / 15.0
			points.append(from.lerp(ends[index], t) + Vector3.UP * sin(t * TAU * 1.4 + index) * 0.1 * (1.0 - t))
		snake(k, m, "Hair" + str(index), points, 0.045, index * 0.075, 0.16, 0.7 + index * 0.03)

# Tails

## Giant scorpion: the plated tail arches over from behind and the sting drops between neck and shoulder.
static func scorpion_hook(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.8, 1.1, 0.45)
	var wound: Vector3 = spot(0.08, 1.2, 0.2)
	var points: Array[Vector3] = bow_of(RIGHT * -0.85 + Vector3.UP * 0.5, RIGHT * -0.7 + Vector3.UP * 3.0, wound + Vector3.UP * 0.34, 11)
	plates(k, "Tail", points, 0.24, 0.13, m["solid"], 0.0, 0.1, 0.62)
	tusk(k, "Sting", wound, Vector3.UP + RIGHT * -0.2, 0.38, 0.09, m["solid"], 0.17, 0.6, 0.0)
	star(k, m, "Stab", 1.0, spot(0, 1.2), 0.17, 5.0)
	Swarms.welt(k, m, "Lump", wound, 0.22, 0.28)
	Swarms.drip(k, m, "Venom", wound, 0.22, 10, 0.05)

## Manticore: the tail whips once round the waist, and the barb at its end goes in at the back of it.
static func tail_lash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.9, 1.1, 0.45)
	plates(k, "Tail", round_body(0.62, 1.05, 0.42, 0.92, 2.9, 15), 0.19, 0.11, m["solid"], 0.0, 0.2, 0.64)
	var wound: Vector3 = round_body(0.62, 1.05, 0.42, 1.0, 2.9, 15)[-1]
	Swarms.welt(k, m, "Barb", wound, 0.24, 0.3)
	for ring: int in 3:
		Moves.ring(k, m, "Burn" + str(ring), 0.9 + ring * 0.12, 0.26 + ring * 0.12, 0.3, 0.55, 0.3, 0.05)
	Swarms.drip(k, m, "Venom", spot(0, 0.95), 0.26, 10, 0.2)

## Wyvern: one long spike runs clean through, and the venom bursts out of the far side.
static func tail_spur(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.9, 1.1, 0.5)
	var through: Vector3 = RIGHT * 0.55 + Vector3.UP * 0.78
	tusk(k, "Spur", through, -RIGHT + Vector3.UP * 0.45, 1.35, 0.12, m["solid"], 0.07, 0.5, 0.08)
	star(k, m, "Out", 1.0, spot(0.45, 0.8), 0.08, 6.0)
	Forms.puffs(k, m, "Gout", 12, 0.08, 0.6, Vector2(0.2, 0.46), {"radius": 0.08, "offset": through, "direction": RIGHT + Vector3.DOWN * 0.25, "spread": 22.0, "speed": Vector2(1.0, 2.6), "damping": Vector2(3, 5), "burst": 0.8}, 0.75)
	splash_out(k, m, "Spray", 16, 0.08, through, RIGHT, Vector2(1.6, 3.6))
	Extras.veins(k, m, look, Vector3.UP * 0.95, 0.16, 5, 0.45)

## Jungle drake: the tail stabs like a sewing needle, three holes in a row from above.
static func stabbing(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.8, 1.1, 0.45)
	for index: int in 3:
		var at: float = 0.06 + index * 0.15
		var wound: Vector3 = spot(-0.18 + index * 0.18, 1.18 - index * 0.2)
		tusk(k, "Stab" + str(index), wound, Vector3.UP * 1.0 + RIGHT * (0.5 - index * 0.5) + FRONT * 0.3, 0.85, 0.09, m["solid"], at, at + 0.07, 0.0)
		star(k, m, "Prick" + str(index), 0.7, spot(-0.18 + index * 0.18, wound.y), at, 5.0)
		Swarms.welt(k, m, "Hole" + str(index), wound, at + 0.04, 0.17)
		Swarms.drip(k, m, "Run" + str(index), wound, at + 0.05, 6, 0.04)

## Imp: its thin tail draws a loop in the air to mock them, then pricks with the barb. The spot smokes like a brand.
static func imp_tail(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var points: Array[Vector3] = []
	for step: int in 34:
		var t: float = step / 33.0
		var angle: float = -PI * 0.5 + t * TAU * 1.25
		points.append(spot(-0.9 + t * 0.9, 1.75 - t * 0.68, 0.32) + (RIGHT * cos(angle) + HIGH * sin(angle)) * 0.26 * sin(t * PI))
	snake(k, m, "Tail", points, 0.024, 0.0, 0.26, 0.62)
	Moves.ring(k, m, "Brand", 1.07, 0.28, 0.08, 0.34, 0.4, 0.06)
	Forms.puffs(k, Shapes.material("fire"), "Scorch", 10, 0.27, 0.6, Vector2(0.12, 0.28), {"radius": 0.07, "offset": spot(0, 1.08, 0.36), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.4, 1.1), "burst": 0.4}, 0.8)

# Many legs

## Giant ant: it stings from under its own belly, up into the ribs. A ring of hot pimples comes up round the hole.
static func ant_fire(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.7, 1.1, 0.45)
	var wound: Vector3 = spot(0, 0.86)
	tusk(k, "Sting", wound, Vector3.DOWN + FRONT * 0.35, 0.5, 0.11, m["solid"], 0.06, 0.24, -0.15)
	star(k, m, "Prick", 0.8, spot(0, 0.86), 0.06, 5.0)
	for index: int in 8:
		var angle: float = index * TAU / 8.0
		Swarms.welt(k, m, "Pimple" + str(index), wound + (RIGHT * cos(angle) + HIGH * sin(angle)) * 0.22, 0.14 + index * 0.04, 0.095)

## Giant centipede: its many legs run up round the body two by two, and the pincers close at the neck.
static func leg_march(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var path: Array[Vector3] = round_body(0.18, 1.18, 0.33, 1.75, 0.4, 23)
	Styles.cord(k, "Back", path, 0.06, m["solid"], 0.0, 0.42, 0.78, {"energy": 1.0})
	for index: int in range(1, 22):
		var out: Vector3 = Vector3(path[index].x, 0, path[index].z).normalized()
		for half: int in 2:
			var side: Vector3 = HIGH * (0.16 if half == 0 else -0.16)
			var leg: Array[Vector3] = [path[index], path[index] + side * 0.6 + out * 0.07, path[index] + side - out * 0.03]
			Styles.cord(k, "Leg%d%d" % [index, half], leg, 0.018, m["solid"], index * 0.018, 0.05, 0.76, {"energy": 1.0})
	for half: int in 2:
		tusk(k, "Pincer" + str(half), path[-1], Vector3.UP * (0.7 - half * 1.4) + FRONT, 0.2, 0.04, m["solid"], 0.44, 0.74)
	Swarms.welt(k, m, "Bite", path[-1], 0.46, 0.2)

## Lizardfolk scout: a feathered dart stands in the neck and the venom spreads from its point.
static func blowdart(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var wound: Vector3 = spot(-0.05, 1.22)
	var way: Vector3 = (-RIGHT + FRONT * 0.45 + Vector3.UP * 0.12).normalized()
	tusk(k, "Dart", wound, way, 0.5, 0.022, Swarms.ENAMEL, 0.03, 0.78, 0.0)
	for index: int in 4:
		var angle: float = index * TAU / 4.0 + 0.4
		var side: Vector3 = (way.cross(Vector3.UP).normalized() * cos(angle) + HIGH * sin(angle))
		tusk(k, "Feather" + str(index), wound + way * 0.4, way + side * 0.55, 0.24, 0.06, Shapes.material("blood")["light"], 0.03, 0.78, 0.0)
	star(k, m, "Prick", 0.55, spot(-0.05, 1.22), 0.03, 4.0)
	Extras.veins(k, m, look, wound - FRONT * 0.24 - Vector3.UP * 0.06, 0.1, 7, 0.5)
	Swarms.drip(k, m, "Run", wound, 0.16, 6, 0.03)

## Giant tarantula: eight hairy legs reach round them from behind, knees high, and its hairs fill the air.
static func tarantula_grip(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.9, 1.1, 0.4)
	for index: int in 8:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var row: int = index / 2
		var base: Vector3 = Vector3.UP * 0.85 - FRONT * 0.25
		var foot: Vector3 = Vector3.UP * 0.85 + RIGHT * side * (0.1 + row % 2 * 0.06) + HIGH * (0.42 - row * 0.28) + TOWARD * 0.42
		var knee: Vector3 = base + RIGHT * side * (0.62 + 0.1 * sin(row * 1.4)) + HIGH * (0.78 - row * 0.36) + TOWARD * 0.12
		var points: Array[Vector3] = [base, base.lerp(knee, 0.5) + HIGH * 0.07, knee, knee.lerp(foot, 0.35) + RIGHT * side * 0.07, knee.lerp(foot, 0.7) + RIGHT * side * 0.02, foot]
		var leg: MeshInstance3D = limb(k, "Leg" + str(index), points, 0.07, 0.022, [m["solid"][0] * 0.6, (m["solid"][0] as Color).lerp(m["solid"][1], 0.45), m["solid"][1]])
		var at: float = index * 0.014
		k.curve(leg, "scale", [[0, Vector3(1.35, 1.05, 1.35)], [at + 0.02, Vector3(1.35, 1.05, 1.35), 2.0], [at + 0.12, Vector3.ONE], [0.3, Vector3(1.1, 1, 1.1)], [0.4, Vector3(0.94, 1, 0.94)], [0.62, Vector3.ONE]])
		k.param(leg, "dissolve", [[0, 1.05], [0.05, 0.0], [0.64, 0.0], [0.88, 1.05]])
	k.emit("Hairs", 30, 0.1, 0.9, Vector2(0.06, 0.16), k.motes(3, m["solid"][2], m["light"][2], 1.1), {"from": "shell", "radius": 0.45, "offset": Vector3(0, 0.95, 0), "spread": 180.0, "speed": Vector2(0.2, 0.8), "gravity": Vector3(0, -0.7, 0), "turbulence": 0.8, "stretch": 4.0, "spin": false, "burst": 0.6, "scale": FLYING})
	Swarms.welt(k, m, "Bite", spot(0, 1.05), 0.12, 0.2)

## Hunting spider: under the skin its venom spreads as a web, spokes first and then the rings.
static func skin_web(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.7, 1.1, 0.4)
	var hub: Vector3 = spot(0, 0.98, 0.32)
	var rim: Array[Vector3] = []
	for index: int in 8:
		var angle: float = index * TAU / 8.0 + 0.2
		rim.append((RIGHT * cos(angle) * 0.36 + HIGH * sin(angle) * 0.5))
	for half: int in 2:
		tusk(k, "Fang" + str(half), hub + RIGHT * (half * 0.14 - 0.07), FRONT + Vector3.UP * 0.9 + RIGHT * (half - 0.5), 0.28, 0.05, m["solid"], 0.05, 0.2)
	for index: int in 8:
		var spoke: Array[Vector3] = [hub, hub + rim[index] * 0.5, hub + rim[index]]
		Styles.cord(k, "Spoke" + str(index), spoke, 0.016, m["light"], 0.08, 0.14, 0.76, {"energy": 1.3})
	for lap: int in 3:
		var points: Array[Vector3] = []
		for step: int in 17:
			points.append(hub + (rim[step / 2 % 8] if step % 2 == 0 else (rim[step / 2 % 8] + rim[(step / 2 + 1) % 8]) * 0.42) * (0.36 + lap * 0.3))
		Styles.cord(k, "Lap" + str(lap), points, 0.013, m["light"], 0.16 + lap * 0.08, 0.16, 0.76, {"energy": 1.2})

## Web lurker: six red eyes open over them in the dark, then the fangs come down.
static func many_eyes(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.8, 1.1, 0.4)
	Forms.puffs(k, Shapes.material("shadow"), "Dark", 12, 0.0, 0.8, Vector2(0.3, 0.6), {"radius": 0.22, "offset": Vector3(0, 1.75, 0), "spread": 180.0, "speed": Vector2(0.1, 0.3), "burst": 0.9}, 0.6)
	for index: int in 6:
		var at: float = 0.02 + index / 2 * 0.05
		var eye: MeshInstance3D = k.halo("Eye" + str(index), 0.065, 0.0, Color(0.9, 0.05, 0.06), Color(1.0, 0.7, 0.5), 2.6, [[0, 0.0], [at, 0.0], [at + 0.04, 1.8], [0.5, 1.6], [0.54, 0.1], [0.58, 1.6], [0.8, 0.0]], 1.2, 0.0, 1.0)
		eye.position = spot((index % 2 * 2 - 1) * (0.09 + index / 2 * 0.07), 1.68 + index / 2 * 0.1, 0.3)
	for half: int in 2:
		var tip: Vector3 = spot(half * 0.24 - 0.12, 1.15)
		tusk(k, "Fang" + str(half), tip, Vector3.UP + RIGHT * (half - 0.5) * 0.5, 0.5, 0.08, Swarms.ENAMEL, 0.24, 0.6, 0.0)
		Swarms.welt(k, m, "Hole" + str(half), tip, 0.26, 0.17)
		Swarms.drip(k, m, "Run" + str(half), tip, 0.28, 8, 0.03)

## Giant wasp: black and yellow rings close on the sting and throb there, harder each time.
static func wasp_throb(k: Kit, m: Dictionary, look: Dictionary) -> void:
	glow(k, m, 0.8, 1.1, 0.5)
	var black: Dictionary = {"light": [Color(0.05, 0.03, 0.02), Color(0.14, 0.09, 0.04), Color(0.4, 0.28, 0.1)], "solid": m["solid"]}
	tusk(k, "Sting", spot(0, 1.0), RIGHT * -0.6 + Vector3.UP * 0.9 + FRONT * 0.3, 0.5, 0.06, m["solid"], 0.05, 0.24, 0.35)
	for beat: int in 3:
		var at: float = 0.1 + beat * 0.21
		for ring: int in 2:
			Moves.ring(k, m if ring == 0 else black, "Throb%d%d" % [beat, ring], 1.0 + ring * 0.09 - 0.05, at + ring * 0.05, 0.62 + beat * 0.08, 0.3, 0.2, 0.08)
		star(k, m, "Pain" + str(beat), 0.7 + beat * 0.2, spot(0, 1.0), at + 0.14, 7.0)
	Swarms.welt(k, m, "Lump", spot(0, 1.0), 0.12, 0.26)
