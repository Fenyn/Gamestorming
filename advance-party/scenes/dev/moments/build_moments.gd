# Writes the Clouds, Thaw and First rain moments and the weather effects they use. This script is
# the source of truth for those scenes: change values here and rebuild rather than editing the
# .tscn files.
#
#   Godot --headless --path advance-party -s res://scenes/dev/moments/build_moments.gd
#
# Writes
#   res://scenes/fx/weather/vapour_noise.tres     noise that breaks up every vapour puff
#   res://scenes/fx/weather/dry_ice_jet.tscn      one vent: column, core and low plume
#   res://scenes/fx/weather/dry_ice_ground.tscn   cold vapour spreading over one patch
#   res://scenes/fx/weather/rain.tscn             drops, splashes and the ground they hit
#   res://scenes/fx/stages/clouds.tscn, thaw.tscn, first_rain.tscn
#   res://scenes/dev/moments/moments_basin.tscn   atmosphere, basin, camera and lamp for captures
#   res://scenes/dev/moments/moments_capture.tscn
extends SceneTree

const VAPOUR_SHADER: String = "res://scenes/fx/weather/vapour.gdshader"
const MIST_SHADER: String = "res://scenes/fx/weather/thaw_mist.gdshader"
const RAIN_SHADER: String = "res://scenes/fx/weather/rain_streak.gdshader"
const DROP_SHADER: String = "res://scenes/fx/weather/rain_drop.gdshader"
const VENT_SCRIPT: String = "res://scenes/fx/weather/vapour_vent.gd"
const RAIN_SCRIPT: String = "res://scenes/fx/weather/rain.gd"
const DRY_ICE_VIEW_SCRIPT: String = "res://scripts/world/dry_ice_view.gd"
const CLOUDS_SCRIPT: String = "res://scenes/fx/stages/clouds.gd"
const THAW_SCRIPT: String = "res://scenes/fx/stages/thaw.gd"
const FIRST_RAIN_SCRIPT: String = "res://scenes/fx/stages/first_rain.gd"
const CAPTURE_SCRIPT: String = "res://scenes/dev/moments/moments_capture.gd"
const TERRAIN_MATERIAL: String = "res://shaders/terrain_material.tres"
const ATMOSPHERE_SCENE: String = "res://scenes/world/atmosphere.tscn"
const BASIN_SCENE: String = "res://scenes/world/basin.tscn"

const NOISE_PATH: String = "res://scenes/fx/weather/vapour_noise.tres"
const JET_SCENE: String = "res://scenes/fx/weather/dry_ice_jet.tscn"
const GROUND_SCENE: String = "res://scenes/fx/weather/dry_ice_ground.tscn"
const RAIN_SCENE: String = "res://scenes/fx/weather/rain.tscn"
const CLOUDS_SCENE: String = "res://scenes/fx/stages/clouds.tscn"
const THAW_SCENE: String = "res://scenes/fx/stages/thaw.tscn"
const FIRST_RAIN_SCENE: String = "res://scenes/fx/stages/first_rain.tscn"
const BASIN_DEV_SCENE: String = "res://scenes/dev/moments/moments_basin.tscn"
const CAPTURE_SCENE: String = "res://scenes/dev/moments/moments_capture.tscn"

# Wind over the basin, as the terrain's wind_dir. Vapour drifts and rain slants along it.
const WIND: Vector3 = Vector3(0.8, 0.0, 0.6)

# Palette shared by every vapour layer.
const VAPOUR_WHITE: Color = Color(0.93, 0.94, 0.96)
const VAPOUR_COLD: Color = Color(0.86, 0.9, 0.96)
const VAPOUR_WARM: Color = Color(1.0, 0.97, 0.93)
const RAIN_GREY: Color = Color(0.74, 0.79, 0.86)

var _noise: NoiseTexture2D = null


