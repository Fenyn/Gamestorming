extends "dirt.gd"
## The finished pieces for the ward's trades: how they are painted and saved. gutter.gd, signs.gd, wares.gd and tannery.gd hold the shapes.
##   python draw_trades.py, then Godot --headless --path <project> -s wares.gd


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	regions = JSON.parse_string(FileAccess.get_file_as_string(here + "regions.json"))
	mine = JSON.parse_string(FileAccess.get_file_as_string(here + "regions_trades.json"))
	regions.merge(mine)
	lit = ResourceLoader.load(out + "street.tres")
	shining = ResourceLoader.load(out + "street_glow.tres")
	ResourceSaver.save(ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(here + "atlas_trades.png"))), out + "atlas_trades.res", ResourceSaver.FLAG_COMPRESS)
	var m: StandardMaterial3D = lit.duplicate()
	m.albedo_texture = ResourceLoader.load(out + "atlas_trades.res")
	m.resource_name = "trades"
	ResourceSaver.save(m, out + "trades.tres")
	skins["trades"] = ResourceLoader.load(out + "trades.tres")
	skin = "trades"
	var list := {}
	works(list)
	for name in list: save(name, list[name])
	quit()


func works(_list: Dictionary) -> void:
	pass


func save(name: String, build: Callable) -> void:
	glow = SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	glows = 0
	super(name, build)


## Flames and embers glow by themselves.
func finish(mesh: ArrayMesh) -> void:
	if glows == 0: return
	glow.index()
	glow.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, shining)


## A flat picture with holes that shows from both sides, `off` in front of its middle.
func cutout(region: String, middle: Vector3) -> void:
	var s := Vector2(regions[region][2], regions[region][3]) / PPM
	picture(middle + Vector3(-s.x / 2, s.y / 2, 0), Vector3(s.x, 0, 0), Vector3(0, -s.y, 0), region)


## Leaves, splinters and shreds that lie flat about a point.
func scraps(c: Vector3, r: float, count: int) -> void:
	for i in count:
		var p := c + Vector3(rnd.randf_range(-r, r), 0.006 * (i % 3), rnd.randf_range(-r, r) * 0.6)
		var kind: String = ["refuse", "wash_rag", "timber_b", "muck", "sacking"][i % 5]
		var s := rnd.randf_range(0.04, 0.09)
		at(p, block.bind(Vector3(-s, -0.01, -s * 0.45), Vector3(s, 0.014, s * 0.45), kind, 0.0, 0.014), Vector3(rnd.randf_range(-0.15, 0.15), rnd.randf() * TAU, 0))
