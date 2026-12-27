extends SceneTree
## Turns what build_title_statue.py wrote into the title statue's mesh and texture. Its first argument is the work folder.

const TO := "res://assets/models/scenery/title_chapel/"
const SHADER := "res://assets/shaders/prop_mesh.gdshader"


func _initialize() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	var image := Image.load_from_file(from + "/statue.png")
	image.convert(Image.FORMAT_RGB8)
	ResourceSaver.save(ImageTexture.create_from_image(image), TO + "aveline_stone.res", ResourceSaver.FLAG_COMPRESS)
	var stone := ShaderMaterial.new()
	stone.shader = load(SHADER)
	stone.set_shader_parameter("albedo_tex", ResourceLoader.load(TO + "aveline_stone.res", "", ResourceLoader.CACHE_MODE_REPLACE))
	ResourceSaver.save(stone, TO + "aveline_stone.tres")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + "/statue.json"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = d.at.size() / 9
	for t in count:
		# Godot's front faces wind the other way.
		for k in [0, 2, 1]:
			var i: int = t * 3 + k
			st.set_normal(Vector3(d.normal[i * 3], d.normal[i * 3 + 1], d.normal[i * 3 + 2]))
			st.set_uv(Vector2(d.uv[i * 2], d.uv[i * 2 + 1]))
			st.add_vertex(Vector3(d.at[i * 3], d.at[i * 3 + 1], d.at[i * 3 + 2]))
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, ResourceLoader.load(TO + "aveline_stone.tres", "", ResourceLoader.CACHE_MODE_REPLACE))
	mesh.resource_name = "aveline"
	ResourceSaver.save(mesh, TO + "aveline.res", ResourceSaver.FLAG_COMPRESS)
	print("aveline %d tris %s" % [count, mesh.get_aabb()])
	quit()
