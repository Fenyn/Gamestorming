extends RefCounted
## What a monster's hit leaves behind: venom, sickness, a curse, stiff limbs, silk. Each one comes on top of the
## Strike's own effect, so it is small, dim and over in about a second. extras.txt says which ability shows which.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const RIGHT: Vector3 = Moves.RIGHT

## Dark veins run out over the body from one point. The camera sees them on the front.
static func veins(k: Kit, m: Dictionary, look: Dictionary, from: Vector3, at: float, count: int, reach: float) -> void:
	var random: RandomNumberGenerator = Styles.dice(look, 131)
	var out: Vector3 = Vector3(0.24, 0.1, 0.24)
	for index: int in count:
		var angle: float = index * TAU / count + random.randf_range(-0.35, 0.35)
		var spot: Vector3 = from + out
		var points: Array[Vector3] = [spot]
		for step: int in 6:
			var kink: float = angle + random.randf_range(-0.75, 0.75)
			spot += (RIGHT * cos(kink) + Vector3.UP * sin(kink)) * reach / 6.0
			points.append(spot)
		Styles.cord(k, "Vein" + str(index), points, 0.022, m["solid"], at + index * 0.02, 0.3, 0.72, {"energy": 1.35})

## Two punctures, veins that darken away from them, and what was pumped in running back out.
static func dose(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.8, 1.0, 0.45)
	var bite: Array[Vector3] = [Swarms.on_body(-0.09, 1.02), Swarms.on_body(0.1, 0.96)]
	for index: int in 2:
		Swarms.welt(k, m, "Hole" + str(index), bite[index], 0.02 + index * 0.05, 0.15)
		Swarms.drip(k, m, "Run" + str(index), bite[index], 0.06 + index * 0.06, 7, 0.04)
	veins(k, m, look, (bite[0] + bite[1]) * 0.5, 0.08, 6, 0.5)

## Sores come up one after another and a stale haze hangs round the body.
static func fester(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.8, 1.1, 0.4)
	Forms.puffs(k, m, "Haze", 12, 0.0, 0.95, Vector2(0.4, 0.75), {"radius": 0.35, "offset": Vector3(0, 0.7, 0), "direction": Vector3.UP, "spread": 40.0, "speed": Vector2(0.2, 0.6), "turbulence": 0.5, "burst": 0.5}, 0.34)
	var spots: Array[Vector3] = [Swarms.on_body(-0.16, 1.2), Swarms.on_body(0.18, 0.95), Swarms.on_body(-0.05, 0.62), Swarms.on_body(0.1, 1.36)]
	for index: int in 4:
		Swarms.welt(k, m, "Sore" + str(index), spots[index], 0.04 + index * 0.1, 0.17)
	Swarms.drip(k, m, "Weep", spots[1], 0.3, 7, 0.16)

## A sign flares over the head and threads of it sink into the body.
static func hexmark(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.8, 1.1, 0.5)
	Moves.picture(k, m, "Sign", look.get("sign", 26), 0.5, [[0, Vector3(0, 1.75, 0), 0.5], [0.16, Vector3(0, 2.05, 0)], [0.6, Vector3(0, 2.0, 0)], [0.95, Vector3(0, 1.5, 0)]], [[0, 0.0], [0.08, 1.2], [0.6, 1.0], [0.95, 0.0]], {"recolour": 1.0})
	for index: int in 4:
		var angle: float = index * TAU / 4.0 + 0.5
		var points: Array[Vector3] = []
		for step: int in 16:
			var t: float = step / 15.0
			points.append(Vector3(cos(angle + t * 3.0), 0, sin(angle + t * 3.0)) * lerpf(0.1, 0.42, sin(t * PI)) + Vector3.UP * lerpf(1.95, 0.35, t))
		Styles.cord(k, "Thread" + str(index), points, 0.026, m["solid"], 0.14 + index * 0.04, 0.4, 0.66, {"energy": 1.4})

## Thin hoops shut round the legs, the waist and the arms, and grit falls off the joints.
static func stiffen(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 0.8, 1.1, 0.5)
	for index: int in 3:
		var at: float = 0.02 + index * 0.1
		var hoop: MeshInstance3D = k.band("Hoop" + str(index), 0.42, 0.11, p[1], p[2], 1.3, {"taper": 0.0, "breakup": 0.7, "along_scale": 5.0, "cover": 0.55}, TAU)
		hoop.position.y = 0.3 + index * 0.42
		k.curve(hoop, "scale", [[at, Vector3.ONE * 1.9, 0.5], [at + 0.13, Vector3.ONE * 0.92], [at + 0.2, Vector3.ONE]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.2], [0.7, 0.8], [1.02, 0.0]])
	k.emit("Grit", 16, 0.16, 0.6, Vector2(0.07, 0.17), k.motes(2, m["solid"][1], m["solid"][2], 1.2), {"from": "ring", "radius": 0.4, "inner": 0.3, "height": 0.7, "offset": Vector3(0, 0.8, 0), "speed": Vector2(0.2, 0.7), "gravity": Vector3(0, -6, 0), "turn": 300.0, "burst": 0.3})

