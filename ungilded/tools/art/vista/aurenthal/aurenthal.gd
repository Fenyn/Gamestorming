extends SceneTree
## The first sight of Aurenthal. Study pictures only; nothing in the game loads this.
##   python tools/art/vista/aurenthal/draw_tiles.py
##   Godot --path . --position -4000,-4000 -s tools/art/vista/aurenthal/aurenthal.gd -- <folder> <width> <shot> [<shot> ...]
## The set looks down -Z, which is east on the map, so +X is south and the morning sun stands behind the city's right side.

## Where the game finds the finished view.
const GAME := "res://assets/world/vista/aurenthal.scn"
const HERE := "res://tools/art/vista/aurenthal/"
const SCENERY := "res://assets/models/scenery/"
const Faces := preload("res://tools/art/vista/aurenthal/faces.gd")
const City := preload("res://tools/art/vista/aurenthal/city.gd")
const HillCity := preload("res://tools/art/vista/aurenthal/hill_city.gd")
const Land := preload("res://tools/art/vista/aurenthal/land.gd")
const Shots := preload("res://tools/art/vista/aurenthal/shots.gd")

var city: RefCounted
var tiles: Texture2DArray
var palette: Image
var ports := []
var frame := 0
var folder := ""
var clip := 0
var for_game := false
var keep := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	var wide := int(args[1])
	palette = Image.load_from_file(ProjectSettings.globalize_path("res://tools/art/scenery/palette_summer.png"))
	tiles = strip()
	var t := Time.get_ticks_msec()
	for name in args.slice(2):
		if name.begins_with("clip"):
			clip = int(LENGTH * 24)
			continue
		if name.begins_with("save"):
			keep = true
			continue
		if name == "ship":
			for_game = true
			continue
		var port := SubViewport.new()
		port.size = Vector2i(wide, wide * 9 / 16)
		port.own_world_3d = true
		port.msaa_3d = Viewport.MSAA_4X
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(port)
		city = City.new() if name == "edge" else HillCity.new(name.ends_with("bare"))
		var set_node := build(Shots.ALL[name])
		if keep:
			save(set_node, name)
		port.add_child(set_node)
		look(port, Shots.ALL[name])
		if for_game:
			ship(port, set_node, Shots.ALL[name])
		ports.append([port, name])
	print("all built in %d ms" % (Time.get_ticks_msec() - t))


func _process(_delta: float) -> bool:
	frame += 1
	if for_game:
		return true
	if frame < 12:
		return false
	if clip:
		return film()
	for p in ports:
		p[0].get_texture().get_image().save_png("%s/au_%s.png" % [folder, p[1]])
	return true


## The move that opens the view, in seconds. It starts low behind the boys and draws back and up until the crown stands clear.
const LENGTH := 10.5
## Seconds the last framing stands before the view counts as arrived.
const STAND := 2.0

func move(shot: Dictionary, seconds: float) -> Transform3D:
	var t := clampf((seconds - 0.35) / (LENGTH - 0.9), 0.0, 1.0)
	t = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
	var a: Vector3 = shot.from[0]
	var b: Vector3 = shot.eye
	# Draw back by ratio, so the boys shrink at an even rate.
	var boys: float = shot.boys[0].z
	var far := (a.z - boys) * pow((b.z - boys) / (a.z - boys), t)
	var k := (far + boys - a.z) / (b.z - a.z)
	var way: Vector3 = (shot.from[1] - a).normalized().slerp((shot.look - b).normalized(), t)
	return Transform3D(Basis.looking_at(way), a.lerp(b, k))


func film() -> bool:
	var port: SubViewport = ports[0][0]
	var k := frame - 12
	if k > 0:
		port.get_texture().get_image().save_jpg("%s/clip/%04d.jpg" % [folder, k], 0.93)
	port.get_camera_3d().transform = move(Shots.ALL[ports[0][1]], k / 24.0)
	return k >= clip


