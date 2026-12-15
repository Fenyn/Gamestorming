extends RefCounted
## Geometry for the cleanliness audit (scenes/dev/audit): triangle soups of scenes and multimesh
## instances, the terrain height as the drawn mesh has it, and mesh-against-mesh tests.
## Everything works on world-space triangles, three corners per triangle.

## Segment ends are pulled in by this much before a crossing test, so two parts that only touch
## on a shared face do not count as passing through each other.
const TOUCH: float = 0.003

static var _tri_cache: Dictionary = {}
static var _vert_cache: Dictionary = {}


## World-space triangles with their bounds.
class Soup:
	extends RefCounted
	var tris: PackedVector3Array = PackedVector3Array()
	var box: AABB = AABB()
	var _boxes: Array[AABB] = []
	var _bucket_step: float = 1.0
	var _buckets: Dictionary = {}

	func add(local_tris: PackedVector3Array, xf: Transform3D) -> void:
		var start: int = tris.size()
		tris.resize(start + local_tris.size())
		for i: int in range(local_tris.size()):
			tris[start + i] = xf * local_tris[i]
		_boxes.clear()
		box = AABB()
		if tris.size() > 0:
			box = AABB(tris[0], Vector3.ZERO)
			for p: Vector3 in tris:
				box = box.expand(p)

	func count() -> int:
		return tris.size() / 3

	func tri_box(t: int) -> AABB:
		if _boxes.size() != count():
			_boxes.clear()
			_boxes.resize(count())
			for k: int in range(count()):
				var b: AABB = AABB(tris[k * 3], Vector3.ZERO)
				b = b.expand(tris[k * 3 + 1])
				b = b.expand(tris[k * 3 + 2])
				_boxes[k] = b
		return _boxes[t]

	## Triangle indices whose bounds meet `region`.
	func within(region: AABB) -> PackedInt32Array:
		var out: PackedInt32Array = PackedInt32Array()
		for t: int in range(count()):
			if tri_box(t).grow(0.001).intersects(region):
				out.append(t)
		return out

	## Files every triangle under the xz squares of side `step` its bounds cover, for column().
	func bucket(step: float) -> void:
		_bucket_step = step
		_buckets.clear()
		for t: int in range(count()):
			var b: AABB = tri_box(t)
			for j: int in range(floori(b.position.z / step), floori(b.end.z / step) + 1):
				for i: int in range(floori(b.position.x / step), floori(b.end.x / step) + 1):
					var key: Vector2i = Vector2i(i, j)
					if not _buckets.has(key):
						_buckets[key] = PackedInt32Array()
					var list: PackedInt32Array = _buckets[key]
					list.append(t)
					_buckets[key] = list

	## Straight up from (x, y0, z): x is the height of the first surface above, INF for none; y is 1
	## when the point lies inside the closed mesh (odd crossings), else 0. Needs bucket() first.
	func column(x: float, z: float, y0: float) -> Vector2:
		var key: Vector2i = Vector2i(floori(x / _bucket_step), floori(z / _bucket_step))
		var list: PackedInt32Array = _buckets.get(key, PackedInt32Array())
		var p: Vector3 = Vector3(x, y0, z)
		var q: Vector3 = Vector3(x + 0.0013, box.end.y + 1.0, z + 0.0007)
		var first: float = INF
		var n: int = 0
		for t: int in list:
			var hit: Variant = Geometry3D.segment_intersects_triangle(p, q, tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2])
			if hit != null:
				n += 1
				first = minf(first, (hit as Vector3).y)
		return Vector2(first, float(n % 2))


