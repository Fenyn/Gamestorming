extends SceneTree
## Rough versions of the view of the Capital from the Hollow's ridge. Study pictures only; nothing in the game loads this.
##   Godot --path . --position -4000,-4000 -s tools/art/vista/blockout.gd -- <folder> [A|B|C ...]
## The set looks down -Z, which is east on the map, so +X is south. 1 unit = 1 metre. Land is laid out from
## design/world/overworld_plan.md: the ridge at Hollow tile (28, 11), the Meadows, the Old Road, then the shut road to the wall.

const HERE := "res://tools/art/vista/"
const SCENERY := "res://assets/models/scenery/"
enum { LEAF, NEEDLE, BARK, STONE, GRASS, BLUE, FLAME, MOSS, WOOD }

const RIDGE := Vector2(28, 11)
## Map tiles, in the Hollow's frame.
const ROAD := [Vector2(21, 9), Vector2(29, 10.2), Vector2(35, 13), Vector2(52, 14), Vector2(60, 8), Vector2(78, 8), Vector2(92, 9), Vector2(119, 13), Vector2(150, 14), Vector2(191, 16), Vector2(215, 22), Vector2(240, 42)]
const STREAM := [Vector2(74, -60), Vector2(74, -20), Vector2(75, 8), Vector2(71, 24), Vector2(73, 44), Vector2(78, 90)]
## The walked maps are shrunk, as in any game of this kind, so the view stretches them to a believable distance.
const STRETCH := 2.4
const POND := Vector2(93, 31)
const LOW := -34.0

const VERSIONS := {
	"A": {at = Vector3(150, 0, -980), radius = 270.0, hill = 165.0, eye = Vector3(1.6, 2.9, 9.6), look = Vector3(62, 26, -980), fov = 36.0,
		boys = [Vector3(-1.9, 0, -0.2), Vector3(-0.6, 0, 0.1)], smog = 0.66, clear = 0.72, drift = Vector3(0.75, 0, -1.1), plume = 230.0, dark = 1.0},
	"B": {at = Vector3(120, 0, -2100), radius = 480.0, hill = 95.0, eye = Vector3(1.0, 9.5, 30.0), look = Vector3(60, -130, -2100), fov = 42.0,
		boys = [Vector3(-0.9, 0, 0.0), Vector3(0.6, 0, 0.3)], smog = 0.8, clear = 0.75, drift = Vector3(1.0, 0, 0.0), plume = 620.0, dark = 1.35},
	"C": {at = Vector3(60, 0, -1000), radius = 300.0, hill = 285.0, eye = Vector3(-1.4, 1.45, 7.2), look = Vector3(-15, 128, -1000), fov = 38.0,
		boys = [Vector3(0.75, 0, 0.2), Vector3(1.95, 0, -0.1)], smog = 0.58, clear = 0.55, drift = Vector3(-1.0, 0, -0.45), plume = 210.0, dark = 1.0},
}

var st: SurfaceTool
var rnd := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var palette: Image
var solid: Shader
var puff: Shader
var tris := 0
var v: Dictionary
var mode := ""
var tops: Array = []
var ports := []
var frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	palette = Image.load_from_file(ProjectSettings.globalize_path("res://tools/art/scenery/palette_summer.png"))
	solid = shader("solid")
	puff = shader("puff")
	noise.seed = 5
	noise.frequency = 0.01
	for name in (args.slice(1) if args.size() > 1 else VERSIONS.keys()):
		mode = name
		v = VERSIONS[name]
		rnd.seed = 11
		noise.frequency = 0.01
		tops = []
		var port := SubViewport.new()
		port.size = Vector2i(1600, 900)
		port.own_world_3d = true
		port.msaa_3d = Viewport.MSAA_4X
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(port)
		stage(port)
		port.add_child(land())
		port.add_child(city())
		if mode == "C":
			port.add_child(mountain())
		port.add_child(peaks())
		woods(port)
		ridge(port)
		smoke(port)
		ports.append([port, "%s/vista_%s.png" % [args[0], name]])


