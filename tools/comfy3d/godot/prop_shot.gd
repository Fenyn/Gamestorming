extends SceneTree
## Screenshots a prop inside a game scene, in that scene's own light.
## Godot --path <project> --position -4000,-4000 -s <this file> -- --prop=res://... --out=<dir>
##   [--scene=res://scenes/main.tscn] [--at=x,y,z] [--turn=deg] [--views=name:yaw:pitch:distance:height,...]
##   [--fov=45] [--hide=NodeName,...]
## Views orbit the prop: yaw 0 looks at its Godot -Z front, height is the point looked at.
## Without --scene it uses a plain grey floor and one warm lamp.

const DEFAULT_VIEWS: String = "hero:35:25:1.6:0.35,close:50:20:0.75:0.45,back:215:25:1.6:0.35"

var _args: Dictionary = {}


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	for arg: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_run.call_deferred()


func _vec(s: String) -> Vector3:
	var p: PackedStringArray = s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func _run() -> void:
	root.size = Vector2i(1100, 1100)
	var world: Node
	if _args.has("scene"):
		world = (load(_args["scene"]) as PackedScene).instantiate()
	else:
		world = _plain_room()
	root.add_child(world)
	var packed: PackedScene = load(_args["prop"]) as PackedScene
	if packed == null:
		printerr("cannot load ", _args["prop"])
		quit(1)
		return
	var prop: Node3D = packed.instantiate() as Node3D
	root.add_child(prop)
	prop.global_position = _vec(_args.get("at", "0,0,0"))
	prop.rotation_degrees.y = float(_args.get("turn", "0"))
	var tris: int = 0
	var surfaces: int = 0
	for m: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			surfaces += 1
			tris += (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var mat: Material = (m as MeshInstance3D).get_active_material(i)
			if not mat is ShaderMaterial:
				printerr("WARNING ", m.name, " has no prop material")
	print("PROP triangles=", tris, " surfaces=", surfaces)
	var cam: Camera3D = Camera3D.new()
	cam.fov = float(_args.get("fov", "45"))
	cam.near = 0.02
	root.add_child(cam)
	await create_timer(1.0).timeout
	# The game's own HUD and hands would cover the shot.
	for n: Node in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	for h: String in (_args.get("hide", "") as String).split(",", false):
		for n: Node in root.find_children(h, "Node3D", true, false):
			(n as Node3D).visible = false
	cam.make_current()
	for v: String in (_args.get("views", DEFAULT_VIEWS) as String).split(","):
		var p: PackedStringArray = v.split(":")
		var yaw: float = deg_to_rad(float(p[1]) + prop.rotation_degrees.y)
		var pitch: float = deg_to_rad(float(p[2]))
		var look: Vector3 = prop.global_position + Vector3(0, float(p[4]), 0)
		var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		cam.global_position = look + dir * float(p[3])
		cam.look_at(look)
		await create_timer(0.35).timeout
		cam.make_current()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/shot_%s.png" % [_args["out"], p[0]])
	print("SHOTS DONE")
	quit(0)


func _plain_room() -> Node3D:
	var n: Node3D = Node3D.new()
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(12, 12)
	floor_mesh.mesh = plane
	n.add_child(floor_mesh)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	n.add_child(sun)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.62, 0.65)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	n.add_child(we)
	return n
