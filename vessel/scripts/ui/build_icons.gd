class_name BuildIcons
extends Node
## Thumbnails for the build bar. Each machine's own scene is drawn once into a small transparent
## SubViewport from the front-right, so the icon always matches the placed piece. Belts, pipes and
## room upgrades have no scene and get a stand-in model built here.

const SIZE: int = 160
const VIEW_DIR: Vector3 = Vector3(0.8, 0.65, -1.0)
const COPPER: Color = Color(0.72, 0.42, 0.2)
const GLASS: Color = Color(0.62, 0.85, 0.92, 0.55)
const WOOD: Color = Color(0.5, 0.35, 0.21)
const STONE: Color = Color(0.5, 0.47, 0.42)

var _icons: Dictionary = {}  # StringName -> Texture2D


func icon(id: StringName) -> Texture2D:
	return _icons.get(id) as Texture2D


func build(data: GameData) -> void:
	for id: StringName in data.machines:
		var def: MachineDef = data.machines[id] as MachineDef
		if def.placeable and def.scene != null:
			_icons[id] = _render(def.scene.instantiate() as Node3D, Vector3(def.footprint))
	for id: StringName in data.links:
		_icons[id] = _render(_link_model(data.links[id] as LinkDef), Vector3(1.2, 0.4, 0.6))
	for id: StringName in data.upgrades:
		_icons[id] = _render(_room_model(data.upgrades[id] as UpgradeDef), Vector3(1.4, 1.6, 1.0))


func _render(model: Node3D, extent: Vector3) -> Texture2D:
	var sv: SubViewport = SubViewport.new()
	sv.size = Vector2i(SIZE, SIZE)
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.95, 0.88)
	env.ambient_light_energy = 0.55
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	sv.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_energy = 1.3
	sun.rotation = Vector3(deg_to_rad(-50.0), deg_to_rad(150.0), 0.0)
	sv.add_child(sun)
	sv.add_child(model)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = extent.length() * 0.92
	var centre: Vector3 = Vector3(0.0, extent.y * 0.5, 0.0)
	sv.add_child(cam)
	var eye: Vector3 = centre + VIEW_DIR.normalized() * (extent.length() + 4.0)
	cam.transform = Transform3D(Basis.looking_at(centre - eye), eye)
	add_child(sv)
	return sv.get_texture()


func _link_model(def: LinkDef) -> Node3D:
	var root: Node3D = Node3D.new()
	if def.kind == LinkDef.Kind.BELT:
		root.add_child(_mesh(_box(Vector3(1.4, 0.06, 0.4)), WOOD, Vector3(0.0, 0.2, 0.0)))
		for x: float in [-0.6, 0.6]:
			root.add_child(_mesh(_box(Vector3(0.08, 0.2, 0.4)), WOOD.darkened(0.3), Vector3(x, 0.1, 0.0)))
		return root
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = 0.1
	tube.bottom_radius = 0.1
	tube.height = 1.4
	var pipe: MeshInstance3D = _mesh(tube, GLASS if def.glass else COPPER, Vector3(0.0, 0.2, 0.0))
	pipe.rotation.z = PI / 2.0
	root.add_child(pipe)
	for x: float in [-0.55, 0.55]:
		var flange: CylinderMesh = CylinderMesh.new()
		flange.top_radius = 0.14
		flange.bottom_radius = 0.14
		flange.height = 0.08
		var f: MeshInstance3D = _mesh(flange, COPPER.darkened(0.2), Vector3(x, 0.2, 0.0))
		f.rotation.z = PI / 2.0
		root.add_child(f)
	return root


## Two posts and a beam, taller for a higher ceiling.
func _room_model(def: UpgradeDef) -> Node3D:
	var root: Node3D = Node3D.new()
	var h: float = 0.9 + 0.25 * float(def.room_height)
	for x: float in [-0.55, 0.55]:
		root.add_child(_mesh(_box(Vector3(0.18, h, 0.18)), STONE, Vector3(x, h * 0.5, 0.0)))
	root.add_child(_mesh(_box(Vector3(1.4, 0.16, 0.3)), WOOD, Vector3(0.0, h + 0.08, 0.0)))
	root.add_child(_mesh(_box(Vector3(1.4, 0.04, 0.8)), STONE.darkened(0.3), Vector3(0.0, 0.02, 0.0)))
	return root


func _box(size: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	return b


func _mesh(mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	return mi
