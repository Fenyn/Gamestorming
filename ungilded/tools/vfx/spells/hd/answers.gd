extends RefCounted
## What monsters do on somebody else's turn: turn a blow, shed a scale, fall apart, bite back. They interrupt, so
## each one is over in about a second. Same contract as feats.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Rushes = preload("res://tools/vfx/spells/hd/rushes.gd")
const EYE: int = 24
const SHIELD: int = 29

## A flat cross of light, wide and thin: the blow is turned.
static func turned(k: Kit, m: Dictionary, label: String, size: float, height: float, at: float) -> void:
	Feats.spark(k, m, label, size * 0.65, height, at, 4.0)
	Feats.cut(k, m, label + "Across", size * 1.35, height, at, 0.05, 0.08, {"straight": 1.0, "tilt": PI * 0.5, "width": 0.07, "through": 0.0, "follow": 1, "energy": 1.8})
	Feats.cut(k, m, label + "Up", size, height, at, 0.05, 0.06, {"straight": 1.0, "width": 0.07, "through": 0.0, "follow": 1, "energy": 1.8})

## Something is put in the way of the blow. wing sweeps a broad web up first, rock breaks a thrown stone in the hand.
static func ricochet(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.2, 0.8, 0.8)
	var steel: Dictionary = Shapes.material("light")
	if look.get("wing", false):
		for index: int in 3:
			Feats.cut(k, m, "Wing" + str(index), 3.6 - index * 0.55, 1.0 + index * 0.1, index * 0.03, 0.12, 0.26, {"tilt": -0.25 + index * 0.16, "flip": -1.0, "width": 0.36 - index * 0.08, "reach": 1.3, "through": 0.3, "follow": 2, "energy": 0.8})
	else:
		Feats.cut(k, m, "Hand", 2.4, 1.15, 0.0, 0.08, 0.08, {"tilt": 0.5, "flip": 1.0, "width": 0.34, "reach": 1.1, "through": 0.36, "follow": 2})
	turned(k, steel, "Turn", 1.7, 1.2, 0.12)
	if look.get("rock", false):
		Blows.shards(k, "Bit", m["solid"], 9, 0.13, 0.34, Vector3(0, 1.2, 0), 1.0, 0.0, 91)
		Shapes.dust(k, "Dust", Color(0.2, 0.17, 0.15), Color(0.62, 0.56, 0.5), 0.13, 0.4, 16, 0.6)
	for index: int in 2:
		Feats.cut(k, steel, "Away" + str(index), 2.2, 1.2, 0.17 + index * 0.03, 0.1, 0.04, {"straight": 1.0, "tilt": -0.95 + index * 0.35, "width": 0.05, "through": -0.75, "follow": 1})
	Feats.chips(k, steel, "Glint", 0.13, 26, 1.2)

