extends RefCounted
## The otyugh's tentacle, the rust monster's feelers and what they do to metal, and three things a hero does with their hands: bless a blade, change
## weapons, and throw off a disguise. Drawn in the plane the viewer sees, like pranks.gd: x is right, y is up, z is toward them.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Packs = preload("res://tools/vfx/spells/hd/packs.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const Haunts = preload("res://tools/vfx/spells/hd/haunts.gd")
const RIGHT: Vector3 = Marks.RIGHT
const HIGH: Vector3 = Marks.HIGH
const STEEL: Array = [Color(0.24, 0.28, 0.36), Color(0.62, 0.68, 0.78), Color(0.96, 0.98, 1)]
const RUST: Array = [Color(0.17, 0.06, 0.03), Color(0.44, 0.19, 0.08), Color(0.74, 0.4, 0.18)]
const PLUME: Array = [Color(0.5, 0.37, 0.2), Color(0.86, 0.74, 0.52), Color(1, 0.94, 0.78)]
const WING: Array = [Color(0.45, 0.55, 0.62), Color(0.86, 0.94, 0.98), Color(1, 1, 1)]
const LEATHER: Array = [Color(0.18, 0.1, 0.05), Color(0.44, 0.27, 0.14), Color(0.72, 0.5, 0.3)]

## A sword with its point up and its guard at the origin. Returns its pieces.
static func sword(k: Kit, label: String, parent: Node3D, hue: Array, long: float = 0.85) -> Array:
	return [
		Marks.limb(k, label + "Edge", [Vector3.ZERO, Vector3(0, long * 0.5, 0), Vector3(0, long * 0.82, 0), Vector3(0, long, 0)] as Array[Vector3], 0.07, 0.006, hue, parent),
		Haunts.box(k, label + "Guard", Vector3(0.32, 0.055, 0.07), Vector3.ZERO, hue, parent, 0.85),
		Haunts.box(k, label + "Grip", Vector3(0.055, 0.22, 0.055), Vector3(0, -0.13, 0), LEATHER, parent),
		Bodies.lump(k, label + "Knob", 0.05, Vector3.ONE, Vector3(0, -0.26, 0), hue, parent)]

## Rust comes off in flat flakes that turn as they fall.
static func flakes(k: Kit, label: String, count: int, at: float, place: Vector3, wide: float, seconds: float = 0.95) -> void:
	k.emit(label, count, at, seconds, Vector2(0.06, 0.17), k.motes(2, RUST[1], RUST[2], 1.1), {"radius": wide, "offset": place, "direction": Vector3.UP * 0.4 + Marks.FRONT * 0.5, "spread": 70.0, "speed": Vector2(0.3, 1.3), "gravity": Vector3(0, -4.2, 0), "burst": 0.55, "scale": [[0, 1.0], [0.85, 0.9], [1, 0.0]]})
	Forms.puffs(k, {"light": RUST, "solid": RUST, "matter": "mist"}, label + "Dust", maxi(4, count / 4), at, seconds, Vector2(0.22, 0.45), {"radius": wide, "offset": place, "direction": -HIGH, "spread": 35.0, "speed": Vector2(0.2, 0.7), "burst": 0.6}, 0.4)

## One feathery feeler. It bends from its root to the tip, with barbs down both sides that get shorter.
static func feeler(k: Kit, label: String, parent: Node3D, points: Array[Vector3]) -> Array:
	var made: Array = [Marks.limb(k, label + "Stem", points, 0.045, 0.02, PLUME, parent)]
	for index: int in range(2, points.size()):
		var t: float = index / (points.size() - 1.0)
		var way: Vector3 = (points[index] - points[index - 1]).normalized()
		var out: Vector3 = Vector3(-way.y, way.x, 0)
		var long: float = 0.17 * sin(PI * (0.2 + t * 0.68))
		for side: float in [-1.0, 1.0]:
			made.append(Marks.limb(k, "%sBarb%d%s" % [label, index, "L" if side < 0 else "R"], [points[index], points[index] + (out * side + way * 0.5) * long * 0.6, points[index] + (out * side * 0.8 + way * 1.1) * long] as Array[Vector3], 0.05, 0.022, PLUME, parent))
	return made

