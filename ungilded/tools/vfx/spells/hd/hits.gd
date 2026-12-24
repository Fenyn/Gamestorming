extends RefCounted
## Every ordinary hit, by kind of damage. These play more than anything else in a fight, so they are small, over in
## half a second and quieter than any ability. hard is the critical hit. Same contract as feats.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const CHEST: float = 0.95
## Points of the star, by what the element throws off.
const POINTS: Dictionary = {"embers": 9.0, "shards": 6.0, "bolts": 5.0, "notes": 14.0, "sparks": 5.0, "bubbles": 11.0, "motes": 8.0}

## What the wound throws, away from the one who strikes.
static func spatter(k: Kit, m: Dictionary, count: int, at: float, power: float, spread: float) -> void:
	k.emit("Spatter", count, at, 0.5, Vector2(0.14, 0.3), k.motes(0, m["light"][1], (m["light"][1] as Color).lerp(m["light"][2], 0.12), 1.15), {"radius": 0.1, "offset": Vector3(0, CHEST, 0.1), "direction": Vector3(0, 0.45, 1), "spread": spread, "speed": Vector2(1.6, 4.4) * power, "gravity": Vector3(0, -12, 0), "burst": 0.7, "scale": [[0, 1.0], [0.75, 0.9], [1, 0.0]]})

## An edge passes: one thin crescent and a line of red behind it.
static func slit(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var hard: bool = look.get("hard", false)
	var size: float = 2.9 if hard else 2.1
	var red: Dictionary = Shapes.material("blood")
	Shapes.floor_light(k, m, 0.9, 0.4, 0.5)
	Feats.cut(k, m, "Edge", size, CHEST, 0.0, 0.05, 0.05, {"tilt": -0.55, "flip": -1.0, "width": 0.3 if hard else 0.24, "reach": 1.1, "through": 0.4, "follow": 2})
	Feats.cut(k, red, "Wound", size * 0.8, CHEST, 0.03, 0.06, 0.17, {"tilt": -0.55, "flip": -1.0, "width": 0.12, "reach": 1.0, "through": 0.36, "follow": 2, "energy": 1.2, "camera_pull": 1.2})
	if hard:
		Feats.cut(k, m, "Back", size * 0.95, CHEST, 0.09, 0.05, 0.06, {"tilt": PI + 0.55, "flip": 1.0, "width": 0.24, "reach": 1.1, "through": 0.4, "follow": 2})
		Feats.spark(k, m, "Bite", 1.7, CHEST, 0.1, 9.0)
	spatter(k, red, 28 if hard else 16, 0.02, 1.25 if hard else 1.0, 34.0)

## A point goes in: one narrow line, a four pointed glint, a short spurt out of the far side.
static func prick(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var hard: bool = look.get("hard", false)
	var red: Dictionary = Shapes.material("blood")
	Shapes.floor_light(k, m, 0.8, 0.4, 0.5)
	Feats.cut(k, m, "Point", 3.2 if hard else 2.3, CHEST, 0.0, 0.04, 0.06, {"straight": 1.0, "width": 0.09 if hard else 0.07, "tilt": -0.12, "through": 0.1, "follow": 1})
	Feats.spark(k, m, "Glint", 1.7 if hard else 1.0, CHEST, 0.0, 4.0)
	if hard:
		Feats.spark(k, red, "Burst", 1.5, CHEST, 0.07, 7.0)
		Moves.ring(k, m, "Shock", 0.08, 0.05, 0.3, 1.2, 0.25, 0.12)
	spatter(k, red, 26 if hard else 15, 0.03, 1.5 if hard else 1.2, 13.0)

## Something blunt lands: a fat star, short rays round it, dust knocked off.
static func thump(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var hard: bool = look.get("hard", false)
	Shapes.floor_light(k, m, 0.9, 0.4, 0.5)
	Feats.spark(k, m, "Hit", 2.2 if hard else 1.5, CHEST, 0.0, 8.0)
	var rays: int = 7 if hard else 5
	for index: int in rays:
		Feats.cut(k, m, "Ray" + str(index), 1.5 if hard else 1.1, CHEST, 0.03, 0.06, 0.03, {"straight": 1.0, "width": 0.08, "tilt": index * TAU / rays + 0.35, "through": -0.75, "follow": 1})
	if hard:
		Feats.spark(k, Shapes.material("blood"), "Hit2", 1.4, CHEST, 0.07, 7.0)
		Moves.ring(k, m, "Shock", 0.08, 0.04, 0.3, 1.5, 0.28, 0.18)
	k.emit("Knock", 14 if hard else 8, 0.02, 0.45, Vector2(0.1, 0.22), k.motes(2, m["light"][1], m["light"][2], 1.4), {"radius": 0.15, "offset": Vector3(0, CHEST, 0.1), "direction": Vector3(0, 0.4, 1), "spread": 50.0, "speed": Vector2(1.8, 4.4), "gravity": Vector3(0, -11, 0), "turn": 300.0, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Shapes.dust(k, "Dust", Color(0.2, 0.17, 0.15), Color(0.62, 0.56, 0.5), 0.03, 0.4, 14 if hard else 8, 0.45)

## Damage with no weapon in it, such as a burn that goes on: a small star and what the element throws off.
static func singe(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var hard: bool = look.get("hard", false)
	Shapes.floor_light(k, m, 0.9, 0.5, 0.6)
	Feats.spark(k, m, "Hit", 1.9 if hard else 1.25, CHEST, 0.0, POINTS.get(m["accent"], 7.0))
	Forms.puffs(k, m, "Puff", 14 if hard else 9, 0.0, 0.6, Vector2(0.4, 0.85), {"radius": 0.34, "offset": Vector3(0, 0.85, 0), "speed": Vector2(0.6, 1.6), "damping": Vector2(2, 4)}, 0.7)
	Forms.accent(k, m, "Accent", 0.0, 0.6, 0.9, 32 if hard else 20)

## Blood lost with nobody striking: it wells up and falls.
static func weep(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Feats.spark(k, m, "Well", 1.0, CHEST, 0.0, 6.0)
	k.emit("Drops", 18, 0.0, 0.7, Vector2(0.1, 0.22), k.motes(0, m["light"][1], m["light"][2], 1.4), {"radius": 0.2, "offset": Vector3(0, CHEST, 0), "spread": 65.0, "speed": Vector2(0.8, 2.4), "gravity": Vector3(0, -10, 0), "burst": 0.4, "scale": [[0, 0.6], [0.2, 1.0], [0.85, 0.9], [1, 0.0]]})
