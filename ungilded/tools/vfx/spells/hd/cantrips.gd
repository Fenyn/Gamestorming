extends RefCounted
## The odd ones among the common spells: a signal rocket, a fan of colours, a long jump, a falling tree, tendrils along a
## line and a wave that rolls out of a cone. Same contract as feats.gd: +z points away from the caster.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Breaths = preload("res://tools/vfx/spells/hd/breaths.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Staples = preload("res://tools/vfx/spells/hd/staples.gd")
const HUES: Array = [[Color(0.5, 0.04, 0.1), Color(1.0, 0.24, 0.3), Color(1.0, 0.86, 0.82)], [Color(0.5, 0.2, 0.02), Color(1.0, 0.62, 0.16), Color(1.0, 0.95, 0.75)],
	[Color(0.06, 0.36, 0.1), Color(0.35, 0.92, 0.36), Color(0.9, 1.0, 0.82)], [Color(0.02, 0.26, 0.5), Color(0.2, 0.78, 1.0), Color(0.86, 0.98, 1.0)],
	[Color(0.14, 0.08, 0.5), Color(0.42, 0.36, 1.0), Color(0.88, 0.88, 1.0)], [Color(0.4, 0.04, 0.42), Color(0.95, 0.3, 0.92), Color(1.0, 0.86, 1.0)]]