func _initialize() -> void:
	var ok: bool = true
	_noise = _build_noise()
	ok = _save_resource(_noise, NOISE_PATH) and ok
	_noise = load(NOISE_PATH) as NoiseTexture2D
	ok = _save(_build_jet(), JET_SCENE) and ok
	ok = _save(_build_ground(), GROUND_SCENE) and ok
	ok = _save(_build_rain(), RAIN_SCENE) and ok
	ok = _save(_build_clouds(), CLOUDS_SCENE) and ok
	ok = _save(_build_thaw(), THAW_SCENE) and ok
	ok = _save(_build_first_rain(), FIRST_RAIN_SCENE) and ok
	ok = _save(_build_basin_dev(), BASIN_DEV_SCENE) and ok
	ok = _save(_build_capture(), CAPTURE_SCENE) and ok
	print("build_moments: ", "ok" if ok else "FAILED")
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


func _save_resource(res: Resource, path: String) -> bool:
	var err: Error = ResourceSaver.save(res, path)
	if err != OK:
		push_error("save failed for %s: %d" % [path, err])
		return false
	print("wrote ", path)
	return true


func _own(node: Node, owner_node: Node) -> void:
	if node != owner_node:
		node.owner = owner_node
	for child: Node in node.get_children():
		if child.scene_file_path.is_empty():
			_own(child, owner_node)
		else:
			child.owner = owner_node


# --- resources --------------------------------------------------------------------------

func _build_noise() -> NoiseTexture2D:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4
	n.fractal_gain = 0.55
	n.seed = 23
	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.normalize = true
	tex.generate_mipmaps = true
	tex.noise = n
	return tex


