extends RefCounted
## Shapes for the spells cast most often, so each of them is known at a glance. Same contract as forms.gd.
const Recipes: Script = preload("res://tools/vfx/spells/hd/recipes.gd")
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Rushes = preload("res://tools/vfx/spells/hd/rushes.gd")
const WHITE: Color = Color(1, 1, 1)

## Shown and hidden by hard steps, as lightning is. spans: [from, to] pairs.
static func flicker(k: Kit, node: Node3D, spans: Array) -> void:
	k.key(node, "visible", 0.0, false, 1.0, true)
	for span: Array in spans:
		k.key(node, "visible", float(span[0]), true, 1.0, true)
		k.key(node, "visible", float(span[1]), false, 1.0, true)

static func bolt_colours(p: Array) -> Array:
	return [(p[0] as Color).lerp(p[1], 0.35), p[1], WHITE]

static func arc(k: Kit, label: String, points: Array[Vector3], thick: float, hue: Array, parent: Node3D, energy: float = 1.6) -> MeshInstance3D:
	return k.add(label, Shapes.tube(points, thick, 8), k.shader("stroke", {"deep": hue[0], "tint": hue[1], "core": hue[2], "energy": energy}), parent)

## A flash that is not there at all before its moment.
static func glint(k: Kit, m: Dictionary, label: String, size: float, height: float, at: float, points: float) -> void:
	Feats.spark(k, m, label, size, height, at, points)
	k.param(k.root.get_node(label) as MeshInstance3D, "amount", [[at - 0.02, 0.0]])

