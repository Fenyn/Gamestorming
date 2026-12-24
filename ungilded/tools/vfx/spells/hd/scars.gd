extends RefCounted
## What the hit of a beast, a dead thing or a thing of slime leaves behind, each made from that monster's own body.
## The pieces come from marks.gd. extras.txt pairs them up.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const Extras = preload("res://tools/vfx/spells/hd/extras.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const RIGHT: Vector3 = Moves.RIGHT
const FRONT: Vector3 = Marks.FRONT

# The dead

## Ghoul: two cold hands with long black nails close on them from behind, finger after finger, and the body locks.
static func cold_fingers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.4)
	for index: int in 10:
		var side: float = -1.0 if index < 5 else 1.0
		var row: int = index % 5
		var at: float = 0.02 + row * 0.05
		var middle: Vector3 = Vector3.UP * 0.9
		var palm: Vector3 = middle + RIGHT * side * 0.56 + Marks.HIGH * (0.1 - row * 0.05)
		var knuckle: Vector3 = middle + RIGHT * side * 0.47 + Marks.HIGH * (0.5 - row * 0.22) + Marks.TOWARD * 0.4
		var tip: Vector3 = middle + RIGHT * side * (0.13 + absf(row - 1.5) * 0.045) + Marks.HIGH * (0.36 - row * 0.19) + Marks.TOWARD * 0.42
		var finger: MeshInstance3D = Marks.limb(k, "Finger" + str(index), [palm, palm.lerp(knuckle, 0.6), knuckle, knuckle.lerp(tip, 0.45) + Marks.HIGH * 0.03, tip] as Array[Vector3], 0.062, 0.04, m["solid"])
		var nail: MeshInstance3D = Marks.limb(k, "Nail" + str(index), [tip, tip - RIGHT * side * 0.07 - Marks.HIGH * 0.02, tip - RIGHT * side * 0.15 - Marks.HIGH * 0.09] as Array[Vector3], 0.04, 0.006, [Color(0.01, 0.01, 0.02), Color(0.06, 0.05, 0.07), Color(0.5, 0.5, 0.56)])
		for piece: MeshInstance3D in [finger, nail]:
			k.curve(piece, "position", [[0, RIGHT * side * 0.5], [at, RIGHT * side * 0.5, 0.5], [at + 0.1, Vector3.ZERO], [0.5, Vector3.ZERO], [0.56, -RIGHT * side * 0.05], [0.72, Vector3.ZERO]])
			k.param(piece, "dissolve", [[0, 1.05], [at, 1.05], [at + 0.06, 0.0], [0.74, 0.0], [0.98, 1.05]])
	for ring: int in 2:
		Moves.ring(k, m, "Lock" + str(ring), 0.45 + ring * 0.6, 0.34 + ring * 0.06, 0.62, 0.36, 0.3, 0.05)

## Ghoul fever: a long rough tongue licks up the body, and hunger gnaws two rows of teeth into it.
static func hunger(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.7, 1.1, 0.4)
	var points: Array[Vector3] = []
	for step: int in 18:
		var t: float = step / 17.0
		points.append(Marks.spot(-0.7 * (1.0 - t) * (1.0 - t) + 0.12 * sin(t * 7.0), 0.4 + t * 0.95, 0.34))
	Styles.cord(k, "Tongue", points, 0.055, Shapes.material("blood")["solid"], 0.0, 0.24, 0.4, {"energy": 1.1})
	bite_row(k, "Gnaw", Marks.spot(0, 0.85), 0.24, Swarms.ENAMEL, 0.34, 0.74, 5)
	bite_row(k, "Again", Marks.spot(0.04, 0.85), 0.2, Swarms.ENAMEL, 0.52, 0.74, 5)
	Forms.puffs(k, m, "Fever", 12, 0.3, 0.7, Vector2(0.25, 0.5), {"radius": 0.3, "offset": Vector3(0, 0.9, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.4, 0.9), "burst": 0.4}, 0.4)

