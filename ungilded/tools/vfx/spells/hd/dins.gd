extends RefCounted
## Cries, songs, moans and threats of the bigger monsters, and what those who hear them show. Same contract as shouts.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Feats = preload("res://tools/vfx/spells/hd/feats.gd")
const Moves = preload("res://tools/vfx/spells/hd/moves.gd")
const Monsters = preload("res://tools/vfx/spells/hd/monsters.gd")
const Breaths = preload("res://tools/vfx/spells/hd/breaths.gd")
const HAND: int = 34
const NOTE: int = 45
const WAIL: int = 39

## A shriek climbs through its tones down the cone: tight wave fronts, each closer to the last, with straight cracks between.
static func pierce(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var run: float = half * 2.0
	var mouth: Vector3 = Vector3(0, 1.25, -half + 0.3)
	k.pool("FloorLight", half * 1.2, p[1], p[1], 0.9, [[0, 0.0], [0.08, 1.2], [0.6, 0.6], [1.2, 0.0]])
	k.light("Glow", p[1], half * 2.2, Vector3(0, 1.2, 0), [[0, 0.0], [0.06, 2.6], [0.5, 1.2], [1.0, 0.0]])
	for index: int in 9:
		var at: float = [0.0, 0.13, 0.24, 0.33, 0.4, 0.46, 0.51, 0.55, 0.58][index]
		var arc: MeshInstance3D = k.band("Tone" + str(index), 1.0, 0.085 - index * 0.006, p[1], p[2], 1.7, {"taper": 0.55, "breakup": 0.25, "along_scale": 6.0, "cover": 0.8, "hard": 0.75, "edge": 0.4}, PI * 0.44)
		arc.rotation.y = -PI * 0.28
		k.curve(arc, "position", [[at, mouth], [at + 0.36, Vector3(0, 0.1 + (index % 3) * 0.42, -half)]])
		k.curve(arc, "scale", [[at, Vector3.ONE * 0.25, 0.8], [at + 0.36, Vector3.ONE * run]])
		k.param(arc, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.2], [at + 0.26, 0.9], [at + 0.37, 0.0]])
		if index % 2 == 0:
			Feats.spark(k, m, "Burst" + str(index), 1.7 - index * 0.08, 0.0, at, 13.0)
			(k.root.get_node("Burst" + str(index)) as Node3D).position = mouth
	var random: RandomNumberGenerator = Styles.dice(look, 91)
	for index: int in 10:
		var across: float = (index - 4.5) / 4.7
		var at: float = 0.05 + (index * 3 % 10) * 0.055
		var from: Vector3 = mouth.lerp(Breaths.inside(half, 0.35, across) + Vector3.UP, 0.5)
		Styles.cord(k, "Crack" + str(index), Styles.jagged(from, Breaths.inside(half, random.randf_range(0.7, 0.98), across) + Vector3.UP * random.randf_range(0.3, 1.3), 10, 0.16, random), 0.024, p, at, 0.09, at + 0.13, {"energy": 1.8})
	k.emit("Rush", 40, 0.0, 0.4, Vector2(0.4, 1.0), k.motes(3, p[1], p[2], 1.9), {"radius": 0.1, "offset": mouth, "direction": Vector3(0, -0.03, 1), "spread": 25.0, "speed": Vector2(1.6, 2.8) * run, "stretch": 13.0, "spin": false, "burst": 0.1})
	Forms.puffs(k, m, "Haze", 24, 0.05, 0.8, Vector2(0.6, 1.2), {"radius": 0.2, "offset": mouth, "direction": Vector3(0, -0.05, 1), "spread": 24.0, "speed": Vector2(0.7, 1.5) * run, "burst": 0.3}, 0.35)

