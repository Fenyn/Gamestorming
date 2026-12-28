extends "res://tools/art/outer/build_life.gd"
## Builds the things to look at that stand in the outside maps' empty stretches (life_meadow_*, life_bee_tree, life_cairn,
## life_tower_*), and the den's clawed trunk.
##   Godot --headless --path . -s tools/art/outer/build_looks.gd

const LOOK_ROWS := {
	# Wild flowers: olive stems; poppy red and daisy white, then cornflower blue and buttercup gold.
	"life_meadow_red": {4: "26402a 305034 3b623e 4a7648 5b8a52 70a05e 8ab670 a8ca8a", 5: "4a1418 6a1c20 8c2628 ac3430 c4483c d66450 e48a70 f0b498", 6: "7a7466 a09a88 c0baa6 d8d2be e8e4d4 f2efe4 faf8f0 fffef8", 8: "5a3c14 7a5418 9c6e1c bc8a24 d4a434 e6bc4c f2d272 fae6a0"},
	"life_meadow_blue": {4: "26402a 305034 3b623e 4a7648 5b8a52 70a05e 8ab670 a8ca8a", 5: "24244e 32326a 424488 565ca6 6e78c0 8a96d4 a8b4e4 c8d2f2", 6: "6a4c10 8c6614 ae821c cc9e28 e0b63c eecb5c f6de88 fcefb8", 8: "2a1e3a 3c2a50 503a68 664c80 7e6298 987eb0 b29cc6 cebcdc"},
	# A dead trunk with a bees' nest: silver bark, brown where it broke (petal_a row), old wax (petal_b row).
	"life_bees": {2: "17141a 3a3432 4e4743 645b53 7a7066 908678 a69c8c bcb3a3", 7: "1c3322 24402a 2d4e31 375d38 436c40 507a48 5f8852 70965e", 5: "2a1c16 3a281e 4c3527 604432 74543e 88664c 9c7a5e b09074", 6: "4a2c10 6a4016 8a561c a87024 c08a34 d2a24c e0ba6c ecd294"},
}


func _initialize() -> void:
	for name: String in LOOK_ROWS:
		dress(name, LOOK_ROWS[name])
	look = "life_meadow_red"
	keep("meadow_a", meadow.bind(["poppy", "daisy", "daisy", "poppy", "daisy"], 26, 0.8, 801))
	keep("meadow_b", meadow.bind(["daisy", "poppy", "daisy"], 17, 0.6, 802))
	look = "life_meadow_blue"
	keep("meadow_c", meadow.bind(["corn", "cup", "spire", "cup", "corn"], 26, 0.8, 803))
	keep("meadow_d", meadow.bind(["cup", "corn", "cup"], 18, 0.6, 804))
	look = "life_bees"
	keep("bee_tree", bee_tree.bind(810))
	keep("bee_hole", bee_hole)
	look = "summer"
	keep("cairn", cairn.bind(820))
	look = "outer"
	keep("crypt_door", crypt_door)
	keep("tower_foot", tower_foot.bind(830))
	keep("tower_stair", tower_stair.bind(831))
	keep("tower_blocks", tower_blocks.bind(832))
	look = "life_farm"
	keep("hearth_mouth", hearth_mouth)
	look = "life_den"
	keep("den_snag", den_snag.bind(704))
	quit()


# ---------------------------------------------------------------- flowers

