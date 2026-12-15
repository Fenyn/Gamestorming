extends RefCounted
## Private helper for build_machines.gd. Merges pack models into one mesh with palette materials.

class Pal:
	extends RefCounted
	const MAT_DIR: String = "res://assets/materials/"

	const PAL_WHITE: String = "pal_white"
	const PAL_LIGHT: String = "pal_light"
	const PAL_GREY: String = "pal_grey"
	const PAL_DARK: String = "pal_dark"
	const PAL_BLACK: String = "pal_black"
	const PAL_ORANGE: String = "pal_orange"
	const PAL_GLOW: String = "pal_orange_glow"
	const FACTORY: String = "factory_white_orange"

	static var _cache: Dictionary = {}


	static func mat(name: String) -> Material:
		if _cache.has(name):
			return _cache[name] as Material
		var m: Material = load(MAT_DIR + name + ".tres") as Material
		_cache[name] = m
		return m


	static func flat(color: Color) -> Material:
		var key: String = "flat_" + color.to_html(false)
		if _cache.has(key):
			return _cache[key] as Material
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.8
		_cache[key] = m
		return m


	## Maps a source surface material to a palette material.
	## mode "factory": textured Factory Kit surfaces get the white and orange atlas.
	## mode "flat": flat-colour sources (Ozea, Kenney Space Kit) snap to the palette.
	## keep_greens leaves green and brown surfaces alone (plants and soil).
	static func to_palette(src: Material, mode: String, keep_greens: bool = false) -> Material:
		if src == null or not (src is BaseMaterial3D):
			return mat(PAL_LIGHT)
		var bm: BaseMaterial3D = src as BaseMaterial3D
		if mode == "factory":
			if bm.albedo_texture != null:
				return mat(FACTORY)
			return mat("pal_glass")
		if mode == "kaykit":
			return mat("kaykit_atlas")
		if mode == "keep":
			return src
		var c: Color = bm.albedo_color
		if c.s < 0.15:
			if c.v > 0.93:
				return mat(PAL_WHITE)
			if c.v < 0.03:
				return mat(PAL_BLACK)
			if c.v < 0.3:
				return mat(PAL_DARK)
			if c.v < 0.7:
				return mat(PAL_GREY)
			return mat(PAL_LIGHT)
		if keep_greens and ((c.h > 0.2 and c.h < 0.45) or (c.h > 0.03 and c.h < 0.12 and c.v < 0.4)):
			return flat(c)
		return mat(PAL_ORANGE)


