extends "res://tools/art/vista/blockout.gd"
## The Capital with proper architecture: version A, with heavier smoke.
##   python tools/art/vista/draw_capital.py
##   Godot --path . --position -4000,-4000 -s tools/art/vista/capital.gd -- <folder> [save.scn]
## With a second argument it also saves the set, without the ridge and the boys, as one scene file.

enum { LOW_WALL, LOW_ROOF, MID_WALL, MID_ROOF, HIGH_WALL, HIGH_ROOF, RAMPART, IRON, BRICK, STREET, GARDEN, PALACE }
const TILE := 32.0
const WIND := Vector3(1.0, 0.0, -0.12)

var surfaces: ShaderMaterial
var far_set: Node3D
var shot := 0
var clock := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	palette = Image.load_from_file(ProjectSettings.globalize_path("res://tools/art/scenery/palette_summer.png"))
	solid = shader("solid")
	noise.seed = 5
	mode = "A"
	v = VERSIONS.A.duplicate()
	rnd.seed = 11
	var port := SubViewport.new()
	port.size = Vector2i(1600, 900)
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	stage(port)
	far_set = Node3D.new()
	far_set.name = "CapitalView"
	port.add_child(far_set)
	surfaces = paint()
	for part in [land(), city(), peaks()]:
		far_set.add_child(part)
	woods(far_set)
	smoke(far_set)
	clouds(far_set)
	ridge(port)
	ports.append([port, "%s/capital_a.png" % args[0]])
	if args.size() > 1:
		keep(args[1])


func keep(path: String) -> void:
	for node in far_set.find_children("*", "", true, false):
		node.owner = far_set
	var scene := PackedScene.new()
	scene.pack(far_set)
	print("saved: ", ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS))


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 30:
		return false
	var image: Image = ports[0][0].get_texture().get_image()
	image.save_png(ports[0][1])
	return true


func paint() -> ShaderMaterial:
	var strip := Image.load_from_file(ProjectSettings.globalize_path(HERE + "capital_tiles.png"))
	var images: Array[Image] = []
	for k in strip.get_height() / 64:
		var one := strip.get_region(Rect2i(0, k * 64, 64, 64))
		one.convert(Image.FORMAT_RGB8)
		one.generate_mipmaps()
		images.append(one)
	var tiles := Texture2DArray.new()
	tiles.create_from_images(images)
	var m := ShaderMaterial.new()
	m.shader = shader("capital")
	m.set_shader_parameter("tiles", tiles)
	m.set_shader_parameter("city", v.at + Vector3.UP * LOW)
	m.set_shader_parameter("smog_radius", v.radius * 1.7)
	m.set_shader_parameter("smog_top", v.hill * 0.5)
	return m


# ---------------------------------------------------------------- painted faces

## A wall or roof face: a and b are its foot, c and d its top. Soot darkens the foot.
func pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, middle: Vector3, layer: int, foot: Color, top: Color, shift := 0.0) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 0.001:
		n = (c - a).cross(d - a)
	n = n.normalized()
	if n.dot((a + b + c + d) * 0.25 - middle) < 0:
		n = -n
	var wide := a.distance_to(b) / TILE
	var high := a.distance_to(d) / TILE
	var narrow := d.distance_to(c) / TILE
	var uv := [Vector2(shift, high), Vector2(shift + wide, high), Vector2(shift + (wide + narrow) * 0.5, 0), Vector2(shift + (wide - narrow) * 0.5, 0)]
	var p := [a, b, c, d]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_color((foot if i < 2 else top).srgb_to_linear())
		st.set_uv(uv[i])
		st.set_uv2(Vector2(layer, 0))
		st.add_vertex(p[i])
	tris += 2


func grey(k: float) -> Color:
	return Color(k, k * 0.97, k * 0.95)