## The terrain as its chunk meshes draw it: a 2 m grid split into triangles along the b-c diagonal
## (tools/world/build_world.gd _build_terrain_files).
class Terrain:
	extends RefCounted
	var x0: float = 0.0
	var z0: float = 0.0
	var step: float = 1.0
	var nx: int = 0
	var nz: int = 0
	var h: PackedFloat32Array = PackedFloat32Array()

	func setup(x_min: float, z_min: float, grid_step: float, count_x: int, count_z: int) -> void:
		x0 = x_min
		z0 = z_min
		step = grid_step
		nx = count_x
		nz = count_z
		h.resize(nx * nz)
		h.fill(NAN)

	## Reads every Chunk_* mesh under `terrain`.
	func read(terrain: Node) -> int:
		var filled: int = 0
		for n: Node in terrain.get_children():
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var arrays: Array = mi.mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var o: Vector3 = mi.global_position
			for v: Vector3 in verts:
				var i: int = roundi((v.x + o.x - x0) / step)
				var j: int = roundi((v.z + o.z - z0) / step)
				if i >= 0 and j >= 0 and i < nx and j < nz:
					h[j * nx + i] = v.y + o.y
					filled += 1
		return filled

	func height(x: float, z: float) -> float:
		var fx: float = (x - x0) / step
		var fz: float = (z - z0) / step
		var i: int = floori(fx)
		var j: int = floori(fz)
		if i < 0 or j < 0 or i >= nx - 1 or j >= nz - 1:
			return NAN
		var tx: float = fx - float(i)
		var tz: float = fz - float(j)
		var ha: float = h[j * nx + i]
		var hb: float = h[j * nx + i + 1]
		var hc: float = h[(j + 1) * nx + i]
		var hd: float = h[(j + 1) * nx + i + 1]
		if tx + tz <= 1.0:
			return ha + (hb - ha) * tx + (hc - ha) * tz
		return hd + (hc - hd) * (1.0 - tx) + (hb - hd) * (1.0 - tz)


## The soup split into pieces that share no corner (corners closer than 1 mm count as shared). Each
## entry: "tris" count, "box", and "soup" holding that piece's triangles.
static func islands(soup: Soup) -> Array[Dictionary]:
	var n: int = soup.count()
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(n)
	for t: int in range(n):
		parent[t] = t
	var first: Dictionary = {}
	for t: int in range(n):
		for k: int in range(3):
			var key: Vector3i = Vector3i((soup.tris[t * 3 + k] * 1000.0).round())
			if first.has(key):
				var ra: int = _root(parent, t)
				var rb: int = _root(parent, int(first[key]))
				if ra != rb:
					parent[ra] = rb
			else:
				first[key] = t
	# Triangles ordered by their root, then cut into one run per root.
	var order: Array[Vector2i] = []
	order.resize(n)
	for t: int in range(n):
		order[t] = Vector2i(_root(parent, t), t)
	order.sort()
	var out: Array[Dictionary] = []
	var run: PackedVector3Array = PackedVector3Array()
	for k: int in range(n):
		var t: int = order[k].y
		run.append(soup.tris[t * 3])
		run.append(soup.tris[t * 3 + 1])
		run.append(soup.tris[t * 3 + 2])
		if k == n - 1 or order[k + 1].x != order[k].x:
			var piece: Soup = Soup.new()
			piece.add(run, Transform3D.IDENTITY)
			out.append({"tris": piece.count(), "box": piece.box, "soup": piece})
			run = PackedVector3Array()
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return (p["box"] as AABB).position.y < (q["box"] as AABB).position.y)
	return out


static func _root(parent: PackedInt32Array, t: int) -> int:
	var r: int = t
	while parent[r] != r:
		parent[r] = parent[parent[r]]
		r = parent[r]
	return r


## Local triangle corners of `mesh`, three per triangle, cached.
static func mesh_tris(mesh: Mesh) -> PackedVector3Array:
	if _tri_cache.has(mesh):
		var known: PackedVector3Array = _tri_cache[mesh]
		return known
	var out: PackedVector3Array = PackedVector3Array()
	if mesh is PrimitiveMesh:
		out = mesh.get_faces()
		_tri_cache[mesh] = out
		return out
	for s: int in range(mesh.get_surface_count()):
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx_v: Variant = arrays[Mesh.ARRAY_INDEX]
		var idx: PackedInt32Array = PackedInt32Array()
		if idx_v is PackedInt32Array:
			idx = idx_v
		if idx.size() > 0:
			for k: int in idx:
				out.append(verts[k])
		else:
			out.append_array(verts)
	_tri_cache[mesh] = out
	return out


## Distinct local vertices of `mesh`, cached.
static func mesh_verts(mesh: Mesh) -> PackedVector3Array:
	if _vert_cache.has(mesh):
		var known: PackedVector3Array = _vert_cache[mesh]
		return known
	var seen: Dictionary = {}
	var out: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in mesh_tris(mesh):
		var key: Vector3 = p.snapped(Vector3.ONE * 0.0001)
		if not seen.has(key):
			seen[key] = true
			out.append(p)
	_vert_cache[mesh] = out
	return out


## The transform of `node` relative to `root`, for nodes that may not be in the tree.
static func rel_xf(node: Node, root: Node) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		var n3: Node3D = n as Node3D
		if n3 != null:
			xf = n3.transform * xf
		n = n.get_parent()
	return xf


