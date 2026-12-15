extends SceneTree
## Bakes pack models and kit parts into one mesh per machine and writes scenes/machines/<id>.tscn.
## Needs assets/materials from build_materials.gd and the effect scenes from
## tools/fx/build_machine_fx.gd. Run:
##   godot --headless --path . --script res://tools/assets/build_machines.gd [-- id id ...]
##
## Machine frame: origin at the footprint centre on the ground, -Z is the front (north at rotation 0).
## Every port in data/machines.json gets a fitting under the Ports node and a marker, both at the
## middle of the port cell's outer edge: belt_in / belt_out (belt_in_2 ... for more) on the ground,
## pipe_port_1 ... at pipe height, in data order. A footprint edge that carries a port has the body
## set back so the fitting stands clear of it. Machines without data ports get no fittings.
## Belt and pipe pieces put their markers on the middle of their cell edges.
## The Fx node holds the machine's effects, placed at the spots the body gives them.

const Lib = preload("res://tools/assets/bake_lib.gd")
const FX_DIR: String = "res://scenes/fx/machines/"
const FX_SCRIPT: String = "res://scenes/fx/machines/machine_fx.gd"

const KF: String = "res://assets/models/kenney/factory-kit/"
const KS: String = "res://assets/models/kenney/space-kit/"
const KK: String = "res://assets/models/kaykit/"
const QT: String = "res://assets/models/quaternius/"
const OZ: String = "res://assets/models/ozea/"

const BAKED: String = "res://assets/models/baked/"
const BAKED_OZEA: String = "res://assets/models/ozea/baked/"
const OUT: String = "res://scenes/machines/"

const GAP: float = 0.1
const LAYER_MACHINES: int = 4

const BELT_TOP: float = 0.225
const RAIL_W: float = 0.15
const RAIL_H: float = 0.3
const PIPE_Y: float = 0.2
const PIPE_FLANGE_R: float = 0.2
## The pond is a pan at most this deep below its full waterline (y = 0 in the pump's scene), and
## the pump's intake strainer starts this far under the waterline.
const POND_DEPTH: float = 0.3
const INTAKE_UNDER: float = 0.35

## How deep a fitting reaches into the footprint from the edge, and how far a body stands back
## from an edge with a port. The overlap hides the seam.
const FIT_DEPTH: float = 0.3
const PORT_SETBACK: float = 0.25
## A pipe fitting's stub runs this far in, to meet bodies that stand further back.
const PIPE_STUB_END: float = 0.56

## Collider grid: cells VOX across and VOX_Y high. Mesh points are taken every SAMPLE_STEP over
## each triangle; each box is shrunk to the points inside it and padded by COLLIDER_PAD.
const VOX: float = 0.25
const VOX_Y: float = 0.125
const SAMPLE_STEP: float = 0.04
const COLLIDER_PAD: float = 0.02
const TOP_TRIM: float = 0.005
const MIN_THICK: float = 0.02
## Boxes in neighbouring layers whose outlines differ by no more than this join into one.
const STACK_TOL: float = 0.04
## A turbine's lowest blade tip passes this far over the top of the player's capsule.
const HEAD_CLEAR: float = 0.05
## Parts left out of the collider: they move, glow or are effects.
const LOOSE_PARTS: Array[String] = ["Arm", "Rotor", "Lamp", "Fx"]
## Mesh nodes whose collider the machine adds itself in _extra_shapes, left out of the boxes.
const SHAPED_PARTS: Array[String] = ["Drum"]

var _only: PackedStringArray = []
var _data: GameData
var _fittings: Dictionary = {}
var _fx: Array[Dictionary] = []
## Collision shapes a machine adds beside its mesh boxes for the next _emit: {name, shape, xf}.
var _extra_shapes: Array[Dictionary] = []


func _init() -> void:
	for d: String in [BAKED, BAKED_OZEA, OUT]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	_data = GameData.load_dir()
	if not _data.errors.is_empty():
		push_error("data/ does not load: %s" % "; ".join(_data.errors))
		quit(1)
		return
	_only = OS.get_cmdline_user_args()
	for id: String in _ids():
		if _only.size() > 0 and not _only.has(id):
			continue
		call("_m_" + id)
		print("built ", id)
	quit()


func _ids() -> PackedStringArray:
	return PackedStringArray([
		"lander", "solar_panel", "wind_turbine", "battery", "power_pole", "drill", "smelter", "assembler",
		"crate", "belt", "belt_straight", "belt_corner_left", "belt_corner_right", "inserter", "splitter",
		"lab", "regolith_oven", "dust_spreader", "air_sampler", "pipe", "pipe_straight", "pipe_elbow",
		"pipe_tee", "pipe_cross", "pipe_cap", "tank", "chemical_plant", "pfc_emitter", "ice_vaporiser", "electrolyser",
		"grow_box", "water_pump", "water_extractor",
	])


# ---------------------------------------------------------------- helpers

func _pal(name: String) -> Material:
	return Lib.Pal.mat(name)


func _fit(bake: Lib.Bake, path: String, mode: String, center: Vector2, size: Vector2, o: Dictionary = {}) -> Transform3D:
	var yaw: float = o.get("yaw", 0.0) as float
	var only: String = o.get("only", "") as String
	var skip: String = o.get("skip", "") as String
	var fit_all: bool = o.get("fit_all", false) as bool
	var box: AABB = Lib.model_aabb(path, yaw, "" if fit_all else only, "" if fit_all else skip)
	var xf: Transform3D = Lib.fit_xf(box, yaw, center, size, o.get("stretch", false) as bool, o.get("hmax", 0.0) as float, o.get("y0", 0.0) as float, o.get("hfix", 0.0) as float)
	bake.add_model(path, xf, mode, o.get("greens", false) as bool, only, skip)
	return xf


func _box(bake: Lib.Bake, center: Vector3, size: Vector3, m: Material) -> void:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	bake.add_mesh(bm, Transform3D(Basis.IDENTITY, center), m)


func _cyl(bake: Lib.Bake, center: Vector3, radius: float, height: float, m: Material, basis: Basis = Basis.IDENTITY, top_radius: float = -1.0) -> void:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 20
	cm.rings = 1
	bake.add_mesh(cm, Transform3D(basis, center), m)


func _sphere(bake: Lib.Bake, center: Vector3, radius: float, m: Material) -> void:
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 20
	sm.rings = 10
	bake.add_mesh(sm, Transform3D(Basis.IDENTITY, center), m)


## Box from corner coordinates with a separate material on the top face.
func _slab(bake: Lib.Bake, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, m_top: Material, m_side: Material) -> void:
	bake.quad(m_top, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP)
	bake.quad(m_side, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 0, -1))
	bake.quad(m_side, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(0, 0, 1))
	bake.quad(m_side, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(-1, 0, 0))
	bake.quad(m_side, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(1, 0, 0))


func _arc_pt(c: Vector2, sx: float, r: float, ang: float, y: float) -> Vector3:
	return Vector3(c.x + sx * r * cos(ang), y, c.y + r * sin(ang))


## Vertical-walled sector between radii r0 and r1 round centre c. Angles run a0 to a1 (radians).
## sx mirrors x. Walls and end caps are skipped where `walls` is false.
func _sector(bake: Lib.Bake, c: Vector2, sx: float, r0: float, r1: float, a0: float, a1: float, y0: float, y1: float, m_top: Material, m_side: Material, n: int = 10) -> void:
	var dir: float = signf(a1 - a0)
	for i: int in range(n):
		var t0: float = a0 + (a1 - a0) * float(i) / float(n)
		var t1: float = a0 + (a1 - a0) * float(i + 1) / float(n)
		var tm: float = (t0 + t1) * 0.5
		var out_n: Vector3 = Vector3(sx * cos(tm), 0.0, sin(tm))
		bake.quad(m_top, _arc_pt(c, sx, r0, t0, y1), _arc_pt(c, sx, r1, t0, y1), _arc_pt(c, sx, r1, t1, y1), _arc_pt(c, sx, r0, t1, y1), Vector3.UP)
		bake.quad(m_side, _arc_pt(c, sx, r1, t0, y0), _arc_pt(c, sx, r1, t0, y1), _arc_pt(c, sx, r1, t1, y1), _arc_pt(c, sx, r1, t1, y0), out_n)
		if r0 > 0.001:
			bake.quad(m_side, _arc_pt(c, sx, r0, t0, y0), _arc_pt(c, sx, r0, t0, y1), _arc_pt(c, sx, r0, t1, y1), _arc_pt(c, sx, r0, t1, y0), -out_n)
	var tan_a: Vector3 = Vector3(-sx * sin(a0), 0.0, cos(a0)) * dir
	bake.quad(m_side, _arc_pt(c, sx, r0, a0, y0), _arc_pt(c, sx, r1, a0, y0), _arc_pt(c, sx, r1, a0, y1), _arc_pt(c, sx, r0, a0, y1), -tan_a)
	var tan_b: Vector3 = Vector3(-sx * sin(a1), 0.0, cos(a1)) * dir
	bake.quad(m_side, _arc_pt(c, sx, r0, a1, y0), _arc_pt(c, sx, r1, a1, y0), _arc_pt(c, sx, r1, a1, y1), _arc_pt(c, sx, r0, a1, y1), tan_b)


## Flat belt top along an arc. u runs across, v runs along the travel direction.
func _arc_surface(bake: Lib.Bake, c: Vector2, sx: float, r0: float, r1: float, a0: float, a1: float, y: float, m: Material, n: int = 32, v_len: float = 1.0) -> void:
	for i: int in range(n):
		var t0: float = a0 + (a1 - a0) * float(i) / float(n)
		var t1: float = a0 + (a1 - a0) * float(i + 1) / float(n)
		var v0: float = v_len * float(i) / float(n)
		var v1: float = v_len * float(i + 1) / float(n)
		bake.quad(m, _arc_pt(c, sx, r0, t0, y), _arc_pt(c, sx, r1, t0, y), _arc_pt(c, sx, r1, t1, y), _arc_pt(c, sx, r0, t1, y), Vector3.UP, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))


func _save_mesh(name: String, mesh: ArrayMesh, ozea: bool) -> ArrayMesh:
	var path: String = (BAKED_OZEA if ozea else BAKED) + name + ".res"
	mesh.take_over_path(path)
	var err: int = ResourceSaver.save(mesh, path)
	if err != OK:
		push_error("mesh save failed " + path)
	return mesh


## Saves the mesh of `n` and of every mesh node under it, and makes `root` their owner.
func _adopt(n: Node, root: Node3D, id: String, ozea: bool) -> void:
	n.owner = root
	var mi: MeshInstance3D = n as MeshInstance3D
	if mi != null and mi.mesh is ArrayMesh and mi.mesh.resource_path == "":
		mi.mesh = _save_mesh(id + "_" + mi.name.to_lower(), mi.mesh as ArrayMesh, ozea)
	for c: Node in n.get_children():
		_adopt(c, root, id, ozea)