func _curve(points: Array[Vector2], max_value: float) -> CurveTexture:
	var c: Curve = Curve.new()
	c.min_value = 0.0
	c.max_value = max_value
	for p: Vector2 in points:
		c.add_point(p, 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	var tex: CurveTexture = CurveTexture.new()
	tex.texture_mode = CurveTexture.TEXTURE_MODE_RGB
	tex.width = 128
	tex.curve = c
	return tex


func _ramp(offsets: Array[float], colors: Array[Color]) -> GradientTexture1D:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	var tex: GradientTexture1D = GradientTexture1D.new()
	tex.width = 128
	tex.gradient = g
	return tex


func _vapour_material(tint: Color, opacity: float, noise_scale: float, noise_cut: float, soft: float, backlight: float, priority: int) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(VAPOUR_SHADER) as Shader
	m.set_shader_parameter(&"albedo", tint)
	m.set_shader_parameter(&"shape_noise", _noise)
	m.set_shader_parameter(&"noise_scale", noise_scale)
	m.set_shader_parameter(&"noise_cut", noise_cut)
	m.set_shader_parameter(&"edge_soft", 0.35)
	m.set_shader_parameter(&"opacity", opacity)
	m.set_shader_parameter(&"roundness", 0.7)
	m.set_shader_parameter(&"backlight", backlight)
	m.set_shader_parameter(&"soft_distance", soft)
	m.set_shader_parameter(&"near_fade_start", 0.4)
	m.set_shader_parameter(&"near_fade_end", 2.5)
	m.set_shader_parameter(&"churn_speed", 0.02)
	m.render_priority = priority
	return m


func _rain_material(opacity: float, glow: float, far_start: float, far_end: float, taper: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(RAIN_SHADER) as Shader
	m.set_shader_parameter(&"albedo", RAIN_GREY)
	m.set_shader_parameter(&"opacity", opacity)
	m.set_shader_parameter(&"glow", glow)
	m.set_shader_parameter(&"backlight", 0.6)
	m.set_shader_parameter(&"roughness", 0.25)
	m.set_shader_parameter(&"near_fade_start", 0.8)
	m.set_shader_parameter(&"near_fade_end", 2.6)
	m.set_shader_parameter(&"far_fade_start", far_start)
	m.set_shader_parameter(&"far_fade_end", far_end)
	m.set_shader_parameter(&"taper", taper)
	return m


func _quad(size: Vector2, mat: Material) -> QuadMesh:
	var q: QuadMesh = QuadMesh.new()
	q.size = size
	q.material = mat
	return q


func _layer(label: String, amount: int, lifetime: float, mesh: Mesh, proc: Material, align: GPUParticles3D.TransformAlign, aabb: AABB) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = label
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emitting = false
	p.transform_align = align
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.process_material = proc
	p.draw_pass_1 = mesh
	p.visibility_aabb = aabb
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# --- dry ice vents ----------------------------------------------------------------------

func _build_jet() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DryIceJet"
	root.set_script(load(VENT_SCRIPT))
	var aabb: AABB = AABB(Vector3(-40.0, -2.0, -40.0), Vector3(80.0, 60.0, 80.0))
	var drift: Vector3 = WIND * 2.6 + Vector3(0.0, 0.6, 0.0)

	# Column: the body of the jet. Fast off the vent, slowed hard by drag so it piles up into a
	# billowing head, then carried off downwind once the drag lets go.
	var col: ParticleProcessMaterial = ParticleProcessMaterial.new()
	col.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	col.emission_sphere_radius = 0.5
	col.direction = Vector3.UP
	col.spread = 8.0
	col.initial_velocity_min = 12.5
	col.initial_velocity_max = 16.0
	col.gravity = drift
	col.damping_min = 3.6
	col.damping_max = 4.4
	col.damping_curve = _curve([Vector2(0.0, 1.0), Vector2(0.35, 0.8), Vector2(0.6, 0.06), Vector2(1.0, 0.03)], 1.0)
	col.scale_min = 2.4
	col.scale_max = 3.8
	col.scale_curve = _curve([Vector2(0.0, 0.3), Vector2(0.12, 0.65), Vector2(0.45, 1.7), Vector2(1.0, 3.4)], 4.0)
	col.angle_min = -180.0
	col.angle_max = 180.0
	col.angular_velocity_min = -15.0
	col.angular_velocity_max = 15.0
	col.lifetime_randomness = 0.45
	col.color_ramp = _ramp([0.0, 0.06, 0.35, 0.7, 1.0], [Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(0.98, 0.98, 0.99, 0.95), Color(0.94, 0.95, 0.96, 0.55), Color(0.9, 0.91, 0.93, 0.0)])
	var column: GPUParticles3D = _layer("Column", 90, 5.5, _quad(Vector2(1.0, 1.0), _vapour_material(VAPOUR_WHITE, 0.9, 0.3, 0.6, 1.2, 0.35, 1)), col, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD, aabb)
	column.set_meta(&"force_range", Vector2(0.3, 0.7))
	column.set_meta(&"speed_range", Vector2(0.55, 1.0))
	root.add_child(column)

	# Head: big slow puffs where the column stalls, spreading out and drifting downwind, so the
	# jet ends in a billow and not a rounded tip. Fades out first when the eruption settles.
	var hd: ParticleProcessMaterial = ParticleProcessMaterial.new()
	hd.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	hd.emission_sphere_radius = 2.5
	hd.emission_shape_offset = Vector3(0.0, 22.0, 0.0) + WIND * 4.0
	hd.direction = Vector3.UP
	hd.spread = 75.0
	hd.initial_velocity_min = 0.6
	hd.initial_velocity_max = 1.8
	hd.gravity = WIND * 1.6 + Vector3(0.0, 0.25, 0.0)
	hd.damping_min = 0.2
	hd.damping_max = 0.3
	hd.scale_min = 4.5
	hd.scale_max = 6.5
	hd.scale_curve = _curve([Vector2(0.0, 0.5), Vector2(0.4, 1.2), Vector2(1.0, 1.8)], 2.0)
	hd.angle_min = -180.0
	hd.angle_max = 180.0
	hd.angular_velocity_min = -8.0
	hd.angular_velocity_max = 8.0
	hd.lifetime_randomness = 0.3
	hd.color_ramp = _ramp([0.0, 0.25, 0.6, 1.0], [Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85), Color(0.96, 0.97, 0.98, 0.55), Color(0.93, 0.94, 0.95, 0.0)])
	var head: GPUParticles3D = _layer("Head", 28, 5.0, _quad(Vector2(1.0, 1.0), _vapour_material(VAPOUR_WHITE, 0.85, 0.3, 0.6, 1.5, 0.35, 1)), hd, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD, aabb)
	head.set_meta(&"force_range", Vector2(0.6, 0.95))
	root.add_child(head)

	# Core: a narrow fast streak at the foot of the jet, so the column has a hard base.
	var core_p: ParticleProcessMaterial = ParticleProcessMaterial.new()
	core_p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	core_p.emission_sphere_radius = 0.2
	core_p.direction = Vector3.UP
	core_p.spread = 3.0
	core_p.initial_velocity_min = 16.0
	core_p.initial_velocity_max = 20.0
	core_p.damping_min = 6.0
	core_p.damping_max = 6.0
	core_p.scale_min = 0.9
	core_p.scale_max = 1.4
	core_p.scale_curve = _curve([Vector2(0.0, 0.5), Vector2(1.0, 1.6)], 2.0)
	core_p.angle_min = -180.0
	core_p.angle_max = 180.0
	core_p.color_ramp = _ramp([0.0, 0.1, 1.0], [Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	var core: GPUParticles3D = _layer("Core", 36, 0.9, _quad(Vector2(1.0, 2.2), _vapour_material(VAPOUR_WHITE, 0.85, 0.3, 0.5, 0.6, 0.35, 2)), core_p, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY, aabb)
	core.set_meta(&"force_range", Vector2(0.45, 0.8))
	core.set_meta(&"speed_range", Vector2(0.6, 1.0))
	root.add_child(core)

	# Plume: the low steady vent left after the eruption, and the first breath before it.
	var pl: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pl.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pl.emission_sphere_radius = 0.3
	pl.direction = Vector3.UP
	pl.spread = 12.0
	pl.initial_velocity_min = 1.2
	pl.initial_velocity_max = 2.4
	pl.gravity = WIND * 0.45 + Vector3(0.0, 0.35, 0.0)
	pl.damping_min = 0.2
	pl.damping_max = 0.3
	pl.scale_min = 0.7
	pl.scale_max = 1.2
	pl.scale_curve = _curve([Vector2(0.0, 0.4), Vector2(0.3, 1.2), Vector2(1.0, 2.8)], 3.0)
	pl.angle_min = -180.0
	pl.angle_max = 180.0
	pl.angular_velocity_min = -20.0
	pl.angular_velocity_max = 20.0
	pl.lifetime_randomness = 0.25
	pl.color_ramp = _ramp([0.0, 0.12, 0.5, 1.0], [Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.7), Color(0.97, 0.97, 0.98, 0.45), Color(0.93, 0.94, 0.95, 0.0)])
	var plume: GPUParticles3D = _layer("Plume", 22, 4.0, _quad(Vector2(1.0, 1.0), _vapour_material(VAPOUR_WHITE, 0.75, 0.3, 0.6, 0.8, 0.35, 0)), pl, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD, aabb)
	plume.set_meta(&"force_range", Vector2(0.02, 0.15))
	root.add_child(plume)

	_own(root, root)
	return root


func _build_ground() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DryIceGround"
	root.set_script(load(VENT_SCRIPT))
	var p: ParticleProcessMaterial = ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 4.0
	p.emission_ring_inner_radius = 0.8
	p.emission_ring_height = 0.2
	p.emission_shape_offset = Vector3(0.0, 0.5, 0.0)
	p.direction = Vector3(1.0, 0.0, 0.0)
	p.spread = 180.0
	p.flatness = 1.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.radial_accel_min = 0.3
	p.radial_accel_max = 0.55
	p.gravity = WIND * 0.35
	p.damping_min = 0.15
	p.damping_max = 0.2
	p.scale_min = 3.0
	p.scale_max = 4.8
	p.scale_curve = _curve([Vector2(0.0, 0.4), Vector2(0.3, 1.0), Vector2(1.0, 2.4)], 3.0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -6.0
	p.angular_velocity_max = 6.0
	p.lifetime_randomness = 0.3
	p.color_ramp = _ramp([0.0, 0.12, 0.6, 1.0], [Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(0.97, 0.98, 1.0, 0.6), Color(0.95, 0.96, 0.98, 0.0)])
	var aabb: AABB = AABB(Vector3(-30.0, -2.0, -30.0), Vector3(60.0, 12.0, 60.0))
	var spread: GPUParticles3D = _layer("Spread", 70, 7.0, _quad(Vector2(1.0, 0.55), _vapour_material(VAPOUR_COLD, 0.8, 0.3, 0.5, 0.8, 0.25, 0)), p, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD, aabb)
	spread.set_meta(&"force_range", Vector2(0.05, 0.5))
	root.add_child(spread)
	_own(root, root)
	return root


# --- rain -------------------------------------------------------------------------------

## Drops falling along `fall` from a box `extents` wide, `top` metres above the rain node, set
## upwind so the slanted drops cover the camera's column by the time they reach eye height.
func _drop_process(fall: Vector3, slant: float, extents: Vector3, top: float) -> ParticleProcessMaterial:
	var d: ParticleProcessMaterial = ParticleProcessMaterial.new()
	d.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	d.emission_box_extents = extents
	d.emission_shape_offset = Vector3(-WIND.x * slant * top * 0.6, top, -WIND.z * slant * top * 0.6)
	d.direction = fall
	d.spread = 1.5
	d.initial_velocity_min = 10.5
	d.initial_velocity_max = 12.5
	d.gravity = Vector3.ZERO
	d.scale_min = 0.8
	d.scale_max = 1.25
	d.color_ramp = _ramp([0.0, 0.04, 1.0], [Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 1.0)])
	d.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	d.collision_use_scale = false
	return d


func _build_rain() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Rain"
	root.set_script(load(RAIN_SCRIPT))
	var slant: float = tan(deg_to_rad(14.0))
	var fall: Vector3 = Vector3(WIND.x * slant, -1.0, WIND.z * slant).normalized()
	var box_top: float = 12.0

	var aabb: AABB = AABB(Vector3(-26.0, -24.0, -26.0), Vector3(52.0, 44.0, 52.0))

	# Far: fine streaks filling the air out to 19 m, so the rain has depth.
	var d: ParticleProcessMaterial = _drop_process(fall, slant, Vector3(18.0, 0.5, 18.0), box_top)
	var drops: GPUParticles3D = _layer("Drops", 8000, 1.7, _quad(Vector2(0.022, 0.75), _rain_material(0.4, 0.05, 14.0, 19.0, 0.3)), d, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY, aabb)
	drops.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	drops.collision_base_size = 0.02
	drops.set_meta(&"rain_layer", true)
	root.add_child(drops)

	# Near: a dense box round the player. Longer, brighter streaks, and the only layer whose
	# drops splash, so splashes stay within about 12 m.
	var near_top: float = 6.0
	var nd: ShaderMaterial = ShaderMaterial.new()
	nd.shader = load(DROP_SHADER) as Shader
	nd.set_shader_parameter(&"box_extents", Vector3(9.0, 0.4, 9.0))
	nd.set_shader_parameter(&"box_offset", Vector3(-WIND.x * slant * near_top * 0.6, near_top, -WIND.z * slant * near_top * 0.6))
	nd.set_shader_parameter(&"fall_dir", fall)
	nd.set_shader_parameter(&"splash_count", 4)
	var near_look: ShaderMaterial = _rain_material(0.42, 0.08, 7.0, 10.0, 0.3)
	near_look.set_shader_parameter(&"near_fade_start", 0.9)
	near_look.set_shader_parameter(&"near_fade_end", 2.4)
	var near_drops: GPUParticles3D = _layer("NearDrops", 3600, 0.9, _quad(Vector2(0.018, 1.1), near_look), nd, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY, aabb)
	near_drops.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	near_drops.collision_base_size = 0.02
	near_drops.sub_emitter = NodePath("../Splashes")
	near_drops.set_meta(&"rain_layer", true)
	root.add_child(near_drops)

	# Splashes: a crown of droplets thrown up where a near drop lands.
	var s: ParticleProcessMaterial = ParticleProcessMaterial.new()
	s.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	s.direction = Vector3.UP
	s.spread = 40.0
	s.initial_velocity_min = 0.8
	s.initial_velocity_max = 1.8
	s.gravity = Vector3(0.0, -9.0, 0.0)
	s.scale_min = 0.7
	s.scale_max = 1.2
	s.lifetime_randomness = 0.4
	s.color_ramp = _ramp([0.0, 0.35, 1.0], [Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	var splash_look: ShaderMaterial = _rain_material(0.6, 0.08, 5.0, 12.0, 0.25)
	splash_look.set_shader_parameter(&"near_fade_start", 0.5)
	splash_look.set_shader_parameter(&"near_fade_end", 1.2)
	var splashes: GPUParticles3D = _layer("Splashes", 6000, 0.26, _quad(Vector2(0.018, 0.08), splash_look), s, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY, aabb)
	splashes.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	splashes.emitting = true
	root.add_child(splashes)

	var ground: GPUParticlesCollisionHeightField3D = GPUParticlesCollisionHeightField3D.new()
	ground.name = "Ground"
	ground.size = Vector3(40.0, 36.0, 40.0)
	ground.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	ground.follow_camera_enabled = true
	ground.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	ground.visible = false
	root.add_child(ground)
	_own(root, root)
	return root


# --- moments ----------------------------------------------------------------------------

func _build_clouds() -> Node:
	var root: Node = Node.new()
	root.name = "Clouds"
	root.set_script(load(CLOUDS_SCRIPT))
	root.set("needs_daylight", true)
	root.set("duration", 16.0)
	root.set("sting_time", 0.25)
	root.set("patch_starts", PackedFloat32Array([0.25, 1.0, 1.8]))
	root.set("jet_rise", 0.7)
	root.set("settle_start", 0.55)
	root.set("settle_end", 0.85)
	root.set("clouds_start", 0.15)
	root.set("clouds_end", 1.0)
	root.set("clouds_ease", 1.2)
	root.set("steady_force", 0.18)
	root.set("taper_below", 0.1)
	var view: Node = Node.new()
	view.name = "DryIceView"
	view.set_script(load(DRY_ICE_VIEW_SCRIPT))
	view.set("jet_scene", load(JET_SCENE))
	view.set("ground_scene", load(GROUND_SCENE))
	view.set("vent_strengths", PackedFloat32Array([1.0, 0.7, 0.85, 0.6]))
	root.add_child(view)
	_own(root, root)
	return root


func _build_thaw() -> Node:
	var root: Node = Node.new()
	root.name = "Thaw"
	root.set_script(load(THAW_SCRIPT))
	root.set("needs_daylight", true)
	root.set("duration", 18.0)
	root.set("sting_time", 0.125)
	root.set("rumble_time", 5.0)
	root.set("terrain_material", load(TERRAIN_MATERIAL))
	root.set("ground_height", 0.0)
	root.set("hold", 0.04)
	root.set("crater_radius", 125.0)
	root.set("cross_end", 0.75)
	root.set("cross_ease", 1.5)
	root.set("mist_reach", 150.0)
	root.set("mist_fade", 40.0)
	root.set("mist_full_length", 800.0)
	root.set("search_margin", 8.0)

	var proc: ShaderMaterial = ShaderMaterial.new()
	proc.shader = load(MIST_SHADER) as Shader
	proc.set_shader_parameter(&"band_behind", 4.0)
	proc.set_shader_parameter(&"band_ahead", 0.5)
	proc.set_shader_parameter(&"size_min", 2.4)
	proc.set_shader_parameter(&"size_max", 4.6)
	proc.set_shader_parameter(&"grow", 1.6)
	proc.set_shader_parameter(&"rise_min", 0.25)
	proc.set_shader_parameter(&"rise_max", 0.9)
	proc.set_shader_parameter(&"wind", WIND * 0.45)
	proc.set_shader_parameter(&"tint", VAPOUR_WARM)
	proc.set_shader_parameter(&"fade_in", 0.18)
	proc.set_shader_parameter(&"fade_out_from", 0.45)
	var aabb: AABB = AABB(Vector3(-450.0, -20.0, -450.0), Vector3(900.0, 60.0, 900.0))
	# Wispy and see-through: a band of many thin puffs, so no single puff reads as a solid disc.
	var look: ShaderMaterial = _vapour_material(VAPOUR_WARM, 0.3, 0.25, 0.8, 1.5, 0.45, 0)
	look.set_shader_parameter(&"edge_soft", 0.6)
	look.set_shader_parameter(&"near_fade_start", 1.5)
	look.set_shader_parameter(&"near_fade_end", 6.0)
	var mist: GPUParticles3D = _layer("Mist", 2000, 4.5, _quad(Vector2(1.0, 0.45), look), proc, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD, aabb)
	root.add_child(mist)
	_own(root, root)
	return root


func _build_first_rain() -> Node:
	var root: Node = Node.new()
	root.name = "FirstRain"
	root.set_script(load(FIRST_RAIN_SCRIPT))
	root.set("needs_daylight", true)
	root.set("duration", 20.0)
	root.set("sting_time", 4.0)
	root.set("dim_end", 0.5)
	root.set("drops_from", 0.35)
	root.set("rain_ease", 2.0)
	root.set("pond_start", 0.5)
	root.set("pond_ease", 1.0)
	root.set("storm_hold", 150.0)
	root.set("storm_fade", 30.0)
	root.set("shower_at", 330.0)
	root.set("shower_length", 100.0)
	root.set("shower_build", 20.0)
	root.set("shower_clear", 20.0)
	var rain: Node = (load(RAIN_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	rain.name = "Rain"
	root.add_child(rain)
	_own(root, root)
	return root


# --- capture rig --------------------------------------------------------------------------

func _build_basin_dev() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MomentsBasin"
	var atmo: Node = (load(ATMOSPHERE_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	atmo.name = "Atmosphere"
	root.add_child(atmo)
	var basin: Node = (load(BASIN_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	basin.name = "Basin"
	root.add_child(basin)
	var cam: Camera3D = Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 70.0
	cam.far = 4000.0
	cam.current = true
	root.add_child(cam)
	# the helmet lamp, as scenes/player/player.tscn sets it
	var lamp: SpotLight3D = SpotLight3D.new()
	lamp.name = "Lamp"
	lamp.visible = false
	lamp.light_color = Color(1.0, 0.92, 0.78)
	lamp.light_energy = 6.0
	lamp.shadow_enabled = true
	lamp.spot_range = 40.0
	lamp.spot_attenuation = 1.2
	lamp.spot_angle = 35.0
	lamp.spot_angle_attenuation = 2.0
	cam.add_child(lamp)
	var moments: Node = Node.new()
	moments.name = "Moments"
	root.add_child(moments)
	_own(root, root)
	return root


func _build_capture() -> Node:
	var root: Node = Node.new()
	root.name = "MomentsCapture"
	root.set_script(load(CAPTURE_SCRIPT))
	return root