func shader(name: String) -> Shader:
	var s := Shader.new()
	s.code = FileAccess.get_file_as_string(HERE + name + ".gdshader")
	return s


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 14:
		return false
	for p in ports:
		p[0].get_texture().get_image().save_png(p[1])
	return true


func pal(row: int, step: int) -> Color:
	return palette.get_pixel(clampi(step, 0, 7), row)


func spot(tile: Vector2) -> Vector2:
	return Vector2(tile.y - RIDGE.y, -(tile.x - RIDGE.x)) * STRETCH


# ---------------------------------------------------------------- stage

func stage(port: SubViewport) -> void:
	port.add_child(load("res://scenes/looks/meadow_day.tscn").instantiate())
	for node in port.find_children("*", "CanvasLayer", true, false):
		node.queue_free()
	for world in port.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = world.environment.duplicate(true)
		e.fog_enabled = false
		e.ssao_enabled = false
		var sky: ProceduralSkyMaterial = e.sky.sky_material
		sky.sky_curve = 0.12
		sky.sky_horizon_color = Color(0.74, 0.85, 0.93)
		sky.ground_horizon_color = Color(0.74, 0.85, 0.93)
		sky.sky_top_color = Color(0.2, 0.44, 0.8)
		world.environment = e
	for light in port.find_children("*", "DirectionalLight3D", true, false):
		light.rotation_degrees = Vector3(-42, -38 if mode != "C" else -30, 0)
		light.directional_shadow_max_distance = 90.0
	var camera := Camera3D.new()
	camera.fov = v.fov
	camera.far = 9000.0
	camera.near = 0.3
	camera.attributes = CameraAttributesPractical.new()
	port.add_child(camera)
	camera.look_at_from_position(v.eye, v.look)
	camera.make_current()


func material(smog := true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = solid
	var at: Vector3 = v.at + Vector3.UP * LOW
	m.set_shader_parameter("city", at)
	m.set_shader_parameter("smog_radius", v.radius * 1.7)
	m.set_shader_parameter("smog_top", v.hill * v.clear)
	m.set_shader_parameter("smog", v.smog if smog else 0.0)
	m.set_shader_parameter("haze_range", 5600.0 if mode == "B" else 4600.0)
	return m


# ---------------------------------------------------------------- faces

func begin() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func commit(smog := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = material(smog)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, colour: Color) -> void:
	tris += 1
	for p in [a, b, c]:
		st.set_normal(n)
		st.set_color(colour.srgb_to_linear())
		st.add_vertex(p)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, middle: Vector3, colour: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot((a + c) * 0.5 - middle) < 0:
		n = -n
	tri(a, b, c, n, colour)
	tri(a, c, d, n, colour)


func box(at: Vector3, size: Vector3, turn: float, colour: Color, top := Color(-1, 0, 0)) -> void:
	var b := Basis(Vector3.UP, turn)
	var p := []
	for y in 2:
		for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			p.append(at + b * Vector3(c[0] * size.x * 0.5, y * size.y, c[1] * size.z * 0.5))
	var m := at + Vector3.UP * size.y * 0.5
	for i in 4:
		var j := (i + 1) % 4
		quad(p[i], p[j], p[j + 4], p[i + 4], m, colour)
	quad(p[4], p[5], p[6], p[7], m, colour if top.r < 0 else top)


func house(at: Vector3, size: Vector3, turn: float, wall: Color, roof: Color, rise: float) -> void:
	at.y -= 3.0
	size.y += 3.0
	var b := Basis(Vector3.UP, turn)
	var p := []
	for y in 2:
		for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			p.append(at + b * Vector3(c[0] * size.x * 0.5, y * size.y, c[1] * size.z * 0.5))
	var m := at + Vector3.UP * size.y * 0.5
	for i in 4:
		quad(p[i], p[(i + 1) % 4], p[(i + 1) % 4 + 4], p[i + 4], m, wall)
	var r0: Vector3 = at + b * Vector3(-size.x * 0.52, size.y + rise, 0)
	var r1: Vector3 = at + b * Vector3(size.x * 0.52, size.y + rise, 0)
	quad(p[4], p[5], r1, r0, m, roof)
	quad(p[7], p[6], r1, r0, m, roof)
	quad(p[4], p[7], r0, r0, m, wall)
	quad(p[5], p[6], r1, r1, m, wall)


## A many-sided column from one radius to another; radius 0 on top is a cone.
func drum(at: Vector3, r0: float, r1: float, h: float, sides: int, colour: Color, lid := true) -> void:
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a), 0, sin(a))
		var d1 := Vector3(cos(b), 0, sin(b))
		var top := at + Vector3.UP * h
		quad(at + d0 * r0, at + d1 * r0, top + d1 * r1, top + d0 * r1, at + Vector3.UP * h * 0.5, colour)
		if lid and r1 > 0:
			tri(top, top + d0 * r1, top + d1 * r1, Vector3.UP, colour)


