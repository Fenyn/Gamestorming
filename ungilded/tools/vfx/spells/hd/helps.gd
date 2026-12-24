extends RefCounted
## What a monster does for itself or its side: armour, healing, orders, and what its own body makes. Same contract as feats.gd.
const Recipes: Script = preload("res://tools/vfx/spells/hd/recipes.gd")
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const Rushes = preload("res://tools/vfx/spells/hd/rushes.gd")
const BOOT: int = 20
const HEART: int = 28

## The body stokes itself: hoops of flame climb it one after another and stay as a coat of short tongues.
static func mantle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.6, 1.7, 1.4)
	Moves.ring(k, m, "Catch", 0.04, 0.06, 0.4, 1.25, 0.5, 0.22)
	for wave: int in 4:
		Forms.puffs(k, m, "Coat" + str(wave), 26, 0.08 + wave * 0.17, 0.8, Vector2(0.34, 0.72), {"from": "ring", "radius": 0.8, "inner": 0.55, "height": 0.3 + wave * 0.35, "offset": Vector3(0, 0.25 + wave * 0.3, 0), "direction": Vector3.UP, "spread": 10.0, "speed": Vector2(0.9, 2.1), "burst": 0.3, "scale": [[0, 0.5], [0.25, 1.0], [1, 0.1]]}, 0.95)
	k.emit("Sparks", 34, 0.1, 1.1, Vector2(0.06, 0.16), k.motes(0, p[1], p[2], 2.4, 0.4), {"from": "ring", "radius": 0.6, "height": 1.0, "offset": Vector3(0, 0.6, 0), "direction": Vector3.UP, "spread": 26.0, "speed": Vector2(0.8, 2.2), "turbulence": 0.8})

## The order lands on an ally: the feet get a kick of speed and streaks run up past the body.
static func spur(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.2, 1.2, 0.9)
	Moves.ring(k, m, "Kick", 0.06, 0.08, 0.3, 1.2, 0.35, 0.16)
	for index: int in 6:
		var side: float = (index - 2.5) * 0.3
		Feats.cut(k, m, "Rise" + str(index), 1.3 - absf(side) * 0.5, 0.55 + absf(side) * 0.3, 0.08 + (index % 3) * 0.07, 0.12, 0.1, {"straight": 1.0, "width": 0.08, "through": -0.5, "follow": 1, "slide": Vector2(side, 0.0)})
	var boot: MeshInstance3D = Moves.picture(k, m, "Boot", BOOT, 0.8, [[0, Vector3(0, 1.75, 0)], [0.2, Vector3(0, 2.15, 0), 0.5], [1.3, Vector3(0, 2.25, 0)]], [[0, 0.0], [0.08, 0.0], [0.14, 1.0], [0.95, 1.0], [1.25, 0.0]], {"energy": 1.0, "camera_pull": 1.2})
	k.curve(boot, "scale", [[0, Vector3.ONE * 0.5], [0.2, Vector3.ONE * 1.2, 0.5], [0.3, Vector3.ONE]])
	Shapes.dust(k, "Dust", Color(0.2, 0.17, 0.15), Color(0.62, 0.56, 0.5), 0.08, 0.6, 14, 0.5)

