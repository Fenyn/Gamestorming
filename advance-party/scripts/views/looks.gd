extends RefCounted
## Materials the views and the build ghost share, made once on first use.

const Placement = preload("res://scripts/views/placement.gd")
const GHOST_SHADER: Shader = preload("res://shaders/machines/ghost.gdshader")
const GHOST_HAND_SHADER: Shader = preload("res://shaders/machines/ghost_hand.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/machines/ghost_outline.gdshader")
const OUTLINE_HAND_SHADER: Shader = preload("res://shaders/machines/ghost_outline_hand.gdshader")
const FOOTPRINT_SHADER: Shader = preload("res://shaders/machines/footprint.gdshader")
const BELT_SHADER: Shader = preload("res://shaders/machines/belt_scroll.gdshader")
const GLOW_SHADER: Shader = preload("res://shaders/machines/machine_glow.gdshader")
const DISSOLVE_SHADER: Shader = preload("res://shaders/machines/build_dissolve.gdshader")
const BUILD_LINE_SHADER: Shader = preload("res://shaders/machines/build_hologram.gdshader")
const SIGN_SHADER: Shader = preload("res://shaders/machines/no_power_sign.gdshader")
const REACH_SHADER: Shader = preload("res://shaders/machines/power_reach.gdshader")
const REACH_LINE_SHADER: Shader = preload("res://shaders/machines/power_reach_line.gdshader")
const LINK_SHADER: Shader = preload("res://shaders/machines/power_link.gdshader")
const CHEVRONS: Texture2D = preload("res://assets/materials/belt_chevron.png")
const GLOW_SOURCE: StandardMaterial3D = preload("res://assets/materials/pal_orange_glow.tres")

const GHOST_OK: int = 0
const GHOST_BAD: int = 1
const BLUEPRINT: int = 2
const TINTS: Array[Color] = [Color(0.35, 1.0, 0.55), Color(1.0, 0.25, 0.2), Color(0.45, 0.8, 1.0)]
## Brightness at full glow, as a multiple of pal_orange_glow's own: lit parts of a body, and the
## small status lamp, which blooms if it is as bright.
const GLOW_PEAK: float = 3.0
const LAMP_PEAK: float = 1.2
## Holograms draw after the footprints under them and before every outline, so an outline is only
## hidden by a nearer hologram, never by one behind it. An outline is a wide dark band with a
## narrower bright band drawn over it.
const FOOTPRINT_PRIORITY: int = -1
const OUTLINE_DARK_PRIORITY: int = 1
const OUTLINE_PRIORITY: int = 2
## Widths in pixels on a 1080-line screen, and the dark band's brightness as a share of the tint.
const OUTLINE_PX: float = 2.0
const OUTLINE_DARK_PX: float = 3.0
const OUTLINE_DARK_ENERGY: float = 0.07
## Name of the footprint node under a blueprint's view or beside the build ghost, and its lift over
## the ground, in metres.
const FOOTPRINT: StringName = &"Footprint"
const FOOTPRINT_LIFT: float = 0.02
## Kinds with no footprint: their hologram lies on the ground already.
const FLAT_KINDS: Array[StringName] = [&"belt", &"splitter", &"pipe"]
## The node that draws the no-power signs, and how far over a machine's top a sign stands, in
## metres. The shader grows each sign's quad and draws it nearer the camera, beyond the quad's own
## box by up to SIGN_CULL_MARGIN metres.
const SIGNS: StringName = &"NoPowerSigns"
const SIGN_GAP: float = 0.25
const SIGN_CULL_MARGIN: float = 12.0
## The node that draws the power poles' reach, its lift over the ground, and how far past a ring's
## edge its plane runs, room for the line.
const RINGS: StringName = &"PowerReach"
const RING_LIFT: float = 0.03
const RING_MARGIN: float = 0.5
## The node that draws the links between power poles, and the least width in metres of the strip
## each line is drawn on; power_link.gdshader widens it where the view needs more.
const LINKS: StringName = &"PowerLinks"
const LINK_STRIP: float = 0.3
## Rings and links draw before every footprint, hologram and outline: the rings' wash, then the
## links, then the rings' edges, so an edge runs on over a link that crosses it.
const RING_WASH_PRIORITY: int = -4
const LINK_PRIORITY: int = -3
const RING_LINE_PRIORITY: int = -2

static var _ghosts: Array[ShaderMaterial] = []
static var _outlines: Array[ShaderMaterial] = []
static var _footprints: Array[ShaderMaterial] = []
static var _footprint_meshes: Dictionary = {}
static var _belt: ShaderMaterial
static var _glow: ShaderMaterial
static var _lamp: ShaderMaterial
static var _dissolves: Dictionary = {}
static var _build_line: ShaderMaterial
static var _sign: ShaderMaterial
static var _reach: ShaderMaterial
static var _link: ShaderMaterial
static var _sign_quad: QuadMesh
static var _ring_plane: PlaneMesh