func meadow(kinds: Array, count: int, spread: float, seed: int) -> void:
	rnd.seed = seed
	for i in count:
		var a := i * 2.39996 + rnd.randf_range(-0.4, 0.4)
		var foot := ring(a) * spread * sqrt((i + 0.5) / count) * rnd.randf_range(0.85, 1.1) + Vector3.DOWN * 0.03
		var kind: String = kinds[i % kinds.size()]
		var high: float = {"poppy": 0.44, "daisy": 0.36, "corn": 0.42, "cup": 0.26, "spire": 0.4}[kind] * rnd.randf_range(0.75, 1.15)
		var tilt := (Vector3.UP + ring(rnd.randf() * TAU) * rnd.randf_range(0.05, 0.45)).normalized()
		var head := foot + Vector3(tilt.x * 0.16, high, tilt.z * 0.16)
		tube([[foot, 0.011], [foot.lerp(head, 0.55) + ring(a) * 0.02, 0.01], [head, 0.008]], 3, "stem")
		for k in 2:
			blade(foot, a + 1.2 + k * 2.6, high * rnd.randf_range(0.4, 0.72), high * 0.28, 0.045)
		match kind:
			"poppy": petals(head, tilt, 5, 0.105, 0.105, 0.055, "petal_a", "heart", 0.022)
			"daisy": petals(head, tilt, 8, 0.092, 0.04, 0.012, "petal_b", "heart", 0.028)
			"corn": petals(head, tilt, 7, 0.085, 0.055, 0.045, "petal_a", "heart", 0.026)
			"cup": petals(head, tilt, 5, 0.062, 0.062, 0.03, "petal_b", "petal_b", 0.018)
			"spire":
				for k in 6:
					var at := head + Vector3.UP * (k * 0.05 - 0.02)
					petals(at, (Vector3.UP + ring(k * 2.4) * 0.5).normalized(), 4, 0.062 - 0.007 * k, 0.05 - 0.005 * k, -0.012, "heart", "petal_a", 0.012)


## One flower head: petals that reach out and lift by `cup`, round a raised middle.
func petals(at: Vector3, up: Vector3, count: int, reach: float, wide: float, cup: float, kind: String, middle: String, eye: float) -> void:
	var side := up.cross(Vector3.RIGHT).normalized().rotated(up, rnd.randf() * TAU)
	for k in count:
		var d := side.rotated(up, TAU * k / count)
		var w := d.cross(up) * wide * 0.5
		var out := at + d * reach + up * cup
		var mid := at + d * reach * 0.6 + up * cup * 0.45
		var dim := 0.18 * (k % 2)
		tri([at, mid - w, out], [up, up, up + d * 0.4], kind, [Vector2(4, 8), Vector2(0, 4), Vector2(4, 0)], [0.35, dim, dim])
		tri([at, out, mid + w], [up, up + d * 0.4, up], kind, [Vector2(4, 8), Vector2(4, 0), Vector2(8, 4)], [0.35, dim, dim])
	for k in 4:
		tri([at + up * (eye * 0.7 + 0.012), at + side.rotated(up, TAU * k / 4) * eye + up * 0.01, at + side.rotated(up, TAU * (k + 1) / 4) * eye + up * 0.01], [up, up, up], middle, [Vector2(4, 4), Vector2(1, 4), Vector2(4, 1)], [0.25, 0.25, 0.25])


# ---------------------------------------------------------------- the bee tree