func tower(at: Vector3, r: float, h: float, colour: Color, roof := Color(-1, 0, 0)) -> void:
	drum(at - Vector3.UP * 6, r * 1.08, r, h + 6, 8, colour)
	drum(at + Vector3.UP * h, r * 1.25, r * 1.25, r * 0.55, 8, colour)
	if roof.r >= 0:
		drum(at + Vector3.UP * (h + r * 0.55), r * 1.35, 0.0, r * 3.0, 8, roof)


## Iron spire: a square shaft, a broken stack of narrower ones and thorns on the corners.
func spire(at: Vector3, r: float, h: float) -> void:
	var iron := pal(NEEDLE, 0).lerp(pal(BARK, 0), 0.7)
	var y := -6.0
	var wide := r
	for part in [0.42, 0.28, 0.3]:
		var tall: float = h * part + (6.0 if y < 0 else 0.0)
		var last: bool = part == 0.3
		drum(at + Vector3.UP * y, wide, 0.0 if last else wide * 0.72, tall, 4, iron)
		if not last:
			for k in 4:
				var d := Vector3(cos(TAU * k / 4), 0, sin(TAU * k / 4))
				drum(at + Vector3.UP * (y + tall - 1) + d * wide * 0.75, wide * 0.24, 0.0, h * 0.13 * rnd.randf_range(0.7, 1.3), 4, iron)
		y += tall
		wide *= 0.52
	tops.append([at + Vector3.UP * h, 0])


func chimney(at: Vector3, r: float, h: float) -> void:
	drum(at - Vector3.UP * 4, r, r * 0.68, h + 4, 7, pal(BARK, 1).lerp(pal(FLAME, 0), 0.25))
	drum(at + Vector3.UP * h, r * 0.85, r * 0.85, r * 0.5, 7, pal(BARK, 0))
	tops.append([at + Vector3.UP * (h + r * 0.4), 1])


# ---------------------------------------------------------------- the city

## Height of the city's own ground over the plain, by distance from the middle (0 to 1).
func climb(t: float) -> float:
	var smooth: float = pow(clampf(1.0 - maxf(t, 0.17), 0.0, 1.0), 1.25 if mode != "B" else 1.7) * v.hill
	var tier: float = v.hill / (7.0 if mode != "B" else 4.0)
	var s := smooth / tier
	return (floorf(s) + smoothstep(0.55, 1.0, s - floorf(s))) * tier


func ground(x: float, z: float) -> Vector3:
	return Vector3(v.at.x + x, LOW + climb(Vector2(x, z).length() / v.radius), v.at.z + z)


