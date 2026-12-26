extends SceneTree
## Moves the copper downpipes of houses X, P and E out of the foot, which stays when a house is cut, into the ground floor.
## Run after build_stone.gd: Godot --headless --path <project> -s <this file>

const OUT := "res://assets/models/scenery/ward/"


func _initialize() -> void:
	var regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(get_script().resource_path.get_base_dir() + "/regions.json"))
	var r: Array = regions["copper"]
	for letter in "xpe":
		var foot: ArrayMesh = load(OUT + "house_%s_foot.res" % letter)
		var floor_0: ArrayMesh = load(OUT + "house_%s_floor_0.res" % letter)
		var size: Vector2 = foot.surface_get_material(0).albedo_texture.get_size()
		var pipe := Rect2(r[0] / size.x, r[1] / size.y, r[2] / size.x, r[3] / size.y)
		var kept := ArrayMesh.new()
		var grown := ArrayMesh.new()
		var moved := 0
		for i in foot.get_surface_count():
			var stay := SurfaceTool.new()
			var go := SurfaceTool.new()
			for tool in [stay, go]: tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			var a := foot.surface_get_arrays(i)
			var at: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
			var here := 0
			for t in range(0, at.size(), 3):
				var mid: Vector2 = (a[Mesh.ARRAY_TEX_UV][at[t]] + a[Mesh.ARRAY_TEX_UV][at[t + 1]] + a[Mesh.ARRAY_TEX_UV][at[t + 2]]) / 3.0
				var is_pipe := pipe.has_point(mid)
				var to := go if is_pipe else stay
				here += int(is_pipe)
				for k in 3:
					to.set_normal(a[Mesh.ARRAY_NORMAL][at[t + k]])
					to.set_uv(a[Mesh.ARRAY_TEX_UV][at[t + k]])
					to.add_vertex(a[Mesh.ARRAY_VERTEX][at[t + k]])
			stay.index()
			stay.commit(kept)
			kept.surface_set_material(kept.get_surface_count() - 1, foot.surface_get_material(i))
			if here:
				go.append_from(floor_0, 0, Transform3D.IDENTITY)
				go.index()
				go.commit(grown)
				grown.surface_set_material(0, floor_0.surface_get_material(0))
				for s in range(1, floor_0.get_surface_count()):
					var rest := SurfaceTool.new()
					rest.append_from(floor_0, s, Transform3D.IDENTITY)
					rest.commit(grown)
					grown.surface_set_material(s, floor_0.surface_get_material(s))
			moved += here
		print("house %s: %d pipe triangles moved, foot surfaces %d, floor surfaces %d, same skin %s" % [letter, moved, foot.get_surface_count(), floor_0.get_surface_count(), foot.surface_get_material(0) == floor_0.surface_get_material(0)])
		if moved == 0: continue
		ResourceSaver.save(kept, OUT + "house_%s_foot.res" % letter, ResourceSaver.FLAG_COMPRESS)
		ResourceSaver.save(grown, OUT + "house_%s_floor_0.res" % letter, ResourceSaver.FLAG_COMPRESS)
	quit()
