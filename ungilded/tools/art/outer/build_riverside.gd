extends "res://tools/art/outer/build_crops.gd"
## Builds what the riverside wood has of its own: the wild food (life_wild_*, life_field_mushroom) and the rail of its bridge (life_wood_rail).
##   Godot --headless --path . -s tools/art/outer/build_riverside.gd
## The bare berry bush is the one that has been picked.

const WILD_LOOKS := {
	# Berry bush: dark leaves (blade row), red and black berries (petal_a row).
	"life_wild_berries": {2: "2a1e18 3c2c22 50392b 664a38 7c5d46 927258 a8886c c0a488", 4: "173326 1f442d 2a5733 386c3b 4a8246 609a54 7eb26a a2ca8a", 5: "3c0f1c 5c1424 80182a a82430 cc3a3c e0605a ee9080 f8c0b0"},
	# Field mushrooms: cream caps (petal_a row), white stems (petal_b row).
	"life_field_mushroom": {5: "5c4636 7e6450 a08468 bca284 d2bc9e e2d2b8 eee4d0 f8f2e6", 6: "7a6448 947c5c ac9472 c2ac8a d4c2a2 e2d4b8 eee4ce f8f2e2", 4: "26402a 305034 3b623e 4a7648 5b8a52 70a05e 8ab670 a8ca8a"},
	# Wild leeks: broad bright leaves, white stars on a stalk (petal_b row).
	"life_wild_leek": {4: "1f4a2c 2a5e32 36743a 488c44 60a450 7eba62 a0d07e c4e4a4", 2: "3a5a30 48703a 588646 6c9c54 84b068 9cc27e b4d298 cce2b4", 6: "9aa87c b4c096 ccd4b0 dfe4c8 ecefdc f4f6ea fafbf4 ffffff"},
	# Herbs: grey-green leaves, violet spikes (petal_a row).
	"life_wild_herb": {4: "33483c 42594a 526c59 648069 7a957c 92aa92 acbfaa c8d4c4", 2: "4a5a48 586a54 687c62 7a8e72 8ea084 a2b298 b6c4ac cad6c2", 5: "3a2a5c 4e3878 644a94 7c60ae 967cc4 b09ad6 cabce6 e4dcf4"},
}


func _initialize() -> void:
	for name: String in WILD_LOOKS:
		dress(name, WILD_LOOKS[name])
	look = "life_wild_berries"
	keep("wild_berries", berry_bush.bind(true, 1001))
	keep("wild_berries_bare", berry_bush.bind(false, 1001))
	look = "life_field_mushroom"
	keep("field_mushroom", field_mushrooms.bind(1002))
	look = "life_wild_leek"
	keep("wild_leek", leeks.bind(1003))
	look = "life_wild_herb"
	keep("wild_herb", herbs.bind(1004))
	look = "life_wood"
	keep("wood_rail", rail.bind(1005))
	quit()


## Three leafy domes grown together, waist high, with berries in bunches of three on the outside.
func berry_bush(ripe: bool, seed: int) -> void:
	rnd.seed = seed
	for part in [[Vector3(-0.22, 0, 0.02), 0.42, 0.66, 46], [Vector3(0.26, 0, -0.06), 0.38, 0.56, 40], [Vector3(0.04, 0, 0.24), 0.36, 0.42, 34]]:
		bush_dome(part[0], part[1], part[2], part[3], 0.2)
	# The bunches come last, so both bushes have the same leaves.
	if not ripe:
		return
	for k in 26:
		var a := k * 2.39996
		var up := 0.2 + 0.62 * fmod(k * 0.618, 1.0)
		var middle: Vector3 = [Vector3(-0.22, 0, 0.02), Vector3(0.26, 0, -0.06), Vector3(0.04, 0, 0.24)][k % 3]
		var at: Vector3 = middle + ring(a) * (0.47 - 0.24 * up) + Vector3.UP * up * [0.78, 0.68, 0.56][k % 3]
		for i in 3:
			berry(at + ring(i * 2.1 + a) * 0.034 + Vector3.DOWN * 0.03 * (i % 2), 0.034, "petal_a")


