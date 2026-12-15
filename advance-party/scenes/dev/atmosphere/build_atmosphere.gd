# Writes the atmosphere scenes. This script is the source of truth for them: change values
# here and rebuild rather than editing the .tscn files.
#
#   Godot --headless --path advance-party -s res://scenes/dev/atmosphere/build_atmosphere.gd
#
# Writes
#   res://scenes/world/atmosphere.tscn         WorldEnvironment, sun, moon light
#   res://scenes/fx/stages/blue_sky.tscn        the Blue sky moment
#   res://scenes/dev/atmosphere/atmo_dev.tscn   ground, props and the atmosphere for captures
#   res://scenes/dev/atmosphere/atmo_capture.tscn
#   res://scenes/dev/atmosphere/atmo_basin.tscn  the atmosphere over scenes/world/basin.tscn, if it loads
extends SceneTree

const SKY_SHADER: String = "res://shaders/sky.gdshader"
const ATMOSPHERE_SCRIPT: String = "res://scripts/world/atmosphere.gd"
const BLUE_SKY_SCRIPT: String = "res://scenes/fx/stages/blue_sky.gd"
const CAPTURE_SCRIPT: String = "res://scenes/dev/atmosphere/atmo_capture.gd"

const ATMOSPHERE_SCENE: String = "res://scenes/world/atmosphere.tscn"
const BLUE_SKY_SCENE: String = "res://scenes/fx/stages/blue_sky.tscn"
const DEV_SCENE: String = "res://scenes/dev/atmosphere/atmo_dev.tscn"
const CAPTURE_SCENE: String = "res://scenes/dev/atmosphere/atmo_capture.tscn"
const BASIN_SCENE: String = "res://scenes/world/basin.tscn"
const BASIN_DEV_SCENE: String = "res://scenes/dev/atmosphere/atmo_basin.tscn"


func _initialize() -> void:
	var ok: bool = true
	ok = _save(_build_atmosphere(), ATMOSPHERE_SCENE) and ok
	ok = _save(_build_blue_sky(), BLUE_SKY_SCENE) and ok
	ok = _save(_build_dev(), DEV_SCENE) and ok
	ok = _save(_build_capture(), CAPTURE_SCENE) and ok
	var basin_dev: Node3D = _build_basin_dev()
	if basin_dev == null:
		print("no basin scene, skipped ", BASIN_DEV_SCENE)
	else:
		ok = _save(basin_dev, BASIN_DEV_SCENE) and ok
	print("build_atmosphere: ", "ok" if ok else "FAILED")
	quit(0 if ok else 1)


func _save(root: Node, path: String) -> bool:
	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(root)
	root.free()
	if err != OK:
		push_error("pack failed for %s: %d" % [path, err])
		return false
	err = ResourceSaver.save(packed, path)
	if err != OK:
		push_error("save failed for %s: %d" % [path, err])
		return false
	print("wrote ", path)
	return true


func _own(node: Node, owner_node: Node) -> void:
	node.owner = owner_node
	for child: Node in node.get_children():
		_own(child, owner_node)


func _build_atmosphere() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Atmosphere"
	root.set_script(load(ATMOSPHERE_SCRIPT))

	var sky_mat: ShaderMaterial = ShaderMaterial.new()
	sky_mat.shader = load(SKY_SHADER) as Shader
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0

	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.4
	env.glow_hdr_scale = 2.0
	env.set("glow_levels/1", 0.0)
	env.set("glow_levels/2", 0.8)
	env.set("glow_levels/3", 1.0)
	env.set("glow_levels/4", 0.6)
	env.set("glow_levels/5", 0.35)
	env.set("glow_levels/6", 0.0)
	env.set("glow_levels/7", 0.0)

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.002
	env.fog_aerial_perspective = 1.0
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.0
	env.fog_height = 6.0
	env.fog_height_density = 0.0

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 96.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.9

	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.6
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.35

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	root.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 180.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.light_volumetric_fog_energy = 1.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	# atmosphere.gd explains why the sun has no angular size
	sun.light_angular_distance = 0.0
	sun.rotation_degrees = Vector3(-50.0, 0.0, 0.0)
	root.add_child(sun)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 70.0
	moon.directional_shadow_blend_splits = true
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.light_specular = 0.35
	moon.light_volumetric_fog_energy = 0.6
	moon.shadow_opacity = 0.85
	moon.rotation_degrees = Vector3(-40.0, 180.0, 0.0)
	moon.visible = false
	root.add_child(moon)

	_own(world_env, root)
	_own(sun, root)
	_own(moon, root)
	return root