func _mi(name: String, mesh: ArrayMesh, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.position = pos
	return mi


## Writes scenes/machines/<id>.tscn. `body` becomes the Body node, `extras` are further mesh children
## (their position is the rest pose). `markers` maps marker name to position. Port fittings and
## markers come from the machine's row in data, effects from the _fx_at calls made before this.
func _emit(id: String, w: float, d: float, body: ArrayMesh, ozea: bool, markers: Dictionary, extras: Array[MeshInstance3D] = []) -> void:
	var root: Node3D = Node3D.new()
	root.name = id
	var b: MeshInstance3D = _mi("Body", _save_mesh(id + "_body", body, ozea))
	root.add_child(b)
	b.owner = root
	for e: MeshInstance3D in extras:
		root.add_child(e)
		_adopt(e, root, id, ozea)
	var all_markers: Dictionary = markers.duplicate()
	var def: GameData.MachineDef = _data.machine(StringName(id))
	if def != null and not (def.ports.is_empty() and def.fluid_ports.is_empty()):
		_add_ports(root, def, all_markers)
	_add_fx(root, id, w, d)
	var top: float = 0.0
	for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi as MeshInstance3D
		top = maxf(top, (_rel_xf(m, root) * m.mesh.get_aabb()).end.y)
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "Collider"
	sb.collision_layer = LAYER_MACHINES
	sb.collision_mask = 0
	root.add_child(sb)
	sb.owner = root
	root.move_child(sb, b.get_index() + 1 + extras.size())
	# The player walks over belts, so a belt keeps one flat box; anything else follows its mesh.
	var boxes: Array[AABB] = []
	if id.begins_with("belt") or id == "splitter":
		boxes.append(AABB(Vector3(-w * 0.5, 0.0, -d * 0.5), Vector3(w, top, d)))
	else:
		boxes = _collider_boxes(root, w, d)
	for i: int in range(boxes.size()):
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "Shape" if i == 0 else "Shape%d" % (i + 1)
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = boxes[i].size
		cs.shape = shape
		cs.position = boxes[i].get_center()
		sb.add_child(cs)
		cs.owner = root
	for extra: Dictionary in _extra_shapes:
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = str(extra["name"])
		cs.shape = extra["shape"] as Shape3D
		cs.transform = extra["xf"] as Transform3D
		sb.add_child(cs)
		cs.owner = root
	_extra_shapes.clear()
	print("  %s collider: %d boxes" % [id, boxes.size()])
	for k: String in all_markers.keys():
		var mk: Marker3D = Marker3D.new()
		mk.name = k
		mk.position = all_markers[k] as Vector3
		root.add_child(mk)
		mk.owner = root
	var fx: Node = root.get_node_or_null(^"Fx")
	if fx != null:
		root.move_child(fx, root.get_child_count() - 1)
	var ps: PackedScene = PackedScene.new()
	var perr: int = ps.pack(root)
	if perr != OK:
		push_error("pack failed " + id)
	var serr: int = ResourceSaver.save(ps, OUT + id + ".tscn")
	if serr != OK:
		push_error("scene save failed " + id)
	root.free()


# ---------------------------------------------------------------- collider

## Boxes that follow the solid mesh under `root` inside its w x d footprint, above the ground.
## A grid cell is solid when the mesh passes through it, or when solid cells close it in along its
## row and its column in the same layer (the inside of a closed body). Solid cells merge into boxes,
## each shrunk to the mesh points it holds, so a ray from the side meets the box close to the mesh.
func _collider_boxes(root: Node3D, w: float, d: float) -> Array[AABB]:
	var pts: PackedVector3Array = _solid_points(root)
	var nx: int = maxi(1, roundi(w / VOX))
	var nz: int = maxi(1, roundi(d / VOX))
	var x0: float = -w * 0.5
	var z0: float = -d * 0.5
	var top: float = 0.0
	for p: Vector3 in pts:
		top = maxf(top, p.y)
	var ny: int = maxi(1, ceili(top / VOX_Y))
	var n: int = nx * ny * nz
	var kind: PackedByteArray = PackedByteArray()
	kind.resize(n)
	var lo: PackedVector3Array = PackedVector3Array()
	lo.resize(n)
	lo.fill(Vector3.INF)
	var hi: PackedVector3Array = PackedVector3Array()
	hi.resize(n)
	hi.fill(-Vector3.INF)
	for p: Vector3 in pts:
		if p.y < 0.0:
			continue
		var ix: int = clampi(floori((p.x - x0) / VOX), 0, nx - 1)
		# A point on a layer boundary belongs to the layer it closes from above, so a flat top on a
		# boundary stays with the layer under it.
		var iy: int = clampi(ceili(p.y / VOX_Y) - 1, 0, ny - 1)
		var iz: int = clampi(floori((p.z - z0) / VOX), 0, nz - 1)
		var k: int = (iy * nz + iz) * nx + ix
		kind[k] = 1
		lo[k] = lo[k].min(p)
		hi[k] = hi[k].max(p)
	for iy: int in range(ny):
		var row_lo: PackedInt32Array = PackedInt32Array()
		row_lo.resize(nz)
		row_lo.fill(nx)
		var row_hi: PackedInt32Array = PackedInt32Array()
		row_hi.resize(nz)
		row_hi.fill(-1)
		var col_lo: PackedInt32Array = PackedInt32Array()
		col_lo.resize(nx)
		col_lo.fill(nz)
		var col_hi: PackedInt32Array = PackedInt32Array()
		col_hi.resize(nx)
		col_hi.fill(-1)
		for iz: int in range(nz):
			for ix: int in range(nx):
				if kind[(iy * nz + iz) * nx + ix] == 1:
					row_lo[iz] = mini(row_lo[iz], ix)
					row_hi[iz] = maxi(row_hi[iz], ix)
					col_lo[ix] = mini(col_lo[ix], iz)
					col_hi[ix] = maxi(col_hi[ix], iz)
		for iz: int in range(nz):
			for ix: int in range(nx):
				var k: int = (iy * nz + iz) * nx + ix
				if kind[k] == 0 and ix > row_lo[iz] and ix < row_hi[iz] and iz > col_lo[ix] and iz < col_hi[ix]:
					kind[k] = 2
					lo[k] = Vector3(x0 + float(ix) * VOX, float(iy) * VOX_Y, z0 + float(iz) * VOX)
					hi[k] = lo[k] + Vector3(VOX, VOX_Y, VOX)
	# A cell with a solid cell under it reaches down to the layer boundary, and one with a solid cell
	# over it reaches up, so a wall is one unbroken column. A cell that is a top stops just under
	# its highest point, so a level ray along a flat top face meets neither the face nor the box.
	for iy: int in range(ny):
		for iz: int in range(nz):
			for ix: int in range(nx):
				var k: int = (iy * nz + iz) * nx + ix
				if kind[k] == 0:
					continue
				if iy > 0 and kind[k - nx * nz] != 0:
					lo[k].y = float(iy) * VOX_Y
				if iy + 1 < ny and kind[k + nx * nz] != 0:
					hi[k].y = float(iy + 1) * VOX_Y
				else:
					hi[k].y = maxf(hi[k].y - TOP_TRIM, lo[k].y)
	# Each layer's solid cells of about the same height range merge into flat boxes shrunk to their
	# points; a box then joins the one below it when their outlines agree within STACK_TOL, so a
	# tapering body keeps its taper.
	var used: PackedByteArray = PackedByteArray()
	used.resize(n)
	var done: Array[AABB] = []
	var open: Array[AABB] = []
	for iy: int in range(ny):
		var layer: Array[AABB] = []
		for iz: int in range(nz):
			for ix: int in range(nx):
				var k: int = (iy * nz + iz) * nx + ix
				if kind[k] == 0 or used[k] == 1:
					continue
				var span: Vector2 = Vector2(lo[k].y, hi[k].y)
				var x1: int = ix
				while x1 + 1 < nx and _joins(kind, used, lo, hi, (iy * nz + iz) * nx + x1 + 1, span):
					x1 += 1
				var z1: int = iz
				while z1 + 1 < nz and _joins_row(kind, used, lo, hi, nx, nz, ix, x1, iy, z1 + 1, span):
					z1 += 1
				var b_lo: Vector3 = Vector3.INF
				var b_hi: Vector3 = -Vector3.INF
				for zz: int in range(iz, z1 + 1):
					for xx: int in range(ix, x1 + 1):
						var kk: int = (iy * nz + zz) * nx + xx
						used[kk] = 1
						b_lo = b_lo.min(lo[kk])
						b_hi = b_hi.max(hi[kk])
				layer.append(AABB(b_lo, b_hi - b_lo))
		var next_open: Array[AABB] = []
		for b: AABB in layer:
			var joined: bool = false
			for i: int in range(open.size()):
				var o: AABB = open[i]
				if _same_outline(o, b) and o.end.y >= b.position.y - 0.001:
					next_open.append(o.merge(b))
					open.remove_at(i)
					joined = true
					break
			if not joined:
				next_open.append(b)
		done.append_array(open)
		open = next_open
	done.append_array(open)
	var limit: AABB = AABB(Vector3(x0, 0.0, z0), Vector3(w, top + COLLIDER_PAD, d))
	var out: Array[AABB] = []
	for b: AABB in done:
		var box: AABB = AABB(b.position - Vector3(COLLIDER_PAD, 0.0, COLLIDER_PAD), b.size + Vector3(COLLIDER_PAD * 2.0, 0.0, COLLIDER_PAD * 2.0))
		if box.size.y < MIN_THICK:
			box = AABB(Vector3(box.position.x, box.end.y - MIN_THICK, box.position.z), Vector3(box.size.x, MIN_THICK, box.size.z))
		box = box.intersection(limit)
		if box.size.x > 0.0 and box.size.y > 0.0 and box.size.z > 0.0:
			out.append(box)
	return out


## True when cell `k` is solid, not yet in a box, and spans about the same heights as `span`.
func _joins(kind: PackedByteArray, used: PackedByteArray, lo: PackedVector3Array, hi: PackedVector3Array, k: int, span: Vector2) -> bool:
	return kind[k] != 0 and used[k] == 0 and absf(lo[k].y - span.x) <= STACK_TOL and absf(hi[k].y - span.y) <= STACK_TOL


func _joins_row(kind: PackedByteArray, used: PackedByteArray, lo: PackedVector3Array, hi: PackedVector3Array, nx: int, nz: int, xa: int, xb: int, iy: int, iz: int, span: Vector2) -> bool:
	for xx: int in range(xa, xb + 1):
		if not _joins(kind, used, lo, hi, (iy * nz + iz) * nx + xx, span):
			return false
	return true


func _same_outline(a: AABB, b: AABB) -> bool:
	return absf(a.position.x - b.position.x) <= STACK_TOL and absf(a.end.x - b.end.x) <= STACK_TOL \
		and absf(a.position.z - b.position.z) <= STACK_TOL and absf(a.end.z - b.end.z) <= STACK_TOL


## Points over every triangle of the meshes under `root` that stand still, no further apart than
## SAMPLE_STEP, in root space.
func _solid_points(root: Node3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null or _is_loose(mi, root) or SHAPED_PARTS.has(String(mi.name)):
			continue
		var xf: Transform3D = _rel_xf(mi, root)
		for s: int in range(mi.mesh.get_surface_count()):
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx_v: Variant = arrays[Mesh.ARRAY_INDEX]
			var idx: PackedInt32Array = idx_v if idx_v is PackedInt32Array else PackedInt32Array()
			var count: int = idx.size() if idx.size() > 0 else verts.size()
			for t: int in range(0, count - 2, 3):
				var a: Vector3 = xf * verts[idx[t] if idx.size() > 0 else t]
				var b: Vector3 = xf * verts[idx[t + 1] if idx.size() > 0 else t + 1]
				var c: Vector3 = xf * verts[idx[t + 2] if idx.size() > 0 else t + 2]
				var longest: float = maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
				var steps: int = clampi(ceili(longest / SAMPLE_STEP), 1, 400)
				for i: int in range(steps + 1):
					for j: int in range(steps + 1 - i):
						out.append(a + (b - a) * (float(i) / float(steps)) + (c - a) * (float(j) / float(steps)))
	return out


func _is_loose(n: Node, root: Node) -> bool:
	var cur: Node = n
	while cur != null and cur != root:
		if LOOSE_PARTS.has(String(cur.name)):
			return true
		cur = cur.get_parent()
	return false


# ---------------------------------------------------------------- ports

## Where a port sits at rotation 0: the middle of its cell's outer edge on the ground, and the
## outward direction as a unit x or z vector.
func _port_spot(def: GameData.MachineDef, port: Dictionary) -> Dictionary:
	var cell: Vector2i = port["cell"]
	var side: int = port["side"]
	var dv: Vector2i = Grid.dir_vec(side)
	var c: Vector2 = Vector2(float(cell.x) + 0.5 - float(def.size.x) * 0.5, float(cell.y) + 0.5 - float(def.size.y) * 0.5)
	var p: Vector2 = c + Vector2(dv) * 0.5
	return {"pos": Vector3(p.x, 0.0, p.y), "out": Vector3(float(dv.x), 0.0, float(dv.y)), "side": side}


## The body's rectangle (x0, z0) to (x1, z1) for footprint `id`: the footprint less the usual gap,
## set back further on every edge that carries a port in data.
func _body_rect(id: String, w: float, d: float) -> Rect2:
	var x0: float = -w * 0.5 + GAP * 0.5
	var x1: float = w * 0.5 - GAP * 0.5
	var z0: float = -d * 0.5 + GAP * 0.5
	var z1: float = d * 0.5 - GAP * 0.5
	var def: GameData.MachineDef = _data.machine(StringName(id))
	if def != null:
		for port: Dictionary in def.ports + def.fluid_ports:
			match int(port["side"]):
				Grid.N:
					z0 = -d * 0.5 + PORT_SETBACK
				Grid.S:
					z1 = d * 0.5 - PORT_SETBACK
				Grid.W:
					x0 = -w * 0.5 + PORT_SETBACK
				Grid.E:
					x1 = w * 0.5 - PORT_SETBACK
	return Rect2(x0, z0, x1 - x0, z1 - z0)


func _add_ports(root: Node3D, def: GameData.MachineDef, markers: Dictionary) -> void:
	var ports: Node3D = Node3D.new()
	ports.name = "Ports"
	root.add_child(ports)
	ports.owner = root
	var counts: Dictionary = {}
	for port: Dictionary in def.ports:
		var spot: Dictionary = _port_spot(def, port)
		var dir: StringName = port["dir"]
		var key: String = "belt_" + String(dir)
		counts[key] = int(counts.get(key, 0)) + 1
		var n: int = counts[key]
		var mk: String = key if n == 1 else "%s_%d" % [key, n]
		markers[mk] = spot["pos"]
		_add_fitting(ports, "Belt%s%s" % [String(dir).capitalize(), "" if n == 1 else str(n)], key, spot, &"belt", dir)
	var i: int = 1
	for port: Dictionary in def.fluid_ports:
		var spot: Dictionary = _port_spot(def, port)
		var dir: StringName = port["dir"]
		spot["pos"] = (spot["pos"] as Vector3) + Vector3(0.0, PIPE_Y, 0.0)
		markers["pipe_port_" + str(i)] = spot["pos"]
		_add_fitting(ports, "Pipe%s%d" % [String(dir).capitalize(), i], "pipe_" + String(dir), spot, &"fluid", dir)
		i += 1


func _add_fitting(parent: Node3D, node_name: String, mesh_key: String, spot: Dictionary, kind: StringName, dir: StringName) -> void:
	var mi: MeshInstance3D = _mi(node_name, _fitting(mesh_key), spot["pos"])
	mi.rotation.y = _side_yaw(int(spot["side"]))
	mi.set_meta(&"port_kind", kind)
	mi.set_meta(&"port_dir", dir)
	parent.add_child(mi)
	mi.owner = parent.owner


## The yaw that turns a fitting built facing -Z (north) to face `side`.
func _side_yaw(side: int) -> float:
	return -float(posmod(side, 4)) * PI * 0.5


## `n`'s transform relative to `root`, for nodes not in the tree.
func _rel_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != root and cur != null:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Shared fitting meshes, built facing -Z: the edge is z = 0, the machine lies toward +Z.
func _fitting(key: String) -> ArrayMesh:
	if _fittings.has(key):
		return _fittings[key] as ArrayMesh
	var bake: Lib.Bake = Lib.Bake.new()
	match key:
		"belt_in":
			_fit_belt_in(bake)
		"belt_out":
			_fit_belt_out(bake)
		"pipe_in":
			_fit_pipe(bake, true)
		"pipe_out":
			_fit_pipe(bake, false)
	var mesh: ArrayMesh = _save_mesh("fitting_" + key, bake.build(), false)
	_fittings[key] = mesh
	return mesh


## Convex block from 8 corners: 0 to 3 round the bottom, 4 to 7 above them in the same order.
## `mats` gives bottom, top, then the sides 0-1, 1-2, 2-3, 3-0; a null entry leaves that face out.
func _block(bake: Lib.Bake, c: Array[Vector3], mats: Array[Material]) -> void:
	var centre: Vector3 = Vector3.ZERO
	for p: Vector3 in c:
		centre += p / 8.0
	var faces: Array[Array] = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for f: int in range(6):
		var m: Material = mats[f]
		if m == null:
			continue
		var q: Array = faces[f]
		var a: Vector3 = c[q[0]]
		var b: Vector3 = c[q[1]]
		var cc: Vector3 = c[q[2]]
		var dd: Vector3 = c[q[3]]
		var n: Vector3 = (b - a).cross(cc - a)
		if n.length() < 1e-6:
			n = (cc - a).cross(dd - a)
		if n.length() < 1e-6:
			continue
		n = n.normalized()
		if n.dot((a + b + cc + dd) * 0.25 - centre) < 0.0:
			n = -n
		bake.quad(m, a, b, cc, dd, n)


## A triangle a, b, c raised by `lift` into a solid plate.
func _tri_plate(bake: Lib.Bake, a: Vector3, b: Vector3, c: Vector3, lift: Vector3, m: Material) -> void:
	_block(bake, [a, b, c, c, a + lift, b + lift, c + lift, c + lift], [null, m, m, m, null, m])


func _fit_belt_in(bake: Lib.Bake) -> void:
	_fit_belt(bake, true)


func _fit_belt_out(bake: Lib.Bake) -> void:
	_fit_belt(bake, false)


## Belt fittings. Both have a hood sloping down toward the belt with a raised arrow on it, and an
## arrow on each side: pointing into the machine on an intake, out of it on a spout. An intake's
## mouth is framed in orange and flares wider than the belt, narrowing inward; a spout's walls carry
## the belt's rails straight in and a roller sits at its lip.
func _fit_belt(bake: Lib.Bake, inlet: bool) -> void:
	var white: Material = _pal("pal_white")
	var dark: Material = _pal("pal_dark")
	var orange: Material = _pal("pal_orange")
	var dd: float = FIT_DEPTH
	var outer: float = 0.48
	var mouth: float = 0.41 if inlet else 0.5 - RAIL_W
	var back: float = 0.27 if inlet else 0.5 - RAIL_W
	var lo_front: float = 0.62
	var lo_back: float = 0.66
	var hi_front: float = 0.7
	var hi_back: float = 0.94
	var rim: Material = orange if inlet else white
	# Floor at belt height, continuing the belt's bed.
	var fy: float = BELT_TOP - 0.005
	_block(bake, [
		Vector3(-mouth, 0.0, 0.0), Vector3(mouth, 0.0, 0.0), Vector3(back, 0.0, dd), Vector3(-back, 0.0, dd),
		Vector3(-mouth, fy, 0.0), Vector3(mouth, fy, 0.0), Vector3(back, fy, dd), Vector3(-back, fy, dd),
	], [null, dark, dark, null, dark, null])
	var s: float = 1.0 if inlet else -1.0
	for sx: float in [-1.0, 1.0]:
		_block(bake, [
			Vector3(sx * outer, 0.0, 0.0), Vector3(sx * mouth, 0.0, 0.0), Vector3(sx * back, 0.0, dd), Vector3(sx * outer, 0.0, dd),
			Vector3(sx * outer, lo_front, 0.0), Vector3(sx * mouth, lo_front, 0.0), Vector3(sx * back, lo_back, dd), Vector3(sx * outer, lo_back, dd),
		], [null, null, rim, dark, white, white])
		var zb: float = dd * 0.5 - s * 0.11
		var zt: float = dd * 0.5 + s * 0.11
		_tri_plate(bake, Vector3(sx * outer, 0.2, zb), Vector3(sx * outer, 0.52, zb), Vector3(sx * outer, 0.36, zt), Vector3(sx * 0.02, 0.0, 0.0), orange)
	_block(bake, [
		Vector3(-outer, lo_front, 0.0), Vector3(outer, lo_front, 0.0), Vector3(outer, lo_back, dd), Vector3(-outer, lo_back, dd),
		Vector3(-outer, hi_front, 0.0), Vector3(outer, hi_front, 0.0), Vector3(outer, hi_back, dd), Vector3(-outer, hi_back, dd),
	], [dark, orange, rim, white, white, white])
	# The arrow on the hood, lying on its slope.
	var slope: float = (hi_back - hi_front) / dd
	var za: float = 0.035 if inlet else dd - 0.035
	var zt2: float = dd - 0.035 if inlet else 0.035
	var a: Vector3 = Vector3(-0.27, hi_front + slope * za, za)
	var b: Vector3 = Vector3(0.27, hi_front + slope * za, za)
	var tip: Vector3 = Vector3(0.0, hi_front + slope * zt2, zt2)
	var up: Vector3 = Vector3(0.0, 1.0, -slope).normalized() * 0.018
	_tri_plate(bake, a + up * 0.1, b + up * 0.1, tip + up * 0.1, up, white)
	if not inlet:
		_cyl(bake, Vector3(0.0, BELT_TOP - 0.03, 0.05), 0.045, mouth * 2.0, _pal("pal_grey"), Basis(Vector3.BACK, PI * 0.5))
	# Back of the throat, for bodies that leave it open.
	bake.quad(dark, Vector3(-back, BELT_TOP, dd - 0.005), Vector3(back, BELT_TOP, dd - 0.005), Vector3(back, lo_back, dd - 0.005), Vector3(-back, lo_back, dd - 0.005), Vector3(0, 0, -1))


## Pipe fitting, built round the pipe's axis (y = 0 is pipe height): a flange the size of a pipe's
## at the edge and a stub into the body. An inlet has a valve with a handwheel standing up; an
## outlet has a pump block with an arrow pointing out.
func _fit_pipe(bake: Lib.Bake, inlet: bool) -> void:
	var light: Material = _pal("pal_light")
	var grey: Material = _pal("pal_grey")
	var orange: Material = _pal("pal_orange")
	var dark: Material = _pal("pal_dark")
	var white: Material = _pal("pal_white")
	var along_z: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	_cyl(bake, Vector3(0.0, 0.0, 0.03), PIPE_FLANGE_R, 0.06, grey, along_z)
	var stub_len: float = PIPE_STUB_END - 0.06
	_cyl(bake, Vector3(0.0, 0.0, 0.06 + stub_len * 0.5), 0.14, stub_len, light, along_z)
	_cyl(bake, Vector3(0.0, 0.0, 0.11), 0.165, 0.05, orange, along_z)
	if inlet:
		# The wheel's rim stays 2 cm inside the cell edge.
		var vz: float = 0.18
		bake.box(Vector3(0.0, 0.16, vz), Vector3(0.22, 0.12, 0.16), grey)
		_cyl(bake, Vector3(0.0, 0.36, vz), 0.03, 0.3, dark)
		bake.torus(Vector3(0.0, 0.52, vz), 0.12, 0.16, orange)
		bake.box(Vector3(0.0, 0.52, vz), Vector3(0.26, 0.03, 0.03), orange)
		bake.box(Vector3(0.0, 0.52, vz), Vector3(0.03, 0.03, 0.26), orange)
	else:
		bake.box(Vector3(0.0, 0.08, 0.2), Vector3(0.4, 0.36, 0.24), white)
		_tri_plate(bake, Vector3(-0.18, 0.26, 0.31), Vector3(0.18, 0.26, 0.31), Vector3(0.0, 0.26, 0.02), Vector3(0.0, 0.07, 0.0), orange)


# ---------------------------------------------------------------- effects

## Queues effect scene `fx_id` (scenes/fx/machines/<fx_id>.tscn) at `pos`, turned `yaw`, for the
## next _emit. `scale` sizes an effect built at unit size to the part it lights.
func _fx_at(fx_id: String, pos: Vector3, yaw: float = 0.0, scale: Vector3 = Vector3.ONE) -> void:
	_fx.append({"id": fx_id, "pos": pos, "yaw": yaw, "scale": scale})


func _add_fx(root: Node3D, id: String, w: float, d: float) -> void:
	var queued: Array[Dictionary] = _fx.duplicate()
	_fx.clear()
	var piece: bool = id.begins_with("belt") or id.begins_with("pipe") or id == "splitter"
	if not piece:
		queued.append({"id": "build_sparks_%d" % int(maxf(w, d)), "pos": Vector3.ZERO, "yaw": 0.0})
	if queued.is_empty():
		return
	if not ResourceLoader.exists(FX_SCRIPT):
		push_warning("no %s yet: %s gets no effects" % [FX_SCRIPT, id])
		return
	var fx: Node3D = Node3D.new()
	fx.name = "Fx"
	fx.set_script(load(FX_SCRIPT))
	fx.set_meta(&"fx", true)
	fx.visible = false
	root.add_child(fx)
	fx.owner = root
	var used: Dictionary = {}
	for q: Dictionary in queued:
		var fx_id: String = q["id"]
		var path: String = FX_DIR + fx_id + ".tscn"
		if not ResourceLoader.exists(path):
			push_error("%s: no effect scene %s" % [id, path])
			continue
		var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		var n: int = int(used.get(fx_id, 0)) + 1
		used[fx_id] = n
		node.name = fx_id.to_pascal_case() + ("" if n == 1 else str(n))
		node.position = q["pos"]
		node.rotation.y = q["yaw"]
		node.scale = q.get("scale", Vector3.ONE) as Vector3
		fx.add_child(node)
		node.owner = root


func _fp(w: float, d: float) -> Vector2:
	return Vector2(w - GAP, d - GAP)


# ---------------------------------------------------------------- machines

func _m_lander() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	_fit(bake, KK + "lander_A.gltf", "kaykit", Vector2.ZERO, _fp(5, 5))
	# Each pipe fitting rises from its stub into the hull.
	var light: Material = _pal("pal_light")
	var grey: Material = _pal("pal_grey")
	var def: GameData.MachineDef = _data.machine(&"lander")
	for port: Dictionary in def.fluid_ports:
		var spot: Dictionary = _port_spot(def, port)
		var foot: Vector3 = (spot["pos"] as Vector3) - (spot["out"] as Vector3) * (PIPE_STUB_END - 0.12)
		_cyl(bake, foot + Vector3(0.0, 0.75, 0.0), 0.12, 1.1, light)
		_sphere(bake, foot + Vector3(0.0, PIPE_Y, 0.0), 0.15, grey)
		_cyl(bake, foot + Vector3(0.0, 1.25, 0.0), 0.17, 0.08, grey)
	_emit("lander", 5, 5, bake.build(), false, {"vent": Vector3(0.0, 3.0, 0.0), "glow": Vector3(0.0, 1.0, -2.0)})


func _m_solar_panel() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var white: Material = _pal("pal_white")
	var orange: Material = _pal("pal_orange")
	var tilt: Basis = Basis(Vector3.RIGHT, deg_to_rad(-30.0))
	for zc: float in [-0.5, 0.5]:
		var origin: Vector3 = Vector3(0.0, 0.5, zc)
		var xf: Transform3D = Transform3D(tilt, origin)
		# Cells: the blue tile of the KayKit atlas on a quad that faces up and forward (-Z) once tilted.
		var hx: float = 0.88
		var hz: float = 0.4
		var yq: float = 0.036
		var p0: Vector3 = xf * Vector3(-hx, yq, -hz)
		var p1: Vector3 = xf * Vector3(hx, yq, -hz)
		var p2: Vector3 = xf * Vector3(hx, yq, hz)
		var p3: Vector3 = xf * Vector3(-hx, yq, hz)
		bake.quad(_pal("kaykit_atlas"), p0, p1, p2, p3, tilt * Vector3.UP, Vector2(0.76, 0.99), Vector2(0.99, 0.99), Vector2(0.99, 0.76), Vector2(0.76, 0.76))
		_box_xf(bake, Vector3(0.0, 0.0, 0.0), Vector3(1.9, 0.07, 0.86), xf, white)
		_box_xf(bake, Vector3(0.0, 0.05, -0.41), Vector3(1.9, 0.04, 0.06), xf, white)
		_box_xf(bake, Vector3(0.0, 0.05, 0.41), Vector3(1.9, 0.04, 0.06), xf, white)
		_box_xf(bake, Vector3(-0.92, 0.05, 0.0), Vector3(0.06, 0.04, 0.86), xf, white)
		_box_xf(bake, Vector3(0.92, 0.05, 0.0), Vector3(0.06, 0.04, 0.86), xf, white)
		for sx: float in [-0.6, 0.6]:
			bake.box(Vector3(sx, 0.15, zc - 0.33), Vector3(0.08, 0.3, 0.08), orange)
			bake.box(Vector3(sx, 0.35, zc + 0.33), Vector3(0.08, 0.7, 0.08), orange)
		bake.box(Vector3(0.0, 0.04, zc), Vector3(1.4, 0.08, 0.7), _pal("pal_light"))
	_emit("solar_panel", 2, 2, bake.build(), false, {"glow": Vector3(0.0, 0.5, -0.5)})


func _box_xf(bake: Lib.Bake, center: Vector3, size: Vector3, xf: Transform3D, m: Material) -> void:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	bake.add_mesh(bm, xf * Transform3D(Basis.IDENTITY, center), m)


func _m_wind_turbine() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var xf: Transform3D = _fit(bake, KK + "windturbine_tall.gltf", "kaykit", Vector2.ZERO, _fp(2, 2), {"skip": "windturbine_tall_fan", "fit_all": true})
	# The rotor is its own node so a later agent can spin it. Its origin is the hub.
	var rb: AABB = Lib.model_aabb(KK + "windturbine_tall.gltf", 0.0, "windturbine_tall_fan")
	var hub: Vector3 = xf * rb.get_center()
	var probe: Lib.Bake = Lib.Bake.new()
	probe.add_model(KK + "windturbine_tall.gltf", Transform3D(Basis.IDENTITY, -hub) * xf, "kaykit", false, "windturbine_tall_fan")
	var probe_mesh: ArrayMesh = probe.build()
	# The blades spin round the rotor's thinnest axis. Scaled so the swept disc stays inside the
	# footprint and its lowest tip passes over the player's head, so it needs no collider of its
	# own. Pitched flatter and moved out along the axis, away from the mast, so no blade passes
	# through the mast.
	var axis: Vector3 = _thin_axis(probe_mesh.get_aabb())
	var reach: float = 0.0
	for p: Vector3 in _mesh_points(probe_mesh):
		reach = maxf(reach, (p - axis * p.dot(axis)).length())
	var k: float = minf(1.0, minf((1.0 - GAP * 0.5 - 0.03) / reach, (hub.y - _player_height() - HEAD_CLEAR) / reach))
	var mast: Vector3 = xf * Lib.model_aabb(KK + "windturbine_tall.gltf", 0.0, "", "windturbine_tall_fan").get_center()
	var away: float = signf((hub - mast).dot(axis))
	if away == 0.0:
		away = -1.0
	var out: float = 0.25
	hub += axis * away * out
	var squash: Vector3 = Vector3.ONE * k - axis.abs() * k * 0.5
	var rot: Lib.Bake = Lib.Bake.new()
	rot.add_model(KK + "windturbine_tall.gltf", Transform3D(Basis.IDENTITY.scaled(squash), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -(hub - axis * away * out)) * xf, "kaykit", false, "windturbine_tall_fan")
	var rotor_mesh: ArrayMesh = rot.build()
	var rotor: MeshInstance3D = _mi("Rotor", rotor_mesh, hub)
	print("  wind_turbine rotor: hub %.2f m up, reach %.2f m, lowest tip %.2f m" % [hub.y, reach * k, hub.y - reach * k])
	# A shaft from inside the nacelle to just short of the rotor's back, so the spinning rotor
	# never touches it.
	var rbox: AABB = rotor_mesh.get_aabb()
	var back_t: float = rbox.position.dot(axis) if away > 0.0 else rbox.end.dot(axis)
	_cyl(bake, hub + axis * (back_t - away * 0.195), 0.05, 0.34, _pal("pal_grey"), _axis_basis(axis))
	# The hub and the inner halves of the blades are a drum the rotor's depth; the outer halves
	# turn over the player's head.
	var drum: CylinderShape3D = CylinderShape3D.new()
	drum.radius = reach * k * 0.5 + 0.02
	drum.height = rbox.size.dot(axis)
	_extra_shapes.append({"name": "RotorHub", "shape": drum, "xf": Transform3D(_axis_basis(axis), hub + axis * rbox.get_center().dot(axis))})
	_emit("wind_turbine", 2, 2, bake.build(), false, {"glow": Vector3(0.0, 0.4, -0.5)}, [rotor])


## The top of the player's capsule over its feet, read from the text of scenes/player/player.tscn:
## loading the scene would compile its script, which needs the autoloads a build script lacks.
func _player_height() -> float:
	var text: String = FileAccess.get_file_as_string("res://scenes/player/player.tscn")
	var cap: RegExMatch = RegEx.create_from_string("type=\"CapsuleShape3D\"[^\\[]*height = ([0-9.]+)").search(text)
	var at: RegExMatch = RegEx.create_from_string("type=\"CollisionShape3D\"[^\\[]*transform = Transform3D\\(([^)]*)\\)").search(text)
	if cap == null:
		push_error("no capsule in player.tscn")
		return 0.0
	var y: float = 0.0
	if at != null:
		var parts: PackedStringArray = at.get_string(1).split(",")
		y = float(parts[10].strip_edges())
	return y + float(cap.get_string(1)) * 0.5


func _thin_axis(box: AABB) -> Vector3:
	var s: Vector3 = box.size
	if s.x <= s.y and s.x <= s.z:
		return Vector3.RIGHT
	if s.y <= s.z:
		return Vector3.UP
	return Vector3.BACK


## A basis that turns +Y onto `axis` (a unit x, y or z vector).
func _axis_basis(axis: Vector3) -> Basis:
	if absf(axis.x) > 0.5:
		return Basis(Vector3.BACK, PI * 0.5)
	if absf(axis.z) > 0.5:
		return Basis(Vector3.RIGHT, PI * 0.5)
	return Basis.IDENTITY


func _mesh_points(mesh: Mesh) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for s: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s)
		out.append_array(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


func _m_battery() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	for z: float in [-0.5, 0.5]:
		_fit(bake, OZ + "SM_Battery_T1.fbx", "flat", Vector2(0.0, z), Vector2(1.9, 0.9))
	_emit("battery", 2, 2, bake.build(), true, {"glow": Vector3(0.0, 0.8, -0.95)})


func _m_power_pole() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	_fit(bake, KF + "structure-tall.glb", "factory", Vector2.ZERO, Vector2(0.9, 0.9), {"hfix": 2.6, "stretch": true})
	_box(bake, Vector3(0.0, 2.65, 0.0), Vector3(0.4, 0.1, 0.4), _pal("pal_orange"))
	_emit("power_pole", 1, 1, bake.build(), false, {"glow": Vector3(0.0, 2.55, 0.0)})


func _m_drill() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("drill", 2, 2)
	var xf: Transform3D = _fit(bake, KK + "drill_structure.gltf", "kaykit", r.get_center(), r.size)
	var box: AABB = xf * Lib.model_aabb(KK + "drill_structure.gltf")
	var bit: Vector3 = Vector3(box.get_center().x, 0.05, box.get_center().z)
	_fx_at("drill_dust", bit)
	_emit("drill", 2, 2, bake.build(), false, {"vent": Vector3(bit.x, box.end.y, bit.z), "glow": Vector3(0.0, 1.0, r.position.y + 0.05)})


## Panels just inside both open ends of a Kenney machine-connection body turned to run north and
## south: a centred opening reads as a belt port where the data has none.
func _close_tunnel(bake: Lib.Bake, r: Rect2, width: float, height: float) -> void:
	for z: float in [r.position.y + 0.03, r.end.y - 0.03]:
		_box(bake, Vector3(r.get_center().x, 0.06 + height * 0.5, z), Vector3(width, height, 0.04), _pal("pal_light"))


## A glowing slab at the back of a belt intake's throat, just in front of a body set back from edge
## `side` (rotation 0) at port point `p`.
func _throat_glow(bake: Lib.Bake, p: Vector3, side: int) -> void:
	var inward: Vector3 = -Vector3(float(Grid.dir_vec(side).x), 0.0, float(Grid.dir_vec(side).y))
	var c: Vector3 = p + inward * (PORT_SETBACK - 0.012) + Vector3(0.0, 0.4, 0.0)
	var across: Vector3 = Vector3(absf(inward.z), 0.0, absf(inward.x))
	var size: Vector3 = across * 0.62 + Vector3(0.0, 0.36, 0.0) + Vector3(absf(inward.x), 0.0, absf(inward.z)) * 0.02
	_box(bake, c, size, _pal("pal_orange_glow"))


func _m_smelter() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("smelter", 2, 2)
	_fit(bake, KF + "machine-connection-hole.glb", "factory", r.get_center(), r.size, {"stretch": true, "yaw": 90.0, "hfix": 1.5})
	_close_tunnel(bake, r, 1.56, 1.2)
	var def: GameData.MachineDef = _data.machine(&"smelter")
	for port: Dictionary in def.ports:
		if port["dir"] == &"in":
			var spot: Dictionary = _port_spot(def, port)
			_throat_glow(bake, spot["pos"], int(spot["side"]))
	# A round sight glass on the front shows the fire, and a short stack carries the fumes.
	var front: float = r.position.y
	_cyl(bake, Vector3(0.45, 0.8, front - 0.02), 0.22, 0.04, _pal("pal_dark"), Basis(Vector3.RIGHT, PI * 0.5))
	_cyl(bake, Vector3(0.45, 0.8, front - 0.045), 0.16, 0.02, _pal("pal_orange_glow"), Basis(Vector3.RIGHT, PI * 0.5))
	var stack: Vector3 = Vector3(0.55, 1.5, r.end.y - 0.4)
	_cyl(bake, stack + Vector3(0.0, 0.3, 0.0), 0.14, 0.6, _pal("pal_dark"))
	_cyl(bake, stack + Vector3(0.0, 0.62, 0.0), 0.19, 0.08, _pal("pal_orange"))
	var vent: Vector3 = stack + Vector3(0.0, 0.66, 0.0)
	_fx_at("stack_smoke", vent)
	_emit("smelter", 2, 2, bake.build(), false, {"vent": vent, "glow": Vector3(0.45, 0.8, front - 0.06)})


func _m_assembler() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	_fit(bake, KF + "machine-window.glb", "factory", Vector2.ZERO, _fp(3, 3), {"stretch": true, "yaw": 180.0, "hfix": 2.2})
	_fit(bake, KF + "robot-arm-a.glb", "factory", Vector2(0.7, 0.6), Vector2(0.8, 0.8), {"hfix": 1.7, "y0": 2.1})
	# The model is open at both ends, which reads as a belt tunnel; the assembler takes no belt.
	for sx: float in [-1.0, 1.0]:
		_box(bake, Vector3(sx * 1.4, 1.08, 0.0), Vector3(0.04, 1.84, 2.62), _pal("pal_light"))
		_box(bake, Vector3(sx * 1.425, 0.62, 0.0), Vector3(0.02, 0.1, 2.2), _pal("pal_orange"))
	_box(bake, Vector3(0.0, 0.55, -1.46), Vector3(1.7, 0.16, 0.04), _pal("pal_dark"))
	_fx_at("progress_strip", Vector3(0.0, 0.55, -1.485))
	_emit("assembler", 3, 3, bake.build(), false, {"glow": Vector3(0.0, 1.2, -1.45)})


func _m_crate() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("crate", 1, 1)
	_fit(bake, KF + "box-large.glb", "factory", r.get_center(), r.size, {"stretch": true, "hfix": 0.95})
	_emit("crate", 1, 1, bake.build(), false, {})


func _m_belt() -> void:
	_m_belt_straight("belt")


func _belt_markers(out_pos: Vector3) -> Dictionary:
	return {"belt_in": Vector3(0, 0, 0.5), "belt_out": out_pos}


func _m_belt_straight(id: String = "belt_straight") -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var dark: Material = _pal("pal_dark")
	var light: Material = _pal("pal_light")
	var orange: Material = _pal("pal_orange")
	_slab(bake, -0.5 + RAIL_W, 0.5 - RAIL_W, -0.5, 0.5, 0.0, BELT_TOP - 0.005, dark, dark)
	_slab(bake, -0.5, -0.5 + RAIL_W, -0.5, 0.5, 0.0, RAIL_H, orange, light)
	_slab(bake, 0.5 - RAIL_W, 0.5, -0.5, 0.5, 0.0, RAIL_H, orange, light)
	var surf: Lib.Bake = Lib.Bake.new()
	var sm: Material = _pal("belt_surface")
	var hw: float = 0.5 - RAIL_W
	surf.quad(sm, Vector3(-hw, BELT_TOP, 0.5), Vector3(hw, BELT_TOP, 0.5), Vector3(hw, BELT_TOP, -0.5), Vector3(-hw, BELT_TOP, -0.5), Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	_emit(id, 1, 1, bake.build(), false, _belt_markers(Vector3(0, 0, -0.5)), [_mi("Surface", surf.build())])


func _belt_corner(id: String, sx: float) -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var dark: Material = _pal("pal_dark")
	var light: Material = _pal("pal_light")
	var orange: Material = _pal("pal_orange")
	var c: Vector2 = Vector2(-0.5 * sx, 0.5)
	var a1: float = -PI * 0.5
	_sector(bake, c, sx, RAIL_W, 1.0 - RAIL_W, 0.0, a1, 0.0, BELT_TOP - 0.005, dark, dark)
	_sector(bake, c, sx, 0.0, RAIL_W, 0.0, a1, 0.0, RAIL_H, orange, light, 4)
	_sector(bake, c, sx, 1.0 - RAIL_W, 1.0, 0.0, a1, 0.0, RAIL_H, orange, light)
	var surf: Lib.Bake = Lib.Bake.new()
	# v runs 0 to the centre-line arc length (0.5 * pi/2 m), so the chevrons have the same size and speed as on a straight belt.
	_arc_surface(surf, c, sx, RAIL_W, 1.0 - RAIL_W, 0.0, a1, BELT_TOP, _pal("belt_surface"), 32, 0.5 * PI * 0.5)
	_emit(id, 1, 1, bake.build(), false, _belt_markers(Vector3(-0.5 * sx, 0, 0)), [_mi("Surface", surf.build())])


func _m_belt_corner_left() -> void:
	_belt_corner("belt_corner_left", 1.0)


func _m_belt_corner_right() -> void:
	_belt_corner("belt_corner_right", -1.0)


func _m_inserter() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var dark: Material = _pal("pal_dark")
	var light: Material = _pal("pal_light")
	var orange: Material = _pal("pal_orange")
	var white: Material = _pal("pal_white")
	var along_x: Basis = Basis(Vector3.BACK, PI * 0.5)
	# The turret turns 2 mm clear of the column top.
	var turret_y: float = 0.302
	var shoulder: float = 0.198
	var upper_len: float = 0.6
	var fore_len: float = 0.6
	_cyl(bake, Vector3(0.0, 0.05, 0.0), 0.44, 0.1, dark)
	_cyl(bake, Vector3(0.0, 0.12, 0.0), 0.38, 0.04, orange)
	# Column and turret stay narrow: an item handed to a machine whose face is on the cell edge
	# hangs over the base, its inner side 0.17 m from the axis.
	_cyl(bake, Vector3(0.0, 0.22, 0.0), 0.15, 0.16, light)
	# entity_view.gd poses the parts each frame: Arm turns about Y on the column, Upper and Fore
	# bend about X in Arm's plane, Hand hangs level and its fingers close on the held item. Lengths
	# come from the child positions. The forearm runs between the upper arm's two plates and the
	# upper arm between the turret's cheeks, so no angle puts one part through another.
	var turret: Lib.Bake = Lib.Bake.new()
	_cyl(turret, Vector3(0.0, 0.02, 0.0), 0.165, 0.04, orange)
	for sx: float in [-1.0, 1.0]:
		_box(turret, Vector3(sx * 0.12, 0.17, 0.0), Vector3(0.05, 0.26, 0.14), white)
	_cyl(turret, Vector3(0.0, shoulder, 0.0), 0.04, 0.29, orange, along_x)
	var upper: Lib.Bake = Lib.Bake.new()
	for sx: float in [-1.0, 1.0]:
		_box(upper, Vector3(sx * 0.07, upper_len * 0.5, 0.0), Vector3(0.03, upper_len, 0.08), white)
		for y: float in [0.0, upper_len]:
			_cyl(upper, Vector3(sx * 0.07, y, 0.0), 0.07, 0.03, white, along_x)
	_cyl(upper, Vector3(0.0, upper_len, 0.0), 0.035, 0.2, orange, along_x)
	var fore: Lib.Bake = Lib.Bake.new()
	_box(fore, Vector3(0.0, fore_len * 0.5, 0.0), Vector3(0.07, fore_len, 0.07), light)
	_cyl(fore, Vector3(0.0, 0.0, 0.0), 0.05, 0.07, light, along_x)
	_cyl(fore, Vector3(0.0, fore_len, 0.0), 0.05, 0.1, orange, along_x)
	var hand: Lib.Bake = Lib.Bake.new()
	_box(hand, Vector3(0.0, -0.0525, 0.0), Vector3(0.06, 0.025, 0.06), white)
	_box(hand, Vector3(0.0, -0.08, 0.0), Vector3(0.4, 0.03, 0.08), orange)
	var finger: Lib.Bake = Lib.Bake.new()
	_box(finger, Vector3(0.0, -0.5, 0.0), Vector3(0.025, 1.0, 0.07), white)
	var finger_mesh: ArrayMesh = finger.build()
	var arm: MeshInstance3D = _mi("Arm", turret.build(), Vector3(0.0, turret_y, 0.0))
	var upper_mi: MeshInstance3D = _mi("Upper", upper.build(), Vector3(0.0, shoulder, 0.0))
	var fore_mi: MeshInstance3D = _mi("Fore", fore.build(), Vector3(0.0, upper_len, 0.0))
	var hand_mi: MeshInstance3D = _mi("Hand", hand.build(), Vector3(0.0, fore_len, 0.0))
	arm.add_child(upper_mi)
	upper_mi.add_child(fore_mi)
	fore_mi.add_child(hand_mi)
	# Folded at rest: upper arm leaning back, forearm down, hand level.
	upper_mi.rotation = Vector3(0.17, 0.0, 0.0)
	fore_mi.rotation = Vector3(2.79, 0.0, 0.0)
	hand_mi.rotation = Vector3(-2.96, 0.0, 0.0)
	for sx: float in [-1.0, 1.0]:
		var f: MeshInstance3D = _mi("FingerL" if sx < 0.0 else "FingerR", finger_mesh, Vector3(sx * 0.12, -0.095, 0.0))
		f.scale = Vector3(1.0, 0.16, 1.0)
		hand_mi.add_child(f)
	# The turret turns, so the collider takes the round it sweeps, from the ring to the cheek tops
	# over the shoulder pin; the swinging links above it have none.
	var post: BoxShape3D = BoxShape3D.new()
	var post_lo: float = 0.14
	var post_hi: float = turret_y + 0.3
	post.size = Vector3(0.33, post_hi - post_lo, 0.33)
	_extra_shapes.append({"name": "Post", "shape": post, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, (post_lo + post_hi) * 0.5, 0.0))})
	_emit("inserter", 1, 1, bake.build(), false, {"glow": Vector3(0.0, 0.19, -0.33)}, [arm])


func _m_splitter() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var dark: Material = _pal("pal_dark")
	var light: Material = _pal("pal_light")
	var orange: Material = _pal("pal_orange")
	_slab(bake, -0.5, 0.5, -0.5, 0.5, 0.0, 0.2, dark, dark)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var cx: float = sx * (0.5 - RAIL_W * 0.5)
			var cz: float = sz * (0.5 - RAIL_W * 0.5)
			_slab(bake, cx - RAIL_W * 0.5, cx + RAIL_W * 0.5, cz - RAIL_W * 0.5, cz + RAIL_W * 0.5, 0.0, RAIL_H, orange, light)
	var sm: Material = _pal("belt_surface")
	var hw: float = 0.5 - RAIL_W
	bake.quad(sm, Vector3(-hw, 0.21, -0.5), Vector3(hw, 0.21, -0.5), Vector3(hw, 0.21, -hw), Vector3(-hw, 0.21, -hw), Vector3.UP, Vector2(0, 0.85), Vector2(1, 0.85), Vector2(1, 1), Vector2(0, 1))
	_box(bake, Vector3(0.0, 0.22, 0.0), Vector3(0.7, 0.04, 0.7), light)
	_box(bake, Vector3(0.0, 0.25, 0.0), Vector3(0.36, 0.03, 0.36), orange)
	_emit("splitter", 1, 1, bake.build(), false, {
		"belt_in": Vector3(0, 0, 0.5), "belt_out": Vector3(0, 0, -0.5),
		"belt_out_2": Vector3(-0.5, 0, 0), "belt_out_3": Vector3(0.5, 0, 0),
	})


func _m_lab() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var xf: Transform3D = _fit(bake, KK + "basemodule_D.gltf", "kaykit", Vector2.ZERO, _fp(3, 3), {"stretch": true, "hfix": 1.7})
	var top: float = (xf * Lib.model_aabb(KK + "basemodule_D.gltf")).end.y
	_cyl(bake, Vector3(0.0, top + 0.06, 0.0), 0.26, 0.12, _pal("pal_light"))
	_fx_at("lab_beacon", Vector3(0.0, top + 0.12, 0.0))
	_fx_at("lab_pulse", Vector3(0.0, top + 0.3, 0.0))
	_emit("lab", 3, 3, bake.build(), false, {"glow": Vector3(0.0, 1.0, -1.4)})


func _m_regolith_oven() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("regolith_oven", 3, 3)
	_fit(bake, KF + "machine-connection-pipe.glb", "factory", r.get_center(), r.size, {"stretch": true, "yaw": 90.0, "hfix": 2.2})
	_close_tunnel(bake, r, 2.3, 1.7)
	var chimney: Vector2 = Vector2(0.85, 0.85)
	_fit(bake, KS + "chimney_detailed.glb", "flat", chimney, Vector2(0.8, 0.8), {"hfix": 2.2, "y0": 2.0})
	var def: GameData.MachineDef = _data.machine(&"regolith_oven")
	for port: Dictionary in def.ports:
		var spot: Dictionary = _port_spot(def, port)
		_throat_glow(bake, spot["pos"], int(spot["side"]))
	# Glowing vents low on the front: the fire shows on the side the oven is seen from.
	var front: float = r.position.y
	for i: int in range(3):
		var x: float = -0.5 + 0.5 * float(i)
		_box(bake, Vector3(x, 0.55, front - 0.015), Vector3(0.36, 0.3, 0.03), _pal("pal_dark"))
		_box(bake, Vector3(x, 0.55, front - 0.032), Vector3(0.28, 0.08, 0.01), _pal("pal_orange_glow"))
	var vent: Vector3 = Vector3(chimney.x, 4.2, chimney.y)
	_fx_at("oven_plume", vent)
	_emit("regolith_oven", 3, 3, bake.build(), false, {"vent": vent, "glow": Vector3(0.0, 0.55, front - 0.04)})


func _m_dust_spreader() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("dust_spreader", 2, 2)
	_slab(bake, r.position.x, r.end.x, r.position.y, r.end.y, 0.0, 0.2, _pal("pal_light"), _pal("pal_orange"))
	# The hopper stands over the belt intake; the blower beside it throws the dust forward (-Z).
	var def: GameData.MachineDef = _data.machine(&"dust_spreader")
	var intake: Dictionary = _port_spot(def, def.ports[0])
	var hx: float = (intake["pos"] as Vector3).x
	_fit(bake, KF + "hopper-square.glb", "factory", Vector2(hx, r.end.y - 0.5), Vector2(0.86, 0.86), {"hfix": 1.3, "y0": 0.2, "stretch": true})
	var bx: float = -hx * 0.9
	var along_z: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var grey: Material = _pal("pal_grey")
	_box(bake, Vector3(bx, 0.55, -0.1), Vector3(0.28, 0.7, 0.36), grey)
	_cyl(bake, Vector3(bx, 1.1, -0.3), 0.24, 1.2, _pal("pal_light"), along_z)
	_cyl(bake, Vector3(bx, 1.1, r.position.y + 0.06), 0.36, 0.12, _pal("pal_orange"), along_z, 0.26)
	_sphere(bake, Vector3(bx, 1.1, 0.42), 0.3, grey)
	_cyl(bake, Vector3((hx + bx) * 0.5, 1.1, r.end.y - 0.5), 0.1, absf(bx - hx) - 0.4, _pal("pal_light"), Basis(Vector3.BACK, PI * 0.5))
	var mouth: Vector3 = Vector3(bx, 1.1, r.position.y)
	_fx_at("dust_throw", mouth)
	_emit("dust_spreader", 2, 2, bake.build(), false, {"vent": mouth})


func _m_air_sampler() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	_cyl(bake, Vector3(0.0, 0.1, 0.0), 0.93, 0.2, _pal("pal_light"))
	_cyl(bake, Vector3(0.0, 0.21, 0.0), 0.7, 0.04, _pal("pal_orange"))
	var light: Material = _pal("pal_light")
	var orange: Material = _pal("pal_orange")
	var dark: Material = _pal("pal_dark")
	_cyl(bake, Vector3(0.0, 1.85, 0.0), 0.07, 3.3, light)
	_cyl(bake, Vector3(0.0, 0.35, 0.0), 0.2, 0.3, light)
	_cyl(bake, Vector3(0.0, 2.0, 0.0), 0.11, 0.3, orange)
	_cyl(bake, Vector3(0.0, 0.9, 0.0), 0.11, 0.12, orange)
	# Sensor box low on the mast, with a dark intake slot facing front.
	_box(bake, Vector3(0.0, 1.3, -0.17), Vector3(0.42, 0.32, 0.26), _pal("pal_white"))
	_box(bake, Vector3(0.0, 1.3, -0.305), Vector3(0.3, 0.08, 0.03), dark)
	# Small dish on the front, tilted up.
	_cyl(bake, Vector3(0.0, 2.75, -0.2), 0.05, 0.14, light, Basis(Vector3.RIGHT, deg_to_rad(-70.0)), 0.34)
	_sphere(bake, Vector3(0.0, 2.76, -0.12), 0.06, orange)
	# Wind vane.
	_box(bake, Vector3(0.0, 3.05, 0.3), Vector3(0.04, 0.26, 0.6), orange)
	_box(bake, Vector3(0.0, 3.05, 0.0), Vector3(0.04, 0.04, 0.9), dark)
	# Cup anemometer at the top.
	_box(bake, Vector3(0.0, 3.4, 0.0), Vector3(0.7, 0.04, 0.04), dark)
	_box(bake, Vector3(0.0, 3.4, 0.0), Vector3(0.04, 0.04, 0.7), dark)
	for p: Vector2 in [Vector2(0.35, 0.0), Vector2(-0.35, 0.0), Vector2(0.0, 0.35), Vector2(0.0, -0.35)]:
		_sphere(bake, Vector3(p.x, 3.42, p.y), 0.09, orange)
	_cyl(bake, Vector3(0.0, 3.52, 0.0), 0.03, 0.14, light)
	_fx_at("intake_swirl", Vector3(0.0, 1.3, -0.32))
	_emit("air_sampler", 2, 2, bake.build(), false, {"vent": Vector3(0.0, 3.5, 0.0), "glow": Vector3(0.0, 1.3, -0.32)})


func _m_pipe() -> void:
	_m_pipe_straight("pipe")


## Pipe stub from the cell centre to the cell edge along direction d (a unit x or z vector).
func _pipe_stub(bake: Lib.Bake, d: Vector3, light: Material, grey: Material, orange: Material) -> void:
	var basis: Basis = Basis(Vector3.RIGHT, PI * 0.5) if absf(d.z) > 0.5 else Basis(Vector3.BACK, PI * 0.5)
	_cyl(bake, d * 0.25 + Vector3(0, PIPE_Y, 0), 0.14, 0.5, light, basis)
	_cyl(bake, d * 0.47 + Vector3(0, PIPE_Y, 0), 0.2, 0.06, grey, basis)
	_cyl(bake, d * 0.3 + Vector3(0, PIPE_Y, 0), 0.16, 0.07, orange, basis)


func _pipe_piece(id: String, dirs: Array[Vector3]) -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var light: Material = _pal("pal_light")
	var grey: Material = _pal("pal_grey")
	var orange: Material = _pal("pal_orange")
	var mk: Dictionary = {}
	var i: int = 1
	for d: Vector3 in dirs:
		_pipe_stub(bake, d, light, grey, orange)
		mk["pipe_port_" + str(i)] = d * 0.5 + Vector3(0, PIPE_Y, 0)
		i += 1
	_sphere(bake, Vector3(0, PIPE_Y, 0), 0.19, light)
	_emit(id, 1, 1, bake.build(), false, mk)


func _m_pipe_straight(id: String = "pipe_straight") -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var along_z: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	_cyl(bake, Vector3(0, PIPE_Y, 0), 0.14, 1.0, _pal("pal_light"), along_z)
	_cyl(bake, Vector3(0, PIPE_Y, 0.47), 0.2, 0.06, _pal("pal_grey"), along_z)
	_cyl(bake, Vector3(0, PIPE_Y, -0.47), 0.2, 0.06, _pal("pal_grey"), along_z)
	_cyl(bake, Vector3(0, PIPE_Y, 0), 0.16, 0.1, _pal("pal_orange"), along_z)
	_emit(id, 1, 1, bake.build(), false, {"pipe_port_1": Vector3(0, PIPE_Y, 0.5), "pipe_port_2": Vector3(0, PIPE_Y, -0.5)})


func _m_pipe_elbow() -> void:
	_pipe_piece("pipe_elbow", [Vector3(0, 0, 1), Vector3(-1, 0, 0)])


func _m_pipe_tee() -> void:
	_pipe_piece("pipe_tee", [Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)])