class Bake:
	extends RefCounted
	var groups: Dictionary = {}
	var order: Array[String] = []
	var mats: Dictionary = {}

	func _st(key: String, m: Material) -> SurfaceTool:
		if groups.has(key):
			return groups[key] as SurfaceTool
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[key] = st
		mats[key] = m
		order.append(key)
		return st

	func add_surface(mesh: Mesh, surf: int, xf: Transform3D, m: Material) -> void:
		var fmt: String = "prim"
		if mesh is ArrayMesh:
			fmt = str((mesh as ArrayMesh).surface_get_format(surf) & 0x7F)
		var key: String = str(m.get_instance_id()) + "_" + fmt
		_st(key, m).append_from(mesh, surf, xf)

	## One triangle with a flat normal and uvs. The winding is fixed to match the normal.
	func tri(m: Material, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2 = Vector2.ZERO, ub: Vector2 = Vector2.ZERO, uc: Vector2 = Vector2.ZERO) -> void:
		var st: SurfaceTool = _st(str(m.get_instance_id()) + "_tri", m)
		var pb: Vector3 = b
		var pc: Vector3 = c
		var vb: Vector2 = ub
		var vc: Vector2 = uc
		if (b - a).cross(c - a).dot(n) > 0.0:
			pb = c
			pc = b
			vb = uc
			vc = ub
		st.set_normal(n)
		st.set_uv(ua)
		st.add_vertex(a)
		st.set_normal(n)
		st.set_uv(vb)
		st.add_vertex(pb)
		st.set_normal(n)
		st.set_uv(vc)
		st.add_vertex(pc)

	func quad(m: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ua: Vector2 = Vector2.ZERO, ub: Vector2 = Vector2.ZERO, uc: Vector2 = Vector2.ZERO, ud: Vector2 = Vector2.ZERO) -> void:
		tri(m, a, b, c, n, ua, ub, uc)
		tri(m, a, c, d, n, ua, uc, ud)

	func add_mesh(mesh: Mesh, xf: Transform3D, m: Material) -> void:
		for s: int in range(mesh.get_surface_count()):
			add_surface(mesh, s, xf, m)

	func box(center: Vector3, size: Vector3, m: Material) -> void:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = size
		add_mesh(bm, Transform3D(Basis.IDENTITY, center), m)

	func cyl(center: Vector3, radius: float, height: float, m: Material, basis: Basis = Basis.IDENTITY, top_radius: float = -1.0, segments: int = 20) -> void:
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = radius if top_radius < 0.0 else top_radius
		cm.bottom_radius = radius
		cm.height = height
		cm.radial_segments = segments
		cm.rings = 1
		add_mesh(cm, Transform3D(basis, center), m)

	func sphere(center: Vector3, radius: float, m: Material, segments: int = 12) -> void:
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = segments
		sm.rings = segments / 2
		add_mesh(sm, Transform3D(Basis.IDENTITY, center), m)

	func torus(center: Vector3, inner: float, outer: float, m: Material) -> void:
		var tm: TorusMesh = TorusMesh.new()
		tm.inner_radius = inner
		tm.outer_radius = outer
		tm.rings = 20
		tm.ring_segments = 8
		add_mesh(tm, Transform3D(Basis.IDENTITY, center), m)

	## Adds a model scene's meshes. `xf` is applied on top of each node's transform inside the model.
	func add_model(path: String, xf: Transform3D, mode: String, keep_greens: bool = false, only: String = "", skip: String = "") -> void:
		var root: Node = (load(path) as PackedScene).instantiate()
		var list: Array[MeshInstance3D] = []
		_collect(root, list)
		for mi: MeshInstance3D in list:
			if only != "" and mi.name != only:
				continue
			if skip != "" and mi.name == skip:
				continue
			var rel: Transform3D = xf * _rel(mi, root)
			for s: int in range(mi.mesh.get_surface_count()):
				var m: Material = mi.mesh.surface_get_material(s)
				add_surface(mi.mesh, s, rel, remap_for(m, mode, keep_greens))
		root.free()

	## Like add_model, but surface index s gets mats[s] (the last entry repeats).
	func add_model_mats(path: String, xf: Transform3D, mats_by_surface: Array[Material]) -> void:
		var root: Node = (load(path) as PackedScene).instantiate()
		var list: Array[MeshInstance3D] = []
		_collect(root, list)
		for mi: MeshInstance3D in list:
			var rel: Transform3D = xf * _rel(mi, root)
			for s: int in range(mi.mesh.get_surface_count()):
				add_surface(mi.mesh, s, rel, mats_by_surface[mini(s, mats_by_surface.size() - 1)])
		root.free()

	func remap_for(m: Material, mode: String, keep_greens: bool) -> Material:
		return Pal.to_palette(m, mode, keep_greens)

	func build() -> ArrayMesh:
		var out: ArrayMesh = ArrayMesh.new()
		for key: String in order:
			var st: SurfaceTool = groups[key] as SurfaceTool
			st.set_material(mats[key] as Material)
			st.commit(out)
		return out

	func _collect(n: Node, out: Array[MeshInstance3D]) -> void:
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			out.append(n as MeshInstance3D)
		for c: Node in n.get_children():
			_collect(c, out)

	func _rel(n: Node3D, root: Node) -> Transform3D:
		var xf: Transform3D = Transform3D.IDENTITY
		var cur: Node = n
		while cur != root and cur != null:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		return xf


## Bounding box of a model in its own space (all meshes, optional name filter).
static func model_aabb(path: String, yaw_deg: float = 0.0, only: String = "", skip: String = "") -> AABB:
	var root: Node = (load(path) as PackedScene).instantiate()
	var list: Array[MeshInstance3D] = []
	_collect_static(root, list)
	var box: AABB = AABB()
	var first: bool = true
	var rot: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3.ZERO)
	for mi: MeshInstance3D in list:
		if only != "" and mi.name != only:
			continue
		if skip != "" and mi.name == skip:
			continue
		var xf: Transform3D = Transform3D.IDENTITY
		var cur: Node = mi
		while cur != root and cur != null:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var b: AABB = rot * xf * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	root.free()
	return box


static func _collect_static(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		_collect_static(c, out)


## Transform that fits a model into a footprint rectangle centred at `center` (x, z) with its base at y0.
## stretch: scale x and z separately to fill the rectangle; y gets the geometric mean, capped by hmax.
## Returns the transform; the caller applies it to every part of the model.
static func fit_xf(box: AABB, yaw_deg: float, center: Vector2, size: Vector2, stretch: bool, hmax: float = 0.0, y0: float = 0.0, hfix: float = 0.0) -> Transform3D:
	var sx: float = size.x / box.size.x
	var sz: float = size.y / box.size.z
	var sy: float = 0.0
	if stretch:
		sy = sqrt(sx * sz)
	else:
		var u: float = minf(sx, sz)
		sx = u
		sz = u
		sy = u
	if hmax > 0.0:
		sy = minf(sy, hmax / box.size.y)
	if hfix > 0.0:
		sy = hfix / box.size.y
	var sc: Basis = Basis.from_scale(Vector3(sx, sy, sz))
	var rot: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var mid: Vector3 = box.get_center()
	var pos: Vector3 = Vector3(center.x - mid.x * sx, y0 - box.position.y * sy, center.y - mid.z * sz)
	return Transform3D(sc, pos) * Transform3D(rot, Vector3.ZERO)