## A wall of pale hands goes out from the body on every side and shoves.
static func expel(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area, 1.6, 1.2)
	Feats.spark(k, m, "Burst", 2.8, 1.1, 0.04, 11.0)
	for index: int in 3:
		var at: float = 0.05 + index * 0.13
		Moves.ring(k, m, "Push" + str(index), 0.08 + index * 0.02, at, 0.5, area * (1.0 - index * 0.12), 0.5, 0.2 - index * 0.05)
	for wave: int in 2:
		for index: int in 8:
			var angle: float = (index + wave * 0.5) * TAU / 8.0
			var way: Vector3 = Vector3(sin(angle), 0, cos(angle))
			var at: float = 0.05 + wave * 0.2 + (index % 3) * 0.015
			var far: float = area * (0.94 - wave * 0.24)
			var high: float = 0.65 + ((index + wave) % 2) * 0.35
			var side: float = 1.0 if way.dot(Moves.RIGHT) >= 0.0 else -1.0
			var hand: MeshInstance3D = k.add("Hand%d_%d" % [wave, index], Styles.quad(Vector2.ONE * (0.8 - wave * 0.12)), k.shader("glyph", Forms.glyphs(HAND, 1, [Color(0.1, 0.24, 0.32), p[0], p[1]], 1.0, {"energy": 1.0, "mirror": side, "camera_pull": 0.2})))
			k.curve(hand, "position", [[at, way * 0.4 + Vector3.UP * 1.0, 0.55], [at + 0.42, way * far + Vector3.UP * high]])
			k.curve(hand, "scale", [[0, Styles.HIDDEN], [at, Vector3.ONE * 0.4], [at + 0.2, Vector3.ONE * 1.1], [at + 0.42, Vector3.ONE]])
			k.param(hand, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 0.8], [at + 0.4, 0.7], [at + 0.6, 0.0]])
			# Each hand has an arm of light behind it.
			for strand: int in 2:
				var arm: Array[Vector3] = []
				for step: int in 13:
					var t: float = step / 12.0
					arm.append((way * 0.4 + Vector3.UP).lerp(way * (far - 0.25) + Vector3.UP * (high - 0.2), t) + way.cross(Vector3.UP) * 0.1 * sin(t * 7.0 + strand * PI))
				Styles.cord(k, "Arm%d_%d_%d" % [wave, index, strand], arm, 0.04, [p[0], p[1], p[2]], at, 0.42, at + 0.3, {"energy": 1.0})
	k.emit("Rush", 60, 0.04, 0.5, Vector2(0.5, 1.3), k.motes(3, p[1], p[2], 2.0), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.8, 0), "height": 0.8, "direction": Vector3.UP, "spread": 5.0, "speed": Vector2(0.05, 0.3), "radial": Vector2(6.0, 10.0), "stretch": 9.0, "spin": false, "burst": 0.4})
	Forms.puffs(k, m, "Veil", 34, 0.05, 0.9, Vector2(0.6, 1.2), {"from": "ring", "radius": 0.6, "offset": Vector3(0, 0.5, 0), "height": 0.6, "spread": 14.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(3.5, 6.5), "radial_curve": [[0, 1.0], [0.5, 0.4], [1, 0.05]], "burst": 0.6}, 0.4)

## The soul is pushed half out of the body. Threads hold it, and it snaps back.
static func unmoored(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.0, 1.4, 1.0)
	Feats.spark(k, m, "Hit", 1.7, 1.1, 0.0, 9.0)
	var soul: Node3D = Styles.pivot(k, "Soul")
	var out: Vector3 = -Moves.RIGHT * 0.75 + Vector3.UP * 0.75
	k.curve(soul, "position", [[0, Vector3(0, 1.0, 0), 0.4], [0.24, Vector3(0, 1.0, 0) + out], [0.4, Vector3(0, 1.0, 0) + out * 0.92], [0.56, Vector3(0, 1.0, 0) + out * 1.06], [0.74, Vector3(0, 1.0, 0) + out, 3.0], [0.92, Vector3(0, 1.0, 0)]])
	k.curve(soul, "scale", [[0, Vector3(0.5, 0.5, 1)], [0.24, Vector3(1.1, 1.1, 1)], [0.74, Vector3.ONE], [0.92, Vector3(0.45, 0.6, 1)]])
	var face: MeshInstance3D = k.add("Face", Styles.quad(Vector2.ONE * 0.64), k.shader("glyph", Forms.glyphs(WAIL, 1, [Color(0.08, 0.2, 0.28), p[1], p[2]], 1.0, {"energy": 1.1, "camera_pull": 0.8})), soul)
	k.param(face, "amount", [[0, 0.0], [0.05, 1.0], [0.8, 0.95], [0.94, 0.0]])
	k.halo("Shade", 0.8, 0.0, p[1], p[2], 0.9, [[0, 0.0], [0.08, 1.1], [0.8, 0.9], [0.94, 0.0]], 2.0, 0.3, 0.4, soul)
	for index: int in 6:
		var across: float = (index - 2.5) * 0.17
		var points: Array[Vector3] = []
		for step: int in 13:
			var t: float = step / 12.0
			points.append(Vector3(0, 0.45 + index * 0.17, 0) + (out + Vector3.UP * (0.5 - index * 0.17)) * t + Vector3(0.7, 0, 0.7) * (across * sin(t * PI) + 0.35) + Vector3.UP * 0.07 * sin(t * 13.0 + index))
		Styles.cord(k, "Thread" + str(index), points, 0.075, [p[0], p[1], p[2]], 0.04 + index * 0.015, 0.14, 0.72, {"energy": 0.95})
	Feats.spark(k, m, "Snap", 1.4, 1.1, 0.92, 11.0)
	k.emit("Wisps", 18, 0.1, 0.9, Vector2(0.3, 0.7), k.motes(3, p[1], p[2], 1.7), {"radius": 0.35, "offset": Vector3(0, 1.0, 0), "direction": out, "spread": 24.0, "speed": Vector2(0.8, 2.0), "stretch": 6.0, "spin": false, "turbulence": 1.2, "burst": 0.3})

