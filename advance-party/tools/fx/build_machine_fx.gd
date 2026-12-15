extends SceneTree
## Writes the machine effect scenes, scenes/fx/machines/<id>.tscn, that build_machines.gd places at
## each machine's spots. Run before build_machines.gd:
##   godot --headless --path . --script res://tools/fx/build_machine_fx.gd [-- id id ...]
##
## Each node an effect drives carries an `fx_role` (see scenes/fx/machines/machine_fx.gd). Small
## effects stop drawing past NEAR metres; the four terraformer columns draw at any distance.
## Particles start with emitting off: nothing shows until a working machine drives it.

const OUT: String = "res://scenes/fx/machines/"
const SMOKE: String = "res://shaders/machines/fx_smoke.gdshader"
const SPARK: String = "res://shaders/machines/fx_spark.gdshader"
const RING: String = "res://shaders/machines/fx_ring.gdshader"
const SHIMMER: String = "res://shaders/machines/fx_shimmer.gdshader"
const LIT: String = "res://shaders/machines/fx_lit.gdshader"

const NEAR: float = 60.0
## How a terraformer's column holds up from across the basin (fx_smoke far_ uniforms): unchanged
## within 50 m, and by 140 m three times as wide, with most of the thin-air fade lifted and its
## puffs thickened. Near puffs cover the most screen, so a column is drawn narrow up close and the
## width it needs to read far off comes from here.
const FAR_COLUMN: Dictionary = {"far_from": 50.0, "far_grow": 2.2, "far_hold": 0.8, "far_alpha": 2.0}
const BLUEPRINT_BLUE: Color = Color(0.45, 0.8, 1.0)


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for id: String in _ids():
		if only.size() > 0 and not only.has(id):
			continue
		var root: Node3D = call("_fx_" + id) as Node3D
		_save(root, id)
	quit()


func _ids() -> PackedStringArray:
	return PackedStringArray([
		"build_sparks_1", "build_sparks_2", "build_sparks_3", "build_sparks_5", "drill_dust", "stack_smoke",
		"oven_plume", "dust_throw", "steam_plume", "pfc_shimmer", "vent_puff", "vent_puff_small",
		"intake_swirl", "pump_ripple", "lab_beacon", "lab_pulse", "progress_strip", "grow_light",
		"level_band", "condenser_steam", "skirt_shimmer",
	])


# ---------------------------------------------------------------- helpers

func _save(root: Node3D, id: String) -> void:
	for n: Node in root.find_children("*", "", true, false):
		n.owner = root
	var ps: PackedScene = PackedScene.new()
	if ps.pack(root) != OK:
		push_error("pack failed " + id)
	if ResourceSaver.save(ps, OUT + id + ".tscn") != OK:
		push_error("save failed " + id)
	print("built ", id)
	root.free()


func _root(id: String) -> Node3D:
	var r: Node3D = Node3D.new()
	r.name = id.to_pascal_case()
	return r


## Colour over life from (offset, colour) pairs, offsets ascending.
func _ramp(points: Array) -> GradientTexture1D:
	var g: Gradient = Gradient.new()
	var offs: PackedFloat32Array = PackedFloat32Array()
	var cols: PackedColorArray = PackedColorArray()
	for p: Array in points:
		offs.append(float(p[0]))
		cols.append(p[1] as Color)
	g.offsets = offs
	g.colors = cols
	var t: GradientTexture1D = GradientTexture1D.new()
	t.gradient = g
	return t


func _curve(points: Array[Vector2], max_value: float = 1.0) -> CurveTexture:
	var c: Curve = Curve.new()
	c.max_value = max_value
	for p: Vector2 in points:
		c.add_point(p)
	var t: CurveTexture = CurveTexture.new()
	t.curve = c
	return t


