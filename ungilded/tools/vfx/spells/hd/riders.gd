extends RefCounted
## What a monster's Strike leaves on the one it hits: a broken mirror round the head, sickness, a shroud, an injection, a grave,
## larvae. Same contract as feats.gd: it starts on contact and +z points away from the one who strikes.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Rushes = preload("res://tools/vfx/spells/hd/rushes.gd")
const GRAVE: int = 21
const LARVA: int = 22
const EYE: int = 24
const SKULL: int = 26
const WAIL: int = 39
const VESCAVOR: int = 62

## Shards of a mirror turn round the head, each with a face in it, and break.
static func mindlash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var flesh: Dictionary = Shapes.material("flesh")
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.2, 1.5, 0.9)
	Feats.cut(k, flesh, "Whip", 3.2, 1.05, 0.0, 0.08, 0.05, {"tilt": -0.5, "flip": 1.0, "width": 0.3, "reach": 1.1, "through": 0.4, "follow": 2})
	Feats.spark(k, flesh, "Slap", 1.9, 1.05, 0.02, 8.0)
	Feats.spark(k, m, "Crack", 1.6, 1.5, 0.12, 13.0)
	var random: RandomNumberGenerator = Styles.dice(look, 121)
	var ring: Node3D = Styles.pivot(k, "Ring")
	ring.position.y = 1.5
	k.curve(ring, "rotation", [[0, Vector3(0.12, 0, 0), 0.5], [0.4, Vector3(0.12, 1.4, 0)], [1.25, Vector3(-0.08, 2.5, 0.06)]])
	for index: int in 6:
		var angle: float = index * TAU / 6.0
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var size: Vector2 = Vector2(0.44, random.randf_range(0.6, 0.8))
		var high: float = random.randf_range(-0.16, 0.16)
		var at: float = 0.12 + index * 0.02
		var breaks: float = 0.9 + index * 0.035
		var glass: MeshInstance3D = k.add("Shard" + str(index), Styles.quad(size), k.shader("pane", Styles.lit(m).merged({"size": size, "shift": index * 0.37, "energy": 1.4})), ring)
		glass.rotation = Vector3(0, -angle + PI * 0.5, random.randf_range(-0.35, 0.35))
		var home: Vector3 = way * 0.66 + Vector3.UP * high
		k.curve(glass, "position", [[0, way * 0.1], [at, way * 0.1, 0.4], [at + 0.14, home * 1.12], [at + 0.24, home], [breaks, home], [breaks + 0.25, home * 1.3]])
		k.curve(glass, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN, 0.5], [at + 0.12, Vector3.ONE]])
		k.param(glass, "amount", [[0, 0.0], [at, 0.0], [at + 0.04, 1.0], [breaks + 0.3, 1.0]])
		k.param(glass, "glint", [[0, -0.4], [0.3 + index * 0.08, -0.4], [0.55 + index * 0.08, 1.7]])
		k.param(glass, "broken", [[0, 0.0], [breaks, 0.0], [breaks + 0.25, 1.05]])
		if index % 2 == 0:
			var face: MeshInstance3D = Moves.picture(k, m, "Face" + str(index), [WAIL, SKULL, EYE][index / 2], 0.42, [[0, way * 0.1], [at, way * 0.1, 0.4], [at + 0.14, home * 1.2], [breaks, home * 1.1]], [[0, 0.0], [at + 0.06, 0.0], [at + 0.16, 1.0], [breaks - 0.05, 0.9], [breaks + 0.05, 0.0]], {"energy": 1.5, "recolour": 1.0})
			k.hang(face, ring)
	Feats.spark(k, m, "Break", 1.8, 1.5, 0.95, 11.0)
	k.emit("Slivers", 34, 0.93, 0.55, Vector2(0.1, 0.26), k.motes(2, p[1], Color(1, 1, 1), 2.0), {"from": "ring", "radius": 0.7, "inner": 0.5, "height": 0.5, "offset": Vector3(0, 1.5, 0), "speed": Vector2(1.0, 2.6), "gravity": Vector3(0, -7, 0), "turn": 400.0, "burst": 0.7})