## The cap drinks: blood climbs off the floor in strings, meets over the head and runs back down the face.
static func soak(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.7, 0.9)
	k.mark("Pool", 1.15, m["solid"][0], m["solid"][1], 0.7, [[0, 0.0], [0.1, 0.95], [0.5, 0.9], [0.9, 0.0]], [[0, 0.0], [1.8, 0.0]], {"cover": 0.95, "grain": 0.4})
	for index: int in 7:
		var angle: float = index * TAU / 7.0 + 0.3
		var points: Array[Vector3] = []
		for step: int in 12:
			var t: float = step / 11.0
			var out: float = lerpf(1.0, 0.1, smoothstep(0.35, 1.0, t)) + sin(t * PI) * 0.12
			points.append(Vector3(cos(angle + t * 1.1) * out, lerpf(0.04, 1.62, t * t), sin(angle + t * 1.1) * out))
		Styles.cord(k, "String" + str(index), points, 0.06, m["solid"], 0.06 + index * 0.035, 0.3, 0.6 + index * 0.02, {"rim": 0.6})
	Feats.spark(k, m, "Full", 1.7, 1.65, 0.52, 9.0)
	k.emit("Run", 26, 0.55, 0.75, Vector2(0.09, 0.2), k.motes(0, p[1], p[2], 1.1), {"from": "ring", "radius": 0.24, "offset": Vector3(0, 1.62, 0), "direction": Vector3.UP, "spread": 60.0, "speed": Vector2(0.6, 1.7), "gravity": Vector3(0, -7, 0), "burst": 0.4, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	for beat: int in 2:
		Moves.ring(k, m, "Beat" + str(beat), 0.06, 0.56 + beat * 0.24, 0.4, 1.4, 0.4, 0.15)

## A lump of the jelly lands on the body, spreads over it and knits. mend shows the hurt closing.
static func slather(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.6, 1.0)
	Feats.spark(k, m, "Splat", 2.0, 1.2, 0.0, 11.0)
	for index: int in 12:
		var row: int = index % 4
		var angle: float = index * 2.39996
		var size: float = [0.42, 0.34, 0.38, 0.3][row]
		var rest: Vector3 = Vector3(cos(angle) * 0.42, 0.35 + row * 0.37, sin(angle) * 0.42)
		var at: float = 0.03 + absf(row - 2) * 0.09
		var blob: MeshInstance3D = k.crystal("Blob" + str(index), size, size * 0.9, 1010 + index * 3, Shapes.colours(m["solid"]).merged({"vein": 0.0, "rim": 0.7}), 7, true)
		k.curve(blob, "position", [[0, Vector3(0, 1.2, 0.3)], [at, Vector3(0, 1.2, 0.3)], [at + 0.16, rest, 0.6], [1.0, rest + Vector3.DOWN * 0.08], [1.5, rest * Vector3(0.8, 1, 0.8)]])
		k.curve(blob, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.12, Vector3.ONE * 1.3, 0.6], [at + 0.24, Vector3(1.1, 0.9, 1.1)], [0.9, Vector3(1.0, 1.05, 1.0)], [1.5, Vector3.ONE * 0.15]])
	k.emit("Drops", 24, 0.02, 0.6, Vector2(0.09, 0.22), k.motes(0, p[1], p[2], 1.3), {"radius": 0.25, "offset": Vector3(0, 1.1, 0), "spread": 70.0, "speed": Vector2(1.2, 3.2), "gravity": Vector3(0, -10, 0), "burst": 0.8, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	knit(k, Shapes.material("void"), 0.6)

## Marks of a wound that shut: short lines close from both ends, then specks rise.
static func knit(k: Kit, m: Dictionary, at: float) -> void:
	for index: int in 3:
		Feats.cut(k, m, "Seam" + str(index), 1.2, 0.7 + index * 0.36, at + index * 0.09, 0.14, 0.1, {"straight": 1.0, "tilt": [1.0, -0.9, 1.25][index], "width": 0.09, "through": 0.0, "follow": 1, "energy": 1.4})
	k.emit("Mend", 26, at + 0.05, 1.0, Vector2(0.1, 0.22), k.motes(1, m["light"][1], m["light"][2], 1.8), {"from": "ring", "radius": 0.55, "height": 0.9, "offset": Vector3(0, 0.5, 0), "direction": Vector3.UP, "spread": 12.0, "speed": Vector2(0.6, 1.5), "spin": false, "burst": 0.3})

## A swarm gets more of itself: its bodies pour out of the middle and the mass swells past its old edge.
static func swell(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.7, 1.6, 1.0)
	for beat: int in 3:
		var at: float = 0.04 + beat * 0.2
		Moves.ring(k, m, "Edge" + str(beat), 0.08, at, 0.6, 1.4 + beat * 0.45, 0.4, 0.18)
		k.emit("More" + str(beat), 26, at, 0.9, Vector2(0.14, 0.3), k.motes(2, m["solid"][1], m["solid"][2], 1.0), {"radius": 0.4, "offset": Vector3(0, 0.6, 0), "direction": Vector3.UP, "spread": 80.0, "speed": Vector2(0.8, 2.4), "radial": Vector2(1.4, 3.6), "radial_curve": [[0, 1.0], [0.5, 0.3], [1, -0.2]], "turbulence": 1.6, "burst": 0.6, "scale": [[0, 0.3], [0.2, 1.0], [0.8, 1.0], [1, 0.0]]})
	k.mark("Under", 1.9, Color(0.05, 0.03, 0.03), p[1], 0.8, [[0, 0.0], [0.5, 0.75], [1.2, 0.7], [1.7, 0.0]], [[0, 0.0], [0.4, 0.8], [1.2, 0.0]], {"radial": 0.6, "cover": 0.8, "grain": 0.8})

## Water runs out over the whole area in one low wall, and everything it passed drips and steams.
static func douse(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 1.5)
	var p: Array = m["light"]
	k.pool("FloorLight", area * 1.2, p[1], p[1], 0.7, [[0, 0.0], [0.08, 1.0], [0.7, 0.5], [1.7, 0.0]])
	k.mark("Wet", area * 1.12, m["solid"][0], p[2], 0.5, [[0, 0.0], [0.1, 0.5], [0.5, 0.85], [1.2, 0.7], [1.85, 0.0]], [[0, 0.0], [0.3, 0.7], [0.9, 0.0]], {"cover": 0.7, "grain": 0.25})
	for wave: int in 2:
		var at: float = wave * 0.17
		var wall: MeshInstance3D = k.band("Wall" + str(wave), 1.0, 0.24 - wave * 0.08, m["solid"][1], p[2], 0.9, {"hard": 0.9, "breakup": 0.15, "cover": 0.9})
		k.curve(wall, "scale", [[0, Vector3(0.4, 0.3, 0.4)], [at, Vector3(0.4, 0.3, 0.4), 0.55], [at + 0.45, Vector3(area, 1.0, area)], [at + 0.8, Vector3(area * 1.08, 0.15, area * 1.08)]])
		k.param(wall, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.2], [at + 0.45, 1.0], [at + 0.8, 0.0]])
	for ring: int in 3:
		var out: float = area * (0.35 + ring * 0.3)
		k.emit("Crown" + str(ring), 26 + ring * 14, 0.04 + ring * 0.13, 0.65, Vector2(0.12, 0.32), k.motes(0, p[1], p[2], 1.5), {"from": "ring", "radius": out, "inner": out * 0.85, "offset": Vector3(0, 0.15, 0), "direction": Vector3.UP, "spread": 22.0, "speed": Vector2(2.0, 4.0), "radial": Vector2(0.6, 1.6), "gravity": Vector3(0, -11, 0), "burst": 0.8, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Forms.puffs(k, Shapes.material("mist"), "Steam", 34, 0.5, 1.1, Vector2(0.4, 0.9), {"from": "ring", "radius": area * 0.85, "inner": area * 0.2, "offset": Vector3(0, 0.2, 0), "speed": Vector2(0.3, 0.9)}, 0.4)

## Six thin strands slide out of the body, sway and hang ready.
static func strands(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.4, 0.6)
	for index: int in 6:
		var angle: float = index * TAU / 6.0 + 0.35
		var arm: Node3D = Styles.pivot(k, "Arm" + str(index))
		var points: Array[Vector3] = []
		for step: int in 15:
			var t: float = step / 14.0
			var out: float = 0.35 + t * (1.9 + (index % 2) * 0.35)
			var bend: float = angle + sin(t * 4.0 + index * 1.7) * 0.26 * t
			points.append(Vector3(cos(bend) * out, 1.25 + (index % 3) * 0.2 + sin(t * PI) * 0.65 - t * 0.75, sin(bend) * out))
		Styles.cord(k, "Strand" + str(index), points, 0.075, m["solid"], 0.02 + index * 0.045, 0.34, 1.3, {"rim": 0.7}, arm)
		k.curve(arm, "rotation", [[0, Vector3(0, -0.35, 0)], [0.4 + index * 0.045, Vector3(0, 0.1, 0), 0.6], [0.8, Vector3(0, -0.07, 0)], [1.2, Vector3(0, 0.05, 0)], [1.6, Vector3.ZERO]])
	k.emit("Drip", 22, 0.25, 0.8, Vector2(0.08, 0.17), k.motes(0, m["light"][1], m["light"][2], 1.2), {"from": "ring", "radius": 1.6, "inner": 0.6, "height": 0.5, "offset": Vector3(0, 1.2, 0), "direction": Vector3.DOWN, "spread": 10.0, "speed": Vector2(0.1, 0.5), "gravity": Vector3(0, -7, 0)})

## Flesh grows back: seams shut across the body, a heart beats over it, and new skin steams.
static func regrow(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var green: Dictionary = Shapes.material("vitality")
	Shapes.floor_light(k, green, 1.5, 1.7, 1.1)
	if look.get("armor", false):
		castoff(k, Shapes.material("iron"))
	for index: int in 5:
		var at: float = 0.05 + index * 0.08
		Feats.cut(k, Shapes.material("blood"), "Wound" + str(index), 0.95 - (index % 2) * 0.2, 0.6 + index * 0.24, at, 0.1, 0.2, {"straight": 1.0, "tilt": [1.0, -1.1, 1.3, -0.8, 1.1][index], "width": 0.1, "through": 0.0, "follow": 1, "energy": 0.8, "slide": Vector2([-0.2, 0.18, -0.08, 0.24, 0.0][index], 0.0)})
	for index: int in 5:
		var angle: float = index * TAU / 5.0
		var points: Array[Vector3] = []
		for step: int in 12:
			var t: float = step / 11.0
			points.append(Vector3(cos(angle + t * 2.6) * 0.62, 0.1 + t * 1.75, sin(angle + t * 2.6) * 0.62))
		Styles.cord(k, "Sinew" + str(index), points, 0.05, m["solid"], 0.12 + index * 0.05, 0.4, 0.85, {"rim": 0.6})
	var heart: MeshInstance3D = Moves.picture(k, m, "Heart", HEART, 0.8, [[0, Vector3(0, 2.2, 0)], [1.5, Vector3(0, 2.35, 0)]], [[0, 0.0], [0.4, 0.0], [0.48, 1.0], [1.25, 1.0], [1.5, 0.0]], {"energy": 0.8, "camera_pull": 1.2})
	k.curve(heart, "scale", [[0, Vector3.ONE * 0.6], [0.44, Vector3.ONE * 0.6], [0.52, Vector3.ONE * 1.3, 0.5], [0.64, Vector3.ONE], [0.86, Vector3.ONE], [0.93, Vector3.ONE * 1.22, 0.5], [1.05, Vector3.ONE]])
	for beat: int in 2:
		Moves.ring(k, green, "Beat" + str(beat), 0.06, 0.5 + beat * 0.41, 0.4, 1.5, 0.4, 0.16)
	k.emit("Life", 34, 0.45, 1.0, Vector2(0.12, 0.26), k.motes(1, green["light"][1], green["light"][2], 1.8), {"from": "ring", "radius": 0.65, "height": 1.0, "offset": Vector3(0, 0.4, 0), "direction": Vector3.UP, "spread": 10.0, "speed": Vector2(0.7, 1.7), "spin": false, "burst": 0.3})
	Forms.puffs(k, Shapes.material("mist"), "Steam", 14, 0.4, 1.0, Vector2(0.35, 0.7), {"from": "ring", "radius": 0.5, "height": 0.8, "offset": Vector3(0, 0.8, 0), "speed": Vector2(0.4, 1.0)}, 0.35)

## Plates of armour are cut loose, fall outward and lie on the floor.
static func castoff(k: Kit, m: Dictionary) -> void:
	for index: int in 9:
		var angle: float = index * 2.39996 + 0.4
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var high: float = 0.55 + (index % 3) * 0.5
		var size: float = [0.38, 0.28, 0.33][index % 3]
		var land: float = 0.24 + high * 0.17 + index * 0.012
		var plate: MeshInstance3D = k.crystal("Armor" + str(index), size, size * 0.8, 1120 + index * 5, Blows.facets(m["solid"], 0.8 + (index % 3) * 0.12).merged({"rim": 0.7}, true), 6, true)
		k.curve(plate, "position", [[0, out * 0.5 + Vector3.UP * high], [0.03 + index * 0.012, out * 0.5 + Vector3.UP * high, 0.8], [land, out * 1.25 + Vector3.UP * 0.08, 1.6], [land + 0.08, out * 1.4 + Vector3.UP * 0.2], [land + 0.16, out * 1.5 + Vector3.UP * 0.06]])
		k.curve(plate, "rotation", [[0, Vector3(0, -angle, 0)], [land + 0.16, Vector3(PI * 0.5 + index * 0.1, -angle + 1.5, 0.3)]])
		k.curve(plate, "scale", [[0, Vector3(1, 1, 0.18)]])
		k.param(plate, "dissolve", [[0, 0.0], [1.2, 0.0], [1.65, 1.05]])
	Feats.chips(k, Shapes.material("light"), "Buckles", 0.02, 24, 1.1)

## The floor under the body goes soft: it sags to mud, and fat bubbles swell and break.
static func mire(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = maxf(look.get("area", 0.0), 1.0)
	Shapes.floor_light(k, m, area * 1.3, 1.6, 0.5)
	k.mark("Mud", area * 1.75, Color(0.1, 0.055, 0.035), Color(0.34, 0.19, 0.1), 0.5, [[0, 0.0], [0.35, 0.95], [1.4, 0.95], [1.9, 0.0]], [[0, 0.0], [0.5, 0.8], [1.6, 0.0]], {"radial": 0.0, "cover": 0.97, "grain": 0.35})
	var spots: Array[Vector3] = Styles.spots(area * 1.45, 9)
	var wet: Dictionary = {"solid": [Color(0.12, 0.06, 0.04), Color(0.4, 0.23, 0.13), Color(0.86, 0.64, 0.44)], "light": [Color(0.12, 0.06, 0.04), Color(0.4, 0.23, 0.13), Color(0.86, 0.64, 0.44)], "matter": "liquid", "hard": false, "mote": 0}
	for index: int in 9:
		var at: float = 0.12 + index * 0.1
		k.emit("Bubble" + str(index), 1, at, 0.4, Vector2(0.42, 0.42) * [1.2, 0.8, 1.0][index % 3], k.motes(0, wet["solid"][1], wet["solid"][2], 0.9), {"offset": spots[index] + Vector3.UP * 0.12, "direction": Vector3.UP, "spread": 1.0, "speed": Vector2(0.2, 0.3), "burst": 1.0, "spin": false, "scale": [[0, 0.1], [0.7, 1.0], [0.9, 1.25], [1, 0.0]]})
		k.emit("Pop" + str(index), 7, at + 0.38, 0.45, Vector2(0.1, 0.2), k.motes(0, wet["solid"][1], wet["solid"][2], 0.9), {"radius": 0.12, "offset": spots[index] + Vector3.UP * 0.3, "direction": Vector3.UP, "spread": 50.0, "speed": Vector2(1.0, 2.4), "gravity": Vector3(0, -9, 0), "burst": 1.0, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## Sound goes out as sharp rings, and each one is flatter and slower than the last until the air is still.
static func stillness(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.6, 1.7, 0.7)
	for index: int in 4:
		var at: float = index * 0.13
		var ring: MeshInstance3D = k.band("Wave" + str(index), 1.0, 0.3 - index * 0.06, p[1], p[2], 1.2 - index * 0.22, {"hard": 0.85, "breakup": 0.1 + index * 0.05, "cover": 0.55})
		ring.position.y = 0.95 - index * 0.2
		k.curve(ring, "scale", [[0, Vector3.ONE * 0.4], [at, Vector3.ONE * 0.4, 0.5], [at + 0.5 + index * 0.1, Vector3(3.6 - index * 0.5, 0.12, 3.6 - index * 0.5)]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 0.9], [at + 0.35, 0.6], [at + 0.55 + index * 0.1, 0.0]])
	var dome: MeshInstance3D = k.band("Close", 1.15, 0.5, p[0], p[1], 0.7, {"hard": 0.3, "breakup": 0.2, "cover": 0.4})
	k.curve(dome, "scale", [[0, Vector3(1.9, 1.1, 1.9)], [0.55, Vector3(1.9, 1.1, 1.9), 0.6], [1.0, Vector3(0.8, 0.9, 0.8)]])
	k.param(dome, "amount", [[0, 0.0], [0.5, 0.0], [0.7, 0.8], [1.2, 0.5], [1.7, 0.0]])
	k.emit("Settle", 40, 0.4, 1.3, Vector2(0.05, 0.13), k.motes(0, p[1], p[2], 1.4, 0.3), {"from": "ring", "radius": 2.6, "inner": 0.6, "height": 1.4, "offset": Vector3(0, 1.3, 0), "direction": Vector3.DOWN, "spread": 4.0, "speed": Vector2(0.5, 1.0), "damping": Vector2(0.5, 1.0), "burst": 0.6})

## The dark comes up from the floor and closes round the body like a cloak.
static func cloak(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var dark: Color = Color(0.02, 0.015, 0.05)
	var dim: Color = Color(0.26, 0.24, 0.46)
	Shapes.floor_light(k, m, 1.6, 1.7, 0.8)
	k.mark("Dark", 1.7, dark, p[1], 0.8, [[0, 0.0], [0.25, 0.95], [1.1, 0.9], [1.75, 0.0]], [[0, 0.0], [0.25, 0.9], [1.0, 0.0]], {"cover": 0.95, "grain": 0.5})
	for wave: int in 2:
		k.emit("Gather" + str(wave), 46, wave * 0.12, 0.6, Vector2(0.4, 0.9), Rushes.fog(k, dark, dim, 0.9), {"from": "ring", "radius": 1.9, "inner": 1.5, "offset": Vector3(0, 0.2, 0), "speed": Vector2(0.1, 0.3), "radial": Vector2(-3.4, -2.4), "burst": 0.7, "scale": [[0, 0.4], [0.4, 1.0], [1, 0.7]]})
	Moves.ring(k, m, "Close", 0.07, 0.0, 2.0, 0.6, 0.45, 0.14)
	k.emit("Smoke", 90, 0.35, 1.3, Vector2(0.35, 0.8), Rushes.fog(k, dark, dim, 0.8), {"from": "ring", "radius": 0.7, "inner": 0.5, "height": 0.9, "offset": Vector3(0, 0.6, 0), "direction": Vector3.UP, "spread": 10.0, "speed": Vector2(0.6, 1.5), "burst": 0.3, "scale": [[0, 0.3], [0.4, 1.0], [1, 0.6]]})

## Old linen whips out, winds round the one who struck, and the prayer on it burns.
static func bandage(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var linen: Array = [Color(0.3, 0.23, 0.14), Color(0.72, 0.62, 0.44), Color(1.0, 0.95, 0.8)]
	Shapes.floor_light(k, m, 1.4, 1.6, 1.0)
	for index: int in 4:
		var turn: float = index * TAU / 4.0
		var way: float = 1.0 if index % 2 == 0 else -1.0
		var points: Array[Vector3] = []
		for step: int in 26:
			var t: float = step / 25.0
			var out: float = lerpf(1.7, 0.5, smoothstep(0.0, 0.3, t))
			points.append(Vector3(cos(turn + way * t * 9.0) * out, 0.12 + index * 0.16 + t * 1.25, sin(turn + way * t * 9.0) * out))
		Styles.cord(k, "Strip" + str(index), points, 0.075, linen, index * 0.05, 0.36, 1.0 + index * 0.06, {"rim": 0.25})
	for beat: int in 2:
		Feats.spark(k, m, "Pray" + str(beat), 2.0 - beat * 0.5, 1.0, 0.42 + beat * 0.25, 8.0)
	Moves.ring(k, m, "Rite", 0.06, 0.42, 0.4, 1.5, 0.45, 0.16)
	k.emit("Ash", 26, 0.6, 1.1, Vector2(0.08, 0.2), k.motes(1, m["light"][1], m["light"][2], 1.8, 0.4), {"from": "ring", "radius": 0.6, "height": 1.0, "offset": Vector3(0, 0.6, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.5, 1.4), "turbulence": 0.6})

## Glass bursts out of the body and what was in it goes everywhere.
static func glassburst(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 1.5)
	var p: Array = m["light"]
	k.pool("FloorLight", area * 1.2, p[1], p[1], 0.9, [[0, 0.0], [0.05, 1.3], [0.6, 0.6], [1.6, 0.0]])
	Feats.spark(k, Shapes.material("light"), "Break", 2.6, 1.2, 0.0, 11.0)
	var random: RandomNumberGenerator = Styles.dice(look, 71)
	for index: int in 14:
		var angle: float = index * 2.39996
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle)) * area * random.randf_range(0.45, 1.0)
		var land: float = random.randf_range(0.34, 0.55)
		var size: float = random.randf_range(0.28, 0.56)
		var glass: MeshInstance3D = k.crystal("Glass" + str(index), size, size * 0.42, 1310 + index * 3, Shapes.colours(Shapes.material("spirit")["solid"]).merged({"vein": 0.2, "rim": 1.0}), 4)
		k.curve(glass, "position", [[0, Vector3(0, 1.2, 0)], [land * 0.5, out * 0.55 + Vector3.UP * random.randf_range(1.4, 1.9), 0.7], [land, out + Vector3.UP * 0.06, 1.7]])
		k.curve(glass, "rotation", [[0, Vector3(index, 0, index)], [land, Vector3(index + 7.0, 2.0, index + 5.0)]])
		k.param(glass, "dissolve", [[0, 0.0], [1.0, 0.0], [1.4, 1.05]])
	for wave: int in 2:
		k.emit("Spill" + str(wave), 46, 0.02 + wave * 0.08, 0.75, Vector2(0.12, 0.34), k.motes(0, p[1], p[2], 1.5), {"radius": 0.35, "offset": Vector3(0, 1.2, 0), "direction": Vector3.UP, "spread": 80.0, "speed": Vector2(1.6, 4.0), "radial": Vector2(area * 1.0, area * 2.4), "radial_curve": [[0, 1.0], [0.6, 0.3], [1, 0.0]], "gravity": Vector3(0, -9, 0), "burst": 0.8, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	k.mark("Pool", area * 1.05, m["solid"][0], p[1], 0.8, [[0, 0.0], [0.15, 0.0], [0.45, 0.8], [1.2, 0.7], [1.8, 0.0]], [[0, 0.0], [0.45, 0.8], [1.2, 0.0]], {"radial": 0.7, "cover": 0.8, "grain": 0.6})
	# Clear keeps the middle open, so the one it bursts from can be seen.
	var clear: bool = look.get("clear", false)
	var fume: Vector2 = Vector2(0.3, 0.6) if clear else Vector2(0.45, 1.0)
	Forms.puffs(k, m, "Fume", 26 if clear else 34, 0.1, 1.2 if not clear else 0.9, fume, {"from": "ring", "radius": area * (0.95 if clear else 0.6), "inner": area * 0.7 if clear else 0.3, "offset": Vector3(0, 0.12 if clear else 0.3, 0), "speed": Vector2(0.2, 0.5) if clear else Vector2(0.4, 1.1)}, 0.45 if clear else 0.55)

## A horse from below: a burning hole opens, black smoke and flame climb out of it, and hoofs strike sparks.
static func charger(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.gate(k, m, look)
	Forms.puffs(k, m, "Rim", 40, 0.18, 0.7, Vector2(0.34, 0.8), {"from": "ring", "radius": 1.25, "inner": 1.0, "height": 0.1, "offset": Vector3(0, 0.15, 0), "direction": Vector3.UP, "spread": 8.0, "speed": Vector2(1.0, 2.6), "burst": 0.1, "scale": [[0, 0.5], [0.25, 1.0], [1, 0.1]]}, 0.95)
	Forms.puffs(k, Shapes.material("shadow"), "Smoke", 34, 0.3, 1.1, Vector2(0.6, 1.2), {"from": "ring", "radius": 0.7, "inner": 0.1, "height": 0.4, "offset": Vector3(0, 0.3, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(1.2, 2.8), "burst": 0.2}, 0.9)
	for beat: int in 4:
		var at: float = 0.62 + beat * 0.13
		var foot: Vector3 = Vector3([-0.55, 0.5, -0.4, 0.6][beat], 0.08, [0.5, 0.6, -0.4, -0.3][beat])
		k.emit("Hoof" + str(beat), 14, at, 0.4, Vector2(0.08, 0.2), k.motes(0, m["light"][1], m["light"][2], 2.4, 0.4), {"radius": 0.08, "offset": foot, "direction": Vector3.UP, "spread": 70.0, "speed": Vector2(2.0, 4.5), "gravity": Vector3(0, -9, 0), "burst": 1.0, "stretch": 3.0, "spin": false})
		Moves.ring(k, m, "Beat" + str(beat), 0.03, at, 0.3, 0.7, 0.5, 0.14)

## Half a body of slime lets go: gobs drop from the old body into the new space, run together and settle.
static func bud(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 2.0, 1.7, 1.1)
	k.mark("Slick", 2.0, m["solid"][0], m["solid"][1], 0.6, [[0, 0.0], [0.4, 0.9], [1.3, 0.85], [1.85, 0.0]], [[0, 0.0], [0.4, 0.8], [1.3, 0.0]], {"radial": 0.0, "cover": 0.9, "grain": 0.3})
	var goo: ShaderMaterial = k.shader("puff", {"ramp": Recipes.smoke_ramp(m["solid"][1] * 0.8, (m["solid"][1] as Color).lerp(m["solid"][2], 0.75)), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.26, "roughness_amount": 0.7, "opacity": 1.0})
	for wave: int in 3:
		k.emit("Fall" + str(wave), 9, wave * 0.1, 0.42, Vector2(0.32, 0.62), goo, {"from": "ring", "radius": 0.95, "inner": 0.1, "height": 0.3, "offset": Vector3(0, 1.7, 0), "direction": Vector3.DOWN, "spread": 6.0, "speed": Vector2(1.6, 2.4), "gravity": Vector3(0, -9, 0), "burst": 0.7, "spin": false, "scale": [[0, 0.3], [0.2, 1.0], [0.9, 1.0], [1, 0.2]]})
	k.emit("Heap", 34, 0.34, 1.05, Vector2(0.45, 0.85), goo, {"from": "ring", "radius": 1.0, "inner": 0.0, "height": 0.25, "offset": Vector3(0, 0.22, 0), "direction": Vector3.UP, "spread": 20.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(-0.9, -0.3), "burst": 0.6, "spin": false, "scale": [[0, 0.2], [0.2, 1.15], [0.35, 0.9], [0.55, 1.1], [0.8, 0.95], [1, 0.0]]})
	for wave: int in 2:
		k.emit("Splash" + str(wave), 26, 0.3 + wave * 0.16, 0.6, Vector2(0.1, 0.26), k.motes(0, p[1], p[2], 1.2), {"from": "ring", "radius": 1.0, "inner": 0.3, "offset": Vector3(0, 0.15, 0), "direction": Vector3.UP, "spread": 48.0, "speed": Vector2(1.6, 3.8), "gravity": Vector3(0, -10, 0), "burst": 0.8, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Moves.ring(k, m, "Close", 0.06, 0.85, 0.5, 1.7, 0.5, 0.2)
