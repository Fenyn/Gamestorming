extends RefCounted
## What the bigger monsters hit with: long axes, clubs, fists, thrown rocks, horns, stingers and feet.
## Same contract as feats.gd: it starts on contact and +z points away from the one who strikes.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const Swarms = preload("res://tools/vfx/spells/hd/swarms.gd")
const STONE: int = 15
const BOOT: int = 20
const IVORY: Array = [Color(0.3, 0.2, 0.14), Color(0.8, 0.7, 0.54), Color(1.0, 0.98, 0.88)]
const SHADE: Color = Color(0.2, 0.16, 0.13)
const DUST: Color = Color(0.7, 0.6, 0.48)

static func facets(hue: Array, tone: float = 1.0) -> Dictionary:
	return {"dark": (hue[0] as Color) * tone, "mid": (hue[1] as Color) * tone, "bright": (hue[2] as Color) * tone, "vein": 0.0, "rim": 0.14}

## A tube that thins from its first point to its last.
static func taper(points: Array[Vector3], from: float, to: float, sides: int = 7) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last: int = points.size() - 1
	var rings: Array = []
	for index: int in points.size():
		var ahead: Vector3 = (points[mini(index + 1, last)] - points[maxi(index - 1, 0)]).normalized()
		var across: Vector3 = ahead.cross(Vector3.UP if absf(ahead.y) < 0.95 else Vector3.RIGHT).normalized()
		var over: Vector3 = across.cross(ahead).normalized()
		var ring: Array[Vector3] = []
		for side: int in sides:
			ring.append((across * cos(side * TAU / sides) + over * sin(side * TAU / sides)) * lerpf(from, to, float(index) / last))
		rings.append(ring)
	for index: int in last:
		for side: int in sides:
			for corner: Array in [[index, side], [index + 1, side + 1], [index + 1, side], [index, side], [index, side + 1], [index + 1, side + 1]]:
				surface.set_uv(Vector2(0, float(corner[0]) / last))
				surface.add_vertex(points[corner[0]] + rings[corner[0]][int(corner[1]) % sides])
	surface.generate_normals()
	return surface.commit()

static func hook(k: Kit, label: String, points: Array[Vector3], from: float, to: float, hue: Array, parent: Node3D = null) -> MeshInstance3D:
	return k.add(label, taper(points, from, to), k.shader("crystal", facets(hue).merged({"rim": 0.3}, true)), parent)

## Cut stones fly from a spot, bounce once and lie still. forward pushes them on past the target.
static func shards(k: Kit, label: String, hue: Array, count: int, at: float, big: float, from: Vector3, reach: float, forward: float, seed_value: int) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	for index: int in count:
		var size: float = big * [1.0, 0.45, 0.7, 0.36, 0.55][index % 5] * random.randf_range(0.9, 1.1)
		var chunk: MeshInstance3D = k.crystal(label + str(index), size, size * 0.6, seed_value + index * 7, facets(hue, random.randf_range(0.82, 1.12)), 6 + index % 3, true)
		var angle: float = index * 2.39996 + 0.4
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle) * 0.8 + forward) * reach * random.randf_range(0.6, 1.0)
		var rest: Vector3 = out + Vector3.UP * size * 0.32
		var land: float = at + random.randf_range(0.26, 0.4)
		k.curve(chunk, "position", [[0, from], [at, from, 0.6], [at + 0.11, from.lerp(rest, 0.45) + Vector3.UP * random.randf_range(0.25, 0.85)], [land, rest, 1.6], [land + 0.08, rest + out * 0.08 + Vector3.UP * 0.16], [land + 0.16, rest + out * 0.13]])
		k.curve(chunk, "rotation", [[at, Vector3(index, index * 2, 0)], [land + 0.16, Vector3(index + random.randf_range(3, 7), index * 2 + random.randf_range(-4, 4), 1)]])
		k.curve(chunk, "scale", [[0, Styles.HIDDEN], [maxf(0.0, at - 0.01), Styles.HIDDEN], [at + 0.01, Vector3.ONE]])
		k.param(chunk, "dissolve", [[0, 0.0], [1.3, 0.0], [1.7, 1.05]])

