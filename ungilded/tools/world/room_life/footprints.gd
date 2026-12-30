extends SceneTree
## Writes the triangles of the models in a list, for footprints.py:  Godot --headless --path . -s res://tools/world/room_life/footprints.gd -- <folder with models.json>
func _init() -> void:
	var folder: String = OS.get_cmdline_user_args()[0] + "/"
	var out := FileAccess.open(folder + "faces.bin", FileAccess.WRITE)
	var index := {}
	for pair: Array in JSON.parse_string(FileAccess.get_file_as_string(folder + "models.json")):
		var mesh: Mesh = load("res://" + pair[1])
		if mesh == null: print("MISSING ", pair[1]); continue
		var bytes := mesh.get_faces().to_byte_array()
		index[pair[0]] = [out.get_position(), bytes.size()]
		out.store_buffer(bytes)
	out.close()
	var w := FileAccess.open(folder + "faces.json", FileAccess.WRITE)
	w.store_string(JSON.stringify(index))
	w.close()
	print("FACES ", index.size())
	quit()
