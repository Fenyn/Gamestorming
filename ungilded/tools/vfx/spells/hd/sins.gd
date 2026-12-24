extends RefCounted
## What the hit of a slime, a tongue, a made thing or a sin leaves behind, each made from that monster's own body.
## The pieces come from marks.gd and scars.gd. extras.txt pairs them up.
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

# Wet things

## Bogwid fever: they sweat bog water. Bubbles come up out of the skin and pop.
static func bog_sweat(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.4)
	for index: int in 9:
		var at: float = 0.02 + index * 0.06
		var place: Vector3 = Marks.spot(0.26 * sin(index * 2.4), 0.45 + index * 5 % 9 * 0.12)
		var bubble: MeshInstance3D = k.crystal("Bubble" + str(index), 0.17, 0.17, 200 + index, Marks.skin(m["solid"], 1.15), 9, true)
		bubble.position = place
		k.curve(bubble, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.2, Vector3.ONE * (0.8 + index % 3 * 0.25)], [at + 0.24, Vector3.ONE * 1.5]])
		k.param(bubble, "dissolve", [[0, 0.0], [at + 0.2, 0.0], [at + 0.25, 1.05]])
		Marks.splash_out(k, m, "Pop" + str(index), 5, at + 0.22, place, FRONT + Vector3.UP, Vector2(0.6, 1.5), {"spread": 60.0, "seconds": 0.4, "size": Vector2(0.06, 0.13)})
	Forms.puffs(k, m, "Mist", 9, 0.1, 0.9, Vector2(0.4, 0.7), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.15, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.1, 0.4), "burst": 0.6}, 0.35)

## Boggard: the tongue slaps on, goes twice round the waist and pulls tight.
static func tongue_wrap(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.4)
	var knot: Node3D = Styles.pivot(k, "Knot")
	k.curve(knot, "scale", [[0, Vector3(1.25, 1, 1.25)], [0.3, Vector3(1.15, 1, 1.15), 0.5], [0.36, Vector3(0.84, 1, 0.84)], [0.5, Vector3(0.95, 1, 0.95)], [0.58, Vector3(0.82, 1, 0.82)], [1, Vector3(0.84, 1, 0.84)]])
	var points: Array[Vector3] = [Marks.spot(-1.05, 1.3, 0.2), Marks.spot(-0.85, 1.24, 0.36), Marks.spot(-0.62, 1.02, 0.42)]
	points.append_array(Marks.round_body(0.72, 1.05, 0.42, 2.1, 2.9, 44))
	Styles.cord(k, "Tongue", points, 0.075, m["solid"], 0.0, 0.3, 0.76, {"energy": 1.1}, knot)
	Styles.cord(k, "Wet", points, 0.03, m["light"], 0.04, 0.3, 0.7, {"energy": 1.4}, knot)
	Swarms.drip(k, Shapes.material("mucus"), "Spit", Marks.spot(0, 0.8), 0.3, 14, 0.3)

## Roper: a strand with a sucking pad on its end winds up the legs, and the pads grip one by one.
static func strand_haul(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.4)
	var path: Array[Vector3] = [Vector3(-0.9, 0.05, 0.5), Vector3(-0.6, 0.08, 0.55)]
	path.append_array(Marks.round_body(0.12, 0.98, 0.36, 2.4, 2.0, 50))
	Styles.cord(k, "Strand", path, 0.055, m["solid"], 0.0, 0.42, 0.8, {"energy": 1.0})
	for index: int in 11:
		var place: Vector3 = path[4 + index * 4]
		var at: float = 0.05 + index * 0.035
		var out: Vector3 = Vector3(place.x, 0, place.z).normalized()
		var pad: MeshInstance3D = k.halo("Pad" + str(index), 0.085, 0.0, m["light"][1], m["light"][2], 1.5, [[0, 0.0], [at, 0.0], [at + 0.03, 1.8], [at + 0.15, 0.7], [0.55, 0.7], [0.6, 1.5], [0.9, 0.0]], 1.0, 0.0, 0.9)
		pad.position = place + out * 0.05
	for step: int in 2:
		Moves.ring(k, m, "Grip" + str(step), 0.45 + step * 0.4, 0.42 + step * 0.06, 0.6, 0.38, 0.24, 0.05)

