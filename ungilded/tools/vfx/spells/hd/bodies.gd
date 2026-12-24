extends RefCounted
## Whole parts of one monster, drawn in the plane the viewer sees: an eagle's wings, a griffon's head, a lobster claw.
## Inside plane() x is right, y is up and z comes toward the viewer. abilities.txt and extras.txt pair them up.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Packs = preload("res://tools/vfx/spells/hd/packs.gd")
const RIGHT: Vector3 = Moves.RIGHT
const FRONT: Vector3 = Marks.FRONT
const HIGH: Vector3 = Marks.HIGH
const TOWARD: Vector3 = Marks.TOWARD
const BLOOD: String = "blood"
const GOLD: Array = [Color(0.34, 0.18, 0.03), Color(0.78, 0.52, 0.12), Color(0.98, 0.82, 0.38)]
const BLACK: Array = [Color(0.03, 0.02, 0.02), Color(0.14, 0.11, 0.1), Color(0.5, 0.46, 0.42)]
const CREAM: Array = [Color(0.5, 0.42, 0.32), Color(0.92, 0.85, 0.68), Color(1, 0.98, 0.9)]

# Pieces

static func plane(k: Kit, label: String, place: Vector3) -> Node3D:
	var node: Node3D = Styles.pivot(k, label)
	node.basis = Basis(RIGHT, HIGH, TOWARD).orthonormalized()
	node.position = place
	return node

static func joint(label: String, parent: Node3D, place: Vector3) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = label
	node.position = place
	parent.add_child(node)
	return node

static func lump(k: Kit, label: String, radius: float, size: Vector3, place: Vector3, hue: Array, parent: Node3D, tone: float = 1.0) -> MeshInstance3D:
	var node: MeshInstance3D = k.add(label, Packs.ball(radius), k.shader("crystal", Marks.skin(hue, tone)), parent)
	node.scale = size
	node.position = place
	return node

static func fades(k: Kit, nodes: Array, at: float, gone: float) -> void:
	for node: MeshInstance3D in nodes:
		k.param(node, "dissolve", [[0, 1.05], [maxf(0.001, at - 0.05), 1.05], [maxf(0.002, at), 0.0], [gone, 0.0], [gone + 0.22, 1.05]])

## A bird's foot: three toes with black nails, and a thumb behind. aim is where it reaches, across is how the toes spread.
static func talon(k: Kit, label: String, parent: Node3D, aim: Vector3, across: Vector3, size: float) -> Array:
	var made: Array = []
	for toe: int in 4:
		var spread: float = (toe - 1.0) * 0.24 * size if toe < 3 else 0.0
		var reach: float = (0.62 if toe < 3 else 0.34) * size
		var lift: Vector3 = Vector3(0, 0, 0.18 if toe < 3 else -0.05) * size
		var knuckle: Vector3 = aim * 0.2 * size + across * spread * 1.3 + lift
		var end: Vector3 = aim * reach + across * spread
		made.append(Marks.limb(k, "%sToe%d" % [label, toe], [Vector3.ZERO, knuckle, knuckle.lerp(end, 0.6) + across * spread * 0.3, end] as Array[Vector3], 0.062 * size, 0.042 * size, GOLD, parent))
		made.append(Marks.limb(k, "%sNail%d" % [label, toe], [end, end + aim * 0.1 * size - across * spread * 0.2, end + aim * 0.2 * size - across * spread * 0.7] as Array[Vector3], 0.055 * size, 0.006, BLACK, parent))
	made.append(Marks.limb(k, label + "Shin", [-aim * 0.42 * size, Vector3.ZERO] as Array[Vector3], 0.055 * size, 0.075 * size, GOLD, parent))
	return made