## A red rocket climbs on a trail of sparks and goes off overhead in two rings of falling stars.
static func skyrocket(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	var top: Vector3 = Vector3(0, 3.1, 0)
	k.pool("FloorLight", 2.4, p[1], p[2], 1.2, [[0, 0.0], [0.3, 0.3], [0.36, 1.4], [0.8, 0.7], [1.5, 0.0]])
	k.light("Glow", p[1], 7.0, top, [[0, 0.0], [0.3, 0.0], [0.34, 5.0], [0.8, 2.0], [1.5, 0.0]])
	var rocket: MeshInstance3D = k.halo("Rocket", 0.5, 0.3, p[1], p[2], 2.4, [[0, 1.0], [0.3, 1.0], [0.33, 0.0]], 2.0, 0.6)
	k.curve(rocket, "position", [[0, Vector3(0, 0.3, 0), 1.6], [0.31, top]])
	for step: int in 7:
		k.emit("Tail" + str(step), 9, step * 0.044, 0.5, Vector2(0.12, 0.28), k.motes(0, p[1], p[2], 1.8), {"radius": 0.08, "offset": Vector3(0, 0.3 + pow(step / 7.0, 1.6) * 2.8, 0), "spread": 30.0, "direction": Vector3.DOWN, "speed": Vector2(0.4, 1.6), "gravity": Vector3(0, -3, 0), "burst": 0.8, "scale": [[0, 1.0], [1, 0.0]]})
	Staples.glint(k, m, "Pop", 3.4, top.y, 0.32, 12.0)
	for ring: int in 2:
		for index: int in 12:
			var angle: float = index * TAU / 12.0 + ring * 0.26
			var way: Vector3 = Vector3(cos(angle), sin(angle), sin(angle) * 0.35)
			var reach: float = 1.55 - ring * 0.65
			var star: MeshInstance3D = k.halo("Star%d%d" % [ring, index], 0.3 - ring * 0.05, 0.0, p[1] if ring == 0 else p[2], p[2], 2.2, [[0, 0.0], [0.31, 0.0], [0.33, 1.0], [0.85 + index % 3 * 0.12, 0.9], [1.35 + index % 3 * 0.1, 0.0]], 2.0, 0.7)
			k.curve(star, "position", [[0, top], [0.32, top, 0.35], [0.62, top + way * reach], [1.6, top + way * reach * 1.1 + Vector3(0, -1.1, 0)]])
	k.emit("Rain", 44, 0.36, 1.1, Vector2(0.09, 0.2), k.motes(0, p[1], p[2], 1.8), {"radius": 0.3, "offset": top, "spread": 180.0, "speed": Vector2(1.4, 3.4), "gravity": Vector3(0, -4.0, 0), "damping": Vector2(1, 2), "burst": 0.9, "scale": [[0, 1.0], [0.6, 0.8], [1, 0.0]]})

## Six colours sweep out of the hand as a fan of ribbons that weave over each other, with stars where they cross.
static func prismfan(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var half: float = look["area"]
	k.pool("FloorLight", half * 1.2, Color(0.7, 0.5, 1.0), Color.WHITE, 0.9, [[0, 0.0], [0.12, 1.1], [0.7, 0.6], [1.5, 0.0]])
	k.light("Glow", Color(0.9, 0.7, 1.0), half * 2.2, Vector3(0, 1.4, 0), [[0, 0.0], [0.1, 3.0], [0.7, 1.4], [1.4, 0.0]])
	for index: int in HUES.size():
		var hue: Array = HUES[index]
		var lane: float = (index - 2.5) / 2.6
		for strand: int in 2:
			var points: Array[Vector3] = []
			for step: int in 26:
				var t: float = step / 25.0
				var wave: float = sin(t * TAU * 0.8 + index * 1.05 + strand * PI) * 0.09 * t
				points.append(Breaths.inside(half, t, lane + wave) + Vector3.UP * (1.15 - t * 0.35 + 0.16 * t * cos(t * TAU * 0.8 + index * 1.05 + strand * PI)))
			var at: float = index * 0.025 + strand * 0.05
			var ribbon: MeshInstance3D = k.add("Ribbon%d%d" % [index, strand], Shapes.tube(points, 0.13 - strand * 0.07, 6), k.shader("strand", {"dark": hue[0], "mid": hue[1], "bright": hue[2], "energy": 1.45}))
			k.param(ribbon, "head", [[0, 0.0], [at, 0.0, 0.6], [at + 0.34, 1.15]])
			k.param(ribbon, "dissolve", [[0, 0.0], [0.85 + index * 0.05, 0.0], [1.35 + index * 0.05, 1.05]])
		k.emit("Stars" + str(index), 9, 0.1 + index * 0.05, 0.8, Vector2(0.22, 0.5), k.motes(1, hue[1], hue[2], 2.0), {"radius": 0.4, "offset": Breaths.inside(half, 0.72, lane) + Vector3(0, 0.95, 0), "spread": 70.0, "speed": Vector2(0.3, 1.2), "burst": 0.3, "scale": [[0, 0.0], [0.3, 1.0], [1, 0.0]]})

## The floor lets go: a ring of dust, a spring of light under the feet, and streaks that follow the body up and over.
static func leapoff(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.6, 1.6, 0.8)
	Moves.ring(k, m, "Kick", 0.07, 0.0, 0.25, 1.75, 0.4, 0.24)
	Moves.ring(k, m, "Kick2", 0.07, 0.09, 0.2, 1.15, 0.34, 0.14)
	Shapes.dust(k, "Dust", Blows.SHADE, Blows.DUST, 0.0, 0.75, 26, 0.65)
	for index: int in 3:
		Moves.ring(k, m, "Spring" + str(index), 0.25 + index * 0.45, 0.04 + index * 0.06, 0.75 - index * 0.08, 0.5 - index * 0.06, 0.4, 0.1)
	for index: int in 9:
		var angle: float = index * TAU / 9.0
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (0.42 + index % 2 * 0.14)
		var points: Array[Vector3] = []
		for step: int in 10:
			var t: float = step / 9.0
			points.append(out * (1.0 - t * 0.55) + Vector3.UP * (0.1 + t * (2.3 + index % 3 * 0.35)))
		var streak: MeshInstance3D = k.add("Streak" + str(index), Shapes.tube(points, 0.04, 5), k.shader("strand", {"dark": p[0], "mid": p[1], "bright": p[2], "energy": 1.5}))
		k.param(streak, "head", [[0, 0.0], [index % 3 * 0.03, 0.0, 0.5], [0.3 + index % 3 * 0.03, 1.15]])
		k.param(streak, "dissolve", [[0, 0.0], [0.3, 0.0], [0.7, 1.05]])
	k.emit("Lift", 22, 0.02, 0.55, Vector2(0.25, 0.6), k.motes(3, p[1], p[2], 1.7), {"from": "ring", "radius": 0.55, "offset": Vector3(0, 0.2, 0), "direction": Vector3.UP, "spread": 5.0, "speed": Vector2(3.5, 7.0), "damping": Vector2(4, 7), "stretch": 7.0, "spin": false, "burst": 0.7})

## A dead tree stands up at the near end, tips over along the line, breaks where it lands and rots away.
static func treefall(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var half: float = look["area"]
	var bark: Array = [Color(0.09, 0.065, 0.055), Color(0.36, 0.27, 0.19), Color(0.7, 0.58, 0.42)]
	var foot: Node3D = Styles.pivot(k, "Foot")
	foot.position = Vector3(0, 0, -half + 0.1)
	var land: float = 0.52
	k.curve(foot, "rotation", [[0, Vector3(-0.06, 0, 0)], [0.2, Vector3(-0.06, 0, 0), 2.6], [land, Vector3(PI * 0.49, 0, 0), 0.5], [land + 0.07, Vector3(PI * 0.455, 0, 0), 2.0], [land + 0.15, Vector3(PI * 0.49, 0, 0)]])
	k.curve(foot, "scale", [[0, Vector3(0.4, 0.02, 0.4), 0.5], [0.16, Vector3.ONE]])
	var tall: float = half * 2.0 - 0.15
	var trunk: Array[Vector3] = []
	for step: int in 12:
		var t: float = step / 11.0
		trunk.append(Vector3(0.09 * sin(t * 7.0), t * tall, 0.07 * sin(t * 5.0 + 1.0)))
	var parts: Array[MeshInstance3D] = [Blows.hook(k, "Trunk", trunk, 0.26, 0.09, bark, foot)]
	for index: int in 9:
		var from: Vector3 = trunk[3 + index % 8]
		var angle: float = index * 2.39996
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var limb: Array[Vector3] = []
		for step: int in 6:
			var t: float = step / 5.0
			limb.append(from + out * t * (0.85 - index * 0.04) + Vector3.UP * (0.5 * t * t) + Vector3(sin(t * 9.0 + index), 0, 0) * 0.05)
		parts.append(Blows.hook(k, "Limb" + str(index), limb, 0.085, 0.015, bark, foot))
	for part: MeshInstance3D in parts:
		k.param(part, "dissolve", [[0, 0.0], [0.95, 0.0], [1.6, 1.05]])
	for step: int in 4:
		var at: Vector3 = Vector3(0, 0, -half + tall * (0.3 + step * 0.22))
		k.emit("Slam" + str(step), 13, land, 0.9, Vector2(0.6, 1.2), Breaths.smoke(k, Color(0.2, 0.15, 0.12), Color(0.78, 0.66, 0.52), 0.7), {"from": "ring", "radius": 0.3, "offset": at + Vector3(0, 0.15, 0), "spread": 24.0, "speed": Vector2(0.4, 1.4), "radial": Vector2(1.4, 3.2), "damping": Vector2(3, 5), "scale": [[0, 0.4], [1, 1.35]]})
		k.emit("Twigs" + str(step), 9, land, 0.7, Vector2(0.14, 0.32), k.shader("glyph", Forms.glyphs(15, 1, bark)), {"radius": 0.3, "offset": at + Vector3(0, 0.25, 0), "spread": 55.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -11, 0), "turn": 500.0, "burst": 0.95, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	var scar: MeshInstance3D = k.mark("Scar", 1.1, Color(0.035, 0.028, 0.024), m["light"][1], 0.6, [[0, 0.0], [land, 0.0], [land + 0.02, 1.0], [1.4, 0.8], [1.85, 0.0]], [[0, 0.0], [land, 0.9], [land + 0.4, 0.0]], {"radial": 0.7, "cover": 0.8, "grain": 0.9})
	scar.scale = Vector3(0.7, 1, half * 0.95)
	k.emit("Rot", 30, 1.0, 0.8, Vector2(0.12, 0.3), k.motes(0, bark[1], bark[2], 0.9), {"from": "box", "box": Vector3(0.3, 0.1, half * 0.8), "radius": half * 0.6, "offset": Vector3(0, 0.3, 0), "direction": Vector3.UP, "spread": 30.0, "speed": Vector2(0.4, 1.3), "burst": 0.3, "scale": [[0, 1.0], [1, 0.0]]})

## Dark tendrils race along the floor side by side, rear up at the far end, clench and sink back.
static func creepers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	k.light("Glow", p[1], half * 1.6, Vector3(0, 0.8, 0), [[0, 0.0], [0.2, 1.8], [0.8, 1.0], [1.5, 0.0]])
	var random: RandomNumberGenerator = Styles.dice(look, 57)
	for index: int in 9:
		var side: float = (index - 4) * 0.12
		var far: float = half * (0.98 - index % 3 * 0.3)
		var turn: float = random.randf_range(0.0, TAU)
		var points: Array[Vector3] = []
		for step: int in 30:
			var t: float = step / 29.0
			var z: float = lerpf(-half + 0.2, far, minf(t * 1.12, 1.0))
			var up: float = maxf(0.0, t - 0.72) / 0.28
			points.append(Vector3(side + sin(t * half * 2.2 + turn) * 0.24 * (0.3 + t), 0.07 + 0.09 * absf(sin(t * half * 1.7 + turn)) + up * (0.95 + index % 3 * 0.2) - up * up * 0.35, z - up * up * 0.5))
		var at: float = index % 4 * 0.03
		var vine: MeshInstance3D = k.add("Tendril" + str(index), Blows.taper(points, 0.085, 0.02), k.shader("strand", {"dark": m["solid"][0], "mid": (m["solid"][1] as Color).darkened(0.25), "bright": p[1], "energy": 1.1}))
		k.param(vine, "head", [[0, 0.0], [at, 0.0, 0.7], [at + 0.42, 1.15]])
		k.param(vine, "dissolve", [[0, 0.0], [1.0 + at, 0.0], [1.6 + at, 1.05]])
	for step: int in 4:
		var way: float = -half + (step + 0.6) * half * 0.5
		k.emit("Wisps" + str(step), 9, 0.06 + step * 0.09, 0.9, Vector2(0.35, 0.8), Breaths.smoke(k, m["solid"][0], p[0], 0.6), {"radius": 0.4, "offset": Vector3(0, 0.2, way), "direction": Vector3(0, 0.6, 0.5), "spread": 40.0, "speed": Vector2(0.4, 1.3), "scale": [[0, 0.4], [1, 1.2]]})
		var stain: MeshInstance3D = k.mark("Stain" + str(step), 0.75, m["solid"][0], p[1], 1.0, [[0, 0.0], [0.08 + step * 0.09, 0.0], [0.14 + step * 0.09, 0.85], [1.3, 0.7], [1.8, 0.0]], [[0, 0.0], [0.1 + step * 0.09, 1.2], [0.7, 0.0]], {"cover": 0.8})
		stain.position.z = way

## One wave rolls out of the mouth of the cone, wider and higher as it goes, and breaks at the far edge.
static func roller(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	var wet: bool = m["matter"] == "liquid"
	k.pool("FloorLight", half * 1.2, p[1], p[1], 0.9, [[0, 0.0], [0.1, 1.0], [0.6, 0.7], [1.4, 0.0]])
	k.light("Glow", p[1], run, Vector3(0, 1.4, 0), [[0, 0.0], [0.1, 2.4], [0.7, 1.2], [1.4, 0.0]])
	var over: float = 0.62
	for row: int in 3:
		# One arc of the wave after the other, each a little behind the last.
		var start: float = row * 0.07
		for index: int in 11:
			var across: float = (index - 5) / 5.0
			var tall: float = [1.0, 0.72, 0.45][row] * (1.0 - absf(across) * 0.3) * (0.9 + 0.2 * (index % 2))
			var way: Vector3 = Vector3(sin(across * Breaths.SPREAD), 0, cos(across * Breaths.SPREAD))
			var near: Vector3 = Breaths.inside(half, 0.1, across)
			var stop: Vector3 = Breaths.inside(half, 0.94 - row * 0.1, across)
			var wide: float = run * Breaths.SPREAD * 0.2
			var back: Color = (m["solid"][0] as Color)
			var hump: MeshInstance3D = k.crystal("Hump%d%d" % [row, index], wide * 1.25, tall * 0.72, 900 + row * 40 + index * 7, {"dark": back.lerp(m["solid"][1], 0.25), "mid": m["solid"][1], "bright": p[2] if wet else m["solid"][2], "vein": 0.0, "rim": 0.45 if wet else 0.15}, 7, true)
			k.curve(hump, "position", [[0, near + Vector3.DOWN * 0.3], [start, near + Vector3.DOWN * 0.3, 0.8], [over + start, stop + Vector3.UP * tall * 0.3, 1.0], [over + start + 0.25, stop + way * 0.25 + Vector3.DOWN * tall * 0.6]])
			k.curve(hump, "scale", [[0, Styles.HIDDEN], [start, Vector3(0.25, 0.3, 0.6)], [over + start, Vector3.ONE], [over + start + 0.2, Vector3(1.1, 0.5, 1.2)], [over + start + 0.3, Styles.HIDDEN]])
			k.curve(hump, "rotation", [[start, Vector3(-0.5, atan2(way.x, way.z), 0)], [over + start, Vector3(0.7, atan2(way.x, way.z), 0)]])
	for step: int in 5:
		var along: float = 0.2 + step * 0.18
		var at: float = 0.06 + step * 0.12
		var wide: float = run * along * 0.5
		if wet:
			k.emit("Foam" + str(step), 26, at, 0.6, Vector2(0.12, 0.34), k.motes(0, p[1], p[2], 1.5), {"radius": wide * 0.7, "flatness": 0.8, "offset": Breaths.inside(half, along, 0.0) + Vector3(0, 0.75, 0), "direction": Vector3(0, 0.8, 1), "spread": 40.0, "speed": Vector2(1.5, 4.0), "gravity": Vector3(0, -9, 0), "burst": 0.7, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
		else:
			k.emit("Chips" + str(step), 14, at, 0.7, Vector2(0.14, 0.34), k.shader("glyph", Forms.glyphs(15, 1, m["solid"])), {"radius": wide * 0.7, "flatness": 0.8, "offset": Breaths.inside(half, along, 0.0) + Vector3(0, 0.3, 0), "spread": 40.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -10, 0), "turn": 500.0, "burst": 0.8, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
		var scar: MeshInstance3D = k.mark("Track" + str(step), 0.6 + wide * 0.6, m["solid"][0] if wet else Color(0.035, 0.028, 0.024), p[1], 0.8, [[0, 0.0], [at, 0.0], [at + 0.04, 0.85], [1.35, 0.7], [1.85, 0.0]], [[0, 0.0], [at + 0.02, 1.0], [at + 0.5, 0.0]], {"radial": 0.0 if wet else 0.7, "cover": 0.65, "grain": 0.9})
		scar.position += Breaths.inside(half, along, 0.0) * Vector3(1, 0, 1)
		scar.rotation.y = step * 1.3
	Shapes.dust(k, "Break", m["solid"][0] if wet else Blows.SHADE, p[2] if wet else Blows.DUST, over, half * 0.9, 30, 0.6)

## Wind goes out of the body on every side: long curls of it run round and outward, and the dust on the floor goes with them.
static func squall(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var reach: float = maxf(1.0, look["area"])
	Shapes.floor_light(k, m, reach * 1.3, 1.5, 0.8)
	for index: int in 3:
		Moves.ring(k, m, "Rim" + str(index), 0.12 + index * 0.3, index * 0.09, 0.3, reach * (1.25 - index * 0.12), 0.42, 0.08)
	for index: int in 9:
		var turn: float = index * TAU / 9.0
		var height: float = 0.25 + index % 3 * 0.5
		var at: float = 0.02 + index % 3 * 0.07
		var points: Array[Vector3] = []
		for step: int in 24:
			var t: float = step / 23.0
			var angle: float = turn + t * 2.3
			points.append(Vector3(cos(angle), 0, sin(angle)) * lerpf(0.3, reach * 1.3, t) + Vector3.UP * (height + t * 0.25))
		var curl: MeshInstance3D = k.add("Curl" + str(index), Shapes.tube(points, 0.06 - index % 3 * 0.012, 5), k.shader("strand", {"dark": p[0], "mid": p[1], "bright": p[2], "energy": 1.4}))
		k.param(curl, "head", [[0, 0.0], [at, 0.0, 0.6], [at + 0.32, 1.15]])
		k.param(curl, "dissolve", [[0, 0.0], [at + 0.22, 0.0], [at + 0.62, 1.05]])
	var dust: Dictionary = {"matter": "smoke", "light": p, "solid": Shapes.material("wind")["solid"]}
	Forms.puffs(k, dust, "Dirt", 34, 0.04, 0.8, Vector2(0.35, 0.8), {"from": "ring", "radius": 0.6, "inner": 0.3, "offset": Vector3(0, 0.15, 0), "spread": 12.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(2.6, 5.2) * reach, "damping": Vector2(4, 7), "burst": 0.7}, 0.45)
	k.emit("Lines", 26, 0.0, 0.4, Vector2(0.4, 0.9), k.motes(3, p[1], p[2], 1.8), {"from": "ring", "radius": 0.4, "offset": Vector3(0, 0.8, 0), "spread": 8.0, "speed": Vector2(0.1, 0.3), "radial": Vector2(6.0, 9.0), "damping": Vector2(9, 13), "stretch": 9.0, "spin": false, "burst": 0.6})

## A gale down a whole line: long curls of air wind round each other the length of it and the floor is swept behind them.
static func galeway(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	k.light("Glow", p[1], half * 1.6, Vector3(0, 1.4, 0), [[0, 0.0], [0.1, 2.2], [0.6, 1.2], [1.2, 0.0]])
	for index: int in 7:
		var at: float = index % 4 * 0.09
		var side: float = (index - 3) * 0.13
		var points: Array[Vector3] = []
		for step: int in 60:
			var t: float = step / 59.0
			var turn: float = t * TAU * (2.0 + index % 3 * 0.5) + index * 0.9
			var wide: float = 0.1 + 0.24 * smoothstep(0.0, 0.25, t)
			points.append(Vector3(side + cos(turn) * wide, 0.85 + sin(turn) * wide * 1.3, lerpf(-half + 0.2, half, t)))
		var curl: MeshInstance3D = k.add("Curl" + str(index), Shapes.tube(points, 0.055 - index % 3 * 0.012, 5), k.shader("strand", {"dark": p[0], "mid": p[1], "bright": p[2], "energy": 1.45}))
		k.param(curl, "head", [[0, 0.0], [at, 0.0], [at + 0.4, 1.15]])
		k.param(curl, "dissolve", [[0, 0.0], [at + 0.3, 0.0], [at + 0.75, 1.05]])
	var dust: Dictionary = {"matter": "smoke", "light": p, "solid": Shapes.material("wind")["solid"]}
	for step: int in 6:
		var share: float = (step + 0.5) / 6.0
		var at: float = 0.04 + share * 0.3
		var z: float = lerpf(-half, half, share)
		Forms.puffs(k, dust, "Dirt" + str(step), 9, at, 0.7, Vector2(0.4, 0.95), {"radius": 0.35, "offset": Vector3(0, 0.2, z), "direction": Vector3(0, 0.12, 1), "spread": 20.0, "speed": Vector2(2.5, 5.5), "damping": Vector2(4, 7), "burst": 0.5}, 0.42)
		k.emit("Lines" + str(step), 9, at, 0.34, Vector2(0.5, 1.1), k.motes(3, p[1], p[2], 1.8), {"radius": 0.4, "offset": Vector3(0, 0.9, z), "direction": Vector3(0, 0, 1), "spread": 4.0, "speed": Vector2(7.0, 11.0), "damping": Vector2(8, 12), "stretch": 11.0, "spin": false, "burst": 0.5})

## A wave of the sea runs the length of the cone, higher and wider as it goes, and falls on its face at the far edge.
static func breaker(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	k.pool("FloorLight", half * 1.2, p[1], p[1], 0.9, [[0, 0.0], [0.1, 1.0], [0.6, 0.7], [1.4, 0.0]])
	k.light("Glow", p[1], run, Vector3(0, 1.4, 0), [[0, 0.0], [0.1, 2.4], [0.7, 1.2], [1.4, 0.0]])
	var way: Node3D = Styles.pivot(k, "Way")
	way.rotation.y = -PI * 0.5
	var wide: float = run * 1.15
	var profile: Array[Vector2] = [Vector2(-1.3, 0.0), Vector2(-0.8, 0.16), Vector2(-0.4, 0.46), Vector2(-0.14, 0.78), Vector2(0.1, 0.96), Vector2(0.34, 1.0), Vector2(0.52, 0.88), Vector2(0.56, 0.68)]
	for index: int in 3:
		var tall: float = [1.75, 1.2, 0.75][index]
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for step: int in 24:
			for level: int in profile.size() - 1:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var t: float = (step + corner.x) / 24.0
					var line: Vector2 = profile[level + corner.y]
					var edge: float = (t - 0.5) * 2.0
					# The front bows the way the edge of the cone does.
					surface.set_uv(Vector2(t, (level + corner.y) / float(profile.size() - 1)))
					surface.add_vertex(Vector3(line.x * tall * 0.75 - edge * edge * run * 0.16, line.y * tall * (0.5 + 0.5 * sqrt(1.0 - edge * edge * 0.98)), edge * wide * 0.5))
		var sheet: MeshInstance3D = k.add("Wave" + str(index), surface.commit(), k.shader("surf", {"deep": m["solid"][0], "tint": m["solid"][1], "core": m["solid"][2], "across": wide, "clear": 0.12, "energy": 1.15}), way)
		var at: float = index * 0.13
		k.curve(sheet, "position", [[0, Vector3(-half + 1.1, 0, 0)], [at, Vector3(-half + 1.1, 0, 0), 0.85], [at + 0.72, Vector3(half * (0.98 - index * 0.16), 0, 0)]])
		k.curve(sheet, "scale", [[0, Vector3(0.4, 0.02, 0.14)], [at, Vector3(0.4, 0.25, 0.14)], [at + 0.5, Vector3(1.0, 1.0, 0.8)], [at + 0.62, Vector3(1.1, 1.06, 0.95)], [at + 0.82, Vector3(1.7, 0.05, 1.05), 1.8]])
		k.param(sheet, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.0], [at + 0.7, 1.0], [at + 0.84, 0.0]])
		k.param(sheet, "flow", [[0, 0.0], [1.2, 1.8]])
	for step: int in 5:
		var along: float = 0.2 + step * 0.18
		var at: float = 0.1 + step * 0.13
		k.emit("Foam" + str(step), 20, at, 0.6, Vector2(0.1, 0.28), k.motes(0, p[1], p[2], 1.5), {"radius": run * along * 0.36, "flatness": 0.85, "offset": Breaths.inside(half, along, 0.0) + Vector3(0, 0.5 + along, 0), "direction": Vector3(0, 0.7, 1), "spread": 34.0, "speed": Vector2(1.5, 4.0), "gravity": Vector3(0, -9, 0), "burst": 0.6, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})
	Forms.puffs(k, m, "Crash", 44, 0.7, 0.75, Vector2(0.5, 1.1), {"radius": half * 0.75, "flatness": 0.8, "offset": Vector3(0, 0.35, half * 0.75), "direction": Vector3(0, 0.9, 0.6), "spread": 40.0, "speed": Vector2(1.8, 4.4), "gravity": Vector3(0, -8, 0), "burst": 0.8}, 0.85)

## The floor folds up under the feet: square after square of it slides in from ahead and is trodden flat, so one step covers three.
static func floorfold(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.5, 1.5, 0.9)
	for index: int in 6:
		var at: float = 0.04 + index * 0.13
		var points: Array[Vector3] = []
		for corner: int in 5:
			var angle: float = PI * 0.25 + corner * PI * 0.5
			points.append(Vector3(cos(angle), 0, sin(angle)) * 0.7)
		var frame: MeshInstance3D = k.add("Square" + str(index), Shapes.tube(points, 0.022, 4), k.shader("strand", {"dark": p[0], "mid": p[1], "bright": p[2], "energy": 1.7, "head": 1.2}))
		k.curve(frame, "position", [[0, Vector3(1.1, 0.05, 1.1)], [at, Vector3(1.1, 0.05, 1.1), 0.5], [at + 0.26, Vector3(0, 0.34, 0)], [at + 0.4, Vector3(0, 0.05, 0)]])
		k.curve(frame, "rotation", [[0, Vector3(0, 0, 0)], [at, Vector3(0.9, 0, -0.9)], [at + 0.26, Vector3.ZERO]])
		k.curve(frame, "scale", [[0, Vector3.ONE * 0.001], [at, Vector3.ONE * 0.001], [at + 0.05, Vector3.ONE * 1.1], [at + 0.4, Vector3.ONE * 0.75], [at + 0.62, Vector3.ONE * 1.35]])
		k.param(frame, "dissolve", [[0, 0.0], [at + 0.4, 0.0], [at + 0.62, 1.05]])
	for foot: int in 3:
		k.emit("Tread" + str(foot), 10, 0.3 + foot * 0.26, 0.55, Vector2(0.08, 0.2), k.motes(2, p[1], p[2], 1.9), {"from": "ring", "radius": 0.4, "inner": 0.2, "offset": Vector3(0, 0.08, 0), "spread": 20.0, "speed": Vector2(0.5, 1.5), "radial": Vector2(0.6, 1.4), "burst": 0.8})

## A mouthful of camel spit: it wells up, bubbles round the lips and hangs off the chin in ropes.
static func cud(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["solid"]
	Shapes.floor_light(k, m, 1.0, 1.4, 0.6)
	var mouth: Vector3 = Vector3(0.2, 1.3, 0.2)
	k.emit("Splat", 24, 0.0, 0.7, Vector2(0.12, 0.34), k.motes(0, p[1], p[2], 1.2), {"radius": 0.1, "offset": mouth, "direction": Vector3(1, 0.8, 1), "spread": 70.0, "speed": Vector2(1.0, 2.6), "gravity": Vector3(0, -6, 0), "damping": Vector2(1, 2), "burst": 0.9})
	for bubble: int in 7:
		var froth: MeshInstance3D = k.halo("Froth" + str(bubble), 0.13 + bubble % 3 * 0.04, 0.0, p[1], p[2], 1.3, [[0, 0.0], [0.02 + bubble * 0.05, 1.3], [0.4 + bubble * 0.06, 1.1], [0.44 + bubble * 0.06, 0.0]], 1.3, 0.0, 0.3)
		froth.position = mouth + Vector3(cos(bubble * 2.4), sin(bubble * 1.7) * 0.8, -cos(bubble * 2.4)) * 0.13
	for rope: int in 5:
		var side: Vector3 = Vector3(0.7, 0, -0.7) * (rope - 2) * 0.09
		var long: float = 0.35 + rope * 37 % 4 * 0.13
		var at: float = 0.06 + rope * 0.05
		var points: Array[Vector3] = []
		for step: int in 10:
			points.append(mouth + side - Vector3(0, long * step / 9.0, 0) + Vector3(0.05, 0, 0.05) * sin(step * 0.7 + rope))
		var drip: MeshInstance3D = k.add("Rope" + str(rope), Shapes.tube(points, 0.05, 5, true), k.shader("strand", {"dark": p[0], "mid": p[1], "bright": p[2], "energy": 1.2}))
		k.param(drip, "head", [[0, 0.0], [at, 0.0], [at + 0.4, 1.2]])
		k.param(drip, "dissolve", [[0, 0.0], [0.85 + rope * 0.05, 0.0], [1.2 + rope * 0.05, 1.05]])
	k.emit("Steam", 9, 0.25, 0.8, Vector2(0.18, 0.4), k.motes(0, p[1], p[2], 0.7), {"radius": 0.15, "offset": mouth, "spread": 30.0, "direction": Vector3.UP, "speed": Vector2(0.3, 0.8), "burst": 0.4, "scale": [[0, 0.4], [1, 0.0]]})

## A ram made of force: two curled horns and a flat brow run in along the cast, hit, and the shock goes on through.
static func ram_horns(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.2, 0.9)
	var ram: Node3D = Styles.pivot(k, "Ram")
	k.curve(ram, "position", [[0, Vector3(0, 0.95, -2.3)], [0.16, Vector3(0, 0.95, -0.42), 1.8], [0.22, Vector3(0, 0.95, -0.34)], [0.32, Vector3(0, 1.0, -0.62), 0.6], [0.6, Vector3(0, 1.05, -0.7)]])
	k.curve(ram, "scale", [[0, Vector3.ONE * 0.7], [0.12, Vector3.ONE], [0.17, Vector3(1.25, 1.1, 0.7)], [0.27, Vector3.ONE], [0.6, Vector3.ONE * 1.1]])
	var parts: Array = []
	for side: int in 2:
		var way: float = side * 2.0 - 1.0
		var points: Array[Vector3] = []
		for step: int in 34:
			var t: float = step / 33.0
			var angle: float = 2.0 + t * TAU * 1.35
			points.append(Vector3(way * (0.16 + 0.42 * t), 0.12 + sin(angle) * 0.42 * (1.0 - t * 0.68), -0.22 + cos(angle) * 0.42 * (1.0 - t * 0.68)))
		parts.append(k.add("Horn%d" % side, Blows.taper(points, 0.15, 0.02), k.shader("crystal", {"dark": m["solid"][0], "mid": m["solid"][1], "bright": (m["solid"][1] as Color).lerp(m["solid"][2], 0.5), "vein": 0.1, "rim": 0.35}), ram))
		for ridge: int in 7:
			var at_point: int = 2 + ridge * 4
			var ahead: Vector3 = (points[at_point + 1] - points[at_point]).normalized()
			var over: Vector3 = ahead.cross(Vector3.RIGHT).normalized()
			var hoop: Array[Vector3] = []
			for corner: int in 11:
				hoop.append(points[at_point] + (Vector3.RIGHT * cos(corner * TAU / 10.0) + over * sin(corner * TAU / 10.0)) * (0.155 - at_point * 0.0037))
			parts.append(k.add("Ridge%d%d" % [side, ridge], Shapes.tube(hoop, 0.022, 4), k.shader("strand", {"dark": p[0], "mid": p[1], "bright": p[2], "energy": 1.2, "head": 1.2}), ram))
	var brow: SphereMesh = SphereMesh.new()
	brow.radius = 0.24
	brow.height = 0.62
	brow.radial_segments = 9
	brow.rings = 5
	parts.append(k.add("Brow", brow, k.shader("crystal", {"dark": m["solid"][0], "mid": m["solid"][1], "bright": (m["solid"][1] as Color).lerp(m["solid"][2], 0.5), "vein": 0.1, "rim": 0.35}), ram))
	for part: MeshInstance3D in parts:
		k.param(part, "dissolve", [[0, 0.7], [0.06, 0.0], [0.36, 0.0], [0.6, 1.05]])
	Staples.glint(k, m, "Butt", 2.0, 0.95, 0.16, 9.0)
	for ring: int in 3:
		var points: Array[Vector3] = []
		for step: int in 29:
			points.append(Vector3(cos(step * TAU / 28.0), sin(step * TAU / 28.0), 0) * 0.45)
		var shock: MeshInstance3D = k.add("Shock%d" % ring, Shapes.tube(points, 0.035 - ring * 0.007, 5), k.shader("strand", {"dark": p[0], "mid": p[1], "bright": p[2], "energy": 1.8, "head": 1.2}))
		var at: float = 0.16 + ring * 0.06
		k.curve(shock, "position", [[0, Vector3(0, 0.95, -0.1)], [at, Vector3(0, 0.95, -0.1), 0.5], [at + 0.34, Vector3(0, 0.95, 1.3 - ring * 0.3)]])
		k.curve(shock, "scale", [[0, Vector3.ONE * 0.001], [at, Vector3.ONE * 0.5, 0.5], [at + 0.34, Vector3.ONE * (1.9 - ring * 0.3)]])
		k.param(shock, "dissolve", [[0, 0.0], [at + 0.14, 0.0], [at + 0.36, 1.05]])
	k.emit("Lines", 22, 0.0, 0.35, Vector2(0.4, 0.9), k.motes(3, p[1], p[2], 1.8), {"radius": 0.4, "offset": Vector3(0, 0.95, -1.4), "direction": Vector3(0, 0, 1), "spread": 7.0, "speed": Vector2(5.0, 9.0), "damping": Vector2(8, 12), "stretch": 10.0, "spin": false, "burst": 0.6})
	Forms.puffs(k, {"matter": "smoke", "light": p, "solid": Shapes.material("wind")["solid"]}, "Dirt", 28, 0.16, 0.65, Vector2(0.3, 0.65), {"radius": 0.3, "offset": Vector3(0, 0.12, 0.1), "direction": Vector3(0, 0.15, 1), "spread": 30.0, "speed": Vector2(2.0, 5.5), "damping": Vector2(5, 9), "burst": 0.8}, 0.55)
