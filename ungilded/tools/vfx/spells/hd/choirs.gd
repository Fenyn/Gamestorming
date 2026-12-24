extends RefCounted
## The zoaem's turning rings, the nosoi's song and the jann's six elements. Same contract as gusts.gd: round the origin, and a line
## starts at the origin and runs along +z.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const Gusts = preload("res://tools/vfx/spells/hd/gusts.gd")
const NOTE: int = 45
const BUTTERFLY: int = 42
const EYE: int = 24
const RING_GOLD: Array = [Color(0.36, 0.19, 0.03), Color(0.84, 0.6, 0.18), Color(1.0, 0.9, 0.52)]
const IRIS: Array = [Color(0.03, 0.12, 0.3), Color(0.14, 0.42, 0.78), Color(0.6, 0.86, 1.0)]
const EYE_WHITE: Array = [Color(0.55, 0.62, 0.7), Color(0.9, 0.93, 0.96), Color(1, 1, 1)]
## Air, earth, fire, metal, water, wood: the colour each one has in the jann's circle.
const SIX: Dictionary = {"air": "wind", "earth": "earth", "fire": "fire", "metal": "steel", "water": "water", "wood": "vine"}

static func hoop(radius: float, steps: int = 41) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for step: int in steps:
		var angle: float = step * TAU / (steps - 1.0)
		points.append(Vector3(cos(angle), sin(angle), 0) * radius)
	return points

## The zoaem itself: gold rings inside each other round one blue eye, with a small eye on each quarter of the outer ring.
## Returns {"node", "rings", "parts"}. Every ring lies in its own x and y until it is turned.
static func gyre(k: Kit, label: String, place: Vector3, size: float, eyes: bool = true) -> Dictionary:
	var node: Node3D = Styles.pivot(k, label)
	node.position = place
	node.scale = Vector3.ONE * size
	var rings: Array = []
	var parts: Array = []
	for index: int in 3:
		var turning: Node3D = Bodies.joint("%sTurn%d" % [label, index], node, Vector3.ZERO)
		var radius: float = 0.72 - index * 0.17
		parts.append(k.add("%sRing%d" % [label, index], Shapes.tube(hoop(radius), 0.06 - index * 0.013, 5), k.shader("crystal", Marks.skin(RING_GOLD, 1.0)), turning))
		if index == 0 and eyes:
			for quarter: int in 4:
				var at: Vector3 = Vector3(cos(quarter * PI * 0.5), sin(quarter * PI * 0.5), 0) * radius
				parts.append(Bodies.lump(k, "%sLid%d" % [label, quarter], 0.1, Vector3(1.2, 0.8, 1.0), at, EYE_WHITE, turning))
				parts.append(Bodies.lump(k, "%sPupil%d" % [label, quarter], 0.05, Vector3(1, 1, 2.2), at, IRIS, turning))
		rings.append(turning)
	return {"node": node, "rings": rings, "parts": parts}

static func eyeball(k: Kit, label: String, place: Vector3, size: float, look_at: Vector3, at: float, gone: float) -> void:
	var node: Node3D = Styles.pivot(k, label)
	node.basis = Basis.looking_at(-look_at.normalized(), Vector3.UP if absf(look_at.normalized().y) < 0.95 else Vector3.FORWARD)
	node.position = place
	var parts: Array = [Bodies.lump(k, label + "White", 0.2 * size, Vector3.ONE, Vector3.ZERO, EYE_WHITE, node), Bodies.lump(k, label + "Iris", 0.13 * size, Vector3(1, 1, 0.5), Vector3(0, 0, 0.15 * size), IRIS, node, 1.1), Bodies.lump(k, label + "Dot", 0.06 * size, Vector3(1, 1, 0.5), Vector3(0, 0, 0.21 * size), [Color.BLACK, Color(0.02, 0.03, 0.06), Color(0.2, 0.3, 0.5)], node)]
	Bodies.fades(k, parts, at, gone)

