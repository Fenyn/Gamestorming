extends RefCounted
## Shouts that fill the whole board: a dead thing's wail and a troll's roar. Both build on Monsters.roar.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
const SKULL: int = 26
const LEAF: int = 16
const STONE: int = 15
## Screens show about this many metres round a creature. The rings go on past it.
const SEEN: float = 5.0

## The floor blackens in streaks, thin rings tear outward and skulls fly out on trails of pale smoke.
static func wail(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Monsters.roar(k, m, look)
	k.mark("Blight", SEEN * 0.8, Color(0.02, 0.03, 0.05), p[1], 0.9, [[0, 0.0], [0.1, 0.9], [1.5, 0.75], [2.1, 0.0]], [[0, 0.0], [0.08, 1.4], [0.6, 0.0]], {"radial": 1.0, "cover": 0.8, "grain": 1.6})
	for index: int in 9:
		var angle: float = index * TAU / 9.0 + 0.2
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var across: Vector3 = way.cross(Vector3.UP)
		var at: float = 0.03 + (index * 4 % 9) * 0.05
		var points: Array[Vector3] = []
		for step: int in 13:
			var t: float = step / 12.0
			points.append(way * lerpf(0.35, 3.6, t) + across * 0.34 * sin(t * 7.0 + index) + Vector3.UP * (1.25 + 0.35 * sin(t * 4.0 + index * 1.7) + t * 0.5))
		Styles.cord(k, "Trail" + str(index), points, 0.05, m["solid"], at, 0.5, at + 0.5, {"energy": 1.0})
		var side: float = 1.0 if way.dot(Moves.RIGHT) >= 0.0 else -1.0
		var skull: MeshInstance3D = k.add("Skull" + str(index), Styles.quad(Vector2.ONE * 0.62), k.shader("glyph", Forms.glyphs(SKULL, 1, m["solid"], 0.4, {"energy": 1.5, "mirror": side, "camera_pull": 0.4})))
		var path: Array = []
		for step: int in 7:
			path.append([at + step / 6.0 * 0.5, points[step * 2] + Vector3.UP * 0.06])
		k.curve(skull, "position", path)
		k.curve(skull, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.05, Vector3.ONE * 0.7], [at + 0.45, Vector3.ONE * 1.15], [at + 0.62, Styles.HIDDEN]])

## The scream shuts round the body: pale jagged hoops close one after another and hold it stiff.
static func seized(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.0, 1.6, 0.9)
	Feats.spark(k, m, "Hit", 1.7, 1.2, 0.0, 11.0)
	var random: RandomNumberGenerator = Styles.dice(look, 71)
	for index: int in 4:
		var at: float = 0.04 + index * 0.07
		var points: Array[Vector3] = []
		for step: int in 15:
			var angle: float = step * TAU / 14.0
			var out: float = 0.46 if step % 2 == 0 else 0.36
			points.append(Vector3(cos(angle) * out, random.randf_range(-0.05, 0.05), sin(angle) * out))
		points[14] = points[0]
		var hoop: Node3D = Styles.pivot(k, "Hoop" + str(index))
		hoop.position.y = 0.3 + index * 0.36
		hoop.rotation.x = 0.16 if index % 2 == 0 else -0.16
		Styles.cord(k, "Ring" + str(index), points, 0.034, m["solid"], at, 0.1, 1.15 + index * 0.05, {"energy": 1.5}, hoop)
		k.curve(hoop, "scale", [[at, Vector3.ONE * 1.9], [at + 0.12, Vector3.ONE * 0.92, 1.8], [at + 0.18, Vector3.ONE * 1.04], [at + 0.24, Vector3.ONE]])
		# It shivers, and can't get loose.
		var shiver: Array = [[0, Vector3(0, hoop.position.y, 0)]]
		for beat: int in 14:
			shiver.append([0.4 + beat * 0.05, Vector3(0, hoop.position.y, 0) + Moves.RIGHT * (0.035 if (beat + index) % 2 == 0 else -0.035)])
		k.curve(hoop, "position", shiver)
	Forms.puffs(k, m, "Cold", 14, 0.05, 1.1, Vector2(0.4, 0.8), {"from": "ring", "radius": 0.4, "offset": Vector3(0, 0.2, 0), "direction": Vector3.UP, "spread": 14.0, "speed": Vector2(0.4, 1.1), "burst": 0.5}, 0.5)
	var skull: MeshInstance3D = k.add("Skull", Styles.quad(Vector2.ONE * 0.6), k.shader("glyph", Forms.glyphs(SKULL, 1, m["solid"], 0.4, {"energy": 1.6, "camera_pull": 1.0})))
	k.curve(skull, "position", [[0, Vector3(0, 2.0, 0), 0.5], [0.25, Vector3(0, 2.3, 0)], [1.4, Vector3(0, 2.45, 0)]])
	k.curve(skull, "scale", [[0, Vector3.ONE * 1.7, 0.4], [0.14, Vector3.ONE], [1.2, Vector3.ONE], [1.4, Styles.HIDDEN]])

## The roar is felt in the ground: it breaks, stones jump in rings going out, and torn leaves fly.
static func bellow(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Monsters.roar(k, m, look)
	k.mark("Broken", SEEN * 0.7, Color(0.035, 0.03, 0.02), Color(0.7, 1.0, 0.35), 0.9, [[0, 0.0], [0.05, 1.0], [1.5, 0.9], [2.1, 0.0]], [[0, 0.0], [0.05, 1.5], [0.7, 0.0]], {"radial": 0.8, "cover": 0.85, "grain": 0.8})
	var stone: Array = Shapes.material("earth")["solid"]
	for ring: int in 3:
		var out: float = 1.1 + ring * 1.35
		k.emit("Stones" + str(ring), 14 + ring * 8, 0.05 + ring * 0.13, 0.6, Vector2(0.16, 0.36), k.shader("glyph", Forms.glyphs(STONE, 1, stone)), {"from": "ring", "radius": out, "inner": out - 0.3, "offset": Vector3(0, 0.05, 0), "spread": 16.0, "speed": Vector2(2.2, 4.2), "gravity": Vector3(0, -13, 0), "turn": 300.0, "scale": [[0, 1.0], [0.88, 1.0], [1, 0.0]]})
		Forms.puffs(k, Shapes.material("sand"), "Dust" + str(ring), 18 + ring * 8, 0.05 + ring * 0.13, 0.8, Vector2(0.5, 1.0), {"from": "ring", "radius": out, "inner": out - 0.3, "offset": Vector3(0, 0.15, 0), "spread": 20.0, "speed": Vector2(0.3, 0.9), "radial": Vector2(1.0, 2.2), "burst": 0.8}, 0.55)
	k.emit("Leaves", 44, 0.03, 1.1, Vector2(0.24, 0.42), k.shader("glyph", Forms.glyphs(LEAF, 4, [Color(0.08, 0.16, 0.05), Color(0.3, 0.5, 0.14), Color(0.72, 0.86, 0.34)], 1.0, {"flip": 0.7})), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 1.1, 0), "spread": 24.0, "speed": Vector2(0.4, 1.4), "radial": Vector2(4.0, 8.0), "damping": Vector2(2, 4), "gravity": Vector3(0, -1.6, 0), "turn": 320.0, "burst": 0.4, "scale": [[0, 0.5], [0.15, 1.0], [0.85, 0.9], [1, 0.0]]})
