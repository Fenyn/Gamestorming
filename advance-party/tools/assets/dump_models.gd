extends SceneTree
## Prints size, mesh count and surface colours of the models the machine builder uses.
## Run: godot --headless --path . --script res://tools/assets/dump_models.gd -- path1 path2

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for path: String in args:
		var res: Resource = load(path)
		if res == null or not (res is PackedScene):
			print(path, " : cannot load")
			continue
		var root: Node = (res as PackedScene).instantiate()
		var meshes: Array[MeshInstance3D] = []
		_collect(root, meshes)
		var box: AABB = AABB()
		var first: bool = true
		var lines: PackedStringArray = []
		for mi: MeshInstance3D in meshes:
			var xf: Transform3D = _rel_xf(mi, root)
			var b: AABB = xf * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
			for s: int in range(mi.mesh.get_surface_count()):
				var m: Material = mi.mesh.surface_get_material(s)
				var desc: String = "none"
				if m is BaseMaterial3D:
					var bm: BaseMaterial3D = m as BaseMaterial3D
					desc = "%s tex=%s" % [bm.albedo_color.to_html(false), bm.albedo_texture != null]
				lines.append("    %s s%d %s" % [mi.name, s, desc])
		print(path.get_file(), " size=", box.size, " pos=", box.position, " meshes=", meshes.size())
		for l: String in lines:
			print(l)
		root.free()
	quit()

func _collect(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		_collect(c, out)

func _rel_xf(n: Node3D, root: Node) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != root and cur != null:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
