extends SceneTree
## Takes the thick pipe along the tavern's front out of its first floor into stair_pipe.res, so that the map can fade it by itself.
## Run after build_timber.gd: Godot --headless --path <project> -s <this file> [-- <folder to write to>]

const FROM := "res://assets/models/scenery/ward/"
## Where the pipe runs, in the tavern's own metres. It starts under a collar, which stays with the branch up the wall.
const ROUND := AABB(Vector3(9.7, 2.7, -0.6), Vector3(1.3, 0.48, 8.86))
const COLLAR_Z := 7.95


func _initialize() -> void:
	var to: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else FROM
	var r: Array = JSON.parse_string(FileAccess.get_file_as_string(get_script().resource_path.get_base_dir() + "/regions.json"))["iron"]
	var floor_1: ArrayMesh = load(FROM + "tavern_floor_1.res")
	var size: Vector2 = floor_1.surface_get_material(0).albedo_texture.get_size()
	var iron := Rect2(r[0] / size.x, r[1] / size.y, r[2] / size.x, r[3] / size.y)
	var kept := ArrayMesh.new()
	var pipe := ArrayMesh.new()
	var moved := 0
	for i in floor_1.get_surface_count():
		var tools := [SurfaceTool.new(), SurfaceTool.new()]
		for tool in tools: tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a := floor_1.surface_get_arrays(i)
		var at: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
		var here := 0
		for t in range(0, at.size(), 3):
			var corners := [0, 1, 2].map(func(k: int) -> Vector3: return a[Mesh.ARRAY_VERTEX][at[t + k]])
			var mid: Vector2 = (a[Mesh.ARRAY_TEX_UV][at[t]] + a[Mesh.ARRAY_TEX_UV][at[t + 1]] + a[Mesh.ARRAY_TEX_UV][at[t + 2]]) / 3.0
			var goes: bool = iron.has_point(mid) and corners.all(func(p: Vector3) -> bool: return ROUND.has_point(p)) and corners.any(func(p: Vector3) -> bool: return p.z < COLLAR_Z)
			here += int(goes)
			for k in 3:
				tools[int(goes)].set_normal(a[Mesh.ARRAY_NORMAL][at[t + k]])
				tools[int(goes)].set_uv(a[Mesh.ARRAY_TEX_UV][at[t + k]])
				tools[int(goes)].add_vertex(corners[k])
		for k in 2 if here else 1:
			var mesh: ArrayMesh = [kept, pipe][k]
			tools[k].index()
			tools[k].commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, floor_1.surface_get_material(i))
		moved += here
	print("pipe: %d triangles, %s" % [moved, pipe.get_aabb()])
	if moved:
		ResourceSaver.save(kept, to + "tavern_floor_1.res", ResourceSaver.FLAG_COMPRESS)
		ResourceSaver.save(pipe, to + "stair_pipe.res", ResourceSaver.FLAG_COMPRESS)
	quit()