## Zoaem: "Behold!" The rings turn through each other faster than eyes can follow, and the pattern lies turning on the floor as well.
static func beholding(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area, 1.8, 0.9)
	var made: Dictionary = gyre(k, "Gyre", Vector3(0, 1.15, 0), 1.0 if area > 2.0 else 0.8)
	var ways: Array = [Vector3(0, 9.4, 0), Vector3(11.0, 2.0, 0), Vector3(3.0, 0, 13.0)]
	for ring: int in 3:
		k.curve(made["rings"][ring], "rotation", [[0, Vector3(ring * 0.6, ring * 0.9, 0), 1.6], [0.8, Vector3(ring * 0.6, ring * 0.9, 0) + ways[ring] * 0.55], [1.6, Vector3(ring * 0.6, ring * 0.9, 0) + ways[ring]]])
	Bodies.fades(k, made["parts"], 0.05, 1.3)
	eyeball(k, "Eye", Vector3(0, 1.15, 0), 1.0, Marks.TOWARD, 0.05, 1.3)
	var disc: Node3D = Styles.pivot(k, "Disc")
	k.curve(disc, "rotation", [[0, Vector3.ZERO, 1.4], [1.7, Vector3(0, 6.0, 0)]])
	for arm: int in 6:
		var points: Array[Vector3] = []
		for step: int in 34:
			var t: float = step / 33.0
			var turn: float = arm * TAU / 6.0 + t * 4.2
			points.append(Vector3(cos(turn), 0, sin(turn)) * lerpf(0.3, area * 0.97, t) + Vector3.UP * 0.05)
		Styles.cord(k, "Arm%d" % arm, points, 0.075, p if arm % 2 else IRIS, 0.05 + arm * 0.02, 0.42, 1.25, {"energy": 1.3}, disc)
	for wave: int in 3:
		Moves.ring(k, m, "Pulse%d" % wave, 0.07, 0.25 + wave * 0.28, area, 0.5, 0.42, 0.07)
	var count: int = 8 if area > 2.0 else 5
	for index: int in count:
		var angle: float = index * TAU / count
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var at: float = 0.3 + index * 0.05
		var open: MeshInstance3D = Moves.picture(k, {"solid": [IRIS[0], IRIS[1], Color.WHITE]}, "Open%d" % index, EYE, 0.55, [[0, way * area * 0.8 + Vector3.UP * 0.45], [1.6, way * area * 0.8 + Vector3.UP * 0.65]], [[0, 0.0], [at, 0.0], [at + 0.06, 1.0], [1.2, 1.0], [1.35, 0.0]], {"recolour": 1.0, "energy": 1.3})
		k.curve(open, "scale", [[0, Vector3(1, 0.05, 1)], [at, Vector3(1, 0.05, 1)], [at + 0.12, Vector3(1.1, 1.1, 1)], [0.95, Vector3.ONE], [1.0, Vector3(1.05, 0.1, 1)], [1.06, Vector3.ONE]])

