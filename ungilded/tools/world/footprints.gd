extends SceneTree
# Measures what a model takes up on the floor: the convex outline of the part of it between LOW and HIGH metres.
#   godot --headless --path . -s res://tools/world/footprints.gd -- <out.json> <model.res|.glb> ...
# The scripts that write maps turn an outline into a collider (tools/world/footprint.py).

const LOW := 0.12
const HIGH := 1.25
const MOST := 10


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var found := {}
	for path in args.slice(1):
		var faces := PackedVector3Array()
		var thing: Resource = load(path)
		if thing is Mesh:
			faces = thing.get_faces()
		elif thing is PackedScene:
			var root: Node = thing.instantiate()
			for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				var place := part.transform
				var up := part.get_parent()
				while up is Node3D:
					place = up.transform * place
					up = up.get_parent()
				faces.append_array(place * part.mesh.get_faces())
			root.free()
		found[path] = outline(faces)
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(found, "\t", true) + "\n")
	file.close()
	quit()


func outline(faces: PackedVector3Array) -> Array:
	var points := PackedVector2Array()
	for i in range(0, faces.size(), 3):
		for k in 3:
			var a := faces[i + k]
			var b := faces[i + (k + 1) % 3]
			if a.y >= LOW and a.y <= HIGH:
				points.append(Vector2(a.x, a.z))
			for level: float in [LOW, HIGH]:
				if (a.y - level) * (b.y - level) < 0.0:
					var at := a.lerp(b, (level - a.y) / (b.y - a.y))
					points.append(Vector2(at.x, at.z))
	if points.size() < 3:
		return []
	var hull := Array(Geometry2D.convex_hull(points))
	hull.pop_back()
	# Take out the corners that matter least.
	while hull.size() > MOST:
		var least := INF
		var which := 0
		for i in hull.size():
			var a: Vector2 = hull[i - 1]
			var c: Vector2 = hull[(i + 1) % hull.size()]
			var area := absf((hull[i] - a).cross(c - a))
			if area < least:
				least = area
				which = i
		hull.remove_at(which)
	return hull.map(func(p: Vector2) -> Array: return [snappedf(p.x, 0.001), snappedf(p.y, 0.001)])