## Half of a breastplate: a scooped neck, an arm hole, a waist, and a ragged edge where it is torn down the middle.
static func half_plate(side: float) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Height, where the torn edge is, where the outer edge is.
	var rows: Array[Vector3] = [Vector3(0.33, 0.13, 0.22), Vector3(0.22, 0.07, 0.21), Vector3(0.16, 0.0, 0.23), Vector3(0.06, 0.03, 0.31), Vector3(-0.04, -0.02, 0.32), Vector3(-0.14, 0.03, 0.29), Vector3(-0.25, -0.01, 0.24), Vector3(-0.4, 0.02, 0.29)]
	var points: Array = []
	for row: Vector3 in rows:
		var line: Array[Vector3] = []
		for step: int in 5:
			var x: float = lerpf(row.y, row.z, step / 4.0)
			line.append(Vector3(side * x, row.x, 0.17 * sqrt(maxf(0.0, 1.0 - pow(x / 0.36, 2.0))) * (1.0 - absf(row.x + 0.02) * 0.5)))
		points.append(line)
	for row: int in rows.size() - 1:
		for step: int in 4:
			for face: Array in [[[0, 0], [1, 0], [1, 1]], [[0, 0], [1, 1], [0, 1]], [[0, 0], [1, 1], [1, 0]], [[0, 0], [0, 1], [1, 1]]]:
				var corners: Array = face.map(func(corner: Array) -> Vector3: return points[row + corner[0]][step + corner[1]])
				var out: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
				for corner: Vector3 in corners:
					surface.set_normal(out if out.z > 0.0 else -out)
					surface.set_uv(Vector2(step / 4.0, float(row) / rows.size()))
					surface.add_vertex(corner)
	return surface.commit()

# The three with a beak

## Alce: a cat's back half on an eagle's front, and no wings. One gold foot hooks on from the side and holds, and the furred hind
## feet kick the belly as a cat kicks what it has caught.
static func alce_kick(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.1, 0.5)
	var hold: Node3D = plane(k, "Hold", Packs.chest(-0.42, 0.36))
	var foot: Array = talon(k, "Front", hold, Vector3(0.96, -0.28, 0), Vector3(0.28, 0.96, 0), 1.0)
	k.curve(hold, "position", [[0, Packs.chest(-1.3, 0.75)], [0.07, Packs.chest(-0.42, 0.36), 1.8], [0.62, Packs.chest(-0.46, 0.3)], [0.8, Packs.chest(-1.1, 0.5)]])
	fades(k, foot, 0.03, 0.6)
	Marks.star(k, Shapes.material("bone"), "Hook", 1.1, Packs.chest(-0.02, 0.28), 0.07, 7.0)
	Packs.bleed(k, 0.08, Packs.chest(0.05, 0.3), RIGHT + Vector3.UP * 0.3, 9)
	for kick: int in 4:
		var at: float = 0.2 + kick * 0.1
		var side: float = 0.12 if kick % 2 else -0.12
		var place: Vector3 = Packs.chest(side, -0.22, 0.4)
		var paw: Node3D = plane(k, "Paw%d" % kick, place)
		var parts: Array = [lump(k, "Pad%d" % kick, 0.15, Vector3(1.0, 1.05, 0.6), Vector3.ZERO, CREAM, paw, 0.82), Marks.limb(k, "Leg%d" % kick, [Vector3(-0.4, -0.42, -0.08), Vector3(-0.17, -0.22, 0.0), Vector3.ZERO] as Array[Vector3], 0.1, 0.12, [m["solid"][0], m["solid"][0].lerp(m["solid"][1], 0.7), m["solid"][1]], paw)]
		for toe: int in 4:
			var across: float = (toe - 1.5) * 0.085
			parts.append(lump(k, "Toe%d%d" % [kick, toe], 0.06, Vector3.ONE, Vector3(across, 0.18 - absf(across) * 0.4, 0.05), CREAM, paw, 0.9))
			parts.append(Marks.limb(k, "Claw%d%d" % [kick, toe], [Vector3(across, 0.2, 0.08), Vector3(across * 1.05, 0.29, 0.09), Vector3(across * 1.05, 0.33, 0.02)] as Array[Vector3], 0.024, 0.004, BLACK, paw))
		k.curve(paw, "position", [[0, place - RIGHT * 0.45 - HIGH * 0.3], [at - 0.05, place - RIGHT * 0.45 - HIGH * 0.3, 2.0], [at, place], [at + 0.09, place - HIGH * 0.24, 0.6], [at + 0.17, place - RIGHT * 0.4 - HIGH * 0.5]])
		fades(k, parts, at - 0.03, at + 0.08)
		for line: int in 3:
			var from: Vector3 = place + RIGHT * (line - 1) * 0.1 + HIGH * 0.16
			Packs.gash(k, "Rake%d%d" % [kick, line], [from, from - HIGH * 0.2 + RIGHT * 0.02, from - HIGH * 0.38] as Array[Vector3], 0.028, at, 0.09, 0.74)
		Packs.bleed(k, at + 0.01, place, FRONT + Vector3.UP * 0.4, 6)
	Packs.moult(k, CREAM, 4, 0.1, Packs.chest(-0.2, 0.45))