## Rust monster, Antenna Disarm: both feelers stroke the weapon from hilt to point. Behind them it goes brown, sheds and snaps.
static func feeler_stroke(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.1, 1.6, 0.6)
	var held: Node3D = Bodies.plane(k, "Held", Packs.chest(0.12, -0.22, 0.42))
	k.curve(held, "rotation", [[0, held.rotation], [0.3, held.rotation], [0.36, (held.basis * Basis(Vector3(0, 0, 1), 0.1)).get_euler()], [0.44, held.rotation]])
	var bright: Array = sword(k, "Bright", held, STEEL)
	for piece: MeshInstance3D in bright:
		k.param(piece, "dissolve", [[0, 0.0], [0.22, 0.0], [0.66, 1.05]])
	var eaten: Array = [
		Marks.limb(k, "OldLow", [Vector3(0, 0, -0.01), Vector3(0.012, 0.2, -0.01), Vector3(-0.01, 0.42, -0.01), Vector3(0, 0.5, -0.01)] as Array[Vector3], 0.066, 0.05, RUST, held),
		Haunts.box(k, "OldGuard", Vector3(0.31, 0.05, 0.062), Vector3(0, 0, -0.005), RUST, held, 0.85)]
	for piece: MeshInstance3D in eaten:
		k.param(piece, "dissolve", [[0, 1.05], [0.2, 1.05], [0.5, 0.0], [1.15, 0.0], [1.4, 1.05]])
	var point: Node3D = Bodies.joint("Point", held, Vector3(0, 0.5, -0.01))
	var tip: MeshInstance3D = Marks.limb(k, "OldTip", [Vector3.ZERO, Vector3(0.01, 0.18, 0), Vector3(0, 0.34, 0)] as Array[Vector3], 0.055, 0.006, RUST, point)
	k.param(tip, "dissolve", [[0, 1.05], [0.35, 1.05], [0.66, 0.0], [1.15, 0.0], [1.4, 1.05]])
	k.curve(point, "position", [[0, Vector3(0, 0.5, -0.01)], [0.74, Vector3(0, 0.5, -0.01)], [0.86, Vector3(0.14, 0.6, 0.06), 0.7], [1.2, Vector3(0.42, -0.6, 0.14)]])
	k.curve(point, "rotation", [[0, Vector3.ZERO], [0.74, Vector3.ZERO], [1.2, Vector3(0, 0, -4.2)]])
	for arm: int in 2:
		var bend: Node3D = Bodies.plane(k, "Feeler%d" % arm, Packs.chest(-0.8, 0.12 + arm * 0.2, 0.52 - arm * 0.22))
		var points: Array[Vector3] = Marks.bow_of(Vector3.ZERO, Vector3(0.35, 0.36 + arm * 0.1, 0), Vector3(1.05, 0.12 + arm * 0.05, 0), 22)
		var parts: Array = feeler(k, "Feeler%d" % arm, bend, points)
		Bodies.fades(k, parts, 0.06, 0.82)
		var rest: Basis = bend.basis
		k.curve(bend, "quaternion", [[0, (rest * Basis(Vector3(0, 0, 1), 0.5)).get_rotation_quaternion()], [0.14, (rest * Basis(Vector3(0, 0, 1), -0.42)).get_rotation_quaternion(), 0.6], [0.3, (rest * Basis(Vector3(0, 0, 1), -0.42 + arm * 0.05)).get_rotation_quaternion()], [0.66, (rest * Basis(Vector3(0, 0, 1), 0.3)).get_rotation_quaternion()], [0.85, (rest * Basis(Vector3(0, 0, 1), 0.7)).get_rotation_quaternion()]])
	for step: int in 4:
		flakes(k, "Shed%d" % step, 7, 0.28 + step * 0.1, Packs.chest(0.12, -0.15 + step * 0.17, 0.46), 0.1)
	Marks.star(k, m, "Snap", 1.0, Packs.chest(0.12, 0.28, 0.5), 0.74, 7.0)
	flakes(k, "Break", 16, 0.74, Packs.chest(0.12, 0.28, 0.46), 0.12)

