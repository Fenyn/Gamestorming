extends RefCounted
## Sand, mist, gas and fire that fill a place. Same contract as breaths.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
const Breaths = preload("res://tools/vfx/spells/hd/breaths.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const SAND: Array = [Color(0.3, 0.19, 0.09), Color(0.93, 0.76, 0.48)]

## Long curved strokes wound round a middle that turns, the way a small whirlwind is drawn.
static func whirl(k: Kit, label: String, hue: Array, count: int, radius: float, tall: float, at: float, gone: float, spin: float, thick: float = 1.0) -> void:
	var turn: Node3D = Styles.pivot(k, label)
	k.curve(turn, "rotation", [[0, Vector3.ZERO, 0.8], [1.9, Vector3(0, -spin, 0)]])
	for index: int in count:
		var points: Array[Vector3] = []
		var from: float = index * 2.39996
		var lift: float = 0.1 + (index % 5) / 4.0 * tall * 0.75
		var out: float = radius * (0.5 + 0.5 * (index % 4) / 3.0)
		for step: int in 17:
			var t: float = step / 16.0
			points.append(Vector3(cos(from + t * 1.5), 0, sin(from + t * 1.5)) * out * (0.82 + t * 0.24) + Vector3.UP * (lift + t * tall * 0.3))
		Styles.cord(k, "Stroke" + str(index), points, (0.05 + (index % 3) * 0.045) * thick, hue, at + (index % 6) * 0.05, 0.3, gone + (index % 4) * 0.08, {"energy": 1.05}, turn)

## Hot sand blown the length of the cone and past the edge of the board. The front stands up like a wall.
static func sandblast(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var half: float = look["area"]
	var run: float = half * 2.0
	var hot: Array = Shapes.material("fire")["light"]
	var mouth: Vector3 = Vector3(0, 1.15, -half + 0.3)
	k.light("Glow", hot[1], 11.0, Vector3(0, 1.4, -half + 3.0), [[0, 0.0], [0.1, 3.2], [0.7, 2.0], [1.4, 0.0]])
	k.halo("Mouth", 0.8, 0.0, hot[1], hot[2], 1.5, [[0, 1.3], [0.6, 1.0], [0.85, 0.0]], 2.2, 0.6, 0.7).position = mouth
	var sand: ShaderMaterial = Breaths.smoke(k, SAND[0], SAND[1], 0.78)
	k.emit("Stream", 44, 0.0, 0.85, Vector2(0.9, 1.7), sand, {"radius": 0.1, "offset": mouth, "direction": Vector3(0, -0.04, 1), "spread": 23.0, "flatness": 0.5, "speed": Vector2(0.7, 1.35) * run, "burst": 0.35, "scale": [[0, 0.15], [0.35, 0.9], [1, 1.5]]})
	for stage: int in 4:
		var way: float = 0.12 + stage * 0.13
		var at: float = 0.08 + stage * 0.08
		k.emit("Wall" + str(stage), 12 + stage * 4, at, 1.0, Vector2(1.0, 1.9), sand, {"radius": 0.4 + stage * 0.55, "offset": Breaths.inside(half, way, 0.0) + Vector3(0, 0.6, 0), "direction": Vector3(0, 0.2, 1), "spread": 26.0, "speed": Vector2(1.6, 4.2), "burst": 0.7, "scale": [[0, 0.3], [0.3, 1.0], [1, 1.35]]})
		k.pool("Lit" + str(stage), 1.3 + stage * 0.6, hot[1], hot[1], 1.3, [[0, 0.0], [at, 0.0], [at + 0.06, 1.2], [0.7, 0.8], [1.4, 0.0]]).position += Breaths.inside(half, way, 0.0) * Vector3(1, 0, 1)
		var scour: MeshInstance3D = k.mark("Scour" + str(stage), 1.1 + stage * 0.6, Color(0.24, 0.14, 0.06), hot[1], 1.3, [[0, 0.0], [at, 0.0], [at + 0.1, 0.8], [1.4, 0.7], [1.9, 0.0]], [[0, 0.0], [at + 0.05, 1.2], [1.0, 0.0]], {"radial": 0.7, "cover": 0.7, "grain": 1.1})
		scour.position += Breaths.inside(half, way, 0.0) * Vector3(1, 0, 1)
		scour.rotation.y = stage * 2.3
	for index: int in 13:
		var across: float = (index - 6) / 6.6
		var points: Array[Vector3] = []
		for step: int in 17:
			var t: float = step / 16.0
			points.append(Breaths.inside(half, 0.03 + t * 0.72, across + 0.05 * sin(t * 9.0 + index)) + Vector3.UP * (1.1 * (1.0 - t) + 0.25 + (index % 3) * 0.35 * t))
		var at: float = 0.02 + (index * 5 % 13) * 0.045
		Styles.cord(k, "Lash" + str(index), points, 0.035 + (index % 2) * 0.02, [hot[0], hot[1], hot[2]] if index % 3 == 0 else m["solid"], at, 0.22, at + 0.24, {"energy": 1.3})
	k.emit("Grit", 70, 0.0, 0.6, Vector2(0.4, 1.0), k.motes(3, m["light"][1], m["light"][2], 1.8), {"radius": 0.12, "offset": mouth, "direction": Vector3(0, -0.03, 1), "spread": 24.0, "speed": Vector2(0.9, 1.7) * run, "stretch": 12.0, "spin": false, "burst": 0.15})
	k.emit("Embers", 34, 0.05, 0.9, Vector2(0.07, 0.17), k.motes(0, hot[1], hot[2], 2.4, 0.4), {"radius": 0.2, "offset": mouth, "direction": Vector3(0, 0.05, 1), "spread": 26.0, "speed": Vector2(0.4, 0.9) * run, "turbulence": 1.4, "burst": 0.2})

## The ball of sand bursts and goes on turning where it broke.
static func sandburst(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	k.pool("FloorLight", area * 1.2, p[1], p[1], 0.9, [[0, 0.0], [0.05, 1.3], [0.7, 0.7], [1.8, 0.0]])
	k.light("Glow", p[1], area * 2.0, Vector3(0, 1.4, 0), [[0, 0.0], [0.04, 2.6], [0.7, 1.2], [1.7, 0.0]])
	Feats.spark(k, m, "Burst", 3.0, 0.7, 0.0, 13.0)
	Moves.ring(k, m, "Shock", 0.08, 0.0, 0.4, area, 0.42, 0.16)
	var sand: ShaderMaterial = Breaths.smoke(k, SAND[0], SAND[1], 0.66)
	k.emit("Blow", 30, 0.0, 0.8, Vector2(0.8, 1.7), sand, {"radius": 0.4, "offset": Vector3(0, 0.6, 0), "spread": 90.0, "flatness": 0.5, "speed": Vector2(2.5, 6.0), "damping": Vector2(5, 8), "scale": [[0, 0.3], [0.3, 1.0], [1, 1.4]]})
	for layer: int in 3:
		k.emit("Roll" + str(layer), 22, 0.1 + layer * 0.1, 1.5, Vector2(0.8, 1.6), sand, {"from": "ring", "radius": area * (1.0 - layer * 0.12), "inner": area * (0.45 - layer * 0.1), "height": 0.3, "offset": Vector3(0, 0.3 + layer * 0.6, 0), "spread": 24.0, "speed": Vector2(0.2, 0.8), "turbulence": 1.0, "burst": 0.7, "scale": [[0, 0.3], [0.2, 1.0], [0.8, 1.15], [1, 0.7]]})
	whirl(k, "Whirl", m["solid"], 14, area, 2.1, 0.04, 1.25, 9.0)
	whirl(k, "Pale", [p[1], p[2], p[2]], 6, area * 0.8, 2.3, 0.1, 1.15, 13.0, 0.45)
	k.emit("Grit", 60, 0.05, 1.1, Vector2(0.05, 0.13), k.motes(2, p[1], p[2], 1.5), {"from": "ring", "radius": area * 0.9, "inner": 0.4, "offset": Vector3(0, 0.6, 0), "spread": 70.0, "speed": Vector2(1.0, 3.2), "turbulence": 2.0, "burst": 0.3, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})
	k.mark("Scour", area * 1.02, Color(0.3, 0.19, 0.09), p[1], 0.7, [[0, 0.0], [0.05, 0.8], [1.4, 0.7], [1.9, 0.0]], [[0, 0.0], [0.05, 1.0], [0.7, 0.0]], {"radial": 0.6, "cover": 0.6, "grain": 1.2})

## A ball of ice water bursts into mist. The floor freezes over in sheets as it rolls out.
static func mistburst(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	k.pool("FloorLight", area * 1.15, p[1], p[2], 1.1, [[0, 0.0], [0.04, 1.5], [0.7, 0.7], [1.8, 0.0]])
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.4), area * 2.0, Vector3(0, 1.4, 0), [[0, 0.0], [0.03, 3.4], [0.7, 1.4], [1.7, 0.0]])
	Feats.spark(k, m, "Burst", 3.4, 0.8, 0.0, 11.0)
	for index: int in 2:
		Moves.ring(k, m, "Shock" + str(index), 0.08 + index * 0.5, index * 0.06, 0.4, area * (1.0 - index * 0.3), 0.44, 0.14)
	var mist: Dictionary = Shapes.material("mist")
	Forms.puffs(k, m, "Blow", 30, 0.0, 0.8, Vector2(0.8, 1.6), {"radius": 0.4, "offset": Vector3(0, 0.7, 0), "spread": 90.0, "flatness": 0.55, "speed": Vector2(3.0, 7.0), "damping": Vector2(5, 8)}, 0.6)
	for ring: int in 3:
		Forms.puffs(k, mist, "Roll" + str(ring), 16 + ring * 8, 0.08 + ring * 0.09, 1.5, Vector2(0.9, 1.7), {"from": "ring", "radius": area * (0.34 + ring * 0.29), "inner": area * (0.1 + ring * 0.26), "offset": Vector3(0, 0.3, 0), "spread": 16.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(0.4, 1.2), "burst": 0.8, "scale": [[0, 0.25], [0.25, 1.0], [0.8, 1.2], [1, 0.8]]}, 0.42)
	var spots: Array[Vector3] = Styles.spots(area, 11)
	for index: int in spots.size():
		var at: float = 0.06 + spots[index].length() / area * 0.32
		var sheet: MeshInstance3D = k.mark("Sheet" + str(index), 0.95 + (index % 3) * 0.22, Color(0.6, 0.83, 0.96), p[2], 0.9, [[0, 0.0], [at, 0.0], [at + 0.14, 0.9], [1.5, 0.85], [1.92, 0.0]], [[0, 0.0], [at, 1.3], [at + 0.4, 0.2], [1.4, 0.0]], {"cover": 0.72, "grain": 0.5})
		sheet.position += spots[index]
		sheet.rotation.y = index * 1.3
		if index % 2 == 0:
			var spike: MeshInstance3D = k.crystal("Ice" + str(index), 0.42 + (index % 3) * 0.14, 0.14, 460 + index, Breaths.ICE, 5)
			spike.position = spots[index]
			spike.rotation = Vector3(0.25, index * 1.7, 0.1)
			k.curve(spike, "scale", [[0, Styles.HIDDEN], [at + 0.06, Vector3(0.5, 0.02, 0.5), 0.4], [at + 0.14, Vector3(0.9, 1.25, 0.9)], [at + 0.2, Vector3.ONE]])
			k.param(spike, "dissolve", [[0, 0.0], [1.4, 0.0], [1.85, 1.05]])
	k.emit("Shards", 40, 0.0, 0.7, Vector2(0.12, 0.28), k.motes(2, p[1], p[2], 2.0), {"radius": 0.3, "offset": Vector3(0, 0.8, 0), "spread": 70.0, "speed": Vector2(4.0, 8.5), "gravity": Vector3(0, -11, 0), "turn": 300.0, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Settle", 44, 0.4, 1.4, Vector2(0.06, 0.15), k.motes(1, p[1], Color.WHITE, 1.7, 0.5), {"from": "ring", "radius": area * 0.95, "offset": Vector3(0, 1.4, 0), "spread": 40.0, "speed": Vector2(0.1, 0.5), "gravity": Vector3(0, -0.8, 0), "burst": 0.3})

## Gas is let out of the iron body in four jets, sinks and rolls outward over the floor.
static func gas(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	k.pool("FloorLight", area * 1.2, p[1], p[1], 0.8, [[0, 0.0], [0.2, 0.8], [1.0, 0.7], [1.9, 0.0]])
	k.light("Glow", p[1], area * 2.2, Vector3(0, 1.0, 0), [[0, 0.0], [0.15, 1.8], [1.0, 1.0], [1.8, 0.0]])
	var cloud: ShaderMaterial = Breaths.smoke(k, m["solid"][0], (m["solid"][1] as Color).lerp(p[1], 0.4), 0.78)
	for vent: int in 4:
		var angle: float = vent * TAU / 4.0 + 0.4
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		k.emit("Vent" + str(vent), 24, vent * 0.03, 0.85, Vector2(0.7, 1.4), cloud, {"radius": 0.06, "offset": way * 0.3 + Vector3.UP * 1.2, "direction": way + Vector3.DOWN * 0.35, "spread": 11.0, "speed": Vector2(3.6, 6.0), "damping": Vector2(4, 6), "burst": 0.35, "scale": [[0, 0.35], [0.3, 1.0], [1, 1.4]]})
		k.emit("Hiss" + str(vent), 8, vent * 0.03, 0.3, Vector2(0.4, 0.8), k.motes(3, p[1], p[2], 1.8), {"radius": 0.05, "offset": way * 0.3 + Vector3.UP * 1.2, "direction": way + Vector3.DOWN * 0.3, "spread": 9.0, "speed": Vector2(6.0, 9.0), "stretch": 11.0, "spin": false, "burst": 0.1})
	for ring: int in 3:
		k.emit("Low" + str(ring), 15 + ring * 6, 0.06 + ring * 0.09, 1.55, Vector2(0.9, 1.7), cloud, {"from": "ring", "radius": area * (0.4 + ring * 0.27), "inner": area * (0.1 + ring * 0.25), "offset": Vector3(0, 0.22 + (ring % 2) * 0.25, 0), "spread": 20.0, "speed": Vector2(0.1, 0.35), "radial": Vector2(0.2, 0.8), "turbulence": 0.7, "burst": 0.7, "scale": [[0, 0.25], [0.25, 1.0], [0.8, 1.2], [1, 0.7]]})
	whirl(k, "Curl", [m["solid"][0], m["solid"][1], p[1]], 8, area * 0.95, 0.9, 0.12, 1.35, 3.4, 0.7)
	k.emit("Drift", 26, 0.3, 1.2, Vector2(0.1, 0.24), k.motes(0, p[1], p[2], 1.3), {"from": "ring", "radius": area * 0.9, "offset": Vector3(0, 0.3, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.3, 0.9), "turbulence": 0.9, "burst": 0.2, "scale": [[0, 0.2], [0.7, 1.0], [0.85, 1.3], [0.9, 0.0], [1, 0.0]]})

## The fire in the body has nothing left to hold it. It goes off in one white star and rings of flame run out.
static func wildburst(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	k.halo("Swell", 1.2, 0.8, p[1], p[2], 1.6, [[0, 0.4], [0.1, 1.5], [0.18, 0.0]], 2.2, 0.5, 0.7)
	Styles.flames(k, m, look)
	Feats.spark(k, m, "Pop", 3.8, 0.9, 0.1, 13.0)
	for index: int in 2:
		Moves.ring(k, m, "Shock" + str(index), 0.08 + index * 0.45, 0.1 + index * 0.05, 0.4, area * (1.05 - index * 0.3), 0.36, 0.22)
	Forms.puffs(k, m, "Blow", 46, 0.1, 0.62, Vector2(0.7, 1.5), {"radius": 0.35, "offset": Vector3(0, 0.7, 0), "spread": 80.0, "speed": Vector2(2.6, 5.8), "damping": Vector2(5, 8), "burst": 0.95}, 0.9)
	k.emit("Brands", 22, 0.1, 0.95, Vector2(0.2, 0.42), k.motes(0, p[1], p[2], 2.4), {"radius": 0.3, "offset": Vector3(0, 0.8, 0), "spread": 60.0, "speed": Vector2(4.0, 7.5), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.7, 0.7], [1, 0.0]]})
	Shapes.dust(k, "Smoke", Color(0.05, 0.04, 0.05), Color(0.3, 0.24, 0.22), 0.6, area * 0.8, 34, 0.55)

## Fire jumps off the one that was struck onto everyone beside it: eight arcs of flame, each with a flame standing where it lands.
static func flareup(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.9, 1.4, 1.4)
	Feats.spark(k, m, "Flare", 1.9, 0.9, 0.0, 9.0)
	var ramp: GradientTexture1D = Recipes.fire_ramp()
	for index: int in 8:
		var angle: float = index * TAU / 8.0
		var out: float = 1.1 if index % 2 == 0 else 1.45
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle)) * out
		var at: float = 0.02 + (index * 3 % 8) * 0.022
		var leap: Node3D = Styles.pivot(k, "Leap" + str(index))
		k.curve(leap, "position", [[at, Vector3.UP * 0.9], [at + 0.09, way * 0.5 + Vector3.UP * 1.25], [at + 0.19, way + Vector3.UP * 0.15, 1.5]])
		k.halo("Ball", 0.42, 0.0, m["light"][1], m["light"][2], 2.0, [[0, 0.0], [at, 0.0], [at + 0.02, 1.4], [at + 0.19, 1.2], [at + 0.27, 0.0]], 2.0, 0.4, 0.4, leap)
		var tongue: MeshInstance3D = k.column("Flame" + str(index), 0.85, 1.25 + (index % 3) * 0.2, ramp, 1.2, {"flame": 1.0, "shift": index * 0.29, "rise": 1.7, "top_fade": 0.6})
		tongue.position = way
		k.param(tongue, "amount", [[0, 0.0], [at + 0.17, 0.0], [at + 0.22, 1.5], [0.7, 1.1], [1.15, 0.0]])
		k.param(tongue, "age", [[0, 0.0], [1.5, 2.2]])
		k.curve(tongue, "scale", [[0, Vector3(0.6, 0.1, 1)], [at + 0.17, Vector3(0.6, 0.1, 1), 0.4], [at + 0.3, Vector3(1.05, 1.4, 1)], [at + 0.42, Vector3.ONE], [1.15, Vector3(0.6, 0.4, 1)]])
		k.emit("Trail" + str(index), 7, at + 0.03, 0.42, Vector2(0.3, 0.65), k.shader("puff", Forms.matter(m)), {"radius": 0.12, "offset": way * 0.5 + Vector3.UP * 1.0, "direction": way.normalized() + Vector3.DOWN * 0.3, "spread": 18.0, "speed": Vector2(0.8, 2.0), "burst": 0.7})
	k.mark("Burnt", 1.75, Color(0.03, 0.02, 0.02), m["light"][1], 1.3, [[0, 0.0], [0.25, 0.8], [1.2, 0.75], [1.6, 0.0]], [[0, 0.0], [0.25, 1.2], [1.1, 0.0]], {"cover": 0.8, "grain": 0.9})
	Forms.accent(k, m, "Shed", 0.15, 1.3, 0.8, 26)

## The drake's ball of flame is as wide as the spell, so it is the spell's own fire.
static func fireball(k: Kit, _m: Dictionary, _look: Dictionary) -> void:
	Recipes.fireball(k)

## Legs flick across the belly and a fan of barbed hairs flies off, hangs in the air as an itching haze and sticks.
static func bristles(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	var body: Vector3 = Vector3(0, 0.8, -half + 0.15)
	k.pool("FloorLight", half * 1.3, p[1], p[1], 0.8, [[0, 0.0], [0.05, 1.0], [0.5, 0.5], [1.1, 0.0]])
	k.light("Glow", p[1], half * 2.2, Vector3(0, 1.0, 0), [[0, 0.0], [0.04, 1.8], [0.6, 0.0]])
	var random: RandomNumberGenerator = Styles.dice(look, 85)
	for index: int in 60:
		var across: float = random.randf_range(-1.05, 1.05)
		var along: float = sqrt(random.randf_range(0.08, 1.0))
		var length: float = random.randf_range(0.5, 0.85)
		var tone: float = random.randf_range(0.85, 1.15)
		var hair: MeshInstance3D = k.crystal("Hair" + str(index), length, 0.034, 500 + index, {"dark": Color(0.34, 0.13, 0.06) * tone, "mid": Color(0.86, 0.47, 0.2) * tone, "bright": Color(1.0, 0.86, 0.6) * tone, "vein": 0.0, "rim": 0.3}, 3)
		var at: float = (index % 3) * 0.09 + random.randf_range(0.0, 0.03)
		var fly: float = 0.1 + along * 0.11
		var land: Vector3 = Breaths.inside(half, along, across) + Vector3.UP * length * 0.62
		var yaw: float = across * Breaths.SPREAD
		hair.rotation_order = EULER_ORDER_YXZ
		k.curve(hair, "position", [[at, body], [at + fly * 0.5, body.lerp(land, 0.5) + Vector3.UP * 0.45], [at + fly, land]])
		k.curve(hair, "rotation", [[0, Vector3(PI * 0.38, yaw, 0)], [at, Vector3(PI * 0.38, yaw, 0)], [at + fly, Vector3(PI * 0.7, yaw, 0)], [at + fly + 0.04, Vector3(PI * 0.86, yaw, random.randf_range(-0.3, 0.3))], [at + fly + 0.09, Vector3(PI * 0.78, yaw, random.randf_range(-0.3, 0.3))]])
		k.curve(hair, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.02, Vector3(1.4, 1.5, 1.4)], [at + fly, Vector3(1.4, 1.5, 1.4)], [at + fly + 0.04, Vector3(1.2, 1.0, 1.2)]])
		k.param(hair, "dissolve", [[0, 0.0], [1.3, 0.0], [1.75, 1.05]])
	for burst: int in 3:
		k.emit("Fan" + str(burst), 24, burst * 0.09, 0.3, Vector2(0.4, 0.9), k.motes(3, p[1], p[2], 1.7), {"radius": 0.15, "offset": body, "direction": Vector3(0, 0.12, 1), "spread": 38.0, "flatness": 0.7, "speed": Vector2(1.8, 3.4) * run, "stretch": 22.0, "spin": false, "burst": 0.9})
	k.emit("Haze", 20, 0.12, 1.2, Vector2(0.5, 1.1), Breaths.smoke(k, m["solid"][0], m["solid"][1], 0.36), {"radius": half * 0.7, "offset": Vector3(0, 0.6, half * 0.2), "direction": Vector3(0, 0.1, 1), "spread": 60.0, "speed": Vector2(0.2, 0.8), "burst": 0.6})
	k.emit("Itch", 40, 0.15, 1.2, Vector2(0.05, 0.12), k.motes(2, p[1], p[2], 1.4, 0.5), {"radius": half * 0.8, "offset": Vector3(0, 0.7, half * 0.2), "speed": Vector2(0.1, 0.5), "turbulence": 1.2, "gravity": Vector3(0, -0.4, 0), "burst": 0.4})
