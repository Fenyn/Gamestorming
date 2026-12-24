extends RefCounted
## More whole parts of one monster in the plane the viewer sees: sharks and an orca, a pusk's long arms, a hawk's curled wings,
## and what the leshies and the voidworm leave behind. Inside Bodies.plane() x is right, y is up and z comes toward the viewer.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Packs = preload("res://tools/vfx/spells/hd/packs.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const Gusts = preload("res://tools/vfx/spells/hd/gusts.gd")
const Choirs = preload("res://tools/vfx/spells/hd/choirs.gd")
const RIGHT: Vector3 = Moves.RIGHT
const FRONT: Vector3 = Marks.FRONT
const HIGH: Vector3 = Marks.HIGH
const DARK: Array = [Color(0.02, 0.02, 0.03), Color(0.07, 0.07, 0.09), Color(0.3, 0.32, 0.38)]
const PALE: Array = [Color(0.45, 0.5, 0.54), Color(0.84, 0.87, 0.88), Color(1, 1, 1)]
const GUM: Array = [Color(0.2, 0.02, 0.03), Color(0.55, 0.12, 0.13), Color(0.85, 0.4, 0.38)]
const LEAF: Array = Gusts.LEAF

# The sea hunters

## The front of a big fish, nose toward +x: {"node", "jaw", "parts"}. kind: shark or orca.
static func fish_head(k: Kit, label: String, hue: Array, kind: String, place: Vector3, size: float) -> Dictionary:
	var node: Node3D = Bodies.plane(k, label, place)
	node.scale = Vector3.ONE * size
	var orca: bool = kind == "orca"
	var made: Array = []
	made.append(Marks.limb(k, label + "Back", [Vector3(-1.15, 0.02, 0), Vector3(-0.6, 0.12, 0), Vector3(-0.1, 0.14, 0), Vector3(0.44, 0.1 if orca else 0.12, 0)] as Array[Vector3], 0.33, 0.13 if orca else 0.06, hue, node))
	made.append(Marks.limb(k, label + "Belly", [Vector3(-1.1, -0.14, 0.03), Vector3(-0.55, -0.14, 0.04), Vector3(-0.2, -0.1, 0.03)] as Array[Vector3], 0.27, 0.16, PALE, node))
	made.append(Marks.limb(k, label + "Gum", [Vector3(-0.2, -0.01, 0.05), Vector3(0.1, 0.0, 0.06), Vector3(0.34, 0.03, 0.04)] as Array[Vector3], 0.14, 0.05, GUM, node))
	var jaw: Node3D = Bodies.joint(label + "Jaw", node, Vector3(-0.22, -0.08, 0.02))
	made.append(Marks.limb(k, label + "Lower", [Vector3(-0.05, -0.04, 0), Vector3(0.24, -0.05, 0), Vector3(0.52, 0.0, 0)] as Array[Vector3], 0.14, 0.045, PALE, jaw))
	made.append(Marks.limb(k, label + "Tongue", [Vector3(0.0, 0.03, 0.03), Vector3(0.42, 0.04, 0.03)] as Array[Vector3], 0.08, 0.03, GUM, jaw))
	for tooth: int in 7:
		var share: float = tooth / 6.0
		var long: float = 0.1 if orca else 0.15 - share * 0.03
		var top: Vector3 = Vector3(lerpf(-0.1, 0.36, share), lerpf(-0.03, 0.05, share), 0.13 - share * 0.07)
		made.append(Marks.limb(k, "%sUp%d" % [label, tooth], [top, top + Vector3(-0.02, -long, 0)] as Array[Vector3], 0.036, 0.003, Swarms.ENAMEL, node))
		var low: Vector3 = Vector3(lerpf(0.1, 0.46, share), lerpf(0.03, 0.04, share), 0.12 - share * 0.07)
		made.append(Marks.limb(k, "%sDown%d" % [label, tooth], [low, low + Vector3(-0.02, long * 0.8, 0)] as Array[Vector3], 0.032, 0.003, Swarms.ENAMEL, jaw))
	if orca:
		made.append(Bodies.lump(k, label + "Patch", 0.1, Vector3(1.5, 0.75, 0.4), Vector3(-0.14, 0.24, 0.2), PALE, node, 1.1))
		made.append(Bodies.lump(k, label + "Eye", 0.03, Vector3.ONE, Vector3(0.06, 0.16, 0.2), DARK, node))
		made.append(Marks.limb(k, label + "Fin", [Vector3(-0.78, 0.28, 0), Vector3(-0.84, 0.66, 0), Vector3(-0.94, 0.98, 0)] as Array[Vector3], 0.14, 0.02, hue, node))
	else:
		made.append(Bodies.lump(k, label + "Eye", 0.045, Vector3.ONE, Vector3(0.06, 0.18, 0.16), DARK, node))
		made.append(Marks.limb(k, label + "Fin", [Vector3(-0.7, 0.28, 0), Vector3(-0.86, 0.54, 0), Vector3(-1.04, 0.74, 0)] as Array[Vector3], 0.16, 0.015, hue, node))
		for gill: int in 4:
			var x: float = -0.4 - gill * 0.08
			made.append(Marks.limb(k, "%sGill%d" % [label, gill], [Vector3(x, 0.16, 0.27), Vector3(x - 0.03, 0.04, 0.32), Vector3(x, -0.08, 0.29)] as Array[Vector3], 0.012, 0.012, DARK, node))
	made.append(Marks.limb(k, label + "Flipper", [Vector3(-0.62, -0.2, 0.2), Vector3(-0.8, -0.42, 0.3), Vector3(-1.02, -0.56, 0.32)] as Array[Vector3], 0.13, 0.02, hue, node))
	return {"node": node, "jaw": jaw, "parts": made}

## Jaw angles over time: opens before each bite and stays shut a moment.
static func jaws_shut(k: Kit, jaw: Node3D, bites: Array, wide: float = 0.75) -> void:
	var keys: Array = [[0, Vector3(0, 0, -wide)]]
	for at: float in bites:
		keys.append([at - 0.035, Vector3(0, 0, -wide), 2.0])
		keys.append([at, Vector3(0, 0, 0.06)])
		keys.append([at + 0.07, Vector3(0, 0, 0.02)])
	k.curve(jaw, "rotation", keys)

static func foam(k: Kit, label: String, count: int, at: float, place: Vector3, way: Vector3, fast: float) -> void:
	var water: Array = Shapes.material("water")["light"]
	k.emit(label, count, at, 0.75, Vector2(0.09, 0.24), k.motes(0, water[1], water[2], 1.5), {"radius": 0.22, "offset": place, "direction": way, "spread": 38.0, "speed": Vector2(fast * 0.4, fast), "gravity": Vector3(0, -8, 0), "burst": 0.75, "scale": [[0, 0.8], [0.3, 1.0], [0.85, 0.7], [1, 0.0]]})

## Great white, swimming past: it takes a mouthful on the way and does not stop. In from the left, out to the right.
static func shark_pass(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.1, 0.5)
	var fish: Dictionary = fish_head(k, "Fish", m["solid"], look.get("fish", "shark"), Packs.chest(-0.2, 0.1, 0.5), 1.0)
	var start: Vector3 = Packs.chest(-2.0, 0.0, 0.5)
	k.curve(fish["node"], "position", [[0, start], [0.14, Packs.chest(-0.16, 0.12, 0.5)], [0.21, Packs.chest(0.06, 0.12, 0.5)], [0.44, Packs.chest(2.1, 0.3, 0.5), 1.5]])
	jaws_shut(k, fish["jaw"], [0.14])
	Bodies.fades(k, fish["parts"], 0.02, 0.36)
	for line: int in 5:
		var high: float = 0.42 - line * 0.18
		Styles.cord(k, "Wake%d" % line, [Packs.chest(-1.5, high * 0.7, 0.3), Packs.chest(0, high, 0.3), Packs.chest(1.6, high * 0.8 + 0.2, 0.3)] as Array[Vector3], 0.035, Shapes.material("water")["light"], 0.03 + line * 0.015, 0.3, 0.38, {"energy": 1.3})
	Marks.star(k, Shapes.material("bone"), "Snap", 1.3, Packs.chest(0.05, 0.05, 0.6), 0.14, 7.0)
	for row: int in 2:
		var points: Array[Vector3] = []
		for step: int in 9:
			var t: float = step / 8.0 * 2.0 - 1.0
			points.append(Packs.chest(t * 0.3, 0.04 + (0.2 if row else -0.2) * (1.0 - t * t)))
		Packs.gash(k, "Bite%d" % row, points, 0.045, 0.15, 0.06, 0.78)
	Packs.bleed(k, 0.15, Packs.chest(0.1, 0.0), RIGHT + Vector3.UP * 0.3, 18)
	foam(k, "Spray", 26, 0.12, Packs.chest(0, 0), RIGHT + Vector3.UP * 0.7, 4.0)