## Rust monster, on a hit: the armour plate it touched turns brown from the middle out, and falls off in pieces.
static func rust_bloom(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.4, 0.55)
	var worn: Node3D = Bodies.plane(k, "Worn", Packs.chest(-0.02, -0.12, 0.42))
	for index: int in 9:
		var column: int = index % 3 - 1
		var row: int = 1 - index / 3
		var place: Vector3 = Vector3(column * 0.15 + (0.03 if row == 0 else 0.0), row * 0.16, 0.05 - absf(column) * 0.05 + row * 0.02)
		var far: float = Vector2(column, row).length()
		var turned: float = 0.08 + far * 0.13
		var falls: float = 0.52 + far * 0.1 + index % 2 * 0.05
		for coat: int in 2:
			var scale_plate: MeshInstance3D = Haunts.box(k, "Scale%d%s" % [index, "Old" if coat else "New"], Vector3(0.142, 0.19, 0.03) * (1.0 - coat * 0.06), place, RUST if coat else STEEL, worn, 0.85 + index % 2 * 0.3)
			if coat == 0:
				k.param(scale_plate, "dissolve", [[0, 0.0], [turned, 0.0], [turned + 0.16, 1.05]])
				continue
			k.curve(scale_plate, "position", [[0, place], [falls, place], [falls + 0.08, place + Vector3(column * 0.04, 0.04, 0.09)], [falls + 0.5, place + Vector3(column * 0.26, -0.85 - row * 0.15, 0.16)]])
			k.curve(scale_plate, "rotation", [[0, Vector3.ZERO], [falls, Vector3.ZERO], [falls + 0.5, Vector3(3.0 + index, 0, column * 2.2)]])
			k.param(scale_plate, "dissolve", [[0, 0.0], [falls + 0.3, 0.0], [falls + 0.52, 1.05]])
	flakes(k, "First", 10, 0.12, Packs.chest(0, 0, 0.55), 0.12)
	flakes(k, "Rest", 26, 0.52, Packs.chest(0, -0.05, 0.5), 0.26)

# Heroes

## Divine Weapon: light climbs the blade from the hilt, and a small pair of wings opens at the guard.
static func winged_blade(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.2, 1.6, 0.8)
	var held: Node3D = Bodies.plane(k, "Held", Packs.chest(0, -0.12, 0.45))
	k.curve(held, "position", [[0, Packs.chest(0, -0.42, 0.45)], [0.16, Packs.chest(0, -0.08, 0.45), 0.5], [0.24, Packs.chest(0, -0.12, 0.45)]])
	Bodies.fades(k, sword(k, "Blade", held, STEEL, 0.95), 0.05, 1.2)
	for wrap: int in 2:
		var points: Array[Vector3] = []
		for step: int in 40:
			var t: float = step / 39.0
			var turn: float = t * 13.0 + wrap * PI
			points.append(Vector3(cos(turn) * lerpf(0.15, 0.03, t), 0.02 + t * 1.0, sin(turn) * lerpf(0.15, 0.03, t)))
		Styles.cord(k, "Climb%d" % wrap, points, 0.032, m["light"], 0.2, 0.4, 1.15, {"energy": 1.7}, held)
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		var wing: Node3D = Bodies.joint("Wing%d" % half, held, Vector3(side * 0.12, 0.02, 0.05))
		k.curve(wing, "rotation", [[0, Vector3(0, 0, side * -1.2)], [0.42, Vector3(0, 0, side * -1.2)], [0.58, Vector3(0, 0, side * 0.22), 0.5], [0.68, Vector3.ZERO], [1.1, Vector3(0, 0, side * 0.08)]])
		var parts: Array = []
		for feather: int in 5:
			var angle: float = 0.15 + feather * 0.27
			var long: float = 0.5 - feather * 0.06
			var way: Vector3 = Vector3(side * cos(angle), sin(angle), 0)
			parts.append(Marks.limb(k, "Feather%d%d" % [half, feather], [Vector3.ZERO, way * long * 0.6 + Vector3(0, 0.05, 0), way * long + Vector3(0, 0.12, 0)] as Array[Vector3], 0.085, 0.03, WING, wing))
		Bodies.fades(k, parts, 0.42, 1.2)
	var top: Vector3 = Packs.chest(0, 0.84, 0.47)
	Marks.star(k, m, "Lit", 1.1, top, 0.58, 8.0)
	k.emit("Motes", 18, 0.3, 1.0, Vector2(0.06, 0.15), k.motes(1, m["light"][1], m["light"][2], 1.8, 0.4), {"radius": 0.3, "offset": Packs.chest(0, 0.2, 0.45), "direction": HIGH, "spread": 25.0, "speed": Vector2(0.4, 1.1), "burst": 0.4, "scale": Marks.FLYING})