func _m_pipe_cross() -> void:
	_pipe_piece("pipe_cross", [Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)])


## A drum standing on the ground with a domed roof, a sight gauge on the north face and a ladder on
## the north-east. A tank joins a pipe on any edge cell (docs/contracts.md), so every edge cell has
## a nozzle out of the drum ending in a square plate on the cell edge, where a pipe's flange meets
## it. Bolted pads lie flat at the other three corners. The drum is its own mesh with a collider of
## cylinders, since boxes round it would stand a third of a metre off its sides at the diagonals.
func _m_tank() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var drum: Lib.Bake = Lib.Bake.new()
	var white: Material = _pal("pal_white")
	var light: Material = _pal("pal_light")
	var grey: Material = _pal("pal_grey")
	var dark: Material = _pal("pal_dark")
	var orange: Material = _pal("pal_orange")
	var seg: int = 28
	# The two nozzles at a corner cross 0.905 m from the axis, so the drum's flat faces stand
	# further out than that and the crossing stays inside it.
	var r: float = 0.92
	var trim: float = r + 0.012
	var wall_top: float = 1.95
	var rise: float = 0.34
	var rim_top: float = wall_top + 0.04
	drum.cyl(Vector3(0.0, wall_top * 0.5, 0.0), r, wall_top, white, Basis.IDENTITY, -1.0, seg)
	drum.cyl(Vector3(0.0, 0.06, 0.0), trim, 0.12, dark, Basis.IDENTITY, -1.0, seg)
	for y: float in [0.62, 1.3]:
		drum.cyl(Vector3(0.0, y, 0.0), trim, 0.07, orange, Basis.IDENTITY, -1.0, seg)
	# The rim straddles the seam between wall and roof.
	drum.cyl(Vector3(0.0, rim_top - 0.05, 0.0), trim, 0.1, dark, Basis.IDENTITY, -1.0, seg)
	var dome: SphereMesh = SphereMesh.new()
	dome.radius = r
	dome.height = rise
	dome.is_hemisphere = true
	dome.radial_segments = seg
	dome.rings = 9
	drum.add_mesh(dome, Transform3D(Basis.IDENTITY, Vector3(0.0, wall_top, 0.0)), white)
	var wall_shape: CylinderShape3D = CylinderShape3D.new()
	wall_shape.radius = trim
	wall_shape.height = rim_top
	_extra_shapes.append({"name": "Drum", "shape": wall_shape, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, rim_top * 0.5, 0.0))})
	# The roof in tiers, each as wide as the roof at its foot.
	var tiers: int = 4
	for i: int in range(tiers):
		var h0: float = lerpf(rim_top - wall_top, rise, float(i) / float(tiers))
		var h1: float = lerpf(rim_top - wall_top, rise, float(i + 1) / float(tiers))
		var tier: CylinderShape3D = CylinderShape3D.new()
		tier.radius = r * sqrt(1.0 - (h0 / rise) * (h0 / rise))
		tier.height = h1 - h0
		_extra_shapes.append({"name": "Roof%d" % (i + 1), "shape": tier, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, wall_top + (h0 + h1) * 0.5, 0.0))})
	bake.cyl(Vector3(0.0, wall_top + rise + 0.02, 0.0), 0.22, 0.08, orange)
	var vent: Vector3 = Vector3(-0.35, wall_top, -0.35)
	var vent_base: float = rise * sqrt(1.0 - (vent.x * vent.x + vent.z * vent.z) / (r * r)) - 0.03
	bake.cyl(vent + Vector3(0.0, vent_base + 0.1, 0.0), 0.05, 0.2, grey)
	bake.cyl(vent + Vector3(0.0, vent_base + 0.22, 0.0), 0.085, 0.05, dark)
	# Nozzles. Each side's frame turns local +Z outward, local +X along the edge.
	var along_z: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, atan2(side.x, side.z)), Vector3.ZERO)
		for off: float in [-0.5, 0.5]:
			bake.cyl(xf * Vector3(off, PIPE_Y, 0.77), 0.14, 0.34, light, xf.basis * along_z)
			bake.cyl(xf * Vector3(off, PIPE_Y, 0.91), 0.15, 0.05, orange, xf.basis * along_z)
			_box_xf(bake, Vector3(off, PIPE_Y, 0.97), Vector3(0.38, 0.38, 0.06), xf, grey)
	# Sight gauge on the north face.
	var north: Transform3D = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	_box_xf(bake, Vector3(0.0, 1.02, 0.92), Vector3(0.14, 1.44, 0.05), north, dark)
	_box_xf(bake, Vector3(0.0, 1.02, 0.94), Vector3(0.06, 1.3, 0.016), north, _pal("pal_glass"))
	for y: float in [0.3, 1.74]:
		_box_xf(bake, Vector3(0.0, y, 0.927), Vector3(0.18, 0.07, 0.042), north, orange)
	# Ladder on the north-east diagonal, held off the wall by brackets. The nozzle collars on either
	# side leave about 1 mm round its rails.
	var ne: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.75), Vector3.ZERO)
	var rail_z: float = 1.089
	var rail_x: float = 0.15
	var rail_top: float = wall_top + 0.25
	for x: float in [-rail_x, rail_x]:
		_box_xf(bake, Vector3(x, rail_top * 0.5, rail_z), Vector3(0.026, rail_top, 0.026), ne, dark)
		_box_xf(bake, Vector3(x, 0.01, rail_z), Vector3(0.07, 0.02, 0.07), ne, grey)
		for y: float in [0.95, wall_top - 0.03]:
			_box_xf(bake, Vector3(x, y, (rail_z + 0.88) * 0.5), Vector3(0.026, 0.05, rail_z - 0.88), ne, dark)
	var rung: float = 0.25
	while rung < rail_top - 0.05:
		_box_xf(bake, Vector3(0.0, rung, rail_z), Vector3(rail_x * 2.0, 0.022, 0.022), ne, grey)
		rung += 0.27
	for yaw: float in [PI * 0.25, -PI * 0.25, -PI * 0.75]:
		var pad: Transform3D = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
		_box_xf(bake, Vector3(0.0, 0.015, 0.99), Vector3(0.26, 0.03, 0.26), pad, grey)
		_box_xf(bake, Vector3(0.0, 0.0425, 1.06), Vector3(0.05, 0.025, 0.05), pad, dark)
	var mk: Dictionary = {}
	var spots: Array[Vector3] = [Vector3(-1.0, PIPE_Y, -0.5), Vector3(1.0, PIPE_Y, -0.5), Vector3(-0.5, PIPE_Y, 1.0), Vector3(-0.5, PIPE_Y, -1.0)]
	for i: int in range(spots.size()):
		mk["pipe_port_" + str(i + 1)] = spots[i]
	_emit("tank", 2, 2, bake.build(), false, mk, [_mi("Drum", drum.build())])


