extends RefCounted
## What a smaller monster leaves on its way to a Strike: paw, claw and boot prints, and the beat of wings. One call is one
## stride. Same contract as feats.gd: +z points the way it goes.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const PAW: int = 0
const CLAW: int = 1
const BOOT: int = 2
const FEATHER: int = 3

static func drawing(k: Kit, kind: int, m: Dictionary, cells: float) -> ShaderMaterial:
	return k.shader("print", {"kind": kind, "dark": (m["solid"][0] as Color).darkened(0.35), "rim": m["solid"][2], "cells": cells})

## Two feet come down one after the other, press a print into the floor and throw what lies there back.
static func tracks(k: Kit, m: Dictionary, kind: int, size: float) -> void:
	var p: Array = m["light"]
	for index: int in 2:
		var side: float = -0.24 if index == 0 else 0.24
		var at: float = index * 0.08
		var foot: Vector3 = Vector3(side, 0.028, index * 0.5 - 0.35)
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * size
		quad.orientation = PlaneMesh.FACE_Y
		var step: MeshInstance3D = k.add("Print" + str(index), quad, drawing(k, kind, m, size * 26.0))
		step.material_override.render_priority = 9
		step.position = foot
		# The drawing's top is the toes, and they point along +z.
		step.rotation.y = PI + side * 0.7
		k.param(step, "amount", [[0, 0.0], [at, 0.0], [at + 0.02, 1.0], [1.05, 0.9], [1.5, 0.0]])
		k.param(step, "heat", [[0, 0.0], [at, 0.0], [at + 0.02, 0.9], [at + 0.22, 0.0]])
		Moves.ring(k, m, "Tap" + str(index), 0.06, at, 0.1, 0.5, 0.2, 0.12)
		(k.root.get_node("Tap" + str(index)) as Node3D).position += foot
		Forms.puffs(k, m, "Scuff" + str(index), 8, at, 0.6, Vector2(0.3, 0.62), {"radius": 0.14, "offset": foot + Vector3(0, 0.14, -0.1), "direction": Vector3(side, 0.55, -1), "spread": 30.0, "speed": Vector2(0.9, 2.4), "damping": Vector2(2, 4)}, 0.65)
		k.emit("Grit" + str(index), 7, at, 0.45, Vector2(0.07, 0.15), k.motes(0, m["solid"][1], m["solid"][2], 1.1), {"radius": 0.12, "offset": foot + Vector3(0, 0.08, 0), "direction": Vector3(side, 1.0, -1.1), "spread": 28.0, "speed": Vector2(1.8, 3.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	k.emit("Rush", 8, 0.0, 0.28, Vector2(0.28, 0.6), k.motes(3, p[1], p[2], 1.5), {"radius": 0.3, "offset": Vector3(0, 0.6, -0.5), "direction": Vector3(0, 0, -1), "spread": 4.0, "speed": Vector2(1.5, 3.0), "stretch": 7.0, "spin": false, "burst": 0.6})

static func pawfall(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	tracks(k, m, PAW, 0.62)

static func clawfall(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	tracks(k, m, CLAW, 0.7)

static func bootfall(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	tracks(k, m, BOOT, 0.56)

## One beat of wings: air curls down on both sides, flattens on the floor in a ring, and loose feathers rock down after it.
static func wingbeat(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		for line: int in 3:
			var points: Array[Vector3] = []
			for step: int in 12:
				var t: float = step / 11.0
				var turn: float = t * PI * 0.95
				points.append(Vector3(side * (0.35 + line * 0.16 + sin(turn) * (0.75 - line * 0.12)), 1.7 - t * 1.45 + line * 0.06, -0.1 - line * 0.22 - t * 0.25))
			var curl: MeshInstance3D = k.add("Curl%d%d" % [index, line], Shapes.tube(points, 0.045 - line * 0.01, 5), k.shader("strand", {"dark": p[0], "mid": p[1], "bright": p[2], "energy": 1.25}))
			k.param(curl, "head", [[0, 0.0], [line * 0.03, 0.0, 0.6], [0.26 + line * 0.03, 1.15]])
			k.param(curl, "dissolve", [[0, 0.0], [0.2 + line * 0.03, 0.0], [0.55, 1.05]])
	Moves.ring(k, m, "Wash", 0.07, 0.12, 0.35, 1.7, 0.42, 0.2)
	Forms.puffs(k, m, "Swept", 14, 0.13, 0.65, Vector2(0.35, 0.75), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.14, 0), "spread": 20.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(1.6, 3.4), "damping": Vector2(3, 5)}, 0.5)
	for index: int in 3:
		var from: Vector3 = Vector3([-0.8, 0.75, -0.25][index], 1.45 - index * 0.18, -0.35 - index * 0.2)
		var drift: float = [0.35, -0.3, 0.42][index]
		var quad: MeshInstance3D = k.add("Feather" + str(index), Styles.quad(Vector2.ONE * (0.42 - index * 0.05)), drawing(k, FEATHER, {"solid": [Color(0.75, 0.72, 0.66), Color(0.8, 0.78, 0.72), Color(0.42, 0.36, 0.3)]}, 13.0))
		k.curve(quad, "position", [[0, from], [0.45, from + Vector3(drift, -0.4, -0.1)], [0.85, from + Vector3(-drift * 0.5, -0.8, -0.2)], [1.25, from + Vector3(drift * 0.6, -1.2, -0.25)]])
		k.curve(quad, "rotation", [[0, Vector3(-0.6, 0.78, 0.5 + index)], [0.45, Vector3(-0.6, 0.78, 1.3 + index)], [0.85, Vector3(-0.6, 0.78, 0.2 + index)], [1.25, Vector3(-0.6, 0.78, 1.1 + index)]])
		k.param(quad, "amount", [[0, 0.0], [0.1 + index * 0.04, 0.0], [0.14 + index * 0.04, 1.0], [1.05, 1.0], [1.3, 0.0]])