## Upper and lower teeth close on a spot.
static func bite_row(k: Kit, label: String, place: Vector3, wide: float, hue: Array, at: float, gone: float, count: int, long: float = 0.24) -> void:
	for half: int in 2:
		var up: float = 1.0 - half * 2.0
		for index: int in count:
			var across: float = (index + 0.5) / count * 2.0 - 1.0
			var tip: Vector3 = place + RIGHT * across * wide + Marks.HIGH * up * (0.015 + 0.1 * across * across)
			Marks.tusk(k, "%s%d%d" % [label, half, index], tip, Vector3.UP * up, long * (1.15 - 0.4 * absf(across)), 0.052, hue, at + absf(across) * 0.02, gone, 0.0)

## Ghast: the reek of its grave goes before it. It rolls down over the head like a wet cloth, with flies in it.
static func grave_reek(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Extras.dimming(k, m, look)
	Marks.flies(k, "Fly", 9, 0.05, 0.95)

## Plague zombie: purple patches spread over the skin, and it comes away in flakes.
static func rot_patch(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.7, 1.1, 0.4)
	var places: Array[Vector3] = [Marks.spot(-0.12, 1.12), Marks.spot(0.14, 0.8), Marks.spot(-0.05, 0.5), Marks.spot(0.06, 1.38)]
	for index: int in 4:
		var at: float = 0.02 + index * 0.09
		for lap: int in 2:
			var points: Array[Vector3] = []
			var random: RandomNumberGenerator = Styles.dice(look, 140 + index * 2 + lap)
			for step: int in 11:
				var angle: float = step / 10.0 * TAU
				var out: float = (0.07 + lap * 0.08) * (random.randf_range(0.75, 1.3) if step < 10 else 1.0)
				points.append(places[index] + RIGHT * cos(angle) * out + Marks.HIGH * sin(angle) * out)
			Styles.cord(k, "Edge%d%d" % [index, lap], points, 0.022, m["solid"], at + lap * 0.1, 0.16, 0.74, {"energy": 1.2})
		Marks.splash_out(k, m, "Flake" + str(index), 6, at + 0.18, places[index], FRONT, Vector2(0.2, 0.7), {"gravity": Vector3(0, -2.6, 0), "turn": 300.0, "seconds": 0.75, "size": Vector2(0.1, 0.2), "radius": 0.12}, 2)

## Wight: its hand goes into the chest and draws a strand of life out.
static func pale_hand(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.5)
	var heart: Vector3 = Marks.spot(0, 1.02, 0.2)
	var away: Vector3 = Marks.spot(-0.95, 1.5, 0.45)
	for index: int in 5:
		var way: Vector3 = (-RIGHT * 0.9 + Vector3.UP * (0.6 - index * 0.3) + FRONT * 0.6)
		var finger: MeshInstance3D = Marks.tusk(k, "Finger" + str(index), heart + way.normalized() * 0.06, way, 0.4, 0.065, m["solid"], 0.06, 0.6, 0.45)
		k.curve(finger, "position", [[0.22, Vector3.ZERO, 0.6], [0.5, (away - heart) * 0.7]])
	for index: int in 3:
		var points: Array[Vector3] = []
		for step: int in 14:
			var t: float = step / 13.0
			points.append(heart.lerp(away, t) + Vector3.UP * sin(t * TAU * 1.3 + index * 2.1) * 0.08)
		Styles.cord(k, "Life" + str(index), points, 0.03 - index * 0.007, Shapes.material("spirit")["light"], 0.24 + index * 0.05, 0.28, 0.66, {"energy": 1.7})
	Forms.puffs(k, m, "Hollow", 10, 0.24, 0.6, Vector2(0.2, 0.4), {"radius": 0.14, "offset": heart, "spread": 60.0, "speed": Vector2(0.1, 0.4), "burst": 0.6}, 0.6)

## Tomb jelly: the lid of its coffin rises behind them, stands over the head and falls shut on it.
static func coffin_lid(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.1, 0.4)
	var slab: BoxMesh = BoxMesh.new()
	slab.size = Vector3(0.72, 0.12, 0.98)
	var hinge: Node3D = Styles.pivot(k, "Hinge")
	hinge.rotation.y = PI * 0.25
	k.curve(hinge, "position", [[0, FRONT * -0.42 + Vector3.UP * 0.5], [0.26, FRONT * -0.42 + Vector3.UP * 1.5, 0.5], [0.7, FRONT * -0.42 + Vector3.UP * 1.5]])
	var arm: Node3D = Node3D.new()
	arm.name = "Arm"
	hinge.add_child(arm)
	var lid: MeshInstance3D = k.add("Lid", slab, k.shader("crystal", Marks.skin(Shapes.material("rock")["solid"], 1.1)), arm)
	lid.position = Vector3(0, 0, 0.5)
	var cross: BoxMesh = BoxMesh.new()
	cross.size = Vector3(0.12, 0.05, 0.7)
	for bar: int in 2:
		var groove: MeshInstance3D = k.add("Cross" + str(bar), cross, k.shader("crystal", Marks.skin(m["solid"], 1.0)), arm)
		groove.position = Vector3(0, 0.07, 0.5 if bar == 0 else 0.34)
		groove.rotation.y = bar * PI * 0.5
		groove.scale = Vector3(1, 1, 1.0 - bar * 0.4)
		k.param(groove, "dissolve", [[0, 1.05], [0.06, 1.05], [0.16, 0.0], [0.76, 0.0], [0.98, 1.05]])
	k.curve(arm, "rotation", [[0, Vector3(-1.75, 0, 0)], [0.34, Vector3(-1.85, 0, 0), 2.6], [0.5, Vector3(0.12, 0, 0)], [0.56, Vector3(-0.1, 0, 0)], [0.62, Vector3(0.08, 0, 0)]])
	k.param(lid, "dissolve", [[0, 1.0], [0.12, 0.0], [0.76, 0.0], [1.0, 1.05]])
	Marks.star(k, m, "Shut", 1.2, Marks.spot(0, 1.5), 0.5, 8.0)
	for index: int in 7:
		var side: float = index / 6.0 * 2.0 - 1.0
		var rope: Array[Vector3] = [Marks.spot(side * 0.36, 1.5, 0.28), Marks.spot(side * 0.38, 1.15), Marks.spot(side * 0.37, 0.75 + index % 3 * 0.17)]
		Styles.cord(k, "Slime" + str(index), rope, 0.05, m["solid"], 0.5 + index % 3 * 0.03, 0.26, 0.78, {"energy": 1.0})

## Graveknight: the blade is colder than the wound. A splinter of it stays in, and ice climbs from there.
static func frost_blade(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Extras.rimed(k, m, look)
	Marks.tusk(k, "Splinter", Marks.spot(0.02, 0.95), RIGHT * -0.8 + Vector3.UP * 0.8 + FRONT * 0.3, 0.72, 0.1, Shapes.material("frost")["light"], 0.03, 0.7, 0.0)
	Marks.star(k, m, "Crack", 1.0, Marks.spot(0, 0.95), 0.04, 6.0)

## Gelatinous cube: a block of its own body stays round them. The bones of others float in it.
static func cube_set(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.2, 0.6)
	var cube: Node3D = Styles.pivot(k, "Cube")
	k.curve(cube, "scale", [[0, Vector3(1.6, 0.2, 1.6), 0.4], [0.12, Vector3(0.9, 1.15, 0.9)], [0.2, Vector3(1.05, 0.95, 1.05)], [0.28, Vector3.ONE], [0.74, Vector3.ONE], [1.05, Vector3(1.3, 0.05, 1.3)]])
	var corners: Array[Vector3] = []
	for index: int in 8:
		corners.append(Vector3(-1 if index & 1 else 1, 0, -1 if index & 2 else 1) * 0.46 + Vector3.UP * (1.45 if index & 4 else 0.04))
	for index: int in 12:
		var pair: Array = [[0, 1], [1, 3], [3, 2], [2, 0], [4, 5], [5, 7], [7, 6], [6, 4], [0, 4], [1, 5], [2, 6], [3, 7]][index]
		var edge: Array[Vector3] = [corners[pair[0]], (corners[pair[0]] + corners[pair[1]]) * 0.5 * Vector3(0.97, 1, 0.97), corners[pair[1]]]
		Styles.cord(k, "Edge" + str(index), edge, 0.036, m["light"], 0.0, 0.06, 0.78, {"energy": 1.1}, cube)
	for index: int in 3:
		Moves.picture(k, Shapes.material("bone"), "Bone" + str(index), [26, 16, 17][index] if index == 0 else 26, 0.26 - index * 0.05, [[0, Vector3([-0.3, 0.32, -0.12][index], [1.15, 0.5, 0.3][index], [0.3, -0.2, 0.35][index])], [1.0, Vector3([-0.26, 0.28, -0.16][index], [1.05, 0.62, 0.36][index], [0.3, -0.2, 0.35][index])]], [[0, 0.0], [0.2, 0.7], [0.72, 0.7], [0.9, 0.0]], {"recolour": 1.0})
	k.emit("Bubbles", 16, 0.1, 0.8, Vector2(0.06, 0.15), k.motes(0, m["light"][1], m["light"][2], 1.2), {"radius": 0.42, "offset": Vector3(0, 0.6, 0), "direction": Vector3.UP, "spread": 10.0, "speed": Vector2(0.2, 0.7), "burst": 0.3, "scale": Marks.FLYING})

# Beasts

## Giant rat: its fleas jump across, and the small dirty bite swells.
static func flea_hop(k: Kit, m: Dictionary, look: Dictionary) -> void:
	bite_row(k, "Nip", Marks.spot(0.05, 0.42), 0.07, Swarms.ENAMEL, 0.03, 0.4, 2, 0.16)
	Swarms.welt(k, m, "Sore", Marks.spot(0.05, 0.42), 0.06, 0.2)
	for index: int in 12:
		var at: float = 0.05 + index * 0.03
		var flea: MeshInstance3D = Marks.speck(k, "Flea" + str(index), 0.036)
		var places: Array = [[0, Marks.spot(-0.8, 0.1)]]
		var from: Vector3 = Marks.spot(-0.8 + index % 4 * 0.08, 0.06)
		for hop: int in 4:
			var to: Vector3 = Marks.spot(-0.35 + hop * 0.12 + sin(index * 3.0 + hop) * 0.14, [0.06, 0.35, 0.75, 1.05][hop] + index % 3 * 0.12)
			var start: float = at + hop * 0.17
			places.append([start, from, 0.5])
			places.append([start + 0.07, from.lerp(to, 0.5) + Vector3.UP * 0.32, 2.0])
			places.append([start + 0.13, to])
			from = to
		k.curve(flea, "position", places)
		k.curve(flea, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.03, Vector3.ONE], [0.95, Vector3.ONE], [1.05, Styles.HIDDEN]])