## The snap of a finger: the target smoulders for a moment, then fire runs up round the body in a corkscrew.
static func kindle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.7, 1.5, 1.5)
	Feats.spark(k, m, "Snap", 1.5, 0.9, 0.0, 6.0)
	for index: int in 13:
		var t: float = index / 12.0
		var angle: float = 0.6 + t * TAU * 1.6
		var tongue: MeshInstance3D = k.column("Flame" + str(index), 0.85 - t * 0.2, 1.15 - t * 0.3, Recipes.fire_ramp(), 1.3, {"flame": 1.0, "shift": index * 0.31, "rise": 1.8, "top_fade": 0.6, "foot": 0.5})
		tongue.position = Vector3(cos(angle), 0, sin(angle)) * lerpf(0.72, 0.36, t) + Vector3.UP * t * 1.25
		var at: float = 0.05 + t * 0.26
		var gone: float = 0.8 + t * 0.35
		k.param(tongue, "amount", [[0, 0.0], [at, 0.0], [at + 0.04, 1.6], [at + 0.22, 1.1], [gone, 0.9], [gone + 0.3, 0.0]])
		k.param(tongue, "age", [[0, 0.0], [1.6, 2.2]])
		k.curve(tongue, "scale", [[0, Vector3(0.5, 0.1, 1)], [at, Vector3(0.5, 0.1, 1), 0.4], [at + 0.1, Vector3(1.1, 1.5, 1)], [at + 0.24, Vector3.ONE], [gone, Vector3(0.9, 0.9, 1)], [gone + 0.3, Vector3(0.4, 0.3, 1)]])
	k.halo("Heart", 1.1, 0.9, p[1], p[2], 1.2, [[0, 0.0], [0.05, 1.2], [0.3, 0.7], [0.9, 0.35], [1.3, 0.0]], 2.2, 0.2, 0.3)
	k.emit("Whirl", 40, 0.06, 0.75, Vector2(0.07, 0.18), k.motes(0, p[1], p[2], 2.6, 0.3), {"from": "ring", "radius": 0.6, "inner": 0.4, "height": 0.9, "offset": Vector3(0, 0.6, 0), "direction": Vector3.UP, "spread": 26.0, "speed": Vector2(1.4, 3.6), "burst": 0.4, "turbulence": 1.0})
	Forms.puffs(k, Shapes.material("shadow"), "Smoke", 12, 0.5, 1.1, Vector2(0.4, 0.8), {"from": "ring", "radius": 0.3, "offset": Vector3(0, 1.7, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(0.6, 1.4), "burst": 0.2}, 0.45)

## The current takes the body: short arcs jump from place to place on it and three run off into the floor.
static func arcjolt(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var hue: Array = bolt_colours(p)
	Shapes.floor_light(k, m, 1.6, 1.0, 1.5)
	Feats.spark(k, m, "Hit", 2.2, 1.0, 0.0, 9.0)
	var random: RandomNumberGenerator = Styles.dice(look, 131)
	for index: int in 9:
		var turn: float = index * 2.39996
		var low: float = 0.2 + (index % 4) * 0.4
		var from: Vector3 = Vector3(cos(turn) * 0.5, low, sin(turn) * 0.5)
		var next: float = turn + random.randf_range(1.0, 1.9)
		var to: Vector3 = Vector3(cos(next) * 0.55, clampf(low + random.randf_range(-0.6, 0.6), 0.15, 1.75), sin(next) * 0.55)
		if index % 3 == 2:
			to = Vector3(cos(turn) * 1.5, 0.04, sin(turn) * 1.5)
		var at: float = 0.02 + index * 0.075
		flicker(k, arc(k, "Arc" + str(index), Styles.jagged(from, to, 7, 0.16, random), 0.05, hue, null), [[at, at + 0.07], [at + 0.1, at + 0.17]])
		if index % 3 == 2:
			k.emit("Ground" + str(index), 8, at, 0.35, Vector2(0.2, 0.5), k.motes(3, p[1], WHITE, 2.6), {"radius": 0.05, "offset": to, "spread": 65.0, "speed": Vector2(1.6, 3.8), "gravity": Vector3(0, -8, 0), "stretch": 8.0, "spin": false})
	k.halo("Glow", 1.25, 0.95, p[1], WHITE, 1.1, [[0, 1.2], [0.1, 0.4], [0.16, 1.0], [0.3, 0.35], [0.36, 0.8], [0.6, 0.2], [0.75, 0.0]], 2.2, 0.5, 0.3)
	Feats.chips(k, m, "Chips", 0.02, 24, 1.0)
	Forms.puffs(k, Shapes.material("mist"), "Singed", 9, 0.4, 0.9, Vector2(0.3, 0.6), {"from": "ring", "radius": 0.3, "offset": Vector3(0, 1.4, 0), "direction": Vector3.UP, "spread": 12.0, "speed": Vector2(0.5, 1.2), "burst": 0.2}, 0.4)

## A lance of light flies along the aim (local +z), stands in the body and goes off along its length.
static func javelin(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.5, 1.4, 1.2)
	var flight: Node3D = Styles.pivot(k, "Flight")
	var home: Vector3 = Vector3(0, 1.0, 0)
	k.curve(flight, "position", [[0, home + Vector3(0, 0.35, -2.8)], [0.07, home], [0.5, home], [0.75, home]])
	k.curve(flight, "rotation", [[0, Vector3(0.12, 0, 0)], [0.07, Vector3(0.12, 0, 0)], [0.1, Vector3(0.18, 0.04, 0)], [0.14, Vector3(0.07, -0.03, 0)], [0.19, Vector3(0.14, 0.01, 0)], [0.25, Vector3(0.12, 0, 0)]])
	var gold: Dictionary = Shapes.colours([p[1], (p[1] as Color).lerp(p[2], 0.6), WHITE])
	var shaft: MeshInstance3D = k.crystal("Shaft", 2.5, 0.055, 1401, gold.merged({"rim": 0.8}), 5)
	var point: MeshInstance3D = k.crystal("Point", 0.85, 0.15, 1402, gold.merged({"rim": 1.0}), 4)
	var guard: MeshInstance3D = k.crystal("Guard", 0.16, 0.24, 1403, gold.merged({"rim": 0.8}), 4, true)
	for piece: Array in [[shaft, -1.9], [point, 0.1], [guard, 0.05]]:
		var node: MeshInstance3D = piece[0]
		k.hang(node, flight)
		node.rotation.x = PI * 0.5
		node.position.z = piece[1]
		k.param(node, "dissolve", [[0, 0.0], [0.62, 0.0], [0.95, 1.05]])
	for index: int in 3:
		var ring: MeshInstance3D = k.band("Ring" + str(index), 1.0, 0.13, p[1], p[2], 1.7, {"hard": 0.8, "breakup": 0.2, "cover": 0.7}, TAU, flight)
		var at: float = 0.07 + index * 0.07
		ring.rotation.x = PI * 0.5
		ring.position.z = 0.3 - index * 0.55
		k.curve(ring, "scale", [[0, Vector3.ONE * 0.15], [at, Vector3.ONE * 0.15, 0.45], [at + 0.32, Vector3.ONE * (0.95 - index * 0.2)]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.2], [at + 0.32, 0.0]])
	Feats.spark(k, m, "Strike", 2.6, 1.0, 0.06, 4.0)
	Feats.spark(k, m, "Strike2", 1.6, 1.0, 0.1, 8.0)
	k.emit("Through", 26, 0.07, 0.45, Vector2(0.3, 0.75), k.motes(3, p[1], p[2], 2.4), {"radius": 0.1, "offset": home, "direction": Vector3(0, 0.05, 1), "spread": 20.0, "speed": Vector2(3.5, 8.0), "damping": Vector2(8, 13), "stretch": 8.0, "spin": false})
	k.emit("Break", 34, 0.62, 0.9, Vector2(0.12, 0.28), k.motes(1, p[1], p[2], 2.2, 0.3), {"radius": 0.45, "offset": home, "direction": Vector3.UP, "spread": 70.0, "speed": Vector2(0.4, 1.6), "gravity": Vector3(0, 0.6, 0), "spin": false, "burst": 0.7})

## A hole opens in the chest. Light and warmth stream into it from all round, and it shuts with a clap.
static func voidmaw(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var dark: Color = Color(0.015, 0.0, 0.03)
	Shapes.floor_light(k, m, 1.5, 1.4, 1.0)
	k.mark("Shadow", 1.35, dark, p[1], 0.8, [[0, 0.0], [0.15, 0.9], [0.8, 0.9], [1.3, 0.0]], [[0, 0.0], [0.2, 0.9], [0.9, 0.0]], {"cover": 0.9, "grain": 0.6})
	for index: int in 3:
		var hoop: MeshInstance3D = k.band("Hoop" + str(index), 1.0, 0.16, p[1], p[2], 1.6, {"hard": 0.6, "breakup": 0.45, "along_scale": 2.0, "cover": 0.6, "taper": 0.6}, TAU * 0.8)
		hoop.position.y = 1.0
		var tilt: Vector3 = [Vector3(1.1, 0, 0.3), Vector3(0.4, 0, -0.9), Vector3(-0.7, 0, 0.8)][index]
		var at: float = 0.04 + index * 0.13
		k.curve(hoop, "rotation", [[0, tilt], [at + 0.5, tilt + Vector3(0, -4.5, 0)]])
		k.curve(hoop, "scale", [[0, Vector3.ONE * 1.5], [at, Vector3.ONE * 1.5, 1.6], [at + 0.5, Vector3.ONE * 0.2]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.08, 1.2], [at + 0.42, 1.0], [at + 0.5, 0.0]])
	k.emit("Drawn", 60, 0.02, 0.42, Vector2(0.25, 0.7), k.motes(3, p[1], p[2], 2.0), {"from": "shell", "radius": 1.7, "offset": Vector3(0, 1.0, 0), "speed": Vector2(0.0, 0.1), "radial": Vector2(-4.4, -3.4), "stretch": 7.0, "spin": false, "burst": 0.15, "scale": [[0, 0.2], [0.3, 1.0], [1, 0.3]]})
	var quad: QuadMesh = Styles.quad(Vector2.ONE * 1.3)
	var hole: MeshInstance3D = k.add("Hole", quad, k.shader("whirl", {"deep": dark, "tint": p[1], "core": p[2], "energy": 1.7, "arms": 3.0, "twist": 7.0, "cells": 44.0, "cover": 0.98}))
	# It stands in front of the body, turned to the camera (the camera looks from +x +z, a little down).
	hole.basis = Basis.looking_at(-Vector3(0.55, 0.62, 0.55).normalized())
	hole.position = Vector3(0, 1.0, 0) + Vector3(0.55, 0.62, 0.55).normalized() * 0.75
	k.param(hole, "amount", [[0, 0.0], [0.03, 1.0], [0.92, 1.0], [0.96, 0.0]])
	k.param(hole, "open", [[0, 0.0, 0.5], [0.16, 0.8], [0.3, 0.68], [0.6, 0.95], [0.8, 0.8, 2.0], [0.94, 0.0]])
	k.param(hole, "turn", [[0, 0.0], [0.95, 5.5]])
	glint(k, m, "Clap", 2.3, 1.0, 0.92, 11.0)
	Moves.ring(k, m, "Out", 0.9, 0.93, 0.3, 1.6, 0.35, 0.14)
	k.emit("Rags", 24, 0.92, 0.75, Vector2(0.25, 0.55), Rushes.fog(k, dark, (p[1] as Color) * 0.7, 0.85), {"radius": 0.2, "offset": Vector3(0, 1.0, 0), "speed": Vector2(1.2, 3.0), "damping": Vector2(3, 5), "scale": [[0, 0.4], [0.3, 1.0], [1, 0.2]]})

## A dead hand is laid on the body. Black veins run out from under it, and what was life falls off as ash.
static func wither(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var dark: Color = Color(0.02, 0.005, 0.04)
	Shapes.floor_light(k, m, 1.4, 1.5, 0.9)
	var chest: Vector3 = Vector3(0, 1.1, 0)
	var dead: Dictionary = m.merged({"solid": [dark, (p[0] as Color).lerp(p[1], 0.35), (p[1] as Color).lerp(p[2], 0.25)]}, true)
	var hand: MeshInstance3D = Moves.picture(k, dead, "Hand", 34, 0.95, [[0, chest + Vector3(0.5, 0.55, 0.5), 1.8], [0.1, chest], [0.6, chest], [0.85, chest + Vector3(0.35, 0.3, 0.35)]], [[0, 0.0], [0.03, 0.9], [0.55, 0.95], [0.8, 0.0]], {"energy": 1.15, "recolour": 1.0, "camera_pull": 1.0})
	k.curve(hand, "scale", [[0, Vector3.ONE * 1.5], [0.1, Vector3(1.15, 0.9, 1)], [0.2, Vector3.ONE], [0.42, Vector3.ONE], [0.5, Vector3.ONE * 0.88], [0.6, Vector3.ONE]])
	glint(k, m, "Press", 2.1, 1.1, 0.1, 9.0)
	var random: RandomNumberGenerator = Styles.dice(look, 141)
	for index: int in 9:
		var turn: float = index * TAU / 9.0 + 0.2
		var points: Array[Vector3] = []
		# The veins lie on a drum the size of the body and wander as they go.
		for step: int in 11:
			var t: float = step / 10.0
			var round_body: float = PI * 0.25 + cos(turn) * t * 2.4 + sin(t * 9.0 + index) * 0.16
			var high: float = clampf(1.1 + sin(turn) * t * 1.05 + sin(t * 7.0 + index * 2.0) * 0.07, 0.05, 1.95)
			points.append(Vector3(cos(round_body) * 0.52, high, sin(round_body) * 0.52))
		Styles.cord(k, "Vein" + str(index), points, random.randf_range(0.035, 0.06), [dark, (p[1] as Color) * 0.55, p[1]], 0.1 + index * 0.012, 0.34, 1.15 + index * 0.02, {"energy": 1.2})
	for beat: int in 2:
		Moves.ring(k, m, "Ebb" + str(beat), 0.07, 0.14 + beat * 0.4, 1.7, 0.35, 0.5, 0.12)
	k.emit("Ash", 46, 0.2, 1.05, Vector2(0.08, 0.2), k.motes(2, (p[1] as Color) * 0.8, p[2], 1.2), {"from": "ring", "radius": 0.5, "height": 1.3, "offset": Vector3(0, 1.1, 0), "direction": Vector3.DOWN, "spread": 25.0, "speed": Vector2(0.1, 0.6), "gravity": Vector3(0, -1.6, 0), "turn": 160.0, "burst": 0.2, "turbulence": 0.6})
	k.emit("Rot", 22, 0.12, 1.2, Vector2(0.35, 0.7), Rushes.fog(k, dark, (p[1] as Color) * 0.6, 0.7), {"from": "ring", "radius": 0.7, "inner": 0.3, "offset": Vector3(0, 0.2, 0), "speed": Vector2(0.1, 0.4), "burst": 0.3, "scale": [[0, 0.3], [0.3, 1.0], [1, 0.3]]})

## The dark round the target has eyes in it. They open in pairs, all of them look, and they shut together.
static func watchers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var dark: Color = Color(0.012, 0.01, 0.03)
	var eyes: Dictionary = Shapes.material("wasp")
	Shapes.floor_light(k, m, 1.4, 1.7, 0.6)
	k.mark("Under", 1.9, dark, m["light"][1], 0.5, [[0, 0.0], [0.2, 0.95], [1.3, 0.9], [1.8, 0.0]], [[0, 0.0], [0.3, 0.5], [1.0, 0.0]], {"cover": 0.95, "grain": 0.6})
	for wave: int in 2:
		k.emit("Dark" + str(wave), 60, wave * 0.12, 1.55, Vector2(0.6, 1.15), Rushes.fog(k, dark, Color(0.13, 0.12, 0.26), 0.92), {"from": "ring", "radius": 1.45, "inner": 0.95, "height": 0.5 + wave * 0.9, "offset": Vector3(0, 0.45 + wave * 0.7, 0), "speed": Vector2(0.05, 0.3), "burst": 0.85, "turbulence": 0.6, "scale": [[0, 0.2], [0.15, 1.0], [0.75, 1.05], [1, 0.3]]})
	for index: int in 7:
		var place: Vector3 = Moves.RIGHT * [-1.25, 1.2, -0.62, 1.3, -1.3, 0.55, 0.05][index] + Vector3.UP * [0.85, 1.5, 1.95, 0.75, 1.55, 2.1, 2.5][index] + Vector3(-0.35, 0, -0.35)
		var size: float = [0.44, 0.52, 0.38, 0.34, 0.32, 0.42, 0.36][index]
		var at: float = 0.16 + index * 0.06
		var pair: Node3D = Styles.pivot(k, "Pair" + str(index))
		pair.position = place
		# A blink, a stare, and all of them shut at once.
		k.curve(pair, "scale", [[0, Vector3(1, 0.02, 1)], [at, Vector3(1, 0.02, 1), 0.5], [at + 0.08, Vector3(1, 1.1, 1)], [0.72, Vector3.ONE], [0.76, Vector3(1.1, 0.1, 1.1)], [0.8, Vector3(1.15, 1.35, 1.15), 0.5], [0.95, Vector3(1.05, 1.05, 1.05)], [1.35, Vector3(1.05, 1.05, 1.05)], [1.43, Vector3(1.1, 0.02, 1.1)]])
		for side: int in 2:
			var way: float = -1.0 if side == 0 else 1.0
			var eye: MeshInstance3D = Feats.cut(k, eyes, "Eye%d%d" % [index, side], size, 0.0, at, 0.03, 1.45 - at, {"straight": 1.0, "width": 0.36, "tilt": 0.42 if way > 0.0 else PI - 0.42, "camera_pull": 0.75, "cells": 15.0, "energy": 1.7})
			k.hang(eye, pair)
			eye.position = Moves.RIGHT * way * size * 0.55
	k.emit("Sweat", 14, 0.75, 0.5, Vector2(0.12, 0.24), k.shader("glyph", Forms.glyphs(35, 1, m["solid"], 0.0)), {"radius": 0.3, "offset": Vector3(0, 1.35, 0), "spread": 60.0, "speed": Vector2(1.4, 2.6), "gravity": Vector3(0, -7, 0), "spin": false, "burst": 0.5, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## A moon swings low over the area, and sand of sleep runs down from it into a soft mist.
static func drowse(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 1.0)
	var p: Array = m["light"]
	var pale: Dictionary = Shapes.material("light")
	k.pool("FloorLight", area * 1.7, p[1], p[1], 0.8, [[0, 0.0], [0.25, 1.0], [1.2, 0.8], [1.9, 0.0]])
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.3), 4.0, Vector3(0, 2.2, 0.4), [[0, 0.0], [0.25, 2.0], [1.2, 1.3], [1.9, 0.0]])
	var hang: Node3D = Styles.pivot(k, "Hang")
	k.curve(hang, "position", [[0, Vector3(0, 3.3, 0), 0.5], [0.35, Vector3(0, 2.75, 0)], [1.9, Vector3(0, 2.6, 0)]])
	var moon: MeshInstance3D = k.add("Moon", Styles.quad(Vector2.ONE * 1.25), k.shader("crest", {"kind": 1, "deep": pale["solid"][1], "tint": pale["light"][1], "core": pale["light"][2], "energy": 1.15, "cells": 30.0, "camera_pull": 0.9}), hang)
	k.param(moon, "amount", [[0, 0.0], [0.05, 0.0], [0.28, 1.0], [1.4, 1.0], [1.8, 0.0]])
	k.param(moon, "glint", [[0, -1.5], [0.35, -1.5], [0.75, 1.6]])
	k.curve(moon, "position", [[0, Moves.RIGHT * -0.3], [0.5, Moves.RIGHT * 0.22], [1.0, Moves.RIGHT * -0.18], [1.5, Moves.RIGHT * 0.12], [1.9, Vector3.ZERO]])
	k.halo("Ring", 1.35, 0.0, pale["light"][1], pale["light"][2], 0.55, [[0, 0.0], [0.3, 0.9], [1.3, 0.7], [1.8, 0.0]], 1.8, 0.0, 0.5, hang)
	k.emit("Sand", 90, 0.15, 1.0, Vector2(0.05, 0.13), k.motes(0, pale["light"][1], WHITE, 1.9, 0.5), {"from": "ring", "radius": area * 0.75, "offset": Vector3(0, 2.4, 0), "direction": Vector3.DOWN, "spread": 6.0, "speed": Vector2(1.0, 2.0), "turbulence": 0.8, "burst": 0.1, "scale": [[0, 0.0], [0.2, 1.0], [0.8, 0.9], [1, 0.0]]})
	for wave: int in 2:
		k.emit("Mist" + str(wave), 26, 0.12 + wave * 0.3, 1.4, Vector2(0.7, 1.3), Rushes.fog(k, m["solid"][0], (m["solid"][1] as Color).lerp(p[2], 0.35), 0.55), {"from": "ring", "radius": area * 1.05, "inner": 0.2, "height": 0.2, "offset": Vector3(0, 0.25, 0), "speed": Vector2(0.1, 0.35), "burst": 0.6, "scale": [[0, 0.2], [0.3, 1.0], [0.7, 1.05], [1, 0.4]]})
	for index: int in 3:
		var at: float = 0.25 + index * 0.4
		Moves.ring(k, m, "Lull" + str(index), 0.07, at, area * 1.25, 0.25, 0.7, 0.1)

## A star comes down on a thread of light, touches the brow, and the light runs down over the shoulders.
static func beacon(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.3, 1.6, 0.8)
	var beam: MeshInstance3D = k.column("Thread", 0.5, 3.6, Recipes.glow_ramp(p), 0.8, {"shift": 0.2})
	beam.position.y = 1.55
	k.curve(beam, "scale", [[0, Vector3(0.3, 1, 1)], [0.2, Vector3(0.45, 1, 1), 0.4], [0.3, Vector3(1.5, 1, 1)], [1.3, Vector3(0.2, 1, 1)]])
	k.param(beam, "amount", [[0, 0.0], [0.06, 0.9], [0.24, 1.4], [0.9, 0.8], [1.35, 0.0]])
	k.param(beam, "age", [[0, 0.0], [1.4, 1.3]])
	var star: MeshInstance3D = k.add("Star", Styles.quad(Vector2.ONE * 1.15), k.motes(1, p[1], p[2], 1.8))
	k.curve(star, "position", [[0, Vector3(0, 3.7, 0), 1.7], [0.22, Vector3(0, 1.75, 0)], [0.32, Vector3(0, 1.95, 0), 0.5], [1.2, Vector3(0, 2.05, 0)]])
	k.curve(star, "scale", [[0, Vector3.ONE * 0.55], [0.22, Vector3.ONE * 0.8, 0.4], [0.28, Vector3.ONE * 1.5], [0.42, Vector3.ONE], [0.75, Vector3.ONE * 0.85], [0.95, Vector3.ONE * 1.05], [1.25, Vector3.ONE * 0.02]])
	k.halo("Touch", 1.0, 1.75, p[1], p[2], 1.2, [[0, 0.0], [0.21, 0.0], [0.24, 1.3], [0.6, 0.4], [1.2, 0.0]], 2.2, 0.7, 0.6)
	for index: int in 3:
		var hoop: MeshInstance3D = k.band("Down" + str(index), 1.0, 0.1, p[1], p[2], 1.5, {"hard": 0.6, "breakup": 0.3, "cover": 0.5})
		var at: float = 0.24 + index * 0.12
		k.curve(hoop, "position", [[0, Vector3(0, 1.75, 0)], [at, Vector3(0, 1.75, 0)], [at + 0.5, Vector3(0, 0.1, 0)]])
		k.curve(hoop, "scale", [[0, Vector3.ONE * 0.25], [at, Vector3.ONE * 0.25, 0.6], [at + 0.5, Vector3.ONE * 0.85]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.1], [at + 0.35, 0.8], [at + 0.5, 0.0]])
	k.emit("Fall", 30, 0.24, 1.0, Vector2(0.08, 0.2), k.motes(1, p[1], p[2], 2.0, 0.4), {"radius": 0.25, "offset": Vector3(0, 1.85, 0), "spread": 70.0, "speed": Vector2(0.5, 1.5), "gravity": Vector3(0, -1.8, 0), "spin": false, "burst": 0.6})

## Light spreads over the whole area from the one who prays: a ring runs out, and at its edge pillars of light stand up.
static func benison(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var foul: bool = look.get("foul", false)
	k.pool("FloorLight", area * 1.15, p[1], p[1], 0.9, [[0, 0.0], [0.3, 1.0], [1.0, 0.7], [1.8, 0.0]], 1.2)
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.25), area * 2.0, Vector3(0, 1.6, 0.3), [[0, 0.0], [0.12, 2.6], [0.9, 1.4], [1.7, 0.0]])
	var wide: float = area * 1.9
	var sign_mesh: QuadMesh = Styles.quad(Vector2.ONE * wide)
	sign_mesh.orientation = PlaneMesh.FACE_Y
	var circle: MeshInstance3D = k.add("Sign", sign_mesh, k.shader("sigil", {"kind": Shapes.FLOORS["heptagram" if foul else "rays"], "tint": p[1], "core": p[2], "energy": 1.1, "across": wide, "border": true, "rim": true, "cover": 0.55, "shift": 0.0, "fill_share": 0.02}))
	circle.position.y = 0.045
	k.param(circle, "amount", [[0, 0.0], [0.06, 1.0], [1.1, 0.85], [1.8, 0.3]])
	k.param(circle, "wear", [[0, 0.0], [1.1, 0.0], [1.8, 1.0]])
	k.param(circle, "spin", [[0, 0.0], [1.8, -0.12 if foul else 0.12]])
	k.curve(circle, "scale", [[0, Vector3.ONE * 0.12, 0.45], [0.42, Vector3.ONE]])
	Moves.ring(k, m, "Run", 0.1, 0.04, 0.4, area, 0.42, 0.14)
	Moves.ring(k, m, "Run2", 0.08, 0.16, 0.3, area * 0.95, 0.5, 0.08)
	var count: int = 14
	for index: int in count:
		var angle: float = index * TAU / count
		var tall: float = [1.9, 1.2][index % 2]
		var beam: MeshInstance3D = k.column("Pillar" + str(index), 0.62, tall, Recipes.glow_ramp(p), 0.7, {"shift": index * 0.23, "flame": 0.6 if foul else 0.0})
		beam.position = Vector3(cos(angle), 0, sin(angle)) * area * 0.95
		var at: float = 0.36 + (index % 2) * 0.08
		k.curve(beam, "scale", [[0, Vector3(1.0, 0.05, 1)], [at, Vector3(1.0, 0.05, 1), 0.4], [at + 0.16, Vector3(1.0, 1.25, 1)], [at + 0.3, Vector3.ONE], [1.6, Vector3(0.25, 1.0, 1)]])
		k.param(beam, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.3], [1.0, 0.8], [1.6, 0.0]])
		k.param(beam, "age", [[0, 0.0], [1.7, 1.6]])
	if foul:
		Feats.spark(k, m, "Curse", 2.2, 1.6, 0.0, 13.0)
		k.emit("Sink", 60, 0.2, 1.3, Vector2(0.35, 0.8), Rushes.fog(k, Color(0.02, 0.01, 0.04), (p[1] as Color) * 0.55, 0.6), {"from": "ring", "radius": area * 0.9, "inner": 0.5, "offset": Vector3(0, 0.2, 0), "speed": Vector2(0.1, 0.4), "burst": 0.3, "scale": [[0, 0.3], [0.3, 1.0], [1, 0.4]]})
	else:
		Feats.spark(k, m, "Prayer", 1.9, 2.1, 0.02, 8.0)
		k.emit("Rise", 70, 0.3, 1.25, Vector2(0.09, 0.22), k.motes(1, p[1], p[2], 1.9, 0.4), {"from": "ring", "radius": area * 0.95, "inner": 0.6, "offset": Vector3(0, 0.1, 0), "direction": Vector3.UP, "spread": 5.0, "speed": Vector2(0.6, 1.7), "spin": false, "burst": 0.25})