## Strands stick to the body from pegs in the floor and pull taut.
static func snared(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.8, 1.2, 0.4)
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + 0.3
		var foot: Vector3 = Vector3(cos(angle), 0, sin(angle)) * 0.72 + Vector3.UP * 0.05
		var tied: Vector3 = Vector3(cos(angle + 0.7), 0, sin(angle + 0.7)) * 0.22 + Vector3.UP * (0.55 + index % 3 * 0.3)
		var points: Array[Vector3] = []
		for step: int in 9:
			var t: float = step / 8.0
			points.append(foot.lerp(tied, t) - Vector3.UP * sin(t * PI) * 0.12)
		Styles.cord(k, "Strand" + str(index), points, 0.03, m["solid"], index % 3 * 0.04, 0.12, 0.8, {"energy": 1.1})
	for index: int in 2:
		var turns: Array[Vector3] = []
		for step: int in 25:
			var angle: float = step / 24.0 * TAU * 1.15 + index * 2.0
			turns.append(Vector3(cos(angle) * 0.34, 0.6 + index * 0.4 + sin(angle * 2.0) * 0.06, sin(angle) * 0.34))
		Styles.cord(k, "Wrap" + str(index), turns, 0.034, m["solid"], 0.08 + index * 0.08, 0.2, 0.82, {"energy": 1.1})
	Forms.puffs(k, m, "Stick", 9, 0.0, 0.45, Vector2(0.2, 0.42), {"radius": 0.2, "offset": Vector3(0, 0.8, 0), "spread": 80.0, "speed": Vector2(0.8, 2.0), "damping": Vector2(3, 5), "burst": 0.9}, 0.6)

## The muscles seize: short jags jump over the body twice.
static func twitch(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.9, 0.9, 0.7)
	var random: RandomNumberGenerator = Styles.dice(look, 132)
	for index: int in 8:
		var at: float = 0.02 + index % 4 * 0.04 + (0.34 if index > 3 else 0.0)
		var angle: float = index * 2.4
		var points: Array[Vector3] = []
		for step: int in 7:
			points.append(Vector3(cos(angle + step * 0.4), 0, sin(angle + step * 0.4)) * random.randf_range(0.28, 0.46) + Vector3.UP * (0.35 + index % 4 * 0.28 + random.randf_range(-0.16, 0.16)))
		Styles.cord(k, "Jag" + str(index), points, 0.02, m["light"], at, 0.05, at + 0.12, {"energy": 2.0})
	k.emit("Sparks", 14, 0.03, 0.4, Vector2(0.08, 0.18), k.motes(1, m["light"][1], m["light"][2], 2.0), {"radius": 0.35, "offset": Vector3(0, 0.85, 0), "spread": 90.0, "speed": Vector2(0.8, 2.2), "gravity": Vector3(0, -4, 0), "burst": 0.4})

