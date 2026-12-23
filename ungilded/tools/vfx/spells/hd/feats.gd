extends RefCounted
## Main shapes for class abilities: what a weapon, a fist, a guard, a shout and a hunter's eye leave in the air.
## Same contract as styles.gd. A blow starts on contact, so its first frame is the brightest.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")

## swing: seconds the edge takes. rest: seconds the whole path stays before its tail runs after the edge. through: a share of size.
static func cut(k: Kit, m: Dictionary, label: String, size: float, height: float, at: float, swing: float, rest: float, values: Dictionary) -> MeshInstance3D:
	values["through"] = float(values.get("through", 0.0)) * size
	var node: MeshInstance3D = k.add(label, Styles.quad(Vector2.ONE * size), k.shader("cut", Styles.lit(m).merged({"energy": 1.35, "camera_pull": 1.0, "cells": size * 26.0}).merged(values, true)))
	node.position.y = height
	k.param(node, "head", [[0, 0.0], [at, 0.0, 0.7], [at + swing, 1.0]])
	k.param(node, "tail", [[0, 0.0], [at + swing * 0.7 + rest, 0.0, 1.6], [at + swing + rest + 0.2, 1.0]])
	return node

static func spark(k: Kit, m: Dictionary, label: String, size: float, height: float, at: float, points: float = 9.0, slide: Vector2 = Vector2.ZERO) -> void:
	var star: MeshInstance3D = k.add(label, Styles.quad(Vector2.ONE * size), k.shader("star", Styles.lit(m).merged({"points": points, "shift": at + size, "energy": 1.4, "camera_pull": 1.15, "cells": size * 26.0, "slide": slide})))
	star.position.y = height
	k.param(star, "amount", [[0, 0.0 if at > 0.0 else 1.0], [at, 1.0], [at + 0.12, 1.0], [at + 0.22, 0.0]])
	k.param(star, "hollow", [[0, 0.0], [at + 0.03, 0.0], [at + 0.2, 1.0, 0.7]])
	k.curve(star, "scale", [[at, Vector3.ONE * 0.5, 0.4], [at + 0.06, Vector3.ONE], [at + 0.22, Vector3.ONE * 1.2]])

static func chips(k: Kit, m: Dictionary, label: String, at: float, count: int, height: float = 0.8) -> void:
	var p: Array = m["light"]
	k.emit(label, count, at, 0.42, Vector2(0.25, 0.6), k.motes(3, p[1], p[2], 2.2), {"radius": 0.12, "offset": Vector3(0, height, 0), "speed": Vector2(3.0, 6.5), "damping": Vector2(7, 11), "gravity": Vector3(0, -7, 0), "stretch": 7.0, "spin": false, "burst": 0.5})

