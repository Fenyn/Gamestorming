extends SceneTree
## The cut props beside their flat sprites, eight to a page: the sprite, then the model turned by 0, 90, 180 and 270 degrees.
##   Godot --path . --position -4000,-4000 -s tools/art/scenery/view_room_cuts.gd -- <folder> <theme, or part of a name>

const ACROSS := 7
var frame := 0
var shots := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var items := []
	for p: Array in JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/room_cuts/src/cuts_props.json")):
		if args.size() < 2 or p[4] == args[1] or args[1] in p[0]:
			items.append(p)
	items.sort_custom(func(a, b): return a[2] < b[2])
	for page in ceili(items.size() / float(ACROSS)):
		show_page(items.slice(page * ACROSS, (page + 1) * ACROSS), "%s/cuts_%s_%d.png" % [args[0], args[1] if args.size() > 1 else "all", page])


func show_page(items: Array, file: String) -> void:
	var step := 0.9
	for p in items:
		var box: AABB = load("res://assets/models/room_cuts/%s.res" % p[0]).get_aabb()
		step = maxf(step, maxf(box.size.x, maxf(box.size.z, box.size.y * 1.05)) * 1.12)
	var port := SubViewport.new()
	port.size = Vector2i(1900, 1500)
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.42, 0.42, 0.47)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	world.environment.ambient_light_energy = 0.55
	port.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	port.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(200, 200)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.4, 0.4, 0.45)
	ground.mesh.material = look
	port.add_child(ground)
	for i in items.size():
		var p: Array = items[i]
		var x := (i - (ACROSS - 1) / 2.0) * step
		var flat := Sprite3D.new()
		flat.texture = load("res://assets/sprites/decor/%s.png" % p[1])
		flat.pixel_size = p[2] / flat.texture.get_height()
		flat.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		flat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		flat.position = Vector3(x, p[2] / 2, -2 * step)
		port.add_child(flat)
		for turn in 4:
			var model := MeshInstance3D.new()
			model.mesh = load("res://assets/models/room_cuts/%s.res" % p[0])
			model.position = Vector3(x, 0, (turn - 0.75) * step * 1.15)
			model.rotation_degrees.y = turn * 90
			port.add_child(model)
	var camera := Camera3D.new()
	camera.fov = 14
	port.add_child(camera)
	camera.look_at_from_position(Vector3(0, 0.72, 0.8).normalized() * step * 23.5, Vector3(0, 0, 0.45 * step))
	camera.make_current()
	shots.append([port, file])


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 12:
		return false
	for shot in shots:
		shot[0].get_texture().get_image().save_png(shot[1])
	return true