## Zoaem: the rings swing into line behind each other like lenses, the eye opens, and the light goes down the hall. What it lands
## on is seen: small eyes open along the floor where it passed.
static func truth_beam(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var length: float = look["length"]
	k.light("Glow", p[1], length * 0.9, Vector3(0, 1.2, length * 0.4), [[0, 0.0], [0.22, 0.4], [0.27, 3.4], [0.9, 2.0], [1.2, 0.0]])
	for lens: int in 3:
		var turning: Node3D = Styles.pivot(k, "Lens%d" % lens)
		var radius: float = 0.78 - lens * 0.17
		var ring: MeshInstance3D = k.add("Ring%d" % lens, Shapes.tube(hoop(radius), 0.06 - lens * 0.012, 5), k.shader("crystal", Marks.skin(RING_GOLD, 1.05)), turning)
		k.curve(turning, "position", [[0, Vector3(0, 1.1, 0)], [0.12, Vector3(0, 1.1, 0)], [0.25, Vector3(0, 1.1, 0.35 + lens * 0.42)], [1.0, Vector3(0, 1.1, 0.35 + lens * 0.42)], [1.2, Vector3(0, 1.1, 0)]])
		k.curve(turning, "rotation", [[0, Vector3(1.2 + lens, 2.0 * lens, 0)], [0.2, Vector3.ZERO, 0.5], [1.1, Vector3(0, 0, 3.0 if lens % 2 else -3.0)]])
		Bodies.fades(k, [ring], 0.04, 1.0)
	eyeball(k, "Eye", Vector3(0, 1.1, 0.05), 0.9, Vector3(0, 0, 1), 0.04, 1.0)
	var root: Vector3 = Vector3(0, 1.1, 0.3)
	var end: Vector3 = Vector3(0, 0.75, length)
	var line: Array[Vector3] = []
	for step: int in 9:
		line.append(root.lerp(end, step / 8.0))
	var beam: MeshInstance3D = k.add("Beam", Shapes.tube(line, 0.17, 10), k.shader("strand", {"dark": p[1], "mid": p[2], "bright": Color.WHITE, "thick": 0.16, "energy": 1.8}))
	k.param(beam, "head", [[0, 0.0], [0.24, 0.0], [0.38, 1.2]])
	k.param(beam, "dissolve", [[0, 0.0], [0.85, 0.0], [1.1, 1.05]])
	for rail: int in 2:
		var points: Array[Vector3] = []
		for step: int in 61:
			var t: float = step / 60.0
			var turn: float = t * 22.0 + rail * PI
			points.append(root.lerp(end, t) + Vector3(cos(turn), sin(turn), 0) * 0.42)
		Styles.cord(k, "Rail%d" % rail, points, 0.035, IRIS, 0.26, 0.22, 0.86, {"energy": 1.6})
	for step: int in 9:
		var share: float = (step + 0.7) / 9.0
		var at: float = 0.28 + share * 0.14
		var spot: Vector3 = Vector3(0.42 if step % 2 else -0.42, 0.3, share * length)
		var open: MeshInstance3D = Moves.picture(k, {"solid": [RING_GOLD[0], RING_GOLD[1], Color.WHITE]}, "Seen%d" % step, EYE, 0.5, [[0, spot], [1.5, spot + Vector3.UP * 0.12]], [[0, 0.0], [at, 0.0], [at + 0.05, 1.0], [1.3, 1.0], [1.5, 0.0]], {"recolour": 1.0, "energy": 1.4})
		k.curve(open, "scale", [[0, Vector3(1, 0.05, 1)], [at + 0.04, Vector3(1, 0.05, 1)], [at + 0.16, Vector3.ONE]])
		var here: Node3D = Monsters.even(k, "Lit%d" % step)
		here.position = Vector3(0, 0.05, share * length)
		k.emit("Motes%d" % step, 5, at, 0.9, Vector2(0.06, 0.14), k.motes(1, p[1], p[2], 1.9), {"radius": 0.4, "offset": Vector3(0, 0.5, 0), "direction": Vector3.UP, "spread": 40.0, "speed": Vector2(0.3, 0.9), "burst": 0.4, "scale": Marks.FLYING})
		k.hang(k.root.get_node("Motes%d" % step), here)

## Nosoi: a small bird in a mask sings the song that leads the dead. The lines of it unroll from its beak over the whole field with the
## notes riding on them, pale butterflies follow, and its feathers come down where it stands. gentle: the later turns, softer.
static func raven_song(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	var gentle: bool = look.get("gentle", false)
	Shapes.floor_light(k, m, 3.6, 2.2, 0.6 if gentle else 0.9)
	var arms: int = 2 if gentle else 3
	var reach: float = minf(area * 0.62, 7.5)
	var song: Node3D = Styles.pivot(k, "Song")
	k.curve(song, "rotation", [[0, Vector3.ZERO], [2.4, Vector3(0, 0.9, 0)]])
	for arm: int in arms:
		for line: int in 5:
			var points: Array[Vector3] = []
			for step: int in 48:
				var t: float = step / 47.0
				var turn: float = arm * TAU / arms + t * 2.6
				points.append(Vector3(cos(turn), 0, sin(turn)) * lerpf(0.3, reach, t) + Vector3.UP * (1.05 + sin(t * 9.0 + arm) * 0.3 * t + (line - 2) * 0.13 * minf(1.0, t * 3.0)))
			Styles.cord(k, "Staff%d%d" % [arm, line], points, 0.024, m["solid"], 0.04 + arm * 0.1, 0.8, 1.7, {"energy": 1.25}, song)
		for note: int in 4:
			var from: float = 0.2 + note * 0.22
			var at: float = 0.1 + arm * 0.1 + from * 0.75
			var path: Array = [[0, Vector3(0, 1.1, 0)]]
			for step: int in 5:
				var t: float = minf(1.0, from + step * 0.05)
				var turn: float = arm * TAU / arms + t * 2.6
				path.append([at + step * 0.28, Vector3(cos(turn), 0, sin(turn)) * lerpf(0.3, reach, t) + Vector3.UP * (1.25 + sin(t * 9.0 + arm) * 0.3 * t + (note % 3 - 1) * 0.14 + (0.1 if step % 2 else 0.0))])
			var mark: MeshInstance3D = Moves.picture(k, m, "Note%d%d" % [arm, note], NOTE, 0.52, path, [[0, 0.0], [at, 0.0], [at + 0.08, 1.0], [1.75, 0.95], [2.0, 0.0]], {"recolour": 1.0, "energy": 1.25, "camera_pull": 0.3})
			k.hang(mark, song)
	for index: int in 3 if gentle else 7:
		var angle: float = index * 2.4
		var out: float = 1.4 + index * 0.75
		var path: Array = [[0, Vector3(cos(angle), 0, sin(angle)) * out * 0.4 + Vector3.UP * 0.8]]
		var flap: Array = []
		for step: int in 9:
			var t: float = step / 8.0
			path.append([0.4 + t * 1.6, Vector3(cos(angle + t * 0.8), 0, sin(angle + t * 0.8)) * lerpf(out * 0.4, out * 1.3, t) + Vector3.UP * (0.9 + sin(t * 11.0 + index) * 0.22)])
			flap.append([0.4 + t * 1.6, Vector3(0.45 if step % 2 else 1.05, 1, 1)])
		k.curve(Moves.picture(k, Shapes.material("spirit"), "Soul%d" % index, BUTTERFLY, 0.5, path, [[0, 0.0], [0.4, 0.0], [0.6, 0.85], [1.7, 0.8], [2.1, 0.0]], {"recolour": 1.0, "energy": 1.2}), "scale", flap)
	for feather: int in 5:
		var plume: MeshInstance3D = k.add("Feather%d" % feather, Styles.blade(0.34, 0.11, 0.4, 0.45), k.shader("crystal", Marks.skin([Color(0.12, 0.07, 0.05), Color(0.36, 0.24, 0.19), Color(0.68, 0.52, 0.42)], 0.9 + feather % 2 * 0.2)))
		var spot: Vector3 = Vector3(cos(feather * 2.4), 0, sin(feather * 2.4)) * (0.5 + feather * 0.12)
		var fall: Array = []
		var turns: Array = []
		for step: int in 7:
			var t: float = step / 6.0
			fall.append([0.1 + feather * 0.1 + t * 1.3, spot + Vector3(sin(t * 8.0 + feather) * 0.24, 1.5 - t * 1.44, 0)])
			turns.append([0.1 + feather * 0.1 + t * 1.3, Vector3(sin(t * 8.0) * 0.8, feather + t * 2.0, cos(t * 8.0) * 0.8)])
		k.curve(plume, "position", fall)
		k.curve(plume, "rotation", turns)
		Bodies.fades(k, [plume], 0.1 + feather * 0.1, 1.6)
	for wave: int in 1 if gentle else 2:
		Moves.ring(k, m, "Far%d" % wave, 0.06, 0.1 + wave * 0.4, 0.5, area, 1.3, 0.07)

## Jann: all six elements go round them once. Then the one they call upon grows, wraps their body, and runs into the blade.
static func six_in_one(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var called: String = look.get("element", "")
	Shapes.floor_light(k, m, 1.5, 1.8, 1.0)
	var wheel: Node3D = Styles.pivot(k, "Wheel")
	wheel.position = Vector3(0, 0.95, 0)
	k.curve(wheel, "rotation", [[0, Vector3(0.12, 0, 0)], [0.75, Vector3(0.12, 7.2, 0), 0.7], [1.0, Vector3(0.12, 8.0, 0)]])
	for index: int in 6:
		var kind: String = SIX.keys()[index]
		var hue: Array = Shapes.material(SIX[kind])["solid"]
		var way: Vector3 = Vector3(cos(index * TAU / 6.0), 0, sin(index * TAU / 6.0))
		var gem: MeshInstance3D = Bodies.lump(k, "Gem%d" % index, 0.13, Vector3.ONE, way * 0.8, hue, wheel, 1.25)
		var mine: bool = kind == called or called == ""
		k.curve(gem, "position", [[0, way * 0.15], [0.16, way * 0.8, 0.6], [0.5, way * 0.8], [0.66, way * (0.55 if mine else 0.1), 1.6]])
		k.curve(gem, "scale", [[0, Styles.HIDDEN], [0.12, Vector3.ONE], [0.5, Vector3.ONE], [0.62, Vector3.ONE * 2.0 if mine else Vector3.ONE * 0.5], [0.7, Styles.HIDDEN]])
	if called == "":
		return
	var own: Dictionary = Shapes.material(SIX[called])
	Marks.star(k, own, "Called", 1.5, Vector3(0, 0.95, 0) + Marks.FRONT * 0.4, 0.62, 6.0)
	Moves.ring(k, own, "Ground", 0.06, 0.62, 0.2, 1.4, 0.4, 0.14)
	var turn: Node3D = Styles.pivot(k, "Turn")
	k.curve(turn, "rotation", [[0, Vector3.ZERO], [0.6, Vector3.ZERO], [1.6, Vector3(0, -6.5, 0)]])
	match called:
		"air", "water":
			for band: int in 4:
				Styles.cord(k, "Band%d" % band, Marks.round_body(0.15 + band * 0.22, 0.7 + band * 0.26, 0.62 + band % 2 * 0.1, 1.2, band * 1.6, 40, 0.08), 0.05 if called == "air" else 0.1, own["light"] if called == "air" else own["solid"], 0.62 + band * 0.05, 0.3, 1.35, {"energy": 1.3}, turn)
			k.emit("Drops", 30, 0.64, 0.8, Vector2(0.07, 0.18), k.motes(0, own["light"][1], own["light"][2], 1.6), {"from": "ring", "radius": 0.7, "inner": 0.5, "offset": Vector3(0, 0.3, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.8, 2.2), "gravity": Vector3(0, -3 if called == "water" else 0, 0), "burst": 0.3, "scale": Marks.FLYING})
		"fire":
			Forms.puffs(k, own, "Flames", 34, 0.6, 0.7, Vector2(0.28, 0.6), {"from": "ring", "radius": 0.62, "inner": 0.5, "offset": Vector3(0, 0.1, 0), "direction": Vector3.UP, "spread": 8.0, "speed": Vector2(1.0, 2.6), "burst": 0.25}, 0.7)
			k.emit("Embers", 26, 0.62, 0.9, Vector2(0.05, 0.13), k.motes(0, own["light"][1], own["light"][2], 2.0), {"from": "ring", "radius": 0.6, "inner": 0.4, "offset": Vector3(0, 0.2, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(1.2, 2.8), "turbulence": 0.7, "burst": 0.3, "scale": Marks.FLYING})
		"earth", "metal":
			for index: int in 11:
				var angle: float = index * TAU / 11.0
				var high: float = 0.35 + index % 4 * 0.3
				var piece: MeshInstance3D = Gusts.stone(k, "Piece%d" % index, Vector2(0.2, 0.2), 900 + index, own["solid"], 1.0 + index % 2 * 0.15) if called == "earth" else k.crystal("Piece%d" % index, 0.44, 0.1, 900 + index, Marks.skin(own["solid"], 1.05), 4, true)
				k.hang(piece, turn)
				var out: Vector3 = Vector3(cos(angle), 0, sin(angle)) * 0.68
				k.curve(piece, "position", [[0, out + Vector3.UP * 0.05], [0.6, out + Vector3.UP * 0.05, 0.5], [0.8 + index * 0.01, out + Vector3.UP * high], [1.3, out * 0.9 + Vector3.UP * (high + 0.1)], [1.5, out * 0.2 + Vector3.UP * high, 1.8]])
				k.curve(piece, "rotation", [[0.6, Vector3(index, 0, 0)], [1.5, Vector3(index + 3.0, 2.0, 1.5)]])
				k.curve(piece, "scale", [[0, Styles.HIDDEN], [0.6, Styles.HIDDEN], [0.7, Vector3.ONE], [1.36, Vector3.ONE], [1.52, Styles.HIDDEN]])
			if called == "earth":
				Forms.puffs(k, own, "Dust", 14, 0.62, 0.8, Vector2(0.3, 0.6), {"from": "ring", "radius": 0.7, "inner": 0.4, "offset": Vector3(0, 0.1, 0), "direction": Vector3.UP, "spread": 30.0, "speed": Vector2(0.4, 1.2), "burst": 0.6}, 0.45)
			else:
				var random: RandomNumberGenerator = Styles.dice(look, 41)
				for arc: int in 5:
					var a: float = arc * TAU / 5.0
					var line: Array[Vector3] = Styles.jagged(Vector3(cos(a), 0, sin(a)) * 0.66 + Vector3.UP * (0.4 + arc % 3 * 0.35), Vector3(cos(a + 1.4), 0, sin(a + 1.4)) * 0.66 + Vector3.UP * (0.6 + arc % 2 * 0.5), 6, 0.12, random)
					var bolt: MeshInstance3D = k.add("Arc%d" % arc, Shapes.tube(line, 0.03, 4, true), k.shader("strand", Shapes.colours(Shapes.material("storm")["light"]).merged({"thick": 0.03, "energy": 2.0})), turn)
					var at: float = 0.8 + arc * 0.1
					k.param(bolt, "head", [[0, 0.0], [at, 0.0], [at + 0.04, 1.2]])
					k.param(bolt, "dissolve", [[0, 0.0], [at + 0.09, 0.0], [at + 0.18, 1.05]])
		"wood":
			for vine: int in 2:
				var line: Array[Vector3] = Marks.round_body(0.05, 1.35, 0.6, 1.8, vine * PI, 50, 0.07)
				Styles.cord(k, "Vine%d" % vine, line, 0.075, own["solid"], 0.62 + vine * 0.05, 0.4, 1.4, {"energy": 1.0})
				for leaf: int in 7:
					var here: Vector3 = line[5 + leaf * 6]
					var blade: MeshInstance3D = k.add("Leaf%d%d" % [vine, leaf], Styles.blade(0.32, 0.2, 0.5, 0.5), k.shader("crystal", Marks.skin(Gusts.LEAF, 0.9 + leaf % 3 * 0.15)))
					blade.position = here * Vector3(1.05, 1, 1.05)
					blade.rotation = Vector3(0.5, atan2(here.x, here.z), 0.3)
					Gusts.pop(k, blade, 0.7 + leaf * 0.05, 1.35)