## Every visible mesh under `root` (root included) placed by `root_xf`. Names in `skip` and
## their children are left out.
static func soup_of(root: Node, root_xf: Transform3D, skip: Array[String] = []) -> Soup:
	var soup: Soup = Soup.new()
	var local: PackedVector3Array = PackedVector3Array()
	var parts: Array[Node] = [root]
	parts.append_array(root.find_children("*", "GeometryInstance3D", true, false))
	for n: Node in parts:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible or _skipped(mi, root, skip):
			continue
		var tris: PackedVector3Array = mesh_tris(mi.mesh)
		var xf: Transform3D = root_xf * rel_xf(mi, root)
		for p: Vector3 in tris:
			local.append(xf * p)
	soup.add(local, Transform3D.IDENTITY)
	return soup


static func _skipped(n: Node, root: Node, skip: Array[String]) -> bool:
	var at: Node = n
	while at != null and at != root:
		if skip.has(String(at.name)):
			return true
		at = at.get_parent()
	return false


## The box shapes under `root`, as world AABBs placed by `root_xf`.
static func collider_boxes(root: Node, root_xf: Transform3D) -> Array[AABB]:
	var out: Array[AABB] = []
	for n: Node in root.find_children("*", "CollisionShape3D", true, false):
		var cs: CollisionShape3D = n as CollisionShape3D
		var xf: Transform3D = root_xf * rel_xf(cs, root)
		var box: BoxShape3D = cs.shape as BoxShape3D
		if box != null:
			out.append(xf * AABB(-box.size * 0.5, box.size))
			continue
		var cyl: CylinderShape3D = cs.shape as CylinderShape3D
		if cyl != null:
			out.append(xf * AABB(Vector3(-cyl.radius, -cyl.height * 0.5, -cyl.radius), Vector3(cyl.radius * 2.0, cyl.height, cyl.radius * 2.0)))
			continue
		var sph: SphereShape3D = cs.shape as SphereShape3D
		if sph != null:
			out.append(xf * AABB(-Vector3.ONE * sph.radius, Vector3.ONE * sph.radius * 2.0))
	return out


## The CollisionShape3D a physics ray or shape query `hit` met, or null.
static func shape_node(hit: Dictionary) -> CollisionShape3D:
	var body: CollisionObject3D = hit.get("collider") as CollisionObject3D
	if body == null or not hit.has("shape"):
		return null
	var owner_id: int = body.shape_find_owner(int(hit["shape"]))
	return body.shape_owner_get_owner(owner_id) as CollisionShape3D


static func union(boxes: Array[AABB]) -> AABB:
	if boxes.is_empty():
		return AABB()
	var out: AABB = boxes[0]
	for b: AABB in boxes:
		out = out.merge(b)
	return out


## Edges of `a` that pass through triangles of `b`, both ways, inside `region`. Stops at `limit`.
static func crossings(a: Soup, b: Soup, region: AABB, limit: int = 100000) -> int:
	var ta: PackedInt32Array = a.within(region)
	var tb: PackedInt32Array = b.within(region)
	if ta.is_empty() or tb.is_empty():
		return 0
	var n: int = _edge_hits(a, ta, b, tb, limit)
	if n < limit:
		n += _edge_hits(b, tb, a, ta, limit - n)
	return n


static func _edge_hits(a: Soup, ta: PackedInt32Array, b: Soup, tb: PackedInt32Array, limit: int) -> int:
	var n: int = 0
	for t: int in ta:
		for e: int in range(3):
			var p: Vector3 = a.tris[t * 3 + e]
			var q: Vector3 = a.tris[t * 3 + (e + 1) % 3]
			var d: Vector3 = q - p
			var seg_len: float = d.length()
			if seg_len <= TOUCH * 2.0:
				continue
			var u: Vector3 = d / seg_len
			p += u * TOUCH
			q -= u * TOUCH
			var seg: AABB = AABB(p, Vector3.ZERO).expand(q)
			for s: int in tb:
				if not b.tri_box(s).intersects(seg.grow(0.0005)):
					continue
				var b0: Vector3 = b.tris[s * 3]
				var nb: Vector3 = (b.tris[s * 3 + 1] - b0).cross(b.tris[s * 3 + 2] - b0)
				if nb.length_squared() < 1e-12:
					continue
				# An edge lying in the triangle's plane touches it, as two parts sharing a face do.
				if absf(u.dot(nb.normalized())) < 0.02:
					continue
				var hit: Variant = Geometry3D.segment_intersects_triangle(p, q, b0, b.tris[s * 3 + 1], b.tris[s * 3 + 2])
				if hit != null:
					n += 1
					if n >= limit:
						return n
	return n


