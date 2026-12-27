extends SceneTree
## The brick in the forge's north wall that comes out, the hole behind it and the key in the hole.
## forge.gd runs this after it has built forge_north. Alone: Godot --headless --path . -s tools/art/lower_ward/rooms/loose_brick.gd [-- FOLDER/]

const OUT := "res://assets/models/scenery/ward/"
const REGIONS := "res://tools/art/lower_ward/rooms/regions.json"
const ATLAS := 512.0
## One brick of the wall's own picture, in metres on the wall.
const BRICK := Rect2(6.508, 0.875, 0.226, 0.11)
const DEEP := 0.13
## The sides of the brick, and the soot in the hole.
const SIDE := Color.WHITE
const HOLE := Color(0.16, 0.13, 0.12)


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()
	make(folder[0] if folder else OUT)
	quit()


static func make(out := OUT) -> void:
	var regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REGIONS))
	var wall: ArrayMesh = load(OUT + "forge_north.res")
	if wall.has_meta("loose_brick"): return
	var lit := wall.surface_get_material(0)
	var tool := MeshDataTool.new()
	tool.create_from_surface(wall, 0)
	var rest := new_tool()
	var front := new_tool()
	var middle := Vector3(BRICK.get_center().x, BRICK.get_center().y, 0)
	for f in tool.get_face_count():
		var corners := []
		for i in 3:
			var v := tool.get_face_vertex(f, i)
			corners.append([tool.get_vertex(v), tool.get_vertex_uv(v), tool.get_vertex_color(v), tool.get_vertex_normal(v)])
		if corners.any(func(c: Array) -> bool: return absf(c[0].z) > 0.0005 or c[3].z < 0.9):
			fan(rest, corners)
			continue
		# Left, right, under and over the brick stay in the wall; what is left over is the brick.
		for side in [[Vector2.RIGHT, BRICK.position.x], [Vector2.LEFT, -BRICK.end.x], [Vector2.DOWN, BRICK.position.y], [Vector2.UP, -BRICK.end.y]]:
			fan(rest, clip(corners, side[0], side[1], false))
			corners = clip(corners, side[0], side[1], true)
		fan(front, corners.map(func(c: Array) -> Array: return [c[0] - middle, c[1], c[2], c[3]]))
	var half := Vector3(BRICK.size.x / 2, BRICK.size.y / 2, 0)
	block(front, -half - Vector3(0, 0, DEEP), half, regions["brick_a"], SIDE, false)
	block(rest, middle - half - Vector3(0, 0, DEEP), middle + half, regions["brick_a"], HOLE, true)
	store(rest, out + "forge_north.res", lit, true)
	store(front, out + "loose_brick.res", lit)
	var key := new_tool()
	# It lies in the hole with its ring to the front.
	for r in [[-0.032, -0.03, -0.019, 0.03], [0.019, -0.03, 0.032, 0.03], [-0.032, 0.018, 0.032, 0.031], [-0.032, -0.031, 0.032, -0.018], [-0.008, -0.105, 0.008, -0.031], [0.008, -0.105, 0.032, -0.09], [0.008, -0.08, 0.026, -0.066]]:
		block(key, Vector3(r[0], 0, r[1]), Vector3(r[2], 0.013, r[3]), regions["edge"], Color.WHITE, false, true)
	store(key, out + "hidden_key.res", lit)


static func new_tool() -> SurfaceTool:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	return t


static func store(t: SurfaceTool, path: String, lit: Material, cut := false) -> void:
	t.index()
	var mesh := t.commit()
	mesh.surface_set_material(0, lit)
	mesh.resource_name = path.get_file().get_basename()
	if cut: mesh.set_meta("loose_brick", true)
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	print("%-20s %s" % [mesh.resource_name, mesh.get_aabb()])


## The part of a flat shape on one side of a line on the wall: along.dot(place) from "from" up, or below it.
static func clip(shape: Array, along: Vector2, from: float, above: bool) -> Array:
	var kept := []
	for i in shape.size():
		var a: Array = shape[i]
		var b: Array = shape[(i + 1) % shape.size()]
		var da := along.dot(Vector2(a[0].x, a[0].y)) - from
		var db := along.dot(Vector2(b[0].x, b[0].y)) - from
		if not above:
			da = -da
			db = -db
		if da >= 0.0: kept.append(a)
		if (da >= 0.0) != (db >= 0.0):
			var t := da / (da - db)
			kept.append([a[0].lerp(b[0], t), a[1].lerp(b[1], t), a[2].lerp(b[2], t), a[3]])
	return kept


static func fan(t: SurfaceTool, shape: Array) -> void:
	for i in range(1, shape.size() - 1):
		if (shape[i][0] - shape[0][0]).cross(shape[i + 1][0] - shape[0][0]).length() < 1e-7: continue
		for c in [shape[0], shape[i], shape[i + 1]]:
			t.set_uv(c[1])
			t.set_color(c[2])
			t.set_normal(c[3])
			t.add_vertex(c[0])


## A block's faces, without the front unless "closed". Seen from inside for a hole.
static func block(t: SurfaceTool, a: Vector3, b: Vector3, region: Array, shade: Color, inside: bool, closed := false) -> void:
	var s := b - a
	var x := Vector3(s.x, 0, 0)
	var y := Vector3(0, s.y, 0)
	var z := Vector3(0, 0, s.z)
	var faces := [[a, x, y, Vector3.FORWARD], [a, z, y, Vector3.LEFT], [a + x, z, y, Vector3.RIGHT], [a, x, z, Vector3.DOWN], [a + y, x, z, Vector3.UP]]
	if closed: faces.append([a + z, x, y, Vector3.BACK])
	for f in faces:
		var n: Vector3 = -f[3] if inside else f[3]
		# Inside one brick of the picture, clear of its joints.
		var at := Vector2(region[0] + 9, region[1] + 8) if region[2] > 40 else Vector2(region[0] + 2, region[1] + 2)
		var size := Vector2(minf(f[1].length() * 64.0, region[2] - 4), minf(f[2].length() * 64.0, 5.0))
		var c := []
		for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			c.append([f[0] + f[1] * q.x + f[2] * q.y, (at + size * q) / ATLAS, shade, n])
		# Clockwise from the side it is seen from.
		if (c[1][0] - c[0][0]).cross(c[2][0] - c[0][0]).dot(n) > 0.0: c.reverse()
		fan(t, c)