func block(at: Vector3, size: Vector3, turn: float, layer: int, foot := 0.75, top := 1.0, lid := -1) -> void:
	var b := Basis(Vector3.UP, turn)
	var p := corners(at, size, b)
	var m := at + Vector3.UP * size.y * 0.5
	var shift := float(rnd.randi_range(0, 7)) / 8.0
	for i in 4:
		var j := (i + 1) % 4
		pane(p[i], p[j], p[j + 4], p[i + 4], m, layer, grey(foot), grey(top), shift)
	pane(p[4], p[5], p[6], p[7], m, layer if lid < 0 else lid, grey(top), grey(top))


func corners(at: Vector3, size: Vector3, b: Basis) -> Array:
	var p := []
	for y in 2:
		for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			p.append(at + b * Vector3(c[0] * size.x * 0.5, y * size.y, c[1] * size.z * 0.5))
	return p


## A building with overhanging eaves. hip pulls the ends of the crest in; 0 is a plain gable.
func home(at: Vector3, size: Vector3, turn: float, wall_layer: int, roof_layer: int, rise: float, hip := 0.0, tone := 1.0, jetty := 0.0) -> void:
	var b := Basis(Vector3.UP, turn)
	at.y -= 5.0
	size.y += 5.0
	if jetty > 0:
		# Upper floors lean out over the street.
		block(at, Vector3(size.x, size.y * 0.55, size.z), turn, wall_layer, 0.45 * tone, 0.75 * tone)
		block(at + Vector3.UP * size.y * 0.55, Vector3(size.x + jetty, size.y * 0.45, size.z + jetty), turn, wall_layer, 0.7 * tone, tone)
		size.x += jetty
		size.z += jetty
	else:
		block(at, size, turn, wall_layer, 0.65 * tone, tone)
	var over := 1.0
	var e := corners(at + Vector3.UP * (size.y - 0.8) , Vector3(size.x + over * 2, 0, size.z + over * 2), b)
	var crest := size.x * 0.5 + (over if hip == 0 else -hip)
	var r0: Vector3 = at + b * Vector3(-crest, size.y + rise, 0)
	var r1: Vector3 = at + b * Vector3(crest, size.y + rise, 0)
	var m := at + Vector3.UP * size.y * 0.7
	var shift := rnd.randf()
	var t := tone * rnd.randf_range(0.82, 1.12)
	pane(e[0], e[1], r1, r0, m, roof_layer, grey(t * 0.8), grey(t), shift)
	pane(e[3], e[2], r1, r0, m, roof_layer, grey(t * 0.8), grey(t), shift)
	if hip > 0:
		pane(e[0], e[3], r0, r0, m, roof_layer, grey(t * 0.8), grey(t))
		pane(e[1], e[2], r1, r1, m, roof_layer, grey(t * 0.8), grey(t))
	else:
		pane(e[0], e[3], r0, r0, m, wall_layer, grey(tone), grey(tone))
		pane(e[1], e[2], r1, r1, m, wall_layer, grey(tone), grey(tone))


func ring_wall(at: Vector3, r0: float, r1: float, h: float, sides: int, layer: int, foot := 0.75, top := 1.0, lid := true) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a), 0, sin(a))
		var d1 := Vector3(cos(b), 0, sin(b))
		var up := at + Vector3.UP * h
		pane(at + d0 * r0, at + d1 * r0, up + d1 * r1, up + d0 * r1, at + Vector3.UP * h * 0.4, layer, grey(foot), grey(top), float(i) * r0 * TAU / sides / TILE)
		if lid and r1 > 0:
			pane(up + d0 * r1, up + d1 * r1, up, up, at, layer, grey(top), grey(top))