## The blank that closes a pipe end no pipe or machine joins: origin at the cell edge centre at
## pipe height, facing out along -Z. A grey plate just inside the flange's rim and an orange boss,
## 12 mm proud of the edge in all. No collider; the pipe's own covers it.
func _m_pipe_cap() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var along_z: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	_cyl(bake, Vector3(0.0, 0.0, 0.007), PIPE_FLANGE_R - 0.015, 0.026, _pal("pal_grey"), along_z)
	_cyl(bake, Vector3(0.0, 0.0, -0.009), 0.07, 0.006, _pal("pal_orange"), along_z)
	var root: Node3D = Node3D.new()
	root.name = "PipeCap"
	var mi: MeshInstance3D = _mi("Cap", _save_mesh("pipe_cap", bake.build(), false))
	root.add_child(mi)
	mi.owner = root
	var ps: PackedScene = PackedScene.new()
	if ps.pack(root) != OK:
		push_error("pack failed pipe_cap")
	if ResourceSaver.save(ps, OUT + "pipe_cap.tscn") != OK:
		push_error("scene save failed pipe_cap")
	root.free()


## The top of a model fitted with `xf`.
func _top_of(path: String, xf: Transform3D) -> float:
	return (xf * Lib.model_aabb(path)).end.y


func _m_chemical_plant() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("chemical_plant", 3, 3)
	_fit(bake, OZ + "SM_BioChem_T3.fbx", "flat", r.get_center(), r.size, {})
	var vent: Vector3 = Vector3(0.0, 3.6, 0.0)
	_fx_at("vent_puff", vent)
	_emit("chemical_plant", 3, 3, bake.build(), true, {"vent": vent, "glow": Vector3(0.0, 1.0, r.position.y)})


