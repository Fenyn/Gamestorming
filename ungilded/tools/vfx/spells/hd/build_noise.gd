extends SceneTree
## Bakes the shared noise: R clouds, G cell edges, B streaks. Tiles on both axes.
func _initialize() -> void:
	var size: int = 128
	var layers: Array[Image] = []
	for setting: Array in [[FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.028, 4, 11], [FastNoiseLite.TYPE_CELLULAR, 0.06, 1, 23], [FastNoiseLite.TYPE_VALUE, 0.07, 3, 37]]:
		var source: FastNoiseLite = FastNoiseLite.new()
		source.noise_type = setting[0]
		source.frequency = setting[1]
		source.fractal_octaves = setting[2]
		source.seed = setting[3]
		source.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		layers.append(source.get_seamless_image(size, size, false, false, 0.2, true))
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			image.set_pixel(x, y, Color(layers[0].get_pixel(x, y).r, 1.0 - layers[1].get_pixel(x, y).r, layers[2].get_pixel(x, y).r, 1))
	image.save_png(ProjectSettings.globalize_path("res://.godot/hd_noise.png"))
	print("NOISE ", ResourceSaver.save(ImageTexture.create_from_image(image), "res://scenes/fx/spells/hd/noise.res"))
	quit()
