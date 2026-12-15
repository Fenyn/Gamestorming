extends RefCounted
## Procedural meshes for the basin build: spires, the arch, crystals, basalt columns and the
## dry ice slab. Godot treats clockwise triangles as front faces.

## Metres below its base point that a spire's shaped body starts.
const SPIRE_ROOT := 4.0


static func _flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var nrm: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(nrm)
	st.add_vertex(a)
	st.set_normal(nrm)
	st.add_vertex(b)
	st.set_normal(nrm)
	st.add_vertex(c)


## A pointed prism along +y. The body runs from -sink to body, the tip ends at body + tip.
## squash flattens the cross-section on z (1 = round, 0.4 = a blade).
static func crystal(sides: int, radius: float, body: float, tip: float, sink: float, squash: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for k in range(sides):
		var a: float = TAU * float(k) / float(sides)
		var dx: float = cos(a) * radius
		var dz: float = sin(a) * radius * squash
		lo.append(Vector3(dx, -sink, dz))
		hi.append(Vector3(dx * 0.92, body, dz * 0.92))
	var apex := Vector3(0.0, body + tip, 0.0)
	for k in range(sides):
		var k1: int = (k + 1) % sides
		_flat_tri(st, lo[k], lo[k1], hi[k])
		_flat_tri(st, lo[k1], hi[k1], hi[k])
		_flat_tri(st, hi[k], hi[k1], apex)
	return st.commit()


## A hexagonal column with a flat top at y = 0 and its foot at y = -1, radius 0.5.
static func hex_column() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for k in range(6):
		var a: float = TAU * float(k) / 6.0
		lo.append(Vector3(cos(a) * 0.5, -1.0, sin(a) * 0.5))
		hi.append(Vector3(cos(a) * 0.5, 0.0, sin(a) * 0.5))
	var top := Vector3.ZERO
	for k in range(6):
		var k1: int = (k + 1) % 6
		_flat_tri(st, lo[k], lo[k1], hi[k])
		_flat_tri(st, lo[k1], hi[k1], hi[k])
		_flat_tri(st, top, hi[k], hi[k1])
	return st.commit()


## A cube of side 1 standing on y = 0.
static func cube_crystal() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for f in faces:
		var u: Vector3 = Vector3.UP if absf(f.y) < 0.5 else Vector3.RIGHT
		var v: Vector3 = f.cross(u)
		var o: Vector3 = f * 0.5 + Vector3(0.0, 0.5, 0.0)
		var p0: Vector3 = o - u * 0.5 - v * 0.5
		var p1: Vector3 = o + u * 0.5 - v * 0.5
		var p2: Vector3 = o + u * 0.5 + v * 0.5
		var p3: Vector3 = o - u * 0.5 + v * 0.5
		_flat_tri(st, p0, p1, p2)
		_flat_tri(st, p0, p2, p3)
	return _fix_winding(st.commit())


## Makes every triangle face away from the mesh centre. Used for the closed cube, whose faces are
## built from axis pairs without a fixed handedness.
static func _fix_winding(mesh: ArrayMesh) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var centre := Vector3(0.0, 0.5, 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, verts.size(), 3):
		var a: Vector3 = verts[t]
		var b: Vector3 = verts[t + 1]
		var c: Vector3 = verts[t + 2]
		var nrm: Vector3 = (c - a).cross(b - a)
		if nrm.dot((a + b + c) / 3.0 - centre) < 0.0:
			_flat_tri(st, a, c, b)
		else:
			_flat_tri(st, a, b, c)
	return st.commit()


## A rock spire standing on its local origin. Rings are stacked from 4 m below the ground to the
## top; strata ledges and noise roughen the outline and a wider cap sits on top.
## `sink` past SPIRE_ROOT adds one ring that deep at the base's width, for a spire on a slope.
static func spire(height: float, radius: float, lean: Vector2, cap: float, seed_value: int, sink: float = SPIRE_ROOT) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.9
	noise.fractal_octaves = 3
	var sides: int = 20
	var ys: Array[float] = []
	if sink > SPIRE_ROOT:
		ys.append(-sink)
	var shaped: int = maxi(int(height / 1.6), 16)
	for i in range(shaped):
		ys.append(-SPIRE_ROOT + (height + SPIRE_ROOT) * float(i) / float(shaped - 1))
	var rings: int = ys.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre_top := Vector3.ZERO
	for i in range(rings):
		var y: float = ys[i]
		var t: float = clampf((y + SPIRE_ROOT) / (height + SPIRE_ROOT), 0.0, 1.0)
		var hy: float = maxf(y, 0.0)
		var off := Vector2(lean.x, lean.y) * hy * (hy / height)
		var r: float = radius * pow(1.0 - 0.62 * t, 0.9)
		var cap_bell: float = exp(-pow((t - 0.9) / 0.05, 2.0))
		r *= 1.0 + (cap - 1.0) * cap_bell
		r *= 1.0 + 0.07 * sin(y * 0.85 + noise.get_noise_1d(y * 0.1) * 3.0)
		if i == rings - 1:
			r *= 0.55
		for k in range(sides):
			var a: float = TAU * float(k) / float(sides)
			var ca: float = cos(a)
			var sa: float = sin(a)
			var rr: float = r * (1.0 + 0.22 * noise.get_noise_3d(ca * 1.3, sa * 1.3, y * 0.07))
			st.add_vertex(Vector3(off.x + ca * rr, y, off.y + sa * rr))
		if i == rings - 1:
			centre_top = Vector3(off.x, y + r * 0.35, off.y)
	st.add_vertex(centre_top)
	var top_index: int = rings * sides
	for i in range(rings - 1):
		for k in range(sides):
			var k1: int = (k + 1) % sides
			var a: int = i * sides + k
			var b: int = i * sides + k1
			var c: int = (i + 1) * sides + k
			var d: int = (i + 1) * sides + k1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)
	for k in range(sides):
		var k1: int = (k + 1) % sides
		st.add_index((rings - 1) * sides + k)
		st.add_index((rings - 1) * sides + k1)
		st.add_index(top_index)
	st.generate_normals()
	return st.commit()


