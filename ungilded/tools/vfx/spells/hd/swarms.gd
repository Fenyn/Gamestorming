extends RefCounted
## Shapes for what a swarm does to those in its space. The area scenes fill a space 2 m wide (space, area 1).
## The answers show on each creature caught: the swarm's own animals leap on it (cells 48 to 63 of the glyph atlas) and leave their marks.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
## The first of two cells: leaping, then biting. All look to the right.
const SPIDER: int = 48
const BAT: int = 50
const CENTIPEDE: int = 52
const FAIRY: int = 54
const SCORPION: int = 56
const WASP: int = 58
const ANT: int = 60
const VESCAVOR: int = 62
const TOOTH: int = 14
const ENAMEL: Array = [Color(0.45, 0.38, 0.32), Color(0.94, 0.9, 0.8), Color(1, 1, 1)]
const RIGHT: Vector3 = Moves.RIGHT
## Pixels of these cells match the swarm's own at this size.
const ANIMAL: float = 0.62

## A place on the body as the camera sees it: across to the right, up from the feet.
static func on_body(across: float, high: float) -> Vector3:
	return RIGHT * across + Vector3.UP * high

## One animal leaps at the body, bites there, shakes and drops off. from is where it starts, side +1 comes from the left.
static func leaper(k: Kit, label: String, cell: int, from: Vector3, to: Vector3, at: float, gone: float, size: float = ANIMAL, flies: bool = false) -> MeshInstance3D:
	var side: float = 1.0 if (to - from).dot(RIGHT) >= 0.0 else -1.0
	var one: MeshInstance3D = k.add(label, Styles.quad(Vector2.ONE * size), k.shader("glyph", Forms.glyphs(cell, 1, Shapes.material("bone")["solid"], 0.0, {"energy": 1.15, "camera_pull": 0.95, "mirror": side})))
	var top: Vector3 = from.lerp(to, 0.55) + Vector3.UP * 0.35
	var off: Vector3 = to + (Vector3.UP * 1.1 + RIGHT * side * 0.9 if flies else RIGHT * -side * 0.35 - Vector3.UP * (to.y - 0.1))
	k.curve(one, "position", [[0, from], [at - 0.09, from, 0.7], [at - 0.04, top], [at, to], [at + 0.06, to - RIGHT * side * 0.05], [at + 0.12, to + RIGHT * side * 0.03], [at + 0.18, to - RIGHT * side * 0.04], [at + 0.24, to], [gone, to, 1.7], [gone + 0.24, off]])
	k.curve(one, "scale", [[0, Styles.HIDDEN], [maxf(0.0, at - 0.09), Styles.HIDDEN], [maxf(0.01, at - 0.07), Vector3.ONE], [at - 0.01, Vector3(1.15, 0.9, 1)], [at + 0.03, Vector3(0.85, 1.15, 1)], [at + 0.08, Vector3.ONE], [gone + 0.16, Vector3.ONE], [gone + 0.26, Styles.HIDDEN]])
	k.key(one, "material_override:shader_parameter/first", 0.0, cell, 1.0, true)
	k.key(one, "material_override:shader_parameter/first", at, cell + 1, 1.0, true)
	k.key(one, "material_override:shader_parameter/first", gone, cell, 1.0, true)
	return one

## Animals of the swarm pour through its space. way: 1 round the middle, -1 the other way.
static func pour(k: Kit, label: String, cell: int, count: int, at: float, seconds: float, high: Vector2, size: float, way: float = 1.0, energy: float = 0.9) -> void:
	for index: int in count:
		var random: RandomNumberGenerator = RandomNumberGenerator.new()
		random.seed = hash(label) + index * 17
		var start: float = index * TAU / count + random.randf_range(-0.25, 0.25)
		var out: float = random.randf_range(0.55, 1.15)
		var tall: float = random.randf_range(high.x, high.y)
		var begun: float = at + random.randf_range(0.0, 0.16)
		var one: MeshInstance3D = k.add(label + str(index), Styles.quad(Vector2.ONE * size), k.shader("glyph", Forms.glyphs(cell, 1, Shapes.material("bone")["solid"], 0.0, {"energy": energy, "camera_pull": 0.3})))
		var places: Array = []
		var last: float = 0.0
		for step: int in 9:
			var t: float = step / 8.0
			var angle: float = start + way * t * 3.4
			var spot: Vector3 = Vector3(cos(angle), 0, sin(angle)) * out * (1.0 + 0.16 * sin(t * 9.0 + index)) + Vector3.UP * (tall + (high.y - high.x) * 0.3 * sin(t * 8.0 + index * 2.0))
			places.append([begun + t * seconds, spot])
			var side: float = 1.0 if Vector3(-sin(angle), 0, cos(angle)).dot(RIGHT) * way > 0.0 else -1.0
			if side != last:
				k.key(one, "material_override:shader_parameter/mirror", begun + t * seconds, side, 1.0, true)
				last = side
			k.key(one, "material_override:shader_parameter/first", begun + t * seconds, cell + step % 2, 1.0, true)
		k.curve(one, "position", places)
		k.curve(one, "scale", [[0, Styles.HIDDEN], [begun, Styles.HIDDEN], [begun + 0.06, Vector3.ONE], [begun + seconds - 0.12, Vector3.ONE], [begun + seconds, Styles.HIDDEN]])

## Two points side by side and the venom that runs out of them.
static func puncture(k: Kit, m: Dictionary, label: String, spot: Vector3, at: float, gap: float = 0.11, size: float = 0.42) -> void:
	for side: int in 2:
		var way: float = side * 2.0 - 1.0
		Feats.spark(k, Shapes.material("bone"), label + "Tip" + str(side), size, spot.y, at, 4.0, Vector2(spot.dot(RIGHT) + way * gap, 0))
		var hole: MeshInstance3D = k.halo(label + "Hole" + str(side), 0.16, spot.y, m["light"][1], m["light"][2], 1.7, [[0, 0.0], [at + 0.02, 0.0], [at + 0.06, 1.5], [at + 0.45, 1.0], [at + 0.7, 0.0]], 1.6, 0.0, 1.0)
		hole.position = spot + RIGHT * way * gap
	drip(k, m, label + "Run", spot, at + 0.05, 10)

static func drip(k: Kit, m: Dictionary, label: String, spot: Vector3, at: float, count: int, spread: float = 0.12) -> void:
	k.emit(label, count, at, 0.62, Vector2(0.09, 0.2), k.motes(0, m["solid"][1], m["light"][2], 1.4), {"radius": spread, "offset": spot + Vector3(0.6, 0.25, 0.6), "direction": Vector3.DOWN, "spread": 30.0, "speed": Vector2(0.3, 1.1), "gravity": Vector3(0, -4.5, 0), "burst": 0.35, "scale": [[0, 0.6], [0.3, 1.0], [0.85, 0.9], [1, 0.0]]})

