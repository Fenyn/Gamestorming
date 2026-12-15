extends RefCounted
## Height and mask field of the basin, read from tools/world/layout.json.
## The build script samples it on the terrain grid; nothing at runtime uses it.

var step: float
var x_min: float
var x_max: float
var z_min: float
var z_max: float
var flat_margin: float

var floor_r: float
var floor_h: float

var pond_c: Vector2
var pond_r: float
var pond_depth: float

var crest_r: float
var crest_h: float
var crest_var: float
var crest_r_var: float
var wall_start: float
var wall_var: float
var talus_h: float
var talus_share: float
var bench_lo: float
var bench_hi: float
var bench_share: float
var gully_depth: float
var gully_freq: float
var fan_h: float
var fan_share: float
var flank_power: float
var flank_ray_amp: float

## x, z, radius, height of each flat pad (fluorite pad, ice shelf).
var pads: Array[Vector4] = []
var pad_skirts: PackedFloat32Array = PackedFloat32Array()
var shelf_c: Vector2
var shelf_r: float
var shelf_ice_reach: float

var route_pos: PackedVector2Array = PackedVector2Array()
var route_h: PackedFloat32Array = PackedFloat32Array()
var route_hw: PackedFloat32Array = PackedFloat32Array()
var route_edge: PackedFloat32Array = PackedFloat32Array()

var plain_h: float
var plain_low_amp: float
var plain_mid_amp: float
var plain_fine_amp: float

var mesa_c: PackedVector2Array = PackedVector2Array()
var mesa_r: PackedFloat32Array = PackedFloat32Array()
var mesa_h: PackedFloat32Array = PackedFloat32Array()
var mesa_cliff: PackedFloat32Array = PackedFloat32Array()
var mesa_talus: PackedFloat32Array = PackedFloat32Array()
var mesa_warp: PackedFloat32Array = PackedFloat32Array()
var mesa_icy: PackedByteArray = PackedByteArray()

var wall_width: float
var wall_h: float
var wall_noise_amp: float

var crater_c: PackedVector2Array = PackedVector2Array()
var crater_r: PackedFloat32Array = PackedFloat32Array()
var crater_depth_ratio: float
var crater_rim_ratio: float
var _crater_buckets: Dictionary = {}
const BUCKET := 64.0

var far_height: float
var far_ramp: float
var terrace_step: float

var _n_low: FastNoiseLite
var _n_mid: FastNoiseLite
var _n_fine: FastNoiseLite
var _n_gully: FastNoiseLite
var _n_crest: FastNoiseLite
var _n_mesa: FastNoiseLite
var _n_wall: FastNoiseLite
var _n_far: FastNoiseLite
var _n_ice: FastNoiseLite


static func v2(value: Variant) -> Vector2:
	var a: Array = value as Array
	return Vector2(float(a[0]), float(a[1]))