## Lightning Swap: one weapon goes down to the hip while the next comes up over the shoulder into the same hand.
static func quick_swap(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 0.9, 0.9, 0.5)
	var away: Node3D = Bodies.plane(k, "Away", Packs.chest(0.05, 0.0, 0.42))
	var flat: Basis = away.basis
	Bodies.fades(k, sword(k, "Old", away, STEEL, 0.7), 0.01, 0.2)
	k.curve(away, "position", [[0, Packs.chest(0.05, 0.05, 0.42)], [0.08, Packs.chest(0.1, 0.12, 0.42)], [0.28, Packs.chest(-0.42, -0.4, 0.3), 1.6]])
	k.curve(away, "quaternion", [[0, flat.get_rotation_quaternion()], [0.08, (flat * Basis(Vector3(0, 0, 1), -0.2)).get_rotation_quaternion()], [0.28, (flat * Basis(Vector3(0, 0, 1), 2.5)).get_rotation_quaternion()]])
	var next: Node3D = Bodies.plane(k, "Next", Packs.chest(0.05, 0.0, 0.45))
	var axe: Array = [Marks.limb(k, "Haft", [Vector3(0, -0.4, 0), Vector3(0, 0.1, 0), Vector3(0, 0.5, 0)] as Array[Vector3], 0.036, 0.034, LEATHER, next)]
	for side: float in [-1.0, 1.0]:
		axe.append(Bodies.lump(k, "Bit%d" % int(side), 0.2, Vector3(0.42, 1.0, 0.14), Vector3(side * 0.15, 0.36, 0), STEEL, next))
		axe.append(Haunts.box(k, "Neck%d" % int(side), Vector3(0.16, 0.12, 0.05), Vector3(side * 0.08, 0.36, 0), STEEL, next, 0.75))
	Bodies.fades(k, axe, 0.17, 0.85)
	k.curve(next, "position", [[0, Packs.chest(0.5, 0.55, 0.3)], [0.16, Packs.chest(0.5, 0.55, 0.3)], [0.32, Packs.chest(0.02, 0.0, 0.45), 1.5], [0.38, Packs.chest(0.06, 0.05, 0.45)], [0.44, Packs.chest(0.05, 0.03, 0.45)]])
	k.curve(next, "quaternion", [[0, (flat * Basis(Vector3(0, 0, 1), -2.4)).get_rotation_quaternion()], [0.16, (flat * Basis(Vector3(0, 0, 1), -2.4)).get_rotation_quaternion()], [0.32, (flat * Basis(Vector3(0, 0, 1), 0.2)).get_rotation_quaternion()], [0.4, flat.get_rotation_quaternion()]])
	for sweep: int in 2:
		var points: Array[Vector3] = []
		for step: int in 18:
			var angle: float = (0.3 if sweep == 0 else 1.0) + step / 17.0 * 2.5 + sweep * PI
			points.append(Packs.chest(cos(angle) * 0.6, sin(angle) * 0.55, 0.36))
		Styles.cord(k, "Sweep%d" % sweep, points, 0.05, m["light"], 0.06 + sweep * 0.11, 0.16, 0.36 + sweep * 0.08, {"energy": 1.5})
	Marks.star(k, m, "Caught", 1.2, Packs.chest(0.05, 0.03, 0.6), 0.32, 7.0)

