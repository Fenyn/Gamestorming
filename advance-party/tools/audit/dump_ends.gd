extends SceneTree
## Prints the radii of a pipe piece's vertices near each port marker's plane, and the cap's, to see
## whether a pipe end is a closed disc, a flange round an open bore, or a plain tube.
##   godot --headless --path advance-party -s tools/audit/dump_ends.gd

const Geo = preload("res://tools/audit/audit_geo.gd")


func _init() -> void:
	for path: String in ["res://scenes/machines/pipe_straight.tscn", "res://scenes/machines/pipe_cap.tscn"]:
		var n: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		var soup: Geo.Soup = Geo.soup_of(n, Transform3D.IDENTITY)
		print("%s box %s" % [path, str(soup.box)])
		var ports: Array[Node3D] = []
		for c: Node in n.get_children():
			if String(c.name).begins_with("pipe_port"):
				ports.append(c as Node3D)
		if ports.is_empty():
			var at: Vector3 = Vector3(0.0, soup.box.get_center().y, 0.0)
			_dump("cap planes along z", soup, at, Vector3.BACK)
		for m: Node3D in ports:
			var d: Vector3 = Vector3(m.position.x, 0.0, m.position.z).normalized()
			_dump("%s at %s" % [m.name, str(m.position)], soup, m.position, d)
		n.free()
	quit(0)


## Distinct distances from the axis through `at` along `d`, per plane offset along `d`.
func _dump(label: String, soup: Geo.Soup, at: Vector3, d: Vector3) -> void:
	var planes: Dictionary = {}
	for p: Vector3 in soup.tris:
		var off: float = snappedf((p - at).dot(d), 0.005)
		var rel: Vector3 = p - at - d * (p - at).dot(d)
		var r: float = snappedf(rel.length(), 0.005)
		if not planes.has(off):
			planes[off] = {}
		(planes[off] as Dictionary)[r] = true
	var offs: Array = planes.keys()
	offs.sort()
	print("  " + label)
	for o: Variant in offs:
		var rs: Array = (planes[o] as Dictionary).keys()
		rs.sort()
		if float(o) < -0.2:
			continue
		print("    plane %+.3f: radii %s" % [float(o), str(rs)])