## The whole view as one scene for the game: the set, its light and a camera whose move is an animation.
func ship(port: SubViewport, set_node: Node3D, shot: Dictionary) -> void:
	set_node.name = "Aurenthal"
	for node in port.get_children():
		if node == set_node:
			continue
		port.remove_child(node)
		for part in node.find_children("*", "", true, false):
			if part is DirectionalLight3D or part is WorldEnvironment:
				var one: Node = part.duplicate(0)
				one.set_script(null)
				set_node.add_child(one)
		if node is Camera3D:
			set_node.add_child(node)
			node.name = "Camera"
	var path := Animation.new()
	path.length = LENGTH + STAND
	var at := path.add_track(Animation.TYPE_POSITION_3D)
	var turn := path.add_track(Animation.TYPE_ROTATION_3D)
	for k in [at, turn]:
		path.track_set_path(k, "Camera")
	for k in int(LENGTH * 15) + 1:
		var place := move(shot, k / 15.0)
		path.position_track_insert_key(at, k / 15.0, place.origin)
		path.rotation_track_insert_key(turn, k / 15.0, place.basis.get_rotation_quaternion())
	var shelf := AnimationLibrary.new()
	shelf.add_animation("arrive", path)
	var player := AnimationPlayer.new()
	player.name = "Anim"
	set_node.add_child(player)
	player.add_animation_library("", shelf)
	for part in set_node.find_children("*", "", true, false):
		part.owner = set_node
	var scene := PackedScene.new()
	scene.pack(set_node)
	print("saved for the game: %d" % ResourceSaver.save(scene, GAME, ResourceSaver.FLAG_COMPRESS))


func save(node: Node3D, name: String) -> void:
	for part in node.find_children("*", "", true, false):
		part.owner = node
	var scene := PackedScene.new()
	scene.pack(node)
	print("saved %s: %d" % [name, ResourceSaver.save(scene, "res://dev_shots/au_%s.scn" % name, ResourceSaver.FLAG_COMPRESS)])


# ---------------------------------------------------------------- paint

func pal(row: int, step: int) -> Color:
	return palette.get_pixel(step, row)


func strip() -> Texture2DArray:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(HERE + "tiles.png"))
	var images: Array[Image] = []
	for k in sheet.get_height() / 64:
		var one := sheet.get_region(Rect2i(0, k * 64, 64, 64))
		one.generate_mipmaps()
		images.append(one)
	var made := Texture2DArray.new()
	made.create_from_images(images)
	return made


func paint(name: String, shot: Dictionary) -> ShaderMaterial:
	var s := Shader.new()
	s.code = FileAccess.get_file_as_string(HERE + name + ".gdshader").replace("//AIR", FileAccess.get_file_as_string(HERE + "air.txt"))
	var m := ShaderMaterial.new()
	m.shader = s
	if name in ["far", "land"]:
		m.set_shader_parameter("city", shot.at)
		m.set_shader_parameter("sun", city.sun)
		m.set_shader_parameter("crown", City.CROWN + Vector3.UP * 110)
	for key in shot.get(name, {}):
		m.set_shader_parameter(key, shot[name][key])
	for key in shot.get("air", {}):
		if name in ["far", "land"]:
			m.set_shader_parameter(key, shot.air[key])
	return m


func put(parent: Node, mesh: Resource, m: Material, at := Vector3.ZERO) -> GeometryInstance3D:
	var node: GeometryInstance3D
	if mesh is MultiMesh:
		node = MultiMeshInstance3D.new()
		node.multimesh = mesh
	else:
		node = MeshInstance3D.new()
		node.mesh = mesh
	node.material_override = m
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


# ---------------------------------------------------------------- the set