## A song that will not stay on its note: ribbons of it swing out in widening loops, up and down as they go.
static func warble(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, minf(area, 3.4), 1.8, 1.0)
	var tints: Array = [m["solid"], Shapes.material("mind")["solid"], Shapes.material("sound")["solid"]]
	for index: int in 3:
		var turn: Node3D = Styles.pivot(k, "Turn" + str(index))
		k.curve(turn, "rotation", [[0, Vector3(0, index * TAU / 3.0, 0), 0.8], [1.9, Vector3(0, index * TAU / 3.0 + 2.6, 0)]])
		for strand: int in 2:
			var points: Array[Vector3] = []
			for step: int in 49:
				var t: float = step / 48.0
				var out: float = 0.35 + t * minf(area, 4.4) * 0.85
				points.append(Vector3(cos(t * 5.4), 0, sin(t * 5.4)) * out + Vector3.UP * (1.15 + strand * 0.16 + 0.34 * sin(t * 26.0) * (0.35 + t)))
			Styles.cord(k, "Tune%d%d" % [index, strand], points, 0.055 - strand * 0.022, tints[index], index * 0.07 + strand * 0.03, 0.8, 0.95 + index * 0.08, {"energy": 1.45}, turn)
	for index: int in 5:
		var at: float = index * 0.16
		Moves.ring(k, m, "Trill" + str(index), 0.08, at, 0.4, minf(area, 4.8) * (0.7 + (index % 2) * 0.28), 0.55, 0.07)
		Feats.spark(k, m, "Note" + str(index), 1.3 - (index % 2) * 0.3, 1.35, at, 7.0, Vector2((index % 3 - 1) * 0.16, (index % 2) * 0.12))
	for index: int in 9:
		var angle: float = index * 2.39996
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var at: float = 0.05 + index * 0.075
		var note: MeshInstance3D = k.add("Quaver" + str(index), Styles.quad(Vector2.ONE * (0.42 + (index % 3) * 0.1)), k.shader("glyph", Forms.glyphs(NOTE, 1, tints[index % 3], 1.0, {"energy": 1.35, "camera_pull": 0.3})))
		var keys: Array = [[at, Vector3(0, 1.3, 0)]]
		for beat: int in 6:
			var t: float = (beat + 1) / 6.0
			keys.append([at + t * 0.75, way * (0.4 + t * 2.8) + Vector3.UP * (1.45 + (0.28 if beat % 2 == 0 else -0.28))])
		k.curve(note, "position", keys)
		k.curve(note, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.08, Vector3.ONE], [at + 0.62, Vector3.ONE], [at + 0.78, Styles.HIDDEN]])