## A puff of something fine settles on the head and shoulders and slides off.
static func powder(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Forms.puffs(k, m, "Cloud", 16, 0.0, 0.75, Vector2(0.35, 0.7), {"radius": 0.25, "offset": Vector3(0, 1.3, 0), "spread": 90.0, "speed": Vector2(0.4, 1.3), "damping": Vector2(1, 2), "gravity": Vector3(0, -0.8, 0), "burst": 0.9}, 0.5)
	k.emit("Specks", 26, 0.05, 1.0, Vector2(0.06, 0.14), k.motes(0, m["solid"][1], m["light"][2], 1.2), {"radius": 0.4, "offset": Vector3(0, 1.45, 0), "direction": Vector3.DOWN, "spread": 30.0, "speed": Vector2(0.2, 0.7), "gravity": Vector3(0, -0.9, 0), "turbulence": 0.6, "burst": 0.4, "scale": [[0, 0.4], [0.3, 1.0], [0.8, 0.8], [1, 0.0]]})

## The wound does not close: it spurts in time with the heart, weaker each time.
static func gushing(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.7, 1.0, 0.4)
	var wound: Vector3 = Swarms.on_body(0.06, 0.95)
	for beat: int in 3:
		var at: float = 0.02 + beat * 0.24
		k.emit("Spurt" + str(beat), 11 - beat * 3, at, 0.5, Vector2(0.1, 0.24) * (1.0 - beat * 0.14), k.motes(0, m["solid"][1], m["light"][1], 1.3), {"radius": 0.04, "offset": wound + Vector3(0.3, 0.1, 0.3), "direction": RIGHT * (0.7 if beat % 2 == 0 else -0.5) + Vector3.UP * 0.75, "spread": 16.0, "speed": Vector2(1.7, 2.9) * (1.0 - beat * 0.16), "gravity": Vector3(0, -9, 0), "stretch": 2.0, "spin": false, "burst": 0.7, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})
	Swarms.drip(k, m, "Run", wound, 0.1, 10, 0.06)
	Swarms.welt(k, m, "Open", wound, 0.02, 0.17)

## The light goes out of them: a dark cloth of smoke sinks from the head to the feet.
static func dimming(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Forms.puffs(k, m, "Sink", 20, 0.0, 0.85, Vector2(0.4, 0.75), {"from": "ring", "radius": 0.32, "inner": 0.12, "offset": Vector3(0, 1.55, 0), "direction": Vector3.DOWN, "spread": 10.0, "speed": Vector2(0.9, 1.7), "burst": 0.45}, 0.6)
	for index: int in 3:
		var angle: float = index * TAU / 3.0
		var points: Array[Vector3] = []
		for step: int in 14:
			var t: float = step / 13.0
			points.append(Vector3(cos(angle + t * 1.6), 0, sin(angle + t * 1.6)) * (0.3 + t * 0.16) + Vector3.UP * lerpf(1.6, 0.1, t))
		Styles.cord(k, "Drain" + str(index), points, 0.03, [p[0], p[1], p[2]], 0.06 + index * 0.07, 0.4, 0.62, {"energy": 1.2})
	k.mark("Shade", 0.75, m["solid"][0], p[1], 0.5, [[0, 0.0], [0.3, 0.7], [0.75, 0.6], [1.05, 0.0]], [[0, 0.0], [0.4, 0.5], [0.9, 0.0]], {"radial": 0.3, "cover": 0.7, "grain": 0.6})

## It lands across the eyes: a white star there, smoke off it, and the eyes run.
static func eyesore(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Feats.spark(k, m, "Sting", 1.1, 1.45, 0.0, 8.0)
	for index: int in 2:
		var eye: Vector3 = Swarms.on_body(-0.1 + index * 0.2, 1.45)
		Swarms.welt(k, m, "Eye" + str(index), eye, 0.04, 0.15)
		Swarms.drip(k, m, "Tear" + str(index), eye, 0.12, 6, 0.03)
	Forms.puffs(k, m, "Smart", 9, 0.06, 0.7, Vector2(0.22, 0.45), {"radius": 0.14, "offset": Vector3(0, 1.5, 0), "direction": Vector3.UP, "spread": 24.0, "speed": Vector2(0.4, 1.0), "burst": 0.4}, 0.45)

## A thought that is not theirs circles the head and pushes in. The sign says which.
static func swoon(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.8, 1.1, 0.4)
	var turn: Node3D = Styles.pivot(k, "Turn")
	turn.position.y = 1.55
	k.curve(turn, "rotation", [[0, Vector3(0.18, 0, 0)], [1.05, Vector3(-0.12, -6.0, 0.15)]])
	k.curve(turn, "scale", [[0, Vector3.ONE * 1.5, 0.6], [0.5, Vector3.ONE], [1.0, Vector3.ONE * 0.45]])
	for index: int in 2:
		var points: Array[Vector3] = []
		for step: int in 19:
			var angle: float = step / 18.0 * TAU * 0.62 + index * PI
			points.append(Vector3(cos(angle), 0.06 * sin(step * 0.9), sin(angle)) * 0.46)
		Styles.cord(k, "Ring" + str(index), points, 0.036, m["light"], 0.02, 0.2, 0.72, {"energy": 1.5}, turn)
	Moves.picture(k, m, "Sign", look.get("sign", 33), 0.42, [[0, Vector3(0, 2.0, 0), 0.5], [0.2, Vector3(0, 2.12, 0)], [0.65, Vector3(0, 2.05, 0)], [0.95, Vector3(0, 1.6, 0)]], [[0, 0.0], [0.1, 1.1], [0.65, 1.0], [0.95, 0.0]], {"recolour": 1.0})

## Cold bites in where the blade went: a crust of short needles and falling frost.
static func rimed(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.8, 1.0, 0.6)
	var random: RandomNumberGenerator = Styles.dice(look, 133)
	for index: int in 7:
		var angle: float = index * 2.4
		var at: float = 0.02 + index * 0.03
		var needle: MeshInstance3D = k.crystal("Needle" + str(index), random.randf_range(0.34, 0.58), 0.1, 300 + index * 5, {"dark": m["solid"][0], "mid": m["solid"][1], "bright": m["solid"][2], "vein": 0.0, "rim": 0.6}, 5)
		needle.position = Vector3(cos(angle), 0, sin(angle)) * 0.26 + Vector3.UP * (0.35 + index * 0.13)
		needle.rotation = Vector3(sin(angle) * 1.1, 0, -cos(angle) * 1.1)
		k.curve(needle, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN, 0.4], [at + 0.08, Vector3(1.1, 1.25, 1.1)], [at + 0.14, Vector3.ONE]])
		k.param(needle, "dissolve", [[0, 0.0], [0.66, 0.0], [1.0, 1.05]])
	k.emit("Frost", 18, 0.05, 0.9, Vector2(0.06, 0.16), k.motes(1, m["light"][1], m["light"][2], 1.6), {"radius": 0.4, "offset": Vector3(0, 1.0, 0), "direction": Vector3.DOWN, "spread": 60.0, "speed": Vector2(0.2, 0.8), "gravity": Vector3(0, -1.2, 0), "burst": 0.4, "scale": [[0, 0.2], [0.3, 1.0], [1, 0.0]]})