## A hollow trunk 2.7 m high with a tall dark hole to the south, a swollen lip round it and old wax inside its lower edge.
func bee_tree(seed: int) -> void:
	rnd.seed = seed
	var sides := 12
	var high := [-0.2, 0.18, 0.6, 1.02, 1.5, 1.95, 2.45]
	var wide := [0.74, 0.5, 0.43, 0.45, 0.47, 0.42, 0.36]
	var top := [0.0, 0.3, 0.1, -0.12, -0.22, -0.05, 0.2, 0.5, 0.72, 0.42, 0.55, 0.2]
	var rings := []
	for r in high.size():
		var line := []
		for s in sides:
			var a := TAU * s / sides
			var out: float = wide[r] * (1.0 + 0.08 * sin(a * 3.0 + 1.0) + (0.12 * sin(a * 6.0) if r == 0 else 0.0))
			line.append(ring(a) * out + Vector3(0.035 * high[r], high[r] + (top[s] if r == high.size() - 1 else 0.0), 0))
		rings.append(line)
	for r in high.size() - 1:
		for s in sides:
			var t := (s + 1) % sides
			var region := "moss" if s in [8, 9, 10] and r < 3 else "bark"
			var dim := 0.08 + 0.12 * (s % 2)
			facet(rings[r][s], rings[r][t], rings[r + 1][t], region, Vector3(0, high[r] + 0.2, 0), dim)
			facet(rings[r][s], rings[r + 1][t], rings[r + 1][s], region, Vector3(0, high[r] + 0.2, 0), dim)
	for s in sides:
		var foot: Vector3 = Vector3(0.08, 2.32, 0)
		facet(rings[-1][s] * Vector3(0.97, 1, 0.97), rings[-1][(s + 1) % sides] * Vector3(0.97, 1, 0.97), foot, "petal_a", foot + Vector3.UP * 3.0, 0.1)
	# Roots, and two broken limbs.
	for i in 6:
		var a := TAU * i / 6 + 0.25
		limb([Vector3.UP * 0.24 + ring(a) * 0.36, ring(a) * 0.82 + Vector3.UP * 0.02, ring(a + 0.25) * 1.15 + Vector3.DOWN * 0.12], 0.15, 0.045, 5, 0.12)
	limb([Vector3(0.3, 1.85, 0.02), Vector3(0.72, 2.12, 0.08), Vector3(1.0, 2.52, 0.04), Vector3(1.12, 2.86, 0.12)], 0.13, 0.035, 6, 0.08)
	limb([Vector3(0.76, 2.16, 0.08), Vector3(1.15, 2.26, 0.26)], 0.055, 0.02, 4, 0.1)
	limb([Vector3(-0.3, 1.7, 0.02), Vector3(-0.68, 1.92, 0.12), Vector3(-0.84, 2.22, 0.1)], 0.11, 0.05, 6, 0.08)
	for i in 4:
		fungus(Vector3(-0.38 + 0.03 * i, 0.4 + 0.16 * i, 0.24 - 0.02 * i), 0.12 - 0.014 * i)


# ---------------------------------------------------------------- the cairn

## Flat field stones, laid in rounds, in a heap 1.2 m wide that narrows to one stone at a boy's waist. A few have rolled off.
func cairn(seed: int) -> void:
	rnd.seed = seed
	var high := 0.0
	for level in [[0.5, 11], [0.44, 10], [0.37, 8], [0.29, 7], [0.21, 5], [0.13, 4], [0.05, 2], [0.0, 1]]:
		var thick := rnd.randf_range(0.115, 0.135)
		if level[0] > 0.2:
			cobble(Vector3.UP * (high + thick * 0.45), Vector3(level[0] * 1.5, thick, level[0] * 1.5), Basis.IDENTITY, 0.4)
		for i in level[1]:
			var a: float = TAU * (i + 0.5 * rnd.randf()) / level[1] + high * 13.0
			var size := Vector3(rnd.randf_range(0.27, 0.36), thick * rnd.randf_range(0.95, 1.2), rnd.randf_range(0.21, 0.28))
			var turn := Basis(ring(a + PI / 2), rnd.randf_range(-0.03, 0.1)) * Basis(Vector3.UP, -a + PI / 2 + rnd.randf_range(-0.3, 0.3))
			cobble(ring(a) * level[0] * rnd.randf_range(0.93, 1.05) + Vector3.UP * (high + thick * 0.5), size, turn, [0.0, 0.14, 0.26, 0.05, 0.2][i % 5])
		high += thick * 0.93
	for part in [[Vector3(0.8, 0.04, 0.2), 0.4], [Vector3(-0.7, 0.04, 0.4), 1.3], [Vector3(0.3, 0.035, 0.78), 2.2]]:
		cobble(part[0], Vector3(0.25, 0.1, 0.19), Basis(Vector3.UP, part[1]), 0.1)