func _pm(direction: Vector3, spread: float, v_min: float, v_max: float, gravity: Vector3) -> ParticleProcessMaterial:
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.direction = direction.normalized()
	m.spread = spread
	m.initial_velocity_min = v_min
	m.initial_velocity_max = v_max
	m.gravity = gravity
	return m


func _sphere(m: ParticleProcessMaterial, radius: float) -> void:
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = radius


func _shader(path: String, params: Dictionary) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(path) as Shader
	for k: String in params.keys():
		m.set_shader_parameter(StringName(k), params[k])
	return m


func _quad(mat: Material, size: Vector2 = Vector2.ONE) -> QuadMesh:
	var q: QuadMesh = QuadMesh.new()
	q.size = size
	q.material = mat
	return q


## `prim` as an ArrayMesh with its material, for a MeshInstance3D: tools that read a machine's
## triangles (the audit, the machine check) take ArrayMesh surfaces.
func _baked(prim: PrimitiveMesh) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, prim.get_mesh_arrays())
	out.surface_set_material(0, prim.material)
	return out


## A particle emitter, not emitting. `far` keeps it drawing past NEAR metres.
func _emitter(node_name: String, role: String, amount: int, lifetime: float, pm: ParticleProcessMaterial, mesh: Mesh, far: bool, box: AABB) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = lifetime
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = box
	if not far:
		p.visibility_range_end = NEAR
		p.visibility_range_end_margin = 4.0
	p.set_meta(&"fx_role", role)
	return p


func _smoke(tint: Color, opacity: float, extra: Dictionary = {}) -> ShaderMaterial:
	var params: Dictionary = {"tint": tint, "opacity": opacity}
	params.merge(extra, true)
	return _shader(SMOKE, params)


func _fade_ramp(peak: float, peak_at: float = 0.12, mid: float = -1.0) -> GradientTexture1D:
	var pts: Array = [[0.0, Color(1, 1, 1, 0)], [peak_at, Color(1, 1, 1, peak)]]
	if mid >= 0.0:
		pts.append([0.5, Color(1, 1, 1, mid)])
	pts.append([1.0, Color(1, 1, 1, 0)])
	return _ramp(pts)


# ---------------------------------------------------------------- effects

func _fx_build_sparks_1() -> Node3D:
	return _build_sparks("build_sparks_1", 1)


func _fx_build_sparks_2() -> Node3D:
	return _build_sparks("build_sparks_2", 2)


func _fx_build_sparks_3() -> Node3D:
	return _build_sparks("build_sparks_3", 3)


func _fx_build_sparks_5() -> Node3D:
	return _build_sparks("build_sparks_5", 5)


## Sparks thrown up and out from the rising build line across a `cells` square footprint.
func _build_sparks(id: String, cells: int) -> Node3D:
	var root: Node3D = _root(id)
	var half: float = float(cells) * 0.5 - 0.05
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 75.0, 1.2, 3.0, Vector3(0.0, -7.0, 0.0))
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(half, 0.02, half)
	pm.scale_min = 0.035
	pm.scale_max = 0.07
	pm.scale_curve = _curve([Vector2(0.0, 1.0), Vector2(1.0, 0.0)])
	pm.lifetime_randomness = 0.4
	pm.color_ramp = _ramp([[0.0, Color(1, 1, 1, 1)], [0.4, Color(0.7, 0.9, 1.0, 1)], [1.0, Color(0.35, 0.6, 1.0, 0)]])
	var mat: ShaderMaterial = _shader(SPARK, {"color": BLUEPRINT_BLUE.lerp(Color.WHITE, 0.4), "energy": 6.0})
	var size: float = float(cells) + 4.0
	var p: GPUParticles3D = _emitter("Sparks", "build", 20 * cells, 0.6, pm, _quad(mat), false, AABB(Vector3(-size * 0.5, -2.0, -size * 0.5), Vector3(size, 4.0, size)))
	root.add_child(p)
	return root


