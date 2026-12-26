extends SceneTree
## Pictures of the rooms' trees, in the light of their rooms. Needs a window:
##   Godot --path . --position -4000,-4000 -s tools/art/scenery/view_room_trees.gd -- <folder>

const DIR := "res://assets/models/scenery/"
const VIEWS := {
	"snow": ["snowtree", Color(0.8, 0.86, 0.92), ["rooms_snow_pine_a", "rooms_snow_pine_b", "rooms_snow_pine_c", "rooms_snow_round_a", "rooms_snow_round_b", "rooms_snow_bush_a", "rooms_snow_bush_b", "rooms_snow_bare_a", "rooms_snow_bare_b"]],
	"swamp": ["swampwood", Color(0.3, 0.36, 0.2), ["rooms_swamp_dead_a", "rooms_swamp_dead_b", "rooms_swamp_dead_c", "rooms_dead_snag_a", "rooms_dead_snag_b", "rooms_dead_bare"]],
	"desert": ["drywood", Color(0.83, 0.68, 0.45), ["rooms_desert_dry_a", "rooms_desert_dry_b", "rooms_desert_bare", "rooms_dead_snag_a", "rooms_dead_snag_b", "rooms_dead_bare"]],
}
var frame := 0
var shots := []


func _initialize() -> void:
	for view: String in VIEWS:
		var names: Array = VIEWS[view][2]
		for turn in 2:
			var port := SubViewport.new()
			port.size = Vector2i(1800, 420)
			port.own_world_3d = true
			port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(port)
			port.add_child(load("res://scenes/looks/%s.tscn" % view).instantiate())
			for node in port.find_children("*", "CanvasLayer", true, false):
				node.queue_free()
			var ground := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(60, 60)
			var skin := StandardMaterial3D.new()
			skin.albedo_color = VIEWS[view][1]
			skin.roughness = 1.0
			plane.material = skin
			ground.mesh = plane
			port.add_child(ground)
			for i in names.size():
				var model := MeshInstance3D.new()
				model.mesh = load(DIR + names[i] + ".res")
				model.position = Vector3(i * 3.2, 0, 0)
				model.rotation.y = turn * 2.4
				model.set_instance_shader_parameter("fill", 0.4)
				port.add_child(model)
			var camera := Camera3D.new()
			camera.attributes = CameraAttributesPractical.new()
			camera.fov = 9.0
			port.add_child(camera)
			var middle := Vector3((names.size() - 1) * 1.6, 2.2, 0)
			camera.look_at_from_position(middle + Vector3(0, sin(deg_to_rad(35)), cos(deg_to_rad(35))) * 42.0, middle)
			camera.make_current()
			shots.append([port, "%s/trees_%s_%d.png" % [args_folder(), view, turn]])


func args_folder() -> String:
	return OS.get_cmdline_user_args()[0]


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 12:
		return false
	for shot in shots:
		shot[0].get_texture().get_image().save_png(shot[1])
	return true