func _init(layout: Dictionary) -> void:
	var seed_base: int = int(layout["seed"])
	step = float(layout["grid_step"])
	var b: Dictionary = layout["bounds"] as Dictionary
	x_min = float(b["x_min"])
	x_max = float(b["x_max"])
	z_min = float(b["z_min"])
	z_max = float(b["z_max"])
	flat_margin = float(layout["flat_margin"])

	var fl: Dictionary = layout["floor"] as Dictionary
	floor_r = float(fl["radius"])
	floor_h = float(fl["height"])

	var pd: Dictionary = layout["pond"] as Dictionary
	pond_c = v2(pd["centre"])
	pond_r = float(pd["radius"])
	pond_depth = float(pd["depth"])

	var rim: Dictionary = layout["rim"] as Dictionary
	crest_r = float(rim["crest_radius"])
	crest_h = float(rim["crest_height"])
	crest_var = float(rim["crest_variation"])
	crest_r_var = float(rim["crest_radius_variation"])
	wall_start = float(rim["wall_start"])
	wall_var = float(rim["wall_start_variation"])
	talus_h = float(rim["talus_height"])
	talus_share = float(rim["talus_share"])
	bench_lo = float(rim["bench_low"])
	bench_hi = float(rim["bench_high"])
	bench_share = float(rim["bench_share"])
	gully_depth = float(rim["gully_depth"])
	gully_freq = float(rim["gully_frequency"])
	fan_h = float(rim["fan_height"])
	fan_share = float(rim["fan_share"])
	flank_power = float(rim["flank_power"])
	flank_ray_amp = float(rim["flank_ray_amp"])

	for key in ["fluorite_pad", "ice_shelf"]:
		var p: Dictionary = layout[key] as Dictionary
		var c: Vector2 = v2(p["centre"])
		pads.append(Vector4(c.x, c.y, float(p["radius"]), float(p["height"])))
		pad_skirts.append(float(p["skirt"]))
	var shelf: Dictionary = layout["ice_shelf"] as Dictionary
	shelf_c = v2(shelf["centre"])
	shelf_r = float(shelf["radius"])
	shelf_ice_reach = float(shelf["ice_reach"])

	for node_v in layout["route"] as Array:
		var node: Dictionary = node_v as Dictionary
		route_pos.append(Vector2(float(node["x"]), float(node["z"])))
		route_h.append(float(node["h"]))
		route_hw.append(float(node["half_width"]))
		route_edge.append(float(node["edge"]))

	var pl: Dictionary = layout["plain"] as Dictionary
	plain_h = float(pl["height"])
	plain_low_amp = float(pl["low_amp"])
	plain_mid_amp = float(pl["mid_amp"])
	plain_fine_amp = float(pl["fine_amp"])
	_n_low = _noise(seed_base + 1, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, float(pl["low_frequency"]), 3, FastNoiseLite.FRACTAL_FBM)
	_n_mid = _noise(seed_base + 2, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, float(pl["mid_frequency"]), 4, FastNoiseLite.FRACTAL_FBM)
	_n_fine = _noise(seed_base + 3, FastNoiseLite.TYPE_SIMPLEX, float(pl["fine_frequency"]), 2, FastNoiseLite.FRACTAL_FBM)
	_n_gully = _noise(seed_base + 4, FastNoiseLite.TYPE_SIMPLEX, 1.0, 4, FastNoiseLite.FRACTAL_RIDGED)
	_n_crest = _noise(seed_base + 5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0, 3, FastNoiseLite.FRACTAL_FBM)
	_n_mesa = _noise(seed_base + 6, FastNoiseLite.TYPE_SIMPLEX, 0.012, 4, FastNoiseLite.FRACTAL_FBM)
	_n_ice = _noise(seed_base + 9, FastNoiseLite.TYPE_SIMPLEX, 0.03, 3, FastNoiseLite.FRACTAL_FBM)

	for m_v in layout["mesas"] as Array:
		var m: Dictionary = m_v as Dictionary
		mesa_c.append(v2(m["centre"]))
		mesa_r.append(float(m["radius"]))
		mesa_h.append(float(m["height"]))
		mesa_cliff.append(float(m["cliff"]))
		mesa_talus.append(float(m["talus"]))
		mesa_warp.append(float(m["warp"]))
		mesa_icy.append(1 if bool(m["icy"]) else 0)

	var ew: Dictionary = layout["edge_wall"] as Dictionary
	wall_width = float(ew["width"])
	wall_h = float(ew["height"])
	wall_noise_amp = float(ew["noise_amp"])
	_n_wall = _noise(seed_base + 7, FastNoiseLite.TYPE_SIMPLEX, float(ew["noise_frequency"]), 4, FastNoiseLite.FRACTAL_FBM)

	var far: Dictionary = layout["far"] as Dictionary
	far_height = float(far["height"])
	far_ramp = float(far["ramp"])
	terrace_step = float(far["terrace_step"])
	_n_far = _noise(seed_base + 8, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, float(far["frequency"]), 4, FastNoiseLite.FRACTAL_FBM)

	var cr: Dictionary = layout["craters"] as Dictionary
	crater_depth_ratio = float(cr["depth_ratio"])
	crater_rim_ratio = float(cr["rim_ratio"])
	_place_craters(cr, seed_base + 30)


func _noise(seed_value: int, kind: FastNoiseLite.NoiseType, freq: float, octaves: int, fractal: FastNoiseLite.FractalType) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = kind
	n.frequency = freq
	n.fractal_type = fractal
	n.fractal_octaves = octaves
	return n