## Tan dust and grit kicked up round the drill bit.
func _fx_drill_dust() -> Node3D:
	var root: Node3D = _root("drill_dust")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 80.0, 0.4, 1.2, Vector3(0.0, -0.3, 0.0))
	_sphere(pm, 0.35)
	pm.damping_min = 0.6
	pm.damping_max = 1.0
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	pm.scale_curve = _curve([Vector2(0.0, 0.45), Vector2(1.0, 1.0)])
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.lifetime_randomness = 0.3
	pm.color_ramp = _fade_ramp(0.75, 0.15)
	var mat: ShaderMaterial = _smoke(Color(0.62, 0.46, 0.34), 0.7, {"night_glow": 0.05, "thin_fade": 1.5, "thick_spread": 0.5})
	var dust: GPUParticles3D = _emitter("Dust", "work", 16, 1.8, pm, _quad(mat), false, AABB(Vector3(-3, -1, -3), Vector3(6, 4, 6)))
	dust.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	root.add_child(dust)
	# Chips hop from the bit and fall back to the height they left within their life, so none
	# sinks through the drill's frame or a belt beside it, and none flies past the bit's own cell.
	# Rising at 1.36 to 1.7 m/s under 9.8 they come back down in 0.28 to 0.35 s, under 40 cm out.
	var cp: ParticleProcessMaterial = _pm(Vector3.UP, 25.0, 1.5, 1.7, Vector3(0.0, -9.8, 0.0))
	_sphere(cp, 0.12)
	cp.scale_min = 0.04
	cp.scale_max = 0.07
	cp.scale_curve = _curve([Vector2(0.0, 1.0), Vector2(1.0, 0.5)])
	cp.angular_velocity_min = 200.0
	cp.angular_velocity_max = 400.0
	cp.particle_flag_rotate_y = true
	var rock: StandardMaterial3D = StandardMaterial3D.new()
	rock.albedo_color = Color(0.3, 0.21, 0.16)
	rock.roughness = 1.0
	var chip: BoxMesh = BoxMesh.new()
	chip.size = Vector3.ONE
	chip.material = rock
	var chips: GPUParticles3D = _emitter("Chips", "work", 8, 0.3, cp, chip, false, AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2)))
	chips.transform_align = GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	root.add_child(chips)
	return root


## A thin grey thread from the smelter's stack.
func _fx_stack_smoke() -> Node3D:
	var root: Node3D = _root("stack_smoke")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 6.0, 0.9, 1.3, Vector3.ZERO)
	_sphere(pm, 0.08)
	pm.damping_min = 0.1
	pm.damping_max = 0.2
	pm.scale_min = 0.35
	pm.scale_max = 0.5
	pm.scale_curve = _curve([Vector2(0.0, 0.35), Vector2(1.0, 1.0)])
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.lifetime_randomness = 0.25
	pm.color_ramp = _fade_ramp(0.55, 0.1, 0.35)
	var mat: ShaderMaterial = _smoke(Color(0.46, 0.44, 0.43), 0.75, {"base_glow": Color(1.0, 0.45, 0.15), "base_glow_energy": 0.8, "base_glow_fade": 10.0, "night_glow": 0.08})
	var p: GPUParticles3D = _emitter("Smoke", "work", 10, 3.2, pm, _quad(mat), false, AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6)))
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	root.add_child(p)
	return root