## The breach: a column of water goes up, and in the middle of it the whole front of the animal, mouth open, with them in it.
static func sea_breach(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var size: float = look.get("size", 1.0)
	Marks.glow(k, m, 1.4, 1.3, 0.8)
	var fish: Dictionary = fish_head(k, "Fish", m["solid"], look.get("fish", "shark"), Packs.chest(0, 0, 0.45), size)
	var node: Node3D = fish["node"]
	var up: Basis = node.basis * Basis(Vector3(0, 0, 1), PI * 0.5 - 0.12)
	node.basis = up
	k.curve(node, "position", [[0, Packs.chest(0.1, -2.2, 0.4)], [0.16, Packs.chest(0.05, 0.05, 0.4), 0.7], [0.3, Packs.chest(0, 0.6, 0.4), 0.6], [0.42, Packs.chest(-0.04, 0.68, 0.4)], [0.66, Packs.chest(-0.2, -2.0, 0.4), 1.8]])
	jaws_shut(k, fish["jaw"], [0.19], 0.95)
	Bodies.fades(k, fish["parts"], 0.03, 0.5)
	for wall: int in 11:
		var angle: float = wall * TAU / 11.0
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var tall: float = (1.5 + wall % 3 * 0.35) * lerpf(1.0, size, 0.5)
		var arc: Array[Vector3] = []
		for step: int in 16:
			var t: float = step / 15.0
			arc.append(way * lerpf(0.45, 1.25, t * t) * size + Vector3.UP * tall * (1.0 - pow(t * 1.35 - 1.0, 2.0)))
		var jet: MeshInstance3D = k.add("Jet%d" % wall, Shapes.tube(arc, 0.1 - wall % 3 * 0.02, 7, true), k.shader("strand", {"dark": Color(0.2, 0.48, 0.66), "mid": Color(0.56, 0.8, 0.92), "bright": Color.WHITE, "thick": 0.07, "energy": 1.0}))
		var at: float = 0.02 + wall % 4 * 0.02
		k.param(jet, "head", [[0, 0.0], [at, 0.0, 0.6], [at + 0.3, 1.2]])
		k.param(jet, "dissolve", [[0, 0.0], [at + 0.24, 0.0], [at + 0.5, 1.05]])
	for wave: int in 3:
		Moves.ring(k, Shapes.material("water"), "Wave%d" % wave, 0.06, [0.0, 0.14, 0.62][wave], 0.3, 1.5 * size, 0.45, 0.2)
	foam(k, "Up", 80, 0.03, Vector3.UP * 0.2, Vector3.UP, 6.4)
	foam(k, "Down", 26, 0.6, Vector3.UP * 0.15, Vector3.UP + RIGHT * 0.2, 3.6)
	Forms.puffs(k, Shapes.material("mist"), "Mist", 18, 0.06, 0.95, Vector2(0.4, 0.95), {"radius": 0.4, "offset": Vector3.UP * 0.4, "direction": Vector3.UP, "spread": 26.0, "speed": Vector2(0.8, 2.4), "damping": Vector2(1, 3), "burst": 0.6}, 0.45)
	Marks.star(k, Shapes.material("bone"), "Snap", 1.5 * size, Packs.chest(0, 0.4, 0.6), 0.19, 8.0)
	Packs.bleed(k, 0.2, Packs.chest(0, 0.3), Vector3.UP + FRONT * 0.4, 20)

## Savage: it already has hold, and it shakes its head until something comes off.
static func shark_shake(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var size: float = look.get("size", 1.0)
	Marks.glow(k, m, 1.0, 1.2, 0.5)
	var home: Vector3 = Packs.chest(-0.24, 0.04, 0.5)
	var fish: Dictionary = fish_head(k, "Fish", m["solid"], look.get("fish", "shark"), home, size)
	var node: Node3D = fish["node"]
	var held: Basis = node.basis
	var turns: Array = []
	var places: Array = [[0, home - RIGHT * 1.0], [0.09, home, 1.8]]
	for shake: int in 6:
		var at: float = 0.16 + shake * 0.075
		var lean: float = (0.34 if shake % 2 else -0.3) * (1.0 - shake * 0.06)
		places.append([at, home + HIGH * lean * 0.5 + RIGHT * (0.08 if shake % 2 else -0.06)])
		turns.append([at, (held.orthonormalized() * Basis(Vector3(0, 0, 1), lean)).get_euler()])
		Packs.bleed(k, at, Packs.chest(0.08, 0.0), RIGHT * (0.8 if shake % 2 else 0.2) + Vector3.UP * (0.8 if shake % 2 else -0.1), 5)
	places.append([0.78, home - RIGHT * 1.3 + HIGH * 0.15, 1.4])
	turns.push_front([0.1, held.orthonormalized().get_euler()])
	turns.push_front([0, held.orthonormalized().get_euler()])
	k.curve(node, "position", places)
	k.curve(node, "rotation", turns)
	jaws_shut(k, fish["jaw"], [0.09])
	Bodies.fades(k, fish["parts"], 0.03, 0.64)
	Marks.star(k, Shapes.material("bone"), "Snap", 1.3, Packs.chest(0.05, 0.04, 0.65), 0.09, 7.0)
	for tear: int in 4:
		var from: Vector3 = Packs.chest(-0.05 + tear * 0.09, 0.22 - tear % 2 * 0.08)
		Packs.gash(k, "Tear%d" % tear, [from, from - HIGH * 0.2 + RIGHT * 0.05, from - HIGH * 0.44 - RIGHT * 0.03] as Array[Vector3], 0.05, 0.2 + tear * 0.1, 0.1, 0.84)
	foam(k, "Spray", 24, 0.14, Packs.chest(), Vector3.UP, 3.4)

## Dolphin: no teeth in it. A smooth blue head comes in at full speed, the snout goes in under the ribs, and the water it brought
## bursts round them.
static func snout_ram(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.0, 0.7)
	var home: Vector3 = Packs.chest(-0.42, -0.02, 0.45)
	var body: Node3D = Bodies.plane(k, "Body", home)
	var made: Array = [
		Marks.limb(k, "Back", [Vector3(-1.15, -0.16, 0), Vector3(-0.6, 0.08, 0), Vector3(-0.05, 0.08, 0)] as Array[Vector3], 0.2, 0.23, m["solid"], body),
		Bodies.lump(k, "Melon", 0.24, Vector3(1.05, 0.95, 0.9), Vector3(-0.02, 0.09, 0), m["solid"], body),
		Marks.limb(k, "Belly", [Vector3(-1.0, -0.24, 0.05), Vector3(-0.5, -0.06, 0.07), Vector3(0.0, -0.02, 0.05)] as Array[Vector3], 0.13, 0.19, PALE, body),
		Marks.limb(k, "Snout", [Vector3(0.1, 0.0, 0.02), Vector3(0.34, -0.03, 0.02), Vector3(0.5, -0.03, 0.02)] as Array[Vector3], 0.1, 0.055, m["solid"], body),
		Marks.limb(k, "Chin", [Vector3(0.08, -0.07, 0.04), Vector3(0.44, -0.085, 0.03)] as Array[Vector3], 0.07, 0.035, PALE, body),
		Marks.limb(k, "Fin", [Vector3(-0.6, 0.24, 0), Vector3(-0.72, 0.46, 0), Vector3(-0.92, 0.56, 0)] as Array[Vector3], 0.13, 0.015, m["solid"], body),
		Marks.limb(k, "Flipper", [Vector3(-0.32, -0.12, 0.2), Vector3(-0.46, -0.34, 0.26), Vector3(-0.64, -0.46, 0.26)] as Array[Vector3], 0.09, 0.015, m["solid"], body),
		Bodies.lump(k, "Eye", 0.032, Vector3.ONE, Vector3(0.09, 0.08, 0.21), DARK, body)]
	k.curve(body, "position", [[0, home - RIGHT * 1.9 - HIGH * 0.2], [0.11, home, 1.5], [0.16, home + RIGHT * 0.1], [0.3, home - RIGHT * 0.12 + HIGH * 0.1, 0.6], [0.62, home - RIGHT * 1.5 - HIGH * 0.5, 1.5]])
	k.curve(body, "scale", [[0, Vector3(1.15, 0.92, 1)], [0.11, Vector3(1.1, 0.94, 1)], [0.15, Vector3(0.82, 1.14, 1)], [0.24, Vector3.ONE]])
	Bodies.fades(k, made, 0.02, 0.46)
	Marks.star(k, m, "Thump", 1.7, Packs.chest(0.08, -0.04, 0.6), 0.11, 6.0)
	for hoop: int in 2:
		var points: Array[Vector3] = []
		for step: int in 25:
			var angle: float = step * TAU / 24.0
			points.append(Vector3(cos(angle), sin(angle), 0) * 0.5)
		var face: Node3D = Bodies.plane(k, "Face%d" % hoop, Packs.chest(0.06, -0.02, 0.55))
		var ring: MeshInstance3D = Styles.cord(k, "Hoop%d" % hoop, points, 0.05, Shapes.material("water")["light"], 0.1, 0.02, 0.3 + hoop * 0.08, {"energy": 1.4}, face)
		k.curve(ring, "scale", [[0, Vector3.ONE * 0.2], [0.11 + hoop * 0.05, Vector3.ONE * 0.2, 0.5], [0.42 + hoop * 0.08, Vector3(1.25, 1.6, 1) * (1.0 + hoop * 0.3)]])
	foam(k, "Burst", 36, 0.11, Packs.chest(0.05, 0), RIGHT + Vector3.UP * 0.6, 4.8)

# Arms, wings and tails

## Pusk's arm: long, thin and pink, with four needle claws. Shoulder at the pivot, hand at +x.
static func pusk_arm(k: Kit, label: String, hue: Array, parent: Node3D) -> Array:
	var made: Array = [Marks.limb(k, label + "Upper", [Vector3(-0.95, -0.1, 0), Vector3(-0.5, 0.22, 0)] as Array[Vector3], 0.085, 0.06, hue, parent), Marks.limb(k, label + "Fore", [Vector3(-0.5, 0.22, 0), Vector3(-0.2, 0.12, 0.02), Vector3(0.05, 0.0, 0.03)] as Array[Vector3], 0.075, 0.05, hue, parent), Bodies.lump(k, label + "Palm", 0.085, Vector3(1.1, 1, 0.7), Vector3(0.08, 0, 0.03), hue, parent)]
	for claw: int in 4:
		var y: float = (claw - 1.5) * 0.07
		made.append(Marks.limb(k, "%sFinger%d" % [label, claw], [Vector3(0.1, y * 0.7, 0.03), Vector3(0.24, y * 1.5 + 0.03, 0.08)] as Array[Vector3], 0.032, 0.026, hue, parent))
		made.append(Marks.limb(k, "%sNail%d" % [label, claw], [Vector3(0.24, y * 1.5 + 0.03, 0.08), Vector3(0.38, y * 1.7 + 0.01, 0.07), Vector3(0.5, y * 1.8 - 0.07, 0.03)] as Array[Vector3], 0.028, 0.003, DARK, parent))
	return made

## Pusk: it is not aiming. Both long arms go round and round with the eyes shut. Every second blow comes from the other side.
static func arm_flail(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 0.9, 0.5)
	var side: float = -1.0 if look.get("mirror", false) else 1.0
	for swing: int in 3:
		var at: float = 0.07 + swing * 0.13
		var home: Vector3 = Packs.chest(-side * 0.24, 0.12 - swing * 0.1, 0.42 + swing * 0.03)
		var arm: Node3D = Bodies.plane(k, "Arm%d" % swing, home)
		if side < 0.0:
			arm.basis = arm.basis * Basis(Vector3(0, 1, 0), PI)
		var parts: Array = pusk_arm(k, "Arm%d" % swing, m["solid"], arm)
		var held: Basis = arm.basis
		var keys: Array = []
		for step: int in 5:
			var t: float = step / 4.0
			keys.append([maxf(0.0, at - 0.07) + t * 0.18, (held * Basis(Vector3(0, 0, 1), lerpf(1.3, -1.15, t))).get_euler()])
		k.curve(arm, "rotation", keys)
		k.curve(arm, "position", [[0, home - RIGHT * side * 0.3 + HIGH * 0.2], [at, home], [at + 0.12, home - RIGHT * side * 0.2 - HIGH * 0.3]])
		Bodies.fades(k, parts, maxf(0.01, at - 0.05), at + 0.07)
		for line: int in 3:
			var from: Vector3 = Packs.chest(side * (-0.1 + line * 0.11 + swing % 2 * 0.08), 0.34 - swing * 0.12)
			Packs.gash(k, "Rake%d%d" % [swing, line], [from, from - HIGH * 0.2 + RIGHT * side * 0.1, from - HIGH * 0.42 + RIGHT * side * 0.12] as Array[Vector3], 0.026, at, 0.07, 0.7)
		Packs.bleed(k, at + 0.01, Packs.chest(side * 0.05, 0.1 - swing * 0.1), RIGHT * side + Vector3.UP * 0.2, 6)

## Pusk's lucky hit: the claws went in by accident and it pulled them out in a panic, so the holes are ragged and keep bleeding.
static func panic_tears(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.1, 0.5)
	var random: RandomNumberGenerator = Styles.dice(look, 31)
	Marks.star(k, m, "Lucky", 1.5, Packs.chest(0, 0.05, 0.5), 0.02, 9.0)
	for tear: int in 4:
		var points: Array[Vector3] = []
		var x: float = (tear - 1.5) * 0.15
		var long: float = 0.5 + tear % 2 * 0.12
		points.append_array([Packs.chest(x, 0.3, 0.42), Packs.chest(x + 0.1, 0.3, 0.42) - HIGH * long * 0.4, Packs.chest(x + 0.02, 0.3, 0.42) - HIGH * long * 0.6, Packs.chest(x + 0.12, 0.3, 0.42) - HIGH * long])
		Packs.gash(k, "Tear%d" % tear, points, 0.05 - tear % 2 * 0.012, 0.03 + tear * 0.05, 0.12, 1.0)
		for beat: int in 2:
			Packs.bleed(k, 0.1 + tear * 0.05 + beat * 0.34, points[1 + random.randi() % 3], RIGHT * (tear - 1.5) * 0.4 + FRONT, 5)
	for nail: int in 2:
		var claw: Array[Vector3] = [Vector3.ZERO, Vector3(0.09, 0.02, 0), Vector3(0.17, -0.05, 0)]
		var node: Node3D = Bodies.plane(k, "Broken%d" % nail, Packs.chest())
		var piece: MeshInstance3D = Marks.limb(k, "Nail%d" % nail, claw, 0.032, 0.003, DARK, node)
		var from: Vector3 = Packs.chest(nail * 0.2 - 0.1, 0.05, 0.45)
		k.curve(node, "position", [[0, from], [0.06, from, 0.6], [0.26, from + RIGHT * (nail * 0.8 - 0.4) + Vector3.UP * 0.35], [0.56, (from + RIGHT * (nail * 1.4 - 0.7)) * Vector3(1, 0, 1) + Vector3.UP * 0.05, 1.7]])
		k.curve(node, "rotation", [[0.06, Vector3.ZERO], [0.56, Vector3(8, 4, 9)]])
		Bodies.fades(k, [piece], 0.05, 0.85)

## Pusk cowers: it curls up small and folds its own long arms over its head, twice round. The claws shake.
static func arms_fold(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.5, 0.35)
	for arm: int in 2:
		var side: float = arm * 2.0 - 1.0
		var node: Node3D = Bodies.plane(k, "Arm%d" % arm, Packs.chest(0, 0.0, 0.36 + arm * 0.05))
		var over: Array[Vector3] = [Vector3(side * 0.44, -0.42, 0), Vector3(side * 0.56, -0.02, 0.02), Vector3(side * 0.42, 0.36, 0.05), Vector3(side * 0.08, 0.5, 0.08), Vector3(-side * 0.24, 0.38, 0.1)]
		var parts: Array = [Marks.limb(k, "Long%d" % arm, over, 0.09, 0.055, m["solid"], node), Bodies.lump(k, "Elbow%d" % arm, 0.09, Vector3.ONE, over[1], m["solid"], node), Bodies.lump(k, "Palm%d" % arm, 0.085, Vector3(1.1, 1, 0.7), over[4], m["solid"], node)]
		for claw: int in 4:
			var root: Vector3 = over[4] + Vector3(-side * 0.02, (1.5 - claw) * 0.05, 0.03)
			parts.append(Marks.limb(k, "Nail%d%d" % [arm, claw], [root, root + Vector3(-side * 0.12, -0.05 - claw * 0.02, 0.03), root + Vector3(-side * 0.18, -0.18 - claw * 0.02, 0.0)] as Array[Vector3], 0.03, 0.004, m["solid"] if claw == 9 else DARK, node))
		var at: float = 0.05 + arm * 0.1
		var turns: Array = [[0, Vector3(0.35, 1.25, 1)], [at, Vector3(1.35, 0.6, 1), 0.6], [at + 0.14, Vector3(0.94, 1.06, 1)], [at + 0.2, Vector3.ONE]]
		for shake: int in 14:
			turns.append([0.36 + shake * 0.05, Vector3(1.0 + (0.025 if shake % 2 else -0.02), 1.0 - (0.02 if shake % 2 else 0.0), 1)])
		k.curve(node, "scale", turns)
		Bodies.fades(k, parts, at, 1.1)
	for drop: int in 5:
		k.emit("Sweat%d" % drop, 3, 0.35 + drop * 0.12, 0.5, Vector2(0.07, 0.13), k.motes(0, Color(0.5, 0.75, 0.9), Color(0.9, 1, 1), 1.4), {"radius": 0.05, "offset": Packs.chest((drop - 2) * 0.22, 0.5), "direction": Vector3.UP + RIGHT * (drop - 2) * 0.4, "spread": 14.0, "speed": Vector2(1.0, 1.9), "gravity": Vector3(0, -6, 0), "burst": 0.8, "scale": [[0, 0.6], [0.3, 1.0], [1, 0.3]]})

## Zephyr hawk: it never lands. Its curled wings go by on one side, it comes round, and they go by on the other, each with a hoop of wind.
static func wing_lash(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.0, 0.5)
	for pass_by: int in 2:
		var side: float = 1.0 if pass_by == 0 else -1.0
		var at: float = 0.09 + pass_by * 0.24
		var home: Vector3 = Packs.chest(0, 0.14 - pass_by * 0.2, 0.42)
		var wing: Node3D = Bodies.plane(k, "Wing%d" % pass_by, home)
		var parts: Array = []
		for feather: int in 8:
			var long: float = 1.3 - feather * 0.1
			var droop: float = feather * 0.1
			var line: Array[Vector3] = []
			for step: int in 9:
				var t: float = step / 8.0
				var curl: float = maxf(0.0, t - 0.6) * 5.2
				line.append(Vector3(side * (t * long - 0.5 - curl * curl * 0.05), -feather * 0.05 - t * droop + sin(t * 2.0) * 0.2 + curl * 0.15, 0.06 - feather * 0.02))
			parts.append(Marks.limb(k, "Plume%d%d" % [pass_by, feather], line, 0.085, 0.03, [m["solid"][0], m["solid"][1] * (0.82 + feather % 2 * 0.2), m["solid"][2]], wing))
		k.curve(wing, "position", [[0, home - RIGHT * side * 1.5 + HIGH * 0.35], [maxf(0.01, at - 0.09), home - RIGHT * side * 1.5 + HIGH * 0.35, 1.6], [at, home], [at + 0.13, home + RIGHT * side * 1.4 + HIGH * 0.25, 1.3]])
		Bodies.fades(k, parts, maxf(0.012, at - 0.07), at + 0.07)
		var cut: Array[Vector3] = []
		for step: int in 11:
			var t: float = step / 10.0
			cut.append(Packs.chest(side * (t * 0.9 - 0.45), 0.24 - pass_by * 0.2 - t * 0.22 + sin(t * PI) * 0.08))
		Packs.gash(k, "Cut%d" % pass_by, cut, 0.045, at, 0.06, 0.8)
		Marks.star(k, m, "Clip%d" % pass_by, 1.0, Packs.chest(0, 0.12 - pass_by * 0.2, 0.55), at, 6.0)
		Packs.bleed(k, at, Packs.chest(0, 0.1), RIGHT * side + Vector3.UP * 0.3, 8)
		var loop: Array[Vector3] = Marks.round_body(0.5 + pass_by * 0.4, 0.8 + pass_by * 0.4, 0.85, 1.1, pass_by * PI, 40)
		Styles.cord(k, "Round%d" % pass_by, loop, 0.05, Shapes.material("wind")["light"], maxf(0.01, at - 0.06), 0.24, at + 0.2, {"energy": 1.5})
	Packs.moult(k, m["solid"], 5, 0.1, Packs.chest(0, 0.3))

## Voidworm: the bright tail cracks across the head, and the colours of it go on running round and round in front of the eyes.
static func tail_daze(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.4, 0.5)
	var bands: Array = [[Color(0.04, 0.25, 0.28), Color(0.16, 0.66, 0.68), Color(0.7, 1, 0.96)], [Color(0.2, 0.08, 0.34), Color(0.5, 0.26, 0.8), Color(0.86, 0.7, 1)], [Color(0.4, 0.07, 0.28), Color(0.92, 0.34, 0.66), Color(1, 0.8, 0.92)]]
	var home: Vector3 = Packs.chest(-0.1, 0.5, 0.45)
	var tail: Node3D = Bodies.plane(k, "Tail", home)
	var parts: Array = []
	var points: Array[Vector3] = []
	for step: int in 13:
		var t: float = step / 12.0
		points.append(Vector3(-1.3 + t * 1.6, 0.42 * sin(t * PI) - t * 0.05, 0.02))
	for band: int in 6:
		var part: Array[Vector3] = [points[band * 2], points[band * 2 + 1], points[band * 2 + 2]]
		parts.append(Marks.limb(k, "Band%d" % band, part, 0.13 - band * 0.018, 0.13 - (band + 1) * 0.018, bands[band % 3], tail))
	var held: Basis = tail.basis
	k.curve(tail, "rotation", [[0, (held * Basis(Vector3(0, 0, 1), 1.2)).get_euler()], [0.08, held.get_euler(), 1.8], [0.24, (held * Basis(Vector3(0, 0, 1), -0.9)).get_euler()]])
	Bodies.fades(k, parts, 0.03, 0.14)
	Marks.star(k, m, "Crack", 1.3, Packs.chest(0.05, 0.5, 0.55), 0.08, 8.0)
	var crown: Node3D = Styles.pivot(k, "Crown")
	crown.position = Vector3(0, 1.75, 0)
	k.curve(crown, "rotation", [[0, Vector3(0.18, 0, 0)], [1.5, Vector3(0.18, 11.0, 0)]])
	for band: int in 3:
		var swirl: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			var turn: float = band * TAU / 3.0 + t * 4.4
			swirl.append(Vector3(cos(turn), 0, sin(turn)) * lerpf(0.12, 0.52, t) + Vector3.UP * (0.12 - t * 0.12))
		Styles.cord(k, "Swirl%d" % band, swirl, 0.07, bands[band], 0.12 + band * 0.05, 0.2, 1.05, {"energy": 1.4}, crown)
		var star: MeshInstance3D = Bodies.lump(k, "Star%d" % band, 0.07, Vector3.ONE, Vector3(cos(band * TAU / 3.0 + 4.4), 0, sin(band * TAU / 3.0 + 4.4)) * 0.55, bands[band], crown, 1.4)
		Bodies.fades(k, [star], 0.24, 1.05)

## Imp: it bites its lip and grins. The barbed tail comes round over the cut like a needle, and hell's own embers close it.
static func tail_mend(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.6, 0.9)
	var hide: Array = [Color(0.3, 0.05, 0.04), Color(0.72, 0.17, 0.12), Color(1, 0.55, 0.4)]
	var wound: Array[Vector3] = [Packs.chest(-0.16, 0.24), Packs.chest(0.02, 0.05), Packs.chest(0.14, -0.2)]
	Packs.gash(k, "Wound", wound, 0.06, 0.0, 0.03, 0.55)
	for stitch: int in 4:
		var t: float = (stitch + 0.5) / 4.0
		var here: Vector3 = wound[0].lerp(wound[2], t) + FRONT * 0.06
		var at: float = 0.24 + stitch * 0.13
		Styles.cord(k, "Stitch%d" % stitch, [here - RIGHT * 0.12 - HIGH * 0.03, here + TOWARD_BIT, here + RIGHT * 0.12 + HIGH * 0.03] as Array[Vector3], 0.03, m["light"], at, 0.04, 1.15, {"energy": 2.0})
		Marks.star(k, m, "Prick%d" % stitch, 0.6, here + FRONT * 0.1, at, 6.0)
		k.emit("Ember%d" % stitch, 5, at, 0.7, Vector2(0.06, 0.14), k.motes(0, m["light"][1], m["light"][2], 2.0), {"radius": 0.06, "offset": here, "direction": Vector3.UP, "spread": 30.0, "speed": Vector2(0.6, 1.6), "turbulence": 0.7, "burst": 0.7, "scale": Marks.FLYING})
	var tail: Node3D = Bodies.plane(k, "Tail", Packs.chest(0, 0, 0.5))
	var line: Array[Vector3] = [Vector3(0.62, -0.72, -0.1), Vector3(0.78, -0.3, 0), Vector3(0.62, 0.12, 0.05), Vector3(0.36, 0.2, 0.08), Vector3(0.16, 0.08, 0.08)]
	var parts: Array = [Marks.limb(k, "Rope", line, 0.055, 0.03, hide, tail), Marks.limb(k, "Barb", [Vector3(0.18, 0.1, 0.08), Vector3(0.08, 0.02, 0.08), Vector3(-0.04, -0.08, 0.06)] as Array[Vector3], 0.075, 0.004, DARK, tail)]
	var steps: Array = [[0, Packs.chest(0.7, 0.3, 0.5)], [0.16, Packs.chest(0.1, 0.24, 0.5)]]
	for stitch: int in 4:
		var t: float = (stitch + 0.5) / 4.0
		var goal: Vector3 = Packs.chest(lerpf(-0.12, 0.18, t), lerpf(0.26, -0.1, t), 0.5)
		steps.append([0.24 + stitch * 0.13, goal, 1.5])
		steps.append([0.3 + stitch * 0.13, goal + RIGHT * 0.12 + HIGH * 0.08])
	steps.append([1.0, Packs.chest(0.9, 0.1, 0.5), 1.4])
	k.curve(tail, "position", steps)
	Bodies.fades(k, parts, 0.06, 0.82)
	Forms.puffs(k, m, "Hellfire", 12, 0.2, 0.7, Vector2(0.2, 0.4), {"from": "ring", "radius": 0.5, "inner": 0.4, "offset": Vector3(0, 0.1, 0), "direction": Vector3.UP, "spread": 8.0, "speed": Vector2(0.5, 1.4), "burst": 0.2}, 0.5)
const TOWARD_BIT: Vector3 = Vector3(0.05, 0.03, 0.05)

## Lyrakien: her butterfly wings are a piece of the night sky. They open all the way, and every star on them comes loose at once.
static func star_wings(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area, 1.4, 1.1)
	var night: Array = [Color(0.03, 0.04, 0.16), Color(0.11, 0.15, 0.42), Color(0.46, 0.56, 0.95)]
	var back: Node3D = Bodies.plane(k, "Back", Packs.chest(0, 0.15, -0.1))
	var parts: Array = []
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		var wing: Node3D = Bodies.joint("Wing%d" % half, back, Vector3(side * 0.05, 0, 0))
		k.curve(wing, "scale", [[0, Vector3(0.05, 0.6, 1)], [0.16, Vector3(1.12, 1.06, 1), 0.5], [0.22, Vector3(1, 1, 1)], [0.36, Vector3(0.55, 1.03, 1)], [0.46, Vector3(1.12, 1.05, 1), 0.5], [0.7, Vector3.ONE], [1.15, Vector3(0.3, 1.0, 1)]])
		# Each lobe: where its middle is, how big, how it leans, which side of the wing.
		for lobe: Array in [[Vector3(0.52, 0.42, 0), Vector3(1.0, 0.62, 0.07), 0.65], [Vector3(0.38, -0.3, -0.02), Vector3(0.68, 0.5, 0.07), -0.7]]:
			for rim: int in 2:
				var piece: MeshInstance3D = Bodies.lump(k, "Lobe%d%d%d" % [half, int(lobe[2] > 0.0), rim], 0.5, lobe[1] * (1.0 - rim * 0.14), lobe[0] * Vector3(side, 1, 1) + Vector3(0, 0, rim * 0.03), DARK if rim == 0 else night, wing, 1.0 + rim * 0.15)
				piece.rotation.z = side * lobe[2]
				parts.append(piece)
			parts.append(Marks.limb(k, "Vein%d%d" % [half, int(lobe[2] > 0.0)], [Vector3.ZERO, lobe[0] * Vector3(side, 1, 1) * 0.8 + Vector3(0, 0, 0.06), lobe[0] * Vector3(side, 1, 1) * 1.5 + Vector3(0, 0, 0.05)] as Array[Vector3], 0.02, 0.006, Bodies.GOLD, wing))
		for dot: int in 9:
			var at: Vector3 = [Vector3(side * 0.3, 0.24, 0.1), Vector3(side * 0.5, 0.36, 0.1), Vector3(side * 0.44, 0.52, 0.1), Vector3(side * 0.68, 0.48, 0.1), Vector3(side * 0.62, 0.64, 0.1), Vector3(side * 0.82, 0.68, 0.1), Vector3(side * 0.3, -0.2, 0.1), Vector3(side * 0.46, -0.32, 0.1), Vector3(side * 0.42, -0.46, 0.1)][dot]
			parts.append(Bodies.lump(k, "Dot%d%d" % [half, dot], 0.035 + dot % 2 * 0.015, Vector3.ONE, at, Bodies.GOLD, wing, 1.6))
	Bodies.fades(k, parts, 0.05, 0.95)
	Marks.star(k, m, "Flare", 1.2, Packs.chest(0, 0.15, 0.4), 0.46, 8.0)
	for wave: int in 2:
		Moves.ring(k, m, "Ring%d" % wave, 0.06, 0.44 + wave * 0.08, 0.3, area, 0.35, 0.14)
	for star: int in 14:
		var angle: float = star * TAU / 14.0
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var light: MeshInstance3D = k.halo("Star%d" % star, 0.34 + star % 3 * 0.1, 0.0, p[1], p[2], 2.2, [[0, 0.0], [0.42, 0.0], [0.45, 1.6], [0.85, 1.3], [1.05, 0.0]], 4.0, 0.7, 0.4)
		var from: Vector3 = Packs.chest(0, 0.25, 0.1) + way * 0.3
		k.curve(light, "position", [[0, from], [0.44, from, 0.6], [0.72, way * area * 0.95 + Vector3.UP * (0.55 + star % 3 * 0.3)], [1.05, way * area + Vector3.UP * 0.1, 1.5]])
	k.emit("Dust", 40, 0.44, 0.9, Vector2(0.06, 0.15), k.motes(1, p[1], p[2], 2.0), {"from": "ring", "radius": 0.5, "inner": 0.2, "offset": Vector3(0, 0.3, 0), "direction": Vector3.UP, "spread": 50.0, "speed": Vector2(0.5, 1.4), "radial": Vector2(1.5, 3.4), "radial_curve": [[0, 1.0], [0.5, 0.2], [1, 0.0]], "gravity": Vector3(0, -2.5, 0), "burst": 0.8, "scale": Marks.FLYING})

# What the leshies leave

## Fungus leshy: spores land on them, and by the next breath there are mushrooms growing out of the shoulder and arm.
static func body_caps(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.4, 0.4)
	Forms.puffs(k, m, "Cloud", 14, 0.0, 0.7, Vector2(0.25, 0.55), {"radius": 0.2, "offset": Packs.chest(0, 0.1), "direction": Vector3.UP, "spread": 70.0, "speed": Vector2(0.5, 1.4), "burst": 0.85}, 0.55)
	var red: Array = [Color(0.34, 0.07, 0.06), Color(0.68, 0.2, 0.15), Color(0.96, 0.52, 0.36)]
	var spots: Array = [[-0.32, 0.36, 0.55, 1.0], [-0.12, 0.5, 0.2, 0.72], [0.28, 0.3, -0.6, 0.86], [0.06, 0.06, -0.1, 0.62], [-0.24, -0.12, 0.7, 0.7], [0.26, -0.18, -0.8, 0.9]]
	for index: int in spots.size():
		var s: Array = spots[index]
		var at: float = 0.16 + index * 0.08
		var root: Node3D = Bodies.plane(k, "Root%d" % index, Packs.chest(s[0] * 0.62, s[1] * 0.75 - 0.16, 0.36))
		root.basis = root.basis * Basis(Vector3(0, 0, 1), s[2]) * Basis(Vector3(1, 0, 0), -0.15)
		var cap: Node3D = Gusts.mushroom(k, "Cap%d" % index, 0.2 * s[3], 0.17 * s[3], red if index % 3 else Bodies.GOLD)
		k.hang(cap, root)
		Gusts.pop(k, cap, at, 1.05)
		k.emit("Puff%d" % index, 4, at + 0.08, 0.6, Vector2(0.06, 0.12), k.motes(0, m["light"][1], m["light"][2], 1.6), {"radius": 0.05, "offset": Packs.chest(s[0] * 0.62, s[1] * 0.75, 0.4), "direction": Vector3.UP, "spread": 50.0, "speed": Vector2(0.4, 1.0), "burst": 0.8, "scale": Marks.FLYING})

## Leaf leshy: the seed pod that hit them bursts beside the ear. Two halves fly, and the noise can be seen.
static func pod_bang(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.2, 0.6)
	var ear: Vector3 = Packs.chest(-0.24, 0.3, 0.4)
	var pod: Array = [Color(0.2, 0.11, 0.04), Color(0.52, 0.34, 0.15), Color(0.86, 0.68, 0.4)]
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		var node: Node3D = Bodies.plane(k, "Half%d" % half, ear)
		var parts: Array = [Marks.limb(k, "Husk%d" % half, [Vector3(side * 0.02, 0.2, 0), Vector3(side * 0.12, 0.05, 0), Vector3(side * 0.1, -0.12, 0), Vector3(side * 0.01, -0.22, 0)] as Array[Vector3], 0.03, 0.05, pod, node), Bodies.lump(k, "Shell%d" % half, 0.13, Vector3(0.6, 1.3, 0.8), Vector3(side * 0.07, -0.01, 0), pod, node)]
		k.curve(node, "position", [[0, ear], [0.09, ear, 0.5], [0.26, ear + RIGHT * side * 0.55 + Vector3.UP * 0.3], [0.62, (ear + RIGHT * side * 0.95) * Vector3(1, 0, 1) + Vector3.UP * 0.06, 1.8]])
		k.curve(node, "scale", [[0, Vector3(0.8, 0.8, 0.8)], [0.06, Vector3(1.4, 1.3, 1.4)], [0.12, Vector3.ONE]])
		Bodies.fades(k, parts, 0.012, 0.8)
	Marks.star(k, Shapes.material("light"), "Bang", 1.7, ear, 0.09, 9.0)
	for ring: int in 4:
		var points: Array[Vector3] = []
		for step: int in 25:
			var angle: float = step * TAU / 24.0
			points.append(Vector3(cos(angle), sin(angle), 0) * (0.3 + (0.035 if step % 2 else 0.0)))
		var face: Node3D = Bodies.plane(k, "Face%d" % ring, ear + FRONT * 0.1)
		var at: float = 0.09 + ring * 0.1
		var hoop: MeshInstance3D = Styles.cord(k, "Hoop%d" % ring, points, 0.04, m["light"], at, 0.01, at + 0.22, {"energy": 1.6}, face)
		k.curve(hoop, "scale", [[0, Vector3.ONE * 0.3], [at, Vector3.ONE * 0.3, 0.6], [at + 0.4, Vector3.ONE * (2.4 - ring * 0.2)]])
	k.emit("Seeds", 14, 0.09, 0.6, Vector2(0.06, 0.13), k.motes(2, pod[1], pod[2], 1.1), {"radius": 0.08, "offset": ear, "direction": Vector3.UP, "spread": 90.0, "speed": Vector2(1.8, 4.0), "gravity": Vector3(0, -9, 0), "burst": 0.9, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	for leaf: int in 5:
		var piece: MeshInstance3D = k.add("Leaf%d" % leaf, Styles.blade(0.26, 0.15, 0.4, 0.5), k.shader("crystal", Marks.skin(LEAF, 0.9 + leaf % 2 * 0.2)))
		var out: Vector3 = RIGHT * cos(leaf * 1.3) * 0.7 + Vector3.UP * (0.25 + leaf % 2 * 0.2)
		k.curve(piece, "position", [[0, ear], [0.09, ear, 0.5], [0.3, ear + out], [1.1, ear + out * 1.2 - Vector3.UP * 1.5]])
		k.curve(piece, "rotation", [[0.09, Vector3.ZERO], [1.1, Vector3(5 + leaf, leaf * 2.0, 6)]])
		Bodies.fades(k, [piece], 0.1, 0.9)

## Gourd leshy: vines run round the shins and up past the knee, put out curls to hold on with, and one of them has a little gourd.
static func gourd_vines(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.4, 0.4)
	for vine: int in 3:
		var loop: Array[Vector3] = Marks.round_body(0.06 + vine * 0.05, 0.95 - vine * 0.16, 0.4 + vine * 0.05, 1.7 + vine * 0.4, vine * TAU / 3.0, 60, 0.12)
		Styles.cord(k, "Vine%d" % vine, loop, 0.065 - vine * 0.008, LEAF if vine != 1 else [LEAF[0] * 0.8, LEAF[1] * 0.75, LEAF[2] * 0.8], vine * 0.06, 0.34, 1.1, {"energy": 1.05})
		for pad: int in 3:
			var here: Vector3 = loop[14 + pad * 17]
			var leaf: MeshInstance3D = k.add("Pad%d%d" % [vine, pad], Styles.blade(0.26, 0.2, 0.5, 0.5), k.shader("crystal", Marks.skin(LEAF, 0.9 + pad * 0.14)))
			leaf.position = here * Vector3(1.05, 1, 1.05)
			leaf.rotation = Vector3(0.7, vine * 2.0 + pad * 1.7, 0.4)
			Gusts.pop(k, leaf, 0.14 + vine * 0.05 + pad * 0.09, 1.05)
	for curl: int in 4:
		var node: Node3D = Bodies.plane(k, "Curl%d" % curl, Packs.chest(0.34 if curl % 2 else -0.34, -0.12 - curl * 0.16, 0.38))
		var points: Array[Vector3] = []
		for step: int in 18:
			var t: float = step / 17.0
			points.append(Vector3(cos(t * 8.0) * (1.0 if curl % 2 else -1.0), sin(t * 8.0), 0) * 0.13 * (1.0 - t * 0.8))
		Styles.cord(k, "Tendril%d" % curl, points, 0.024, LEAF, 0.3 + curl * 0.06, 0.16, 1.1, {"energy": 1.2}, node)
	var gourd: Node3D = Bodies.plane(k, "Gourd", Packs.chest(0.16, -0.24, 0.5))
	var skin: Array = [Color(0.45, 0.16, 0.03), Color(0.84, 0.42, 0.1), Color(1, 0.74, 0.34)]
	for rib: int in 3:
		Bodies.lump(k, "Rib%d" % rib, 0.12, Vector3(0.75, 1.0, 0.9), Vector3((rib - 1) * 0.075, 0, 0.03 if rib == 1 else 0.0), skin, gourd, 0.92 + rib % 2 * 0.16)
	Marks.limb(k, "Stalk", [Vector3(0, 0.1, 0), Vector3(0.02, 0.18, 0), Vector3(0.08, 0.22, 0)] as Array[Vector3], 0.03, 0.015, LEAF, gourd)
	k.curve(gourd, "scale", [[0, Styles.HIDDEN], [0.38, Styles.HIDDEN], [0.52, Vector3(1.25, 0.8, 1.2)], [0.6, Vector3(0.92, 1.12, 0.95)], [0.68, Vector3.ONE], [1.1, Vector3.ONE], [1.3, Styles.HIDDEN]])
	Marks.star(k, m, "Tug", 0.9, Packs.chest(0, -0.4, 0.45), 0.36, 6.0)

# Coils and a club of meat

## Quetz coatl: a coil of bright feathers. Three turns go round, tighten, and every feather lies flat, then stands up.
static func feather_coils(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.7, 0.6)
	var coil: Node3D = Styles.pivot(k, "Coil")
	var line: Array[Vector3] = Marks.round_body(0.2, 1.3, 0.5, 3.0, 0.0, 72)
	Styles.cord(k, "Body", line, 0.16, m["solid"], 0.0, 0.4, 1.25, {"energy": 1.0}, coil)
	k.curve(coil, "scale", [[0, Vector3(1.3, 1, 1.3)], [0.42, Vector3(1.12, 1, 1.12)], [0.52, Vector3(0.82, 1.05, 0.82), 1.8], [0.66, Vector3(0.95, 1, 0.95)], [0.8, Vector3(0.78, 1.06, 0.78), 1.8], [1.2, Vector3(0.86, 1, 0.86)]])
	var dyes: Array = [m["solid"], [Color(0.42, 0.08, 0.1), Color(0.85, 0.24, 0.2), Color(1, 0.66, 0.5)], [Color(0.45, 0.28, 0.03), Color(0.95, 0.7, 0.16), Color(1, 0.94, 0.6)]]
	for feather: int in 30:
		var step: int = 2 + feather * 68 / 30
		var here: Vector3 = line[step]
		var out: Vector3 = (here * Vector3(1, 0, 1)).normalized()
		var seat: Node3D = Bodies.joint("Seat%d" % feather, coil, here + out * 0.1)
		seat.basis = Basis.looking_at(-(out + Vector3.UP * (0.8 if feather % 2 else -0.5)).normalized(), Vector3.UP)
		var plume: MeshInstance3D = k.add("Feather%d" % feather, Styles.blade(0.32, 0.13, 0.4, 0.45), k.shader("crystal", Marks.skin(dyes[feather % 3], 0.95)), seat)
		var at: float = 0.02 + step / 72.0 * 0.4
		k.curve(plume, "rotation", [[0, Vector3(PI * 0.5, 0, 0)], [0.5, Vector3(PI * 0.5 + 0.5, 0, 0)], [0.6, Vector3(PI * 0.5 - 0.3, 0, 0)], [0.8, Vector3(PI * 0.5 + 0.5, 0, 0)], [0.9, Vector3(PI * 0.5 - 0.35, 0, 0)]])
		Bodies.fades(k, [plume], at, 1.15)
	for squeeze: int in 2:
		Moves.ring(k, m, "Squeeze%d" % squeeze, 0.75, 0.5 + squeeze * 0.28, 1.2, 0.5, 0.18, 0.1)
	Packs.moult(k, dyes[1], 5, 0.52, Packs.chest(0, 0.2))

## Zombie hulk: it swings a whole dead leg with the bone out of the end. It goes through everyone in reach, and bits of it stay.
static func meat_swing(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.1, 1.1, 0.4)
	var hub: Node3D = Bodies.plane(k, "Hub", Packs.chest(-0.7, -0.5, 0.45))
	var bone: Array = Swarms.ENAMEL
	var parts: Array = [
		Marks.limb(k, "Shank", [Vector3(-0.1, 0, 0), Vector3(0.3, 0.02, 0), Vector3(0.6, 0, 0)] as Array[Vector3], 0.07, 0.08, bone, hub),
		Bodies.lump(k, "KnobA", 0.1, Vector3.ONE, Vector3(-0.14, 0.06, 0), bone, hub), Bodies.lump(k, "KnobB", 0.1, Vector3.ONE, Vector3(-0.14, -0.06, 0), bone, hub),
		Marks.limb(k, "Meat", [Vector3(0.34, 0, 0), Vector3(0.6, 0.02, 0), Vector3(0.95, 0, 0), Vector3(1.2, -0.02, 0)] as Array[Vector3], 0.12, 0.3, m["solid"], hub),
		Bodies.lump(k, "Ham", 0.33, Vector3(1.05, 1, 0.9), Vector3(1.05, 0, 0), m["solid"], hub), Bodies.lump(k, "Raw", 0.22, Vector3(0.5, 1, 0.9), Vector3(1.3, 0, 0.06), GUM, hub, 1.1),
		Bodies.lump(k, "End", 0.1, Vector3(0.8, 1, 1), Vector3(1.4, 0, 0.09), bone, hub)]
	var held: Basis = hub.basis
	var keys: Array = []
	for step: int in 7:
		var t: float = step / 6.0
		keys.append([[0.0, 0.05, 0.09, 0.13, 0.17, 0.23, 0.34][step], (held * Basis(Vector3(0, 0, 1), lerpf(1.7, -0.75, t))).get_euler()])
	k.curve(hub, "rotation", keys)
	Bodies.fades(k, parts, 0.015, 0.32)
	for line: int in 4:
		var arc: Array[Vector3] = []
		for step: int in 15:
			var angle: float = lerpf(1.7, -0.6, step / 14.0)
			arc.append(Packs.chest(-0.7, -0.5, 0.4) + (RIGHT * cos(angle) + HIGH * sin(angle)) * (1.4 - line * 0.17))
		Styles.cord(k, "Sweep%d" % line, arc, 0.05, m["light"], 0.02, 0.18, 0.24, {"energy": 0.9})
	Marks.star(k, m, "Thud", 1.6, Packs.chest(0.1, 0.05, 0.55), 0.13, 6.0)
	k.emit("Scraps", 16, 0.13, 0.75, Vector2(0.1, 0.24), k.motes(2, m["solid"][1], GUM[1], 1.0), {"radius": 0.18, "offset": Packs.chest(0.1, 0.05), "direction": RIGHT + Vector3.UP * 0.7, "spread": 42.0, "speed": Vector2(2.0, 5.0), "gravity": Vector3(0, -10, 0), "burst": 0.85, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	Packs.bleed(k, 0.13, Packs.chest(0.1, 0.0), RIGHT + Vector3.UP * 0.2, 12)
	Marks.flies(k, "Fly", 5, 0.1, 1.0)

# The archon's ring and the fairy's pliers

## Zoaem answers for its ally: the outer ring leaves it, wide and flat, and stands in front like a shield with an eye in each quarter.
static func ring_ward(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.0, 0.9)
	var made: Dictionary = Choirs.gyre(k, "Ward", Packs.chest(0, 0.05, 0.4), 0.9)
	var node: Node3D = made["node"]
	node.basis = Basis(RIGHT, HIGH, Marks.TOWARD).orthonormalized().scaled(Vector3.ONE * 0.9)
	for ring: int in 3:
		k.curve(made["rings"][ring], "rotation", [[0, Vector3(1.4 * (ring + 1), 2.0, 0)], [0.24, Vector3.ZERO, 0.5], [0.9, Vector3(0, 0, 1.6 if ring % 2 else -1.6)]])
	k.curve(node, "scale", [[0, Vector3.ONE * 0.4], [0.22, Vector3.ONE * 1.12, 0.6], [0.3, Vector3.ONE], [0.9, Vector3.ONE]])
	Bodies.fades(k, made["parts"], 0.03, 0.75)
	Marks.star(k, m, "Set", 1.1, Packs.chest(0, 0.05, 0.6), 0.24, 8.0)

## The same ring comes back edge first at the one who struck, and the great eye looks at them through it.
static func ring_blow(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 0.9, 0.8)
	var home: Vector3 = Packs.chest(-0.1, 0.1, 0.45)
	var made: Dictionary = Choirs.gyre(k, "Ring", home, 0.85)
	k.curve(made["node"], "position", [[0, home - RIGHT * 1.6 + HIGH * 0.5], [0.09, home, 1.6], [0.2, home + RIGHT * 0.2 + HIGH * 0.12, 0.6], [0.5, home - RIGHT * 1.4 + HIGH * 0.8]])
	for ring: int in 3:
		k.curve(made["rings"][ring], "rotation", [[0, Vector3(0.5, 0.6 + ring * 0.5, 0)], [0.6, Vector3(0.5 + ring, 0.6 + ring * 0.5, 14.0)]])
	Bodies.fades(k, made["parts"], 0.02, 0.36)
	Marks.star(k, m, "Clang", 1.6, Packs.chest(0.05, 0.08, 0.6), 0.09, 8.0)
	var spark: Array = Shapes.material("metal")["light"]
	k.emit("Sparks", 20, 0.09, 0.45, Vector2(0.14, 0.36), k.motes(3, spark[1], spark[2], 2.0), {"radius": 0.1, "offset": Packs.chest(0.05, 0.1), "direction": RIGHT + Vector3.UP * 0.6, "spread": 50.0, "speed": Vector2(2.4, 5.2), "gravity": Vector3(0, -8, 0), "stretch": 6.0, "spin": false, "burst": 0.9})
	var arc: Array[Vector3] = []
	for step: int in 9:
		arc.append(Packs.chest(-0.26 + step * 0.065, 0.3 - step * 0.05 + sin(step / 8.0 * PI) * 0.06))
	Packs.gash(k, "Cut", arc, 0.05, 0.1, 0.06, 0.75)

## Tooth fairy: the rusty pliers close on a tooth. It pulls, it pulls again, and on the third the tooth is out, root and all.
static func tooth_pull(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.7, 1.4, 0.4)
	var mouth: Vector3 = Packs.chest(0.06, 0.4, 0.45)
	var away: Vector3 = (-RIGHT + HIGH * 0.25).normalized()
	var tool: Node3D = Bodies.plane(k, "Pliers", mouth)
	tool.basis = tool.basis * Basis(Vector3(0, 0, 1), -0.24)
	var parts: Array = []
	for half: int in 2:
		var up: float = half * 2.0 - 1.0
		var arm: Node3D = Bodies.joint("Half%d" % half, tool, Vector3(-0.34, 0, half * 0.03))
		parts.append(Marks.limb(k, "Jaw%d" % half, [Vector3.ZERO, Vector3(0.16, up * 0.12, 0), Vector3(0.36, up * 0.03, 0)] as Array[Vector3], 0.075, 0.04, m["solid"], arm))
		parts.append(Marks.limb(k, "Grip%d" % half, [Vector3.ZERO, Vector3(-0.2, -up * 0.1, 0), Vector3(-0.72, -up * 0.16, 0)] as Array[Vector3], 0.065, 0.05, m["solid"], arm))
		k.curve(arm, "rotation", [[0, Vector3(0, 0, up * 0.42)], [0.1, Vector3(0, 0, up * 0.42), 2.0], [0.16, Vector3.ZERO], [0.78, Vector3.ZERO]])
	parts.append(Bodies.lump(k, "Rivet", 0.06, Vector3(1, 1, 1.5), Vector3(-0.34, 0, 0.04), DARK, tool))
	k.curve(tool, "position", [[0, mouth + away * 0.8], [0.1, mouth, 1.6], [0.18, mouth], [0.26, mouth + away * 0.12, 0.5], [0.32, mouth + away * 0.02], [0.42, mouth + away * 0.17, 0.5], [0.48, mouth + away * 0.03], [0.58, mouth + away * 0.7, 0.5], [0.86, mouth + away * 1.0 + HIGH * 0.2]])
	Bodies.fades(k, parts, 0.03, 0.8)
	var tooth: Node3D = Bodies.plane(k, "Tooth", mouth)
	var bits: Array = [Bodies.lump(k, "Crown", 0.075, Vector3(1.1, 1, 1), Vector3(0.0, 0, 0.05), Swarms.ENAMEL, tooth, 1.15)]
	for root: int in 2:
		var x: float = root * 2.0 - 1.0
		bits.append(Marks.limb(k, "Root%d" % root, [Vector3(0.03, x * 0.03, 0.05), Vector3(0.12, x * 0.05, 0.05), Vector3(0.19, x * 0.03, 0.05)] as Array[Vector3], 0.035, 0.006, [Color(0.5, 0.3, 0.2), Color(0.86, 0.72, 0.52), Color(1, 0.94, 0.8)], tooth))
	k.curve(tooth, "position", [[0, mouth], [0.48, mouth], [0.58, mouth + away * 0.7, 0.5], [0.86, mouth + away * 1.0 + HIGH * 0.2]])
	Bodies.fades(k, bits, 0.46, 0.95)
	for tug: int in 3:
		Marks.star(k, Shapes.material("blood") if tug == 2 else Shapes.material("steel"), "Tug%d" % tug, 0.6 + tug * 0.3, mouth, [0.25, 0.41, 0.54][tug], 6.0)
	Packs.bleed(k, 0.54, mouth, away + Vector3.UP * 0.3, 16)
	Packs.bleed(k, 0.7, mouth - HIGH * 0.05, FRONT * 0.6, 8)
	Packs.gash(k, "Lip", [mouth + FRONT * 0.05, mouth - HIGH * 0.12 + FRONT * 0.05, mouth - HIGH * 0.3 + FRONT * 0.04] as Array[Vector3], 0.035, 0.56, 0.2, 1.0)