## Giant eagle: it falls out of the sky on both feet, and the great wings open only to stop it. Two beats and it is up again.
static func eagle_stoop(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.2, 0.6)
	for line: int in 7:
		var x: float = (line - 3) * 0.16
		Styles.cord(k, "Fall%d" % line, [Packs.chest(x * 1.6, 2.6 - absf(x)), Packs.chest(x * 1.2, 1.6), Packs.chest(x, 0.62)] as Array[Vector3], 0.024, Shapes.material("wind")["light"], 0.0, 0.08, 0.1, {"energy": 1.5})
	var bird: Node3D = plane(k, "Bird", Packs.chest(0, 0.5, 0.2))
	k.curve(bird, "position", [[0, Packs.chest(0, 2.8, 0.2)], [0.08, Packs.chest(0, 0.5, 0.2), 1.5], [0.3, Packs.chest(0, 0.54, 0.2)], [0.42, Packs.chest(0, 0.47, 0.2)], [0.62, Packs.chest(0, 0.8, 0.2)], [0.86, Packs.chest(0.2, 2.5, 0.2), 1.6]])
	for side: int in 2:
		var way: float = side * 2.0 - 1.0
		var leg: Node3D = joint("Leg%d" % side, bird, Vector3(way * 0.2, 0, 0.18))
		fades(k, talon(k, "Foot%d" % side, leg, Vector3(way * 0.08, -1, 0).normalized(), Vector3(1, 0, 0), 0.92), 0.02, 0.66)
		for row: int in 2:
			for feather: int in 7:
				var long: float = (1.12 - absf(feather - 2.5) * 0.09) * (1.0 - row * 0.42)
				var plume: MeshInstance3D = k.add("Feather%d%d%d" % [side, row, feather], Styles.blade(long, 0.21 - row * 0.03, 0.12, 0.62), k.shader("crystal", Marks.skin(m["solid"], (0.5 if feather % 2 else 0.68) + row * 0.24)), bird)
				plume.position = Vector3(way * (0.12 + feather * 0.03), 0.12 + row * 0.04, -0.06 + row * 0.05 - feather * 0.006)
				# A blade shows its back, so it is turned round and its angle with it.
				var shut: float = -way * (0.1 + feather * 0.05)
				var wide: float = -way * (0.42 + feather * 0.27)
				var beat: float = wide - way * 0.5
				k.curve(plume, "rotation", [[0, Vector3(0, PI, -shut)], [0.07, Vector3(0, PI, -shut), 0.5], [0.19, Vector3(0, PI, -wide)], [0.34, Vector3(0, PI, -beat), 0.7], [0.48, Vector3(0, PI, -wide * 0.72)], [0.62, Vector3(0, PI, -beat), 0.7], [0.82, Vector3(0, PI, -shut)]])
				fades(k, [plume], 0.05, 0.7)
	for foot: int in 2:
		var side: float = foot * 2.0 - 1.0
		Marks.star(k, Shapes.material("bone"), "Grab%d" % foot, 1.1, Packs.chest(side * 0.2, 0.28), 0.08, 7.0)
		for toe: int in 3:
			var from: Vector3 = Packs.chest(side * 0.2 + (toe - 1) * 0.12, 0.14)
			Packs.gash(k, "Hole%d%d" % [foot, toe], [from, from - HIGH * 0.13, from - HIGH * 0.28] as Array[Vector3], 0.032, 0.1, 0.12, 0.7)
	Packs.bleed(k, 0.09, Packs.chest(0, 0.25), FRONT + Vector3.UP * 0.2, 14)
	for gust: int in 2:
		Forms.puffs(k, Shapes.material("sand"), "Gust%d" % gust, 13, 0.2 + gust * 0.28, 0.6, Vector2(0.25, 0.55), {"from": "ring", "radius": 0.45, "inner": 0.2, "offset": Vector3(0, 0.1, 0), "spread": 16.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(2.0, 3.6), "damping": Vector2(3, 5)}, 0.4)
	Packs.moult(k, m["solid"], 5, 0.12, Packs.chest(0, 0.5))

