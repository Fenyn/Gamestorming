extends RefCounted
## The poltergeist's room, the shadow's theft, a whirlwind coming apart, a draxie's dust, a satyr's pipes and a cacodaemon's meal.
## Same contract as gusts.gd: a cone's middle is the origin and it runs along +z, a reach points away from its user along +z,
## everything else is round the origin.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Breaths = preload("res://tools/vfx/spells/hd/breaths.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const Gusts = preload("res://tools/vfx/spells/hd/gusts.gd")
const FACE: int = 39
const NOTE: int = 45
const BUTTERFLY: int = 42
const WOOD: Array = [Color(0.2, 0.09, 0.05), Color(0.5, 0.28, 0.17), Color(0.78, 0.52, 0.34)]
const TIN: Array = [Color(0.2, 0.22, 0.27), Color(0.56, 0.6, 0.66), Color(0.92, 0.95, 1.0)]
const CHINA: Array = [Color(0.45, 0.46, 0.52), Color(0.84, 0.84, 0.88), Color(1, 1, 1)]
const COVER: Array = [Color(0.22, 0.04, 0.06), Color(0.52, 0.13, 0.15), Color(0.8, 0.38, 0.32)]
const SHADE: Array = [Color(0.03, 0.03, 0.07), Color(0.12, 0.11, 0.21), Color(0.34, 0.33, 0.5)]
const REED: Array = [Color(0.34, 0.2, 0.07), Color(0.74, 0.54, 0.26), Color(0.98, 0.86, 0.54)]
const CACO: Array = [Color(0.3, 0.08, 0.17), Color(0.64, 0.27, 0.4), Color(0.93, 0.6, 0.66)]
const YOLK: Array = [Color(0.5, 0.3, 0.02), Color(0.98, 0.78, 0.14), Color(1, 0.96, 0.6)]
const PINK: Array = [Color(0.45, 0.08, 0.24), Color(0.95, 0.42, 0.62), Color(1, 0.84, 0.9)]
const DREAM: Array = [Color(0.08, 0.12, 0.38), Color(0.36, 0.5, 0.95), Color(0.82, 0.9, 1)]
const JOY: Array = [Color(0.5, 0.26, 0.02), Color(1.0, 0.72, 0.18), Color(1, 0.95, 0.65)]
const LOST: Array = [Color(0.04, 0.28, 0.2), Color(0.24, 0.76, 0.56), Color(0.8, 1, 0.9)]

# The household

static func box(k: Kit, label: String, size: Vector3, place: Vector3, hue: Array, parent: Node3D, tone: float = 1.0) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var node: MeshInstance3D = k.add(label, mesh, k.shader("crystal", Marks.skin(hue, tone)), parent)
	node.position = place
	return node

## One thing out of a house, about half a metre big, its middle at the origin: {"node", "parts"}. kind: chair, knife, pot, plate, fork, book.
static func oddment(k: Kit, label: String, kind: String) -> Dictionary:
	var node: Node3D = Styles.pivot(k, label)
	var made: Array = []
	match kind:
		"chair":
			made.append(box(k, label + "Seat", Vector3(0.36, 0.05, 0.34), Vector3.ZERO, WOOD, node))
			for leg: int in 4:
				var x: float = 0.15 if leg % 2 else -0.15
				var z: float = 0.14 if leg > 1 else -0.14
				made.append(box(k, "%sLeg%d" % [label, leg], Vector3(0.05, 0.34, 0.05), Vector3(x, -0.18, z), WOOD, node, 0.85))
				if leg < 2:
					made.append(box(k, "%sPost%d" % [label, leg], Vector3(0.05, 0.42, 0.05), Vector3(x, 0.22, z), WOOD, node, 0.95))
			for slat: int in 2:
				made.append(box(k, "%sSlat%d" % [label, slat], Vector3(0.32, 0.08, 0.04), Vector3(0, 0.2 + slat * 0.17, -0.14), WOOD, node, 1.1))
		"knife":
			made.append(Marks.limb(k, label + "Edge", [Vector3(0, -0.02, 0), Vector3(0.02, 0.2, 0), Vector3(0, 0.42, 0)] as Array[Vector3], 0.05, 0.004, TIN, node))
			made.append(box(k, label + "Grip", Vector3(0.055, 0.2, 0.05), Vector3(0, -0.12, 0), WOOD, node))
		"fork":
			made.append(box(k, label + "Stem", Vector3(0.028, 0.3, 0.028), Vector3(0, -0.08, 0), TIN, node))
			made.append(box(k, label + "Neck", Vector3(0.13, 0.035, 0.028), Vector3(0, 0.07, 0), TIN, node))
			for tine: int in 3:
				made.append(Marks.limb(k, "%sTine%d" % [label, tine], [Vector3((tine - 1) * 0.052, 0.07, 0), Vector3((tine - 1) * 0.052, 0.24, 0)] as Array[Vector3], 0.016, 0.004, TIN, node))
		"pot":
			made.append(Bodies.lump(k, label + "Belly", 0.19, Vector3(1, 0.9, 1), Vector3.ZERO, TIN, node, 0.85))
			made.append(Bodies.lump(k, label + "Lip", 0.13, Vector3(1, 0.3, 1), Vector3(0, 0.17, 0), TIN, node, 1.1))
			made.append(Bodies.lump(k, label + "Hole", 0.095, Vector3(1, 0.25, 1), Vector3(0, 0.2, 0), SHADE, node))
			var bow: Array[Vector3] = []
			for step: int in 9:
				var turn: float = lerpf(-1.2, 1.2, step / 8.0)
				bow.append(Vector3(0.16 + cos(turn) * 0.13, sin(turn) * 0.13, 0))
			made.append(k.add(label + "Bow", Shapes.tube(bow, 0.025, 5), k.shader("crystal", Marks.skin(TIN, 0.8)), node))
		"plate":
			made.append(Bodies.lump(k, label + "Dish", 0.2, Vector3(1, 0.14, 1), Vector3.ZERO, CHINA, node))
			made.append(Bodies.lump(k, label + "Well", 0.12, Vector3(1, 0.2, 1), Vector3(0, 0.012, 0), [Color(0.12, 0.2, 0.42), Color(0.36, 0.5, 0.8), Color(0.8, 0.88, 1)], node))
		"book":
			made.append(box(k, label + "Front", Vector3(0.3, 0.02, 0.22), Vector3(0, 0.045, 0), COVER, node))
			made.append(box(k, label + "Back", Vector3(0.3, 0.02, 0.22), Vector3(0, -0.045, 0), COVER, node))
			made.append(box(k, label + "Pages", Vector3(0.27, 0.075, 0.2), Vector3(0.01, 0, 0), Bodies.CREAM, node, 0.95))
			made.append(box(k, label + "Spine", Vector3(0.02, 0.11, 0.22), Vector3(-0.15, 0, 0), COVER, node, 0.85))
	return {"node": node, "parts": made}

const HOUSE: Array = ["chair", "knife", "plate", "pot", "book", "fork"]

