extends RefCounted
## What monsters do to prey that can't fight back, and to their own kind: whispers, eggs, a torn breastplate, a corpse
## that gets up. Each comes from that monster's own body. abilities.txt pairs them up.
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
const Scars = preload("res://tools/vfx/spells/hd/scars.gd")
const HIGH: Vector3 = Marks.HIGH
const TOWARD: Vector3 = Marks.TOWARD
const BLOOD: String = "blood"
const Packs = preload("res://tools/vfx/spells/hd/packs.gd")

## Ghoul: thin blue lips at the ear. What they say crawls in as a black thread, comes out in the belly and starts to gnaw.
static func ghoul_murmur(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.5, 0.5)
	var ear: Vector3 = Packs.chest(-0.27, 0.27)
	for syllable: int in 3:
		var at: float = 0.04 + syllable * 0.2
		Scars.bite_row(k, "Lips%d_" % syllable, ear, 0.13, Swarms.ENAMEL, at, at + 0.1, 5, 0.1)
	for word: int in 5:
		var points: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			var wind: float = sin(t * 13.0 + word * 1.3) * 0.13 * (1.0 - t * 0.6)
			points.append(ear.lerp(Packs.chest(0.02, 0.26), minf(1.0, t * 2.2)) + (Packs.chest(0.0, -0.28) - Packs.chest(0.02, 0.26)) * maxf(0.0, t * 1.83 - 0.83) + HIGH * wind + RIGHT * wind * 0.6)
		var thread: MeshInstance3D = k.add("Word" + str(word), Shapes.tube(points, 0.03, 5, true), k.shader("strand", Shapes.colours([Color(0.03, 0.02, 0.05), Color(0.2, 0.13, 0.28), Color(0.5, 0.42, 0.66)]).merged({"thick": 0.02, "energy": 1.3})))
		k.param(thread, "head", [[0, 0.0], [0.06 + word * 0.1, 0.0], [0.6 + word * 0.1, 1.2]])
		k.param(thread, "dissolve", [[0, 0.0], [0.75 + word * 0.06, 0.0], [1.15 + word * 0.06, 1.05]])
	for gnaw: int in 2:
		var at: float = 0.85 + gnaw * 0.22
		Scars.bite_row(k, "Hunger%d_" % gnaw, Packs.chest(0, -0.3), 0.18, Swarms.ENAMEL, at, at + 0.12, 5, 0.13)
		Marks.star(k, m, "Crave" + str(gnaw), 0.45, Packs.chest(0, -0.3), at, 5.0)

## Giant wasp: the striped tail curls over, drives its tube in and pumps. A clutch of eggs swells under the skin and twitches.
static func egg_clutch(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.6, 0.6)
	var hole: Vector3 = Packs.chest(0.08, -0.12)
	var tail: Node3D = Styles.pivot(k, "Tail")
	k.curve(tail, "position", [[0, RIGHT * 0.5 + HIGH * 0.5], [0.08, Vector3.ZERO, 1.8], [0.2, HIGH * 0.03], [0.28, Vector3.ZERO], [0.4, HIGH * 0.03], [0.48, Vector3.ZERO], [0.66, Vector3.ZERO], [0.86, RIGHT * 0.6 + HIGH * 0.6]])
	var bands: Array = [m["solid"], [Color(0.05, 0.03, 0.02), Color(0.2, 0.12, 0.07), Color(0.5, 0.36, 0.22)]]
	var spine: Array[Vector3] = Marks.bow_of(hole + RIGHT * 0.16 + HIGH * 0.14, hole + RIGHT * 0.4 + HIGH * 0.62, hole + RIGHT * 0.95 + HIGH * 0.72, 7)
	for band: int in 6:
		var piece: MeshInstance3D = Marks.limb(k, "Band" + str(band), [spine[band], spine[band].lerp(spine[band + 1], 0.5), spine[band + 1]] as Array[Vector3], 0.06 + band * 0.026, 0.085 + band * 0.026, bands[band % 2], tail)
		k.param(piece, "dissolve", [[0, 0.5], [0.05, 0.0], [0.66, 0.0], [0.86, 1.05]])
	var tube: MeshInstance3D = Marks.limb(k, "Tube", [spine[0], hole] as Array[Vector3], 0.035, 0.008, Swarms.ENAMEL, tail)
	k.param(tube, "dissolve", [[0, 0.5], [0.05, 0.0], [0.66, 0.0], [0.86, 1.05]])
	Marks.star(k, m, "Prick", 1.0, hole, 0.08, 7.0)
	for egg: int in 7:
		var angle: float = egg * 2.4
		var place: Vector3 = hole + (RIGHT * cos(angle) + HIGH * sin(angle)) * (0.0 if egg == 0 else 0.13 + egg % 2 * 0.05) + TOWARD * 0.06
		var pearl: MeshInstance3D = k.add("Egg" + str(egg), Packs.ball(0.078), k.shader("crystal", Marks.skin([Color(0.62, 0.5, 0.3), Color(0.96, 0.9, 0.7), Color(1, 1, 0.94)])))
		pearl.position = place
		var at: float = 0.2 + egg * 0.055
		k.curve(pearl, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.08, Vector3(1.1, 1.4, 1.1)], [at + 0.16, Vector3(0.85, 1.15, 0.85)], [1.0 + egg * 0.02, Vector3(0.85, 1.15, 0.85)], [1.06 + egg * 0.02, Vector3(1.2, 1.0, 1.2)], [1.14, Vector3(0.85, 1.15, 0.85)], [1.24, Vector3(1.15, 1.0, 1.15)], [1.55, Styles.HIDDEN]])
	for twitch: int in 2:
		k.halo("Stir" + str(twitch), 0.3, 0.0, m["light"][1], m["light"][2], 1.5, [[0, 0.0], [1.0 + twitch * 0.18, 0.0], [1.06 + twitch * 0.18, 1.1], [1.16 + twitch * 0.18, 0.0]], 1.4, 0.0, 0.4).position = hole

