extends SceneTree
## Pictures of the scenery models on their own, in the light of the outer world. Needs a window:
##   Godot --path . --position -4000,-4000 -s tools/art/scenery/view_scenery.gd -- <folder> [season]

const DIR := "res://assets/models/scenery/"
const VIEWS := {
	"trees": [["tree_round_a", 0.0], ["tree_round_b", 3.6], ["conifer_a", 7.0], ["conifer_b", 10.0]],
	"mixed": [["conifer_b", 0.0], ["rooms_snow_wagon", 2.7], ["bush", 4.8], ["boulder_a", 6.3], ["rooms_column", 7.6], ["standing_stone", 8.9], ["tree_round_a", 11.0]],
	"small": [["bush", 0.0], ["bush_low", 1.3], ["boulder_a", 2.3], ["boulder_b", 3.4], ["standing_stone", 4.5], ["rock", 5.3], ["pebble", 5.75], ["grass_low_a", 6.3], ["grass_low_b", 7.0], ["grass_tall_a", 7.8], ["fireweed", 8.6], ["flowers_red", 9.2], ["flowers_mixed", 9.9], ["mushroom", 10.5]],
}
## Views framed like the trees.
const WIDE := ["trees", "mixed"]
var frame := 0
var shots := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var season: String = args[1] if args.size() > 1 else "summer"
	for view in VIEWS:
		for turn in 2:
			var port := SubViewport.new()
			port.size = Vector2i(1600, 700 if view in WIDE else 420)
			port.own_world_3d = true
			port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(port)
			port.add_child(load("res://scenes/looks/meadow_day.tscn").instantiate())
			for node in port.find_children("*", "CanvasLayer", true, false):
				node.queue_free()
			var ground := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(60, 60)
			var grass := StandardMaterial3D.new()
			grass.albedo_color = Color(0.33, 0.5, 0.22)
			grass.roughness = 1.0
			plane.material = grass
			ground.mesh = plane
			port.add_child(ground)
			var middle := Vector3(5, 1.7 if view in WIDE else 0.6, 0)
			for entry in VIEWS[view]:
				var model := MeshInstance3D.new()
				model.mesh = load(DIR + entry[0] + ".res")
				model.material_override = load(DIR + "scenery_%s.tres" % ("rooms" if entry[0].begins_with("rooms_") else season))
				model.position = Vector3(entry[1], 0, 0)
				model.rotation.y = turn * 2.2
				port.add_child(model)
			var camera := Camera3D.new()
			camera.attributes = CameraAttributesPractical.new()
			camera.fov = 22.0 if view in WIDE else 13.0
			port.add_child(camera)
			var away := 19.0 if view in WIDE else 16.0
			camera.look_at_from_position(middle + Vector3(0, sin(deg_to_rad(35)), cos(deg_to_rad(35))) * (away if view in WIDE else away * 0.85), middle)
			camera.make_current()
			shots.append([port, "%s/scenery_%s_%s_%d.png" % [args[0], season, view, turn]])


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 12:
		return false
	for shot in shots:
		shot[0].get_texture().get_image().save_png(shot[1])
	return true