## The regolith oven's exhaust: a warm brown-grey column some 20 m tall, lit from below by the
## fire, with embers at the chimney.
func _fx_oven_plume() -> Node3D:
	var root: Node3D = _root("oven_plume")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 3.0, 2.4, 2.8, Vector3.ZERO)
	_sphere(pm, 0.25)
	pm.damping_min = 0.05
	pm.damping_max = 0.1
	pm.scale_min = 0.72
	pm.scale_max = 0.96
	pm.scale_curve = _curve([Vector2(0.0, 0.6), Vector2(0.35, 1.6), Vector2(1.0, 3.4)], 4.0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -12.0
	pm.angular_velocity_max = 12.0
	pm.lifetime_randomness = 0.2
	pm.color_ramp = _fade_ramp(0.8, 0.06, 0.45)
	var params: Dictionary = {
		"base_glow": Color(1.0, 0.42, 0.12), "base_glow_energy": 2.2, "base_glow_fade": 7.0,
		"night_glow": 0.18, "thin_fade": 2.2, "thick_spread": 0.8, "drift": Vector2(3.0, 1.5),
	}
	params.merge(FAR_COLUMN)
	# The near colour matches the basin's cliffs at noon, so far off the column pales and widens.
	params["far_tint"] = Color(0.95, 0.85, 0.74)
	params["far_tint_mix"] = 0.8
	params["far_grow"] = 3.0
	params["far_alpha"] = 3.0
	var mat: ShaderMaterial = _smoke(Color(0.58, 0.5, 0.44), 0.85, params)
	var col: GPUParticles3D = _emitter("Column", "work", 36, 9.0, pm, _quad(mat), true, AABB(Vector3(-9, -1, -9), Vector3(18, 32, 18)))
	col.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	root.add_child(col)
	var em: ParticleProcessMaterial = _pm(Vector3.UP, 12.0, 1.8, 3.2, Vector3(0.0, -1.5, 0.0))
	_sphere(em, 0.2)
	em.scale_min = 0.05
	em.scale_max = 0.08
	em.lifetime_randomness = 0.4
	em.color_ramp = _ramp([[0.0, Color(1, 0.85, 0.55, 1)], [0.6, Color(1, 0.45, 0.12, 0.9)], [1.0, Color(1, 0.3, 0.08, 0)]])
	var spark: ShaderMaterial = _shader(SPARK, {"color": Color(1.0, 0.6, 0.25), "energy": 5.0})
	var embers: GPUParticles3D = _emitter("Embers", "work", 10, 1.4, em, _quad(spark), false, AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6)))
	embers.visibility_range_end = NEAR * 1.5
	root.add_child(embers)
	return root