## Slurk: the yellow slime off its back. It lands soft, spreads round the feet and sets hard, with a crack and a shine.
static func slime_set(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.2, 0.5)
	for index: int in 13:
		var ring: int = 0 if index < 8 else 1
		var angle: float = index * TAU / (8.0 if ring == 0 else 5.0) + ring * 0.4
		var at: float = 0.02 + index % 4 * 0.035
		var rest: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (0.5 - ring * 0.2) + Vector3.UP * (0.05 + ring * 0.2)
		var lump: MeshInstance3D = k.crystal("Lump" + str(index), 0.24, 0.29 - index % 3 * 0.04, 240 + index, Marks.skin(m["solid"], 0.72 + 0.1 * (index % 3)), 9, true)
		k.curve(lump, "position", [[0, Marks.spot(0, 0.8)], [at, Marks.spot(0, 0.8), 0.6], [at + 0.2, rest]])
		k.curve(lump, "scale", [[0, Styles.HIDDEN], [at, Vector3.ONE * 0.5], [at + 0.2, Vector3(1.5, 0.5, 1.5)], [0.42, Vector3(1.2, 0.8, 1.2)], [0.46, Vector3(1.0, 1.05, 1.0)], [0.5, Vector3(1.08, 0.92, 1.08)]])
		k.param(lump, "energy", [[0, 1.0], [0.44, 1.0], [0.48, 1.7], [0.62, 1.0]])
		k.param(lump, "dissolve", [[0, 0.0], [0.82, 0.0], [1.06, 1.05]])
	Swarms.drip(k, m, "Run", Marks.spot(0, 0.8), 0.0, 14, 0.2)
	Moves.ring(k, m, "Set", 0.1, 0.44, 0.35, 0.85, 0.28, 0.06)

## Zecui: its spit is amber. Drops of it close over the arms and harden with a shine.
static func amber_drops(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.5)
	for index: int in 9:
		var at: float = index * 0.03
		var angle: float = index * 2.4
		var place: Vector3 = Vector3(cos(angle), 0, sin(angle)) * 0.32 + Vector3.UP * (0.4 + index % 5 * 0.2) + FRONT * 0.1
		var drop: MeshInstance3D = k.crystal("Drop" + str(index), 0.22 - index % 3 * 0.04, 0.17, 270 + index, Marks.skin(m["solid"], 1.35), 8, true)
		k.curve(drop, "position", [[0, place + FRONT * 0.6 + Vector3.UP * 0.2], [at, place + FRONT * 0.5 + Vector3.UP * 0.2], [at + 0.07, place], [0.5, place - Vector3.UP * 0.08]])
		k.curve(drop, "scale", [[0, Styles.HIDDEN], [at, Vector3.ONE * 0.4], [at + 0.07, Vector3(1.5, 0.9, 1.5)], [at + 0.16, Vector3(0.95, 1.15, 0.95)], [0.5, Vector3.ONE]])
		k.param(drop, "dissolve", [[0, 0.0], [0.78, 0.0], [1.02, 1.05]])
	Moves.ring(k, m, "Shine", 0.35, 0.46, 0.44, 0.5, 0.3, 0.05)