## A wet slap that leaves slime hanging off the body, and the head goes round.
static func slap(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.3, 1.5, 0.8)
	Feats.cut(k, Shapes.material("flesh"), "Swing", 3.6, 0.95, 0.0, 0.09, 0.06, {"tilt": -0.35, "flip": 1.0, "width": 0.6, "reach": 1.1, "through": 0.4, "follow": 2, "energy": 1.1})
	Feats.spark(k, m, "Hit", 2.2, 1.0, 0.03, 9.0)
	Forms.puffs(k, m, "Goo", 26, 0.03, 0.55, Vector2(0.3, 0.75), {"radius": 0.2, "offset": Vector3(0, 1.0, 0), "direction": Vector3(0, 0.5, 1), "spread": 55.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -9, 0), "burst": 0.95}, 0.95)
	k.emit("Drops", 34, 0.03, 0.7, Vector2(0.09, 0.24), k.motes(0, p[1], p[2], 1.5), {"radius": 0.25, "offset": Vector3(0, 1.0, 0), "direction": Vector3(0, 0.5, 0.8), "spread": 60.0, "speed": Vector2(2.2, 5.2), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + 0.3
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle)) * 0.36
		var top: float = 0.75 + (index * 5 % 6) * 0.11
		var points: Array[Vector3] = []
		for step: int in 9:
			var t: float = step / 8.0
			points.append(out * (1.0 + 0.12 * sin(t * 6.0 + index)) + Vector3.UP * (top - t * (0.42 + (index % 3) * 0.12)))
		Styles.cord(k, "Hang" + str(index), points, 0.05, m["solid"], 0.12 + index * 0.03, 0.5, 1.15, {"energy": 1.15})
	Monsters.splat(k, m, "Pool", Vector3(0.1, 0, 0.3), 0.85, 0.2, 1.75)
	var turn: Node3D = Styles.pivot(k, "Turn")
	turn.position.y = 1.85
	k.curve(turn, "rotation", [[0, Vector3(0.3, 0, 0)], [1.7, Vector3(-0.25, -8.5, 0.3)]])
	for index: int in 2:
		var curl: Array[Vector3] = []
		for step: int in 21:
			var t: float = step / 20.0
			curl.append(Vector3(cos(t * TAU * 0.9 + index * PI), 0, sin(t * TAU * 0.9 + index * PI)) * (0.1 + t * 0.55))
		Styles.cord(k, "Curl" + str(index), curl, 0.085, m["solid"], 0.22, 0.25, 1.35, {"energy": 1.35}, turn)
	k.emit("Bubbles", 22, 0.25, 1.0, Vector2(0.14, 0.34), k.motes(0, p[1], p[2], 1.5), {"radius": 0.4, "offset": Vector3(0, 1.2, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(0.6, 1.4), "turbulence": 0.7, "burst": 0.2, "scale": [[0, 0.2], [0.75, 1.0], [0.88, 1.35], [0.92, 0.0], [1, 0.0]]})

## Darkness comes down over the body like a cloth, and the eye above it goes out.
static func shroud(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var dark: Color = Color(0.02, 0.012, 0.045)
	var dim: Color = Color(0.3, 0.22, 0.46)
	Shapes.floor_light(k, m, 1.4, 1.6, 0.9)
	# A creature that is a cloak folds itself round them.
	var wrap: bool = look.get("wrap", false)
	if wrap:
		Moves.ring(k, m, "Close", 0.95, 0.0, 2.0, 0.5, 0.26, 0.16)
	elif look.get("fist", false):
		for index: int in 5:
			var out: float = (index - 2) * 0.34
			Feats.cut(k, m, "Punch" + str(index), 2.0 - absf(out) * 0.7, 1.0, 0.0, 0.07, 0.06, {"straight": 1.0, "width": 0.13, "tilt": out, "through": -0.7, "follow": 1})
		Moves.ring(k, m, "Air", 0.95, 0.03, 0.4, 1.3, 0.25, 0.16)
	else:
		Feats.cut(k, m, "Swing", 4.2, 1.0, 0.0, 0.09, 0.08, {"tilt": -0.4, "flip": 1.0, "width": 0.4, "reach": 1.2, "through": 0.4, "follow": 2, "energy": 1.2})
	Feats.spark(k, m, "Hit", 2.3, 1.0, 0.02, 12.0)
	Feats.chips(k, m, "Chips", 0.02, 24, 1.0)
	k.mark("Dark", 1.2, dark, p[1], 1.0, [[0, 0.0], [0.3, 0.0], [0.5, 1.0], [1.3, 0.95], [1.75, 0.0]], [[0, 0.0], [0.4, 1.2], [1.2, 0.5], [1.6, 0.0]], {"cover": 0.95, "grain": 0.5})
	var cloth: MeshInstance3D = k.add("Cloth", drape(11, 1.72, 0.62), k.shader("crystal", {"dark": dark, "mid": Color(0.09, 0.055, 0.16), "bright": Color(0.36, 0.27, 0.55), "vein": 0.12, "rim": 0.5}))
	cloth.position.y = 2.06
	k.curve(cloth, "scale", [[0, Styles.HIDDEN], [0.13, Styles.HIDDEN], [0.14, Vector3(0.55, 0.06, 0.55), 1.7], [0.3, Vector3(0.9, 1.08, 0.9)], [0.38, Vector3(1.12, 0.95, 1.12)], [0.5, Vector3.ONE], [1.2, Vector3(1.04, 0.98, 1.04)]])
	k.curve(cloth, "rotation", [[0, Vector3(0, -0.5, 0)], [0.35, Vector3.ZERO, 0.5], [1.3, Vector3(0, 0.3, 0)]])
	k.param(cloth, "dissolve", [[0, 0.0], [0.8, 0.0], [1.3, 1.05]])
	k.emit("Fall", 36, 0.12, 0.6, Vector2(0.35, 0.75), Rushes.fog(k, dark, dim, 0.85), {"from": "ring", "radius": 0.35, "height": 0.2, "offset": Vector3(0, 2.1, 0), "direction": Vector3.DOWN, "spread": 12.0, "speed": Vector2(2.2, 3.6), "damping": Vector2(1, 2), "burst": 0.5, "scale": [[0, 0.3], [0.4, 1.0], [1, 0.7]]})
	k.emit("Hem", 30, 0.4, 1.0, Vector2(0.45, 0.95), Rushes.fog(k, dark, dim, 0.8), {"from": "ring", "radius": 0.55, "inner": 0.4, "offset": Vector3(0, 0.2, 0), "spread": 18.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(0.5, 1.2), "radial_curve": [[0, 1.0], [0.5, 0.2], [1, 0.0]], "burst": 0.5, "scale": [[0, 0.3], [0.35, 1.0], [1, 1.1]]})
	if wrap:
		return
	var eye: MeshInstance3D = Moves.picture(k, m, "Eye", EYE, 0.8, [[0, Vector3(0, 2.2, 0)], [0.3, Vector3(0, 2.2, 0)], [1.3, Vector3(0, 2.3, 0)]], [[0, 0.0], [0.24, 0.0], [0.34, 1.0], [1.05, 1.0], [1.25, 0.0]], {"energy": 1.5, "camera_pull": 1.2})
	k.curve(eye, "scale", [[0, Vector3(1, 1, 1)], [0.72, Vector3.ONE, 1.6], [0.98, Vector3(1.12, 0.07, 1)], [1.25, Vector3(0.6, 0.04, 1)]])

## A cloth that hangs from one point: folds that widen downward and a torn hem.
static func drape(folds: int, high: float, wide: float) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = folds * 2
	var rows: int = 7
	for row: int in rows:
		for side: int in sides:
			for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var around: int = (side + corner[1]) % sides
				var t: float = float(row + corner[0]) / rows
				var ends: float = high * (1.0 - 0.13 * float(around * 5 % 4) / 3.0 - (0.16 if around % 2 == 0 else 0.0))
				var out: float = wide * (0.1 + 0.9 * pow(t, 0.5)) * (1.0 + (0.16 if around % 2 == 0 else -0.16) * t)
				surface.set_uv(Vector2(0, t))
				surface.add_vertex(Vector3(cos(around * TAU / sides) * out, -ends * pow(t, 1.25), sin(around * TAU / sides) * out))
	surface.generate_normals()
	return surface.commit()

## A needle goes in and what it held spreads under the skin. The material is what the needle held.
static func inject(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.3, 1.5, 0.9)
	var spot: Vector3 = Vector3(0, 0.98, 0)
	Feats.cut(k, Shapes.material("steel"), "Stab", 2.4, 0.98, 0.0, 0.04, 0.05, {"straight": 1.0, "width": 0.07, "through": 0.25, "follow": 1})
	Feats.spark(k, m, "Hit", 1.6, 0.98, 0.03, 8.0)
	# Three pushes of the plunger, each running further out along the veins.
	for index: int in 3:
		Feats.spark(k, m, "Push" + str(index), 0.9 + index * 0.35, 0.98, 0.12 + index * 0.13, 6.0)
	Swarms.welt(k, m, "Welt", spot, 0.08, 0.36)
	# Veins: each runs out from the needle and forks. They keep to the body, which is taller than it is wide.
	for index: int in 7:
		var way: float = index * TAU / 7.0 + [0.1, -0.2, 0.15, 0.0, -0.12, 0.2, -0.05][index]
		var end: Vector2 = Vector2(cos(way) * 0.3, sin(way) * (0.62 if sin(way) > 0.0 else 0.72)) * [1.0, 0.85, 0.95, 1.0, 0.85, 1.0, 0.9][index]
		var at: float = 0.1 + (index % 3) * 0.09
		vein(k, m, "Vein" + str(index), Vector2.ZERO, end, at, 0.2, 0.8, 0.03)
		vein(k, m, "Fork" + str(index), end * 0.55, end * 0.55 + end.rotated(0.75 if index % 2 == 0 else -0.75) * 0.42, at + 0.14, 0.16, 0.62, 0.02)
	k.halo("Within", 0.8, 0.95, p[1], p[2], 1.2, [[0, 0.0], [0.12, 0.4], [0.5, 1.3], [0.7, 0.8], [0.9, 1.1], [1.4, 0.0]], 2.0, 0.0, 0.8)
	Forms.accent(k, m, "Out", 0.42, 0.5, 1.1, 24)
	Swarms.drip(k, m, "Run", spot, 0.1, 12, 0.1)

## A line on the body from one place to another, in metres across and up from the middle of the chest as the camera sees it.
static func vein(k: Kit, m: Dictionary, label: String, from: Vector2, to: Vector2, at: float, run: float, stay: float, wide: float) -> void:
	var long: float = maxf(0.12, from.distance_to(to))
	Feats.cut(k, m, label, long, 0.98, at, run, stay, {"straight": 1.0, "width": wide * 2.0 / long, "tilt": (to - from).angle(), "slide": (from + to) * 0.5, "energy": 1.5, "camera_pull": 1.05, "cells": maxf(8.0, long * 40.0)})

## Jelly strikes, and a grave comes up behind the one it cursed.
static func graven(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var jelly: Dictionary = Shapes.material("amber")
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.7, 0.9)
	Feats.cut(k, jelly, "Swing", 3.2, 0.95, 0.0, 0.08, 0.05, {"tilt": -0.3, "flip": 1.0, "width": 0.5, "reach": 1.1, "through": 0.4, "follow": 2, "energy": 1.1})
	Feats.spark(k, jelly, "Hit", 2.0, 0.95, 0.02, 9.0)
	k.emit("Drops", 28, 0.02, 0.65, Vector2(0.09, 0.24), k.motes(0, jelly["light"][1], jelly["light"][2], 1.5), {"radius": 0.25, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.5, 0.8), "spread": 60.0, "speed": Vector2(2.0, 4.8), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.mark("Earth", 1.0, Color(0.05, 0.035, 0.05), p[1], 1.4, [[0, 0.0], [0.16, 0.0], [0.24, 1.0], [1.35, 0.95], [1.75, 0.0]], [[0, 0.0], [0.2, 1.8], [1.2, 0.7], [1.6, 0.0]], {"cover": 0.95, "grain": 0.9, "radial": 0.5})
	var stone: MeshInstance3D = Moves.picture(k, m, "Grave", GRAVE, 1.25, [[0, Vector3(0, 0.6, 0)], [0.2, Vector3(0, 0.6, 0), 0.4], [0.42, Vector3(0, 2.2, 0)], [0.5, Vector3(0, 2.1, 0)], [1.2, Vector3(0, 2.14, 0)], [1.5, Vector3(0, 2.4, 0)]], [[0, 0.0], [0.19, 0.0], [0.28, 1.0], [1.15, 1.0], [1.5, 0.0]], {"recolour": 0.0, "energy": 1.35})
	k.curve(stone, "scale", [[0, Vector3(0.8, 0.5, 1)], [0.2, Vector3(0.8, 0.5, 1)], [0.36, Vector3(0.92, 1.12, 1)], [0.5, Vector3.ONE]])
	k.halo("Pale", 0.95, 2.1, p[1], p[2], 1.3, [[0, 0.0], [0.3, 0.0], [0.45, 1.2], [1.1, 0.8], [1.45, 0.0]], 1.8, 0.35, 0.2)
	Feats.spark(k, m, "Knell", 1.7, 2.1, 0.44, 8.0)
	k.emit("Soil", 24, 0.18, 0.7, Vector2(0.1, 0.26), k.shader("glyph", Forms.glyphs(Blows.STONE, 1, [Color(0.1, 0.07, 0.08), Color(0.3, 0.22, 0.2), Color(0.55, 0.45, 0.4)])), {"from": "ring", "radius": 0.45, "offset": Vector3(0, 0.1, 0), "spread": 22.0, "speed": Vector2(2.4, 4.6), "gravity": Vector3(0, -12, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	for index: int in 5:
		var angle: float = index * TAU / 5.0
		var points: Array[Vector3] = []
		for step: int in 17:
			var t: float = step / 16.0
			var turned: float = angle + t * 2.6
			points.append(Vector3(cos(turned), 0, sin(turned)) * (0.7 - 0.3 * t) + Vector3.UP * (0.05 + t * 1.5))
		Styles.cord(k, "Wisp" + str(index), points, 0.04, [m["solid"][0], p[1], p[2]], 0.24 + index * 0.05, 0.4, 0.85 + index * 0.05, {"energy": 1.5})
	k.emit("Rise", 24, 0.3, 1.0, Vector2(0.35, 0.8), Rushes.fog(k, Color(0.03, 0.02, 0.05), Color(0.34, 0.26, 0.46), 0.7), {"from": "ring", "radius": 0.6, "offset": Vector3(0, 0.15, 0), "spread": 14.0, "speed": Vector2(0.5, 1.3), "burst": 0.4})

## A gob of mucus bursts over the body, strings of it fix the feet to the floor, and things move in it.
static func mired(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.5, 1.7, 0.9)
	Feats.spark(k, m, "Hit", 2.4, 0.95, 0.0, 10.0)
	Forms.puffs(k, m, "Burst", 34, 0.0, 0.6, Vector2(0.4, 0.95), {"radius": 0.25, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.3, 0.6), "spread": 75.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -9, 0), "burst": 0.95}, 0.95)
	k.emit("Drops", 36, 0.0, 0.7, Vector2(0.1, 0.26), k.motes(0, p[1], p[2], 1.6), {"radius": 0.25, "offset": Vector3(0, 1.0, 0), "direction": Vector3(0, 0.5, 0.6), "spread": 70.0, "speed": Vector2(2.4, 5.4), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	var random: RandomNumberGenerator = Styles.dice(look, 126)
	Monsters.splat(k, m, "Pool", Vector3.ZERO, 1.15, 0.08, 1.85)
	for index: int in 9:
		var angle: float = index * TAU / 9.0 + random.randf_range(-0.15, 0.15)
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var far: float = random.randf_range(0.75, 1.15)
		var top: float = random.randf_range(0.55, 1.35)
		var points: Array[Vector3] = []
		for step: int in 11:
			var t: float = step / 10.0
			points.append(out * lerpf(0.3, far, t) + Vector3.UP * (lerpf(top, 0.04, t) - 0.24 * sin(t * PI)))
		Styles.cord(k, "String" + str(index), points, random.randf_range(0.035, 0.075), m["solid"], 0.1 + index * 0.015, 0.16, 1.2, {"energy": 1.2})
		Monsters.splat(k, m, "Foot" + str(index), out * far, 0.28, 0.2 + index * 0.015, 1.8)
	for index: int in 5:
		var at: float = 0.3 + index * 0.06
		var spot: Vector3 = Vector3([-0.2, 0.16, 0.5, -0.65, 0.75][index], [0.62, 1.12, 0.18, 0.16, 0.2][index], [0.1, 0.1, 0.75, 0.45, -0.5][index])
		grub(k, "Larva" + str(index), 0.38, spot, at, 1.35, 0.11, 1.0 if index % 2 == 0 else -1.0)
	k.emit("Bubbles", 20, 0.3, 0.9, Vector2(0.1, 0.26), k.motes(0, p[1], p[2], 1.5), {"from": "ring", "radius": 0.8, "offset": Vector3(0, 0.1, 0), "spread": 10.0, "speed": Vector2(0.3, 0.9), "burst": 0.2, "scale": [[0, 0.1], [0.75, 1.0], [0.85, 1.35], [0.9, 0.0], [1, 0.0]]})

## A larva that sits on a spot and works its body: it bunches up and stretches out every beat seconds.
static func grub(k: Kit, label: String, size: float, spot: Vector3, at: float, gone: float, beat: float, side: float) -> MeshInstance3D:
	var one: MeshInstance3D = k.add(label, Styles.quad(Vector2.ONE * size), k.shader("glyph", Forms.glyphs(LARVA, 1, Shapes.material("bone")["solid"], 0.0, {"energy": 1.15, "camera_pull": 1.0, "mirror": side})))
	var places: Array = []
	var step: int = 0
	while at + step * beat < gone:
		var now: float = at + step * beat
		k.key(one, "material_override:shader_parameter/first", now, LARVA + step % 2, 1.0, true)
		places.append([now, spot + Vector3(0, 0.03 * (step % 2), 0)])
		step += 1
	k.curve(one, "position", places)
	k.curve(one, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.06, Vector3.ONE * 1.15], [at + 0.12, Vector3.ONE], [gone, Vector3.ONE], [gone + 0.15, Styles.HIDDEN]])
	return one

## What it spat goes off as light in the eyes. The eye above stays white and shuts.
static func scald(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var light: Dictionary = Shapes.material("light")
	var white: Color = Color(1, 1, 1)
	var head: Vector3 = Vector3(0, 1.4, 0)
	Shapes.floor_light(k, light, 1.8, 1.0, 1.3)
	Feats.spark(k, light, "Flash", 2.9, 1.4, 0.0, 14.0)
	Feats.spark(k, light, "Flash2", 2.0, 1.4, 0.07, 8.0)
	k.halo("Glare", 1.8, 1.4, light["light"][1], white, 2.2, [[0, 1.4], [0.08, 1.2], [0.3, 0.35], [0.8, 0.2], [1.2, 0.0]], 2.0, 0.6, 0.9)
	for index: int in 6:
		Feats.cut(k, light, "Ray" + str(index), 1.9 - (index % 2) * 0.6, 1.4, 0.0, 0.07, 0.06, {"straight": 1.0, "width": 0.06, "tilt": index * TAU / 6.0 + 0.3, "through": -0.75})
	Forms.puffs(k, m, "Splash", 22, 0.02, 0.5, Vector2(0.25, 0.55), {"radius": 0.15, "offset": head, "direction": Vector3(0, 0.3, 0.7), "spread": 70.0, "speed": Vector2(1.6, 3.8), "gravity": Vector3(0, -8, 0)}, 0.95)
	k.emit("Drops", 26, 0.02, 0.65, Vector2(0.09, 0.2), k.motes(0, p[1], p[2], 1.6), {"radius": 0.15, "offset": head, "direction": Vector3(0, 0.4, 0.6), "spread": 65.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	var eye: MeshInstance3D = Moves.picture(k, light, "Eye", EYE, 0.95, [[0, Vector3(0, 2.05, 0)], [0.14, Vector3(0, 2.05, 0)], [1.5, Vector3(0, 2.2, 0)]], [[0, 0.0], [0.14, 0.0], [0.24, 1.0], [1.15, 1.0], [1.45, 0.0]], {"energy": 1.8, "camera_pull": 1.2})
	k.curve(eye, "scale", [[0, Vector3.ONE], [0.2, Vector3.ONE * 1.25, 0.6], [0.34, Vector3.ONE], [0.6, Vector3.ONE], [0.66, Vector3(1.08, 0.1, 1)], [0.72, Vector3.ONE], [0.86, Vector3.ONE], [0.96, Vector3(1.1, 0.08, 1)], [1.45, Vector3(0.9, 0.05, 1)]])
	k.emit("Steam", 24, 0.12, 1.0, Vector2(0.3, 0.65), Rushes.fog(k, Color(0.5, 0.5, 0.46), white, 0.6), {"radius": 0.18, "offset": head, "direction": Vector3.UP, "spread": 18.0, "speed": Vector2(0.7, 1.7), "burst": 0.2, "scale": [[0, 0.3], [0.4, 1.0], [1, 1.2]]})
	Swarms.drip(k, m, "Tears", head, 0.2, 18, 0.14)

## Fat larvae hit the body. One bites in and swells while it feeds, the rest drop off.
static func suckle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var blood: Dictionary = Shapes.material("blood")
	var p: Array = m["light"]
	Shapes.floor_light(k, blood, 1.2, 1.7, 0.8)
	Feats.spark(k, m, "Hit", 1.9, 0.95, 0.0, 9.0)
	Forms.puffs(k, m, "Spit", 22, 0.0, 0.5, Vector2(0.3, 0.65), {"radius": 0.2, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.3, 0.7), "spread": 70.0, "speed": Vector2(1.6, 3.8), "gravity": Vector3(0, -9, 0)}, 0.95)
	k.emit("Drops", 24, 0.0, 0.65, Vector2(0.09, 0.22), k.motes(0, p[1], p[2], 1.5), {"radius": 0.2, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.5, 0.6), "spread": 65.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	for index: int in 5:
		var angle: float = index * TAU / 5.0 + 0.5
		var off: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (0.8 + (index % 2) * 0.35)
		var one: MeshInstance3D = grub(k, "Lost" + str(index), 0.42, off + Vector3.UP * 0.16, 0.34, 1.3 + index * 0.05, 0.13, 1.0 if index % 2 == 0 else -1.0)
		var body: MeshInstance3D = k.add("Flung" + str(index), Styles.quad(Vector2.ONE * 0.42), k.shader("glyph", Forms.glyphs(LARVA + index % 2, 1, Shapes.material("bone")["solid"], 0.0, {"energy": 1.15, "camera_pull": 1.0})))
		k.curve(body, "position", [[0, Vector3(0, 1.0, 0), 0.6], [0.15, Vector3(0, 1.35, 0) + off * 0.5, 1.6], [0.34, off + Vector3.UP * 0.16]])
		k.curve(body, "scale", [[0, Vector3.ONE], [0.35, Vector3.ONE], [0.37, Styles.HIDDEN]])
		one.position = off
	var mouth: Vector3 = Vector3(0.0, 0.88, 0.0)
	var fed: MeshInstance3D = grub(k, "Fed", 0.6, mouth, 0.02, 1.45, 0.14, 1.0)
	var swell: Array = [[0, Vector3.ONE * 0.8], [0.03, Vector3.ONE * 0.8]]
	for index: int in 4:
		var at: float = 0.2 + index * 0.28
		swell.append_array([[at, Vector3.ONE * (0.85 + index * 0.12)], [at + 0.08, Vector3(1.25, 0.9, 1) * (0.9 + index * 0.14), 0.5], [at + 0.18, Vector3.ONE * (0.9 + index * 0.13)]])
		Feats.spark(k, blood, "Bite" + str(index), 1.1 + index * 0.12, 0.95, at, 6.0)
		Swarms.drip(k, blood, "Blood" + str(index), Vector3(0, 0.85, 0), at, 9, 0.16)
	swell.append_array([[1.45, Vector3.ONE * 1.25], [1.6, Styles.HIDDEN]])
	k.curve(fed, "scale", swell)
	Swarms.welt(k, blood, "Welt", mouth, 0.2, 0.42)

## Spit that burns, and a red scent over it that calls others.
static func pheromone(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var acid: Dictionary = Shapes.material("acid")
	var p: Array = m["light"]
	var a: Array = acid["light"]
	Shapes.floor_light(k, acid, 1.4, 1.2, 0.9)
	Feats.spark(k, acid, "Hit", 2.2, 0.95, 0.0, 10.0)
	Forms.puffs(k, acid, "Splash", 26, 0.0, 0.55, Vector2(0.35, 0.8), {"radius": 0.2, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.3, 0.7), "spread": 70.0, "speed": Vector2(1.8, 4.2), "gravity": Vector3(0, -9, 0), "burst": 0.95}, 0.95)
	k.emit("Drops", 30, 0.0, 0.7, Vector2(0.09, 0.24), k.motes(0, a[1], a[2], 1.7), {"radius": 0.2, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.5, 0.6), "spread": 65.0, "speed": Vector2(2.2, 5.0), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	Monsters.splat(k, acid, "Pool", Vector3(0.1, 0, 0.25), 0.85, 0.12, 1.6)
	var scent: ShaderMaterial = Rushes.fog(k, m["solid"][0], (m["solid"][1] as Color).lerp(p[1], 0.6), 0.75)
	k.emit("Scent", 34, 0.2, 1.3, Vector2(0.5, 1.05), scent, {"from": "ring", "radius": 0.5, "inner": 0.15, "height": 0.8, "offset": Vector3(0, 0.6, 0), "direction": Vector3.UP, "spread": 22.0, "speed": Vector2(0.5, 1.3), "turbulence": 0.8, "burst": 0.4, "scale": [[0, 0.25], [0.4, 1.0], [1, 1.25]]})
	for index: int in 4:
		var angle: float = index * TAU / 4.0 + 0.4
		var points: Array[Vector3] = []
		for step: int in 19:
			var t: float = step / 18.0
			var turned: float = angle + t * 3.4
			points.append(Vector3(cos(turned), 0, sin(turned)) * (0.45 + 0.35 * t) + Vector3.UP * (0.4 + t * 1.75))
		Styles.cord(k, "Trail" + str(index), points, 0.045, [m["solid"][0], p[1], p[2]], 0.25 + index * 0.07, 0.45, 0.95 + index * 0.05, {"energy": 1.5})
	Swarms.pour(k, "Drawn", VESCAVOR, 5, 0.42, 0.95, Vector2(1.1, 2.0), 0.5, 1.0, 1.1)
	k.halo("Heat", 0.9, 1.0, p[1], p[2], 1.1, [[0, 0.0], [0.2, 0.2], [0.45, 1.1], [0.7, 0.6], [0.95, 1.0], [1.4, 0.0]], 2.0, 0.0, 0.7)

## The edge goes through what is wound round them: its two halves spring off and drop.
static func sever(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var steel: Dictionary = Shapes.material("steel")
	Shapes.floor_light(k, m, 1.3, 1.1, 0.9)
	Feats.cut(k, steel, "Edge", 3.6, 0.95, 0.0, 0.07, 0.12, {"tilt": -0.95, "flip": 1.0, "width": 0.16, "reach": 1.0, "through": 0.42, "follow": 2, "energy": 1.9, "camera_pull": 1.3})
	Feats.spark(k, steel, "Glint", 2.0, 0.95, 0.05, 10.0)
	for half: int in 2:
		var side: float = 1.0 if half == 0 else -1.0
		var points: Array[Vector3] = []
		for step: int in 25:
			var t: float = step / 24.0
			var angle: float = side * (0.5 + t * 6.2)
			points.append(Vector3(sin(angle) * (0.5 + 0.12 * t), side * 0.22 * t + 0.04 * sin(t * 9.0), cos(angle) * (0.5 + 0.12 * t)))
		var loose: Node3D = Styles.pivot(k, "Loose" + str(half))
		var home: Vector3 = Vector3(0, 0.95, 0)
		k.curve(loose, "position", [[0, home], [0.07, home, 0.5], [0.24, home + Vector3(0, 0.12 + side * 0.22, 0), 1.7], [0.52, Vector3(0, 0.12, 0)], [0.6, Vector3(0, 0.2, 0)], [0.68, Vector3(0, 0.1, 0)]])
		k.curve(loose, "scale", [[0, Vector3(0.86, 1, 0.86)], [0.07, Vector3(0.86, 1, 0.86), 0.4], [0.2, Vector3(1.4, 1.5, 1.4)], [0.52, Vector3(1.5, 0.4, 1.5)], [0.68, Vector3(1.55, 0.25, 1.55)]])
		k.curve(loose, "rotation", [[0, Vector3.ZERO], [0.07, Vector3.ZERO, 0.5], [0.52, Vector3(side * 0.25, side * -1.9, 0)], [0.68, Vector3(0, side * -2.0, 0)]])
		var cord: MeshInstance3D = k.add("Cord" + str(half), Blows.taper(points, 0.1, 0.03, 7), k.shader("crystal", Blows.facets(m["solid"])), loose)
		k.param(cord, "dissolve", [[0, 0.0], [0.95, 0.0], [1.3, 1.05]])
		# The cut end.
		Feats.spark(k, m, "End" + str(half), 1.1, 0.95 + side * 0.15, 0.08 + half * 0.03, 6.0)
	Forms.puffs(k, m, "Pulp", 16, 0.06, 0.45, Vector2(0.2, 0.45), {"radius": 0.3, "offset": Vector3(0, 0.95, 0), "spread": 70.0, "speed": Vector2(1.4, 3.2), "gravity": Vector3(0, -8, 0)}, 0.95)
	k.emit("Drops", 34, 0.06, 0.7, Vector2(0.09, 0.22), k.motes(0, m["light"][1], m["light"][2], 1.6), {"from": "ring", "radius": 0.45, "offset": Vector3(0, 0.95, 0), "spread": 50.0, "speed": Vector2(1.6, 4.2), "radial": Vector2(1.0, 2.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	Moves.ring(k, steel, "Free", 0.9, 0.09, 0.5, 1.7, 0.3, 0.12)
	Shapes.dust(k, "Dust", Blows.SHADE, Blows.DUST, 0.5, 0.8, 14, 0.45)
