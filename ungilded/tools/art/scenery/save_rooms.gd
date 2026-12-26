extends SceneTree
## Saves the meshes, atlas and material that draw_rooms.py wrote into assets/models/scenery/.
##   Godot --headless --path . -s tools/art/scenery/save_rooms.gd

const OUT := "res://assets/models/scenery/"
const HERE := "res://tools/art/scenery/"


func _initialize() -> void:
	var atlas := texture("rooms_atlas")
	for look: String in ["rooms_snow", "rooms_sewer", "rooms"]:
		var made := ShaderMaterial.new()
		made.shader = load("res://assets/shaders/scenery.gdshader")
		made.set_shader_parameter("atlas", atlas)
		made.set_shader_parameter("palette", texture("palette_" + look))
		ResourceSaver.save(made, OUT + "scenery_" + look + ".tres")
	var material: Material = load(OUT + "scenery_rooms.tres")
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE + "rooms_meshes.json"))
	for name: String in models:
		var data: Dictionary = models[name]
		var snowy: bool = name.begins_with("rooms_snow") or name.begins_with("rooms_drift")
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in data.v.size():
			st.set_normal(Vector3(data.n[i][0], data.n[i][1], data.n[i][2]))
			st.set_color(Color(data.shade[i], 0, 0))
			st.set_uv(Vector2(data.uv[i][0], data.uv[i][1]))
			st.add_vertex(Vector3(data.v[i][0], data.v[i][1], data.v[i][2]))
		st.index()
		var mesh := st.commit()
		mesh.resource_name = name
		mesh.surface_set_material(0, load(OUT + "scenery_rooms_snow.tres") if snowy else material)
		ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("saved ", models.size(), " models")
	quit()


func texture(name: String) -> Texture2D:
	var image := Image.load_from_file(ProjectSettings.globalize_path(HERE + name + ".png"))
	image.convert(Image.FORMAT_RGBA8)
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	return ResourceLoader.load(OUT + name + ".res", "", ResourceLoader.CACHE_MODE_REPLACE)