## Otyugh: a lump out of its midden bursts on them, slides down, and the flies follow it.
static func dung(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.3)
	for index: int in 9:
		var angle: float = index * 2.4
		var place: Vector3 = Marks.spot(0, 1.02, 0.34) + (RIGHT * cos(angle) + Marks.HIGH * sin(angle)) * 0.075 * sqrt(float(index)) * 1.35
		var lump: MeshInstance3D = k.crystal("Lump" + str(index), 0.17 - index * 0.007, 0.2 - index * 0.01, 700 + index, Marks.skin(m["solid"], 0.8 + 0.12 * (index % 4)), 8, true)
		k.curve(lump, "position", [[0, Marks.spot(-0.7, 1.35, 0.5)], [0.06, Marks.spot(0, 1.02, 0.34), 0.5], [0.12, place], [0.3, place], [0.95, place - Vector3.UP * (0.3 + index % 4 * 0.13), 1.6]])
		k.curve(lump, "scale", [[0, Vector3.ONE * 0.8], [0.06, Vector3(1.4, 1.4, 1.4)], [0.12, Vector3(1.25, 1.0, 1.25)], [0.95, Vector3(0.7, 1.5, 0.7)]])
		k.param(lump, "dissolve", [[0, 0.0], [0.74, 0.0], [0.98, 1.05]])
	Marks.splash_out(k, m, "Bits", 14, 0.06, Marks.spot(0, 1.0), FRONT + Vector3.UP * 0.6, Vector2(1.2, 2.8), {"spread": 60.0, "size": Vector2(0.1, 0.22)})
	Marks.flies(k, "Fly", 10, 0.12, 0.9, 1.05)

## Ofalth: its sores open on them too, and scraps from the heap it is made of slide out: a plank, a bone, a rag.
static func offal_weep(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Extras.fester(k, m, look)
	var hues: Array = [Shapes.material("hide")["solid"], Shapes.material("bone")["solid"], Shapes.material("iron")["solid"], Shapes.material("vine")["solid"]]
	for index: int in 6:
		var at: float = 0.06 + index * 0.07
		var from: Vector3 = Marks.spot(0.24 * sin(index * 2.0), 1.2 - index * 0.11)
		var scrap: MeshInstance3D = k.crystal("Scrap" + str(index), 0.3 if index % 2 == 0 else 0.16, 0.09 if index % 2 == 0 else 0.15, 320 + index, Marks.skin(hues[index % 4], 1.1), 4, true)
		var floor_place: Vector3 = Vector3(from.x, 0.05, from.z) * 1.7
		k.curve(scrap, "position", [[0, from], [at, from], [at + 0.12, from + FRONT * 0.12], [at + 0.36, floor_place, 1.8]])
		k.curve(scrap, "rotation", [[at, Vector3(index, index, 0)], [at + 0.36, Vector3(index + 2.5, index, 1.57)]])
		k.curve(scrap, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.08, Vector3.ONE]])
		k.param(scrap, "dissolve", [[0, 0.0], [0.84, 0.0], [1.06, 1.05]])

