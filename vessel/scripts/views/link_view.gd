class_name LinkView
extends StaticBody3D
## Shows one LinkState: the belt or pipe mesh, its collision, the items on a belt, and the fluid
## in a glass pipe. Reads sim state and never writes it.
##
## Collision is in two bodies. This body (layer 8) is for aiming only. The child Block body
## (layer 4, which the player collides with) holds the pieces low enough to walk into: pipes
## whose underside is above head height do not block.

const AIM_LAYER: int = 8
const BLOCK_LAYER: int = 4
## A collision piece whose lowest point is above this does not block the player.
const HEAD_CLEARANCE: float = 2.0
const PIECE: float = 0.5
const COPPER_RADIUS: float = 0.06
const GLASS_RADIUS: float = 0.07
const ITEM_SIZE: float = 0.16
const GLASS_SHADER: Shader = preload("res://shaders/fluid_glass.gdshader")
const BELT_SHADER: Shader = preload("res://shaders/belt.gdshader")

var link: LinkState
var data: GameData
var runner: SimRunner
var _mesh: MeshInstance3D
var _items: MultiMeshInstance3D = null
var _fill: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	collision_layer = AIM_LAYER
	collision_mask = 0
	_mesh = MeshInstance3D.new()
	add_child(_mesh)
	var block: StaticBody3D = StaticBody3D.new()
	block.name = "Block"
	block.collision_layer = BLOCK_LAYER
	block.collision_mask = 0
	add_child(block)
	if link.is_belt():
		_mesh.mesh = LinkMesh.belt(link.curve)
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = BELT_SHADER
		_mesh.material_override = mat
		_build_items()
	else:
		var r: float = GLASS_RADIUS if link.def.glass else COPPER_RADIUS
		_mesh.mesh = LinkMesh.pipe(link.curve, r)
		if link.def.glass:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = GLASS_SHADER
			_mesh.material_override = mat
			_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var copper: StandardMaterial3D = StandardMaterial3D.new()
			copper.albedo_color = Color(0.72, 0.42, 0.26)
			copper.metallic = 0.8
			copper.roughness = 0.35
			_mesh.material_override = copper
	_build_collision(block)


func _build_collision(block: StaticBody3D) -> void:
	var length: float = link.length
	var n: int = maxi(1, ceili(length / PIECE))
	var r: float = GLASS_RADIUS if link.def.glass else COPPER_RADIUS
	for i: int in n:
		var p0: Vector3 = link.curve.sample_baked(length * i / n, true)
		var p1: Vector3 = link.curve.sample_baked(length * (i + 1) / n, true)
		var seg: Vector3 = p1 - p0
		if seg.length() < 0.001:
			continue
		var cs: CollisionShape3D = CollisionShape3D.new()
		var mid: Vector3 = (p0 + p1) * 0.5
		var low: float = minf(p0.y, p1.y)
		if link.is_belt():
			var box: BoxShape3D = BoxShape3D.new()
			box.size = Vector3(LinkMesh.BELT_HALF * 2.0, LinkMesh.BELT_DEPTH + LinkMesh.RAIL, seg.length())
			cs.shape = box
			var f: Transform3D = LinkMesh.upright_frame(link.curve, length * (i + 0.5) / n)
			cs.transform = Transform3D(f.basis, mid + f.basis.y * (LinkMesh.RAIL - LinkMesh.BELT_DEPTH) * 0.5)
			low -= LinkMesh.BELT_DEPTH
		else:
			var cap: CapsuleShape3D = CapsuleShape3D.new()
			cap.radius = r + 0.02
			cap.height = seg.length() + cap.radius * 2.0
			cs.shape = cap
			var y: Vector3 = seg.normalized()
			var side: Vector3 = Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT
			var x: Vector3 = side.cross(y).normalized()
			cs.transform = Transform3D(Basis(x, y, x.cross(y)), mid)
			low -= r
		if low > HEAD_CLEARANCE:
			add_child(cs)
		else:
			block.add_child(cs)


func _build_items() -> void:
	_items = MultiMeshInstance3D.new()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(ITEM_SIZE, ITEM_SIZE * 0.8, ITEM_SIZE)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	box.material = mat
	mm.mesh = box
	mm.instance_count = floori(link.length / link.def.spacing) + 2
	mm.visible_instance_count = 0
	_items.multimesh = mm
	add_child(_items)


func _process(delta: float) -> void:
	if link == null:
		return
	if link.is_belt():
		_show_items()
		if not link.stalled:
			_phase += delta * link.def.rate * link.def.spacing
		_mesh.set_instance_shader_parameter("phase", _phase)
	elif link.def.glass:
		_show_fluid(delta)


func _show_items() -> void:
	var mm: MultiMesh = _items.multimesh
	var a: float = runner.alpha() if runner != null else 1.0
	var n: int = mini(link.item_ids.size(), mm.instance_count)
	for i: int in n:
		var prev: float = link.item_prev[i] if i < link.item_prev.size() else link.item_pos[i]
		var o: float = clampf(lerpf(prev, link.item_pos[i], a), 0.0, link.length)
		var f: Transform3D = LinkMesh.upright_frame(link.curve, o)
		f.origin += f.basis.y * (ITEM_SIZE * 0.4)
		mm.set_instance_transform(i, f)
		var s: SubstanceDef = data.substances.get(link.item_ids[i]) as SubstanceDef
		mm.set_instance_color(i, s.color if s != null else Color.WHITE)
	mm.visible_instance_count = n


func _show_fluid(delta: float) -> void:
	var pool: FluidNode = link.pool
	var target: float = pool.fill() if not pool.is_empty() else 0.0
	_fill = lerpf(_fill, target, minf(1.0, delta * 4.0))
	# Fluid speed in metres a second: the flow spread over the flasks a metre holds.
	var speed: float = link.flow / (link.def.flasks_per_m * maxf(0.2, _fill))
	_phase += delta * speed
	_mesh.set_instance_shader_parameter("fill", _fill)
	_mesh.set_instance_shader_parameter("phase", _phase)
	if not pool.is_empty():
		var s: SubstanceDef = data.substances.get(pool.fluid) as SubstanceDef
		if s != null:
			_mesh.set_instance_shader_parameter("fluid_color", s.color)