## A great shield of light slams up before the caster, rings, and hangs there.
static func aegis(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.5, 1.6, 1.0)
	var before: Vector3 = Vector3(0, 1.0, 0)
	var shield: MeshInstance3D = k.add("Shield", Styles.quad(Vector2(1.55, 1.72)), k.shader("crest", {"kind": 0, "deep": p[0], "tint": p[1], "core": p[2], "energy": 1.25, "cells": 48.0, "camera_pull": 1.05}))
	k.curve(shield, "position", [[0, before + Vector3(0, 0.55, 0), 1.8], [0.11, before - Vector3(0, 0.05, 0)], [0.18, before + Vector3(0, 0.03, 0)], [0.26, before], [1.6, before + Vector3(0, 0.05, 0)]])
	k.curve(shield, "scale", [[0, Vector3.ONE * 1.5, 1.6], [0.11, Vector3(1.08, 0.94, 1)], [0.18, Vector3(0.98, 1.04, 1)], [0.26, Vector3.ONE], [1.6, Vector3.ONE]])
	k.param(shield, "amount", [[0, 0.25], [0.08, 1.0], [0.16, 1.45], [0.32, 0.95], [1.6, 0.9]])
	k.param(shield, "built", [[0, 0.2, 0.7], [0.13, 1.0]])
	k.param(shield, "glint", [[0, -1.6], [0.3, -1.6], [0.7, 1.7]])
	k.param(shield, "broken", [[0, 0.0], [1.15, 0.0], [1.6, 1.05]])
	Moves.ring(k, m, "Slam", 0.07, 0.1, 0.4, 1.7, 0.4, 0.18)
	k.halo("Ringing", 1.5, 1.0, p[1], p[2], 0.8, [[0, 0.0], [0.1, 1.1], [0.35, 0.25], [1.1, 0.2], [1.5, 0.0]], 2.0, 0.6, 0.6)
	k.emit("Splinters", 26, 0.1, 0.5, Vector2(0.1, 0.24), k.motes(2, p[1], p[2], 2.0), {"from": "shell", "radius": 0.75, "offset": before, "speed": Vector2(0.4, 1.0), "radial": Vector2(1.6, 3.6), "damping": Vector2(3, 6), "turn": 300.0})
	Shapes.dust(k, "Dust", Color(0.2, 0.17, 0.18), Color(0.62, 0.57, 0.58), 0.11, 0.8, 16, 0.5)
	k.emit("Lift", 22, 1.15, 0.6, Vector2(0.08, 0.18), k.motes(2, p[1], p[2], 1.8), {"from": "shell", "radius": 0.6, "offset": before, "direction": Vector3.UP, "spread": 25.0, "speed": Vector2(0.5, 1.4), "turn": 200.0, "burst": 0.3})

