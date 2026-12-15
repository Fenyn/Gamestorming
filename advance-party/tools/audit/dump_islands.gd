extends SceneTree
## Prints the connected pieces of a scene's meshes, one line each with its box:
## godot --headless --path advance-party -s tools/audit/dump_islands.gd -- res://scenes/machines/water_pump.tscn

const Geo: GDScript = preload("res://tools/audit/audit_geo.gd")


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "res://scenes/machines/water_pump.tscn"
	var ps: PackedScene = load(path) as PackedScene
	var root: Node3D = ps.instantiate() as Node3D
	var skip: Array[String] = ["Fx", "Ports"]
	var soup: Geo.Soup = Geo.soup_of(root, Transform3D.IDENTITY, skip)
	var islands: Array[Dictionary] = Geo.islands(soup)
	print("%s: %d triangles, box %s, %d islands" % [path, soup.count(), soup.box, islands.size()])
	for isl: Dictionary in islands:
		var b: AABB = isl["box"]
		print("  %4d tris  x %+.2f..%+.2f  y %+.2f..%+.2f  z %+.2f..%+.2f" % [int(isl["tris"]), b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z])
	root.free()
	quit()
