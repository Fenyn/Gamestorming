extends "res://tools/art/sewer_details/build_deep.gd"
## The Player's old blue shirt, trodden into the Tyrant's nest.
## Godot --headless --path . -s tools/art/sewer_details/build_nest_shirt.gd

## Laid over a pale blue-grey patch of the atlas.
const DYE := Color(0.26, 0.52, 1.0)


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(MINE + "deep_regions.json"))
	save_as("nest_shirt", "deep")
	var path := SEWER + "nest_shirt.res"
	var parts := (load(path) as ArrayMesh).surface_get_arrays(0)
	var shades: PackedColorArray = parts[Mesh.ARRAY_COLOR]
	for i in shades.size(): shades[i] = shades[i] * DYE
	parts[Mesh.ARRAY_COLOR] = shades
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	mesh.surface_set_material(0, load(SEWER + "deep.tres"))
	mesh.resource_name = "nest_shirt"
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	quit()


## Flat on its back, the neck to -Z, one sleeve thrown up and one folded down.
func nest_shirt() -> void:
	tint = 0.95
	cloth(5, 6, 0.36, 0.46, "lime_set", func(u: float, v: float) -> Vector3:
		var neck := 0.05 * maxf(0.0, 1.0 - absf(u - 0.5) * 5.0) * (1.0 - v)
		return Vector3((u - 0.5) * 0.36 * (1.0 + 0.12 * v), 0.022 + 0.02 * sin(v * 9 + u * 4) + 0.012 * sin(u * 11), (v - 0.5) * 0.46 + neck), Vector3.UP)
	for side: float in [-1.0, 1.0]:
		tint = 0.8 if side < 0 else 0.88
		var down := 0.75 if side < 0 else -0.35
		cloth(4, 2, 0.28, 0.14, "lime_set", func(u: float, v: float) -> Vector3:
			var out := Vector2(cos(down), sin(down)) * u * 0.28 + Vector2(-sin(down), cos(down)) * (v - 0.4) * 0.14 * (1.0 - 0.25 * u)
			return Vector3(side * (0.15 + out.x), 0.024 + 0.014 * sin(u * 8 + side) - 0.012 * u, -0.17 + out.y), Vector3.UP)
	tint = 1.0
