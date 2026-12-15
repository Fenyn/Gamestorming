extends RefCounted
## The mesh each item is drawn with on belts and in inserter hands, read once from
## scenes/items/<id>.tscn. Items without a scene (packed machines) get a plain crate.

const ITEM_DIR: String = "res://scenes/items/"
const FALLBACK_SIZE: float = 0.25

static var _meshes: Dictionary = {}


static func mesh(item: StringName) -> Mesh:
	if _meshes.has(item):
		var known: Mesh = _meshes[item]
		return known
	var found: Mesh = null
	var path: String = ITEM_DIR + String(item) + ".tscn"
	if ResourceLoader.exists(path):
		var ps: PackedScene = load(path) as PackedScene
		var node: Node = ps.instantiate() if ps != null else null
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi != null:
			found = mi.mesh
		if node != null:
			node.free()
	if found == null:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3.ONE * FALLBACK_SIZE
		# A BoxMesh is centred; items stand on y = 0.
		var shifted: ArrayMesh = ArrayMesh.new()
		var arrays: Array = box.get_mesh_arrays()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i: int in range(verts.size()):
			verts[i] += Vector3(0.0, FALLBACK_SIZE * 0.5, 0.0)
		arrays[Mesh.ARRAY_VERTEX] = verts
		shifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.5, 0.42)
		shifted.surface_set_material(0, mat)
		found = shifted
	_meshes[item] = found
	return found
