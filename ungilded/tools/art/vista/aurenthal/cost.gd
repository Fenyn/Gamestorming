extends SceneTree
## Load time and frame cost of a saved set, after the engine has settled: -s cost.gd -- <scene> <shot> [leave out: text in a shader]
const Shots := preload("res://tools/art/vista/aurenthal/shots.gd")
var frame := 0
var since := 0
var worst := 0
var last := 0
var gpu := 0.0
var args: PackedStringArray


func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = Vector2i(1920, 1080)
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var shot: Dictionary = Shots.ALL[args[1]]
	var camera := Camera3D.new()
	camera.fov = shot.fov
	camera.far = 20000
	root.add_child(camera)
	camera.look_at_from_position(shot.eye, shot.look)
	var light := DirectionalLight3D.new()
	light.shadow_enabled = true
	light.rotation_degrees = Vector3(-40, 60, 0)
	light.directional_shadow_max_distance = 90
	root.add_child(light)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 100:
		since = Time.get_ticks_usec()
		var made: Node = load(args[0]).instantiate()
		for node in made.get_children():
			if args.size() > 2 and node is GeometryInstance3D and node.material_override is ShaderMaterial and args[2] in node.material_override.shader.code:
				node.free()
		root.add_child(made)
	if frame == 104:
		print("built: from call to picture %d ms" % ((Time.get_ticks_usec() - since) / 1000))
	if frame == 200:
		since = Time.get_ticks_usec()
	if frame > 200:
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	if frame == 1200:
		print("fps %d, card %.2f ms a frame, triangles %d, draws %d" % [1e9 / (Time.get_ticks_usec() - since), gpu / 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	return frame > 1200
