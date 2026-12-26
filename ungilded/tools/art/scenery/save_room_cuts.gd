extends SceneTree
## Saves what draw_room_cuts.py made. All of it goes in the folder that git hides, because the shapes follow bought sprites.
##   Godot --headless --path . -s tools/art/scenery/save_room_cuts.gd

const HIDDEN := "res://assets/models/room_cuts/"
const OUT := HIDDEN


func _initialize() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HIDDEN + "src/cuts_atlas.png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), HIDDEN + "cuts_atlas.res", ResourceSaver.FLAG_COMPRESS)
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/scenery.gdshader")
	material.set_shader_parameter("indexed", false)
	material.set_shader_parameter("colour_atlas", load(HIDDEN + "cuts_atlas.res"))
	ResourceSaver.save(material, OUT + "scenery_room_cuts.tres")
	material = load(OUT + "scenery_room_cuts.tres")
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HIDDEN + "src/cuts_meshes.json"))
	for name: String in models:
		var data: Dictionary = models[name]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in data.v.size():
			st.set_normal(Vector3(data.n[i][0], data.n[i][1], data.n[i][2]))
			st.set_uv(Vector2(data.uv[i][0], data.uv[i][1]))
			st.add_vertex(Vector3(data.v[i][0], data.v[i][1], data.v[i][2]))
		st.index()
		var mesh := st.commit()
		mesh.resource_name = name
		mesh.surface_set_material(0, material)
		ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("saved ", models.size(), " models")
	quit()