func _m_pfc_emitter() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("pfc_emitter", 2, 2)
	_slab(bake, r.position.x, r.end.x, r.position.y, r.end.y, 0.0, 0.45, _pal("pal_light"), _pal("pal_orange"))
	var c: Vector2 = r.get_center()
	_cyl(bake, Vector3(c.x, 0.5, c.y), 0.7, 0.1, _pal("pal_dark"))
	var xf: Transform3D = _fit(bake, KS + "chimney_detailed.glb", "flat", c, Vector2(1.1, 1.1), {"hfix": 4.5, "y0": 0.5})
	var vent: Vector3 = Vector3(c.x, _top_of(KS + "chimney_detailed.glb", xf), c.y)
	_fx_at("pfc_shimmer", vent)
	_emit("pfc_emitter", 2, 2, bake.build(), false, {"vent": vent})


func _m_ice_vaporiser() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("ice_vaporiser", 2, 2)
	_slab(bake, r.position.x, r.end.x, r.position.y, r.end.y, 0.0, 0.12, _pal("pal_light"), _pal("pal_light"))
	var xf: Transform3D = _fit(bake, OZ + "SM_Thermal_T1.fbx", "flat", Vector2(0.0, -0.5), Vector2(1.9, 0.9), {"y0": 0.12})
	# The ice hopper stands over the belt intake, a melt tank beside it.
	var def: GameData.MachineDef = _data.machine(&"ice_vaporiser")
	var intake: Dictionary = _port_spot(def, def.ports[0])
	var hx: float = (intake["pos"] as Vector3).x
	_fit(bake, KF + "hopper-square.glb", "factory", Vector2(hx, r.end.y - 0.4), Vector2(0.86, 0.7), {"hfix": 1.1, "y0": 0.12, "stretch": true})
	var tank: Vector3 = Vector3(-hx, 0.12, r.end.y - 0.4)
	_cyl(bake, tank + Vector3(0.0, 0.42, 0.0), 0.3, 0.84, _pal("pal_light"))
	_cyl(bake, tank + Vector3(0.0, 0.6, 0.0), 0.32, 0.08, _pal("pal_orange"))
	_sphere(bake, tank + Vector3(0.0, 0.84, 0.0), 0.3, _pal("pal_light"))
	var vent: Vector3 = Vector3(0.0, _top_of(OZ + "SM_Thermal_T1.fbx", xf), -0.5)
	_fx_at("steam_plume", vent)
	_emit("ice_vaporiser", 2, 2, bake.build(), true, {"vent": vent, "glow": Vector3(0.0, 0.8, -0.95)})