func _build_blue_sky() -> Node:
	var root: Node = Node.new()
	root.name = "BlueSky"
	root.set_script(load(BLUE_SKY_SCRIPT))
	root.set("needs_daylight", true)
	root.set("duration", 15.0)
	root.set("sting_time", 0.5)
	return root


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


func _box(parent: Node3D, owner_node: Node, label: String, size: Vector3, pos: Vector3, yaw_deg: float, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos + Vector3(0.0, size.y * 0.5, 0.0)
	mi.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(mi)
	mi.owner = owner_node
	return mi


func _cylinder(parent: Node3D, owner_node: Node, label: String, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos + Vector3(0.0, height * 0.5, 0.0)
	parent.add_child(mi)
	mi.owner = owner_node
	return mi


func _blob(parent: Node3D, owner_node: Node, label: String, scale: Vector3, pos: Vector3, yaw_deg: float, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	mi.scale = scale
	parent.add_child(mi)
	mi.owner = owner_node
	return mi


func _ground_material() -> StandardMaterial3D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	noise.seed = 7
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([Color(0.36, 0.22, 0.15), Color(0.52, 0.34, 0.23), Color(0.62, 0.44, 0.31)])
	var albedo: NoiseTexture2D = NoiseTexture2D.new()
	albedo.width = 512
	albedo.height = 512
	albedo.seamless = true
	albedo.noise = noise
	albedo.color_ramp = ramp
	albedo.generate_mipmaps = true

	var bump_noise: FastNoiseLite = FastNoiseLite.new()
	bump_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	bump_noise.frequency = 0.03
	bump_noise.fractal_octaves = 3
	bump_noise.seed = 3
	var normal: NoiseTexture2D = NoiseTexture2D.new()
	normal.width = 512
	normal.height = 512
	normal.seamless = true
	normal.as_normal_map = true
	normal.bump_strength = 6.0
	normal.noise = bump_noise
	normal.generate_mipmaps = true

	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = albedo
	m.normal_enabled = true
	m.normal_texture = normal
	m.normal_scale = 0.8
	m.roughness = 0.95
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.12, 0.12, 0.12)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _build_dev() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "AtmoDev"

	var atmo_scene: PackedScene = load(ATMOSPHERE_SCENE) as PackedScene
	var atmo: Node = atmo_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	atmo.name = "Atmosphere"
	root.add_child(atmo)
	atmo.owner = root

	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "Ground"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(4000.0, 4000.0)
	plane.material = _ground_material()
	ground.mesh = plane
	root.add_child(ground)
	ground.owner = root

	var props: Node3D = Node3D.new()
	props.name = "Props"
	root.add_child(props)
	props.owner = root

	var white: StandardMaterial3D = _mat(Color(0.86, 0.86, 0.84), 0.55, 0.0)
	var orange: StandardMaterial3D = _mat(Color(0.95, 0.42, 0.10), 0.5, 0.0)
	var grey: StandardMaterial3D = _mat(Color(0.35, 0.36, 0.38), 0.4, 0.6)
	var basalt: StandardMaterial3D = _mat(Color(0.16, 0.13, 0.12), 0.9, 0.0)
	var rim_rock: StandardMaterial3D = _mat(Color(0.46, 0.30, 0.20), 0.95, 0.0)

	# lander stand-in, south of the camera
	_box(props, root, "LanderBase", Vector3(5.0, 1.2, 5.0), Vector3(0.0, 0.0, 14.0), 0.0, grey)
	_cylinder(props, root, "LanderHull", 1.9, 4.2, Vector3(0.0, 1.2, 14.0), white)
	_cylinder(props, root, "LanderBand", 1.95, 0.5, Vector3(0.0, 3.2, 14.0), orange)
	# machines in a loose ring
	_box(props, root, "Smelter", Vector3(2.0, 2.0, 2.0), Vector3(7.0, 0.0, 9.0), 15.0, white)
	_box(props, root, "SmelterTop", Vector3(2.05, 0.3, 2.05), Vector3(7.0, 2.0, 9.0), 15.0, orange)
	_box(props, root, "Assembler", Vector3(3.0, 2.4, 3.0), Vector3(-8.0, 0.0, 10.0), -20.0, white)
	_box(props, root, "Lab", Vector3(3.0, 3.0, 3.0), Vector3(10.0, 0.0, -6.0), 40.0, white)
	_box(props, root, "LabTop", Vector3(3.05, 0.4, 3.05), Vector3(10.0, 3.0, -6.0), 40.0, orange)
	_box(props, root, "Oven", Vector3(3.0, 2.0, 3.0), Vector3(-11.0, 0.0, -4.0), 10.0, grey)
	_box(props, root, "Crate", Vector3(1.0, 1.0, 1.0), Vector3(3.0, 0.0, 6.0), 30.0, orange)
	_box(props, root, "Panel", Vector3(2.0, 0.12, 2.0), Vector3(-4.0, 0.8, 6.5), 0.0, grey)
	_cylinder(props, root, "PanelPost", 0.08, 0.8, Vector3(-4.0, 0.0, 6.5), grey)
	# tall shapes for long shadows
	_cylinder(props, root, "Mast", 0.18, 18.0, Vector3(4.0, 0.0, 22.0), white)
	_box(props, root, "Tower", Vector3(2.5, 9.0, 2.5), Vector3(-16.0, 0.0, 20.0), 0.0, white)
	_cylinder(props, root, "Turbine", 0.35, 12.0, Vector3(16.0, 0.0, 16.0), white)
	_box(props, root, "PoleA", Vector3(0.2, 4.0, 0.2), Vector3(-3.0, 0.0, -10.0), 0.0, grey)
	_box(props, root, "PoleB", Vector3(0.2, 4.0, 0.2), Vector3(13.0, 0.0, 3.0), 0.0, grey)
	_box(props, root, "PoleC", Vector3(0.2, 4.0, 0.2), Vector3(-14.0, 0.0, 6.0), 0.0, grey)
	# rocks
	_blob(props, root, "RockA", Vector3(1.6, 0.9, 1.2), Vector3(-6.0, 0.2, 18.0), 20.0, basalt)
	_blob(props, root, "RockB", Vector3(0.8, 0.5, 0.7), Vector3(5.0, 0.1, 4.0), 70.0, basalt)
	_blob(props, root, "RockC", Vector3(2.4, 1.3, 1.8), Vector3(22.0, 0.3, -12.0), 10.0, basalt)
	_blob(props, root, "RockD", Vector3(1.2, 0.7, 1.4), Vector3(-20.0, 0.1, -14.0), 45.0, basalt)
	# a stretch of crater rim to the north-east, leaving the south and west horizon open
	_blob(props, root, "RimA", Vector3(55.0, 24.0, 30.0), Vector3(135.0, -2.0, -20.0), 80.0, rim_rock)
	_blob(props, root, "RimB", Vector3(60.0, 27.0, 30.0), Vector3(110.0, -2.0, -80.0), 55.0, rim_rock)
	_blob(props, root, "RimC", Vector3(60.0, 22.0, 30.0), Vector3(60.0, -2.0, -122.0), 25.0, rim_rock)
	_blob(props, root, "RimD", Vector3(55.0, 25.0, 30.0), Vector3(-5.0, -2.0, -135.0), 0.0, rim_rock)

	var cam: Camera3D = Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0.0, 1.7, 0.0)
	cam.fov = 70.0
	cam.far = 4000.0
	cam.current = true
	root.add_child(cam)
	cam.owner = root
	return root


## The atmosphere over the real terrain, when the basin scene exists and loads.
func _build_basin_dev() -> Node3D:
	if not ResourceLoader.exists(BASIN_SCENE):
		return null
	var basin_scene: PackedScene = load(BASIN_SCENE) as PackedScene
	if basin_scene == null:
		return null
	var root: Node3D = Node3D.new()
	root.name = "AtmoBasin"
	var atmo: Node = (load(ATMOSPHERE_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	atmo.name = "Atmosphere"
	root.add_child(atmo)
	atmo.owner = root
	var basin: Node = basin_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	basin.name = "Basin"
	root.add_child(basin)
	basin.owner = root
	var cam: Camera3D = Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 70.0
	cam.far = 4000.0
	cam.current = true
	root.add_child(cam)
	cam.owner = root
	return root


func _build_capture() -> Node:
	var root: Node = Node.new()
	root.name = "AtmoCapture"
	root.set_script(load(CAPTURE_SCRIPT))
	return root