func build(shot: Dictionary) -> Node3D:
	var all := Node3D.new()
	var far := paint("far", shot)
	far.set_shader_parameter("tiles", tiles)
	put(all, city.body, far, shot.at)
	for c in city.crowds:
		put(all, c[1], far, shot.at)
	var land := Land.new(shot)
	var m := paint("land", shot)
	m.set_shader_parameter("road", land.road)
	m.set_shader_parameter("river", land.river)
	m.set_shader_parameter("greens", PackedColorArray(range(8).map(func(i): return pal(4, i).lerp(pal(7, i), 0.6 if shot.has("ruins") else 0.0))))
	if shot.has("ruins"):
		var water := land.bed(0) + land.bed(1) + land.bed(2)
		m.set_shader_parameter("water", water)
		m.set_shader_parameter("water_wide", Land.WATER_WIDE)
		m.set_shader_parameter("pond", Land.POND)
	m.set_shader_parameter("earth", pal(8, 5))
	m.set_shader_parameter("rock", pal(3, 3))
	m.set_shader_parameter("straw", Color(0.78, 0.66, 0.38))
	m.set_shader_parameter("dead", Color(0.42, 0.385, 0.35))
	put(all, land.ground(), m)
	put(all, land.peaks(), far)
	put(all, land.works(), far)
	if shot.has("ruins"):
		put(all, land.bridges(), far)
	for w in land.woods():
		put(all, w, far)
	if shot.has("ruins"):
		var flags := land.banners()
		put(all, flags[0], far)
		var cloth := paint("far", shot)
		cloth.set_shader_parameter("tiles", tiles)
		cloth.set_shader_parameter("wave", 1.0)
		put(all, flags[1], cloth)
	for b in shot.boys if shot.has("ruins") else []:
		# The body shades the ground to the left of it, away from the sun.
		land.shade(b.x - 0.08, b.z + 0.06, 0.44, 0.3)
		land.shade(b.x - 0.6, b.z - 0.18, 0.85, 0.26)
	smoke(all, shot)
	veils(all, shot)
	motes(all, shot)
	if land.shades.size():
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 2.0
		put(all, City.multi(plane, land.shades), paint("shade", shot))
	birds(all, shot)
	beam(all, shot)
	ridge(all, shot, land)
	var dome := SphereMesh.new()
	dome.radius = 9500
	dome.height = 19000
	dome.radial_segments = 48
	dome.rings = 24
	var sky := put(all, dome, paint("sky", shot), shot.eye)
	sky.sorting_offset = -9000
	return all


const SMOKE := [[70.0, 120.0, 0.17, 2.6], [190.0, 300.0, 0.15, 1.5], [430.0, 620.0, 0.2, 1.0], [860.0, 940.0, 0.27, 0.75]]