## Wight: the barrow gives one back. Pale light is hauled up out of the floor into the body, frost cracks round its feet and two
## cold eyes open.
static func barrow_rise(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.3, 1.8, 0.9)
	k.mark("Grave", 1.15, Color(0.02, 0.02, 0.04), m["light"][1], 0.8, [[0, 0.0], [0.1, 0.9], [1.3, 0.8], [1.7, 0.0]], [[0, 0.0], [0.12, 1.2], [0.8, 0.4], [1.4, 0.0]], {"cover": 0.8, "grain": 1.2, "radial": 1.0})
	for soul: int in 7:
		var angle: float = soul * TAU / 7.0
		var points: Array[Vector3] = []
		for step: int in 22:
			var t: float = step / 21.0
			var turn: float = angle + t * 2.6
			points.append(Vector3(cos(turn), 0, sin(turn)) * (0.75 * (1.0 - t) + 0.12) + Vector3.UP * (0.05 + t * t * 1.35))
		var wisp: MeshInstance3D = k.add("Soul" + str(soul), Shapes.tube(points, 0.06, 5, true), k.shader("strand", Shapes.colours(m["light"]).merged({"thick": 0.05, "energy": 1.5})))
		k.param(wisp, "head", [[0, 0.0], [0.08 + soul * 0.05, 0.0, 0.7], [0.7 + soul * 0.05, 1.2]])
		k.param(wisp, "dissolve", [[0, 0.0], [0.6 + soul * 0.05, 0.0], [1.05 + soul * 0.05, 1.05]])
	Blows.shards(k, "Clod", Shapes.material("earth")["solid"], 10, 0.12, 0.14, Vector3(0, 0.08, 0), 0.9, 0.2, 93)
	Forms.puffs(k, Shapes.material("mist"), "Chill", 16, 0.2, 1.1, Vector2(0.3, 0.7), {"from": "ring", "radius": 0.6, "inner": 0.3, "offset": Vector3(0, 0.12, 0), "spread": 20.0, "speed": Vector2(0.1, 0.3), "radial": Vector2(0.4, 1.0), "damping": Vector2(1, 2), "burst": 0.5}, 0.4)
	for eye: int in 2:
		var glint: MeshInstance3D = k.halo("Eye" + str(eye), 0.1, 0.0, m["light"][1], Color.WHITE, 2.4, [[0, 0.0], [0.85, 0.0], [0.92, 2.2], [1.35, 1.4], [1.6, 0.0]], 1.2, 0.0, 0.6)
		glint.position = Packs.chest(eye * 0.11 - 0.06, 0.27)
	Marks.star(k, m, "Wakes", 0.9, Packs.chest(0.0, 0.27), 0.9, 6.0)