## Plates of light fly in row by row, lock round the legs, the body and the shoulders, and sink into what is worn.
static func raiment(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.7, 0.9)
	for row: int in 3:
		var ring: Node3D = Styles.pivot(k, "Row" + str(row))
		var way: float = 1.0 if row % 2 == 0 else -1.0
		var locks: float = 0.24 + row * 0.16
		ring.position.y = 0.4 + row * 0.52
		k.curve(ring, "rotation", [[0, Vector3(0, way * 2.4, 0), 0.6], [locks, Vector3.ZERO], [locks + 0.05, Vector3(0, -way * 0.12, 0)], [locks + 0.12, Vector3.ZERO]])
		k.curve(ring, "scale", [[0, Vector3(2.2, 1, 2.2)], [locks - 0.2, Vector3(2.2, 1, 2.2), 0.7], [locks, Vector3(0.94, 1, 0.94)], [locks + 0.08, Vector3.ONE], [1.05, Vector3.ONE, 1.6], [1.35, Vector3(0.62, 1, 0.62)]])
		for index: int in 5:
			var angle: float = index * TAU / 5.0 + row * 0.6
			var size: Vector2 = Vector2([0.58, 0.62, 0.7][row], 0.5)
			var plate: MeshInstance3D = k.add("Plate%d%d" % [row, index], Styles.quad(size), k.shader("pane", Styles.lit(m).merged({"size": size, "shift": index * 0.29 + row * 0.4, "energy": 1.3})), ring)
			plate.position = Vector3(cos(angle), 0, sin(angle)) * [0.5, 0.52, 0.6][row]
			plate.rotation.y = -angle + PI * 0.5
			k.param(plate, "amount", [[0, 0.0], [locks - 0.2, 0.0], [locks - 0.12, 0.9], [locks, 1.7], [locks + 0.15, 0.95], [1.05, 1.0], [1.25, 1.5], [1.38, 0.0]])
			k.param(plate, "glint", [[0, -0.4], [0.72, -0.4], [1.02, 1.7]])
		glint(k, m, "Lock" + str(row), 1.25, ring.position.y, locks, 6.0)
	Moves.ring(k, m, "Seal", 0.07, 0.56, 1.5, 0.45, 0.35, 0.14)
	k.halo("Worn", 1.0, 1.0, p[1], p[2], 0.9, [[0, 0.0], [1.1, 0.0], [1.3, 1.1], [1.65, 0.0]], 2.2, 0.4, 0.3)
	k.emit("Gleam", 26, 1.25, 0.55, Vector2(0.12, 0.3), k.motes(1, p[1], p[2], 2.2), {"from": "ring", "radius": 0.5, "inner": 0.35, "height": 1.3, "offset": Vector3(0, 0.95, 0), "speed": Vector2(0.2, 0.7), "spin": false, "burst": 0.6, "scale": [[0, 0.0], [0.3, 1.0], [1, 0.0]]})

