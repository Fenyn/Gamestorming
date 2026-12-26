extends SceneTree

const OUT_PATH := "res://assets/world/screen_palette.tres"

const BOXES := [
	[0, "floor", "8a8a8a", 0.25],
	[1, "wall", "3a3a44", 2.0],
	[2, "pillar", "5a5a6a", 0.625],
	[3, "channel", "2f6f6f", 0.25],
	[4, "sludge", "6b5a2f", 0.25],
	[5, "bridge", "a0804a", 0.25],
	[7, "road", "7a5c3c", 0.25],
	[8, "paving", "6c6e76", 0.25],
	[9, "rock", "55585e", 1.0],
	[10, "column", "9a9ca4", 2.0],
	[11, "flowers", "b05a78", 0.25],
]
const RAMP_ID := 6
const RAMP_COLOR := "b0a070"
const RAMP_RISE := 0.5


func _initialize() -> void:
	var library := MeshLibrary.new()
	for box in BOXES:
		var height: float = box[3]
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.0, height, 1.0)
		mesh.material = _material(box[2])
		_add_item(library, box[0], box[1], mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.5, 0.0)))
	_add_item(library, RAMP_ID, "ramp", _wedge(_material(RAMP_COLOR)), Transform3D.IDENTITY)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_PATH.get_base_dir()))
	var err := ResourceSaver.save(library, OUT_PATH)
	if err != OK:
		printerr("build_palette: save failed, error %d" % err)
		quit(1)
		return
	print("wrote ", OUT_PATH)
	quit(0)


func _material(hex: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	return material


func _add_item(library: MeshLibrary, id: int, item_name: String, mesh: Mesh, mesh_transform: Transform3D) -> void:
	library.create_item(id)
	library.set_item_name(id, item_name)
	library.set_item_mesh(id, mesh)
	library.set_item_mesh_transform(id, mesh_transform)


func _wedge(material: Material) -> ArrayMesh:
	var a := Vector3(-0.5, 0.0, -0.5)
	var b := Vector3(0.5, 0.0, -0.5)
	var c := Vector3(0.5, 0.0, 0.5)
	var d := Vector3(-0.5, 0.0, 0.5)
	var e := Vector3(-0.5, RAMP_RISE, -0.5)
	var f := Vector3(0.5, RAMP_RISE, -0.5)
	var center := Vector3(0.0, RAMP_RISE / 3.0, 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for tri in [[a, b, c], [a, c, d], [a, f, b], [a, e, f], [e, c, f], [e, d, c], [a, d, e], [b, f, c]]:
		_add_tri(st, tri[0], tri[1], tri[2], center)
	st.generate_normals()
	return st.commit()


func _add_tri(st: SurfaceTool, p: Vector3, q: Vector3, r: Vector3, center: Vector3) -> void:
	var outward := (p + q + r) / 3.0 - center
	if (q - p).cross(r - p).dot(outward) > 0.0:
		var swap := q
		q = r
		r = swap
	st.add_vertex(p)
	st.add_vertex(q)
	st.add_vertex(r)