## Too low to hear: the light goes down, slow broad swells pass under the floor, and small stones tremble on it.
static func undertone(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	k.mark("Dim", minf(area, 4.4), Color(0.02, 0.02, 0.05), p[1], 0.6, [[0, 0.0], [0.3, 0.75], [1.2, 0.7], [1.85, 0.0]], [[0, 0.0], [1.9, 0.0]], {"radial": 0.2, "cover": 0.75, "grain": 0.3})
	k.light("Glow", p[1], minf(area, 4.4) * 1.6, Vector3(0, 0.8, 0), [[0, 0.0], [0.3, 1.0], [1.2, 0.8], [1.8, 0.0]])
	for index: int in 5:
		var at: float = index * 0.23
		var time: float = 0.85
		var swell: MeshInstance3D = k.band("Swell" + str(index), 1.0, 0.24, p[1], p[2], 0.75, {"hard": 0.15, "breakup": 0.12, "along_scale": 2.0, "cover": 0.75})
		swell.position.y = 0.06 + index * 0.005
		k.curve(swell, "scale", [[at, Vector3(0.4, 1, 0.4)], [at + time, Vector3(area * 0.95, 1, area * 0.95)]])
		k.param(swell, "amount", [[0, 0.0], [at, 0.0], [at + 0.16, 0.9], [at + time * 0.6, 0.7], [at + time, 0.0]])
		var air: MeshInstance3D = k.band("Air" + str(index), 1.0, 0.05, p[1], p[2], 0.8, {"hard": 0.4, "breakup": 0.1, "cover": 0.5})
		k.curve(air, "position", [[at, Vector3(0, 1.0, 0)], [at + time, Vector3(0, 0.55, 0)]])
		k.curve(air, "scale", [[at, Vector3(0.25, 1, 0.25)], [at + time, Vector3(area * 0.6, 1, area * 0.6)]])
		k.param(air, "amount", [[0, 0.0], [at, 0.0], [at + 0.16, 0.8], [at + time, 0.0]])
		k.emit("Tremble" + str(index), 16, at + 0.05, 0.32, Vector2(0.08, 0.2), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 0.8 + index * 0.8, "inner": 0.4 + index * 0.6, "spread": 10.0, "speed": Vector2(0.7, 1.4), "gravity": Vector3(0, -9, 0), "turn": 200.0, "burst": 0.3, "scale": [[0, 1.0], [0.9, 1.0], [1, 0.0]]})
	k.emit("Dust", 40, 0.1, 1.3, Vector2(0.04, 0.1), k.motes(0, p[1], p[2], 1.1), {"from": "ring", "radius": minf(area, 4.0), "offset": Vector3(0, 0.05, 0), "direction": Vector3.UP, "spread": 5.0, "speed": Vector2(0.2, 0.6), "burst": 0.1})

