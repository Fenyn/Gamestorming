extends RefCounted
## How the bigger monsters take hold and how they come on: strands, vines, a chain, water, a dive, and what each stride of a
## charge leaves. Same contract as feats.gd: +z points away from the one who strikes.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
const Tricks = preload("res://tools/vfx/spells/hd/tricks.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const Blows = preload("res://tools/vfx/spells/hd/blows.gd")
const STONE: int = 15
const SKULL: int = 26

static func fog(k: Kit, dark: Color, light: Color, opacity: float) -> ShaderMaterial:
	return k.shader("puff", {"ramp": Recipes.smoke_ramp(dark, light), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": opacity})

## The way of something long that flies at the body and winds round it. way 1 or -1.
static func wound(from: Vector3, turns: float, low: float, high: float, wide: float, way: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var meets: Vector3 = Vector3(wide * way, lerpf(low, high, 0.5), -0.1)
	for step: int in 14:
		var t: float = step / 14.0
		points.append(from.lerp(meets, t) + Vector3(way * 0.35 * sin(t * PI), 0.3 * sin(t * PI), 0))
	for step: int in 34:
		var t: float = step / 33.0
		var angle: float = t * turns * TAU
		points.append(Vector3(cos(angle) * wide * way, lerpf(meets.y, high if way > 0.0 else low, t), sin(angle) * wide - 0.1 * (1.0 - t)))
	return points

## Iron links along a path, each turned a quarter from the last. UV.y runs along the path, so the strand shader draws it out.
static func chain(points: Array[Vector3], pitch: float, wide: float, wire: float) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curve: Curve3D = Curve3D.new()
	for point: Vector3 in points:
		curve.add_point(point)
	var full: float = curve.get_baked_length()
	var count: int = int(full / pitch)
	for index: int in count:
		var at: float = (index + 0.5) * pitch
		var middle: Vector3 = curve.sample_baked(at)
		var ahead: Vector3 = (curve.sample_baked(at + 0.05) - curve.sample_baked(at - 0.05)).normalized()
		var across: Vector3 = ahead.cross(Vector3.UP if absf(ahead.y) < 0.95 else Vector3.RIGHT).normalized().rotated(ahead, PI * 0.25 + PI * 0.5 * (index % 2))
		var flat: Vector3 = ahead.cross(across)
		for step: int in 10:
			for side: int in 4:
				for corner: Array in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
					var around: float = (step + corner[0]) * TAU / 10.0
					var turn: float = (side + corner[1]) * TAU / 4.0
					var out: Vector3 = ahead * cos(around) + across * sin(around)
					var rim: Vector3 = ahead * cos(around) * pitch * 0.72 + across * sin(around) * wide * 0.5
					surface.set_uv(Vector2(0.0, at / full))
					surface.add_vertex(middle + rim + (out * cos(turn) + flat * sin(turn)) * wire)
	return surface.commit()

## Something long and soft whips in, winds round the body and pulls tight. kind: strand sticks and strings, tentacle is thick and
## ringed, vine has thorns and leaves.
static func lash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var kind: String = look.get("kind", "strand")
	var thick: float = {"strand": 0.12, "tentacle": 0.2, "vine": 0.15}[kind]
	var count: int = 1 if kind == "tentacle" else 2
	Shapes.floor_light(k, m, 1.3, 1.4, 0.8)
	var held: Node3D = Styles.pivot(k, "Held")
	k.curve(held, "scale", [[0, Vector3.ONE], [0.16, Vector3.ONE], [0.21, Vector3(0.8, 1.0, 0.86), 0.5], [0.34, Vector3(0.95, 1, 0.97)], [0.56, Vector3(0.95, 1, 0.97)], [0.62, Vector3(0.82, 1, 0.88), 0.5], [0.8, Vector3(0.94, 1, 0.97)]])
	for index: int in count:
		var way: float = 1.0 if index == 0 else -1.0
		var points: Array[Vector3] = wound(Vector3(way * 0.3, 1.5 - index * 0.7, -2.5) if kind == "strand" else Vector3(way * 0.25, 1.15 - index * 0.5, -1.5), 1.55 if kind == "tentacle" else 1.35, 0.45, 1.2, 0.5, way)
		var cord: MeshInstance3D = Styles.cord(k, "Cord" + str(index), points, thick - index * 0.03, m["solid"], index * 0.04, 0.17, 0.85 + index * 0.06, {"links": 30.0 if kind == "tentacle" else 0.0, "energy": 1.05}, held)
		k.param(cord, "pulse", [[0, -1.0], [0.2, -0.2], [0.5, 1.2]])
		if kind == "vine":
			var random: RandomNumberGenerator = Styles.dice(look, 96 + index)
			for thorn: int in 7:
				var spot: int = 15 + thorn * 4
				var out: Vector3 = (points[spot] * Vector3(1, 0, 1)).normalized()
				var spine: MeshInstance3D = Shapes.fang(k, "Thorn%d%d" % [index, thorn], 0.26, 0.055, random, Blows.facets([Color(0.16, 0.1, 0.03), Color(0.62, 0.5, 0.2), Color(1.0, 0.94, 0.62)]))
				k.hang(spine, held)
				spine.position = points[spot] + out * 0.06
				spine.basis = Basis(Vector3.UP.cross(out).normalized(), 1.35)
				var grown: float = 0.12 + thorn * 0.015
				k.curve(spine, "scale", [[0, Styles.HIDDEN], [grown, Styles.HIDDEN], [grown + 0.06, Vector3.ONE]])
				k.param(spine, "dissolve", [[0, 0.0], [0.9, 0.0], [1.2, 1.05]])
	Feats.cut(k, m, "Whip", 3.4, 1.0, 0.02, 0.08, 0.05, {"tilt": -0.9, "flip": -1.0, "width": 0.12, "reach": 1.1, "through": 0.4, "follow": 2, "energy": 1.2})
	Feats.spark(k, m, "Slap", 1.7, 0.95, 0.08, 8.0)
	match kind:
		"strand":
			for index: int in 5:
				var angle: float = index * TAU / 5.0 + 0.5
				var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
				var string: Array[Vector3] = []
				for step: int in 10:
					var t: float = step / 9.0
					string.append(out * lerpf(0.45, 0.95, t) + Vector3.UP * (lerpf(0.9, 0.05, t) - 0.18 * sin(t * PI)))
				Styles.cord(k, "String" + str(index), string, 0.03, m["solid"], 0.18 + index * 0.02, 0.14, 0.8, {"energy": 1.2})
			Forms.puffs(k, m, "Glue", 18, 0.09, 0.5, Vector2(0.2, 0.45), {"radius": 0.35, "offset": Vector3(0, 0.85, 0), "spread": 70.0, "speed": Vector2(0.8, 2.2), "gravity": Vector3(0, -5, 0)}, 0.95)
			Monsters.splat(k, m, "Pool", Vector3.ZERO, 0.8, 0.2, 1.6)
		"tentacle":
			k.emit("Slime", 30, 0.08, 0.65, Vector2(0.09, 0.22), k.motes(0, m["light"][1], m["light"][2], 1.5), {"radius": 0.3, "offset": Vector3(0, 0.95, 0), "spread": 65.0, "speed": Vector2(1.6, 4.4), "gravity": Vector3(0, -10, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
			Moves.ring(k, m, "Squeeze", 0.85, 0.2, 1.3, 0.6, 0.2, 0.1)
			Monsters.splat(k, m, "Pool", Vector3(0.2, 0, 0.2), 0.7, 0.22, 1.6)
		"vine":
			Forms.accent(k, Shapes.material("primal"), "Leaves", 0.08, 0.6, 1.0, 30)
			Shapes.dust(k, "Dust", Blows.SHADE, Blows.DUST, 0.1, 0.7, 16, 0.5)

## A spiked ball on a chain comes out of the dark, winds the chain round the body and hauls it back into the dark.
static func shackle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var iron: Array = [Color(0.08, 0.07, 0.12), Color(0.34, 0.31, 0.42), Color(0.86, 0.82, 0.98)]
	Shapes.floor_light(k, m, 1.5, 1.4, 0.9)
	var way: Array[Vector3] = wound(Vector3(0.2, 1.4, -3.0), 1.6, 0.5, 1.15, 0.5, 1.0)
	var held: Node3D = Styles.pivot(k, "Held")
	k.curve(held, "scale", [[0, Vector3.ONE], [0.16, Vector3.ONE], [0.21, Vector3(0.8, 1, 0.9), 0.5], [0.4, Vector3(0.94, 1, 1)]])
	var links: MeshInstance3D = k.add("Chain", chain(way, 0.23, 0.2, 0.042), k.shader("strand", Shapes.colours(iron).merged({"thick": 0.0, "energy": 1.2})), held)
	k.param(links, "head", [[0, 0.0, 0.6], [0.16, 1.2]])
	k.param(links, "dissolve", [[0, 0.0], [0.7, 0.0], [1.02, 1.05]])
	var ball: Node3D = Styles.pivot(k, "Ball")
	var path: Array = []
	for step: int in 9:
		path.append([step / 8.0 * 0.17, way[int(step / 8.0 * (way.size() - 1))]])
	k.curve(ball, "position", path + [[0.7, way[-1]]])
	k.curve(ball, "rotation", [[0, Vector3.ZERO], [0.17, Vector3(5, 7, 3), 0.6], [0.3, Vector3(5.6, 7.4, 3)]])
	k.curve(ball, "scale", [[0, Vector3.ONE], [0.74, Vector3.ONE], [0.9, Styles.HIDDEN]])
	var core: MeshInstance3D = k.crystal("Core", 0.42, 0.21, 12, Blows.facets(iron), 8, true)
	k.hang(core, ball)
	var random: RandomNumberGenerator = Styles.dice(look, 97)
	for index: int in 9:
		var height: float = 1.0 - 2.0 * (index + 0.5) / 9.0
		var out: Vector3 = Vector3(cos(index * 2.39996) * sqrt(1.0 - height * height), height, sin(index * 2.39996) * sqrt(1.0 - height * height))
		var spine: MeshInstance3D = Shapes.fang(k, "Spine" + str(index), 0.24, 0.055, random, Blows.facets(iron))
		k.hang(spine, ball)
		spine.basis = Basis(Quaternion(Vector3.UP, out))
		spine.position = out * 0.15
	Feats.spark(k, m, "Hit", 2.0, 0.95, 0.07, 11.0)
	Feats.chips(k, m, "Chips", 0.07, 26, 0.95)
	# The dark it is dragged through.
	k.mark("Dark", 1.35, Color(0.02, 0.01, 0.04), p[1], 1.1, [[0, 0.0], [0.12, 0.0], [0.3, 1.0], [1.0, 0.95], [1.5, 0.0]], [[0, 0.0], [0.2, 1.4], [0.9, 0.6], [1.3, 0.0]], {"cover": 0.95, "grain": 0.5})
	k.emit("Gather", 40, 0.14, 0.55, Vector2(0.4, 0.85), fog(k, Color(0.03, 0.02, 0.07), Color(0.32, 0.24, 0.5), 0.85), {"from": "ring", "radius": 1.5, "inner": 1.0, "height": 1.3, "offset": Vector3(0, 0.65, 0), "radial": Vector2(-3.0, -2.0), "speed": Vector2(0.01, 0.05), "burst": 0.4, "scale": [[0, 0.3], [0.5, 1.0], [1, 0.5]]})
	k.emit("Rise", 26, 0.42, 0.75, Vector2(0.45, 0.95), fog(k, Color(0.03, 0.02, 0.07), Color(0.32, 0.24, 0.5), 0.8), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.2, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(1.6, 3.2), "damping": Vector2(1, 3), "burst": 0.6})
	for index: int in 5:
		Feats.cut(k, m, "Haul" + str(index), 2.6 - (index % 2) * 0.6, 0.4 + index * 0.22, 0.26 + (index * 3 % 5) * 0.025, 0.12, 0.05, {"straight": 1.0, "tilt": PI, "width": 0.05, "through": -0.4, "follow": 1})

## A flask breaks and what was in it rolls out over the floor and hangs there.
static func reek(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var s: Array = m["solid"]
	Shapes.floor_light(k, m, 1.7, 1.7, 1.0)
	Feats.spark(k, m, "Break", 2.0, 0.85, 0.0, 12.0)
	k.emit("Glass", 26, 0.0, 0.65, Vector2(0.1, 0.26), k.motes(2, Color(0.6, 0.86, 0.78), Color(1, 1, 1), 1.9), {"radius": 0.12, "offset": Vector3(0, 0.85, 0), "spread": 80.0, "speed": Vector2(2.4, 5.6), "gravity": Vector3(0, -12, 0), "turn": 500.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	k.emit("Liquid", 34, 0.0, 0.65, Vector2(0.12, 0.3), k.motes(0, p[1], p[2], 1.6), {"radius": 0.15, "offset": Vector3(0, 0.85, 0), "spread": 75.0, "speed": Vector2(2.0, 4.8), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	var thick: ShaderMaterial = fog(k, s[0], (s[1] as Color).lerp(p[1], 0.45), 0.85)
	k.emit("Burst", 24, 0.02, 0.9, Vector2(0.7, 1.4), thick, {"radius": 0.3, "offset": Vector3(0, 0.75, 0), "speed": Vector2(1.4, 3.4), "damping": Vector2(4, 7), "scale": [[0, 0.3], [0.3, 1.0], [1, 1.2]]})
	k.emit("Roll", 34, 0.08, 1.35, Vector2(0.75, 1.45), thick, {"from": "ring", "radius": 0.6, "inner": 0.2, "offset": Vector3(0, 0.25, 0), "spread": 12.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(1.6, 3.2), "radial_curve": [[0, 1.0], [0.35, 0.3], [1, 0.04]], "burst": 0.6, "scale": [[0, 0.3], [0.3, 1.0], [1, 1.25]]})
	Monsters.splat(k, m, "Pool", Vector3.ZERO, 1.05, 0.06, 1.75)
	Moves.picture(k, m, "Skull", SKULL, 0.85, [[0, Vector3(0, 0.8, 0)], [0.16, Vector3(0, 0.9, 0), 0.6], [1.1, Vector3(0, 1.95, 0)]], [[0, 0.0], [0.16, 0.0], [0.3, 1.0], [0.75, 0.9], [1.1, 0.0]], {"energy": 1.1})
	Forms.accent(k, Shapes.material("acid").merged({"light": p}, true), "Bubbles", 0.25, 0.9, 0.3, 22)

## Water comes with the claws: a wave curls over the body, breaks, and the cuts show red in it.
static func riptide(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var blood: Dictionary = Shapes.material("blood")
	Shapes.floor_light(k, m, 1.6, 1.1, 1.0)
	Feats.cut(k, m, "Wave", 4.4, 1.05, 0.0, 0.1, 0.12, {"tilt": -0.35, "flip": -1.0, "width": 0.62, "reach": 1.45, "through": 0.4, "follow": 2, "energy": 1.2})
	Feats.cut(k, m, "Foam", 4.5, 1.05, 0.02, 0.1, 0.14, {"tilt": -0.35, "flip": -1.0, "width": 0.13, "reach": 1.5, "through": 0.4, "follow": 2, "energy": 2.0, "camera_pull": 1.2})
	for index: int in 3:
		Feats.cut(k, blood, "Claw" + str(index), 2.4 - absf(index - 1) * 0.3, 0.95, 0.07 + index * 0.025, 0.07, 0.2, {"tilt": -0.5, "flip": -1.0, "width": 0.13, "reach": 0.75, "through": 0.46, "follow": 2, "slide": Vector2((index - 1) * 0.36, (index - 1) * -0.1), "camera_pull": 1.3})
	Feats.spark(k, m, "Bite", 1.8, 0.95, 0.06, 9.0)
	Forms.puffs(k, m, "Crash", 34, 0.06, 0.6, Vector2(0.35, 0.8), {"radius": 0.3, "offset": Vector3(0, 0.6, 0.1), "direction": Vector3(0, 0.9, 0.5), "spread": 48.0, "speed": Vector2(2.4, 5.0), "gravity": Vector3(0, -10, 0)}, 0.95)
	k.emit("Spray", 44, 0.05, 0.7, Vector2(0.09, 0.24), k.motes(0, p[1], p[2], 1.7), {"radius": 0.3, "offset": Vector3(0, 0.9, 0), "direction": Vector3(0, 0.8, 0.6), "spread": 55.0, "speed": Vector2(2.6, 6.0), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	k.emit("Drops", 20, 0.1, 0.65, Vector2(0.09, 0.2), k.motes(0, blood["light"][1], blood["light"][2], 1.5), {"radius": 0.25, "offset": Vector3(0, 0.95, 0), "direction": Vector3(0, 0.5, 1), "spread": 50.0, "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	for index: int in 2:
		Moves.ring(k, m, "Ripple" + str(index), 0.06, 0.1 + index * 0.13, 0.4, 1.9 - index * 0.4, 0.5, 0.12)

## Something comes up from below, out of water or out of the ground, and what it broke through goes up with it.
static func breach(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var wet: bool = m["matter"] == "liquid"
	Shapes.floor_light(k, m, 1.8, 1.2, 1.0)
	k.emit("Column", 40, 0.0, 0.7, Vector2(0.5, 1.1), k.shader("puff", Forms.matter(m, 0.9)), {"from": "ring", "radius": 0.5, "inner": 0.1, "offset": Vector3(0, 0.1, 0), "direction": Vector3.UP, "spread": 12.0, "speed": Vector2(3.4, 6.4), "gravity": Vector3(0, -9, 0), "scale": [[0, 0.5], [0.3, 1.0], [1, 1.1]]})
	k.emit("Crown", 40, 0.02, 0.75, Vector2(0.1, 0.27), k.motes(0, p[1], p[2], 1.7) if wet else k.shader("glyph", Forms.glyphs(STONE, 1, m["solid"])), {"from": "ring", "radius": 0.7, "offset": Vector3(0, 0.15, 0), "spread": 20.0, "speed": Vector2(3.6, 6.6), "radial": Vector2(0.8, 2.4), "gravity": Vector3(0, -12, 0), "turn": 0.0 if wet else 400.0, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	for index: int in 2:
		Moves.ring(k, m, "Ripple" + str(index), 0.07, index * 0.12, 0.4, 2.1 - index * 0.4, 0.45, 0.2 if index == 0 else 0.1)
	for index: int in 4:
		Feats.cut(k, m, "Up" + str(index), 2.6 - absf(index - 1.5) * 0.5, 1.2, index * 0.02, 0.07, 0.08, {"straight": 1.0, "tilt": PI * 0.5 + (index - 1.5) * -0.16, "width": 0.12, "slide": Vector2((index - 1.5) * 0.34, 0)})
	if wet:
		Tricks.chomp(k, Shapes.material("blood"), {"material": "blood", "snaps": 1})
		k.root.get_node("Glow").free()
		return
	Blows.crater(k, m["solid"], 1.1, 0.0, 9, 461)
	Blows.shards(k, "Rock", m["solid"], 9, 0.0, 0.44, Vector3(0, 0.2, 0), 1.6, 0.35, 470)
	for index: int in 3:
		Feats.cut(k, Shapes.material("steel"), "Claw" + str(index), 2.7, 1.0, 0.08 + index * 0.02, 0.07, 0.14, {"tilt": 0.5, "flip": 1.0, "width": 0.16, "reach": 0.8, "through": 0.44, "follow": 2, "slide": Vector2((index - 1) * 0.36, (index - 1) * 0.1), "camera_pull": 1.3})
	Feats.spark(k, m, "Bite", 2.0, 0.95, 0.1, 11.0)
	Shapes.dust(k, "Dust", Blows.SHADE, Blows.DUST, 0.04, 1.0, 28, 0.6)

## It drops out of the sky onto the body: steep lines, three hooks that close, and the air it brought down spreads out.
static func swoop(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var air: Dictionary = Shapes.material("wind")
	Shapes.floor_light(k, m, 1.6, 1.0, 0.9)
	for index: int in 5:
		Feats.cut(k, air, "Dive" + str(index), 3.6 - absf(index - 2) * 0.6, 1.95, index % 2 * 0.02, 0.06, 0.06, {"straight": 1.0, "tilt": -1.05, "width": 0.05 if index != 2 else 0.12, "slide": Vector2((index - 2) * 0.3, (index - 2) * 0.16), "through": 0.12, "follow": 2})
	var foot: Node3D = Styles.pivot(k, "Foot")
	k.curve(foot, "position", [[0, Vector3(0, 0.95, -0.7), 2.0], [0.06, Vector3.ZERO], [0.42, Vector3.ZERO, 1.5], [0.62, Vector3(0, 0.5, 0.2)]])
	for index: int in 4:
		var angle: float = [0.5, 1.57, 2.64, -1.57][index]
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var points: Array[Vector3] = []
		for step: int in 12:
			var t: float = step / 11.0
			points.append(out * (0.12 + 0.52 * sin(t * PI * 0.8)) + Vector3.UP * (1.75 - t * 0.95 + 0.12 * sin(t * PI)))
		var talon: MeshInstance3D = Blows.hook(k, "Talon" + str(index), points, 0.12, 0.01, [Color(0.08, 0.09, 0.12), Color(0.3, 0.36, 0.42), Color(0.92, 0.94, 0.9)], foot)
		k.curve(talon, "scale", [[0, Vector3(1.6, 1, 1.6)], [0.05, Vector3(1.6, 1, 1.6), 0.5], [0.11, Vector3(0.85, 1, 0.85)], [0.2, Vector3.ONE]])
		k.param(talon, "dissolve", [[0, 0.0], [0.44, 0.0], [0.7, 1.05]])
	Feats.spark(k, m, "Hit", 2.2, 1.0, 0.06, 11.0)
	Moves.ring(k, air, "Gust", 0.1, 0.08, 0.4, 2.3, 0.4, 0.26)
	Moves.ring(k, air, "Gust2", 0.35, 0.13, 0.3, 1.7, 0.34, 0.12)
	Shapes.dust(k, "Dust", Blows.SHADE, Blows.DUST, 0.07, 1.0, 34, 0.6)
	k.emit("Drops", 24, 0.08, 0.6, Vector2(0.09, 0.2), k.motes(0, Shapes.material("blood")["light"][1], Shapes.material("blood")["light"][2], 1.4), {"radius": 0.25, "offset": Vector3(0, 1.0, 0), "spread": 60.0, "speed": Vector2(1.8, 4.2), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	k.emit("Wash", 26, 0.07, 0.4, Vector2(0.4, 0.9), k.motes(3, p[1], p[2], 1.5), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.15, 0), "radial": Vector2(5.0, 9.0), "speed": Vector2(0.05, 0.1), "damping": Vector2(8, 12), "stretch": 9.0, "spin": false})

## The stitched body stops answering: it swells red in beats, each beat harder, and lightning runs over the seams.
static func seethe(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 2.0, 1.5, 1.1)
	for index: int in 3:
		var at: float = [0.04, 0.3, 0.52][index]
		var grown: float = 1.0 + index * 0.35
		Feats.spark(k, m, "Beat" + str(index), 1.7 * grown, 1.0, at, 8.0 + index * 3.0)
		Moves.ring(k, m, "Ring" + str(index), 0.08, at, 0.4, 1.4 * grown, 0.34, 0.12 + index * 0.06)
		k.emit("Steam" + str(index), 12 + index * 5, at, 0.8, Vector2(0.5, 1.0) * grown, fog(k, Color(0.16, 0.02, 0.03), Color(0.78, 0.2, 0.16), 0.7), {"radius": 0.4, "offset": Vector3(0, 0.9, 0), "direction": Vector3.UP, "spread": 50.0, "speed": Vector2(1.0, 2.6), "damping": Vector2(1, 3)})
	var random: RandomNumberGenerator = Styles.dice(look, 98)
	var storm: Array = Shapes.material("storm")["light"]
	for index: int in 7:
		var angle: float = index * 2.39996
		var from: Vector3 = Vector3(cos(angle) * 0.5, 0.25 + index % 3 * 0.45, sin(angle) * 0.5)
		var to: Vector3 = Vector3(cos(angle + 1.4) * 0.6, 0.9 + index % 4 * 0.3, sin(angle + 1.4) * 0.6)
		var at: float = 0.06 + index * 0.085
		Styles.cord(k, "Arc" + str(index), Styles.jagged(from, to, 7, 0.16, random), 0.035, [storm[1], storm[2], Color(1, 1, 1)], at, 0.05, at + 0.12, {"energy": 1.7})
	Blows.crater(k, Shapes.material("earth")["solid"], 1.0, 0.52, 8, 481)
	k.emit("Sparks", 34, 0.52, 0.6, Vector2(0.3, 0.75), k.motes(3, storm[1], storm[2], 2.4), {"radius": 0.4, "offset": Vector3(0, 0.95, 0), "spread": 80.0, "speed": Vector2(3.0, 6.5), "gravity": Vector3(0, -8, 0), "stretch": 8.0, "spin": false})

## A burning sword comes down along a line and the fire goes on past the point.
static func firebrand(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var length: float = look["length"]
	k.light("Glow", p[1], length * 1.6, Vector3(0, 1.2, length * 0.45), [[0, 0.0], [0.06, 3.4], [0.6, 1.8], [1.3, 0.0]])
	var middle: Node3D = Monsters.even(k, "Middle")
	middle.position.z = length * 0.4
	var strokes: Array = [["Blade", 4.2, 0.5, 0.0], ["Heat", 4.4, 0.14, 0.02], ["Smoke", 3.4, 0.22, 0.06]]
	for stroke: Array in strokes:
		k.hang(Feats.cut(k, m, stroke[0], stroke[1], 0.95, stroke[3], 0.09, 0.12, {"tilt": 0.35, "flip": -1.0, "width": stroke[2], "reach": 1.5, "through": 0.16, "follow": 2, "energy": 2.0 if stroke[0] == "Heat" else 1.35}), middle)
	k.hang(Feats.cut(k, m, "Point", length * 1.5, 0.45, 0.06, 0.07, 0.16, {"straight": 1.0, "width": 0.12, "through": 0.0, "follow": 1, "energy": 1.8}), middle)
	for step: int in 7:
		var share: float = (step + 0.4) / 7.0
		var at: float = 0.05 + share * 0.17
		var here: Node3D = Monsters.even(k, "Fire" + str(step))
		here.position = Vector3(0.12 * sin(step * 2.3), 0, share * length)
		k.emit("Flame", 13, at, 0.6 + share * 0.15, Vector2(0.4, 0.85) * (0.85 + share * 0.4), k.shader("puff", Forms.matter(m)), {"radius": 0.18, "offset": Vector3(0, 0.2, 0), "direction": Vector3(0, 1, 0.3), "spread": 20.0, "speed": Vector2(1.4, 3.4), "burst": 0.7, "scale": [[0, 0.5], [0.25, 1.0], [1, 0.4]]}, here)
		k.emit("Linger", 5, at + 0.24, 0.65, Vector2(0.3, 0.55), k.shader("puff", Forms.matter(m)), {"radius": 0.25, "offset": Vector3(0, 0.12, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(0.6, 1.3), "burst": 0.1, "scale": [[0, 0.4], [0.3, 1.0], [1, 0.2]]}, here)
		var burnt: MeshInstance3D = k.mark("Burnt" + str(step), 0.62, Color(0.035, 0.02, 0.015), Color(1.0, 0.42, 0.08), 1.6, [[0, 0.0], [at, 0.0], [at + 0.03, 1.0], [1.5, 0.85], [1.9, 0.0]], [[0, 0.0], [at, 1.8], [0.9, 0.8], [1.5, 0.0]], {"radial": 0.5, "cover": 0.9, "grain": 1.0})
		burnt.position.z = share * length
		burnt.rotation.y = step * 1.9
	var end: Node3D = Monsters.even(k, "End")
	end.position = Vector3(0, 0, length - 0.2)
	Feats.spark(k, m, "Break", 2.0, 0.6, 0.2, 11.0)
	k.hang(k.root.get_node("Break"), end)
	k.emit("Embers", 40, 0.1, 0.9, Vector2(0.07, 0.17), k.motes(0, p[1], p[2], 2.6, 0.4), {"radius": 0.4, "offset": Vector3(0, 0.5, length * 0.5), "direction": Vector3(0, 0.8, 0.6), "spread": 50.0, "speed": Vector2(1.6, 4.2), "gravity": Vector3(0, -2, 0), "turbulence": 1.2, "burst": 0.4})

## The air round the body is drawn off toward the one who breathes in, and takes the body with it.
static func inhale(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.5, 1.2, 0.7)
	# Rings that shrink toward the mouth.
	for index: int in 5:
		var at: float = index * 0.1
		var throat: MeshInstance3D = k.band("Throat" + str(index), 0.85, 0.16, p[1], p[2], 1.4, {"hard": 0.6, "breakup": 0.4, "cover": 0.55})
		throat.rotation.x = PI * 0.5
		k.curve(throat, "position", [[at, Vector3(0, 0.9, 0.6), 1.6], [at + 0.42, Vector3(0, 1.15, -2.4)]])
		k.curve(throat, "scale", [[at, Vector3.ONE * 1.35, 1.3], [at + 0.42, Vector3.ONE * 0.25]])
		k.param(throat, "amount", [[0, 0.0], [at, 0.0], [at + 0.08, 1.1], [at + 0.34, 0.9], [at + 0.42, 0.0]])
	for index: int in 6:
		var points: Array[Vector3] = []
		for step: int in 22:
			var t: float = step / 21.0
			var angle: float = index * TAU / 6.0 + t * 4.2
			var wide: float = lerpf(1.25, 0.1, pow(t, 0.8))
			points.append(Vector3(cos(angle) * wide, 0.95 + sin(angle) * wide * 0.75 + t * 0.2, lerpf(0.9, -2.5, t * t)))
		Styles.cord(k, "Wind" + str(index), points, 0.04, [p[0], p[1], p[2]], index * 0.06, 0.34, 0.3 + index * 0.06, {"energy": 1.25})
	k.emit("Drawn", 44, 0.0, 0.5, Vector2(0.45, 1.0), k.motes(3, p[1], p[2], 1.7), {"radius": 1.0, "offset": Vector3(0, 0.95, 0.7), "direction": Vector3(0, 0.06, -1), "spread": 9.0, "speed": Vector2(4.0, 8.5), "stretch": 9.0, "spin": false, "burst": 0.1})
	k.emit("Dust", 24, 0.02, 0.7, Vector2(0.4, 0.8), fog(k, Blows.SHADE, Blows.DUST, 0.55), {"radius": 0.7, "offset": Vector3(0, 0.2, 0.3), "direction": Vector3(0, 0.2, -1), "spread": 14.0, "speed": Vector2(2.0, 4.0), "burst": 0.2, "scale": [[0, 0.4], [0.4, 1.0], [1, 0.6]]})
	k.emit("Feathers", 14, 0.05, 0.8, Vector2(0.2, 0.36), k.shader("glyph", Forms.glyphs(16, 4, Shapes.material("hide")["solid"], 1.0, {"flip": 0.7})), {"radius": 0.7, "offset": Vector3(0, 0.9, 0.4), "direction": Vector3(0, 0.1, -1), "spread": 16.0, "speed": Vector2(2.6, 4.4), "turn": 240.0, "burst": 0.2})

## One stride of something made of loose rock: boulders roll with it and dust stands behind.
static func landslide(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var random: RandomNumberGenerator = Styles.dice(look, 99)
	for index: int in 9:
		var size: float = [0.6, 0.28, 0.42, 0.22, 0.34][index % 5] * random.randf_range(0.9, 1.15)
		var side: float = (index - 4) * 0.27 + random.randf_range(-0.08, 0.08)
		var at: float = random.randf_range(0.0, 0.1)
		var start: Vector3 = Vector3(side * 0.7, 0.55, -0.7)
		var stop: Vector3 = Vector3(side * 1.25, size * 0.34, 0.75 + random.randf_range(-0.3, 0.5))
		var ball: MeshInstance3D = k.crystal("Rock" + str(index), size, size * 0.6, 700 + index * 9, Blows.facets(m["solid"], random.randf_range(0.85, 1.12)), 6 + index % 3, true)
		k.curve(ball, "position", [[0, start], [at, start, 0.7], [at + 0.16, start.lerp(stop, 0.5) + Vector3.UP * 0.35], [at + 0.3, stop, 1.5], [at + 0.38, stop + Vector3(side * 0.05, 0.12, 0.1)], [at + 0.46, stop + Vector3(side * 0.08, 0, 0.18)]])
		k.curve(ball, "rotation", [[at, Vector3.ZERO], [at + 0.46, Vector3(random.randf_range(5, 9), side * 2.0, random.randf_range(-2, 2))]])
		k.curve(ball, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.03, Vector3.ONE]])
		k.param(ball, "dissolve", [[0, 0.0], [0.95, 0.0], [1.3, 1.05]])
	k.emit("Bank", 24, 0.0, 0.85, Vector2(0.8, 1.6), fog(k, Blows.SHADE, Blows.DUST, 0.75), {"radius": 0.55, "offset": Vector3(0, 0.25, -0.2), "direction": Vector3(0, 0.3, 0.6), "spread": 60.0, "speed": Vector2(0.8, 2.4), "damping": Vector2(2, 4), "scale": [[0, 0.3], [0.3, 1.0], [1, 1.3]]})
	k.emit("Chips", 16, 0.02, 0.65, Vector2(0.12, 0.28), k.shader("glyph", Forms.glyphs(STONE, 1, m["solid"])), {"radius": 0.5, "offset": Vector3(0, 0.2, 0), "direction": Vector3(0, 1, 0.5), "spread": 40.0, "speed": Vector2(2.4, 5.0), "gravity": Vector3(0, -13, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	var scar: MeshInstance3D = k.mark("Scar", 1.05, Color(0.035, 0.028, 0.024), Color(1.0, 0.6, 0.25), 0.7, [[0, 0.0], [0.03, 1.0], [0.95, 0.85], [1.35, 0.0]], [[0, 0.8], [0.3, 0.0]], {"radial": 0.4, "cover": 0.85, "grain": 1.1})
	scar.rotation.y = 0.8

## One slow stride of a great weight: the foot presses a square of floor down and the rest of it jumps.
static func tread(k: Kit, m: Dictionary, look: Dictionary) -> void:
	for index: int in 2:
		var at: float = index * 0.1
		var foot: Vector3 = Vector3(-0.34 if index == 0 else 0.34, 0, 0.3 - index * 0.55)
		var pressed: MeshInstance3D = k.mark("Print" + str(index), 0.42, Color(0.03, 0.026, 0.024), Color(1.0, 0.6, 0.25), 0.5, [[0, 0.0], [at, 0.0], [at + 0.02, 1.0], [0.8, 0.85], [1.15, 0.0]], [[0, 0.0], [at, 0.7], [at + 0.25, 0.0]], {"radial": 0.35, "cover": 0.75, "grain": 0.9})
		pressed.position += foot
		for edge: int in 6:
			var angle: float = edge * TAU / 6.0 + 0.5
			var out: Vector3 = Vector3(cos(angle) * 0.42, 0, sin(angle) * 0.56)
			var size: float = 0.2 + 0.06 * (edge % 3)
			var slab: MeshInstance3D = k.crystal("Rim%d%d" % [index, edge], size, size * 0.6, 740 + index * 20 + edge, Blows.facets(m["solid"], 0.8 + 0.08 * (edge % 3)), 6, true)
			k.curve(slab, "position", [[0, foot + out + Vector3.DOWN * size], [at, foot + out + Vector3.DOWN * size, 0.4], [at + 0.07, foot + out * 1.1 + Vector3.UP * 0.24], [at + 0.2, foot + out * 1.15 + Vector3.UP * size * 0.15, 1.6]])
			k.param(slab, "dissolve", [[0, 0.0], [0.85, 0.0], [1.2, 1.05]])
		Moves.ring(k, m, "Thud" + str(index), 0.07, at, 0.25, 1.15, 0.28, 0.2)
		(k.root.get_node("Thud" + str(index)) as Node3D).position += foot
		k.emit("Kick" + str(index), 13, at, 0.75, Vector2(0.55, 1.1), fog(k, Blows.SHADE, Blows.DUST, 0.7), {"from": "ring", "radius": 0.4, "offset": foot + Vector3(0, 0.1, 0), "spread": 20.0, "speed": Vector2(0.2, 0.7), "radial": Vector2(1.0, 2.4), "damping": Vector2(1, 3), "scale": [[0, 0.35], [0.3, 1.0], [1, 1.3]]})

## Axes go all the way round: two bright rings of edge at different heights, one after the other, and what they throw up.
static func hewing(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area * 1.1, 1.1, 0.9)
	for index: int in 2:
		var at: float = index * 0.2
		var turn: Node3D = Styles.pivot(k, "Turn" + str(index))
		turn.position.y = 0.95 - index * 0.35
		turn.rotation = Vector3(0.1 - index * 0.22, 0, 0.08)
		var way: float = -1.0 if index == 0 else 1.0
		var spin: Node3D = Node3D.new()
		spin.name = "Spin"
		turn.add_child(spin)
		k.curve(spin, "rotation", [[at, Vector3.ZERO, 0.7], [at + 0.4, Vector3(0, way * 7.4, 0)]])
		for part: int in 3:
			var ring: MeshInstance3D = k.band("Edge%d%d" % [index, part], area * [0.86, 0.95, 0.66][part], [0.62, 0.13, 0.3][part], p[1], p[2], [1.1, 2.3, 0.8][part], {"hard": 0.75, "breakup": [0.35, 0.05, 0.6][part], "cover": [0.7, 0.9, 0.4][part]}, TAU * [0.62, 0.7, 0.45][part], spin)
			k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.15], [at + 0.27, 0.95], [at + 0.44, 0.0]])
	k.emit("Chips", 44, 0.04, 0.5, Vector2(0.3, 0.75), k.motes(3, p[1], p[2], 2.2), {"from": "ring", "radius": area * 0.8, "offset": Vector3(0, 0.8, 0), "spread": 40.0, "speed": Vector2(1.0, 3.0), "radial": Vector2(3.0, 6.0), "gravity": Vector3(0, -7, 0), "stretch": 8.0, "spin": false, "burst": 0.3})
	Shapes.dust(k, "Dust", Blows.SHADE, Blows.DUST, 0.08, area * 0.75, 32, 0.55)

## Vines tear out of the floor all round, rear up and whip down outward.
static func thrash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	Shapes.floor_light(k, m, area * 1.1, 1.3, 0.8)
	var random: RandomNumberGenerator = Styles.dice(look, 101)
	for index: int in 9:
		var angle: float = index * TAU / 9.0 + random.randf_range(-0.16, 0.16)
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var side: Vector3 = Vector3(-out.z, 0, out.x)
		var at: float = 0.02 + random.randf_range(0.0, 0.14)
		var tall: float = random.randf_range(1.5, 2.1)
		var points: Array[Vector3] = []
		for step: int in 28:
			var t: float = step / 27.0
			points.append(out * lerpf(0.35, area * 0.98, pow(t, 1.25)) + side * 0.3 * sin(t * 5.0 + index) + Vector3.UP * (tall * sin(t * PI * 0.94) - 0.12 * (1.0 - t)))
		var vine: MeshInstance3D = Styles.cord(k, "Vine" + str(index), points, random.randf_range(0.1, 0.15), m["solid"], at, 0.2, 0.8 + at, {"energy": 1.05})
		k.curve(vine, "scale", [[at, Vector3(0.75, 1.25, 0.75)], [at + 0.2, Vector3(0.85, 1.2, 0.85), 1.8], [at + 0.32, Vector3(1.0, 0.42, 1.0), 0.5], [at + 0.44, Vector3(1.0, 0.52, 1.0)]])
		Monsters.splat(k, Shapes.material("earth"), "Hole" + str(index), out * 0.45, 0.35, at, 1.4)
		k.emit("Slap" + str(index), 5, at + 0.31, 0.6, Vector2(0.4, 0.8), fog(k, Blows.SHADE, Blows.DUST, 0.6), {"radius": 0.15, "offset": out * area * 0.9 + Vector3(0, 0.12, 0), "direction": out + Vector3.UP * 0.5, "spread": 40.0, "speed": Vector2(0.8, 2.0), "damping": Vector2(1, 3)})
	Forms.accent(k, Shapes.material("primal"), "Leaves", 0.2, area * 0.7, 1.2, 40)
	k.emit("Soil", 34, 0.04, 0.75, Vector2(0.1, 0.24), k.shader("glyph", Forms.glyphs(STONE, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 0.6, "offset": Vector3(0, 0.1, 0), "spread": 26.0, "speed": Vector2(2.4, 5.0), "gravity": Vector3(0, -12, 0), "turn": 400.0, "burst": 0.5, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