## Griffon: a lion's weight bears them down, and the eagle's head does the work. The hooked beak bites in at the shoulder, tears up,
## and comes back for more.
static func griffon_beak(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.1, 0.55)
	var home: Vector3 = Packs.chest(-0.36, 0.42)
	var head: Node3D = plane(k, "Head", home)
	k.curve(head, "position", [[0, home + HIGH * 0.8 - RIGHT * 0.9], [0.08, home, 1.8], [0.15, home - HIGH * 0.04], [0.25, home + HIGH * 0.26 - RIGHT * 0.12, 0.6], [0.33, home - HIGH * 0.22 + RIGHT * 0.08, 1.8], [0.4, home - HIGH * 0.24 + RIGHT * 0.08], [0.54, home + HIGH * 0.2 - RIGHT * 0.2, 0.6], [0.76, home + HIGH * 0.6 - RIGHT * 0.9]])
	var made: Array = [lump(k, "Skull", 0.25, Vector3(1.2, 1.0, 0.8), Vector3(-0.2, 0.05, 0), CREAM, head)]
	for tuft: int in 10:
		var plume: MeshInstance3D = k.add("Tuft%d" % tuft, Styles.blade(0.52 - tuft % 3 * 0.07, 0.17, 0.1, 0.5), k.shader("crystal", Marks.skin(CREAM if tuft % 3 else m["solid"], 0.86 + tuft % 2 * 0.16)), head)
		plume.position = Vector3(-0.28, 0.06, -0.04 - tuft % 2 * 0.03)
		# A blade shows its back, so it is turned round.
		plume.rotation = Vector3(0, PI, -0.45 - tuft * 0.24)
		made.append(plume)
	made.append(Marks.limb(k, "Beak", [Vector3(-0.06, 0.1, 0.08), Vector3(0.16, 0.14, 0.1), Vector3(0.36, 0.06, 0.1), Vector3(0.44, -0.1, 0.1), Vector3(0.4, -0.24, 0.1)] as Array[Vector3], 0.15, 0.012, GOLD, head))
	var jaw: Node3D = joint("Jaw", head, Vector3(-0.06, -0.04, 0.08))
	made.append(Marks.limb(k, "Lower", [Vector3.ZERO, Vector3(0.18, -0.03, 0), Vector3(0.36, -0.05, 0)] as Array[Vector3], 0.09, 0.014, GOLD, jaw))
	k.curve(jaw, "rotation", [[0, Vector3(0, 0, -0.8)], [0.06, Vector3(0, 0, -0.8), 2.0], [0.09, Vector3.ZERO], [0.24, Vector3.ZERO], [0.3, Vector3(0, 0, -0.8), 2.0], [0.34, Vector3.ZERO], [0.56, Vector3.ZERO]])
	made.append(lump(k, "Eye", 0.05, Vector3.ONE, Vector3(-0.04, 0.14, 0.2), BLACK, head))
	made.append(Marks.limb(k, "Brow", [Vector3(-0.18, 0.24, 0.2), Vector3(0.05, 0.18, 0.21)] as Array[Vector3], 0.022, 0.03, m["solid"], head))
	fades(k, made, 0.04, 0.56)
	for peck: int in 2:
		var at: float = 0.09 + peck * 0.25
		var place: Vector3 = Packs.chest(0.06 + peck * 0.05, 0.24 - peck * 0.26)
		Marks.star(k, Shapes.material(BLOOD), "Peck%d" % peck, 1.2, place, at, 7.0)
		Packs.gash(k, "Tear%d" % peck, [place - HIGH * 0.08, place + HIGH * 0.12 - RIGHT * 0.06, place + HIGH * 0.36 - RIGHT * 0.1] as Array[Vector3], 0.06, at + 0.04, 0.12, 0.72)
		Packs.bleed(k, at + 0.04, place, Vector3.UP - RIGHT * 0.4, 13)
	Moves.ring(k, Shapes.material("sand"), "Weight", 0.06, 0.08, 0.3, 1.3, 0.34, 0.12)
	Forms.puffs(k, Shapes.material("sand"), "Thud", 14, 0.08, 0.6, Vector2(0.25, 0.5), {"from": "ring", "radius": 0.4, "inner": 0.2, "offset": Vector3(0, 0.1, 0), "spread": 20.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(1.0, 2.4), "damping": Vector2(2, 4)}, 0.45)