## Dark dust thrown forward (-Z) in arcs that land 6 to 8 m out, and the pall it raises there.
func _fx_dust_throw() -> Node3D:
	var root: Node3D = _root("dust_throw")
	var pm: ParticleProcessMaterial = _pm(Vector3(0.0, 0.42, -1.0), 9.0, 6.0, 7.5, Vector3(0.0, -6.5, 0.0))
	_sphere(pm, 0.22)
	pm.damping_min = 0.2
	pm.damping_max = 0.4
	pm.scale_min = 0.2
	pm.scale_max = 0.32
	pm.scale_curve = _curve([Vector2(0.0, 0.6), Vector2(1.0, 1.6)], 2.0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.lifetime_randomness = 0.25
	pm.color_ramp = _ramp([[0.0, Color(1, 1, 1, 0.95)], [0.75, Color(1, 1, 1, 0.8)], [1.0, Color(1, 1, 1, 0)]])
	var dark: ShaderMaterial = _smoke(Color(0.13, 0.11, 0.1), 0.95, {"night_glow": 0.06, "thin_fade": 0.6, "thick_spread": 0.5, "softness": 0.2})
	var throw: GPUParticles3D = _emitter("Throw", "work", 40, 1.25, pm, _quad(dark), true, AABB(Vector3(-3, -3, -12), Vector3(6, 6, 13)))
	throw.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	root.add_child(throw)
	# The dust the throw raises where it lands: the slow puffs hang low over the spot, the fast ones
	# make a dark pall some 15 m tall, which is what reads from across the basin. At night it shows
	# dim brown against the black sky.
	var pm2: ParticleProcessMaterial = _pm(Vector3.UP, 12.0, 1.6, 2.8, Vector3.ZERO)
	pm2.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm2.emission_box_extents = Vector3(1.4, 0.1, 1.6)
	pm2.emission_shape_offset = Vector3(0.0, -0.7, -6.5)
	pm2.damping_min = 0.08
	pm2.damping_max = 0.14
	# Small near by, where the throw and haze already show the work, and grown by far_grow at range:
	# near puffs cover the most screen, so this keeps the pall cheap.
	pm2.scale_min = 0.55
	pm2.scale_max = 0.75
	pm2.scale_curve = _curve([Vector2(0.0, 0.7), Vector2(0.4, 1.6), Vector2(1.0, 3.0)], 3.5)
	pm2.angle_min = -180.0
	pm2.angle_max = 180.0
	pm2.angular_velocity_min = -10.0
	pm2.angular_velocity_max = 10.0
	pm2.lifetime_randomness = 0.2
	pm2.color_ramp = _fade_ramp(0.75, 0.08, 0.45)
	var pall_params: Dictionary = {"night_glow": 1.0, "thin_fade": 2.0, "thick_spread": 0.8, "drift": Vector2(3.0, 1.5)}
	pall_params.merge(FAR_COLUMN)
	pall_params["far_grow"] = 3.5
	pall_params["far_alpha"] = 3.0
	var pall_mat: ShaderMaterial = _smoke(Color(0.24, 0.2, 0.17), 0.9, pall_params)
	var pall: GPUParticles3D = _emitter("Pall", "work", 16, 7.0, pm2, _quad(pall_mat), true, AABB(Vector3(-9, -1, -16), Vector3(18, 24, 18)))
	pall.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	root.add_child(pall)
	return root


## The ice vaporiser's white steam column, some 25 m tall, with puffs at the vent.
func _fx_steam_plume() -> Node3D:
	var root: Node3D = _root("steam_plume")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 4.0, 3.0, 3.6, Vector3.ZERO)
	_sphere(pm, 0.3)
	pm.damping_min = 0.08
	pm.damping_max = 0.14
	pm.scale_min = 0.72
	pm.scale_max = 1.04
	pm.scale_curve = _curve([Vector2(0.0, 0.5), Vector2(0.3, 1.8), Vector2(1.0, 4.0)], 4.5)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -10.0
	pm.angular_velocity_max = 10.0
	pm.lifetime_randomness = 0.2
	pm.color_ramp = _fade_ramp(0.85, 0.05, 0.5)
	var params: Dictionary = {"night_glow": 0.3, "thin_fade": 2.6, "thick_spread": 0.9, "drift": Vector2(3.0, 1.5)}
	params.merge(FAR_COLUMN)
	var mat: ShaderMaterial = _smoke(Color(0.93, 0.96, 1.0), 0.9, params)
	var col: GPUParticles3D = _emitter("Column", "work", 40, 8.0, pm, _quad(mat), true, AABB(Vector3(-10, -1, -10), Vector3(20, 34, 20)))
	col.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	root.add_child(col)
	var vm: ParticleProcessMaterial = _pm(Vector3.UP, 25.0, 1.2, 2.0, Vector3.ZERO)
	_sphere(vm, 0.25)
	vm.damping_min = 0.5
	vm.damping_max = 0.8
	vm.scale_min = 0.3
	vm.scale_max = 0.5
	vm.scale_curve = _curve([Vector2(0.0, 0.4), Vector2(1.0, 1.0)])
	vm.angle_min = -180.0
	vm.angle_max = 180.0
	vm.lifetime_randomness = 0.3
	vm.color_ramp = _fade_ramp(0.7, 0.1)
	var puff_mat: ShaderMaterial = _smoke(Color(0.95, 0.97, 1.0), 0.7, {"night_glow": 0.2})
	var puffs: GPUParticles3D = _emitter("Puffs", "work", 12, 1.2, vm, _quad(puff_mat), false, AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6)))
	root.add_child(puffs)
	return root


