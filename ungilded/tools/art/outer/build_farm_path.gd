extends "res://tools/art/outer/build_crops.gd"
## Builds the gravel path the player lays on the farm, 1 m a square (life_yard_gravel_*).
##   Godot --headless --path . -s tools/art/outer/build_farm_path.gd

const GRAVEL := {3: "54483a 665848 786a58 8a7c68 9c8f7a aea28e c0b6a4 d2cabc"}


func _initialize() -> void:
	dress("life_yard_gravel", GRAVEL)
	look = "life_yard_gravel"
	for i in 3:
		keep("yard_gravel_" + "abc"[i], gravel.bind(940 + i))
	quit()


## A flat bed with pebbles on it. Its edge is ragged and reaches a little over the square, so two of them join.
func gravel(seed: int) -> void:
	rnd.seed = seed
	var n := 9
	var grid := []
	for i in n + 1:
		var row := []
		for j in n + 1:
			var x := -0.5 + float(i) / n
			var z := -0.5 + float(j) / n
			var rim := i in [0, n] or j in [0, n]
			var corner := i in [0, n] and j in [0, n]
			var stray := Vector3(rnd.randf_range(-0.04, 0.04), 0, rnd.randf_range(-0.04, 0.04))
			if rim: stray = Vector3(x, 0, z).normalized() * (rnd.randf_range(-0.1, -0.04) if corner else rnd.randf_range(-0.03, 0.1))
			row.append(Vector3(x, 0.004 if rim else 0.016 + rnd.randf_range(-0.004, 0.012), z) + stray)
		grid.append(row)
	for i in n:
		for j in n:
			facet(grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], "stone", Vector3.DOWN * 9, rnd.randf_range(0.1, 0.62))
			facet(grid[i][j], grid[i + 1][j + 1], grid[i][j + 1], "stone", Vector3.DOWN * 9, rnd.randf_range(0.1, 0.62))
	for k in 34:
		clod(Vector3(rnd.randf_range(-0.48, 0.48), 0.012, rnd.randf_range(-0.48, 0.48)), rnd.randf_range(0.024, 0.055), false)
