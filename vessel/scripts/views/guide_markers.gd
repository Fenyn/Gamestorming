class_name GuideMarkers
extends Node3D
## Small markers on what each open goal's next step is about (Goals.guide_points): a diamond that
## bobs above a machine, or a ring that pulses on a port. Drawn over other geometry so they show
## through machines in the way.

const COLOR: Color = Color(0.62, 0.8, 0.95, 0.9)
const LIFT: float = 0.35
const BOB: float = 0.06
const DIAMOND: float = 0.09
const RING: float = 0.11

var _sim: VesselSim
var _diamonds: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _diamond_mesh: SphereMesh
var _ring_mesh: TorusMesh
var _time: float = 0.0


func bind(sim: VesselSim) -> void:
	_sim = sim


func _ready() -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.albedo_color = COLOR
	mat.render_priority = 10
	# Four sides and two rings make an octahedron.
	_diamond_mesh = SphereMesh.new()
	_diamond_mesh.radius = DIAMOND
	_diamond_mesh.height = DIAMOND * 2.6
	_diamond_mesh.radial_segments = 4
	_diamond_mesh.rings = 1
	_diamond_mesh.material = mat
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = RING * 0.75
	_ring_mesh.outer_radius = RING
	_ring_mesh.rings = 16
	_ring_mesh.ring_segments = 6
	_ring_mesh.material = mat


func _process(delta: float) -> void:
	_time += delta
	var points: Array[Dictionary] = []
	if _sim != null and _sim.goals != null:
		points = _sim.goals.guide_points(_sim)
	var nd: int = 0
	var nr: int = 0
	for p: Dictionary in points:
		var pos: Vector3 = p["pos"]
		var dir: Vector3 = p["dir"]
		if dir == Vector3.ZERO:
			var d: MeshInstance3D = _take(_diamonds, nd, _diamond_mesh)
			nd += 1
			d.position = pos + Vector3.UP * (LIFT + sin(_time * 3.0) * BOB)
			d.rotation.y = _time * 1.5
		else:
			var r: MeshInstance3D = _take(_rings, nr, _ring_mesh)
			nr += 1
			# The torus lies in its local XZ plane; turn its axis along the port's facing.
			var n: Vector3 = dir.normalized()
			var b: Basis = Basis.IDENTITY if absf(n.dot(Vector3.UP)) > 0.999 else Basis(Quaternion(Vector3.UP, n))
			r.basis = b.scaled(Vector3.ONE * (1.0 + 0.15 * sin(_time * 4.0)))
			r.position = pos + dir.normalized() * 0.08
	for i: int in range(nd, _diamonds.size()):
		_diamonds[i].visible = false
	for i: int in range(nr, _rings.size()):
		_rings[i].visible = false


func _take(pool: Array[MeshInstance3D], i: int, mesh: Mesh) -> MeshInstance3D:
	if i >= pool.size():
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		pool.append(mi)
	pool[i].visible = true
	return pool[i]