## Scoundrel's Surprise: the false face comes off with its hair and moustache, goes spinning away, and the cloak drops after it.
static func mask_off(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.0, 1.3, 0.6)
	var on: Vector3 = Packs.chest(0, 0.36, 0.46)
	var mask: Node3D = Bodies.plane(k, "Mask", on)
	var flat: Basis = mask.basis
	var wax: Array = [Color(0.5, 0.3, 0.22), Color(0.88, 0.66, 0.5), Color(1, 0.88, 0.74)]
	var parts: Array = [Bodies.lump(k, "Face", 0.24, Vector3(0.82, 1.05, 0.3), Vector3.ZERO, wax, mask), Bodies.lump(k, "Nose", 0.055, Vector3(0.9, 1.3, 1.2), Vector3(0, -0.02, 0.09), wax, mask, 1.1)]
	for half: int in 2:
		var side: float = half * 2.0 - 1.0
		parts.append(Bodies.lump(k, "Hole%d" % half, 0.045, Vector3(1.15, 0.7, 0.4), Vector3(side * 0.082, 0.055, 0.075), Bodies.BLACK, mask))
		parts.append(Marks.limb(k, "Brow%d" % half, [Vector3(side * 0.03, 0.115, 0.08), Vector3(side * 0.09, 0.15, 0.08), Vector3(side * 0.155, 0.12, 0.06)] as Array[Vector3], 0.022, 0.01, LEATHER, mask))
		parts.append(Marks.limb(k, "Tache%d" % half, [Vector3(side * 0.005, -0.09, 0.1), Vector3(side * 0.09, -0.12, 0.1), Vector3(side * 0.16, -0.09, 0.07), Vector3(side * 0.19, -0.03, 0.05)] as Array[Vector3], 0.036, 0.008, LEATHER, mask))
		parts.append(Marks.limb(k, "Ribbon%d" % half, [Vector3(side * 0.18, 0.05, 0), Vector3(side * 0.3, -0.02, -0.03), Vector3(side * 0.34, -0.2, -0.03), Vector3(side * 0.42, -0.3, -0.02)] as Array[Vector3], 0.02, 0.012, m["solid"], mask))
	Bodies.fades(k, parts, 0.03, 0.92)
	k.curve(mask, "position", [[0, on], [0.24, on], [0.32, on + RIGHT * 0.06 - HIGH * 0.05], [0.5, on - RIGHT * 0.45 + HIGH * 0.42, 0.6], [1.1, on - RIGHT * 1.0 - HIGH * 0.75, 1.5]])
	k.curve(mask, "quaternion", [[0, flat.get_rotation_quaternion()], [0.32, (flat * Basis(Vector3(0, 0, 1), -0.15)).get_rotation_quaternion()], [0.5, (flat * Basis(Vector3(0, 0, 1), 0.9)).get_rotation_quaternion()], [0.8, (flat * Basis(Vector3(0, 0, 1), 2.6)).get_rotation_quaternion()], [1.1, (flat * Basis(Vector3(0, 0, 1), 4.2)).get_rotation_quaternion()]])
	for fold: int in 5:
		var points: Array[Vector3] = []
		for step: int in 16:
			var t: float = step / 15.0
			points.append(Packs.chest(-0.5 + t * 1.15, 0.1 - fold * 0.09 + sin(t * 4.5 + fold * 0.3) * 0.13 + t * 0.16, 0.44 + cos(t * 5.0) * 0.12))
		Styles.cord(k, "Cloak%d" % fold, points, 0.105 - fold * 0.008, m["solid"], 0.28 + fold * 0.02, 0.18, 0.52 + fold * 0.03, {"energy": 0.85})
	Marks.star(k, m, "Tada", 1.6, on, 0.34, 9.0)
	Forms.puffs(k, m, "Powder", 12, 0.34, 0.6, Vector2(0.2, 0.42), {"radius": 0.12, "offset": on, "direction": HIGH, "spread": 80.0, "speed": Vector2(0.6, 1.6), "damping": Vector2(2, 4), "burst": 0.9}, 0.45)