func _m_electrolyser() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("electrolyser", 2, 2)
	var top: float = 0.0
	for z: float in [-0.5, 0.5]:
		var xf: Transform3D = _fit(bake, OZ + "SM_Fusion_T1.fbx", "flat", Vector2(r.get_center().x, z), Vector2(r.size.x, 0.9))
		top = _top_of(OZ + "SM_Fusion_T1.fbx", xf)
	var vent: Vector3 = Vector3(r.get_center().x, top, 0.0)
	_fx_at("vent_puff_small", vent)
	_emit("electrolyser", 2, 2, bake.build(), true, {"vent": vent, "glow": Vector3(0.0, 0.8, -0.95)})


func _m_grow_box() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("grow_box", 2, 2)
	var top: float = 0.0
	for z: float in [-0.5, 0.5]:
		var xf: Transform3D = _fit(bake, OZ + "SM_Rectangular_Floor_Planter.fbx", "flat", Vector2(r.get_center().x, z), Vector2(r.size.x, 0.9), {"yaw": 90.0, "greens": true})
		top = _top_of(OZ + "SM_Rectangular_Floor_Planter.fbx", xf)
	# Lamp bars over the beds on two posts.
	var light: Material = _pal("pal_light")
	var lamp_y: float = top + 0.45
	for x: float in [r.position.x + 0.06, r.end.x - 0.06]:
		_box(bake, Vector3(x, lamp_y * 0.5, 0.0), Vector3(0.06, lamp_y, 0.06), light)
		_box(bake, Vector3(x, lamp_y + 0.03, 0.0), Vector3(0.06, 0.06, 1.5), light)
	for z: float in [-0.45, 0.45]:
		_box(bake, Vector3(r.get_center().x, lamp_y + 0.035, z), Vector3(r.size.x - 0.06, 0.05, 0.1), light)
		_fx_at("grow_light", Vector3(r.get_center().x, lamp_y, z))
	_emit("grow_box", 2, 2, bake.build(), true, {"glow": Vector3(0.0, 0.7, 0.0)})