## The floor breaks up in a ring: slabs of rock tip outward and stay.
static func crater(k: Kit, hue: Array, radius: float, at: float, count: int, seed_value: int) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	for index: int in count:
		var angle: float = index * TAU / count + random.randf_range(-0.2, 0.2)
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var size: float = random.randf_range(0.34, 0.62) * radius
		var slab: MeshInstance3D = k.crystal("Slab" + str(index), size, size * 0.62, seed_value + index * 11, facets(hue, random.randf_range(0.8, 1.05)), 6, true)
		var start: float = at + random.randf_range(0.0, 0.05)
		slab.basis = Basis(Vector3.UP.cross(out).normalized(), random.randf_range(0.5, 0.9))
		var spot: Vector3 = out * radius * random.randf_range(0.85, 1.1)
		k.curve(slab, "position", [[0, spot + Vector3.DOWN * size], [start, spot + Vector3.DOWN * size, 0.4], [start + 0.08, spot + Vector3.UP * size * 0.55], [start + 0.2, spot + Vector3.UP * size * 0.12, 1.6], [1.2, spot + Vector3.UP * size * 0.12], [1.65, spot + Vector3.DOWN * size]])
		k.param(slab, "dissolve", [[0, 0.0], [1.2, 0.0], [1.6, 1.05]])
	var scar: MeshInstance3D = k.mark("Scar", radius * 1.25, Color(0.035, 0.028, 0.024), Color(1.0, 0.6, 0.25), 0.9, [[0, 0.0], [at, 0.0], [at + 0.03, 1.0], [1.3, 0.85], [1.7, 0.0]], [[0, 0.0], [at, 1.2], [at + 0.4, 0.0]], {"radial": 0.9, "cover": 0.85, "grain": 1.1})
	scar.rotation.y = seed_value

## Dust and speed lines on the side the blow drives them out.
static func driven(k: Kit, m: Dictionary, at: float, height: float, power: float) -> void:
	k.emit("Out", 26, at, 0.4, Vector2(0.35, 0.85), k.motes(3, m["light"][1], m["light"][2], 2.2), {"radius": 0.12, "offset": Vector3(0, height, 0.15), "direction": Vector3(0, 0.12, 1), "spread": 26.0, "speed": Vector2(4.0, 9.0) * power, "damping": Vector2(8, 13), "stretch": 8.0, "spin": false})
	Shapes.dust(k, "Dust", SHADE, DUST, at + 0.02, 0.8, 24, 0.6)