## Every chimney's smoke is one sheet that bends down the wind and widens.
func smoke(all: Node3D, shot: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 5
	var wind: Vector3 = shot.get("wind", Vector3(1.0, 0, -0.35)).normalized()
	# Far ones first, so that near smoke lies over them.
	var all_mouths: Array = city.mouths.duplicate()
	all_mouths.sort_custom(func(a: Array, b: Array) -> bool: return a[0].z < b[0].z)
	for mouth in all_mouths:
		var from: Vector3 = mouth[0] + shot.at - Vector3.UP * mouth[1] * 0.4
		# How tall, how wide for its height, how dark and how fast each kind of smoke is: steam, grey, brown, black.
		var kind: Array = SMOKE[mouth[2]]
		var thin: bool = mouth[2] < 2
		var tall: float = rnd.randf_range(kind[0], kind[1]) * shot.get("plume", 1.0)
		var reach: float = tall * rnd.randf_range(1.5, 2.0)
		var seed_at := rnd.randf()
		var last := []
		var run := 0.0
		var old := from
		for k in 41:
			var t := k / 40.0
			var s := pow(t, 1.3)
			var p := from + Vector3.UP * tall * pow(s, 0.72) + wind * reach * pow(s, 1.45)
			# Turn slowly: a sheet wider than its bend would fold over itself.
			var ahead := pow(minf(t + 0.3, 1.2), 1.3)
			var behind := pow(maxf(t - 0.3, 0.0), 1.3)
			var way := Vector3.UP * tall * (pow(ahead, 0.72) - pow(behind, 0.72)) + wind * reach * (pow(ahead, 1.45) - pow(behind, 1.45))
			var side := Vector3.RIGHT.lerp((p - shot.eye).cross(way).normalized(), smoothstep(0.0, 0.25, t)).normalized()
			var wide: float = lerpf(mouth[1] * 0.95, tall * kind[2], pow(s, 0.8))
			run += p.distance_to(old) / (wide * 2.0)
			old = p
			var now := [p - side * wide, p + side * wide, run, s]
			if k > 0:
				for v in [[last, 0], [last, 1], [now, 1], [last, 0], [now, 1], [now, 0]]:
					st.set_color(Color(seed_at, v[0][3], 0.0 if thin else 1.0, mouth[3]))
					st.set_uv2(Vector2(mouth[2], kind[3]))
					st.set_uv(Vector2(v[1], v[0][2]))
					st.add_vertex(v[0][v[1]])
			last = now
	var m := paint("plume", shot)
	m.render_priority = 1
	put(all, st.commit(), m)


## The one shaft of sun that finds the crown: a broad sheet, and a thin hot one inside it.
func beam(all: Node3D, shot: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var to: Vector3 = shot.at + City.CROWN + Vector3(-20, 40, 60)
	var sun: Vector3 = city.sun
	var side := sun.cross(to - shot.eye).normalized()
	for s in [[0.0, 185.0, 1.0], [24.0, 74.0, 0.75]]:
		for v in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			st.set_uv(Vector2(v[0], v[1]))
			st.set_uv2(Vector2(s[2], s[0]))
			st.add_vertex(to + side * (s[0] + v[0] * s[1] * (1.0 + v[1] * 0.3)) + sun * v[1] * 1700.0 - sun * (1 - v[1]) * 150.0)
	put(all, st.commit(), paint("beam", shot))


## Soot and sparks on the air. Each speck is a small card that the shader carries down the wind.
func motes(all: Node3D, shot: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for m in shot.get("motes", []):
		for i in m.many:
			var at: Vector3 = m.at + Vector3(r.randf_range(-1, 1), r.randf_range(0, 1), r.randf_range(-1, 1)) * m.spread
			var size: float = m.size * r.randf_range(0.6, 1.5)
			var luck := r.randf()
			for c in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
				st.set_color(Color(m.tint, luck))
				st.set_uv(Vector2(c[0], c[1]) * size)
				st.set_uv2(Vector2(m.rise, m.size))
				st.add_vertex(at)
	if shot.has("motes"):
		put(all, st.commit(), paint("mote", shot)).custom_aabb = AABB(Vector3(-4000, -1000, -4000), Vector3(8000, 3000, 8000))


## Smog in the lower wards, haze at the wall's foot, cloud round the great tower, and furnace light on all of it.
## An entry with `ring` bends round the city at that share of the wall's oval; one with `at` is a flat sheet.
func veils(all: Node3D, shot: Dictionary) -> void:
	if not shot.has("veils"):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in shot.veils:
		var count := 32 if v.has("ring") else 1
		for i in count:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := float(i + c[0]) / count
				var p := Vector3.ZERO
				if v.has("ring"):
					var a := lerpf(v.arc.x, v.arc.y, u)
					p = Vector3(cos(a) * City.WALL.x * v.ring, v.foot + c[1] * v.tall, sin(a) * City.WALL.y * v.ring)
				else:
					p = v.at + Vector3((u - 0.5) * v.size.x, c[1] * v.size.y, 0)
				st.set_color(v.tint)
				st.set_uv(Vector2(u, c[1]))
				st.set_uv2(Vector2(v.get("kind", 0), v.at.x if v.has("at") else v.ring * 700.0))
				st.add_vertex(shot.at + p)
	put(all, st.commit(), paint("veil", shot))


func birds(all: Node3D, shot: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for flock in shot.get("birds", []):
		for i in flock[2]:
			var at: Vector3 = flock[0] + Vector3(r.randfn(0, 1), r.randfn(0, 0.4), r.randfn(0, 0.6)) * flock[1]
			var s: float = flock[3] * r.randf_range(0.75, 1.25)
			var luck := r.randf()
			for k in [-1, 1]:
				# Two panes a wing: body to wrist, wrist to tip. UV.x is how far out, UV2 the size and the bird's own number.
				var p := [[0.0, -0.17], [0.5, -0.085], [0.5, 0.12], [0.0, 0.17], [1.15, 0.0]]
				for c in [0, 1, 2, 0, 2, 3, 1, 4, 2]:
					st.set_uv(Vector2(p[c][0], 0))
					st.set_uv2(Vector2(s, luck))
					st.add_vertex(at + Vector3(k * p[c][0] * s, p[c][1] * s, 0))
	if shot.has("birds"):
		put(all, st.commit(), paint("bird", shot)).extra_cull_margin = 200.0


# ---------------------------------------------------------------- the ridge

func ridge(all: Node3D, shot: Dictionary, land: Land) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 11
	var places := {}
	var wild: bool = shot.has("ruins")
	for i in int(shot.get("grass", 1500)):
		# As thin as the Hollow's own grass, up to the edge.
		var p := Vector2(rnd.randf_range(-20, 20) * shot.get("spread", 1.0), rnd.randf_range(-4.6 if wild else -shot.get("meadow", land.lip(0) + 6), shot.eye.z - 4.0))
		var near := not wild and -p.y > land.lip(p.x) - 0.2
		for b in shot.boys:
			near = near or absf(p.x - b.x) < 0.95 and p.y > b.z - 0.9 and p.y < b.z + 5.0
		if wild:
			near = near or p.y < 6.0 and p.x > 3.0 and p.x < 7.0
		if near or (land.near_line(p, land.road) < 2.0 + rnd.randf() * 0.5 if wild else absf(p.x - path_at(shot, p.y)) < 0.9 + rnd.randf() * 0.5):
			continue
		var kind: String = ["grass_low_a", "grass_low_b", "grass_tall_a", "grass_tall_b", "flowers_red", "flowers_mixed", "pebble"][rnd.randi() % 7 if rnd.randf() < 0.25 else rnd.randi() % 4]
		places.get_or_add(kind, []).append(Transform3D(Basis(Vector3.UP, rnd.randf() * TAU).scaled(Vector3.ONE * rnd.randf_range(0.8, 1.3)), Vector3(p.x, land.high(p.x, p.y), p.y)))
	for plant in land.plants() if wild else []:
		# A mark on the name: these stand too far off to cast a shadow of their own.
		places.get_or_add(plant[0] + "@", []).append(plant[1])
	for thing in shot.get("things", []):
		var b := Basis.from_euler(thing[2]).scaled(Vector3.ONE * thing[3])
		places.get_or_add(thing[0], []).append(Transform3D(b, thing[1] if not wild else land.on_ground(Vector2(thing[1].x, thing[1].z), -0.05)))
	var paint_on: ShaderMaterial = load(SCENERY + "scenery_summer.tres")
	if wild:
		paint_on = paint_on.duplicate()
		# The game's own light circle leaves them alone. Trunks and limbs stand still. Leaf tips near the camera stir a few
		# centimetres, each at its own time, and nothing farther than 45 m moves.
		var sway := Shader.new()
		sway.code = paint_on.shader.code.replace("void vertex() {", "uniform float blades = 0.0;\nuniform float still_to = 1.2;\nvoid vertex() {\n\tvec3 foot = MODEL_MATRIX[3].xyz;\n\tfloat own = foot.x * 1.3 + foot.z + VERTEX.x * 2.1 + VERTEX.z * 1.7 + VERTEX.y;\n\tfloat leaf = mix(smoothstep(0.35, 1.3, length(VERTEX.xz)) * clamp(VERTEX.y - still_to, 0.0, 1.0) * 0.035, VERTEX.y * 0.02, blades);\n\tVERTEX.xz += vec2(1.0, 0.4) * leaf * sin(TIME * 0.9 + own) * (1.0 - smoothstep(25.0, 45.0, distance(foot, CAMERA_POSITION_WORLD)));") \
			.replace("look_halo_apply(colour, world_pos)", "colour").replace("EMISSION = ", "EMISSION = 0.0 * ") \
			.replace("	vec3 colour = texel.rgb;", "	vec3 colour = texel.rgb;\n	float off = distance(world_pos, CAMERA_POSITION_WORLD);") \
			.replace("	ALBEDO = ", "	// Storm light takes the colour far off, and the trees that frame the view stand dark.\n	colour = mix(colour, vec3(dot(colour, vec3(0.3, 0.55, 0.15))) * vec3(1.0, 0.95, 0.75) * 0.6, 0.7 * smoothstep(110.0, 440.0, off));\n	float frames = smoothstep(4.5, 7.5, abs(world_pos.x)) * smoothstep(30.0, 24.0, off) * smoothstep(0.4, 1.4, world_pos.y);\n	colour = mix(colour, vec3(dot(colour, vec3(0.3, 0.55, 0.15))) * vec3(0.8, 1.0, 0.95), 0.3 * frames) * (1.0 - 0.5 * frames);\n	ALBEDO = ")
		paint_on.shader = sway
	for kind in places:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = load(SCENERY + kind.trim_suffix("@") + ".res")
		many.instance_count = places[kind].size()
		for i in many.instance_count:
			many.set_instance_transform(i, places[kind][i])
		var with: ShaderMaterial = paint_on
		if wild and (kind.begins_with("grass") or kind.begins_with("flowers") or kind.begins_with("bush")):
			with = paint_on.duplicate()
			with.set_shader_parameter("still_to", 0.2)
			with.set_shader_parameter("blades", 0.0 if kind.begins_with("bush") else 1.0)
		if kind.begins_with("outer_"):
			with = paint_on.duplicate()
			with.set_shader_parameter("palette", load(SCENERY + "scenery_outer.tres").get_shader_parameter("palette"))
		put(all, many, with).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind.ends_with("@") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if shot.has("arch"):
		var far := paint("far", shot)
		far.set_shader_parameter("tiles", tiles)
		put(all, broken_arch(), far, shot.arch).rotation.y = shot.get("arch_turn", 0.0)
	for i in 2:
		var sprite := Sprite3D.new()
		var image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/heroes/%s/stand_back_1.png" % ["player_v3", "friend_v3"][i]))
		image = image.get_region(image.get_used_rect())
		sprite.texture = ImageTexture.create_from_image(image)
		sprite.pixel_size = 0.02
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = true
		sprite.modulate = shot.get("boy_tone", Color(0.8, 0.8, 0.86))
		var b: Vector3 = shot.boys[i]
		sprite.position = Vector3(b.x, land.high(b.x, b.z) + image.get_height() * 0.01 - 0.03, b.z)
		all.add_child(sprite)


func path_at(shot: Dictionary, z: float) -> float:
	return shot.get("path", 0.0) + sin(z * 0.11) * 1.2


## What stands of an old gate, close to the camera.
func broken_arch() -> ArrayMesh:
	var f := Faces.new(2)
	f.tile = 7.0
	var last := Vector3(0, 0, 0)
	for k in 7:
		var h := 1.05
		f.block(Vector3(f.rnd.randf_range(-0.07, 0.07), k * h - 0.4, 0), Vector3(1.75 - k * 0.03, h + 0.02, 1.5), f.rnd.randf_range(-0.05, 0.05), Faces.RAMPART, 0.42, 0.6)
	for k in 6:
		# Wedge stones that spring from the pier and stop in mid air.
		var a := PI - k * 0.2
		var p := Vector3(3.3 + cos(a) * 3.3, 6.9 + sin(a) * 3.3, 0)
		var q := Vector3(3.3 + cos(a - 0.2) * 3.3, 6.9 + sin(a - 0.2) * 3.3, 0)
		var out0 := Vector3(cos(a), sin(a), 0)
		var out1 := Vector3(cos(a - 0.2), sin(a - 0.2), 0)
		var z := Vector3(0, 0, 0.7)
		var m := (p + q) * 0.5
		f.pane(p - out0 * 0.8 + z, q - out1 * 0.8 + z, q + out1 * 0.8 + z, p + out0 * 0.8 + z, m, Faces.RAMPART, f.grey(0.5), f.grey(0.65))
		f.pane(p - out0 * 0.8 - z, q - out1 * 0.8 - z, q - out1 * 0.8 + z, p - out0 * 0.8 + z, m, Faces.RAMPART, f.grey(0.35), f.grey(0.4))
		f.pane(p + out0 * 0.8 - z, q + out1 * 0.8 - z, q + out1 * 0.8 + z, p + out0 * 0.8 + z, m, Faces.RAMPART, f.grey(0.7), f.grey(0.7))
		if k == 5:
			f.pane(q - out1 * 0.8 - z, q - out1 * 0.8 + z, q + out1 * 0.8 + z, q + out1 * 0.8 - z, p, Faces.RAMPART, f.grey(0.5), f.grey(0.6))
	return f.done()


func look(port: SubViewport, shot: Dictionary) -> void:
	port.add_child(load("res://scenes/looks/meadow_day.tscn").instantiate())
	for node in port.find_children("*", "CanvasLayer", true, false):
		node.queue_free()
	for world in port.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = world.environment.duplicate(true)
		e.fog_enabled = false
		e.ssao_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.adjustment_enabled = false
		e.glow_hdr_threshold = 1.15
		e.ambient_light_energy = 0.8
		world.environment = e
	for light in port.find_children("*", "DirectionalLight3D", true, false):
		light.look_at_from_position(city.sun * 10, Vector3.ZERO)
		light.light_energy *= shot.get("key", 1.0)
		light.directional_shadow_max_distance = 90.0
	var camera := Camera3D.new()
	camera.fov = shot.fov
	camera.far = 20000.0
	camera.near = 0.4
	camera.attributes = CameraAttributesPractical.new()
	port.add_child(camera)
	camera.look_at_from_position(shot.eye, shot.look)
	camera.make_current()