static func welt(k: Kit, m: Dictionary, label: String, spot: Vector3, at: float, radius: float = 0.24) -> void:
	var lump: MeshInstance3D = k.halo(label, radius, spot.y, m["light"][1], m["light"][2], 1.5, [[0, 0.0], [at, 0.0], [at + 0.05, 1.8], [at + 0.2, 0.9], [at + 0.32, 1.5], [at + 0.46, 0.9], [at + 0.58, 1.3], [at + 0.8, 0.0]], 1.4, 0.0, 1.0)
	lump.position = spot

# Spiders

## Silk is thrown across the floor and the spiders run in over it.
static func skitter(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.3, 0.7)
	var hub: Vector3 = Vector3(0, 0.07, 0)
	for index: int in 8:
		var angle: float = index * TAU / 8.0 + 0.2
		var end: Vector3 = Vector3(cos(angle), 0, sin(angle)) * 1.3 + hub
		var line: Array[Vector3] = [hub, hub.lerp(end, 0.5) + Vector3.UP * 0.05, end]
		Styles.cord(k, "Spoke" + str(index), line, 0.024, m["solid"], 0.0, 0.1, 0.95, {"energy": 1.1})
	for lap: int in 3:
		var points: Array[Vector3] = []
		for step: int in 17:
			var angle: float = step * TAU / 16.0 + 0.2
			points.append(Vector3(cos(angle), 0, sin(angle)) * (0.42 + lap * 0.38) * (1.0 if step % 2 == 0 else 0.9) + hub)
		Styles.cord(k, "Lap" + str(lap), points, 0.02, m["solid"], 0.05 + lap * 0.06, 0.2, 0.95, {"energy": 1.0})
	pour(k, "Run", SPIDER, 9, 0.0, 0.85, Vector2(0.12, 0.3), ANIMAL, 1.0)
	pour(k, "Back", SPIDER, 5, 0.1, 0.8, Vector2(0.4, 0.75), ANIMAL, -1.0)
	k.emit("Threads", 14, 0.02, 0.75, Vector2(0.4, 0.9), k.motes(3, m["light"][1], m["light"][2], 1.4), {"from": "ring", "radius": 1.0, "inner": 0.2, "offset": Vector3(0, 0.2, 0), "spread": 20.0, "speed": Vector2(0.7, 1.8), "stretch": 14.0, "spin": false, "turbulence": 1.0})

static func fangs(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.9, 1.1, 0.8)
	var spots: Array[Vector3] = [on_body(-0.2, 0.55), on_body(0.22, 0.95), on_body(-0.1, 1.3)]
	for index: int in 3:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var at: float = 0.08 + index * 0.12
		leaper(k, "Spider" + str(index), SPIDER, on_body(side * 0.95, 0.12), spots[index] + RIGHT * side * 0.16, at, 0.72 + index * 0.08)
		puncture(k, m, "Bite" + str(index), spots[index], at, 0.075)
	Forms.puffs(k, m, "Venom", 9, 0.12, 0.55, Vector2(0.25, 0.5), {"radius": 0.28, "offset": Vector3(0, 0.9, 0), "spread": 60.0, "speed": Vector2(0.4, 1.0), "burst": 0.4}, 0.6)
	Monsters.splat(k, m, "Drops", Vector3(0.2, 0, 0.25), 0.42, 0.45, 1.45)

# Bats