## The hologram for the build ghost (GHOST_OK, GHOST_BAD) or a blueprint, with outline(which) as
## its next pass.
static func ghost(which: int) -> ShaderMaterial:
	if _ghosts.is_empty():
		for i: int in range(TINTS.size()):
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = GHOST_SHADER if i == BLUEPRINT else GHOST_HAND_SHADER
			m.set_shader_parameter(&"tint", TINTS[i])
			m.set_shader_parameter(&"hatch", 1.0 if i == GHOST_BAD else 0.0)
			m.next_pass = outline(i)
			_ghosts.append(m)
	return _ghosts[which]


## The line round a hologram's shape in its tint: the dark band, with the bright band as its next
## pass.
static func outline(which: int) -> ShaderMaterial:
	if _outlines.is_empty():
		for i: int in range(TINTS.size()):
			var shader: Shader = OUTLINE_SHADER if i == BLUEPRINT else OUTLINE_HAND_SHADER
			var bright: ShaderMaterial = ShaderMaterial.new()
			bright.shader = shader
			bright.set_shader_parameter(&"tint", TINTS[i])
			bright.set_shader_parameter(&"width_px", OUTLINE_PX)
			bright.render_priority = OUTLINE_PRIORITY
			var dark: ShaderMaterial = ShaderMaterial.new()
			dark.shader = shader
			dark.set_shader_parameter(&"tint", TINTS[i])
			dark.set_shader_parameter(&"width_px", OUTLINE_DARK_PX)
			dark.set_shader_parameter(&"energy", OUTLINE_DARK_ENERGY)
			dark.render_priority = OUTLINE_DARK_PRIORITY
			dark.next_pass = bright
			_outlines.append(dark)
	return _outlines[which]


## The cells under the build ghost (GHOST_OK, GHOST_BAD) or a blueprint.
static func footprint(which: int) -> ShaderMaterial:
	if _footprints.is_empty():
		for i: int in range(TINTS.size()):
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = FOOTPRINT_SHADER
			m.set_shader_parameter(&"tint", TINTS[i])
			m.render_priority = FOOTPRINT_PRIORITY
			_footprints.append(m)
	return _footprints[which]


## A flat footprint `size` cells across x and z, centred on its node, FOOTPRINT_LIFT up and drawn
## with footprint(which). Its parent stands it on the footprint centre at ground height and turns
## it with the machine.
static func make_footprint(size: Vector2i, which: int) -> MeshInstance3D:
	var fp: MeshInstance3D = MeshInstance3D.new()
	fp.name = FOOTPRINT
	fp.position = Vector3(0.0, FOOTPRINT_LIFT, 0.0)
	fp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_footprint(fp, size, which)
	return fp


## Gives footprint `fp` a new size or tint.
static func set_footprint(fp: MeshInstance3D, size: Vector2i, which: int) -> void:
	if not _footprint_meshes.has(size):
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(size)
		_footprint_meshes[size] = plane
	var mesh: PlaneMesh = _footprint_meshes[size]
	fp.mesh = mesh
	fp.material_override = footprint(which)
	fp.set_instance_shader_parameter(&"cells", Vector2(size))


## The one belt surface material. Its `scroll` is the metres every belt has moved.
static func belt() -> ShaderMaterial:
	if _belt == null:
		_belt = ShaderMaterial.new()
		_belt.shader = BELT_SHADER
		_belt.set_shader_parameter(&"chevrons", CHEVRONS)
	return _belt


## Stands in for pal_orange_glow on working parts. Each mesh sets its own `level`.
static func glow() -> ShaderMaterial:
	if _glow == null:
		_glow = _glow_material(GLOW_PEAK)
	return _glow


static func lamp() -> ShaderMaterial:
	if _lamp == null:
		_lamp = _glow_material(LAMP_PEAK)
	return _lamp


