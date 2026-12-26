extends SceneTree
# Cuts the tavern cutscene's room meshes into a floor, three walls and beams, so that the walking maps can hide the wall before the camera.
# It reads assets/models/scenery/story and writes assets/models/scenery/ward. Run it again after the story rooms change:
#   Godot --headless --path . -s res://tools/art/lower_ward/rooms/split_story_rooms.gd

const ROOMS := {"tavern_room": ["tavern_in", 10.0], "store_room": ["store_in", 6.5]}

func _init() -> void:
	for source in ROOMS:
		var out: String = ROOMS[source][0]
		var wide: float = ROOMS[source][1]
		var mesh: ArrayMesh = load("res://assets/models/scenery/story/%s.res" % source)
		var parts := {}
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var picks := {}
			for i in range(0, idx.size(), 3):
				var p := [v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]]
				var mid: Vector3 = (p[0] + p[1] + p[2]) / 3.0
				var top := maxf(p[0].y, maxf(p[1].y, p[2].y))
				var part := "beams"
				if top < 0.06: part = "floor"
				elif mid.z < 0.3: part = "north"
				elif mid.x < 0.35: part = "west"
				elif mid.x > wide - 0.4: part = "east"
				if not picks.has(part): picks[part] = PackedInt32Array()
				picks[part].append_array([idx[i], idx[i + 1], idx[i + 2]])
			for part in picks:
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(mesh.surface_get_material(s))
				for i in picks[part]:
					if a[Mesh.ARRAY_COLOR] != null: st.set_color(a[Mesh.ARRAY_COLOR][i])
					if a[Mesh.ARRAY_TEX_UV] != null: st.set_uv(a[Mesh.ARRAY_TEX_UV][i])
					st.set_normal(a[Mesh.ARRAY_NORMAL][i])
					var t: int = i * 4
					st.set_tangent(Plane(a[Mesh.ARRAY_TANGENT][t], a[Mesh.ARRAY_TANGENT][t + 1], a[Mesh.ARRAY_TANGENT][t + 2], a[Mesh.ARRAY_TANGENT][t + 3]))
					# What lies behind the door stops under the wall's top, or it shows over the wall from the ward's camera.
					st.add_vertex(Vector3(v[i].x, minf(v[i].y, 1.8), v[i].z) if v[i].z < -0.5 else v[i])
				st.index()
				parts[part] = st.commit(parts.get(part))
		for part in parts:
			var path := "res://assets/models/scenery/ward/%s_%s.res" % [out, part]
			ResourceSaver.save(parts[part], path, ResourceSaver.FLAG_COMPRESS)
			print(path, " ", parts[part].get_aabb())
	quit()
