extends SceneTree
## Writes the crypt's pale paint for mushroom.res: the summer palette with a bone ramp in the mushroom's row.
## Godot --headless --path . -s tools/art/scenery/build_pale_mushroom.gd

const DIR := "res://assets/models/scenery/"
const ROW := 8
const BONE := ["3a3530", "5a5248", "7a7060", "9c917c", "c2b69c", "ddd2b6", "eee6cc", "f8f3e0"]


func _init() -> void:
	var image: Image = load(DIR + "palette_summer.res").get_image().duplicate()
	for step in BONE.size():
		image.set_pixel(step, ROW, Color.html(BONE[step]))
	var palette := ImageTexture.create_from_image(image)
	var path := DIR + "palette_rooms_pale_mushroom.res"
	palette.take_over_path(path)
	ResourceSaver.save(palette, path)
	var material: ShaderMaterial = load(DIR + "scenery_summer.tres").duplicate()
	material.set_shader_parameter("palette", palette)
	ResourceSaver.save(material, DIR + "scenery_rooms_pale_mushroom.tres")
	quit()
