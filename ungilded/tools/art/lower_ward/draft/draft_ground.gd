extends SceneTree
## Turns the draft's ground pictures into resources without an import.


func _initialize() -> void:
	for n in ["dirt", "reach"]: ResourceSaver.save(ImageTexture.create_from_image(Image.load_from_file("G:/ug_ward_flood/draft/w1_%s.png" % n)), "res://scenes/dev/ward/draft/w1_%s.res" % n, ResourceSaver.FLAG_COMPRESS)
	quit()