## One stroke of a long axe or a tree trunk that goes on through whoever stands there. blunt is for the trunk.
static func swath(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var blunt: bool = look.get("blunt", false)
	var size: float = 5.6
	Shapes.floor_light(k, m, 2.0, 1.1, 1.0)
	Feats.cut(k, m, "Swing", size, 0.95, 0.0, 0.1, 0.1, {"tilt": -1.3, "flip": 1.0, "width": 0.52 if blunt else 0.42, "reach": 1.35, "through": 0.38, "follow": 2, "energy": 1.0 if blunt else 1.45})
	if not blunt:
		Feats.cut(k, Shapes.material("light").merged({"light": m["light"]}, true), "Edge", size * 1.02, 0.95, 0.0, 0.1, 0.14, {"tilt": -1.3, "flip": 1.0, "width": 0.1, "reach": 1.4, "through": 0.38, "follow": 2, "energy": 2.0, "camera_pull": 1.2})
	Feats.cut(k, m, "Echo", size * 0.78, 1.1, 0.06, 0.13, 0.04, {"tilt": -1.25, "flip": 1.0, "width": 0.2, "reach": 1.2, "through": 0.36, "follow": 2, "energy": 0.8, "camera_pull": 0.8})
	Feats.spark(k, m, "Bite", 2.1 if blunt else 1.8, 0.9, 0.04, 8.0 if blunt else 13.0)
	Feats.chips(k, m, "Chips", 0.04, 38, 0.9)
	shards(k, "Stone", Shapes.material("earth")["solid"], 6, 0.05, 0.26, Vector3(0, 0.15, 0), 1.5, 0.3, 310)
	driven(k, m, 0.05, 0.9, 0.9)

## A club comes up from the floor and the one it meets leaves it: a short fat arc, rings of air on the way out, a furrow.
static func clout(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.8, 1.0, 1.0)
	Feats.cut(k, m, "Club", 3.9, 0.9, 0.0, 0.07, 0.07, {"tilt": -0.75, "flip": 1.0, "width": 0.66, "reach": 1.05, "through": 0.36, "follow": 2, "energy": 1.15})
	Feats.cut(k, m, "Tail", 3.1, 0.8, 0.04, 0.1, 0.03, {"tilt": -0.75, "flip": 1.0, "width": 0.26, "reach": 1.2, "through": 0.36, "follow": 2, "energy": 0.8, "camera_pull": 0.8})
	Feats.spark(k, m, "Hit", 3.0, 0.95, 0.0, 14.0)
	Feats.spark(k, m, "Hit2", 1.7, 1.0, 0.07, 9.0)
	for index: int in 5:
		var out: float = (index - 2) * 0.3
		Feats.cut(k, m, "Ray" + str(index), 1.9 - absf(out) * 0.6, 1.0, 0.03, 0.08, 0.05, {"straight": 1.0, "width": 0.11, "tilt": out, "through": -0.7, "follow": 1})
	for index: int in 3:
		var at: float = 0.05 + index * 0.06
		var air: MeshInstance3D = k.band("Air" + str(index), 0.55 - index * 0.07, 0.13, p[1], p[2], 1.5, {"hard": 0.7, "breakup": 0.25, "cover": 0.6})
		air.rotation.x = PI * 0.5
		air.position = Vector3(0, 0.95, 0.55 + index * 0.75)
		k.curve(air, "scale", [[at, Vector3.ONE * 0.4, 0.5], [at + 0.3, Vector3.ONE * 1.5]])
		k.param(air, "amount", [[0, 0.0], [at, 0.0], [at + 0.02, 1.1], [at + 0.3, 0.0]])
		var furrow: MeshInstance3D = k.mark("Furrow" + str(index), 0.62 - index * 0.1, Color(0.035, 0.028, 0.024), Color(1.0, 0.6, 0.25), 0.8, [[0, 0.0], [at, 0.0], [at + 0.03, 0.95], [1.1, 0.85], [1.5, 0.0]], [[0, 0.0], [at, 1.0], [at + 0.3, 0.0]], {"radial": 0.6, "cover": 0.85, "grain": 1.1})
		furrow.position.z = 0.35 + index * 0.7
		furrow.rotation.y = index * 1.9
	shards(k, "Stone", Shapes.material("earth")["solid"], 7, 0.04, 0.3, Vector3(0, 0.15, 0.2), 1.3, 1.0, 340)
	driven(k, m, 0.03, 0.95, 1.2)

## Both fists come down together and the floor gives way under them.
static func wallop(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.9, 1.2, 1.1)
	for index: int in 4:
		var outer: bool = index % 3 == 0
		Feats.cut(k, m, "Fall" + str(index), 2.4 if not outer else 1.6, 1.75, 0.0, 0.05, 0.05, {"straight": 1.0, "tilt": -PI * 0.5, "width": 0.24 if not outer else 0.07, "slide": Vector2((index - 1.5) * 0.36, 0)})
	Feats.spark(k, m, "Fist0", 1.9, 0.85, 0.0, 10.0, Vector2(-0.25, 0))
	Feats.spark(k, m, "Fist1", 1.9, 0.7, 0.03, 10.0, Vector2(0.25, 0))
	Feats.spark(k, Shapes.material("fire"), "Core", 1.3, 0.75, 0.05, 7.0)
	Moves.ring(k, m, "Shock", 0.08, 0.05, 0.4, 2.2, 0.36, 0.28)
	crater(k, Shapes.material("earth")["solid"], 1.05, 0.05, 9, 401)
	Feats.chips(k, m, "Chips", 0.02, 28, 0.7)
	k.emit("Stone", 14, 0.06, 0.75, Vector2(0.12, 0.28), k.shader("glyph", Forms.glyphs(STONE, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 0.7, "spread": 24.0, "speed": Vector2(3.0, 6.0), "gravity": Vector3(0, -13, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	Shapes.dust(k, "Dust", SHADE, DUST, 0.06, 1.0, 34, 0.65)

## The rock that was thrown breaks on them. size makes it a boulder that also breaks the floor.
static func crag(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var size: float = look.get("size", 1.0)
	var hue: Array = m["solid"]
	Shapes.floor_light(k, m, 1.5 * size, 1.0, 0.8)
	Feats.spark(k, m, "Hit", 2.3 * size, 0.95, 0.0, 11.0)
	Feats.spark(k, m, "Hit2", 1.4 * size, 0.85, 0.06, 8.0)
	shards(k, "Piece", hue, 13, 0.0, 0.52 * size, Vector3(0, 0.95, -0.1), 1.35 * size, 0.45, 500 + int(size * 10.0))
	for index: int in 5:
		var out: float = index * TAU / 5.0 + 0.4
		Feats.cut(k, m, "Crack" + str(index), 1.7 * size, 0.95, 0.01, 0.06, 0.03, {"straight": 1.0, "width": 0.07, "tilt": out, "through": -0.75})
	var puff: ShaderMaterial = k.shader("puff", {"ramp": Recipes.smoke_ramp((hue[0] as Color).lerp(hue[1], 0.4), (hue[1] as Color).lerp(hue[2], 0.6)), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.75})
	k.emit("Cloud", 24, 0.01, 0.7, Vector2(0.6, 1.2) * size, puff, {"radius": 0.25, "offset": Vector3(0, 0.85, 0), "speed": Vector2(1.2, 3.4), "damping": Vector2(4, 7), "scale": [[0, 0.4], [0.3, 1.0], [1, 1.25]]})
	k.emit("Grit", 34, 0.0, 0.7, Vector2(0.09, 0.22), k.shader("glyph", Forms.glyphs(STONE, 1, hue)), {"radius": 0.2, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.6, 0.6), "spread": 75.0, "speed": Vector2(2.6, 6.0), "gravity": Vector3(0, -13, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	if size > 1.2:
		crater(k, hue, 0.95, 0.06, 7, 431)
		Moves.ring(k, m, "Shock", 0.08, 0.05, 0.4, 2.0, 0.34, 0.24)

## Long spikes arrive one behind the other, stand in the body and shiver.
static func quills(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.2, 1.2, 0.8)
	var random: RandomNumberGenerator = Styles.dice(look, 95)
	for index: int in 4:
		var at: float = 0.02 + index * 0.05
		var high: float = [1.12, 0.78, 0.96, 0.52][index]
		var side: float = [-0.12, 0.2, 0.26, -0.2][index]
		var spot: Vector3 = Vector3(side, high, -0.16)
		var from: Vector3 = spot + Vector3(side * 0.6, 0.35 + index * 0.08, -2.0)
		var points: Array[Vector3] = []
		for step: int in 7:
			points.append(Vector3(0, sin(step / 6.0 * PI) * 0.05, -1.05 + step / 6.0 * 1.2))
		var quill: MeshInstance3D = hook(k, "Quill" + str(index), points, 0.055, 0.008, IVORY)
		quill.basis = Basis.looking_at(from - spot)
		var turned: Vector3 = quill.rotation
		k.curve(quill, "position", [[0, from], [maxf(0.0, at - 0.05), from], [at, spot]])
		k.curve(quill, "scale", [[0, Styles.HIDDEN], [maxf(0.0, at - 0.05), Styles.HIDDEN], [maxf(0.01, at - 0.04), Vector3.ONE]])
		k.curve(quill, "rotation", [[0, turned], [at, turned], [at + 0.03, turned + Vector3(0.12, 0, 0)], [at + 0.07, turned - Vector3(0.08, 0, 0)], [at + 0.11, turned + Vector3(0.05, 0, 0)], [at + 0.16, turned], [0.95, turned], [1.25, turned + Vector3(0.7, random.randf_range(-0.4, 0.4), 0)]])
		k.param(quill, "dissolve", [[0, 0.0], [0.95, 0.0], [1.3, 1.05]])
		Feats.cut(k, m, "Streak" + str(index), 2.5, high, maxf(0.0, at - 0.03), 0.04, 0.05, {"straight": 1.0, "width": 0.05, "through": 0.42, "follow": 1, "tilt": -0.12})
		Feats.spark(k, m, "Prick" + str(index), 1.05, high, at, 6.0, Vector2(side * 0.7, 0))
	k.emit("Drops", 26, 0.05, 0.6, Vector2(0.08, 0.18), k.motes(0, Shapes.material("blood")["light"][1], Shapes.material("blood")["light"][2], 1.4), {"radius": 0.25, "offset": Vector3(0, 0.9, 0), "direction": Vector3(0, 0.5, 1), "spread": 45.0, "speed": Vector2(1.6, 4.0), "gravity": Vector3(0, -11, 0), "burst": 0.4, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Feats.chips(k, m, "Chips", 0.04, 22, 0.95)

## Two curled horns drive in low and lift.
static func gore(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.3, 0.9, 0.9)
	var head: Node3D = Styles.pivot(k, "Horns")
	k.curve(head, "position", [[0, Vector3(0, -0.35, -0.75), 1.8], [0.06, Vector3(0, -0.05, 0)], [0.2, Vector3(0, 0.42, 0.1), 0.6], [0.5, Vector3(0, 0.4, -0.1)]])
	k.curve(head, "rotation", [[0, Vector3(0.45, 0, 0)], [0.06, Vector3(0.1, 0, 0)], [0.2, Vector3(-0.5, 0, 0)]])
	for side: float in [-1.0, 1.0]:
		var points: Array[Vector3] = []
		for step: int in 15:
			var t: float = step / 14.0
			points.append(Vector3(side * (0.16 + 0.42 * sin(t * 2.5)), 0.45 + 0.75 * t - 0.2 * sin(t * PI), -0.75 + 0.95 * sin(t * PI * 0.6)))
		var horn: MeshInstance3D = hook(k, "Horn%d" % int(side + 1.0), points, 0.13, 0.012, IVORY, head)
		k.param(horn, "dissolve", [[0, 0.0], [0.36, 0.0], [0.62, 1.05]])
		Feats.cut(k, m, "Lift%d" % int(side + 1.0), 2.5, 1.05, 0.05, 0.08, 0.1, {"straight": 1.0, "tilt": PI * 0.5 - side * 0.16, "width": 0.12, "slide": Vector2(side * 0.24, 0)})
		Feats.spark(k, m, "Bite%d" % int(side + 1.0), 1.4, 0.9, 0.05, 8.0, Vector2(side * 0.22, 0))
	Feats.chips(k, m, "Chips", 0.05, 28, 1.0)
	k.emit("Drops", 22, 0.06, 0.65, Vector2(0.09, 0.2), k.motes(0, m["light"][1], m["light"][2], 1.5), {"radius": 0.2, "offset": Vector3(0, 1.0, 0), "direction": Vector3(0, 1, 0.4), "spread": 30.0, "speed": Vector2(2.6, 5.0), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Shapes.dust(k, "Dust", SHADE, DUST, 0.05, 0.6, 16, 0.5)

## A point goes in from above, venom is pumped through it, and it pulls out.
static func stinger(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.3, 1.4, 0.9)
	var tail: Node3D = Styles.pivot(k, "Tail")
	k.curve(tail, "position", [[0, Vector3(0, 0.5, -0.5), 2.0], [0.05, Vector3.ZERO], [0.62, Vector3.ZERO, 0.6], [0.9, Vector3(0, 0.9, -1.1)]])
	var barb: Array[Vector3] = [Vector3(0, 1.2, -0.2), Vector3(0, 1.1, -0.12), Vector3(0, 1.0, -0.02), Vector3(0, 0.9, 0.12)]
	k.param(hook(k, "Barb", barb, 0.085, 0.006, IVORY, tail), "dissolve", [[0, 0.0], [0.7, 0.0], [0.95, 1.05]])
	Feats.cut(k, m, "Stab", 2.3, 1.5, 0.0, 0.05, 0.05, {"straight": 1.0, "tilt": -1.0, "width": 0.12, "through": 0.2, "follow": 2})
	Feats.spark(k, m, "Hit", 1.9, 0.98, 0.03, 9.0)
	Feats.spark(k, m, "Pump", 1.6, 0.98, 0.34, 7.0)
	Swarms.welt(k, m, "Welt", Vector3(0, 0.95, 0.05), 0.08, 0.34)
	for index: int in 2:
		k.emit("Venom" + str(index), 22, 0.05 + index * 0.3, 0.7, Vector2(0.1, 0.24), k.motes(0, p[1], p[2], 1.7), {"radius": 0.1, "offset": Vector3(0, 0.98, 0), "direction": Vector3(0, 0.5, 0.6), "spread": 60.0, "speed": Vector2(1.2, 3.6), "gravity": Vector3(0, -10, 0), "burst": 0.5, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Swarms.drip(k, m, "Run", Vector3(0, 0.9, 0.05), 0.2, 14, 0.1)

## Pointed legs stab down from over the body, one after the other.
static func skewer(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.2, 1.0, 0.8)
	for index: int in 3:
		var at: float = 0.02 + index * 0.08
		var side: float = [-0.34, 0.36, 0.04][index]
		var spot: Vector3 = Vector3(side, [0.72, 0.6, 0.95][index], 0.0)
		var knee: Vector3 = Vector3(side * 1.9, 1.95, -0.8)
		var points: Array[Vector3] = []
		for step: int in 13:
			var t: float = step / 12.0
			points.append(Vector3(side * 1.5, 0.35, -1.75).lerp(knee, t * 2.0) if t < 0.5 else knee.lerp(spot, (t - 0.5) * 2.0))
		var leg: MeshInstance3D = hook(k, "Leg" + str(index), points, 0.1, 0.012, m["solid"])
		var lift: Vector3 = Vector3(side * 0.6, 0.75, -0.5)
		k.curve(leg, "position", [[0, lift], [maxf(0.0, at - 0.05), lift, 2.0], [at, Vector3.ZERO], [at + 0.16, Vector3.ZERO, 1.4], [at + 0.32, lift * 1.2]])
		k.curve(leg, "scale", [[0, Styles.HIDDEN if at > 0.05 else Vector3.ONE], [maxf(0.0, at - 0.05), Styles.HIDDEN if at > 0.05 else Vector3.ONE], [maxf(0.01, at - 0.04), Vector3.ONE]])
		k.param(leg, "dissolve", [[0, 0.0], [at + 0.2, 0.0], [at + 0.42, 1.05]])
		Feats.cut(k, m, "Stab" + str(index), 1.9, spot.y + 0.5, maxf(0.0, at - 0.03), 0.04, 0.04, {"straight": 1.0, "tilt": -PI * 0.5 - side * 0.7, "width": 0.09, "slide": Vector2(side * 0.7, 0)})
		Feats.spark(k, m, "Bite" + str(index), 1.25, spot.y, at, 7.0, Vector2(side * 0.7, 0))
	k.emit("Drops", 26, 0.05, 0.6, Vector2(0.08, 0.19), k.motes(0, Shapes.material("blood")["light"][1], Shapes.material("blood")["light"][2], 1.4), {"radius": 0.3, "offset": Vector3(0, 0.8, 0), "spread": 60.0, "speed": Vector2(1.6, 3.8), "gravity": Vector3(0, -11, 0), "burst": 0.3, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Feats.chips(k, m, "Chips", 0.04, 22, 0.8)
	Shapes.dust(k, "Dust", SHADE, DUST, 0.06, 0.6, 14, 0.45)

## An iron boot comes straight down.
static func boot(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.0, 1.0)
	var sole: MeshInstance3D = Moves.picture(k, m, "Boot", BOOT, 1.35, [[0, Vector3(0, 2.3, 0), 2.0], [0.06, Vector3(0, 0.86, 0)], [0.34, Vector3(0, 0.86, 0), 0.6], [0.55, Vector3(0, 1.7, 0)]], [[0, 1.0], [0.36, 1.0], [0.55, 0.0]], {"recolour": 0.0, "energy": 1.1})
	k.curve(sole, "scale", [[0, Vector3(0.9, 1.15, 1)], [0.05, Vector3(0.9, 1.15, 1)], [0.08, Vector3(1.22, 0.76, 1), 0.5], [0.16, Vector3.ONE]])
	for index: int in 3:
		Feats.cut(k, m, "Fall" + str(index), 1.7, 1.6, 0.0, 0.05, 0.03, {"straight": 1.0, "tilt": -PI * 0.5, "width": 0.09, "slide": Vector2((index - 1) * 0.4, 0)})
	Feats.spark(k, m, "Hit", 2.2, 0.4, 0.06, 12.0)
	Moves.ring(k, m, "Shock", 0.07, 0.06, 0.3, 1.7, 0.32, 0.24)
	crater(k, Shapes.material("earth")["solid"], 0.72, 0.06, 7, 451)
	k.emit("Drops", 34, 0.07, 0.65, Vector2(0.09, 0.22), k.motes(0, Shapes.material("blood")["light"][1], Shapes.material("blood")["light"][2], 1.4), {"from": "ring", "radius": 0.35, "offset": Vector3(0, 0.25, 0), "spread": 28.0, "speed": Vector2(2.0, 4.4), "radial": Vector2(1.4, 3.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Shapes.dust(k, "Dust", SHADE, DUST, 0.07, 0.75, 24, 0.6)

## Broad claws rake one way, stone and hide come off. mirror rakes back the other way.
static func rake(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var back: bool = look.get("mirror", false)
	var claws: int = look.get("claws", 3)
	var size: float = look.get("size", 1.0)
	Shapes.floor_light(k, m, 1.4, 1.0, 0.9)
	for index: int in claws:
		var off: float = index - (claws - 1) * 0.5
		var slide: Vector2 = Vector2(off * 0.36, off * (0.12 if back else -0.12)) * size
		Feats.cut(k, m, "Claw" + str(index), (3.1 - absf(off) * 0.4) * size, 0.95, index * 0.02, 0.08, 0.2, {"tilt": 0.55 if back else -0.55, "flip": 1.0 if back else -1.0, "width": 0.2, "reach": 0.8, "through": 0.44, "follow": 2, "slide": slide})
		Feats.cut(k, Shapes.material("blood"), "Gash" + str(index), (2.0 - absf(off) * 0.3) * size, 0.92, 0.1 + index * 0.02, 0.06, 0.3, {"tilt": 0.55 if back else -0.55, "flip": 1.0 if back else -1.0, "width": 0.09, "reach": 0.6, "through": 0.44, "follow": 2, "slide": slide, "energy": 1.1, "camera_pull": 0.9})
	Feats.spark(k, m, "Bite", 1.7, 0.95, 0.03, 9.0)
	Feats.chips(k, m, "Chips", 0.03, 24, 0.95)
	k.emit("Torn", 20, 0.05, 0.75, Vector2(0.12, 0.28), k.shader("glyph", Forms.glyphs(STONE, 1, m["solid"])), {"radius": 0.25, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.5, 1), "spread": 45.0, "speed": Vector2(2.4, 5.4), "gravity": Vector3(0, -12, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	k.emit("Drops", 22, 0.06, 0.65, Vector2(0.09, 0.2), k.motes(0, Shapes.material("blood")["light"][1], Shapes.material("blood")["light"][2], 1.5), {"radius": 0.25, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.5, 1), "spread": 50.0, "speed": Vector2(2.0, 5.0), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## What crosses the board before the blow: a stone cut like the pieces it breaks into, or one long spike.
static func thrown(k: Kit, head: Node3D, kind: String) -> void:
	if kind == "quill":
		for index: int in 5:
			var spot: Vector3 = Vector3(sin(index * 2.4) * 0.3, cos(index * 2.4) * 0.26, 0.45 - index * 0.32)
			var points: Array[Vector3] = []
			for step: int in 7:
				points.append(spot + Vector3(0, 0, 0.45 - step / 6.0 * 0.9))
			hook(k, "Quill" + str(index), points, 0.05, 0.008, IVORY, head)
		return
	var hue: Array = Shapes.material({"rock": "earth", "boulder": "rock"}.get(kind, kind))["solid"]
	var size: float = 1.15 if kind == "boulder" else 0.78
	var stone: MeshInstance3D = k.crystal(String(head.name) + "Rock", size, size * 0.62, 9, facets(hue), 7, true)
	k.hang(stone, head)
	k.curve(stone, "rotation", [[0, Vector3.ZERO], [0.6, Vector3(-9.0, 2.0, 1.0)]])