func city() -> MeshInstance3D:
	tris = 0
	begin()
	var r: float = v.radius
	hill(r)
	var stone := pal(STONE, 5).lerp(pal(FLAME, 7), 0.12)
	wall(r, 30.0 if mode != "C" else 40.0, 26, stone)
	wall(r * 0.56, 17.0, 16, stone)
	wall(r * 0.27, 13.0, 10, stone.lightened(0.15))
	# Houses in rings. The wards change by how far up they stand.
	var ring := r - 13.0
	while ring > r * 0.12:
		var t := ring / r
		var gap := 11.5 if t > 0.56 else 15.0 if t > 0.27 else 25.0
		var count := int(TAU * ring / gap)
		for i in count:
			var a := TAU * i / count + rnd.randf_range(-0.2, 0.2) * gap / ring
			if absf(t - 0.56) < 0.03 or absf(t - 0.27) < 0.035 or rnd.randf() < 0.07 or (mode == "C" and sin(a) < -0.25):
				continue
			var p := ground(cos(a) * ring, sin(a) * ring)
			var turn := -a + PI * 0.5
			if t > 0.56:
				var soot := rnd.randi_range(0, 2)
				house(p, Vector3(rnd.randf_range(8, 13), rnd.randf_range(7, 17), rnd.randf_range(7, 10)), turn + rnd.randf_range(-0.5, 0.5),
					pal(BARK, 1 + soot), pal(WOOD if rnd.randf() < 0.4 else NEEDLE, soot).lerp(pal(BARK, soot), 0.55), rnd.randf_range(5, 9))
			elif t > 0.27:
				house(p, Vector3(12, rnd.randf_range(11, 15), 10), turn, pal(STONE, 4 + rnd.randi_range(0, 1)), pal(BLUE, 0).lerp(pal(STONE, 2), 0.5), 6.5)
			elif rnd.randf() < 0.62:
				house(p, Vector3(17, 13, 12), turn, pal(FLAME, 7).lerp(pal(STONE, 7), 0.55), pal(FLAME, 5 if rnd.randf() < 0.35 else 6).lerp(pal(WOOD, 5), 0.45), 7.5)
			else:
				drum(p, 5.5, 2.0, 9.0, 6, pal(LEAF, 5))
		ring -= 14.0 if t > 0.56 else 18.0 if t > 0.27 else 22.0
	palace(r)
	# Foundry spires and chimneys stand in the low and middle wards.
	var many := 13 if mode == "A" else 26 if mode == "B" else 12
	for i in many:
		var a := around(i, many)
		var t := rnd.randf_range(0.5, 0.88)
		var p := ground(cos(a) * r * t, sin(a) * r * t)
		var tall: float = {A = 62.0, B = 88.0, C = 66.0}[mode] * rnd.randf_range(0.75, 1.35)
		spire(p, tall * 0.1, tall)
	for i in many + 4:
		var a := around(i + 0.5, many + 4)
		var t := rnd.randf_range(0.6, 0.92)
		# Smoke may not cross the palace.
		if mode == "C" and cos(a) > -0.12 and (i % 4 != 0 or cos(a) < 0.4) or mode == "A" and absf(cos(a)) < 0.3 and sin(a) > 0:
			continue
		chimney(ground(cos(a) * r * t, sin(a) * r * t), 4.2 if mode != "B" else 6.0, rnd.randf_range(34, 54) * (1.0 if mode != "B" else 1.3))
	print("%s city: %d triangles" % [mode, tris])
	return commit()


## Even turns round the city; against the mountain only the open side counts.
func around(i: float, many: int) -> float:
	return (PI * (0.02 + 0.96 * i / many) if mode == "C" else TAU * i / many) + rnd.randf_range(-0.1, 0.1)


func hill(r: float) -> void:
	var sides := 48
	var rows := 40
	for j in rows:
		var t0 := float(j) / rows * 1.12
		var t1 := float(j + 1) / rows * 1.12
		var colour := pal(BARK, 2) if t0 > 0.56 else pal(STONE, 3) if t0 > 0.27 else pal(GRASS, 5)
		if t0 >= 1.0:
			colour = pal(MOSS, 3)
		for i in sides:
			var a := TAU * i / sides
			var b := TAU * (i + 1) / sides
			var p0 := ground(cos(a) * r * t0, sin(a) * r * t0)
			var p1 := ground(cos(b) * r * t0, sin(b) * r * t0)
			var p2 := ground(cos(b) * r * t1, sin(b) * r * t1)
			var p3 := ground(cos(a) * r * t1, sin(a) * r * t1)
			var middle := Vector3(v.at.x, LOW - 900.0, v.at.z)
			quad(p3, p2, p1, p0, middle, colour)


