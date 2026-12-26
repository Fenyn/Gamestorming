extends SceneTree
## A few cut props, large: the flat sprite, then the model from the front, right, back and left.
##   Godot --path . --position -4000,-4000 -s tools/art/scenery/view_statues.gd -- <folder> <model name>...


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var by_name := {}
	for p: Array in JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/room_cuts/src/cuts_props.json")):
		by_name[p[0]] = p
	var ports := []
	for name in args.slice(1):
		ports.append([shoot(by_name[name]), "%s/big_%s.png" % [args[0], name]])
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	for shot in ports:
		shot[0].get_texture().get_image().save_png(shot[1])
	quit()


func shoot(p: Array) -> SubViewport:
	var tall: float = p[2]
	var step := tall * 0.62
	var port := SubViewport.new()
	port.size = Vector2i(1900, 680)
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
	var flat := Sprite3D.new()
	flat.texture = load("res://assets/sprites/decor/%s.png" % p[1])
	flat.pixel_size = tall / flat.texture.get_height()
	flat.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	flat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	flat.position = Vector3(-2 * step, tall / 2, 0)
	port.add_child(flat)
	for turn in 4:
		var model := MeshInstance3D.new()
		model.mesh = load("res://assets/models/room_cuts/%s.res" % p[0])
		model.position = Vector3((turn - 1) * step, 0, 0)
		model.rotation_degrees.y = -turn * 90
		port.add_child(model)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = tall * 1.16
	port.add_child(camera)
	camera.look_at_from_position(Vector3(0, tall * 0.5 + 6, 12), Vector3(0, tall * 0.5, 0))
	camera.make_current()
	return port