# What a hit leaves behind

## Slothspawn: the loose hide that hangs off its own back drops over the shoulders, flap on flap, and drags them down.
static func hide_drape(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.4, 0.35)
	var cape: Node3D = plane(k, "Cape", Packs.chest(0, 0.18, 0.3))
	k.curve(cape, "position", [[0, Packs.chest(0, 0.18, 0.3)], [0.5, Packs.chest(0, 0.16, 0.3), 0.6], [0.66, Packs.chest(0, 0.02, 0.3)], [0.8, Packs.chest(0, 0.05, 0.3)], [1.2, Packs.chest(0, -0.04, 0.3)]])
	for row: int in 2:
		var count: int = 7 - row * 2
		for index: int in count:
			var x: float = (index / (count - 1.0) * 2.0 - 1.0) * (0.42 - row * 0.1)
			var long: float = (0.86 - absf(x) * 0.55 + index % 2 * 0.1) * (1.0 - row * 0.42)
			var at: float = 0.02 + row * 0.2 + index * 5 % count * 0.035
			var flap: Node3D = joint("Flap%d%d" % [row, index], cape, Vector3(x * 0.62, -absf(x) * 0.3, row * 0.07 - absf(x) * 0.2))
			var tone: float = 0.72 + index % 3 * 0.16 + row * 0.12
			var skin: MeshInstance3D = k.add("Skin%d%d" % [row, index], Blows.taper([Vector3.ZERO, Vector3(x * 0.3, -long * 0.3, 0.05), Vector3(x * 0.42, -long * 0.7, 0.06), Vector3(x * 0.4, -long, 0.03)] as Array[Vector3], 0.06, 0.12), k.shader("crystal", Marks.skin(m["solid"], tone)), flap)
			var heel: MeshInstance3D = lump(k, "Heel%d%d" % [row, index], 0.12, Vector3(1.0, 0.9, 1.0), Vector3(x * 0.4, -long, 0.03), m["solid"], flap, tone)
			k.curve(flap, "scale", [[0, Vector3(1, 0.02, 1)], [at, Vector3(1, 0.02, 1), 1.7], [at + 0.16, Vector3(0.94, 1.12, 1)], [at + 0.24, Vector3(1.06, 0.94, 1)], [0.6, Vector3.ONE], [1.2, Vector3(0.94, 1.12, 1)]])
			fades(k, [skin, heel], at + 0.01, 0.96)
	for sigh: int in 2:
		Forms.puffs(k, Shapes.material("mist"), "Sigh%d" % sigh, 7, 0.3 + sigh * 0.34, 0.7, Vector2(0.2, 0.42), {"radius": 0.06, "offset": Packs.chest(0.1, 0.3), "direction": RIGHT + Vector3.UP * 0.1, "spread": 14.0, "speed": Vector2(0.5, 1.2), "damping": Vector2(1, 3), "burst": 0.7}, 0.4)