# The otyugh

## Otyugh, Reposition: a tentacle has them round the middle. It pulls tight, heaves them across and drops them, and leaves slime.
static func tentacle_haul(k: Kit, m: Dictionary, _look: Dictionary) -> void:
	Marks.glow(k, m, 1.1, 1.4, 0.5)
	var hold: Node3D = Bodies.plane(k, "Hold", Packs.chest(-0.3, -0.12, 0.12))
	k.curve(hold, "position", [[0, Packs.chest(-0.5, 0.1, 0.12)], [0.1, Packs.chest(0, -0.12, 0.12), 0.6], [0.24, Packs.chest(-0.1, -0.16, 0.12)], [0.42, Packs.chest(0.06, 0.14, 0.12), 0.7], [0.62, Packs.chest(0.24, 0.05, 0.12)], [0.74, Packs.chest(0.2, -0.24, 0.12), 1.8], [0.8, Packs.chest(0.2, -0.17, 0.12)], [1.1, Packs.chest(-0.5, 0.3, 0.12), 1.4]])
	k.curve(hold, "scale", [[0, Vector3(1.35, 1.35, 1.35)], [0.12, Vector3.ONE], [0.22, Vector3(0.86, 0.94, 0.86)], [0.3, Vector3(0.94, 1, 0.94)], [0.74, Vector3(0.94, 1, 0.94)], [0.9, Vector3(1.3, 1.2, 1.3)]])
	var points: Array[Vector3] = []
	for step: int in 16:
		var t: float = step / 15.0
		points.append(Vector3(-1.25, 0.95, -0.1).lerp(Vector3(-0.36, 0.2, 0.02), t) + Vector3(-0.1, 0.38, 0.1) * sin(t * PI))
	for step: int in range(1, 40):
		var t: float = step / 39.0
		var angle: float = PI - t * TAU * 1.45
		points.append(Vector3(cos(angle) * 0.36, 0.2 - t * 0.36, -sin(angle) * -0.3))
	var parts: Array = [Marks.limb(k, "Arm", points, 0.115, 0.06, m["solid"], hold)]
	for hook: int in 5:
		var root: Vector3 = points[-1 - hook * 2]
		var out: Vector3 = Vector3(0.35 - hook * 0.2, -0.7 if hook % 2 else 0.75, 0.55).normalized()
		parts.append(Marks.limb(k, "Hook%d" % hook, [root, root + out * 0.12, root + out * 0.19 + Vector3(0.05, 0, 0)] as Array[Vector3], 0.036, 0.005, Bodies.CREAM, hold))
	Bodies.fades(k, parts, 0.05, 0.9)
	var slime: Dictionary = Shapes.material("filth")
	for drip: int in 4:
		k.emit("Drip%d" % drip, 5, 0.12 + drip * 0.15, 0.6, Vector2(0.07, 0.16), k.motes(0, slime["solid"][1], slime["light"][2], 1.0), {"radius": 0.2, "offset": Packs.chest(-0.15 + drip * 0.12, -0.2, 0.4), "direction": -HIGH, "spread": 25.0, "speed": Vector2(0.2, 0.9), "gravity": Vector3(0, -6, 0), "burst": 0.6, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	Marks.star(k, m, "Squeeze", 0.9, Packs.chest(0.05, -0.05, 0.5), 0.2, 7.0)
	var floor_at: Vector3 = Vector3.UP * 0.12 + RIGHT * 0.1
	Forms.puffs(k, slime, "Drop", 12, 0.74, 0.65, Vector2(0.28, 0.6), {"from": "ring", "radius": 0.3, "offset": floor_at, "spread": 25.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(1.2, 2.6), "damping": Vector2(3, 5), "burst": 0.95}, 0.55)
	Marks.splash_out(k, slime, "Spatter", 14, 0.74, floor_at, Vector3.UP, Vector2(1.6, 3.4), {"spread": 55.0})
