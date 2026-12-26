extends SceneTree
## Measures every model a room can use, for dress.py:  Godot --headless --path . -s res://tools/world/room_life/sizes.gd
func _init() -> void:
	var out := {}
	for d: Array in [["w/", "res://assets/models/scenery/ward/"], ["s/", "res://assets/models/scenery/sewer/"], ["t/", "res://assets/models/scenery/story/"], ["r/", "res://assets/models/scenery/"], ["c/", "res://assets/models/room_cuts/"], ["", "res://assets/models/scenery/rooms/"]]:
		for f in DirAccess.get_files_at(d[1]):
			if not f.ends_with(".res"): continue
			var m: Resource = load(d[1] + f)
			if not m is Mesh: continue
			var b: AABB = m.get_aabb()
			var mat: Material = m.surface_get_material(0)
			out[d[0] + f.trim_suffix(".res")] = [snappedf(b.position.x, .01), snappedf(b.position.y, .01), snappedf(b.position.z, .01), snappedf(b.size.x, .01), snappedf(b.size.y, .01), snappedf(b.size.z, .01), mat.resource_path if mat else ""]
	var w := FileAccess.open("res://tools/world/room_life/sizes.json", FileAccess.WRITE)
	w.store_string(JSON.stringify(out))
	w.close()
	print("SIZES ", out.size())
	quit()