## Web lurker's web: it wraps food for later. A web is laid on the floor, and bands of silk cross over each other up the body until
## arms and legs are one bundle.
static func silk_bundle(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.4, 0.4)
	for spoke: int in 8:
		var way: Vector3 = Vector3(cos(spoke * TAU / 8.0 + 0.3), 0, sin(spoke * TAU / 8.0 + 0.3))
		Styles.cord(k, "Spoke%d" % spoke, [Vector3.UP * 0.05, way * 0.55 + Vector3.UP * 0.05, way * 1.05 + Vector3.UP * 0.05] as Array[Vector3], 0.02, m["solid"], 0.0, 0.1, 1.05, {"energy": 1.1})
	for ring: int in 3:
		var points: Array[Vector3] = []
		for corner: int in 33:
			var angle: float = corner * TAU / 32.0 + 0.3
			var sag: float = 1.0 - 0.14 * absf(sin((angle - 0.3) * 4.0))
			points.append(Vector3(cos(angle), 0, sin(angle)) * (0.42 + ring * 0.25) * sag + Vector3.UP * 0.05)
		Styles.cord(k, "Round%d" % ring, points, 0.016, m["solid"], 0.06 + ring * 0.04, 0.16, 1.05, {"energy": 1.05})
	var bundle: Node3D = Styles.pivot(k, "Bundle")
	k.curve(bundle, "scale", [[0, Vector3(1.12, 1, 1.12)], [0.56, Vector3(1.08, 1, 1.08), 0.5], [0.63, Vector3(0.9, 1.02, 0.9)], [0.72, Vector3.ONE]])
	for band: int in 14:
		var up: float = 0.1 + band * 0.074
		var lean: float = (0.34 if band % 2 else -0.34) * (0.7 + band % 3 * 0.25)
		var points: Array[Vector3] = []
		for step: int in 30:
			var angle: float = band * 1.9 + step / 29.0 * TAU * 1.06
			var high: float = clampf(up + sin(angle - PI * 0.25) * lean * 0.5, 0.05, 1.16)
			var wide: float = 0.17 + 0.17 * sin(clampf(high / 1.25, 0.0, 1.0) * PI)
			points.append(Vector3(cos(angle), 0, sin(angle)) * wide + Vector3.UP * high)
		var tone: float = 0.8 + band * 7 % 5 * 0.07
		Styles.cord(k, "Band%d" % band, points, 0.062 + band % 3 * 0.012, [m["solid"][0] * tone, m["solid"][1] * tone, m["solid"][2]], 0.05 + band * 0.032, 0.11, 0.98, {"energy": 0.95}, bundle)
	Styles.cord(k, "Thrown", [Packs.chest(-1.5, 0.7), Packs.chest(-0.8, 0.28), Vector3.UP * 0.55 + FRONT * 0.3] as Array[Vector3], 0.05, m["solid"], 0.0, 0.08, 0.5, {"energy": 1.1})

## Bogwid's young: pink and soft, all head and tail. She spits them out alive, they stick where they land and chew.
static func brood(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.8, 1.3, 0.4)
	var spots: Array[Vector3] = [Packs.chest(-0.2, 0.2, 0.42), Packs.chest(0.2, 0.02, 0.42), Packs.chest(-0.12, -0.26, 0.44), Packs.chest(0.16, -0.5, 0.42), Packs.chest(0.1, 0.42, 0.42)]
	for index: int in spots.size():
		var at: float = 0.05 + index * 0.075
		var goal: Vector3 = spots[index]
		var from: Vector3 = Packs.chest(-1.1, -0.1 - index * 0.06, 0.45)
		var young: Node3D = plane(k, "Young%d" % index, goal)
		var tilt: float = [0.5, 2.5, 0.2, 2.9, -0.5][index]
		var body: Array = [lump(k, "Head%d" % index, 0.135, Vector3(1.1, 0.95, 0.9), Vector3.ZERO, m["solid"], young, 1.05)]
		var tail: Node3D = joint("Tail%d" % index, young, Vector3(-0.09, 0, 0))
		body.append(Marks.limb(k, "Fin%d" % index, [Vector3.ZERO, Vector3(-0.14, 0.03, 0), Vector3(-0.27, -0.03, 0), Vector3(-0.38, 0.03, 0)] as Array[Vector3], 0.085, 0.01, m["solid"], tail))
		for eye: int in 2:
			body.append(lump(k, "Eye%d%d" % [index, eye], 0.03, Vector3.ONE, Vector3(0.05, (eye * 2.0 - 1.0) * 0.06, 0.115), BLACK, young))
		k.curve(young, "position", [[0, from], [maxf(0.001, at - 0.05), from, 0.7], [at + 0.03, from.lerp(goal, 0.5) + HIGH * 0.3, 1.4], [at + 0.1, goal], [0.9, goal], [1.15, goal - Vector3.UP * 0.7, 1.7]])
		k.curve(young, "scale", [[0, Vector3.ONE], [at + 0.09, Vector3.ONE], [at + 0.12, Vector3(0.75, 1.3, 1)], [at + 0.2, Vector3.ONE]])
		var wag: Array = []
		for step: int in 12:
			var t: float = at + step * 0.085
			wag.append([t, Vector3(0, 0, 0.55 if step % 2 else -0.55)])
		k.curve(tail, "rotation", wag)
		young.basis = young.basis * Basis(Vector3(0, 0, 1), tilt)
		fades(k, body, at, 0.94)
		for bite: int in 3:
			Packs.bleed(k, at + 0.12 + bite * 0.2, goal, FRONT + Vector3.UP * 0.4, 4)
		Swarms.welt(k, Shapes.material(BLOOD), "Bite%d" % index, goal + TOWARD * 0.02, at + 0.12, 0.13)

