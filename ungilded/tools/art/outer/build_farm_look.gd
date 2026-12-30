extends "res://tools/art/outer/build_crops.gd"
## Builds the farm's things to clear and its stone path, one shape for each kind (life_look_*).
##   Godot --headless --path . -s tools/art/outer/build_farm_look.gd

const FARM_LOOKS := {
	# Yellow-green, lighter than any grass and not as brown as a ripe potato.
	"life_look_weeds": {4: "38481c 4a5c24 5e722e 748838 8a9c46 a0ae58 b6c072 ccd294"},
	# Pale broken stone with no moss, which the boulders that stay have.
	"life_look_stone": {3: "3e444e 525964 6a717c 7f8691 939aa3 a6acb4 b8bdc4 cacfd4"},
	"life_look_branch": {2: "3a2c24 564236 74594a 92735e ab8c74 c2a68c d6bea6 e6d4c0"},
	# Cool grey, away from every brown.
	"life_look_path": {3: "30343c 454a54 6a707a 7e848e 9298a0 a4aab0 b8bcc2 ccd0d4"},
}


func _initialize() -> void:
	for name: String in FARM_LOOKS:
		dress(name, FARM_LOOKS[name])
	look = "life_look_weeds"
	keep("look_weeds", weeds.bind(1201))
	look = "life_look_branch"
	keep("look_branch", branch.bind(1202))
	look = "life_look_stone"
	keep("look_stone", stones.bind(1204))
	look = "life_look_path"
	keep("look_path", cobbles.bind(1203))
	quit()


## A round clump that fans out, with seed heads over it.
func weeds(seed: int) -> void:
	rnd.seed = seed
	for k in 46:
		var a := k * 2.39996
		var far := 0.27 * sqrt((k + 0.5) / 46.0)
		blade(ring(a) * far, a + rnd.randf_range(-0.3, 0.3), rnd.randf_range(0.3, 0.44) * (1.15 - far), 0.12 + far * 0.7, 0.055)
	for k in 7:
		var foot := ring(k * 0.9) * 0.1
		var tip := foot + ring(k * 0.9) * 0.13 + Vector3.UP * (0.56 + 0.05 * (k % 3))
		blade(foot, k * 0.9, tip.y, 0.13, 0.03)
		for j in 5:
			blade(tip + Vector3.DOWN * 0.035 * j, k * 0.9 + j * 2.1, 0.06, 0.05, 0.035)


## One broad stone with two small ones at its foot.
func stones(seed: int) -> void:
	rnd.seed = seed
	for part in [[Vector3(-0.03, 0, -0.05), 0.33, 0.42], [Vector3(0.27, 0, 0.17), 0.16, 0.17], [Vector3(-0.26, 0, 0.22), 0.13, 0.13]]:
		at_place(Transform3D(Basis.IDENTITY, part[0]), func(): prism([[-0.05, part[1]], [part[2] * 0.55, part[1] * 0.94], [part[2], part[1] * 0.5]], 7, 0.12))


## One forked branch across the square.
func branch(seed: int) -> void:
	rnd.seed = seed
	limb([Vector3(-0.42, 0.06, 0.2), Vector3(-0.12, 0.09, 0.06), Vector3(0.16, 0.08, -0.04), Vector3(0.44, 0.12, -0.2)], 0.075, 0.035, 6)
	limb([Vector3(-0.1, 0.09, 0.05), Vector3(0.06, 0.14, 0.18), Vector3(0.28, 0.13, 0.27)], 0.05, 0.022, 5)
	limb([Vector3(0.14, 0.09, -0.03), Vector3(0.14, 0.17, -0.18), Vector3(0.2, 0.18, -0.3)], 0.038, 0.018, 5)
	limb([Vector3(-0.2, 0.09, 0.1), Vector3(-0.26, 0.17, -0.04), Vector3(-0.3, 0.17, -0.16)], 0.034, 0.016, 5)


## Three rows of flat stones in dark sand. They end inside the square, so the joints run on from one square to the next.
func cobbles(seed: int) -> void:
	rnd.seed = seed
	for p in [[Vector3(-0.5, 0.016, -0.5), Vector3(0.5, 0.016, -0.5), Vector3(0.5, 0.016, 0.5)], [Vector3(-0.5, 0.016, -0.5), Vector3(0.5, 0.016, 0.5), Vector3(-0.5, 0.016, 0.5)]]:
		facet(p[0], p[1], p[2], "stone", Vector3.DOWN * 9, 1.0)
	var cuts := [[-0.5, -0.14, 0.2, 0.5], [-0.5, -0.22, 0.12, 0.5], [-0.5, -0.1, 0.24, 0.5]]
	for row in 3:
		for k in 3:
			var x0: float = cuts[row][k] + 0.022
			var x1: float = cuts[row][k + 1] - 0.022
			var z0 := -0.5 + row / 3.0 + 0.022
			var z1 := -0.5 + (row + 1) / 3.0 - 0.022
			paver(Vector2(x0, z0), Vector2(x1, z1), 0.045 + rnd.randf_range(0.0, 0.012), rnd.randf_range(0.0, 0.25))


func paver(low_: Vector2, high: Vector2, tall: float, dim: float) -> void:
	var cut := 0.045
	var plan := [Vector2(low_.x + cut, low_.y), Vector2(high.x - cut, low_.y), Vector2(high.x, low_.y + cut), Vector2(high.x, high.y - cut), Vector2(high.x - cut, high.y), Vector2(low_.x + cut, high.y), Vector2(low_.x, high.y - cut), Vector2(low_.x, low_.y + cut)]
	var middle := (low_ + high) * 0.5
	var top := Vector3(middle.x, tall, middle.y)
	for i in 8:
		var a: Vector2 = plan[i]
		var b: Vector2 = plan[(i + 1) % 8]
		var a1 := Vector3(a.x, tall, a.y).lerp(top, 0.06)
		var b1 := Vector3(b.x, tall, b.y).lerp(top, 0.06)
		facet(top, a1, b1, "stone", Vector3.DOWN * 9, dim)
		facet(Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), b1, "stone", top + Vector3.DOWN, 0.6)
		facet(Vector3(a.x, 0.0, a.y), b1, a1, "stone", top + Vector3.DOWN, 0.6)