func one_mushroom(at: Vector3, high: float, wide: float, lean: float) -> void:
	at_place(Transform3D(Basis(ring(lean), 0.14), at), func():
		root(Vector3.ZERO, [[-0.05, wide * 0.42, "petal_b", 0.45], [high * 0.3, wide * 0.46, "petal_b", 0.25], [high * 0.72, wide * 0.3, "petal_b", 0.15]], 8)
		root(Vector3.ZERO, [[high * 0.66, wide * 0.3, "petal_b", 0.6], [high * 0.7, wide * 0.98, "petal_b", 0.45], [high * 0.8, wide, "petal_a", 0.5], [high * 0.98, wide * 0.84, "petal_a", 0.3], [high * 1.12, wide * 0.5, "petal_a", 0.12], [high * 1.18, 0.0, "petal_a", 0.0]], 10))


func field_mushrooms(seed: int) -> void:
	rnd.seed = seed
	for one in [[Vector3(-0.1, 0, 0.02), 0.27, 0.17], [Vector3(0.17, 0, 0.1), 0.2, 0.125], [Vector3(0.1, 0, -0.17), 0.23, 0.14], [Vector3(-0.2, 0, 0.24), 0.13, 0.085], [Vector3(0.31, 0, -0.06), 0.11, 0.07]]:
		one_mushroom(one[0], one[1], one[2], rnd.randf() * TAU)
	for k in 9:
		blade(ring(k * 2.4) * rnd.randf_range(0.26, 0.4), rnd.randf() * TAU, rnd.randf_range(0.12, 0.22), 0.06, 0.035)


func leeks(seed: int) -> void:
	rnd.seed = seed
	for clump in [Vector3(-0.16, 0, -0.06), Vector3(0.18, 0, 0.04), Vector3(-0.02, 0, 0.22)]:
		for k in 6:
			var tall := rnd.randf_range(0.22, 0.32)
			broad_leaf(clump, TAU * k / 6 + rnd.randf_range(-0.3, 0.3), tall * 1.05, tall, 0.06, 0.1 * (k % 3), 0.16)
		for k in 2:
			var head: Vector3 = clump + ring(k * 2.6 + clump.x * 9.0) * 0.08 + Vector3.UP * rnd.randf_range(0.36, 0.46)
			stick(clump, head, 0.013)
			for i in 7:
				var way := (ring(i * 2.39996) * 0.9 + Vector3.UP * (0.9 - 0.2 * i)).normalized()
				flower(head + way * 0.055, 0.05)


func herbs(seed: int) -> void:
	rnd.seed = seed
	bush_dome(Vector3.ZERO, 0.3, 0.24, 40, 0.13)
	for k in 13:
		var a := k * 2.39996
		var far := 0.27 * sqrt((k + 0.5) / 13.0)
		var foot := ring(a) * far + Vector3.UP * 0.14
		var tip := ring(a) * far * 1.5 + Vector3.UP * rnd.randf_range(0.42, 0.58)
		stick(foot, tip, 0.011)
		for i in 5:
			var at := foot.lerp(tip, 0.5 + 0.125 * i)
			for q in 3:
				berry(at + ring(q * 2.1 + i) * 0.02, 0.022 - 0.0022 * i, "petal_a")


## One side of the bridge along X, the deck's top at 0: four posts, two rails, a sill under them, and the beam that carries the deck.
func rail(seed: int) -> void:
	rnd.seed = seed
	for x in [-2.0, -0.68, 0.68, 2.0]:
		timber(Vector3(x, -0.75, 0), Vector3(x + rnd.randf_range(-0.03, 0.03), 0.92, 0), Vector3(0, 0, 1), 0.14, 0.14, rnd.randf_range(0.05, 0.2))
	for part in [[-2.15, 0.02, 0.86], [-0.02, 2.15, 0.84]]:
		timber(Vector3(part[0], part[2], 0.0), Vector3(part[1], part[2] + rnd.randf_range(-0.03, 0.03), 0.0), Vector3.UP, 0.13, 0.08, 0.05)
	timber(Vector3(-2.05, 0.45, 0.02), Vector3(2.05, 0.42, 0.02), Vector3.UP, 0.09, 0.07, 0.15)
	timber(Vector3(-2.1, -0.1, 0), Vector3(2.1, -0.1, 0), Vector3.UP, 0.18, 0.22, 0.25)
