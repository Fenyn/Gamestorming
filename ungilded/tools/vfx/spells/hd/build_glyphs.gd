extends SceneTree
func _initialize() -> void:
	var image: Image = Image.load_from_file("res://assets/sprites/fx/spell_glyphs.png")
	print(image.get_size(), ResourceSaver.save(ImageTexture.create_from_image(image), "res://assets/sprites/fx/spell_glyphs.res"))
	quit()