func wall(r: float, h: float, sides: int, colour: Color) -> void:
	for i in sides:
		var a := TAU * i / sides + 0.06
		var b := TAU * (i + 1) / sides + 0.06
		if mode == "C" and sin(a) < -0.3 and sin(b) < -0.3:
			continue
		var p := ground(cos(a) * r, sin(a) * r)
		var q := ground(cos(b) * r, sin(b) * r)
		var along := q - p
		var turn := -atan2(along.z, along.x)
		box((p + q) * 0.5 - Vector3.UP * 8, Vector3(along.length(), h + 8, 7), turn, colour)
		var teeth := int(along.length() / 9.0)
		for k in teeth:
			box(p + along * ((k + 0.5) / teeth) + Vector3.UP * h, Vector3(5, 3.4, 7.4), turn, colour)
		tower(p, h * 0.27, h * 1.32, colour)
	# The gate faces the road.
	if r == v.radius:
		var g := gate_turn()
		var p := ground(cos(g) * r, sin(g) * r)
		for side in [-1, 1]:
			tower(p + Vector3(-sin(g), 0, cos(g)) * side * h * 0.5, h * 0.34, h * 1.6, colour)
		box(p + Vector3(cos(g), 0, sin(g)) * 3.0 - Vector3.UP * 6, Vector3(h * 0.62, h * 0.9 + 6, 8), PI * 0.5 - g, pal(BARK, 0))


func gate_turn() -> float:
	return PI * 0.5 + (0.32 if mode != "C" else 0.12)


func palace(r: float) -> void:
	var white := pal(STONE, 7).lerp(pal(FLAME, 7), 0.35)
	var gold := pal(FLAME, 6).lerp(pal(WOOD, 6), 0.3)
	var at := ground(0, 0)
	var s: float = {A = 1.0, B = 1.35, C = 1.25}[mode]
	box(at - Vector3.UP * 6, Vector3(56, 24, 40) * s, 0.0, white)
	house(at + Vector3.UP * 17 * s, Vector3(46, 13, 26) * s, 0.0, white, gold, 12 * s)
	for c in [[-28, 20, 5.5, 44], [28, 20, 5.5, 44], [-28, -20, 5.5, 50], [28, -20, 5.5, 50], [-11, 10, 5, 62], [12, 8, 5, 58], [0, -6, 8, 82]]:
		tower(at + Vector3(c[0], 0, c[1]) * s, c[2] * s, c[3] * s, white, gold)


# ---------------------------------------------------------------- land

func plain(x: float, z: float) -> float:
	var d := -z
	var low := LOW + noise.get_noise_2d(x * 0.45, z * 0.45) * minf(9.0, maxf(0.0, d - 60.0) * 0.05)
	var near := Vector2(x - v.at.x, z - v.at.z).length()
	low = lerpf(LOW - 0.6, low, smoothstep(v.radius * 1.05, v.radius * 1.6, near))
	# The ridge: level turf, a lip that wanders, then a long slope to the plain.
	var lip := 3.4 + noise.get_noise_2d(x * 3.0, 40.0) * 3.0
	return lerpf(noise.get_noise_2d(x * 2.0, z * 2.0) * 0.12, low, smoothstep(lip, lip + 78.0, d + absf(x) * 0.12)) if d < 110.0 else low