static func _glow_material(peak: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter(&"albedo", GLOW_SOURCE.albedo_color)
	m.set_shader_parameter(&"glow", GLOW_SOURCE.emission)
	m.set_shader_parameter(&"energy_max", GLOW_SOURCE.emission_energy_multiplier * peak)
	m.set_shader_parameter(&"roughness_value", GLOW_SOURCE.roughness)
	return m


static func is_glow(mat: Material) -> bool:
	return mat != null and mat.resource_path == GLOW_SOURCE.resource_path


## Stands in for `src` while a machine builds: the same colour, texture, roughness, metallic and
## emission, cut away above the instance's `build_cut`. One per source material.
static func dissolve(src: Material) -> ShaderMaterial:
	var key: int = src.get_instance_id() if src != null else 0
	if _dissolves.has(key):
		var known: ShaderMaterial = _dissolves[key]
		return known
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = DISSOLVE_SHADER
	m.set_shader_parameter(&"edge_color", TINTS[BLUEPRINT])
	var base: BaseMaterial3D = src as BaseMaterial3D
	if base != null:
		m.set_shader_parameter(&"albedo_color", base.albedo_color)
		if base.albedo_texture != null:
			m.set_shader_parameter(&"albedo_tex", base.albedo_texture)
			m.set_shader_parameter(&"use_tex", true)
		m.set_shader_parameter(&"roughness_value", base.roughness)
		m.set_shader_parameter(&"metallic_value", base.metallic)
		if base.emission_enabled:
			m.set_shader_parameter(&"emission_color", base.emission)
			m.set_shader_parameter(&"emission_energy", base.emission_energy_multiplier)
	_dissolves[key] = m
	return m


## Laid over a building machine: the blueprint hologram and its outline above its `build_cut`.
static func build_line() -> ShaderMaterial:
	if _build_line == null:
		_build_line = ShaderMaterial.new()
		_build_line.shader = BUILD_LINE_SHADER
		_build_line.set_shader_parameter(&"tint", TINTS[BLUEPRINT])
		_build_line.next_pass = outline(BLUEPRINT)
	return _build_line


## Draws every mesh under `root` with `mat`, or with its own materials again when `mat` is null.
## Holograms cast no shadow. A machine's effects (a node with `fx` metadata) keep their own look.
static func paint(root: Node, mat: Material) -> void:
	if root.has_meta(&"fx"):
		return
	var g: GeometryInstance3D = root as GeometryInstance3D
	if g != null:
		g.material_override = mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mat != null else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mat != null:
			mark_outline_centre(g)
	for child: Node in root.get_children():
		paint(child, mat)


## Tells the outline on `g` where the centre of its mesh is (ghost_outline.gdshaderinc).
static func mark_outline_centre(g: GeometryInstance3D) -> void:
	var mi: MeshInstance3D = g as MeshInstance3D
	if mi != null and mi.mesh != null:
		mi.set_instance_shader_parameter(&"outline_centre", mi.mesh.get_aabb().get_center())


static func sign_material() -> ShaderMaterial:
	if _sign == null:
		_sign = ShaderMaterial.new()
		_sign.shader = SIGN_SHADER
	return _sign


## The wash of the power poles' reach, with the line as its next pass.
static func reach_material() -> ShaderMaterial:
	if _reach == null:
		var line: ShaderMaterial = ShaderMaterial.new()
		line.shader = REACH_LINE_SHADER
		line.render_priority = RING_LINE_PRIORITY
		_reach = ShaderMaterial.new()
		_reach.shader = REACH_SHADER
		_reach.render_priority = RING_WASH_PRIORITY
		_reach.next_pass = line
	return _reach


## A node that draws one no-power sign per point set_signs gives it, none yet.
static func make_signs() -> MultiMeshInstance3D:
	if _sign_quad == null:
		_sign_quad = QuadMesh.new()
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = SIGNS
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = SIGN_CULL_MARGIN
	node.material_override = sign_material()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _sign_quad
	node.multimesh = mm
	return node


## Stands a sign on each of `points`, shaped by `shapes` (sign_spot's y, z and w): drawn as much
## nearer the camera as x says, and kept on screen above a box top SIGN_GAP under the point and y
## by z metres either side of it.
static func set_signs(node: MultiMeshInstance3D, points: PackedVector3Array, shapes: PackedVector3Array) -> void:
	var mm: MultiMesh = node.multimesh
	if mm.instance_count < points.size():
		mm.instance_count = points.size()
	mm.visible_instance_count = points.size()
	for i: int in range(points.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i]))
		mm.set_instance_custom_data(i, Color(shapes[i].x, shapes[i].y, shapes[i].z, SIGN_GAP))


## For a machine of `def` shown as scene `piece`, turned `rotation`: x, how high over its base its
## no-power sign stands, SIGN_GAP over the top of the scene at rest; y, how far any part of the
## machine can be from that point (its footprint with half a metre all round, down to the ground);
## z and w, how far across x and z the scene's top reaches (Placement.info's top_half, turned).
static func sign_spot(def: GameData.MachineDef, piece: StringName, rotation: int) -> Vector4:
	var rs: Vector2i = Grid.rotated_size(def.size, rotation) if def != null else Vector2i.ONE
	var facts: Dictionary = Placement.info(piece)
	var height: float = float(facts["height"]) + SIGN_GAP
	var top: Vector2 = facts["top_half"]
	if posmod(rotation, 2) == 1:
		top = Vector2(top.y, top.x)
	return Vector4(height, Vector3(float(rs.x) * 0.5 + 0.5, height, float(rs.y) * 0.5 + 0.5).length(), top.x, top.y)