## The PFC emitter's column: a faint tall shimmer that bends the sky behind it, faintly violet.
func _fx_pfc_shimmer() -> Node3D:
	var root: Node3D = _root("pfc_shimmer")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 3.0, 3.0, 3.4, Vector3.ZERO)
	_sphere(pm, 0.3)
	pm.damping_min = 0.03
	pm.damping_max = 0.06
	pm.scale_min = 1.0
	pm.scale_max = 1.4
	pm.scale_curve = _curve([Vector2(0.0, 0.6), Vector2(1.0, 4.0)], 4.5)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.lifetime_randomness = 0.2
	pm.color_ramp = _fade_ramp(0.9, 0.08, 0.6)
	var mat: ShaderMaterial = _shader(SHIMMER, {"tint": Color(0.78, 0.62, 1.0), "tint_mix": 0.14, "bend": 0.014, "night_glow": 0.18,
		"far_from": FAR_COLUMN["far_from"], "far_grow": FAR_COLUMN["far_grow"], "far_tint_mix": 0.85})
	var col: GPUParticles3D = _emitter("Column", "work", 26, 10.0, pm, _quad(mat), true, AABB(Vector3(-10, -1, -10), Vector3(20, 40, 20)))
	root.add_child(col)
	return root


func _fx_vent_puff() -> Node3D:
	return _puff("vent_puff", 10, 1.8, Vector2(1.5, 2.4), Vector2(0.35, 0.55), Color(0.86, 0.92, 0.72))


func _fx_vent_puff_small() -> Node3D:
	return _puff("vent_puff_small", 7, 1.4, Vector2(1.0, 1.6), Vector2(0.22, 0.35), Color(0.85, 0.93, 1.0))


## One puff from a vent each time the machine finishes a cycle.
func _puff(id: String, amount: int, lifetime: float, speed: Vector2, size: Vector2, tint: Color) -> Node3D:
	var root: Node3D = _root(id)
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 25.0, speed.x, speed.y, Vector3.ZERO)
	_sphere(pm, 0.15)
	pm.damping_min = 0.8
	pm.damping_max = 1.2
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.scale_curve = _curve([Vector2(0.0, 0.5), Vector2(1.0, 1.6)], 2.0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.lifetime_randomness = 0.3
	pm.color_ramp = _fade_ramp(0.8, 0.08)
	var mat: ShaderMaterial = _smoke(tint, 0.8, {"night_glow": 0.12})
	var p: GPUParticles3D = _emitter("Puff", "cycle", amount, lifetime, pm, _quad(mat), false, AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6)))
	p.one_shot = true
	p.explosiveness = 0.85
	root.add_child(p)
	return root


## Motes of air drawn into the air sampler's intake slot.
func _fx_intake_swirl() -> Node3D:
	var root: Node3D = _root("intake_swirl")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 180.0, 0.0, 0.05, Vector3.ZERO)
	_sphere(pm, 0.55)
	pm.emission_shape_offset = Vector3(0.0, 0.0, -0.2)
	pm.radial_velocity_min = -0.55
	pm.radial_velocity_max = -0.4
	pm.scale_min = 0.03
	pm.scale_max = 0.05
	pm.lifetime_randomness = 0.3
	pm.color_ramp = _ramp([[0.0, Color(1, 1, 1, 0)], [0.3, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]])
	var mat: ShaderMaterial = _shader(SPARK, {"color": Color(0.95, 0.88, 0.75), "energy": 1.6})
	root.add_child(_emitter("Motes", "work", 18, 1.2, pm, _quad(mat), false, AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))))
	return root