## Reefclaw: the big lobster claw shuts on an arm and works itself tighter, and the numb cold of the reef bubbles up round it.
static func reef_pincer(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 1.2, 0.5)
	var home: Vector3 = Packs.chest(-0.42, 0.0, 0.4)
	var claw: Node3D = plane(k, "Claw", home)
	k.curve(claw, "position", [[0, home - RIGHT * 0.9 + HIGH * 0.1], [0.08, home, 1.8], [0.3, home], [0.36, home + RIGHT * 0.04], [0.62, home], [0.82, home - RIGHT * 0.7]])
	var tips: Array = [m["solid"][1], m["solid"][2], Color(1, 0.94, 0.84)]
	var made: Array = [lump(k, "Palm", 0.24, Vector3(1.2, 1.0, 0.7), Vector3(-0.16, 0.02, 0), m["solid"], claw)]
	for link: int in 2:
		made.append(lump(k, "Arm%d" % link, 0.13 - link * 0.02, Vector3(1.3, 0.9, 0.8), Vector3(-0.5 - link * 0.26, -0.06 - link * 0.08, -0.03), m["solid"], claw, 0.8))
	for half: int in 2:
		var up: float = 1.0 - half * 2.0
		var hinge: Node3D = joint("Hinge%d" % half, claw, Vector3(0.0, up * 0.1, 0))
		var big: float = 1.0 - half * 0.28
		made.append(Marks.limb(k, "Finger%d" % half, [Vector3.ZERO, Vector3(0.16, up * 0.2 * big, 0), Vector3(0.36, up * 0.18 * big, 0), Vector3(0.52, up * 0.02, 0)] as Array[Vector3], 0.15 * big, 0.055 * big, m["solid"], hinge))
		made.append(Marks.limb(k, "Tip%d" % half, [Vector3(0.52, up * 0.02, 0), Vector3(0.6, -up * 0.05, 0), Vector3(0.63, -up * 0.12, 0)] as Array[Vector3], 0.055 * big, 0.008, tips, hinge))
		for tooth: int in 3:
			made.append(lump(k, "Tooth%d%d" % [half, tooth], 0.035, Vector3.ONE, Vector3(0.16 + tooth * 0.11, up * (0.08 - tooth * 0.01), 0.03), tips, hinge))
		k.curve(hinge, "rotation", [[0, Vector3(0, 0, up * 0.75)], [0.08, Vector3(0, 0, up * 0.75), 2.2], [0.12, Vector3(0, 0, -up * 0.04)], [0.3, Vector3(0, 0, up * 0.12)], [0.35, Vector3(0, 0, -up * 0.1)], [0.48, Vector3(0, 0, up * 0.06)], [0.53, Vector3(0, 0, -up * 0.12)], [0.64, Vector3(0, 0, -up * 0.12)], [0.72, Vector3(0, 0, up * 0.6)]])
	fades(k, made, 0.04, 0.62)
	for snap: int in 2:
		Marks.star(k, m, "Snap%d" % snap, 1.1 - snap * 0.4, Packs.chest(0.05, 0.0, 0.5), 0.12 + snap * 0.23, 6.0)
	var foam: Array = Shapes.material("jelly")["light"]
	k.emit("Bubbles", 26, 0.12, 0.9, Vector2(0.08, 0.2), k.motes(0, foam[1], foam[2], 1.5), {"radius": 0.24, "offset": Packs.chest(0.05, 0.05), "direction": Vector3.UP, "spread": 24.0, "speed": Vector2(0.4, 1.3), "turbulence": 0.6, "burst": 0.3, "scale": Marks.FLYING})