## The poltergeist shows itself: a lilac face with wild hair and two long arms thrown up. Everything loose in the room leaves the
## floor at once, hangs there shaking, turns toward them, and is dropped.
static func polter_show(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	Shapes.floor_light(k, m, 3.4, 1.9, 1.0)
	var bone: Array = [Color(0.36, 0.26, 0.4), Color(0.78, 0.68, 0.84), Color(1, 0.94, 1)]
	var body: Node3D = Bodies.plane(k, "Body", Vector3(0, 1.3, 0))
	k.curve(body, "position", [[0, Vector3(0, 0.6, 0)], [0.2, Vector3(0, 1.75, 0), 0.5], [1.4, Vector3(0, 1.95, 0)]])
	k.curve(body, "scale", [[0, Vector3(0.5, 0.3, 1)], [0.2, Vector3(1.15, 1.25, 1), 0.5], [0.34, Vector3.ONE], [1.3, Vector3(1.06, 1.1, 1)]])
	var parts: Array = []
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		var arm: Node3D = Bodies.joint("Arm%d" % half, body, Vector3(side * 0.16, -0.42, 0))
		parts.append(Marks.limb(k, "Long%d" % half, [Vector3.ZERO, Vector3(side * 0.42, -0.1, 0), Vector3(side * 0.66, 0.34, 0.03), Vector3(side * 0.74, 0.7, 0.04)] as Array[Vector3], 0.075, 0.045, m["solid"], arm))
		for claw: int in 4:
			var lean: float = (claw - 1.5) * 0.09
			parts.append(Marks.limb(k, "Claw%d%d" % [half, claw], [Vector3(side * 0.74, 0.7, 0.04), Vector3(side * 0.74 + lean * 1.4, 0.86, 0.05), Vector3(side * 0.74 + lean * 1.7, 1.0 - absf(lean) * 0.5, 0.08)] as Array[Vector3], 0.03, 0.006, bone, arm))
		var waves: Array = []
		for step: int in 9:
			waves.append([0.1 + step * 0.16, Vector3(0, 0, side * (0.1 if step % 2 else -0.14))])
		k.curve(arm, "rotation", waves)
	for rib: int in 3:
		parts.append(Marks.limb(k, "Rib%d" % rib, [Vector3(-0.17 + rib * 0.03, -0.46 - rib * 0.11, 0.04), Vector3(0, -0.5 - rib * 0.11, 0.12), Vector3(0.17 - rib * 0.03, -0.46 - rib * 0.11, 0.04)] as Array[Vector3], 0.028, 0.028, bone, body))
	parts.append(Marks.limb(k, "Tail", [Vector3(0, -0.36, 0), Vector3(0.05, -0.85, 0), Vector3(-0.16, -1.2, 0), Vector3(0.12, -1.5, 0)] as Array[Vector3], 0.13, 0.015, m["solid"], body))
	Bodies.fades(k, parts, 0.06, 1.25)
	for lock: int in 9:
		var angle: float = lerpf(0.25, PI - 0.25, lock / 8.0)
		var points: Array[Vector3] = []
		for step: int in 12:
			var t: float = step / 11.0
			points.append(Vector3(cos(angle), sin(angle), 0) * (0.3 + t * (0.42 + lock % 3 * 0.12)) + Vector3(sin(t * 7.0 + lock) * 0.07, 0.05 + t * 0.1, -0.05))
		Styles.cord(k, "Hair%d" % lock, points, 0.075, m["solid"], 0.06 + lock % 3 * 0.02, 0.2, 1.2, {"energy": 1.1}, body)
	var face: MeshInstance3D = Moves.picture(k, m, "Face", FACE, 0.95, [[0, Vector3.ZERO], [0.4, Vector3.ZERO]], [[0, 0.0], [0.08, 1.0], [1.2, 1.0], [1.45, 0.0]], {"recolour": 1.0, "energy": 1.35, "camera_pull": 0.5})
	k.hang(face, body)
	k.curve(face, "scale", [[0, Vector3(0.8, 0.6, 1)], [0.22, Vector3(1.0, 1.35, 1)], [0.6, Vector3(0.95, 1.2, 1)], [1.3, Vector3(0.9, 1.45, 1)]])
	var places: Array[Vector3] = Gusts.spread(18, minf(area * 0.85, 5.4), 1.3)
	for index: int in places.size():
		var spot: Vector3 = places[index]
		var thing: Dictionary = oddment(k, "Thing%d" % index, HOUSE[index % 6])
		var node: Node3D = thing["node"]
		var at: float = 0.12 + spot.length() * 0.03
		var high: Vector3 = spot + Vector3.UP * (0.9 + index % 4 * 0.28)
		var low: Vector3 = spot + Vector3.UP * 0.16
		var way: Array = [[0, low], [at, low, 0.5], [at + 0.22, high]]
		var turns: Array = [[0, Vector3(0, index, 0)], [at, Vector3(0, index, 0)], [at + 0.22, Vector3(0.5, index + 1.0, 0.4)]]
		for step: int in 9:
			way.append([at + 0.28 + step * 0.075, high + Vector3(sin(index + step * 2.6), cos(step * 3.1), cos(index + step * 2.1)) * 0.05])
			turns.append([at + 0.28 + step * 0.075, Vector3(0.5 + 0.16 * sin(step * 2.9), index + 1.0 + 0.2 * cos(step * 2.3), 0.4 + 0.16 * cos(step * 3.4))])
		way.append_array([[1.32 + index % 3 * 0.04, low, 1.9], [1.4 + index % 3 * 0.04, low + Vector3.UP * 0.13], [1.47 + index % 3 * 0.04, low]])
		turns.append([1.32 + index % 3 * 0.04, Vector3(1.4, index + 2.0, 0.2)])
		k.curve(node, "position", way)
		k.curve(node, "rotation", turns)
		node.scale = Vector3.ONE * 1.15
		for part: MeshInstance3D in thing["parts"]:
			k.param(part, "dissolve", [[0, 1.05], [maxf(0.001, at - 0.08), 1.05], [at, 0.0], [1.6, 0.0], [1.85, 1.05]])
		var hold: Array[Vector3] = [low, low.lerp(high, 0.5) + Vector3(sin(index) * 0.12, 0, cos(index) * 0.12), high]
		Styles.cord(k, "Hold%d" % index, hold, 0.05, m["light"], at, 0.14, 1.05, {"energy": 1.0})
	for wave: int in 3:
		Moves.ring(k, m, "Scream%d" % wave, 0.06, 0.12 + wave * 0.18, 0.4, area, 0.65, 0.1)
	Forms.puffs(k, Shapes.material("mist"), "Cold", 22, 0.05, 1.3, Vector2(0.5, 1.1), {"from": "ring", "radius": 2.2, "inner": 0.5, "offset": Vector3(0, 0.15, 0), "spread": 20.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(0.8, 1.8), "burst": 0.6}, 0.28)

## Before the storm: its will takes hold of the room. Lilac coils wind up off the floor, and the dust and crumbs of the whole floor
## come up with them. The things it throws are in its own body, so none are drawn here.
static func crockery_lift(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.8, 1.2, 0.9)
	var wheel: Node3D = Styles.pivot(k, "Wheel")
	k.curve(wheel, "rotation", [[0, Vector3.ZERO, 1.8], [0.62, Vector3(0, 7.0, 0)], [0.9, Vector3(0, 10.0, 0)]])
	k.curve(wheel, "scale", [[0, Vector3.ONE], [0.6, Vector3(0.9, 1, 0.9)], [0.9, Vector3(2.2, 1.1, 2.2), 1.6]])
	for band: int in 6:
		Styles.cord(k, "Pull%d" % band, Marks.round_body(0.06 + band % 3 * 0.3, 0.5 + band % 3 * 0.55, 0.95 - band % 3 * 0.1, 0.9, band * PI / 3.0, 40, 0.07), 0.07 - band % 2 * 0.02, m["solid"], band * 0.04, 0.32, 0.62, {"energy": 1.25}, wheel)
	k.emit("Crumbs", 34, 0.0, 0.9, Vector2(0.06, 0.15), k.motes(2, CHINA[1], CHINA[2], 1.0), {"from": "ring", "radius": 1.3, "inner": 0.3, "offset": Vector3(0, 0.05, 0), "direction": Vector3.UP, "spread": 6.0, "speed": Vector2(0.8, 2.4), "damping": Vector2(1, 2), "turbulence": 0.6, "burst": 0.5, "scale": [[0, 0.6], [0.2, 1.0], [0.85, 0.9], [1, 0.0]]})
	Moves.ring(k, m, "Loose", 0.06, 0.0, 0.3, 1.6, 0.4, 0.12)
	Moves.ring(k, m, "Away", 0.9, 0.62, 0.6, 2.4, 0.3, 0.1)

# The thief and what it takes

## A person made of nothing but dark: head, arms with long claws, body and legs in x and y, feet at the origin, a metre and a half tall.
static func dark_man(k: Kit, label: String, parent: Node3D, hue: Array, clawed: bool) -> Array:
	var made: Array = [
		Bodies.lump(k, label + "Head", 0.16, Vector3(0.9, 1.1, 0.8), Vector3(0.02, 1.36, 0), hue, parent),
		Marks.limb(k, label + "Trunk", [Vector3(0, 0.55, 0), Vector3(0, 0.85, 0), Vector3(0, 1.18, 0)] as Array[Vector3], 0.12, 0.2, hue, parent)]
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		made.append(Marks.limb(k, "%sLeg%d" % [label, half], [Vector3(side * 0.08, 0.62, 0), Vector3(side * 0.13, 0.3, 0.02), Vector3(side * 0.13, 0, 0)] as Array[Vector3], 0.1, 0.05, hue, parent))
		var hand: Vector3 = Vector3(side * 0.5, 0.42 if clawed else 0.56, 0.08)
		made.append(Marks.limb(k, "%sArm%d" % [label, half], [Vector3(side * 0.18, 1.14, 0), Vector3(side * 0.42, 0.84, 0.02), hand] as Array[Vector3], 0.075, 0.045, hue, parent))
		for claw: int in 4 if clawed else 0:
			var lean: float = (claw - 1.5) * 0.06
			made.append(Marks.limb(k, "%sClaw%d%d" % [label, half, claw], [hand, hand + Vector3(lean + side * 0.03, -0.14, 0.03), hand + Vector3(lean * 1.7 + side * 0.02, -0.3, 0)] as Array[Vector3], 0.03, 0.004, hue, parent))
	return made

## Shadow: two long dark hands have hold of the shadow on the floor. They pull three times, it stretches, the threads at the
## feet part one by one, and it is gone with them.
static func shadow_tear(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.3, 1.6, 0.4)
	var flat: Node3D = Styles.pivot(k, "Flat")
	# Its height runs back along the floor to the thief, and its thickness is almost nothing.
	flat.basis = Basis(Vector3(1.05, 0, 0), Vector3(0, 0, -1), Vector3(0, 0.07, 0))
	var held: Basis = flat.basis
	var parts: Array = dark_man(k, "Own", flat, [Color(0.0, 0.0, 0.01), Color(0.03, 0.03, 0.06), Color(0.16, 0.15, 0.27)], false)
	var floor_at: Vector3 = Vector3(0, 0.05, 0)
	k.curve(flat, "position", [[0, floor_at], [0.86, floor_at, 1.6], [1.15, Vector3(0, 0.55, -2.4)]])
	var long: Array = []
	for step: Array in [[0, 0.75], [0.16, 0.8], [0.27, 1.12], [0.36, 1.02], [0.47, 1.35], [0.56, 1.24], [0.7, 1.7], [0.86, 1.8], [0.94, 1.2], [1.15, 0.9]]:
		long.append([step[0], Vector3(held.x.length(), step[1], 0.07)])
	k.curve(flat, "scale", long)
	Bodies.fades(k, parts, 0.01, 1.0)
	for thread: int in 7:
		var x: float = (thread - 3) * 0.075
		var side: float = -0.13 if thread < 3 else 0.13
		var strand: MeshInstance3D = Styles.cord(k, "Thread%d" % thread, [Vector3(x, 0.32, 0.05), Vector3(x * 0.8 + side * 0.3, 0.18, -0.12), Vector3(side + x * 0.3, 0.05, -0.34)] as Array[Vector3], 0.032, [SHADE[0], SHADE[1], Color(0.5, 0.46, 0.8)], 0.1 + thread * 0.02, 0.1, 0.5 + thread * 0.055, {"energy": 1.0})
		k.curve(strand, "scale", [[0, Vector3.ONE], [0.45, Vector3(1, 1, 1.1)], [0.8, Vector3(0.9, 1, 1.5)]])
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		var hand: Node3D = Styles.pivot(k, "Hand%d" % half)
		var made: Array = [Marks.limb(k, "Fore%d" % half, [Vector3(side * 0.1, 0.62, -1.3), Vector3(side * 0.14, 0.52, -0.6), Vector3(0, 0.1, 0)] as Array[Vector3], 0.05, 0.075, SHADE, hand), Bodies.lump(k, "Palm%d" % half, 0.1, Vector3(1.1, 0.7, 1), Vector3(0, 0.09, 0.02), SHADE, hand)]
		for claw: int in 4:
			var lean: float = (claw - 1.5) * 0.075
			made.append(Marks.limb(k, "Nail%d%d" % [half, claw], [Vector3(lean * 0.7, 0.12, 0.05), Vector3(lean * 1.4, 0.17, 0.2), Vector3(lean * 1.7, 0.03, 0.36)] as Array[Vector3], 0.035, 0.005, SHADE if claw % 2 else [SHADE[0], SHADE[1] * 1.3, SHADE[2]], hand))
		var x: float = side * 0.2
		k.curve(hand, "position", [[0, Vector3(x * 2.0, 0.3, -2.0)], [0.12, Vector3(x, 0.02, -0.95), 0.6], [0.16, Vector3(x, 0.0, -0.95)], [0.27, Vector3(x, 0.05, -1.28)], [0.36, Vector3(x, 0.02, -1.16)], [0.47, Vector3(x, 0.05, -1.55)], [0.56, Vector3(x, 0.02, -1.42)], [0.7, Vector3(x, 0.07, -1.95)], [0.86, Vector3(x, 0.08, -2.05), 1.6], [1.1, Vector3(x, 0.6, -3.1)]])
		Bodies.fades(k, made, 0.05, 0.95)
	Moves.ring(k, m, "Snap", 0.05, 0.86, 0.15, 1.0, 0.35, 0.14)
	k.emit("Rags", 20, 0.86, 0.8, Vector2(0.08, 0.2), k.motes(2, SHADE[1], Color(0.42, 0.38, 0.7), 1.0), {"from": "ring", "radius": 0.25, "inner": 0.05, "offset": Vector3(0, 0.1, 0), "direction": Vector3(0, 0.6, -1), "spread": 40.0, "speed": Vector2(1.0, 2.8), "gravity": Vector3(0, -2, 0), "burst": 0.8, "scale": Marks.FLYING})
	# What it leaves them: grey, and thin at the edge.
	for band: int in 2:
		Styles.cord(k, "Drained%d" % band, Marks.round_body(0.1, 1.4, 0.5, 1.2, band * PI, 40), 0.045, SHADE, 0.88 + band * 0.06, 0.3, 1.3, {"energy": 1.0})

## Shadow spawn: the dark on the floor has a shape. It sits up, gets its feet under it, and stands, and the floor lets go of it last.
static func shadow_rise(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.2, 1.6, 0.4)
	k.mark("Hole", 0.85, Color(0.01, 0.01, 0.03), m["light"][1], 0.25, [[0, 0.0], [0.1, 0.95], [0.9, 0.9], [1.5, 0.0]], [[0, 0.0], [0.15, 0.5], [0.9, 0.0]], {"cover": 0.95, "grain": 0.8, "radial": 0.7})
	var man: Node3D = Bodies.plane(k, "Man", Marks.FRONT * 0.3 + Vector3.UP * 0.05)
	var up: Basis = man.basis
	var down: Basis = Basis(up.x, Marks.FRONT, Vector3.DOWN).orthonormalized()
	var parts: Array = dark_man(k, "Man", man, SHADE, true)
	for eye: int in 2:
		parts.append(Bodies.lump(k, "Eye%d" % eye, 0.03, Vector3(1.4, 0.7, 1), Vector3(0.02 + (eye - 0.5) * 0.13, 1.38, 0.13), [Color(0.5, 0.5, 0.8), Color(0.85, 0.86, 1), Color(1, 1, 1)], man, 1.5))
	k.curve(man, "quaternion", [[0, down.get_rotation_quaternion()], [0.28, down.get_rotation_quaternion(), 0.7], [0.62, up.get_rotation_quaternion()], [0.7, up.get_rotation_quaternion()]])
	k.curve(man, "scale", [[0, Vector3(0.2, 0.2, 0.1)], [0.22, Vector3(1.1, 1.0, 0.12), 0.5], [0.32, Vector3(1.1, 0.95, 0.3)], [0.62, Vector3(0.7, 0.98, 0.82)], [0.76, Vector3(0.88, 0.77, 0.82)], [0.88, Vector3.ONE * 0.82], [1.3, Vector3(0.82, 0.84, 0.82)]])
	for node: MeshInstance3D in parts:
		k.param(node, "dissolve", [[0, 1.05], [0.02, 1.05], [0.16, 0.0], [1.2, 0.0], [1.5, 1.05]])
	for strand: int in 9:
		var angle: float = strand * TAU / 9.0
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var tar: MeshInstance3D = Styles.cord(k, "Tar%d" % strand, [way * 0.6 + Vector3.UP * 0.03, way * 0.3 + Vector3.UP * 0.22, way * 0.1 + Vector3.UP * (0.6 + strand % 3 * 0.14)] as Array[Vector3], 0.05, SHADE, 0.3 + strand % 3 * 0.05, 0.16, 0.66 + strand % 4 * 0.06, {"energy": 0.9})
		k.curve(tar, "scale", [[0, Vector3(1, 0.4, 1)], [0.62, Vector3.ONE], [0.9, Vector3(1.1, 0.25, 1.1)]])
	for wave: int in 2:
		Moves.ring(k, m, "Lap%d" % wave, 0.05, 0.1 + wave * 0.5, 0.2, 1.2, 0.5, 0.1)
	k.emit("Smoke", 14, 0.25, 1.0, Vector2(0.25, 0.5), Breaths.smoke(k, SHADE[0], Color(0.24, 0.22, 0.4), 0.6), {"from": "ring", "radius": 0.5, "inner": 0.2, "offset": Vector3(0, 0.08, 0), "direction": Vector3.UP, "spread": 12.0, "speed": Vector2(0.3, 1.0), "burst": 0.3, "scale": [[0, 0.3], [0.5, 1.0], [1, 0.2]]})

# Air

## Living whirlwind: struck, it stops being one thing. The coils spring open, the face in the dust goes long and thin, what it
## carried falls down, and a few small eddies run off over the floor to wait.
static func wind_apart(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.8, 1.4, 0.6)
	var pale: Array = [Color(0.2, 0.36, 0.38), Color(0.5, 0.7, 0.7), Color(0.9, 1.0, 0.98)]
	var random: RandomNumberGenerator = Styles.dice(look, 51)
	for coil: int in 7:
		var high: float = 0.15 + coil * 0.24
		var wide: float = 0.22 + coil * 0.09
		var points: Array[Vector3] = []
		for step: int in 34:
			var angle: float = coil * 1.1 + step / 33.0 * TAU * 0.92
			points.append(Vector3(cos(angle), 0, sin(angle)) * wide + Vector3.UP * (step / 33.0 * 0.12))
		var hoop: MeshInstance3D = k.add("Coil%d" % coil, Shapes.tube(points, 0.09 - coil % 3 * 0.02, 6, true), k.shader("strand", Shapes.colours(pale if coil % 3 == 1 else m["solid"]).merged({"thick": 0.07, "energy": 1.1, "head": 1.2})))
		var at: float = 0.1 + (6 - coil) * 0.03
		k.curve(hoop, "position", [[0, Vector3.UP * high], [at, Vector3.UP * high, 0.6], [at + 0.45, Vector3(random.randf_range(-0.4, 0.4), high + random.randf_range(-0.1, 0.45), random.randf_range(-0.4, 0.4))]])
		k.curve(hoop, "scale", [[0, Vector3.ONE], [at - 0.05, Vector3(0.82, 1, 0.82)], [at + 0.45, Vector3(3.6 - coil * 0.16, 1.4, 3.6 - coil * 0.16), 0.6]])
		k.curve(hoop, "rotation", [[0, Vector3.ZERO], [at, Vector3(0, at * 16.0, 0)], [at + 0.5, Vector3(random.randf_range(-0.35, 0.35), at * 16.0 + 3.0, random.randf_range(-0.35, 0.35))]])
		k.param(hoop, "dissolve", [[0, 0.0], [at + 0.2, 0.0], [at + 0.5, 1.05]])
	var face: MeshInstance3D = Moves.picture(k, m, "Howl", FACE, 0.9, [[0, Vector3(0, 1.3, 0)], [0.12, Vector3(0, 1.3, 0)], [0.6, Vector3(0, 1.7, 0)]], [[0, 0.8], [0.15, 0.9], [0.6, 0.0]], {"recolour": 1.0, "energy": 1.0, "camera_pull": 1.0})
	k.curve(face, "scale", [[0, Vector3.ONE], [0.12, Vector3(0.9, 1.1, 1)], [0.6, Vector3(1.9, 0.7, 1)]])
	Forms.puffs(k, m, "Dust", 26, 0.1, 0.85, Vector2(0.4, 0.9), {"from": "ring", "radius": 0.4, "inner": 0.1, "offset": Vector3(0, 0.25, 0), "direction": Vector3.UP, "spread": 30.0, "speed": Vector2(0.4, 1.8), "radial": Vector2(2.0, 4.5), "radial_curve": [[0, 1.0], [0.5, 0.2], [1, 0.0]], "damping": Vector2(1, 3), "burst": 0.85}, 0.45)
	for chunk: int in 9:
		var wood: bool = chunk % 3 == 0
		var bit: MeshInstance3D = k.crystal("Bit%d" % chunk, 0.4 if wood else 0.17, 0.08 if wood else 0.14, 640 + chunk, Marks.skin(WOOD if wood else Shapes.material("rock")["solid"], 1.0), 5, true)
		var angle: float = chunk * 2.4
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var from: Vector3 = out * 0.4 + Vector3.UP * (0.6 + chunk % 4 * 0.3)
		var rest: Vector3 = out * (0.8 + chunk % 3 * 0.3) + Vector3.UP * 0.07
		k.curve(bit, "position", [[0, from], [0.12, from, 0.8], [0.3, from.lerp(rest, 0.5) + Vector3.UP * 0.3], [0.52, rest, 1.9], [0.6, rest + Vector3.UP * 0.12], [0.67, rest]])
		k.curve(bit, "rotation", [[0, Vector3.ZERO], [0.67, Vector3(7, chunk, 5)]])
		k.param(bit, "dissolve", [[0, 0.0], [1.0, 0.0], [1.3, 1.05]])
	Moves.ring(k, m, "Gone", 0.07, 0.12, 0.3, 2.0, 0.45, 0.14)
	for eddy: int in 4:
		var angle: float = eddy * TAU / 4.0 + 0.5
		var node: Node3D = Styles.pivot(k, "Eddy%d" % eddy)
		var points: Array[Vector3] = []
		for step: int in 40:
			var t: float = step / 39.0
			points.append(Vector3(cos(t * 20.0), 0, sin(t * 20.0)) * (0.04 + t * 0.17) + Vector3.UP * t * 0.5)
		Styles.cord(k, "Whirl%d" % eddy, points, 0.035, pale if eddy % 2 else m["solid"], 0.4, 0.25, 1.25, {"energy": 1.2}, node)
		var path: Array = [[0, Vector3.ZERO]]
		for step: int in 7:
			var t: float = step / 6.0
			path.append([0.35 + t * 1.2, Vector3(cos(angle + t * 1.1), 0, sin(angle + t * 1.1)) * (0.5 + t * 1.3)])
		k.curve(node, "position", path)
		k.curve(node, "rotation", [[0.35, Vector3.ZERO], [1.6, Vector3(0, -16.0, 0)]])

# Fey

## Draxie: it laughs and blows the scales off its own butterfly wings. Four colours go out together, and nobody knows yet
## which one they breathed in.
static func wing_dust(k: Kit, _m: Dictionary, look: Dictionary) -> void:
	var half: float = look["area"]
	var mouth: Vector3 = Vector3(0, 0.85, -half + 0.15)
	var dyes: Array = [PINK, DREAM, JOY, LOST]
	k.pool("FloorLight", half * 1.2, PINK[1], JOY[1], 0.7, [[0, 0.0], [0.12, 1.0], [0.9, 0.6], [1.6, 0.0]])
	for stream: int in 8:
		var hue: Array = dyes[stream % 4]
		var side: float = (stream - 3.5) / 3.5
		var points: Array[Vector3] = []
		for step: int in 34:
			var t: float = step / 33.0
			var here: Vector3 = Breaths.inside(half, 0.06 + t * 0.94, side * 0.86)
			points.append(mouth.lerp(here + Vector3.UP * 0.7, minf(1.0, t * 4.0)) + Vector3(sin(t * 10.0 + stream * 1.7) * 0.16 * t, cos(t * 8.0 + stream) * 0.24 * t, 0))
		Styles.cord(k, "Stream%d" % stream, points, 0.07 - stream % 2 * 0.02, hue, 0.02 + stream % 4 * 0.05, 0.42, 0.62 + stream % 4 * 0.05, {"energy": 1.35})
		var tip: Vector3 = Breaths.inside(half, 0.5, side * 0.8)
		Forms.puffs(k, {"light": hue, "solid": hue, "matter": "mist"}, "Haze%d" % stream, 7, 0.1 + stream % 4 * 0.05, 1.2, Vector2(0.4, 0.85), {"radius": 0.35, "offset": tip + Vector3.UP * 0.55, "direction": Vector3(side * 0.4, 0.15, 1), "spread": 30.0, "speed": Vector2(0.4, 1.3), "damping": Vector2(1, 2), "burst": 0.6}, 0.35)
	for dye: int in 4:
		k.emit("Blown%d" % dye, 26, 0.03 + dye * 0.04, 1.0, Vector2(0.07, 0.17), k.motes(1, dyes[dye][1], dyes[dye][2], 2.0, 0.4), {"radius": 0.12, "offset": mouth, "direction": Vector3(0, 0.03, 1), "spread": 28.0, "speed": Vector2(2.6, 6.4), "damping": Vector2(4, 7), "gravity": Vector3(0, -0.5, 0), "turbulence": 0.8, "burst": 0.35, "scale": [[0, 0.5], [0.2, 1.0], [0.85, 0.9], [1, 0.0]]})
		k.emit("Settle%d" % dye, 14, 0.45 + dye * 0.08, 1.2, Vector2(0.06, 0.14), k.motes(1, dyes[dye][1], dyes[dye][2], 1.9, 0.6), {"radius": half * 0.62, "flatness": 0.2, "offset": Vector3(0, 0.9, half * 0.2), "direction": Vector3.DOWN, "spread": 30.0, "speed": Vector2(0.2, 0.7), "turbulence": 0.6, "burst": 0.2, "scale": Marks.FLYING})
	# The scales themselves: small bright flakes off the wing edge, turning over as they go.
	for flake: int in 18:
		var hue: Array = [[Color(0.45, 0.1, 0.12), Color(0.9, 0.36, 0.4), Color(1, 0.8, 0.7)], JOY, Swarms.ENAMEL][flake % 3]
		var piece: MeshInstance3D = k.add("Flake%d" % flake, Styles.blade(0.2 + flake % 3 * 0.05, 0.14, 0.5, 0.6), k.shader("crystal", Marks.skin(hue, 1.15)))
		var goal: Vector3 = Breaths.inside(half, 0.35 + (flake * 5 % 18) / 18.0 * 0.6, sin(flake * 2.4) * 0.9)
		var at: float = 0.02 + flake * 0.012
		var path: Array = [[0, mouth], [at, mouth, 0.5], [at + 0.35, goal + Vector3.UP * (0.8 + flake % 3 * 0.25)]]
		var turns: Array = [[at, Vector3(flake, 0, 0)]]
		for step: int in 5:
			var t: float = (step + 1) / 5.0
			path.append([at + 0.35 + t * 0.95, goal + Vector3(sin(t * 9.0 + flake) * 0.16, (0.8 + flake % 3 * 0.25) * (1.0 - t) + 0.04, cos(t * 7.0 + flake) * 0.12)])
			turns.append([at + 0.35 + t * 0.95, Vector3(flake + sin(t * 9.0) * 1.2, t * 4.0, cos(t * 9.0))])
		k.curve(piece, "position", path)
		k.curve(piece, "rotation", turns)
		Bodies.fades(k, [piece], maxf(0.012, at + 0.02), 1.3)
	for fly: int in 4:
		var side: float = [-0.8, 0.7, -0.25, 0.4][fly]
		var path: Array = [[0, mouth]]
		var flap: Array = []
		for step: int in 10:
			var t: float = step / 9.0
			path.append([0.12 + t * 1.3, mouth.lerp(Breaths.inside(half, 1.05, side), t) + Vector3.UP * (0.25 + t * 0.5 + sin(t * 12.0 + fly) * 0.15)])
			flap.append([0.12 + t * 1.3, Vector3(0.4 if step % 2 else 1.05, 1, 1)])
		k.curve(Moves.picture(k, {"solid": dyes[fly]}, "Wing%d" % fly, BUTTERFLY, 0.46, path, [[0, 0.0], [0.12, 0.0], [0.22, 1.0], [1.2, 0.9], [1.5, 0.0]], {"recolour": 1.0, "energy": 1.4}), "scale", flap)

## A blossom lying open, five petals round a gold middle.
static func blossom(k: Kit, label: String, size: float, hue: Array) -> Node3D:
	var node: Node3D = Styles.pivot(k, label)
	for petal: int in 5:
		var leaf: MeshInstance3D = k.add("%sPetal%d" % [label, petal], Styles.blade(size, size * 0.72, 0.5, 0.62), k.shader("crystal", Marks.skin(hue, 1.0 + petal % 2 * 0.12)), node)
		leaf.rotation = Vector3(1.0, petal * TAU / 5.0, 0)
	Bodies.lump(k, label + "Middle", size * 0.24, Vector3(1, 0.6, 1), Vector3(0, size * 0.12, 0), JOY, node, 1.1)
	return node

## Satyr: seven reeds bound with vine, each blown in turn, and his own hoofs keep time in a ring round him. mood: what he plays.
## sleep comes in low blue folds with eyes that close, charm in blossoms, and fear in red, with horned things standing up in it.
static func pan_pipes(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	var mood: String = look.get("mood", "charm")
	var reach: float = minf(area * 0.62, 7.5)
	Shapes.floor_light(k, m, 3.6, 2.2, 0.8)
	var pipes: Node3D = Bodies.plane(k, "Pipes", Vector3(0, 2.05, 0))
	var parts: Array = []
	for reed: int in 7:
		var long: float = 0.62 - reed * 0.055
		var x: float = (reed - 3) * 0.115
		parts.append(k.add("Reed%d" % reed, Shapes.tube([Vector3(x, 0.24, 0), Vector3(x, 0.24 - long, 0)] as Array[Vector3], 0.055, 7), k.shader("crystal", Marks.skin(REED, 0.92 + reed % 2 * 0.14)), pipes))
		parts.append(Bodies.lump(k, "Mouth%d" % reed, 0.036, Vector3(1, 0.5, 1), Vector3(x, 0.25, 0.02), Bodies.BLACK, pipes))
	for tie: int in 2:
		parts.append(Marks.limb(k, "Tie%d" % tie, [Vector3(-0.42, 0.08 - tie * 0.13, 0.05), Vector3(0, 0.06 - tie * 0.13, 0.075), Vector3(0.42, 0.08 - tie * 0.13, 0.05)] as Array[Vector3], 0.03, 0.03, Gusts.LEAF, pipes))
	Bodies.fades(k, parts, 0.04, 1.75)
	var sway: Array = []
	for step: int in 9:
		sway.append([step * 0.23, pipes.basis.get_euler() + Vector3(0, 0, 0.12 if step % 2 else -0.12)])
	k.curve(pipes, "rotation", sway)
	k.curve(pipes, "scale", [[0, Vector3.ONE * 0.4], [0.1, Vector3.ONE * 1.12], [0.16, Vector3.ONE]])
	var jag: float = 1.0 if mood == "fear" else 0.0
	var song: Node3D = Styles.pivot(k, "Song")
	k.curve(song, "rotation", [[0, Vector3.ZERO], [2.4, Vector3(0, -1.0 if mood == "fear" else 1.1, 0)]])
	for reed: int in 7:
		var at: float = 0.1 + reed * 0.09
		var points: Array[Vector3] = []
		for step: int in 52:
			var t: float = step / 51.0
			var turn: float = reed * TAU / 7.0 + t * (1.7 if mood == "fear" else 2.4)
			var lift: float = 1.5 - t * (1.2 if mood == "sleep" else 0.75) + sin(t * 12.0 + reed) * 0.2 * t
			if jag > 0.0:
				lift += (0.22 if step % 4 < 2 else -0.22) * t
			points.append(Vector3(cos(turn), 0, sin(turn)) * lerpf(0.35, reach, t) + Vector3.UP * maxf(0.12, lift))
		Styles.cord(k, "Air%d" % reed, points, 0.085 - reed * 0.007, m["solid"] if reed % 2 else m["light"], at, 0.75, 1.35 + reed * 0.05, {"energy": 1.25}, song)
		var up: Vector3 = Vector3(0, 2.05, 0) + Moves.RIGHT * (reed - 3) * 0.115 + Marks.HIGH * 0.3
		var note: MeshInstance3D = Moves.picture(k, m, "Note%d" % reed, NOTE, 0.44, [[0, up], [at, up, 0.7], [at + 0.7, up + Moves.RIGHT * (reed - 3) * 0.32 + Vector3.UP * (0.7 + reed % 2 * 0.25)], [at + 1.1, up + Moves.RIGHT * (reed - 3) * 0.42 + Vector3.UP * (0.8 + reed % 2 * 0.25)]], [[0, 0.0], [at, 0.0], [at + 0.06, 1.0], [at + 0.8, 0.9], [at + 1.1, 0.0]], {"recolour": 1.0, "energy": 1.3, "camera_pull": 0.4})
		k.curve(note, "scale", [[at, Vector3.ONE * 0.4], [at + 0.1, Vector3.ONE * 1.2], [at + 0.2, Vector3.ONE]])
	for step: int in 12:
		var angle: float = step * TAU / 12.0
		var spot: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (1.05 + (0.16 if step % 2 else 0.0))
		var at: float = 0.12 + step * 0.12
		var print_at: Node3D = Styles.pivot(k, "Beat%d" % step)
		print_at.position = spot
		print_at.rotation.y = -angle
		Gusts.hoof(k, "Hoof%d" % step, Vector3.ZERO, at, m["light"])
		k.hang(k.root.get_node("Hoof%d" % step), print_at)
		Moves.ring(k, m, "Clop%d" % step, 0.05, at, 0.08, 0.4, 0.22, 0.12)
		(k.root.get_node("Clop%d" % step) as Node3D).position += spot
	for wave: int in 2:
		Moves.ring(k, m, "Far%d" % wave, 0.06, 0.15 + wave * 0.45, 0.5, area, 1.2, 0.07)
	var places: Array[Vector3] = Gusts.spread(14 if mood != "fear" else 9, reach, 1.8)
	for index: int in places.size():
		var spot: Vector3 = places[index]
		var at: float = 0.25 + spot.length() * 0.09
		match mood:
			"charm":
				var bloom: Node3D = blossom(k, "Bloom%d" % index, 0.34 + index % 3 * 0.08, PINK if index % 3 else [Color(0.5, 0.4, 0.42), Color(0.96, 0.86, 0.88), Color.WHITE])
				var bed: Node3D = Styles.pivot(k, "Bed%d" % index)
				bed.position = spot + Vector3.UP * 0.05
				k.hang(bloom, bed)
				Gusts.pop(k, bloom, at, 1.8)
			"sleep":
				# An eyelid with its lashes, coming down.
				var lid: Node3D = Bodies.plane(k, "Lid%d" % index, spot + Vector3.UP * 0.55)
				var arc: Array[Vector3] = []
				for step: int in 13:
					var t: float = step / 12.0
					arc.append(Vector3(lerpf(-0.26, 0.26, t), -sin(t * PI) * 0.13, 0))
				Styles.cord(k, "Line%d" % index, arc, 0.04, m["light"], at + 0.12, 0.05, 1.7, {"energy": 1.4}, lid)
				for lash: int in 4:
					var root: Vector3 = arc[2 + lash * 8 / 3]
					Styles.cord(k, "Lash%d_%d" % [index, lash], [root, root + Vector3((lash - 1.5) * 0.02, -0.05, 0), root + Vector3((lash - 1.5) * 0.05, -0.11, 0)] as Array[Vector3], 0.024, m["light"], at + 0.18, 0.04, 1.7, {"energy": 1.3}, lid)
				k.curve(lid, "scale", [[0, Vector3(1.8, -1.6, 1)], [at + 0.16, Vector3(1.8, -1.6, 1)], [at + 0.6, Vector3(1.8, 1.8, 1)], [1.9, Vector3(1.9, 1.6, 1)]])
				k.curve(lid, "position", [[0, spot + Vector3.UP * 0.6], [2.0, spot + Vector3.UP * 0.35]])
				Forms.puffs(k, m, "Drift%d" % index, 3, at, 1.3, Vector2(0.3, 0.6), {"radius": 0.4, "offset": spot + Vector3.UP * 0.12, "spread": 60.0, "speed": Vector2(0.1, 0.4), "burst": 0.5}, 0.2)
			_:
				var head: Node3D = Bodies.plane(k, "Horned%d" % index, spot)
				var dark: Array = [Color(0.05, 0.0, 0.02), Color(0.2, 0.04, 0.06), Color(0.5, 0.14, 0.12)]
				var bits: Array = [Bodies.lump(k, "Brow%d" % index, 0.22, Vector3(0.85, 1.25, 0.6), Vector3.ZERO, dark, head), Marks.limb(k, "Shoulder%d" % index, [Vector3(0, -0.1, 0), Vector3(0, -0.5, 0), Vector3(0, -0.95, 0)] as Array[Vector3], 0.16, 0.36, dark, head)]
				for half: int in 2:
					var side: float = half * 2.0 - 1.0
					bits.append(Marks.limb(k, "Horn%d_%d" % [index, half], [Vector3(side * 0.12, 0.16, 0), Vector3(side * 0.34, 0.3, 0), Vector3(side * 0.42, 0.58, 0), Vector3(side * 0.26, 0.76, 0.03)] as Array[Vector3], 0.075, 0.008, dark, head))
					bits.append(Bodies.lump(k, "Look%d_%d" % [index, half], 0.04, Vector3(1.4, 0.7, 1), Vector3(side * 0.08, 0.02, 0.14), [Color(0.6, 0.08, 0.02), Color(1, 0.3, 0.08), Color(1, 0.9, 0.5)], head, 1.6))
				k.curve(head, "position", [[0, spot - Vector3.UP * 0.9], [at, spot - Vector3.UP * 0.9, 0.5], [at + 0.25, spot + Vector3.UP * 0.95], [at + 0.7, spot + Vector3.UP * 1.05], [at + 1.0, spot - Vector3.UP * 0.6, 1.6]])
				Bodies.fades(k, bits, at + 0.02, at + 0.75)

# The devourer

## Cacodaemon seen from in front: a round head that is nearly all mouth. {"node", "upper", "lower", "throat", "parts"}.
## The lips and teeth hang on upper and lower, which move together to bite.
static func caco_head(k: Kit, label: String, place: Vector3, size: float) -> Dictionary:
	var node: Node3D = Bodies.plane(k, label, place)
	node.scale = Vector3.ONE * size
	var made: Array = [Bodies.lump(k, label + "Skull", 0.56, Vector3(1, 0.94, 0.8), Vector3(0, 0, -0.12), CACO, node)]
	var throat: MeshInstance3D = Bodies.lump(k, label + "Throat", 0.4, Vector3(1.02, 0.85, 0.35), Vector3(0, -0.08, 0.26), [Color(0.06, 0.0, 0.02), Color(0.2, 0.02, 0.06), Color(0.4, 0.06, 0.12)], node)
	made.append(throat)
	var jaws: Array = []
	for half: int in 2:
		var up: float = 1.0 if half == 0 else -1.0
		var jaw: Node3D = Bodies.joint(label + ("Upper" if half == 0 else "Lower"), node, Vector3(0, -0.08, 0.32))
		var lip: Array[Vector3] = []
		for step: int in 11:
			var angle: float = lerpf(PI - 0.05, 0.05, step / 10.0)
			lip.append(Vector3(cos(angle) * 0.44, up * sin(angle) * 0.35, 0.04 * sin(angle)))
		made.append(k.add("%sLip%d" % [label, half], Shapes.tube(lip, 0.065, 6), k.shader("crystal", Marks.skin(CACO, 1.12)), jaw))
		for tooth: int in 7:
			var t: float = (tooth + 0.5) / 7.0
			var angle: float = lerpf(PI - 0.35, 0.35, t)
			var root: Vector3 = Vector3(cos(angle) * 0.4, up * sin(angle) * 0.31, 0.07)
			var long: float = 0.2 if tooth % 2 else 0.14
			made.append(Marks.limb(k, "%sTooth%d%d" % [label, half, tooth], [root, root + Vector3(0, -up * long * 0.6, 0.03), root + Vector3(0, -up * long, 0.01)] as Array[Vector3], 0.05, 0.004, Swarms.ENAMEL, jaw))
		jaws.append(jaw)
	for eye: int in 2:
		var x: float = eye * 0.36 - 0.18
		made.append(Bodies.lump(k, "%sEye%d" % [label, eye], 0.085, Vector3(1.2, 0.85, 0.7), Vector3(x, 0.36, 0.3), YOLK, node, 1.15))
		made.append(Bodies.lump(k, "%sSlit%d" % [label, eye], 0.035, Vector3(0.6, 1.5, 0.8), Vector3(x, 0.36, 0.36), Bodies.BLACK, node))
		var side: float = eye * 2.0 - 1.0
		for ray: int in 3:
			made.append(Marks.limb(k, "%sFin%d%d" % [label, eye, ray], [Vector3(side * 0.5, 0.02 - ray * 0.07, -0.1), Vector3(side * 0.72, 0.16 - ray * 0.15, -0.12), Vector3(side * 0.86, 0.2 - ray * 0.22, -0.14)] as Array[Vector3], 0.07, 0.012, CACO, node))
	for spine: int in 5:
		var angle: float = lerpf(PI * 0.78, PI * 0.22, spine / 4.0)
		var out: Vector3 = Vector3(cos(angle), sin(angle), 0)
		made.append(Marks.limb(k, "%sSpine%d" % [label, spine], [out * 0.5 + Vector3(0, 0, -0.1), out * 0.7 + Vector3(0, 0, -0.12)] as Array[Vector3], 0.05, 0.005, Bodies.CREAM, node))
	return {"node": node, "upper": jaws[0], "lower": jaws[1], "throat": throat, "parts": made}

## The mouth over time: open wide is 1, shut is 0. keys: [time, how open].
static func caco_bite(k: Kit, head: Dictionary, keys: Array) -> void:
	var upper: Array = []
	var lower: Array = []
	var throat: Array = []
	for key: Array in keys:
		var shut: float = 1.0 - float(key[1])
		upper.append([key[0], Vector3(0, -0.08 - shut * 0.24, 0.32)])
		lower.append([key[0], Vector3(0, -0.08 + shut * 0.2, 0.32)])
		throat.append([key[0], Vector3(1.02, 0.85 - shut * 0.7, 0.35)])
	k.curve(head["upper"], "position", upper)
	k.curve(head["lower"], "position", lower)
	k.curve(head["throat"], "scale", throat)

## Cacodaemon: the soul has only just left the body. It is hauled up and back by the breath of that mouth, thin as thread, with its
## face still on it. The mouth shuts, and something as big as a fist lights up behind the teeth.
static func soul_gulp(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.3, 1.9, 0.7)
	var maw: Vector3 = Vector3(0, 1.5, -1.0)
	var head: Dictionary = caco_head(k, "Head", maw, 0.95)
	Bodies.fades(k, head["parts"], 0.06, 1.45)
	caco_bite(k, head, [[0, 0.3], [0.2, 1.0], [0.86, 1.0], [0.95, 0.0], [1.06, 0.3], [1.14, 0.0], [1.6, 0.05]])
	k.curve(head["node"], "scale", [[0, Vector3.ONE * 0.5], [0.16, Vector3.ONE * 1.02], [0.9, Vector3.ONE * 0.95], [0.97, Vector3(1.12, 0.84, 0.95)], [1.06, Vector3(0.9, 1.02, 0.95)], [1.16, Vector3(1.1, 1.0, 1.0)], [1.4, Vector3.ONE * 0.95]])
	for wisp: int in 6:
		var points: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			var turn: float = wisp * TAU / 6.0 + t * 6.0
			points.append(Vector3(0, 0.12, 0).lerp(maw + Marks.TOWARD * 0.4, pow(t, 1.25)) + Vector3.UP * sin(t * PI) * 0.35 + (Vector3(cos(turn), 0, sin(turn)) * 0.34) * sin(minf(1.0, t * 1.2) * PI))
		Styles.cord(k, "Wisp%d" % wisp, points, 0.05, m["light"], 0.1 + wisp * 0.06, 0.42, 0.66 + wisp * 0.03, {"energy": 1.5})
	var soul: MeshInstance3D = Moves.picture(k, m, "Soul", FACE, 0.75, [[0, Vector3(0, 0.3, 0)], [0.2, Vector3(0, 0.75, 0), 0.7], [0.5, Vector3(0, 1.05, -0.12), 1.8], [0.9, maw + Marks.TOWARD * 0.45]], [[0, 0.0], [0.12, 1.0], [0.8, 1.0], [0.92, 0.0]], {"recolour": 1.0, "energy": 1.5, "camera_pull": 0.4})
	k.curve(soul, "scale", [[0, Vector3(0.7, 0.7, 1)], [0.25, Vector3.ONE], [0.55, Vector3(0.85, 1.4, 1)], [0.9, Vector3(0.3, 0.9, 1)]])
	Marks.star(k, Shapes.material("bone"), "Snap", 1.1, maw + Marks.TOWARD * 0.6, 0.95, 7.0)
	var gem: MeshInstance3D = k.crystal("Gem", 0.24, 0.13, 77, {"dark": m["light"][0], "mid": m["light"][1], "bright": Color.WHITE, "vein": 0.0, "rim": 0.3}, 6)
	k.curve(gem, "position", [[0, maw + Marks.TOWARD * 0.62 - Marks.HIGH * 0.2], [2.0, maw + Marks.TOWARD * 0.62 - Marks.HIGH * 0.24]])
	k.curve(gem, "scale", [[0, Styles.HIDDEN], [1.12, Styles.HIDDEN], [1.22, Vector3.ONE * 1.4], [1.3, Vector3.ONE], [1.5, Vector3.ONE], [1.65, Styles.HIDDEN]])
	k.halo("Lit", 0.5, 0.0, m["light"][1], m["light"][2], 1.8, [[0, 0.0], [1.12, 0.0], [1.22, 1.3], [1.5, 0.8], [1.7, 0.0]], 2.0, 0.5, 0.7).position = maw + Marks.TOWARD * 0.6 - Marks.HIGH * 0.2
	Forms.puffs(k, m, "Leaves", 10, 0.05, 0.8, Vector2(0.25, 0.5), {"radius": 0.25, "offset": Vector3(0, 0.15, 0), "direction": Vector3.UP, "spread": 25.0, "speed": Vector2(0.4, 1.2), "burst": 0.6}, 0.4)