func land() -> MeshInstance3D:
	begin()
	var rows := []
	var z := 34.0
	while z > -7600.0:
		rows.append(z)
		z -= 1.2 if z > -10 else maxf(1.6, -z * 0.045)
	var columns := 110
	var points := []
	for zz in rows:
		var line := []
		for i in columns + 1:
			var x := (float(i) / columns * 2.0 - 1.0) * (46.0 + maxf(0.0, -zz) * 1.25)
			line.append(Vector3(x, plain(x, zz), zz))
		points.append(line)
	for j in rows.size() - 1:
		for i in columns:
			var a: Vector3 = points[j][i]
			var b: Vector3 = points[j][i + 1]
			var c: Vector3 = points[j + 1][i + 1]
			var e: Vector3 = points[j + 1][i]
			quad(a, b, c, e, (a + c) * 0.5 - Vector3.UP * 50, pal(GRASS, 5))
	var node := commit()
	var m: ShaderMaterial = node.material_override
	m.set_shader_parameter("land", true)
	var road := PackedVector2Array(ROAD.map(spot))
	var g := gate_turn()
	var gate := Vector2(v.at.x + cos(g) * v.radius, v.at.z + sin(g) * v.radius)
	var last := road[road.size() - 1]
	for k in 5:
		var f := (k + 1) / 5.0
		road.append(last.lerp(gate, f) + Vector2(sin(f * TAU) * 24.0, 0))
	m.set_shader_parameter("road", road)
	m.set_shader_parameter("stream", PackedVector2Array(STREAM.map(spot)))
	m.set_shader_parameter("pond", spot(POND))
	for row in 8:
		m.set_shader_parameter("greens", PackedColorArray(range(8).map(func(i): return pal(GRASS, i))))
	m.set_shader_parameter("earth", pal(WOOD, 5))
	m.set_shader_parameter("water", pal(BLUE, 2))
	return node


## Blue hills a long way behind, so the city stands on something.
func peaks() -> MeshInstance3D:
	begin()
	for i in 34:
		var a := lerpf(-1.15, 1.15, i / 33.0) + rnd.randf_range(-0.03, 0.03)
		var far := rnd.randf_range(4600, 5800)
		var h := rnd.randf_range(150, 420) * (0.55 + 0.45 * absf(a))
		var wide := h * rnd.randf_range(2.2, 3.2)
		drum(Vector3(sin(a) * far, LOW - 30, -cos(a) * far), wide, wide * 0.12, h, 7, pal(NEEDLE, 3))
	return commit(false)


## The spur version C is built against: broken grey faces behind the city and an arm on each side.
func mountain() -> MeshInstance3D:
	begin()
	var top := func(x: float, z: float) -> float:
		var back := smoothstep(20.0, -330.0, z)
		var crest := 560.0 - absf(x + 60.0) * 0.52 + noise.get_noise_2d(x * 0.9, z * 0.9) * 170.0
		var arms: float = smoothstep(v.radius * 0.95, v.radius * 1.5, absf(x)) * smoothstep(260.0, -80.0, z) * 190.0
		return LOW - 20.0 + maxf(0.0, crest * back) + arms * (0.75 + noise.get_noise_2d(x, z * 1.4))
	var cell := 46.0
	for j in 26:
		for i in 46:
			var p := []
			for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var x: float = (i + c[0] - 23) * cell
				var z: float = 330.0 - (j + c[1]) * cell
				var wob := noise.get_noise_2d(x * 7.0, z * 7.0) * 26.0
				p.append(Vector3(v.at.x + x + wob, top.call(x, z), v.at.z + z - wob))
			for t in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = p[t[0]]
				var b: Vector3 = p[t[1]]
				var c: Vector3 = p[t[2]]
				var n := (b - a).cross(c - a).normalized()
				if n.y < 0:
					n = -n
				var high := (a.y + b.y + c.y) / 3.0
				tri(a, b, c, n, pal(MOSS, 3) if high < 60 and n.y > 0.5 else pal(STONE, 3 if n.y < 0.62 else 4))
	return commit()


# ---------------------------------------------------------------- trees, ridge, smoke