## Round tower: a splayed foot, a shaft, a corbelled head and either teeth or a tall cone.
func keep_tower(at: Vector3, r: float, h: float, layer: int, roof := -1, steep := 3.0) -> void:
	ring_wall(at - Vector3.UP * 8, r * 1.3, r, 8 + h * 0.2, 10, layer, 0.45, 0.8, false)
	ring_wall(at + Vector3.UP * h * 0.2, r, r, h * 0.8, 10, layer, 0.8, 1.0, false)
	ring_wall(at + Vector3.UP * h * 0.93, r, r * 1.3, h * 0.07, 10, layer, 0.5, 0.6, false)
	ring_wall(at + Vector3.UP * h, r * 1.3, r * 1.3, r * 0.6, 10, layer, 0.95, 1.08)
	if roof >= 0:
		ring_wall(at + Vector3.UP * (h + r * 0.6), r * 1.42, 0.0, r * steep, 10, roof, 0.85, 1.1)
		ring_wall(at + Vector3.UP * (h + r * (0.4 + steep)), r * 0.12, 0.0, r * 1.1, 4, IRON if roof == LOW_ROOF else HIGH_ROOF, 1.1, 1.3)
		return
	for k in 7:
		var d := Vector3(cos(TAU * k / 7), 0, sin(TAU * k / 7))
		block(at + d * r * 1.15 + Vector3.UP * (h + r * 0.6), Vector3(r * 0.5, r * 0.5, r * 0.5), -TAU * k / 7, layer, 1.0, 1.1)


# ---------------------------------------------------------------- the city

func city() -> MeshInstance3D:
	tris = 0
	begin()
	var r: float = v.radius
	slopes(r)
	rampart_ring(r, 32.0, 24, 1.0)
	rampart_ring(r * 0.57, 20.0, 18, 1.06)
	rampart_ring(r * 0.29, 15.0, 12, 1.15)
	gatehouse(r, 32.0)
	wards(r)
	landmarks(r)
	crown_palace()
	var many := 15
	for i in many:
		var a := TAU * i / many + rnd.randf_range(-0.14, 0.14)
		var t := rnd.randf_range(0.6, 0.9) if i % 3 else rnd.randf_range(0.4, 0.5)
		iron_spire(ground(cos(a) * r * t, sin(a) * r * t), rnd.randf_range(62, 104))
	for i in 17:
		var a := TAU * (i + 0.5) / 17 + rnd.randf_range(-0.1, 0.1)
		if absf(cos(a)) < 0.2 and sin(a) > 0:
			continue
		var t := rnd.randf_range(0.66, 0.92)
		stack(ground(cos(a) * r * t, sin(a) * r * t), rnd.randf_range(4.6, 6.2), rnd.randf_range(44, 66))
	print("city: %d triangles" % tris)
	var node := MeshInstance3D.new()
	st.index()
	node.mesh = st.commit()
	node.material_override = surfaces
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.name = "City"
	return node


func slopes(r: float) -> void:
	var sides := 56
	for j in 44:
		var t0 := j / 44.0 * 1.1
		var t1 := (j + 1) / 44.0 * 1.1
		for i in sides:
			var a := TAU * i / sides
			var b := TAU * (i + 1) / sides
			var foot0 := ground(cos(a) * r * t1, sin(a) * r * t1)
			var foot1 := ground(cos(b) * r * t1, sin(b) * r * t1)
			var top1 := ground(cos(b) * r * t0, sin(b) * r * t0)
			var top0 := ground(cos(a) * r * t0, sin(a) * r * t0)
			var steep := top0.y - foot0.y > r * 0.025
			var layer := GARDEN if t0 < 0.27 and not steep else RAMPART if steep else STREET
			pane(foot0, foot1, top1, top0, Vector3(v.at.x, LOW - 900, v.at.z), layer, grey(0.8), grey(0.95), float(i) * 0.37)