## Gibbering mouther: small mouths of its own come along with the spittle, and keep spitting it in the eyes.
static func mouths_spit(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Extras.eyesore(k, Shapes.material("light"), look)
	var places: Array[Vector3] = [Marks.spot(-0.5, 1.72, 0.3), Marks.spot(0.52, 1.6, 0.3), Marks.spot(-0.42, 1.12, 0.45)]
	for index: int in 3:
		var at: float = 0.06 + index * 0.14
		var lips: Array[Vector3] = []
		for step: int in 13:
			var angle: float = step / 12.0 * TAU
			lips.append((RIGHT * cos(angle) * 0.15 + Marks.HIGH * sin(angle) * 0.1))
		var mouth: Node3D = Styles.pivot(k, "Mouth" + str(index))
		mouth.position = places[index]
		k.curve(mouth, "scale", [[0, Vector3(1, 0.1, 1)], [at, Vector3(1, 1.5, 1)], [at + 0.1, Vector3(1.1, 0.2, 1.1)], [at + 0.2, Vector3(1, 1.4, 1)], [at + 0.3, Vector3(1.1, 0.2, 1.1)], [at + 0.4, Vector3(1, 1.4, 1)], [0.9, Vector3(0.6, 0.05, 0.6)]])
		Styles.cord(k, "Lips" + str(index), lips, 0.036, m["solid"], 0.0, 0.05, 0.72, {"energy": 1.1}, mouth)
		for tooth: int in 4:
			var high: float = 1.0 if tooth < 2 else -1.0
			var root: Vector3 = RIGHT * (tooth % 2 * 0.12 - 0.06) + Vector3.UP * high * 0.09
			var peg: MeshInstance3D = Marks.limb(k, "Peg%d%d" % [index, tooth], [root, root - Vector3.UP * high * 0.03, root - Vector3.UP * high * 0.06] as Array[Vector3], 0.03, 0.008, Swarms.ENAMEL, mouth)
			k.param(peg, "dissolve", [[0, 0.0], [0.72, 0.0], [0.9, 1.05]])
		Marks.splash_out(k, m, "Spit" + str(index), 8, at, places[index], Marks.spot(0, 1.45) - places[index], Vector2(1.6, 2.6), {"spread": 10.0, "gravity": Vector3(0, -2, 0), "seconds": 0.3})

## Dezullon: the red mouth of the plant closes over the head like a hood, and what they knew drifts out of the top of it.
static func forget_bloom(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.2, 0.45)
	for index: int in 7:
		var angle: float = index * TAU / 7.0
		var arm: Node3D = Styles.pivot(k, "Petal" + str(index))
		arm.position = Vector3(0, 0.98, 0)
		arm.rotation.y = angle
		var petal: MeshInstance3D = k.add("Leaf" + str(index), Styles.blade(0.85, 0.38, -0.9, 0.5), k.shader("crystal", Marks.skin(m["solid"], 0.9 + 0.15 * (index % 2))), arm)
		petal.position = Vector3(0, 0, 0.3)
		k.curve(petal, "rotation", [[0, Vector3(1.7, 0, 0)], [0.05, Vector3(1.7, 0, 0), 1.6], [0.26, Vector3(0.1, 0, 0)], [0.32, Vector3(0.2, 0, 0)], [0.72, Vector3(0.12, 0, 0)], [0.95, Vector3(1.2, 0, 0)]])
		k.param(petal, "dissolve", [[0, 0.7], [0.1, 0.0], [0.72, 0.0], [0.98, 1.05]])
	k.emit("Thoughts", 16, 0.3, 0.8, Vector2(0.09, 0.2), k.motes(1, Shapes.material("mind")["light"][1], Shapes.material("mind")["light"][2], 1.8), {"radius": 0.1, "offset": Vector3(0, 1.75, 0), "direction": Vector3.UP, "spread": 26.0, "speed": Vector2(0.4, 1.1), "turbulence": 0.7, "burst": 0.2, "scale": Marks.FLYING})

## Irnakurse: a pink tentacle goes round the skull and its scream runs along it, in at the ears.
static func thought_lash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.45)
	var points: Array[Vector3] = [Marks.spot(-1.05, 1.95, 0.3), Marks.spot(-0.75, 1.85, 0.4)]
	points.append_array(Marks.round_body(1.38, 1.52, 0.27, 1.6, 2.9, 30))
	Styles.cord(k, "Tentacle", points, 0.05, m["solid"], 0.0, 0.24, 0.74, {"energy": 1.1})
	var random: RandomNumberGenerator = Styles.dice(look, 151)
	for beat: int in 3:
		var at: float = 0.24 + beat * 0.16
		for side: int in 2:
			var way: float = side * 2.0 - 1.0
			Styles.cord(k, "Scream%d%d" % [beat, side], Styles.jagged(Marks.spot(way * 0.8, 1.45 + random.randf_range(-0.3, 0.3), 0.2), Marks.spot(way * 0.14, 1.45, 0.25), 7, 0.1, random), 0.02, m["light"], at, 0.06, at + 0.1, {"energy": 2.0})
		Moves.ring(k, m, "Skull" + str(beat), 1.45, at + 0.05, 0.2, 0.55, 0.22, 0.05)

# Made things

