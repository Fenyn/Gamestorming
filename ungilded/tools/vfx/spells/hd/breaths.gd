extends RefCounted
## What the bigger monsters breathe, spit and burst into. Same contract as monsters.gd: a cone's middle is the origin and
## it runs along +z, a line starts at the origin, everything else is round the origin.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const WHITE: Color = Color(1, 1, 1)
const STONE: int = 15
const SKULL: int = 26
## Pale at the core and clear blue in the shade.
const ICE: Dictionary = {"dark": Color(0.1, 0.34, 0.72), "mid": Color(0.4, 0.72, 0.96), "bright": Color(0.92, 1.0, 1.0), "vein": 0.0, "rim": 0.5, "energy": 1.1}
## Half the angle of a cone, a little inside its edge.
const SPREAD: float = PI * 0.21

## A place in the cone: along 0 at the mouth, 1 at the far edge; across -1 to 1.
static func inside(half: float, along: float, across: float) -> Vector3:
	return Vector3(sin(across * SPREAD), 0, cos(across * SPREAD)) * half * 2.0 * along - Vector3(0, 0, half)

static func smoke(k: Kit, dark: Color, light: Color, opacity: float) -> ShaderMaterial:
	return k.shader("puff", {"ramp": Recipes.smoke_ramp(dark, light), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": opacity})

## Boulders pour out of the mouth, bounce down the cone and lie where they stop, in front of a rolling bank of dust.
static func avalanche(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var half: float = look["area"]
	var run: float = half * 2.0
	var mouth: Vector3 = Vector3(0, 1.3, -half + 0.2)
	k.pool("FloorLight", half * 1.2, m["light"][1], m["light"][1], 0.7, [[0, 0.0], [0.08, 1.0], [0.6, 0.6], [1.5, 0.0]])
	k.light("Glow", m["light"][1], half * 2.0, Vector3(0, 1.6, -half * 0.4), [[0, 0.0], [0.06, 2.0], [0.6, 0.8], [1.3, 0.0]])
	var random: RandomNumberGenerator = Styles.dice(look, 81)
	for index: int in 19:
		var wave: int = index % 4
		# Few big ones, many small ones.
		var big: float = [0.62, 0.3, 0.44, 0.24][wave] * random.randf_range(0.9, 1.12) * float(look.get("grit", 1.0))
		var along: float = clampf(0.42 + (index % 7) * 0.09 + random.randf_range(-0.04, 0.04), 0.3, 0.98)
		var across: float = sin(index * 2.39996) * 0.95
		var stop: Vector3 = inside(half, along, across) + Vector3.UP * big * 0.72
		var start: float = 0.02 + index * 0.02
		var land: float = start + 0.16 + along * 0.1
		var rest: float = land + 0.3 + along * 0.1
		var first: Vector3 = mouth.lerp(stop, 0.55)
		first.y = big
		var second: Vector3 = mouth.lerp(stop, 0.84)
		second.y = big
		var tone: float = random.randf_range(0.8, 1.12)
		# Few big flat faces, wider than tall. No two are cut alike.
		var ball: MeshInstance3D = k.crystal("Rock" + str(index), big * 1.75, big * 1.05, 200 + index * 7, {"dark": Color(0.13, 0.1, 0.085) * tone, "mid": Color(0.47, 0.38, 0.29) * tone, "bright": Color(0.86, 0.73, 0.56) * tone, "vein": 0.0, "rim": 0.12}, 6 + index % 3, true)
		k.curve(ball, "position", [[0, mouth], [start, mouth, 0.8], [land, first], [land + 0.09, first.lerp(second, 0.5) + Vector3.UP * (0.55 + big * 0.5), 1.6], [land + 0.2, second], [rest - 0.05, second.lerp(stop, 0.7) + Vector3.UP * 0.14], [rest, stop]])
		var turns: float = run * along / big
		k.curve(ball, "rotation", [[start, Vector3.ZERO], [rest, Vector3(minf(turns, 14.0), across * 2.0, random.randf_range(-2.5, 2.5))]])
		k.curve(ball, "scale", [[0, Styles.HIDDEN], [start - 0.01, Styles.HIDDEN], [start, Vector3.ONE * 0.05], [lerpf(start, land, 0.45), Vector3.ONE * 0.14], [land, Vector3.ONE]])
		k.param(ball, "dissolve", [[0, 0.0], [1.45, 0.0], [1.9, 1.05]])
	var dust: ShaderMaterial = smoke(k, Color(0.2, 0.15, 0.12), Color(0.8, 0.68, 0.53), 0.72)
	k.emit("Bank", 40, 0.02, 0.8, Vector2(0.9, 1.7), dust, {"radius": 0.3, "offset": mouth - Vector3(0, 0.5, 0), "direction": Vector3(0, -0.02, 1), "spread": 34.0, "flatness": 0.7, "speed": Vector2(0.9, 1.9) * run, "damping": Vector2(0.8, 1.3) * run, "burst": 0.5, "scale": [[0, 0.2], [0.4, 1.0], [1, 1.4]]})
	for step: int in 4:
		var way: float = 0.3 + step * 0.21
		k.emit("Kick" + str(step), 12, 0.16 + step * 0.09, 0.95, Vector2(0.7, 1.35), dust, {"from": "ring", "radius": 0.5 + step * 0.5, "offset": inside(half, way, 0.0) + Vector3(0, 0.15, 0), "spread": 30.0, "speed": Vector2(0.5, 1.5), "scale": [[0, 0.3], [0.3, 1.0], [1, 1.35]]})
		var scar: MeshInstance3D = k.mark("Scar" + str(step), 0.9 + step * 0.42, Color(0.035, 0.028, 0.024), Color(1.0, 0.6, 0.25), 0.7, [[0, 0.0], [0.16 + step * 0.09, 0.0], [0.2 + step * 0.09, 0.9], [1.5, 0.8], [1.9, 0.0]], [[0, 0.0], [0.18 + step * 0.09, 0.9], [0.6, 0.0]], {"radial": 0.5, "cover": 0.8, "grain": 1.0})
		scar.position += inside(half, way, 0.0) * Vector3(1, 0, 1)
		scar.rotation.y = step * 1.7
	k.emit("Chips", 54, 0.05, 0.75, Vector2(0.14, 0.34), k.shader("glyph", Forms.glyphs(STONE, 1, m["solid"])), {"radius": 0.25, "offset": mouth, "direction": Vector3(0, 0.12, 1), "spread": 34.0, "speed": Vector2(0.9, 2.0) * run, "gravity": Vector3(0, -9, 0), "turn": 500.0, "burst": 0.4, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})

## One hard stream runs down the whole line. The floor under it smokes.
static func jet(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var length: float = look["length"]
	var random: RandomNumberGenerator = Styles.dice(look, 82)
	k.light("Glow", p[1], length * 0.9, Vector3(0, 1.4, length * 0.35), [[0, 0.0], [0.1, 3.0], [0.7, 1.8], [1.4, 0.0]])
	# Lumps of liquid in a rush, thick at the mouth and torn at the far end, with threads of it winding round.
	var mouth: Vector3 = Vector3(0, 0.95, -0.35)
	var down: Vector3 = Vector3(0, -0.055, 1)
	var wet: ShaderMaterial = k.shader("puff", {"ramp": Recipes.smoke_ramp(m["solid"][0], (m["solid"][2] as Color).lerp(p[1], 0.2)), "energy": 1.25, "additive": 0.0, "erode_start": 0.55, "noise_scale": 0.45, "roughness_amount": 1.0, "opacity": 1.0, "cooling": 0.2})
	k.emit("Rush", int(118 * float(look.get("flow", 1.0))), 0.0, 0.36, Vector2(0.44, 0.7), wet, {"radius": 0.07, "offset": mouth, "direction": down, "spread": 1.5, "speed": Vector2(2.4, 3.1) * length, "burst": 0.0, "scale": [[0, 0.55], [0.5, 0.9], [1, 1.35]]})
	k.emit("Core", 34, 0.0, 0.3, Vector2(0.9, 1.7), k.motes(3, p[1], p[2], 1.7), {"radius": 0.06, "offset": mouth + Vector3.UP * 0.04, "direction": down, "spread": 1.2, "speed": Vector2(3.0, 3.5) * length, "stretch": 9.0, "spin": false, "burst": 0.0, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.2]]})
	k.emit("Drops", 30, 0.0, 0.42, Vector2(0.1, 0.24), k.motes(0, p[1], p[2], 1.8), {"radius": 0.1, "offset": mouth, "direction": down + Vector3.UP * 0.08, "spread": 6.0, "speed": Vector2(1.4, 2.5) * length, "gravity": Vector3(0, -7, 0), "stretch": 2.4, "spin": false, "burst": 0.0, "scale": [[0, 1.0], [0.85, 0.8], [1, 0.0]]})
	for index: int in 2:
		var points: Array[Vector3] = []
		for step: int in 49:
			var t: float = step / 48.0
			var wide: float = 0.06 + t * 0.2 + 0.05 * sin(t * 21.0 + index * 2.0)
			var turn: float = t * 13.0 + index * TAU / 2.0
			points.append(mouth + Vector3(cos(turn) * wide, sin(turn) * wide * 0.8 - t * 0.7, t * length))
		Styles.cord(k, "Thread" + str(index), points, 0.03, m["solid"], 0.01 + index * 0.03, 0.22, 0.3 + index * 0.05, {"energy": 1.3})
	for step: int in 8:
		var share: float = (step + 0.5) / 8.0
		var at: float = 0.05 + share * 0.17
		var here: Node3D = Monsters.even(k, "Wet" + str(step))
		here.position = Vector3(0, 0, share * length)
		k.emit("Spray", 10, at, 0.55, Vector2(0.1, 0.28), k.motes(0, p[1], p[2], 1.8), {"radius": 0.15, "offset": Vector3(0, 0.9 - share * 0.7, 0), "direction": Vector3(0, 0.6, 0.6), "spread": 60.0, "speed": Vector2(1.6, 4.2), "gravity": Vector3(0, -10, 0), "burst": 0.3, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]}, here)
		k.emit("Fume", 7, at + 0.2, 1.15, Vector2(0.55, 1.15), smoke(k, (m["solid"][0] as Color) * 0.9, (m["solid"][1] as Color).lerp(p[1], 0.35), 0.5), {"radius": 0.35, "offset": Vector3(0, 0.15, 0), "direction": Vector3.UP, "spread": 24.0, "speed": Vector2(0.4, 1.2), "burst": 0.2, "scale": [[0, 0.3], [0.4, 1.0], [1, 1.3]]}, here)
		for side: int in 2:
			Monsters.splat(k, m, "Splat%d%d" % [step, side], Vector3((side - 0.5) * random.randf_range(0.2, 0.7), 0, (share + side * 0.05) * length), random.randf_range(0.5, 0.85), at + 0.04, 1.85)
		k.pool("Lit" + str(step), 1.0, p[1], p[1], 1.0, [[0, 0.0], [at, 0.0], [at + 0.04, 1.2], [0.8, 0.8], [1.5, 0.0]]).position.z = share * length
	# It breaks where it ends.
	var end: Node3D = Monsters.even(k, "End")
	end.position = Vector3(0, 0, length - 0.3)
	Feats.spark(k, m, "Break", 2.2, 0.3, 0.2, 11.0)
	k.hang(k.root.get_node("Break"), end)
	Forms.puffs(k, m, "Crown", 26, 0.2, 0.6, Vector2(0.4, 0.9), {"radius": 0.2, "offset": Vector3(0, 0.2, 0), "spread": 50.0, "speed": Vector2(2.4, 4.8), "gravity": Vector3(0, -9, 0), "burst": 0.7}, 0.95)
	k.hang(k.root.get_node("Crown"), end)

## Cold air rolls out in a bank with snow driven through it, and rime creeps after it over the floor.
static func blizzard(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	var fit: float = minf(1.0, half / 3.0)
	var mouth: Vector3 = Vector3(0, 1.1, -half + 0.3)
	k.pool("FloorLight", half * 1.3, p[1], p[2], 1.2, [[0, 0.0], [0.15, 1.1], [0.8, 0.7], [1.6, 0.0]])
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.4), half * 2.4, Vector3(0, 1.3, 0), [[0, 0.0], [0.12, 2.8], [0.7, 1.4], [1.4, 0.0]])
	k.halo("Mouth", 0.7, 0.0, p[1], p[2], 1.4, [[0, 1.3], [0.45, 1.0], [0.7, 0.0]], 2.2, 0.5, 0.7).position = mouth
	Forms.puffs(k, m, "Stream", int(38 * fit) + 8, 0.0, 0.7, Vector2(0.7, 1.5) * sqrt(fit), {"radius": 0.1, "offset": mouth, "direction": Vector3(0, -0.08, 1), "spread": 24.0, "speed": Vector2(1.2, 1.8) * run, "damping": Vector2(0.3, 0.7) * run, "burst": 0.45, "scale": [[0, 0.2], [0.4, 0.8], [1, 1.35]]}, 0.7)
	for stage: int in 3:
		Forms.puffs(k, Shapes.material("mist"), "Bank" + str(stage), int((12 + stage * 7) * fit) + 3, 0.12 + stage * 0.1, 1.1, Vector2(0.8, 1.6) * sqrt(fit), {"radius": (0.35 + stage * 0.55) * fit, "offset": inside(half, 0.35 + stage * 0.25, 0.0) + Vector3(0, 0.35, 0), "direction": Vector3(0, 0.15, 1), "spread": 34.0, "speed": Vector2(0.5, 1.7), "burst": 0.8}, 0.42)
		var rime: MeshInstance3D = k.mark("Rime" + str(stage), (0.8 + stage * 0.62) * (0.4 + 0.6 * fit), Color(0.62, 0.84, 0.96), p[1], 0.9, [[0, 0.0], [0.16 + stage * 0.1, 0.0], [0.34 + stage * 0.1, 0.85], [1.4, 0.8], [1.9, 0.0]], [[0, 0.0], [0.2 + stage * 0.1, 0.9], [1.0, 0.0]], {"cover": 0.6, "grain": 0.8, "radial": 0.6})
		rime.position += inside(half, 0.27 + stage * 0.26, 0.0) * Vector3(1, 0, 1)
		rime.rotation.y = stage * 2.1
	# The wind bends as it goes out, first to one side and then the other.
	for index: int in 9:
		var across: float = (index - 4) / 4.4
		var points: Array[Vector3] = []
		for step: int in 17:
			var t: float = step / 16.0
			points.append(inside(half, t, across + 0.14 * sin(t * 6.0 + index * 1.9)) + Vector3.UP * (1.1 * (1.0 - t) + 0.3 + 0.18 * sin(t * 8.0 + index)))
		Styles.cord(k, "Gust" + str(index), points, 0.03 if index % 2 == 0 else 0.045, p, 0.02 + (index * 4 % 9) * 0.05, 0.28, 0.3 + (index * 4 % 9) * 0.05, {"energy": 1.2})
	k.emit("Snow", int(80 * fit) + 14, 0.0, 0.85, Vector2(0.07, 0.17), k.motes(0, WHITE, WHITE, 1.3), {"radius": 0.25, "offset": mouth, "direction": Vector3(0, 0.02, 1), "spread": 25.0, "speed": Vector2(0.9, 2.0) * run, "damping": Vector2(0.4, 1.0) * run, "turbulence": 1.6, "gravity": Vector3(0, -0.8, 0), "burst": 0.3, "scale": [[0, 0.8], [0.8, 1.0], [1, 0.0]]})
	k.emit("Rush", int(34 * fit) + 8, 0.0, 0.42, Vector2(0.6, 1.3), k.motes(3, p[1], p[2], 2.2), {"radius": 0.1, "offset": mouth, "direction": Vector3(0, -0.03, 1), "spread": 23.0, "speed": Vector2(1.7, 2.5) * run, "stretch": 9.0, "spin": false, "burst": 0.4})
	k.emit("Settle", int(34 * fit) + 8, 0.6, 1.2, Vector2(0.06, 0.14), k.motes(1, p[1], WHITE, 1.7, 0.5), {"from": "ring", "radius": half * 0.8, "offset": Vector3(0, 1.0, half * 0.25), "spread": 40.0, "speed": Vector2(0.1, 0.5), "gravity": Vector3(0, -0.9, 0), "burst": 0.4})