func wards(r: float) -> void:
	# Lower wards: tall crooked houses packed to the wall, dark roofs, a lantern here and there.
	var ring := r - 15.0
	while ring > r * 0.6:
		var count := int(TAU * ring / 15.5)
		for i in count:
			if rnd.randf() < 0.05:
				continue
			var a := TAU * (i + rnd.randf_range(-0.2, 0.2)) / count
			var turn := -a + (PI * 0.5 if rnd.randf() < 0.6 else 0.0) + rnd.randf_range(-0.3, 0.3)
			home(ground(cos(a) * ring, sin(a) * ring), Vector3(rnd.randf_range(11, 17), rnd.randf_range(10, 23), rnd.randf_range(10, 13)), turn,
				LOW_WALL, LOW_ROOF, rnd.randf_range(9, 15), 0.0, rnd.randf_range(0.75, 1.15), rnd.randf_range(1.0, 2.6))
		ring -= 15.0
	# Middle districts: long terraces in even rows under slate, with a chimney stack on each.
	ring = r * 0.57 - 16.0
	while ring > r * 0.32:
		var count := int(TAU * ring / 27.0)
		for i in count:
			var a := TAU * (i + 0.5 * (int(ring) % 2)) / count
			var at := ground(cos(a) * ring, sin(a) * ring)
			home(at, Vector3(22, 17, 13), -a + PI * 0.5, MID_WALL, MID_ROOF, 9.0, 5.0)
			block(at + Vector3(-sin(a), 0, cos(a)) * 6.0 + Vector3.UP * 20, Vector3(3, 9, 3), -a, RAMPART, 0.8, 0.9)
		ring -= 20.0
	# Upper districts: estates among trees.
	ring = r * 0.29 - 13.0
	while ring > r * 0.2:
		var count := int(TAU * ring / 30.0)
		for i in count:
			var a := TAU * (i + rnd.randf_range(-0.1, 0.1)) / count
			var at := ground(cos(a) * ring, sin(a) * ring)
			if i % 3 == 2:
				for k in 3:
					ring_wall(at + Vector3(rnd.randf_range(-9, 9), -1, rnd.randf_range(-6, 6)), 5.0, 1.5, rnd.randf_range(9, 14), 6, GARDEN, 0.7, 1.15)
				continue
			home(at, Vector3(20, 15, 13), -a + PI * 0.5, HIGH_WALL, HIGH_ROOF, 10.0, 6.0)
			keep_tower(at + Vector3(-sin(a), 0, cos(a)) * 11.0, 3.2, 24.0, HIGH_WALL, HIGH_ROOF)
		ring -= 19.0


## Big single buildings that break the rows: guild halls below, a temple dome above.
func landmarks(r: float) -> void:
	for l in [[1.0, 0.76, 0], [2.35, 0.74, 0], [1.95, 0.44, 1], [0.85, 0.45, 1], [2.7, 0.42, 1]]:
		var a: float = l[0]
		var at := ground(cos(a) * r * l[1], sin(a) * r * l[1])
		if l[2] == 0:
			home(at, Vector3(44, 26, 24), -a + PI * 0.5, LOW_WALL, LOW_ROOF, 24.0, 0.0, 1.1)
			keep_tower(at + Vector3(-sin(a), 0, cos(a)) * 25.0, 5.5, 52.0, RAMPART, LOW_ROOF, 4.0)
		else:
			home(at, Vector3(38, 26, 20), -a + PI * 0.5, MID_WALL, MID_ROOF, 17.0)
			keep_tower(at + Vector3(-sin(a), 0, cos(a)) * 22.0, 5.5, 46.0, MID_WALL, MID_ROOF, 4.6)


func rampart_ring(r: float, h: float, sides: int, tone: float) -> void:
	for i in sides:
		var a := TAU * i / sides + 0.06
		var b := TAU * (i + 1) / sides + 0.06
		var p := ground(cos(a) * r, sin(a) * r)
		var q := ground(cos(b) * r, sin(b) * r)
		var along := q - p
		var turn := -atan2(along.z, along.x)
		var middle := (p + q) * 0.5
		block(middle - Vector3.UP * 8, Vector3(along.length(), h + 8, 7), turn, RAMPART, 0.5 * tone, tone)
		# A shadowed gallery under the teeth.
		block(middle + Vector3.UP * (h - 3), Vector3(along.length(), 3, 9), turn, RAMPART, 0.62 * tone, 0.75 * tone)
		var teeth := int(along.length() / 8.0)
		for k in teeth:
			block(p + along * ((k + 0.5) / teeth) + Vector3.UP * h, Vector3(4.6, 4.2, 9), turn, RAMPART, tone, 1.1 * tone)
		# Buttresses.
		var out := Vector3(cos((a + b) * 0.5), 0, sin((a + b) * 0.5))
		for k in 2:
			block(p + along * (0.33 + 0.34 * k) + out * 4.5 - Vector3.UP * 8, Vector3(4.5, h * 0.78 + 8, 5), turn, RAMPART, 0.45 * tone, 0.95 * tone)
		keep_tower(p, h * 0.27, h * 1.38, RAMPART)


