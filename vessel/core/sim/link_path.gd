class_name LinkPath
extends RefCounted
## The curve of a belt or pipe and the shape checks on it. Static helpers, no nodes.

## Metres between the samples the checks walk.
const STEP: float = 0.1
const BAKE: float = 0.05
## Handle length as a share of the distance to the neighbouring point.
const HANDLE: float = 0.4
const MAX_HANDLE: float = 1.2
const SLOPE_TOLERANCE: float = 0.5


## A curve from a through bends to b. a_dir and b_dir point out of their anchors, the way the
## path leaves them; zero lets the path leave toward its neighbour.
static func make(a: Vector3, a_dir: Vector3, bends: PackedVector3Array, b: Vector3, b_dir: Vector3) -> Curve3D:
	var pts: PackedVector3Array = PackedVector3Array([a])
	pts.append_array(bends)
	pts.append(b)
	var c: Curve3D = Curve3D.new()
	c.bake_interval = BAKE
	var n: int = pts.size()
	for i: int in n:
		var p: Vector3 = pts[i]
		var h_in: Vector3 = Vector3.ZERO
		var h_out: Vector3 = Vector3.ZERO
		if i == 0:
			var d: float = p.distance_to(pts[1])
			var dir: Vector3 = a_dir.normalized() if a_dir != Vector3.ZERO else (pts[1] - p).normalized()
			h_out = dir * minf(d * HANDLE, MAX_HANDLE)
		elif i == n - 1:
			var d: float = p.distance_to(pts[n - 2])
			var dir: Vector3 = b_dir.normalized() if b_dir != Vector3.ZERO else (pts[n - 2] - p).normalized()
			h_in = dir * minf(d * HANDLE, MAX_HANDLE)
		else:
			var t: Vector3 = (pts[i + 1] - pts[i - 1]).normalized()
			h_in = -t * minf(p.distance_to(pts[i - 1]) * HANDLE, MAX_HANDLE)
			h_out = t * minf(p.distance_to(pts[i + 1]) * HANDLE, MAX_HANDLE)
		c.add_point(p, h_in, h_out)
	return c


## Evenly spaced points along c, ends included.
static func samples(c: Curve3D, step: float = STEP) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var length: float = c.get_baked_length()
	var n: int = maxi(1, ceili(length / step))
	for i: int in n + 1:
		out.append(c.sample_baked(length * i / n, true))
	return out


## Steepest climb along c, in degrees.
static func max_slope(c: Curve3D) -> float:
	var pts: PackedVector3Array = samples(c)
	var worst: float = 0.0
	for i: int in range(1, pts.size()):
		var d: Vector3 = pts[i] - pts[i - 1]
		var flat: float = Vector2(d.x, d.z).length()
		worst = maxf(worst, rad_to_deg(atan2(absf(d.y), flat)))
	return worst


## Tightest bend radius along c, in metres (INF for a straight path).
static func min_radius(c: Curve3D) -> float:
	var pts: PackedVector3Array = samples(c)
	var tightest: float = INF
	for i: int in range(2, pts.size() - 2):
		var d1: Vector3 = pts[i] - pts[i - 2]
		var d2: Vector3 = pts[i + 2] - pts[i]
		if d1.length() < 0.0001 or d2.length() < 0.0001:
			continue
		var angle: float = d1.angle_to(d2)
		if angle > 0.0001:
			tightest = minf(tightest, (d1.length() + d2.length()) * 0.5 / angle)
	return tightest


## The direction of travel at distance offset along c.
static func tangent(c: Curve3D, offset: float) -> Vector3:
	var length: float = c.get_baked_length()
	var o0: float = clampf(offset - 0.05, 0.0, length)
	var o1: float = clampf(offset + 0.05, 0.0, length)
	return (c.sample_baked(o1, true) - c.sample_baked(o0, true)).normalized()