func _m_water_pump() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	# The pump floats on the pond (the scene's ground is the full waterline). The pond is a pan up
	# to POND_DEPTH deep with its water painted on the bed, so each float reaches that far under the
	# waterline and the painted water meets its side on any pond cell. The deck lies on the floats
	# just above the waterline; a short intake drops from the deck below the deepest water.
	var light: Material = _pal("pal_light")
	var white: Material = _pal("pal_white")
	var orange: Material = _pal("pal_orange")
	var dark: Material = _pal("pal_dark")
	var along_z: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var float_r: float = 0.2
	var float_y: float = float_r - POND_DEPTH
	var fz0: float = -0.2
	var fz1: float = 0.72
	for sx: float in [-1.0, 1.0]:
		var fx: float = sx * 0.74
		_cyl(bake, Vector3(fx, float_y, (fz0 + fz1) * 0.5), float_r, fz1 - fz0, white, along_z)
		_sphere(bake, Vector3(fx, float_y, fz0), float_r, white)
		_sphere(bake, Vector3(fx, float_y, fz1), float_r, white)
		_cyl(bake, Vector3(fx, float_y, (fz0 + fz1) * 0.5), float_r + 0.012, 0.1, orange, along_z)
	# The deck sinks 1 cm into the float tops so it bears on them, not touches at a line, and
	# reaches past them so no slot shows between float and deck.
	var deck_lo: float = float_y + float_r - 0.01
	_slab(bake, -0.8, 0.8, -0.42, 0.82, deck_lo, deck_lo + 0.08, light, dark)
	for z: float in [-0.1, 0.62]:
		_box(bake, Vector3(0.0, deck_lo + 0.09, z), Vector3(1.5, 0.02, 0.1), orange)
	var pump: Vector3 = Vector3(-0.4, deck_lo + 0.08, -0.25)
	_cyl(bake, pump + Vector3(0.0, 0.16, 0.0), 0.26, 0.32, orange)
	_cyl(bake, pump + Vector3(0.0, 0.56, 0.0), 0.2, 0.48, white)
	_cyl(bake, pump + Vector3(0.0, 0.58, 0.0), 0.205, 0.04, orange)
	_cyl(bake, pump + Vector3(0.0, 0.825, 0.0), 0.16, 0.05, dark)
	# The outlet rises from the fitting's stub into the pump casing.
	var stub_end: Vector3 = Vector3(-0.5, PIPE_Y, -1.0 + PIPE_STUB_END)
	_sphere(bake, stub_end, 0.15, light)
	_cyl(bake, stub_end + Vector3(0.0, 0.14, 0.0), 0.12, 0.28, light)
	# The intake: a pipe from the deck's underside to a strainer whose top is INTAKE_UNDER below the
	# waterline.
	var strainer_top: float = -INTAKE_UNDER
	var strainer_h: float = 0.12
	_cyl(bake, Vector3(pump.x, (deck_lo + strainer_top) * 0.5, pump.z), 0.08, deck_lo - strainer_top + 0.02, light)
	_cyl(bake, Vector3(pump.x, strainer_top - strainer_h * 0.5, pump.z), 0.14, strainer_h, dark)
	_cyl(bake, Vector3(pump.x, strainer_top, pump.z), 0.15, 0.03, orange)
	# Control box on the deck.
	_box(bake, Vector3(0.3, pump.y + 0.225, 0.45), Vector3(0.4, 0.45, 0.3), white)
	_box(bake, Vector3(0.3, pump.y + 0.29, 0.295), Vector3(0.3, 0.2, 0.012), dark)
	# At the full waterline; the view lowers it onto the painted water under the pump.
	_fx_at("pump_ripple", Vector3(pump.x, 0.01, pump.z))
	_emit("water_pump", 2, 2, bake.build(), false, {"vent": pump + Vector3(0.0, 0.86, 0.0), "glow": Vector3(0.3, pump.y + 0.17, 0.29)})