func gatehouse(r: float, h: float) -> void:
	var g := gate_turn()
	var p := ground(cos(g) * r, sin(g) * r)
	var out := Vector3(cos(g), 0, sin(g))
	var side := Vector3(-sin(g), 0, cos(g))
	var turn := PI * 0.5 - g
	for k in [-1, 1]:
		keep_tower(p + side * k * 23.0 + out * 6.0, 12.0, h * 1.75, RAMPART, LOW_ROOF, 2.4)
	block(p + out * 5.0 - Vector3.UP * 8, Vector3(34, h * 1.4 + 8, 14), turn, RAMPART, 0.6, 1.0)
	for k in 5:
		block(p + out * 5.0 + side * (k - 2) * 7.0 + Vector3.UP * h * 1.4, Vector3(4.4, 5, 14), turn, RAMPART, 1.0, 1.1)
	# The iron gate, shut, under a pointed arch.
	var mouth := p + out * 12.6
	block(mouth - Vector3.UP * 8, Vector3(19, h * 0.62 + 8, 1.2), turn, IRON, 0.8, 0.9)
	pane(mouth + side * -9.5 + Vector3.UP * h * 0.62, mouth + side * 9.5 + Vector3.UP * h * 0.62, mouth + Vector3.UP * h * 0.95, mouth + Vector3.UP * h * 0.95, p, IRON, grey(0.8), grey(0.7))
	for k in [-1, 1]:
		block(p + side * k * 23.0 + out * 18.6 + Vector3.UP * h * 0.75, Vector3(6, h * 0.6, 0.6), turn, HIGH_ROOF, 0.7, 0.95)


func iron_spire(at: Vector3, h: float) -> void:
	var y := -6.0
	var wide := h * 0.085
	ring_wall(at - Vector3.UP * 6, wide * 1.7, wide, h * 0.14 + 6, 4, IRON, 0.8, 1.0, false)
	y = h * 0.14
	for part in [0.3, 0.24, 0.42]:
		var tall: float = h * part
		var last: bool = part == 0.42
		ring_wall(at + Vector3.UP * y, wide, 0.0 if last else wide * 0.8, tall, 4, IRON, 0.9, 1.15, false)
		if not last:
			ring_wall(at + Vector3.UP * (y + tall - 2.5), wide * 1.35, wide * 1.35, 2.5, 4, IRON, 1.3, 1.4)
			for k in 4:
				var d := Vector3(cos(TAU * k / 4), 0, sin(TAU * k / 4))
				ring_wall(at + Vector3.UP * (y + tall) + d * wide * 1.1, wide * 0.26, 0.0, h * 0.14 * rnd.randf_range(0.7, 1.4), 3, IRON, 1.0, 1.1, false)
		y += tall
		wide *= 0.6


func stack(at: Vector3, r: float, h: float) -> void:
	home(at + Vector3(r * 2.4, 0, 0), Vector3(24, 13, 15), rnd.randf_range(-0.4, 0.4), BRICK, LOW_ROOF, 8.0, 0.0, 0.95)
	ring_wall(at - Vector3.UP * 6, r * 1.25, r * 0.72, h + 6, 8, BRICK, 1.0, 0.55, false)
	ring_wall(at + Vector3.UP * (h - 3), r, r, 3.6, 8, BRICK, 0.5, 0.35)
	tops.append([at + Vector3.UP * (h + 1.0), 1])