## Rings spreading on the water round the pump.
func _fx_pump_ripple() -> Node3D:
	var root: Node3D = _root("pump_ripple")
	# The entity view sets it on the painted water under the pump.
	root.set_meta(&"on_water", true)
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 0.0, 0.0, 0.0, Vector3.ZERO)
	pm.scale_min = 1.7
	pm.scale_max = 1.8
	pm.scale_curve = _curve([Vector2(0.0, 0.55), Vector2(1.0, 1.0)])
	pm.color_ramp = _fade_ramp(0.8, 0.15)
	var mat: ShaderMaterial = _shader(RING, {"color": Color(0.55, 0.8, 1.0), "energy": 1.2, "width": 0.05, "night_boost": 0.6})
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	plane.material = mat
	var p: GPUParticles3D = _emitter("Rings", "work", 3, 2.4, pm, plane, false, AABB(Vector3(-3, -1, -3), Vector3(6, 2, 6)))
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	root.add_child(p)
	return root


## A band on the lab's roof with a bright patch running round it while the lab researches.
func _fx_lab_beacon() -> Node3D:
	var root: Node3D = _root("lab_beacon")
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.2
	cyl.height = 0.12
	cyl.radial_segments = 24
	cyl.rings = 1
	cyl.material = _shader(LIT, {"albedo": Color(0.12, 0.16, 0.2), "glow": Color(0.4, 0.85, 1.0), "energy": 5.0, "mode": 2})
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Band"
	mi.mesh = _baked(cyl)
	mi.position = Vector3(0.0, 0.06, 0.0)
	mi.set_meta(&"fx_role", "lit")
	root.add_child(mi)
	return root


## When a lab finishes its research: a ring of light spreading from the roof and a flash.
func _fx_lab_pulse() -> Node3D:
	var root: Node3D = _root("lab_pulse")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 0.0, 0.0, 0.0, Vector3.ZERO)
	pm.scale_min = 6.0
	pm.scale_max = 6.0
	var xyz: CurveXYZTexture = CurveXYZTexture.new()
	var cx: Curve = Curve.new()
	cx.add_point(Vector2(0.0, 0.25))
	cx.add_point(Vector2(1.0, 1.0))
	var cy: Curve = Curve.new()
	cy.add_point(Vector2(0.0, 0.12))
	cy.add_point(Vector2(1.0, 0.12))
	xyz.curve_x = cx
	xyz.curve_y = cy
	xyz.curve_z = cx
	pm.scale_curve = xyz
	pm.color_ramp = _ramp([[0.0, Color(1, 1, 1, 1)], [0.6, Color(1, 1, 1, 0.6)], [1.0, Color(1, 1, 1, 0)]])
	var shell: CylinderMesh = CylinderMesh.new()
	shell.top_radius = 1.0
	shell.bottom_radius = 1.0
	shell.height = 1.0
	shell.radial_segments = 48
	shell.rings = 1
	shell.cap_top = false
	shell.cap_bottom = false
	shell.material = _shader(RING, {"color": Color(0.5, 0.9, 1.0), "energy": 3.0, "band": true, "night_boost": 0.4})
	var p: GPUParticles3D = _emitter("Ring", "pulse", 1, 1.3, pm, shell, false, AABB(Vector3(-8, -2, -8), Vector3(16, 4, 16)))
	p.one_shot = true
	p.explosiveness = 1.0
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	p.visibility_range_end = NEAR * 2.0
	root.add_child(p)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "Flash"
	light.light_color = Color(0.55, 0.9, 1.0)
	light.light_energy = 4.0
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.6, 0.0)
	light.set_meta(&"fx_role", "pulse")
	root.add_child(light)
	return root


## The assembler's strip: lit from the left as far as the cycle has got.
func _fx_progress_strip() -> Node3D:
	var root: Node3D = _root("progress_strip")
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Strip"
	mi.mesh = _baked(_quad(_shader(LIT, {"albedo": Color(0.12, 0.11, 0.1), "glow": Color(1.0, 0.5, 0.12), "energy": 4.0, "mode": 1}), Vector2(1.6, 0.1)))
	mi.rotation.y = PI
	mi.set_meta(&"fx_role", "strip")
	root.add_child(mi)
	return root