## Harpy: greasy feathers from her nest come down round them, and the flies with them.
static func foul_feathers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.35)
	for index: int in 8:
		var at: float = index * 0.045
		var angle: float = index * 2.4
		var feather: MeshInstance3D = k.add("Feather" + str(index), Styles.blade(0.36 + index % 3 * 0.06, 0.12, 0.7, 0.4), k.shader("crystal", Marks.skin(m["solid"], 0.8 + 0.12 * (index % 4))))
		var places: Array = []
		var turns: Array = []
		for step: int in 7:
			var t: float = step / 6.0
			var sway: float = angle + sin(t * 9.0 + index) * 0.9
			places.append([at + t * 0.9, Vector3(cos(sway), 0, sin(sway)) * (0.32 + 0.16 * t) + Vector3.UP * lerpf(1.75, 0.15, t)])
			turns.append([at + t * 0.9, Vector3(1.2 * sin(t * 9.0 + index), angle, 1.4 * cos(t * 9.0 + index))])
		k.curve(feather, "position", places)
		k.curve(feather, "rotation", turns)
		k.curve(feather, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.05, Vector3.ONE]])
		k.param(feather, "dissolve", [[0, 0.0], [at + 0.6, 0.0], [at + 0.85, 1.05]])
	Marks.flies(k, "Fly", 7, 0.12, 0.85, 1.1)