## Ankhrav: red mandibles close on the breastplate, crack it down the middle and pull the halves apart. Its acid runs down the tear.
static func plate_rend(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.4, 0.6)
	var red: Array = [Color(0.26, 0.06, 0.04), Color(0.62, 0.22, 0.15), Color(0.95, 0.6, 0.42)]
	var steel: Array = [Color(0.1, 0.13, 0.19), Color(0.42, 0.49, 0.6), Color(0.86, 0.92, 1.0)]
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		var home: Vector3 = Packs.chest(side * 0.01, 0.0, 0.34)
		var plate: Node3D = plane(k, "Half%d" % half, home)
		var shell: Array = [k.add("Breast%d" % half, half_plate(side), k.shader("crystal", Marks.skin(steel, 0.95)), plate),
			Marks.limb(k, "Collar%d" % half, [Vector3(side * 0.0, 0.17, 0.17), Vector3(side * 0.08, 0.22, 0.15), Vector3(side * 0.13, 0.33, 0.1)] as Array[Vector3], 0.024, 0.024, GOLD, plate),
			Marks.limb(k, "Hem%d" % half, [Vector3(side * 0.0, -0.4, 0.16), Vector3(side * 0.15, -0.38, 0.13), Vector3(side * 0.28, -0.33, 0.02)] as Array[Vector3], 0.026, 0.026, GOLD, plate)]
		for rivet: int in 3:
			shell.append(lump(k, "Rivet%d%d" % [half, rivet], 0.028, Vector3.ONE, Vector3(side * 0.2, 0.12 - rivet * 0.15, 0.14), GOLD, plate))
		k.curve(plate, "position", [[0, home], [0.2, home], [0.24, home + RIGHT * side * 0.05], [0.42, home + RIGHT * side * 0.34 + HIGH * 0.06, 0.6], [0.5, home + RIGHT * side * 0.42], [0.86, home + RIGHT * side * 0.62 - Vector3.UP * 0.85, 1.7]])
		k.curve(plate, "scale", [[0, Vector3.ONE * 0.9], [0.03, Vector3.ONE], [0.09, Vector3(0.9, 1.04, 1)], [0.16, Vector3.ONE]])
		for piece: MeshInstance3D in shell:
			k.param(piece, "dissolve", [[0, 0.6], [0.03, 0.0], [0.95, 0.0], [1.2, 1.05]])
		var points: Array[Vector3] = Marks.bow_of(Packs.chest(side * 0.03, -0.02, 0.6), Packs.chest(side * 0.7, -0.34, 0.6), Packs.chest(side * 0.78, 0.42, 0.5), 11)
		var hook: MeshInstance3D = Marks.limb(k, "Mandible%d" % half, points, 0.012, 0.13, red)
		var jaw: Array = [hook]
		for tooth: int in 3:
			var root: Vector3 = points[2 + tooth * 2]
			jaw.append(Marks.limb(k, "Barb%d%d" % [half, tooth], [root, root - RIGHT * side * 0.13 + HIGH * 0.03] as Array[Vector3], 0.04, 0.005, Swarms.ENAMEL))
		for piece: MeshInstance3D in jaw:
			k.curve(piece, "position", [[0, RIGHT * side * 0.6], [0.08, Vector3.ZERO, 2.0], [0.2, Vector3.ZERO], [0.42, RIGHT * side * 0.36, 0.6], [0.62, RIGHT * side * 0.75]])
			k.param(piece, "dissolve", [[0, 0.6], [0.04, 0.0], [0.44, 0.0], [0.62, 1.05]])
	Marks.star(k, Shapes.material("steel"), "Crack", 0.8, Packs.chest(0, 0, 0.5), 0.08, 8.0)
	Marks.star(k, Shapes.material("steel"), "Tear", 1.1, Packs.chest(0, 0.05, 0.5), 0.23, 6.0)
	Blows.shards(k, "Shard", steel, 6, 0.22, 0.13, Vector3(0, 0.95, 0), 0.9, 0.2, 61)
	var spark: Array = Shapes.material("metal")["light"]
	k.emit("Sparks", 20, 0.21, 0.45, Vector2(0.16, 0.4), k.motes(3, spark[1], spark[2], 2.0), {"radius": 0.12, "offset": Packs.chest(), "direction": Vector3.UP + FRONT, "spread": 70.0, "speed": Vector2(2.4, 5.0), "damping": Vector2(5, 9), "gravity": Vector3(0, -7, 0), "stretch": 6.0, "spin": false, "burst": 0.8})
	Swarms.drip(k, Shapes.material("acid"), "Acid", Packs.chest(0, 0.05), 0.28, 20, 0.2)