## Faces are screamed out of the body, drawn long, and circle at the edge of the sound.
static func lament(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look["area"]
	Shapes.floor_light(k, m, area * 1.15, 1.7, 1.1)
	k.mark("Blight", area * 1.05, Color(0.03, 0.0, 0.04), p[1], 0.9, [[0, 0.0], [0.1, 0.85], [1.4, 0.7], [1.9, 0.0]], [[0, 0.0], [0.08, 1.4], [0.7, 0.0]], {"radial": 1.0, "cover": 0.75, "grain": 1.4})
	Feats.spark(k, m, "Mouth", 2.6, 1.3, 0.0, 13.0)
	for index: int in 5:
		Moves.ring(k, m, "Scream" + str(index), 0.08 + index * 0.3, index * 0.1, 0.35, area * (1.0 - index * 0.1), 0.42, 0.09)
	for index: int in 8:
		var angle: float = index * TAU / 8.0
		var at: float = 0.03 + (index * 3 % 8) * 0.04
		var points: Array[Vector3] = []
		for step: int in 19:
			var t: float = step / 18.0
			points.append(Vector3(cos(angle + t * 1.5), 0, sin(angle + t * 1.5)) * lerpf(0.3, area * 0.95, sqrt(t)) + Vector3.UP * (1.3 - t * 0.35 + 0.2 * sin(t * 8.0 + index)))
		Styles.cord(k, "Trail" + str(index), points, 0.05, m["solid"], at, 0.55, at + 0.62, {"energy": 1.1})
		var heading: Vector3 = Vector3(-sin(angle + 1.2), 0, cos(angle + 1.2))
		var face: MeshInstance3D = k.add("Face" + str(index), Styles.quad(Vector2.ONE * 0.72), k.shader("glyph", Forms.glyphs(WAIL, 1, m["solid"], 1.0, {"energy": 1.45, "mirror": 1.0 if heading.dot(Moves.RIGHT) >= 0.0 else -1.0, "camera_pull": 0.4})))
		var path: Array = []
		for step: int in 7:
			path.append([at + step / 6.0 * 0.58, points[step * 3] + Vector3.UP * 0.05])
		k.curve(face, "position", path)
		# The jaw drops: it is drawn long as it flies.
		k.curve(face, "scale", [[0, Styles.HIDDEN], [at, Styles.HIDDEN], [at + 0.06, Vector3(0.7, 0.8, 1)], [at + 0.4, Vector3(0.95, 1.55, 1)], [at + 0.6, Vector3(0.85, 1.75, 1)], [at + 0.8, Styles.HIDDEN]])
	Forms.puffs(k, m, "Murk", 34, 0.05, 1.1, Vector2(0.5, 1.1), {"from": "ring", "radius": area * 0.7, "inner": 0.4, "offset": Vector3(0, 0.3, 0), "spread": 18.0, "speed": Vector2(0.2, 0.9), "burst": 0.5}, 0.5)

## A second frill, wider than its own, stands up behind the whole body, shakes, and folds.
static func frill(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	Shapes.floor_light(k, m, area * 1.1, 1.5, 1.1)
	var stand: Node3D = Styles.pivot(k, "Stand")
	stand.rotation.y = PI * 0.25
	stand.position = Vector3(-0.16, 0.1, -0.16)
	var shake: Array = [[0, Vector3.ONE * 0.2], [0.05, Vector3.ONE * 0.2, 0.35], [0.17, Vector3.ONE * 1.18], [0.25, Vector3.ONE * 0.95]]
	for beat: int in 6:
		shake.append([0.36 + beat * 0.08, Vector3.ONE * (1.07 if beat % 2 == 0 else 0.97)])
	shake.append_array([[1.05, Vector3.ONE, 1.8], [1.3, Vector3(0.35, 0.5, 1)]])
	k.curve(stand, "scale", shake)
	var bands: Array = [m["solid"], [Color(0.5, 0.2, 0.12), Color(0.93, 0.66, 0.42), Color(1.0, 0.88, 0.66)], [Color(0.24, 0.04, 0.05), Color(0.6, 0.14, 0.13), Color(0.86, 0.34, 0.24)]]
	for layer: int in 2:
		var count: int = [15, 13][layer]
		for index: int in count:
			var angle: float = (float(index) / (count - 1) - 0.5) * PI * 1.0
			var rib: Node3D = Node3D.new()
			rib.name = "Rib%d_%d" % [layer, index]
			stand.add_child(rib)
			rib.position.z = layer * 0.05
			k.curve(rib, "rotation", [[0, Vector3(0, 0, angle * 0.15)], [0.05, Vector3(0, 0, angle * 0.15), 0.4], [0.18, Vector3(0, 0, angle * 1.06)], [0.26, Vector3(0, 0, angle)], [1.05, Vector3(0, 0, angle), 1.6], [1.3, Vector3(0, 0, angle * 0.2)]])
			var leaf: MeshInstance3D = k.add("Leaf", Styles.blade([1.12, 0.74][layer], [0.3, 0.22][layer], 0.12, 0.72), k.shader("petal", Shapes.colours(bands[(index % 2) if layer == 0 else 2]).merged({"shift": index * 0.17, "energy": 1.0})), rib)
			k.param(leaf, "dissolve", [[0, 0.0], [1.1, 0.0], [1.35, 1.05]])
	Feats.spark(k, m, "Snap", 2.0, 0.8, 0.1, 13.0)
	for index: int in 3:
		Moves.ring(k, m, "Hiss" + str(index), 0.08 + index * 0.3, 0.12 + index * 0.13, 0.5, area * 1.02, 0.36, 0.1)
	for index: int in 10:
		var angle: float = index * TAU / 10.0
		var way: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var at: float = 0.14 + (index % 3) * 0.12
		Styles.cord(k, "Spit" + str(index), Styles.jagged(way * 0.5 + Vector3.UP * 1.2, way * area + Vector3.UP * 0.8, 6, 0.1, Styles.dice(look, 95 + index)), 0.022, m["light"], at, 0.08, at + 0.12, {"energy": 1.6})

## Three notes, short and dry. Each one jerks the listener like a string.
static func staccato(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.1, 1.3, 1.1)
	for index: int in 3:
		var at: float = 0.04 + index * 0.19
		var side: float = [-1.0, 1.0, 0.0][index]
		var note: MeshInstance3D = k.add("Note" + str(index), Styles.quad(Vector2.ONE * 0.72), k.shader("glyph", Forms.glyphs(NOTE, 1, m["solid"], 1.0, {"energy": 1.5, "camera_pull": 0.9})))
		var to: Vector3 = Vector3(0, 1.1, 0) + Moves.RIGHT * side * 0.3
		k.curve(note, "position", [[at, to + Moves.RIGHT * side * 0.9 + Vector3.UP * 1.3, 2.0], [at + 0.09, to]])
		k.curve(note, "scale", [[0, Styles.HIDDEN], [at, Vector3(0.8, 1.3, 1)], [at + 0.09, Vector3(0.8, 1.3, 1)], [at + 0.13, Vector3(1.5, 0.6, 1)], [at + 0.22, Styles.HIDDEN]])
		Feats.spark(k, m, "Hit" + str(index), 1.3 + index * 0.35, 1.1, at + 0.09, 7.0, Vector2(side * 0.3, 0))
		Moves.ring(k, m, "Beat" + str(index), 0.08, at + 0.09, 0.3, 1.0 + index * 0.25, 0.28, 0.12)
	# Strings on the hands and the head go taut at each note.
	for index: int in 3:
		var across: float = (index - 1) * 0.5
		var hold: Vector3 = Moves.RIGHT * across + Vector3.UP * (1.65 if index == 1 else 0.95)
		var points: Array[Vector3] = []
		for step: int in 13:
			var t: float = step / 12.0
			points.append(hold.lerp(Moves.RIGHT * across * 1.5 + Vector3.UP * 3.3, t) + Vector3(0.5, 0, 0.5) * 0.6)
		var string: MeshInstance3D = Styles.cord(k, "String" + str(index), points, 0.02, p, 0.0, 0.1, 1.0, {"energy": 1.6})
		var pulls: Array = [[0, Vector3.ZERO]]
		for beat: int in 3:
			var at: float = 0.13 + beat * 0.19
			pulls.append_array([[at - 0.02, Vector3.ZERO], [at + 0.03, Vector3.UP * (0.22 if (beat + index) % 2 == 0 else 0.1)], [at + 0.12, Vector3.ZERO]])
		k.curve(string, "position", pulls)

## The butt of the spear rattles on the floor, quicker and quicker.
static func rattle(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	Shapes.floor_light(k, m, minf(area, 2.8), 1.5, 1.0)
	var bone: Dictionary = Shapes.material("bone")
	var beats: Array[float] = [0.02, 0.16, 0.28, 0.38, 0.46, 0.53, 0.59, 0.65, 0.71]
	for index: int in beats.size():
		var at: float = beats[index]
		var side: float = -1.0 if index % 2 == 0 else 1.0
		if index % 2 == 0:
			Moves.ring(k, m, "Knock" + str(index), 0.08, at, 0.4, minf(area, 5.4) * (0.62 + index * 0.05), 0.5, 0.09)
			k.emit("Hop" + str(index), 9, at, 0.45, Vector2(0.1, 0.24), k.shader("glyph", Forms.glyphs(15, 1, Shapes.material("earth")["solid"])), {"from": "ring", "radius": 0.9 + index * 0.22, "inner": 0.5, "spread": 14.0, "speed": Vector2(1.6, 3.0), "gravity": Vector3(0, -13, 0), "turn": 300.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]})
		Feats.spark(k, bone, "Clack" + str(index), 0.95, 0.25 + (index % 3) * 0.12, at, 7.0, Vector2(side * 0.42, 0))
		# Short crooked strokes either side, like the lines drawn beside something that shakes.
		for line: int in 2:
			Styles.cord(k, "Shake%d%d" % [index, line], Styles.jagged(Moves.RIGHT * side * (0.6 + line * 0.24) + Vector3.UP * (0.5 + line * 0.3), Moves.RIGHT * side * (0.72 + line * 0.3) + Vector3.UP * (1.35 + line * 0.25), 5, 0.13, Styles.dice(look, index * 7 + line)), 0.03, m["solid"], at, 0.05, at + 0.07, {"energy": 1.5})
