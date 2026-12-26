extends SceneTree
## Writes footprints.json: where every prop of the four rooms stands on the floor, as four corners and its height range.
## continuity.py reads it. Run it after a room changes:
##   Godot --headless --path . -s tools/art/story_sets/footprints.gd

const HERE := "res://tools/art/story_sets/"


func _initialize() -> void:
	var out := {}
	for room in ["court_room", "tavern_room", "back_room", "cell_room"]:
		var scene: Node3D = load("res://scenes/story/cutscene/rooms/%s.tscn" % room).instantiate()
		root.add_child(scene)
		var props := []
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if mesh.name == "Walls" or mesh.mesh == null: continue
			var to := mesh.transform
			var above := mesh.get_parent()
			while above != scene:
				if above is Node3D: to = above.transform * to
				above = above.get_parent()
			var box := mesh.mesh.get_aabb()
			var corners := []
			for at in [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)]:
				var p: Vector3 = to * (box.position + box.size * at)
				corners.append([snappedf(p.x, 0.001), snappedf(p.z, 0.001)])
			props.append({"name": mesh.name, "piece": mesh.get_parent().name == "Pieces", "low": snappedf(to.origin.y + box.position.y, 0.001),
				"high": snappedf(to.origin.y + box.end.y, 0.001), "corners": corners})
		out[room] = props
		scene.queue_free()
	var file := FileAccess.open(HERE + "footprints.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "\t"))
	quit()