## The body breaks into its own rubble, and the heap sinks into the floor.
static func founder(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.3, 1.4, 0.7)
	k.mark("Hole", 1.05, (m["solid"][0] as Color) * 0.55, m["solid"][1], 0.35, [[0, 0.0], [0.12, 0.0], [0.4, 1.0], [1.3, 0.95], [1.8, 0.0]], [[0, 0.0], [1.8, 0.0]], {"cover": 0.95, "grain": 0.7})
	var random: RandomNumberGenerator = Styles.dice(look, 47)
	for index: int in 15:
		var size: float = [0.66, 0.42, 0.54, 0.32][index % 4] * random.randf_range(0.9, 1.15)
		var chunk: MeshInstance3D = k.crystal("Chunk" + str(index), size, size * 0.8, 470 + index * 3, Blows.facets(m["solid"], random.randf_range(1.15, 1.7) * look.get("tone", 1.0)), 6 + index % 3, true)
		var angle: float = index * 2.39996
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var high: float = 0.3 + (index % 5) * 0.36
		var drop: float = 0.06 + (index % 5) * 0.035
		var land: float = drop + 0.13 + high * 0.09
		var spot: Vector3 = out * random.randf_range(0.7, 1.35)
		k.curve(chunk, "position", [[0, out * 0.62 + Vector3.UP * high], [drop, out * 0.72 + Vector3.UP * high, 2.0], [land, spot + Vector3.UP * size * 0.3], [land + 0.07, spot * 1.04 + Vector3.UP * (size * 0.3 + 0.1)], [land + 0.14, spot * 1.06 + Vector3.UP * size * 0.25], [0.68 + index * 0.012, spot * 1.06 + Vector3.UP * size * 0.25, 1.8], [1.2 + index * 0.012, spot * 0.6 + Vector3.DOWN * 0.7]])
		k.curve(chunk, "rotation", [[0, Vector3(index, 0, 0)], [land + 0.14, Vector3(index + random.randf_range(-3.0, 3.0), random.randf_range(-3, 3), 0.6)]])
		k.curve(chunk, "scale", [[0, Vector3.ONE * 0.6], [0.05, Vector3.ONE]])
	for wave: int in 3:
		Shapes.dust(k, "Dust" + str(wave), Color(0.22, 0.17, 0.13), Color(0.68, 0.57, 0.45), [0.0, 0.26, 0.85][wave], [0.9, 1.4, 1.0][wave], [34, 46, 30][wave], 0.9)
	k.emit("Fall", 26, 0.02, 0.6, Vector2(0.09, 0.24), k.motes(2, m["solid"][1], m["solid"][2], 1.1), {"from": "ring", "radius": 0.6, "height": 1.4, "offset": Vector3(0, 0.9, 0), "direction": Vector3.DOWN, "spread": 30.0, "speed": Vector2(0.4, 1.6), "gravity": Vector3(0, -9, 0), "burst": 0.4})

## It shakes itself hard, and what burns on it flies off all round.
static func fling(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.0, 1.0)
	for beat: int in 3:
		var at: float = beat * 0.13
		var way: float = -1.0 if beat % 2 == 1 else 1.0
		Feats.cut(k, m, "Shake" + str(beat), 3.0 - beat * 0.3, 1.0 + beat * 0.12, at, 0.1, 0.05, {"tilt": PI * 0.5 + 0.3 * way, "flip": way, "width": 0.24, "reach": 0.9, "through": 0.32, "follow": 2})
		k.emit("Off" + str(beat), 26, at + 0.03, 0.7, Vector2(0.09, 0.26), k.motes(0, p[1], p[2], 2.0), {"from": "ring", "radius": 0.45, "height": 1.0, "offset": Vector3(0, 1.0, 0), "direction": Vector3.UP, "spread": 60.0, "speed": Vector2(1.0, 2.6), "radial": Vector2(2.4, 5.0), "radial_curve": [[0, 1.0], [0.5, 0.4], [1, 0.1]], "gravity": Vector3(0, -9, 0), "burst": 0.7, "scale": [[0, 1.0], [0.75, 0.9], [1, 0.0]]})
	Forms.puffs(k, m, "Puff", 22, 0.05, 0.7, Vector2(0.3, 0.7), {"from": "ring", "radius": 0.6, "height": 1.0, "offset": Vector3(0, 0.9, 0), "radial": Vector2(1.6, 3.2), "radial_curve": [[0, 1.0], [0.5, 0.3], [1, 0.0]]}, 0.6)