## Homunculus: it was clay before it was alive. Clay climbs the legs and every step gets heavier.
static func clay_creep(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.4)
	for index: int in 16:
		var angle: float = index * 2.4
		var at: float = index * 0.03
		var lump: MeshInstance3D = k.crystal("Clay" + str(index), 0.2, 0.24 - index * 0.005, 350 + index, Marks.skin(m["solid"], 0.85 + 0.1 * (index % 4)), 7, true)
		lump.position = Vector3(cos(angle), 0, sin(angle)) * (0.4 - index * 0.007) + Vector3.UP * (0.08 + index * 0.045)
		k.curve(lump, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN, 0.5], [at + 0.1, Vector3(1.3, 0.8, 1.3)], [at + 0.18, Vector3.ONE], [0.78, Vector3(1.05, 0.85, 1.05)]])
		k.param(lump, "dissolve", [[0, 0.0], [0.78, 0.0], [1.04, 1.05]])
	Swarms.welt(k, m, "Bite", Marks.spot(0, 0.75), 0.0, 0.18)

## Soulbound homunculus: splinters of its blue stone sit in the bite and light the veins round it.
static func gem_veins(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Extras.veins(k, m, look, Vector3.UP * 0.95, 0.1, 8, 0.6)
	for index: int in 5:
		var angle: float = index * TAU / 5.0
		Marks.tusk(k, "Splinter" + str(index), Marks.spot(cos(angle) * 0.07, 1.02 + sin(angle) * 0.07), FRONT + RIGHT * cos(angle) * 0.8 + Marks.HIGH * sin(angle) * 0.8, 0.24, 0.07, m["light"], 0.02 + index * 0.025, 0.72, 0.0)
	Marks.star(k, m, "Gleam", 1.0, Marks.spot(0, 1.02), 0.34, 4.0)
	Marks.glow(k, m, 0.8, 1.1, 0.7)

## Noxious needler: the syringe empties. A green level climbs through the body with bubbles in it.
static func syringe(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.2, 0.5)
	var wound: Vector3 = Marks.spot(0, 0.9)
	Marks.tusk(k, "Needle", wound, -RIGHT + FRONT * 0.3, 0.9, 0.02, Shapes.material("steel")["light"], 0.03, 0.5, 0.0)
	var level: Node3D = Styles.pivot(k, "Level")
	k.curve(level, "position", [[0, Vector3.UP * 0.12], [0.08, Vector3.UP * 0.12], [0.66, Vector3.UP * 1.45]])
	for index: int in 2:
		var line: MeshInstance3D = k.band("Line" + str(index), 0.36, 0.05 + index * 0.16, m["light"][1], m["light"][2], 1.8 - index * 0.9, {"breakup": 0.2, "cover": 0.6}, TAU)
		k.root.remove_child(line)
		level.add_child(line)
		line.position.y = -index * 0.12
		k.param(line, "amount", [[0, 0.0], [0.08, 0.0], [0.14, 1.1], [0.62, 1.0], [0.8, 0.0]])
	k.emit("Bubbles", 26, 0.12, 0.6, Vector2(0.06, 0.16), k.motes(0, m["light"][1], m["light"][2], 1.6), {"radius": 0.28, "offset": Vector3(0, 0.5, 0) + FRONT * 0.15, "direction": Vector3.UP, "spread": 8.0, "speed": Vector2(0.8, 1.7), "burst": 0.1, "scale": Marks.FLYING})

## Animated broom: it sweeps them. Bristles scratch across three times and the dust of the whole house flies up.
static func broom_dust(k: Kit, m: Dictionary, look: Dictionary) -> void:
	for stroke: int in 3:
		var way: float = 1.0 if stroke % 2 == 0 else -1.0
		for index: int in 6:
			var points: Array[Vector3] = []
			for step: int in 9:
				var t: float = step / 8.0
				points.append(Marks.spot(way * (t * 1.3 - 0.65), 0.55 + stroke * 0.36 + index * 0.05 - sin(t * PI) * 0.12, 0.36))
			Styles.cord(k, "Straw%d%d" % [stroke, index], points, 0.012, m["solid"], stroke * 0.13 + index * 0.006, 0.09, stroke * 0.13 + 0.12, {"energy": 1.4})
		Forms.puffs(k, Shapes.material("mist"), "Dust" + str(stroke), 9, stroke * 0.13 + 0.05, 0.8, Vector2(0.3, 0.62), {"radius": 0.22, "offset": Vector3(0, 0.6 + stroke * 0.36, 0), "direction": RIGHT * way + Vector3.UP * 0.4, "spread": 40.0, "speed": Vector2(0.5, 1.6), "damping": Vector2(2, 3)}, 0.45)

## Hobgoblin general: the hooked blade goes round in one flat cut and shoves them off it with the flat.
static func glaive_sweep(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Feats.cut(k, m, "Sweep", 2.4, 0.85, 0.0, 0.12, 0.2, {"tilt": 0.12, "flip": 1.0, "width": 0.16, "reach": 1.0, "through": 0.1})
	for index: int in 3:
		var at: float = 0.12 + index * 0.06
		var points: Array[Vector3] = [RIGHT * (0.35 + index * 0.22) + Vector3.UP * 1.25, RIGHT * (0.62 + index * 0.22) + Vector3.UP * 0.8, RIGHT * (0.35 + index * 0.22) + Vector3.UP * 0.35]
		Styles.cord(k, "Shove" + str(index), points, 0.04, m["light"], at, 0.08, at + 0.16, {"energy": 1.6})
	for side: int in 2:
		var skid: Array[Vector3] = [Vector3(-0.1, 0.04, side * 0.24 - 0.12), RIGHT * 0.45 + Vector3(0, 0.04, side * 0.24 - 0.12), RIGHT * 0.95 + Vector3(0, 0.04, side * 0.24 - 0.12)]
		Styles.cord(k, "Skid" + str(side), skid, 0.034, Shapes.material("sand")["solid"], 0.14, 0.14, 0.66, {"energy": 1.0})
	Forms.puffs(k, Shapes.material("sand"), "Dust", 14, 0.14, 0.7, Vector2(0.25, 0.5), {"radius": 0.2, "offset": Vector3(0, 0.12, 0), "direction": RIGHT + Vector3.UP * 0.3, "spread": 24.0, "speed": Vector2(0.9, 2.4), "damping": Vector2(3, 5)}, 0.5)

## Stone bulwark: a block of its own marble locks on each ankle, and the flyer comes down.
static func stone_drag(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.1, 0.5)
	for side: int in 2:
		var block: BoxMesh = BoxMesh.new()
		block.size = Vector3(0.3, 0.32, 0.3)
		var stone: MeshInstance3D = k.add("Block" + str(side), block, k.shader("crystal", Marks.skin(m["solid"], 1.0)))
		var foot: Vector3 = RIGHT * (side * 0.44 - 0.22) + Vector3.UP * 0.17 + FRONT * 0.1
		k.curve(stone, "position", [[0, foot + Vector3.UP * 1.25], [0.12, foot + Vector3.UP * 1.3], [0.3, foot, 2.4], [0.34, foot + Vector3.UP * 0.06], [0.38, foot]])
		k.curve(stone, "rotation", [[0, Vector3(0.4, 0.8, side)], [0.3, Vector3(0, PI * 0.25, 0)]])
		k.param(stone, "dissolve", [[0, 0.8], [0.08, 0.0], [0.8, 0.0], [1.05, 1.05]])
		var chain: Array[Vector3] = [foot + Vector3.UP * 1.0, foot + Vector3.UP * 0.6 + RIGHT * 0.05, foot + Vector3.UP * 0.1]
		Styles.cord(k, "Pull" + str(side), chain, 0.03, m["light"], 0.12, 0.16, 0.4, {"energy": 1.3})
	Moves.ring(k, m, "Land", 0.08, 0.3, 0.3, 1.0, 0.3, 0.08)
	Forms.puffs(k, m, "Dust", 14, 0.3, 0.65, Vector2(0.25, 0.5), {"from": "ring", "radius": 0.4, "inner": 0.2, "offset": Vector3(0, 0.1, 0), "direction": Vector3.UP, "spread": 70.0, "speed": Vector2(0.6, 1.6), "damping": Vector2(2, 4)}, 0.5)

## Xulgath leader: its musk soaks in and the strength runs out of the arms like water.
static func reek_sap(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.4)
	Forms.puffs(k, m, "Musk", 16, 0.0, 0.9, Vector2(0.35, 0.7), {"radius": 0.3, "offset": Vector3(0, 1.45, 0), "direction": Vector3.DOWN, "spread": 60.0, "speed": Vector2(0.3, 0.9), "burst": 0.7}, 0.5)
	for index: int in 6:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var points: Array[Vector3] = Marks.bow_of(Marks.spot(side * 0.16, 1.25, 0.26), Marks.spot(side * (0.5 + index * 0.02), 1.3, 0.2), Marks.spot(side * (0.32 + index * 0.05), 0.1 + index / 2 * 0.12, 0.3), 12)
		Styles.cord(k, "Drain" + str(index), points, 0.032, m["light"], 0.08 + index * 0.05, 0.3, 0.56, {"energy": 1.1})

## Shadow giant: his chain comes round as shadow, link by link, and the dark goes with it.
static func shade_chain(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Extras.dimming(k, m, look)
	var path: Array[Vector3] = Marks.round_body(0.5, 1.3, 0.42, 1.8, 0.0, 21)
	for index: int in 20:
		var at: float = 0.04 + index * 0.014
		var along: Vector3 = (path[index + 1] - path[index]).normalized()
		var side: Vector3 = Vector3.UP if index % 2 == 0 else along.cross(Vector3.UP).normalized()
		var link: Array[Vector3] = []
		for step: int in 9:
			var angle: float = step / 8.0 * TAU
			link.append(path[index] + along * cos(angle) * 0.1 + side * sin(angle) * 0.055)
		Styles.cord(k, "Link" + str(index), link, 0.022, [m["solid"][0], m["light"][1], m["light"][2]], at, 0.04, 0.72, {"energy": 1.1})

# The seven sins of the sinspawn

## Envy: a green eye opens over them and cannot look away.
static func sin_envy(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Extras.swoon(k, m, look.merged({"sign": 24}, true))

## Gluttony: a mouth opens on their own belly and chews.
static func sin_gluttony(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.45)
	for beat: int in 3:
		Scars.bite_row(k, "Chew" + str(beat), Marks.spot(0, 0.82), 0.24, Swarms.ENAMEL, 0.06 + beat * 0.2, 0.12 + beat * 0.2, 5, 0.17)
	Swarms.drip(k, Shapes.material("mucus"), "Drool", Marks.spot(0, 0.78), 0.1, 16, 0.2)
	Moves.ring(k, m, "Belly", 0.82, 0.06, 0.6, 0.3, 0.5, 0.07)

## Greed: coins jump out of their purse and go to nothing before they land.
static func sin_greed(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.6)
	k.emit("Coins", 18, 0.0, 0.85, Vector2(0.14, 0.24), k.shader("glyph", Forms.glyphs(0, 1, m["solid"], 0.6, {"energy": 1.4, "flip": 0.8})), {"radius": 0.14, "offset": Marks.spot(0, 0.75), "direction": Vector3.UP, "spread": 34.0, "speed": Vector2(1.8, 3.2), "gravity": Vector3(0, -5.5, 0), "turn": 300.0, "burst": 0.3, "scale": [[0, 0.7], [0.2, 1.0], [0.6, 0.9], [0.8, 0.0]]})
	for index: int in 5:
		var angle: float = index * TAU / 5.0
		Marks.tusk(k, "Grab" + str(index), Marks.spot(cos(angle) * 0.1, 0.8 + sin(angle) * 0.1), FRONT + RIGHT * cos(angle) + Marks.HIGH * sin(angle), 0.3, 0.05, m["light"], 0.3, 0.7, 0.3)

## Lust: their heart shows through and beats too fast.
static func sin_lust(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.5)
	var heart: MeshInstance3D = Moves.picture(k, m, "Heart", 28, 0.5, [[0, Vector3(0, 1.0, 0)], [1.0, Vector3(0, 1.08, 0)]], [[0, 0.0], [0.05, 1.2], [0.75, 1.1], [1.0, 0.0]], {"recolour": 1.0})
	var beats: Array = [[0, Vector3.ONE * 0.6]]
	for beat: int in 4:
		beats.append_array([[0.06 + beat * 0.19, Vector3.ONE * 0.9, 0.4], [0.1 + beat * 0.19, Vector3.ONE * (1.25 + beat * 0.08)], [0.2 + beat * 0.19, Vector3.ONE * 0.9]])
		Moves.ring(k, m, "Beat" + str(beat), 1.0, 0.09 + beat * 0.19, 0.2, 0.65, 0.24, 0.05)
	k.curve(heart, "scale", beats)

## Pride: a crown comes down on their head, too heavy, and it cracks.
static func sin_pride(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.5)
	var crown: Node3D = Styles.pivot(k, "Crown")
	k.curve(crown, "position", [[0, Vector3.UP * 2.3], [0.2, Vector3.UP * 1.6, 1.8], [0.25, Vector3.UP * 1.66], [0.3, Vector3.UP * 1.6], [0.55, Vector3.UP * 1.5]])
	var gold: Array = Shapes.material("divine")["light"]
	for index: int in 8:
		var angle: float = index * TAU / 8.0
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var tall: float = 0.3 if index % 2 == 0 else 0.2
		var spike: MeshInstance3D = Marks.limb(k, "Spike" + str(index), [out * 0.25, out * 0.28 + Vector3.UP * tall * 0.5, out * 0.31 + Vector3.UP * tall] as Array[Vector3], 0.075, 0.008, gold, crown)
		k.param(spike, "dissolve", [[0, 0.6], [0.08, 0.0], [0.58, 0.0], [0.76, 1.05]])
	var rim: Array[Vector3] = []
	for step: int in 25:
		rim.append(Vector3(cos(step / 24.0 * TAU), 0, sin(step / 24.0 * TAU)) * 0.25)
	Styles.cord(k, "Rim", rim, 0.045, gold, 0.0, 0.02, 0.56, {"energy": 1.2}, crown)
	Marks.star(k, m, "Crack", 0.9, Marks.spot(0, 1.6), 0.56, 6.0)
	Marks.splash_out(k, Shapes.material("divine"), "Pieces", 12, 0.56, Vector3(0, 1.6, 0), Vector3.UP, Vector2(0.8, 2.0), {"spread": 80.0, "radius": 0.24, "seconds": 0.5}, 2)

## Wrath: the red marks of the spawn itself burn up over their skin, and steam comes off.
static func sin_wrath(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.1, 0.8)
	for index: int in 9:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var high: float = 0.4 + index * 0.115
		var at: float = 0.02 + index * 0.035
		var points: Array[Vector3] = [Marks.spot(side * 0.32, high + 0.16, 0.24), Marks.spot(side * 0.2, high + 0.02, 0.32), Marks.spot(side * 0.12, high + 0.07, 0.34), Marks.spot(side * 0.02, high - 0.1, 0.34)]
		Styles.cord(k, "Scar" + str(index), points, 0.036, m["light"], at, 0.08, 0.68, {"energy": 1.8})
	Forms.puffs(k, Shapes.material("fire"), "Heat", 16, 0.16, 0.6, Vector2(0.2, 0.42), {"radius": 0.24, "offset": Vector3(0, 1.0, 0), "direction": Vector3.UP, "spread": 18.0, "speed": Vector2(1.0, 2.4), "burst": 0.3}, 0.6)