## A flat stone with its edges worn round.
func cobble(at: Vector3, size: Vector3, turn: Basis, shade: float) -> void:
	var sides := 7
	var rings := []
	for part in [[-0.5, 0.72], [-0.12, 1.0], [0.22, 0.97], [0.5, 0.7]]:
		var line := []
		for s in sides:
			var a := TAU * s / sides
			line.append(Vector3(cos(a) * size.x * 0.5 * part[1], part[0] * size.y, sin(a) * size.z * 0.5 * part[1]))
		rings.append(line)
	var bump := []
	for s in sides:
		bump.append(rnd.randf_range(0.86, 1.08))
	for line in rings:
		for s in sides:
			line[s] = at + turn * (line[s] * Vector3(bump[s], 1, bump[s]))
	for r in 3:
		for s in sides:
			var t := (s + 1) % sides
			facet(rings[r][s], rings[r][t], rings[r + 1][t], "stone", at, shade + (0.12 if r == 0 else 0.0))
			facet(rings[r][s], rings[r + 1][t], rings[r + 1][s], "stone", at, shade + (0.12 if r == 0 else 0.0))
	for s in range(1, sides - 1):
		facet(rings[3][0], rings[3][s], rings[3][s + 1], "stone", at, shade)


# ---------------------------------------------------------------- parts that light up alone

## The words of the key cue stand beside a model over 2.4 m tall, off its whole box. These are the parts the player looks
## at, as models of their own, so that the line goes round them and the words stand over them.

## The split in the bee tree. It stands on the tree's own origin.
func bee_hole() -> void:
	# The hole: a tall split with a rounded top, dark, with a sheet of old wax far in on one side.
	var rim := []
	for p in [[0.0, 0.84], [0.085, 0.94], [0.115, 1.12], [0.1, 1.34], [0.03, 1.52], [-0.05, 1.5], [-0.11, 1.32], [-0.12, 1.1], [-0.075, 0.92]]:
		rim.append(Vector3(p[0] + 0.05, p[1], 0.468 - 0.9 * p[0] * p[0]))
	var deep := Vector3(0.05, 1.18, 0.485)
	for k in rim.size():
		facet(rim[k] + Vector3.BACK * 0.012, rim[(k + 1) % rim.size()] + Vector3.BACK * 0.012, deep, "bark", deep + Vector3.FORWARD, 1.0)
	for part in [[0.105, 1.36, 0.3], [0.075, 1.38, 0.2]]:
		facet(Vector3(part[0] - 0.014, part[1], 0.492), Vector3(part[0] + 0.02, part[1] - 0.02, 0.492), Vector3(part[0] + 0.006, part[1] - part[2], 0.492), "petal_b", Vector3(0, 1.2, 0), 0.2)
	# The lip: bark that has grown thick round the split.
	for k in rim.size():
		pipe(rim[k], rim[(k + 1) % rim.size()], 0.05, 0.05, 5, 0.0, "bark")


## The door of outer_crypt, a finger's width before the one that is part of it.
func crypt_door() -> void:
	for side in [-1.0, 1.0]:
		for y in 2:
			block(Vector3(side * 0.33, 0.78 + y * 0.98, 1.735), Vector3(0.64, 0.98, 0.12), Basis.IDENTITY, "bark", 0.15, 0.0)
		for y in [0.75, 1.95]:
			block(Vector3(side * 0.33, y, 1.805), Vector3(0.62, 0.12, 0.05), Basis.IDENTITY, "stone", 0.85, 0.0)
		block(Vector3(side * 0.12, 1.3, 1.815), Vector3(0.07, 0.24, 0.06), Basis.IDENTITY, "stone", 0.7, 0.0)


## The stone over the fire of life_hearth and the one before it, a finger's width out from its own.
func hearth_mouth() -> void:
	block(Vector3(0, 0.98, 0.06), Vector3(0.98, 0.22, 0.67), Basis.IDENTITY, "stone", 0.05, 0.0)
	for side in [-1.0, 1.0]:
		block(Vector3(side * 0.64, 0.98, 0.06), Vector3(0.31, 0.22, 0.67), Basis.IDENTITY, "stone", 0.12, 0.0)
	block(Vector3(0, 0.055, 0.37), Vector3(0.96, 0.11, 0.42), Basis.IDENTITY, "stone", 0.3, 0.0)


