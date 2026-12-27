extends SceneTree
## The shape of the old chapel's front door, for the key cue's line of light. The door itself is part of house_m, so this one is not seen.
## It stands just before the cut stones round the door, or they would hide the line.
## Godot --headless --path <project> -s <this file>

const WIDTH := 1.0
const HEIGHT := 2.2
const STEP := 0.14
const DEEP := 0.02


func _initialize() -> void:
	var line: Array = preload("res://tools/art/lower_ward/timber/workshops.gd").pointed(WIDTH, HEIGHT)
	for i in line.size(): line[i].y = maxf(line[i].y, STEP)
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := Vector2(0, HEIGHT / 2)
	for i in line.size():
		var p: Vector2 = line[i]
		var q: Vector2 = line[(i + 1) % line.size()]
		for v in [at(middle, 0), at(p, 0), at(q, 0), at(middle, -DEEP), at(q, -DEEP), at(p, -DEEP), at(p, 0), at(p, -DEEP), at(q, 0), at(q, 0), at(p, -DEEP), at(q, -DEEP)]: t.add_vertex(v)
	t.generate_normals()
	var unseen := StandardMaterial3D.new()
	unseen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	unseen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	unseen.albedo_color = Color(0, 0, 0, 0)
	t.set_material(unseen)
	print("SAVED ", ResourceSaver.save(t.commit(), "res://assets/models/scenery/ward/chapel_door.res"))
	quit()


func at(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)