## Pairs of triangles, one from each soup, that lie in one plane, face the same way and overlap:
## the two surfaces fight for the same pixels.
static func coplanar_overlaps(a: Soup, b: Soup, region: AABB, limit: int = 1000) -> int:
	var ta: PackedInt32Array = a.within(region)
	var tb: PackedInt32Array = b.within(region)
	var n: int = 0
	for t: int in ta:
		var a0: Vector3 = a.tris[t * 3]
		var a1: Vector3 = a.tris[t * 3 + 1]
		var a2: Vector3 = a.tris[t * 3 + 2]
		var na: Vector3 = (a1 - a0).cross(a2 - a0)
		if na.length_squared() < 1e-10:
			continue
		na = na.normalized()
		for s: int in tb:
			if not a.tri_box(t).grow(0.001).intersects(b.tri_box(s)):
				continue
			var b0: Vector3 = b.tris[s * 3]
			var b1: Vector3 = b.tris[s * 3 + 1]
			var b2: Vector3 = b.tris[s * 3 + 2]
			var nb: Vector3 = (b1 - b0).cross(b2 - b0)
			if nb.length_squared() < 1e-10:
				continue
			nb = nb.normalized()
			if na.dot(nb) < 0.9995 or absf(na.dot(b0 - a0)) > 0.0008:
				continue
			if _flat_overlap(na, PackedVector3Array([a0, a1, a2]), PackedVector3Array([b0, b1, b2])):
				n += 1
				if n >= limit:
					return n
	return n


static func _flat_overlap(normal: Vector3, ta: PackedVector3Array, tb: PackedVector3Array) -> bool:
	var u: Vector3 = normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = normal.cross(u)
	var pa: PackedVector2Array = PackedVector2Array()
	var pb: PackedVector2Array = PackedVector2Array()
	for p: Vector3 in ta:
		pa.append(Vector2(p.dot(u), p.dot(v)))
	for p: Vector3 in tb:
		pb.append(Vector2(p.dot(u), p.dot(v)))
	var ca: Vector2 = (pa[0] + pa[1] + pa[2]) / 3.0
	var cb: Vector2 = (pb[0] + pb[1] + pb[2]) / 3.0
	if Geometry2D.point_is_inside_triangle(ca, pb[0], pb[1], pb[2]) or Geometry2D.point_is_inside_triangle(cb, pa[0], pa[1], pa[2]):
		return true
	var hit: Array[PackedVector2Array] = Geometry2D.intersect_polygons(pa, pb)
	return not hit.is_empty()


## Distance along the ray to the first triangle of `soup`, or INF.
static func ray_hit(soup: Soup, from: Vector3, dir: Vector3, candidates: PackedInt32Array = PackedInt32Array()) -> float:
	var best: float = INF
	var list: PackedInt32Array = candidates
	if list.is_empty():
		list.resize(soup.count())
		for t: int in range(soup.count()):
			list[t] = t
	for t: int in list:
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, dir, soup.tris[t * 3], soup.tris[t * 3 + 1], soup.tris[t * 3 + 2])
		if hit != null:
			var d: float = from.distance_to(hit as Vector3)
			if d < best:
				best = d
	return best


## True when `p` lies inside the closed parts of `soup` (odd number of crossings upward).
static func inside(soup: Soup, p: Vector3) -> bool:
	var q: Vector3 = p + Vector3(0.0013, 1.0, 0.0007) * (soup.box.end.y - p.y + 1.0)
	var n: int = 0
	var seg: AABB = AABB(p, Vector3.ZERO).expand(q)
	for t: int in range(soup.count()):
		if not soup.tri_box(t).intersects(seg.grow(0.001)):
			continue
		if Geometry3D.segment_intersects_triangle(p, q, soup.tris[t * 3], soup.tris[t * 3 + 1], soup.tris[t * 3 + 2]) != null:
			n += 1
	return n % 2 == 1


## How far the horizontal footprint of `box` reaches past the rectangle `rect` (x, z) on each side:
## [north, east, south, west], positive outside.
static func overhang(box: AABB, rect: Rect2) -> PackedFloat32Array:
	return PackedFloat32Array([rect.position.y - box.position.z, box.end.x - rect.end.x, box.end.z - rect.end.y, rect.position.x - box.position.x])


static func side_name(i: int) -> String:
	return ["N", "E", "S", "W"][i]