## Goblin dog: they catch its mange. Pink bumps rise and tufts of hair stand up on them and drop out.
static func mange(k: Kit, m: Dictionary, look: Dictionary) -> void:
	for index: int in 9:
		var at: float = 0.02 + index * 0.045
		var place: Vector3 = Marks.spot(0.24 * sin(index * 2.2), 0.4 + index * 0.12)
		Swarms.welt(k, m, "Bump" + str(index), place, at, 0.09 + index % 3 * 0.025)
		if index % 2 == 0:
			for hair: int in 3:
				Marks.tusk(k, "Hair%d%d" % [index, hair], place, FRONT + RIGHT * (hair - 1) * 0.7 + Vector3.UP * 0.7, 0.2, 0.016, Shapes.material("hide")["solid"], at + 0.1, 0.55 + hair * 0.05, 0.0)
	Marks.splash_out(k, Shapes.material("hide"), "Tufts", 14, 0.5, Marks.spot(0, 0.9), FRONT, Vector2(0.2, 0.8), {"radius": 0.3, "gravity": Vector3(0, -2.4, 0), "seconds": 0.55, "stretch": 4.0, "spin": false}, 3)

## Cockatrice: stone grows out from the peck in scales, over the chest and up to the jaw.
static func stone_crust(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.7, 1.1, 0.45)
	var peck: Vector3 = Marks.spot(-0.08, 0.92, 0.26)
	Marks.tusk(k, "Beak", peck, FRONT + RIGHT * -0.8 + Vector3.UP * 0.5, 0.34, 0.12, Shapes.material("amber")["solid"], 0.03, 0.12, 0.2)
	for index: int in 17:
		var out: float = 0.085 * sqrt(float(index))
		var angle: float = index * 2.39996
		var at: float = 0.07 + index * 0.028
		var size: float = 0.17 - index * 0.003
		var scale: MeshInstance3D = k.crystal("Scale" + str(index), size * 0.75, size, 500 + index * 3, Marks.skin(m["solid"], 0.85 + 0.1 * (index % 4)), 6, true)
		scale.position = peck + RIGHT * cos(angle) * out + Marks.HIGH * sin(angle) * out * 1.35 - FRONT * out * out * 0.5
		scale.rotation = Vector3(PI * 0.5, PI * 0.25, 0)
		k.curve(scale, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN, 0.4], [at + 0.06, Vector3.ONE * 1.25], [at + 0.11, Vector3.ONE]])
		k.param(scale, "dissolve", [[0, 0.0], [0.74, 0.0], [1.0, 1.05]])
	Marks.splash_out(k, m, "Grit", 14, 0.2, peck, FRONT, Vector2(0.3, 0.9), {"radius": 0.25, "burst": 0.2}, 2)