## Centaur herbalist: leaves and yellow dust spin down into a little cloth bag, and the string pulls tight.
static func sachet_tie(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.3, 0.5)
	var bag: Vector3 = Packs.chest(0.42, 0.1, 0.4)
	var cloth: Array = [Color(0.34, 0.2, 0.09), Color(0.74, 0.54, 0.27), Color(0.98, 0.88, 0.62)]
	for leaf: int in 9:
		var blade: MeshInstance3D = k.add("Leaf" + str(leaf), Styles.blade(0.24, 0.1, 0.5, 0.45), k.shader("crystal", Marks.skin(m["solid"], 0.85 + leaf % 3 * 0.15)))
		var at: float = 0.02 + leaf * 0.045
		var places: Array = [[0, bag + HIGH * 1.0]]
		var turns: Array = []
		for step: int in 6:
			var t: float = step / 5.0
			var angle: float = leaf * 1.9 + t * 7.0
			places.append([at + t * 0.42, bag + (RIGHT * cos(angle) + TOWARD * sin(angle)) * 0.4 * (1.0 - t) + HIGH * (0.85 * (1.0 - t) + 0.06)])
			turns.append([at + t * 0.42, Vector3(angle, angle * 0.6, t * 3.0)])
		k.curve(blade, "position", places)
		k.curve(blade, "rotation", turns)
		k.curve(blade, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.06, Vector3.ONE], [at + 0.36, Vector3.ONE * 0.8], [at + 0.43, Styles.HIDDEN]])
	var pouch: MeshInstance3D = k.add("Bag", Packs.ball(0.15), k.shader("crystal", Marks.skin(cloth)))
	k.curve(pouch, "position", [[0, bag]])
	k.curve(pouch, "scale", [[0, Styles.HIDDEN], [0.06, Vector3(0.9, 0.55, 0.9)], [0.55, Vector3(1.2, 1.0, 1.2)], [0.66, Vector3(1.0, 1.15, 1.0)], [0.72, Vector3(1.1, 1.0, 1.1)], [1.05, Vector3(1.05, 1.05, 1.05)], [1.2, Styles.HIDDEN]])
	for tuft: int in 4:
		var ear: MeshInstance3D = Marks.limb(k, "Tuft" + str(tuft), [bag + HIGH * 0.15, bag + HIGH * 0.24 + RIGHT * (tuft - 1.5) * 0.04, bag + HIGH * 0.32 + RIGHT * (tuft - 1.5) * 0.09] as Array[Vector3], 0.018, 0.035, cloth)
		k.param(ear, "dissolve", [[0, 1.05], [0.6, 1.05], [0.66, 0.0], [1.05, 0.0], [1.18, 1.05]])
	k.emit("Dust", 26, 0.05, 0.8, Vector2(0.06, 0.16), k.motes(0, Color(0.95, 0.78, 0.25), Color(1, 0.96, 0.7), 1.4), {"from": "ring", "radius": 0.4, "inner": 0.1, "offset": bag + HIGH * 0.5, "direction": Vector3.DOWN, "spread": 20.0, "speed": Vector2(0.3, 0.9), "radial": Vector2(-1.2, -0.5), "burst": 0.4})
	Marks.star(k, m, "Tied", 0.9, bag + HIGH * 0.18, 0.68, 6.0)

## Athamaru hunter: the head of the bolt opens inside the wound like a fan coral and will not come back out the way it went in.
static func fan_open(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.7, 1.2, 0.5)
	var hole: Vector3 = Packs.chest(0.1, 0.05)
	var shaft: MeshInstance3D = Marks.limb(k, "Shaft", [hole - RIGHT * 0.62 + HIGH * 0.1, hole] as Array[Vector3], 0.026, 0.026, [Color(0.3, 0.16, 0.07), Color(0.68, 0.46, 0.2), Color(0.98, 0.84, 0.54)])
	k.param(shaft, "dissolve", [[0, 0.0], [0.9, 0.0], [1.15, 1.05]])
	for vane: int in 7:
		var angle: float = (vane - 3) * 0.38
		var tip: Vector3 = hole - RIGHT * cos(angle) * 0.46 + HIGH * sin(angle) * 0.6
		var rib: MeshInstance3D = Marks.limb(k, "Rib" + str(vane), [Vector3.ZERO, (tip - hole) * 0.55, tip - hole] as Array[Vector3], 0.014, 0.05, m["solid"])
		rib.position = hole + TOWARD * 0.05
		k.curve(rib, "scale", [[0, Vector3.ONE * 0.05], [0.08 + absf(vane - 3) * 0.03, Vector3.ONE * 0.05, 0.4], [0.24 + absf(vane - 3) * 0.03, Vector3.ONE * 1.12], [0.32, Vector3.ONE], [0.9, Vector3.ONE]])
		k.param(rib, "dissolve", [[0, 0.0], [0.9, 0.0], [1.15, 1.05]])
	for web: int in 3:
		var points: Array[Vector3] = []
		for step: int in 13:
			var angle: float = (step / 12.0 - 0.5) * 2.28
			points.append(hole + TOWARD * 0.05 - RIGHT * cos(angle) * 0.46 * (0.4 + web * 0.27) + HIGH * sin(angle) * 0.6 * (0.4 + web * 0.27))
		Styles.cord(k, "Web" + str(web), points, 0.016, m["light"], 0.2 + web * 0.04, 0.16, 0.85, {"energy": 1.3})
	Marks.star(k, m, "Opens", 1.0, hole, 0.1, 7.0)
	Marks.splash_out(k, Shapes.material("water"), "Drops", 12, 0.12, hole, FRONT + Vector3.UP * 0.5, Vector2(1.0, 2.4), {"spread": 60.0})