func _place_craters(cr: Dictionary, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var want: int = int(cr["count"])
	var r_min: float = float(cr["radius_min"])
	var r_max: float = float(cr["radius_max"])
	var keep_main: float = float(cr["keep_out_main"])
	var keep_route: float = float(cr["keep_out_route"])
	var keep_pad: float = float(cr["keep_out_pad"])
	var attempts: int = int(cr["attempts"])
	for _i in range(attempts):
		if crater_c.size() >= want:
			break
		var r: float = lerpf(r_min, r_max, pow(rng.randf(), 2.2))
		var c := Vector2(rng.randf_range(x_min + 40.0, x_max - 40.0), rng.randf_range(z_min + 40.0, z_max - 40.0))
		if c.length() < keep_main + r:
			continue
		if route_distance(c.x, c.y).x < keep_route + r * 1.5:
			continue
		var bad: bool = false
		for p in pads:
			if c.distance_to(Vector2(p.x, p.y)) < p.z + keep_pad + r * 1.5:
				bad = true
		for k in range(mesa_c.size()):
			if c.distance_to(mesa_c[k]) < mesa_r[k] + mesa_cliff[k] + r:
				bad = true
		for k in range(crater_c.size()):
			if c.distance_to(crater_c[k]) < (crater_r[k] + r) * 1.1:
				bad = true
		if bad:
			continue
		crater_c.append(c)
		crater_r.append(r)
	for k in range(crater_c.size()):
		var reach: float = crater_r[k] * 2.6
		var bx0: int = int(floor((crater_c[k].x - reach) / BUCKET))
		var bx1: int = int(floor((crater_c[k].x + reach) / BUCKET))
		var bz0: int = int(floor((crater_c[k].y - reach) / BUCKET))
		var bz1: int = int(floor((crater_c[k].y + reach) / BUCKET))
		for bx in range(bx0, bx1 + 1):
			for bz in range(bz0, bz1 + 1):
				var key: Vector2i = Vector2i(bx, bz)
				if not _crater_buckets.has(key):
					_crater_buckets[key] = PackedInt32Array()
				var list: PackedInt32Array = _crater_buckets[key] as PackedInt32Array
				list.append(k)
				_crater_buckets[key] = list


## Distance to the route centre line, and the route height, half width and edge there.
func route_distance(x: float, z: float) -> Vector4:
	var p := Vector2(x, z)
	var best := Vector4(INF, 0.0, 0.0, 0.0)
	for i in range(route_pos.size() - 1):
		var a: Vector2 = route_pos[i]
		var b: Vector2 = route_pos[i + 1]
		var ab: Vector2 = b - a
		var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d: float = p.distance_to(a + ab * t)
		if d < best.x:
			best = Vector4(d, lerpf(route_h[i], route_h[i + 1], t), lerpf(route_hw[i], route_hw[i + 1], t), lerpf(route_edge[i], route_edge[i + 1], t))
	return best


func _smooth(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func outer_height(x: float, z: float) -> float:
	var h: float = plain_h + plain_low_amp * _n_low.get_noise_2d(x, z) + plain_mid_amp * _n_mid.get_noise_2d(x, z) + plain_fine_amp * _n_fine.get_noise_2d(x, z)
	var key := Vector2i(int(floor(x / BUCKET)), int(floor(z / BUCKET)))
	if _crater_buckets.has(key):
		var list: PackedInt32Array = _crater_buckets[key] as PackedInt32Array
		for k in list:
			var r: float = crater_r[k]
			var u: float = Vector2(x, z).distance_to(crater_c[k]) / r
			if u > 2.6:
				continue
			var rim: float = r * crater_rim_ratio
			var depth: float = r * crater_depth_ratio
			if u < 1.0:
				h += rim + depth * (u * u - 1.0)
			else:
				h += rim * pow(u, -3.0) * _smooth(2.6, 1.6, u)
	for k in range(mesa_c.size()):
		var d: float = Vector2(x, z).distance_to(mesa_c[k])
		var outer: float = mesa_r[k] + mesa_cliff[k] + mesa_talus[k] + mesa_warp[k]
		if d > outer:
			continue
		var dw: float = d + mesa_warp[k] * _n_mesa.get_noise_2d(x, z)
		var r: float = mesa_r[k]
		var cliff: float = _smooth(r + mesa_cliff[k], r, dw)
		var talus: float = _smooth(r + mesa_cliff[k] + mesa_talus[k], r, dw)
		h += mesa_h[k] * (0.8 * cliff + 0.2 * talus) - 1.5 * cliff * absf(_n_fine.get_noise_2d(x * 0.3, z * 0.3))
	var din: float = minf(minf(x - x_min, x_max - x), minf(z - z_min, z_max - z))
	var lift: float = 0.0
	if din < wall_width:
		var t: float = _smooth(wall_width, 0.0, din + wall_noise_amp * 0.6 * _n_wall.get_noise_2d(x, z))
		lift += t * (wall_h + wall_noise_amp * _n_wall.get_noise_2d(z * 1.7, x * 1.7))
	if din < 0.0:
		var ramp: float = _smooth(0.0, far_ramp, -din)
		lift += ramp * far_height * clampf(0.5 + 0.6 * _n_far.get_noise_2d(x, z), 0.0, 1.0)
	if lift > 0.0:
		h += _terrace(lift, terrace_step)
	return h


## Flat benches joined by steep risers, so raised ground reads as mesas.
func _terrace(v: float, step_h: float) -> float:
	var q: float = v / step_h
	return (floor(q) + _smooth(0.72, 0.96, q - floor(q))) * step_h


func crater_height(x: float, z: float, outer: float) -> float:
	var r: float = sqrt(x * x + z * z)
	if r <= wall_start:
		return floor_h
	var cx: float = x / r
	var cz: float = z / r
	var crest: float = crest_h + crest_var * _n_crest.get_noise_2d(cx * 3.0, cz * 3.0)
	var wobble: float = _n_crest.get_noise_2d(cx * 5.0 + 17.0, cz * 5.0 - 9.0)
	var ws: float = wall_start + wall_var * (0.5 + 0.5 * wobble)
	var cr: float = crest_r + crest_r_var * wobble
	if r <= ws:
		return floor_h
	var ring: float = crest_r * gully_freq
	if r <= cr:
		var u: float = (r - ws) / (cr - ws)
		var cut: float = _smooth(0.14, 0.5, u) * (1.0 - _smooth(0.82, 1.0, u))
		var gully: float = _n_gully.get_noise_3d(cx * ring, cz * ring, r * gully_freq * 0.25) * 0.5 + 0.5
		var wall: float = bench_share * _smooth(talus_share * 0.5, bench_lo, u) + (1.0 - bench_share) * _smooth(bench_hi, 1.0, u)
		var h: float = talus_h * _smooth(0.0, talus_share, u) + (crest - talus_h) * wall
		h -= gully_depth * cut * gully
		h += fan_h * gully * sin(clampf(u / fan_share, 0.0, 1.0) * PI)
		return maxf(h, floor_h)
	var fall: float = pow(cr / r, flank_power)
	var ray: float = flank_ray_amp * _n_gully.get_noise_3d(cx * ring * 0.6, cz * ring * 0.6, r * 0.004) * 4.0 * fall * (1.0 - fall)
	var flank: float = lerpf(outer, crest, fall) + ray
	return maxf(flank, outer)


func height(x: float, z: float) -> float:
	var outer: float = outer_height(x, z)
	var h: float = crater_height(x, z, outer)
	var rd: Vector4 = route_distance(x, z)
	if rd.x < rd.z + rd.w:
		var b: float = _smooth(rd.z + rd.w, rd.z, rd.x)
		h = lerpf(h, rd.y, b)
	for i in range(pads.size()):
		var p: Vector4 = pads[i]
		var d: float = Vector2(x, z).distance_to(Vector2(p.x, p.y))
		var inner: float = p.z + flat_margin
		if d <= inner:
			h = p.w
		elif d < inner + pad_skirts[i]:
			h = lerpf(p.w, h, _smooth(inner, inner + pad_skirts[i], d))
	var r0: float = sqrt(x * x + z * z)
	if r0 <= floor_r + flat_margin:
		h = floor_h
	var dp: float = Vector2(x, z).distance_to(pond_c)
	if dp < pond_r:
		var q: float = 1.0 - (dp / pond_r) * (dp / pond_r)
		h = floor_h - pond_depth * q * q
	return h


## 1 on the ice shelf and on icy mesas, fading at their edges.
func ice_mask(x: float, z: float) -> float:
	var m: float = 0.0
	var d: float = Vector2(x, z).distance_to(shelf_c)
	var wob: float = shelf_ice_reach * 0.6 * _n_ice.get_noise_2d(x, z)
	m = maxf(m, _smooth(shelf_r + shelf_ice_reach + wob, shelf_r * 0.6, d))
	for k in range(mesa_c.size()):
		if mesa_icy[k] == 0:
			continue
		var dm: float = Vector2(x, z).distance_to(mesa_c[k]) + mesa_warp[k] * _n_mesa.get_noise_2d(x, z)
		m = maxf(m, _smooth(mesa_r[k] + mesa_cliff[k] + mesa_talus[k] * 0.6, mesa_r[k], dm))
	return m


## 1 on ground where the build grid applies.
func build_mask(x: float, z: float) -> float:
	var m: float = 0.0
	if sqrt(x * x + z * z) <= floor_r:
		m = 1.0
	for p in pads:
		if Vector2(x, z).distance_to(Vector2(p.x, p.y)) <= p.z:
			m = 1.0
	if Vector2(x, z).distance_to(pond_c) < pond_r:
		m = 0.0
	return m
