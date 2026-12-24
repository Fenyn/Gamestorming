extends RefCounted
## Two creatures that shed their own light and set it going again after something put it out.
## Drawn in the plane the viewer sees, like stands.gd: x is right, y is up, z is toward them.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Packs = preload("res://tools/vfx/spells/hd/packs.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const RIGHT: Vector3 = Marks.RIGHT
const HIGH: Vector3 = Marks.HIGH
const HUSK: Array = [Color(0.2, 0.12, 0.03), Color(0.44, 0.3, 0.08), Color(0.7, 0.52, 0.2)]
const LAMP: Array = [Color(0.86, 0.56, 0.12), Color(1, 0.86, 0.36), Color(1, 0.98, 0.78)]
## A sprite can change the colour of its light, so it runs through two others before it settles on gold.
const TINTS: Array = [Color(1, 0.42, 0.62), Color(0.5, 1, 0.45), Color(1, 0.82, 0.3)]
const DEEP: Array = [Color(0.04, 0.2, 0.34), Color(0.12, 0.62, 0.78), Color(0.72, 1, 0.94)]

## Luminous Fire: the lamp in the sprite's tail sputters twice and catches, and fireflies answer it with the hook-shaped flash fireflies make.
static func firefly_lamp(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var seat: Vector3 = Packs.chest(-0.06, -0.3, 0.42)
	var tail: Node3D = Bodies.plane(k, "Tail", seat)
	tail.rotate_object_local(Vector3.BACK, -0.45)
	var husk: Array = []
	var lit: Array = []
	for ring: int in 3:
		var wide: float = 0.125 - ring * 0.027
		var place: Vector3 = Vector3(0, -ring * 0.1, 0)
		husk.append(Bodies.lump(k, "Husk%d" % ring, wide, Vector3(1.0, 0.72, 0.8), place, HUSK, tail))
		lit.append(Bodies.lump(k, "Lamp%d" % ring, wide * 1.04, Vector3(1.0, 0.7, 0.82), place, LAMP, tail, 1.7))
	Bodies.fades(k, husk, 0.02, 0.5)
	for ring: int in 3:
		var on: float = 0.46 + ring * 0.035
		k.param(lit[ring], "dissolve", [[0, 1.05], [0.1, 1.05], [0.11, 0.35], [0.15, 1.05], [0.27, 1.05], [0.28, 0.15], [0.33, 1.05], [on, 1.05], [on + 0.03, 0.0], [1.25, 0.0], [1.6, 1.05]])
	k.curve(tail, "scale", [[0, Vector3.ONE * 0.8], [0.1, Vector3(1.05, 0.9, 1.05)], [0.18, Vector3.ONE * 0.85], [0.28, Vector3(1.12, 0.95, 1.12)], [0.4, Vector3(0.8, 0.95, 0.8)], [0.5, Vector3.ONE * 1.35, 0.4], [0.7, Vector3.ONE], [1.1, Vector3.ONE * 1.06], [1.5, Vector3.ONE * 0.9]])
	Marks.star(k, m, "Catch", 1.15, seat + Marks.TOWARD * 0.12, 0.47, 6.0)
	k.light("Lamp", Color(1, 0.8, 0.4), 2.6, seat, [[0, 0.0], [0.1, 0.0], [0.11, 0.4], [0.15, 0.0], [0.27, 0.0], [0.28, 0.6], [0.33, 0.0], [0.46, 0.0], [0.5, 1.6], [0.8, 0.9], [1.5, 0.0]])
	k.pool("Glow", 1.25, TINTS[2], LAMP[2], 0.9, [[0, 0.0], [0.46, 0.0], [0.52, 1.0], [0.95, 0.6], [1.55, 0.0]])
	for wave: int in 3:
		var tint: Color = TINTS[wave]
		k.emit("Drift%d" % wave, 12, 0.47 + wave * 0.13, 0.85, Vector2(0.06, 0.12), k.motes(0, tint, tint.lerp(Color.WHITE, 0.6), 1.8, 0.6), {"from": "shell", "radius": 0.12, "offset": seat, "direction": HIGH, "spread": 180.0, "speed": Vector2(0.7, 1.7), "damping": Vector2(1.2, 2.2), "gravity": Vector3(0, 0.5, 0), "burst": 0.85, "scale": Marks.FLYING})
	# A dip, then a sharp climb: the J a firefly draws in the dark.
	for fly: int in 7:
		var angle: float = fly * TAU / 7.0 + 0.35
		var from: Vector3 = Packs.chest(cos(angle) * (0.62 + fly % 2 * 0.16), sin(angle) * 0.5 - 0.12, 0.3)
		var side: float = 1.0 if cos(angle) > 0 else -1.0
		var stroke: Array[Vector3] = []
		for step: int in 18:
			var t: float = step / 17.0
			stroke.append(from + RIGHT * side * 0.2 * sin(t * PI * 0.62) + HIGH * (t * t * 0.3 - sin(t * PI) * 0.12))
		var hue: Color = TINTS[fly % 3]
		Styles.cord(k, "Fly%d" % fly, stroke, 0.026, [hue * 0.6, hue, hue.lerp(Color.WHITE, 0.65)], 0.62 + fly * 0.055, 0.26, 1.08 + fly * 0.06, {"energy": 1.8})

## Calming Bioluminescence: the four arms light up spot by spot from the body out, and the face in the mantle shows, eyes shut, for one slow breath.
static func mantle_glow(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var hue: Array = DEEP
	k.pool("Glow", 1.7, hue[1], hue[2], 0.75, [[0, 0.0], [0.3, 0.35], [0.9, 1.0], [1.5, 0.6], [2.1, 0.0]])
	k.light("Lamp", hue[1], 3.2, Packs.chest(0, 0.1, 0.4), [[0, 0.0], [0.3, 0.3], [0.9, 1.2], [1.5, 0.7], [2.1, 0.0]])
	var body: Node3D = Bodies.plane(k, "Body", Packs.chest(0, 0, 0.42))
	for arm: int in 4:
		var side: float = -1.0 if arm < 2 else 1.0
		var outer: bool = arm == 0 or arm == 3
		# Out and down from the mantle, then the tip curls up and in.
		var points: Array[Vector3] = []
		var spot_at: Vector3 = Vector3(side * (0.2 if outer else 0.08), -0.3, 0.02)
		for step: int in 26:
			var t: float = step / 25.0
			points.append(spot_at)
			var way: float = lerpf(-0.75 if outer else -1.35, 0.25 if outer else -0.1, minf(1.0, t * 1.6)) + pow(maxf(0.0, t - 0.5) * 2.0, 1.5) * 3.6
			spot_at += Vector3(cos(way) * side, sin(way), 0.0) * (0.046 if outer else 0.036) * (1.0 - t * 0.35)
		Styles.cord(k, "Arm%d" % arm, points, 0.05, [hue[0] * 0.6, hue[0], hue[1] * 0.8], 0.05, 0.75, 1.55, {"energy": 0.7}, body)
		for spot: int in 7:
			var t: float = (spot + 0.6) / 7.0
			var at: float = 0.12 + t * 0.7 + arm % 2 * 0.05
			var dot: MeshInstance3D = Bodies.lump(k, "Spot%d_%d" % [arm, spot], 0.04 - spot * 0.0032, Vector3(1, 1, 0.6), points[int(t * 25.0)] + Vector3(0, 0, 0.06), hue, body, 1.6)
			var full: Vector3 = Vector3(1, 1, 0.6)
			k.curve(dot, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.08, full * 1.5, 0.5], [at + 0.25, full * 0.9], [at + 0.75, full * 1.2], [1.75 + t * 0.2, full * 0.8], [1.95 + t * 0.2, Styles.HIDDEN]])
	# The face: two shut lids, a long nose line and a small smile, breathing.
	var face: Node3D = Bodies.plane(k, "Face", Packs.chest(0, -0.1, 0.5))
	k.curve(face, "scale", [[0, Vector3.ONE * 0.86], [0.55, Vector3.ONE * 0.86], [1.15, Vector3.ONE * 1.1, 0.6], [1.9, Vector3.ONE * 0.95]])
	var dome: Array[Vector3] = []
	for step: int in 30:
		var angle: float = lerpf(-0.32, PI + 0.32, step / 29.0)
		dome.append(Vector3(cos(angle) * 0.33, sin(angle) * 0.42 - 0.02, 0))
	Styles.cord(k, "Mantle", dome, 0.035, [hue[0], hue[1], hue[2]], 0.5, 0.45, 1.65, {"energy": 1.0}, face)
	for side: float in [-1.0, 1.0]:
		Styles.cord(k, "Lid%s" % ("L" if side < 0 else "R"), Marks.bow_of(Vector3(side * 0.06, 0.07, 0.04), Vector3(side * 0.13, 0.0, 0.05), Vector3(side * 0.21, 0.08, 0.04), 10), 0.034, [hue[1], hue[2], Color.WHITE], 0.72, 0.2, 1.62, {"energy": 1.6}, face)
	Styles.cord(k, "Smile", Marks.bow_of(Vector3(-0.09, -0.17, 0.04), Vector3(0, -0.225, 0.05), Vector3(0.09, -0.17, 0.04), 10), 0.028, [hue[1], hue[2], Color.WHITE], 0.86, 0.2, 1.6, {"energy": 1.5}, face)
	for ring: int in 3:
		var at: float = 0.55 + ring * 0.38
		var wave: MeshInstance3D = k.band("Ripple%d" % ring, 1.0, 0.07, hue[1], hue[2], 0.8, {"hard": 0.7, "breakup": 0.2, "along_scale": 5.0, "cover": 0.5})
		wave.position.y = 0.05
		k.curve(wave, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.01, Vector3.ONE * 0.3, 0.6], [at + 1.0, Vector3.ONE * 2.1]])
		k.param(wave, "amount", [[0, 0.0], [at, 0.0], [at + 0.12, 0.8], [at + 0.55, 0.45], [at + 1.0, 0.0]])
	k.emit("Bubbles", 16, 0.35, 1.3, Vector2(0.05, 0.11), k.motes(0, hue[1], hue[2], 1.3, 0.3), {"radius": 0.7, "offset": Packs.chest(0, -0.3, 0.3), "direction": HIGH, "spread": 14.0, "speed": Vector2(0.25, 0.6), "burst": 0.3, "scale": Marks.FLYING})