## Bloodseeker: it is all needle and stomach. Blood runs up the needle in beads, and the sac on it swells.
static func blood_sip(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.7, 1.1, 0.4)
	var wound: Vector3 = Marks.spot(0.05, 1.05)
	var sac: Vector3 = Marks.spot(-0.62, 1.5, 0.42)
	Marks.tusk(k, "Needle", wound, sac - wound, (sac - wound).length(), 0.03, Shapes.material("hide")["solid"], 0.04, 0.84, 0.0)
	for index: int in 6:
		var at: float = 0.12 + index * 0.09
		var bead: MeshInstance3D = k.halo("Bead" + str(index), 0.075, 0.0, m["light"][1], m["light"][2], 1.8, [[0, 0.0], [at, 0.0], [at + 0.02, 1.7], [at + 0.17, 1.5], [at + 0.2, 0.0]], 1.3, 0.0, 1.0)
		k.curve(bead, "position", [[0, wound], [at, wound], [at + 0.2, sac]])
	var belly: MeshInstance3D = k.crystal("Sac", 0.24, 0.2, 77, Marks.skin(m["solid"], 1.2), 9, true)
	belly.position = sac
	k.curve(belly, "scale", [[0, Styles.HIDDEN], [0.1, Vector3.ONE * 0.35], [0.3, Vector3.ONE * 0.55], [0.34, Vector3.ONE * 0.75], [0.5, Vector3.ONE * 0.8], [0.54, Vector3.ONE * 1.05], [0.76, Vector3.ONE * 1.25], [0.84, Vector3(1.5, 1.2, 1.5)]])
	k.param(belly, "dissolve", [[0, 0.0], [0.82, 0.0], [0.96, 1.05]])
	Swarms.drip(k, m, "Run", wound, 0.15, 8, 0.03)