## The radius and height range (x, y0, y1) of surface `surface` of the first mesh in model `path`,
## in the model's own space.
func _surface_band(path: String, surface: int) -> Vector3:
	var root: Node = (load(path) as PackedScene).instantiate()
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	var mi: MeshInstance3D = meshes[0] as MeshInstance3D
	var verts: PackedVector3Array = mi.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var out: Vector3 = Vector3(0.0, INF, -INF)
	for v: Vector3 in verts:
		var p: Vector3 = mi.transform * v
		out = Vector3(maxf(out.x, Vector2(p.x, p.z).length()), minf(out.y, p.y), maxf(out.z, p.y))
	root.free()
	return out


## Heats the ground under a low hood and condenses what comes off. The hood covers the footprint,
## its foot stained dark with a seam that glows while it heats. Vapour climbs a riser into a finned
## condenser; the water runs across into an Ozea cell, whose window band lights blue while it
## fills, and down behind the out-port's pump.
func _m_water_extractor() -> void:
	var bake: Lib.Bake = Lib.Bake.new()
	var r: Rect2 = _body_rect("water_extractor", 2, 2)
	var white: Material = _pal("pal_white")
	var light: Material = _pal("pal_light")
	var grey: Material = _pal("pal_grey")
	var dark: Material = _pal("pal_dark")
	var orange: Material = _pal("pal_orange")
	var x0: float = r.position.x
	var x1: float = r.end.x
	var z0: float = r.position.y
	var z1: float = r.end.y
	# The foot starts 2 cm under the ground, so uneven ground shows no slot under it.
	var lip: float = 0.015
	_slab(bake, x0 - lip, x1 + lip, z0 - lip, z1 + lip, -0.02, 0.05, _pal("pal_black"), _pal("pal_black"))
	_slab(bake, x0, x1, z0, z1, 0.05, 0.15, dark, dark)
	_slab(bake, x0 - 0.004, x1 + 0.004, z0 - 0.004, z1 + 0.004, 0.075, 0.1, dark, _pal("pal_orange_glow"))
	# The hood slopes in from the foot: stained grey low down, white above, an orange rim on top.
	var inset: float = 0.18
	var foot_top: float = 0.15
	var hood_top: float = 0.48
	var stain: float = 0.35
	var corners: Array[Vector3] = []
	for k: float in [0.0, stain, 1.0]:
		var y: float = lerpf(foot_top, hood_top, k)
		var i: float = inset * k
		corners.append_array([Vector3(x0 + i, y, z0 + i), Vector3(x1 - i, y, z0 + i), Vector3(x1 - i, y, z1 - i), Vector3(x0 + i, y, z1 - i)])
	_block(bake, corners.slice(0, 8), [null, null, grey, grey, grey, grey])
	_block(bake, corners.slice(4, 12), [null, null, white, white, white, white])
	_slab(bake, x0 + inset, x1 - inset, z0 + inset, z1 - inset, hood_top, hood_top + 0.03, light, orange)
	hood_top += 0.03
	# The water vessel on the hood's north-west corner, over the out-port.
	var cell: String = OZ + "SM_Cell.fbx"
	var vessel: Vector2 = Vector2(-0.5, -0.28)
	var v_w: float = 0.4
	var v_h: float = 0.72
	var vxf: Transform3D = Lib.fit_xf(Lib.model_aabb(cell), 0.0, vessel, Vector2(v_w, v_w), false, 0.0, hood_top, v_h)
	bake.add_model_mats(cell, vxf, [white, _pal("pal_glass"), grey, orange])
	# The condenser: a finned tube along z over the hood's east half. Its north end is level with
	# the vessel, so the drip line runs straight across into the vessel's side above its band.
	var axis_y: float = 1.03
	var xc: float = 0.42
	var za: float = vessel.y
	var zb: float = z1 - inset - 0.14
	var fin_r: float = 0.22
	var along_z: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	_cyl(bake, Vector3(xc, axis_y, (za + zb) * 0.5), 0.08, zb - za, light, along_z)
	# Collars stand clear of the drip line and the riser; the fins fill the tube between them.
	var fin_step: float = 0.07
	var fin_a: float = za + 0.16
	var fins: int = int((zb - 0.18 - fin_a) / fin_step) + 1
	for i: int in range(fins):
		_cyl(bake, Vector3(xc, axis_y, fin_a + fin_step * float(i)), fin_r, 0.018, grey, along_z)
	for z: float in [za + 0.1, zb - 0.12]:
		_cyl(bake, Vector3(xc, axis_y, z), 0.12, 0.06, orange, along_z)
	for z: float in [za, zb]:
		_sphere(bake, Vector3(xc, axis_y, z), 0.08, light)
	# Vapour rises from the hood at the south end; a post holds the north end.
	_cyl(bake, Vector3(xc, (hood_top + axis_y) * 0.5, zb), 0.08, axis_y - hood_top, light)
	_cyl(bake, Vector3(xc, hood_top + 0.03, zb), 0.12, 0.06, orange)
	_box(bake, Vector3(xc, (hood_top + axis_y) * 0.5, za), Vector3(0.06, axis_y - hood_top, 0.06), grey)
	var drip_x: float = vessel.x + v_w * 0.5 - 0.02
	_cyl(bake, Vector3((drip_x + xc) * 0.5, axis_y, za), 0.05, xc - drip_x, light, Basis(Vector3.BACK, PI * 0.5))
	# Feed from the vessel's foot, over the hood's edge and down behind the out-port's pump.
	var feed_y: float = hood_top + 0.12
	var feed_z: float = z0 + 0.15
	var feed_from: float = vessel.y - v_w * 0.5 + 0.02
	_cyl(bake, Vector3(vessel.x, feed_y, (feed_from + feed_z) * 0.5), 0.05, feed_from - feed_z, light, Basis(Vector3.RIGHT, PI * 0.5))
	_sphere(bake, Vector3(vessel.x, feed_y, feed_z), 0.05, light)
	_cyl(bake, Vector3(vessel.x, feed_y - 0.18, feed_z), 0.05, 0.36, light)
	# The cell's window band (surface 1), lit by the level_band effect sized to it.
	var band: Vector3 = _surface_band(cell, 1)
	var band_lo: Vector3 = vxf * Vector3(0.0, band.y, 0.0)
	var band_hi: Vector3 = vxf * Vector3(0.0, band.z, 0.0)
	var band_r: float = band.x * vxf.basis.get_scale().x + 0.003
	_fx_at("level_band", Vector3(vessel.x, (band_lo.y + band_hi.y) * 0.5, vessel.y), 0.0, Vector3(band_r, band_hi.y - band_lo.y, band_r))
	var vent: Vector3 = Vector3(xc, axis_y + fin_r, fin_a + fin_step * float(fins - 1) * 0.5)
	_fx_at("condenser_steam", vent, PI * 0.5)
	_fx_at("skirt_shimmer", Vector3(0.0, 0.12, r.get_center().y))
	_emit("water_extractor", 2, 2, bake.build(), true, {"vent": vent, "glow": Vector3(0.4, 0.0875, z0 - 0.005)})