## The breath is wet. It freezes where it lands: teeth of ice stand up row by row, taller the further out.
static func rime(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var half: float = look["area"]
	blizzard(k, m, look)
	var random: RandomNumberGenerator = Styles.dice(look, 83)
	var number: int = 0
	for row: int in 4:
		for place: int in row + 2:
			var across: float = (float(place) / (row + 1) - 0.5) * 1.9 + random.randf_range(-0.08, 0.08)
			var tall: float = (0.45 + row * 0.26) * random.randf_range(0.8, 1.2)
			var spot: Vector3 = inside(half, 0.26 + row * 0.225, across)
			for twin: int in 2:
				var size: float = tall if twin == 0 else tall * 0.55
				var spike: MeshInstance3D = k.crystal("Ice" + str(number), size, size * 0.21, 420 + number, ICE, 5)
				spike.position = spot + Vector3(twin * 0.2, 0, twin * -0.12)
				# They lean the way the breath blew.
				spike.rotation = Vector3(0.38 + twin * 0.2, across * SPREAD, random.randf_range(-0.25, 0.25))
				var at: float = 0.26 + row * 0.085 + random.randf_range(0.0, 0.03)
				k.curve(spike, "scale", [[0, Styles.HIDDEN], [at, Vector3(0.5, 0.02, 0.5), 0.4], [at + 0.08, Vector3(0.9, 1.25, 0.9)], [at + 0.15, Vector3.ONE]])
				k.param(spike, "dissolve", [[0, 0.0], [1.4, 0.0], [1.8, 1.05]])
				number += 1
		k.emit("Crack" + str(row), 10, 0.27 + row * 0.085, 0.5, Vector2(0.1, 0.24), k.motes(2, m["light"][1], WHITE, 1.9), {"from": "ring", "radius": 0.4 + row * 0.25, "offset": inside(half, 0.26 + row * 0.225, 0.0) + Vector3(0, 0.2, 0), "spread": 40.0, "speed": Vector2(1.6, 3.8), "gravity": Vector3(0, -9, 0), "turn": 300.0, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})

## A dead knight's blast: black light in hard rays from the hand, a wave across them, and frost in the cracks after.
static func ruin(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var cold: Dictionary = Shapes.material("frost")
	var p: Array = cold["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	var hand: Vector3 = Vector3(0, 1.1, -half + 0.35)
	k.pool("FloorLight", half * 1.3, p[1], p[1], 1.3, [[0, 0.0], [0.1, 1.4], [0.5, 0.7], [1.3, 0.0]])
	k.light("Glow", p[1], half * 2.4, Vector3(0, 1.2, 0), [[0, 0.0], [0.06, 3.6], [0.5, 1.6], [1.1, 0.0]])
	Feats.spark(k, cold, "Burst", 2.8, 0.0, 0.0, 13.0)
	(k.root.get_node("Burst") as Node3D).position = hand
	var random: RandomNumberGenerator = Styles.dice(look, 84)
	for index: int in 9:
		var across: float = (index - 4) / 4.0
		var far: float = random.randf_range(0.86, 1.0)
		var tip: Vector3 = inside(half, far, across) + Vector3.UP * (0.25 + (index % 3) * 0.3)
		var points: Array[Vector3] = Styles.jagged(hand, tip, 9, 0.12, random)
		var at: float = absf(across) * 0.05
		var dark: bool = index % 2 == 1
		Styles.cord(k, "Ray" + str(index), points, 0.1 if dark else 0.13, [Color(0.02, 0.01, 0.05), Color(0.1, 0.06, 0.24), p[1]] if dark else cold["solid"], at, 0.12, 0.42 + absf(across) * 0.08, {"energy": 1.0 if dark else 1.7})
	for index: int in 3:
		var arc: MeshInstance3D = k.band("Front" + str(index), 1.0, 0.12 - index * 0.025, p[1], p[2], 1.7, {"taper": 0.7, "breakup": 0.45, "along_scale": 4.0, "cover": 0.6, "hard": 0.7, "edge": 0.4}, PI * 0.44)
		var at: float = 0.02 + index * 0.11
		arc.rotation.y = -PI * 0.28
		k.curve(arc, "position", [[at, Vector3(0, 0.9, -half)], [at + 0.36, Vector3(0, 0.12 + index * 0.25, -half)]])
		k.curve(arc, "scale", [[at, Vector3.ONE * 0.4, 0.7], [at + 0.36, Vector3.ONE * run]])
		k.param(arc, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.2], [at + 0.28, 0.8], [at + 0.38, 0.0]])
	for stage: int in 3:
		var scar: MeshInstance3D = k.mark("Blight" + str(stage), 0.9 + stage * 0.6, Color(0.015, 0.015, 0.035), p[1], 1.4, [[0, 0.0], [0.06 + stage * 0.05, 0.0], [0.1 + stage * 0.05, 0.95], [1.4, 0.85], [1.85, 0.0]], [[0, 0.0], [0.08 + stage * 0.05, 1.5], [0.6, 0.7], [1.5, 0.0]], {"radial": 0.9, "cover": 0.85, "grain": 1.3})
		scar.position += inside(half, 0.25 + stage * 0.27, 0.0) * Vector3(1, 0, 1)
		scar.rotation.y = stage * 1.9
	var skull: MeshInstance3D = k.add("Skull", Styles.quad(Vector2.ONE * 1.5), k.shader("glyph", Forms.glyphs(SKULL, 1, cold["solid"], 0.5, {"energy": 1.5, "camera_pull": 0.5})))
	k.curve(skull, "position", [[0, hand], [0.05, hand, 0.7], [0.5, inside(half, 0.72, 0.0) + Vector3.UP * 1.3]])
	k.curve(skull, "scale", [[0, Styles.HIDDEN], [0.05, Vector3.ONE * 0.3], [0.32, Vector3.ONE], [0.5, Vector3.ONE * 1.35]])
	k.param(skull, "amount", [[0, 0.0], [0.05, 1.0], [0.34, 0.9], [0.52, 0.0]])
	Forms.puffs(k, Shapes.material("shadow"), "Dark", 44, 0.0, 0.8, Vector2(0.6, 1.3), {"radius": 0.15, "offset": hand, "direction": Vector3(0, -0.05, 1), "spread": 24.0, "speed": Vector2(1.2, 2.0) * run, "damping": Vector2(0.8, 1.4) * run, "burst": 0.6}, 0.7)
	k.emit("Rush", 44, 0.0, 0.36, Vector2(0.7, 1.5), k.motes(3, p[1], p[2], 2.4), {"radius": 0.1, "offset": hand, "direction": Vector3(0, 0, 1), "spread": 24.0, "speed": Vector2(2.0, 3.0) * run, "stretch": 11.0, "spin": false, "burst": 0.7})
	k.emit("Ash", 36, 0.3, 1.2, Vector2(0.06, 0.16), k.motes(2, p[1], p[2], 1.6, 0.4), {"from": "ring", "radius": half * 0.8, "offset": Vector3(0, 0.3, half * 0.2), "spread": 30.0, "speed": Vector2(0.3, 1.1), "turbulence": 1.0, "burst": 0.4})