## Thick dark grease wells up, spreads into one pool with a wet shine and heavy drops, and lies there.
static func oilpool(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var radius: float = area * 1.35
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	var dark: Color = Color(0.11, 0.07, 0.04)
	var brown: Color = Color(0.34, 0.21, 0.09)
	var pool: MeshInstance3D = k.add("Pool", quad, k.shader("slick", {"body": dark, "thin": brown, "shine": Color(0.93, 0.87, 0.76), "cells": radius * 2.0 * 26.0}))
	pool.position.y = 0.03
	pool.material_override.render_priority = 9
	k.param(pool, "grow", [[0, 0.05, 0.4], [0.5, 1.0]])
	k.param(pool, "amount", [[0, 0.0], [0.03, 1.0], [1.5, 1.0], [1.9, 0.0]])
	k.param(pool, "wet", [[0, 1.8], [0.6, 1.0], [1.5, 0.7]])
	k.param(pool, "slide", [[0, 0.0, 0.5], [1.9, 2.2]])
	k.light("Sheen", p[2], area * 1.6, Vector3(0, 0.9, 0), [[0, 0.0], [0.2, 0.7], [1.0, 0.4], [1.6, 0.0]])
	for wave: int in 2:
		k.emit("Gout" + str(wave), 16, 0.02 + wave * 0.16, 0.55, Vector2(0.16, 0.36), k.motes(0, dark, brown, 1.0), {"from": "ring", "radius": 0.3 + wave * 0.5, "offset": Vector3(0, 0.12, 0), "spread": 26.0, "speed": Vector2(2.0, 3.6), "radial": Vector2(0.8, 2.6), "gravity": Vector3(0, -12, 0), "burst": 0.8, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Wink", 7, 0.5, 0.45, Vector2(0.22, 0.4), k.motes(1, p[2], Color.WHITE, 1.5), {"from": "ring", "radius": area * 0.75, "inner": 0.2, "offset": Vector3(0, 0.1, 0), "burst": 0.05, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})

## What runs between two points (SpellLinkFx stretches the Beam node to one metre along +z for each metre of the way).
## arc jumps from one target to the next; line is the long stroke of Lightning Bolt.
static func link(k: Kit, kind: String) -> Node3D:
	var m: Dictionary = Shapes.material("storm")
	var hue: Array = bolt_colours(m["light"])
	var beam: Node3D = Styles.pivot(k, "Beam")
	var held: Node3D = Node3D.new()
	held.name = "Held"
	beam.add_child(held)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 77 if kind == "arc" else 91
	var line: bool = kind == "line"
	# Drawn at the length it is mostly seen at, so the kinks keep their shape when it is stretched.
	var metres: float = 11.0 if line else 5.0
	held.scale.z = 1.0 / metres
	var spans: Array = [[0.0, 0.06], [0.08, 0.15], [0.17, 0.28]] if not line else [[0.0, 0.1], [0.12, 0.24], [0.27, 0.44]]
	for index: int in spans.size():
		var stroke: Node3D = Node3D.new()
		stroke.name = "Stroke" + str(index)
		held.add_child(stroke)
		flicker(k, stroke, [spans[index]])
		var way: Array[Vector3] = path(metres, 13 if not line else 19, 0.24 if not line else 0.42, random)
		var thick: float = [0.085, 0.07, 0.05][index] if not line else [0.15, 0.12, 0.075][index]
		arc(k, "Main", way, thick, hue, stroke, 1.9)
		arc(k, "Beside", path(metres, 17 if not line else 26, 0.32 if not line else 0.6, random), thick * 0.42, hue, stroke, 1.4)
		for fork: int in (3 if not line else 8):
			var root: Vector3 = way[1 + (fork * 5) % (way.size() - 3)]
			var turn: float = random.randf() * TAU
			var out: Vector3 = root + Vector3(cos(turn), sin(turn) * 0.7, random.randf_range(0.3, 0.9)) * (0.6 if not line else 1.5)
			arc(k, "Fork" + str(fork), Styles.jagged(root, out, 5, 0.12, random), thick * 0.4, hue, stroke, 1.4)
	return beam

static func path(length: float, steps: int, rough: float, random: RandomNumberGenerator) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for step: int in steps + 1:
		var t: float = step / float(steps)
		var loose: float = rough if step > 0 and step < steps else 0.0
		points.append(Vector3(random.randf_range(-1, 1) * loose, random.randf_range(-1, 1) * loose, (t + (random.randf_range(-0.3, 0.3) / steps if loose > 0.0 else 0.0)) * length))
	return points
