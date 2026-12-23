extends RefCounted
## More shapes for class abilities: thrusts, sweeps, heavy blows, shots, grips, stances, study and charged weapons.
## Same contract as feats.gd. "turn" in a look varies the angle; the rest comes from the material.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")

const RIGHT: Vector3 = Vector3(0.7071, 0, -0.7071)

static func ring(k: Kit, m: Dictionary, label: String, height: float, at: float, from: float, to: float, seconds: float, width: float = 0.14) -> void:
	var p: Array = m["light"]
	var node: MeshInstance3D = k.band(label, 1.0, width, p[1], p[2], 1.6, {"hard": 0.7, "breakup": 0.25, "cover": 0.8, "edge": 0.3})
	node.position.y = height
	k.curve(node, "scale", [[at, Vector3.ONE * from, 0.5], [at + seconds, Vector3.ONE * to]])
	k.param(node, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.1], [at + seconds * 0.6, 0.8], [at + seconds, 0.0]])

static func picture(k: Kit, m: Dictionary, label: String, icon: int, size: float, keys: Array, amount: Array, more: Dictionary = {}) -> MeshInstance3D:
	var node: MeshInstance3D = k.add(label, Styles.quad(Vector2.ONE * size), k.shader("glyph", Forms.glyphs(icon, 1, m["solid"], 0.8, {"energy": 1.25, "camera_pull": 0.9}.merged(more, true))))
	k.curve(node, "position", keys)
	k.param(node, "amount", amount)
	return node

## A point driven through the body: one long line, a small star, and what leaves on the far side.
static func thrust(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.1, 0.8, 0.8)
	var count: int = look.get("count", 1)
	for index: int in count:
		var at: float = index * 0.1
		var high: float = 0.95 + (index - (count - 1) * 0.5) * 0.34
		var tilt: float = (look.get("turn", 0.5) - 0.5) * 0.5 + (index - (count - 1) * 0.5) * 0.22
		Feats.cut(k, m, "Point" + str(index), 3.6, high, at, 0.05, 0.09, {"straight": 1.0, "width": 0.085, "tilt": tilt, "through": 0.08, "follow": 1})
		Feats.cut(k, m, "Shade" + str(index), 2.7, high - 0.09, at + 0.02, 0.06, 0.05, {"straight": 1.0, "width": 0.05, "tilt": tilt, "through": 0.05, "follow": 1, "energy": 0.8, "camera_pull": 0.8})
		Feats.spark(k, m, "Bite" + str(index), 1.35, high, at, 7.0)
	k.emit("Out", 26, 0.03, 0.4, Vector2(0.3, 0.7), k.motes(3, m["light"][1], m["light"][2], 2.2), {"radius": 0.08, "offset": Vector3(0, 0.95, 0.15), "direction": Vector3(0, 0.12, 1), "spread": 16.0, "speed": Vector2(4.0, 9.0), "damping": Vector2(8, 13), "stretch": 8.0, "spin": false})

## A wide low arc that takes in everyone in front.
static func sweep(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.7, 0.9, 0.9)
	Feats.cut(k, m, "Swing", 4.4, 0.8, 0.0, 0.14, 0.06, {"tilt": -1.35, "flip": 1.0, "width": 0.36, "reach": 1.2, "through": 0.36, "follow": 2})
	Feats.cut(k, m, "Echo", 3.6, 0.95, 0.05, 0.15, 0.03, {"tilt": -1.35, "flip": 1.0, "width": 0.18, "reach": 1.1, "through": 0.34, "follow": 2, "energy": 0.85, "camera_pull": 0.8})
	Feats.spark(k, m, "Bite", 1.4, 0.8, 0.06, 9.0)
	Feats.chips(k, m, "Chips", 0.05, 34)
	Shapes.dust(k, "Dust", Color(0.18, 0.16, 0.14), Color(0.55, 0.5, 0.45), 0.08, 0.9, 20, 0.45)