## Devils that own orts: a lash of hellfire cracks overhead, and the order rolls out along the floor to everything that crawls.
static func ort_whip(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.4, 1.5, 0.9)
	for lash: int in 2:
		var side: float = lash * 2.0 - 1.0
		var at: float = 0.04 + lash * 0.3
		var points: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			points.append(Packs.chest(side * (0.2 + t * 1.0), 0.35 + sin(t * PI) * 0.75 + sin(t * 9.0) * 0.12 * t, 0.3))
		Styles.cord(k, "Lash" + str(lash), points, 0.042, m["light"], at, 0.14, at + 0.22, {"energy": 1.8})
		Marks.star(k, m, "Crack" + str(lash), 1.4, Packs.chest(side * 1.2, 0.36, 0.3), at + 0.13, 8.0)
	for wave: int in 3:
		Moves.ring(k, m, "Order" + str(wave), 0.06, 0.18 + wave * 0.2, 0.3, 3.2, 0.7, 0.1)
	for hook: int in 8:
		var angle: float = hook * TAU / 8.0
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var claw: MeshInstance3D = Marks.limb(k, "Hook" + str(hook), [Vector3.ZERO, out * 0.12 + Vector3.UP * 0.2, out * -0.02 + Vector3.UP * 0.36] as Array[Vector3], 0.05, 0.006, m["solid"])
		k.curve(claw, "position", [[0, out * 0.5], [0.2, out * 0.5, 0.6], [0.9, out * 2.2]])
		k.param(claw, "dissolve", [[0, 1.05], [0.2, 1.05], [0.28, 0.0], [0.7, 0.0], [0.92, 1.05]])

## Sedacthy scout: it goes on its belly like a fish on a deck. A wet S is left on the floor with slaps of spray at each bend.
static func wriggle(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	for streak: int in 3:
		var points: Array[Vector3] = []
		for step: int in 24:
			var t: float = step / 23.0
			points.append(Vector3(sin(t * TAU) * 0.26 + (streak - 1) * 0.1, 0.05, (t - 0.5) * 1.15))
		Styles.cord(k, "Wet" + str(streak), points, 0.05 - absf(streak - 1) * 0.02, m["light"], streak * 0.02, 0.2, 0.5, {"energy": 1.2})
	for bend: int in 2:
		var side: float = bend * 2.0 - 1.0
		Marks.splash_out(k, m, "Slap" + str(bend), 11, 0.06 + bend * 0.1, Vector3(-side * 0.28, 0.08, -side * 0.28), Vector3(-side, 1.0, 0), Vector2(1.0, 2.4), {"spread": 34.0})

## Twigjack and sprigjack: it falls apart into a thorn bush, and the bush falls in on itself.
static func bramble_out(k: Kit, m: Dictionary, look: Dictionary) -> void:
	thicket(k, m, look, false)

## The same thorns shove up out of the floor somewhere else and it steps out of them.
static func bramble_in(k: Kit, m: Dictionary, look: Dictionary) -> void:
	thicket(k, m, look, true)

static func thicket(k: Kit, m: Dictionary, look: Dictionary, arriving: bool) -> void:
	Marks.glow(k, m, 1.0, 1.1, 0.5)
	var random: RandomNumberGenerator = Styles.dice(look, 47)
	for cane: int in 11:
		var angle: float = cane * 2.4
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var far: float = random.randf_range(0.35, 0.75)
		var tall: float = random.randf_range(0.7, 1.35)
		var root: Vector3 = out * 0.14
		var top: Vector3 = out * far * 0.5 + Vector3.UP * tall * 1.5
		var points: Array[Vector3] = Marks.bow_of(root, top, out * far + Vector3.UP * tall * 0.35, 12)
		var at: float = cane * 0.012
		var gone: float = 0.42 if not arriving else 0.6
		Styles.cord(k, "Cane" + str(cane), points, 0.045, m["solid"], at, 0.16, gone, {"energy": 1.05})
		for thorn: int in 3:
			var place: Vector3 = points[3 + thorn * 3]
			var spike: MeshInstance3D = Marks.limb(k, "Thorn%d%d" % [cane, thorn], [place, place + out * 0.13 + Vector3.UP * 0.05] as Array[Vector3], 0.03, 0.004, m["light"])
			k.param(spike, "dissolve", [[0, 1.05], [at + 0.08, 1.05], [at + 0.14, 0.0], [gone, 0.0], [gone + 0.25, 1.05]])
	Packs.moult(k, m["solid"], 8, 0.05 if not arriving else 0.45, Vector3.UP * 0.8)
	Blows.shards(k, "Twig", m["solid"], 9, 0.4 if not arriving else 0.03, 0.1, Vector3(0, 0.15 if arriving else 0.6, 0), 0.7, 0.1, 31)