## Hyaenodon: the back teeth close until the bone goes, and splinters of it fly.
static func bone_crack(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.0, 0.5)
	var place: Vector3 = Marks.spot(0, 0.66)
	bite_row(k, "Molar", place, 0.34, Swarms.ENAMEL, 0.06, 0.56, 7, 0.32)
	var bone: MeshInstance3D = Marks.limb(k, "Bone", [place - RIGHT * 0.42, place + Vector3.UP * 0.05, place + RIGHT * 0.42] as Array[Vector3], 0.05, 0.05, Shapes.material("bone")["light"])
	k.param(bone, "dissolve", [[0, 0.0], [0.26, 0.0], [0.3, 1.05]])
	Marks.star(k, Shapes.material("bone"), "Snap", 1.3, Marks.spot(0, 0.66), 0.27, 8.0)
	Blows.shards(k, "Splinter", Shapes.material("bone")["solid"], 7, 0.27, 0.17, place, 0.75, 0.2, 61)
	Swarms.drip(k, Shapes.material("blood"), "Blood", place, 0.28, 12, 0.18)

## Bunyip: a shark's round bite, and the blood hangs and spreads the way it does in water.
static func shark_ring(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.4)
	var place: Vector3 = Marks.spot(0.02, 0.92)
	for index: int in 14:
		var angle: float = index * TAU / 14.0
		var tip: Vector3 = place + (RIGHT * cos(angle) + Marks.HIGH * sin(angle)) * 0.25
		Marks.tusk(k, "Tooth" + str(index), tip, RIGHT * cos(angle) + Vector3.UP * sin(angle), 0.17, 0.062, Swarms.ENAMEL, 0.05, 0.3, 0.0)
		if index % 2 == 0:
			var trail: Array[Vector3] = [tip, tip + Vector3.UP * 0.14 + RIGHT * 0.05, tip + Vector3.UP * 0.3 - RIGHT * 0.04, tip + Vector3.UP * 0.48 + RIGHT * 0.06]
			Styles.cord(k, "Ribbon" + str(index), trail, 0.034, m["solid"], 0.2 + index * 0.014, 0.4, 0.68, {"energy": 1.1})
	Forms.puffs(k, m, "Bloom", 14, 0.2, 0.85, Vector2(0.24, 0.6), {"radius": 0.24, "offset": place, "spread": 180.0, "speed": Vector2(0.15, 0.5), "turbulence": 0.5, "burst": 0.6}, 0.45)

## Sea devils: blood in the water. A fin cuts one ring round their feet through it.
static func fin_circle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var blood: Dictionary = Shapes.material("blood")
	k.mark("Pool", 0.95, blood["solid"][1], blood["light"][1], 0.7, [[0, 0.0], [0.2, 0.95], [0.85, 0.9], [1.1, 0.0]], [[0, 0.0], [0.2, 0.8], [0.9, 0.0]], {"cover": 0.95, "grain": 0.35})
	Swarms.drip(k, blood, "Bleed", Marks.spot(0, 0.85), 0.0, 14, 0.12)
	var turn: Node3D = Styles.pivot(k, "Turn")
	k.curve(turn, "rotation", [[0, Vector3(0, 0.6, 0)], [0.95, Vector3(0, -5.4, 0)]])
	# It swims toward +z of its own spoke, and the fin leans back.
	var fin: MeshInstance3D = Marks.limb(k, "Fin", [Vector3(0.62, -0.02, 0), Vector3(0.62, 0.2, -0.03), Vector3(0.62, 0.36, -0.12), Vector3(0.62, 0.46, -0.27)] as Array[Vector3], 0.15, 0.012, m["solid"], turn)
	k.curve(fin, "position", [[0, Vector3.DOWN * 0.45], [0.12, Vector3.ZERO, 0.5], [0.8, Vector3.ZERO], [0.95, Vector3.DOWN * 0.45]])
	for side: int in 2:
		var wake: Array[Vector3] = []
		for step: int in 12:
			var angle: float = -step * 0.11
			var out: float = 0.62 + (side * 2.0 - 1.0) * step * 0.018
			wake.append(Vector3(cos(angle) * out, 0.05, sin(angle) * out))
		Styles.cord(k, "Wake" + str(side), wake, 0.03, [blood["light"][1], blood["light"][2], Color.WHITE], 0.05, 0.15, 0.74, {"energy": 1.2}, turn)