## How many signs `node` shows, and where the i-th stands.
static func sign_count(node: MultiMeshInstance3D) -> int:
	return node.multimesh.visible_instance_count if node != null else 0


static func sign_point(node: MultiMeshInstance3D, i: int) -> Vector3:
	return node.multimesh.get_instance_transform(i).origin


## A node that draws the reach of the power poles set_rings gives it, none yet.
static func make_rings() -> MultiMeshInstance3D:
	return _ground_marks(RINGS, reach_material())


## A node named `node_name` that draws a 1 m plane per instance in `material`, none yet.
static func _ground_marks(node_name: StringName, material: ShaderMaterial) -> MultiMeshInstance3D:
	if _ring_plane == null:
		_ring_plane = PlaneMesh.new()
		_ring_plane.size = Vector2.ONE
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = node_name
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = material
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _ring_plane
	node.multimesh = mm
	return node


## Draws one ring per entry of `rings`: [centre on the ground (Vector3), reach (Vector3: radius,
## then the half span between the footprint's outer cell centres across x and z)].
static func set_rings(node: MultiMeshInstance3D, rings: Array[Array]) -> void:
	var mm: MultiMesh = node.multimesh
	if mm.instance_count < rings.size():
		mm.instance_count = rings.size()
	mm.visible_instance_count = rings.size()
	for i: int in range(rings.size()):
		var centre: Vector3 = rings[i][0]
		var reach: Vector3 = rings[i][1]
		var across: Vector3 = Vector3(reach.x + reach.y + RING_MARGIN, 0.5, reach.x + reach.z + RING_MARGIN) * 2.0
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(across), centre + Vector3.UP * RING_LIFT))
		mm.set_instance_custom_data(i, Color(reach.x, reach.y, reach.z, 0.0))


## The line of the links between power poles.
static func link_material() -> ShaderMaterial:
	if _link == null:
		_link = ShaderMaterial.new()
		_link.shader = LINK_SHADER
		_link.render_priority = LINK_PRIORITY
	return _link


## A node that draws the links set_links gives it, none yet.
static func make_links() -> MultiMeshInstance3D:
	return _ground_marks(LINKS, link_material())


## Lays one link from ends[2 * i] to ends[2 * i + 1], each a point on the ground such as a ring's
## centre, RING_LIFT over it.
static func set_links(node: MultiMeshInstance3D, ends: PackedVector3Array) -> void:
	var mm: MultiMesh = node.multimesh
	var count: int = ends.size() / 2
	if mm.instance_count < count:
		mm.instance_count = count
	mm.visible_instance_count = count
	for i: int in range(count):
		var a: Vector3 = ends[2 * i] + Vector3.UP * RING_LIFT
		var b: Vector3 = ends[2 * i + 1] + Vector3.UP * RING_LIFT
		var along: Vector3 = b - a
		var across: Vector3 = Vector3(-along.z, 0.0, along.x).normalized()
		# Ends on one spot, as for a ghost over a built pole, leave a strip of no length.
		if across == Vector3.ZERO:
			across = Vector3.BACK
		var basis: Basis = Basis(along, across.cross(along).normalized(), across)
		mm.set_instance_transform(i, Transform3D(basis, (a + b) * 0.5))
		mm.set_instance_custom_data(i, Color(LINK_STRIP, 0.0, 0.0, 0.0))


## How many links `node` shows, and the two ends of the i-th, on the ground.
static func link_count(node: MultiMeshInstance3D) -> int:
	return node.multimesh.visible_instance_count if node != null else 0


static func link_ends(node: MultiMeshInstance3D, i: int) -> PackedVector3Array:
	var xf: Transform3D = node.multimesh.get_instance_transform(i)
	var half: Vector3 = xf.basis.x * 0.5
	var lift: Vector3 = Vector3.UP * RING_LIFT
	return PackedVector3Array([xf.origin - half - lift, xf.origin + half - lift])


## The ring of a machine of `def` at `origin`, `rotation`, in set_rings' form.
static func ring_of(sim: Sim, def: GameData.MachineDef, origin: Vector2i, rotation: int) -> Array:
	var c: Vector2 = Placement.footprint_centre(def, origin, rotation)
	var rs: Vector2i = Grid.rotated_size(def.size, rotation)
	var reach: Vector3 = Vector3(def.supply_radius, float(rs.x - 1) * 0.5, float(rs.y - 1) * 0.5)
	return [Vector3(c.x, sim.height_at(origin), c.y), reach]