func crown_palace() -> void:
	var at := ground(0, 0)
	block(at - Vector3.UP * 8, Vector3(84, 15, 58), 0.0, RAMPART, 0.8, 1.15)
	at.y += 7.0
	home(at + Vector3(0, 0, 8), Vector3(68, 22, 26), 0.0, PALACE, HIGH_ROOF, 14.0, 7.0)
	home(at + Vector3(0, 0, -6), Vector3(40, 42, 24), 0.0, PALACE, HIGH_ROOF, 18.0, 8.0)
	home(at + Vector3(0, 0, 19), Vector3(15, 30, 22), PI * 0.5, PALACE, HIGH_ROOF, 14.0)
	for c in [[-37, 20, 6, 38], [37, 20, 6, 38], [-37, -14, 6, 46], [37, -14, 6, 46], [-21, 8, 4.4, 58], [21, 8, 4.4, 58], [-10, 20, 3.2, 46], [10, 20, 3.2, 46]]:
		keep_tower(at + Vector3(c[0], 0, c[1]), c[2], c[3], PALACE, HIGH_ROOF, 3.6)
	keep_tower(at + Vector3(0, 0, -8), 9.0, 84.0, PALACE, HIGH_ROOF, 3.8)


# ---------------------------------------------------------------- air

func smoke(port: Node) -> void:
	var per := 60
	var multi := balls(tops.size() * per)
	var k := 0
	for top in tops:
		var size := rnd.randf_range(0.8, 1.25)
		for i in per:
			multi.set_instance_transform(k, Transform3D(Basis(), top[0]))
			multi.set_instance_custom_data(k, Color((i + rnd.randf()) / per, rnd.randf(), rnd.randf(), size * rnd.randf_range(0.85, 1.15)))
			k += 1
	var m := ShaderMaterial.new()
	m.shader = shader("smoke")
	m.set_shader_parameter("wind", WIND)
	add_multi(port, multi, m, "Smoke", AABB(v.at + Vector3(-500, -100, -500), Vector3(2000, 900, 1000)))
	# The smog that lies in the streets.
	var puffs := []
	var base: Vector3 = v.at + Vector3.UP * LOW
	for i in 150:
		var a := rnd.randf() * TAU
		var t := lerpf(0.62, 1.16, rnd.randf())
		var p := base + Vector3(cos(a) * v.radius * t, climb(t) + rnd.randf_range(2, 26), sin(a) * v.radius * t)
		var wide: float = v.radius * rnd.randf_range(0.14, 0.28)
		puffs.append([p, Vector3(wide, wide * 0.24, wide), Color(0.31, 0.27, 0.26, 0.17)])
	puff = shader("puff")
	cloud(port, puffs, 1.0)


func balls(count: int) -> MultiMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 16
	ball.rings = 9
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = ball
	multi.instance_count = count
	return multi


func add_multi(port: Node, multi: MultiMesh, m: Material, title: String, box: AABB) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = box
	node.name = title
	port.add_child(node)


func clouds(port: Node) -> void:
	var list := []
	for c in [[-3300, 1050, 1.25], [-1500, 1750, 0.8], [-5100, 1500, 0.9], [2900, 1500, 1.0], [600, 2200, 0.7], [-2500, 560, 0.55], [4300, 700, 0.6], [-4400, 480, 0.6]]:
		for k in 15:
			var u := rnd.randf_range(-1, 1)
			var s: float = c[2] * rnd.randf_range(130, 260) * (1.25 - 0.75 * absf(u))
			list.append([Vector3(c[0] + u * 620 * c[2], c[1] + s * rnd.randf_range(0.1, 0.75), -5600 + rnd.randf_range(-150, 150)), s, c[1] / 4000.0])
	var multi := balls(list.size())
	for i in list.size():
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.3, 0.85, 1.0) * list[i][1]), list[i][0]))
		multi.set_instance_color(i, Color(list[i][2], 0, 0))
	var m := ShaderMaterial.new()
	m.shader = shader("sky_cloud")
	add_multi(port, multi, m, "Clouds", AABB(Vector3(-7000, 0, -6500), Vector3(14000, 4000, 2000)))