## Bats cross the space from all sides, low and fast, in front of dark red air.
static func flutter(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.6, 1.3, 1.0)
	pour(k, "Round", BAT, 8, 0.0, 0.9, Vector2(0.55, 1.2), ANIMAL, 1.0)
	for index: int in 5:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var at: float = index * 0.07
		var high: float = 0.5 + index * 0.22
		var bat: MeshInstance3D = k.add("Dive" + str(index), Styles.quad(Vector2.ONE * ANIMAL * 1.1), k.shader("glyph", Forms.glyphs(BAT, 1, m["solid"], 0.0, {"energy": 0.95, "camera_pull": 0.6, "mirror": -side})))
		k.curve(bat, "position", [[at, on_body(side * 2.0, high + 0.9), 1.5], [at + 0.2, on_body(0, high)], [at + 0.42, on_body(-side * 2.1, high + 1.0)]])
		k.curve(bat, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.04, Vector3.ONE], [at + 0.38, Vector3.ONE], [at + 0.44, Styles.HIDDEN]])
	pour(k, "Low", BAT, 6, 0.08, 0.85, Vector2(0.3, 0.8), ANIMAL * 1.1, -1.0)
	k.emit("Flecks", 34, 0.12, 0.6, Vector2(0.1, 0.24), k.motes(0, m["solid"][1], m["light"][1], 1.5), {"from": "ring", "radius": 0.9, "inner": 0.1, "height": 0.8, "offset": Vector3(0, 0.9, 0), "spread": 80.0, "speed": Vector2(1.4, 3.4), "gravity": Vector3(0, -8, 0), "burst": 0.1, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

static func lap(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.0, 1.2, 0.9)
	var spots: Array[Vector3] = [on_body(0.16, 1.32), on_body(-0.24, 0.8)]
	for index: int in 2:
		var side: float = 1.0 if index == 0 else -1.0
		var at: float = 0.08 + index * 0.16
		leaper(k, "Bat" + str(index), BAT, on_body(side * 1.3, 2.1 - index * 0.5), spots[index] + RIGHT * side * 0.2, at, 0.85 + index * 0.1, ANIMAL * 1.1, true)
		puncture(k, m, "Bite" + str(index), spots[index], at, 0.07, 0.5)
		k.emit("Spurt" + str(index), 16, at + 0.02, 0.6, Vector2(0.1, 0.26), k.motes(0, m["solid"][1], m["light"][1], 1.5), {"radius": 0.06, "offset": spots[index] + Vector3(0.5, 0.2, 0.5), "direction": RIGHT * -side + Vector3.UP * 0.7, "spread": 26.0, "speed": Vector2(1.4, 3.2), "gravity": Vector3(0, -9, 0), "burst": 0.6, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Monsters.splat(k, m, "Drops0", Vector3(0.35, 0, 0.1), 0.45, 0.4, 1.5)
	Monsters.splat(k, m, "Drops1", Vector3(-0.1, 0, 0.45), 0.32, 0.55, 1.5)

# Centipedes

## Centipedes run both ways through the space, over each other and over anything in it.
static func writhe(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.4, 0.8)
	pour(k, "Out", CENTIPEDE, 7, 0.0, 0.95, Vector2(0.16, 0.34), ANIMAL * 1.5, 1.0)
	pour(k, "Back", CENTIPEDE, 6, 0.06, 0.95, Vector2(0.35, 0.85), ANIMAL * 1.5, -1.0)
	k.emit("Grit", 34, 0.05, 0.5, Vector2(0.06, 0.13), k.motes(2, Color(0.45, 0.36, 0.26), Color(0.85, 0.72, 0.5), 1.1), {"from": "ring", "radius": 1.1, "inner": 0.2, "spread": 30.0, "speed": Vector2(0.8, 2.0), "gravity": Vector3(0, -8, 0), "burst": 0.1, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})

## Curved hooks close from both sides, as a centipede's do, and squeeze venom in.
static func pincers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.9, 1.2, 0.8)
	var spots: Array[Vector3] = [on_body(0.12, 0.62), on_body(-0.12, 1.08)]
	var dark: Dictionary = {"dark": Color(0.16, 0.05, 0.03), "mid": Color(0.66, 0.2, 0.07), "bright": Color(1.0, 0.72, 0.34), "vein": 0.04, "rim": 0.4}
	for index: int in 2:
		var at: float = 0.1 + index * 0.2
		var hold: Node3D = Styles.pivot(k, "Hooks" + str(index))
		hold.position = spots[index] + Vector3(0.45, 0.2, 0.45)
		hold.rotation.y = PI * 0.25
		for side: int in 2:
			var way: float = side * 2.0 - 1.0
			var arm: Node3D = Node3D.new()
			arm.name = "Arm" + str(side)
			hold.add_child(arm)
			var hook: MeshInstance3D = k.add("Hook%d%d" % [index, side], Styles.blade(0.62, 0.2, 1.7, 0.35), k.shader("crystal", dark), arm)
			# The blade bends to +z; turned so it bends to the middle.
			hook.rotation = Vector3(0, -way * PI * 0.5, 0)
			hook.position = Vector3(way * 0.36, -0.34, 0)
			k.curve(arm, "rotation", [[0, Vector3(0, 0, -way * 0.9)], [at - 0.07, Vector3(0, 0, -way * 0.9), 2.2], [at, Vector3(0, 0, way * 0.28), 0.6], [at + 0.08, Vector3(0, 0, way * 0.12)], [at + 0.2, Vector3(0, 0, way * 0.3)], [at + 0.3, Vector3(0, 0, way * 0.16)], [at + 0.6, Vector3(0, 0, way * 0.22)]])
			k.curve(hook, "scale", [[0, Styles.HIDDEN], [maxf(0.0, at - 0.1), Styles.HIDDEN], [maxf(0.01, at - 0.06), Vector3.ONE], [at + 0.6, Vector3.ONE]])
			k.param(hook, "dissolve", [[0, 0.0], [at + 0.55, 0.0], [at + 0.85, 1.05]])
		Feats.spark(k, m, "Close" + str(index), 1.1, spots[index].y + 0.05, at, 7.0, Vector2(spots[index].dot(RIGHT), 0))
		puncture(k, m, "Bite" + str(index), spots[index], at, 0.13, 0.34)
	leaper(k, "Body", CENTIPEDE, on_body(-1.0, 0.15), on_body(-0.18, 0.7), 0.2, 0.95, ANIMAL * 1.25)
	Monsters.splat(k, m, "Drops", Vector3(0.25, 0, 0.2), 0.45, 0.5, 1.5)

# Tooth fairies

## The fairies go round, their pliers snapping.
static func snippers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.2, 0.8)
	pour(k, "Fly", FAIRY, 8, 0.0, 0.95, Vector2(0.5, 1.2), ANIMAL * 1.1, 1.0, 1.0)
	for index: int in 7:
		var angle: float = index * 2.39996
		var spot: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (0.35 + 0.12 * index)
		Feats.spark(k, m, "Snip" + str(index), 0.6, 0.55 + (index * 5 % 7) * 0.13, 0.03 + index * 0.075, 4.0, Vector2(spot.dot(RIGHT), 0))
	k.emit("Glint", 14, 0.05, 0.4, Vector2(0.18, 0.36), k.motes(1, m["light"][1], Color.WHITE, 2.0), {"from": "ring", "radius": 1.0, "inner": 0.2, "height": 0.9, "offset": Vector3(0, 0.9, 0), "burst": 0.1, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})

static func nip(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.9, 1.0, 0.7)
	var places: Array[Vector3] = [on_body(0.12, 1.12), on_body(-0.16, 0.72), on_body(0.14, 0.45)]
	for index: int in 3:
		var side: float = 1.0 if index % 2 == 0 else -1.0
		var at: float = 0.08 + index * 0.13
		# The pliers are in its front hand, so the fairy stands clear of the body and the tip touches it.
		leaper(k, "Fairy" + str(index), FAIRY, on_body(side * 1.4, 1.7 - index * 0.4), places[index] + RIGHT * side * 0.4, at, 0.7 + index * 0.1, ANIMAL * 1.25, true)
		Feats.spark(k, m, "Nip" + str(index), 0.95, places[index].y, at, 5.0, Vector2(places[index].dot(RIGHT), 0))
		welt(k, Shapes.material("blood"), "Mark" + str(index), places[index], at + 0.03, 0.18)
	Feats.chips(k, m, "Chips", 0.1, 12, 0.85)

## One target, one tooth: the pliers take hold, wrench it both ways and pull it out.
static func wrench(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var blood: Dictionary = Shapes.material("blood")
	var out: float = 0.62
	var face: Vector3 = on_body(0.05, 1.32)
	Shapes.floor_light(k, m, 1.1, 1.6, 0.9)
	Feats.spark(k, m, "Grip", 1.3, face.y, 0.1, 6.0, Vector2(0.05, 0))
	# Two haul from the right, one shoves from the left. They swing back and forth until it gives.
	for index: int in 3:
		var side: float = -1.0 if index == 2 else 1.0
		var hold: Vector3 = face + [Vector3(0, 0.1, 0) + RIGHT * 0.58, Vector3(0, -0.28, 0) + RIGHT * 0.66, Vector3(0, 0.0, 0) - RIGHT * 0.56][index]
		var fairy: MeshInstance3D = k.add("Fairy" + str(index), Styles.quad(Vector2.ONE * ANIMAL * 1.75), k.shader("glyph", Forms.glyphs(FAIRY + 1, 1, Shapes.material("bone")["solid"], 0.0, {"energy": 0.95, "camera_pull": 0.95 + index * 0.03, "mirror": -side})))
		var keys: Array = [[0, hold + RIGHT * side * 0.9 + Vector3.UP * 0.6, 0.6], [0.1, hold]]
		for pull: int in 4:
			keys.append([0.18 + pull * 0.11, hold + RIGHT * (0.13 if pull % 2 == 0 else -0.05) + Vector3.UP * (0.07 if pull % 2 == 0 else -0.03)])
		keys.append([out, hold + RIGHT * 0.04])
		keys.append([out + 0.12, hold + RIGHT * side * 0.6 + Vector3.UP * 0.25, 0.5])
		keys.append([out + 0.6, hold + RIGHT * side * 0.8 + Vector3.UP * 0.5, 1.6])
		k.curve(fairy, "position", keys)
		k.curve(fairy, "scale", [[0, Vector3.ONE * 0.5, 0.4], [0.08, Vector3.ONE], [out + 0.45, Vector3.ONE], [out + 0.62, Styles.HIDDEN]])
	for index: int in 3:
		var at: float = 0.12 + index * 0.14
		Feats.spark(k, m, "Creak" + str(index), 0.8, face.y, at, 5.0, Vector2(0.05, 0))
		k.emit("Bleed" + str(index), 8, at, 0.5, Vector2(0.09, 0.2), k.motes(0, blood["solid"][1], blood["light"][1], 1.4), {"radius": 0.05, "offset": face + Vector3(0.6, 0.25, 0.6), "direction": Vector3.DOWN, "spread": 40.0, "speed": Vector2(0.6, 1.6), "gravity": Vector3(0, -8, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Feats.spark(k, blood, "Pop", 1.9, face.y, out, 10.0, Vector2(0.05, 0))
	k.emit("Spurt", 30, out, 0.7, Vector2(0.1, 0.28), k.motes(0, blood["solid"][1], blood["light"][1], 1.6), {"radius": 0.06, "offset": face + Vector3(0.6, 0.25, 0.6), "direction": RIGHT + Vector3.UP * 0.7, "spread": 24.0, "speed": Vector2(2.4, 5.4), "gravity": Vector3(0, -11, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	var tooth: MeshInstance3D = k.add("Tooth", Styles.quad(Vector2.ONE * 0.62), k.shader("glyph", Forms.glyphs(TOOTH, 1, ENAMEL, 1.0, {"energy": 0.95, "camera_pull": 1.2})))
	k.curve(tooth, "position", [[out, face, 0.5], [out + 0.26, face + RIGHT * 0.75 + Vector3.UP * 1.0], [out + 0.5, face + RIGHT * 1.05 + Vector3.UP * 0.55, 1.8], [out + 0.72, face + RIGHT * 1.25 - Vector3.UP * 1.15], [out + 0.84, face + RIGHT * 1.4 - Vector3.UP * 0.95], [out + 0.95, face + RIGHT * 1.48 - Vector3.UP * 1.18]])
	k.curve(tooth, "scale", [[0, Styles.HIDDEN], [out, Styles.HIDDEN], [out + 0.05, Vector3.ONE * 1.4], [out + 0.2, Vector3.ONE], [1.7, Vector3.ONE], [1.85, Styles.HIDDEN]])

## The swarm bursts into foul white dust that sticks to everything.
static func plaque(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area, 1.7, 0.9)
	Feats.spark(k, m, "Pop", 3.2, 0.9, 0.04, 12.0)
	Moves.ring(k, m, "Shock", 0.08, 0.05, 0.4, area * 0.98, 0.5, 0.22)
	Forms.puffs(k, m, "Core", 34, 0.02, 0.85, Vector2(0.8, 1.7), {"radius": 0.4, "offset": Vector3(0, 0.7, 0), "spread": 75.0, "speed": Vector2(2.0, 4.6), "damping": Vector2(3, 6), "gravity": Vector3(0, -2.0, 0), "burst": 0.95}, 0.95)
	Forms.puffs(k, m, "Roll", 56, 0.06, 1.35, Vector2(0.8, 1.6), {"from": "ring", "radius": 0.7, "inner": 0.3, "offset": Vector3(0, 0.3, 0), "spread": 14.0, "speed": Vector2(0.2, 0.7), "radial": Vector2(3.4, 6.4), "radial_curve": [[0, 1.0], [0.35, 0.45], [1, 0.03]], "burst": 0.8, "scale": [[0, 0.35], [0.3, 1.0], [1, 1.25]]}, 0.8)
	var random: RandomNumberGenerator = Styles.dice(look, 52)
	for index: int in 14:
		var angle: float = index * 2.39996
		var out: float = area * 0.88 * sqrt((index + 0.6) / 14.0)
		Monsters.splat(k, m, "Splat" + str(index), Vector3(cos(angle), 0, sin(angle)) * out, random.randf_range(0.35, 0.7), 0.1 + out * 0.05, 1.9)
	k.emit("Teeth", 18, 0.04, 0.95, Vector2(0.26, 0.42), k.shader("glyph", Forms.glyphs(TOOTH, 1, ENAMEL, 1.0, {"energy": 1.2})), {"radius": 0.3, "offset": Vector3(0, 0.8, 0), "spread": 62.0, "speed": Vector2(3.4, 7.0), "gravity": Vector3(0, -13, 0), "turn": 420.0, "scale": [[0, 1.0], [0.88, 1.0], [1, 0.0]]})
	k.emit("Wings", 12, 0.03, 1.2, Vector2(0.3, 0.5), k.shader("glyph", Forms.glyphs(16, 4, [Color(0.05, 0.2, 0.24), Color(0.2, 0.5, 0.56), Color(0.6, 0.9, 0.92)], 1.0, {"flip": 0.7})), {"radius": 0.4, "offset": Vector3(0, 0.9, 0), "spread": 70.0, "speed": Vector2(1.6, 3.4), "damping": Vector2(2, 3), "gravity": Vector3(0, -1.6, 0), "turn": 200.0, "scale": [[0, 0.4], [0.15, 1.0], [0.85, 0.9], [1, 0.0]]})

## The dust sticks to whoever stands in it and slides down in lumps.
static func coated(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.9, 1.5, 0.6)
	Forms.puffs(k, m, "Hit", 16, 0.0, 0.5, Vector2(0.4, 0.8), {"radius": 0.25, "offset": Vector3(0.4, 1.0, 0.4), "spread": 80.0, "speed": Vector2(0.8, 2.0), "damping": Vector2(2, 4), "burst": 0.95}, 0.9)
	for index: int in 7:
		var spot: Vector3 = on_body([-0.2, 0.18, 0.0, -0.12, 0.24, -0.26, 0.08][index], [1.35, 1.2, 1.0, 0.75, 0.72, 0.5, 0.4][index]) + Vector3(0.45, 0.15, 0.45)
		var at: float = 0.02 + index * 0.03
		var points: Array[Vector3] = []
		for step: int in 6:
			points.append(spot + Vector3.DOWN * step * (0.05 + (index % 3) * 0.02) + RIGHT * 0.012 * (step % 2))
		Styles.cord(k, "Smear" + str(index), points, 0.05 + (index % 3) * 0.014, m["solid"], at, 0.5, 1.05 + index * 0.05, {"energy": 1.0})
	drip(k, m, "Lumps", Vector3(0, 0.9, 0), 0.3, 14, 0.3)
	k.emit("Stink", 14, 0.25, 1.1, Vector2(0.14, 0.3), k.motes(0, m["light"][1], m["light"][2], 1.1), {"radius": 0.35, "offset": Vector3(0, 1.3, 0), "spread": 14.0, "speed": Vector2(0.5, 1.1), "turbulence": 0.8, "burst": 0.2, "scale": [[0, 0.2], [0.7, 1.0], [0.88, 1.3], [0.92, 0.0], [1, 0.0]]})

# Scorpions

## Scorpions rear up out of the swarm and strike, one after another.
static func tails(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.3, 0.8)
	for index: int in 7:
		var angle: float = index * 2.39996 + 0.4
		var spot: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (0.45 + 0.11 * index)
		var at: float = 0.06 + (index * 3 % 7) * 0.075
		var side: float = -1.0 if spot.dot(RIGHT) > 0.0 else 1.0
		var big: float = ANIMAL * (1.9 - (index % 3) * 0.2)
		var one: MeshInstance3D = k.add("Scorpion" + str(index), Styles.quad(Vector2.ONE * big), k.shader("glyph", Forms.glyphs(SCORPION, 1, Shapes.material("bone")["solid"], 0.0, {"energy": 1.45, "camera_pull": 0.5, "mirror": side})))
		k.key(one, "material_override:shader_parameter/first", 0.0, SCORPION, 1.0, true)
		k.key(one, "material_override:shader_parameter/first", at + 0.06, SCORPION + 1, 1.0, true)
		k.key(one, "material_override:shader_parameter/first", at + 0.24, SCORPION, 1.0, true)
		var low: Vector3 = spot + Vector3.UP * big * 0.3
		k.curve(one, "position", [[0, low], [at, low + Vector3.UP * 0.28 - RIGHT * side * 0.12, 2.0], [at + 0.06, low + RIGHT * side * 0.16], [at + 0.24, low + RIGHT * side * 0.1], [at + 0.5, low]])
		k.curve(one, "scale", [[0, Styles.HIDDEN], [maxf(0.0, at - 0.06), Styles.HIDDEN], [at, Vector3(0.9, 1.2, 1)], [at + 0.06, Vector3(1.2, 0.85, 1)], [at + 0.14, Vector3.ONE], [at + 0.42, Vector3.ONE], [at + 0.54, Styles.HIDDEN]])
		if index % 2 == 0:
			Feats.spark(k, m, "Stab" + str(index), 0.7, big * 0.25, at + 0.06, 6.0, Vector2(spot.dot(RIGHT) + side * big * 0.5, 0))
	k.emit("Venom", 24, 0.12, 0.6, Vector2(0.09, 0.2), k.motes(0, m["light"][1], m["light"][2], 1.6), {"from": "ring", "radius": 0.7, "inner": 0.1, "offset": Vector3(0, 0.5, 0), "spread": 50.0, "speed": Vector2(1.0, 2.6), "gravity": Vector3(0, -9, 0), "burst": 0.2, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## Each sting leaves a star, a swelling and a run of venom.
static func stings(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.9, 1.3, 0.8)
	var spots: Array[Vector3] = [on_body(0.18, 1.12), on_body(-0.2, 0.86), on_body(0.06, 0.58)]
	for index: int in 3:
		var at: float = 0.05 + index * 0.13
		var side: float = 1.0 if index % 2 == 0 else -1.0
		Feats.spark(k, m, "Sting" + str(index), 0.95, spots[index].y, at + 0.05, 6.0, Vector2(spots[index].dot(RIGHT), 0))
		welt(k, m, "Welt" + str(index), spots[index], at + 0.06, 0.26)
		drip(k, m, "Run" + str(index), spots[index], at + 0.1, 8, 0.06)
	leaper(k, "Scorpion", SCORPION, on_body(-1.0, 0.3), on_body(-0.5, 0.62), 0.1, 0.95, ANIMAL * 1.6)
	leaper(k, "Scorpion2", SCORPION, on_body(1.0, 0.3), on_body(0.5, 0.95), 0.23, 1.0, ANIMAL * 1.6)

# Wasps

## Yellow lines dart back and forth through the space.
static func buzz(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.2, 0.8)
	pour(k, "Wasp", WASP, 8, 0.0, 0.95, Vector2(0.5, 1.3), ANIMAL, 1.0, 1.0)
	pour(k, "Turn", WASP, 6, 0.08, 0.85, Vector2(0.35, 1.0), ANIMAL, -1.0, 1.0)
	var random: RandomNumberGenerator = Styles.dice(look, 54)
	for index: int in 7:
		var points: Array[Vector3] = []
		var spot: Vector3 = Vector3.ZERO
		for step: int in 6:
			var angle: float = index * 0.9 + step * 2.5 + random.randf_range(-0.3, 0.3)
			var next: Vector3 = Vector3(cos(angle), 0, sin(angle)) * random.randf_range(0.7, 1.25) + Vector3.UP * random.randf_range(0.3, 1.45)
			for part: int in 3:
				if step > 0:
					points.append(spot.lerp(next, (part + 1) / 3.0) + Vector3.UP * 0.05 * (part % 2))
			spot = next
		Styles.cord(k, "Dart" + str(index), points, 0.014, m["solid"], index * 0.05, 0.4, 0.34 + index * 0.05, {"energy": 1.5})

## Many thin stabs from every side, and lumps that swell where they went in.
static func needles(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var red: Dictionary = Shapes.material("blood")
	Shapes.floor_light(k, m, 0.9, 1.2, 0.8)
	var spots: Array[Vector3] = [on_body(-0.2, 1.25), on_body(0.2, 0.98), on_body(-0.08, 0.72), on_body(0.16, 1.38), on_body(-0.24, 0.5)]
	for index: int in 5:
		var at: float = 0.03 + index * 0.075
		var tilt: float = [0.5, 2.7, -0.4, 3.8, 0.1][index]
		var where: Vector2 = Vector2(spots[index].dot(RIGHT), 0)
		Feats.cut(k, m, "Line" + str(index), 1.7, spots[index].y, at, 0.04, 0.05, {"straight": 1.0, "width": 0.045, "tilt": tilt, "slide": where})
		Feats.spark(k, m, "Prick" + str(index), 0.75, spots[index].y, at + 0.02, 4.0, where)
		welt(k, red, "Welt" + str(index), spots[index], at + 0.05, 0.2)
	leaper(k, "Wasp0", WASP, on_body(-1.3, 1.8), on_body(-0.42, 1.25), 0.1, 0.85, ANIMAL, true)
	leaper(k, "Wasp1", WASP, on_body(1.3, 1.5), on_body(0.42, 0.95), 0.18, 0.92, ANIMAL, true)
	leaper(k, "Wasp2", WASP, on_body(-1.2, 0.6), on_body(-0.36, 0.7), 0.3, 0.98, ANIMAL, true)

# Army ants

## Columns march in from the corners and wind to the middle.
static func columns(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.4, 0.7)
	for arm: int in 4:
		for place: int in 6:
			var index: int = arm * 6 + place
			var at: float = place * 0.075
			var ant: MeshInstance3D = k.add("Ant" + str(index), Styles.quad(Vector2.ONE * ANIMAL), k.shader("glyph", Forms.glyphs(ANT, 1, m["solid"], 0.0, {"energy": 0.95, "camera_pull": 0.25})))
			var keys: Array = []
			var last: float = 0.0
			for step: int in 9:
				var t: float = step / 8.0
				var angle: float = arm * TAU / 4.0 + t * 2.6
				keys.append([at + t * 0.8, Vector3(cos(angle), 0, sin(angle)) * lerpf(1.45, 0.25, t) + Vector3.UP * (0.13 + 0.03 * (step % 2))])
				var heading: Vector3 = Vector3(-sin(angle) * 2.6, 0, cos(angle) * 2.6) * lerpf(1.45, 0.25, t) - Vector3(cos(angle), 0, sin(angle)) * 1.2
				var side: float = 1.0 if heading.dot(RIGHT) > 0.0 else -1.0
				if side != last:
					k.key(ant, "material_override:shader_parameter/mirror", at + t * 0.8, side, 1.0, true)
					last = side
				k.key(ant, "material_override:shader_parameter/first", at + t * 0.8, ANT + step % 2, 1.0, true)
			k.curve(ant, "position", keys)
			k.curve(ant, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.05, Vector3.ONE], [at + 0.72, Vector3.ONE], [at + 0.82, Styles.HIDDEN]])
	var trail: MeshInstance3D = k.mark("Trails", 1.45, Color(0.1, 0.05, 0.03), m["light"][1], 0.8, [[0, 0.0], [0.15, 0.7], [0.9, 0.6], [1.4, 0.0]], [[0, 0.0], [0.2, 0.8], [0.8, 0.2], [1.2, 0.0]], {"cover": 0.6, "grain": 0.9, "radial": 0.6})
	k.curve(trail, "rotation", [[0, Vector3.ZERO], [1.4, Vector3(0, 0.5, 0)]])
	k.emit("Grit", 30, 0.05, 0.45, Vector2(0.05, 0.12), k.motes(2, Color(0.5, 0.28, 0.16), Color(0.95, 0.7, 0.45), 1.2), {"from": "ring", "radius": 1.2, "inner": 0.2, "spread": 24.0, "speed": Vector2(0.8, 2.2), "gravity": Vector3(0, -8, 0), "burst": 0.15, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})

## Pale sickle jaws shut on the body, each time a little higher.
static func jaws(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 0.9, 1.2, 0.8)
	var pale: Dictionary = {"dark": Color(0.34, 0.2, 0.12), "mid": Color(0.86, 0.7, 0.48), "bright": Color(1.0, 0.98, 0.88), "vein": 0.02, "rim": 0.4}
	var spots: Array[Vector3] = [on_body(-0.16, 0.38), on_body(0.18, 0.66), on_body(-0.14, 0.94), on_body(0.12, 1.22)]
	for index: int in 4:
		var at: float = 0.07 + index * 0.1
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var hold: Node3D = Styles.pivot(k, "Jaws" + str(index))
		hold.position = spots[index] + Vector3(0.5, 0.2, 0.5)
		hold.rotation = Vector3(0, PI * 0.25, side * 1.1)
		for half: int in 2:
			var way: float = half * 2.0 - 1.0
			var arm: Node3D = Node3D.new()
			arm.name = "Arm" + str(half)
			hold.add_child(arm)
			var blade: MeshInstance3D = k.add("Blade%d%d" % [index, half], Styles.blade(0.42, 0.12, 1.5, 0.4), k.shader("crystal", pale), arm)
			blade.rotation = Vector3(0, -way * PI * 0.5, 0)
			blade.position = Vector3(way * 0.2, -0.2, 0)
			k.curve(arm, "rotation", [[0, Vector3(0, 0, -way * 0.8)], [maxf(0.0, at - 0.05), Vector3(0, 0, -way * 0.8), 2.2], [at, Vector3(0, 0, way * 0.3)], [at + 0.1, Vector3(0, 0, way * 0.14)], [at + 0.18, Vector3(0, 0, way * 0.3)]])
			k.curve(blade, "scale", [[0, Styles.HIDDEN], [maxf(0.0, at - 0.07), Styles.HIDDEN], [maxf(0.01, at - 0.04), Vector3.ONE]])
			k.param(blade, "dissolve", [[0, 0.0], [at + 0.32, 0.0], [at + 0.55, 1.05]])
		Feats.spark(k, m, "Shut" + str(index), 0.85, spots[index].y, at, 6.0, Vector2(spots[index].dot(RIGHT), 0))
		leaper(k, "Ant" + str(index), ANT, on_body(side * 0.8, 0.1 + index * 0.1), spots[index] + RIGHT * side * 0.3, at, 0.82 + index * 0.06, ANIMAL * 1.35)
	drip(k, Shapes.material("blood"), "Blood", Vector3(0, 0.85, 0), 0.12, 16, 0.25)

## The ants that stay on someone who gets away: they climb round the body and keep biting.
static func clinging(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.0, 1.6, 0.8)
	for index: int in 9:
		var ant: MeshInstance3D = k.add("Ant" + str(index), Styles.quad(Vector2.ONE * ANIMAL * 0.95), k.shader("glyph", Forms.glyphs(ANT, 1, m["solid"], 0.0, {"energy": 0.95})))
		var keys: Array = []
		var start: float = index * TAU * 0.382
		var at: float = index * 0.045
		var last: float = 0.0
		var high: float = 0.35 + (index % 5) * 0.24
		for step: int in 13:
			var t: float = step / 12.0
			var climb: float = minf(1.0, t * 2.2)
			var angle: float = start + t * 5.0
			var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
			keys.append([at + t * 1.35, way * lerpf(0.75, 0.36, climb) + Vector3.UP * lerpf(0.08, high, climb)])
			var side: float = 1.0 if Vector3(-sin(angle), 0, cos(angle)).dot(RIGHT) > 0.0 else -1.0
			if side != last:
				k.key(ant, "material_override:shader_parameter/mirror", at + t * 1.35, side, 1.0, true)
				last = side
			k.key(ant, "material_override:shader_parameter/first", at + t * 1.35, ANT + step % 2, 1.0, true)
		k.curve(ant, "position", keys)
		k.curve(ant, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.06, Vector3.ONE], [at + 1.22, Vector3.ONE], [at + 1.36, Styles.HIDDEN]])
	for index: int in 5:
		var spot: Vector3 = on_body([-0.18, 0.2, 0.0, 0.18, -0.2][index], [0.5, 0.78, 1.05, 1.25, 0.9][index])
		var at: float = 0.16 + index * 0.17
		Feats.spark(k, Shapes.material("blood"), "Bite" + str(index), 0.7, spot.y, at, 5.0, Vector2(spot.dot(RIGHT), 0))
		welt(k, Shapes.material("blood"), "Welt" + str(index), spot, at + 0.03, 0.15)
	drip(k, Shapes.material("blood"), "Blood", Vector3(0, 0.85, 0), 0.25, 14, 0.25)

# Vescavors

## One vescavor much bigger than the rest, all mouth. It snaps at each time in shuts.
static func mouth(k: Kit, label: String, at_place: Vector3, size: float, shuts: Array, gone: float) -> void:
	var side: float = -1.0 if at_place.dot(RIGHT) > 0.0 else 1.0
	var one: MeshInstance3D = k.add(label, Styles.quad(Vector2.ONE * ANIMAL * 2.4 * size), k.shader("glyph", Forms.glyphs(VESCAVOR, 1, Shapes.material("bone")["solid"], 0.0, {"energy": 1.05, "camera_pull": 0.8, "mirror": side})))
	var places: Array = [[0, at_place]]
	var sizes: Array = [[0, Vector3.ONE * 0.3, 0.4], [0.06, Vector3.ONE]]
	k.key(one, "material_override:shader_parameter/first", 0.0, VESCAVOR, 1.0, true)
	for shut: float in shuts:
		k.key(one, "material_override:shader_parameter/first", shut, VESCAVOR + 1, 1.0, true)
		k.key(one, "material_override:shader_parameter/first", shut + 0.08, VESCAVOR, 1.0, true)
		places.append([maxf(0.01, shut - 0.03), at_place - RIGHT * side * 0.1])
		places.append([shut, at_place + RIGHT * side * 0.14])
		places.append([shut + 0.08, at_place])
		sizes.append([maxf(0.07, shut - 0.03), Vector3(0.95, 1.15, 1)])
		sizes.append([shut + 0.01, Vector3(1.18, 0.86, 1)])
		sizes.append([shut + 0.08, Vector3.ONE])
	sizes.append([gone, Vector3.ONE])
	sizes.append([gone + 0.14, Styles.HIDDEN])
	k.curve(one, "position", places)
	k.curve(one, "scale", sizes)

## Mouths open all over the space and gnash.
static func gnash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.6, 1.4, 1.0)
	var places: Array[Vector3] = [Vector3(-0.75, 0.7, 0.45), Vector3(0.7, 0.55, -0.5), Vector3(0.1, 1.25, 0.1), Vector3(0.6, 0.45, 0.75), Vector3(-0.55, 1.0, -0.7)]
	for index: int in 5:
		var at: float = 0.09 + index * 0.06
		mouth(k, "Mouth" + str(index), places[index], 0.7 + (index % 3) * 0.12, [at, at + 0.22, at + 0.44], 0.72)
		Feats.spark(k, m, "Snap" + str(index), 0.8, places[index].y, at, 7.0, Vector2(places[index].dot(RIGHT), 0))
	pour(k, "Fly", VESCAVOR, 6, 0.0, 0.95, Vector2(0.45, 1.25), ANIMAL * 1.05, 1.0, 1.0)
	k.emit("Spit", 24, 0.08, 0.55, Vector2(0.09, 0.22), k.motes(0, m["solid"][1], m["light"][1], 1.5), {"from": "ring", "radius": 0.9, "inner": 0.1, "height": 0.6, "offset": Vector3(0, 0.8, 0), "spread": 70.0, "speed": Vector2(1.2, 3.0), "gravity": Vector3(0, -9, 0), "burst": 0.2, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})

## Torn at from both sides: ragged cuts and scraps of cloth.
static func ravaged(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.0, 1.2, 0.9)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var at: float = 0.08 + index * 0.18
		leaper(k, "Vescavor" + str(index), VESCAVOR, on_body(side * 1.4, 1.5 - index * 0.5), on_body(side * 0.36, 1.15 - index * 0.4), at, 0.85 + index * 0.1, ANIMAL * 1.2, true)
		for tear: int in 3:
			Feats.cut(k, m, "Tear%d%d" % [index, tear], 1.2, 1.2 - index * 0.4 - tear * 0.13, at + tear * 0.02, 0.08, 0.06, {"tilt": 0.25 * side, "flip": side, "width": 0.09, "reach": 0.8, "through": 0.1})
		Feats.spark(k, m, "Bite" + str(index), 1.2, 1.1 - index * 0.4, at, 8.0, Vector2(side * 0.2, 0))
	k.emit("Scraps", 14, 0.1, 0.8, Vector2(0.14, 0.26), k.shader("glyph", Forms.glyphs(16, 4, [Color(0.16, 0.12, 0.12), Color(0.45, 0.36, 0.32), Color(0.82, 0.74, 0.64)], 1.0, {"flip": 0.6})), {"radius": 0.2, "offset": Vector3(0.4, 1.0, 0.4), "spread": 70.0, "speed": Vector2(1.4, 3.4), "damping": Vector2(1, 3), "gravity": Vector3(0, -4, 0), "turn": 360.0, "burst": 0.5, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	drip(k, m, "Blood", Vector3(0, 0.95, 0), 0.12, 18, 0.25)

## Every mouth talks at once: broken rings and jagged lines of sound shake through the space.
static func gibber(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.7, 1.7, 1.0)
	var random: RandomNumberGenerator = Styles.dice(look, 55)
	for index: int in 6:
		var at: float = index * 0.14
		var ring: MeshInstance3D = k.band("Babble" + str(index), 1.0, 0.17, p[1], p[2], 1.5, {"hard": 0.75, "breakup": 0.9, "along_scale": 9.0, "cover": 0.8, "edge": 0.35})
		ring.position.y = 0.2 + (index % 3) * 0.4
		k.curve(ring, "rotation", [[at, Vector3((index % 2) * 0.24 - 0.12, 0, 0.14 - (index % 3) * 0.14)], [at + 0.6, Vector3(0.05, 2.4 * (1.0 if index % 2 == 0 else -1.0), -0.05)]])
		k.curve(ring, "scale", [[at, Vector3.ONE * 0.3, 0.6], [at + 0.6, Vector3(1.5, 1, 1.5)]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.1], [at + 0.36, 0.8], [at + 0.6, 0.0]])
	for index: int in 8:
		var angle: float = index * TAU / 8.0 + random.randf_range(-0.2, 0.2)
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var high: float = random.randf_range(0.5, 1.3)
		Styles.cord(k, "Jag" + str(index), Styles.jagged(way * 0.25 + Vector3.UP * high, way * 1.55 + Vector3.UP * (high + random.randf_range(-0.2, 0.4)), 7, 0.13, random), 0.022, m["solid"], (index * 3 % 8) * 0.09, 0.12, (index * 3 % 8) * 0.09 + 0.2, {"energy": 1.6})
	mouth(k, "Mouth0", Vector3(-0.6, 0.95, 0.5), 0.75, [0.12, 0.3, 0.44, 0.66, 0.86], 1.1)
	mouth(k, "Mouth1", Vector3(0.65, 0.7, -0.4), 0.85, [0.2, 0.36, 0.56, 0.74, 0.96], 1.15)
	mouth(k, "Mouth2", Vector3(0.25, 1.35, 0.35), 0.65, [0.08, 0.26, 0.5, 0.62, 0.82], 1.05)

## Whoever listens loses the thread: crooked rings turn against each other round the head and the sound cuts in.
static func addled(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.0, 1.6, 0.9)
	Feats.spark(k, m, "Hit", 1.6, 1.4, 0.0, 9.0)
	for index: int in 2:
		var turn: Node3D = Styles.pivot(k, "Turn" + str(index))
		turn.position.y = 1.55
		var way: float = 1.0 if index == 0 else -1.0
		k.curve(turn, "rotation", [[0, Vector3(0.35 * way, 0, 0.2)], [0.5, Vector3(-0.2, 5.0 * way, 0.3 * way)], [1.0, Vector3(0.3, 8.0 * way, -0.3)], [1.6, Vector3(-0.1, 13.0 * way, 0.2)]])
		var points: Array[Vector3] = []
		for step: int in 33:
			var t: float = step / 32.0
			points.append(Vector3(cos(t * TAU * 1.6), 0.09 * sin(t * 40.0), sin(t * TAU * 1.6)) * (0.3 + t * 0.32 + index * 0.08))
		Styles.cord(k, "Twist" + str(index), points, 0.032, m["solid"], 0.02 + index * 0.08, 0.3, 1.2, {"energy": 1.5}, turn)
	for index: int in 3:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var random: RandomNumberGenerator = Styles.dice(look, 60 + index)
		var at: float = 0.1 + index * 0.24
		Styles.cord(k, "Cut" + str(index), Styles.jagged(on_body(side * 1.1, 1.9 - index * 0.25) + Vector3(0.4, 0, 0.4), on_body(side * 0.15, 1.4) + Vector3(0.5, 0, 0.5), 6, 0.12, random), 0.026, m["solid"], at, 0.08, at + 0.2, {"energy": 1.7})
		Feats.spark(k, m, "Ping" + str(index), 0.8, 1.45, at + 0.07, 5.0, Vector2(side * 0.15, 0))
	k.emit("Daze", 14, 0.2, 0.9, Vector2(0.16, 0.34), k.motes(1, p[1], p[2], 1.8), {"radius": 0.4, "offset": Vector3(0, 1.7, 0), "spread": 60.0, "speed": Vector2(0.3, 0.9), "burst": 0.2, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})

## One stride of the swarm eating the floor: teeth go into the stone and rubble stays behind.
static func devour(k: Kit, m: Dictionary, look: Dictionary) -> void:
	k.mark("Bared", 1.15, Color(0.04, 0.03, 0.03), Color(0.75, 0.2, 0.1), 0.9, [[0, 0.0], [0.04, 0.95], [1.4, 0.85], [1.85, 0.0]], [[0, 0.0], [0.05, 1.0], [0.4, 0.0]], {"cover": 0.85, "grain": 1.2, "radial": 0.7})
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		mouth(k, "Mouth" + str(index), Vector3(side * 0.5, 0.32, 0.3 - index * 0.5), 0.8, [0.07 + index * 0.06, 0.27 + index * 0.06], 0.42)
	k.emit("Rubble", 14, 0.04, 0.75, Vector2(0.14, 0.32), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 0.8, "inner": 0.1, "spread": 28.0, "speed": Vector2(2.4, 4.6), "gravity": Vector3(0, -12, 0), "turn": 400.0, "burst": 0.6, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
	Shapes.dust(k, "Dust", Color(0.2, 0.16, 0.13), Color(0.66, 0.56, 0.46), 0.03, 0.9, 16, 0.6)

# Rats

## Low quick bodies: dust and dark streaks run round the space at the height of a shin.
static func scurry(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.4, 1.1, 0.6)
	for index: int in 6:
		var points: Array[Vector3] = []
		for step: int in 17:
			var t: float = step / 16.0
			var angle: float = index * TAU / 6.0 + t * 2.6 * (1.0 if index % 2 == 0 else -1.0)
			points.append(Vector3(cos(angle), 0, sin(angle)) * (1.15 - 0.12 * index) + Vector3.UP * (0.16 + 0.05 * sin(t * 20.0)))
		Styles.cord(k, "Dash" + str(index), points, 0.03, m["solid"], index * 0.05, 0.25, 0.3 + index * 0.05, {"energy": 1.0})
	Shapes.dust(k, "Dust", Color(0.2, 0.16, 0.13), Color(0.66, 0.56, 0.46), 0.03, 1.0, 26, 0.6)
	k.emit("Grit", 22, 0.05, 0.45, Vector2(0.06, 0.13), k.motes(2, Color(0.5, 0.4, 0.28), Color(0.95, 0.8, 0.55), 1.2), {"from": "ring", "radius": 1.1, "inner": 0.2, "spread": 24.0, "speed": Vector2(0.8, 2.2), "gravity": Vector3(0, -8, 0), "burst": 0.15, "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]})
