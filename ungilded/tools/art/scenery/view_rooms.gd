extends SceneTree
## The room props beside the flat sprites they replace. Needs a window:
##   Godot --path . --position -4000,-4000 -s tools/art/scenery/view_rooms.gd -- <folder>

const ROWS := {
	"crypt": [["rooms_column", "crypt/column", 2.2], ["rooms_column_broken", "crypt/column_broken", 1.9], ["rooms_coffin", "crypt/coffin", 1.55], ["rooms_coffin_open", "crypt/coffin_open", 0.95], ["rooms_coffin_broken", "crypt/coffin_broken", 0.9], ["rooms_urns", "crypt/urns", 0.8]],
	"camp": [["rooms_snow_crate", "snow/crate", 1.25], ["rooms_snow_crate_low", "snow/crate_low", 0.95], ["rooms_snow_barrel", "snow/barrel", 0.95], ["rooms_snow_barrels", "snow/barrels", 1.15], ["rooms_snow_woodpile", "snow/woodpile", 0.85], ["rooms_snow_wagon", "snow/wagon", 1.5]],
	"small": [["rooms_skull", "sewer/skull", 0.24], ["rooms_skull_ribs", "sewer/skull_ribs", 0.32], ["rooms_skull_pile", "sewer/skull_pile", 0.36], ["rooms_block", "sewer/block_small", 0.2], ["rooms_rubble", "sewer/rubble_pile", 0.5], ["rooms_drift_a", "snow/drift_a", 0.3], ["rooms_drift_b", "snow/drift_b", 0.6]],
}
var frame := 0
var shots := []


func _initialize() -> void:
	for row: String in ROWS:
		var small := row == "small"
		var step := 0.75 if small else 2.0
		var port := SubViewport.new()
		port.size = Vector2i(1800, 1000)
		port.own_world_3d = true
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(port)
		var world := WorldEnvironment.new()
		world.environment = Environment.new()
		world.environment.background_mode = Environment.BG_COLOR
		world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
		world.environment.ambient_light_energy = 0.6
		port.add_child(world)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 35, 0)
		sun.shadow_enabled = true
		port.add_child(sun)
		var ground := MeshInstance3D.new()
		ground.mesh = PlaneMesh.new()
		ground.mesh.size = Vector2(60, 60)
		var floor_look := StandardMaterial3D.new()
		floor_look.albedo_color = Color(0.4, 0.4, 0.45)
		ground.mesh.material = floor_look
		port.add_child(ground)
		var items: Array = ROWS[row]
		for i in items.size():
			var x: float = (i - (items.size() - 1) / 2.0) * step
			var flat := Sprite3D.new()
			flat.texture = load("res://assets/sprites/decor/%s.png" % items[i][1])
			flat.pixel_size = items[i][2] / flat.texture.get_height()
			flat.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			flat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			flat.position = Vector3(x, items[i][2] / 2, -1.5 * step)
			port.add_child(flat)
			for turn in 3:
				var model := MeshInstance3D.new()
				model.mesh = load("res://assets/models/scenery/%s.res" % items[i][0])
				model.position = Vector3(x, 0, (turn - 0.2) * step)
				model.rotation_degrees.y = [0, 45, 150][turn]
				port.add_child(model)
		var camera := Camera3D.new()
		camera.fov = 15.5
		port.add_child(camera)
		camera.look_at_from_position(Vector3(0, 0.72, 0.68).normalized() * step * 16.5, Vector3(0, 0.3, 0.05 * step))
		camera.make_current()
		shots.append([port, "%s/rooms_%s.png" % [OS.get_cmdline_user_args()[0], row]])


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 12:
		return false
	for shot in shots:
		shot[0].get_texture().get_image().save_png(shot[1])
	return true