## The spire's centre line offset at height y, for its collision shapes.
static func spire_offset(height: float, lean: Vector2, y: float) -> Vector2:
	var hy: float = maxf(y, 0.0)
	return lean * hy * (hy / height)


## A rock arch from leg a to leg b (local positions, y is the ground under each leg).
## The tube is wider across the span than it is tall, like a fin.
static func arch(a: Vector3, b: Vector3, height: float, leg_r: float, top_r: float, seed_value: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.08
	noise.fractal_octaves = 3
	var sides: int = 22
	var rings: int = 64
	var sink: float = 5.0
	var base_y: float = minf(a.y, b.y) - sink
	var pts: Array[Vector3] = []
	for i in range(rings):
		var t: float = float(i) / float(rings - 1)
		var horiz: Vector3 = a.lerp(b, t)
		var s: float = sin(PI * t)
		pts.append(Vector3(horiz.x, base_y + (height + sink) * pow(s, 0.6), horiz.z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span: Vector3 = (b - a)
	span.y = 0.0
	var across: Vector3 = span.normalized().cross(Vector3.UP).normalized()
	for i in range(rings):
		var t: float = float(i) / float(rings - 1)
		var tangent: Vector3
		if i == 0:
			tangent = pts[1] - pts[0]
		elif i == rings - 1:
			tangent = pts[i] - pts[i - 1]
		else:
			tangent = pts[i + 1] - pts[i - 1]
		tangent = tangent.normalized()
		var up_v: Vector3 = tangent.cross(across).normalized()
		var s: float = sin(PI * t)
		var r: float = lerpf(leg_r, top_r, pow(s, 1.5))
		for k in range(sides):
			var ang: float = TAU * float(k) / float(sides)
			var p: Vector3 = pts[i]
			var dir: Vector3 = across * cos(ang) * 1.35 + up_v * sin(ang) * 0.85
			var q: Vector3 = p + dir * r
			var rr: float = r * (1.0 + 0.2 * noise.get_noise_3d(q.x, q.y, q.z))
			st.add_vertex(p + dir * rr)
	for i in range(rings - 1):
		for k in range(sides):
			var k1: int = (k + 1) % sides
			var i0: int = i * sides + k
			var i1: int = i * sides + k1
			var j0: int = (i + 1) * sides + k
			var j1: int = (i + 1) * sides + k1
			st.add_index(i0)
			st.add_index(j0)
			st.add_index(i1)
			st.add_index(i1)
			st.add_index(j0)
			st.add_index(j1)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	return mesh


## The arch's centre line at t in 0..1, for its collision shapes.
static func arch_point(a: Vector3, b: Vector3, height: float, t: float) -> Vector3:
	var base_y: float = minf(a.y, b.y) - 5.0
	var horiz: Vector3 = a.lerp(b, t)
	return Vector3(horiz.x, base_y + (height + 5.0) * pow(sin(PI * t), 0.6), horiz.z)


## A thin irregular disc of dry ice whose buried skirt reaches at most `reach` from the centre.
## UV.x is the distance from the centre over the radius.
static func slab(reach: float, thickness: float, seed_value: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.9
	noise.fractal_octaves = 3
	var sectors: int = 48
	var rings: int = 8
	var widest: float = 0.0
	for k in range(sectors):
		var a: float = TAU * float(k) / float(sectors)
		widest = maxf(widest, 1.0 + 0.22 * noise.get_noise_2d(cos(a) * 1.5, sin(a) * 1.5))
	var radius: float = reach / (widest * 1.03)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(Vector3(0.0, thickness, 0.0))
	for i in range(1, rings + 1):
		var t: float = float(i) / float(rings)
		for k in range(sectors):
			var a: float = TAU * float(k) / float(sectors)
			var edge: float = 1.0 + 0.22 * noise.get_noise_2d(cos(a) * 1.5, sin(a) * 1.5)
			var r: float = radius * t * edge
			var y: float = thickness * (1.0 - pow(t, 6.0) * 0.5) + 0.02 * noise.get_noise_2d(cos(a) * r * 2.0, sin(a) * r * 2.0)
			st.set_uv(Vector2(t, 0.0))
			st.add_vertex(Vector3(cos(a) * r, y, sin(a) * r))
	for k in range(sectors):
		var a: float = TAU * float(k) / float(sectors)
		var edge: float = 1.0 + 0.22 * noise.get_noise_2d(cos(a) * 1.5, sin(a) * 1.5)
		var r: float = radius * edge * 1.03
		st.set_uv(Vector2(1.03, 0.0))
		st.add_vertex(Vector3(cos(a) * r, -0.08, sin(a) * r))
	for k in range(sectors):
		var k1: int = (k + 1) % sectors
		st.add_index(0)
		st.add_index(1 + k)
		st.add_index(1 + k1)
	for i in range(1, rings + 1):
		for k in range(sectors):
			var k1: int = (k + 1) % sectors
			var a: int = 1 + (i - 1) * sectors + k
			var b: int = 1 + (i - 1) * sectors + k1
			var c: int = 1 + i * sectors + k
			var d: int = 1 + i * sectors + k1
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	st.generate_normals()
	return st.commit()
