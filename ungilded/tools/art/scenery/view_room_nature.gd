extends SceneTree
## Pictures of the rooms' stones and oasis plants beside other approved models, in the light of their rooms. Needs a window:
##   Godot --path . --position -4000,-4000 -s tools/art/scenery/view_room_nature.gd -- <folder>

const DIR := "res://assets/models/scenery/"
const VIEWS := {
	"snow": ["snowstone", Color(0.8, 0.86, 0.92), ["boulder_a", "rooms_snow_rock_a", "rooms_snow_rock_b", "rooms_snow_rock_c", "rooms_snow_rock_low", "rooms_drift_b"]],
	"desert": ["desert", Color(0.83, 0.68, 0.45), ["boulder_a", "rooms_desert_rock_a", "rooms_desert_rock_b", "rooms_desert_stone_a", "rooms_desert_stone_b", "rooms_desert_grass_a", "rooms_desert_grass_b", "rooms_desert_grass_c", "rooms_desert_red_flower"]],
	"cave": ["glow", Color(0.36, 0.33, 0.3), ["rooms_cave_web_a", "rooms_cave_web_b", "rooms_cave_web_tuft", "rooms_cave_web_strand", "rooms_glow_shroom_a", "rooms_glow_shroom_b", "rooms_skull"]],
	"swamp": ["swampstone", Color(0.3, 0.36, 0.2), ["boulder_a", "rooms_swamp_rock", "boulder_b"]],
}
var frame := 0
var shots := []


func _initialize() -> void:
	for view: String in VIEWS:
		var names: Array = VIEWS[view][2]
		for turn in 2:
			var port := SubViewport.new()
			port.size = Vector2i(1800, 330)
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
				model.position = Vector3(i * 1.25, 0, 0)
				model.rotation.y = turn * 2.4
				if "glow" in names[i]:
					model.set_instance_shader_parameter("fill", 1.0)
				port.add_child(model)
			var camera := Camera3D.new()
			camera.attributes = CameraAttributesPractical.new()
			camera.fov = 9.0
			port.add_child(camera)
			var middle := Vector3(4.9, 0.4, 0)
			camera.look_at_from_position(middle + Vector3(0, sin(deg_to_rad(35)), cos(deg_to_rad(35))) * 13.0, middle)
			camera.make_current()
			shots.append([port, "%s/nature_%s_%d.png" % [args_folder(), view, turn]])


func args_folder() -> String:
	return OS.get_cmdline_user_args()[0]


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 12:
		return false
	for shot in shots:
		shot[0].get_texture().get_image().save_png(shot[1])
	return true