## Electric eel: the shape of it, all light, loops once round them and goes off.
static func eel_shock(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Styles.cord(k, "Eel", Marks.round_body(0.4, 1.1, 0.44, 1.35, 3.0, 40, 0.07), 0.06, m["light"], 0.0, 0.24, 0.3, {"energy": 1.8})
	Extras.twitch(k, m, look)
	Moves.ring(k, m, "Off", 0.8, 0.26, 0.3, 1.0, 0.24, 0.08)
	Marks.star(k, m, "Crack", 1.4, Marks.spot(0, 0.85), 0.27, 9.0)

## Globster: a dead whale's worth of cold blubber slaps on, slides down, and the smell turns the stomach.
static func dead_tide(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.4)
	var places: Array[Vector3] = [Marks.spot(-0.1, 1.25), Marks.spot(0.14, 1.12), Marks.spot(0.0, 0.98), Marks.spot(0.2, 1.3)]
	for index: int in 4:
		var blob: MeshInstance3D = k.crystal("Blubber" + str(index), 0.24, 0.34 - index * 0.04, 90 + index, Marks.skin(m["solid"], 1.0), 9, true)
		k.curve(blob, "position", [[0, places[index] + FRONT * 0.6], [0.06, places[index]], [0.25, places[index]], [0.9, places[index] - Vector3.UP * (0.55 + index * 0.1), 1.6]])
		k.curve(blob, "scale", [[0, Vector3.ONE * 0.5], [0.06, Vector3(1.6, 1.3, 0.5)], [0.14, Vector3(1.1, 1.1, 0.8)], [0.9, Vector3(0.7, 1.7, 0.5)]])
		k.param(blob, "dissolve", [[0, 0.0], [0.7, 0.0], [0.95, 1.05]])
	var sick: Dictionary = Shapes.material("venom")
	for index: int in 3:
		var points: Array[Vector3] = []
		for step: int in 16:
			var t: float = step / 15.0
			points.append(Marks.spot(-0.2 + index * 0.2 + sin(t * 9.0 + index * 2.0) * 0.07, 1.35 + t * 0.6, 0.25))
		Styles.cord(k, "Smell" + str(index), points, 0.024, sick["light"], 0.16 + index * 0.08, 0.34, 0.66, {"energy": 1.3})
	Swarms.drip(k, m, "Slime", Marks.spot(0, 1.0), 0.1, 12, 0.24)

## Vescavor queen: ribbons of her scent wind up into the head, and a red rage opens behind the eyes.
static func queens_scent(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.45)
	for index: int in 3:
		var points: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			var angle: float = index * TAU / 3.0 + t * 5.0
			points.append(Vector3(cos(angle), 0, sin(angle)) * lerpf(0.75, 0.06, t * t) + Vector3.UP * lerpf(0.25, 1.45, t))
		Styles.cord(k, "Scent" + str(index), points, 0.034, m["light"], index * 0.05, 0.42, 0.6, {"energy": 1.3})
	for half: int in 2:
		var eye: MeshInstance3D = k.halo("Rage" + str(half), 0.12, 0.0, Color(1.0, 0.08, 0.04), Color(1.0, 0.7, 0.4), 2.6, [[0, 0.0], [0.44, 0.0], [0.5, 2.0], [0.62, 1.2], [0.7, 2.0], [0.98, 0.0]], 1.2, 0.0, 1.0)
		eye.position = Marks.spot(half * 0.18 - 0.09, 1.42)
	Moves.ring(k, Shapes.material("blood"), "Fury", 1.45, 0.48, 0.15, 0.5, 0.3, 0.06)