func woods(port: Node) -> void:
	var near := {}
	begin()
	noise.frequency = 0.006
	var road := ROAD.map(spot)
	var made := 0
	for i in 26000:
		var d := pow(rnd.randf(), 1.7) * 2300.0 + 42.0
		var x := rnd.randf_range(-1, 1) * d * 0.85
		var p := Vector2(x, -d)
		if noise.get_noise_2d(p.x, p.y) < 0.12 + (0.18 if d < 260 else 0.0) or Vector2(p.x - v.at.x, p.y - v.at.z).length() < v.radius * 1.45:
			continue
		var clear := 1e9
		for k in road.size() - 1:
			clear = minf(clear, p.distance_to(Geometry2D.get_closest_point_to_segment(p, road[k], road[k + 1])))
		if clear < 12.0 or p.distance_to(spot(POND)) < 34.0:
			continue
		noise.frequency = 0.01
		var foot := Vector3(p.x, plain(p.x, p.y), p.y)
		noise.frequency = 0.006
		if d < 230:
			var kind: String = ["tree_round_a", "tree_round_b", "conifer_a", "conifer_b"][rnd.randi() % 4]
			near.get_or_add(kind, []).append(Transform3D(Basis(Vector3.UP, rnd.randf() * TAU).scaled(Vector3.ONE * rnd.randf_range(1.2, 1.7)), foot))
		else:
			var s := rnd.randf_range(0.7, 1.1) * (1.0 + d / 2200.0)
			if rnd.randf() < 0.45:
				drum(foot, 3.0 * s, 0.0, 10.0 * s, 5, pal(NEEDLE, 2))
			else:
				drum(foot + Vector3.UP * 1.5 * s, 3.4 * s, 4.0 * s, 3.0 * s, 6, pal(LEAF, 1))
				drum(foot + Vector3.UP * 4.5 * s, 4.0 * s, 1.4 * s, 3.4 * s, 6, pal(LEAF, 3))
		made += 1
	port.add_child(commit())
	noise.frequency = 0.01
	var cross := spot(Vector2(75, 8))
	begin()
	box(Vector3(cross.x, plain(cross.x, cross.y) + 0.4, cross.y), Vector3(8, 1.0, 15), 0.0, pal(WOOD, 3))
	port.add_child(commit())
	for kind in near:
		scatter(port, kind, near[kind], GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	print("%s trees: %d" % [mode, made])


func scatter(port: Node, kind: String, places: Array, shadow: int) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = load(SCENERY + kind + ".res")
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = load(SCENERY + "scenery_summer.tres")
	node.cast_shadow = shadow
	port.add_child(node)


func ridge(port: Node) -> void:
	var places := {}
	for i in 700 if mode != "B" else 1500:
		var p := Vector2(rnd.randf_range(-24, 24), rnd.randf_range(-6, 26 if mode == "B" else 12))
		var by_boys := false
		for b in v.boys:
			by_boys = by_boys or p.distance_to(Vector2(b.x, b.z)) < 0.55
		if by_boys or p.distance_to(Vector2(v.eye.x, v.eye.z)) < 3.6:
			continue
		var kind: String = ["grass_low_a", "grass_low_b", "grass_tall_a", "grass_tall_b", "flowers_red", "flowers_mixed", "fireweed"][mini(rnd.randi() % 11, 6) if rnd.randf() < 0.5 else rnd.randi() % 4]
		places.get_or_add(kind, []).append(Transform3D(Basis(Vector3.UP, rnd.randf() * TAU), Vector3(p.x, plain(p.x, p.y), p.y)))
	places["boulder_a"] = [Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3.ONE * 1.3), Vector3(-4.6, 0, -1.2)), Transform3D(Basis(), Vector3(4.9, 0, -1.7))]
	for kind in places:
		scatter(port, kind, places[kind], GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	for i in 2:
		var sprite := Sprite3D.new()
		var image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/heroes/%s/stand_back_1.png" % ["player_v3", "friend_v3"][i]))
		var used := image.get_used_rect()
		image = image.get_region(used)
		sprite.texture = ImageTexture.create_from_image(image)
		sprite.pixel_size = 0.02
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = true
		sprite.position = v.boys[i] + Vector3.UP * (image.get_height() * 0.01 - 0.03)
		port.add_child(sprite)


func smoke(port: Node) -> void:
	var puffs := []
	var base: Vector3 = v.at + Vector3.UP * LOW
	var drift: Vector3 = v.drift
	for top in tops:
		if top[1] == 0:
			continue
		var tall: float = v.plume * rnd.randf_range(0.7, 1.2)
		for k in 46:
			var t := pow(k / 45.0, 1.7)
			var at: Vector3 = top[0] + Vector3.UP * tall * (1.0 - pow(1.0 - t, 1.6)) + drift * tall * 1.15 * t * t
			at += Vector3(rnd.randf_range(-1, 1), rnd.randf_range(-1, 1), rnd.randf_range(-1, 1)) * tall * 0.05 * t
			var wide: float = lerpf(5.5, tall * 0.21, pow(t, 0.8)) * (1.0 if mode != "B" else 1.15)
			var grey := lerpf(0.07, 0.36, t)
			puffs.append([at, Vector3.ONE * wide, Color(grey, grey * 0.97, grey, lerpf(0.75, 0.07, sqrt(t)) * minf(1.0, v.dark))])
	# The haze: low flat puffs that lie in the streets and lap over the wall, and stop well short of the meadows.
	for i in 230:
		var a := rnd.randf() * TAU
		var t := sqrt(rnd.randf()) * 1.12
		var p := base + Vector3(cos(a) * v.radius * t, 0, sin(a) * v.radius * t)
		p.y = LOW + climb(t) + rnd.randf_range(4, 40)
		if p.y > LOW + v.hill * v.clear:
			continue
		var wide: float = v.radius * rnd.randf_range(0.13, 0.26)
		puffs.append([p, Vector3(wide, wide * 0.32, wide), Color(0.27, 0.25, 0.25, 0.24 if mode == "B" else 0.3)])
	if mode == "B":
		# The pall: the smoke of the whole city, flattened and dragged across the sky.
		for i in 170:
			var t := pow(rnd.randf(), 0.8)
			var p := base + Vector3(lerpf(-520, 2300, t), rnd.randf_range(560, 760) + t * 130, rnd.randf_range(-420, 420))
			var wide := rnd.randf_range(190, 330)
			puffs.append([p, Vector3(wide * 1.7, wide * 0.42, wide), Color(0.3, 0.29, 0.31, lerpf(0.42, 0.1, t))])
	else:
		for i in 80:
			var t := rnd.randf()
			var p: Vector3 = base + drift * v.plume * lerpf(0.2, 3.4, t) + Vector3(rnd.randf_range(-160, 160), v.plume * rnd.randf_range(0.95, 1.3) + v.hill * 0.35, rnd.randf_range(-160, 160))
			var wide := rnd.randf_range(80, 150)
			puffs.append([p, Vector3(wide * 1.6, wide * 0.4, wide), Color(0.33, 0.31, 0.32, lerpf(0.34, 0.05, t))])
	cloud(port, puffs, 1.0)
	# Fair weather clouds, away from the city.
	var white := []
	for c in [[-0.62, 0.21], [-0.36, 0.29], [0.02, 0.36], [0.72, 0.31], [-0.95, 0.33]]:
		var middle := Vector3(c[0] * 5200, c[1] * 5200, -5200)
		for k in 16:
			var s := rnd.randf_range(110, 250)
			puffs = white
			white.append([middle + Vector3(rnd.randf_range(-480, 480), rnd.randf_range(-20, 60), rnd.randf_range(-80, 80)), Vector3(s * 1.5, s * 0.6, s), Color(0.97, 0.98, 1.0, 0.55)])
	cloud(port, white, 2.2)


func cloud(port: Node, puffs: Array, lift: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 8
	var eye: Vector3 = v.eye
	puffs.sort_custom(func(a, b): return a[0].distance_squared_to(eye) > b[0].distance_squared_to(eye))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = ball
	multi.instance_count = puffs.size()
	for i in puffs.size():
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(puffs[i][1]), puffs[i][0]))
		multi.set_instance_color(i, puffs[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = puff
	m.set_shader_parameter("lift", lift)
	node.material_override = m
	port.add_child(node)
