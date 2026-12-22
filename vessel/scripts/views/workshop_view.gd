class_name WorkshopView
extends Node3D
## The house shell. The roofed workshop is the scene's floor, walls, ceiling and lamps; this script
## stretches the side walls to the back of the courtyard, lays the courtyard ground, and raises
## the arcade's pillars and beam from the workshop's blocked cells. Walls, ceiling, lamps and
## pillars follow the sim's height in cells, so a ceiling upgrade lifts them. The ceiling's
## underside sits HEADROOM above the top cell layer.

const HEADROOM: float = 0.5
const LAMP_DROP: float = 0.4
const WALL: float = 0.2
const STONE: Color = Color(0.5, 0.47, 0.42)
const GRASS: Color = Color(0.29, 0.34, 0.22)
const GRASS_LINE: Color = Color(0.22, 0.26, 0.17)
const MOON: Color = Color(0.62, 0.7, 0.95)
## A pillar's shaft width as a share of its blocked cell, and the height of its plinth and cap.
const PILLAR_SHAFT: float = 0.6
const PILLAR_BAND: float = 0.25

var _sim: VesselSim
var _stone: StandardMaterial3D
## One StaticBody3D per blocked box, rebuilt on each fit.
var _arcade: Array[StaticBody3D] = []


func bind(sim: VesselSim) -> void:
	_sim = sim
	sim.upgraded.connect(func(_u: UpgradeDef) -> void: _fit())
	_stone = StandardMaterial3D.new()
	_stone.albedo_color = STONE
	_stone.roughness = 0.95
	_add_courtyard()
	_fit()


func _add_courtyard() -> void:
	var roof: float = _sim.data.workshop.roof_depth
	var depth: float = _sim.size.z - roof
	if depth <= 0.0:
		return
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/floor_grid.gdshader") as Shader
	mat.set_shader_parameter("base_color", GRASS)
	mat.set_shader_parameter("line_color", GRASS_LINE)
	var ground: StaticBody3D = _box(Vector3(_sim.size.x, 0.2, depth), Vector3(_sim.size.x * 0.5, -0.1, roof + depth * 0.5), mat)
	ground.name = "Courtyard"
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = MOON
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(200.0), 0.0)
	add_child(moon)


func _fit() -> void:
	var top: float = _sim.size.y + HEADROOM
	var wall_h: float = top + 0.1
	var length: float = _sim.size.z
	for wall: String in ["WallNorth", "WallSouth", "WallWest", "WallEast"]:
		var body: StaticBody3D = get_node(wall) as StaticBody3D
		body.position.y = wall_h * 0.5
		var mesh: BoxMesh = (body.get_node("Mesh") as MeshInstance3D).mesh as BoxMesh
		var shape: BoxShape3D = (body.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
		mesh.size.y = wall_h
		shape.size.y = wall_h
		if wall == "WallWest" or wall == "WallEast":
			mesh.size.z = length
			shape.size.z = length
			body.position.z = length * 0.5
	($WallSouth as Node3D).position.z = length + WALL * 0.5
	($Ceiling as Node3D).position.y = top + 0.1
	for lamp: String in ["LampWest", "LampEast"]:
		(get_node(lamp) as Node3D).position.y = top - LAMP_DROP
	for b: StaticBody3D in _arcade:
		b.queue_free()
	_arcade.clear()
	for box: AABB in _sim.data.workshop.blocked:
		var lo: float = box.position.y
		var hi: float = minf(box.end.y, top + 0.1)
		if hi <= lo:
			continue
		var size: Vector3 = Vector3(box.size.x, hi - lo, box.size.z)
		var at: Vector3 = Vector3(box.position.x + box.size.x * 0.5, lo + size.y * 0.5, box.position.z + box.size.z * 0.5)
		if lo > 0.0:
			_arcade.append(_box(size, at, _stone))
			continue
		# A pillar: a narrower shaft on a plinth, with a cap under the beam. The sim still blocks the
		# whole cell; only the look and the player's collision are narrower.
		var shaft: Vector3 = Vector3(size.x * PILLAR_SHAFT, size.y, size.z * PILLAR_SHAFT)
		var body: StaticBody3D = _box(shaft, at, _stone)
		for part: Vector2 in [Vector2(-0.5, 1.0), Vector2(0.5, 0.9)]:
			var mi: MeshInstance3D = MeshInstance3D.new()
			var mesh: BoxMesh = BoxMesh.new()
			mesh.size = Vector3(size.x * part.y, PILLAR_BAND, size.z * part.y)
			mesh.material = _stone
			mi.mesh = mesh
			mi.position.y = part.x * (size.y - PILLAR_BAND)
			body.add_child(mi)
		_arcade.append(body)


func _box(size: Vector3, at: Vector3, mat: Material) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	body.add_child(mi)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body
