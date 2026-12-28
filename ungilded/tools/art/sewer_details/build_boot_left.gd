extends "res://tools/art/lower_ward/household/build_household.gd"
## One left boot in the household's paint, for the raker's pegs in S1. The toe bends to the inner side.
## Godot --headless --path . -s tools/art/sewer_details/build_boot_left.gd

func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(HERE + "regions.json"))
	# Dry tan leather, so the boots show on the dark floor of the nook.
	for swap in [["leather", "cane"], ["leather_lit", "linen"], ["sole", "turned_wood"], ["cord", "wood_in"]]: regions[swap[0]] = regions[swap[1]]
	lit = load(OUT + "household_solid.tres")
	save("boot_left", boot.bind(0.012))
	var path := OUT + "boot_left.res"
	var built: ArrayMesh = load(path)
	var parts := built.surface_get_arrays(0)
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	for i in points.size():
		if points[i].y < 0.09: points[i].x -= 0.03 * smoothstep(-0.01, 0.12, points[i].z)
	parts[Mesh.ARRAY_VERTEX] = points
	# Faces lean up to the light: the lantern is on the far side of the boots from the camera.
	var ways: PackedVector3Array = parts[Mesh.ARRAY_NORMAL]
	for i in ways.size(): ways[i] = (ways[i] * 0.45 + Vector3.UP).normalized()
	parts[Mesh.ARRAY_NORMAL] = ways
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	mesh.surface_set_material(0, lit)
	mesh.resource_name = "boot_left"
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	quit()