# ---------------------------------------------------------------- the watchtower

## The foot of a square tower, 4 m a side: walls 0.7 m thick to knee height, the south-east corner gone, paving inside.
func tower_foot(seed: int) -> void:
	rnd.seed = seed
	var walls := [
		# turn, middle, half length, the height at each half metre
		[0.0, Vector3(0, 0, -1.65), 2.0, [0.78, 0.78, 0.78, 0.52, 0.52, 0.52, 0.78, 0.52]],
		[PI / 2, Vector3(-1.65, 0, 0.15), 1.45, [0.52, 0.78, 0.78, 0.78, 0.52, 0.78]],
		[PI / 2, Vector3(1.65, 0, -0.55), 0.75, [0.26, 0.52, 0.52]],
		[0.0, Vector3(-1.15, 0, 1.65), 0.85, [0.52, 0.52, 0.52, 0.26]],
	]
	for w in walls:
		var tops: Array = w[3]
		var half: float = w[2]
		var top := func(x: float) -> float: return tops[clampi(int((x + half) / (half * 2.0) * tops.size()), 0, tops.size() - 1)] + 0.02
		at_place(Transform3D(Basis(Vector3.UP, w[0]), w[1]), func():
			courses(-half, half, 0.7, 0.0, top, -0.26)
			for k in tops.size():
				var wide := half * 2.0 / tops.size()
				# No higher than the lowest stones beside it, or it would show over them.
				var high: float = minf(tops[k], minf(tops[maxi(k - 1, 0)], tops[mini(k + 1, tops.size() - 1)])) - 0.03
				block(Vector3(-half + (k + 0.5) * wide, high * 0.5 - 0.1, 0), Vector3(wide * (0.98 if k > 0 and k < tops.size() - 1 else 0.6), high + 0.2, 0.6), Basis.IDENTITY, "stone", 0.8, 0.0))
	# Paving, with gaps where the grass has come up.
	for i in 5:
		for j in 5:
			if (i * 3 + j * 5) % 7 in [2, 5] or i + j > 6:
				continue
			bare = (i + j) % 3 != 0
			block(Vector3(-1.02 + i * 0.52, -0.02 + rnd.randf_range(0.0, 0.02), -1.02 + j * 0.52), Vector3(0.49, 0.1, 0.49), Basis(Vector3.RIGHT, rnd.randf_range(-0.03, 0.03)), "stone", rnd.randf_range(0.3, 0.5), 0.02)


## The first four steps, along the west wall and up to the north.
func tower_stair(seed: int) -> void:
	rnd.seed = seed
	for k in 4:
		var high := 0.22 * (k + 1)
		var z := 0.78 - k * 0.42
		for half in 2:
			# A dark riser under a pale tread that stands out over it, so each step reads from the road.
			block(Vector3(-0.27 + half * 0.5, high * 0.5 - 0.09, z), Vector3(0.47, high, 0.38 if k < 3 else 0.48), Basis.IDENTITY, "stone", 0.62, 0.0)
			block(Vector3(-0.27 + half * 0.5, high - 0.045, z + 0.02), Vector3(0.49, 0.09, 0.42 if k < 3 else 0.5), Basis.IDENTITY, "moss" if (k + half) % 5 == 2 else "stone", 0.05 * half, 0.02 if k < 3 or half == 0 else 0.05)


func tower_blocks(seed: int) -> void:
	rnd.seed = seed
	for part in [[Vector3(0, 0.12, 0), 0.3, 0.1], [Vector3(0.62, 0.1, 0.28), 1.1, -0.12], [Vector3(-0.2, 0.1, 0.62), 2.0, 0.06], [Vector3(0.15, 0.36, 0.12), 0.8, 0.22], [Vector3(1.15, 0.08, -0.2), 0.1, 0.3]]:
		block(part[0], Vector3(0.46, 0.26, 0.36), Basis(Vector3.RIGHT, part[2]) * Basis(Vector3.UP, part[1]), "stone", rnd.randf_range(0.0, 0.25), 0.05)