## One heavy swing from over the shoulder into the floor. The steel strikes hot.
static func cleave(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var hot: Dictionary = Shapes.material("fire") if look["material"] == "steel" else m
	Shapes.floor_light(k, m, 1.7, 1.2, 1.0)
	cut(k, m, "Swing", 3.7, 1.0, 0.0, 0.08, 0.08, {"tilt": -0.45, "flip": -1.0, "width": 0.58, "through": 0.4, "reach": 1.45, "follow": 2})
	cut(k, m, "Echo", 2.8, 1.0, 0.06, 0.12, 0.03, {"tilt": -0.38, "flip": -1.0, "width": 0.24, "through": 0.36, "reach": 1.3, "camera_pull": 0.8, "energy": 0.9, "follow": 2})
	spark(k, hot, "Bite", 2.3, 0.75, 0.0, 13.0)
	chips(k, hot, "Chips", 0.02, 40)
	var ring: MeshInstance3D = k.band("Shock", 0.9, 0.26, m["light"][1], m["light"][2], 1.5, {"hard": 0.7, "breakup": 0.5, "cover": 0.6})
	ring.position.y = 0.08
	k.curve(ring, "scale", [[0.07, Vector3.ONE * 0.4, 0.45], [0.4, Vector3.ONE * 1.9]])
	k.param(ring, "amount", [[0, 0.0], [0.07, 0.0], [0.09, 1.2], [0.4, 0.0]])
	Shapes.dust(k, "Dust", Color(0.2, 0.17, 0.15), Color(0.62, 0.56, 0.5), 0.08, 0.7, 30, 0.6)
	k.emit("Stone", 14, 0.07, 0.75, Vector2(0.12, 0.28), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 0.5, "spread": 34.0, "speed": Vector2(2.6, 5.4), "gravity": Vector3(0, -13, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})

## Two cuts that cross on the chest, and the cross flashes once when the second is through.
static func crossed(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.0, 0.9)
	cut(k, m, "First", 2.6, 1.3, 0.0, 0.07, 0.12, {"tilt": -0.6, "flip": -1.0, "width": 0.42, "through": 0.42, "reach": 1.1, "follow": 2})
	cut(k, m, "Second", 2.6, 1.3, 0.12, 0.07, 0.1, {"tilt": PI + 0.6, "flip": 1.0, "width": 0.42, "through": 0.42, "reach": 1.1, "follow": 2})
	spark(k, m, "Bite0", 1.1, 1.0, 0.0)
	spark(k, m, "Bite1", 1.5, 0.9, 0.13)
	for index: int in 2:
		cut(k, m, "Cross" + str(index), 2.5, 0.85, 0.24, 0.05, 0.1, {"straight": 1.0, "tilt": -0.75 if index == 0 else PI + 0.75, "width": 0.13, "energy": 1.7, "camera_pull": 1.2})
	spark(k, Shapes.material("fire"), "Bite2", 1.5, 0.85, 0.25, 7.0)
	chips(k, m, "Chips0", 0.02, 16)
	chips(k, m, "Chips1", 0.14, 20)
	chips(k, Shapes.material("fire"), "Chips2", 0.25, 26)

## Fists land three times, quicker than the eye: two short blows and one that drives through the far side.
static func pummel(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var low: bool = look.get("low", false)
	var high: float = 0.75 if low else 1.05
	Shapes.floor_light(k, m, 1.1, 0.8, 0.8)
	var spots: Array[Vector2] = [Vector2(0.22 if low else -0.25, 0.28), Vector2(-0.2 if low else 0.22, -0.26), Vector2.ZERO]
	for index: int in 3:
		var last: bool = index == 2
		var at: float = index * 0.075
		spark(k, m, "Fist" + str(index), 1.7 if last else 1.0, high, at, 9.0 if last else 6.0, spots[index])
		cut(k, m, "Arm" + str(index), 1.9 if last else 1.3, high, at, 0.05, 0.03, {"slide": spots[index], "straight": 1.0, "width": 0.17 if last else 0.1, "through": 0.42, "follow": 1})
	# What the last one drives out of the far side.
	for index: int in 5:
		var out: float = (index - 2) * 0.33
		cut(k, m, "Ray" + str(index), 1.15 - absf(out) * 0.35, high, 0.17, 0.07, 0.03, {"straight": 1.0, "width": 0.1, "tilt": out, "through": -0.72, "follow": 1})
	chips(k, m, "Chips", 0.15, 30, high)

## Two blades sweep up from the sides, ring where they meet and stay crossed before the chest.
static func guard(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.5, 0.9)
	var right: Vector3 = Vector3(1, 0, -1).normalized()
	var gold: Dictionary = Shapes.material("metal")
	for index: int in look.get("blades", 2):
		var side: float = -1.0 if index == 0 else 1.0
		cut(k, m, "Sweep" + str(index), 2.1, 0.95, index * 0.04, 0.1, 0.02, {"tilt": 0.0 if side > 0.0 else PI, "flip": side, "width": 0.3, "reach": 1.0, "through": 0.05})
		# Each sword is a blade of light with a gold guard and grip, leaning over the other shoulder.
		var lean: float = PI * 0.5 - side * 0.8
		var sword: Node3D = Styles.pivot(k, "Sword" + str(index))
		var rest: Vector3 = Vector3(0, 0.95, 0)
		k.curve(sword, "position", [[0, rest + right * side * -0.9 - Vector3(0, 0.4, 0), 1.6], [0.15, rest + right * side * 0.08], [0.2, rest - right * side * 0.07], [0.26, rest], [1.15, rest], [1.45, rest + Vector3(0, 0.25, 0)]])
		var along: Vector3 = right * cos(lean) + Vector3.UP * sin(lean)
		for piece: Array in [["Edge", 1.35, 0.13, lean, 0.22, m, 1.5], ["Guard", 0.42, 0.24, lean + PI * 0.5, -0.42, gold, 1.3], ["Grip", 0.36, 0.26, lean, -0.58, gold, 1.0]]:
			var node: MeshInstance3D = k.add(piece[0] + str(index), Styles.quad(Vector2.ONE * float(piece[1])), k.shader("cut", Styles.lit(piece[5]).merged({"energy": piece[6], "camera_pull": 0.9 + index * 0.05, "cells": float(piece[1]) * 26.0, "straight": 1.0, "tilt": piece[3], "width": piece[2], "head": 1.0})), sword)
			node.position = along * float(piece[4])
			k.param(node, "tail", [[0, 0.0], [1.15, 0.0, 1.6], [1.42, 1.0]])
	spark(k, m, "Clash", 1.6, 1.05, 0.15, 8.0)
	chips(k, Shapes.material("fire"), "Chips", 0.16, 30, 1.05)
	k.halo("Gleam", 0.75, 1.05, m["light"][1], m["light"][2], 1.0, [[0, 0.0], [0.15, 0.0], [0.17, 1.3], [0.45, 0.35], [1.15, 0.3], [1.45, 0.0]], 2.4, 0.8, 0.75)
	# A line of steel on the floor marks the ground that is held.
	var line: MeshInstance3D = k.band("Held", 0.95, 0.12, m["light"][1], m["light"][2], 1.6, {"hard": 0.8, "breakup": 0.25, "cover": 0.8, "edge": 0.3})
	line.position.y = 0.06
	k.curve(line, "scale", [[0.14, Vector3.ONE * 0.4, 0.4], [0.32, Vector3.ONE]])
	k.param(line, "amount", [[0, 0.0], [0.14, 0.0], [0.17, 1.2], [1.1, 0.8], [1.45, 0.0]])

## A roar: the mouth bursts, and torn crescents of it fly along +z with a red haze behind them.
static func shout(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var mouth: Vector3 = Vector3(0, 1.2, 0.2)
	spark(k, m, "Burst0", 1.7, 1.2, 0.0, 13.0)
	spark(k, m, "Burst1", 1.4, 1.2, 0.2, 11.0)
	for index: int in 4:
		var at: float = 0.02 + index * 0.095
		var big: float = [3.7, 2.8, 4.2, 3.2][index]
		var wave: MeshInstance3D = cut(k, m, "Wave" + str(index), 1.0, 1.2, at, 0.05, 0.36, {"width": 0.4, "reach": 0.72, "through": 0.35, "follow": 1, "flip": 1.0 if index % 2 == 0 else -1.0, "cells": 46.0, "energy": 1.55})
		k.curve(wave, "position", [[at, mouth, 0.7], [at + 0.5, mouth + Vector3(0, -0.25, 4.6)]])
		k.curve(wave, "scale", [[at, Vector3.ONE * 0.5, 0.6], [at + 0.5, Vector3.ONE * big]])
	puffs_red(k, m, mouth)
	k.emit("Spit", 34, 0.0, 0.45, Vector2(0.4, 0.9), k.motes(3, p[1], p[2], 2.0), {"radius": 0.1, "offset": mouth, "direction": Vector3(0, 0, 1), "spread": 26.0, "speed": Vector2(6.0, 11.0), "damping": Vector2(7, 12), "stretch": 8.0, "spin": false, "burst": 0.3})
	k.pool("FloorLight", 1.8, p[1], p[1], 1.2, [[0, 0.0], [0.05, 1.3], [0.4, 0.8], [0.8, 0.0]])
	k.light("Glow", p[1], 3.6, Vector3(0, 1.1, 1.2), [[0, 0.0], [0.04, 2.2], [0.7, 0.0]])

static func puffs_red(k: Kit, m: Dictionary, mouth: Vector3) -> void:
	Forms.puffs(k, {"matter": "smoke", "light": m["light"], "solid": m["solid"]}, "Haze", 26, 0.04, 0.65, Vector2(0.35, 0.8), {"radius": 0.1, "offset": mouth, "direction": Vector3(0, -0.05, 1), "spread": 18.0, "speed": Vector2(3.0, 7.5), "damping": Vector2(5, 8), "burst": 0.4}, 0.5)

## What the frightened creature sees: a shade climbs up behind it, opens two eyes and a grin, and sinks again.
static func dread(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var red: Dictionary = m
	m = Shapes.material("void").merged({"floor": look.get("floor", "round"), "turn": 0.0})
	Shapes.floor_light(k, m, 1.3, 1.5, 0.9)
	var back: Vector3 = Vector3(-1, 0, -1).normalized() * 0.55
	var right: Vector3 = Vector3(1, 0, -1).normalized()
	for step: int in 3:
		Forms.puffs(k, m, "Shade" + str(step), 20, 0.02 + step * 0.07, 1.25, Vector2(0.6, 1.0) * (1.0 + step * 0.12), {"from": "ring", "radius": 0.35 + step * 0.08, "height": 0.3, "offset": back + Vector3(0, 0.5 + step * 0.72, 0), "direction": Vector3.UP, "spread": 12.0, "speed": Vector2(0.15, 0.6), "burst": 0.8, "turbulence": 0.7, "scale": [[0, 0.2], [0.15, 1.0], [0.75, 1.1], [1, 0.5]]}, 0.95)
	var face: Vector3 = back + Vector3(0, 2.15, 0)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var eye: MeshInstance3D = cut(k, red, "Eye" + str(index), 0.62, 0.0, 0.2, 0.07, 0.75, {"straight": 1.0, "width": 0.3, "tilt": side * 0.42 if index == 1 else PI - 0.42, "camera_pull": 0.5, "cells": 18.0, "energy": 2.0})
		k.curve(eye, "position", [[0.2, face + right * side * 0.33], [0.9, face + right * side * 0.36 + Vector3(0, 0.08, 0)]])
	for index: int in 6:
		var tooth: MeshInstance3D = cut(k, red, "Tooth" + str(index), 0.34 if index in [2, 3] else 0.26, 0.0, 0.3 + absf(index - 2.5) * 0.015, 0.05, 0.62, {"straight": 1.0, "width": 0.34, "tilt": PI * 0.5 + (0.45 if index % 2 == 0 else -0.45), "camera_pull": 0.5, "cells": 11.0, "energy": 1.7})
		tooth.position = face + right * (index - 2.5) * 0.16 + Vector3(0, -0.42 + absf(index - 2.5) * 0.045, 0)
	# The creature itself shakes off cold sweat.
	k.emit("Sweat", 12, 0.18, 0.5, Vector2(0.12, 0.24), k.shader("glyph", Forms.glyphs(35, 1, m["solid"], 0.0)), {"radius": 0.3, "offset": Vector3(0, 1.25, 0), "spread": 60.0, "speed": Vector2(1.4, 2.6), "gravity": Vector3(0, -7, 0), "spin": false, "burst": 0.3, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## Five lines of music wind up round the singer with the notes riding on them, and the tune rolls out over the floor.
static func anthem(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 2.4, 1.7, 0.9)
	var staff: Node3D = Styles.pivot(k, "Staff")
	k.curve(staff, "rotation", [[0, Vector3.ZERO, 0.7], [1.75, Vector3(0, -4.4, 0)]])
	var at: Callable = func(t: float, line: float) -> Vector3:
		var angle: float = t * TAU * 1.35
		var out: float = 0.75 + t * 0.55
		return Vector3(cos(angle) * out, 0.25 + t * 1.35 + line * 0.095 + sin(t * 9.0) * 0.07, sin(angle) * out)
	for line: int in 5:
		var points: Array[Vector3] = []
		for step: int in 41:
			points.append(at.call(step / 40.0, float(line)))
		Styles.cord(k, "Line" + str(line), points, 0.022, m["light"], 0.02 + line * 0.015, 0.5, 1.2, {"energy": 1.3}, staff)
	for index: int in 9:
		var t: float = 0.08 + index * 0.105
		var note: MeshInstance3D = k.add("Note" + str(index), Styles.quad(Vector2.ONE * (0.56 if index % 3 == 0 else 0.46)), k.shader("glyph", Forms.glyphs(45, 1, m["solid"], 1.0, {"energy": 1.3, "camera_pull": 0.1})), staff)
		var home: Vector3 = at.call(t, 1.0 + (index * 2) % 4)
		var start: float = 0.06 + t * 0.46
		k.curve(note, "position", [[start, home], [start + 0.08, home + Vector3.UP * 0.16], [start + 0.2, home], [1.15 + index * 0.02, home], [1.75, home * Vector3(1.9, 1, 1.9) + Vector3.UP * 0.9]])
		k.curve(note, "scale", [[0, Styles.HIDDEN], [start, Styles.HIDDEN], [start + 0.07, Vector3.ONE * 1.3], [start + 0.16, Vector3.ONE], [1.5, Vector3.ONE], [1.75, Styles.HIDDEN]])
	for index: int in 3:
		var ring: MeshInstance3D = k.band("Roll" + str(index), 1.0, 0.07 if index != 0 else 0.12, p[1], p[2], 1.6, {"hard": 0.7, "breakup": 0.12, "cover": 0.8, "edge": 0.25})
		var start: float = 0.1 + index * 0.3
		ring.position.y = 0.06
		k.curve(ring, "scale", [[start, Vector3(0.4, 1, 0.4), 0.55], [start + 0.75, Vector3(4.2, 1, 4.2)]])
		k.param(ring, "amount", [[0, 0.0], [start, 0.0], [start + 0.04, 1.1], [start + 0.45, 0.8], [start + 0.75, 0.0]])
	k.emit("Gold", 30, 0.1, 1.1, Vector2(0.1, 0.22), k.motes(1, p[1], p[2], 2.0, 0.4), {"from": "ring", "radius": 1.6, "inner": 0.4, "height": 0.3, "offset": Vector3(0, 0.3, 0), "spread": 12.0, "speed": Vector2(0.7, 1.7), "burst": 0.3})

## Four brackets close on the prey, turn a quarter and lock.
static func reticle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.3, 1.5, 0.9)
	for index: int in 4:
		var angle: float = index * PI * 0.5
		var arc: MeshInstance3D = k.band("Bracket" + str(index), 0.95, 0.2, p[1], p[2], 1.9, {"upright": 1.0, "hard": 0.85, "breakup": 0.0, "cover": 1.0, "edge": 0.8, "camera_pull": 1.0}, PI * 0.3)
		arc.position.y = 0.9
		k.curve(arc, "scale", [[0, Vector3.ONE * 2.6, 0.5], [0.34, Vector3.ONE * 0.9], [0.42, Vector3.ONE], [1.2, Vector3.ONE], [1.45, Vector3.ONE * 1.25]])
		k.param(arc, "tilt", [[0, angle - PI * 0.9, 0.5], [0.36, angle + PI * 0.1], [1.45, angle + PI * 0.18]])
		k.param(arc, "amount", [[0, 0.0], [0.08, 0.9], [0.36, 1.5], [0.5, 1.0], [1.2, 0.9], [1.45, 0.0]])
		cut(k, m, "Tick" + str(index), 1.0, 0.9, 0.34, 0.08, 0.7, {"straight": 1.0, "tilt": angle + PI * 0.25 + PI, "width": 0.09, "through": 0.95})
	spark(k, m, "Lock", 1.0, 0.9, 0.36, 4.0)

## A stream pours out of the mouth, widens along +z and rolls up where it ends. The middle of the cone is the origin.
static func dragonfire(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	# A short cone holds fewer and smaller flames, or it burns out to white.
	var fit: float = minf(1.0, half / 3.0)
	var mouth: Vector3 = Vector3(0, 1.0, -half + 0.3)
	k.pool("FloorLight", half * 1.35, p[1], p[1], 1.4 * fit * fit, [[0, 0.0], [0.2, 1.3], [0.7, 0.9], [1.4, 0.0]])
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.2), half * 2.4, Vector3(0, 1.2, 0), [[0, 0.0], [0.15, 3.0 * fit * fit], [0.6, 2.2 * fit * fit], [1.2, 0.0]])
	Forms.puffs(k, m, "Stream", int(50 * fit * fit), 0.0, 0.6, Vector2(0.7, 1.5) * sqrt(fit), {"radius": 0.06, "offset": mouth, "direction": Vector3(0, -0.1, 1), "spread": 22.0, "speed": Vector2(1.4, 1.8) * run, "burst": 0.7, "scale": [[0, 0.2], [0.35, 0.7], [1, 1.3]]}, 0.9)
	# Tongues blown along the cone, row by row behind the front of the stream, so the whole of it is seen to burn.
	var random: RandomNumberGenerator = Styles.dice(look, 21)
	var number: int = 0
	for stage: int in 4:
		var far: float = run * (0.16 + stage * 0.22)
		Forms.puffs(k, m, "Body" + str(stage), int((14 + stage * 8) * fit * fit), 0.06 + stage * 0.075, 0.75, Vector2(0.9, 1.5) * sqrt(fit) * (1.0 + stage * 0.16), {"radius": (0.3 + stage * 0.42) * fit, "offset": Vector3(0, 0.55, -half + far), "direction": Vector3(0, 0.25, 1), "spread": 28.0, "speed": Vector2(0.8, 2.4), "burst": 0.85}, 0.9)
	for row: int in [2, 3, 4]:
		var out: float = run * (0.05 + row * 0.15)
		for place: int in row + (2 if fit >= 1.0 else 0):
			var angle: float = (float(place) / (row + 1 if fit >= 1.0 else row - 1) - 0.5) * PI * 0.42 + random.randf_range(-0.06, 0.06)
			var tongue: MeshInstance3D = k.column("Flame" + str(number), (1.55 + row * 0.14) * fit, (random.randf_range(2.1, 2.9) + row * 0.15) * fit, k.ramp([[0.0, Color(0.35, 0.02, 0.0)], [0.4, p[0]], [0.7, p[1]], [1.0, p[2]]]), 1.2, {"flame": 1.0, "shift": number * 0.29, "rise": 1.7, "top_fade": 0.6, "additive": 0.85 if fit >= 1.0 else 0.2, "foot": 1.0, "lean": 0.76})
			tongue.position = Vector3(sin(angle) * out, maxf(0.12, 0.75 - row * 0.22), -half + cos(angle) * out + random.randf_range(-0.25, 0.25))
			tongue.rotation.y = angle
			var at: float = 0.08 + row * 0.075
			k.param(tongue, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.5], [at + 0.3, 1.1], [0.55 + row * 0.09, 0.9], [0.85 + row * 0.12, 0.0]])
			k.param(tongue, "age", [[0, 0.0], [1.5, 2.0]])
			k.curve(tongue, "scale", [[0, Vector3(0.6, 0.1, 1)], [at, Vector3(0.6, 0.1, 1), 0.4], [at + 0.12, Vector3(1.05, 1.4, 1)], [at + 0.26, Vector3.ONE], [0.95, Vector3(1.0, 0.9, 1)], [1.4, Vector3(0.6, 0.3, 1)]])
			number += 1
	k.emit("Rush", 40, 0.0, 0.4, Vector2(0.6, 1.3), k.motes(3, p[1], p[2], 2.4), {"radius": 0.08, "offset": mouth, "direction": Vector3(0, -0.06, 1), "spread": 20.0, "speed": Vector2(1.9, 2.5) * run, "stretch": 8.0, "spin": false, "burst": 0.7})
	k.halo("Mouth", 0.75, 0.0, p[1], p[2], 1.6, [[0, 1.4], [0.5, 1.1], [0.75, 0.0]], 2.2, 0.6, 0.7).position = mouth
	Forms.accent(k, m, "Shed", 0.3, half * 0.8, 0.9, 34)
	Shapes.dust(k, "Smoke", Color(0.05, 0.04, 0.05), Color(0.3, 0.24, 0.22), 0.75, half * 0.85, 34, 0.55)