## Something blunt and heavy: it comes down from above and the floor answers.
static func smash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.0, 1.0)
	for index: int in 3:
		Feats.cut(k, m, "Fall" + str(index), 1.9 - absf(index - 1) * 0.5, 1.75, 0.0, 0.05, 0.03, {"straight": 1.0, "tilt": -PI * 0.5, "width": 0.16 if index == 1 else 0.08, "slide": Vector2((index - 1) * 0.34, 0)})
	Feats.spark(k, m, "Hit", 2.3, 0.85, 0.0, 12.0)
	Feats.spark(k, m, "Hit2", 1.4, 0.55, 0.07, 8.0)
	ring(k, m, "Shock", 0.07, 0.05, 0.3, 1.75, 0.36, 0.24)
	Feats.chips(k, m, "Chips", 0.02, 24, 0.7)
	Shapes.dust(k, "Dust", Color(0.2, 0.17, 0.15), Color(0.62, 0.56, 0.5), 0.05, 0.8, 30, 0.6)
	k.emit("Stone", 12, 0.05, 0.75, Vector2(0.12, 0.26), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 0.6, "spread": 30.0, "speed": Vector2(2.4, 5.0), "gravity": Vector3(0, -13, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})

## An arrow or a thrown blade goes through: a thin fast streak, its wake rings, a small burst.
static func shot(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.0, 0.7, 0.7)
	Feats.cut(k, m, "Streak", 4.6, 1.0, 0.0, 0.04, 0.12, {"straight": 1.0, "width": 0.035, "through": 0.3, "follow": 1})
	if look.get("thrown", false):
		for index: int in 4:
			Feats.cut(k, m, "Spin" + str(index), 1.7 - index * 0.12, 1.0, index * 0.05, 0.05, 0.03, {"tilt": index * PI * 0.62, "flip": -1.0, "width": 0.3, "reach": 1.3})
	Feats.cut(k, m, "Head", 1.9, 1.0, 0.0, 0.03, 0.05, {"straight": 1.0, "width": 0.13, "through": 0.25, "follow": 1})
	Feats.spark(k, m, "Hit", 1.25, 1.0, 0.0, 6.0)
	for index: int in 3:
		var wake: MeshInstance3D = k.band("Wake" + str(index), 0.3 + index * 0.05, 0.07, p[1], p[2], 1.5, {"hard": 0.7, "breakup": 0.2, "cover": 0.6})
		wake.rotation.x = PI * 0.5
		wake.position = Vector3(0, 1.0, -0.35 - index * 0.5)
		k.curve(wake, "scale", [[index * 0.02, Vector3.ONE * 0.4, 0.5], [0.3 + index * 0.03, Vector3.ONE * 1.5]])
		k.param(wake, "amount", [[0, 0.0], [index * 0.02 + 0.01, 1.0], [0.3 + index * 0.03, 0.0]])
	Feats.chips(k, m, "Chips", 0.0, 22, 1.0)