## A grow box's lamp: a magenta bar under its rail and the light it throws on the beds.
func _fx_grow_light() -> Node3D:
	var root: Node3D = _root("grow_light")
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Bar"
	mi.mesh = _baked(_quad(_shader(LIT, {"albedo": Color(0.2, 0.18, 0.2), "glow": Color(1.0, 0.35, 0.85), "energy": 4.0, "mode": 0}), Vector2(1.6, 0.07)))
	mi.rotation.x = PI * 0.5
	mi.position = Vector3(0.0, 0.005, 0.0)
	mi.set_meta(&"fx_role", "lit")
	root.add_child(mi)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.4, 0.85)
	light.light_energy = 1.2
	light.omni_range = 1.5
	light.shadow_enabled = false
	light.position = Vector3(0.0, -0.15, 0.0)
	light.distance_fade_enabled = true
	light.distance_fade_begin = NEAR - 10.0
	light.distance_fade_length = 10.0
	light.set_meta(&"fx_role", "light")
	root.add_child(light)
	return root


## A vessel's window band, lit blue while the machine fills it. Built at unit radius and height
## with open ends; the machine scales it to the band it covers.
func _fx_level_band() -> Node3D:
	var root: Node3D = _root("level_band")
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 24
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.material = _shader(LIT, {"albedo": Color(0.1, 0.14, 0.2), "glow": Color(0.3, 0.72, 1.0), "energy": 4.0, "mode": 0})
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Band"
	mi.mesh = _baked(cyl)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(&"fx_role", "lit")
	root.add_child(mi)
	return root


## Thin wisps of steam lifting off the water extractor's condenser fins.
func _fx_condenser_steam() -> Node3D:
	var root: Node3D = _root("condenser_steam")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 10.0, 0.4, 0.7, Vector3.ZERO)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.3, 0.02, 0.08)
	pm.damping_min = 0.1
	pm.damping_max = 0.2
	pm.scale_min = 0.3
	pm.scale_max = 0.45
	pm.scale_curve = _curve([Vector2(0.0, 0.5), Vector2(1.0, 1.4)], 1.5)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.lifetime_randomness = 0.3
	pm.color_ramp = _fade_ramp(0.75, 0.15)
	var mat: ShaderMaterial = _smoke(Color(0.94, 0.97, 1.0), 0.85, {"night_glow": 0.12, "thin_fade": 1.0, "thick_spread": 0.5})
	var p: GPUParticles3D = _emitter("Steam", "work", 14, 1.8, pm, _quad(mat), false, AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4)))
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	root.add_child(p)
	return root


## Heat shimmer rising round the water extractor's skirt, close to the ground. The ring is squeezed
## to the skirt's 1.9 by 1.7 m outline.
func _fx_skirt_shimmer() -> Node3D:
	var root: Node3D = _root("skirt_shimmer")
	var pm: ParticleProcessMaterial = _pm(Vector3.UP, 8.0, 0.25, 0.4, Vector3.ZERO)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 1.0
	pm.emission_ring_inner_radius = 0.92
	pm.emission_ring_height = 0.04
	pm.emission_shape_scale = Vector3(0.95, 1.0, 0.85)
	pm.scale_min = 0.45
	pm.scale_max = 0.6
	pm.scale_curve = _curve([Vector2(0.0, 0.6), Vector2(1.0, 1.0)])
	pm.lifetime_randomness = 0.25
	pm.color_ramp = _fade_ramp(0.9, 0.2)
	var mat: ShaderMaterial = _shader(SHIMMER, {"tint": Color(1.0, 0.7, 0.45), "tint_mix": 0.15, "bend": 0.012, "night_glow": 0.0, "thick_spread": 0.0})
	var p: GPUParticles3D = _emitter("Shimmer", "work", 14, 1.4, pm, _quad(mat), false, AABB(Vector3(-2, -1, -2), Vector3(4, 3, 4)))
	p.visibility_range_end = NEAR * 0.5
	root.add_child(p)
	return root
