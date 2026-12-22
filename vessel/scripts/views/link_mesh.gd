class_name LinkMesh
extends RefCounted
## Builds belt and pipe meshes along a curve, in the curve's own space.
## Pipes: a tube with UV.x in metres along it and COLOR.r the height within the cross-section,
## which shaders/fluid_glass.gdshader reads. Belts: a wooden channel on legs, UV.x in metres.

const STEP: float = 0.1
const PIPE_SIDES: int = 12
const BELT_HALF: float = 0.22
const BELT_DEPTH: float = 0.05
const RAIL: float = 0.04
const LEG_EVERY: float = 1.5
const LEG_SIZE: float = 0.06
## No legs under a belt that starts this close to the floor.
const LEG_MIN_HEIGHT: float = 0.15


static func pipe(c: Curve3D, radius: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length: float = c.get_baked_length()
	var n: int = maxi(1, ceili(length / STEP))
	var normal: Vector3 = Vector3.ZERO
	var prev_t: Vector3 = Vector3.ZERO
	for i: int in n + 1:
		var o: float = length * i / n
		var p: Vector3 = c.sample_baked(o, true)
		var t: Vector3 = LinkPath.tangent(c, o)
		if i == 0:
			var side: Vector3 = Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
			normal = side.cross(t).cross(t).normalized() * -1.0
		else:
			# Parallel transport keeps the rings from twisting.
			var axis: Vector3 = prev_t.cross(t)
			if axis.length() > 0.00001:
				normal = normal.rotated(axis.normalized(), prev_t.angle_to(t))
		normal = (normal - t * normal.dot(t)).normalized()
		var bi: Vector3 = t.cross(normal).normalized()
		prev_t = t
		for k: int in PIPE_SIDES + 1:
			var a: float = TAU * k / PIPE_SIDES
			var d: Vector3 = normal * cos(a) + bi * sin(a)
			st.set_normal(d)
			st.set_color(Color((d.y + 1.0) * 0.5, 0.0, 0.0))
			st.set_uv(Vector2(o, float(k) / PIPE_SIDES))
			st.add_vertex(p + d * radius)
	var ring: int = PIPE_SIDES + 1
	for i: int in n:
		for k: int in PIPE_SIDES:
			var a0: int = i * ring + k
			var b0: int = (i + 1) * ring + k
			st.add_index(a0)
			st.add_index(b0)
			st.add_index(a0 + 1)
			st.add_index(a0 + 1)
			st.add_index(b0)
			st.add_index(b0 + 1)
	return st.commit()


## A U-shaped channel: the bed and two rails, swept along c with the belt kept upright.
static func belt(c: Curve3D) -> ArrayMesh:
	var profile: PackedVector2Array = PackedVector2Array([
		Vector2(-BELT_HALF, -BELT_DEPTH), Vector2(BELT_HALF, -BELT_DEPTH),
		Vector2(BELT_HALF, RAIL), Vector2(BELT_HALF - RAIL, RAIL),
		Vector2(BELT_HALF - RAIL, 0.0), Vector2(-BELT_HALF + RAIL, 0.0),
		Vector2(-BELT_HALF + RAIL, RAIL), Vector2(-BELT_HALF, RAIL),
	])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length: float = c.get_baked_length()
	var n: int = maxi(1, ceili(length / STEP))
	var frames: Array[Transform3D] = []
	for i: int in n + 1:
		frames.append(upright_frame(c, length * i / n))
	var m: int = profile.size()
	for e: int in m:
		var p0: Vector2 = profile[e]
		var p1: Vector2 = profile[(e + 1) % m]
		var edge: Vector2 = p1 - p0
		# Outward normal of a counter-clockwise profile edge (side, up).
		var nrm2: Vector2 = Vector2(edge.y, -edge.x).normalized()
		for i: int in n:
			var f0: Transform3D = frames[i]
			var f1: Transform3D = frames[i + 1]
			var o0: float = length * i / n
			var o1: float = length * (i + 1) / n
			var q: Array[Vector3] = [
				f0 * Vector3(p0.x, p0.y, 0.0), f0 * Vector3(p1.x, p1.y, 0.0),
				f1 * Vector3(p1.x, p1.y, 0.0), f1 * Vector3(p0.x, p0.y, 0.0)]
			var nrm: Vector3 = (f0.basis.x * nrm2.x + f0.basis.y * nrm2.y).normalized()
			var uv: Array[Vector2] = [Vector2(o0, 0.0), Vector2(o0, 1.0), Vector2(o1, 1.0), Vector2(o1, 0.0)]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(nrm)
				st.set_uv(uv[idx])
				st.add_vertex(q[idx])
	var legs: int = floori(length / LEG_EVERY)
	for i: int in range(1, legs + 1):
		var f: Transform3D = upright_frame(c, minf(length, i * LEG_EVERY))
		var top: Vector3 = f.origin - Vector3(0.0, BELT_DEPTH, 0.0)
		if top.y > LEG_MIN_HEIGHT:
			_box(st, Vector3(top.x, top.y * 0.5, top.z), Vector3(LEG_SIZE, top.y, LEG_SIZE))
	return st.commit()


## At distance o along c: origin on the curve, x across the belt (level), y up, z along it.
static func upright_frame(c: Curve3D, o: float) -> Transform3D:
	var t: Vector3 = LinkPath.tangent(c, o)
	var side: Vector3 = Vector3.UP.cross(t)
	if side.length() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var up: Vector3 = t.cross(side).normalized()
	return Transform3D(Basis(side, up, t), c.sample_baked(o, true))


static func _box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var faces: Array = [
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.FORWARD, Vector3.LEFT, Vector3.UP], [Vector3.BACK, Vector3.RIGHT, Vector3.UP],
	]
	for f: Array in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c: Vector3 = center + nrm * Vector3(h.x, 0.0, h.z).abs().dot(nrm.abs())
		var du: Vector3 = u * Vector3(h.x, 0.0, h.z).abs().dot(u.abs())
		var dv: Vector3 = v * h.y
		var q: Array[Vector3] = [c - du - dv, c + du - dv, c + du + dv, c - du + dv]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(q[idx])