## Three claws, one after the other in the same stroke.
static func rend(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.2, 0.9, 0.9)
	for index: int in 3:
		Feats.cut(k, m, "Claw" + str(index), 2.6 - absf(index - 1) * 0.35, 0.95, index * 0.025, 0.08, 0.16, {"tilt": -0.5, "flip": -1.0, "width": 0.17, "reach": 0.75, "through": 0.46, "follow": 2, "slide": Vector2((index - 1) * 0.4, (index - 1) * -0.1)})
	Feats.spark(k, m, "Bite", 1.5, 0.95, 0.03, 9.0)
	k.emit("Drops", 30, 0.05, 0.65, Vector2(0.09, 0.2), k.motes(0, m["light"][1], m["light"][2], 1.6), {"radius": 0.25, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.5, 1), "spread": 50.0, "speed": Vector2(2.0, 5.0), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## A hook and a pull: a low arc takes the hold, then lines run back to the one who pulls.
static func yank(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.2, 0.9, 0.8)
	Feats.cut(k, m, "Hook", 2.4, 0.7, 0.0, 0.1, 0.06, {"tilt": -1.1, "flip": 1.0, "width": 0.3, "reach": 1.3, "through": 0.3, "follow": 2})
	for index: int in 4:
		Feats.cut(k, m, "Pull" + str(index), 2.2 - (index % 2) * 0.5, 0.45 + index * 0.24, 0.14 + (index * 3 % 4) * 0.03, 0.13, 0.05, {"straight": 1.0, "tilt": PI, "width": 0.05, "through": -0.4, "follow": 1})
	Feats.spark(k, m, "Catch", 1.2, 0.75, 0.06, 7.0)
	ring(k, m, "Grip", 0.5, 0.06, 1.5, 0.5, 0.24, 0.1)
	Shapes.dust(k, "Dust", Color(0.18, 0.16, 0.14), Color(0.55, 0.5, 0.45), 0.12, 0.6, 18, 0.5)

## A wall of air leaves the hands along +z.
static func push(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	for index: int in 3:
		var at: float = index * 0.07
		var wave: MeshInstance3D = Feats.cut(k, m, "Push" + str(index), 1.0, 0.95, at, 0.05, 0.2, {"tilt": 0.0, "width": 0.3, "reach": 0.85, "through": 0.3, "follow": 1, "flip": 1.0 if index % 2 == 0 else -1.0, "cells": 40.0})
		k.curve(wave, "position", [[at, Vector3(0, 0.95, 0.3), 0.6], [at + 0.34, Vector3(0, 0.9, 1.9)]])
		k.curve(wave, "scale", [[at, Vector3.ONE * 0.9, 0.6], [at + 0.34, Vector3.ONE * (2.4 - index * 0.3)]])
	Forms.puffs(k, {"matter": "smoke", "light": p, "solid": Shapes.material("wind")["solid"]}, "Dirt", 26, 0.04, 0.6, Vector2(0.3, 0.65), {"radius": 0.3, "offset": Vector3(0, 0.15, 0.5), "direction": Vector3(0, 0.12, 1), "spread": 24.0, "speed": Vector2(2.0, 5.5), "damping": Vector2(5, 9), "burst": 0.7}, 0.55)
	k.emit("Lines", 20, 0.0, 0.35, Vector2(0.4, 0.9), k.motes(3, p[1], p[2], 1.8), {"radius": 0.4, "offset": Vector3(0, 0.9, 0.3), "direction": Vector3(0, 0, 1), "spread": 9.0, "speed": Vector2(5.0, 9.0), "damping": Vector2(8, 12), "stretch": 10.0, "spin": false, "burst": 0.6})

## Two false strokes that only draw the eye, then the true angle opens.
static func feint(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.1, 1.1, 0.7)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		Feats.cut(k, m, "False" + str(index), 2.2, 1.05, index * 0.15, 0.1, 0.12, {"tilt": 0.0 if side > 0.0 else PI, "flip": side, "width": 0.18, "reach": 1.0, "through": 0.2, "energy": 0.9})
	picture(k, m, "Eye", 24, 0.62, [[0.3, Vector3(0, 1.9, 0), 0.4], [0.4, Vector3(0, 2.2, 0)], [0.55, Vector3(0, 2.15, 0) + RIGHT * 0.22], [0.7, Vector3(0, 2.15, 0) - RIGHT * 0.22], [0.85, Vector3(0, 2.15, 0) + RIGHT * 0.15], [1.3, Vector3(0, 2.15, 0)]], [[0, 0.0], [0.3, 0.0], [0.32, 1.0], [1.1, 1.0], [1.3, 0.0]])
	Feats.spark(k, m, "Open", 1.0, 0.9, 0.3, 4.0)
	ring(k, m, "Gap", 0.9, 0.3, 0.35, 1.0, 0.4, 0.08)

## The user sets their feet: the floor lights, lines climb the body and the weapon's sign stands over it.
static func stance(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.6, 1.8, 1.0)
	ring(k, m, "Set", 0.06, 0.0, 1.9, 0.95, 0.3, 0.16)
	ring(k, m, "Answer", 0.06, 0.28, 0.7, 1.7, 0.45, 0.1)
	for index: int in 8:
		var angle: float = index * TAU / 8.0 + look.get("turn", 0.0)
		var line: MeshInstance3D = k.column("Rise" + str(index), 0.2, 1.3 + 0.5 * ((index * 3) % 4) / 3.0, k.ramp([[0.0, p[0]], [0.45, p[1]], [1.0, p[2]]]), 1.3, {"rise": 1.4, "top_fade": 1.2, "shift": index * 0.37, "additive": 0.6})
		line.position = Vector3(cos(angle), 0, sin(angle)) * 0.85
		var at: float = 0.26 + (index * 5 % 8) * 0.03
		k.param(line, "amount", [[0, 0.0], [at, 0.0], [at + 0.08, 1.3], [at + 0.5, 0.7], [at + 0.9, 0.0]])
		k.param(line, "age", [[0, 0.0], [1.5, 1.6]])
		k.curve(line, "scale", [[0, Vector3(1, 0.1, 1)], [at, Vector3(1, 0.1, 1), 0.4], [at + 0.2, Vector3.ONE]])
	Shapes.dust(k, "Dust", Color(0.18, 0.16, 0.14), Color(0.55, 0.5, 0.45), 0.24, 0.9, 16, 0.4)
	Forms.accent(k, m, "Shed", 0.3, 0.8, 0.8, 18)

## A look that weighs the target: brackets, a line that runs down it, and an eye.
static func study(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.1, 1.5, 0.7)
	for index: int in 4:
		var side: Vector2 = Vector2(-1.0 if index % 2 == 0 else 1.0, -1.0 if index < 2 else 1.0)
		for arm: int in 2:
			var node: MeshInstance3D = Feats.cut(k, m, "Corner" + str(index) + str(arm), 0.5, 0.0, 0.04, 0.1, 1.0, {"straight": 1.0, "width": 0.16, "tilt": (PI if side.x > 0.0 else 0.0) if arm == 0 else (-PI * 0.5 if side.y > 0.0 else PI * 0.5), "through": -0.4, "cells": 14.0})
			var home: Vector3 = Vector3(0, 0.95, 0) + RIGHT * side.x * 0.72 + Vector3.UP * side.y * 0.85
			k.curve(node, "position", [[0, home + RIGHT * side.x * 0.6 + Vector3.UP * side.y * 0.6, 0.4], [0.24, home]])
	var scan: MeshInstance3D = Feats.cut(k, m, "Scan", 1.7, 1.7, 0.2, 0.08, 0.7, {"straight": 1.0, "width": 0.05, "camera_pull": 1.05})
	k.curve(scan, "position", [[0.2, Vector3(0, 1.75, 0)], [0.6, Vector3(0, 0.2, 0)], [0.98, Vector3(0, 1.75, 0)]])
	picture(k, m, "Sign", look.get("sign", 24), 0.66, [[0.3, Vector3(0, 2.0, 0), 0.4], [0.42, Vector3(0, 2.4, 0)], [1.4, Vector3(0, 2.42, 0)]], [[0, 0.0], [0.3, 0.0], [0.32, 1.0], [1.25, 1.0], [1.45, 0.0]])

## A weapon takes a charge: the blade stands before the user while the matter winds up it and catches.
static func imbue(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.3, 1.6, 0.9)
	var home: Vector3 = Vector3(0, 1.0, 0) + RIGHT * 0.5
	var sword: Node3D = Styles.pivot(k, "Sword")
	k.curve(sword, "position", [[0, home - Vector3(0, 0.5, 0), 0.5], [0.22, home], [1.2, home + Vector3(0, 0.08, 0)], [1.5, home + Vector3(0, 0.5, 0)]])
	var gold: Dictionary = Shapes.material("metal")
	for piece: Array in [["Edge", 1.3, 0.12, PI * 0.5, 0.25, Shapes.material("steel"), 1.2], ["Guard", 0.5, 0.24, 0.0, -0.36, gold, 1.2], ["Grip", 0.4, 0.26, PI * 0.5, -0.53, gold, 0.95]]:
		var node: MeshInstance3D = k.add(piece[0], Styles.quad(Vector2.ONE * float(piece[1])), k.shader("cut", Styles.lit(piece[5]).merged({"energy": piece[6], "camera_pull": 0.9, "cells": float(piece[1]) * 26.0, "straight": 1.0, "tilt": piece[3], "width": piece[2], "head": 1.0})), sword)
		node.position.y = piece[4]
		k.param(node, "tail", [[0, 0.0], [1.2, 0.0, 1.6], [1.45, 1.0]])
	# The charge covers the edge from the guard to the point.
	var coat: MeshInstance3D = k.add("Coat", Styles.quad(Vector2.ONE * 1.4), k.shader("cut", {"deep": m["light"][0], "tint": m["light"][1], "core": (m["light"][1] as Color).lerp(m["light"][2], 0.55), "energy": 1.25, "camera_pull": 1.0, "cells": 36.0, "straight": 1.0, "tilt": PI * 0.5, "width": 0.15}), sword)
	coat.position.y = 0.28
	k.param(coat, "head", [[0, 0.0], [0.34, 0.0], [0.7, 1.0]])
	k.param(coat, "tail", [[0, 0.0], [1.2, 0.0, 1.6], [1.45, 1.0]])
	var points: Array[Vector3] = []
	for step: int in 33:
		var t: float = step / 32.0
		points.append(Vector3(cos(t * TAU * 2.5) * (0.34 - t * 0.2), -0.45 + t * 1.6, sin(t * TAU * 2.5) * (0.34 - t * 0.2)))
	Styles.cord(k, "Wind", points, 0.035, p, 0.24, 0.42, 0.85, {"energy": 1.4}, sword)
	Feats.spark(k, m, "Catch", 1.2, 0.0, 0.7, 6.0)
	k.root.get_node("Catch").position = home + Vector3(0, 0.85, 0)
	Forms.accent(k, m, "Shed", 0.4, 0.7, 1.0, 22)

## A rush that ends in a blow: long lines run up behind it and dust stays where it ran.
static func charge(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 0.9, 0.9)
	for index: int in 5:
		Feats.cut(k, m, "Rush" + str(index), 3.6 - (index % 3) * 0.6, 0.35 + index * 0.3, (index * 2 % 5) * 0.015, 0.05, 0.08, {"straight": 1.0, "width": 0.045, "through": 0.42, "follow": 1})
	Feats.cut(k, m, "Swing", 3.2, 1.0, 0.03, 0.09, 0.08, {"tilt": -0.2, "flip": -1.0, "width": 0.42, "through": 0.42, "reach": 1.35, "follow": 2})
	Feats.spark(k, m, "Hit", 1.9, 0.95, 0.03, 10.0)
	Feats.chips(k, m, "Chips", 0.04, 28)
	Forms.puffs(k, {"matter": "smoke", "light": m["light"], "solid": m["solid"] if look["material"] != "steel" else Shapes.material("wind")["solid"]}, "Trail", 28, 0.0, 0.7, Vector2(0.35, 0.7), {"radius": 0.35, "offset": Vector3(0, 0.15, -0.9), "direction": Vector3(0, 0.2, -1), "spread": 20.0, "speed": Vector2(0.8, 3.2), "damping": Vector2(3, 5)}, 0.5)

## The blow takes the wits: a star on the head, then small ones circle it.
static func daze(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.1, 1.3, 0.8)
	Feats.spark(k, Shapes.material("steel"), "Hit", 1.9, 1.35, 0.0, 10.0)
	Feats.chips(k, m, "Chips", 0.0, 18, 1.35)
	var halo: Node3D = Styles.pivot(k, "Dizzy")
	halo.position.y = 1.95
	k.curve(halo, "rotation", [[0, Vector3(0.2, 0, 0)], [1.5, Vector3(0.2, -11.0, 0.15)]])
	for index: int in 5:
		var angle: float = index * TAU / 5.0
		var star: MeshInstance3D = k.add("Star" + str(index), Styles.quad(Vector2.ONE * 0.42), k.shader("star", Styles.lit(m).merged({"points": 4.0, "shift": index * 1.0, "energy": 1.6, "cells": 11.0, "amount": 1.0})), halo)
		star.position = Vector3(cos(angle), 0, sin(angle)) * 0.55
		k.curve(star, "scale", [[0, Styles.HIDDEN], [0.1 + index * 0.02, Styles.HIDDEN, 0.4], [0.24 + index * 0.02, Vector3.ONE], [1.2, Vector3.ONE], [1.45, Styles.HIDDEN]])
	var path: MeshInstance3D = k.band("Path", 0.55, 0.05, m["light"][1], m["light"][2], 1.2, {"breakup": 0.4, "cover": 0.5}, TAU, halo)
	k.param(path, "amount", [[0, 0.0], [0.12, 0.0], [0.25, 0.8], [1.15, 0.6], [1.4, 0.0]])

## A quick hand: the picture of what was taken jumps from the target.
static func filch(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.0, 1.1, 0.6)
	Feats.cut(k, m, "Snatch", 2.0, 0.85, 0.0, 0.09, 0.03, {"tilt": -2.2, "flip": 1.0, "width": 0.2, "reach": 1.2, "through": 0.3, "follow": 2})
	Feats.spark(k, m, "Pop", 1.0, 0.9, 0.09, 6.0)
	picture(k, m, "Prize", look.get("sign", 34), 0.66, [[0.09, Vector3(0, 0.9, 0), 0.4], [0.34, Vector3(0, 2.2, 0)], [0.45, Vector3(0, 2.05, 0)], [1.3, Vector3(0, 2.1, 0)]], [[0, 0.0], [0.09, 0.0], [0.1, 1.0], [1.1, 1.0], [1.35, 0.0]], {"recolour": 0.0})
	k.emit("Glint", 10, 0.3, 0.45, Vector2(0.25, 0.5), k.motes(1, m["light"][1], m["light"][2], 2.4), {"radius": 0.4, "offset": Vector3(0, 2.1, 0), "burst": 0.1, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})