## Its blood sprays over whoever cut it and freezes there.
static func spurt(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var red: Dictionary = Shapes.material("blood")
	Shapes.floor_light(k, m, 1.4, 1.4, 1.0)
	for index: int in 3:
		Feats.cut(k, red, "Jet" + str(index), 2.4 - index * 0.25, 1.0, index * 0.03, 0.07, 0.07, {"tilt": 0.9 + index * 0.35, "flip": 1.0 if index % 2 == 0 else -1.0, "width": 0.2, "reach": 0.8, "through": 0.4, "follow": 2})
	k.emit("Spray", 34, 0.03, 0.55, Vector2(0.1, 0.24), k.motes(0, red["light"][1], red["light"][2], 1.4), {"radius": 0.2, "offset": Vector3(0, 1.0, 0), "spread": 70.0, "speed": Vector2(1.6, 4.0), "gravity": Vector3(0, -10, 0), "burst": 0.7, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Feats.spark(k, m, "Freeze", 2.1, 0.95, 0.2, 6.0)
	Moves.ring(k, m, "Frost", 0.06, 0.2, 0.3, 1.5, 0.4, 0.16)
	for index: int in 9:
		var angle: float = index * 2.39996 + 0.3
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var size: float = [0.5, 0.32, 0.42][index % 3]
		var hue: Array = red["solid"] if index % 3 == 1 else m["solid"]
		var spike: MeshInstance3D = k.crystal("Spike" + str(index), size, size * 0.3, 610 + index, Shapes.colours(hue).merged({"vein": 0.2, "rim": 0.6}), 5)
		spike.position = out * 0.46 + Vector3.UP * (0.12 + (index % 4) * 0.34)
		spike.rotation = Vector3(out.z, 0, -out.x) * 1.0
		k.curve(spike, "scale", [[0, Styles.HIDDEN], [0.19 + index * 0.012, Styles.HIDDEN], [0.25 + index * 0.012, Vector3.ONE * 1.2, 0.5], [0.33 + index * 0.012, Vector3.ONE]])
		k.param(spike, "dissolve", [[0, 0.0], [1.0, 0.0], [1.4, 1.05]])
	Forms.puffs(k, m, "Cold", 18, 0.25, 1.0, Vector2(0.35, 0.8), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.2, 0), "speed": Vector2(0.1, 0.5)}, 0.5)

## Three small mouths strike one after another: two pricks each, and venom from every one.
static func snakebites(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.1, 0.9, 0.8)
	var bone: Dictionary = Shapes.material("bone")
	for bite: int in 3:
		var at: float = bite * 0.1
		var spot: Vector2 = [Vector2(-0.26, 0.22), Vector2(0.24, 0.02), Vector2(-0.05, -0.28)][bite]
		var lean: float = [0.95, -1.05, 1.35][bite]
		for side: int in 2:
			Feats.cut(k, bone, "Fang%d%d" % [bite, side], 0.85, 1.0, at, 0.05, 0.05, {"straight": 1.0, "tilt": lean, "width": 0.07, "through": -0.35, "follow": 1, "slide": spot + Vector2(0.0, 0.07 - side * 0.14)})
		Feats.spark(k, m, "Bite" + str(bite), 1.0, 1.0, at + 0.03, 7.0, spot)
	k.emit("Venom", 26, 0.06, 0.6, Vector2(0.09, 0.2), k.motes(0, m["light"][1], m["light"][2], 1.6), {"radius": 0.25, "offset": Vector3(0, 1.0, 0.1), "direction": Vector3(0, 0.3, 1), "spread": 45.0, "speed": Vector2(1.0, 3.0), "gravity": Vector3(0, -9, 0), "burst": 0.4, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## A sac bursts and pours over them: a fat splash that hangs in strings and runs off.
static func pus(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.4, 0.8)
	Feats.cut(k, m, "Spray", 3.4, 1.05, 0.0, 0.08, 0.12, {"tilt": PI * 0.5 - 0.25, "flip": 1.0, "width": 0.5, "reach": 0.8, "through": 0.4, "follow": 2, "energy": 1.0})
	Feats.spark(k, m, "Splat", 2.4, 1.0, 0.06, 11.0)
	for index: int in 9:
		var size: float = [0.34, 0.22, 0.28][index % 3]
		var angle: float = index * 2.39996
		var from: Vector3 = Vector3(cos(angle) * 0.36, 1.25 - (index % 4) * 0.24, sin(angle) * 0.36)
		var blob: MeshInstance3D = k.crystal("Blob" + str(index), size, size * 0.8, 820 + index, Shapes.colours(m["solid"]).merged({"vein": 0.0, "rim": 0.5}), 7, true)
		k.curve(blob, "position", [[0, from], [0.35 + index * 0.03, from, 2.0], [1.05 + index * 0.04, Vector3(from.x * 1.4, 0.03, from.z * 1.4)]])
		k.curve(blob, "scale", [[0, Styles.HIDDEN], [0.07, Styles.HIDDEN], [0.11, Vector3.ONE * 1.2], [0.4, Vector3(0.85, 1.1, 0.85)], [0.95, Vector3(0.6, 1.8, 0.6)], [1.1 + index * 0.04, Vector3(1.5, 0.15, 1.5)], [1.6, Styles.HIDDEN]])
	k.emit("Drops", 40, 0.06, 0.7, Vector2(0.1, 0.28), k.motes(0, p[1], p[2], 1.3), {"radius": 0.25, "offset": Vector3(0, 1.0, 0), "direction": Vector3(0, 0.7, 0.4), "spread": 70.0, "speed": Vector2(1.4, 4.0), "gravity": Vector3(0, -10, 0), "burst": 0.7, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	k.mark("Pool", 0.95, (m["solid"][0] as Color), m["solid"][1], 0.7, [[0, 0.0], [0.4, 0.0], [0.9, 0.9], [1.4, 0.8], [1.8, 0.0]], [[0, 0.0], [1.8, 0.0]], {"cover": 0.9, "grain": 0.4})
	Forms.puffs(k, m, "Stench", 14, 0.2, 1.1, Vector2(0.35, 0.75), {"radius": 0.4, "offset": Vector3(0, 1.1, 0), "speed": Vector2(0.3, 0.9)}, 0.45)

## A quick hop to one side. It leaves streaks where it stood and kicks up its own feathers or dust.
static func sidestep(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.0, 0.7, 0.6)
	for index: int in 5:
		Feats.cut(k, m, "Lean" + str(index), 2.3 - (index % 3) * 0.4, 0.4 + index * 0.27, index * 0.02, 0.1, 0.06, {"straight": 1.0, "tilt": PI * 0.5 + 0.12, "width": 0.09, "through": -0.55, "follow": 1})
	Moves.ring(k, m, "Kick", 0.06, 0.0, 0.4, 1.2, 0.3, 0.14)
	k.emit("Loose", 12, 0.04, 1.0, Vector2(0.12, 0.26), k.motes(1, m["solid"][1], m["solid"][2], 1.1), {"radius": 0.4, "offset": Vector3(0, 0.9, 0), "spread": 80.0, "speed": Vector2(0.6, 1.6), "damping": Vector2(1, 2), "gravity": Vector3(0, -1.4, 0), "burst": 0.5})
	Shapes.dust(k, "Dust", Color(0.2, 0.17, 0.15), Color(0.62, 0.56, 0.5), 0.0, 0.5, 14, 0.55)

## Plates under the skin lock together and the blow rings off them.
static func plating(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.3, 1.1, 1.0)
	var hue: Array = m["solid"]
	for index: int in 10:
		var row: int = index / 5
		var angle: float = index * TAU / 5.0 + row * 0.63
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var plate: MeshInstance3D = k.crystal("Plate" + str(index), 0.5, 0.46, 930 + index, Blows.facets(hue, 1.35 + (index % 3) * 0.25).merged({"rim": 0.8}, true), 6, true)
		var rest: Vector3 = out * 0.62 + Vector3.UP * (0.62 + row * 0.62)
		var at: float = index * 0.012
		k.curve(plate, "position", [[0, rest + out * 0.7], [at + 0.09, rest, 2.0], [0.2, rest], [0.24, rest - out * 0.1], [0.34, rest]])
		plate.rotation = Vector3(0, -angle + PI * 0.5, 0)
		k.curve(plate, "scale", [[0, Vector3(0.5, 0.5, 0.12)], [at + 0.09, Vector3(1, 1, 0.16)]])
		k.param(plate, "dissolve", [[0, 0.0], [0.6, 0.0], [0.95, 1.05]])
	turned(k, Shapes.material("light"), "Ring", 2.2, 1.0, 0.2)
	Moves.ring(k, m, "Hum", 1.0, 0.22, 0.6, 1.7, 0.4, 0.12)
	Feats.chips(k, Shapes.material("light"), "Glint", 0.2, 26, 1.0)

## The one eye sees the next moment before it comes.
static func insight(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.3, 1.3, 0.8)
	var eye: MeshInstance3D = Moves.picture(k, m, "Eye", EYE, 1.0, [[0, Vector3(0, 2.15, 0)], [1.3, Vector3(0, 2.3, 0)]], [[0, 0.0], [0.08, 1.0], [1.0, 1.0], [1.3, 0.0]], {"energy": 1.7, "camera_pull": 1.2})
	k.curve(eye, "scale", [[0, Vector3(1, 0.05, 1)], [0.16, Vector3(1, 0.05, 1)], [0.26, Vector3(1.15, 1.2, 1), 0.5], [0.36, Vector3.ONE], [0.98, Vector3.ONE], [1.12, Vector3(1.1, 0.05, 1)]])
	for index: int in 7:
		var tilt: float = (index - 3) * 0.42
		Feats.cut(k, m, "Ray" + str(index), 2.3 - absf(index - 3) * 0.22, 2.15, 0.24 + absf(index - 3) * 0.02, 0.1, 0.14, {"straight": 1.0, "tilt": tilt, "width": 0.06, "through": -0.85, "follow": 1, "energy": 1.5})
	for index: int in 3:
		Moves.ring(k, m, "Moment" + str(index), 0.06, 0.2 + index * 0.14, 1.7 - index * 0.35, 0.35, 0.4, 0.1)
	k.emit("Specks", 18, 0.2, 1.0, Vector2(0.06, 0.14), k.motes(1, m["light"][1], m["light"][2], 2.0), {"from": "ring", "radius": 0.6, "height": 1.2, "offset": Vector3(0, 1.0, 0), "speed": Vector2(0.3, 1.0), "burst": 0.3})

## It takes the blow on its hardest scales, and they break away.
static func shed(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.2, 1.0, 0.8)
	turned(k, Shapes.material("light"), "Turn", 1.5, 1.05, 0.0)
	var random: RandomNumberGenerator = Styles.dice(look, 58)
	for index: int in 12:
		var size: float = [0.4, 0.26, 0.33, 0.2][index % 4]
		var angle: float = index * 2.39996 + 0.2
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var from: Vector3 = out * 0.35 + Vector3.UP * (0.7 + (index % 4) * 0.22)
		var reach: float = random.randf_range(0.8, 1.45)
		var land: float = random.randf_range(0.38, 0.56)
		var scale: MeshInstance3D = k.crystal("Scale" + str(index), size, size * 0.85, 580 + index * 5, Blows.facets(m["solid"], random.randf_range(0.85, 1.25)).merged({"rim": 0.6}, true), 6, true)
		k.curve(scale, "position", [[0, from], [0.05, from, 0.6], [land * 0.5, from + out * reach * 0.45 + Vector3.UP * random.randf_range(0.2, 0.6)], [land, out * reach + Vector3.UP * 0.06, 1.7], [land + 0.08, out * reach * 1.07 + Vector3.UP * 0.16], [land + 0.16, out * reach * 1.1 + Vector3.UP * 0.05]])
		k.curve(scale, "rotation", [[0, Vector3(index, 0, 0)], [land + 0.16, Vector3(index + 5.0, random.randf_range(-4, 4), PI * 0.5)]])
		k.curve(scale, "scale", [[0, Vector3(1, 1, 0.22)]])
		k.param(scale, "dissolve", [[0, 0.0], [1.0, 0.0], [1.4, 1.05]])
	Feats.chips(k, m, "Chips", 0.02, 30, 1.0)

## A big body stands before a small one. The shield sign rises over it and the ring round it closes.
static func cover(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.4, 0.9)
	Moves.ring(k, m, "Close", 0.08, 0.0, 1.8, 0.85, 0.3, 0.18)
	for index: int in 2:
		var wall: MeshInstance3D = k.band("Wall" + str(index), 0.85, 0.5, m["light"][1], m["light"][2], 1.0, {"hard": 0.8, "breakup": 0.3, "cover": 0.7})
		k.curve(wall, "position", [[0, Vector3(0, 0.05, 0)], [0.12 + index * 0.1, Vector3(0, 0.05, 0), 0.6], [0.45 + index * 0.1, Vector3(0, 0.55 + index * 0.5, 0)]])
		k.param(wall, "amount", [[0, 0.0], [0.12 + index * 0.1, 0.0], [0.2 + index * 0.1, 0.9], [0.8, 0.7], [1.2, 0.0]])
	var sign: MeshInstance3D = Moves.picture(k, m, "Sign", SHIELD, 0.85, [[0, Vector3(0, 1.7, 0)], [0.28, Vector3(0, 2.2, 0), 0.5], [1.4, Vector3(0, 2.28, 0)]], [[0, 0.0], [0.1, 1.0], [1.0, 1.0], [1.3, 0.0]], {"energy": 1.4, "camera_pull": 1.2})
	k.curve(sign, "scale", [[0, Vector3.ONE * 0.5], [0.24, Vector3.ONE * 1.2, 0.5], [0.34, Vector3.ONE]])
	if look.get("struck", false):
		turned(k, Shapes.material("light"), "Turn", 1.6, 1.0, 0.3)
	Forms.accent(k, m, "Accent", 0.2, 0.8, 0.8, 16)

## Current throws the limb out and it clamps shut on them.
static func jolt(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.5, 1.2, 1.2)
	Feats.spark(k, m, "Hit", 2.3, 1.0, 0.0, 7.0)
	for beat: int in 4:
		var at: float = beat * 0.14
		var hoop: MeshInstance3D = k.band("Hoop" + str(beat), 0.72 - beat * 0.05, 0.16, p[1], p[2], 2.0, {"hard": 0.9, "breakup": 0.65, "along_scale": 3.0, "cover": 0.8})
		hoop.position.y = [1.3, 0.75, 1.05, 0.5][beat]
		hoop.rotation = Vector3([0.2, -0.25, 0.1, 0.28][beat], 0, [0.15, 0.2, -0.24, -0.1][beat])
		k.curve(hoop, "scale", [[at, Vector3.ONE * 1.6, 0.5], [at + 0.08, Vector3.ONE], [at + 0.4, Vector3.ONE * 0.94]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.3], [at + 0.12, 0.5], [at + 0.16, 1.1], [at + 0.4, 0.0]])
	for index: int in 4:
		Forms.accent(k, m, "Arc" + str(index), index * 0.13, 0.6, 0.9, 7)
	Feats.chips(k, m, "Chips", 0.02, 26, 1.0)

## The feet go. A low hook at the ankles, a jolt, and stars where the head comes down.
static func tumble(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.2, 1.0, 0.7)
	Feats.cut(k, m, "Hook", 3.4, 0.35, 0.0, 0.1, 0.08, {"tilt": PI * 0.5 + 0.1, "flip": 1.0, "width": 0.3, "reach": 0.7, "through": 0.36, "follow": 2})
	Feats.spark(k, m, "Catch", 1.7, 0.35, 0.05, 7.0)
	Shapes.dust(k, "Dust", Color(0.2, 0.17, 0.15), Color(0.66, 0.59, 0.5), 0.12, 0.7, 26, 0.7)
	Moves.ring(k, m, "Thud", 0.06, 0.14, 0.4, 1.3, 0.35, 0.16)
	k.emit("Grit", 14, 0.13, 0.55, Vector2(0.08, 0.18), k.motes(2, Color(0.5, 0.42, 0.33), Color(0.85, 0.76, 0.62), 1.0), {"from": "ring", "radius": 0.5, "spread": 40.0, "speed": Vector2(1.4, 3.0), "gravity": Vector3(0, -9, 0)})
	k.emit("Stars", 6, 0.2, 0.9, Vector2(0.2, 0.32), k.motes(1, Color(1.0, 0.85, 0.35), Color.WHITE, 1.8), {"from": "ring", "radius": 0.45, "offset": Vector3(0, 1.1, 0), "speed": Vector2(0.3, 0.8), "spin": false, "burst": 0.6})

## Foul life is pushed into a falling body: threads run in over the floor and a dark heart beats twice.
static func undying(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.5, 1.6, 0.9)
	k.mark("Stain", 1.15, Color(0.03, 0.02, 0.05), p[1], 1.0, [[0, 0.0], [0.2, 0.9], [1.3, 0.9], [1.7, 0.0]], [[0, 0.0], [0.3, 1.0], [0.6, 0.4], [0.85, 1.0], [1.6, 0.0]], {"cover": 0.95, "grain": 0.6})
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + 0.4
		var points: Array[Vector3] = []
		for step: int in 14:
			var t: float = step / 13.0
			var bend: float = angle + sin(t * 5.0 + index) * 0.35
			points.append(Vector3(cos(bend), 0, sin(bend)) * lerpf(1.7, 0.12, t) + Vector3.UP * (0.05 + 0.6 * smoothstep(0.55, 1.0, t)))
		Styles.cord(k, "Thread" + str(index), points, 0.055, p, index * 0.04, 0.32, 0.95)
	for beat: int in 2:
		var at: float = 0.36 + beat * 0.36
		Feats.spark(k, m, "Beat" + str(beat), 1.7 - beat * 0.3, 0.75, at, 9.0)
		Moves.ring(k, m, "Pulse" + str(beat), 0.06, at, 0.3, 1.5, 0.4, 0.14)
	k.emit("Rot", 22, 0.35, 1.0, Vector2(0.3, 0.7), Rushes.fog(k, Color(0.03, 0.02, 0.05), p[1] * 0.6, 0.75), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.3, 0), "speed": Vector2(0.4, 1.1), "scale": [[0, 0.3], [0.4, 1.0], [1, 0.9]]})

## The body comes apart into smoke and embers that roll out over the floor around it.
static func cinders(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 1.5)
	var p: Array = m["light"]
	k.pool("FloorLight", area * 1.2, p[1], p[1], 0.9, [[0, 0.0], [0.05, 1.3], [0.6, 0.6], [1.6, 0.0]])
	k.light("Glow", p[1], area * 2.0, Vector3(0, 1.0, 0), [[0, 0.0], [0.05, 2.6], [0.6, 0.9], [1.6, 0.0]])
	Feats.spark(k, m, "Burst", 2.6, 1.0, 0.0, 13.0)
	var smoke: ShaderMaterial = Rushes.fog(k, Color(0.07, 0.055, 0.06), Color(0.42, 0.36, 0.35), 0.7)
	for wave: int in 3:
		var out: float = area * [1.0, 0.75, 0.45][wave]
		k.emit("Smoke" + str(wave), [40, 32, 22][wave], wave * 0.08, 1.4, Vector2(0.45, 1.0), smoke, {"from": "ring", "radius": 0.5, "height": 0.1, "offset": Vector3(0, 0.12 + wave * 0.3, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(out * 1.0, out * 2.0), "radial_curve": [[0, 1.0], [0.4, 0.4], [1, 0.05]], "turbulence": 0.6, "burst": 0.7, "scale": [[0, 0.35], [0.3, 1.0], [0.8, 1.15], [1, 0.8]]})
	k.emit("Embers", 70, 0.02, 1.4, Vector2(0.07, 0.18), k.motes(0, p[1], p[2], 2.6, 0.5), {"radius": 0.6, "offset": Vector3(0, 1.0, 0), "spread": 180.0, "speed": Vector2(0.8, 2.6), "radial": Vector2(area * 0.8, area * 2.0), "radial_curve": [[0, 1.0], [0.5, 0.3], [1, 0.0]], "damping": Vector2(0.5, 1.5), "turbulence": 1.4, "burst": 0.6})

## Its eye opens over it and the look goes out along the floor. brief is a glance.
static func stare(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var stay: float = 0.55 if look.get("brief", false) else 1.0
	Shapes.floor_light(k, m, 1.3, stay + 0.4, 0.8)
	var eye: MeshInstance3D = Moves.picture(k, m, "Eye", EYE, 0.85 if stay < 1.0 else 1.1, [[0, Vector3(0, 2.0, 0)], [stay + 0.3, Vector3(0, 2.1, 0)]], [[0, 0.0], [0.05, 1.0], [stay, 1.0], [stay + 0.3, 0.0]], {"energy": 1.6, "camera_pull": 1.2})
	k.curve(eye, "scale", [[0, Vector3(1.1, 0.05, 1)], [0.06, Vector3(1.1, 0.05, 1)], [0.14, Vector3(1.15, 1.25, 1), 0.5], [0.24, Vector3.ONE], [stay, Vector3.ONE], [stay + 0.12, Vector3(1.1, 0.05, 1)]])
	for index: int in 2:
		Moves.ring(k, m, "Look" + str(index), 0.06, 0.12 + index * 0.12, 0.4, 2.0, 0.45, 0.12)

## Stone climbs the body from the feet, holds it, then cracks and drops away.
static func petrify(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.3, 1.4, 0.7)
	k.mark("Grey", 1.0, (m["solid"][1] as Color) * 0.7, m["solid"][2], 0.3, [[0, 0.0], [0.15, 0.9], [1.2, 0.85], [1.7, 0.0]], [[0, 0.0], [1.7, 0.0]], {"cover": 0.9, "grain": 0.9})
	var random: RandomNumberGenerator = Styles.dice(look, 33)
	for index: int in 18:
		var row: int = index / 6
		var angle: float = index * TAU / 6.0 + row * 0.5
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var size: float = [0.4, 0.36, 0.3][row] * random.randf_range(0.85, 1.15)
		var plate: MeshInstance3D = k.crystal("Plate" + str(index), size, size * 0.62, 710 + index * 3, Blows.facets(m["solid"], random.randf_range(0.75, 1.0)), 6, true)
		var rest: Vector3 = out * [0.42, 0.37, 0.34][row] + Vector3.UP * (0.14 + row * 0.34)
		var at: float = 0.02 + row * 0.14 + (index % 6) * 0.018
		var gone: float = 0.95 + (2 - row) * 0.05 + (index % 5) * 0.02
		k.curve(plate, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.1, Vector3.ONE * 1.18, 0.5], [at + 0.17, Vector3.ONE]])
		k.curve(plate, "position", [[0, rest - Vector3.UP * 0.12], [at + 0.12, rest], [gone, rest, 1.8], [gone + 0.22 + row * 0.07, Vector3(rest.x * 1.9, 0.05, rest.z * 1.9)]])
		k.curve(plate, "rotation", [[0, Vector3(out.z, index, -out.x) * 0.25], [gone, Vector3(out.z, index, -out.x) * 0.25], [gone + 0.35, Vector3(out.z * 2.2, index, -out.x * 2.2)]])
		k.param(plate, "dissolve", [[0, 0.0], [gone + 0.3, 0.0], [gone + 0.6, 1.05]])
	Feats.chips(k, m, "Crack", 0.96, 22, 0.8)
	Shapes.dust(k, "Dust", Color(0.24, 0.24, 0.24), Color(0.72, 0.71, 0.67), 0.98, 0.7, 24, 0.7)
	k.emit("Grit", 20, 0.05, 0.7, Vector2(0.06, 0.14), k.motes(2, m["solid"][1], m["solid"][2], 1.0), {"from": "ring", "radius": 0.5, "direction": Vector3.UP, "spread": 12.0, "speed": Vector2(0.8, 2.0), "burst": 0.2})
